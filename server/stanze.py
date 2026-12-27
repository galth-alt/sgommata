"""Server delle stanze online: fa incontrare i telefoni e passa i pacchetti fra chi ospita e i suoi amici. Uso: python3 server/stanze.py [porta]
Ascolta solo su questo computer (127.0.0.1): su Internet lo porta un tramite cifrato, per esempio Tailscale Funnel.
Non conosce le regole del gioco, non scrive file e non conserva nomi, messaggi o indirizzi. Solo libreria standard.

Messaggi (WebSocket). Il primo e' testo JSON: {"apri": versione} oppure {"entra": "CODICE", "v": versione}.
Risposte in testo: {"id": n, "codice": "..."}, {"errore": "..."}, a chi ospita {"entrato": id} e {"uscito": id}.
Poi solo binari: 4 byte destinatario (0 tutti, -n tutti tranne n), 1 byte (1 = si puo' perdere), dati. Chi riceve trova il mittente al posto del destinatario."""
import asyncio, base64, hashlib, json, secrets, struct, sys, time

ABC = '23456789ABCDEFGHJKLMNPQRSTUVWXYZ'  # come net/room_code.gd
CODE = 5
SEATS = 8
MAX_ROOMS = 20
MAX_LINKS = 120
MAX_PACKET = 16 * 1024
RATE_HOST, RATE_GUEST = 600_000, 60_000  # byte al secondo in arrivo
SLOW, STUCK = 24 * 1024, 512 * 1024  # coda in uscita: oltre la prima si saltano i pacchetti che si possono perdere, oltre la seconda si chiude
PING, SILENCE = 5.0, 15.0
TRIES, TRIES_WINDOW = 12, 60.0  # codici sbagliati ammessi da un indirizzo
ROOM_LIFE = 6 * 3600.0

rooms = {}
links = 0
wrong = {}  # indirizzo -> orari dei codici sbagliati, solo in memoria


class Bye(Exception):
    pass


class Link:
    """Un telefono collegato."""

    def __init__(self, reader, writer):
        self.r, self.w = reader, writer
        self.id, self.room = 0, None
        self.heard = self.since = time.monotonic()
        self.got = 0

    def frame(self, op, data):
        if self.w.is_closing():
            return
        n = len(data)
        head = bytes([0x80 | op, n]) if n < 126 else struct.pack('>BBH', 0x80 | op, 126, n)
        self.w.write(head + data)
        if self.w.transport.get_write_buffer_size() > STUCK:
            self.w.transport.abort()

    def text(self, **d):
        self.frame(1, json.dumps(d).encode())

    def binary(self, data, can_drop):
        if not (can_drop and self.w.transport.get_write_buffer_size() > SLOW):
            self.frame(2, data)

    async def read(self):
        """Prossimo messaggio vero: (tipo, dati). Ai ping risponde da solo."""
        while True:
            a, b = await self.r.readexactly(2)
            op, n = a & 15, b & 127
            if a & 0x70 or not a & 0x80 or not b & 0x80 or op not in (1, 2, 8, 9, 10):
                raise Bye
            if n == 126:
                n = struct.unpack('>H', await self.r.readexactly(2))[0]
            elif n == 127:
                raise Bye
            if n > MAX_PACKET or (op > 7 and n > 125):
                raise Bye
            mask = await self.r.readexactly(4)
            data = await self.r.readexactly(n)
            self.heard = time.monotonic()
            self.limit(n + 6)
            if n:
                key = (mask * (n // 4 + 1))[:n]
                data = (int.from_bytes(data, 'big') ^ int.from_bytes(key, 'big')).to_bytes(n, 'big')
            if op == 8:
                raise Bye
            if op == 9:
                self.frame(10, data)
            elif op != 10:
                return op, data

    def limit(self, n):
        now = time.monotonic()
        if now - self.since >= 1.0:
            self.since, self.got = now, 0
        self.got += n
        if self.got > (RATE_HOST if self.id == 1 else RATE_GUEST):
            raise Bye


class Room:
    def __init__(self, code, version, host):
        self.code, self.version, self.born = code, version, time.monotonic()
        self.people = {1: host}
        self.next = 2

    def leave(self, link):
        if self.people.get(link.id) is not link:
            return
        del self.people[link.id]
        if link.id == 1:  # senza chi ospita la stanza non esiste piu'
            rooms.pop(self.code, None)
            for other in self.people.values():
                other.frame(8, b'')
                other.w.close()
            self.people.clear()
        elif 1 in self.people:
            self.people[1].text(uscito=link.id)

    def carry(self, link, data):
        if len(data) < 5:
            raise Bye
        to, can_drop = struct.unpack('<iB', data[:5])
        out = struct.pack('<iB', link.id, can_drop) + data[5:]
        if link.id != 1:  # un ospite parla solo con chi ospita
            self.people[1].binary(out, can_drop)
        elif to > 0:
            if to in self.people and to != 1:
                self.people[to].binary(out, can_drop)
        else:
            for i, other in self.people.items():
                if i != 1 and i != -to:
                    other.binary(out, can_drop)


def too_many(who):
    now = time.monotonic()
    for k in [k for k, v in wrong.items() if now - v[-1] > TRIES_WINDOW]:
        del wrong[k]
    return len([t for t in wrong.get(who, []) if now - t < TRIES_WINDOW]) >= TRIES


def enter(link, data, who):
    """Apre una stanza o entra in quella del codice. False = rifiutato."""
    try:
        d = json.loads(data)
        opening = 'apri' in d
        version = int(d['apri'] if opening else d['v'])
        code = '' if opening else str(d['entra']).upper()
    except (ValueError, KeyError, TypeError, RecursionError):
        raise Bye
    if opening:
        if len(rooms) >= MAX_ROOMS:
            link.text(errore='Il server e\' pieno: riprova piu\' tardi.')
            return False
        while code == '' or code in rooms:
            code = ''.join(secrets.choice(ABC) for _ in range(CODE))
        link.id, link.room = 1, Room(code, version, link)
        rooms[code] = link.room
        link.text(id=1, codice=code)
        return True
    if too_many(who):
        link.text(errore='Troppi codici sbagliati: aspetta un minuto.')
        return False
    room = rooms.get(code)
    if room is None:
        wrong.setdefault(who, []).append(time.monotonic())
        link.text(errore='Nessuna stanza con questo codice.')
        return False
    if room.version != version:
        link.text(errore='Avete versioni diverse del gioco: aggiornate tutti dalla schermata iniziale.')
        return False
    if len(room.people) >= SEATS:
        link.text(errore='La stanza e\' piena.')
        return False
    link.id, link.room = room.next, room
    room.next += 1
    room.people[link.id] = link
    link.text(id=link.id, codice=code)
    room.people[1].text(entrato=link.id)
    return True


async def handshake(reader, writer):
    raw = await reader.readuntil(b'\r\n\r\n')
    lines = raw.decode('latin-1').split('\r\n')
    h = {k.strip().lower(): v.strip() for k, _, v in (x.partition(':') for x in lines[1:])}
    if h.get('upgrade', '').lower() != 'websocket' or 'sec-websocket-key' not in h:
        writer.write(b'HTTP/1.1 200 OK\r\nContent-Type: text/plain\r\nContent-Length: 9\r\nConnection: close\r\n\r\nSgommata\n')
        raise Bye
    key = base64.b64encode(hashlib.sha1((h['sec-websocket-key'] + '258EAFA5-E914-47DA-95CA-C5AB0DC85B11').encode()).digest())
    writer.write(b'HTTP/1.1 101 Switching Protocols\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Accept: ' + key + b'\r\n\r\n')
    return h.get('x-forwarded-for', 'qui').split(',')[-1].strip()[:64]  # l'ultimo lo scrive il tramite, i primi chiunque


async def pulse(link):
    while time.monotonic() - link.heard < SILENCE and not (link.id == 1 and time.monotonic() - link.room.born > ROOM_LIFE):
        await asyncio.sleep(PING)
        link.frame(9, b'')
    link.w.transport.abort()


async def serve(reader, writer):
    global links
    if links >= MAX_LINKS:
        writer.close()
        return
    links += 1
    link, beat = Link(reader, writer), None
    try:
        async with asyncio.timeout(8):
            who = await handshake(reader, writer)
            op, data = await link.read()
        if op != 1 or len(data) > 200:
            raise Bye
        if enter(link, data, who):
            beat = asyncio.create_task(pulse(link))
            while True:
                op, data = await link.read()
                if op != 2 or link.id not in link.room.people:
                    raise Bye
                link.room.carry(link, data)
        else:
            async with asyncio.timeout(3):  # chiude chi ha chiamato, dopo aver letto il perche': chiudendo subito lo perderebbe
                await link.read()
    except (Bye, asyncio.IncompleteReadError, asyncio.LimitOverrunError, TimeoutError, OSError):
        pass
    finally:
        links -= 1
        if beat:
            beat.cancel()
        if link.room:
            link.room.leave(link)
        writer.close()


async def main():
    port = int(sys.argv[1]) if len(sys.argv) > 1 else 41240
    server = await asyncio.start_server(serve, '127.0.0.1', port, limit=MAX_PACKET + 1024)
    print('Stanze online in ascolto su 127.0.0.1:%d' % port, flush=True)
    async with server:
        await server.serve_forever()


if __name__ == '__main__':
    try:
        asyncio.run(main())
    except KeyboardInterrupt:
        pass

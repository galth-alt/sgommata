"""Server delle stanze online: fa incontrare i telefoni e passa i pacchetti fra chi ospita e i suoi amici. Uso: python3 server/stanze.py [porta] [secondi di attesa]
Ascolta solo su questo computer (127.0.0.1): su Internet lo porta un tramite cifrato, per esempio Tailscale Funnel.
Non conosce le regole del gioco, non scrive file e non conserva nomi, messaggi o indirizzi. Solo libreria standard.

Messaggi (WebSocket). Il primo e' testo JSON: {"apri": versione, "chiave": "segreto"}, {"entra": "CODICE", "v": versione} oppure {"riprendi": "CODICE", "chiave": "segreto"}.
Risposte in testo: {"id": n, "codice": "..."}, {"errore": "..."}, {"attesa": true, "codice": "..."}, a chi ospita {"entrato": id} e {"uscito": id}.
Se chi ospita sparisce senza salutare (gioco ridotto a icona, rete persa) la stanza resta da parte per HOLD secondi: la riprende solo chi ha la chiave.
Gli ospiti vengono scollegati e rientrano da soli con lo stesso codice; chi entra intanto aspetta ("attesa") e riceve il suo id quando chi ospita torna.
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
HOLD = 600.0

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
        self.bye = False  # ha salutato: esce apposta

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
                self.bye = True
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
    def __init__(self, code, version, host, key):
        self.code, self.version, self.born, self.key = code, version, time.monotonic(), key
        self.away = 0.0  # da quando manca chi ospita
        self.waiting = []  # chi e' arrivato mentre manca chi ospita
        self.people = {1: host}
        self.next = 2

    def leave(self, link):
        if link in self.waiting:
            self.waiting.remove(link)
        if self.people.get(link.id) is not link:
            return
        if link.id == 1:
            self.host_gone(self.key and not link.bye and time.monotonic() - self.born < ROOM_LIFE)
            return
        del self.people[link.id]
        if 1 in self.people:
            self.people[1].text(uscito=link.id)

    def host_gone(self, keep):
        del self.people[1]
        self.dismiss('' if keep else 'La stanza e\' stata chiusa.')
        if keep:
            self.away = time.monotonic()
            asyncio.get_running_loop().call_later(HOLD, self.expire, self.away)
        else:
            rooms.pop(self.code, None)

    def dismiss(self, why):
        for other in [*self.people.values(), *self.waiting]:
            if why:
                other.text(errore=why)
            other.frame(8, b'')
            other.w.close()
        self.people.clear()
        self.waiting.clear()

    def expire(self, away):
        if self.away == away and 1 not in self.people and rooms.get(self.code) is self:
            rooms.pop(self.code)
            self.dismiss('Chi ospita non e\' tornato: la stanza e\' stata chiusa.')

    def admit(self, link):
        link.id = self.next
        self.next += 1
        self.people[link.id] = link
        link.text(id=link.id, codice=self.code)
        self.people[1].text(entrato=link.id)

    def resume(self, link):
        old = self.people.get(1)
        if old:  # il vecchio collegamento e' morto, ma il server non se n'era ancora accorto
            self.host_gone(True)
            old.w.transport.abort()
        link.id, link.room = 1, self
        self.people[1] = link
        link.text(id=1, codice=self.code, tiene=True)
        waiting, self.waiting = self.waiting, []
        for other in waiting:
            self.admit(other)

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
        opening, back = 'apri' in d, 'riprendi' in d
        version = 0 if back else int(d['apri'] if opening else d['v'])
        code = '' if opening else str(d['riprendi' if back else 'entra']).upper()
        key = str(d.get('chiave', '')) if opening or back else ''
    except (ValueError, KeyError, TypeError, RecursionError):
        raise Bye
    if back:
        room = rooms.get(code)
        if room is None or not room.key or not secrets.compare_digest(room.key.encode(), key.encode()):
            link.text(errore='La stanza non c\'e\' piu\'.')
            return False
        room.resume(link)
        return True
    if opening:
        if len(rooms) >= MAX_ROOMS:  # prima si rinuncia alla stanza abbandonata da piu' tempo, se nessuno la aspetta
            empty = [r for r in rooms.values() if 1 not in r.people and not r.waiting]
            if empty:
                rooms.pop(min(empty, key=lambda r: r.away).code)
        if len(rooms) >= MAX_ROOMS:
            link.text(errore='Il server e\' pieno: riprova piu\' tardi.')
            return False
        while code == '' or code in rooms:
            code = ''.join(secrets.choice(ABC) for _ in range(CODE))
        link.id, link.room = 1, Room(code, version, link, key if len(key) >= 16 else '')
        rooms[code] = link.room
        link.text(id=1, codice=code, tiene=bool(link.room.key))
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
    if len(room.people) + len(room.waiting) >= (SEATS if 1 in room.people else SEATS - 1):
        link.text(errore='La stanza e\' piena.')
        return False
    link.room = room
    if 1 in room.people:
        room.admit(link)
    else:
        room.waiting.append(link)
        link.text(attesa=True, codice=code)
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
                if op != 2 or link.room.people.get(link.id) is not link:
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
    global HOLD
    port = int(sys.argv[1]) if len(sys.argv) > 1 else 41240
    HOLD = float(sys.argv[2]) if len(sys.argv) > 2 else HOLD
    server = await asyncio.start_server(serve, '127.0.0.1', port, limit=MAX_PACKET + 1024)
    print('Stanze online in ascolto su 127.0.0.1:%d' % port, flush=True)
    async with server:
        await server.serve_forever()


if __name__ == '__main__':
    try:
        asyncio.run(main())
    except KeyboardInterrupt:
        pass

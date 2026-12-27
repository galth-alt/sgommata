"""Prova del server delle stanze con ospiti maleducati: codici sbagliati, pacchetti rotti, troppi dati. Uso: python3 tests/test_stanze.py porta (server acceso con 4 secondi di attesa)"""
import base64, json, os, socket, struct, sys, time
PORT = int(sys.argv[1]); bad = 0


def check(ok, what):
    global bad
    bad += not ok
    print(('ok       ' if ok else 'FALLITA  ') + what)


class C:
    def __init__(self, first=None, who='1.1.1.1'):
        self.s = socket.create_connection(('127.0.0.1', PORT), 5); self.s.settimeout(3); self.b = b''
        self.s.sendall(('GET / HTTP/1.1\r\nHost: x\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nX-Forwarded-For: %s\r\nSec-WebSocket-Version: 13\r\nSec-WebSocket-Key: %s\r\n\r\n' % (who, base64.b64encode(os.urandom(16)).decode())).encode())
        while b'\r\n\r\n' not in self.b: self.b += self.s.recv(4096)
        self.b = self.b.split(b'\r\n\r\n', 1)[1]
        if first is not None: self.send(json.dumps(first).encode(), 1)

    def send(self, data, op=2, mask=True):
        n = len(data); m = os.urandom(4)
        h = bytes([0x80 | op]) + (bytes([n | 128 * mask]) if n < 126 else struct.pack('>BH', 126 | 128 * mask, n) if n < 65536 else struct.pack('>BQ', 127 | 128 * mask, n))
        self.s.sendall(h + (m + bytes(c ^ m[i & 3] for i, c in enumerate(data)) if mask else data))

    def take(self, n):
        while len(self.b) < n:
            x = self.s.recv(65536)
            if not x: raise ConnectionError
            self.b += x
        r, self.b = self.b[:n], self.b[n:]
        return r

    def get(self):
        """Prossimo messaggio, None se il server ha chiuso, '' se non arriva niente."""
        try:
            while True:
                a, n = self.take(2)
                if n == 126: n = struct.unpack('>H', self.take(2))[0]
                d = self.take(n)
                if a & 15 == 8: return None
                if a & 15 == 1: return json.loads(d)
                if a & 15 == 2: return d
        except TimeoutError: return ''
        except (ConnectionError, OSError): return None


def pack(to, data, drop=0): return struct.pack('<iB', to, drop) + data


host = C({'apri': 1000}); m = host.get(); code = m['codice']
check(m['id'] == 1 and len(code) == 5, 'stanza aperta')
a = C({'entra': code.lower(), 'v': 1000}); ma = a.get(); ea = host.get()
b = C({'entra': code, 'v': 1000}); mb = b.get(); host.get()
check(ma['id'] == 2 and mb['id'] == 3 and ea == {'entrato': 2}, 'due ospiti, numeri diversi')
host.send(pack(0, b'tutti')); check(a.get() == pack(1, b'tutti') and b.get() == pack(1, b'tutti'), 'a tutti')
host.send(pack(-2, b'altri')); check(b.get() == pack(1, b'altri') and a.get() == '', 'a tutti tranne uno')
a.send(pack(3, b'spia')); check(host.get() == pack(2, b'spia') and b.get() == '', "un ospite raggiunge solo chi ospita, e il mittente lo scrive il server")
host.send(pack(2, bytes(9000))); check(a.get() == pack(1, bytes(9000)), 'pacchetto grande')
check(C({'entra': code, 'v': 999}).get()['errore'].startswith('Avete versioni'), 'versione diversa rifiutata')
full = [C({'entra': code, 'v': 1000}) for _ in range(5)]
check(all(x.get().get('id') for x in full) and 'piena' in C({'entra': code, 'v': 1000}).get()['errore'], 'nono giocatore rifiutato')
check('Troppi' in [C({'entra': 'ZZZZZ', 'v': 1}, '9.9.9.9').get() for _ in range(13)][-1]['errore'], 'chi prova codici a caso viene fermato')
check('id' not in C({'entra': 'ZZZZZ', 'v': 1}, '9.9.9.9, 8.8.8.8').get() and 'Nessuna' in C({'entra': 'ZZZZZ', 'v': 1}, '9.9.9.9, 8.8.8.8').get()['errore'], "conta l'indirizzo scritto dal tramite")
for what, data, op, mask in [('testo che non e\' JSON', b'ciao', 1, True), ('JSON sbagliato', b'[1,2]', 1, True), ('JSON annidato', b'[' * 190, 1, True), ('binario per primo', pack(0, b'x'), 2, True), ('senza maschera', b'{"apri":1}', 1, False), ('enorme', bytes(70000), 1, True), ('tipo sconosciuto', b'x', 5, True)]:
    x = C()
    try: x.send(data, op, mask)
    except OSError: pass
    check(x.get() is None, 'chiuso: ' + what)
a.send(b'abc'); check(a.get() is None, 'ospite con pacchetto rotto: chiuso')
try:
    for _ in range(40): b.send(pack(1, bytes(4000)))
except OSError: pass
time.sleep(.3); check(any(b.get() is None for _ in range(3)), 'ospite che manda troppi dati: chiuso')
s = socket.create_connection(('127.0.0.1', PORT), 5); s.sendall(b'GET / HTTP/1.1\r\nHost: x\r\n\r\n'); check(b'Sgommata' in s.recv(500), 'pagina normale')
s = socket.create_connection(('127.0.0.1', PORT), 5); s.settimeout(12); t = time.time()
try: r = s.recv(10)
except OSError: r = b''
check(r == b'' and time.time() - t < 11, 'chi si collega e tace viene chiuso')
last = full[0]; host.s.close(); time.sleep(.3); check(last.get() == {'errore': "La stanza e' stata chiusa."} and last.get() is None and 'Nessuna' in C({'entra': code, 'v': 1000}).get()['errore'], "se chi ospita esce la stanza sparisce")
K = 'k' * 32
h = C({'apri': 5, 'chiave': K}); m = h.get(); code = m['codice']; g = C({'entra': code, 'v': 5}); g.get(); h.get()
h.s.close(); check(m['tiene'] and g.get() is None, 'chi ospita sparisce: ospiti scollegati, stanza da parte')
g = C({'entra': code, 'v': 5}); check(g.get() == {'attesa': True, 'codice': code}, 'chi entra intanto aspetta')
check('errore' in C({'riprendi': code, 'chiave': 'x' * 32}).get() and 'errore' in C({'riprendi': code}).get(), 'senza la chiave giusta la stanza non si riprende')
h = C({'riprendi': code, 'chiave': K}); r = h.get(); e = h.get(); i = g.get()
check(r == {'id': 1, 'codice': code, 'tiene': True} and e == {'entrato': i['id']} and i['id'] == 3, 'ripresa: stesso codice, chi aspettava entra')
g.send(pack(1, b'ciao')); check(h.get() == pack(3, b'ciao'), 'dopo la ripresa i pacchetti passano')
h2 = C({'riprendi': code, 'chiave': K}); check(h2.get().get('id') == 1 and h.get() is None, 'ripresa prima che il server si accorga della caduta')
h2.send(b'', 8); time.sleep(.3); check('Nessuna' in C({'entra': code, 'v': 5}, '5.5.5.5').get()['errore'], 'chi ospita esce apposta: chiusa subito')
h = C({'apri': 5, 'chiave': K}); code = h.get()['codice']; h.s.close(); time.sleep(.3); g = C({'entra': code, 'v': 5}); g.get(); time.sleep(4.5)
check('non e\' tornato' in g.get()['errore'] and 'errore' in C({'riprendi': code, 'chiave': K}).get(), 'chi ospita non torna: la stanza scade')
h = C({'apri': 5, 'chiave': 'corta'}); m = h.get(); h.s.close(); time.sleep(.3); check(not m['tiene'] and 'Nessuna' in C({'entra': m['codice'], 'v': 5}, '5.5.5.5').get()['errore'], 'chiave troppo corta: niente attesa')
open_ = [C({'apri': 1}, '7.7.7.7') for _ in range(21)]; got = [x.get() for x in open_]
check(all('codice' in g for g in got[:20]) and 'pieno' in got[20]['errore'], 'al massimo venti stanze')
sys.exit(bad > 0)

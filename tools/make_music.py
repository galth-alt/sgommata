"""Compone e sintetizza le musiche in audio/musica_*.ogg: una per pista e una ('menu') per i menu, 2-3 minuti l'una, in ciclo perfetto. Uso: python3 tools/make_music.py [brano...]
Servono numpy e ffmpeg (FFMPEG=percorso, se non e' quello di sistema). Melodie, accordi e ritmi sono originali, scritti per il gioco; nessun campione di terzi.
Ogni brano dice la sua strofa e il suo ritornello (4 battute l'una); la forma e' la stessa per tutti: intro, strofa, crescendo, ritornello, ponte, assolo, crescendo, ritornello un tono sopra."""
import os, pathlib, random, subprocess, sys, wave
import numpy as np
R = 32000; TAU = np.pi * 2; OUT = pathlib.Path(__file__).resolve().parent.parent / 'audio'; FFMPEG = os.environ.get('FFMPEG', 'ffmpeg')
SCALE = {'maggiore': (0, 2, 4, 5, 7, 9, 11), 'minore': (0, 2, 3, 5, 7, 8, 10), 'dorica': (0, 2, 3, 5, 7, 9, 10), 'frigia': (0, 1, 3, 5, 7, 8, 10), 'misolidia': (0, 2, 4, 5, 7, 9, 10), 'gitana': (0, 1, 4, 5, 7, 8, 10)}
# melodie: grado della scala:durata in sedicesimi, - = pausa, | = fine battuta
# acc: giro di accordi preferito per [strofa, ritornello, ponte]; se una nota lo smentisce, vince la nota
SONGS = {
 'sole': dict(bpm=124, root=67, scale='misolidia', beat='disco', bass='salti', comp='clavinet', arp='pizzico', lead='ottoni', chorus='ottoni', swing=.1, duck=.25, acc=[[0, 0, 3, 6], [3, 4, 5, 4], [5, 3, 0, 4]],
  a='4:2 -:1 4:1 5:2 4:2 2:2 0:2 -:4 | 4:2 -:1 4:1 5:2 7:2 8:2 7:2 -:4 | 9:3 8:3 7:2 5:2 4:2 5:4 | 4:3 2:3 1:2 0:4 -:4', b='7:3 7:3 9:2 8:4 7:2 5:2 | 7:3 7:3 9:2 11:6 -:2 | 10:3 9:3 8:2 9:4 7:2 5:2 | 7:6 8:2 9:6 -:2'),
 'mare': dict(bpm=168, root=69, scale='maggiore', beat='surf', bass='ottavi', comp='organo', arp='chitarra', lead='chitarra', chorus='chitarra', swing=0, duck=.1, acc=[[0, 3, 4, 4], [3, 0, 1, 4], [5, 3, 0, 4]],
  a='0:2 2:2 4:4 5:2 4:2 2:4 | 5:2 7:2 9:4 7:4 5:4 | 4:2 5:2 7:4 8:2 7:2 5:4 | 4:4 6:4 7:6 -:2', b='9:4 9:2 8:2 7:4 4:4 | 7:4 7:2 5:2 4:4 2:4 | 5:4 5:2 7:2 9:4 11:4 | 8:4 9:4 8:4 6:4'),
 'giungla': dict(bpm=130, root=62, scale='dorica', beat='tribale', bass='rimbalzo', comp='marimba', arp='marimba', lead='flauto', chorus='ottoni', swing=.05, duck=.25, acc=[[0, 0, 3, 0], [0, 6, 3, 0], [2, 6, 3, 4]],
  a='0:2 0:1 -:1 4:2 3:2 2:2 3:2 0:4 | 0:2 0:1 -:1 6:2 5:2 4:2 2:2 4:4 | 7:2 7:1 -:1 6:2 4:2 5:2 3:2 4:4 | 2:3 3:3 2:2 0:4 -:4', b='7:6 8:2 9:6 7:2 | 8:6 6:2 4:6 -:2 | 7:3 8:3 9:2 11:4 9:4 | 8:3 9:3 8:2 7:6 -:2'),
 'neve': dict(bpm=150, root=65, scale='maggiore', beat='corsa', bass='ottavi', comp='archi', arp='campana', lead='campana', chorus='coro_sega', swing=0, duck=.3, acc=[[0, 3, 0, 4], [0, 1, 3, 4], [5, 2, 3, 4]],
  a='4:2 7:2 9:2 7:2 8:2 7:2 5:4 | 3:2 5:2 7:2 5:2 6:2 5:2 4:4 | 4:2 7:2 9:2 11:2 10:2 9:2 8:4 | 7:2 8:2 9:2 8:2 7:4 -:4', b='11:6 9:2 7:4 9:4 | 10:6 9:2 8:8 | 9:6 7:2 5:4 7:4 | 8:4 9:4 8:4 6:4'),
 'lava': dict(bpm=160, root=64, scale='frigia', beat='metal', bass='sedicesimi', comp='distorta', arp='', lead='chitarra_solista', chorus='chitarra_solista', swing=0, duck=0, acc=[[0, 0, 5, 0], [0, 5, 2, 1], [5, 6, 0, 1]],
  a='0:2 0:2 1:2 0:2 4:3 3:3 1:2 | 0:2 0:2 1:2 0:2 6:3 5:3 4:2 | 7:2 7:2 8:2 7:2 5:3 4:3 3:2 | 4:3 3:3 1:2 0:6 -:2', b='7:4 8:4 9:6 8:2 | 7:3 5:3 4:2 5:8 | 9:4 10:4 11:6 10:2 | 8:3 10:3 8:2 7:8'),
 'deserto': dict(bpm=144, root=69, scale='minore', beat='treno', bass='galoppo', comp='pennata', arp='chitarra', lead='chitarra', chorus='tromba', swing=0, duck=.1, acc=[[0, 3, 0, 4], [0, 4, 5, 4], [5, 2, 6, 4]],
  a='0:3 2:1 4:4 4:2 5:2 4:4 | 3:3 4:1 5:4 4:2 3:2 2:4 | 0:3 2:1 4:4 7:2 6:2 4:4 | 5:3 4:1 3:2 1:2 0:6 -:2', b='7:6 9:2 8:3 7:3 6:2 | 7:8 4:6 -:2 | 5:6 7:2 6:3 5:3 4:2 | 4:3 6:3 8:2 7:6 -:2'),
 'neon': dict(bpm=128, root=65, scale='minore', beat='cassa', bass='controtempo', comp='pompa', arp='quadra', lead='sega', chorus='coro_sega', swing=0, duck=.6, acc=[[0, 0, 5, 6], [0, 5, 2, 6], [3, 5, 0, 6]],
  a='0:3 0:3 2:2 4:3 2:3 3:2 | 0:3 0:3 2:2 6:3 4:3 5:2 | 7:3 6:3 4:2 5:3 4:3 2:2 | 3:3 2:3 1:2 2:4 -:4', b='4:3 7:3 9:2 8:3 7:3 6:2 | 4:3 7:3 9:2 11:6 -:2 | 10:3 9:3 7:2 8:3 7:3 5:2 | 6:3 7:3 8:2 7:6 -:2'),
 'gran_premio': dict(bpm=156, root=62, scale='maggiore', beat='rock', bass='ottavi', comp='distorta', arp='quadra', lead='sega', chorus='chitarra_solista', swing=0, duck=.15, acc=[[0, 3, 0, 4], [0, 3, 5, 4], [5, 3, 1, 4]],
  a='4:2 4:2 5:2 7:2 -:2 7:2 5:2 4:2 | 5:2 5:2 7:2 8:2 -:2 8:2 7:2 5:2 | 4:2 4:2 5:2 7:2 -:2 9:2 8:2 7:2 | 8:4 7:2 6:2 8:6 -:2', b='9:3 8:3 7:2 9:3 11:5 | 10:3 9:3 8:2 7:6 -:2 | 5:3 7:3 9:2 10:3 9:5 | 8:3 7:3 8:2 11:6 -:2'),
 'aurora': dict(bpm=138, root=59, scale='minore', beat='cassa', bass='controtempo', comp='tappeto', arp='pizzico', lead='vetro', chorus='coro_sega', swing=0, duck=.65, acc=[[0, 6, 5, 6], [0, 6, 5, 6], [5, 2, 6, 0]],
  a='4:6 2:2 3:4 4:4 | 6:6 5:2 4:8 | 5:6 3:2 4:4 5:4 | 6:4 4:4 1:6 -:2', b='7:3 8:3 9:2 9:4 8:2 7:2 | 6:3 7:3 8:2 8:4 6:2 4:2 | 5:3 7:3 9:2 11:4 9:4 | 8:3 9:3 8:2 6:6 -:2'),
 'riviera': dict(bpm=134, root=60, scale='maggiore', beat='samba', bass='samba', comp='piano', arp='marimba', lead='tromba', chorus='ottoni', swing=.04, duck=.15, acc=[[0, 1, 4, 0], [0, 3, 1, 4], [5, 1, 3, 4]],
  a='4:3 5:1 4:2 2:2 -:2 0:2 2:2 4:2 | 5:3 7:1 5:2 3:2 -:2 1:2 3:2 5:2 | 6:3 7:1 8:2 7:2 5:2 4:2 3:2 1:2 | 2:3 4:3 1:2 0:4 -:4', b='7:2 -:2 7:2 8:2 9:4 7:4 | 10:2 -:2 9:2 8:2 7:4 5:4 | 8:2 -:2 8:2 9:2 10:4 8:4 | 9:3 8:3 6:2 7:6 -:2'),
 'tempio': dict(bpm=172, root=60, scale='gitana', beat='spezzata', bass='onda', comp='coro', arp='marimba', lead='flauto', chorus='chitarra_solista', swing=0, duck=.35, acc=[[0, 0, 1, 0], [0, 1, 3, 0], [5, 3, 1, 0]],
  a='0:2 1:2 2:4 1:2 0:2 -:4 | 2:2 3:2 4:4 3:2 2:2 1:4 | 4:2 5:2 6:4 5:2 4:2 3:4 | 2:3 1:3 2:2 0:6 -:2', b='7:4 8:2 7:2 4:4 5:4 | 6:4 5:2 4:2 2:8 | 7:4 8:2 9:2 8:4 7:4 | 5:3 4:3 1:2 0:6 -:2'),
 'metropoli': dict(bpm=140, root=64, scale='minore', beat='elettro', bass='rimbalzo', comp='pompa', arp='pizzico', lead='pizzico', chorus='coro_sega', swing=0, duck=.5, acc=[[0, 6, 5, 0], [5, 6, 0, 2], [3, 5, 6, 0]],
  a='7:2 6:2 4:2 3:2 4:4 -:4 | 6:2 4:2 3:2 2:2 3:4 -:4 | 4:2 6:2 7:2 9:2 7:4 6:4 | 4:3 3:3 2:2 0:4 -:4', b='9:3 10:3 11:2 10:2 9:2 7:4 | 9:3 7:3 6:2 7:6 -:2 | 6:3 7:3 9:2 10:2 9:2 7:4 | 6:3 4:3 6:2 7:6 -:2'),
 'menu': dict(bpm=106, root=65, scale='maggiore', beat='disco', bass='rimbalzo', comp='piano', arp='marimba', lead='marimba', chorus='flauto', swing=.12, duck=.15, acc=[[0, 5, 3, 4], [3, 4, 2, 5], [5, 3, 1, 4]],
  a='4:3 2:1 4:2 7:2 -:2 5:2 4:4 | 5:3 4:1 2:2 0:2 -:2 2:2 4:4 | 3:3 5:1 7:2 5:2 -:2 3:2 5:4 | 6:3 4:1 6:2 8:2 7:4 -:4', b='7:4 9:2 10:2 9:4 7:4 | 8:4 6:2 8:2 11:6 -:2 | 9:4 7:2 9:2 8:4 6:4 | 7:3 9:3 8:2 7:6 -:2'),
}
# sedici passi per battuta: x forte, o piano; per ogni ritmo la strofa e il ritornello
BEATS = {
 'disco': (dict(cassa='x...x...x...x..o', rullante='....x..o....x...', piatto='x.oxx.oxx.oxx.ox', aperto='..x...x...x...x.'), dict(cassa='x...x...x...x.x.', rullante='....x..o.o..x..o', mano='....x.......x...', piatto='xoxoxoxoxoxoxoxo', aperto='..x...x...x...x.', scossa='xoxoxoxoxoxoxoxo')),
 'surf': (dict(cassa='x.....x.x.....x.', rullante='....x.x.....x...', piatto='x.x.x.x.x.x.x.x.'), dict(cassa='x...x.x.x...x.x.', rullante='....x.x.....x.xo', aperto='x...x...x...x...', scossa='xoxoxoxoxoxoxoxo')),
 'tribale': (dict(cassa='x..x..x...x.x...', basso='x..o..x.....x.o.', medio='..x..x....x..x..', alto='.......x.x.....x', scossa='xoxoxoxoxoxoxoxo'), dict(cassa='x...x...x...x...', mano='....x.......x..o', basso='x..o..x...x.x.o.', medio='..x..x....x..x..', alto='.x.....x.x...x.x', aperto='..x...x...x...x.', scossa='xoxoxoxoxoxoxoxo')),
 'corsa': (dict(cassa='x...x...x...x...', rullante='..o.x..o..o.x..o', piatto='x.xxx.xxx.xxx.xx'), dict(cassa='x..xx...x..xx.x.', rullante='....x.......x..o', mano='....x.......x...', aperto='..x...x...x...x.', piatto='xoxoxoxoxoxoxoxo')),
 'metal': (dict(cassa='x.xxx.xxx.xxx.xx', rullante='....x.......x...', piatto='x...x...x...x...'), dict(cassa='xxxxxxxxxxxxxxxx', rullante='....x.......x.oo', aperto='x...x...x...x...')),
 'treno': (dict(cassa='x...x...x...x...', rullante='o.oxo.oxo.oxo.xx', scossa='..x...x...x...x.'), dict(cassa='x..xx...x..xx...', rullante='o.oxx.oxo.oxx.xx', mano='....x.......x...', aperto='..x...x...x...x.')),
 'cassa': (dict(cassa='x...x...x...x...', mano='....x.......x...', piatto='..x...x...x...xo'), dict(cassa='x...x...x...x...', mano='....x.......x...', rullante='....x.......x..o', aperto='..x...x...x...x.', piatto='xoxoxoxoxoxoxoxo')),
 'rock': (dict(cassa='x.....x.x.x.....', rullante='....x.......x...', piatto='x.x.x.x.x.x.x.x.'), dict(cassa='x..x..x.x.x...x.', rullante='....x.......x.oo', aperto='x...x...x...x...', scossa='xoxoxoxoxoxoxoxo')),
 'samba': (dict(cassa='x..xx..xx..xx..x', legno='x..x..x...x.x...', scossa='xooxxooxxooxxoox', rullante='o..o..o.x.o..o.x'), dict(cassa='x..xx..xx..xx..x', rullante='x.oxx.oxx.oxx.xx', mano='....x.......x...', legno='x..x..x...x.x...', scossa='xooxxooxxooxxoox', aperto='..x...x...x...x.')),
 'spezzata': (dict(cassa='x.........x.....', rullante='....x..o.o..x..o', piatto='x.xxx.xxx.xxx.xx'), dict(cassa='x..o......x..x..', rullante='....x..o.o..x.oo', mano='....x.......x...', aperto='......x.......x.', scossa='xoxoxoxoxoxoxoxo')),
 'elettro': (dict(cassa='x..x..x...x.....', mano='....x.......x...', piatto='x.xxx.xoxxxxx.xo'), dict(cassa='x..x..x.x.x..x..', mano='....x.......x..x', rullante='....x.......x...', aperto='..x...x...x...x.', piatto='xoxoxxxoxoxoxxxx')),
}
BASS = {'salti': [(0, 0, 2), (3, 0, 1), (5, 7, 1), (6, 12, 2), (10, 0, 2), (12, 10, 1), (14, 7, 2)], 'ottavi': [(i * 2, (0, 0, 0, 0, 0, 0, 7, 12)[i], 2) for i in range(8)], 'rimbalzo': [(0, 0, 3), (3, 12, 1), (6, 0, 2), (8, 0, 2), (11, 7, 2), (14, 12, 2)], 'galoppo': [(q * 4 + a, 0 if q < 3 else 7, b) for q in range(4) for a, b in ((0, 2), (2, 1), (3, 1))],
        'sedicesimi': [(i, 0, 1) for i in range(16)], 'controtempo': [(q * 4 + a, (0, 12)[a == 3], 1) for q in range(4) for a in (1, 2, 3)], 'onda': [(0, 0, 6), (6, 0, 4), (10, 7, 3), (13, 12, 3)], 'samba': [(0, 0, 3), (3, 7, 1), (4, 7, 3), (7, 0, 1), (8, 0, 3), (11, 7, 1), (12, 12, 3), (15, 7, 1)]}
COMP = {'clavinet': [(2, 1), (5, 1), (7, 1), (10, 1), (13, 1), (15, 1)], 'organo': [(2, 1), (6, 1), (10, 1), (14, 1)], 'marimba': [(0, 1), (3, 1), (6, 1), (8, 1), (11, 1), (14, 1)], 'archi': [(0, 16)], 'distorta': [(0, 3), (3, 3), (6, 2), (8, 3), (11, 3), (14, 2)], 'pennata': [(0, 2), (2, 1), (3, 1), (4, 2), (6, 1), (7, 1), (8, 2), (10, 1), (11, 1), (12, 2), (14, 1), (15, 1)],
        'pompa': [(2, 2), (6, 2), (10, 2), (14, 2)], 'tappeto': [(0, 16)], 'piano': [(0, 2), (3, 1), (6, 2), (10, 1), (12, 2), (15, 1)], 'coro': [(0, 16)]}
END = ['6:3 7:3 8:2 7:8', '8:2 7:2 6:2 4:2 7:8', '4:2 6:2 7:2 9:2 7:8', '9:3 8:3 6:2 7:8']  # chiusura delle frasi, un'ottava sopra il centro

# ---------------------------------------------------------------- suoni
noise = np.random.default_rng(7)
def filt(x, lo=0., hi=1e9, slope=2):
    """Passa la banda lo-hi. Lavora sullo spettro intero: niente cicli, quindi veloce anche in Python."""
    n = x.shape[-1]; f = np.fft.rfftfreq(n, 1 / R); h = 1 / np.sqrt(1 + (f / hi) ** (2 * slope))
    if lo: h = h * np.sqrt((f / lo) ** (2 * slope) / (1 + (f / lo) ** (2 * slope)))
    return np.fft.irfft(np.fft.rfft(x) * h, n)
def time(d): return np.arange(int(d * R)) / R
def env(t, att, dec, sus=0., rel=.03):
    """Attacco, poi si scende verso sus; in coda si chiude senza schiocco."""
    n = len(t); e = np.minimum(1, t / att) * (sus + (1 - sus) * np.exp(-dec * t)); k = min(n, max(2, int(rel * R))); e[-k:] *= np.linspace(1, 0, k); return e
def saw(f, t, ph=0.):
    """Dente di sega senza i fischi metallici delle note alte (polyBLEP). f puo' variare nel tempo."""
    f = np.broadcast_to(f, t.shape); p = (ph + np.cumsum(f) / R) % 1; d = f / R; v = 2 * p - 1
    a = p < d; q = p[a] / d[a]; v[a] -= q + q - q * q - 1; b = p > 1 - d; q = (p[b] - 1) / d[b]; v[b] -= q * q + q + q + 1; return v
def square(f, t, w=.5): return (saw(f, t) - saw(f, t, w)) * .7
def hz(m): return 440 * 2 ** ((m - 69) / 12)
def vib(m, t, depth=.006): return hz(m) * (1 + depth * np.sin(TAU * 5.7 * t) * np.clip((t - .12) * 6, 0, 1))
def open_(x, t, dark, bright, speed):
    """Filtro che si apre all'attacco e si richiude: due versioni sfumate l'una nell'altra."""
    e = np.exp(-speed * t); return filt(x, 0, bright) * e + filt(x, 0, dark) * (1 - e)
def wide(m, t, spread=.012, n=5):
    """Tante seghe appena scordate, sparse fra destra e sinistra."""
    l = np.zeros(len(t)); r = np.zeros(len(t))
    for i in range(n):
        x = 2 * i / (n - 1) - 1; s = saw(hz(m) * (1 + spread * x), t, (i * .37) % 1); l += s * (1 - .6 * x); r += s * (1 + .6 * x)
    return np.stack([l, r]) / n
def cabinet(x): return filt(filt(x, 110, 4200, 2), 0, 5200) + filt(x, 700, 2600, 1) * .5

def voice(kind, m, d):
    """Una nota. Restituisce mono (n) o stereo (2, n)."""
    long_ = {'campana': .9, 'marimba': .35, 'pizzico': .4, 'vetro': .5, 'piano': .5}.get(kind, 0); t = time(max(d, long_) + .04); f = hz(m)
    if kind == 'ottoni':
        x = sum(saw(vib(m + o, t, .004) * c, t, .2 * i) for i, (o, c) in enumerate(((0, 1), (0, 1.004), (-12, .998), (0, .9965)))); return np.tanh(open_(x, t, 1500, 5200, 9) * .8) * env(t, .018, 1.2, .7, .05)
    if kind == 'tromba': return np.tanh(open_(saw(vib(m, t, .007), t) + .4 * square(vib(m, t, .007), t, .3), t, 2200, 6000, 6) * 1.1) * env(t, .022, .8, .75, .05)
    if kind == 'chitarra': return np.tanh(open_(square(vib(m, t, .009), t, .22) + .6 * saw(f * 1.003, t), t, 1300, 6500, 7) * 1.5) * env(t, .003, 2.6, .12) * (1 + .18 * np.sin(TAU * 6.4 * t))
    if kind == 'chitarra_solista':
        g = vib(m, t, .009) * (1 - .055 * np.exp(-34 * t)); return cabinet(np.tanh((saw(g, t) + .7 * saw(g * 1.004, t, .4) + .35 * square(g, t, .3)) * 4)) * env(t, .006, .5, .75, .04) * .8
    if kind == 'flauto': return (np.sin(TAU * np.cumsum(vib(m, t, .01)) / R) + .28 * np.sin(TAU * 2 * f * t) + .1 * np.sin(TAU * 3 * f * t) + filt(noise.normal(size=len(t)), f * .8, f * 2.5) * (.12 + .5 * np.exp(-30 * t))) * env(t, .03, .6, .8, .05)
    if kind == 'campana': return (np.sin(TAU * f * t + 1.6 * np.exp(-6 * t) * np.sin(TAU * f * 3.5 * t)) + .4 * np.sin(TAU * f * 2 * t) * np.exp(-3 * t)) * env(t, .002, 3.4, 0, .1)
    if kind == 'marimba': return (np.sin(TAU * f * t) + .35 * np.sin(TAU * f * 3.93 * t) * np.exp(-26 * t) + .15 * np.sin(TAU * f * 9.6 * t) * np.exp(-60 * t)) * env(t, .002, 9, 0, .05)
    if kind == 'pizzico': return np.tanh(open_(saw(f, t) + saw(f * 1.005, t, .5) * .8, t, 700, 7500, 16)) * env(t, .003, 7, 0, .05)
    if kind == 'vetro': return (np.sin(TAU * f * t + .8 * np.sin(TAU * f * 2 * t) * np.exp(-4 * t)) + .3 * filt(saw(f * 1.004, t), 0, 3000)) * env(t, .012, 1.5, .4, .12)
    if kind == 'sega': return np.tanh(open_(saw(vib(m, t), t) + .8 * saw(vib(m, t) * 1.007, t, .5) + .5 * square(f * .5, t), t, 2200, 8000, 6) * 1.2) * env(t, .005, .9, .7)
    if kind == 'quadra': return open_(square(f, t, .3), t, 1200, 6000, 14) * env(t, .002, 9, .1)
    if kind == 'coro_sega': x = wide(m, t, .011, 7) + .5 * wide(m + 12, t, .009, 5); return np.stack([open_(c, t, 4200, 9000, 4) for c in x]) * env(t, .006, .7, .8, .05) * 1.4
    raise KeyError(kind)

def chord(kind, notes, d):
    """Un colpo di accordo."""
    if kind == 'distorta':
        t = time(d + .02); low = notes[0] - 12
        while low > 52: low -= 12
        side = [cabinet(np.tanh(sum(saw(hz(low + o) * c, t, .13 * i) for i, o in enumerate((0, 7, 12))) * 5)) for c in (1.003, .997)]
        return np.stack(side) * env(t, .004, 1.6, .5, .02) * .7
    if kind in ('archi', 'tappeto', 'coro'):
        t = time(d + .12); x = sum(wide(m + o, t, .009) for m in notes for o in ((0, 12) if kind == 'archi' else (0,)))
        if kind == 'coro': x = sum(np.stack([filt(c, a * .85, a * 1.15) for c in x]) * g for a, g in ((620, 2.2), (1080, 1.6), (2600, .8)))
        hi = {'archi': 3600, 'tappeto': 2400, 'coro': 5000}[kind]; return np.stack([filt(c, 180, hi) for c in x]) * env(t, .08, .2, .85, .12) * .6
    if kind == 'pompa':
        t = time(d + .03); x = sum(wide(m, t, .012) for m in notes); return np.stack([open_(c, t, 1400, 6500, 9) for c in x]) * env(t, .004, 3, .5) * .7
    t = time(max(d, .45 if kind == 'piano' else .2) + .03); out = 0
    for i, m in enumerate(notes):
        f = hz(m)
        if kind == 'clavinet': out = out + filt(square(f, t, .16), 250, 5200) * env(t, .002, 14)
        elif kind == 'organo': out = out + sum(np.sin(TAU * f * k * t) * g for k, g in ((.5, .5), (1, 1), (1.5, .4), (2, .7), (3, .35), (4, .3))) * env(t, .004, 1, .9) * .6
        elif kind == 'marimba': out = out + (np.sin(TAU * f * t) + .3 * np.sin(TAU * f * 3.93 * t) * np.exp(-26 * t)) * env(t, .002, 10)
        elif kind == 'pennata': s = open_(saw(f, t) + .6 * square(f, t, .2), t, 1500, 7000, 18) * env(t, .002, 9); out = out + np.concatenate([np.zeros(i * 160), s[:len(s) - i * 160]]) # le corde una dopo l'altra
        elif kind == 'piano': out = out + sum(np.sin(TAU * f * k * (1 + .0004 * k * k) * t) * np.exp(-(2.2 + k * 1.3) * t) / k ** 1.1 for k in range(1, 9)) * env(t, .002, .5, 0, .08)
    return out

def low_note(kind, m, d):
    while m > 45: m -= 12
    while m < 30: m += 12
    t = time(d); f = hz(m); x = saw(f, t) * .8 + square(f * 1.003, t, .4) * .5
    if kind == 'sedicesimi' or kind == 'galoppo': x = open_(x, t, 700, 3500, 20)
    elif kind == 'salti': x = open_(x, t, 500, 5000, 22) + .3 * filt(noise.normal(size=len(t)), 1500, 5000) * np.exp(-120 * t)
    else: x = open_(x, t, 600, 2600, 10)
    return (np.tanh(x * 2.4) * .7 + np.sin(TAU * f * t) * .8) * env(t, .003, 2.2, .45, .015) # il graffio serve ai telefoni, che i bassi veri non li fanno sentire

def sweep(d, f0, f1, k, dec): t = time(d); return np.sin(TAU * (f1 * t + (f0 - f1) * (1 - np.exp(-k * t)) / k)) * env(t, .001, dec)
def hiss(d, dec, lo, hi=14000): t = time(d); return filt(noise.normal(size=len(t)), lo, hi) * env(t, .001, dec)
def pad(*parts):
    o = np.zeros(max(len(p) for p in parts))
    for p in parts: o[:len(p)] += p
    return o
KIT = {'cassa': np.tanh(pad(sweep(.3, 210, 47, 32, 9) * 1.5, hiss(.012, 250, 1500) * .5)), 'rullante': np.tanh(pad(hiss(.22, 17, 900, 9500) * .8, sweep(.13, 300, 185, 25, 20) * .9, hiss(.03, 90, 3000) * .5)), 'mano': pad(*(np.concatenate([np.zeros(int(k * .011 * R)), hiss(.16, 26 if k == 2 else 160, 900, 6500)]) for k in range(3))) * .8,
       'piatto': hiss(.05, 80, 7000) * .7, 'aperto': hiss(.22, 14, 6000) * .6, 'crash': hiss(1.8, 2.6, 3000) * .8, 'basso': sweep(.3, 190, 88, 14, 10), 'medio': sweep(.24, 300, 140, 14, 12), 'alto': sweep(.2, 440, 215, 14, 14), 'legno': sweep(.07, 1250, 880, 40, 50), 'scossa': hiss(.07, 38, 5000) * .6}
LEVEL = {'cassa': 1., 'rullante': .62, 'mano': .5, 'piatto': .2, 'aperto': .22, 'scossa': .16, 'legno': .22, 'basso': .55, 'medio': .45, 'alto': .4}
SIDE = {'piatto': .25, 'aperto': -.25, 'scossa': -.4, 'legno': .45, 'basso': -.35, 'medio': .1, 'alto': .4}  # dove sta ogni tamburo: -1 sinistra, 1 destra

# ---------------------------------------------------------------- composizione
def melody(text):
    """'4:2 -:1 | ...' -> lista di battute, ognuna [(passo, grado o None, durata)]."""
    out = []
    for bar in text.split('|'):
        at = 0; notes = []
        for w in bar.split():
            g, d = w.split(':'); notes.append((at, None if g == '-' else int(g), int(d))); at += int(d)
        assert at == 16, (text, bar, at); out.append(notes)
    return out
def harmony(bars, wish):
    """Per ogni battuta l'accordo che va meglio d'accordo con la melodia; a parita', quello del giro scelto."""
    out = []
    for i, bar in enumerate(bars):
        def fit(c):
            tones = {c % 7, (c + 2) % 7, (c + 4) % 7}
            return sum(d * (1.6 if at % 8 == 0 else 1) * (1 if g % 7 in tones else -.35) for at, g, d in bar if g is not None) + (4.5 if c == wish[i % len(wish)] else 0)
        out.append(max((0, 1, 2, 3, 4, 5, 6), key=fit))
    return out

def compose(name):
    s = SONGS[name]; rng = random.Random(name); sc = SCALE[s['scale']]; step = round(R * 60 / s['bpm'] / 4); fast = s['bpm'] > 148
    a, b = melody(s['a']), melody(s['b']); end = melody(END[rng.randrange(4)])
    A = a + a[:3] + [[(at, g - 7 if s['chorus'] != s['lead'] else g, d) for at, g, d in end[0]]]; B = b + b[:3] + end
    ha, hb, hc = harmony(A, s['acc'][0]), harmony(B, s['acc'][1]), s['acc'][2] * 2
    long_ = [[(0, hc[i] + (7 if hc[i] < 3 else 4), 8), (8, hc[i] + (9 if hc[i] < 3 else 7), 8)] for i in range(8)]  # ponte: note lunghe dell'accordo
    solo = []
    for i in range(8):
        tones = [hb[i] + x for x in (0, 2, 4, 7, 9, 11)]; k = rng.randrange(3); bar = []
        for q in range(0, 16, 2):
            k = max(0, min(5, k + rng.choice((-1, 1, 1, -1, 2)))); bar += [(q, tones[k] + 2, 1), (q + 1, tones[max(0, k - 1)] + 2, 1)] if q in (6, 14) else [(q, tones[k] + 2, 2)]
        solo.append(bar)
    # (nome, battute, melodia, accordi, voce, ritmo 0-2, strati, trasporto)
    form = [('intro', 4, None, ha, '', 1, 'ca', 0), ('strofa', 8, A, ha, s['lead'], 1, 'c', 0), ('strofa', 8, A, ha, s['lead'], 1, 'ca2', 0), ('crescendo', 4, None, hc, '', 3, 'cp', 0), ('ritornello', 8, B, hb, s['chorus'], 2, 'ca', 0), ('ritornello', 8, B, hb, s['chorus'], 2, 'ca2', 0),
            ('strofa', 8, A, ha, s['lead'], 1, 'ca', 0), ('ponte', 8, long_, hc, 'vetro', 0, 'pa', 0), ('assolo', 8, solo, hb, s['chorus'], 2, 'c', 0), ('crescendo', 4, None, hc, '', 3, 'cp', 0), ('ritornello', 8, B, hb, s['chorus'], 2, 'ca2', 2), ('ritornello', 8, B, hb, s['chorus'], 2, 'ca2', 2)]
    if fast: form[6:6] = [('assolo', 8, solo, ha, s['lead'], 1, 'ca', 0)]; form[-2:-2] = [('ponte', 8, long_, hc, 'vetro', 0, 'pa', 0)] if s['bpm'] > 165 else []
    total = sum(f[1] for f in form); N = total * 16 * step; stems = {k: np.zeros((2, N), np.float32) for k in ('batteria', 'basso', 'accordi', 'arpeggio', 'voce', 'effetti')}; kicks = []; cache = {}
    def put(stem, snd, at, g=1., pan=0.):
        i = int((at + (s['swing'] * 2 if at % 2 == 1 else 0)) * step) % N; x = snd if snd.ndim == 2 else np.stack([snd * (1 - pan) , snd * (1 + pan)]); n = x.shape[1]; k = min(n, N - i); M = stems[stem]
        M[:, i:i + k] += x[:, :k] * g
        if k < n: M[:, :n - k] += x[:, k:] * g   # la coda dell'ultima nota suona sull'inizio: cosi' il ciclo non si sente
    def cached(fn, *key):
        if (fn, *key) not in cache: cache[(fn, *key)] = fn(*key)
        return cache[(fn, *key)]
    deg = lambda g, up: s['root'] + up + 12 * (g // 7) + sc[g % 7]
    sec = step / R; pos = 0
    for f, (part, bars, tune, chords, sing, power, layers, up) in enumerate(form):
        put('batteria', KIT['crash'], pos * 16, .34)
        for bar in range(bars):
            at = (pos + bar) * 16; c = chords[bar % 8]; last = bar == bars - 1; root = deg(c, up)
            triad = [m - 12 if m > s['root'] + 9 + up else m for m in (deg(c, up), deg(c + 2, up), deg(c + 4, up))]
            # batteria
            if power in (1, 2):
                for inst, pat in BEATS[s['beat']][power - 1].items():
                    for i, x in enumerate(pat):
                        if x == '.' or (last and i >= 8 and inst not in ('cassa', 'piatto', 'aperto')): continue
                        put('batteria', KIT[inst], at + i, LEVEL[inst] * (1 if x == 'x' else .4) * rng.uniform(.9, 1.05), SIDE.get(inst, 0))
                        if inst == 'cassa' and x == 'x': kicks.append(at + i)
                if last: # rullata verso la sezione dopo
                    for i, inst in enumerate(rng.choice((['alto', 'alto', 'medio', 'medio', 'basso', 'basso', 'rullante', 'rullante'], ['rullante', 'rullante', 'alto', 'rullante', 'medio', 'rullante', 'basso', 'rullante'], ['rullante'] * 8))): put('batteria', KIT[inst], at + 8 + i, .3 + i * .05, SIDE.get(inst, 0))
            elif power == 0: # ponte: solo un battito leggero
                for i in (0, 8): put('batteria', KIT['cassa'], at + i, .7); kicks.append(at + i)
                for i in range(0, 16, 2): put('batteria', KIT['scossa'], at + i, .12 + .06 * (i % 4 == 0), -.3)
                if last:
                    for i in range(8): put('batteria', KIT['rullante'], at + 8 + i, .15 + i * .05)
            else: # crescendo: il rullante raddoppia, poi un vuoto prima del ritornello
                gap = 12 if last else 16
                for i in range(0, gap, (4, 2, 1, 1)[bar % 4]): put('batteria', KIT['rullante'], at + i, .2 + .11 * bar + .01 * i)
                for i in range(0, gap, 4): put('batteria', KIT['cassa'], at + i, .8); kicks.append(at + i)
            quiet = part == 'crescendo' and last
            # basso
            if part != 'ponte' or bar >= 4:
                for i, o, d in BASS[s['bass']]:
                    if quiet and i >= 12: continue
                    put('basso', cached(low_note, s['bass'], root - 24 + o, d * sec * .93), at + i, 1 if power != 0 else .7)
            # accordi
            comp = s['comp']
            for i, d in COMP[comp]:
                if quiet and i + d > 12: d = 12 - i
                if d <= 0: continue
                put('accordi', cached(chord, comp, tuple(triad) if comp != 'distorta' else (root,), d * sec * (.95 if d > 1 else .8)), at + i, (1.15 if part == 'ritornello' else .9) * (1 if i % 8 == 0 else .85))
            if comp == 'distorta' and part in ('ritornello', 'ponte') or 'p' in layers: put('accordi', cached(chord, 'tappeto', tuple(triad), (12 if quiet else 16) * sec), at, .55) # sotto, un tappeto che riempie
            # arpeggio in sedicesimi
            if 'a' in layers and s['arp']:
                seq = triad + [triad[0] + 12, triad[1] + 12, triad[0] + 12, triad[2], triad[1]]
                for i in range(16):
                    if part != 'strofa' or i % 4: put('arpeggio', cached(voice, s['arp'], seq[(i + bar) % 8] + 12, sec * 1.4), at + i, .8 + .2 * (i % 4 == 0), .45 if i % 2 else -.45)
            # melodia
            if tune:
                for i, g, d in tune[bar % 8]:
                    if g is None: continue
                    m = deg(g, up); snd = cached(voice, sing, m, d * sec * .94); put('voce', snd, at + i, 1.)
                    for e, (late, soft) in enumerate(((3, .24), (6, .12))): put('voce', snd, at + i + late, soft, .6 if e % 2 else -.6)   # eco che rimbalza da un lato all'altro
                    if '2' in layers: put('voce', cached(voice, sing if part == 'ritornello' else 'vetro', deg(g - 2, up), d * sec * .92), at + i, .42) # seconda voce, una terza sotto
                    if part == 'ritornello' and up and d >= 4: put('voce', cached(voice, 'vetro', m + 12, d * sec * .9), at + i, .35)
            elif part == 'intro': # l'attacco del ritornello, accennato
                for i, g, d in B[bar]:
                    if g is not None and bar >= 2: put('voce', cached(voice, s['lead'], deg(g, up), d * sec * .9), at + i, .7)
        if part == 'crescendo': # soffio che sale e colpo sul ritornello
            t = time(bars * 16 * sec - 4 * sec); u = t / t[-1]; w = noise.normal(size=len(t)); put('effetti', (filt(w, 500, 2500) * (1 - u) + filt(w, 3000, 12000) * u) * u ** 2 + .25 * np.sin(TAU * np.cumsum(180 + 900 * u ** 2) / R) * u ** 2, pos * 16, .8)
            put('effetti', sweep(1.6, 120, 34, 5, 2.2), (pos + bars) * 16, 1.6)
        pos += bars
    cache.clear()
    # --- missaggio: ogni famiglia portata al suo volume, poi il basso e gli accordi si scansano a ogni colpo di cassa
    duck = np.ones(N, np.float32); k = np.arange(int(.22 * R)) / (.22 * R); dip = 1 - s['duck'] * (1 - k) ** 1.6
    for q in set(kicks): i = q * step % N; n = min(len(dip), N - i); duck[i:i + n] = np.minimum(duck[i:i + n], dip[:n])
    want = {'batteria': .2, 'basso': .15, 'accordi': .1 if s['comp'] != 'distorta' else .13, 'arpeggio': .05, 'voce': .15, 'effetti': .05}; mix = np.zeros((2, N), np.float32); wet = np.zeros((2, N), np.float32)
    for stem, x in stems.items():
        on = np.abs(x).max(0); on = on > on.max() * .02
        if not on.any(): continue
        x *= want[stem] / np.sqrt((x[:, on] ** 2).mean())
        if stem in ('basso', 'accordi', 'arpeggio', 'effetti'): x *= duck
        mix += x; send = {'batteria': .1, 'basso': 0, 'accordi': .25, 'arpeggio': .4, 'voce': .32, 'effetti': .3}[stem]
        if send: wet += x * send
    t = time(1.6); hall = np.stack([filt(noise.normal(size=len(t)), 300, 6000) * np.exp(-4.2 * t) * np.minimum(1, t / .012) for _ in range(2)]); hall /= np.sqrt((hall ** 2).sum(1, keepdims=True))
    for c in range(2): mix[c] += np.fft.irfft(np.fft.rfft(wet[c]) * np.fft.rfft(hall[c], N), N).astype(np.float32) # sala, calcolata in cerchio: anche la coda si richiude
    for c in range(2): mix[c] = filt(mix[c], 38, 15000) + .6 * filt(mix[c], 1800, 7000, 1) + .5 * filt(mix[c], 6000, 15000, 1) - .38 * filt(mix[c], 170, 380, 1) # meno rimbombo, piu' presenza
    ride = np.concatenate([np.full(n * 16 * step, {'intro': .85, 'strofa': .82, 'crescendo': .8, 'ritornello': 1.12, 'ponte': .72, 'assolo': 1.}[p], np.float32) for p, n, *_ in form]); k = R // 8 # il ritornello deve arrivare piu' forte della strofa
    c = np.cumsum(np.concatenate([ride[-k:], ride]), dtype=np.float64); mix *= ((c[k:] - c[:-k]) / k).astype(np.float32)
    mix *= 1 / np.sqrt((mix ** 2).mean()) * .3; mix = np.tanh(mix * 1.15); mix *= .2 / np.sqrt((mix ** 2).mean()); peak = np.abs(mix).max(); mix = np.clip(mix, -.97, .97)
    raw = (mix.T * 32767).astype('<i2').tobytes(); f = OUT / f'musica_{name}.ogg'
    subprocess.run([FFMPEG, '-y', '-v', 'error', '-f', 's16le', '-ar', str(R), '-ac', '2', '-i', '-', '-c:a', 'libvorbis', '-q:a', '3', '-map_metadata', '-1', '-fflags', '+bitexact', '-flags:a', '+bitexact', str(f)], input=raw, check=True)
    clash = sum(d for bars_, hs in ((A, ha), (B, hb)) for bar, c in zip(bars_, hs) for at, g, d in bar if g is not None and at % 8 == 0 and (g - c) % 7 not in (0, 2, 4)) / 256
    print('%-12s %5.1f s  %3d battute  picco %.2f  %4.0f kB  note forti fuori accordo %2.0f%%' % (name, N / R, total, peak, f.stat().st_size / 1024, clash * 100), flush=True)

if __name__ == '__main__':
    for name in sys.argv[1:] or SONGS: compose(name)

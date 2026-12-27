"""Compone e sintetizza le musiche di gara in audio/musica_*.wav, piu' i suoni di caduta e lanterne. Uso: python3 tools/make_music.py [brano...]
Melodie, giri di accordi e ritmi sono originali, scritti per il gioco; nessun campione di terzi. Ogni brano: A, A con arpeggio, B, A piena, 32 battute in ciclo perfetto."""
import math, pathlib, random, sys, wave
from array import array
R = 22050; T = math.tau; OUT = pathlib.Path(__file__).resolve().parent.parent / 'audio'
SCALE = {'maggiore': (0, 2, 4, 5, 7, 9, 11), 'minore': (0, 2, 3, 5, 7, 8, 10), 'dorica': (0, 2, 3, 5, 7, 9, 10), 'frigia': (0, 1, 4, 5, 7, 8, 10), 'lidia': (0, 2, 4, 6, 7, 9, 11), 'misolidia': (0, 2, 4, 5, 7, 9, 10)}
# melodie: (grado della scala da 0, durata in ottavi), None = pausa; ogni frase riempie 8 battute = 64 ottavi
# accordi: grado di partenza, uno per battuta
SONGS = {
 'sole': dict(bpm=126, root=55, scale='misolidia', drums='funk', bass='salti', chords='stacco', lead='ottone', swing=.12,
   a=[0, 0, 3, 3, 0, 0, 6, 4], b=[3, 3, 5, 5, 1, 1, 4, 4],
   ma=[(4, 1), (4, 1), (5, 1), (7, 2), (5, 1), (4, 2), (2, 1), (4, 1), (None, 1), (2, 1), (0, 2), (None, 2), (7, 1), (7, 1), (8, 1), (9, 2), (8, 1), (7, 2), (5, 3), (4, 1), (2, 2), (None, 2),
       (4, 1), (4, 1), (5, 1), (7, 2), (5, 1), (4, 2), (2, 1), (4, 1), (None, 1), (6, 1), (7, 2), (None, 2), (8, 1), (6, 1), (5, 1), (6, 2), (4, 1), (3, 2), (4, 6), (None, 2)],
   mb=[(7, 3), (9, 3), (10, 2), (9, 4), (7, 2), (5, 2), (9, 3), (11, 3), (12, 2), (11, 4), (9, 4), (8, 3), (7, 3), (5, 2), (7, 2), (8, 2), (9, 4), (11, 3), (10, 3), (8, 2), (7, 6), (None, 2)]),
 'mare': dict(bpm=160, root=57, scale='maggiore', drums='surf', bass='ottavi', chords='tremolo', lead='chitarra', swing=0,
   a=[0, 5, 3, 4, 0, 5, 1, 4], b=[3, 3, 0, 0, 1, 1, 4, 4],
   ma=[(0, 1), (2, 1), (4, 2), (5, 1), (4, 1), (2, 2), (5, 1), (7, 1), (9, 2), (7, 2), (5, 2), (3, 1), (5, 1), (7, 2), (8, 1), (7, 1), (5, 2), (4, 2), (6, 2), (8, 4),
       (0, 1), (2, 1), (4, 2), (5, 1), (4, 1), (2, 2), (5, 1), (7, 1), (9, 2), (11, 2), (9, 2), (8, 2), (5, 2), (3, 2), (5, 2), (4, 6), (None, 2)],
   mb=[(10, 4), (9, 2), (7, 2), (7, 2), (5, 2), (3, 4), (9, 4), (8, 2), (7, 2), (4, 6), (None, 2), (8, 4), (7, 2), (5, 2), (5, 2), (3, 2), (1, 4), (4, 2), (5, 2), (6, 2), (8, 2), (11, 6), (None, 2)]),
 'giungla': dict(bpm=132, root=50, scale='dorica', drums='tribale', bass='rimbalzo', chords='legni', lead='flauto', swing=0,
   a=[0, 0, 3, 0, 0, 6, 3, 0], b=[2, 2, 6, 6, 3, 3, 4, 4],
   ma=[(0, 1), (0, 1), (4, 1), (None, 1), (3, 1), (2, 1), (4, 2), (0, 1), (0, 1), (6, 1), (None, 1), (5, 1), (4, 1), (2, 2), (3, 1), (3, 1), (7, 1), (None, 1), (6, 1), (5, 1), (3, 2), (4, 3), (2, 3), (0, 2),
       (0, 1), (0, 1), (4, 1), (None, 1), (3, 1), (2, 1), (4, 2), (6, 1), (6, 1), (8, 1), (None, 1), (7, 1), (6, 1), (4, 2), (5, 1), (7, 1), (9, 2), (8, 1), (7, 1), (5, 2), (7, 6), (None, 2)],
   mb=[(9, 6), (8, 1), (7, 1), (9, 3), (11, 3), (9, 2), (8, 6), (6, 1), (8, 1), (6, 3), (4, 5), (7, 6), (5, 1), (7, 1), (10, 3), (9, 3), (7, 2), (8, 3), (6, 3), (4, 2), (4, 6), (None, 2)]),
 'neve': dict(bpm=144, root=60, scale='lidia', drums='galoppo', bass='ottavi', chords='campane', lead='campana', swing=0,
   a=[0, 4, 5, 1, 0, 4, 1, 4], b=[5, 5, 2, 2, 1, 1, 4, 4],
   ma=[(4, 2), (2, 1), (4, 1), (7, 2), (4, 2), (6, 2), (4, 1), (6, 1), (8, 4), (7, 2), (5, 1), (7, 1), (9, 2), (7, 2), (8, 2), (5, 2), (3, 4),
       (4, 2), (2, 1), (4, 1), (7, 2), (9, 2), (8, 2), (6, 1), (8, 1), (11, 4), (10, 2), (8, 1), (7, 1), (5, 2), (7, 2), (8, 6), (None, 2)],
   mb=[(12, 3), (11, 1), (9, 4), (7, 2), (9, 2), (11, 4), (11, 3), (9, 1), (8, 4), (6, 2), (8, 2), (9, 4), (10, 3), (8, 1), (7, 4), (5, 2), (7, 2), (8, 4), (8, 2), (9, 2), (10, 2), (11, 2), (13, 6), (None, 2)]),
 'lava': dict(bpm=152, root=52, scale='frigia', drums='metal', bass='galoppo', chords='potenza', lead='sega', swing=0,
   a=[0, 0, 1, 0, 0, 6, 1, 0], b=[3, 3, 1, 1, 5, 5, 1, 4],
   ma=[(0, 1), (0, 1), (1, 1), (0, 1), (4, 2), (3, 1), (2, 1), (3, 2), (2, 1), (1, 1), (0, 4), (1, 1), (1, 1), (2, 1), (1, 1), (5, 2), (4, 1), (3, 1), (4, 3), (2, 3), (0, 2),
       (0, 1), (0, 1), (1, 1), (0, 1), (7, 2), (6, 1), (5, 1), (6, 2), (5, 1), (4, 1), (6, 4), (5, 1), (7, 1), (8, 2), (7, 1), (5, 1), (4, 2), (4, 1), (2, 1), (1, 2), (0, 4)],
   mb=[(7, 6), (8, 2), (10, 4), (9, 2), (8, 2), (8, 6), (9, 2), (8, 3), (7, 3), (5, 2), (9, 6), (10, 2), (12, 4), (11, 2), (9, 2), (8, 3), (9, 3), (8, 2), (6, 2), (4, 2), (6, 4)]),
 'deserto': dict(bpm=138, root=52, scale='minore', drums='treno', bass='marcia', chords='strappo', lead='fischio', swing=0,
   a=[0, 0, 5, 6, 0, 3, 6, 0], b=[2, 2, 6, 6, 3, 3, 4, 4],
   ma=[(0, 1), (4, 3), (2, 1), (3, 1), (4, 2), (7, 4), (4, 4), (5, 1), (9, 3), (7, 1), (6, 1), (5, 2), (6, 3), (4, 3), (3, 2),
       (4, 1), (7, 3), (6, 1), (5, 1), (4, 2), (3, 3), (5, 3), (7, 2), (6, 1), (8, 3), (6, 1), (5, 1), (4, 2), (7, 6), (None, 2)],
   mb=[(9, 4), (11, 2), (9, 2), (8, 2), (7, 2), (4, 4), (8, 4), (10, 2), (8, 2), (6, 6), (None, 2), (7, 4), (9, 2), (7, 2), (5, 2), (3, 2), (5, 4), (4, 3), (6, 3), (8, 2), (11, 6), (None, 2)]),
 'neon': dict(bpm=140, root=57, scale='minore', drums='cassa', bass='controtempo', chords='pompa', lead='quadra', swing=0,
   a=[0, 0, 5, 5, 2, 2, 6, 6], b=[3, 3, 0, 0, 5, 5, 6, 4],
   ma=[(4, 1), (None, 1), (4, 1), (2, 1), (None, 1), (4, 1), (7, 2), (6, 1), (None, 1), (4, 1), (2, 1), (None, 1), (4, 1), (0, 2), (5, 1), (None, 1), (5, 1), (4, 1), (None, 1), (5, 1), (9, 2), (7, 1), (None, 1), (5, 1), (4, 1), (None, 1), (2, 1), (0, 2),
       (4, 1), (None, 1), (6, 1), (8, 1), (None, 1), (6, 1), (9, 2), (8, 1), (None, 1), (6, 1), (4, 1), (None, 1), (6, 1), (8, 2), (6, 1), (None, 1), (8, 1), (10, 1), (None, 1), (8, 1), (6, 2), (8, 3), (6, 3), (3, 2)],
   mb=[(10, 3), (9, 3), (7, 2), (7, 3), (5, 3), (3, 2), (11, 3), (9, 3), (7, 2), (9, 6), (None, 2), (9, 3), (7, 3), (5, 2), (9, 2), (10, 2), (12, 4), (13, 3), (12, 3), (10, 2), (8, 2), (9, 2), (11, 4)]),
 'gran_premio': dict(bpm=168, root=57, scale='misolidia', drums='rock', bass='ottavi', chords='potenza', lead='sega', swing=0,
   a=[0, 0, 6, 3, 0, 0, 6, 4], b=[5, 5, 3, 3, 6, 6, 4, 4],
   ma=[(0, 1), (2, 1), (4, 1), (7, 3), (6, 1), (4, 1), (5, 2), (4, 2), (2, 4), (6, 1), (8, 1), (10, 1), (8, 3), (6, 1), (8, 1), (7, 2), (5, 2), (3, 4),
       (0, 1), (2, 1), (4, 1), (7, 3), (8, 1), (9, 1), (11, 2), (9, 2), (7, 4), (6, 1), (8, 1), (10, 1), (13, 3), (12, 1), (10, 1), (11, 6), (None, 2)],
   mb=[(12, 4), (11, 2), (9, 2), (7, 3), (9, 3), (5, 2), (10, 4), (9, 2), (7, 2), (5, 6), (None, 2), (13, 4), (12, 2), (10, 2), (8, 3), (10, 3), (6, 2), (8, 2), (9, 2), (10, 2), (11, 2), (11, 6), (None, 2)]),
 'aurora': dict(bpm=172, root=54, scale='lidia', drums='spezzata', bass='onda', chords='tappeto', lead='vetro', swing=0,
   a=[0, 0, 1, 1, 5, 5, 4, 4], b=[2, 2, 5, 5, 1, 1, 4, 4],
   ma=[(4, 3), (6, 3), (7, 2), (9, 6), (8, 2), (5, 3), (7, 3), (8, 2), (10, 6), (8, 2), (9, 3), (7, 3), (5, 2), (4, 2), (5, 2), (7, 4), (6, 3), (8, 3), (11, 2), (8, 6), (None, 2)],
   mb=[(11, 4), (13, 4), (11, 2), (9, 2), (8, 4), (12, 4), (14, 4), (12, 2), (11, 2), (9, 4), (10, 4), (12, 4), (10, 2), (8, 2), (7, 4), (11, 3), (10, 3), (8, 2), (6, 2), (8, 2), (11, 4)]),
}

rnd = random.Random(12)
hz = lambda m: 440 * 2 ** ((m - 69) / 12)
WAVES = {'sega': lambda p: 2 * p - 1, 'quadra': lambda p: 1. if p < .5 else -1., 'impulso': lambda p: 1. if p < .25 else -.6, 'tri': lambda p: 4 * abs(p - .5) - 1, 'sin': lambda p: math.sin(T * p)}
_notes = {}
def note(m, d, w='sega', att=.005, dec=1.5, cut=.5, drive=0., detune=0., vib=0., octave=0.):
    """Una nota: onda, filtro dolce, attacco e decadimento. Uguali richieste riusano lo stesso suono."""
    key = (m, round(d, 3), w, att, dec, cut, drive, detune, vib, octave)
    if key in _notes: return _notes[key]
    f = hz(m); n = int(d * R); s = array('f', bytes(4 * n)); wv = WAVES[w]; y = 0.; ph = 0.; ph2 = .3; rel = max(1, int(.02 * R)); k = att * R
    for i in range(n):
        t = i / R; g = f * (1 + vib * math.sin(T * 5.6 * t) * min(1, t * 5)); ph += g / R; v = wv(ph % 1)
        if detune: ph2 += g * (1 + detune) / R; v = (v + wv(ph2 % 1)) * .5
        if octave: v += octave * math.sin(T * ph * 2)
        if drive: v = math.tanh(v * drive)
        y += (v - y) * cut
        s[i] = y * min(1, i / k) * math.exp(-dec * t) * min(1, (n - i) / rel)
    _notes[key] = s
    return s
def noise(d, dec, cut, high=False, seed=0):
    r = random.Random(seed); n = int(d * R); s = array('f', bytes(4 * n)); y = 0.; last = 0.
    for i in range(n):
        x = r.uniform(-1, 1); y += (x - y) * cut; v = x - y if high else y; s[i] = v * math.exp(-dec * i / R) * min(1, (n - i) / 60)
    return s
def drop(d, f0, f1, k, dec):
    n = int(d * R); s = array('f', bytes(4 * n)); ph = 0.
    for i in range(n): t = i / R; ph += (f1 + (f0 - f1) * math.exp(-k * t)) / R; s[i] = math.sin(T * ph) * math.exp(-dec * t) * min(1, (n - i) / 60)
    return s
def blend(*p):
    n = max(len(s) for s, _ in p); o = array('f', bytes(4 * n))
    for s, g in p:
        for i, x in enumerate(s): o[i] += x * g
    return o
KIT = {'cassa': blend((drop(.26, 190, 48, 30, 11), 1.), (noise(.01, 200, .9, seed=1), .4)), 'rullante': blend((noise(.19, 18, .75, seed=2), .9), (drop(.12, 260, 180, 20, 22), .7)), 'mano': blend((noise(.14, 28, .55, True, 3), 1.), (noise(.05, 60, .6, True, 4), .7)),
       'piatto': noise(.045, 75, .35, True, 5), 'aperto': noise(.2, 16, .35, True, 6), 'crash': noise(1.4, 3.2, .25, True, 7), 'basso': drop(.24, 210, 95, 14, 12), 'medio': drop(.2, 320, 150, 14, 14), 'alto': drop(.16, 460, 230, 14, 17), 'legno': drop(.06, 1100, 820, 40, 55), 'scossa': noise(.07, 40, .5, True, 8)}
# sedici passi per battuta: x forte, o piano
DRUMS = {
 'funk': dict(cassa='x..x..x...x..o..', rullante='....x..o.o..x..o', piatto='x.oxx.oxx.oxx.ox', mano='............x...'),
 'surf': dict(cassa='x.....x.x.....x.', rullante='....x.x.....x...', piatto='x.x.x.x.x.x.x.x.', aperto='..............o.'),
 'tribale': dict(cassa='x..x..x.x..x..x.', basso='x..o..x.....x.o.', medio='..x..x....x..x..', alto='.......x.x.....x', scossa='xoxoxoxoxoxoxoxo', mano='....x.......x...'),
 'galoppo': dict(cassa='x...x...x...x...', rullante='....x.......x..o', piatto='x.oox.oox.oox.oo', legno='..x...x...x..x..'),
 'metal': dict(cassa='x.xxx.xxx.xxx.xx', rullante='....x.......x...', piatto='x...x...x...x...', aperto='..x...x...x...x.'),
 'treno': dict(cassa='x...x...x...x...', rullante='o.oxo.oxo.oxo.xx', scossa='..x...x...x...x.', legno='x.....x.....x...'),
 'cassa': dict(cassa='x...x...x...x...', mano='....x.......x...', aperto='..x...x...x...x.', piatto='xoooxoooxoooxooo', rullante='..............oo'),
 'rock': dict(cassa='x.....x.x.x.....', rullante='....x.......x...', piatto='x.x.x.x.x.x.x.x.', aperto='......x.......x.'),
 'spezzata': dict(cassa='x.........x.....', rullante='....x..o.o..x..o', piatto='x.xxx.xxx.xxx.xx', scossa='..o...o...o...o.'),
}
BASS = {'salti': [(0, 0, 2), (3, 0, 1), (5, 7, 1), (6, 12, 2), (10, 0, 2), (12, 10, 1), (14, 7, 2)], 'ottavi': [(i * 2, (0, 0, 0, 0, 7, 7, 12, 7)[i], 2) for i in range(8)], 'rimbalzo': [(0, 0, 3), (3, 12, 1), (6, 0, 2), (8, 0, 2), (11, 7, 2), (14, 12, 2)],
        'galoppo': [(q * 4 + a, 0, b) for q in range(4) for a, b in ((0, 2), (2, 1), (3, 1))], 'marcia': [(0, 0, 3), (4, 7, 3), (8, 0, 3), (12, 7, 2), (14, 12, 2)], 'controtempo': [(q * 4 + a, (0, 12)[a == 3], 2 - (a == 3)) for q in range(4) for a in (2, 3)] + [(0, 0, 1)],
        'onda': [(0, 0, 6), (6, 0, 4), (10, 7, 3), (13, 12, 3)]}
CHORD = {'stacco': [(2, 1), (5, 1), (10, 1), (13, 1)], 'tremolo': [(i, 1) for i in range(16)], 'legni': [(0, 1), (3, 1), (6, 1), (10, 1), (12, 1)], 'campane': [(0, 4), (6, 2), (8, 4), (14, 2)], 'potenza': [(0, 3), (3, 3), (6, 2), (8, 3), (11, 3), (14, 2)], 'strappo': [(2, 1), (6, 1), (10, 1), (14, 1), (15, 1)], 'pompa': [(2, 2), (6, 2), (10, 2), (14, 2)], 'tappeto': [(0, 16)]}
def voice(kind, m, d):
    return {'ottone': lambda: note(m, d, 'sega', .02, .8, .3, 1.6, .004, .006), 'chitarra': lambda: note(m, d, 'impulso', .003, 3.2, .42, 1.8, .003, .008), 'flauto': lambda: note(m, d, 'tri', .03, .6, .5, 0, 0, .012, .25), 'campana': lambda: note(m, max(d, .5), 'sin', .003, 3.5, .9, 1.4, .003, 0, .6),
            'sega': lambda: note(m, d, 'sega', .008, .7, .4, 2.2, .006, .008), 'fischio': lambda: note(m + 12, d, 'sin', .04, .3, .9, 0, 0, .012, .12), 'quadra': lambda: note(m, d, 'quadra', .004, 1.6, .38, 0, .004, .005), 'vetro': lambda: note(m, max(d, .3), 'tri', .008, 1.4, .7, 1.5, .005, .006, .35)}[kind]()

def compose(name):
    s = SONGS[name]; step = 60 / s['bpm'] / 4; bars = 32; N = round(bars * 16 * step * R); M = array('f', bytes(4 * N)); sc = SCALE[s['scale']]
    deg = lambda g: s['root'] + 12 * (g // 7) + sc[g % 7]
    def put(snd, at, g, echo=0.):
        b = int((at + (s['swing'] * 2 if at % 2 == 1 else 0)) * step * R)
        for i, x in enumerate(snd): M[(b + i) % N] += x * g
        if echo:
            b += int(3 * step * R)
            for i, x in enumerate(snd): M[(b + i) % N] += x * g * echo
    for phrase in 'ma', 'mb': assert sum(d for _, d in s[phrase]) == 64, (name, phrase, sum(d for _, d in s[phrase]))
    for bar in range(bars):
        part = bar // 8; at = bar * 16; r = s['b' if part == 2 else 'a'][bar % 8]; root = deg(r); triad = [deg(r), deg(r + 2), deg(r + 4)]; fill = bar % 8 == 7; half = bar % 8 == 3
        for inst, pat in DRUMS[s['drums']].items():
            if part == 0 and bar < 2 and inst in ('aperto', 'scossa', 'legno'): continue
            for i, c in enumerate(pat):
                if c == '.' or (fill and i >= 8 and inst not in ('cassa', 'piatto')): continue
                put(KIT[inst], at + i, {'cassa': .85, 'rullante': .5, 'mano': .5, 'piatto': .2, 'aperto': .2, 'scossa': .22, 'legno': .22, 'basso': .5, 'medio': .4, 'alto': .35}[inst] * (1 if c == 'x' else .45))
        if fill: # rullata che cambia ogni volta
            for i, inst in enumerate((['alto', 'alto', 'medio', 'medio', 'basso', 'basso', 'rullante', 'rullante'], ['rullante'] * 8, ['alto', 'medio', 'basso', 'alto', 'medio', 'basso', 'rullante', 'rullante'], ['rullante', 'alto', 'rullante', 'medio', 'rullante', 'basso', 'rullante', 'rullante'])[part]): put(KIT[inst], at + 8 + i, .3 + i * .04)
        elif half: put(KIT['rullante'], at + 14, .3); put(KIT['rullante'], at + 15, .4)
        if bar % 8 == 0: put(KIT['crash'], at, .3)
        for i, up, d in BASS[s['bass']]: put(note(root - 24 + up if root - 24 + up > 27 else root - 12 + up, d * step * .92, 'sega', .004, 2.2, .16, 2.0, 0, 0, .5), at + i, .52)
        for i, d in CHORD[s['chords']]:
            w, cut, dec, g = {'stacco': ('impulso', .4, 9, .12), 'tremolo': ('sega', .3, 12, .075), 'legni': ('tri', .6, 14, .16), 'campane': ('sin', .9, 4, .11), 'potenza': ('sega', .22, 2, .13), 'strappo': ('impulso', .35, 12, .13), 'pompa': ('sega', .28, 5, .11), 'tappeto': ('sega', .09, .5, .13)}[s['chords']]
            for m in ([root - 12, root - 5, root] if s['chords'] == 'potenza' else triad): put(note(m, d * step * .95, w, .06 if s['chords'] == 'tappeto' else .004, dec, cut, 2.5 if s['chords'] == 'potenza' else 0, .005), at + i, g * (1.25 if part == 2 else 1))
        if part in (1, 3) or (part == 2 and bar % 8 > 3): # arpeggio che riempie i sedicesimi
            seq = triad + [triad[0] + 12, triad[1] + 12, triad[0] + 12, triad[2], triad[1]]
            for i in range(16):
                if i % 4 != 0 or part == 3: put(note(seq[(i + bar) % 8] + 12, step * 1.6, 'quadra', .003, 14, .3), at + i, .055)
    for part, phrase in enumerate(('ma', 'ma', 'mb', 'ma')):
        pos = part * 128
        for g, d in s[phrase]:
            if g is not None:
                m = deg(g) + (0 if s['root'] >= 57 else 12); put(voice(s['lead'], m, d * 2 * step * .93), pos, .25, .3)
                if part == 3: put(note(deg(g - 2) + (0 if s['root'] >= 57 else 12), d * 2 * step * .9, 'tri', .01, 1.5, .5), pos, .11) # seconda voce, una terza sotto
                if part == 2 and d >= 4: put(note(m - 12, d * 2 * step * .9, 'sega', .02, 1.2, .2, 0, .006), pos, .1)
            pos += d * 2
    save('musica_' + name, M, .82, 1.5)
    return N / R

def save(name, s, peak, drive=0.):
    top = max(abs(x) for x in s); s = [math.tanh(x / top * drive) / math.tanh(drive) if drive else x / top for x in s]
    with wave.open(str(OUT / (name + '.wav')), 'wb') as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(R); w.writeframes(array('h', (int(x * peak * 32767) for x in s)).tobytes())
    rms = math.sqrt(sum(x * x for x in s) / len(s)); print('%-20s %5.1f s  volume medio %.2f' % (name, len(s) / R, rms * peak))

def effects():
    n = int(1.15 * R); ph = 0.; s = []
    for i in range(n): # fischio che scende: il kart precipita
        t = i / R; ph += (1500 * math.exp(-1.5 * t) + 90) * (1 + .02 * math.sin(T * 9 * t)) / R; s.append((math.sin(T * ph) + .3 * math.sin(T * 2 * ph)) * min(1, t * 30) * (1 - t / 1.15) ** .7)
    save('caduta', s, .7)
    o = array('f', bytes(4 * int(1.5 * R)))
    for k, m in enumerate((66, 70, 73, 77, 82)): # lanterne: accordo che si apre verso l'alto
        for i, x in enumerate(note(m + 12, .9, 'sin', .01, 3.5, .9, 0, .004, 0, .3)):
            if int(k * .11 * R) + i < len(o): o[int(k * .11 * R) + i] += x
    save('lanterne', o, .6)

if __name__ == '__main__':
    want = sys.argv[1:] or list(SONGS)
    for name in want: compose(name); _notes.clear()
    if not sys.argv[1:]: effects()

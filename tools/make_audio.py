"""Sintetizza tutti i suoni in audio/*.wav (nessun campione di terzi). Uso: python3 tools/make_audio.py"""
import math, random, struct, wave, pathlib
from array import array
R = 22050; OUT = pathlib.Path(__file__).resolve().parent.parent / 'audio'; random.seed(4); T = math.tau
def save(name, s, peak=.85):
    m = max(1e-6, max(abs(x) for x in s)); k = peak / m
    with wave.open(str(OUT / (name + '.wav')), 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(R); w.writeframes(array('h', (int(x * k * 32767) for x in s)).tobytes())
def tone(d, f, env, shape='sin', dirt=0.0):
    s = []; ph = 0; n = int(d * R)
    for i in range(n):
        t = i / R; ph += f(t) / R; p = ph % 1
        v = {'sin': math.sin(T * p), 'saw': 2 * p - 1, 'sq': 1 if p < .5 else -1, 'tri': 4 * abs(p - .5) - 1}[shape]
        s.append((v * (1 - dirt) + random.uniform(-1, 1) * dirt) * env(t / d))
    return s
def noise(d, env, a0, a1):
    s = []; y = 0; n = int(d * R)
    for i in range(n):
        q = i / n; y += (random.uniform(-1, 1) - y) * (a0 + (a1 - a0) * q); s.append(y * env(q))
    return s
def mix(*p):
    n = max(int(o * R) + len(s) for s, o, g in p); r = [0.0] * n
    for s, o, g in p:
        b = int(o * R)
        for i, x in enumerate(s): r[b + i] += x * g
    return r
dec = lambda k: (lambda q: math.exp(-k * q) * min(1, q * 60) * min(1, (1 - q) * 20))
hump = lambda q: math.sin(math.pi * q)
# motore: 1 s in ciclo perfetto (tutte le frequenze intere)
eng = []
y = 0
for i in range(R):
    t = i / R; p = (60 * t) % 1; v = (2 * p - 1) * .6 + math.sin(T * 120 * t) * .5 + (1 if (30 * t) % 1 < .3 else -.4) * .35 + math.sin(T * 180 * t + math.sin(T * 30 * t)) * .25
    y += (v - y) * .32; eng.append(y)
save('motore', eng, .7)
sk = noise(1.0, lambda q: 1, .55, .55); sk = [a * .6 + math.sin(T * 880 * i / R + 3 * math.sin(T * 37 * i / R)) * .22 for i, a in enumerate(sk)]
f = 2000; sk = [sk[i] * (i / f) + sk[len(sk) - f + i] * (1 - i / f) if i < f else sk[i] for i in range(len(sk) - f)]
save('derapata', sk, .5)
save('turbo', mix((noise(.9, lambda q: min(1, q * 12) * (1 - q) ** 1.5, .12, .7), 0, 1), (tone(.7, lambda t: 180 + 620 * t, dec(3), 'saw'), 0, .35)))
save('urto', mix((noise(.4, dec(9), .7, .1), 0, 1.2), (tone(.4, lambda t: 170 - 260 * t, dec(6), 'tri'), 0, .9)))
save('cubo', mix(*[(tone(.22, lambda t, f=f: f, dec(5), 'tri'), i * .055, .6) for i, f in enumerate((784, 988, 1175, 1568, 1976))], (noise(.25, dec(9), .8, .4), 0, .4)))
save('pronto', mix((tone(.18, lambda t: 1319, dec(4), 'sq'), 0, .4), (tone(.35, lambda t: 1760, dec(5), 'sq'), .1, .4)))
save('lancio', mix((tone(.3, lambda t: 700 - 1400 * t, dec(3), 'tri'), 0, .8), (noise(.25, hump, .4, .2), 0, .5)))
save('scudo', mix((tone(.6, lambda t: 440 + 300 * t, hump, 'sin'), 0, .6), (tone(.6, lambda t: 663 + 450 * t, hump, 'sin'), 0, .4)))
save('tuono', mix((noise(1.6, dec(4), .9, .02), 0, 1.6), (noise(1.4, dec(3), .05, .02), .1, 5)))
save('salto', tone(.16, lambda t: 260 + 1500 * t, dec(3), 'tri'))
save('atterra', noise(.16, dec(8), .25, .05))
save('conto', tone(.32, lambda t: 523, dec(4), 'sq'))
save('via', mix((tone(.8, lambda t: 1047, dec(4), 'sq'), 0, .5), (tone(.8, lambda t: 1568, dec(4), 'sq'), 0, .35)))
save('giro', mix(*[(tone(.25, lambda t, f=f: f, dec(4), 'sq'), i * .1, .4) for i, f in enumerate((784, 1047, 1319))]))
save('arrivo', mix(*[(tone(.5 if i > 3 else .22, lambda t, f=f: f, dec(3), 'sq'), o, .35) for i, (f, o) in enumerate(((523, 0), (659, .13), (784, .26), (1047, .39), (784, .6), (1047, .74), (1319, .74)))]))
save('tasto', tone(.07, lambda t: 900, dec(5), 'tri'), .5)
# musica del vulcano: rock in mi frigio, 138 bpm, 16 battute in ciclo
B = 60 / 138; N = int(round(64 * B * R)); M = [0.0] * N
def put(s, beat, g):
    b = int(beat * B * R)
    for i, x in enumerate(s): M[(b + i) % N] += x * g
hz = lambda m: 440 * 2 ** ((m - 69) / 12)
kick = tone(.22, lambda t: 150 * math.exp(-16 * t) + 45, dec(4)); snare = mix((noise(.2, dec(6), .9, .6), 0, 1), (tone(.12, lambda t: 210, dec(6), 'tri'), 0, .7)); hat = noise(.05, dec(5), 1, 1); hat = [a - b for a, b in zip(hat, [0] + hat[:-1])]; crash = noise(1.3, dec(4), 1, .9)
roots = [40, 40, 41, 40, 40, 43, 41, 40, 45, 45, 43, 43, 41, 41, 40, 47]
def guitar(m, d):
    s = tone(d, lambda t: hz(m), lambda q: min(1, q * 80) * (1 - q) ** .6, 'saw'); s2 = tone(d, lambda t: hz(m + 7) * 1.003, lambda q: min(1, q * 80) * (1 - q) ** .6, 'saw'); y = 0; o = []
    for a, b in zip(s, s2): y += (math.tanh((a + b) * 2.4) - y) * .34; o.append(y)
    return o
cache = {}
def G(m, d): return cache.setdefault((m, d), guitar(m, d))
for bar, r in enumerate(roots):
    b0 = bar * 4
    for q in range(4):
        put(kick if q % 2 == 0 else snare, b0 + q, .95 if q % 2 == 0 else .6)
        for h in range(2): put(hat, b0 + q + h / 2, .22)
    put(kick, b0 + 2.5, .8)
    if bar % 4 == 0: put(crash, b0, .3)
    if bar % 8 == 7:
        for h in range(4): put(snare, b0 + 3 + h / 4, .35 + .08 * h)
    for st, ln in ((0, .5), (.75, .25), (1.5, .5), (2, .25), (2.5, .5), (3.25, .4)): put(G(r, round(ln * B * .95, 3)), b0 + st, .33)
    for e in range(8): put(tone(B * .45, lambda t: hz(r - 12 + (12 if e == 6 else 0)), dec(2), 'tri'), b0 + e / 2, .5)
lead = [(0, 76, 1), (1, 77, .5), (1.5, 76, .5), (2, 74, 1), (3, 71, 1), (4, 76, 1.5), (5.5, 79, .5), (6, 77, 1), (7, 76, 1), (8, 77, 1), (9, 81, .5), (9.5, 79, .5), (10, 77, 1), (11, 74, 1), (12, 76, 3)]
for rep, tr in ((4, 0), (8, 0), (12, 0)):
    for b, m, d in lead:
        s = tone(d * B * .92, lambda t: hz(m) * (1 + .006 * math.sin(T * 5.5 * t)), lambda q: min(1, q * 40) * (1 - q * .7) * min(1, (1 - q) * 12), 'sq'); put(s, rep * 4 + b, .17); put(s, rep * 4 + b + .75, .06)
save('musica_vulcano', M, .8); print(round(N / R, 1), 's di musica')

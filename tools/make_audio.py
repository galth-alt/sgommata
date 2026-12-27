"""Sintetizza gli effetti in audio/*.wav (nessun campione di terzi). I motori sono in tools/make_motori.py. Le musiche sono in tools/make_music.py. Uso: python3 tools/make_audio.py"""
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
# --- oggetti (in fondo: cosi' i suoni qui sopra restano identici) ---
save('gomma', mix((tone(.32, lambda t: 210 - 300 * t, dec(5), 'tri'), 0, .9), (noise(.3, dec(6), .5, .15), 0, .7), (tone(.2, lambda t: 150, dec(6), 'tri'), .14, .6)))
save('ronzio', [x * (.75 + .25 * math.sin(T * 13 * i / R)) for i, x in enumerate(tone(.75, lambda t: 172 + 46 * math.sin(T * 3 * t), hump, 'saw'))], .6)
save('miccia', mix((noise(.9, lambda q: min(1, q * 8) * (1 - q), .9, .5), 0, .7), (tone(.9, lambda t: 500 + 1500 * t * t, hump, 'sin'), 0, .5)))
save('fuochi', mix((noise(.9, dec(6), .9, .06), 0, 1.3), (tone(.5, lambda t: 120 - 110 * t, dec(5), 'tri'), 0, 1.2), *[(noise(.07, dec(5), .95, .9), .22 + .055 * i + .02 * (i % 3), .5 - .035 * i) for i in range(12)]))
save('bolle', mix(*[(tone(.09, lambda t, f=f: f + 3800 * t, dec(4), 'sin'), i * .06, .6) for i, f in enumerate((520, 760, 640, 980))]))
save('torta', mix((noise(.34, dec(7), .22, .05), 0, 2.2), (tone(.3, lambda t: 320 - 700 * t, dec(6), 'sin'), 0, .7), (tone(.16, lambda t: 240 + 700 * t, hump, 'sin'), .2, .25)))
save('allarme', mix((tone(.075, lambda t: 1250, dec(3), 'sq'), 0, .4), (tone(.075, lambda t: 1660, dec(3), 'sq'), .07, .4)), .6)
def loop(n, voices): # somma sul cerchio: la coda di ogni nota rientra all'inizio e il ciclo non fa scatti
    r = [0.0] * n
    for s, o, g in voices:
        b = int(o * R)
        for i, x in enumerate(s): r[(b + i) % n] += x * g
    return r
B = 60 / 126; v = [] # due battute di disco a 126: cassa in quattro, piatto in levare, basso a ottave, archi
for b in range(8):
    v += [(tone(.2, lambda t: 55 + 130 * math.exp(-28 * t), dec(5)), b * B, 1.1), (noise(.1, dec(5), .95, .95), (b + .5) * B, .3)]
    if b % 2: v.append((noise(.16, dec(6), .7, .4), b * B, .5))
    f = (110, 110, 131, 147)[b // 2]; v += [(tone(B * .45, lambda t, f=f: f, dec(3), 'saw'), b * B, .3), (tone(B * .45, lambda t, f=f: 2 * f, dec(3), 'saw'), (b + .5) * B, .3)]
for i, (f, d) in enumerate(((880, 1), (1047, .5), (1175, .5), (1319, 1), (1175, .5), (1047, .5), (1319, 1), (1568, .5), (1319, .5), (1175, 1), (1047, .5), (880, .5))):
    v.append((tone(d * B * .9, lambda t, f=f: f * (1 + .006 * math.sin(T * 6 * t)), hump, 'saw'), sum((1, .5, .5, 1, .5, .5, 1, .5, .5, 1, .5, .5)[:i]) * B, .2))
save('disco', loop(int(8 * B * R), v), .8)
g = noise(1.3, lambda q: 1, .8, .8); f = 5000; g = [g[i] * i / f + g[len(g) - f + i] * (1 - i / f) if i < f else g[i] for i in range(len(g) - f)]
save('gazzosa', loop(len(g), [(g, 0, .8), (tone(len(g) / R * .5, lambda t: 300 + 220 * t, hump, 'tri'), 0, .5), (tone(len(g) / R * .5, lambda t: 410 - 220 * t, hump, 'tri'), len(g) / R * .5, .5)]), .7)

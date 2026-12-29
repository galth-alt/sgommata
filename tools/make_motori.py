"""Sintetizza la voce di ogni kart da data/motori.json in audio/motori/<kart>_{basso,alto}.wav (nessun campione di terzi). Uso: python3 tools/make_motori.py [kart...]
Come un motore vero: ogni scoppio e' un colpo d'aria che fa risuonare lo scarico; scoppi un po' irregolari, soffio, ferraglia e distorsione fanno il carattere.
Il giro dura un secondo e si chiude su se stesso: tutto e' calcolato in cerchio, quindi il ciclo non fa scatti."""
import json, math, random, struct, sys, wave, pathlib
from array import array
ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / 'audio' / 'motori'
R = 32000  # un secondo; multiplo di 20, come vuole la compressione di Godot
T = math.tau
RABBIA = 1.22  # quanto si spinge la distorsione di tutte le schede: sopra 1.4 le voci cominciano a somigliarsi
IMPORT = '[remap]\n\nimporter="wav"\ntype="AudioStreamWAV"\n\n[params]\n\nforce/8_bit=false\nforce/mono=false\nforce/max_rate=false\nforce/max_rate_hz=44100\nedit/trim=false\nedit/normalize=false\nedit/loop_mode=2\nedit/loop_begin=0\nedit/loop_end=-1\ncompress/mode=2\n'

def ring(x, f, hold):
    """Risonanza a f Hz. Due passate: la prima serve solo a entrare a regime, cosi' la fine si lega all'inizio."""
    r = 1 - (1 - hold * 0.9) * math.pi * f * 0.55 / R - 0.0008
    a, b, g = 2 * r * math.cos(T * f / R), -r * r, (1 - r) * 2
    y1 = y2 = 0.0
    x1 = x2 = 0.0
    for p in range(2):
        out = []
        for v in x:
            y = (v - x2) * g + a * y1 + b * y2 # v - x2: passa solo la banda attorno a f, i bassi li da' gia' il corpo
            x2, x1 = x1, v; y2, y1 = y1, y; out.append(y)
    return out

def smooth(x, k):
    y = 0.0
    for p in range(2):
        out = []
        for v in x: y += (v - y) * k; out.append(y)
    return out

def level(x): return max(1e-6, (sum(v * v for v in x) / len(x)) ** .5)

def phone(x):
    """Cio' che resta dall'altoparlante di un telefono: sotto i 350 Hz quasi nulla."""
    k = 1 - math.exp(-T * 350 / R); a = [v - w for v, w in zip(x, smooth(x, k))]
    return [v - w for v, w in zip(a, smooth(a, k))]

def voice(m, high, rng):
    fc = m['giri'][1 if high else 0]
    hit = [0.0] * R; air = [0.0] * R; tick = [0.0] * R
    long_ = int(R / fc / len(m['scoppi']) * (0.42 if high else 0.3))  # quanto dura il colpo d'aria
    long_ = max(24, min(long_, 420))
    for c in range(fc):
        for at, force in zip(m['scoppi'], m['forze']):
            a = force * (1 + rng.uniform(-.17, .17)) * (1.0 if c % 2 else .86); # un giro si' e uno no spinge meno: e' il borbottio dei motori cattivi
            o = int(((c + at) / fc + rng.uniform(-.008, .008) / fc) * R)
            for i in range(long_):
                e = math.exp(-5.0 * i / long_) * min(1, i / 4)
                hit[(o + i) % R] += a * e * (1.0 if i < long_ * .5 else .6)
            for i in range(long_ * 2):
                air[(o + i) % R] += rng.uniform(-1, 1) * a * math.exp(-2.6 * i / long_) * m['soffio'] * .5
            for i in range(40):
                tick[(o + int(R / fc * .11) + i) % R] += rng.uniform(-1, 1) * math.exp(-.16 * i) * m['ferro'] * .8
    mean = sum(hit) / R
    src = [(h - mean) + n for h, n in zip(hit, smooth(air, .5))]
    body = smooth(src, .035 if high else .022)
    q = level(body); out = [b / q * .5 for b in body]
    for f, hold, g in m['scarico']:
        s = ring(src, f * (1.12 if high else 1.0), hold); q = g * (1.25 if high and f > 600 else 1.0) / level(s) # ogni risonanza pesa quanto dice la scheda
        for i, v in enumerate(s): out[i] += v * q
    top = level(out)
    mult, vol = m['fischio']
    for i in range(R):
        t = i / R
        w = 0.0
        if vol: # fischio di turbina, elica, motore elettrico: poche armoniche che respirano piano
            p = T * fc * mult * t
            w = (math.sin(p) + .5 * math.sin(2 * p + .7 * math.sin(T * 3 * t)) + .22 * math.sin(3 * p)) * vol * (.85 + .15 * math.sin(T * 2 * t))
        out[i] = math.tanh((out[i] / top * .55 + tick[i] * .5) * m['grinta'] * RABBIA * (1.2 if high else 1.0)) + w
    mean = sum(out) / R
    out = [v - mean for v in out]
    peak = max(abs(v) for v in out)
    k = min(.13 / level(phone(out)), .3 / level(out), .92 / peak)  # stesso volume per tutti, misurato su cio' che il telefono fa sentire
    return [v * k for v in out]

if __name__ == '__main__':
    data = json.loads((ROOT / 'data' / 'motori.json').read_text())
    OUT.mkdir(parents=True, exist_ok=True)
    for id_, m in data.items():
        if id_[0] == '_' or (sys.argv[1:] and id_ not in sys.argv[1:]): continue
        for high in (False, True):
            s = voice(m, high, random.Random(id_ + str(high)))
            f = OUT / f"{id_}_{'alto' if high else 'basso'}.wav"
            with wave.open(str(f), 'wb') as w:
                w.setnchannels(1); w.setsampwidth(2); w.setframerate(R); w.writeframes(array('h', (int(x * 32767) for x in s)).tobytes())
            i = f.with_name(f.name + '.import')
            if not i.exists(): i.write_text(IMPORT)
        print(id_)

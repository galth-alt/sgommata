"""Costruisce le otto piste originali dal disegno in tools/piste_base.json: rettilinei uniti da curve di raggio scelto. Uso: python3 tools/make_curve.py, poi tests/find_shortcuts.gd
Ogni vertice di "angoli" e' [x, y, quota, raggio]: la strada va dritta da un vertice al successivo e lo smussa con quel raggio (0 = nessuna curva). Il primo e' il traguardo.
Rampe, ostacoli, cubi e zone hanno posizioni 0..1 lungo il giro finito: se cambi il disegno, ricontrollale. Montecarlo, Spa, Shanghai e Nastro d'Arcobaleno non vengono toccate."""
import json, math, pathlib, sys
ROOT = pathlib.Path(__file__).resolve().parent.parent
D = 3.0        # passo di lavoro, in metri
STEP = 11.0    # distanza fra i punti scritti nel JSON
CAMPI = ('ramps', 'obstacles', 'item_rows', 'zones', 'rilievi', 'pieghe')   # le strisce dello scatto le mette make_strisce.py

def cubic(a, b, pre, post, t):
    return 0.5 * (2 * a + (b - pre) * t + (2 * pre - 5 * a + 4 * b - post) * t * t + (-pre + 3 * a - 3 * b + post) * t ** 3)
def dense(pts):
    """La curva che il gioco fa passare per i punti del JSON."""
    n = len(pts)
    return [tuple(cubic(pts[i][c], pts[(i + 1) % n][c], pts[i - 1][c], pts[(i + 2) % n][c], k / 24) for c in range(len(pts[0]))) for i in range(n) for k in range(24)]
def ring(pts, step):
    """Ricampiona un anello a passo costante."""
    q = pts + pts[:1]; seg = [math.dist(a[:2], b[:2]) for a, b in zip(q, q[1:])]; tot = sum(seg); n = round(tot / step); out = []; k = 0; acc = 0.0
    for i in range(n):
        w = tot * i / n
        while acc + seg[k] < w: acc += seg[k]; k += 1
        t = (w - acc) / max(seg[k], 1e-9); out.append(tuple(a + (b - a) * t for a, b in zip(q[k], q[k + 1])))
    return out
def curvature(p):
    out = []
    for i in range(len(p)):
        a, b, c = p[i - 1], p[i], p[(i + 1) % len(p)]
        d = math.atan2(c[1] - b[1], c[0] - b[0]) - math.atan2(b[1] - a[1], b[0] - a[0])
        out.append(math.remainder(d, math.tau) / max((math.dist(a[:2], b[:2]) + math.dist(b[:2], c[:2])) / 2, 1e-6))
    n = len(out)
    return [(out[i - 1] + out[i] + out[(i + 1) % n]) / 3 for i in range(n)]

def build(angoli):
    """Dai vertici ai punti del JSON. La usa anche make_aurora.py."""
    n = len(angoli); tagli = []
    for i, (x, y, z, r) in enumerate(angoli):
        a, b = angoli[i - 1], angoli[(i + 1) % n]
        u = math.atan2(y - a[1], x - a[0]); v = math.atan2(b[1] - y, b[0] - x); giro = math.remainder(v - u, math.tau)
        tagli.append((u, v, giro, r * math.tan(abs(giro) / 2)))
    for i in range(n):
        j = (i + 1) % n; spazio = math.dist(angoli[i][:2], angoli[j][:2])
        if tagli[i][3] + tagli[j][3] > spazio + 0.01: sys.exit(f'vertici {i} e {j} troppo vicini per i loro raggi: servono {tagli[i][3] + tagli[j][3]:.0f} m, ce ne sono {spazio:.0f}')
    p = []; quote = []   # quote: (indice, metri) al centro di ogni curva; in mezzo si sale o si scende in modo uniforme
    for (x, y, z, r), (u, v, giro, t) in zip(angoli, tagli):
        if t < 0.1: quote.append((len(p), z)); p.append((x, y)); continue
        x0, y0 = x - math.cos(u) * t, y - math.sin(u) * t; lato = math.copysign(1, giro)
        cx, cy = x0 - math.sin(u) * r * lato, y0 + math.cos(u) * r * lato; k = max(2, math.ceil(abs(giro) * r / 2)); quote.append((len(p) + k // 2, z))
        p += [(cx + math.sin(u + giro * q / k) * r * lato, cy - math.cos(u + giro * q / k) * r * lato) for q in range(k + 1)]
    cum = [0.0]
    for a, b in zip(p, p[1:] + p[:1]): cum.append(cum[-1] + math.dist(a, b))
    alti = []
    for (i, z), (j, w) in zip(quote, quote[1:] + [(len(p), quote[0][1])]): alti += [z + (w - z) * (cum[k] - cum[i]) / (cum[j] - cum[i]) for k in range(i, j)]
    p = [(x, y, z) for (x, y), z in zip(p, alti)]
    p = ring(p, D); m = len(p)
    for q in range(20):   # le quote cambiano con dolcezza; ingressi e uscite di curva appena sfumati
        s = [tuple(b * .5 + (a + c) * .25 for a, b, c in zip(p[i - 1], p[i], p[(i + 1) % m])) for i in range(m)]
        p = s if q < 3 else [(*b[:2], c[2]) for b, c in zip(p, s)]
    x0, y0 = p[0][:2]
    return [[round(x - x0, 1), round(y - y0, 1), round(z, 1)] for x, y, z in ring(p, STEP)]

def dump(tracks):
    return '[\n' + ',\n'.join('{\n' + ',\n'.join(f' {json.dumps(k)}: {json.dumps(v, ensure_ascii=False)}' for k, v in t.items()) + '\n}' for t in tracks) + '\n]\n'

if __name__ == '__main__':
    f = ROOT / 'data/tracks.json'; tracks = json.loads(f.read_text(encoding='utf-8'))
    basi = {b['id']: b for b in json.loads((ROOT / 'tools/piste_base.json').read_text(encoding='utf-8'))}
    if '--tagli' in sys.argv:
        found = json.loads((ROOT / 'data/shortcuts.json').read_text())
        for t in tracks:
            if t['id'] in basi and found.get(t['id']): t['shortcuts'] = [{**c, 'surface': 'taglio_fango'} for c in found[t['id']]]
    else:
        for t in tracks:
            if t['id'] not in basi: continue
            b = basi[t['id']]; t['points'] = build(b['angoli'])
            for k in CAMPI:
                if k in b: t[k] = b[k]
    f.write_text(dump(tracks), encoding='utf-8')

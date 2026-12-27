"""Rende tortuose le otto piste originali: aggiunge serpentine e tornanti ai tratti dolci di tools/piste_base.json. Uso: python3 tools/make_curve.py, poi tests/find_shortcuts.gd
Rampe, ostacoli, cubi e zone restano nello stesso punto della pista. Montecarlo, Spa, Shanghai e Nastro d'Aurora non vengono toccate."""
import json, math, pathlib, bisect, sys
ROOT = pathlib.Path(__file__).resolve().parent.parent
FONDO = {}     # fondo dei tagli diverso da quello normale, pista per pista (data/physics.json, surfaces)
D = 3.0        # passo di lavoro, in metri
STEP = 11.0    # distanza fra i punti scritti nel JSON
# pista -> scala della forma di partenza (piu' piccola, perche' le curve allungano il giro), raggio minimo
PISTE = {'corso_tramonto': (0.92, 15), 'scogliera_azzurra': (0.90, 16), 'bosco_lucciole': (0.92, 14.5), 'vetta_cristallo': (0.88, 17), 'cuore_vulcano': (0.95, 14.5),
         'canyon_rosso': (0.92, 15), 'fabbrica_neon': (0.88, 14), 'rovine_perdute': (0.78, 14.5)}
# figure provate in ogni punto, dalla piu' cattiva: (ampiezza, lunghezza d'onda, mezze onde)
FIGURE = [(a, w, h) for a, w, hs in ((38, 170, (4, 3, 2)), (30, 150, (4, 3, 2)), (22, 124, (4, 3, 2)), (15, 100, (4, 3, 2)), (10, 84, (3, 2))) for h in hs]

def cubic(a, b, pre, post, t):
    return 0.5 * (2 * a + (b - pre) * t + (2 * pre - 5 * a + 4 * b - post) * t * t + (-pre + 3 * a - 3 * b + post) * t ** 3)
def dense(pts):
    n = len(pts)
    return [tuple(cubic(pts[i][c], pts[(i + 1) % n][c], pts[i - 1][c], pts[(i + 2) % n][c], k / 24) for c in range(len(pts[0]))) for i in range(n) for k in range(24)]
def ring(pts, step):
    q = pts + pts[:1]; seg = [math.dist(a[:2], b[:2]) for a, b in zip(q, q[1:])]; tot = sum(seg); n = round(tot / step); out = []; k = 0; acc = 0.0
    for i in range(n):
        w = tot * i / n
        while acc + seg[k] < w: acc += seg[k]; k += 1
        t = (w - acc) / max(seg[k], 1e-9); out.append(tuple(a + (b - a) * t for a, b in zip(q[k], q[k + 1])))
    return out
def curvature(p):
    n = len(p); out = []
    for i in range(n):
        a, b, c = p[i - 1], p[i], p[(i + 1) % n]
        d = math.atan2(c[1] - b[1], c[0] - b[0]) - math.atan2(b[1] - a[1], b[0] - a[0])
        out.append(math.remainder(d, math.tau) / max((math.dist(a[:2], b[:2]) + math.dist(b[:2], c[:2])) / 2, 1e-6))
    n = len(out)
    return [(out[i - 1] + out[i] + out[(i + 1) % n]) / 3 for i in range(n)]
def clear(p, lo, hi, gap):
    """Il tratto lo..hi resta lontano dal resto della pista (i ponti, con 5 m di dislivello, vanno bene)?"""
    n = len(p)
    for i in range(lo, hi, 2):
        x, y, z = p[i % n][:3]
        for j in range(0, n, 2):
            arc = abs(j - i % n); arc = min(arc, n - arc) * D
            if arc > 62 and abs(p[j][2] - z) < 6 and math.hypot(p[j][0] - x, p[j][1] - y) < gap: return False
    return True

def build(t, base):
    """Restituisce i punti nuovi e la funzione che porta una posizione 0..1 dal giro vecchio al nuovo."""
    scale, rmin = PISTE[t['id']]
    old = ring(dense(base['points']), D); n = len(old)
    p = [(x * scale, y * scale, z, i / n) for i, (x, y, z) in enumerate(old)]   # il quarto numero ricorda da dove viene il punto
    keep = [(r['at'], 34) for r in base['ramps']]
    gap = (t['width'] + 2 * t['shoulder']) + 5
    limit = t['width'] / 2 + t['shoulder']
    pos = 66.0; side = 1; used = 0
    while True:
        cum = [0.0]
        for a, b in zip(p, p[1:] + p[:1]): cum.append(cum[-1] + math.dist(a[:2], b[:2]))
        tot = cum[-1]
        if pos > tot - 70: break
        done = False
        for amp, wave, halves in FIGURE:
            length = wave * halves / 2; end = pos + length
            if end > tot - 45: continue
            lo, hi = bisect.bisect_left(cum, pos), bisect.bisect_left(cum, end)
            olds = [q[3] for q in p[lo:hi]]
            if any(min(olds) - m / tot < at < max(olds) + m / tot for at, m in keep): continue
            for sg in (side, -side):
                new = list(p)
                for i in range(lo, hi):
                    u = (cum[i] - pos) / length; fade = min(1.0, u * halves / 0.7, (1 - u) * halves / 0.7); fade = fade * fade * (3 - 2 * fade)
                    off = sg * amp * math.sin(math.pi * halves * u) * fade
                    a, b = p[i - 1], p[(i + 1) % len(p)]; h = math.hypot(b[0] - a[0], b[1] - a[1]) or 1
                    new[i] = (p[i][0] + (b[1] - a[1]) / h * off, p[i][1] - (b[0] - a[0]) / h * off, *p[i][2:])
                k = curvature(new); span = range(lo - 3, hi + 3)
                if max(abs(k[i % len(k)]) for i in span) > 1 / (rmin * 0.72): continue
                if not clear(new, lo, hi, gap): continue
                p = new; side = -sg if halves % 2 else sg; pos = end * 1.0; used += 1; done = True
                cum = [0.0]
                for a, b in zip(p, p[1:] + p[:1]): cum.append(cum[-1] + math.dist(a[:2], b[:2]))
                pos = cum[min(hi, len(p) - 1)] + 8
                break
            if done: break
        if not done: pos += 9
    # le quote del tratto allungato si addolciscono, poi si riscrive a passo costante
    p = ring(p, D)
    for _ in range(3000):   # allarga solo le curve piu' strette del consentito
        k = curvature(p); n = len(p); tight = {(i + d) % n for i in range(n) if abs(k[i]) > 1 / (rmin + 1.2) for d in range(-3, 4)}
        if not tight: break
        p = [(*((v * .5 + (a + b) * .25) for v, a, b in zip(p[i][:3], p[i - 1][:3], p[(i + 1) % n][:3])), p[i][3]) if i in tight else p[i] for i in range(n)]
    p = ring(p, D)
    q = ring(p, STEP)
    where = [(b[3], i / len(p)) for i, b in enumerate(p)]; where = [(0.0, 0.0)] + [w for a, w in zip(where, where[1:]) if w[0] > a[0]] + [(1.0, 1.0)]
    def move(at):
        i = max(1, bisect.bisect_left(where, (at, 0))); a, b = where[i - 1], where[min(i, len(where) - 1)]
        return round(a[1] + (b[1] - a[1]) * (at - a[0]) / max(b[0] - a[0], 1e-9), 4)
    x0, y0 = q[0][:2]
    return [[round(x - x0, 1), round(y - y0, 1), round(z, 1)] for x, y, z, _ in q], move, used

def twist(pts):
    p = ring(dense([tuple(q[:3]) for q in pts]), D); k = curvature(p); L = len(p) * D
    return L, sum(abs(c) for c in k) * D / L * 1000 / math.tau, 1 / max(abs(c) for c in k), sum(abs(c) > 1 / 40 for c in k) / len(k)

def dump(tracks):
    return '[\n' + ',\n'.join('{\n' + ',\n'.join(f' {json.dumps(k)}: {json.dumps(v, ensure_ascii=False)}' for k, v in t.items()) + '\n}' for t in tracks) + '\n]\n'

if __name__ == '__main__':
    f = ROOT / 'data/tracks.json'; tracks = json.loads(f.read_text(encoding='utf-8'))
    if '--tagli' in sys.argv:
        found = json.loads((ROOT / 'data/shortcuts.json').read_text())
        for t in tracks:
            if t['id'] in PISTE and found.get(t['id']): t['shortcuts'] = [{**c, 'surface': FONDO.get(t['id'], 'taglio_fango')} for c in found[t['id']]]
        f.write_text(dump(tracks), encoding='utf-8'); sys.exit()
    bf = ROOT / 'tools/piste_base.json'
    if not bf.exists(): bf.write_text(dump([{k: t[k] for k in ('id', 'points', 'ramps', 'pads', 'obstacles', 'item_rows', 'zones') if k in t} for t in tracks if t['id'] in PISTE]), encoding='utf-8')
    bases = {b['id']: b for b in json.loads(bf.read_text(encoding='utf-8'))}
    for t in tracks:
        if t['id'] not in PISTE: continue
        b = json.loads(json.dumps(bases[t['id']])); before = twist(b['points'])
        t['points'], move, used = build(t, b)
        for key in ('ramps', 'pads', 'obstacles'): t[key] = [{**o, 'at': move(o['at'])} for o in b[key]]
        t['item_rows'] = [move(a) for a in b['item_rows']]
        if 'zones' in b: t['zones'] = [{**z, 'at': move(z['at']), 'to': move(z['to'])} for z in b['zones']]
        after = twist(t['points'])
        print('%-18s figure %2d | lunghezza %4.0f -> %4.0f | giri di volante per km %.1f -> %.1f | raggio min %4.1f -> %4.1f | in curva stretta %2.0f%% -> %2.0f%%' % (t['id'], used, before[0], after[0], before[1], after[1], before[2], after[2], before[3] * 100, after[3] * 100))
    f.write_text(dump(tracks), encoding='utf-8')

"""Mette per terra le strisce dello scatto (campo "pads" di data/tracks.json) su tutte le piste. Uso: python3 tools/make_strisce.py, dopo gli altri generatori di piste.
Cerca i rettilinei e sta lontano da curve, rampe, gradoni, atterraggi, ostacoli, cubi, scorciatoie, ghiaccio e griglia di partenza, guardando la pista nei due versi (A sorpresa la percorre anche al contrario).
Una striscia copre solo un lato della strada: per prenderla bisogna spostarsi, e l'altro lato resta libero."""
import json, pathlib
from make_curve import curvature, dense, dump, ring
ROOT = pathlib.Path(__file__).resolve().parent.parent
LARGA, LUNGA = 3.4, 10.0
OGNI = 370.0      # metri di pista per striscia
LONTANE = 150.0   # distanza minima fra due strisce
ALMENO = 4        # dove le distanze di sicurezza ne lasciano meno, si accorciano
PASSO = 2.0

def libera(t, lungo, s, stretto=1.0):
    """Vero se una striscia che comincia a s metri non disturba e non e' disturbata da altro."""
    def vicino(at, prima, dopo):
        d = (s + LUNGA / 2 - at * lungo + lungo / 2) % lungo - lungo / 2
        return -prima * stretto < d < dopo * stretto
    if vicino(0.0, 70, 45): return False
    if any(vicino(x, 16, 16) for x in t['item_rows']): return False
    if any(vicino(o['at'], 26 / stretto, 26 / stretto) for o in t['obstacles']): return False   # questa distanza non si accorcia mai: lo scatto finirebbe addosso all'ostacolo
    for r in t['ramps']:
        lunga = r['volo'] - 40 if r.get('volo') else 75 if r.get('salto') else 45   # il volo, in un verso o nell'altro
        if vicino(r['at'], r['len'] + min(lunga, 75), lunga): return False
    if any(vicino(x, 26, 26) for c in t['shortcuts'] for x in (c['from'], c['to'])): return False
    if any(vicino(z['at'] + (z['to'] - z['at']) * q / 8, 20, 20) for z in t.get('rilievi', []) if z['tipo'] == 'gradoni' for q in range(9)): return False   # li' i kart si staccano da terra
    return not any(z['at'] * lungo - 30 < s < z['to'] * lungo + 30 for z in t.get('zones', []))

def strisce(t):
    p = ring(dense([tuple(q) for q in t['points']]), PASSO); k = [abs(c) for c in curvature(p)]; n = len(p); lungo = n * PASSO
    quante = max(2, round(lungo / OGNI)); scelte = []
    # quanto e' dritta la strada attorno: conta il punto peggiore nei 45 m prima e dopo
    peggio = [max(k[(i + q) % n] for q in range(-22, 26)) for i in range(n)]
    for limite, stretto in ((1 / 220, 1.0), (1 / 120, 1.0), (1 / 70, 1.0), (1 / 45, 1.0), (1 / 70, 0.7), (1 / 45, 0.6), (1 / 32, 0.6)):
        if stretto < 1.0 and len(scelte) >= ALMENO: break
        for i in sorted(range(n), key=lambda i: (round(peggio[i], 4), i)):
            if len(scelte) >= (quante if stretto == 1.0 else ALMENO) or peggio[i] > limite: break
            s = i * PASSO
            if all(min(abs(s - x), lungo - abs(s - x)) >= LONTANE * stretto for x in scelte) and libera(t, lungo, s, stretto): scelte.append(s)
    lato = t['width'] / 2 * 0.5
    return [{'at': round(s / lungo, 4), 'lat': round(lato * (1 if q % 2 else -1), 1), 'w': LARGA, 'len': LUNGA} for q, s in enumerate(sorted(scelte))]

if __name__ == '__main__':
    f = ROOT / 'data/tracks.json'; tracks = json.loads(f.read_text(encoding='utf-8'))
    for t in tracks:
        t['pads'] = strisce(t); print('%-18s %d strisce' % (t['id'], len(t['pads'])), [x['at'] for x in t['pads']])
    f.write_text(dump(tracks), encoding='utf-8')

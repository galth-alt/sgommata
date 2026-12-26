"""Converte i tracciati reali di Spa e Shanghai nel formato di data/tracks.json. Uso: python3 tools/make_circuiti.py
Forma: tools/circuiti/*.geojson da bacinger/f1-circuits (licenza MIT, vedi art/menu/Tracciato_LICENSE.txt). Le quote sono approssimate a mano, in metri di gioco."""
import json, math, pathlib
from make_montecarlo import refine, ring, STEP
ROOT = pathlib.Path(__file__).resolve().parent.parent
# file, scala, quote {punto: metri}, tratti ridisegnati {(primo, ultimo): punti} perche' in scala sarebbero piu' stretti della strada
CIRCUITI = {
    'spa': ('be-1925', 0.5, {0: 22, 4: 24, 8: 20, 11: 12, 14: 6, 17: 9, 21: 16, 24: 28, 31: 46, 41: 47, 45: 44, 52: 39, 62: 30, 70: 22, 82: 13, 98: 5, 108: 2, 118: 3, 122: 5, 131: 11, 139: 15, 146: 19},
            {(141, 150): [(97, 335), (103, 303), (124, 291), (152, 292), (170, 281), (168, 255), (150, 237)]}),
    'shanghai': ('cn-2004', 0.5, {0: 3, 8: 5, 17: 9, 26: 5, 33: 3, 51: 4, 66: 6, 79: 4, 97: 3, 112: 5, 125: 3, 131: 3}, {}),
}

def build(name):
    f, scale, heights, redo = CIRCUITI[name]
    c = json.loads((ROOT / f'tools/circuiti/{f}.geojson').read_text())['features'][0]['geometry']['coordinates']
    lo, la = c[0]; real = [((a - lo) * 111320 * math.cos(math.radians(la)), (la - b) * 110540) for a, b in c]
    if math.dist(real[0], real[-1]) < 1: real.pop()
    cum = [0.0]
    for a, b in zip(real, real[1:] + real[:1]): cum.append(cum[-1] + math.dist(a, b))
    keys = sorted(heights) + [len(real)]
    def height(i):
        a = max(k for k in keys if k <= i); b = min(k for k in keys if k > i)
        return heights[a] + (heights.get(b, heights[0]) - heights[a]) * (cum[i] - cum[a]) / (cum[b] - cum[a])
    pts = []
    for i in range(len(real)):
        cut = next((r for r in redo if r[0] <= i <= r[1]), None)
        if cut is None: pts.append((*real[i], height(i)))
        elif i == cut[0]: pts += [(x, y, height(i)) for x, y in redo[cut]]
    return refine([(x * scale, y * scale, z) for x, y, z in pts], STEP)

if __name__ == '__main__':
    f = ROOT / 'data/tracks.json'; tracks = json.loads(f.read_text(encoding='utf-8'))
    for t in tracks:
        if t['id'] in CIRCUITI: t['points'] = build(t['id'])
    f.write_text('[\n' + ',\n'.join('{\n' + ',\n'.join(f' {json.dumps(k)}: {json.dumps(v, ensure_ascii=False)}' for k, v in t.items()) + '\n}' for t in tracks) + '\n]\n', encoding='utf-8')

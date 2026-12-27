"""Disegna "Nastro d'Aurora", la pista sospesa originale: un nastro senza bordi, tutto curve, che passa sotto se stesso. Uso: python3 tools/make_aurora.py"""
import json, math, pathlib
from make_curve import dump, ring, dense, curvature, D
ROOT = pathlib.Path(__file__).resolve().parent.parent
MIN_R = 15.0
# (x, y, quota): partenza dritta, serpentina, chiocciola che scende, tornanti, passaggio sotto il traguardo alto, risalita a esse
NODI = [(0, 0, 40), (45, 0, 40), (90, 0, 40), (128, 8, 40), (150, 36, 39), (138, 68, 38), (150, 100, 37), (184, 112, 36), (216, 94, 35), (224, 58, 34), (208, 26, 33), (226, -6, 32),
        (262, -10, 31), (286, 18, 30), (280, 54, 29), (292, 88, 28), (322, 108, 27), (326, 144, 26), (298, 168, 25), (262, 160, 24), (232, 142, 23), (200, 158, 22), (192, 192, 21), (160, 208, 20),
        (128, 190, 19), (120, 154, 18), (92, 132, 17), (60, 146, 16), (50, 180, 15), (20, 198, 14), (-12, 182, 13), (-16, 146, 12), (8, 118, 12), (14, 84, 12), (-8, 56, 13), (6, 26, 14),
        (28, -4, 15), (30, -40, 17), (4, -64, 19), (-30, -60, 21), (-58, -82, 23), (-92, -78, 25), (-106, -46, 27), (-86, -16, 29), (-94, 18, 31), (-126, 34, 33), (-158, 18, 35),
        (-164, -20, 37), (-146, -52, 38.5), (-160, -88, 40), (-146, -122, 41), (-108, -130, 42), (-72, -122, 42), (-36, -134, 42), (0, -122, 42), (34, -138, 42), (70, -128, 42), (84, -94, 41.5), (62, -64, 41), (26, -58, 41), (-10, -68, 41), (-46, -56, 41), (-64, -26, 40.5), (-42, -3, 40)]

PISTA = {
    "id": "nastro_aurora", "nome": "Nastro d'Aurora", "tema": "Sospesi fra le luci del nord", "diff": 5, "sospesa": True,
    "width": 15, "shoulder": 1.0, "surface": "asfalto", "pads": [], "ramps": [],
    "obstacles": [{"tipo": "medusa", "at": 0.27, "lat": 0, "amp": 4.5, "period": 5, "phase": 0, "r": 1.2, "h": 2.6}, {"tipo": "medusa", "at": 0.78, "lat": 0, "amp": 4.5, "period": 4.5, "phase": 1.5, "r": 1.2, "h": 2.6}],
    "look": {"cielo": "#070b2a", "orizzonte": "#1f6f78", "suolo": "#12304a", "strada": "#1c2b57", "bordo": "#8dffe0", "sole": [-55, 30], "luce": "#c8dcff", "nebbia": 0.0012, "scenario": "aurora"},
    "brano": "aurora",
    "item_rows": [0.05, 0.17, 0.3, 0.42, 0.55, 0.68, 0.81, 0.93], "laps": 3, "shortcuts": [], "solo_pista": True,
}

def build():
    p = ring(dense([tuple(map(float, q)) for q in NODI]), D)
    for _ in range(4000):   # allarga solo le curve troppo strette
        k = curvature(p); n = len(p); tight = {(i + d) % n for i in range(n) if abs(k[i]) > 1 / (MIN_R + 1.2) for d in range(-3, 4)}
        if not tight: break
        p = [tuple(v * .5 + (a + b) * .25 for v, a, b in zip(p[i], p[i - 1], p[(i + 1) % n])) if i in tight else p[i] for i in range(n)]
    for _ in range(20): p = [(p[i][0], p[i][1], p[i][2] * .5 + (p[i - 1][2] + p[(i + 1) % len(p)][2]) * .25) for i in range(len(p))]
    x0, y0 = p[0][:2]
    return [[round(x - x0, 1), round(y - y0, 1), round(z, 1)] for x, y, z in ring(p, 11.0)]

if __name__ == '__main__':
    f = ROOT / 'data/tracks.json'; tracks = json.loads(f.read_text(encoding='utf-8')); t = {**PISTA, 'points': build()}
    at = next((i for i, x in enumerate(tracks) if x['id'] == t['id']), len(tracks))   # resta al suo posto: il gioco ricorda le piste per posizione
    first = list(tracks[at] if at < len(tracks) else tracks[0])
    tracks[at:at + 1] = [{**{k: t[k] for k in first if k in t}, **{k: v for k, v in t.items() if k not in first}}]
    f.write_text(dump(tracks), encoding='utf-8')

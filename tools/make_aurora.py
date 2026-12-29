"""Disegna "Nastro d'Aurora", la pista sospesa originale: un nastro senza bordi, con rettilinei e curve larghe, che passa sotto se stesso. Uso: python3 tools/make_aurora.py"""
import json, pathlib
from make_curve import build, dump
ROOT = pathlib.Path(__file__).resolve().parent.parent
# [x, y, quota, raggio], come "angoli" in piste_base.json: partenza alta, discesa a curve larghe, passaggio sotto il traguardo, risalita
ANGOLI = [(0, 0, 40, 0), (170, 0, 40, 32), (235, -90, 38, 36), (180, -190, 35, 24), (290, -250, 32, 40), (400, -260, 30, 46), (420, -130, 28, 46), (320, -90, 26, 28), (400, 110, 22, 44), (245, 175, 19, 44),
          (135, 105, 17, 24), (30, 175, 15, 34), (-95, 160, 14, 36), (-65, 72, 13, 22), (80, 58, 13, 24), (105, -115, 15, 44), (20, -200, 20, 30), (55, -310, 26, 26), (-60, -365, 31, 50), (-175, -315, 35, 36),
          (-145, -200, 38, 22), (-240, -115, 40, 38), (-210, 0, 40, 36)]

PISTA = {
    "id": "nastro_aurora", "nome": "Nastro d'Aurora", "tema": "Sospesi fra le luci del nord", "diff": 5, "sospesa": True,
    "width": 17, "shoulder": 1.0, "surface": "asfalto", "ramps": [],
    "obstacles": [{"tipo": "medusa", "at": 0.3119, "lat": 0, "amp": 4.5, "period": 5, "phase": 0, "r": 1.2, "h": 2.6}, {"tipo": "medusa", "at": 0.7125, "lat": 0, "amp": 4.5, "period": 4.5, "phase": 1.5, "r": 1.2, "h": 2.6}],
    "look": {"cielo": "#070b2a", "orizzonte": "#1f6f78", "suolo": "#12304a", "strada": "#1c2b57", "bordo": "#8dffe0", "sole": [-55, 30], "luce": "#c8dcff", "nebbia": 0.0012, "scenario": "aurora"},
    "brano": "aurora",
    "item_rows": [0.0285, 0.1121, 0.2243, 0.3333, 0.42, 0.5729, 0.6738, 0.8716], "laps": 3, "shortcuts": [], "solo_pista": True,
}

if __name__ == '__main__':
    f = ROOT / 'data/tracks.json'; tracks = json.loads(f.read_text(encoding='utf-8')); t = {**PISTA, 'points': build(ANGOLI)}
    at = next((i for i, x in enumerate(tracks) if x['id'] == t['id']), len(tracks))   # resta al suo posto: il gioco ricorda le piste per posizione
    first = list(tracks[at] if at < len(tracks) else tracks[0])
    t['pads'] = tracks[at]['pads'] if at < len(tracks) else []   # le strisce le mette make_strisce.py
    tracks[at:at + 1] = [{**{k: t[k] for k in first if k in t}, **{k: v for k, v in t.items() if k not in first}}]
    f.write_text(dump(tracks), encoding='utf-8')

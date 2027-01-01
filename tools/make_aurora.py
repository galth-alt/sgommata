"""Disegna "Nastro d'Arcobaleno", la pista sospesa originale: un nastro senza bordi, con rettilinei e curve larghe, che passa sotto se stesso. Uso: python3 tools/make_aurora.py"""
import json, pathlib
from make_curve import build, dump
ROOT = pathlib.Path(__file__).resolve().parent.parent
# [x, y, quota, raggio], come "angoli" in piste_base.json: partenza alta, discesa a curve larghe, passaggio sotto il traguardo, risalita.
# La salita verso la grande rampa e il dirupo che la segue li aggiunge "rilievi"; le posizioni sono metri / lunghezza del giro
ANGOLI = [(0, 0, 40, 0), (170, 0, 40, 32), (235, -90, 38, 36), (180, -190, 35, 24), (270, -330, 34, 40), (440, -340, 32, 44), (440, 200, 19, 44), (245, 175, 18, 44),
          (135, 105, 17, 24), (30, 175, 15, 34), (-95, 160, 14, 36), (-65, 72, 13, 22), (80, 58, 13, 24), (105, -115, 15, 44), (20, -200, 20, 30), (55, -310, 26, 26), (-60, -365, 31, 50), (-175, -315, 35, 36),
          (-145, -200, 38, 22), (-240, -115, 40, 38), (-210, 0, 40, 36)]

PISTA = {
    "id": "nastro_aurora", "nome": "Nastro d'Arcobaleno", "tema": "Sospesi fra gli arcobaleni", "diff": 5, "sospesa": True,
    "width": 17, "shoulder": 1.0, "surface": "asfalto", "ramps": [{"at": 0.2594, "h": 3.0, "len": 18, "salto": True, "volo": 420.0, "gravita": 2.85}],   # la grande planata: dieci secondi a 150 cc
    "obstacles": [{"tipo": "medusa", "at": 0.4214, "lat": 0, "amp": 4.5, "period": 5, "phase": 0, "r": 1.2, "h": 2.6}, {"tipo": "medusa", "at": 0.7333, "lat": 0, "amp": 4.5, "period": 4.5, "phase": 1.5, "r": 1.2, "h": 2.6}, {"tipo": "medusa", "at": 0.2877, "lat": 0, "amp": 6.0, "period": 6.5, "phase": 0, "r": 1.5, "h": 7.0, "aereo": True}, {"tipo": "medusa", "at": 0.3066, "lat": 0, "amp": 6.0, "period": 5.5, "phase": 2, "r": 1.5, "h": 7.0, "aereo": True}, {"tipo": "medusa", "at": 0.3255, "lat": 0, "amp": 6.0, "period": 6, "phase": 4, "r": 1.5, "h": 7.0, "aereo": True}],
    "rilievi": [{"tipo": "dirupo", "at": 0.0943, "to": 0.2789, "alto": 50.0, "scarpata": 60.0}, {"tipo": "onde", "at": 0.4478, "to": 0.4748, "alto": 1.3, "n": 2}],
    "pieghe": [{"at": 0.2138, "to": 0.2308, "gradi": 14, "raccordo": 36}, {"at": 0.3755, "to": 0.3943, "gradi": 14, "raccordo": 26}, {"at": 0.5478, "to": 0.5667, "gradi": 16, "raccordo": 28}, {"at": 0.8201, "to": 0.834, "gradi": 12, "raccordo": 22}, {"at": 0.9302, "to": 0.9415, "gradi": 12, "raccordo": 22}],
    "look": {"cielo": "#070b2a", "orizzonte": "#5a4a9a", "suolo": "#12304a", "strada": "#1c2b57", "bordo": "#8dffe0", "sole": [-55, 30], "luce": "#c8dcff", "nebbia": 0.0012, "scenario": "aurora"},
    "brano": "aurora",
    "item_rows": [0.0283, 0.1119, 0.1887, 0.2428, 0.4088, 0.5031, 0.6038, 0.6604, 0.7673, 0.8805], "laps": 3, "shortcuts": [], "solo_pista": True,
}

if __name__ == '__main__':
    f = ROOT / 'data/tracks.json'; tracks = json.loads(f.read_text(encoding='utf-8')); t = {**PISTA, 'points': build(ANGOLI)}
    at = next((i for i, x in enumerate(tracks) if x['id'] == t['id']), len(tracks))   # resta al suo posto: il gioco ricorda le piste per posizione
    first = list(tracks[at] if at < len(tracks) else tracks[0])
    t['pads'] = tracks[at]['pads'] if at < len(tracks) else []   # le strisce le mette make_strisce.py
    tracks[at:at + 1] = [{**{k: t[k] for k in first if k in t}, **{k: v for k, v in t.items() if k not in first}}]
    f.write_text(dump(tracks), encoding='utf-8')

"""Scrive data/arene.json: le arene di Battaglia e Bomba.
Un'arena e' un anello di strada larghissimo attorno a un'isola centrale: cosi' bordi, cubi, disegno e rete sono gli stessi delle piste.
Uso: python3 tools/make_arene.py"""
import json, math, pathlib
R = pathlib.Path(__file__).resolve().parent.parent
tracks = {t['id']: t for t in json.loads((R / 'data/tracks.json').read_text(encoding='utf-8'))}


def ring(r, n=22, power=2.0):
    """Cerchio (power 2) o quadrato stondato (power > 2)."""
    out = []
    for i in range(n):
        a = -math.tau * i / n
        c, s = math.cos(a), math.sin(a)
        k = (abs(c) ** power + abs(s) ** power) ** (-1.0 / power)
        out.append([round(r * k * c, 1), round(r * k * s, 1), 0.0])
    return out


def stadium(r, straight):
    out = []
    h = straight / 2
    for i in range(4):
        out.append([round(-h + straight * i / 4, 1), round(r, 1), 0.0])
    for i in range(9):
        a = math.pi / 2 - math.pi * i / 9
        out.append([round(h + r * math.cos(a), 1), round(r * math.sin(a), 1), 0.0])
    for i in range(4):
        out.append([round(h - straight * i / 4, 1), round(-r, 1), 0.0])
    for i in range(9):
        a = -math.pi / 2 - math.pi * i / 9
        out.append([round(-h + r * math.cos(a), 1), round(r * math.sin(a), 1), 0.0])
    return out


def arena(id_, name, theme, like, points, width, rows, centre, colours):
    t = tracks[like]
    look = dict(t['look'], **colours)
    return {'id': id_, 'nome': name, 'tema': theme, 'arena': True, 'paesaggio': like, 'centro': centre, 'diff': 1, 'width': width, 'shoulder': 1.5,
            'surface': 'asfalto', 'points': points, 'pads': [], 'ramps': [], 'obstacles': [], 'look': look,
            'item_rows': [round((i + 0.5) / rows, 4) for i in range(rows)], 'laps': 1, 'shortcuts': [], 'solo_pista': True, 'brano': t['brano']}


out = [
    arena('piazza_tramonto', 'Piazza Tramonto', 'La piazza della fontana', 'corso_tramonto', ring(34), 44, 6, 'fountain', {}),
    arena('cratere', 'Il Cratere', 'Sul bordo del vulcano', 'cuore_vulcano', ring(36, 24, 2.5), 42, 6, '', {}),
    arena('ovale_neon', 'Ovale Neon', 'Il piazzale della fabbrica', 'fabbrica_neon', stadium(30, 44), 38, 7, '', {}),
]
(R / 'data/arene.json').write_text('[\n' + ',\n'.join(json.dumps(a, ensure_ascii=False) for a in out) + '\n]\n', encoding='utf-8')
print(len(out), 'arene')

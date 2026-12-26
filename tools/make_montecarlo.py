"""Converte il tracciato reale di Monaco nel formato di data/tracks.json (pista "montecarlo"). Uso: python3 tools/make_montecarlo.py
Forma: dati di bacinger/f1-circuits (licenza MIT, vedi art/menu/Tracciato_LICENSE.txt), in metri attorno al traguardo; x = est, y = sud. Le quote sono approssimate a mano."""
import json, math, pathlib
SCALE = 0.75   # 3337 m reali -> giro di durata simile alle altre piste
MIN_R = 13.0   # raggio minimo per i kart: i tornanti veri, ridotti in scala, sarebbero piu' stretti della strada
STEP = 12.0    # distanza fra i punti scritti nel JSON
REAL = [(530, -520), (529, -530), (531, -539), (537, -551), (542, -560), (559, -581), (646, -698), (652, -707), (661, -709), (672, -706), (679, -700), (685,
-690), (686, -679), (686, -670), (687, -663), (691, -654), (697, -647), (706, -634), (713, -622), (715, -614), (719, -610), (724, -608), (730, -610),
(735, -615), (736, -622), (733, -627), (725, -633), (703, -661), (699, -668), (699, -675), (701, -680), (704, -685), (714, -690), (731, -694), (740,
-697), (749, -701), (761, -706), (775, -707), (783, -703), (785, -692), (783, -626), (772, -558), (762, -515), (750, -484), (730, -449), (706, -419),
(673, -383), (624, -353), (596, -339), (540, -313), (503, -301), (448, -288), (412, -282), (393, -279), (390, -273), (390, -268), (389, -263), (386,
-257), (378, -255), (367, -253), (355, -260), (348, -260), (249, -247), (199, -240), (154, -233), (141, -231), (133, -230), (127, -224), (117, -205),
(109, -187), (103, -169), (100, -156), (97, -134), (97, -96), (97, -86), (100, -80), (106, -73), (118, -64), (127, -57), (130, -48), (132, -37), (146,
45), (149, 59), (151, 64), (150, 70), (147, 75), (139, 80), (131, 84), (129, 89), (130, 101), (139, 127), (148, 147), (156, 163), (171, 184), (189,
202), (202, 210), (217, 216), (225, 220), (228, 224), (233, 237), (231, 244), (224, 248), (194, 256), (177, 258), (166, 259), (156, 257), (150, 252),
(146, 249), (146, 239), (145, 232), (142, 223), (125, 203), (113, 183), (103, 168), (93, 140), (70, 62), (64, 36), (60, 10), (54, -30), (50, -81),
(50, -114), (51, -140), (54, -167), (59, -185), (64, -202), (67, -212), (69, -221), (68, -234), (68, -243), (70, -248), (77, -251), (94, -255), (110,
-256), (130, -258), (160, -262), (185, -266), (251, -286), (287, -296), (321, -301), (344, -303), (362, -309), (414, -334), (436, -343), (470, -350),
(497, -354), (524, -359), (539, -364), (557, -375), (573, -391), (581, -405), (585, -420), (585, -435), (582, -449), (576, -464), (569, -479), (557,
-488), (546, -499), (541, -503), (535, -509)]
# Il tornante Loews vero ha i due rami a 15 m: con strada larga e in scala si sovrapporrebbero. Qui e' ridisegnato piu' aperto (punti 14..36).
HAIRPIN = [(685, -664), (683, -645), (691, -624), (705, -603), (724, -593), (742, -602), (748, -621), (739, -640), (727, -656), (724, -671), (733, -685), (752, -694)]
# indice in REAL -> quota in metri di gioco (Santa Devota 129, Casino 156, Mirabeau 8, tornante 20, Portier 37, porto 53..101)
HEIGHTS = {118: 5, 129: 7, 147: 34, 151: 37, 0: 38, 5: 34, 8: 29, 14: 24, 18: 20, 24: 15, 31: 9, 37: 6, 45: 5, 53: 3, 101: 4, 107: 5}
START = 118    # il traguardo e' poco dopo questo punto

def ring(pts, step):
    """Ricampiona un anello di (x, y, quota) a passo costante."""
    q = pts + pts[:1]; seg = [math.dist(a[:2], b[:2]) for a, b in zip(q, q[1:])]; tot = sum(seg); n = round(tot / step); out = []; k = 0; acc = 0.0
    for i in range(n):
        w = tot * i / n
        while acc + seg[k] < w: acc += seg[k]; k += 1
        t = (w - acc) / seg[k]; out.append(tuple(a + (b - a) * t for a, b in zip(q[k], q[k + 1])))
    return out

def radius(p, i, k=2):
    a, b, c = p[i - k][:2], p[i][:2], p[(i + k) % len(p)][:2]
    area = abs((b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0]))
    return math.dist(a, b) * math.dist(b, c) * math.dist(a, c) / max(2 * area, 1e-9)

def build():
    n = len(REAL); keys = sorted((i - START) % n for i in HEIGHTS); h = {(i - START) % n: v for i, v in HEIGHTS.items()}; pts = []
    cum = [0.0]
    for j in range(n): cum.append(cum[-1] + math.dist(REAL[(START + j) % n], REAL[(START + j + 1) % n]))
    def height(j):
        a = max(k for k in keys if k <= j); b = min((k for k in keys if k > j), default=n); hb = h.get(b, h[0])
        return h[a] + (hb - h[a]) * (cum[j] - cum[a]) / (cum[b] - cum[a])
    for j in range(n):
        i = (START + j) % n
        if i == 14:
            z0, z1 = height(j), height((37 - START) % n)
            pts += [(x, y, z0 + (z1 - z0) * k / len(HAIRPIN)) for k, (x, y) in enumerate(HAIRPIN)]
        elif not 14 < i < 37: pts.append((*REAL[i], height(j)))
    return refine([(x * SCALE, y * SCALE, z) for x, y, z in pts], STEP)

def refine(pts, step):
    """Allarga le curve troppo strette, addolcisce le quote e porta il primo punto in (0, 0). La usa anche make_circuiti.py."""
    p = ring(pts, 3.0)
    for _ in range(4000): # ammorbidisce solo dove il raggio e' troppo piccolo
        tight = {(i + d) % len(p) for i in range(len(p)) if radius(p, i) < MIN_R for d in range(-3, 4)}
        if not tight: break
        p = [tuple(v * .5 + (a + b) * .25 for v, a, b in zip(p[i], p[i - 1], p[(i + 1) % len(p)])) if i in tight else p[i] for i in range(len(p))]
    for _ in range(12): p = [(p[i][0], p[i][1], p[i][2] * .5 + (p[i - 1][2] + p[(i + 1) % len(p)][2]) * .25) for i in range(len(p))]
    x0, y0 = p[0][:2]
    return [[round(x - x0, 1), round(y - y0, 1), round(z, 1)] for x, y, z in ring(p, step)]

if __name__ == '__main__':
    f = pathlib.Path(__file__).resolve().parent.parent / 'data/tracks.json'; tracks = json.loads(f.read_text(encoding='utf-8'))
    next(t for t in tracks if t['id'] == 'montecarlo')['points'] = build()
    f.write_text('[\n' + ',\n'.join('{\n' + ',\n'.join(f' {json.dumps(k)}: {json.dumps(v, ensure_ascii=False)}' for k, v in t.items()) + '\n}' for t in tracks) + '\n]\n', encoding='utf-8')

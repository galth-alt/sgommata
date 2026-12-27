class_name Forme
## Forme organiche per il paesaggio: rocce scolpite, chiome, conifere, fronde, scarpate a strati. Tutte sono funzioni pure: stesso seme, stessa forma.
## Il colore varia nei vertici (piu' scuro in basso e all'interno): la forma si legge anche senza ombre.

## Rumore morbido -1..1 fatto di seni: costa poco e non dipende da generatori casuali.
static func noise(p: Vector3) -> float:
	return (sin(p.x * 1.7 + p.y * 2.3 + sin(p.z * 1.9)) + sin(p.y * 1.3 - p.z * 2.1 + sin(p.x * 2.7) * 1.3) + sin(p.z * 2.9 + p.x * 0.9 + p.y * 1.1)) / 3.0

static func _shade(c: Color, f: float) -> Color:
	return c.lightened(f) if f > 0.0 else c.darkened(-f)

## Masso sfaccettato: piani netti, base larga, faccia superiore chiara.
static func stone(k: MeshKit, at: Vector3, size: Vector3, col: Color, yaw := 0.0, seg := 8, rings := 5, rough := 0.2) -> void:
	col = Materia.di(col, Materia.ROCCIA)
	var b := Basis(Vector3.UP, yaw)
	var sd := Vector3(at.x * 0.7 + yaw, at.y + size.x, at.z * 0.6 + size.y)
	var pts: Array[Vector3] = []
	for r in rings + 1:
		var la := -PI / 2 + PI * r / rings
		for s in seg:
			var lo := TAU * (s + (0.5 if r % 2 else 0.0)) / seg
			var u := Vector3(cos(la) * cos(lo), sin(la), cos(la) * sin(lo))
			var d := 1.0 + rough * noise(u * 2.4 + sd) + rough * 0.5 * noise(u * 5.1 - sd)
			u.y = maxf(u.y, -0.72) # poggia in piano
			pts.append(u * d)
	for r in rings:
		for s in seg:
			var a := pts[r * seg + s]; var c := pts[r * seg + (s + 1) % seg]
			var d := pts[(r + 1) * seg + s]; var e := pts[(r + 1) * seg + (s + 1) % seg]
			for t: Array in ([[a, c, d], [c, e, d]] if r % 2 == 0 else [[a, c, e], [a, e, d]]):
				var mid: Vector3 = (t[0] + t[1] + t[2]) / 3.0
				outward(k, at + b * (t[0] * size * 0.5), at + b * (t[1] * size * 0.5), at + b * (t[2] * size * 0.5), at, _shade(col, mid.y * 0.16 + noise(mid * 6.0 + sd) * 0.08))

## Triangolo con la faccia che guarda via da center.
static func outward(k: MeshKit, a: Vector3, b: Vector3, c: Vector3, center: Vector3, col: Color) -> void:
	if (c - a).cross(b - a).length_squared() < 1e-9:
		return
	if (c - a).cross(b - a).dot((a + b + c) / 3.0 - center) < 0.0:
		k.tri(a, c, b, col)
	else:
		k.tri(a, b, c, col)

## Chioma: massa morbida e irregolare, scura sotto e chiara dove prende il sole.
static func foliage(k: MeshKit, at: Vector3, size: Vector3, col: Color, seg := 11, rings := 7, rough := 0.17) -> void:
	var base := k.p.size()
	var sd := at * 0.37 + size
	col = Materia.di(col, Materia.FOGLIE)
	for r in rings + 1:
		var la := -PI / 2 + PI * r / rings
		for s in seg + 1:
			var lo := TAU * (s % seg) / seg
			var u := Vector3(cos(la) * cos(lo), sin(la), cos(la) * sin(lo))
			var n := noise(u * 3.3 + sd)
			var d := 1.0 + rough * n + rough * 0.7 * noise(u * 7.7 - sd) * cos(la)
			k.p.append(at + u * d * size * 0.5)
			k.n.append((u + Vector3(0, 0.35, 0)).normalized())
			k.c.append(_shade(col, u.y * 0.2 + n * 0.12 - 0.03))
	k._grid(base, rings, seg)

## Un palco di conifera: rami a stella che pendono in punta.
static func tier(k: MeshKit, at: Vector3, r: float, h: float, col: Color, tip: Color, branches := 7, turn := 0.0) -> void:
	var base := k.p.size()
	var seg := branches * 2
	col = Materia.di(col, Materia.FOGLIE)
	tip = Materia.di(tip, Materia.FOGLIE)
	for row in 4:
		for s in seg + 1:
			var out := (s % seg) % 2 == 0
			var a := TAU * (s % seg) / seg + turn
			var u := Vector3(cos(a), 0, sin(a))
			var jag := 1.0 + 0.1 * sin((s % seg) * 5.3 + turn * 7.0)
			var q: Vector2 = [Vector2(0.02, 1.0), Vector2(0.42, 0.42), Vector2((1.0 if out else 0.66) * jag, -0.06 if out else 0.08), Vector2(0.25, 0.14)][row]
			k.p.append(at + u * q.x * r + Vector3(0, q.y * h, 0))
			k.n.append((u * 0.75 + Vector3(0, 0.6 if row < 3 else -0.8, 0)).normalized())
			k.c.append([_shade(col, 0.08), col, tip if out else col.darkened(0.22), col.darkened(0.42)][row])
	k._grid(base, 3, seg)

## Foglia lunga ad arco con la piega al centro e il margine frastagliato. Si vede da sopra e da sotto.
static func frond(k: MeshKit, at: Vector3, yaw: float, l: float, w: float, rise: float, fall: float, col: Color, parts := 6) -> void:
	col = Materia.di(col, Materia.FOGLIE)
	var f := Vector3(cos(yaw), 0, sin(yaw)); var side := Vector3(-f.z, 0, f.x)
	for face: float in [1.0, -1.0]:
		var base := k.p.size()
		for i in parts + 1:
			var x := float(i) / parts
			var mid := at + f * l * x * (1.0 - 0.18 * x) + Vector3(0, rise * sin(x * PI * 0.5) - fall * x * x, 0)
			var half := w * sin(PI * (0.12 + 0.86 * x)) * (1.0 if i % 2 else 0.74)
			for s in 3:
				k.p.append(mid + side * (s - 1) * half - Vector3(0, half * 0.45 * absf(s - 1.0), 0))
				k.n.append((Vector3(0, 1, 0) + side * (s - 1) * 0.5) * face)
				k.c.append(_shade(col, (0.1 if s == 1 else -0.06) + x * 0.14 - (0.18 if face < 0.0 else 0.0)))
		for i in parts:
			for s in 2:
				var q := base + i * 3 + s
				k._face(q, q + 1, q + 4)
				k._face(q, q + 4, q + 3)

## Fusto curvo con anelli.
static func trunk(k: MeshKit, a: Vector3, b: Vector3, bend: Vector3, r0: float, r1: float, col: Color, rows := 9, seg := 9) -> void:
	var base := k.p.size()
	col = Materia.di(col, Materia.LEGNO)
	for i in rows * 2 + 1:
		var x := i / (rows * 2.0)
		var at := a.lerp(b, x) + bend * sin(x * PI)
		var r := lerpf(r0, r1, sqrt(x)) * (1.12 if i % 2 == 0 else 0.92)
		for s in seg + 1:
			var u := Vector3(cos(TAU * s / seg), 0, sin(TAU * s / seg))
			k.p.append(at + u * r)
			k.n.append((u + Vector3(0, 0.3 if i % 2 else -0.2, 0)).normalized())
			k.c.append(_shade(col, 0.07 if i % 2 == 0 else -0.12))
	k._grid(base, rows * 2, seg)

## Scarpata, faraglione o cima: strati che sporgono e rientrano, spaccature verticali, facce nette.
## cols = colori dal basso; r1 = raggio in alto (0 = punta); cap = colore della cima; white = da che altezza (0..1) e' innevata.
static func crag(k: MeshKit, at: Vector3, h: float, r0: float, r1: float, cols: Array, seg := 14, rows := 7, rough := 0.16, cap := Color.TRANSPARENT, white := 2.0) -> void:
	var sd := Vector3(at.x * 0.31 + h, r0, at.z * 0.27)
	var rowsp: Array = []
	for i in rows + 1:
		var f := float(i) / rows
		var row: Array[Vector3] = []
		for s in seg:
			var a := TAU * s / seg
			var u := Vector3(cos(a), 0, sin(a))
			var split := pow(absf(sin(a * 2.5 + sd.x)), 6.0) * 0.55 # poche spaccature profonde
			var d := 1.0 + rough * noise(u * 2.6 + sd + Vector3(0, f * 3.0, 0)) - rough * split + (rough * 0.35 if i % 2 else 0.0)
			var r := lerpf(r0, r1, f if r1 > 0.5 else pow(f, 0.8)) * d
			row.append(at + u * r + Vector3(0, h * f + (rough * r0 * 0.25 * noise(u * 4.0 + sd * 1.7) if i > 0 and i < rows else 0.0), 0))
		rowsp.append(row)
	for i in rows:
		for s in seg:
			var a: Vector3 = rowsp[i][s]; var b: Vector3 = rowsp[i][(s + 1) % seg]
			var c: Vector3 = rowsp[i + 1][(s + 1) % seg]; var d: Vector3 = rowsp[i + 1][s]
			var f := (i + 0.5) / rows
			var col := Materia.di(Color(cols[i % cols.size()] if r1 > 0.5 else cols[mini(int(f * cols.size()), cols.size() - 1)]), Materia.ROCCIA)
			if f + noise(a * 0.2 + sd) * 0.12 > white:
				col = Materia.di(Color("eef6fb"), Materia.NEVE)
			var center := at + Vector3(0, h * f, 0) - Vector3(0, h * 0.2 if r1 < 0.5 else 0.0, 0)
			outward(k, a, b, c, center, _shade(col, noise(a * 0.5 + sd) * 0.1 + (0.05 if i % 2 else -0.04)))
			outward(k, a, c, d, center, _shade(col, noise(c * 0.5 + sd) * 0.1 + (0.05 if i % 2 else -0.04)))
	if r1 > 0.2:
		var top := at + Vector3(0, h * 1.015, 0)
		var over := Materia.di(Color(cols[-1]).lightened(0.12), Materia.ROCCIA) if cap.a == 0.0 else Materia.di(cap, Materia.ERBA)
		for s in seg:
			outward(k, rowsp[rows][s], rowsp[rows][(s + 1) % seg], top, at, _shade(over, 0.05 * sin(s * 2.0)))

## Scatola con gli spigoli smussati: prende la luce sui bordi invece di sembrare un cubo.
static func block(k: MeshKit, at: Vector3, s: Vector3, col: Color, yaw := 0.0) -> void:
	var b := Basis(Vector3.UP, yaw)
	var h := s * 0.5
	var c := clampf(minf(s.x, minf(s.y, s.z)) * 0.07, 0.05, 0.22)
	var edge := col.lightened(0.09)
	for ax in 3: # sei facce rientrate
		var u := (ax + 1) % 3; var w := (ax + 2) % 3
		for sg: float in [-1.0, 1.0]:
			var q: Array[Vector3] = []
			for e: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var v := Vector3.ZERO
				v[ax] = sg * h[ax]; v[u] = e.x * (h[u] - c); v[w] = e.y * (h[w] - c)
				q.append(at + b * v)
			_side(k, q, at, col)
			for sg2: float in [-1.0, 1.0]: # spigolo fra questa faccia e quella dell'asse dopo
				var r: Array[Vector3] = []
				for e: Vector2 in [Vector2(0, -1), Vector2(0, 1), Vector2(1, 1), Vector2(1, -1)]:
					var v := Vector3.ZERO
					v[ax] = sg * (h[ax] - c * e.x); v[u] = sg2 * (h[u] - c * (1.0 - e.x)); v[w] = e.y * (h[w] - c)
					r.append(at + b * v)
				_side(k, r, at, edge)

static func _side(k: MeshKit, q: Array[Vector3], center: Vector3, col: Color) -> void:
	if (q[2] - q[0]).cross(q[1] - q[0]).dot((q[0] + q[2]) * 0.5 - center) < 0.0:
		k.quad(q[0], q[3], q[2], q[1], col)
	else:
		k.quad(q[0], q[1], q[2], q[3], col)

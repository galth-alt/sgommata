class_name ItemIcons
## Icone degli oggetti in stile adesivo: forme piene con un solo contorno scuro attorno a tutto. Stessi colori dei modelli 3D di item_art.gd.
## Una funzione _<id> per oggetto, in un riquadro da -1 a 1 (y verso il basso). Le forme si calcolano una volta sola.

const LINE := Color("1d1326")
const EDGE := 0.085
static var _cache := {}

static func has(id: String) -> bool:
	return (ItemIcons as Script).get_script_method_list().any(func(m: Dictionary) -> bool: return m.name == "_" + id)

## Elenco di [punti, colore, contorno] gia' in ordine di disegno: prima tutti i contorni, poi i colori.
static func shapes(id: String) -> Array:
	if not _cache.has(id):
		var raw := []
		(ItemIcons as Script).call("_" + id, raw)
		var out := []
		for s: Array in raw:
			if s[2]:
				for g: PackedVector2Array in Geometry2D.offset_polygon(s[0], EDGE, Geometry2D.JOIN_ROUND):
					if not Geometry2D.is_polygon_clockwise(g):
						out.append([g, LINE])
		for s: Array in raw:
			out.append([s[0], s[1]])
		_cache[id] = out
	return _cache[id]

static func draw(c: CanvasItem, id: String, p: Vector2, r: float, turn := 0.0) -> void:
	c.draw_set_transform(p, turn, Vector2(r, r))
	for s: Array in shapes(id):
		c.draw_colored_polygon(s[0], s[1])
	c.draw_set_transform(Vector2.ZERO)

# ---------- forme di base ----------

static func _fill(o: Array, pts: PackedVector2Array, col: Color, line := true) -> void:
	o.append([pts, col, line])

static func _oval(c: Vector2, rx: float, ry: float, turn := 0.0, n := 28, from := 0.0, to := TAU) -> PackedVector2Array:
	var a := PackedVector2Array()
	var whole := is_equal_approx(to - from, TAU)
	for i in (n if whole else n + 1):
		var t := lerpf(from, to, float(i) / n)
		a.append(c + Vector2(cos(t) * rx, sin(t) * ry).rotated(turn))
	return a

static func _star(c: Vector2, r: float, inner := 0.22, points := 4, turn := 0.0) -> PackedVector2Array:
	var a := PackedVector2Array()
	for i in points * 2:
		a.append(c + Vector2.from_angle(turn - PI / 2 + PI * i / points) * (r if i % 2 == 0 else r * inner))
	return a

## Contorno morbido che passa per i punti dati.
static func _soft(p: Array) -> PackedVector2Array:
	var a := PackedVector2Array()
	var n := p.size()
	for i in n:
		for k in 6:
			a.append((p[i] as Vector2).cubic_interpolate(p[(i + 1) % n], p[posmod(i - 1, n)], p[(i + 2) % n], k / 6.0))
	return a

static func _bar(a: Vector2, b: Vector2, w: float) -> PackedVector2Array:
	var d := (b - a).normalized()
	var s := d.orthogonal() * w * 0.5
	var out := PackedVector2Array()
	for i in 9:
		out.append(b + s.rotated(PI * i / 8.0))
	for i in 9:
		out.append(a - s.rotated(PI * i / 8.0))
	return out

static func _moved(p: PackedVector2Array, at: Vector2, k: float, turn := 0.0) -> PackedVector2Array:
	return Transform2D(turn, Vector2(k, k), 0.0, at) * p

# ---------- oggetti ----------

static func _pepper(o: Array, at: Vector2, k: float, turn: float, a: Color, b: Color) -> void:
	_fill(o, _moved(_soft([Vector2(0.02, -0.52), Vector2(0.46, -0.5), Vector2(0.6, -0.12), Vector2(0.42, 0.36), Vector2(-0.02, 0.72), Vector2(-0.62, 0.92), Vector2(-0.3, 0.52), Vector2(-0.08, 0.1)]), at, k, turn), a)
	_fill(o, _moved(_soft([Vector2(0.36, -0.34), Vector2(0.46, -0.1), Vector2(0.3, 0.24), Vector2(0.06, 0.46), Vector2(0.24, 0.1)]), at, k, turn), b, false)
	_fill(o, _moved(_soft([Vector2(-0.06, -0.42), Vector2(0.06, -0.68), Vector2(0.36, -0.7), Vector2(0.56, -0.42), Vector2(0.38, -0.48), Vector2(0.24, -0.34), Vector2(0.12, -0.48)]), at, k, turn), Color("4bb83f"))
	_fill(o, _moved(_bar(Vector2(0.22, -0.64), Vector2(0.4, -0.92), 0.15), at, k, turn), Color("2f8a35"))

static func _peperino(o: Array) -> void:
	_fill(o, _soft([Vector2(-0.95, 0.5), Vector2(-0.5, 0.18), Vector2(-0.62, -0.2), Vector2(-0.2, 0.0), Vector2(-0.15, -0.45), Vector2(0.3, 0.2), Vector2(0.1, 0.8), Vector2(-0.6, 0.98)]), Color("ffb21f"))
	_pepper(o, Vector2(0.12, 0.0), 1.0, 0.0, Color("ef3b2d"), Color("ff8a70"))

static func _tris(o: Array) -> void:
	_pepper(o, Vector2(-0.42, 0.14), 0.72, -0.5, Color("e2331f"), Color("ff8466"))
	_pepper(o, Vector2(0.48, 0.14), 0.72, 0.62, Color("e2331f"), Color("ff8466"))
	_pepper(o, Vector2(0.03, -0.1), 0.82, 0.08, Color("f8492f"), Color("ff9d80"))

static func _peperino_oro(o: Array) -> void:
	for i in 8:
		_fill(o, _moved(PackedVector2Array([Vector2(-0.13, -0.5), Vector2(0, -1.02), Vector2(0.13, -0.5)]), Vector2.ZERO, 1.0, TAU * i / 8.0 + 0.2), Color("ffe88a"), false)
	_pepper(o, Vector2(0.05, 0.0), 0.92, 0.0, Color("ffbe1a"), Color("fff3b0"))
	_fill(o, _star(Vector2(-0.55, -0.35), 0.32), Color.WHITE, false)
	_fill(o, _star(Vector2(0.72, 0.5), 0.26), Color.WHITE, false)

static func _saponetta(o: Array) -> void:
	var box := func(w: float, h: float, r: float) -> PackedVector2Array:
		var a := PackedVector2Array()
		for q: Array in [[1, 1, 0.0], [-1, 1, PI / 2], [-1, -1, PI], [1, -1, PI * 1.5]]:
			for i in 6:
				a.append(Vector2(q[0] * (w - r), q[1] * (h - r)) + Vector2.from_angle(q[2] + PI / 2 * i / 5.0) * r)
		return a
	_fill(o, _moved(box.call(0.8, 0.46, 0.24), Vector2(0.0, 0.24), 1.0, -0.22), Color("e0559b"))
	_fill(o, _moved(box.call(0.8, 0.36, 0.22), Vector2(-0.02, 0.12), 1.0, -0.22), Color("ff86bf"))
	_fill(o, _moved(_oval(Vector2.ZERO, 0.46, 0.17), Vector2(-0.02, 0.11), 1.0, -0.22), Color("ffb4d8"), false)
	_fill(o, _moved(_bar(Vector2(-0.52, -0.2), Vector2(0.1, -0.2), 0.09), Vector2(-0.02, 0.1), 1.0, -0.22), Color.WHITE, false)
	for b: Array in [[Vector2(-0.58, -0.44), 0.26], [Vector2(-0.08, -0.62), 0.32], [Vector2(0.48, -0.56), 0.22], [Vector2(0.78, -0.2), 0.15]]:
		_fill(o, _oval(b[0], b[1], b[1]), Color("c9f1ff"))
		_fill(o, _oval(b[0] + Vector2(-0.3, -0.35) * b[1], b[1] * 0.3, b[1] * 0.2, -0.6), Color.WHITE, false)

static func _copertone(o: Array) -> void:
	for y: float in [-0.42, 0.0, 0.42]:
		_fill(o, _bar(Vector2(-0.98, y), Vector2(-0.62, y), 0.11), Color("9fd8ff"), false)
	var c := Vector2(0.14, 0.0)
	for i in 14:
		_fill(o, _moved(PackedVector2Array([Vector2(-0.12, -0.72), Vector2(-0.09, -0.86), Vector2(0.09, -0.86), Vector2(0.12, -0.72)]), c, 1.0, TAU * i / 14.0), Color("35333f"))
	_fill(o, _oval(c, 0.76, 0.76), Color("35333f"))
	_fill(o, _oval(c, 0.62, 0.62, 0, 28, PI * 1.05, PI * 1.6), Color("5b5869"), false)
	_fill(o, _oval(c, 0.47, 0.47), Color("ffc93c"))
	_fill(o, _oval(c, 0.36, 0.36), Color("e2333f"), false)
	for i in 5:
		_fill(o, _moved(_bar(Vector2(0, -0.1), Vector2(0, -0.37), 0.14), c, 1.0, TAU * i / 5.0), Color("ffc93c"), false)
	_fill(o, _oval(c, 0.15, 0.15), Color("fff3c4"), false)

static func _calabrone(o: Array) -> void:
	_fill(o, _oval(Vector2(0.22, -0.52), 0.24, 0.5, 0.5), Color("dff3ff"))
	_fill(o, _oval(Vector2(-0.12, -0.56), 0.24, 0.48, -0.15), Color("f6fcff"))
	_fill(o, PackedVector2Array([Vector2(0.72, 0.1), Vector2(1.0, 0.42), Vector2(0.62, 0.36)]), Color("3a2f3a"))
	var body := _oval(Vector2(0.18, 0.16), 0.64, 0.44, 0.2)
	_fill(o, body, Color("ffb81f"))
	for x: float in [0.12, 0.44]:
		for g in Geometry2D.intersect_polygons(body, _bar(Vector2(x + 0.1, -0.5), Vector2(x - 0.08, 0.8), 0.17)):
			_fill(o, g, Color("2a212b"), false)
	_fill(o, _oval(Vector2(-0.48, 0.06), 0.4, 0.38), Color("ffcf45"))
	_fill(o, _bar(Vector2(-0.62, -0.26), Vector2(-0.8, -0.56), 0.08), LINE)
	_fill(o, _bar(Vector2(-0.4, -0.3), Vector2(-0.44, -0.62), 0.08), LINE)
	_fill(o, _oval(Vector2(-0.58, 0.04), 0.17, 0.2), Color.WHITE, false)
	_fill(o, _oval(Vector2(-0.63, 0.08), 0.09, 0.12), Color("d8202c"), false)
	_fill(o, PackedVector2Array([Vector2(-0.82, -0.14), Vector2(-0.36, 0.02), Vector2(-0.34, -0.16), Vector2(-0.7, -0.24)]), LINE, false)

static func _bolla(o: Array) -> void:
	_fill(o, _oval(Vector2.ZERO, 0.88, 0.88, 0, 40), Color("7fdcf5"))
	_fill(o, _oval(Vector2.ZERO, 0.72, 0.72, 0, 40), Color("b9f0fb"), false)
	var arc := func(r0: float, r1: float, a: float, b: float) -> PackedVector2Array:
		var p := _oval(Vector2.ZERO, r1, r1, 0, 16, a, b)
		var q := _oval(Vector2.ZERO, r0, r0, 0, 16, a, b)
		q.reverse()
		p.append_array(q)
		return p
	_fill(o, arc.call(0.7, 0.84, 0.2, 1.5), Color("ff9ad2"), false)
	_fill(o, arc.call(0.7, 0.84, 1.5, 2.6), Color("ffe08a"), false)
	_fill(o, arc.call(0.58, 0.74, 3.5, 4.5), Color.WHITE, false)
	_fill(o, _soft([Vector2(0, -0.4), Vector2(0.36, -0.26), Vector2(0.32, 0.14), Vector2(0, 0.46), Vector2(-0.32, 0.14), Vector2(-0.36, -0.26)]), Color("2f8fd0"))
	_fill(o, _bar(Vector2(-0.12, 0.02), Vector2(-0.02, 0.14), 0.1), Color.WHITE, false)
	_fill(o, _bar(Vector2(-0.02, 0.14), Vector2(0.17, -0.12), 0.1), Color.WHITE, false)

static func _temporale(o: Array) -> void:
	_fill(o, PackedVector2Array([Vector2(0.12, 0.0), Vector2(-0.34, 0.52), Vector2(-0.04, 0.52), Vector2(-0.22, 1.0), Vector2(0.42, 0.34), Vector2(0.1, 0.34), Vector2(0.36, 0.0)]), Color("ffe03a"))
	for c: Array in [[Vector2(-0.5, -0.12), 0.36], [Vector2(0.52, -0.12), 0.36], [Vector2(-0.2, -0.46), 0.42], [Vector2(0.28, -0.4), 0.38], [Vector2(0.0, -0.08), 0.36]]:
		_fill(o, _oval(c[0], c[1], c[1]), Color("7484b4"))
	for c: Array in [[Vector2(-0.26, -0.54), 0.26], [Vector2(0.24, -0.48), 0.22], [Vector2(-0.56, -0.2), 0.18]]:
		_fill(o, _oval(c[0], c[1], c[1]), Color("a9b8de"), false)

static func _girandola(o: Array) -> void:
	for i in 8:
		var a := TAU * i / 8.0
		_fill(o, _star(Vector2.from_angle(a + 0.3) * 0.9, 0.17, 0.3), Color("ffe88a"), false)
	var cols := [Color("ff3f5f"), Color("ffc93c"), Color("2f9bff"), Color("fbf8f2")]
	for i in 8:
		_fill(o, _moved(_soft([Vector2(0.02, 0.0), Vector2(0.3, -0.34), Vector2(0.24, -0.74), Vector2(-0.1, -0.78), Vector2(0.02, -0.42)]), Vector2.ZERO, 1.0, TAU * i / 8.0), cols[i % 4])
	_fill(o, _oval(Vector2.ZERO, 0.2, 0.2), Color("5c2fb8"))
	_fill(o, _star(Vector2.ZERO, 0.15, 0.45, 5), Color("ffe88a"), false)

static func _gazzosa(o: Array) -> void:
	var t := 0.72
	for b: Array in [[Vector2(-0.72, 0.7), 0.26], [Vector2(-0.88, 0.36), 0.15], [Vector2(-0.4, 0.9), 0.14], [Vector2(-0.5, 0.56), 0.2]]:
		_fill(o, _oval(b[0], b[1], b[1]), Color("f1fbff"))
	_fill(o, _moved(PackedVector2Array([Vector2(-0.34, 0.3), Vector2(-0.66, 0.82), Vector2(-0.3, 0.72)]), Vector2(0.08, -0.06), 1.0, t), Color("ff4d5e"))
	_fill(o, _moved(PackedVector2Array([Vector2(0.34, 0.3), Vector2(0.66, 0.82), Vector2(0.3, 0.72)]), Vector2(0.08, -0.06), 1.0, t), Color("ff4d5e"))
	_fill(o, _moved(_soft([Vector2(-0.16, -0.86), Vector2(0.16, -0.86), Vector2(0.18, -0.52), Vector2(0.38, -0.12), Vector2(0.36, 0.66), Vector2(-0.36, 0.66), Vector2(-0.38, -0.12), Vector2(-0.18, -0.52)]), Vector2(0.08, -0.06), 1.0, t), Color("35c79a"))
	_fill(o, _moved(_oval(Vector2(0, -0.92), 0.21, 0.13), Vector2(0.08, -0.06), 1.0, t), Color("ffc93c"))
	_fill(o, _moved(PackedVector2Array([Vector2(-0.37, 0.0), Vector2(0.37, 0.0), Vector2(0.37, 0.42), Vector2(-0.37, 0.42)]), Vector2(0.08, -0.06), 1.0, t), Color("fbf8f2"), false)
	_fill(o, _moved(_star(Vector2(0, 0.21), 0.2, 0.45, 5), Vector2(0.08, -0.06), 1.0, t), Color("ff4d5e"), false)
	_fill(o, _moved(_bar(Vector2(-0.22, -0.2), Vector2(-0.12, -0.5), 0.08), Vector2(0.08, -0.06), 1.0, t), Color("c4ffe9"), false)

static func _discosfera(o: Array) -> void:
	_fill(o, _bar(Vector2(0, -0.98), Vector2(0, -0.7), 0.09), Color("c9d0da"))
	var ball := _oval(Vector2(0, 0.06), 0.76, 0.76, 0, 40)
	_fill(o, ball, Color("8d7bff"))
	var cols := [Color("ff6fc8"), Color("7be8ff"), Color("ffe27a"), Color("b79bff"), Color("8dffc4"), Color("ffffff")]
	for y in 6: # specchietti: piu' stretti verso il bordo, come su una sfera vera
		var a0 := lerpf(-1.25, 1.25, y / 6.0) + 0.05
		var a1 := lerpf(-1.25, 1.25, (y + 1) / 6.0) - 0.05
		for x in 6:
			var b0 := lerpf(-1.3, 1.3, x / 6.0) + 0.05
			var b1 := lerpf(-1.3, 1.3, (x + 1) / 6.0) - 0.05
			var p := PackedVector2Array()
			for q: Vector2 in [Vector2(b0, a0), Vector2(b1, a0), Vector2(b1, a1), Vector2(b0, a1)]:
				p.append(Vector2(sin(q.x) * cos(q.y), sin(q.y)) * 0.74 + Vector2(0, 0.06))
			_fill(o, p, cols[(x * 5 + y * 7 + x * y) % 6], false)
	_fill(o, _star(Vector2(-0.34, -0.3), 0.36, 0.16), Color.WHITE, false)
	_fill(o, _star(Vector2(0.78, -0.6), 0.28, 0.2), Color("fff3b0"))

static func _torta(o: Array) -> void:
	_fill(o, PackedVector2Array([Vector2(-0.84, 0.26), Vector2(0.84, 0.26), Vector2(0.6, 0.78), Vector2(-0.6, 0.78)]), Color("e09a4a"))
	for i in 5:
		_fill(o, _bar(Vector2(-0.52 + i * 0.26, 0.38), Vector2(-0.44 + i * 0.22, 0.68), 0.07), Color("b8722c"), false)
	for c: Array in [[Vector2(-0.62, 0.12), 0.27], [Vector2(-0.22, 0.16), 0.28], [Vector2(0.22, 0.16), 0.28], [Vector2(0.62, 0.12), 0.27], [Vector2(-0.34, -0.2), 0.32], [Vector2(0.34, -0.2), 0.32], [Vector2(0, -0.42), 0.32], [Vector2(0, -0.05), 0.2]]:
		_fill(o, _oval(c[0], c[1], c[1]), Color("fff6e6"))
	for c: Array in [[Vector2(-0.26, -0.06), 0.16], [Vector2(0.36, -0.04), 0.15], [Vector2(0.06, -0.24), 0.14]]:
		_fill(o, _oval(c[0], c[1], c[1] * 0.45), Color("f2d9bd"), false)
	_fill(o, _oval(Vector2(0.02, -0.72), 0.23, 0.22), Color("e8243f"))
	_fill(o, _oval(Vector2(-0.05, -0.79), 0.07, 0.05), Color("ffb0ba"), false)

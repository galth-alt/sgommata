class_name PlaceModels
## Edifici a tema (portici, campanile, mulino, rifugio, saloon, tempio...) e arredi da bordo pista (staccionate, stendardi, massi, aiuole). Li richiama LandscapeModels.make.
## Il davanti e' +Z, verso la strada. Gli arredi di EDGE sono lunghi lungo X: Landscape li mette in fila accanto al muretto.

const KINDS := ["portici", "campanile", "mercato", "mulino", "terrazze", "casa_albero", "rifugio", "funivia", "osservatorio", "fucina", "saloon", "pueblo", "pompa_vento", "silos", "torre_uffici", "tempio", "capanna", "fattoria", "casa_te",
	"staccionata", "stendardi", "massi", "massi_rossi", "aiuola", "canneto", "panche", "ringhiera_neon", "muretto", "catena", "paletti_neve"]
const EDGE := ["staccionata", "stendardi", "massi", "massi_rossi", "aiuola", "canneto", "panche", "ringhiera_neon", "muretto", "catena", "paletti_neve"]

static func _box(k: MeshKit, x: float, y: float, z: float, sx: float, sy: float, sz: float, c: Variant, yaw := 0.0) -> void:
	LandscapeModels.box(k, Vector3(x, y, z), Vector3(sx, sy, sz), Color(c), yaw)

## Finestra leggera: cornice e vetro. warm = accesa (va nella parte luminosa).
static func _win(k: MeshKit, g: MeshKit, p: Vector3, s: Vector2, yaw := 0.0, warm := false, frame := "fff1cf") -> void:
	var b := Basis(Vector3.UP, yaw)
	_plate(k, p, s + Vector2(0.34, 0.34), b, Color(frame))
	_plate(g if warm else k, p + b * Vector3(0, 0, 0.05), s, b, Color("ffcf7d") if warm else Materia.di(Color("3f7391"), Materia.VETRO))

static func _plate(k: MeshKit, p: Vector3, s: Vector2, b: Basis, c: Color) -> void:
	var x := b * Vector3(s.x * 0.5, 0, 0); var y := Vector3(0, s.y * 0.5, 0)
	k.quad(p - x - y, p - x + y, p + x + y, p + x - y, c)

## Facciata con un arco aperto: fianchi, sesto e spessore. w = luce dell'arco.
static func _arch(k: MeshKit, p: Vector3, w: float, h: float, side: float, deep: float, c: Color, yaw := 0.0) -> void:
	var b := Basis(Vector3.UP, yaw)
	var r := w * 0.5; var spring := h - r - 0.5
	for s: float in [-1.0, 1.0]:
		k.quad(p + b * Vector3(s * (r + side * 0.5) - side * 0.5, 0, 0), p + b * Vector3(s * (r + side * 0.5) - side * 0.5, h, 0), p + b * Vector3(s * (r + side * 0.5) + side * 0.5, h, 0), p + b * Vector3(s * (r + side * 0.5) + side * 0.5, 0, 0), c)
		var x0 := p + b * Vector3(s * r, 0, 0); var x1 := x0 + Vector3.UP * spring; var back := b * Vector3(0, 0, -deep)
		if s < 0.0: k.quad(x0, x0 + back, x1 + back, x1, c.darkened(0.25))
		else: k.quad(x0 + back, x0, x1, x1 + back, c.darkened(0.25))
	for i in 6:
		var a := PI - PI * i / 6.0; var z := PI - PI * (i + 1) / 6.0
		var q := Vector3(cos(a) * r, spring + sin(a) * r, 0); var u := Vector3(cos(z) * r, spring + sin(z) * r, 0)
		k.quad(p + b * q, p + b * Vector3(q.x, h, 0), p + b * Vector3(u.x, h, 0), p + b * u, c)
		k.quad(p + b * (q + Vector3(0, 0, -deep)), p + b * q, p + b * u, p + b * (u + Vector3(0, 0, -deep)), c.darkened(0.3))

static func _flowers(k: MeshKit, p: Vector3, wide: float, n: int, cols: Array, v := 0) -> void:
	for i in n:
		var q := p + Vector3(((i + 0.5) / n - 0.5) * wide, 0.1 * (i % 2), 0.12 * ((i * 7 + v) % 3 - 1))
		k.blob(q, Vector3(0.42, 0.34, 0.42), Color(cols[(i + v) % cols.size()]), 1.0, Basis.IDENTITY, 6, 4)

static func make(k: MeshKit, g: MeshKit, kind: String, v: int) -> void:
	if kind in EDGE:
		_edge(k, g, kind, v)
		return
	match kind:
		"portici": _portici(k, g, v)
		"campanile": _campanile(k, g, v)
		"mercato":
			for i in 3:
				var x := (i - 1) * 3.7; var c: String = ["e8563f", "f2b53a", "3a9aa8"][(i + v) % 3]
				for s: float in [-1.5, 1.5]:
					for z: float in [-1.1, 1.1]: k.tube(Vector3(x + s, 0, z), Vector3(x + s, 2.6, z), 0.07, 0.07, Color("8a6a4a"), 5)
				for j in 6: # tenda a righe, a due falde
					var c2 := Color(c) if j % 2 == 0 else Color("fff4de")
					var a := x - 1.8 + j * 0.6
					for s: float in [-1.0, 1.0]:
						var lo := Vector3(a, 2.45, s * 1.6); var hi := Vector3(a, 3.3, 0); var w := Vector3(0.6, 0, 0)
						k.quad(lo, hi, hi + w, lo + w, c2); k.quad(lo + w, hi + w, hi, lo, c2)
						k.quad(lo, lo + w, lo + w - Vector3(0, 0.35, 0), lo - Vector3(0, 0.35, 0), c2); k.quad(lo + w, lo, lo - Vector3(0, 0.35, 0), lo + w - Vector3(0, 0.35, 0), c2)
				_box(k, x, 0.5, 0.5, 2.8, 1.0, 1.2, "a5794f")
				_flowers(k, Vector3(x, 1.12, 0.6), 2.4, 6, ["f0862e", "d8342f", "8dbb4a", "f6d04a"], i + v)
		"mulino":
			k.lathe([Vector2(0, 0), Vector2(4.2, 0), Vector2(3.9, 1.0), Vector2(3.0, 11.0), Vector2(3.3, 11.2), Vector2(0, 11.2)], Color("f7f0e2"), Transform3D.IDENTITY, 14)
			k.lathe([Vector2(3.7, 11.1), Vector2(2.2, 13.0), Vector2(0, 14.6)], Color(["3f7fa6", "b5503c", "5a7d4a"][v]), Transform3D.IDENTITY, 14)
			_box(k, 0, 1.3, 3.75, 1.5, 2.6, 0.5, ["3f7fa6", "b5503c", "5a7d4a"][v])
			for y: float in [5.0, 8.2]: _win(k, g, Vector3(0, y, 3.95 - y * 0.07), Vector2(0.9, 1.2), 0.0, y > 6.0)
			k.tube(Vector3(0, 11.6, 2.0), Vector3(0, 11.6, 4.6), 0.35, 0.3, Color("6d5138"), 8)
			for i in 4:
				var b := Basis(Vector3.BACK, PI / 4 + i * PI / 2 + v * 0.3)
				var o := Vector3(0, 11.6, 4.4)
				k.tube(o, o + b * Vector3(0, 7.4, 0), 0.14, 0.09, Color("6d5138"), 5)
				for s in 5:
					var y0 := 1.8 + s * 1.1
					var q := [o + b * Vector3(0.1, y0, 0), o + b * Vector3(0.1, y0 + 0.95, 0), o + b * Vector3(1.5, y0 + 0.95, 0.12), o + b * Vector3(1.5, y0, 0.12)]
					k.quad(q[0], q[1], q[2], q[3], Color("fff6e4")); k.quad(q[3], q[2], q[1], q[0], Color("fff6e4"))
		"terrazze":
			var white := ["fbf6ec", "f7ecd8", "f4f6f4"][v] as String; var blue := ["2f7fb0", "3a9aa8", "4a68b0"][v] as String
			for q: Array in [[0, 0, 0, 9.0, 4.0, 7.0], [-2.2, 4, -0.8, 5.0, 3.6, 5.4], [3.0, 4, -1.4, 3.4, 2.8, 4.2], [-2.6, 7.6, -1.4, 3.0, 2.6, 3.4], [6.2, 0, 1.0, 4.0, 3.0, 5.0]]:
				_box(k, q[0], q[1] + q[4] * 0.5, q[2], q[3], q[4], q[5], white)
				_box(k, q[0], q[1] + q[4] + 0.12, q[2], q[3] + 0.3, 0.3, q[5] + 0.3, "e8dcc6")
				_win(k, g, Vector3(q[0] - q[3] * 0.22, q[1] + q[4] * 0.58, q[2] + q[5] * 0.5 + 0.04), Vector2(0.9, 1.2), 0.0, q[1] > 5, blue)
				_win(k, g, Vector3(q[0] + q[3] * 0.24, q[1] + q[4] * 0.5, q[2] + q[5] * 0.5 + 0.04), Vector2(1.0, 1.9), 0.0, false, blue)
			k.lathe([Vector2(1.9, 0), Vector2(1.8, 0.7), Vector2(1.2, 1.5), Vector2(0, 1.95)], Color(blue), Transform3D(Basis.IDENTITY, Vector3(3.0, 7.0, -1.4)), 12)
			for i in 7: _box(k, 4.4 + i * 0.4, 0.3 + (6 - i) * 0.5, 4.2, 0.45, 0.6 + (6 - i) * 1.0, 1.3, "efe6d4") # scala esterna
			_flowers(k, Vector3(-2, 4.4, 3.2), 4.0, 7, ["e8569a", "ff86b8", "5f9a5a"], v)
			for i in 4: k.blob(Vector3(-4.6 + 0.2 * i, 1.0 + i * 0.95, 3.7), Vector3(1.3, 1.2, 0.8), Color("e0559a" if i % 2 else "c8408a"), 1.0, Basis.IDENTITY, 7, 5) # buganvillea
		"casa_albero":
			LandscapeModels.tree(k, Vector3.ZERO, 14.0 + v, 4.6, ["6c574d", "346b58", "51896d"])
			LandscapeModels.col(k, Vector3.ZERO, 9.0, 1.7, 1.2, "6c574d", 9)
			LandscapeModels.col(k, Vector3(0, 5.2, 0), 0.4, 4.4, 4.4, "8a6a4a", 10)
			for i in 10:
				var a := TAU * i / 10
				k.tube(Vector3(cos(a) * 4.2, 5.5, sin(a) * 4.2), Vector3(cos(a) * 4.2, 6.6, sin(a) * 4.2), 0.08, 0.08, Color("a5825a"), 5)
			_box(k, 0.6, 7.3, 1.4, 4.4, 3.4, 3.6, "9a7450")
			LandscapeModels.roof(k, Vector3(0.6, 9.0, 1.4), 5.8, 5.0, 2.2, Color(["b5503c", "5a7d4a", "7a5a9a"][v]))
			for x: float in [-0.8, 1.9]: _win(k, g, Vector3(x, 7.6, 3.24), Vector2(0.9, 1.1), 0.0, true, "6d5138")
			for i in 9: _box(k, -2.6, 0.5 + i * 0.6, 3.9, 1.1, 0.1, 0.14, "c49b71")
			for s: float in [-0.55, 0.55]: k.tube(Vector3(-2.6 + s, 0, 4.0), Vector3(-2.6 + s, 5.6, 3.9), 0.05, 0.05, Color("d8b98a"), 5)
			for i in 4: LandscapeModels.ball(g, Vector3(cos(i * 1.6) * 4.0, 5.0, sin(i * 1.6) * 4.0), Vector3.ONE * 0.5, "baffbb")
		"rifugio": _rifugio(k, g, v)
		"funivia":
			for s: float in [-1.0, 1.0]: k.tube(Vector3(s * 1.8, 0, 0), Vector3(s * 0.5, 15, 0), 0.32, 0.24, Color("8f9bab"), 7)
			for y: float in [4.0, 8.0, 12.0]: _box(k, 0, y, 0, 3.4 - y * 0.18, 0.25, 0.25, "8f9bab")
			_box(k, 0, 15.2, 0, 5.4, 0.5, 0.7, "5d6878")
			for s: float in [-1.0, 1.0]:
				k.tube(Vector3(s * 2.4, 15.0, -8), Vector3(s * 2.4, 15.0, 8), 0.05, 0.05, Color("3a4350"), 4)
				var c := Vector3(s * 2.4, 12.0, s * (3.0 + v))
				k.tube(c + Vector3(0, 1.1, 0), c + Vector3(0, 3.0, 0), 0.07, 0.07, Color("3a4350"), 5)
				k.blob(c, Vector3(2.2, 2.3, 2.9), Color(["e8563f", "f2b53a", "3a9aa8"][v]), 0.4, Basis.IDENTITY, 12, 7)
				_box(k, c.x, c.y + 0.3, c.z, 2.26, 0.8, 2.2, Materia.di(Color("bfe6f4"), Materia.VETRO))
		"osservatorio":
			LandscapeModels.col(k, Vector3.ZERO, 5.0, 6.2, 5.6, "57454f", 12)
			LandscapeModels.col(k, Vector3(0, 5.0, 0), 0.6, 6.0, 6.0, "8a7480", 12)
			k.lathe([Vector2(5.0, 5.6), Vector2(4.9, 7.2), Vector2(4.0, 9.2), Vector2(2.3, 10.5), Vector2(0, 11.0)], Color("c9c2cc"), Transform3D.IDENTITY, 14)
			_box(k, 0, 8.6, 3.2, 1.5, 4.0, 3.4, "2e2630")
			k.tube(Vector3(0, 8.0, 2.0), Vector3(0, 11.2, 6.2), 0.75, 0.9, Color("e8b04a"), 10)
			for i in 6:
				var a := TAU * (i + 0.5) / 6
				_win(k, g, Vector3(sin(a) * 5.72, 2.6, cos(a) * 5.72), Vector2(1.0, 1.7), a, true, "3a2f38")
			k.tube(Vector3(-5, 5.4, -2), Vector3(-5, 13.0 + v, -2), 0.12, 0.05, Color("c9c2cc"), 5)
			LandscapeModels.ball(g, Vector3(-5, 13.2 + v, -2), Vector3.ONE * 0.6, "ff5a45")
		"fucina":
			for q: Array in [[0, 0, 0, 9.0, 7.0, 8.0], [-5.2, 0, 1, 3.6, 10.0, 3.6], [5.2, 0, 1, 3.6, 8.0 + v, 3.6]]:
				_box(k, q[0], q[4] * 0.5, q[2], q[3], q[4], q[5], "4a3a44")
				_box(k, q[0], q[4] + 0.2, q[2], q[3] + 0.7, 0.6, q[5] + 0.7, "6a5560")
				for i in 3: _box(k, q[0] + (i - 1) * q[3] * 0.38, q[4] + 0.9, q[2] + q[5] * 0.5, q[3] * 0.18, 1.0, 0.7, "5a4650")
			_arch(k, Vector3(0, 0, 4.06), 3.6, 5.2, 0.9, 1.4, Color("6a5560"))
			_box(g, 0, 1.7, 3.95, 3.4, 3.4, 0.1, "ff7a2a")
			_box(g, 0, 0.1, 6.0, 2.6, 0.14, 4.2, "ff5a1f")
			for s: float in [-5.2, 5.2]: _win(k, g, Vector3(s, 5.4, 2.86), Vector2(0.8, 1.8), 0.0, true, "2a1f26")
			LandscapeModels.col(k, Vector3(2.2, 7.0, -2), 6.0, 0.9, 0.7, "3a2c34", 8)
			LandscapeModels.ball(g, Vector3(2.2, 13.1, -2), Vector3(1.1, 0.5, 1.1), "ff9a3a")
		"saloon": _saloon(k, g, v)
		"pueblo":
			for q: Array in [[0, 0, 0, 12.0, 3.4, 8.0], [-1.5, 3.4, -0.8, 8.0, 3.2, 6.0], [1.0, 6.6, -1.4, 4.6, 2.8, 4.4]]:
				k.blob(Vector3(q[0], q[1] + q[4] * 0.5, q[2]), Vector3(q[3], q[4] * 1.04, q[5]), Color(["cf8a55", "d99a62", "c67c4a"][v]), 0.22, Basis.IDENTITY, 16, 6)
				for i in 5: k.tube(Vector3(q[0] + (i - 2) * q[3] * 0.19, q[1] + q[4] * 0.78, q[2] + q[5] * 0.44), Vector3(q[0] + (i - 2) * q[3] * 0.19, q[1] + q[4] * 0.78, q[2] + q[5] * 0.5 + 0.6), 0.13, 0.13, Color("7a5234"), 5)
				_win(k, g, Vector3(q[0] - q[3] * 0.25, q[1] + q[4] * 0.45, q[2] + q[5] * 0.5 + 0.03), Vector2(0.8, 0.9), 0.0, true, "3a9aa8")
				_win(k, g, Vector3(q[0] + q[3] * 0.2, q[1] + q[4] * 0.38, q[2] + q[5] * 0.5 + 0.03), Vector2(1.1, 2.1), 0.0, false, "3a9aa8")
			for l: Array in [[4.6, 0.0, 4.6, 3.6], [2.0, 3.4, 2.6, 6.8]]: # scale a pioli
				for s: float in [-0.4, 0.4]: k.tube(Vector3(l[0] + s, l[1], l[2] + 0.7), Vector3(l[0] + s, l[3] + 0.6, l[2] - 0.5), 0.07, 0.07, Color("8a6238"), 5)
				for i in 6: _box(k, l[0], l[1] + 0.4 + i * 0.58, l[2] + 0.55 - i * 0.18, 0.8, 0.08, 0.08, "8a6238")
		"pompa_vento":
			for x: float in [-1.0, 1.0]:
				for z: float in [-1.0, 1.0]: k.tube(Vector3(x * 1.7, 0, z * 1.7), Vector3(x * 0.3, 11, z * 0.3), 0.12, 0.09, Color("8a7a68"), 5)
			for y: float in [3.0, 6.0, 9.0]:
				var w := 3.4 - y * 0.26
				for s: float in [-1.0, 1.0]:
					_box(k, 0, y, s * w * 0.42, w, 0.12, 0.12, "8a7a68"); _box(k, s * w * 0.42, y, 0, 0.12, 0.12, w, "8a7a68")
			for i in 12:
				var b := Basis(Vector3.BACK, TAU * i / 12 + v)
				var o := Vector3(0, 11.4, 0.9)
				var q := [o + b * Vector3(-0.16, 0.5, 0), o + b * Vector3(-0.42, 2.5, 0.25), o + b * Vector3(0.42, 2.5, 0), o + b * Vector3(0.16, 0.5, 0)]
				var c := Color("e6dccb") if i % 2 else Color("c8503c")
				k.quad(q[0], q[1], q[2], q[3], c); k.quad(q[3], q[2], q[1], q[0], c)
			LandscapeModels.ball(k, Vector3(0, 11.4, 0.9), Vector3.ONE * 0.8, "8a7a68")
			_box(k, 0, 11.4, -1.6, 0.1, 1.5, 2.4, "c8503c")
			LandscapeModels.col(k, Vector3(3.4, 0, 0.5), 1.3, 1.6, 1.6, "8f6a48", 12)
			LandscapeModels.col(k, Vector3(3.4, 1.2, 0.5), 0.12, 1.45, 1.45, "5fb0c4", 12)
		"silos":
			for i in 3:
				var x := (i - 1) * 5.0; var h := 13.0 + (i + v) % 3 * 2.5
				k.lathe([Vector2(0, 0), Vector2(2.2, 0), Vector2(2.2, h), Vector2(1.5, h + 1.4), Vector2(0, h + 1.8)], Materia.di(Color(["8f96ab", "7d869c", "a1a4b4"][i]), Materia.METALLO), Transform3D(Basis.IDENTITY, Vector3(x, 0, 0)), 14)
				for y: float in [3.5, 7.0, 10.5]: k.lathe([Vector2(2.2, y), Vector2(2.36, y + 0.1), Vector2(2.36, y + 0.3), Vector2(2.2, y + 0.4)], Color("4b4f63"), Transform3D(Basis.IDENTITY, Vector3(x, 0, 0)), 14)
				_box(g, x, h * 0.55, 2.26, 0.3, h * 0.5, 0.12, ThemeModels.NEON[(i + v) % 3])
				LandscapeModels.ball(g, Vector3(x, h + 2.0, 0), Vector3.ONE * 0.5, "ff5a45")
			k.tube(Vector3(-6, 10.0, 2.9), Vector3(6, 10.0, 2.9), 0.4, 0.4, Color("b0763a"), 8)
			_box(k, 0, 9.3, 3.0, 12.4, 0.16, 1.5, "3a3e52")
			for i in 7: _box(k, -6 + i * 2.0, 9.9, 3.7, 0.08, 1.1, 0.08, "ffc93c")
			_box(k, 0, 10.4, 3.7, 12.4, 0.1, 0.08, "ffc93c")
		"torre_uffici":
			var h := 18.0 + v * 5.0
			_box(k, 0, h * 0.5, 0, 9, h, 8, ["3f4460", "4a4058", "38505a"][v])
			_box(k, 0, 2.0, 0, 10.4, 4.0, 9.4, "2b2e3d")
			_box(k, 1.6, h + 1.6, -1, 4.6, 3.2, 4.4, "2b2e3d")
			for f in int((h - 5.0) / 3.0):
				var y := 6.2 + f * 3.0
				for j in 4:
					_win(k, g, Vector3((j - 1.5) * 2.1, y, 4.04), Vector2(1.5, 1.5), 0.0, (f * 3 + j + v) % 3 == 0, "23263a")
					if j < 3:
						for s: float in [-1.0, 1.0]: _win(k, g, Vector3(s * 4.54, y, (j - 1) * 2.4), Vector2(1.6, 1.5), s * PI / 2, (f + j * 2 + v) % 3 == 0, "23263a")
				_box(k, 0, y + 1.35, 0, 9.24, 0.22, 8.24, "5a6080")
			var neon: String = ThemeModels.NEON[v]
			_box(k, -5.4, h * 0.62, 3.2, 1.7, 7.5, 0.5, "1c1e2c")
			for i in 4: _box(g, -5.4, h * 0.62 + 2.6 - i * 1.7, 3.5, 1.1, 1.0 - 0.35 * (i % 2), 0.08, neon)
			_box(g, 0, 4.05, 4.75, 9.4, 0.22, 0.14, neon)
			k.tube(Vector3(-2.4, h, -1), Vector3(-2.4, h + 7, -1), 0.16, 0.06, Color("8f96ab"), 5)
			LandscapeModels.ball(g, Vector3(-2.4, h + 7.1, -1), Vector3.ONE * 0.6, "ff5a45")
		"tempio":
			for i in 3: _box(k, 0, 0.45 + i * 0.9, 0, 15.0 - i * 1.6, 0.9, 11.0 - i * 1.6, ["9a9478", "aaa386", "b9ae92"][i])
			for i in 5:
				for s: float in [-1.0, 1.0]:
					if (i + v) % 5 == 3 and s > 0.0:
						LandscapeModels.col(k, Vector3((i - 2) * 2.5, 2.7, 3.3), 2.0, 0.55, 0.5, "b9ae92", 9)
						continue
					LandscapeModels.col(k, Vector3((i - 2) * 2.5, 2.7, s * 3.3), 5.0, 0.55, 0.45, "c4b998", 9)
					_box(k, (i - 2) * 2.5, 7.9, s * 3.3, 1.4, 0.5, 1.4, "d2c8a8")
			_box(k, -1.2, 8.6, 0, 10.8, 1.0, 8.4, "aaa386")
			LandscapeModels.roof(k, Vector3(-1.2, 9.1, 0), 9.6, 8.6, 2.0, Color("8f8870"))
			_box(k, 0, 4.4, -1.6, 7.0, 3.6, 2.6, "a09878")
			_box(g, 0, 4.4, -0.24, 1.6, 1.6, 0.1, ["7ff0d0", "ffd24a", "8fd0ff"][v])
			for i in 5: Forme.foliage(k, Vector3((i - 2) * 2.7, 9.3 - (i % 2) * 0.8, 4.0), Vector3(2.4, 1.4, 1.3), Color("4c8a3e" if i % 2 else "6aa94e"), 7, 4)
			for i in 4: _box(k, 0, 0.3 + i * 0.6, 6.7 - i * 0.5, 4.0, 0.6, 0.7, "c4b998")
		"capanna":
			for i in 2 + v % 2:
				var p := Vector3((i - 0.8) * 5.4, 0, (i % 2) * -2.2)
				for a in 6: k.tube(p + Vector3(cos(a * TAU / 6) * 1.9, 0, sin(a * TAU / 6) * 1.9), p + Vector3(cos(a * TAU / 6) * 1.9, 1.5, sin(a * TAU / 6) * 1.9), 0.14, 0.12, Color("7a5a38"), 5)
				LandscapeModels.col(k, p + Vector3(0, 1.4, 0), 0.25, 2.6, 2.6, "9a7648", 12)
				LandscapeModels.col(k, p + Vector3(0, 1.6, 0), 2.4, 2.1, 2.0, "c9a566", 12)
				k.lathe([Vector2(3.2, 3.6), Vector2(2.9, 3.9), Vector2(1.5, 5.6), Vector2(0.3, 7.0), Vector2(0, 7.1)], Color(["a8863e", "b8944a", "98783a"][(i + v) % 3]), Transform3D(Basis.IDENTITY, p), 12)
				_win(k, g, p + Vector3(0, 2.6, 2.13), Vector2(1.0, 1.7), 0.0, true, "6d4a2a")
		"fattoria":
			_box(k, 0, 3.0, 0, 10, 6.0, 8, ["a8402f", "8f3a2c", "b5573c"][v])
			for s: float in [-1.0, 1.0]: # tetto spezzato
				var a := Vector3(s * 5.6, 5.6, -4.6); var b := Vector3(s * 3.6, 8.8, -4.6); var c := Vector3(0, 10.2, -4.6); var z := Vector3(0, 0, 9.2)
				for q: Array in [[a, b], [b, c]]:
					if s < 0.0: k.quad(q[0], q[1], q[1] + z, q[0] + z, Color("4a525e"))
					else: k.quad(q[1], q[0], q[0] + z, q[1] + z, Color("4a525e"))
			for z: float in [-1.0, 1.0]:
				var p := [Vector3(-5, 6, z * 4.0), Vector3(-3.6, 8.7, z * 4.0), Vector3(0, 10.0, z * 4.0), Vector3(3.6, 8.7, z * 4.0), Vector3(5, 6, z * 4.0)]
				for i in 3: Forme.outward(k, p[0], p[i + 1], p[i + 2], Vector3(0, 7, 0), Color(["a8402f", "8f3a2c", "b5573c"][v]))
			for q: Array in [[0, 2.1, 3.4, 4.2], [0, 7.4, 1.6, 1.6]]:
				_plate(k, Vector3(q[0], q[1], 4.06), Vector2(q[2] + 0.5, q[3] + 0.5), Basis.IDENTITY, Color("f4ecdc"))
				_plate(k, Vector3(q[0], q[1], 4.1), Vector2(q[2], q[3]), Basis.IDENTITY, Color("6d3026"))
				_box(k, q[0], q[1], 4.14, 0.2, q[3] * 1.15, 0.06, "f4ecdc")
			k.lathe([Vector2(0, 0), Vector2(2.1, 0), Vector2(2.1, 10.5), Vector2(1.4, 12.0), Vector2(0, 12.6)], Color("cfd3d6"), Transform3D(Basis.IDENTITY, Vector3(8.0, 0, -1)), 12)
			for i in 3: k.lathe([Vector2(0, 0), Vector2(0.95, 0), Vector2(0.95, 1.5), Vector2(0, 1.5)], Color("d8b458"), Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(-7.4 + i * 2.05, 0.95, 4.8)), 12)
		"casa_te":
			LandscapeModels.col(k, Vector3.ZERO, 0.7, 6.4, 6.2, "b9b2a4", 14)
			_box(k, 0, 1.0, 0, 9.4, 0.6, 8.0, "7a3a2a")
			_box(k, 0, 3.0, 0, 6.6, 3.6, 5.6, "f2e6cc")
			_box(k, 0, 7.0, 0, 4.4, 2.6, 3.8, "f2e6cc")
			for q: Array in [[4.7, 6.0, 4.9, 1.7], [8.2, 4.3, 3.2, 1.9]]: # due tetti con le falde all'insu'
				k.lathe([Vector2(q[1] * 1.12, q[0] + 0.55), Vector2(q[1], q[0]), Vector2(q[1] * 0.6, q[0] + q[3] * 0.45), Vector2(q[1] * 0.3, q[0] + q[3]), Vector2(0, q[0] + q[3] * 1.1)], Color(["2f5f5a", "4a4a6a", "7a3a2a"][v]), Transform3D(Basis(Vector3.UP, PI / 4), Vector3.ZERO), 4)
			for x: float in [-4.2, -1.5, 1.5, 4.2]:
				LandscapeModels.col(k, Vector3(x, 1.2, 3.6), 3.4, 0.2, 0.2, "b23a34", 7)
				LandscapeModels.ball(g, Vector3(x, 3.9, 4.1), Vector3(0.7, 0.85, 0.7), "ff6a45")
			for x: float in [-1.9, 1.9]: _win(k, g, Vector3(x, 2.9, 2.84), Vector2(1.6, 1.9), 0.0, true, "7a3a2a")
			_win(k, g, Vector3(0, 7.0, 1.94), Vector2(2.2, 1.3), 0.0, true, "7a3a2a")

static func _portici(k: MeshKit, g: MeshKit, v: int) -> void:
	var wall: String = ["e9a872", "f0c98a", "d98a72"][v]; var trim := "fbeed4"
	var floors := 3 + v
	var h := 4.6 + floors * 3.0
	_box(k, 0, 4.6 + floors * 1.5, -0.4, 15, floors * 3.0, 8.8, wall)
	_box(k, 0, 2.3, -2.4, 15, 4.6, 4.8, Color(wall).darkened(0.18))
	for i in 5: _arch(k, Vector3((i - 2) * 3.0, 0, 4.02), 2.2, 4.6, 0.4, 0.7, Color(trim))
	for s: float in [-1.0, 1.0]: _arch(k, Vector3(s * 7.52, 0, 2.0), 2.4, 4.6, 0.7, 0.7, Color(trim), s * PI / 2)
	_box(k, 0, 4.7, 0, 15.5, 0.35, 9.3, trim)
	for i in 5: _win(k, g, Vector3((i - 2) * 3.0, 1.8, 0.06), Vector2(1.6, 2.6), 0.0, i % 2 == 0, "8a5a3c")
	for f in floors:
		var y := 6.4 + f * 3.0
		for i in 5:
			var x := (i - 2) * 2.9
			_win(k, g, Vector3(x, y, 4.04), Vector2(1.1, 1.8), 0.0, (i + f + v) % 4 == 0, trim)
			for s: float in [-1.0, 1.0]: _plate(k, Vector3(x + s * 0.95, y, 4.06), Vector2(0.5, 1.9), Basis.IDENTITY, Color(["4a7a5a", "3f7391", "7a5a3c"][v])) # persiane
			if (i + f) % 2 == 0:
				_box(k, x, y - 1.2, 4.5, 2.2, 0.16, 1.0, trim)
				_box(k, x, y - 0.65, 4.95, 2.2, 0.08, 0.08, "4a4450")
				for q in 5: _box(k, x - 1.0 + q * 0.5, y - 0.92, 4.95, 0.05, 0.5, 0.05, "4a4450")
				_flowers(k, Vector3(x, y - 0.95, 4.75), 1.8, 4, ["e8563f", "ff9a6a", "6e9a47"], f + i)
		for s: float in [-1.0, 1.0]:
			for z: float in [-2.4, 1.6]: _win(k, g, Vector3(s * 7.54, y, z), Vector2(1.1, 1.7), s * PI / 2, (f + int(z)) % 3 == 0, trim)
	_box(k, 0, h + 0.15, -0.4, 15.9, 0.5, 9.7, trim)
	if v == 1: # terrazza con pergola
		for x: float in [-4.5, 0.0, 4.5]:
			for z: float in [-2.5, 2.5]: _box(k, x, h + 1.6, z, 0.2, 2.8, 0.2, "8a6a4a")
		for i in 7: _box(k, 0, h + 3.05, -3 + i, 10, 0.12, 0.2, "a5825a")
		for i in 5: Forme.foliage(k, Vector3((i - 2) * 2.2, h + 3.2, (i % 2) * 1.6 - 0.8), Vector3(2.4, 0.8, 2.2), Color("6e9a47"), 7, 4)
	else:
		LandscapeModels.roof(k, Vector3(0, h + 0.4, -0.4), 15.6, 9.6, 2.4, Color("b5553f"))
		for x: float in [-4.6, 3.8]: _box(k, x, h + 2.2, -1.6, 0.9, 2.4, 0.9, "8a5a4a")

static func _campanile(k: MeshKit, g: MeshKit, v: int) -> void:
	var wall: String = ["f6e6c8", "fbf6ec", "efd2b0"][v]; var top: String = ["b5553f", "2f7fb0", "5a8a8a"][v]
	_box(k, 0, 3.2, 0, 7.5, 6.4, 12, wall)
	LandscapeModels.roof(k, Vector3(0, 6.4, 0), 8.4, 12.6, 2.8, Color(top))
	_arch(k, Vector3(0, 0, 6.06), 1.8, 3.6, 0.5, 0.1, Color("d8b890"))
	_box(k, 0, 1.4, 6.02, 1.7, 2.8, 0.1, "7a4a34")
	k.blob(Vector3(0, 5.6, 6.06), Vector3(1.7, 1.7, 0.12), Materia.di(Color("4d9ac0"), Materia.VETRO), 1.0, Basis.IDENTITY, 12, 5)
	for z: float in [-3.4, 0.0, 3.4]:
		for s: float in [-1.0, 1.0]: _win(k, g, Vector3(s * 3.79, 3.6, z), Vector2(0.8, 2.2), s * PI / 2, true, "d8b890")
	var p := Vector3(5.6, 0, 3.2); var h := 15.0 + v * 2.0
	_box(k, p.x, h * 0.5, p.z, 3.8, h, 3.8, wall)
	for y: float in [5.0, 10.0, h]: _box(k, p.x, y, p.z, 4.2, 0.35, 4.2, "d8b890")
	for s: float in [-1.0, 1.0]: # cella campanaria
		for z: float in [-1.0, 1.0]: _box(k, p.x + s * 1.5, h + 1.7, p.z + z * 1.5, 0.7, 3.0, 0.7, wall)
	_box(k, p.x, h + 3.3, p.z, 4.2, 0.4, 4.2, "d8b890")
	k.lathe([Vector2(0.95, h + 0.9), Vector2(0.8, h + 1.2), Vector2(0.5, h + 2.1), Vector2(0, h + 2.4)], Color("c99a3a"), Transform3D(Basis.IDENTITY, Vector3(p.x, 0, p.z)), 10)
	k.lathe([Vector2(2.0, h + 3.5), Vector2(1.9, h + 4.3), Vector2(1.2, h + 5.4), Vector2(0, h + 6.0)], Color(top), Transform3D(Basis.IDENTITY, Vector3(p.x, 0, p.z)), 12)
	LandscapeModels.col(k, Vector3(p.x, h + 5.9, p.z), 1.6, 0.1, 0.04, "d8ad4c", 5)

static func _rifugio(k: MeshKit, g: MeshKit, v: int) -> void:
	_box(k, 0, 1.5, 0, 15, 3.0, 9.5, "8d8f98")
	_box(k, 0, 5.6, 0, 14.4, 5.4, 9.0, "a5744c")
	for f in 2:
		var y := 4.8 + f * 2.8
		_box(k, 0, y - 1.35, 5.2, 14.8, 0.2, 1.5, "7a5236")
		_box(k, 0, y - 0.3, 5.9, 14.8, 0.12, 0.12, "7a5236")
		for i in 9: _box(k, -7.2 + i * 1.8, y - 0.8, 5.9, 0.12, 1.0, 0.1, "7a5236")
		for i in 6:
			_win(k, g, Vector3((i - 2.5) * 2.35, y, 4.54), Vector2(1.1, 1.4), 0.0, (i + f + v) % 3 != 0, "f4e6d0")
		_flowers(k, Vector3(0, y - 0.35, 6.0), 13.5, 12, ["d8342f", "ff6f61", "4a7a4a"], f)
	for x: float in [-4.8, 0.0, 4.8]: _win(k, g, Vector3(x, 1.5, 4.79), Vector2(1.9, 1.7), 0.0, true, "5d4a3c")
	var c := Color(["694b44", "4a5a6a", "7a4a3a"][v])
	LandscapeModels.roof(k, Vector3(0, 8.3, 0), 16.4, 11.8, 4.6, c)
	LandscapeModels.roof(k, Vector3(0, 8.6, 0), 15.8, 11.4, 4.6, Color("f1fbff"))
	for s: float in [-1.0, 1.0]: # abbaini
		_box(k, s * 3.9, 10.2, 3.4, 2.2, 1.8, 3.0, "a5744c")
		_win(k, g, Vector3(s * 3.9, 10.2, 4.96), Vector2(1.0, 1.1), 0.0, true, "f4e6d0")
		LandscapeModels.roof(k, Vector3(s * 3.9, 11.1, 3.5), 3.0, 3.8, 1.2, Color("f1fbff"))
	for x: float in [-5.4, 5.0]:
		_box(k, x, 12.2, -2.0, 1.2, 3.4, 1.2, "8d8f98"); _box(k, x, 14.0, -2.0, 1.5, 0.35, 1.5, "f1fbff")
	for i in 4: k.blob(Vector3(-5 + i * 3.4, 0.4, 7.0), Vector3(3.6, 1.2, 1.8), Color("f4fbff"), 1.0, Basis.IDENTITY, 9, 5)

static func _saloon(k: MeshKit, g: MeshKit, v: int) -> void:
	var c: String = ["b5744a", "8f6a4a", "a5533c"][v]
	_box(k, 0, 3.2, -1, 11, 6.4, 8, c)
	_box(k, 0, 4.6, 3.1, 11.6, 9.2, 0.4, Color(c).lightened(0.12)) # facciata finta, piu' alta della casa
	_box(k, 0, 9.4, 3.1, 7.0, 1.2, 0.5, Color(c).lightened(0.12))
	_box(k, 0, 10.1, 3.2, 7.6, 0.3, 0.8, "f0e0c0"); _box(k, 0, 9.0, 3.4, 12.0, 0.25, 0.6, "f0e0c0")
	_box(k, 0, 7.9, 3.4, 7.4, 1.5, 0.2, "5a2f22")
	for i in 5: _box(g, -2.6 + i * 1.3, 7.9, 3.54, 0.8, 0.9 - 0.3 * ((i + v) % 2), 0.06, "ffd98a") # insegna illuminata
	_box(k, 0, 0.25, 4.7, 12, 0.5, 3.2, "7a5638")
	_box(k, 0, 3.7, 4.8, 12.2, 0.22, 3.4, "7a5638"); _box(k, 0, 4.8, 6.3, 12.0, 0.12, 0.12, "f0e0c0")
	for i in 6:
		_box(k, -5.6 + i * 2.24, 2.0, 6.2, 0.24, 3.5, 0.24, "f0e0c0")
		_box(k, -5.6 + i * 2.24, 4.3, 6.3, 0.12, 1.0, 0.12, "f0e0c0")
	for x: float in [-3.6, 3.6]:
		_win(k, g, Vector3(x, 2.1, 3.34), Vector2(1.9, 1.7), 0.0, true, "f0e0c0")
		_win(k, g, Vector3(x, 5.6, 3.34), Vector2(1.2, 1.7), 0.0, false, "f0e0c0")
	_win(k, g, Vector3(0, 5.6, 3.34), Vector2(1.2, 1.9), 0.0, true, "f0e0c0")
	for s: float in [-1.0, 1.0]: _box(k, s * 0.55, 1.5, 3.5, 1.0, 1.5, 0.1, "d8a060") # porte a vento
	for x: float in [-4.9, 4.4]:
		LandscapeModels.col(k, Vector3(x, 0.5, 5.6), 1.2, 0.5, 0.46, "8a5a36", 9)

## Arredi bassi in fila lungo la pista: circa otto metri, poco profondi.
static func _edge(k: MeshKit, g: MeshKit, kind: String, v: int) -> void:
	match kind:
		"staccionata":
			var c := Color(["a87b4c", "f4efe2", "8d7560"][v])
			for i in 5:
				_box(k, -3.8 + i * 1.9, 0.62, 0, 0.2, 1.25, 0.2, c.darkened(0.12), 0.05 * (i % 3))
			for y: float in [0.5, 0.95]: _box(k, 0, y, 0.02, 7.8, 0.17, 0.09, c)
			_flowers(k, Vector3(0, 0.22, 0.3), 7.0, 7, ["ffffff", "ffe27a", "6fa858"], v)
		"stendardi":
			for i in 3:
				var x := (i - 1) * 2.9; var c := Color(["ff6a4d", "ffc23d", "2fb5b0"][(i + v) % 3])
				LandscapeModels.col(k, Vector3(x, 0, 0), 5.6, 0.1, 0.06, "e8ecef", 5)
				for n in 4: # vela stretta e curva
					var y0 := 1.7 + n * 0.95; var w0 := [0.75, 1.05, 1.1, 0.85, 0.2][n] as float; var w1 := [0.75, 1.05, 1.1, 0.85, 0.2][n + 1] as float
					var z0 := sin(n * 0.8 + i) * 0.14; var z1 := sin((n + 1) * 0.8 + i) * 0.14
					var q := [Vector3(x + 0.08, y0, 0), Vector3(x + 0.08, y0 + 0.95, 0), Vector3(x + w1, y0 + 0.95, z1), Vector3(x + w0, y0, z0)]
					var c2 := c if n % 2 == 0 else Color("fff6e4")
					k.quad(q[0], q[1], q[2], q[3], c2); k.quad(q[3], q[2], q[1], q[0], c2)
		"massi", "massi_rossi":
			var cs: Array = ["d6cdb8", "c4baa4", "e2dac8"] if kind == "massi" else ["c4683a", "dd8d56", "a9512f"]
			LandscapeModels.rock(k, Vector3(-1.2, 0.8, 0), Vector3(3.2, 2.3 + v * 0.4, 2.4), cs[0], v)
			LandscapeModels.rock(k, Vector3(1.4, 0.55, 0.3), Vector3(2.3, 1.6, 2.0), cs[1], v + 1.7)
			LandscapeModels.rock(k, Vector3(2.9, 0.3, -0.3), Vector3(1.2, 0.9, 1.1), cs[2], v + 3.0)
			if kind == "massi":
				for i in 3: Forme.foliage(k, Vector3(-2.6 + i * 2.3, 0.3, 0.9), Vector3(1.1, 0.8, 0.8), Color("6aa94e"), 6, 4)
		"aiuola":
			_box(k, 0, 0.28, 0, 6.4, 0.56, 1.3, "c9b08a")
			for i in 4: k.blob(Vector3(-2.3 + i * 1.55, 0.85, 0), Vector3(1.7, 1.0, 1.2), Color("5f9a4a" if i % 2 else "76ae56"), 0.8, Basis.IDENTITY, 8, 5)
			_flowers(k, Vector3(0, 1.2, 0.25), 5.8, 11, [["ff6f91", "ffd84d", "ffffff"], ["f0862e", "f6d04a", "d8342f"], ["b58cff", "ffffff", "ff9fc8"]][v], v)
		"canneto":
			for i in 9:
				var x := (i - 4) * 0.72; var z := sin(i * 2.3) * 0.5
				for q in 3: Forme.frond(k, Vector3(x, 0, z), i * 2.4 + q * 2.1, 1.1, 0.2, 1.5 + 0.25 * ((i + q + v) % 3), 0.5, Color(["7fb552", "9cc866", "5f9a48"][(i + q) % 3]), 3)
				if i % 2 == 0: k.blob(Vector3(x + 0.1, 1.75 + 0.2 * (i % 3), z), Vector3(0.24, 0.6, 0.24), Color(["fff6e4", "e8c890", "ffd1dc"][v]), 1.0, Basis.IDENTITY, 6, 4)
		"panche":
			for x: float in [-2.2, 2.2]:
				for i in 3: _box(k, x, 0.55, 0.28 - i * 0.24, 2.3, 0.08, 0.2, "a5744c")
				for i in 2: _box(k, x, 0.85 + i * 0.26, -0.36, 2.3, 0.2, 0.08, "a5744c")
				for s: float in [-0.95, 0.95]: _box(k, x + s, 0.35, 0, 0.12, 0.7, 0.8, "3f4654")
			LandscapeModels.col(k, Vector3.ZERO, 0.7, 0.6, 0.75, "cb8059", 9)
			Forme.foliage(k, Vector3(0, 1.25, 0), Vector3(1.6, 1.4, 1.6), Color("6e9a47"), 7, 5)
			_flowers(k, Vector3(0, 1.8, 0.4), 1.1, 4, ["ffb84d", "ff7a5c", "ffffff"], v)
		"ringhiera_neon":
			for i in 5: _box(k, -3.8 + i * 1.9, 0.6, 0, 0.16, 1.2, 0.16, "5b5f74")
			for y: float in [0.45, 1.15]: k.tube(Vector3(-3.9, y, 0), Vector3(3.9, y, 0), 0.07, 0.07, Color("8f96ab"), 5)
			_box(g, 0, 0.8, 0.06, 7.7, 0.12, 0.08, ThemeModels.NEON[v])
			for i in 3: _box(k, -2.6 + i * 2.5, 0.35, -0.7, 1.0, 0.7, 0.8, ["b0763a", "4c6470", "7a4a3a"][(i + v) % 3])
		"muretto":
			for i in 6:
				var h := 0.7 + 0.35 * ((i * 5 + v) % 3)
				_box(k, -3.1 + i * 1.24, h * 0.5, 0, 1.2, h, 0.9, ["a8a088", "b9ae92", "989078"][(i + v) % 3], 0.03 * (i % 3 - 1))
			for i in 4: Forme.foliage(k, Vector3(-2.7 + i * 1.8, 0.9 + 0.2 * (i % 2), 0.2), Vector3(1.4, 0.6, 1.1), Color("5a9a48" if i % 2 else "77b058"), 6, 4)
		"catena":
			for i in 4:
				LandscapeModels.col(k, Vector3(-3.6 + i * 2.4, 0, 0), 1.3, 0.24, 0.16, "4a3a44", 6)
				LandscapeModels.ball(g, Vector3(-3.6 + i * 2.4, 1.45, 0), Vector3.ONE * 0.34, "ff8a3a")
				if i < 3:
					for q in 4:
						var a := q / 4.0; var b := (q + 1) / 4.0
						k.tube(Vector3(-3.6 + (i + a) * 2.4, 1.1 - sin(a * PI) * 0.4, 0), Vector3(-3.6 + (i + b) * 2.4, 1.1 - sin(b * PI) * 0.4, 0), 0.06, 0.06, Color("7a6a74"), 4)
		"paletti_neve":
			for i in 5:
				var x := -3.6 + i * 1.8
				LandscapeModels.col(k, Vector3(x, 0, 0), 1.9, 0.07, 0.07, "e2333f" if i % 2 else "2f6fd0", 5)
				_box(k, x, 1.55, 0, 0.16, 0.3, 0.16, "ffffff")
			for y: float in [0.6, 1.1]: _box(k, 0, y, 0, 7.4, 0.2, 0.03, "ff9a3a")
			for i in 4: k.blob(Vector3(-2.8 + i * 1.9, 0.15, 0.35), Vector3(2.4, 0.7, 1.3), Color("f4fbff"), 1.0, Basis.IDENTITY, 8, 4)

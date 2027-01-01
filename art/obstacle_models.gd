class_name ObstacleModels
## Modelli originali degli ostacoli di Corso Tramonto, Scogliera, Bosco, Vetta e Nastro d'Arcobaleno. Centrati a meta' altezza, muso verso -Z.

const KINDS := ["taxi", "cono", "gabbiano", "onda", "tronco", "fungo", "gufo", "pinguino", "valanga", "pupazzo", "medusa"]
const INK := Color("1d1a26")
const WHITE := Color("fbf8f2")

static func _eyes(k: MeshKit, y: float, z: float, gap: float, r: float) -> void:
	for s: float in [-1.0, 1.0]:
		k.blob(Vector3(s * gap, y, z), Vector3(r * 2.0, r * 2.4, r), WHITE, 1.0, Basis.IDENTITY, 14, 9)
		k.blob(Vector3(s * gap * 0.95, y, z - r * 0.35), Vector3(r * 1.1, r * 1.5, r * 0.6), INK, 1.0, Basis.IDENTITY, 12, 8)

static func make(o: Dictionary) -> Node3D:
	var n := Node3D.new()
	var k := MeshKit.new()
	var g := MeshKit.new()
	var r: float = o.r
	var h: float = o.h
	var lo := -h * 0.5
	var holder := n
	match o.tipo:
		"taxi":
			k.blob(Vector3(0, lo + 0.75, 0), Vector3(r * 1.7, 0.85, r * 2.6), Color("ffc02e"), 0.45, Basis.IDENTITY, 24, 12)
			k.blob(Vector3(0, lo + 1.35, 0.1), Vector3(r * 1.4, 0.95, r * 1.5), Color("ffd257"), 0.55, Basis.IDENTITY, 24, 12)
			k.blob(Vector3(0, lo + 1.42, 0.1), Vector3(r * 1.44, 0.5, r * 1.3), Color("27405c"), 0.5, Basis.IDENTITY, 24, 10)
			for i in 6: # fascia a scacchi
				for s: float in [-1.0, 1.0]:
					k.blob(Vector3(s * r * 0.85, lo + 0.8, (i - 2.5) * 0.4), Vector3(0.06, 0.2, 0.36), INK if i % 2 else WHITE, 0.4)
			for x: float in [-1.0, 1.0]:
				for z: float in [-1.0, 1.0]:
					k.blob(Vector3(x * r * 0.72, lo + 0.38, z * r * 0.8), Vector3(0.36, 0.76, 0.76), INK, 0.75, Basis.IDENTITY, 16, 12)
				g.blob(Vector3(x * r * 0.5, lo + 0.78, -r * 1.28), Vector3(0.34, 0.28, 0.12), Color("fff3c4"), 0.8)
				g.blob(Vector3(x * r * 0.5, lo + 0.78, r * 1.28), Vector3(0.3, 0.2, 0.1), Color("ff4a3a"), 0.7)
			g.blob(Vector3(0, lo + 1.95, 0.1), Vector3(0.7, 0.28, 0.3), Color("ffe9a0"), 0.5)
		"cono":
			k.blob(Vector3(0, lo + 0.14, 0), Vector3(r * 2.0, 0.28, r * 2.0), Color("d9481f"), 0.35, Basis.IDENTITY, 20, 8)
			k.lathe([Vector2(r * 0.72, 0.2), Vector2(r * 0.66, 0.35), Vector2(r * 0.22, h - 0.18), Vector2(r * 0.12, h - 0.04), Vector2(0, h)], Color("ff6a2b"), Transform3D(Basis.IDENTITY, Vector3(0, lo, 0)), 24)
			for y: float in [0.38, 0.66]:
				var q := lerpf(r * 0.66, r * 0.22, y)
				k.lathe([Vector2(q + 0.05, h * y - 0.18), Vector2(q + 0.02, h * y + 0.18)], WHITE, Transform3D(Basis.IDENTITY, Vector3(0, lo, 0)), 24)
		"gabbiano":
			k.blob(Vector3(0, 0, 0), Vector3(1.0, 1.05, 1.7), WHITE, 0.95, Basis.IDENTITY, 20, 14)
			k.blob(Vector3(0, 0.62, -0.75), Vector3(0.78, 0.78, 0.78), WHITE, 1.0, Basis.IDENTITY, 18, 12)
			k.lathe([Vector2(0.17, 0), Vector2(0.12, 0.3), Vector2(0, 0.55)], Color("ffab2e"), Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(0, 0.55, -1.08)), 12)
			_eyes(k, 0.74, -1.04, 0.2, 0.11)
			for s: float in [-1.0, 1.0]:
				k.blob(Vector3(s * 1.05, 0.3, 0.1), Vector3(1.6, 0.16, 0.8), Color("aebccb"), 0.9, Basis(Vector3.BACK, s * 0.35), 20, 8)
				k.blob(Vector3(s * 1.78, 0.58, 0.18), Vector3(0.55, 0.13, 0.5), INK, 0.9, Basis(Vector3.BACK, s * 0.35), 14, 7)
				k.tube(Vector3(s * 0.2, -0.45, 0.1), Vector3(s * 0.2, lo + 0.05, 0.05), 0.06, 0.06, Color("ffab2e"), 8)
				k.blob(Vector3(s * 0.2, lo + 0.06, -0.08), Vector3(0.34, 0.1, 0.42), Color("ffab2e"), 0.7)
			k.blob(Vector3(0, 0.05, 1.0), Vector3(0.6, 0.12, 0.7), Color("aebccb"), 0.8)
		"onda":
			for i in 5: # cresta che si arriccia
				var x := (i - 2) * r * 0.42
				var top := h * (1.0 - 0.13 * absf(i - 2.0))
				k.blob(Vector3(x, lo + top * 0.4, 0.15), Vector3(r * 0.8, top * 0.95, r * 1.3), Color("2f9fcf").lightened(0.05 * i), 0.95, Basis(Vector3.RIGHT, -0.25), 18, 12)
				k.blob(Vector3(x, lo + top * 0.86, -0.35), Vector3(r * 0.62, 0.42, 0.75), Color("e9fbff"), 1.0, Basis.IDENTITY, 16, 10)
				k.blob(Vector3(x, lo + 0.14, -0.75), Vector3(r * 0.6, 0.32, 0.6), Color("d3f3fb"), 1.0, Basis.IDENTITY, 14, 8)
		"tronco":
			holder = Node3D.new()
			holder.name = "Rotola"
			n.add_child(holder)
			var side := Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0, -r))
			var q := h * 0.5
			k.lathe([Vector2(0, 0), Vector2(q * 0.8, 0), Vector2(q, 0.12), Vector2(q * 0.96, r), Vector2(q, r * 2.0 - 0.12), Vector2(q * 0.8, r * 2.0), Vector2(0, r * 2.0)], Color("8a5a36"), side, 22)
			for z: float in [-r - 0.02, r + 0.02]:
				k.blob(Vector3(0, 0, z), Vector3(q * 1.5, q * 1.5, 0.06), Color("e3bb82"), 1.0, Basis.IDENTITY, 20, 8)
				k.blob(Vector3(0, 0, z * 1.01), Vector3(q * 0.8, q * 0.8, 0.07), Color("c08f58"), 1.0, Basis.IDENTITY, 18, 8)
			for i in 4:
				var u := Basis(Vector3.BACK, TAU * i / 4)
				k.blob(u * Vector3(0, q, 0) + Vector3(0, 0, (i - 1.5) * r * 0.45), Vector3(0.36, 0.16, 0.5), Color("7fb35a"), 0.9, u)
		"fungo":
			k.lathe([Vector2(0, 0), Vector2(r * 0.55, 0), Vector2(r * 0.6, 0.25), Vector2(r * 0.38, h * 0.55), Vector2(r * 0.4, h * 0.68)], Color("f4e6cc"), Transform3D(Basis.IDENTITY, Vector3(0, lo, 0)), 22)
			k.lathe([Vector2(0, h * 0.56), Vector2(r * 0.8, h * 0.52), Vector2(r * 1.12, h * 0.56), Vector2(r * 1.05, h * 0.74), Vector2(r * 0.72, h * 0.92), Vector2(r * 0.3, h), Vector2(0, h * 1.01)], Color("7a58c9"), Transform3D(Basis.IDENTITY, Vector3(0, lo, 0)), 26)
			for i in 7:
				var a := TAU * i / 6.0
				var d := 0.0 if i == 6 else r * 0.78
				g.blob(Vector3(cos(a) * d, lo + h * (0.99 if i == 6 else 0.86), sin(a) * d), Vector3(0.42, 0.2, 0.42), Color("8ff0d0"), 1.0, Basis.IDENTITY, 14, 8)
		"gufo":
			k.blob(Vector3(0, -0.1, 0), Vector3(r * 1.6, h * 0.86, r * 1.4), Color("8a6a4a"), 0.9, Basis.IDENTITY, 24, 16)
			k.blob(Vector3(0, -0.3, -r * 0.4), Vector3(r * 1.1, h * 0.55, r * 0.8), Color("e0c79a"), 0.95, Basis.IDENTITY, 20, 12)
			for s: float in [-1.0, 1.0]:
				k.blob(Vector3(s * r * 0.84, -0.12, 0.1), Vector3(0.32, h * 0.6, r * 1.1), Color("6d5138"), 0.95, Basis(Vector3.BACK, s * 0.15), 16, 12)
				k.lathe([Vector2(0.24, 0), Vector2(0.16, 0.24), Vector2(0, 0.55)], Color("6d5138"), Transform3D(Basis(Vector3.FORWARD, s * 0.4), Vector3(s * r * 0.45, h * 0.27, 0)), 12)
				g.blob(Vector3(s * 0.34, h * 0.18, -r * 0.62), Vector3(0.52, 0.52, 0.22), Color("ffe27a"), 1.0, Basis.IDENTITY, 18, 10)
				k.blob(Vector3(s * 0.32, h * 0.18, -r * 0.72), Vector3(0.24, 0.28, 0.14), INK, 1.0, Basis.IDENTITY, 14, 8)
				k.blob(Vector3(s * 0.3, lo + 0.08, -0.3), Vector3(0.34, 0.16, 0.4), Color("f0a63c"), 0.8)
			k.lathe([Vector2(0.13, 0), Vector2(0, 0.32)], Color("f0a63c"), Transform3D(Basis(Vector3.RIGHT, -PI * 0.62), Vector3(0, h * 0.09, -r * 0.7)), 10)
		"pinguino":
			k.blob(Vector3(0, 0, 0), Vector3(r * 1.5, h, r * 1.4), Color("2b3650"), 0.9, Basis.IDENTITY, 24, 16)
			k.blob(Vector3(0, -0.06, -r * 0.28), Vector3(r * 1.15, h * 0.8, r * 1.0), WHITE, 0.95, Basis.IDENTITY, 20, 12)
			_eyes(k, h * 0.26, -r * 0.68, 0.2, 0.09)
			k.lathe([Vector2(0.12, 0), Vector2(0, 0.3)], Color("ffab2e"), Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(0, h * 0.13, -r * 0.72)), 10)
			for s: float in [-1.0, 1.0]:
				k.blob(Vector3(s * r * 0.82, 0, 0), Vector3(0.18, h * 0.6, 0.5), Color("2b3650"), 0.9, Basis(Vector3.BACK, s * 0.35))
				k.blob(Vector3(s * 0.28, lo + 0.06, -0.3), Vector3(0.36, 0.14, 0.5), Color("ffab2e"), 0.8)
			k.blob(Vector3(0, -h * 0.02 + 0.08, 0), Vector3(r * 1.72, 0.26, r * 1.62), Color("e2543b"), 0.9, Basis.IDENTITY, 22, 8)
		"valanga":
			holder = Node3D.new()
			holder.name = "Rotola"
			n.add_child(holder)
			k.blob(Vector3.ZERO, Vector3.ONE * r * 1.85, Color("f1f8fc"), 1.0, Basis.IDENTITY, 26, 18)
			for i in 11:
				var y := 1.0 - 2.0 * (i + 0.5) / 11.0
				var a := i * 2.4
				var d := Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y))
				k.blob(d * r * 0.78, Vector3.ONE * r * (0.5 + 0.12 * (i % 3)), Color("dcebf4") if i % 2 else Color("ffffff"), 1.0, Basis.IDENTITY, 14, 10)
		"pupazzo":
			for q: Array in [[0.24, 0.98], [0.62, 0.72], [0.9, 0.5]]:
				k.blob(Vector3(0, lo + h * q[0], 0), Vector3.ONE * r * 1.6 * float(q[1]), WHITE, 1.0, Basis.IDENTITY, 24, 16)
			_eyes(k, lo + h * 0.94, -r * 0.36, 0.15, 0.07)
			k.lathe([Vector2(0.09, 0), Vector2(0, 0.5)], Color("ff8a2e"), Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(0, lo + h * 0.89, -r * 0.36)), 12)
			k.blob(Vector3(0, lo + h * 0.77, 0), Vector3(r * 0.95, 0.2, r * 0.95), Color("2f9f8f"), 0.9, Basis.IDENTITY, 22, 8)
			k.blob(Vector3(0.24, lo + h * 0.64, -r * 0.5), Vector3(0.22, 0.55, 0.12), Color("2f9f8f"), 0.6)
			k.lathe([Vector2(0, 0), Vector2(0.42, 0), Vector2(0.4, 0.08), Vector2(0.27, 0.12), Vector2(0.24, 0.42), Vector2(0, 0.44)], Color("4a3f78"), Transform3D(Basis(Vector3.BACK, 0.12), Vector3(0, lo + h * 1.03, 0)), 20)
			for s: float in [-1.0, 1.0]:
				k.tube(Vector3(s * 0.45, lo + h * 0.62, 0), Vector3(s * 1.15, lo + h * 0.8, -0.1), 0.05, 0.03, Color("6d4a30"), 8)
		"medusa": # lanterna viva che fluttua a pelo della pista
			g.lathe([Vector2(0, h * 0.5), Vector2(r * 0.55, h * 0.46), Vector2(r * 0.95, h * 0.28), Vector2(r * 1.05, h * 0.08), Vector2(r * 0.85, 0), Vector2(0, h * 0.06)], Color("7a6cf0"), Transform3D.IDENTITY, 26)
			for i in 8:
				var a := TAU * i / 8
				g.blob(Vector3(cos(a) * r * 0.92, h * 0.08, sin(a) * r * 0.92), Vector3.ONE * 0.34, Color("a8ffe6"), 1.0, Basis.IDENTITY, 12, 8)
				k.tube(Vector3(cos(a) * r * 0.55, 0.0, sin(a) * r * 0.55), Vector3(cos(a + 0.4) * r * 0.7, lo * 0.85, sin(a + 0.4) * r * 0.7), 0.1, 0.03, Color("c9b8ff"), 8)
			_eyes(k, h * 0.22, -r * 0.92, 0.3, 0.14)
	if not k.idx.is_empty():
		holder.add_child(k.node(MeshKit.toon()))
	if not g.idx.is_empty():
		holder.add_child(g.node(MeshKit.glow()))
	return n

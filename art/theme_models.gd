class_name ThemeModels
## Modelli originali di Canyon Rosso, Fabbrica Neon e Rovine Perdute, piu' i loro ostacoli. Li richiama LandscapeModels.make.

const KINDS := ["mesa", "arco_roccia", "cactus", "carro", "traliccio", "capannone", "ciminiera", "container", "insegna", "tubi", "gru", "piramide", "colonna", "volto", "albero_giungla", "muro_rotto", "torcia"]
const OBSTACLES := ["masso", "carrello", "bidone", "totem"]
const NEON := ["28e0d0", "ff4fa3", "ffd23f"]

static func make(k: MeshKit, g: MeshKit, kind: String, v: int) -> void:
	match kind:
		# ---- canyon ----
		"mesa":
			var h := 20.0 + v * 9.0; var r := 13.0 - v
			for i in 5: # strati di roccia di colore alternato
				var a := h * i / 5.0; var rr := r * (1.0 - i * 0.07 + (0.05 if i % 2 else 0.0))
				LandscapeModels.col(k, Vector3(0, a, 0), h / 5.0 + 0.1, rr, rr * 0.95, ["a9512f", "cf7443", "b85d36", "dd8d56", "c4683a"][i], 9)
			for i in 5:
				LandscapeModels.rock(k, Vector3(cos(i * 1.4) * r, 1.0, sin(i * 1.4) * r), Vector3(4, 3.4, 4), "b0572f", i)
		"arco_roccia":
			var n := 9
			for i in n:
				var a := PI * i / (n - 1)
				LandscapeModels.rock(k, Vector3(cos(a) * 6.5, sin(a) * 9.5 + 0.8, 0), Vector3(4.2, 4.2, 3.8), "c96c3e" if i % 2 else "b65a33", a)
		"cactus":
			var h := 3.4 + v * 0.9
			LandscapeModels.col(k, Vector3.ZERO, h, 0.42, 0.36, "4f8f55", 9)
			LandscapeModels.ball(k, Vector3(0, h, 0), Vector3.ONE * 0.76, "4f8f55")
			for s: float in [-1.0, 1.0]:
				var y := h * (0.42 if s > 0 else 0.56)
				k.tube(Vector3(0, y, 0), Vector3(s * 1.1, y + 0.1, 0), 0.26, 0.26, Color("5a9c5f"), 8)
				k.tube(Vector3(s * 1.1, y, 0), Vector3(s * 1.1, y + 1.3, 0), 0.28, 0.24, Color("5a9c5f"), 8)
			LandscapeModels.ball(k, Vector3(0, h + 0.45, 0), Vector3(0.5, 0.35, 0.5), "f07aa0")
		"carro":
			LandscapeModels.box(k, Vector3(0, 1.3, 0), Vector3(2.2, 0.8, 4.2), Color("8a5a36"))
			for z: float in [-1.4, 0.0, 1.4]:
				k.ring(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 1.7, z)), 1.15, 0.09, Color("6d452a"), PI, TAU)
			k.blob(Vector3(0, 2.6, 0), Vector3(2.3, 1.9, 3.7), Color("f2e4c4"), 0.6)
			for x: float in [-1.2, 1.2]:
				for z: float in [-1.4, 1.4]:
					k.ring(Transform3D(Basis(Vector3.FORWARD, PI / 2), Vector3(x, 0.8, z)), 0.72, 0.12, Color("5a3922"))
		"traliccio": # torre dell'acqua
			for x: float in [-1.6, 1.6]:
				for z: float in [-1.6, 1.6]:
					k.tube(Vector3(x * 1.25, 0, z * 1.25), Vector3(x, 7, z), 0.2, 0.17, Color("7a5234"), 7)
			for y: float in [2.4, 5.0]:
				LandscapeModels.box(k, Vector3(0, y, 0), Vector3(4.1, 0.18, 0.18), Color("7a5234"))
				LandscapeModels.box(k, Vector3(0, y, 0), Vector3(0.18, 0.18, 4.1), Color("7a5234"))
			LandscapeModels.col(k, Vector3(0, 7, 0), 3.6, 2.4, 2.4, "a8744a", 14)
			LandscapeModels.col(k, Vector3(0, 10.6, 0), 1.6, 2.8, 0.1, "8c3f2c", 14)
		# ---- fabbrica ----
		"capannone":
			var w := 13.0 + v * 2.0
			LandscapeModels.box(k, Vector3(0, 4, 0), Vector3(w, 8, 11), Color(["565b73", "6b5866", "4c6470"][v]))
			for i in 3: # tetto a dente di sega con vetri accesi
				var x := (i - 1) * w / 3.0
				LandscapeModels.box(k, Vector3(x - w / 9.0, 9.0, 0), Vector3(w / 9.0, 2.2, 10.6), Color("3a3e52"))
				LandscapeModels.box(g, Vector3(x - w / 18.0 + 0.1, 9.0, 0), Vector3(0.12, 1.5, 9.6), Color("ffe1a0"))
			LandscapeModels.box(k, Vector3(0, 2.4, 5.55), Vector3(4.4, 4.6, 0.2), Color("2b2e3d"))
			LandscapeModels.box(g, Vector3(0, 5.0, 5.7), Vector3(5.0, 0.22, 0.2), Color(NEON[v]))
			for s: float in [-1.0, 1.0]:
				LandscapeModels.box(g, Vector3(s * w * 0.36, 4.4, 5.6), Vector3(1.8, 1.3, 0.14), Color("ffcf7d"))
		"ciminiera":
			for i in 1 + v % 2 + 1:
				var p := Vector3((i - 0.5) * 6.0, 0, 0); var h := 24.0 + v * 4 - i * 5
				LandscapeModels.col(k, p, h, 2.0, 1.3, "8c6a6a", 14)
				for q in 3:
					LandscapeModels.col(k, p + Vector3.UP * h * (0.55 + q * 0.15), 1.2, 1.72 - q * 0.12, 1.66 - q * 0.12, "e8e2ea", 14)
				LandscapeModels.ball(g, p + Vector3(0, h + 0.4, 0), Vector3.ONE * 0.8, "ff5a4f")
				for q in 3:
					LandscapeModels.ball(k, p + Vector3(q * 1.3, h + 2.4 + q * 2.3, 0), Vector3.ONE * (2.8 + q), "7f7a98")
		"container":
			for i in 2 + v:
				LandscapeModels.box(k, Vector3((i % 2) * 0.7, 1.2 + (i / 2) * 2.4, (i % 2) * 2.7 - 1.3), Vector3(6.0, 2.3, 2.4), Color(["d8574a", "2f8fa6", "e0a63c", "6f5aa8"][(i + v) % 4]))
				for q in 5:
					LandscapeModels.box(k, Vector3((i % 2) * 0.7 + (q - 2) * 1.1, 1.2 + (i / 2) * 2.4, (i % 2) * 2.7 - 1.3), Vector3(0.16, 2.1, 2.52), Color("2a2c3a"))
		"insegna": # ingranaggio al neon su palo
			LandscapeModels.col(k, Vector3.ZERO, 6.4, 0.22, 0.18, "474b61", 8)
			var up := Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 7.6, 0))
			g.ring(up, 1.3, 0.14, Color(NEON[v]))
			for i in 8:
				var a := TAU * i / 8
				LandscapeModels.box(g, Vector3(cos(a) * 1.7, 7.6 + sin(a) * 1.7, 0), Vector3(0.36, 0.36, 0.24), Color(NEON[v]))
			LandscapeModels.ball(g, Vector3(0, 7.6, 0), Vector3.ONE * 0.6, NEON[(v + 1) % 3])
		"tubi":
			for i in 3:
				var c := Color(["c9793f", "6f8f9c", "b04a56"][i]); var z := (i - 1) * 1.1; var y := 1.2 + i * 0.9
				k.tube(Vector3(-4, y, z), Vector3(4, y, z), 0.42, 0.42, c, 10)
				for x: float in [-4.0, 4.0]:
					k.tube(Vector3(x, 0, z), Vector3(x, y + 0.3, z), 0.42, 0.42, c, 10)
			LandscapeModels.ball(g, Vector3(0, 3.6, 1.1), Vector3.ONE * 0.4, NEON[v])
		"gru":
			LandscapeModels.box(k, Vector3(0, 11, 0), Vector3(1.5, 22, 1.5), Color("e0a63c"))
			LandscapeModels.box(k, Vector3(4.5, 22, 0), Vector3(21, 1.2, 1.2), Color("e0a63c"))
			LandscapeModels.box(k, Vector3(-5, 20.9, 0), Vector3(2.6, 2.2, 1.8), Color("565b73"))
			LandscapeModels.box(k, Vector3(11, 17.6, 0), Vector3(0.14, 8, 0.14), Color("2a2c3a"))
			LandscapeModels.box(k, Vector3(11, 13, 0), Vector3(3.4, 1.8, 1.8), Color("2f8fa6"))
			LandscapeModels.ball(g, Vector3(0, 23, 0), Vector3.ONE * 0.8, "ff5a4f")
		# ---- rovine ----
		"piramide":
			var n := 5 + v
			for i in n:
				var w := 19.0 - i * 2.7
				LandscapeModels.box(k, Vector3(0, 1.3 + i * 2.6, 0), Vector3(w, 2.6, w), Color("a8a184") if i % 2 else Color("958e72"))
				if i % 2 == 0:
					LandscapeModels.box(k, Vector3(w * 0.28, 2.66 + i * 2.6, w * 0.3), Vector3(w * 0.36, 0.16, w * 0.34), Color("5f8f48"))
			for i in n * 2:
				LandscapeModels.box(k, Vector3(0, 0.65 + i * 1.3, 9.9 - i * 0.675), Vector3(4.4, 1.3, 1.4), Color("c2ba9a"))
			LandscapeModels.box(g, Vector3(0, n * 2.6 + 0.9, 0), Vector3(1.4, 1.4, 1.4), Color("5fe0b0"))
		"colonna":
			for i in 3:
				var h: float = [5.6, 3.2, 1.7][(i + v) % 3]; var p := Vector3((i - 1) * 2.6, 0, 0)
				LandscapeModels.box(k, p + Vector3.UP * 0.25, Vector3(1.8, 0.5, 1.8), Color("958e72"))
				LandscapeModels.col(k, p + Vector3.UP * 0.5, h, 0.66, 0.6, "c2ba9a", 10)
				if h > 5: LandscapeModels.box(k, p + Vector3.UP * (h + 0.7), Vector3(1.7, 0.5, 1.7), Color("a8a184"))
				LandscapeModels.ball(k, p + Vector3(0.3, h * 0.6, 0.45), Vector3(0.8, 1.4, 0.5), "6fa552")
		"volto": # maschera di pietra: un uccello stilizzato, inventato per il gioco
			k.blob(Vector3(0, 3.0, 0), Vector3(5.4, 6.2, 4.0), Color("a8a184"), 0.45)
			k.lathe([Vector2(0, 0), Vector2(1.1, 0), Vector2(0, 2.6)], Color("c58a3f"), Transform3D(Basis(Vector3.RIGHT, PI / 2 + 0.35), Vector3(0, 2.9, 1.8)), 4)
			for s: float in [-1.0, 1.0]:
				k.ring(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(s * 1.35, 4.1, 1.95)), 0.72, 0.18, Color("7d7760"))
				LandscapeModels.ball(g, Vector3(s * 1.35, 4.1, 1.9), Vector3(0.9, 0.9, 0.4), "5fe0b0")
			for i in 5:
				LandscapeModels.box(k, Vector3((i - 2) * 1.05, 6.9 - absf(i - 2.0) * 0.35, 0), Vector3(0.75, 2.4, 0.8), Color(["c2ba9a", "8f6f4a"][i % 2]))
		"albero_giungla":
			var h := 10.0 + v * 2.5
			k.tube(Vector3.ZERO, Vector3(0.8, h, 0), 0.85, 0.42, Color("6d5138"), 9)
			for i in 5:
				var a := TAU * i / 5
				k.tube(Vector3(0, 1.6, 0), Vector3(cos(a) * 2.0, 0, sin(a) * 2.0), 0.34, 0.14, Color("6d5138"), 6)
				LandscapeModels.ball(k, Vector3(0.8 + cos(a) * 2.6, h + 0.3 * (i % 2), sin(a) * 2.6), Vector3(4.6, 2.3, 4.6), "3f8a4a" if i % 2 else "58a552")
				LandscapeModels.box(k, Vector3(0.8 + cos(a) * 3.2, h - 2.4, sin(a) * 3.2), Vector3(0.12, 4.2, 0.12), Color("4c7f3c"))
			LandscapeModels.ball(k, Vector3(0.8, h + 1.3, 0), Vector3(5.4, 2.6, 5.4), "6bb85c")
		"muro_rotto":
			for i in 5:
				var h: float = [2.6, 3.4, 1.6, 2.9, 1.0][(i + v) % 5]
				LandscapeModels.box(k, Vector3((i - 2) * 1.7, h / 2, 0), Vector3(1.66, h, 1.3), Color("a8a184") if i % 2 else Color("958e72"))
				LandscapeModels.ball(k, Vector3((i - 2) * 1.7, h, 0), Vector3(1.5, 0.5, 1.2), "6fa552")
		"torcia":
			LandscapeModels.box(k, Vector3(0, 0.5, 0), Vector3(1.1, 1.0, 1.1), Color("958e72"))
			LandscapeModels.col(k, Vector3(0, 1, 0), 1.9, 0.26, 0.42, "7d6b4d", 8)
			g.lathe([Vector2(0.42, 0), Vector2(0.55, 0.5), Vector2(0.2, 1.2), Vector2(0, 1.6)], Color("ffb03a"), Transform3D(Basis.IDENTITY, Vector3(0, 2.8, 0)), 7)

## Ostacolo mobile, centrato a meta' altezza. Un figlio "Rotola" viene fatto girare da TrackView.
static func obstacle(o: Dictionary) -> Node3D:
	var n := Node3D.new(); var k := MeshKit.new(); var g := MeshKit.new(); var r: float = o.r; var h: float = o.h
	var holder: Node3D = n
	match o.tipo:
		"masso":
			holder = Node3D.new(); holder.name = "Rotola"; n.add_child(holder)
			k.blob(Vector3.ZERO, Vector3.ONE * r * 2.0, Color("9a7a62"), 0.9, Basis.IDENTITY, 9, 6)
			for i in 6:
				var d: Vector3 = [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK][i]
				k.blob(d * r * 0.8, Vector3.ONE * r * 0.75, Color("7f6350"), 1.0, Basis.IDENTITY, 7, 5)
		"carrello":
			LandscapeModels.box(k, Vector3(0, -h * 0.12, 0), Vector3(r * 1.7, h * 0.5, r * 1.9), Color("f0b429"))
			LandscapeModels.box(k, Vector3(0, h * 0.3, -0.1), Vector3(r * 1.2, h * 0.36, r * 0.9), Color("2b2e3d"))
			LandscapeModels.box(k, Vector3(0, -h * 0.4, r * 1.3), Vector3(r * 1.3, 0.14, r * 1.1), Color("8d93a8"))
			for x: float in [-1.0, 1.0]:
				for z: float in [-0.7, 0.7]:
					k.ring(Transform3D(Basis(Vector3.FORWARD, PI / 2), Vector3(x * r * 0.85, -h * 0.34, z * r)), 0.26, 0.14, Color("17181f"))
			LandscapeModels.ball(g, Vector3(0, h * 0.54, -0.1), Vector3.ONE * 0.42, "ff8a2f")
		"bidone":
			LandscapeModels.col(k, Vector3(0, -h * 0.5, 0), h, r * 0.86, r * 0.86, "d8574a", 14)
			for y: float in [-0.25, 0.25]:
				k.ring(Transform3D(Basis.IDENTITY, Vector3(0, y * h, 0)), r * 0.86, 0.09, Color("f3efe6"))
			LandscapeModels.ball(g, Vector3(0, h * 0.55, 0), Vector3.ONE * 0.4, "ffd23f")
		"totem":
			for i in 3:
				LandscapeModels.box(k, Vector3(0, -h * 0.33 + i * h * 0.32, 0), Vector3(r * (1.7 - i * 0.2), h * 0.31, r * (1.7 - i * 0.2)), Color(["c58a3f", "4f9a86", "b5524a"][i]))
				for s: float in [-1.0, 1.0]:
					LandscapeModels.ball(g, Vector3(s * r * 0.4, -h * 0.3 + i * h * 0.32, r * (0.86 - i * 0.1)), Vector3(0.34, 0.34, 0.14), "fff0a8")
	holder.add_child(k.node(MeshKit.matte()))
	if not g.idx.is_empty():
		holder.add_child(g.node(MeshKit.glow()))
	return n

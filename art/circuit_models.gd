class_name CircuitModels
## Modelli per Spa e Shanghai: case di pietra delle Ardenne, balle di gomme, pagode, lanterne, torre a sfere, tettoie a fiore. Li richiama LandscapeModels.make.

const KINDS := ["abete", "faggio", "casa_ardenne", "gomme", "tabellone", "pagoda", "lanterne", "torre_sfere", "vetro", "bambu", "tettoia_fiore"]

static func make(k: MeshKit, g: MeshKit, kind: String, v: int) -> void:
	match kind:
		"abete": # pochi triangoli: a Spa ce ne sono centinaia
			var h := 10.0 + v * 2.5; var r := 3.0 + v * 0.3
			k.lathe([Vector2(0.45, 0), Vector2(0.35, h * 0.25)], Color("6b5140"), Transform3D.IDENTITY, 6)
			for i in 4:
				var w := r * (1.0 - i * 0.2)
				var leaf := Color(["2f6b45", "3a7a4c", "347048", "468a55"][i])
				Forme.tier(k, Vector3(0, h * (0.16 + i * 0.17), 0), w, h * 0.36, leaf, leaf.lightened(0.15), 6 if i < 2 else 5, i * 0.7)
		"faggio":
			var h := 8.0 + v * 1.4
			k.lathe([Vector2(0.5, 0), Vector2(0.3, h * 0.6)], Color("7a6552"), Transform3D.IDENTITY, 6)
			for i in 4:
				var p := Vector3(cos(i * 2.1) * 1.6, h * 0.72 + (i % 2) * 0.9, sin(i * 2.1) * 1.6) if i < 3 else Vector3(0, h, 0)
				Forme.foliage(k, p, Vector3(4.8, 3.7, 4.8), Color(["5c9a4a", "6fab52", "528c46", "84b85c"][(i + v) % 4]), 8, 5, 0.2)
		"casa_ardenne":
			LandscapeModels.house(k, Vector3.ZERO, 8.6 + v, 6.8, 2, ["b9ada0", "a89f98", "cfc6b8"][v], "4a525e")
			LandscapeModels.box(k, Vector3(6.6 + v * 0.5, 1.6, 0), Vector3(4.4, 3.2, 5.4), Color("8f8378"))
			LandscapeModels.roof(k, Vector3(6.6 + v * 0.5, 3.2, 0), 5.0, 6.0, 1.7, Color("4a525e"))
		"gomme":
			for i in 5:
				for j in 3 - i % 2:
					LandscapeModels.col(k, Vector3((i - 2) * 1.25, j * 0.52, 0), 0.5, 0.62, 0.62, ["e2333f", "f4f4f4", "2b2d36"][(i + j + v) % 3], 10)
		"tabellone":
			for x: float in [-3.6, 3.6]:
				LandscapeModels.col(k, Vector3(x, 0, 0), 7.6, 0.24, 0.2, "5d6673", 8)
			LandscapeModels.box(k, Vector3(0, 6.2, 0), Vector3(9.4, 4.4, 0.6), Color("20242f"))
			for i in 4:
				LandscapeModels.box(g, Vector3(-1.4 - i % 2 * 0.5, 7.6 - i * 0.95, 0.36), Vector3(5.0 - i % 2, 0.42, 0.1), Color(["ffd23f", "f4f4f4", "7fe0ff", "ff7a6b"][(i + v) % 4]))
				LandscapeModels.box(g, Vector3(3.4, 7.6 - i * 0.95, 0.36), Vector3(1.1, 0.42, 0.1), Color("8dffa0"))
		"pagoda":
			var n := 3 + v
			LandscapeModels.box(k, Vector3(0, 0.5, 0), Vector3(11, 1.0, 11), Color("cfc3b0"))
			for i in n:
				var w := 8.0 - i * 1.1; var y := 1.0 + i * 3.9
				LandscapeModels.box(k, Vector3(0, y + 1.4, 0), Vector3(w, 2.8, w), Color("b23a34"))
				LandscapeModels.box(g, Vector3(0, y + 1.5, 0), Vector3(w * 0.5, 1.3, w + 0.12), Color("ffd58a"))
				LandscapeModels.box(g, Vector3(0, y + 1.5, 0), Vector3(w + 0.12, 1.3, w * 0.5), Color("ffd58a"))
				k.lathe([Vector2(w * 1.02, 2.75), Vector2(w * 0.98, 2.95), Vector2(w * 0.62, 3.5), Vector2(w * 0.4, 4.1), Vector2(0, 4.1)], Color("2f5f5a"), Transform3D(Basis(Vector3.UP, PI / 4), Vector3(0, y, 0)), 4)
				for c in 4:
					var a := PI / 4 + c * PI / 2
					LandscapeModels.ball(k, Vector3(cos(a) * w, y + 3.05, sin(a) * w), Vector3.ONE * 0.7, "e9bd4c")
			LandscapeModels.col(k, Vector3(0, 1.0 + n * 3.9, 0), 3.0, 0.4, 0.05, "e9bd4c", 8)
		"lanterne":
			for x: float in [-2.6, 2.6]:
				LandscapeModels.col(k, Vector3(x, 0, 0), 4.8, 0.16, 0.13, "7a2f2a", 7)
			LandscapeModels.box(k, Vector3(0, 4.7, 0), Vector3(6.2, 0.18, 0.18), Color("7a2f2a"))
			for i in 3:
				var p := Vector3((i - 1) * 1.7, 3.8, 0)
				LandscapeModels.ball(g, p, Vector3(1.1, 1.25, 1.1), "ff5a45")
				LandscapeModels.col(k, p + Vector3.UP * 0.55, 0.3, 0.3, 0.2, "e9bd4c", 8)
				LandscapeModels.col(k, p - Vector3.UP * 1.1, 0.5, 0.06, 0.12, "e9bd4c", 6)
		"torre_sfere": # torre televisiva immaginaria: tre gambe, sfere a scalare, antenna
			for i in 3:
				var a := TAU * i / 3
				k.tube(Vector3(cos(a) * 9, 0, sin(a) * 9), Vector3(cos(a) * 1.5, 20, sin(a) * 1.5), 1.0, 0.8, Color("c9ced8"), 8)
			LandscapeModels.col(k, Vector3.ZERO, 62, 2.1, 1.2, "d9dde6", 12)
			for q: Vector2 in [Vector2(20, 11), Vector2(46, 7.5), Vector2(61, 3.6)]:
				k.blob(Vector3(0, q.x, 0), Vector3.ONE * q.y, Color("c65b7c"), 1.0, Basis.IDENTITY, 14, 9)
				g.ring(Transform3D(Basis.IDENTITY, Vector3(0, q.x, 0)), q.y * 0.52, 0.16, Color("ffe1a0"))
			LandscapeModels.col(k, Vector3(0, 62, 0), 17, 0.5, 0.08, "c9ced8", 7)
		"vetro": # grattacielo di vetro, con la cima diversa per variante
			var h := 34.0 + v * 12
			LandscapeModels.box(k, Vector3(0, h * 0.5, 0), Vector3(11, h, 11), Materia.di(Color(["6f9fb8", "7f8fb0", "78b0ac"][v]), Materia.VETRO))
			for i in int(h / 4.0):
				LandscapeModels.box(k, Vector3(0, 3.0 + i * 4.0, 0), Vector3(11.2, 0.5, 11.2), Color("dfe8ee"))
			for s: float in [-1.0, 1.0]:
				LandscapeModels.box(g, Vector3(s * 5.62, h * 0.55, 0), Vector3(0.1, h * 0.7, 0.4), Color(["7fe0ff", "ffd58a", "ff8fb0"][v]))
			if v == 0: LandscapeModels.roof(k, Vector3(0, h, 0), 11, 11, 8, Color("5b87a0"))
			elif v == 1: LandscapeModels.col(k, Vector3(0, h, 0), 9, 5.2, 0.3, "8f9fc0", 4)
			else:
				for s: float in [-1.0, 1.0]:
					LandscapeModels.box(k, Vector3(s * 4.2, h + 3, 0), Vector3(2.4, 6, 10), Color("78b0ac"))
		"bambu":
			for i in 9:
				var a := i * 2.4; var r := 0.4 + i * 0.17; var h := 4.6 + (i * 7 + v * 3) % 5 * 0.6
				var foot := Vector3(cos(a) * r, 0, sin(a) * r); var tip := foot * 1.5 + Vector3.UP * h
				k.tube(foot, tip, 0.12, 0.08, Color("8db255" if i % 2 else "a5c465"), 6)
				LandscapeModels.ball(k, tip, Vector3(1.5, 1.1, 1.5), "5f9a4a" if i % 2 else "79b058")
		"tettoia_fiore": # tribuna coperta da petali
			HarborModels.stand(k, 2)
			for x: float in [-4.0, 4.0]:
				LandscapeModels.col(k, Vector3(x, 0, -4.4), 11.5, 0.3, 0.22, "e8ecef", 8)
				k.lathe([Vector2(0.3, 0), Vector2(3.0, 0.9), Vector2(4.6, 2.0), Vector2(4.5, 2.15), Vector2(2.6, 1.3), Vector2(0, 0.7)], Color(["f0a0a8", "f4f0ea", "a8d0c0"][v]), Transform3D(Basis.IDENTITY, Vector3(x, 11.2, -3.2)), 12)

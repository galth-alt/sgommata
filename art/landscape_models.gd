class_name LandscapeModels
extends RefCounted
## Modelli del paesaggio costruiti dal codice (case, alberi, rocce, cristalli...). make(tipo, variante) restituisce {body, light}: forma opaca e forma luminosa (MeshKit).

static func box(k: MeshKit, p: Vector3, s: Vector3, c: Color, yaw := 0.0) -> void:
	if minf(s.x, minf(s.y, s.z)) > 1.0:
		Forme.block(k, p, s, c, yaw)
		return
	var b := Basis(Vector3.UP, yaw)
	var v: Array[Vector3] = []
	for n in 8:
		v.append(p + b * (Vector3(1 if n & 1 else -1, 1 if n & 2 else -1, 1 if n & 4 else -1) * s * 0.5))
	for face: Array in [[0, 2, 3, 1], [4, 5, 7, 6], [0, 4, 6, 2], [1, 3, 7, 5], [0, 1, 5, 4], [2, 6, 7, 3]]:
		var a := v[face[0]]; var d := v[face[1]]; var e := v[face[2]]; var f := v[face[3]]
		if (e - a).cross(d - a).dot((a + d + e + f) * 0.25 - p) < 0:
			k.quad(a, f, e, d, c)
		else:
			k.quad(a, d, e, f, c)

static func ball(k: MeshKit, p: Vector3, s: Vector3, c: String, e := 0.8, yaw := 0.0) -> void:
	k.blob(p, s, Color(c), e, Basis(Vector3.UP, yaw), 10, 6)

static func col(k: MeshKit, p: Vector3, h: float, r: float, rtop: float, c: String, seg := 10) -> void:
	k.lathe([Vector2(0, 0), Vector2(r, 0), Vector2(r, h * 0.08), Vector2(rtop, h), Vector2(0, h)], Color(c), Transform3D(Basis.IDENTITY, p), seg)

static func roof(k: MeshKit, p: Vector3, sx: float, sz: float, h: float, c: Color) -> void:
	var a := p + Vector3(-sx / 2, 0, -sz / 2); var b := p + Vector3(sx / 2, 0, -sz / 2)
	var d := p + Vector3(-sx / 2, 0, sz / 2); var e := p + Vector3(sx / 2, 0, sz / 2)
	var t := p + Vector3(0, h, -sz / 2); var u := p + Vector3(0, h, sz / 2)
	k.quad(a, t, u, d, c); k.quad(t, b, e, u, c.darkened(0.13))
	k.tri(a, b, t, c.darkened(0.2)); k.tri(d, u, e, c.darkened(0.2))

static func tree(k: MeshKit, p: Vector3, h: float, r: float, palette: Array, pine := false) -> void:
	col(k, p, h * 0.78, r * 0.19, r * 0.1, palette[0], 9)
	if pine:
		for i in 4:
			var width := r * (1.0 - i * 0.19)
			var leaf := Color(palette[1 + i % 2])
			var tip := Color(palette[3]) if palette.size() > 3 else leaf.lightened(0.16)
			Forme.tier(k, p + Vector3(0, h * (0.16 + i * 0.19), 0), width, h * 0.36, leaf.lerp(tip, 0.45) if palette.size() > 3 else leaf, tip, 8 - i, i * 1.1 + p.x)
	else:
		for i in 5:
			var a := TAU * i / 5
			var tip := p + Vector3(cos(a) * r * 0.62, h * 0.65 + 0.12 * i, sin(a) * r * 0.62)
			k.tube(p + Vector3(0, h * 0.28, 0), tip, r * 0.1, r * 0.045, Color(palette[0]), 7)
			Forme.foliage(k, tip + Vector3.UP * h * 0.15, Vector3(r * 1.35, h * 0.48, r * 1.32), Color(palette[1 + i % 2]), 9, 6)
		Forme.foliage(k, p + Vector3.UP * h * 0.92, Vector3(r * 1.5, h * 0.48, r * 1.44), Color(palette[2]), 10, 6)

static func window(k: MeshKit, p: Vector3, s: float, yaw: float, warm: bool) -> void:
	var b := Basis(Vector3.UP, yaw)
	box(k, p, Vector3(s, 1.35 * s, 0.13), Color("fff1cf"), yaw)
	box(k, p + b * Vector3(0, 0, 0.09), Vector3(s * 0.78, s * 1.09, 0.09), Color("f7c77d" if warm else "386d94"), yaw)
	box(k, p + b * Vector3(0, 0, 0.15), Vector3(0.07, s * 1.09, 0.05), Color("ffefd5"), yaw)
	box(k, p + b * Vector3(0, 0, 0.16), Vector3(s * 0.78, 0.07, 0.05), Color("ffefd5"), yaw)
	box(k, p + b * Vector3(0, -s * 0.73, 0.15), Vector3(s * 1.18, 0.17, 0.35), Color("e5c4a0"), yaw)

static func house(k: MeshKit, p: Vector3, w: float, d: float, floors: int, wall: String, tiles: String, alpine := false, shop := false) -> void:
	var h := floors * 2.7
	box(k, p + Vector3(0, 0.25, 0), Vector3(w + 0.5, 0.5, d + 0.5), Color("b49a86"))
	box(k, p + Vector3(0, h * 0.5 + 0.45, 0), Vector3(w, h, d), Color(wall))
	for f in floors:
		var y := 1.65 + 2.7 * f
		for side in [-1.0, 1.0]:
			for j in [-1.0, 1.0]:
				window(k, p + Vector3(j * w * 0.25, y, side * (d * 0.5 + 0.07)), 0.9 if w < 7 else 1.1, 0.0 if side > 0 else PI, f > 0)
			window(k, p + Vector3(side * (w * 0.5 + 0.06), y, 0), 1.0, side * PI / 2, true)
		box(k, p + Vector3(0, 2.7 * (f + 1) + 0.4, 0), Vector3(w + 0.3, 0.17, d + 0.3), Color("f4d8b5" if not alpine else "69483d"))
	box(k, p + Vector3(0, h + 0.48, 0), Vector3(w + 0.5, 0.3, d + 0.5), Color("f3d9b8"))
	roof(k, p + Vector3(0, h + 0.55, 0), w + 0.9, d + 0.8, 2.0 if alpine else 1.5, Color(tiles))
	if alpine:
		roof(k, p + Vector3(0, h + 0.68, 0), w + 0.65, d + 0.7, 2.0, Color("f1fbff"))
	box(k, p + Vector3(w * 0.3, h + 1.6, -d * 0.25), Vector3(0.72, 2.0, 0.8), Color("745046"))
	box(k, p + Vector3(w * 0.3, h + 2.6, -d * 0.25), Vector3(0.95, 0.24, 1.0), Color("ab7e60"))
	box(k, p + Vector3(0, 1.06, d * 0.5 + 0.11), Vector3(0.95, 2.1, 0.18), Color("75493c"))
	if shop:
		for j in 7:
			box(k, p + Vector3((j - 3) * w / 7.0, 2.68, d * 0.5 + 0.63), Vector3(w / 7.0, 0.28, 1.4), Color("fdf2d1" if j % 2 == 0 else "ec7964"))
		box(k, p + Vector3(0, 3.35, d * 0.5 + 0.1), Vector3(w * 0.58, 0.56, 0.16), Color("318586"))

static func crystal(k: MeshKit, g: MeshKit, p: Vector3, h: float, r: float, yaw: float) -> void:
	var t := Transform3D(Basis(Vector3.UP, yaw), p)
	k.lathe([Vector2(0, 0), Vector2(r, 0.15), Vector2(r, h * 0.73), Vector2(0, h)], Materia.di(Color("63cfea"), Materia.VETRO), t, 5)
	k.lathe([Vector2(0, h * 0.17), Vector2(r * 0.55, h * 0.19), Vector2(r * 0.55, h * 0.64), Vector2(0, h * 0.8)], Color("b9f4f9"), t, 5)
	g.lathe([Vector2(0, h * 0.03), Vector2(r * 0.37, h * 0.1), Vector2(0, h * 0.3)], Color("8ce6ff"), t, 5)

static func mushroom(k: MeshKit, g: MeshKit, p: Vector3, h: float, r: float, tint: String) -> void:
	col(k, p, h * 0.82, r * 0.22, r * 0.15, "b7c9a1", 8)
	ball(k, p + Vector3.UP * h * 0.77, Vector3(r * 2, h * 0.66, r * 2), tint, 0.72)
	g.lathe([Vector2(0, h * 0.58), Vector2(r * 0.78, h * 0.6), Vector2(r * 0.9, h * 0.65)], Color("79f2bd"), Transform3D(Basis.IDENTITY, p), 10)
	for i in 4:
		var a := i * TAU / 4
		ball(g, p + Vector3(cos(a) * r * 0.45, h * 0.99, sin(a) * r * 0.45), Vector3.ONE * r * 0.25, "f5e3a8")

static func rock(k: MeshKit, p: Vector3, s: Vector3, color: String, yaw := 0.0) -> void:
	Forme.stone(k, p, s, Color(color), yaw, 7 if s.length() < 6.0 else 9, 4 if s.length() < 6.0 else 6)

static func make(kind: String, variant: int) -> Dictionary:
	var k := MeshKit.new()
	var g := MeshKit.new()
	var v := variant % 3
	var wall: String = ["f2ba83", "f5d69f", "b7d6c5"][v]
	var roof_col: String = ["ad574f", "bf6953", "437b8a"][v]
	if kind in HarborModels.KINDS:
		HarborModels.make(k, g, kind, v)
	elif kind in ThemeModels.KINDS:
		ThemeModels.make(k, g, kind, v)
	elif kind in CircuitModels.KINDS:
		CircuitModels.make(k, g, kind, v)
	elif kind in PlaceModels.KINDS:
		PlaceModels.make(k, g, kind, v)
	match kind:
		"townhouse", "villa", "cafe", "beach_house", "chalet", "cabin":
			if kind == "townhouse": house(k, Vector3.ZERO, 7.2, 6.6, 3 + v, wall, roof_col)
			if kind == "villa":
				house(k, Vector3.ZERO, 8.5, 6.8, 2, wall, roof_col)
				tree(k, Vector3(5, 0, 1), 3.7, 1.7, ["77533a", "6e9a47", "9ab95a"])
			if kind == "cafe": house(k, Vector3.ZERO, 7.6, 6.1, 2, wall, roof_col, false, true)
			if kind == "beach_house":
				house(k, Vector3.ZERO, 7, 6, 1 + v % 2, ["f5cb92", "f9eee2", "8bcac5"][v], ["418ca2", "bf7057", "e9a256"][v], false, true)
			if kind == "chalet": house(k, Vector3.ZERO, 7.6, 7, 2, "c4976d", "694b44", true)
			if kind == "cabin": house(k, Vector3.ZERO, 5.6, 5.3, 1, "745945", "486c54")
		"tower", "clocktower":
			var h := 18.0 + v * 3.0
			box(k, Vector3(0, h / 2, 0), Vector3(6, h, 6), Color(wall))
			for j in int(h / 3):
				for s in [-1.0, 1.0]:
					window(k, Vector3(0, j * 3 + 1.5, 3.08 * s), 1.1, 0.0 if s > 0 else PI, true)
					window(k, Vector3(3.08 * s, j * 3 + 1.5, 0), 1.1, s * PI / 2, true)
				box(k, Vector3(0, j * 3 + 0.19, 0), Vector3(6.32, 0.25, 6.32), Color("eac6a0"))
			box(k, Vector3(0, h, 0), Vector3(7, 0.65, 7), Color("f0cf9f"))
			roof(k, Vector3(0, h + 0.32, 0), 7.3, 7.3, 4, Color(roof_col))
			if kind == "clocktower":
				for yaw in [0.0, PI / 2, PI, PI * 1.5]:
					var b := Basis(Vector3.UP, yaw)
					var p := Vector3(0, h - 2.0, 0) + b * Vector3(0, 0, 3.12)
					k.blob(p, Vector3(2.4, 2.4, 0.24), Color("fff1c1"), 1.0, b, 14, 7)
					box(k, p + b * Vector3(0, 0.34, 0.17), Vector3(0.12, 0.85, 0.1), Color("60464b"), yaw)
					box(k, p + b * Vector3(0.26, 0, 0.17), Vector3(0.65, 0.12, 0.1), Color("60464b"), yaw)
			col(k, Vector3(0, h + 4.4, 0), 1.4, 0.15, 0.05, "d8ad4c", 8)
		"lamp", "wood_lamp", "snow_sign", "buoy":
			var h := 3.4 if kind != "buoy" else 1.8
			col(k, Vector3.ZERO, h, 0.19, 0.13, "436067" if kind == "lamp" else "695743")
			col(k, Vector3.ZERO, 0.35, 0.48, 0.28, "7b8585")
			if kind == "snow_sign":
				box(k, Vector3(0, h - 0.44, 0), Vector3(2.1, 0.55, 0.22), Color("367c9f"))
				box(k, Vector3(0, h - 0.1, 0), Vector3(1.7, 0.14, 0.28), Color("e7f7ff"))
			else:
				box(k, Vector3(0, h, 0), Vector3(0.64, 0.7, 0.64), Color("494839"))
				ball(g, Vector3(0, h, 0), Vector3(0.54, 0.55, 0.55), "baffbb" if kind == "wood_lamp" else "ffe0a0")
				col(k, Vector3(0, h + 0.34, 0), 0.38, 0.6, 0.05, "324c4f")
		"planter", "kiosk", "fountain":
			if kind == "planter":
				col(k, Vector3.ZERO, 0.8, 1.28, 1.5, "cb8059")
				tree(k, Vector3(0, 0.8, 0), 3.1, 1.55, ["7d5439", "70a24c", "98bc60"])
				for i in 5:
					var a := TAU * i / 5
					ball(k, Vector3(cos(a) * 0.97, 2.5, sin(a) * 0.97), Vector3.ONE * 0.43, "f6b24f")
			elif kind == "fountain":
				col(k, Vector3.ZERO, 0.62, 3.2, 3.1, "d4b49a", 16)
				col(k, Vector3(0, 0.63, 0), 0.08, 2.8, 2.8, "5dc6d8", 16)
				col(k, Vector3(0, 0.6, 0), 2.2, 0.72, 0.35, "f0d7b6")
				col(k, Vector3(0, 2.4, 0), 0.48, 1.35, 0.94, "e9c2a2", 16)
				ball(k, Vector3(0, 3.05, 0), Vector3(0.42, 1.05, 0.42), "8ed9eb")
			else:
				box(k, Vector3(0, 1.25, 0), Vector3(2.6, 2.5, 2.1), Color(wall))
				box(k, Vector3(0, 1.55, 1.1), Vector3(1.9, 0.9, 0.12), Color("548d9f"))
				for j in 6:
					box(k, Vector3((j - 2.5) * 0.48, 2.62, 0.15), Vector3(0.48, 0.23, 2.8), Color("f9e3b2" if j % 2 == 0 else "e46f66"))
				roof(k, Vector3(0, 2.68, 0), 3.0, 2.75, 0.8, Color(roof_col))
		"palm":
			var h := 6.2 + v
			var a := Vector3(0, 0, 0); var b := Vector3(0.72, h, 0)
			Forme.trunk(k, a, b, Vector3(-0.35, 0, 0.12), 0.42, 0.2, Color("b98d5c"))
			for i in 11:
				var up := i % 3 # tre corone: ritte, distese, cadenti
				Forme.frond(k, b, i * TAU / 11 + v, [3.1, 3.9, 3.5][up], 0.62, [1.5, 0.9, 0.2][up], [1.5, 2.1, 2.6][up], Color(["7fc060", "56a862", "3f8f58"][up]))
			for i in 4:
				ball(k, b + Vector3(cos(i * 1.7) * 0.32, -0.25, sin(i * 1.7) * 0.32), Vector3.ONE * 0.42, "8a5a34")
		"beach":
			col(k, Vector3.ZERO, 0.18, 2.8, 2.7, "eed0a1", 16)
			for i in 2:
				var p := Vector3(-1.1 + i * 2.1, 0.2, 0)
				col(k, p, 2.2, 0.08, 0.08, "b78352")
				k.lathe([Vector2(1.45, 1.67), Vector2(1.15, 2.03), Vector2(0, 2.5)], Color(["ef8d76", "f4be5f", "61b7c9"][v]), Transform3D(Basis.IDENTITY, p), 10)
				box(k, p + Vector3(0, 0.25, 0.65), Vector3(0.65, 0.24, 1.35), Color("f7e8c1"))
		"cliff", "sea_stack":
			var h := 8.0 + v * 3 if kind == "cliff" else 16.0 + v * 5
			var r := 6.8 if kind == "cliff" else 8.5
			Forme.crag(k, Vector3.ZERO, h, r, r * 0.66, ["b39c86", "cdae8c", "d9bf97", "c4a888", "e3d0a6"], 13 + v, 6, 0.15, Color("7db86d"))
			for i in 4: # erba che trabocca dal ciglio
				Forme.foliage(k, Vector3(cos(i * 1.6 + v) * r * 0.55, h + 0.1, sin(i * 1.6 + v) * r * 0.55), Vector3(r * 0.42, 1.0, r * 0.42), Color("6fae63"), 8, 5)
			for i in 3:
				rock(k, Vector3(cos(i * 2.3) * r * 0.63, 0.8, sin(i * 2.3) * r * 0.63), Vector3(2.8, 2.2, 3), "c4b29e", i)
		"sailboat":
			ball(k, Vector3(0, 0.35, 0), Vector3(3.0, 1.15, 7.3), "e9dec6", 0.9)
			ball(k, Vector3(0, 0.65, 0), Vector3(2.64, 0.24, 6.65), "be926a", 0.5)
			col(k, Vector3(0, 0.77, -0.4), 6.4, 0.13, 0.07, "82634e", 8)
			k.tube(Vector3(0, 1.55, -0.4), Vector3(0, 1.55, 3.0), 0.09, 0.06, Color("8a6c56"), 6)
			var sail := Color(["fdf4d7", "8fdce0", "ffb783"][v])
			var a := Vector3(0.08, 1.67, -0.4); var b := Vector3(0.08, 6.9, -0.4); var d := Vector3(0.25, 1.67, 2.95)
			k.tri(a, b, d, sail); k.tri(a, d, b, sail)
			var e := Vector3(-0.07, 5.6, -0.65); var f := Vector3(-0.15, 1.55, -3.3); var z := Vector3(-0.07, 1.55, -0.65)
			k.tri(e, f, z, sail.lightened(0.2)); k.tri(e, z, f, sail.lightened(0.2))
		"lighthouse":
			col(k, Vector3.ZERO, 0.65, 5, 4.7, "d2bda5", 16)
			for i in 5:
				col(k, Vector3(0, 0.65 + i * 3.25, 0), 3.25, 3.0 - i * 0.22, 2.8 - i * 0.22, "f5f0d8" if i % 2 == 0 else "d96b57", 16)
			col(k, Vector3(0, 17, 0), 0.6, 2.5, 2.65, "e1bd86", 16)
			col(k, Vector3(0, 17.6, 0), 2.7, 1.8, 1.8, "4b8599", 12)
			for i in 6:
				var a := i * TAU / 6
				ball(g, Vector3(cos(a) * 1.69, 18.9, sin(a) * 1.69), Vector3(0.75, 1.6, 0.75), "fff3b1")
			col(k, Vector3(0, 20.3, 0), 2.8, 2.7, 0.05, "bd6557", 16)
		"fern":
			for i in 6:
				var a := i * TAU / 6
				var p := Vector3(cos(a) * 1.0, 0.65, sin(a) * 1.0)
				Forme.frond(k, p * 0.15, a, 2.2, 0.42, 1.25, 0.9, Color("5daa6d" if i % 2 else "82c98a"), 5)
			ball(k, Vector3(0, 0.4, 0), Vector3.ONE * 0.55, "d7bf6b")
		"oak", "ancient_tree", "pine_dark", "snow_pine":
			var h := (18.0 + v * 2 if kind == "ancient_tree" else 9.0 + v * 1.8)
			var r := 5.0 if kind == "ancient_tree" else 3.2
			var colors := ["6c574d", "346b58", "51896d"]
			if kind == "oak": colors = [["6c574d", "2f7d5a", "58b27a"], ["5d4a6a", "4a4fa0", "7d86d8"], ["5f4f58", "1f7f8a", "56c0b4"]][v] # il bosco e' di notte: chiome di tre colori, non tutte uguali
			if kind == "snow_pine": colors = ["765d4f", "488284", "609ba0", "e4f6fd"]
			tree(k, Vector3.ZERO, h, r, colors, kind in ["pine_dark", "snow_pine"])
			for i in 5:
				var a := TAU * i / 5
				k.tube(Vector3(0, 1.35, 0), Vector3(cos(a) * r * 0.82, 0.08, sin(a) * r * 0.82), 0.42, 0.12, Color(colors[0]), 6)
			if kind == "ancient_tree":
				for i in 7:
					var a := TAU * i / 7
					ball(g, Vector3(cos(a) * r * 0.9, 2.0 + float(i % 3), sin(a) * r * 0.9), Vector3.ONE * 0.27, "cbfaab")
		"mushroom", "mushroom_grove":
			var n := 5 if kind == "mushroom_grove" else 3
			for i in n:
				var a := TAU * i / n
				var spread := 2.6 if n == 5 else 0.9
				mushroom(k, g, Vector3(cos(a) * spread, 0, sin(a) * spread), 2.3 + float(i % 3) if n == 5 else 1.1 + float(i % 3) * 0.35, 1.3 if n == 5 else 0.62, ["a56db9", "d68d8a", "6387b4"][(i + v) % 3])
		"log":
			k.tube(Vector3(-2, 0.7, 0), Vector3(2, 0.7, 0), 0.74, 0.63, Color("80604b"), 10)
			k.tube(Vector3(2, 0.7, 0), Vector3(2.05, 0.7, 0), 0.53, 0.52, Color("c49b71"), 12)
			for i in 3:
				mushroom(k, g, Vector3(i - 1, 1.1, 0.2), 0.68, 0.38, "d59eb7")
		"snow_rock", "ash_rock", "ember":
			for i in 3:
				var p := Vector3(i * 1.2 - 1.2, 0.7 + float(i % 2) * 0.3, 0.4 * float(i % 2))
				rock(k, p, Vector3(2.2, 1.6 + float(i % 2), 2), "889da8" if kind == "snow_rock" else "5b424c", i)
				if kind == "snow_rock": rock(k, p + Vector3.UP * 0.65, Vector3(2.15, 0.65, 1.8), "eef9ff", i)
				elif kind == "ember": ball(g, p + Vector3.UP * 0.65, Vector3(0.58, 0.2, 0.45), "ff9d37")
		"ice_crystal", "ice_cluster", "ice_lake":
			if kind == "ice_lake":
				col(k, Vector3.ZERO, 0.28, 7.2, 7.0, "f4fbff", 18)
				col(k, Vector3(0, 0.28, 0), 0.09, 6.5, 6.5, "87cadd", 18)
			for i in (3 if kind == "ice_crystal" else 7):
				var a := i * TAU / 7
				var spread := 1.2 if kind == "ice_crystal" else 4.7
				crystal(k, g, Vector3(cos(a) * spread, 0, sin(a) * spread), 2 + float((i + v) % 3) * 1.9, 0.65 + float(i % 2) * 0.6, a)
		"peak":
			var h := 38.0 + v * 10
			for i in 3:
				var p := Vector3((i - 1) * 11, 0, 2.0 * float(i % 2))
				var top := h * (1.0 - 0.17 * absf(float(i) - 1.0))
				Forme.crag(k, p, top, 15.0, 0.1, ["6d8aa3", "7896ad", "8aa7bb", "a3bccb"], 13 + v, 8, 0.2, Color.TRANSPARENT, 0.5)
				rock(k, p + Vector3(1, 5, 7), Vector3(12, 10, 9), "a2bbcb", i)
		"basalt", "basalt_group", "ridge", "vent", "lava_pool", "volcano":
			if kind == "volcano":
				var h := 40.0 + v * 9
				Forme.crag(k, Vector3.ZERO, h, 24.0, 6.4, ["3d2a35", "4d3543", "58404c", "463039"], 18, 8, 0.12)
				col(g, Vector3(0, h * 1.01, 0), 0.3, 5.4, 5.0, "ffb43d", 14)
				for i in 5:
					var a := TAU * i / 5
					var p := Vector3(cos(a) * 5.5, h * 0.98, sin(a) * 5.5)
					var q := Vector3(cos(a) * 17, h * 0.36, sin(a) * 17)
					g.tube(p, q, 0.65, 0.24, Color("ff773a"), 6)
				for i in 4:
					ball(k, Vector3(i * 1.9, h + 3 + i * 3.1, 0.8 * i), Vector3.ONE * (4.4 + i * 1.25), "7d5c6e")
			elif kind == "lava_pool" or kind == "vent":
				var r := 6.2 if kind == "lava_pool" else 3.1
				col(k, Vector3.ZERO, 0.58, r + 0.7, r + 0.7, "684850", 12)
				col(g, Vector3(0, 0.59, 0), 0.2, r, r * 0.97, "ff6427", 14)
				for i in 6:
					var a := TAU * i / 6
					ball(g, Vector3(cos(a) * r * 0.55, 0.82, sin(a) * r * 0.55), Vector3(0.9, 0.15, 0.6), "ffc24f")
					rock(k, Vector3(cos(a) * r, 0.8, sin(a) * r), Vector3(2.1, 2.0, 1.6), "5b3e4b", a)
				if kind == "vent":
					for i in 3:
						g.tube(Vector3(i * 0.4 - 0.4, 0.78, 0), Vector3(i * 0.5 - 0.5, 2.5 + i * 0.6, 0.3), 0.35, 0.08, Color("ffbb57"), 7)
						ball(k, Vector3(i * 0.58, 3.9 + i * 0.9, 0), Vector3.ONE * (1.6 + i * 0.3), "98717d")
			else:
				var n := 3 if kind == "basalt" else 7
				var spread := 1.0 if kind == "basalt" else (7.5 if kind == "ridge" else 3.0)
				for i in n:
					var a := TAU * i / n
					var h := 2.3 + float((i + v) % 3) * 1.0 if n == 3 else 5.5 + float((i + v) % 4) * 2.7
					if kind == "ridge": h *= 1.8
					var p := Vector3(cos(a) * spread, 0, sin(a) * spread)
					col(k, p, h, 1.0 if n == 3 else 2.5, 0.8 if n == 3 else 1.8, ["493641", "66505b", "765052"][(i + v) % 3], 6)
					col(k, p + Vector3.UP * h, 0.35, 0.72 if n == 3 else 1.45, 0.25, "957078", 6)
	return { "body": k, "light": g }

class_name HarborModels
## Modelli di Montecarlo: palazzi con balconi, casino', tribune, yacht, bandiere. Li richiama LandscapeModels.make.

const KINDS := ["palazzo", "grattacielo", "casino", "tribuna", "yacht", "bandiere", "cipresso"]

static func make(k: MeshKit, g: MeshKit, kind: String, v: int) -> void:
	match kind:
		"palazzo": block(k, 11.0, 9.0, 5 + v * 2, ["f6e3c0", "f3c9a5", "f7efe0"][v], true)
		"grattacielo": block(k, 13.0, 12.0, 12 + v * 4, ["efe6d6", "e6d2b8", "dfe6ea"][v], false)
		"casino": casino(k, g)
		"tribuna": stand(k, v)
		"yacht": yacht(k, v)
		"bandiere":
			for i in 3:
				var p := Vector3((i - 1) * 2.4, 0, 0)
				LandscapeModels.col(k, p, 6.4, 0.11, 0.07, "e8ecef", 7)
				LandscapeModels.box(k, p + Vector3(0.85, 5.9, 0), Vector3(1.6, 0.5, 0.07), Color("e2333f"))
				LandscapeModels.box(k, p + Vector3(0.85, 5.4, 0), Vector3(1.6, 0.5, 0.07), Color("fbfbfb"))
		"cipresso":
			LandscapeModels.col(k, Vector3.ZERO, 1.0, 0.25, 0.2, "6f5440", 7)
			LandscapeModels.ball(k, Vector3(0, 4.2 + v * 0.6, 0), Vector3(2.0, 7.2 + v * 1.2, 2.0), "3f7550", 0.95)

## Facciate a fasce (vetrate scure e balconi chiari): molti piani con pochi triangoli.
static func block(k: MeshKit, w: float, d: float, floors: int, wall: String, tiled: bool) -> void:
	var h := floors * 2.9
	LandscapeModels.box(k, Vector3(0, h * 0.5, 0), Vector3(w, h, d), Color(wall))
	LandscapeModels.box(k, Vector3(0, 1.3, 0), Vector3(w + 0.3, 2.4, d + 0.3), Color("a9876a"))
	for f in range(1, floors):
		var y := f * 2.9 + 1.5
		LandscapeModels.box(k, Vector3(0, y, 0), Vector3(w * 0.84, 1.35, d + 0.16), Color("4d7d99"))
		LandscapeModels.box(k, Vector3(0, y, 0), Vector3(w + 0.16, 1.35, d * 0.8), Color("4d7d99"))
		LandscapeModels.box(k, Vector3(0, y - 1.05, 0), Vector3(w * 0.9, 0.5, d + 1.7), Color("fffaf0"))
		if f % 2 == 1:
			for s: float in [-1.0, 1.0]:
				LandscapeModels.box(k, Vector3(s * w * 0.24, y + 0.75, s * (d * 0.5 + 0.55)), Vector3(w * 0.3, 0.16, 1.1), Color(["e98a6b", "5fb3bd", "f0c05a"][f / 2 % 3]))
	LandscapeModels.box(k, Vector3(0, h + 0.2, 0), Vector3(w + 0.9, 0.5, d + 0.9), Color("fff4dd"))
	if tiled:
		LandscapeModels.roof(k, Vector3(0, h + 0.4, 0), w + 0.6, d + 0.6, 1.9, Color("c86f4e"))
	else:
		LandscapeModels.box(k, Vector3(0, h + 1.4, 0), Vector3(w * 0.5, 2.2, d * 0.5), Color(wall).darkened(0.08))
		for i in 4:
			LandscapeModels.ball(k, Vector3((i - 1.5) * w * 0.25, h + 0.9, d * 0.36), Vector3.ONE * 1.5, "5f9a5a")

static func casino(k: MeshKit, g: MeshKit) -> void:
	var cream := Color("f5e2b8"); var trim := Color("fff6e0")
	LandscapeModels.box(k, Vector3(0, 0.4, 0), Vector3(36, 0.8, 19), Color("d8c7a4"))
	LandscapeModels.box(k, Vector3(0, 5.4, 0), Vector3(32, 9.6, 14), cream)
	LandscapeModels.box(k, Vector3(0, 6.2, 0.9), Vector3(13, 11.4, 14.5), cream.lightened(0.15))
	for y: float in [4.9, 10.2]:
		LandscapeModels.box(k, Vector3(0, y, 0), Vector3(32.7, 0.45, 14.8), trim)
	for i in 10:
		var x := (i - 4.5) * 3.2
		var z := 7.1 if absf(x) > 6.6 else 8.25
		LandscapeModels.box(k, Vector3(x, 3.0, z), Vector3(1.5, 2.9, 0.2), Color("53788c"))
		LandscapeModels.ball(g, Vector3(x, 7.4, z), Vector3(1.4, 2.8, 0.3), "ffdf9a")
		LandscapeModels.col(k, Vector3(x + 1.6, 0.8, z + 0.25), 9.4, 0.3, 0.26, "fff6e0", 8)
	LandscapeModels.box(k, Vector3(0, 12.3, 1), Vector3(14, 0.7, 15), trim)
	dome(k, Vector3(0, 12.6, 0.5), 5.2)
	for s: float in [-1.0, 1.0]:
		var p := Vector3(s * 8.6, 0, 5.4)
		LandscapeModels.box(k, p + Vector3(0, 8.3, 0), Vector3(4.2, 16, 4.2), cream.lightened(0.08))
		LandscapeModels.box(k, p + Vector3(0, 14.0, 0), Vector3(2.0, 2.7, 4.4), Color("6b4a3c"))
		LandscapeModels.box(k, p + Vector3(0, 16.4, 0), Vector3(4.9, 0.5, 4.9), trim)
		dome(k, p + Vector3(0, 16.6, 0), 2.3)
		dome(k, Vector3(s * 14.2, 10.3, 0), 2.6)
	for i in 6: # scalinata e aiuole
		LandscapeModels.box(k, Vector3(0, 0.8 - i * 0.13, 9.7 + i * 0.45), Vector3(9.0 + i * 0.5, 0.26, 0.5), trim)
	for s: float in [-1.0, 1.0]:
		LandscapeModels.ball(k, Vector3(s * 10, 1.2, 10.5), Vector3(7, 1.5, 2.2), "5f9a5a")
		LandscapeModels.ball(k, Vector3(s * 10, 1.9, 10.5), Vector3(5, 0.7, 1.4), "e8596b")

static func dome(k: MeshKit, p: Vector3, r: float) -> void:
	k.lathe([Vector2(r, 0), Vector2(r * 0.97, r * 0.35), Vector2(r * 0.75, r * 0.78), Vector2(r * 0.34, r * 1.05), Vector2(0, r * 1.12)], Color("6fb0a4"), Transform3D(Basis.IDENTITY, p), 14)
	LandscapeModels.col(k, p + Vector3.UP * r * 1.08, r * 0.6, r * 0.09, 0.02, "e9bd4c", 6)

## Tribuna: gradoni con il pubblico (file di palline colorate) e tettoia.
static func stand(k: MeshKit, v: int) -> void:
	var tints := ["e2333f", "f6c945", "3fa7c9", "fbfbfb", "ef8b46", "7bbf6a"]
	for i in 5:
		LandscapeModels.box(k, Vector3(0, 0.5 + i * 0.45, 2.6 - i * 1.25), Vector3(11, 1.0 + i * 0.9, 1.25), Color("cfd6dc") if i % 2 else Color("b9c3cb"))
		for j in 9:
			LandscapeModels.box(k, Vector3((j - 4) * 1.18, 1.35 + i * 0.9, 2.6 - i * 1.25), Vector3(0.62, 0.8, 0.5), Color(tints[(j * 5 + i * 3 + v) % 6]))
			k.blob(Vector3((j - 4) * 1.18, 1.98 + i * 0.9, 2.6 - i * 1.25), Vector3.ONE * 0.52, Color("f1c6a2"), 1.0, Basis.IDENTITY, 6, 4)
	for s: float in [-1.0, 1.0]:
		LandscapeModels.col(k, Vector3(s * 5.4, 0, -3.3), 9.2, 0.2, 0.17, "8794a0", 7)
	LandscapeModels.box(k, Vector3(0, 9.1, -0.4), Vector3(12, 0.3, 7.4), Color(["e2333f", "2f7fb0", "f4f4f4"][v]))

static func yacht(k: MeshKit, v: int) -> void:
	var l: float = [13.0, 18.0, 25.0][v]; var w := l * 0.25
	var hull := Color(["fbfbfb", "20486b", "fbfbfb"][v])
	for s: float in [-1.0, 1.0]: # scafo: due fianchi che si chiudono a prua
		var stern := Vector3(s * w * 0.46, 0, -l * 0.5); var mid := Vector3(s * w * 0.5, 0, l * 0.1); var bow := Vector3(0, 0.5, l * 0.5)
		var up := Vector3.UP * l * 0.11
		Harbor.both(k, stern * Vector3(0.8, 1, 1) + Vector3.DOWN * 0.6, mid * Vector3(0.8, 1, 1) + Vector3.DOWN * 0.6, mid + up, stern + up, hull)
		Harbor.both(k, mid * Vector3(0.8, 1, 1) + Vector3.DOWN * 0.6, bow * Vector3(1, 0, 0.92), bow + up * 1.15, mid + up, hull)
		Harbor.both(k, stern + up * 0.99, mid + up * 0.99, Vector3(0, 0, l * 0.1) + up * 0.99, Vector3(0, 0, -l * 0.5) + up * 0.99, Color("d9b48a"))
		Harbor.both(k, mid + up * 0.99, bow + up * 1.14, bow + up * 1.14, Vector3(0, 0, l * 0.1) + up * 0.99, Color("d9b48a"))
	LandscapeModels.box(k, Vector3(0, l * 0.05, -l * 0.5), Vector3(w * 0.88, l * 0.12, 0.2), hull)
	var y := l * 0.11
	for i in 1 + v:
		var s := 1.0 - i * 0.24; var h := l * 0.085
		LandscapeModels.box(k, Vector3(0, y + h * 0.5, -l * 0.1 - i * l * 0.03), Vector3(w * 0.72 * s, h, l * 0.5 * s), Color("fdfdfd"))
		LandscapeModels.box(k, Vector3(0, y + h * 0.58, -l * 0.1 - i * l * 0.03), Vector3(w * 0.75 * s, h * 0.42, l * 0.46 * s), Color("2c4c63"))
		y += h
	LandscapeModels.box(k, Vector3(0, y + 0.1, -l * 0.12), Vector3(w * 0.4, 0.2, l * 0.2), Color("fdfdfd"))
	LandscapeModels.col(k, Vector3(0, y, -l * 0.15), l * 0.1, 0.08, 0.04, "c9d2d8", 6)

class_name Tunnel
## Galleria sopra la strada (dati "tunnel" in tracks.json: lista di {at, to}): muro a destra, colonne aperte sul mare a sinistra, luci sul soffitto.

const HEIGHT := 7.6

static func build(t: TrackPath, at: float, to: float, floor_y: float) -> Node3D:
	var k := MeshKit.new(); var g := MeshKit.new()
	var m := t.main; var w := m.limit + 1.1
	var a := int(at * m.n); var b := int(to * m.n)
	for i in range(a, b):
		var j := m.wrap_i(i + 1); i = m.wrap_i(i)
		var p := m.pts[i]; var q := m.pts[j]; var r := m.right[i] * w; var s := m.right[j] * w
		var up := Vector3.UP * HEIGHT; var top := Vector3.UP * (HEIGHT + 1.6); var low := Vector3(0, -1, 0)
		var stripe := i / 4 % 2 == 0
		Harbor.both(k, p + r + low, q + s + low, q + s + Vector3.UP * 1.6, p + r + Vector3.UP * 1.6, Color("e2333f") if stripe else Color("f4f4f4"))
		Harbor.both(k, p + r + Vector3.UP * 1.6, q + s + Vector3.UP * 1.6, q + s + up, p + r + up, Color("d9cdb8"))
		Harbor.both(k, p - r + up, q - s + up, q + s + up, p + r + up, Color("b9ae9d"))
		Harbor.both(k, p - r * 1.12 + top, q - s * 1.12 + top, q + s * 1.12 + top, p + r * 1.12 + top, Color("e8dcc4"))
		for e: float in [-1.0, 1.0]:
			Harbor.both(k, p + r * e * 1.12 + up, q + s * e * 1.12 + up, q + s * e * 1.12 + top, p + r * e * 1.12 + top, Color("f2e8d5"))
			Harbor.both(k, p + r * e + up, q + s * e + up, q + s * e * 1.12 + up, p + r * e * 1.12 + up, Color("cfc3ae"))
		if (i - a) % 5 == 0:
			k.tube(p - r + Vector3.UP * (floor_y - p.y), p - r + up, 0.55, 0.5, Color("efe4cf"), 8)
		if (i - a) % 6 == 0:
			for e: float in [-0.45, 0.45]:
				LandscapeModels.box(g, p + r * e + Vector3.UP * (HEIGHT - 0.12), Vector3(0.5, 0.16, 3.4), Color("ffe6a8"), atan2(m.tan[i].x, m.tan[i].z))
	for e: int in [a, b]: # portali
		var i := m.wrap_i(e); var p := m.pts[i]; var r := m.right[i]; var yaw := atan2(m.tan[i].x, m.tan[i].z)
		LandscapeModels.box(k, p + Vector3.UP * (HEIGHT + 1.0), Vector3(w * 2.4, 2.6, 0.9), Color("f7efdf"), yaw)
		LandscapeModels.box(k, p + Vector3.UP * (HEIGHT + 2.5), Vector3(w * 2.5, 0.45, 1.4), Color("e2333f"), yaw)
		for s: float in [-1.0, 1.0]:
			LandscapeModels.box(k, p + r * s * (w + 0.7) + Vector3.UP * 3.0, Vector3(1.5, HEIGHT + 3.0, 1.2), Color("f7efdf"), yaw)
	var root := Node3D.new()
	root.name = "Tunnel"
	root.add_child(k.node(Materia.scene()))
	root.add_child(g.node(MeshKit.glow()))
	return root

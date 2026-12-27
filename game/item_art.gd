class_name ItemArt
## Disegni degli oggetti: icone 2D per il pulsante e volumi 3D in pista. Tutto originale e generato dal codice.

static func icon(c: CanvasItem, id: String, p: Vector2, r: float) -> void:
	match id:
		"fungo", "fungo_dorato":
			_shroom(c, p, r, Color("ffb81f") if id == "fungo_dorato" else Color("e2543b"))
		"tre_funghi":
			for o: Vector2 in [Vector2(0, -0.45), Vector2(-0.5, 0.35), Vector2(0.5, 0.35)]:
				_shroom(c, p + o * r, r * 0.55, Color("e2543b"))
		"buccia":
			for d: float in [-0.9, 0.0, 0.9]:
				var t := p + Vector2(sin(d), cos(d)) * r * 0.95
				c.draw_line(p - Vector2(0, r * 0.4), t, Color("ffd93b"), r * 0.38, true)
			c.draw_circle(p - Vector2(0, r * 0.5), r * 0.22, Color("7a5a1e"))
		"pigna":
			for y in 4:
				c.draw_circle(p + Vector2(0, (y - 1.4) * r * 0.42), r * (0.62 - absf(y - 1.8) * 0.13), Color("8a5a33").lightened(y * 0.08))
		"calabrone":
			c.draw_circle(p + Vector2(-0.35, -0.5) * r, r * 0.38, Color(1, 1, 1, 0.7))
			c.draw_circle(p + Vector2(0.35, -0.5) * r, r * 0.38, Color(1, 1, 1, 0.7))
			c.draw_circle(p, r * 0.6, Color("ffb81f"))
			for x: float in [-0.25, 0.15]:
				c.draw_line(p + Vector2(x, -0.45) * r, p + Vector2(x, 0.45) * r, Color("23202a"), r * 0.18)
		"bolla":
			c.draw_circle(p, r * 0.85, Color(0.5, 0.9, 1, 0.45))
			c.draw_arc(p, r * 0.85, 0, TAU, 32, Color.WHITE, 4, true)
		"temporale":
			for o: Vector2 in [Vector2(-0.45, -0.3), Vector2(0.45, -0.3), Vector2(0, -0.5)]:
				c.draw_circle(p + o * r, r * 0.45, Color("aeb9d6"))
			c.draw_polyline(PackedVector2Array([p + Vector2(0.1, 0) * r, p + Vector2(-0.25, 0.45) * r, p + Vector2(0.15, 0.45) * r, p + Vector2(-0.15, 0.95) * r]), Color("ffe14d"), r * 0.18, true)

static func _shroom(c: CanvasItem, p: Vector2, r: float, cap: Color) -> void:
	c.draw_rect(Rect2(p + Vector2(-0.32, 0) * r, Vector2(0.64, 0.8) * r), Color("fff0d6"))
	var a := PackedVector2Array()
	for i in 17:
		a.append(p + Vector2(0, 0.1) * r + Vector2(-cos(PI * i / 16), -sin(PI * i / 16)) * r * 0.95)
	c.draw_colored_polygon(a, cap)
	for x: float in [-0.45, 0.4]:
		c.draw_circle(p + Vector2(x, -0.25) * r, r * 0.16, Color("fff0d6"))
const BOX_HALF := 0.82
const BOX_FACE := 0.6
const FACE_PIXELS := 192
static var _pickup_mesh: ArrayMesh
static var _pickup_material: StandardMaterial3D

static func box() -> Node3D:
	if _pickup_mesh == null:
		_pickup_mesh = _make_pickup_mesh()
		_pickup_material = _make_pickup_material()
	var m := MeshInstance3D.new()
	m.mesh = _pickup_mesh
	m.material_override = _pickup_material
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.visibility_range_end = 260.0
	return m

static func update_box(m: Node3D, anchor: Vector3, available: bool, time: float, index: int) -> void:
	if not available:
		m.visible = false
		return
	if not m.visible:
		m.set_meta("spawn_time", time)
	m.visible = true
	var phase := index * 0.49
	var t := time + phase
	var growth := 1.0
	if m.has_meta("spawn_time"):
		var age := maxf(time - float(m.get_meta("spawn_time")), 0.0)
		growth = lerpf(0.82, 1.0, smoothstep(0.0, 0.22, age))
		if age >= 0.22:
			m.remove_meta("spawn_time")
	m.scale = Vector3.ONE * growth
	m.position = anchor + Vector3.UP * (1.33 + 0.12 * sin(t * 2.4))
	m.rotation = Vector3(0.12 + 0.07 * sin(t * 1.9), t * 1.25, 0.1 * cos(t * 1.7))

## Cubo con spigoli e angoli sferici: ogni faccia e' una griglia fitta sui bordi, spinta su una sfera di raggio BOX_HALF - BOX_FACE.
static func _make_pickup_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cuts := PackedFloat32Array()
	for i in 6:
		cuts.append(-BOX_FACE - (BOX_HALF - BOX_FACE) * tan(PI / 4 * (1.0 - i / 5.0)))
	for i in 6:
		cuts.append(-cuts[5 - i])
	var r := BOX_HALF - BOX_FACE
	for axis: Vector3 in [Vector3.RIGHT, Vector3.UP, Vector3.BACK]:
		for side: float in [-1.0, 1.0]:
			var n := axis * side
			var u := Vector3.UP.cross(n).normalized() if absf(n.y) < 0.5 else Vector3.RIGHT
			var v := n.cross(u)
			for a in 11:
				for b in 11:
					var middle := a == 5 and b == 5
					var corner: Array[Vector2] = [Vector2(cuts[a], cuts[b]), Vector2(cuts[a + 1], cuts[b]), Vector2(cuts[a + 1], cuts[b + 1]), Vector2(cuts[a], cuts[b + 1])]
					for k: int in [0, 2, 1, 0, 3, 2]:
						var q := n * BOX_HALF + u * corner[k].x + v * corner[k].y
						var inner := q.clamp(Vector3.ONE * -BOX_FACE, Vector3.ONE * BOX_FACE)
						var d := (q - inner).normalized()
						st.set_normal(d)
						st.set_uv(Vector2(lerpf(0.004, 0.496, corner[k].x / BOX_FACE * 0.5 + 0.5), lerpf(0.992, 0.008, corner[k].y / BOX_FACE * 0.5 + 0.5)) if middle else Vector2(0.75, 0.5))
						st.add_vertex(inner + d * r)
	return st.commit()

static func _segment_distance(p: Vector2, a: Vector2, b: Vector2) -> float:
	var d := b - a
	return (p - a - d * clampf((p - a).dot(d) / d.length_squared(), 0.0, 1.0)).length()

static func pickup_atlas() -> Array[Image]:
	var s := FACE_PIXELS
	var color := Image.create(s * 2, s, false, Image.FORMAT_RGBA8)
	var glow := Image.create(s * 2, s, false, Image.FORMAT_RGBA8)
	color.fill(Color("42ccd1"))
	glow.fill(Color("0b383e"))
	var glyph := PackedVector2Array([Vector2(-0.129, -0.133), Vector2(-0.129, -0.181), Vector2(-0.088, -0.227), Vector2(0.077, -0.227), Vector2(0.129, -0.178), Vector2(0.129, -0.105), Vector2(0.031, -0.021), Vector2(0.0, 0.012), Vector2(0.0, 0.08)])
	for y in s:
		for x in s:
			var p := (Vector2(x + 0.5, y + 0.5) / float(s)) - Vector2(0.5, 0.5)
			var edge := maxf(absf(p.x), absf(p.y))
			var oct := maxf(edge, (absf(p.x) + absf(p.y)) * 0.71)
			var c := Color("17405b").lerp(Color("287a91"), clampf(0.55 - p.y, 0.0, 1.0))
			var e := Color("071923")
			if edge > 0.458:
				c = Color("0d283c").lerp(Color("40a9b5"), smoothstep(0.47, 0.5, edge))
			elif edge > 0.431:
				c = Color("5fc9cb") if p.y < 0.0 else Color("235567")
				e = Color("10454c")
			var cut := absf(p.x) + absf(p.y)
			if edge > 0.34 and edge < 0.42 and cut > 0.65:
				c = Color("5fbbc2")
				e = Color("134047")
			if oct < 0.355:
				c = Color("169eaa").lerp(Color("8be1dc"), 0.5 - p.y)
				e = Color("12656a")
			if oct < 0.326:
				c = Color("0e293d").lerp(Color("205169"), clampf(0.45 - p.y, 0.0, 1.0))
				e = Color("04141f")
			var dist := INF
			for j in range(glyph.size() - 1):
				dist = minf(dist, _segment_distance(p, glyph[j], glyph[j + 1]))
			dist = minf(dist - 0.045, p.distance_to(Vector2(0, 0.184)) - 0.052)
			var border := 1.0 - smoothstep(0.008, 0.021, dist)
			var inner := 1.0 - smoothstep(-0.004, 0.006, dist)
			c = c.lerp(Color("84602d"), border)
			c = c.lerp(Color("ffbd51").lerp(Color("fff3b1"), clampf(0.65 - p.y, 0.0, 1.0)), inner)
			e = e.lerp(Color("80502a"), inner)
			color.set_pixel(x, y, c)
			glow.set_pixel(x, y, e)
	color.generate_mipmaps()
	glow.generate_mipmaps()
	return [color, glow]

static func _make_pickup_material() -> StandardMaterial3D:
	var atlas := pickup_atlas()
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(atlas[0])
	m.emission_texture = ImageTexture.create_from_image(atlas[1])
	m.emission_enabled = true
	m.emission = Color.BLACK
	m.emission_energy_multiplier = 0.8
	m.emission_operator = BaseMaterial3D.EMISSION_OP_ADD
	m.metallic = 0.16
	m.roughness = 0.38
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return m

static func thing(id: String) -> Node3D:
	var n := Node3D.new()
	var k := MeshKit.new()
	match id:
		"buccia":
			for i in 4:
				var b := Basis(Vector3.UP, TAU * i / 4)
				k.blob(b * Vector3(0, 0.34, 0.28), Vector3(0.34, 0.14, 0.62), Color("ffd93b"), 0.9, b * Basis(Vector3.RIGHT, 0.55), 16, 10)
				k.blob(b * Vector3(0, 0.11, 0.68), Vector3(0.3, 0.12, 0.56), Color("ffe474"), 0.9, b * Basis(Vector3.RIGHT, 0.15), 16, 10)
			k.lathe([Vector2(0.24, 0.36), Vector2(0.2, 0.55), Vector2(0.09, 0.74), Vector2(0.08, 0.86), Vector2(0, 0.88)], Color("f2c62c"), Transform3D.IDENTITY, 16)
			k.blob(Vector3(0, 0.88, 0), Vector3(0.18, 0.1, 0.18), Color("7a5a1e"), 0.9)
		"pigna":
			k.blob(Vector3(0, 0.62, 0), Vector3(0.92, 1.2, 0.92), Color("6d4526"), 0.95, Basis.IDENTITY, 20, 14)
			for y in 5: # squame a file sfalsate
				var w := 0.5 * sin(PI * (y + 0.9) / 6.0)
				for i in 9:
					var b := Basis(Vector3.UP, TAU * (i + 0.5 * (y % 2)) / 9)
					k.blob(b * Vector3(0, 0.2 + y * 0.21, w), Vector3(0.3, 0.13, 0.24), Color("8a5a33").lightened(0.05 + y * 0.05), 0.9, b * Basis(Vector3.RIGHT, 0.5), 10, 6)
		_:
			k.blob(Vector3(0, 0.9, 0), Vector3(0.8, 0.8, 1.15), Color("ffb81f"), 1.0, Basis.IDENTITY, 24, 16)
			for z: float in [-0.02, 0.24, 0.46]:
				var w := 0.83 * sqrt(1.0 - pow(z / 0.6, 2.0))
				k.blob(Vector3(0, 0.9, z), Vector3(w, w, 0.13), Color("23202a"), 1.0, Basis.IDENTITY, 24, 8)
			for x: float in [-1.0, 1.0]:
				k.blob(Vector3(x * 0.46, 1.32, 0.05), Vector3(0.85, 0.07, 0.46), Color("e6f3ff"), 1.0, Basis(Vector3.BACK, x * 0.4), 18, 8)
				k.blob(Vector3(x * 0.17, 1.02, -0.5), Vector3(0.2, 0.26, 0.14), Color("fbf8f2"), 1.0, Basis.IDENTITY, 12, 8)
				k.blob(Vector3(x * 0.16, 1.02, -0.56), Vector3(0.1, 0.15, 0.1), Color("23202a"), 1.0, Basis.IDENTITY, 10, 7)
			k.lathe([Vector2(0.09, 0), Vector2(0, 0.3)], Color("23202a"), Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0.9, 0.54)), 10)
	n.add_child(k.node(MeshKit.toon()))
	return n

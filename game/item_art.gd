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
const BOX_FACE := 0.655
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

static func _add_polygon(st: SurfaceTool, points: PackedVector3Array, normal: Vector3, uv: PackedVector2Array) -> void:
	for i in range(1, points.size() - 1):
		var idx := [0, i, i + 1]
		if (points[i] - points[0]).cross(points[i + 1] - points[0]).dot(normal) > 0.0:
			idx = [0, i + 1, i]
		for k: int in idx:
			st.set_normal(normal)
			st.set_uv(uv[k])
			st.add_vertex(points[k])

static func _make_pickup_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var axes: Array[Vector3] = [Vector3.RIGHT, Vector3.UP, Vector3.BACK]
	var face_uv := PackedVector2Array([Vector2(0.004, 0.008), Vector2(0.496, 0.008), Vector2(0.496, 0.992), Vector2(0.004, 0.992)])
	var bevel_uv := PackedVector2Array([Vector2(0.75, 0.5), Vector2(0.75, 0.5), Vector2(0.75, 0.5), Vector2(0.75, 0.5)])
	for axis: Vector3 in axes:
		for side: float in [-1.0, 1.0]:
			var n := axis * side
			var u := Vector3.UP.cross(n).normalized() if absf(n.y) < 0.5 else Vector3.RIGHT
			var v := n.cross(u)
			var c := n * BOX_HALF
			_add_polygon(st, PackedVector3Array([c + (-u + v) * BOX_FACE, c + (u + v) * BOX_FACE, c + (u - v) * BOX_FACE, c + (-u - v) * BOX_FACE]), n, face_uv)
	for a in 3:
		for b in range(a + 1, 3):
			var along := axes[3 - a - b] * BOX_FACE
			for i: float in [-1.0, 1.0]:
				for j: float in [-1.0, 1.0]:
					var x := axes[a] * i
					var y := axes[b] * j
					var p := x * BOX_HALF + y * BOX_FACE
					var q := x * BOX_FACE + y * BOX_HALF
					_add_polygon(st, PackedVector3Array([p + along, q + along, q - along, p - along]), (x + y).normalized(), bevel_uv)
	for i: float in [-1.0, 1.0]:
		for j: float in [-1.0, 1.0]:
			for k: float in [-1.0, 1.0]:
				var x := axes[0] * i
				var y := axes[1] * j
				var z := axes[2] * k
				_add_polygon(st, PackedVector3Array([x * BOX_HALF + (y + z) * BOX_FACE, y * BOX_HALF + (x + z) * BOX_FACE, z * BOX_HALF + (x + y) * BOX_FACE]), (x + y + z).normalized(), bevel_uv)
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
	match id:
		"buccia":
			for i in 3:
				var arm := _part(n, BoxMesh.new(), Vector3(0.3, 0.14, 0.9), Vector3.ZERO, Color("ffd93b"))
				arm.rotation = Vector3(0.35, TAU * i / 3, 0)
				arm.position = Basis(Vector3.UP, TAU * i / 3) * Vector3(0, 0.22, 0.4)
			_part(n, SphereMesh.new(), Vector3.ONE * 0.4, Vector3(0, 0.45, 0), Color("e8c22a"))
		"pigna":
			for y in 4:
				_part(n, SphereMesh.new(), Vector3(1.1, 0.5, 1.1) * (1.0 - absf(y - 1.2) * 0.22), Vector3(0, 0.3 + y * 0.25, 0), Color("8a5a33").lightened(y * 0.08))
		_:
			_part(n, SphereMesh.new(), Vector3(0.8, 0.8, 1.2), Vector3(0, 0.9, 0), Color("ffb81f"))
			_part(n, SphereMesh.new(), Vector3(0.84, 0.84, 0.3), Vector3(0, 0.9, 0.15), Color("23202a"))
			for x: float in [-0.6, 0.6]:
				_part(n, SphereMesh.new(), Vector3(0.8, 0.08, 0.4), Vector3(x, 1.3, 0), Color("f4f8ff"))
	return n

static func _part(n: Node3D, mesh: PrimitiveMesh, s: Vector3, p: Vector3, c: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.scale = s
	m.position = p
	m.material_override = TrackView.mat(c)
	n.add_child(m)
	return m

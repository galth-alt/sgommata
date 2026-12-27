class_name ItemArt
## Modelli 3D degli oggetti: cubo da raccogliere e corpi in pista, con la loro animazione. Una funzione _<id> per oggetto. Icone in item_icons.gd.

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

static func has_model(id: String) -> bool:
	return (ItemArt as Script).get_script_method_list().any(func(m: Dictionary) -> bool: return m.name == "_" + id)

## Modello di un corpo in pista. La parte che si anima si chiama "Gira" o "Ali" (vedi animate).
static func thing(id: String) -> Node3D:
	var n := Node3D.new()
	(ItemArt as Script).call("_" + id, n)
	return n

static func _part(to: Node3D, k: MeshKit, at := Vector3.ZERO, name_ := "", mat: Material = null) -> Node3D:
	var m := k.node(mat if mat else MeshKit.toon())
	m.position = at
	if name_ != "":
		m.name = name_
	to.add_child(m)
	return m

## Movimento proprio di ogni oggetto. t = dati del corpo, vel = spostamento dall'ultimo fotogramma.
static func animate(n: Node3D, id: String, t: Dictionary, vel: Vector3, time: float) -> void:
	var flat := Vector2(vel.x, vel.z).length()
	if flat > 0.02:
		n.rotation.y = atan2(-vel.x, -vel.z)
	match id:
		"saponetta": # scivola appena sul posto: si nota da lontano senza sembrare in corsa
			n.rotation = Vector3(0, float(t.id) + sin(time * 1.7 + t.id) * 0.35, 0)
			n.get_node("Bolle").position.y = 0.12 * absf(sin(time * 2.6 + t.id))
		"copertone":
			var g: Node3D = n.get_node("Gira")
			g.rotation.x -= flat / 0.62
			n.rotation.z = sin(time * 11.0) * 0.1
		"calabrone":
			n.get_node("AliS").rotation.z = 0.5 + sin(time * 70.0) * 0.55
			n.get_node("AliD").rotation.z = -0.5 - sin(time * 70.0) * 0.55
			n.rotation.x = -0.12
			n.rotation.z = sin(time * 7.0) * 0.14
		"girandola":
			n.get_node("Gira").rotation.z -= 0.35 if int(t.fase) < 2 else 0.8
			n.rotation.x = 0.0 if int(t.fase) == 0 else lerpf(n.rotation.x, -PI / 2, 0.12) # sul bersaglio si mette in piano, poi si tuffa

static func _saponetta(n: Node3D) -> void:
	var k := MeshKit.new()
	k.blob(Vector3(0, 0.26, 0), Vector3(1.3, 0.5, 0.86), Color("ff6fb4"), 0.42, Basis.IDENTITY, 20, 12)
	k.blob(Vector3(0, 0.44, 0), Vector3(1.0, 0.22, 0.6), Color("ff9ccc"), 0.5, Basis.IDENTITY, 18, 10)
	k.blob(Vector3(0, 0.535, 0), Vector3(0.66, 0.06, 0.34), Color("ffd0e6"), 0.9, Basis.IDENTITY, 16, 6)
	for i in 9: # schiuma attorno alla base: chiara, stacca su ogni fondo
		var a := TAU * i / 9.0
		k.blob(Vector3(cos(a) * 0.72, 0.09, sin(a) * 0.52), Vector3.ONE * (0.3 + 0.1 * (i % 3)), Color("eafaff"), 1.0, Basis.IDENTITY, 10, 7)
	_part(n, k)
	var b := MeshKit.new()
	for q: Array in [[Vector3(-0.35, 0.8, 0.1), 0.24], [Vector3(0.1, 0.95, -0.12), 0.32], [Vector3(0.42, 0.74, 0.14), 0.2]]:
		b.blob(q[0], Vector3.ONE * q[1], Color("bfeeff"), 1.0, Basis.IDENTITY, 12, 8)
	_part(n, b, Vector3.ZERO, "Bolle")

static func _copertone(n: Node3D) -> void:
	var k := MeshKit.new()
	var side := Transform3D(Basis(Vector3.FORWARD, PI / 2), Vector3.ZERO)
	k.lathe([Vector2(0.34, -0.2), Vector2(0.52, -0.25), Vector2(0.62, -0.15), Vector2(0.62, 0.15), Vector2(0.52, 0.25), Vector2(0.34, 0.2)], Color("33313d"), side, 24)
	k.lathe([Vector2(0.0, -0.13), Vector2(0.3, -0.13), Vector2(0.37, -0.22), Vector2(0.37, 0.22), Vector2(0.3, 0.13), Vector2(0.0, 0.13)], Color("ffc93c"), side, 20)
	for i in 12: # tasselli
		var u := Basis(Vector3.RIGHT, TAU * i / 12.0)
		k.blob(u * Vector3(0, 0.62, 0), Vector3(0.4, 0.09, 0.17), Color("4a4757"), 0.35, u, 8, 4)
	for i in 5: # razze rosse: si vede che rotola
		var u := Basis(Vector3.RIGHT, TAU * i / 5.0)
		k.blob(u * Vector3(0, 0.2, 0), Vector3(0.32, 0.2, 0.1), Color("e2333f"), 0.45, u, 8, 5)
	_part(n, k, Vector3(0, 0.62, 0), "Gira")

static func _calabrone(n: Node3D) -> void:
	var k := MeshKit.new()
	var y := 0.95
	k.blob(Vector3(0, y, 0.28), Vector3(0.78, 0.74, 1.05), Color("ffb81f"), 1.0, Basis.IDENTITY, 24, 16)
	for z: float in [0.14, 0.42, 0.66]:
		var w := 0.8 * sqrt(1.0 - pow((z - 0.28) / 0.54, 2.0))
		k.blob(Vector3(0, y, z), Vector3(w, w * 0.96, 0.13), Color("2a212b"), 1.0, Basis.IDENTITY, 24, 8)
	k.blob(Vector3(0, y + 0.02, -0.18), Vector3(0.66, 0.62, 0.42), Color("6b4a1e"), 1.0, Basis.IDENTITY, 18, 12)
	k.blob(Vector3(0, y + 0.03, -0.52), Vector3(0.66, 0.6, 0.54), Color("ffcf45"), 1.0, Basis.IDENTITY, 20, 14)
	for x: float in [-1.0, 1.0]:
		k.blob(Vector3(x * 0.18, y + 0.1, -0.73), Vector3(0.23, 0.26, 0.16), Color("fbf8f2"), 1.0, Basis.IDENTITY, 12, 8)
		k.blob(Vector3(x * 0.15, y + 0.08, -0.8), Vector3(0.11, 0.15, 0.09), Color("d8202c"), 1.0, Basis.IDENTITY, 10, 7)
		k.blob(Vector3(x * 0.19, y + 0.24, -0.76), Vector3(0.3, 0.07, 0.12), Color("2a212b"), 0.6, Basis(Vector3.FORWARD, x * 0.5), 8, 5)
		k.tube(Vector3(x * 0.12, y + 0.28, -0.56), Vector3(x * 0.26, y + 0.56, -0.74), 0.025, 0.025, Color("2a212b"), 6)
		k.blob(Vector3(x * 0.26, y + 0.57, -0.75), Vector3.ONE * 0.1, Color("2a212b"), 1.0, Basis.IDENTITY, 8, 6)
	k.lathe([Vector2(0.1, 0), Vector2(0.05, 0.2), Vector2(0, 0.42)], Color("2a212b"), Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, y, 0.78)), 10)
	_part(n, k)
	for x: float in [-1.0, 1.0]:
		var w := MeshKit.new()
		w.blob(Vector3(x * 0.5, 0, 0.05), Vector3(0.95, 0.05, 0.46), Color("e8f6ff"), 1.0, Basis(Vector3.UP, x * 0.25), 18, 8)
		w.blob(Vector3(x * 0.36, 0, 0.34), Vector3(0.6, 0.05, 0.3), Color("cfe9fb"), 1.0, Basis(Vector3.UP, x * -0.2), 14, 6)
		_part(n, w, Vector3(x * 0.14, y + 0.32, -0.08), "AliS" if x < 0.0 else "AliD")

static func _girandola(n: Node3D) -> void:
	var hub := Node3D.new()
	hub.name = "Gira"
	hub.position.y = 0.8
	n.add_child(hub)
	var k := MeshKit.new()
	var g := MeshKit.new()
	var cols := [Color("ff3f5f"), Color("ffc93c"), Color("2f9bff"), Color("fbf8f2")]
	for i in 8:
		var u := Basis(Vector3.BACK, TAU * i / 8.0)
		k.blob(u * Vector3(0.12, 0.44, 0), Vector3(0.34, 0.62, 0.16), cols[i % 4], 0.8, u * Basis(Vector3.BACK, -0.45) * Basis(Vector3.UP, 0.5), 12, 8)
		g.blob(u * Vector3(-0.06, 0.8, 0), Vector3.ONE * 0.17, Color("ffe88a"), 1.0, Basis.IDENTITY, 8, 6)
	k.blob(Vector3.ZERO, Vector3(0.4, 0.4, 0.34), Color("5c2fb8"), 0.9, Basis.IDENTITY, 14, 10)
	g.blob(Vector3(0, 0, -0.17), Vector3(0.22, 0.22, 0.08), Color("ffe88a"), 0.9, Basis.IDENTITY, 10, 6)
	g.blob(Vector3(0, 0, 0.17), Vector3(0.22, 0.22, 0.08), Color("ffe88a"), 0.9, Basis.IDENTITY, 10, 6)
	_part(hub, k)
	_part(hub, g, Vector3.ZERO, "", MeshKit.glow())
	var p := Fx.make("miccia")
	p.position.y = 0.8
	n.add_child(p)

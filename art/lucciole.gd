class_name Lucciole
## Lo spettacolo del Bosco delle Lucciole: un albero gigante che si vede da tutto il giro, sciami di lucciole lungo la strada e il bosco all'orizzonte. Solo decorazione.

const HEIGHT := 46.0
const ROOM := 15.0 ## raggio tenuto libero attorno all'albero

## Ogni lucciola gira attorno al centro del suo sciame. INSTANCE_CUSTOM: raggio, quota, fase, velocita'.
const SCIAME := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
varying float vivo;
varying vec3 tinta;
void vertex() {
	vec4 q = INSTANCE_CUSTOM;
	float a = q.z * TAU + TIME * (0.25 + q.w * 0.5);
	vec3 c = MODEL_MATRIX[3].xyz;
	c += vec3(cos(a) * q.x, q.y + sin(TIME * 0.9 + q.z * 40.0) * 0.6, sin(a) * q.x);
	float d = distance(c, CAMERA_POSITION_WORLD);
	float grande = (0.16 + 0.12 * q.w) * (1.0 + d * 0.011); // da lontano non scendono sotto il pixel
	vivo = (0.35 + 0.65 * pow(0.5 + 0.5 * sin(TIME * (1.2 + q.w * 2.0) + q.z * 60.0), 2.0)) * smoothstep(1.5, 6.0, d) * smoothstep(420.0, 260.0, d);
	tinta = mix(vec3(0.75, 1.0, 0.25), vec3(1.0, 0.72, 0.2), step(0.72, q.w));
	vec3 p = c + (INV_VIEW_MATRIX[0].xyz * VERTEX.x + INV_VIEW_MATRIX[1].xyz * VERTEX.y) * grande * 2.6;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(p, 1.0)).xyz;
}
void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float alone = pow(clamp(1.0 - r, 0.0, 1.0), 2.2) * 0.55;
	float cuore = smoothstep(0.34, 0.16, r);
	ALBEDO = mix(tinta, vec3(1.0, 1.0, 0.85), cuore * 0.6) * (1.0 + cuore * 1.4);
	ALPHA = (alone + cuore) * vivo;
}
"""

static func build(land: Landscape) -> Node3D:
	var root := Node3D.new()
	root.name = "Lucciole"
	var rng := RandomNumberGenerator.new()
	rng.seed = 404
	var at := _clearing(land)
	if at != Vector3.INF:
		_tree(root, at, rng)
		land._place({"kind": "albero_madre", "zone": "", "layer": "far", "p": at, "radius": ROOM})
	_horizon(root, land)
	_swarms(root, land, at, rng)
	for c: Node in root.get_children():
		if c.name != "Albero": (c as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root

static func _box(t: TrackPath) -> Rect2:
	var box := Rect2(t.main.pts[0].x, t.main.pts[0].z, 0, 0)
	for p in t.main.pts: box = box.expand(Vector2(p.x, p.z))
	return box

## Il posto libero piu' vicino al centro del giro.
static func _clearing(land: Landscape, room := ROOM) -> Vector3:
	var box := _box(land.track)
	var best := Vector3.INF
	var near := INF
	for z in range(int(box.position.y), int(box.end.y), 9):
		for x in range(int(box.position.x), int(box.end.x), 9):
			var d := box.get_center().distance_to(Vector2(x, z))
			var p := Vector3(x, 0, z)
			if d < near and land.clear_of_path(p, room) and land._free(p, room):
				near = d
				best = Vector3(x, land.relief.footprint(Vector2(x, z), 6.0).x - 0.5, z)
	return best

static func _tree(root: Node3D, at: Vector3, rng: RandomNumberGenerator) -> void:
	var k := MeshKit.new()
	var g := MeshKit.new()
	var bark := Color("6a4f6e")
	var top := at + Vector3(0, HEIGHT * 0.62, 0)
	Forme.trunk(k, at, top, Vector3(2.5, 0, -1.5), 5.2, 2.4, bark, 9, 12)
	for i in 7: # radici
		var a := TAU * i / 7.0
		var u := Vector3(cos(a), 0, sin(a))
		k.tube(at + u * 3.0 + Vector3(0, 5.5, 0), at + u * 9.5 + Vector3(0, 0.2, 0), 1.5, 0.45, Materia.di(bark.darkened(0.1), Materia.LEGNO), 8)
	var crowns: Array[Vector3] = [top + Vector3(0, 9.0, 0)]
	for i in 7:
		var a := TAU * i / 7.0 + 0.3
		var tip := top + Vector3(cos(a) * 13.0, -2.0 + 3.5 * (i % 3), sin(a) * 13.0)
		k.tube(top - Vector3(0, 7.0, 0), tip, 1.5, 0.5, Materia.di(bark, Materia.LEGNO), 8)
		crowns.append(tip + Vector3(0, 2.5, 0))
	for i in crowns.size():
		var c := Color(["5b46a8", "3f6fb8", "2f9aa0", "7a4fb5"][i % 4])
		var s := Vector3(19.0, 13.0, 19.0) if i == 0 else Vector3(14.0, 9.5, 14.0)
		Forme.foliage(k, crowns[i], s, c, 14, 9)
		for n in 9: # frutti di luce appesi sotto la chioma
			var a := rng.randf() * TAU
			var p := crowns[i] + Vector3(cos(a), 0, sin(a)) * s.x * rng.randf_range(0.2, 0.46) - Vector3(0, s.y * 0.34 + rng.randf_range(0.5, 4.5), 0)
			g.blob(p, Vector3(1.0, 1.35, 1.0) * rng.randf_range(0.7, 1.25), Color(["ffe27a", "a8ff7a", "7dfff0"][n % 3]), 1.0, Basis.IDENTITY, 8, 6)
			k.tube(p + Vector3(0, 0.5, 0), p + Vector3(0, 3.0, 0), 0.05, 0.05, bark, 4)
	var body := k.node(Materia.scene())
	body.name = "Albero"
	root.add_child(body)
	var fruit := g.node(MeshKit.glow())
	fruit.name = "Frutti"
	root.add_child(fruit)

## Due file di cime d'albero in fondo: l'orizzonte non resta vuoto, e costano meno di un albero vero.
static func _horizon(root: Node3D, land: Landscape) -> void:
	var g := MeshKit.new()
	var box := _box(land.track)
	var mid := box.get_center()
	var reach := box.size * 0.5 + Vector2.ONE * 190.0
	for row in 2:
		var far := 1.0 + 0.22 * (1 - row)
		var c := Color("2f6f8c") if row == 0 else Color("1f4a66")
		var n := 260
		for i in n:
			var a := TAU * i / n; var b := TAU * (i + 1.15) / n
			var h := (30.0 + 13.0 * Forme.noise(Vector3(i * 0.19, row * 5.0, 0)) + 9.0 * (i * 7 % 5) / 4.0) * (1.35 if row == 0 else 1.0)
			var p := Vector3(mid.x + cos(a) * reach.x * far, land.floor_y - 2.0, mid.y + sin(a) * reach.y * far)
			var q := Vector3(mid.x + cos(b) * reach.x * far, land.floor_y - 2.0, mid.y + sin(b) * reach.y * far)
			var low := Vector3.UP * h * 0.5
			g.quad(p, q, q + low, p + low, c)
			g.quad(q, p, p + low, q + low, c)
			g.tri(p + low - (q - p) * 0.2, q + low + (q - p) * 0.2, (p + q) * 0.5 + Vector3.UP * h, c.lightened(0.05))
			g.tri(q + low + (q - p) * 0.2, p + low - (q - p) * 0.2, (p + q) * 0.5 + Vector3.UP * h, c.lightened(0.05))
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.disable_fog = true
	var node := g.node(m)
	node.name = "Orizzonte"
	root.add_child(node)

static func _swarms(root: Node3D, land: Landscape, tree: Vector3, rng: RandomNumberGenerator) -> void:
	var t := land.track
	var list: Array = [] # centro, raggio, altezza, quante
	var full := land.quality > 0
	var count := int(t.length / (55.0 if full else 90.0))
	for i in count:
		var k := t.main.wrap_i(int((i + rng.randf_range(0.2, 0.8)) / count * t.main.n))
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		var p := t.main.side(k, side * (t.main.limit + rng.randf_range(4.0, 10.0)))
		list.append([p + Vector3(0, rng.randf_range(1.5, 3.0), 0), rng.randf_range(4.0, 7.5), rng.randf_range(3.0, 6.0), 34 if full else 18])
	if tree != Vector3.INF: # una spirale che sale attorno all'albero
		for i in 10:
			list.append([tree + Vector3(0, 4.0 + i * 3.6, 0), 9.0 + 9.0 * sin(i * 0.33), 3.6, 36 if full else 18])
	var total := 0
	for s: Array in list: total += s[3]
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = QuadMesh.new()
	mm.instance_count = total
	var n := 0
	for s: Array in list:
		for i in int(s[3]):
			mm.set_instance_transform(n, Transform3D(Basis.IDENTITY, s[0]))
			mm.set_instance_custom_data(n, Color(float(s[1]) * sqrt(rng.randf_range(0.05, 1.0)), rng.randf() * float(s[2]), rng.randf(), rng.randf()))
			n += 1
	var node := MultiMeshInstance3D.new()
	node.name = "Sciami"
	node.multimesh = mm
	node.material_override = Shaders.make(SCIAME, Color(0.8, 1.0, 0.4, 0.4), false)
	node.custom_aabb = AABB(Vector3(-4000, -200, -4000), Vector3(8000, 800, 8000))
	root.add_child(node)

class_name TrackView
extends Node3D
## Costruisce la pista visibile dai dati. FASE 1: volumi semplici; modelli e scenari definitivi in fase 3.

var world: RaceWorld
var obstacles: Array[Node3D] = []
var floor_y := 0.0
var road_mat: ShaderMaterial
var boxes: Array[Node3D] = []
var things := {} ## tipo -> nodi riusati
var bridge_decks: Array[PackedVector3Array] = []
var bridge_piers: Array[Vector3] = []

func build(w: RaceWorld) -> void:
	world = w
	var t := w.track
	var look: Dictionary = t.data.look
	floor_y = INF
	for p in t.main.pts:
		floor_y = minf(floor_y, p.y)
	floor_y -= 0.6
	_environment(look)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	var minimum := Vector2(INF, INF)
	var maximum := Vector2(-INF, -INF)
	for strip: TrackPath.Strip in [t.main] + t.branches:
		for p in strip.pts:
			minimum = minimum.min(Vector2(p.x, p.z))
			maximum = maximum.max(Vector2(p.x, p.z))
	pm.size = (maximum - minimum + Vector2.ONE * 1600.0).max(Vector2(2400, 2400))
	var center := (maximum + minimum) * 0.5
	ground.position.x = center.x
	ground.position.z = center.y
	ground.mesh = pm
	var volcano: bool = look.scenario == "rocce"
	ground.material_override = LandscapeGround.terrain(Color("32232e") if volcano else Color(look.suolo))
	road_mat = Shaders.make(Shaders.ROAD, Color.WHITE)
	road_mat.set_shader_parameter("cracks", 1.0 if volcano else 0.0)
	ground.position.y = floor_y - (3.0 if look.scenario in ["scogli", "porto"] else 0.0)
	if look.scenario in ["scogli", "porto"]:
		ground.material_override = LandscapeGround.water()
	add_child(ground)
	_strip(t.main, null, Color(look.strada), Color(look.suolo).lightened(0.12), Color(look.bordo))
	for b in t.branches:
		_strip(b, t.main, Color(look.strada).lerp(Color("c9a24b"), 0.45), Color(look.suolo), Color("ffc93c"))
	for r: Dictionary in t.ramps:
		_patch(r.s - r.len, r.len, 0.0, t.main.half, Color("30d060"), 6)
	for p: Dictionary in (t.pads if Catalog.phys.free_boosts else []):
		_patch(p.s, p.len, p.lat, p.w, Color("19c0ff"), 3)
	_patch(-1.0, 2.0, 0.0, t.main.half, Color.WHITE, 1)
	_gantry()
	_arrows()
	for u: Dictionary in t.data.get("tunnel", []):
		add_child(Tunnel.build(t, float(u.at), float(u.to), floor_y))
	for o: Dictionary in t.data.obstacles:
		if o.tipo in ["lapillo", "geyser"]:
			var n := VolcanoScenery.lapillo(o) if o.tipo == "lapillo" else VolcanoScenery.geyser(o)
			add_child(n)
			obstacles.append(n)
			continue
		if o.tipo in ThemeModels.OBSTACLES:
			var n := ThemeModels.obstacle(o)
			add_child(n)
			obstacles.append(n)
			continue
		var m := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.bottom_radius = o.r; c.top_radius = float(o.r) * 0.6; c.height = o.h
		c.radial_segments = 10
		m.mesh = c
		m.material_override = mat(Color("ff4d3d"))
		add_child(m)
		obstacles.append(m)
	var landscape := Landscape.new()
	landscape.name = "Landscape"
	add_child(landscape)
	landscape.build(world.track, floor_y, int(Settings.v.quality))
	for b: Dictionary in w.items.boxes:
		var m := ItemArt.box()
		add_child(m)
		m.position = b.pos + Vector3(0, 1.33, 0)
		boxes.append(m)

static func mat(c: Color, vertex := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color.WHITE if vertex else c
	m.vertex_color_use_as_albedo = vertex
	m.vertex_color_is_srgb = true
	m.roughness = 0.9
	m.cull_mode = BaseMaterial3D.CULL_DISABLED if vertex else BaseMaterial3D.CULL_BACK
	return m

func _environment(look: Dictionary) -> void:
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color(look.cielo)
	sky.sky_horizon_color = Color(look.orizzonte)
	sky.ground_horizon_color = Color(look.orizzonte)
	sky.ground_bottom_color = Color(look.suolo)
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	e.sky = Sky.new()
	e.sky.sky_material = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(look.orizzonte).lerp(Color.WHITE, 0.5)
	e.ambient_light_energy = 0.55
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.fog_enabled = true
	e.fog_light_color = Color(look.orizzonte)
	e.fog_density = look.nebbia
	if int(Settings.v.quality) > 0: # bagliore attorno a lava, neon, fiamme
		e.glow_enabled = true
		e.glow_intensity = 0.7
		e.glow_strength = 1.0
		e.glow_bloom = 0.02
		e.glow_hdr_threshold = 1.05
		e.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	var we := WorldEnvironment.new()
	we.environment = e
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(look.sole[0], look.sole[1], 0)
	sun.light_color = Color(look.luce)
	sun.light_energy = 1.1
	sun.shadow_enabled = int(Settings.v.quality) > 0
	sun.directional_shadow_max_distance = 70.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	add_child(sun)

func _bridge(p: Vector3, st: TrackPath.Strip) -> bool:
	for other: TrackPath.Strip in [world.track.main] + world.track.branches:
		var radius := st.limit + other.limit + 6.0
		for q in other.pts:
			if p.y - q.y > 7.5 and Vector2(p.x - q.x, p.z - q.z).length_squared() < radius * radius:
				return true
	return false

func _pier_clear(p: Vector3) -> bool:
	for other: TrackPath.Strip in [world.track.main] + world.track.branches:
		for q in other.pts:
			if q.y < p.y - 2.0 and Vector2(p.x - q.x, p.z - q.z).length() < other.limit + 4.0:
				return false
	return true

func _bridge_pier(k: MeshKit, p: Vector3, color: Color) -> void:
	if not _pier_clear(p):
		return
	var base := Vector3(p.x, floor_y, p.z)
	var h := p.y - floor_y - 1.3
	if h < 2.0:
		return
	bridge_piers.append(p)
	LandscapeModels.box(k, base + Vector3.UP * h * 0.5, Vector3(2.5, h, 2.5), color)
	LandscapeModels.box(k, base + Vector3.UP * 0.7, Vector3(4.0, 1.4, 4.0), color.darkened(0.13))
	LandscapeModels.box(k, p - Vector3.UP * 1.65, Vector3(4.0, 0.7, 4.0), color.lightened(0.08))

func _inside(st: TrackPath.Strip, p: Vector3, half: float) -> bool:
	for i in st.n:
		if absf(p.y - st.pts[i].y) < 3.0 and Vector2(p.x - st.pts[i].x, p.z - st.pts[i].z).length() < half:
			return true
	return false

func _strip(st: TrackPath.Strip, onto: TrackPath.Strip, road: Color, side: Color, edge: Color) -> void:
	var g := SurfaceTool.new()
	g.begin(Mesh.PRIMITIVE_TRIANGLES)
	var drop := Vector3(0, -0.04 if onto else 0.0, 0)
	var last := st.n if st.closed else st.n - 1
	var bridge: Array[bool] = []
	for i in st.n:
		bridge.append(_bridge(st.pts[i], st))
	var piers := MeshKit.new()
	var segment := PackedVector3Array()
	for i in last:
		var j := st.wrap_i(i + 1)
		var a := st.pts[i] + drop
		var b := st.pts[j] + drop
		var ra := st.right[i]
		var rb := st.right[j]
		var c := road if i / 4 % 2 == 0 else road.lightened(0.035)
		var deck := bridge[i] or bridge[j]
		if deck:
			if segment.is_empty(): segment.append(a)
			segment.append(b)
			var under := Vector3(0, -1.3, 0)
			quad(g, a + under, b + under, ra, rb, -st.limit - 0.5, st.limit + 0.5, side.darkened(0.35))
			if i % 10 == 0 or not bridge[st.wrap_i(i - 1)]:
				_bridge_pier(piers, a, side.darkened(0.2))
		elif not segment.is_empty():
			bridge_decks.append(segment)
			segment = PackedVector3Array()
		quad(g, a, b, ra, rb, -st.half + 0.5, st.half - 0.5, c)
		for s: float in [-1.0, 1.0]:
			quad(g, a, b, ra, rb, s * (st.half - 0.5), s * st.half, edge if i / 2 % 2 == 0 else edge.darkened(0.45))
			quad(g, a, b, ra, rb, s * st.half, s * st.limit, side)
			var pa := a + ra * s * (st.limit + 0.5)
			var pb := b + rb * s * (st.limit + 0.5)
			var open := false
			if onto:
				open = _inside(onto, pa, onto.limit + 1.0)
			else:
				for br in world.track.branches:
					open = open or _inside(br, pa, br.limit + 1.0)
			if not open:
				var up := Vector3(0, 0.9, 0)
				var wc := edge if i / 3 % 2 == 0 else Color("f4f4f4")
				tri4(g, pa, pb, pb + up, pa + up, wc)
			if deck:
				var under := Vector3(0, -1.3, 0)
				tri4(g, pa, pb, pb + under, pa + under, side.darkened(0.28))
				tri4(g, pa + Vector3(0, 0.15, 0), pb + Vector3(0, 0.15, 0), pb + Vector3(0, 0.43, 0), pa + Vector3(0, 0.43, 0), edge)
			else:
				tri4(g, pa, pb, Vector3(pb.x, floor_y, pb.z) + rb * s * 3.0, Vector3(pa.x, floor_y, pa.z) + ra * s * 3.0, side.darkened(0.15))
		if onto == null and i % 6 < 3:
			quad(g, a + Vector3(0, 0.02, 0), b + Vector3(0, 0.02, 0), ra, rb, -0.12, 0.12, Color(1, 1, 1))
	if not segment.is_empty(): bridge_decks.append(segment)
	if not piers.idx.is_empty():
		var supports := piers.node(MeshKit.matte())
		supports.name = "ViaductSupports"
		add_child(supports)
	_commit(g)

func _patch(s: float, l: float, lat: float, half: float, c: Color, cells: int) -> void:
	var g := SurfaceTool.new()
	g.begin(Mesh.PRIMITIVE_TRIANGLES)
	var t := world.track
	var lift := Vector3(0, 0.05, 0)
	for k in cells:
		var s0 := s + l * k / cells
		var s1 := s + l * (k + 0.999) / cells
		tri4(g, t.point(s0, lat - half) + lift, t.point(s0, lat + half) + lift, t.point(s1, lat + half) + lift, t.point(s1, lat - half) + lift, c if k % 2 == 0 else c.lightened(0.4))
	_commit(g)

func _commit(g: SurfaceTool) -> void:
	g.generate_normals()
	var m := MeshInstance3D.new()
	m.mesh = g.commit()
	m.material_override = road_mat
	add_child(m)

static func quad(g: SurfaceTool, a: Vector3, b: Vector3, ra: Vector3, rb: Vector3, l0: float, l1: float, c: Color) -> void:
	tri4(g, a + ra * minf(l0, l1), a + ra * maxf(l0, l1), b + rb * maxf(l0, l1), b + rb * minf(l0, l1), c)

static func tri4(g: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	g.set_smooth_group(-1)
	for p: Vector3 in [a, c, b, a, d, c]:
		g.set_color(col)
		g.add_vertex(p)

func _near_road(p: Vector3, d: float) -> bool:
	for st: TrackPath.Strip in [world.track.main] + world.track.branches:
		for q in st.pts:
			if Vector2(p.x - q.x, p.z - q.z).length() < d:
				return true
	return false

func update_items(list: Array, time: float) -> void:
	for i in boxes.size():
		ItemArt.update_box(boxes[i], world.items.boxes[i].pos, world.items.boxes[i].wait <= 0.0, time, i)
	var used := {}
	for t: Dictionary in list:
		if not things.has(t.kind):
			things[t.kind] = []
		var pool: Array = things[t.kind]
		var n: int = used.get(t.kind, 0)
		if n >= pool.size():
			pool.append(ItemArt.thing(Catalog.items[t.kind].id))
			add_child(pool[-1])
		pool[n].visible = true
		pool[n].position = t.pos
		pool[n].rotation.y = time * 9.0 if Catalog.items[t.kind].uso != "trappola" else 0.0
		used[t.kind] = n + 1
	for k: int in things:
		for i in range(used.get(k, 0), things[k].size()):
			things[k][i].visible = false

func update(time: float) -> void:
	for i in obstacles.size():
		var o: Dictionary = world.track.data.obstacles[i]
		var ball := obstacles[i].get_node_or_null("Rotola") as Node3D
		if ball:
			ball.rotation = Vector3.ZERO
			ball.rotate(world.track.main.tan[world.track.main.wrap_i(int(float(o.at) * world.track.main.n))], sin(TAU * time / float(o.period) + float(o.phase)) * float(o.amp) / float(o.r))
		obstacles[i].position = world.track.obstacle_pos(o, time) + Vector3(0, float(o.h) * 0.5, 0)

## Portale del traguardo con striscione a scacchi.
func _gantry() -> void:
	var t := world.track
	var o := t.point(0.0)
	var r := t.main.right[0]
	var f := t.main.tan[0]
	var b := Basis(r, Vector3.UP, -f)
	var k := MeshKit.new()
	var hw := t.main.limit + 1.2
	var edge := Color(t.data.look.bordo)
	for s: float in [-1.0, 1.0]:
		var p := o + r * s * hw
		k.tube(Vector3(p.x, floor_y, p.z), p + Vector3(0, 7.4, 0), 0.42, 0.34, Color("d8dce6"), 10)
		for y: float in [1.0, 3.2, 5.4]:
			k.ring(Transform3D(Basis.IDENTITY, p + Vector3(0, y, 0)), 0.42, 0.12, edge)
		k.blob(p + Vector3(0, 7.7, 0), Vector3.ONE * 1.0, edge, 1.0)
	var cols := 22
	for x in cols:
		for y in 3:
			var l0 := lerpf(-hw, hw, float(x) / cols)
			var l1 := lerpf(-hw, hw, float(x + 1) / cols)
			var c := Color("16151d") if (x + y) % 2 else Color("fbf8f2")
			for side: float in [-1.0, 1.0]:
				var z := f * side * 0.16
				var a := o + r * l0 + Vector3(0, 5.5 + y * 0.62, 0) + z
				var d := o + r * l1 + Vector3(0, 5.5 + y * 0.62, 0) + z
				var up := Vector3(0, 0.62, 0)
				if side < 0.0:
					k.quad(a, a + up, d + up, d, c)
				else:
					k.quad(a, d, d + up, a + up, c)
	k.blob(o + Vector3(0, 7.45, 0), Vector3(hw * 2, 0.24, 0.5), edge, 0.3, b)
	k.blob(o + Vector3(0, 5.42, 0), Vector3(hw * 2, 0.24, 0.5), edge, 0.3, b)
	add_child(k.node(MeshKit.matte()))

## Frecce luminose all'esterno delle curve strette.
func _arrows() -> void:
	var t := world.track
	var g := MeshKit.new()
	var k := MeshKit.new()
	var last := -99
	for i in t.main.n:
		var c := t.main.curv[i]
		if absf(c) < 1.0 / 34.0 or i - last < 5:
			continue
		var s := -signf(c)
		var p := t.main.pts[i] + t.main.right[i] * s * (t.main.limit + 1.4)
		var busy := false
		for br in t.branches:
			busy = busy or _inside(br, p, br.limit + 2.0)
		if busy:
			continue
		last = i
		var fwd := t.main.tan[i]
		var inw := -t.main.right[i] * s
		k.blob(p + Vector3(0, 1.7, 0), Vector3(2.5, 1.5, 0.16), Color("1b1a26"), 0.25, Basis(fwd, Vector3.UP, fwd.cross(Vector3.UP)), 12, 6)
		k.tube(p + Vector3(0, -0.4, 0), p + Vector3(0, 1.1, 0), 0.1, 0.1, Color("8a8a96"), 6)
		var q := p + Vector3(0, 1.7, 0) + inw * 0.12
		for d: float in [-0.7, 0.1]:
			for v: float in [-1.0, 1.0]:
				var a := q + fwd * d + Vector3(0, v * 0.52, 0)
				var tip := q + fwd * (d + 0.55)
				var w := fwd * 0.34
				var face := (tip - a).cross(a + w - a)
				if face.dot(inw) > 0.0:
					g.quad(a, a + w, tip + w, tip, Color("ffc93c"))
				else:
					g.quad(a, tip, tip + w, a + w, Color("ffc93c"))
	if not k.idx.is_empty():
		add_child(k.node(MeshKit.matte()))
		add_child(g.node(MeshKit.glow()))

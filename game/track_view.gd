class_name TrackView
extends Node3D
## Costruisce la pista visibile dai dati. FASE 1: volumi semplici; modelli e scenari definitivi in fase 3.

var world: RaceWorld
var obstacles: Array[Node3D] = []
var floor_y := 0.0
var road_mat: ShaderMaterial
var boxes: Array[Node3D] = []
var air: Environment ## cielo, luce e foschia della pista
var things := {} ## tipo -> nodi riusati
var bridge_decks: Array[PackedVector3Array] = []
var bridge_piers: Array[Vector3] = []
var grid: RoadGrid
const WALL := 0.85 ## il centro del kart si ferma a limit: il muretto sta mezzo kart piu' in la', cosi' la fiancata lo tocca senza entrarci
const KERB := 1.0 / 95.0 ## curvatura da cui compare il cordolo
const CHUNK := 40 ## la strada e' divisa in tratti: quelli fuori inquadratura non si disegnano

func build(w: RaceWorld) -> void:
	world = w
	var t := w.track
	grid = RoadGrid.new(t)
	var look: Dictionary = t.data.look
	floor_y = INF
	for i in t.main.n:
		floor_y = minf(floor_y, t.main.low(i))
	floor_y -= 46.0 if t.open else 0.6
	Materia.sky(look)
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
	ground.material_override = Materia.terrain(Color("32232e") if volcano else Color(look.suolo), look.scenario)
	road_mat = Shaders.make(Aurora.ROAD, Color.WHITE) if t.open else Materia.make(Materia.ROAD)
	if t.open:
		ground.material_override = Shaders.make(Aurora.CLOUDS, Color("17405a"), false)
	road_mat.set_shader_parameter("cracks", 1.0 if volcano else 0.0)
	if not t.open: # strada viva: riflessi, righe accese e, dove c'e' "vena", correnti di luce
		road_mat.set_shader_parameter("vivo", float(look.get("vivo", 1.0)))
		road_mat.set_shader_parameter("vena", Color(look.get("vena", "#000000")))
		road_mat.set_shader_parameter("fondo_strada", Materia.ROADS.get(t.data.surface, Materia.ASFALTO))
	ground.position.y = floor_y - (3.0 if look.scenario in ["scogli", "porto"] else 0.0)
	if look.scenario in ["scogli", "porto"]:
		ground.material_override = LandscapeGround.water()
	add_child(ground)
	var soil := Materia.di(Color(look.suolo), Materia.ground(look.scenario)) # l'alfa dice di che materia e' fatto
	_strip(0, Materia.di(Color(look.strada), Materia.ROADS.get(t.data.surface, Materia.ASFALTO)), soil.lightened(0.12), Color(look.bordo))
	for b in t.branches.size():
		_strip(b + 1, Materia.di(Color(look.suolo).lerp(Color(look.strada), 0.3).lightened(0.04), soil.a8), soil, soil.darkened(0.12)) # stesso colore del terreno: non deve farsi notare
	add_child(Hideout.build(t, grid, look.scenario))
	for r: Dictionary in t.ramps:
		add_child(Trampolino.build(t, r))
	for p: Dictionary in (t.pads if Catalog.phys.strisce else []):
		var strip := Luci.ramp(t, p.s, p.len, p.w, p.lat, Color("ff6a00"))
		strip.name = "Striscia"
		add_child(strip, true)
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
		if o.tipo in ThemeModels.OBSTACLES or o.tipo in ObstacleModels.KINDS:
			var n := ThemeModels.obstacle(o) if o.tipo in ThemeModels.OBSTACLES else ObstacleModels.make(o)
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
	Insidie.reserve(landscape, t)
	landscape.build(world.track, floor_y, int(Settings.v.quality), grid)
	for r: Dictionary in t.ramps:
		if r.under != "": add_child(Insidie.build(t, r, landscape))
	if not t.open:
		add_child(Raggi.build(landscape, (get_node("Sole") as Node3D).basis.z, look, clampi(int(Settings.v.quality), 0, 2)))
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
	var sun := DirectionalLight3D.new()
	sun.name = "Sole"
	sun.rotation_degrees = Vector3(look.sole[0], look.sole[1], 0)
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	if world.track.open:
		e.sky = Sky.new()
		e.sky.sky_material = Aurora.sky(look)
	else:
		var clouds := Cielo.new()
		add_child(clouds)
		e.sky = clouds.build(look, sun.basis.z, clampi(int(Settings.v.quality), 0, 2))
	e.fog_sky_affect = 0.0 # la foschia all'orizzonte e' gia' nel cielo: qui coprirebbe nuvole e stelle
	e.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	var day := Color(look.orizzonte).get_luminance()
	e.ambient_light_color = Color(look.orizzonte).lerp(Color(look.cielo), 0.35).lerp(Color.WHITE, 0.25) # le ombre prendono il colore del cielo
	e.ambient_light_energy = lerpf(0.66, 0.36, smoothstep(0.2, 0.8, day))
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	if look.has("colore"): # piu' contrasto e colori pieni, come i kart
		e.adjustment_enabled = true
		e.adjustment_contrast = 1.06
		e.adjustment_saturation = float(look.colore)
	e.fog_enabled = true
	e.fog_light_color = Color(look.orizzonte)
	e.fog_density = float(look.nebbia) * 0.5 # poca: cio' che e' lontano deve restare leggibile, non una sagoma
	air = e
	if int(Settings.v.quality) > 0: # bagliore attorno a lava, neon, fiamme
		e.glow_enabled = true
		e.glow_intensity = 0.85
		e.glow_strength = 0.95
		e.glow_bloom = 0.0
		e.glow_hdr_threshold = 1.22 # sopra il bianco in pieno sole: muretti e neve non devono sbavare
		e.glow_hdr_scale = 1.6
		e.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
		for i in 7: # alone stretto attorno alla luce, poco velo largo
			e.set_glow_level(i, [0.0, 0.9, 1.0, 0.55, 0.2, 0.0, 0.0][i])
	var we := WorldEnvironment.new()
	we.environment = e
	add_child(we)
	sun.light_color = Color(look.luce)
	sun.light_energy = lerpf(1.25, 1.12, smoothstep(0.2, 0.8, day))
	sun.shadow_enabled = int(Settings.v.quality) > 0
	var fine := int(Settings.v.quality) == 2
	RenderingServer.directional_shadow_atlas_set_size(4096 if fine else 2048, true)
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW)
	# una passata sola, senza fasce: niente giunture che si muovono sulla strada, e meta' del lavoro
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 92.0 if fine else 60.0
	sun.directional_shadow_fade_start = 0.92
	sun.shadow_bias = 0.05
	sun.shadow_normal_bias = 1.0
	sun.shadow_blur = 0.7
	add_child(sun)

## Vero se sotto p, ben piu' in basso, passa un'altra strada.
func _bridge(p: Vector3, st: TrackPath.Strip) -> bool:
	for i in grid.strips.size():
		if grid.near(i, p, st.limit + grid.strips[i].limit + 6.0, 7.5):
			return true
	return false

func _pier_clear(p: Vector3) -> bool:
	for i in grid.strips.size():
		if grid.near(i, p, grid.strips[i].limit + 4.0, 2.0):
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

## index: 0 = giro principale, poi le scorciatoie, che si appoggiano al giro.
func _strip(index: int, road: Color, side: Color, edge: Color) -> void:
	var st := grid.strips[index]
	var onto := grid.strips[0] if index > 0 else null
	var g := MeshKit.new()
	var drop := Vector3(0, -0.04 if onto else 0.0, 0)
	var last := st.n if st.closed else st.n - 1
	var bridge: Array[bool] = []
	for i in st.n:
		bridge.append(_bridge(st.pts[i], st))
	var piers := MeshKit.new()
	var neon := Materia.di(edge, 24) if world.track.data.look.scenario == "fabbrica" and index == 0 else Color.WHITE # orlo luminoso del muretto
	var segment := PackedVector3Array()
	for i in last:
		if i > 0 and i % CHUNK == 0:
			_commit(g)
			g = MeshKit.new()
		var j := st.wrap_i(i + 1)
		var a := st.pts[i] + drop
		var b := st.pts[j] + drop
		var ra := st.across(i)
		var rb := st.across(j)
		var c := road if i / 4 % 2 == 0 else road.lightened(0.035)
		var deck := (bridge[i] or bridge[j]) and not world.track.open
		if world.track.open:
			quad(g, a - Vector3(0, 0.9, 0), b - Vector3(0, 0.9, 0), ra, rb, -st.limit * 0.9, st.limit * 0.9, side.darkened(0.3))
		if deck:
			if segment.is_empty(): segment.append(a)
			segment.append(b)
			var under := Vector3(0, -1.3, 0)
			quad(g, a + under, b + under, ra, rb, -st.limit - WALL, st.limit + WALL, side.darkened(0.35))
			if i % 10 == 0 or not bridge[st.wrap_i(i - 1)]:
				_bridge_pier(piers, a, side.darkened(0.2))
		elif not segment.is_empty():
			bridge_decks.append(segment)
			segment = PackedVector3Array()
		if onto: # il taglio si disegna a fasce, solo dove e' uscito dalla strada: niente strisce che ne tradiscano l'ingresso
			for band in 8:
				var l0 := lerpf(-st.limit, st.limit, band / 8.0) - (WALL if band == 0 else 0.0)
				var l1 := lerpf(-st.limit, st.limit, (band + 1) / 8.0) + (WALL if band == 7 else 0.0)
				if not grid.near(0, (a + b) * 0.5 + ra * (l0 + l1) * 0.5, onto.limit - 0.7, -3.0, 3.0):
					quad(g, a, b, ra, rb, l0, l1, c if band in [2, 3, 4, 5] else c.lerp(side, 0.6))
		else:
			if world.track.open: # sette fasce arcobaleno, un po' piu' chiare a tratti: fanno leggere la velocita'
				for band in 7:
					var hue := Aurora.band(band / 6.0)
					quad(g, a, b, ra, rb, lerpf(-st.half + 0.5, st.half - 0.5, band / 7.0), lerpf(-st.half + 0.5, st.half - 0.5, (band + 1) / 7.0), hue if i / 4 % 2 == 0 else hue.darkened(0.14))
				edge = Aurora.hue(float(i) / st.n * 12.0, 0.38)
			else:
				quad(g, a, b, ra, rb, -st.half + 0.5, st.half - 0.5, c)
		for s: float in [-1.0, 1.0]:
			if not onto:
				var bend := false
				for q in range(-6, 7, 3):
					bend = bend or absf(st.curv[st.wrap_i(i + q)]) > KERB
				bend = bend and not world.track.open # sulla pista sospesa il bordo e' sempre una riga di luce: segna il vuoto
				if bend: # cordolo vero, a dorso arrotondato: solo in curva, dove serve a leggere il bordo
					var kc := (Color("d8433b") if edge.s < 0.15 else edge) if i % 2 == 0 else Color("f6f3ec")
					var rail := [Vector2(-0.55, 0.0), Vector2(-0.36, 0.07), Vector2(-0.02, 0.08), Vector2(0.14, 0.0)]
					for q in 3:
						var r0: Vector2 = rail[q]; var r1: Vector2 = rail[q + 1]
						tri4(g, a + ra * s * (st.half + r0.x) + Vector3.UP * r0.y, a + ra * s * (st.half + r1.x) + Vector3.UP * r1.y, b + rb * s * (st.half + r1.x) + Vector3.UP * r1.y, b + rb * s * (st.half + r0.x) + Vector3.UP * r0.y, kc)
				else:
					quad(g, a, b, ra, rb, s * (st.half - 0.5), s * (st.half - (0.0 if world.track.open else 0.18)), edge)
				if not world.track.open:
					quad(g, a, b, ra, rb, s * (st.half - (0.55 if bend else 0.18)), s * st.half, c)
				quad(g, a, b, ra, rb, s * st.half, s * (st.limit + (0.0 if world.track.open else WALL)), side)
			var pa := a + ra * s * (st.limit + WALL)
			var pb := b + rb * s * (st.limit + WALL)
			var open := not world.track.walled(index - 1, i, s)
			if world.track.open: # niente muretti: solo lo spessore del nastro
				tri4(g, a + ra * s * st.limit, b + rb * s * st.limit, b + rb * s * st.limit * 0.9 - Vector3(0, 0.9, 0), a + ra * s * st.limit * 0.9 - Vector3(0, 0.9, 0), edge.darkened(0.35))
				continue
			if not open:
				var up := Vector3(0, 0.5 if onto else 0.9, 0)
				var wc := edge if onto or i / 3 % 2 == 0 else Color("f4f4f4")
				if onto:
					tri4(g, pa, pb, pb + up, pa + up, wc)
				else: # barriera con piede inclinato, cima e retro
					var rail := [Vector2(0, 0), Vector2(0.1, 0.3), Vector2(0.14, 0.86), Vector2(0.2, 0.92), Vector2(0.3, 0.92), Vector2(0.34, -0.1)]
					for q in 5:
						var r0: Vector2 = rail[q]; var r1: Vector2 = rail[q + 1]
						tri4(g, pa + ra * s * r0.x + Vector3.UP * r0.y, pb + rb * s * r0.x + Vector3.UP * r0.y, pb + rb * s * r1.x + Vector3.UP * r1.y, pa + ra * s * r1.x + Vector3.UP * r1.y, neon if q in [2, 3] and neon.a < 1.0 else (wc.darkened(0.2) if q == 0 else wc))
			if deck:
				var under := Vector3(0, -1.3, 0)
				tri4(g, pa, pb, pb + under, pa + under, side.darkened(0.28))
				tri4(g, pa + Vector3(0, 0.15, 0), pb + Vector3(0, 0.15, 0), pb + Vector3(0, 0.43, 0), pa + Vector3(0, 0.43, 0), edge)
			elif not (onto and open):
				tri4(g, pa, pb, Vector3(pb.x, floor_y, pb.z) + st.right[j] * s * 3.0, Vector3(pa.x, floor_y, pa.z) + st.right[i] * s * 3.0, side.darkened(0.15))
		if onto == null and i % 6 < 3:
			quad(g, a + Vector3(0, 0.02, 0), b + Vector3(0, 0.02, 0), ra, rb, -0.12, 0.12, Color(1, 1, 1))
	if not segment.is_empty(): bridge_decks.append(segment)
	if not piers.idx.is_empty():
		var supports := piers.node(Materia.scene())
		supports.name = "ViaductSupports"
		add_child(supports)
	_commit(g)

func _patch(s: float, l: float, lat: float, half: float, c: Color, cells: int) -> void:
	var g := MeshKit.new()
	var t := world.track
	var lift := Vector3(0, 0.05, 0)
	for k in cells:
		var s0 := s + l * k / cells
		var s1 := s + l * (k + 0.999) / cells
		tri4(g, t.point(s0, lat - half) + lift, t.point(s0, lat + half) + lift, t.point(s1, lat + half) + lift, t.point(s1, lat - half) + lift, c if k % 2 == 0 else c.lightened(0.4))
	_commit(g)

func _commit(g: MeshKit) -> void:
	if not g.idx.is_empty():
		add_child(g.node(road_mat))

static func quad(g: MeshKit, a: Vector3, b: Vector3, ra: Vector3, rb: Vector3, l0: float, l1: float, c: Color) -> void:
	tri4(g, a + ra * minf(l0, l1), a + ra * maxf(l0, l1), b + rb * maxf(l0, l1), b + rb * minf(l0, l1), c)

static func tri4(g: MeshKit, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	g.plate(a, d, c, b, col)

func _near_road(p: Vector3, d: float) -> bool:
	for st: TrackPath.Strip in [world.track.main] + world.track.branches:
		for q in st.pts:
			if Vector2(p.x - q.x, p.z - q.z).length() < d:
				return true
	return false

func update_items(list: Array, time: float, dt := 0.016) -> void:
	for i in boxes.size():
		ItemArt.update_box(boxes[i], world.items.boxes[i].pos, world.items.boxes[i].wait <= 0.0, time, i)
	var used := {}
	for t: Dictionary in list:
		var id: String = Catalog.items[t.kind].id
		if not things.has(t.kind):
			things[t.kind] = []
		var pool: Array = things[t.kind]
		var n: int = used.get(t.kind, 0)
		if n >= pool.size():
			pool.append(ItemArt.thing(id))
			add_child(pool[-1])
		var node: Node3D = pool[n]
		var same: bool = node.visible and node.get_meta("id", -1) == t.id
		if not same: # un modello riusato riparte dritto
			node.rotation = Vector3.ZERO
			node.position = t.pos
			node.set_meta("id", t.id)
		node.visible = true
		var goal: Vector3 = t.pos
		var old := node.position
		node.position = old.lerp(goal, 1.0 - exp(-45.0 * dt)) if same and old.distance_to(goal) < 4.0 else goal
		ItemArt.animate(node, id, t, node.position - old, time)
		used[t.kind] = n + 1
	for k: int in things:
		for i in range(used.get(k, 0), things[k].size()):
			things[k][i].visible = false

var lights: Array[StandardMaterial3D] = []

## Semaforo appeso al portale, rivolto verso la griglia: tre lampade rosse una alla volta, poi verdi.
func _lights(o: Vector3, r: Vector3, f: Vector3) -> void:
	var k := MeshKit.new()
	var face := Basis(r, Vector3.UP, -f)
	k.blob(o + Vector3(0, 4.75, 0), Vector3(4.6, 1.5, 0.7), Color("1c1a28"), 0.3, face, 20, 10)
	for x: float in [-1.6, 1.6]:
		k.tube(o + r * x + Vector3(0, 5.3, 0), o + r * x + Vector3(0, 5.7, 0), 0.08, 0.08, Color("8a8a96"), 8)
	add_child(k.node(Materia.scene()))
	for i in 3:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color("3a2430")
		lights.append(m)
		add_child(MeshKit.new().blob(o + r * (i - 1) * 1.35 + Vector3(0, 4.75, 0) - f * 0.36, Vector3(1.02, 1.02, 0.4), Color.WHITE, 1.0, face, 18, 12).node(m))

## Quante lampade sono accese: 1, 2, 3 rosse prima del via, poi 4 = tutte verdi. 0 = spente.
static func lit(time: float) -> int:
	if time >= 0.0:
		return 4
	return clampi(4 - int(ceilf(-time)), 0, 3)

func update(time: float) -> void:
	var now := lit(time)
	for i in lights.size():
		lights[i].albedo_color = Color(0.25, 1.9, 0.6) if now == 4 else (Color(2.0, 0.22, 0.16) if i < now else Color("3a2430"))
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
		k.tube(Vector3(p.x, p.y - 2.0 if t.open else floor_y, p.z), p + Vector3(0, 7.4, 0), 0.42, 0.34, Color("d8dce6"), 10)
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
	add_child(k.node(Materia.scene()))
	_lights(o, r, f)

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
		var p := t.main.side(i, s * (t.main.limit + 1.4))
		var busy := false
		for br in t.branches.size():
			busy = busy or grid.near(br + 1, p, grid.strips[br + 1].limit + 2.0, -3.0, 3.0)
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
		add_child(k.node(Materia.scene()))
		add_child(g.node(MeshKit.glow()))

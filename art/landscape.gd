class_name Landscape
extends Node3D
## Riempie i lati della pista con gli elementi di data/landscapes.json (4 zone per pista, 3 distanze). Controlla che nulla finisca sulla strada e fonde tutto in pochi blocchi per zona: ogni blocco e' una sola chiamata di disegno.

const CELL := 125.0 ## lato dei blocchi con gli elementi grandi: piu' sono larghi, meno la semplificazione da lontano serve, perche' conta il punto piu' vicino
const CELLS := {"piccoli": 100.0, "lucine": 110.0, "bordo": 110.0, "luci": 220.0} ## lato dei blocchi leggeri: qui pesa di piu' il numero dei blocchi che i triangoli
const SMALL := 8.0 ## sotto questa misura un elemento e' "piccolo"
const SMALL_RANGE := 340.0 ## oltre, un elemento piccolo e' di pochi pixel: non si disegna
const CLEARANCE := 3.2
const EDGE_STEP := 15.0 ## metri fra un arredo e il seguente accanto al muretto
const EDGE_RANGE := 170.0
var placements: Array[Dictionary] = []
var models := {}
static var _models := {} ## gia' costruiti: l'anteprima del menu e la gara usano gli stessi
var blocks := {}
var spots := PackedVector3Array() ## x, z e raggio di ogni elemento gia' messo
var grid: RoadGrid
var track: TrackPath
var floor_y := 0.0
var quality := 1
var rng := RandomNumberGenerator.new()
var districts: Array
var scenery_color: Color
var total_triangles := 0
var used_kinds := {}
var relief := CourseRelief.new()
var harbor: Harbor ## solo nelle piste con "mare"

func build(t: TrackPath, y: float, q: int, g: RoadGrid = null) -> void:
	track = t
	grid = g if g else RoadGrid.new(t)
	floor_y = y
	quality = clampi(q, 0, 2)
	rng.seed = hash(str(track.data.id))
	scenery_color = Color(track.data.look.suolo)
	var profiles: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/landscapes.json"))
	var place: String = track.data.get("paesaggio", track.data.id)
	if not profiles.has(place):
		return
	districts = profiles[place].districts
	var marks: Array = profiles[place].get("simboli", []) if place == track.data.id else [] # i monumenti hanno un posto preciso lungo la loro pista
	if track.data.get("contrario", false):
		districts = districts.duplicate()
		districts.reverse()
		marks = marks.map(func(m: Dictionary) -> Dictionary:
			var o := m.duplicate()
			o.at = fposmod(1.0 - float(m.at), 1.0)
			o.lato = -float(m.lato)
			return o)
	if track.open: # nel vuoto: isole e luci le mette Aurora
		var sky := Aurora.build(track, floor_y, quality)
		add_child(sky)
		set_meta("decorations", sky.get_child_count())
		return
	if track.data.id == "scogliera_azzurra":
		_island()
	if not track.data.get("mare", {}).is_empty():
		harbor = Harbor.new(track, floor_y)
		var area := Rect2(Harbor.flat(track.main.pts[0]), Vector2.ZERO)
		for p in track.main.pts:
			area = area.expand(Harbor.flat(p))
		add_child(harbor.node(area, scenery_color))
		relief.harbor = harbor
	relief.build(track, floor_y, scenery_color)
	if relief.mesh.get_surface_count() > 0:
		var relief_node := MeshInstance3D.new()
		relief_node.name = "CourseRelief"
		relief_node.mesh = relief.mesh
		relief_node.material_override = Materia.terrain(scenery_color, track.data.look.scenario, true)
		relief_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(relief_node)
	_landmarks(marks)
	if track.data.get("centro", "") != "":
		_centre(track.data.centro)
	for layer: String in ["far", "mid", "near"]:
		var spacing := 67.0 if layer == "far" else (24.0 if layer == "mid" else 10.0)
		if layer != "near": spacing /= float(profiles[place].get("densita", 1.0))
		if quality == 0: spacing *= 1.5
		elif quality == 2: spacing *= 0.86
		var count := maxi(1, int(ceil(track.length / spacing)))
		for j in count:
			var u := (float(j) + 0.4) / count
			var i := track.main.wrap_i(int(u * track.main.n))
			var district: Dictionary = districts[mini(int(u * districts.size()), districts.size() - 1)]
			var choices: Array = district[layer]
			for side: float in [-1.0, 1.0]:
				var kind: String = choices[(j + int(side > 0) + rng.randi_range(0, choices.size() - 1)) % choices.size()]
				var variant := rng.randi_range(0, 1 if quality == 0 else 2)
				var scale := rng.randf_range(0.82, 1.17)
				if layer == "far": scale *= rng.randf_range(1.0, 1.35)
				var model: Dictionary = _model(kind, variant)
				var radius: float = model.radius * scale + 1.6
				var distance := track.main.limit + radius + CLEARANCE
				distance += (1.0 if layer == "near" else (20.0 if layer == "mid" else 57.0))
				distance += rng.randf_range(0.0, 5.0 if layer == "near" else (10.0 if layer == "mid" else 25.0))
				for attempt in 4:
					var anchor := track.main.pts[i]
					var candidate := anchor + track.main.right[i] * side * (distance + attempt * 11.0) + track.main.tan[i] * rng.randf_range(-6.0, 6.0)
					if harbor:
						var where := harbor.side(Harbor.flat(candidate), radius)
						if where == 1:
							_yacht(candidate, district.name)
							break
						elif where == -1:
							continue
					if not clear_of_path(candidate, radius) or not _free(candidate, radius):
						continue
					var terrain := relief.footprint(Vector2(candidate.x, candidate.z), radius - 1.6)
					candidate.y = terrain.y + 0.04
					var platform_bottom := terrain.x
					var raise := candidate.y - platform_bottom
					var toward := anchor - candidate
					var yaw := atan2(toward.x, toward.z) + rng.randf_range(-0.2, 0.2)
					var tr := Transform3D(Basis(Vector3.UP, yaw).scaled_local(Vector3.ONE * scale), candidate)
					_place({ "kind": kind, "zone": district.name, "layer": layer, "p": candidate, "radius": radius })
					used_kinds[kind] = true
					_queue(model, tr)
					if raise > 0.35 or track.data.id == "scogliera_azzurra":
						_terrace(candidate, raise, radius - 1.2, platform_bottom)
					break
	_edges()
	_flush()
	add_child(Prato.build(self))
	set_meta("decorations", placements.size())
	set_meta("triangles", total_triangles)

## Edifici unici, messi prima di tutto il resto: {kind, at, lato, distanza}.
func _landmarks(list: Array) -> void:
	for d: Dictionary in list:
		var model := _model(d.kind, 0)
		var r: float = model.radius
		var i := track.main.wrap_i(int(float(d.at) * track.main.n))
		var p: Vector3 = track.main.pts[i] + track.main.right[i] * float(d.lato) * (track.main.limit + r + CLEARANCE + 2.0 + float(d.distanza))
		if not clear_of_path(p, model.radius) or (harbor and harbor.side(Harbor.flat(p), model.radius) != 0):
			push_warning("Simbolo %s fuori posto a %.2f" % [d.kind, d.at])
			continue
		var ground := relief.footprint(Vector2(p.x, p.z), model.radius)
		var toward := track.main.pts[i] - p
		p.y = ground.y + 0.04
		_place({"kind": d.kind, "zone": "", "layer": "mid", "p": p, "radius": model.radius})
		used_kinds[d.kind] = true
		var tr := Transform3D(Basis(Vector3.UP, atan2(toward.x, toward.z)), p)
		_queue(model, tr)
		if ground.y - ground.x > 0.35:
			_terrace(p, ground.y - ground.x, model.radius, ground.x)

## L'isola in mezzo a un'arena.
func _centre(kind: String) -> void:
	var p := Vector3.ZERO
	for q in track.main.pts:
		p += q / track.main.n
	var model := _model(kind, 0)
	p.y = relief.footprint(Vector2(p.x, p.z), model.radius).y + 0.04
	_place({"kind": kind, "zone": "", "layer": "mid", "p": p, "radius": model.radius})
	used_kinds[kind] = true
	_queue(model, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 1.6), p))

## Staccionate, stendardi, aiuole e massi in fila appena dietro il muretto, dove il terreno e' alla quota della strada. Non davanti alle uscite, ai ponti, alle gallerie e alle frecce delle curve.
func _edges() -> void:
	if quality == 0:
		return
	var dice := RandomNumberGenerator.new() # a parte: il resto del paesaggio non cambia se cambiano gli arredi
	dice.seed = hash(str(track.data.id)) + 5
	var st := track.main
	var step := EDGE_STEP * (0.8 if quality == 2 else 1.0)
	var count := int(track.length / step)
	for j in count:
		var u := (j + 0.5) / count
		var list: Array = districts[mini(int(u * districts.size()), districts.size() - 1)].get("edge", [])
		if list.is_empty() or Prato._tunnel(track, u):
			continue
		for side: float in [-1.0, 1.0]:
			var kind: String = list[dice.randi_range(0, list.size() - 1)]
			var v := dice.randi_range(0, 2)
			var i := st.wrap_i(int(u * st.n) + dice.randi_range(-2, 2))
			if dice.randf() < 0.18: continue # qualche vuoto: una fila perfetta sembrerebbe finta
			var ends := _edge_ends(i, side)
			if ends.is_empty(): continue
			var z := -st.right[i] * side
			var x := (ends[1] - ends[0]).normalized()
			var t := Transform3D(Basis(x, z.cross(x).normalized(), z).orthonormalized(), (ends[0] + ends[1]) * 0.5)
			if t.basis.determinant() < 0.0: continue
			var model := _model(kind, v)
			used_kinds[kind] = true
			_append("bordo", model.body, t)
			if not model.light.idx.is_empty(): _append("lucine", model.light, t)

## I due capi di un arredo, gia' alla quota del terreno; vuoto se li' non ci sta.
func _edge_ends(i: int, side: float) -> Array[Vector3]:
	var st := track.main
	var out: Array[Vector3] = []
	for r in track.ramps:
		if r.stunt and absf(wrapf(i * st.step - float(r.s) + 6.0, -track.length * 0.5, track.length * 0.5)) < 17.0: return out
	var d := st.limit + TrackView.WALL + 1.75
	for along: float in [-3.8, 0.0, 3.8]:
		var at := st.wrap_i(i + int(roundf(along / st.step)))
		if absf(st.curv[at]) > 1.0 / 45.0 or not track.walled(-1, at, side): return []
		var p := st.pts[i] + st.right[i] * side * d + st.tan[i] * along
		var flat := Vector2(p.x, p.z)
		if harbor and harbor.side(flat, 1.2) != 0: return []
		for g in grid.strips.size():
			if grid.near(g, p, grid.strips[g].limit + 1.5): return []
		for q in spots:
			if Vector2(q.x, q.y).distance_squared_to(flat) < pow(q.z + 0.5, 2.0): return []
		var road := st.pts[at].y
		p.y = maxf(relief.height_at(flat), lerpf(road, floor_y, clampf(1.75 / 3.0, 0.0, 1.0)))
		if road - p.y > 1.3 or p.y - road > 1.5: return []
		if along != 0.0: out.append(p - Vector3(0, 0.08, 0))
	# con x lungo la strada e z verso la strada la terna deve restare destrorsa
	if side > 0.0: out.reverse()
	return out

func _yacht(p: Vector3, zone: String) -> void:
	var model := _model("yacht", rng.randi_range(0, 2))
	var radius: float = model.radius + 1.0
	p.y = floor_y - Harbor.DEPTH
	if harbor.side(Harbor.flat(p), radius) != 1 or not _free(p, radius):
		return
	_place({"kind": "yacht", "zone": zone, "layer": "far", "p": p, "radius": radius})
	used_kinds["yacht"] = true
	_queue(model, Transform3D(Basis(Vector3.UP, rng.randf_range(-0.25, 0.25) + PI * 0.5), p))

func _model(kind: String, variant: int) -> Dictionary:
	var key := "%s_%d" % [kind, variant]
	if not _models.has(key):
		var m := LandscapeModels.make(kind, variant)
		assert(not m.body.idx.is_empty(), "Unknown model: " + kind)
		var bounds: AABB = m.body.bounds()
		m.small = bounds.size.length() < SMALL or kind in PlaceModels.EDGE
		if not m.light.idx.is_empty(): bounds = bounds.merge(m.light.bounds())
		var x := maxf(absf(bounds.position.x), absf(bounds.end.x))
		var z := maxf(absf(bounds.position.z), absf(bounds.end.z))
		m.radius = Vector2(x, z).length()
		m.body.simplify()
		if not m.light.idx.is_empty(): m.light.simplify()
		_models[key] = m
	models[key] = _models[key]
	return _models[key]

func clear_of_path(p: Vector3, r: float) -> bool:
	for i in grid.strips.size():
		var strip := grid.strips[i]
		if grid.near(i, p, strip.limit + r + CLEARANCE + strip.step * 0.6):
			return false
	return true

func _place(item: Dictionary) -> void:
	placements.append(item)
	spots.append(Vector3(item.p.x, item.p.z, float(item.radius) * 0.96))

func _free(p: Vector3, r: float) -> bool:
	for q in spots:
		var dx := q.x - p.x; var dz := q.y - p.z; var far := r + q.z
		if dx * dx + dz * dz < far * far:
			return false
	return true

func _terrace(p: Vector3, h: float, r: float, bottom: float) -> void:
	const KEY := "terrain_support"
	if not models.has(KEY):
		var m := MeshKit.new()
		m.lathe([Vector2(0, 0), Vector2(1.0, 0), Vector2(0.96, 0.35), Vector2(0.86, 0.94), Vector2(0.74, 1), Vector2(0, 1)], Materia.di(scenery_color.darkened(0.05), Materia.ground(track.data.look.scenario)), Transform3D.IDENTITY, 12)
		models[KEY] = { "body": m, "light": MeshKit.new(), "small": false }
	var depth := 3.0 if track.data.id == "scogliera_azzurra" else 0.0
	_queue(models[KEY], Transform3D(Basis.IDENTITY.scaled_local(Vector3(r, h + depth, r)), Vector3(p.x, bottom - depth, p.z)))

func _queue(model: Dictionary, t: Transform3D) -> void:
	_append("piccoli" if model.small else "grandi", model.body, t)
	if not model.light.idx.is_empty():
		_append("lucine" if model.small else "luci", model.light, t)

func _append(group: String, kit: MeshKit, t: Transform3D) -> void:
	var side: float = CELLS.get(group, CELL)
	var id := "%s_%d_%d" % [group, floori(t.origin.x / side), floori(t.origin.z / side)]
	if not blocks.has(id):
		blocks[id] = {"group": group, "kit": MeshKit.new(), "parts": []}
	blocks[id].parts.append([kit, t])
	total_triangles += kit.idx.size() / 3

## I blocchi si fondono su piu' processori insieme; la scheda grafica li riceve dopo, uno alla volta.
func _flush() -> void:
	var list := blocks.values()
	if list.is_empty():
		return
	var job := WorkerThreadPool.add_group_task(func(i: int) -> void:
		var kit: MeshKit = list[i].kit
		for part: Array in list[i].parts: kit.add(part[0], part[1]), list.size(), -1, true)
	WorkerThreadPool.wait_for_group_task_completion(job)
	for id: String in blocks:
		var b: Dictionary = blocks[id]
		var node: MeshInstance3D = b.kit.node((Materia.make(Materia.MAGMA) if track.data.look.scenario == "rocce" else MeshKit.glow()) if b.group in ["luci", "lucine"] else Materia.scene())
		node.name = id
		var shadow: bool = quality > 0 and b.group == "grandi" or quality == 2 and b.group in ["piccoli", "bordo"]
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if b.group in ["piccoli", "lucine"]:
			node.visibility_range_end = SMALL_RANGE
		elif b.group == "bordo":
			node.visibility_range_end = EDGE_RANGE
		add_child(node)
	blocks.clear()

func _island() -> void:
	var minp := Vector2(INF, INF); var maxp := Vector2(-INF, -INF)
	for strip: TrackPath.Strip in [track.main] + track.branches:
		for p in strip.pts:
			minp = minp.min(Vector2(p.x, p.z)); maxp = maxp.max(Vector2(p.x, p.z))
	var center := (minp + maxp) * 0.5
	var extent := (maxp - minp) * 0.73 + Vector2.ONE * (track.main.limit + 64.0)
	var kit := MeshKit.new()
	var rings: Array = []
	for j in 3:
		var ring: Array[Vector3] = []
		for i in 64:
			var a := TAU * i / 64
			var step: float = [1.035, 1.0, 0.965][j]
			var wave := 1.0 + 0.025 * sin(a * 7) + 0.016 * cos(a * 11)
			var pos: Vector2 = center + Vector2(cos(a), sin(a)) * extent * step * wave
			ring.append(Vector3(pos.x, floor_y + [-3.0, -0.65, 0.02][j], pos.y))
		rings.append(ring)
	for i in 64:
		var n := (i + 1) % 64
		kit.quad(rings[0][i], rings[0][n], rings[1][n], rings[1][i], Materia.di(Color("cdb88e"), Materia.SABBIA))
		kit.quad(rings[1][i], rings[1][n], rings[2][n], rings[2][i], Materia.di(Color("f2d9a0"), Materia.SABBIA))
		kit.tri(Vector3(center.x, floor_y + 0.02, center.y), rings[2][i], rings[2][n], scenery_color)
	var beach := kit.node(Materia.scene())
	beach.material_override = Materia.terrain(scenery_color, track.data.look.scenario, true)
	beach.name = "CoastalIsland"
	beach.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(beach)
	var boat_count := 5 if quality == 0 else 9
	for i in boat_count:
		var a := TAU * (float(i) + 0.4) / boat_count
		var point := center + Vector2(cos(a), sin(a)) * (extent + Vector2.ONE * (25.0 + float(i % 3) * 15.0))
		var p := Vector3(point.x, floor_y - 3.0, point.y)
		var model := _model("sailboat", i % 3)
		var radius: float = model.radius + 2.0
		if clear_of_path(p, radius):
			_place({ "kind": "sailboat", "zone": districts[i % districts.size()].name, "layer": "far", "p": p, "radius": radius })
			used_kinds["sailboat"] = true
			_queue(model, Transform3D(Basis(Vector3.UP, a + PI / 2), p))

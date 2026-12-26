class_name Landscape
extends Node3D
## Riempie i lati della pista con gli elementi di data/landscapes.json (4 zone per pista, 3 distanze). Controlla che nulla finisca sulla strada e raggruppa i modelli uguali in MultiMesh.

const CELL := 150.0
const CLEARANCE := 3.2
var placements: Array[Dictionary] = []
var models := {}
var batches := {}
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

func build(t: TrackPath, y: float, q: int) -> void:
	track = t
	floor_y = y
	quality = clampi(q, 0, 2)
	rng.seed = hash(str(track.data.id))
	scenery_color = Color(track.data.look.suolo)
	var profiles: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/landscapes.json"))
	if not profiles.has(track.data.id):
		return
	districts = profiles[track.data.id].districts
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
		relief_node.material_override = LandscapeGround.terrain(scenery_color, true)
		relief_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(relief_node)
	_landmarks(profiles[track.data.id].get("simboli", []))
	for layer: String in ["far", "mid", "near"]:
		var spacing := 67.0 if layer == "far" else (24.0 if layer == "mid" else 10.0)
		if layer != "near": spacing /= float(profiles[track.data.id].get("densita", 1.0))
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
					placements.append({ "kind": kind, "zone": district.name, "layer": layer, "p": candidate, "radius": radius })
					used_kinds[kind] = true
					_queue(model.key, model.body, MeshKit.matte(), tr)
					if model.light.get_surface_count() > 0:
						_queue(model.key + "_glow", model.light, MeshKit.glow(), tr)
					if raise > 0.35 or track.data.id == "scogliera_azzurra":
						_terrace(candidate, raise, radius - 1.2, platform_bottom)
					break
	_flush()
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
		placements.append({"kind": d.kind, "zone": "", "layer": "mid", "p": p, "radius": model.radius})
		used_kinds[d.kind] = true
		var tr := Transform3D(Basis(Vector3.UP, atan2(toward.x, toward.z)), p)
		_queue(model.key, model.body, MeshKit.matte(), tr)
		if model.light.get_surface_count() > 0:
			_queue(model.key + "_glow", model.light, MeshKit.glow(), tr)
		if ground.y - ground.x > 0.35:
			_terrace(p, ground.y - ground.x, model.radius, ground.x)

func _yacht(p: Vector3, zone: String) -> void:
	var model := _model("yacht", rng.randi_range(0, 2))
	var radius: float = model.radius + 1.0
	p.y = floor_y - Harbor.DEPTH
	if harbor.side(Harbor.flat(p), radius) != 1 or not _free(p, radius):
		return
	placements.append({"kind": "yacht", "zone": zone, "layer": "far", "p": p, "radius": radius})
	used_kinds["yacht"] = true
	_queue(model.key, model.body, MeshKit.matte(), Transform3D(Basis(Vector3.UP, rng.randf_range(-0.25, 0.25) + PI * 0.5), p))

func _model(kind: String, variant: int) -> Dictionary:
	var key := "%s_%d" % [kind, variant]
	if not models.has(key):
		var m := LandscapeModels.make(kind, variant)
		assert(m.body.get_surface_count() > 0, "Unknown model: " + kind)
		var bounds: AABB = m.body.get_aabb()
		if m.light.get_surface_count() > 0: bounds = bounds.merge(m.light.get_aabb())
		var x := maxf(absf(bounds.position.x), absf(bounds.end.x))
		var z := maxf(absf(bounds.position.z), absf(bounds.end.z))
		m.radius = Vector2(x, z).length()
		m.key = key
		models[key] = m
	return models[key]

func clear_of_path(p: Vector3, r: float) -> bool:
	for strip: TrackPath.Strip in [track.main] + track.branches:
		var min_dist := strip.limit + r + CLEARANCE + strip.step * 0.6
		var d2 := min_dist * min_dist
		for point in strip.pts:
			if Vector2(point.x - p.x, point.z - p.z).length_squared() < d2:
				return false
	return true

func _free(p: Vector3, r: float) -> bool:
	for item: Dictionary in placements:
		var other: Vector3 = item.p
		if Vector2(other.x - p.x, other.z - p.z).length_squared() < pow(r + float(item.radius) * 0.96, 2):
			return false
	return true

func _terrace(p: Vector3, h: float, r: float, bottom: float) -> void:
	const KEY := "terrain_support"
	if not models.has(KEY):
		var m := MeshKit.new()
		m.lathe([Vector2(0, 0), Vector2(1.0, 0), Vector2(0.96, 0.35), Vector2(0.86, 0.94), Vector2(0.74, 1), Vector2(0, 1)], scenery_color.darkened(0.05), Transform3D.IDENTITY, 12)
		models[KEY] = { "body": m.mesh() }
	var depth := 3.0 if track.data.id == "scogliera_azzurra" else 0.0
	var tr := Transform3D(Basis.IDENTITY.scaled_local(Vector3(r, h + depth, r)), Vector3(p.x, bottom - depth, p.z))
	_queue(KEY, models[KEY].body, MeshKit.matte(), tr)

func _queue(key: String, mesh: Mesh, material: Material, t: Transform3D) -> void:
	var cell := Vector2i(floori(t.origin.x / CELL), floori(t.origin.z / CELL))
	var id := "%s_%d_%d" % [key, cell.x, cell.y]
	if not batches.has(id):
		var arr := mesh.surface_get_arrays(0)
		batches[id] = { "mesh": mesh, "material": material, "transforms": [], "triangles": int(arr[Mesh.ARRAY_INDEX].size() / 3) }
	batches[id].transforms.append(t)
	total_triangles += int(batches[id].triangles)

func _flush() -> void:
	for key: String in batches:
		var data: Dictionary = batches[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = data.mesh
		mm.instance_count = data.transforms.size()
		for i in mm.instance_count: mm.set_instance_transform(i, data.transforms[i])
		var node := MultiMeshInstance3D.new()
		node.name = key
		node.multimesh = mm
		node.material_override = data.material
		node.set_meta("spots", data.transforms) # per tests/preview.gd
		var tiny := mm.mesh.get_aabb().size.length() < 8.0
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if quality == 0 or key.contains("_glow") or (quality == 1 and tiny) else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(node)
	batches.clear()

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
		kit.quad(rings[0][i], rings[0][n], rings[1][n], rings[1][i], Color("cdb88e"))
		kit.quad(rings[1][i], rings[1][n], rings[2][n], rings[2][i], Color("f2d9a0"))
		kit.tri(Vector3(center.x, floor_y + 0.02, center.y), rings[2][i], rings[2][n], scenery_color)
	var beach := kit.node(MeshKit.matte())
	beach.material_override = LandscapeGround.terrain(scenery_color, true)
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
			placements.append({ "kind": "sailboat", "zone": districts[i % districts.size()].name, "layer": "far", "p": p, "radius": radius })
			used_kinds["sailboat"] = true
			_queue(model.key, model.body, MeshKit.matte(), Transform3D(Basis(Vector3.UP, a + PI / 2), p))

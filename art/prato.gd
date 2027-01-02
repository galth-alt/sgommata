class_name Prato
## Erba, fiori, sassi, foglie cadute e cespi: migliaia di copie disegnate dalla scheda grafica con pochissime chiamate (MultiMesh).
## Solo decorazione: non tocca la gara. Stessa pista, stesso prato su ogni telefono.

const SPAN := 60.0 ## metri di pista per blocco
const FAR := 105.0 ## oltre, il blocco non si disegna; prima di sparire i pezzi si abbassano, cosi' non scattano

## scenario -> tipo: [quanti ogni 100 metri per lato, colori, misura minima, massima, quanto stanno a macchie 0..1]
const LOOKS := {
	"palazzi": {"erba": [246, ["a08c4a", "b79f58", "7f8a48"], 0.5, 0.95, 0.7], "fiore": [42, ["ff8a5c", "ffd166", "f7f1e3"], 0.6, 0.95, 0.8], "foglia": [105, ["d9772f", "c2552b", "e8a540"], 0.7, 1.3, 0.3], "sasso": [18, ["9a8478", "7d6a62"], 0.3, 0.9, 0.2], "alta": [180, ["b79f58", "8f9a4c", "a08c4a"], 0.75, 1.25, 0.8]},
	"scogli": {"erba": [435, ["5fae58", "7cc468", "97cf74"], 0.55, 1.15, 0.55], "fiore": [74, ["ff6f91", "ffd84d", "ffffff", "b58cff"], 0.65, 1.1, 0.85], "cespo": [7, ["4f9a5a", "69b364"], 0.7, 1.4, 0.5], "sasso": [20, ["d9c9a8", "b8a88c"], 0.3, 1.1, 0.2], "alta": [360, ["6fbb5c", "8ccf6c", "5fae58"], 0.75, 1.25, 0.8]},
	"alberi": {"erba": [250, ["2f6a44", "3f8354", "27573c"], 0.8, 1.6, 0.5], "fiore": [48, ["8dffc4", "a8ff8a", "9adfff"], 0.9, 1.5, 0.8], "foglia": [55, ["6b5a2c", "4d5a2e", "7d4a2a"], 0.7, 1.4, 0.2], "cespo": [9, ["1f4a32", "2f6a44"], 0.8, 1.6, 0.5], "sasso": [14, ["56605a", "3f4a47"], 0.4, 1.2, 0.2], "alta": [210, ["3f8354", "2f6a44", "4f9a62"], 1.0, 1.6, 0.8]},
	"pini": {"erba": [67, ["b9c6a4", "9fb29a"], 0.5, 0.9, 0.85], "sasso": [46, ["ffffff", "e3f0f8", "a9bccb"], 0.4, 1.4, 0.3], "alta": [78, ["b9c6a4", "a8b89a"], 0.75, 1.25, 0.8]},
	"rocce": {"sasso": [120, ["4a3540", "2f2028", "6a4a4e"], 0.35, 1.7, 0.35], "erba": [24, ["6b4a34", "8a5a38"], 0.5, 0.9, 0.85]},
	"canyon": {"erba": [122, ["c9a85a", "b58f48", "a8a058"], 0.55, 1.1, 0.75], "sasso": [64, ["c4683a", "a9512f", "dd8d56"], 0.35, 1.6, 0.3], "cespo": [4, ["8f8a4a", "a89a58"], 0.6, 1.1, 0.5], "alta": [138, ["c9a85a", "b5a058"], 0.75, 1.25, 0.8]},
	"fabbrica": {"sasso": [40, ["5b5869", "35333f", "7a4a3a"], 0.3, 0.9, 0.3], "erba": [64, ["5d6a52", "6f7a4c"], 0.4, 0.8, 0.85], "foglia": [36, ["28e0d0", "ffc93c", "d8d4e4"], 0.7, 1.2, 0.5], "alta": [60, ["6f7a4c", "5d6a52"], 0.75, 1.25, 0.8]},
	"rovine": {"erba": [450, ["4c8a3e", "6aa94e", "86b858"], 0.6, 1.35, 0.5], "fiore": [45, ["ff9a3c", "ff5f7e", "fff0a8"], 0.7, 1.15, 0.85], "cespo": [10, ["3f8a4a", "58a552"], 0.8, 1.6, 0.5], "sasso": [26, ["b9ae92", "8f8870"], 0.4, 1.3, 0.3], "foglia": [45, ["7a9a3c", "b58f3c"], 0.8, 1.4, 0.3], "alta": [390, ["6aa94e", "86b858", "4c8a3e"], 0.75, 1.25, 0.8]},
	"porto": {"fiore": [32, ["e2333f", "ffffff", "ffc93c"], 0.6, 0.9, 0.9], "foglia": [30, ["e2333f", "ffffff", "ffc93c"], 0.6, 1.0, 0.3], "erba": [49, ["6a9a55", "7fae60"], 0.4, 0.75, 0.9], "alta": [72, ["6a9a55", "7fae60"], 0.75, 1.25, 0.8]},
	"ardenne": {"erba": [450, ["5f9a4c", "74ad58", "4d8644"], 0.55, 1.2, 0.5], "fiore": [48, ["f2c230", "ffffff", "8fa8ff"], 0.6, 1.0, 0.85], "foglia": [66, ["c98a34", "9a5a2c"], 0.7, 1.3, 0.3], "cespo": [6, ["528c46", "6fab52"], 0.8, 1.5, 0.5], "alta": [360, ["74ad58", "5f9a4c", "8cbf62"], 0.75, 1.25, 0.8]},
	"shanghai": {"erba": [334, ["8fae58", "a4c068", "74984c"], 0.5, 1.0, 0.6], "fiore": [48, ["d8342f", "ff9fb8", "ffffff"], 0.6, 1.0, 0.85], "foglia": [135, ["ffb3c7", "ff8fae", "ffe0e8"], 0.5, 0.9, 0.25], "cespo": [6, ["6f9a48", "86ae58"], 0.7, 1.2, 0.5], "alta": [270, ["8fae58", "a4c068"], 0.75, 1.25, 0.8]},
}
const CODE := """
shader_type spatial;
render_mode cull_disabled;
uniform float lontano = 100.0;
varying vec3 col;
void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float d = distance(at, CAMERA_POSITION_WORLD);
	float grow = smoothstep(lontano, lontano * 0.66, d);
	VERTEX *= grow;
	float bend = COLOR.a; // quanto cede al vento
	float gust = sin(TIME * 1.9 + at.x * 0.21 + at.z * 0.17) * 0.6 + sin(TIME * 4.3 + at.x * 1.1) * 0.25 + 0.35;
	vec3 push = (vec4(0.9, 0.0, 0.45, 0.0) * MODEL_MATRIX).xyz;
	VERTEX += push * gust * bend * 0.16;
	NORMAL = normalize(mix((vec4(0.0, 1.0, 0.0, 0.0) * MODEL_MATRIX).xyz, NORMAL, bend > 0.0 ? 0.15 : 0.8));
	col = pow(mix(COLOR.rgb, vec3(0.98, 0.97, 0.92), UV2.x), vec3(2.2));
}
void fragment() {
	ALBEDO = col;
	ROUGHNESS = 0.9;
	if (!FRONT_FACING) NORMAL = -NORMAL;
}
"""
static var _shapes := {}
static var _mat: ShaderMaterial

## I colori delle copie moltiplicano quelli dei vertici: qui si modella in chiaro e scuro.
static func shape(kind: String) -> Mesh:
	if _shapes.has(kind):
		return _shapes[kind]
	var k := MeshKit.new()
	var white: Array[int] = [] ## vertici che restano bianchi qualunque sia il colore del ciuffo
	match kind:
		"erba":
			for i in 7:
				var a := i * 2.4
				var f := Vector3(cos(a), 0, sin(a)); var s := Vector3(-f.z, 0, f.x) * 0.05
				var o := f * (0.03 + 0.02 * (i % 3)); var h := 0.36 + 0.07 * (i % 4)
				var mid := o + f * 0.07 + Vector3(0, h * 0.55, 0); var tip := o + f * 0.24 + Vector3(0, h, 0)
				_leaf(k, [o - s, o + s, mid + s * 0.8, mid - s * 0.8, tip], [Color(0.7, 0.72, 0.68, 0.0), Color(0.95, 0.96, 0.9, 0.35), Color(1.0, 1.0, 0.92, 1.0)])
		"alta": # ciuffo alto con fiorellini bianchi in cima: a macchie forma un prato fitto accanto alla pista
			for i in 9:
				var a := i * 2.4
				var f := Vector3(cos(a), 0, sin(a)); var s := Vector3(-f.z, 0, f.x) * 0.045
				var o := f * (0.05 + 0.05 * (i % 4)); var h := 0.62 + 0.09 * (i % 4)
				var mid := o + f * 0.06 + Vector3(0, h * 0.58, 0); var tip := o + f * 0.27 + Vector3(0, h, 0)
				_leaf(k, [o - s, o + s, mid + s * 0.8, mid - s * 0.8, tip], [Color(0.55, 0.6, 0.52, 0.0), Color(0.9, 0.93, 0.85, 0.5), Color(1.0, 1.0, 0.9, 1.4)])
				if i % 3 == 0:
					var c := tip + Vector3(0, 0.03, 0)
					var b := k.p.size()
					for q: Vector3 in [Vector3(-0.05, 0, 0), Vector3(0, 0.045, -0.05), Vector3(0.05, 0, 0), Vector3(0, -0.01, 0.05)]:
						k.p.append(c + q); k.n.append(Vector3.UP); k.c.append(Color(1, 1, 1, 0.0))
					k.idx.append_array([b, b + 1, b + 2, b, b + 2, b + 3])
					white.append(b)
		"fiore":
			_leaf(k, [Vector3(-0.012, 0, 0), Vector3(0.012, 0, 0), Vector3(0.014, 0.22, 0.02), Vector3(-0.01, 0.22, 0.02), Vector3(0, 0.4, 0.03)], [Color(0.2, 0.4, 0.2, 0.0), Color(0.3, 0.55, 0.28, 0.4), Color(0.35, 0.6, 0.3, 1.0)])
			for i in 5:
				var a := TAU * i / 5
				var f := Vector3(cos(a), 0.25, sin(a)) * 0.12; var s := Vector3(-sin(a), 0, cos(a)) * 0.055
				var c := Vector3(0, 0.4, 0.03)
				_leaf(k, [c, c, c + f * 0.6 + s, c + f * 0.6 - s, c + f * 1.1], [Color(0.75, 0.75, 0.75, 1.0), Color(1, 1, 1, 1), Color(1, 1, 1, 1)])
			k.blob(Vector3(0, 0.42, 0.03), Vector3(0.07, 0.05, 0.07), Color(1.0, 0.85, 0.35, 1.0), 1.0, Basis.IDENTITY, 6, 4)
		"foglia":
			_leaf(k, [Vector3(-0.02, 0.02, -0.11), Vector3(0.02, 0.02, -0.11), Vector3(0.075, 0.05, 0.0), Vector3(-0.075, 0.035, 0.0), Vector3(0.01, 0.02, 0.12)], [Color(0.75, 0.75, 0.75, 0.0), Color(1, 1, 1, 0.0), Color(0.9, 0.9, 0.9, 0.0)])
		"sasso":
			Forme.stone(k, Vector3(0, 0.08, 0), Vector3(0.42, 0.26, 0.34), Color(0.86, 0.86, 0.86), 0.4, 6, 3, 0.2)
			Forme.stone(k, Vector3(0.27, 0.04, 0.12), Vector3(0.17, 0.12, 0.15), Color(0.8, 0.8, 0.8), 1.4, 5, 3, 0.2)
			for i in k.c.size(): k.c[i].a = 0.0
		"cespo":
			Forme.foliage(k, Vector3(0, 0.36, 0), Vector3(1.0, 0.9, 1.0), Color(0.82, 0.82, 0.82), 8, 5, 0.26)
			for i in k.c.size(): k.c[i].a = clampf(k.p[i].y * 0.25, 0.0, 0.25)
	var arrays := k._arrays()
	if not white.is_empty(): # UV2.x = 1: petalo bianco
		var uv := PackedVector2Array(); uv.resize(k.p.size())
		for b in white:
			for q in 4: uv[b + q] = Vector2.ONE
		arrays[Mesh.ARRAY_TEX_UV2] = uv
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	m.surface_set_material(0, _material())
	_shapes[kind] = m
	return m

static func _material() -> ShaderMaterial:
	if _mat == null:
		_mat = Shaders.make(CODE, Color("6fae63"))
		_mat.set_shader_parameter("lontano", FAR - 8.0)
	return _mat

## Lamina di tre triangoli: base larga, meta', punta. Colori: base, meta', punta.
static func _leaf(k: MeshKit, v: Array, col: Array) -> void:
	var b := k.p.size()
	for i in 5:
		k.p.append(v[i]); k.n.append(Vector3.UP); k.c.append(col[0] if i < 2 else (col[1] if i < 4 else col[2]))
	k.idx.append_array([b, b + 1, b + 2, b, b + 2, b + 3, b + 3, b + 2, b + 4])

static func build(land: Landscape) -> Node3D:
	var root := Node3D.new()
	root.name = "Prato"
	var t := land.track
	var look: Dictionary = LOOKS.get(t.data.look.scenario, {})
	if look.is_empty() or land.quality == 0:
		return root
	var spots := {} # casella da 16 m -> elementi vicini
	for q in land.placements:
		var r: float = q.radius
		if q.kind in ["palm", "oak", "pines", "pine_dark", "abete", "faggio", "ancient_tree", "bambu"]: r *= 0.3 # sotto la chioma l'erba cresce
		for z in range(floori((q.p.z - r) / 16.0), floori((q.p.z + r) / 16.0) + 1):
			for x in range(floori((q.p.x - r) / 16.0), floori((q.p.x + r) / 16.0) + 1):
				var key := Vector2i(x, z)
				if not spots.has(key): spots[key] = PackedVector3Array()
				spots[key].append(Vector3(q.p.x, q.p.z, r))
	var count := maxi(1, int(t.length / SPAN))
	var made: Array[Dictionary] = []
	made.resize(count)
	var job := WorkerThreadPool.add_group_task(func(i: int) -> void: made[i] = _segment(land, look, spots, i, count), count, -1, true)
	WorkerThreadPool.wait_for_group_task_completion(job)
	var total := 0
	for d in made:
		for kind: String in d.sets:
			var data: PackedFloat32Array = d.sets[kind]
			if data.is_empty(): continue
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.mesh = shape(kind)
			mm.instance_count = data.size() / 16
			mm.buffer = data
			total += mm.instance_count
			var node := MultiMeshInstance3D.new()
			node.multimesh = mm
			node.position = d.at
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.visibility_range_end = FAR + SPAN * 0.5
			node.set_meta("spots", d.box[kind]) # per tests/misure.gd
			root.add_child(node)
	root.set_meta("copie", total)
	return root

static func _segment(land: Landscape, look: Dictionary, spots: Dictionary, index: int, count: int) -> Dictionary:
	var t := land.track
	var st := t.main
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(t.data.id)) + index * 7919
	var first := index * st.n / count
	var last := (index + 1) * st.n / count
	var at := st.pts[(first + last) / 2]
	var sets := {}
	var corners := {}
	for kind: String in look:
		var rule: Array = look[kind]
		var data := PackedFloat32Array()
		var part := 1.0 if t.data.look.scenario == "alberi" or kind in ["cespo", "sasso"] else 0.72 # meno ciuffi, ma piu' grandi: si notano di piu' e pesano di meno
		var want := int(part * float(rule[0]) * 5.0 * SPAN / 100.0 * (1.0 if land.quality == 2 else 0.5))
		for n in want:
			var i := rng.randi_range(first, last - 1)
			var side := 1.0 if rng.randf() < 0.5 else -1.0
			var wall := st.limit + TrackView.WALL
			var flat := kind == "foglia" # le foglie arrivano anche dentro i bordi
			var d := rng.randf_range(st.half + 0.3, wall) if flat and rng.randf() < 0.45 else wall + 0.55 + (24.0 * pow(rng.randf(), 2.1) if kind != "alta" else 11.0 * pow(rng.randf(), 1.4))
			if kind in ["erba", "fiore", "alta"] and rng.randf() < 0.3: d = wall - 0.05 - (st.limit - st.half) * 0.95 * pow(rng.randf(), 1.6) # la banchina: ci si passa sopra
			var edge := st.side(i, side * d)
			var p := edge + st.tan[i] * rng.randf_range(-1.2, 1.2)
			if Forme.noise(Vector3(p.x, n % 3 * 0.02, p.z) * 0.11) * 0.5 + 0.5 < float(rule[4]) * rng.randf_range(0.55, 1.0):
				continue
			if d < wall:
				if _tunnel(t, float(i) / st.n) or not t.walled(-1, i, side): continue
				p.y = edge.y + 0.02
			else:
				var v := Vector2(p.x, p.z)
				if land.harbor and land.harbor.side(v, 0.6) != 0: continue
				if land.track.data.id == "scogliera_azzurra" and absf(p.y - land.floor_y) > 40.0: continue
				p.y = land.relief.height_at(v)
				if d < wall + 3.4: # scarpata fra il muretto e il terreno
					if edge.y - p.y > 5.0: continue
					p.y = maxf(p.y, lerpf(edge.y, land.floor_y, clampf((d - wall) / 3.0, 0.0, 1.0)))
				var busy := false
				for g in land.grid.strips.size():
					busy = busy or land.grid.near(g, p, land.grid.strips[g].limit + 1.9)
				for q: Vector3 in spots.get(Vector2i(floori(p.x / 16.0), floori(p.z / 16.0)), PackedVector3Array()):
					busy = busy or Vector2(p.x - q.x, p.z - q.y).length_squared() < q.z * q.z
				if busy: continue
			var size: float = rng.randf_range(rule[2], rule[3]) * (0.55 if d < wall else 1.0) * {"erba": 1.9, "fiore": 1.7, "foglia": 1.25, "alta": 1.7}.get(kind, 1.2) * (1.2 if part < 1.0 else 1.0)
			var b := Basis(Vector3.UP, rng.randf() * TAU).scaled_local(Vector3(size, size * rng.randf_range(0.85, 1.2), size))
			var o := p - at
			var c := Color(rule[1][rng.randi() % rule[1].size()])
			c = c.lightened(rng.randf() * 0.1) if rng.randf() < 0.5 else c.darkened(rng.randf() * 0.12)
			data.append_array([b.x.x, b.y.x, b.z.x, o.x, b.x.y, b.y.y, b.z.y, o.y, b.x.z, b.y.z, b.z.z, o.z, c.r, c.g, c.b, 1.0])
		sets[kind] = data
		var few: Array = []
		for q in range(0, data.size(), 16 * 9): few.append(Transform3D(Basis.IDENTITY, Vector3(data[q + 3], data[q + 7], data[q + 11])))
		corners[kind] = few
	return {"at": at, "sets": sets, "box": corners}

static func _tunnel(t: TrackPath, u: float) -> bool:
	for q: Dictionary in t.data.get("tunnel", []):
		if u > float(q.at) - 0.01 and u < float(q.to) + 0.01: return true
	return false

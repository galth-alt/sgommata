extends SceneTree
## Modelli della schermata iniziale in art/titolo/: il pianetino, i piloti e i kart gia' pronti, senza script. Si rilancia quando cambiano piloti, kart o colori.
## Servono cosi' perche' boot/ non puo' usare le classi del gioco (regola in boot/boot.gd): KartModel gira qui, la schermata carica solo il risultato.

const OUT := "res://art/titolo/"
const R := 3.0 ## raggio del pianeta; la strada gli gira attorno nel piano x = 0
const KERB := 40

var k := MeshKit.new()

func _init() -> void:
	run()

func run() -> void:
	await process_frame
	Settings.v.quality = 0
	Catalog.ensure()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for m: Array in [[MeshKit.toon(), "smalto"], [MeshKit.glow(), "luce"], [Luci.kart(), "fari"]]: # un materiale solo per tutti, in un file suo
		ResourceSaver.save(m[0], OUT + m[1] + ".res", ResourceSaver.FLAG_COMPRESS)
		(m[0] as Resource).take_over_path(OUT + m[1] + ".res")
	for ch: Dictionary in Catalog.characters:
		var m := KartModel.new()
		m.build(ch, Catalog.karts[0])
		_pilot(m, str(ch.id))
		m.free()
	for ka: Dictionary in Catalog.karts:
		var m := KartModel.new()
		m.build(Catalog.characters[0], ka)
		_kart(m, str(ka.id))
		m.free()
	_planet()
	print("titolo: %d piloti, %d kart" % [Catalog.characters.size(), Catalog.karts.size()])
	quit()

func _save(n: Node3D, id: String) -> void:
	for c in n.find_children("*", "", true, false):
		c.owner = n
	var s := PackedScene.new()
	s.pack(n)
	ResourceSaver.save(s, OUT + id + ".scn", ResourceSaver.FLAG_COMPRESS)

## Copia di un pezzo di modello: solo nodi e maglie.
func _copy(from: Node3D, skip: Array = []) -> Node3D:
	var to: Node3D
	if from is MeshInstance3D:
		to = MeshInstance3D.new()
		to.mesh = from.mesh
		to.material_override = from.material_override
		if from.material_override != MeshKit.toon() and from.material_override != Luci.kart(): # Magmo ha un fuoco tutto suo
			to.material_override = MeshKit.glow()
		to.cast_shadow = from.cast_shadow
	else:
		to = Node3D.new()
	to.transform = from.transform
	for c in from.get_children():
		if c is Node3D and not c in skip:
			to.add_child(_copy(c, skip))
	return to

func _pilot(m: KartModel, id: String) -> void:
	var out := _copy(m.driver, [m.head, m.tail])
	out.position = Vector3.ZERO
	var head := _copy(m.head)
	head.name = "Testa"
	out.add_child(head)
	if m.tail:
		var tail := _copy(m.tail)
		tail.name = "Coda"
		out.add_child(tail)
	_save(out, "pilota_" + id)
	out.free()

func _kart(m: KartModel, id: String) -> void:
	var skip: Array = [m.driver]
	skip.append_array(m.flames)
	skip.append_array(m.wheels)
	var out := _copy(m.body, skip)
	out.set_meta("sede", m.driver.position)
	for i in 4:
		var w := _copy(m.wheels[i])
		w.name = "Ruota%d" % i
		w.set_meta("r", m.wheels[i].get_meta("r"))
		w.get_child(0).name = "Gira"
		out.add_child(w)
	_save(out, "kart_" + id)
	out.free()

# ---------- pianeta ----------

## Sopra zero c'e' terra, sotto c'e' mare.
static func _land(q: Vector3) -> float:
	return sin(q.x * 5.0 + 1.1) * cos(q.y * 4.0 - 0.6) + 0.55 * sin(q.z * 6.0 + q.x * 3.0)

## Palla con il raggio che cambia punto per punto.
func _ball(radius: Callable, col: Color, seg: int, rings: int) -> void:
	var base := k.p.size()
	for r in rings + 1:
		for s in seg + 1:
			var la := -PI / 2 + PI * r / rings
			var lo := TAU * s / seg
			var q := Vector3(sin(la), cos(la) * cos(lo), cos(la) * sin(lo))
			k.p.append(q * float(radius.call(q)))
			k.n.append(q)
			k.c.append(col)
	for r in rings:
		for s in seg:
			var i := base + r * (seg + 1) + s
			k.idx.append_array([i, i + seg + 1, i + 1, i + 1, i + seg + 1, i + seg + 2])

## Fascia attorno al pianeta, larga da -half a +half.
func _band(half: float, high: float, col: Color) -> void:
	var seg := 120
	for side: Array in [[-half, half, high, high], [half, half, high, high - 0.2], [-half, -half, high - 0.2, high]]:
		var base := k.p.size()
		for s in seg + 1:
			var d := Vector3(0, cos(TAU * s / seg), sin(TAU * s / seg))
			var nn: Vector3 = d if side[2] == side[3] else Vector3(signf(side[0]), 0, 0)
			k.p.append(d * (R + side[2]) + Vector3(side[0], 0, 0))
			k.p.append(d * (R + side[3]) + Vector3(side[1], 0, 0))
			k.n.append_array([nn, nn])
			k.c.append_array([col, col])
		for s in seg:
			var i := base + s * 2
			k.idx.append_array([i, i + 1, i + 2, i + 1, i + 3, i + 2])

## Un punto del suolo: away = lontananza dalla strada (radianti, il segno dice il lato), a = angolo lungo la strada.
func _spot(away: float, a: float, high := 0.0) -> Transform3D:
	var b := Basis(Vector3.RIGHT, -a) * Basis(Vector3.BACK, -away)
	return Transform3D(b, b.y * (R + high))

func _tree(t: Transform3D, g: float, col: Color) -> void:
	k.tube(t.origin, t * (Vector3.UP * 0.32 * g), 0.05 * g, 0.045 * g, Color("8a5a34"), 7)
	for q: Vector3 in [Vector3(0, 0.45, 0), Vector3(0.12, 0.36, 0.08), Vector3(-0.12, 0.38, -0.05), Vector3(0.02, 0.6, 0.02)]:
		k.blob(t * (q * g), Vector3(0.4, 0.38, 0.4) * g, col, 1.0, t.basis, 12, 8)

func _pine(t: Transform3D, g: float) -> void:
	k.tube(t.origin, t * (Vector3.UP * 0.25 * g), 0.05 * g, 0.05 * g, Color("7a4a2a"), 7)
	for q: Array in [[0.2, 0.23], [0.38, 0.185], [0.55, 0.135]]:
		k.lathe([Vector2(0, 0), Vector2(q[1] * g, 0.02 * g), Vector2(q[1] * 0.55 * g, 0.13 * g), Vector2(0.012, 0.28 * g)], Color("2f8f62"), t * Transform3D(Basis.IDENTITY, Vector3(0, q[0] * g, 0)), 10)

func _house(t: Transform3D, wall: Color) -> void:
	var at := func(x: float, y: float, z: float) -> Vector3: return t * Vector3(x, y, z)
	k.blob(at.call(0, 0.16, 0), Vector3(0.4, 0.44, 0.36), wall, 0.12, t.basis, 16, 8)
	k.lathe([Vector2(0, 0), Vector2(0.33, 0), Vector2(0.3, 0.05), Vector2(0.04, 0.3), Vector2(0, 0.31)], Color("d2402f"), t * Transform3D(Basis.IDENTITY, Vector3(0, 0.36, 0)), 14)
	k.blob(at.call(0.11, 0.56, 0.05), Vector3(0.08, 0.2, 0.08), Color("8a5a4a"), 0.2, t.basis, 8, 5)
	for s: float in [-1.0, 1.0]: # porta e finestre su tutti e due i lati che si vedono girando
		k.blob(at.call(0.2 * s, 0.08, 0), Vector3(0.04, 0.24, 0.12), Color("5a3a2a"), 0.25, t.basis, 8, 5)
		k.blob(at.call(0.2 * s, 0.22, 0.11), Vector3(0.04, 0.1, 0.09), Color("fff3a8"), 0.25, t.basis, 8, 5)
		k.blob(at.call(0, 0.2, 0.18 * s), Vector3(0.12, 0.12, 0.04), Color("fff3a8"), 0.25, t.basis, 8, 5)

func _planet() -> void:
	var planet := Node3D.new()
	_ball(func(_q: Vector3) -> float: return R - 0.05, Color("2f9fd6"), 56, 28)
	_ball(func(q: Vector3) -> float: return minf(R + 0.02, R - 0.03 + 0.19 * _land(q)), Color("6fc24a"), 96, 48)
	_band(0.98, 0.05, Color("e9c98a"))
	_band(0.78, 0.09, Color("3c3a4c"))
	for i in KERB:
		var t := _spot(0.0, TAU * i / KERB, 0.07)
		for s: float in [-1.0, 1.0]:
			k.blob(t * Vector3(0.83 * s, 0, 0), Vector3(0.15, 0.14, 0.49), Color.WHITE if i % 2 else Color("e5283f"), 0.25, t.basis, 10, 6)
	for i in KERB / 2:
		var t := _spot(0.0, TAU * i / (KERB / 2.0) + 0.1, 0.09)
		k.blob(t.origin, Vector3(0.07, 0.025, 0.4), Color("fff6e0"), 0.3, t.basis, 8, 4)
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var taken: Array[Vector3] = []
	var volcano := _spot(0.78, 0.3, -0.2)
	taken.append(volcano.origin)
	var houses := 0
	for i in 900: # case e alberi solo dove c'e' terra e c'e' posto
		if taken.size() > 74:
			break
		var t := _spot(rng.randf_range(0.42, 1.45) * (1.0 if i % 2 else -1.0), rng.randf() * TAU, -0.03)
		var d := t.basis.y
		if _land(d) < 0.3 or absf(d.x * R) < 1.16:
			continue
		var house := houses < 13 and absf(d.x * R) < 2.0
		var room := 0.62 if house else 0.44
		if taken.any(func(q: Vector3) -> bool: return q.distance_to(t.origin) < (0.95 if q == volcano.origin else room)):
			continue
		taken.append(t.origin)
		if house:
			_house(t, [Color("ffd25e"), Color("ff8a5c"), Color("7fd0ff"), Color("f6f0e2"), Color("ff9fc0")][houses % 5])
			houses += 1
		elif rng.randf() < 0.55:
			_tree(t, rng.randf_range(0.8, 1.3), [Color("4fae3d"), Color("8fd14f"), Color("f09a3e"), Color("ff7f9e")][rng.randi() % 4])
		else:
			_pine(t, rng.randf_range(0.85, 1.4))
	k.lathe([Vector2(0.78, 0), Vector2(0.55, 0.35), Vector2(0.34, 0.75), Vector2(0.25, 1.05), Vector2(0.18, 1.08), Vector2(0.12, 0.98), Vector2(0, 0.96)], Color("7a4a3e"), volcano, 20)
	for a: float in [0.6, 2.9, 4.6]: # lava
		var d := Vector3(cos(a), 0, sin(a))
		k.tube(volcano * (d * 0.19 + Vector3.UP * 1.08), volcano * (d * 0.35 + Vector3.UP * 0.76), 0.06, 0.065, Color("ff7a1a"), 8)
		k.tube(volcano * (d * 0.35 + Vector3.UP * 0.76), volcano * (d * 0.5 + Vector3.UP * 0.46), 0.065, 0.05, Color("ff7a1a"), 8)
		k.blob(volcano * (d * 0.5 + Vector3.UP * 0.46), Vector3.ONE * 0.13, Color("ffa02e"), 1.0, volcano.basis, 8, 6)
	var ground := k.node(MeshKit.toon())
	ground.name = "Terra"
	planet.add_child(ground)
	print("pianeta: %d triangoli, %d case, %d in tutto" % [k.idx.size() / 3, houses, taken.size()])
	k = MeshKit.new()
	k.blob(volcano * (Vector3.UP * 1.04), Vector3(0.34, 0.1, 0.34), Color("ffb02e"), 1.0, volcano.basis, 12, 6)
	var fire := k.node(MeshKit.glow())
	fire.name = "Fuoco"
	ground.add_child(fire)
	for i in 4: # sbuffi: la schermata li fa salire
		k = MeshKit.new()
		for q: Vector3 in [Vector3.ZERO, Vector3(0.11, 0.05, 0.02), Vector3(-0.1, 0.03, -0.04)]:
			k.blob(q, Vector3.ONE * 0.26, Color("e9e2f2"), 1.0, Basis.IDENTITY, 10, 7)
		var puff := k.node(MeshKit.toon())
		puff.name = "Sbuffo%d" % i
		puff.transform = volcano * Transform3D(Basis.IDENTITY, Vector3.UP * 1.1)
		ground.add_child(puff)
	k = MeshKit.new()
	for i in 9:
		var t := _spot([0.62, 0.95, 1.25][i % 3] * (1.0 if i % 4 else -1.0), TAU * i / 9.0 + 0.3, 1.05 + 0.15 * (i % 2))
		for q: Array in [[Vector3.ZERO, 0.48], [Vector3(0, -0.02, 0.28), 0.36], [Vector3(0, -0.03, -0.27), 0.34], [Vector3(0.05, 0.1, 0.1), 0.38]]:
			k.blob(t * (q[0] as Vector3), Vector3(q[1], q[1] * 0.75, q[1]), Color.WHITE, 1.0, t.basis, 12, 8)
	var clouds := k.node(MeshKit.toon())
	clouds.name = "Nuvole"
	planet.add_child(clouds)
	_save(planet, "pianeta")
	planet.free()

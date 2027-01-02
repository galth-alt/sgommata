extends SceneTree
## Cio' che si vede in gara: guardare dietro, panna sulla visuale, avvisi, trasformazioni. Nulla di questo deve cambiare la simulazione. Uso: -s tests/test_view.gd

var bad := 0

func check(ok: bool, what: String) -> void:
	bad += int(not ok)
	print(("  ok   " if ok else "  FALLITA  ") + what)

func _init() -> void:
	run()

func finger(i: int, p: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i; e.position = p; e.pressed = down
	root.push_input(e, true)

func race(track: int, rivals := 7) -> Race:
	var r := Race.new()
	root.add_child(r)
	r.set_physics_process(false)
	r.set_process(false)
	r.start({"track": track, "character": 8, "kart": 0, "cc": "150"}, rivals)
	return r

## Un passo di gara con i bot, piu' il disegno.
func step(r: Race) -> void:
	var ins := []
	for i in r.world.karts.size():
		ins.append(r.drivers[i].think(r.world.karts[i], r.world))
	r.world.step(ins)
	r.effects.play(r.me().events)
	for v in r.views:
		v.push()
	r._process(1.0 / 60.0)

func run() -> void:
	await process_frame
	Catalog.ensure()
	root.size = Vector2i(2340, 1080)
	test_splat()
	await test_button()
	await test_camera()
	await test_same()
	await test_powers()
	await test_tags()
	print("PROVE FALLITE: %d" % bad)
	quit(bad)

## Archi attorno al kart: uno per chi e' dietro o di fianco, dalla parte giusta; chi e' davanti o lontano no; mai sotto i pulsanti.
func test_tags() -> void:
	print("== archi dei rivali")
	for wide: Vector2i in [Vector2i(2340, 1080), Vector2i(1920, 1080)]:
		root.size = wide
		await process_frame
		var r := race(0, 4)
		r.world.time = 10.0
		var t: RivalTags = r.gui.tags
		var put := func(i: int, s: float, lat: float) -> void:
			r.world.karts[i].place(s, lat)
			r.world.karts[i].progress = s
			r.views[i].push(); r.views[i].push()
			r.views[i].draw_at(1.0)
		var others: Array = range(r.world.karts.size()).filter(func(i: int) -> bool: return i != r.mine)
		put.call(r.mine, 60.0, 0.0)
		put.call(others[0], 50.0, 2.0) # dietro a destra
		put.call(others[1], 59.5, -2.5) # di fianco a sinistra
		put.call(others[2], 72.0, 0.0) # davanti
		put.call(others[3], 20.0, 0.0) # lontano
		r.cam_yaw = r.me().yaw
		r._process(1.0 / 60.0) # mette la telecamera dietro al kart
		for q in 60: t.tick(1.0 / 60.0)
		var ids := t.tags.keys()
		ids.sort()
		var want: Array = [others[0], others[1]]
		want.sort()
		check(ids == want, "%d x %d: solo chi e' dietro e di fianco" % [wide.x, wide.y])
		var back: Dictionary = t.tags[others[0]]
		var beside: Dictionary = t.tags[others[1]]
		check(back.turn > 0.05 and back.turn < 0.5 and beside.turn < -1.1 and beside.turn > -1.9 and beside.near > back.near, "dalla parte giusta, e chi affianca e' piu' acceso: %.2f e %.2f" % [back.turn, beside.turn])
		var me := t.ground(0.0, 0.0)
		var b := t.ground(back.turn, t.RING)
		var l := t.ground(beside.turn, t.RING)
		check(b.y > me.y and b.x > me.x and l.x < me.x - 60.0 and absf(me.x - t.size.x * 0.5) < 40.0, "sullo schermo: dietro sta sotto, a sinistra sta a sinistra")
		var spots := [] # i comandi dei tre stili
		for st: String in HudLayout.STYLES:
			Settings.v.hud = st
			spots.append_array(r.touch.buttons().values())
			for d: float in [-1.0, 1.0]: spots.append([r.touch.arrow(d), r.touch.arrow_size()])
		Settings.v.hud = "fascia"
		var free := true
		for q in 64:
			for near: float in [0.0, 1.0]:
				for p in t.shape({"turn": q * TAU / 64.0, "near": near}):
					free = free and p.is_finite() and p.y < t.size.y
					for c: Array in spots:
						free = free and p.distance_to(c[0]) > c[1]
		check(free, "mai sopra i pulsanti ne' fuori dallo schermo")
		for i: int in others: put.call(i, 50.0, 1.0)
		for q in 30: t.tick(1.0 / 60.0)
		var drawn := [0]
		t.draw.connect(func() -> void: drawn[0] += 1)
		await process_frame # il disegno vero: un errore qui si vede nel registro
		await process_frame
		check(drawn[0] > 0, "disegnati")
		check(t.tags.size() == t.MOST, "circondati: al massimo %d archi" % t.MOST)
		for i: int in others: put.call(i, 300.0, 0.0)
		for q in 30: t.tick(1.0 / 60.0)
		check(t.tags.is_empty(), "se non c'e' nessuno spariscono")
		r.queue_free()
		await process_frame

func test_splat() -> void:
	print("== panna sulla visuale")
	var rng := RandomNumberGenerator.new()
	for area: Vector2 in [Vector2(1600, 720), Vector2(1600, 1000), Vector2(1733, 720)]:
		var lo := 1.0
		var hi := 0.0
		var most := 0
		var half := 0.0
		for q in 40:
			rng.seed = q
			var l := SplatView.layout(area, 5.0, rng)
			most = maxi(most, l.size())
			var c := _covered(l, area)
			lo = minf(lo, c); hi = maxf(hi, c)
			half = maxf(half, _covered(l.filter(func(s: Dictionary) -> bool: return s.gone < 1.0), area))
		check(lo > 0.8 and hi < 0.98, "area %s: copre dal %.0f%% al %.0f%% dello schermo, con %d chiazze al massimo" % [area, lo * 100, hi * 100, most])
		check(half < 0.6, "a un secondo dalla fine la strada si rivede: coperto al massimo il %.0f%%" % (half * 100))

## Parte coperta, misurata su punti e chiazze veri (con il loro contorno irregolare).
func _covered(l: Array, area: Vector2) -> float:
	var n := 0
	for y in 18:
		for x in 40:
			var c := Vector2(x + 0.5, y + 0.5) / Vector2(40, 18) * area
			n += int(l.any(func(s: Dictionary) -> bool: return Geometry2D.is_point_in_polygon((c - s.p) / s.r, s.shape)))
	return n / 720.0

func test_button() -> void:
	print("== pulsante per guardare dietro")
	Settings.v.auto_gas = false
	Settings.v.gyro = false
	Settings.v.steer_mode = 0
	var r := race(0, 0)
	r.set_physics_process(true)
	r.set_process(true)
	r.world.tick = 170
	for q in 20: await physics_frame
	await process_frame
	var b := r.touch.buttons()
	finger(0, b.gas[0], true)
	finger(1, Vector2(200, 600), true)
	var d := InputEventScreenDrag.new()
	d.index = 1; d.position = Vector2(300, 600)
	root.push_input(d, true)
	for q in 60: await physics_frame
	finger(2, b.look[0], true)
	finger(3, b.drift[0], true)
	for q in 3: await physics_frame
	await process_frame
	var ahead := -r.cam.global_transform.basis.z
	var i := r.touch.inp
	check(r.touch.looking() and ahead.dot(KartSim.dir(r.me().vyaw)) < -0.7, "premuto: la telecamera guarda indietro")
	check(i.gas and i.drift and i.steer > 0.1, "insieme a gas, sterzo e drift (quattro dita)")
	r.me().item = 0; r.me().item_n = 1
	finger(4, b.item[0], true)
	for q in 3: await physics_frame
	check(r.me().item == -1 and r.touch.looking(), "e insieme all'oggetto")
	finger(2, b.look[0], false)
	await process_frame
	await process_frame
	ahead = -r.cam.global_transform.basis.z
	check(not r.touch.looking() and ahead.dot(KartSim.dir(r.me().vyaw)) > 0.7, "lasciato: si torna subito a guardare avanti")
	finger(2, b.look[0], true)
	r.toggle_pause()
	r.toggle_pause()
	check(not r.touch.looking(), "la pausa lo rilascia")
	for q in 5: finger(q, Vector2.ZERO, false)
	r.queue_free()
	await process_frame

func test_camera() -> void:
	print("== telecamera all'indietro: due minuti di gara per pista con oggetti, un fotogramma ogni quarto di secondo")
	for t in Catalog.tracks.size():
		var r := race(t)
		r.touch.held[9] = "look"
		var track := r.world.track
		var eye := TrackPath.Loc.new()
		var out := 0
		var low := INF
		var near := INF
		var wrong := 0
		var shots := 0
		while r.world.time < 60.0:
			step(r)
			if r.world.tick % 15 or r.world.time < 0.0 or r.views[r.mine].falling():
				continue
			shots += 1
			var k := r.me()
			var c := r.cam.position
			eye.branch = k.loc.branch
			eye.main_i = k.loc.main_i
			track.locate(eye, c)
			out += int(not track.open and absf(eye.lat) > eye.limit + 0.4)
			low = minf(low, c.y - eye.h)
			near = minf(near, c.distance_to(k.pos + Vector3(0, 0.8, 0)))
			wrong += int((-r.cam.global_transform.basis.z).dot(KartSim.dir(r.cam_yaw)) > -0.7)
		check(out == 0 and wrong == 0 and low > 1.0 and near > 2.0, "%-18s %d fotogrammi: mai oltre i muri, almeno %.1f m sopra la strada e a %.1f m dal kart" % [track.data.id, shots, low, near])
		r.queue_free()
		await process_frame

## La stessa gara guardando sempre avanti e sempre dietro deve finire identica.
func test_same() -> void:
	print("== solo visuale")
	var marks := []
	for look in [false, true]:
		var r := race(3)
		r.world.items.rng.seed = 7
		if look:
			r.touch.held[9] = "look"
		for q in 60 * 25:
			step(r)
		marks.append(hash(r.world.karts.map(func(k: KartSim) -> Array: return k.snapshot())))
		r.queue_free()
		await process_frame
	check(marks[0] == marks[1], "guardare dietro non cambia la gara")

func test_powers() -> void:
	print("== effetti addosso al kart e avvisi")
	var r := race(0, 2)
	for b: Dictionary in r.world.items.boxes: # nessun oggetto a caso durante la prova
		b.wait = 1e6
	while r.world.time < 6.0:
		step(r)
	var k := r.me()
	var v := r.views[r.mine]
	var boxes: Array = r.find_children("*", "HitboxView", false, false)
	check(boxes.size() == 1 and not boxes[0].visible, "vista delle hitbox: solo nelle build di sviluppo, spenta finche' non si chiede")
	boxes[0].draw()
	check(boxes[0].lines.get_surface_count() == 1, "e quando si accende disegna")
	boxes[0].lines.clear_surfaces()
	var part := func(id: String) -> bool: return v.powers.parts.has(id) and v.powers.parts[id].visible
	k.shield = 3.0
	step(r)
	check(part.call("bolla"), "Bolla visibile")
	k.shield = 0.0
	k.ride(2.0)
	step(r)
	check(part.call("bottiglia") and not part.call("bolla") and v.close.body.get_children().filter(func(n: Node3D) -> bool: return n.visible).size() == 1, "Gazzosa: al posto del kart c'e' la bottiglia con il pilota")
	while k.rocket > 0.0:
		step(r)
	step(r)
	check(not part.call("bottiglia") and v.close.wheels[0].visible, "alla fine torna il kart")
	k.shine(4.0)
	step(r)
	check(part.call("sfera") and v.close.find_children("*", "MeshInstance3D", true, false)[0].material_overlay != null and r.sound._aura == "disco", "Discosfera: luci sul kart e musica")
	var blink := {}
	while k.star > 0.0:
		step(r)
		if k.star < float(Catalog.phys.star_warn) and k.star > 0.0:
			blink[part.call("sfera")] = true
	step(r)
	check(blink.size() == 2 and not part.call("sfera") and r.sound._aura == "", "lampeggia prima di finire, poi tutto si spegne")
	k.pie(5.0)
	step(r)
	check(part.call("panna") and r.splat.spots.size() >= 3 and r.splat.get_index() < r.gui.get_index() and r.splat.get_index() < r.touch.get_index(), "Torta: %d chiazze, sotto a comandi e informazioni" % r.splat.spots.size())
	while k.cream > 0.0:
		step(r)
	step(r)
	check(r.splat.spots.is_empty() and not part.call("panna"), "poi la visuale torna pulita")
	for q in r.world.karts.size():
		r.world.karts[q].item = -1
	k.progress += 5.0
	r.world._rank()
	var chaser := (r.mine + 1) % 3
	r.world.karts[chaser].item = 8
	r.world.karts[chaser].item_n = 1
	k.progress = r.world.karts[r.world.order[0]].progress + 0.5
	r.world._rank()
	r.world.items.use(chaser, false)
	var warned := false
	var nodes := 0
	for q in 60 * 12:
		step(r)
		warned = warned or not r.gui.threat.is_empty()
		nodes = maxi(nodes, r.world.items.things.size())
		if r.world.items.things.is_empty():
			break
	step(r)
	check(nodes == 1 and warned and r.gui.threat.is_empty(), "Girandola: il bersaglio vede l'avviso, che poi sparisce")
	r.queue_free()
	await process_frame

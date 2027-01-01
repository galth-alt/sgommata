extends SceneTree
## Annuncio della pista: dati giusti, la gara aspetta le riprese, un tocco le salta, la rivincita le accorcia, l'Eliminazione passa dalla stessa strada, tasto indietro compreso.

var bad := 0
var main: Node

func check(ok: bool, what: String) -> void:
	bad += int(not ok)
	print(("  ok   " if ok else "  FALLITA  ") + what)

func _init() -> void:
	run()

func until(f: Callable, sec: float) -> bool:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < sec * 1000.0:
		if f.call():
			return true
		await process_frame
	return false

func index(id: String) -> int:
	return Catalog.tracks.find_custom(func(t: Dictionary) -> bool: return t.id == id)

func start(mode: String, id: String) -> Herald:
	var info := Race.solo({"mode": mode, "track": index(id), "character": 0, "kart": 0, "cc": "150", "bot_level": 1, "laps": 0})
	main._run(info, Modes.seat(info, "io"))
	return main.herald

func tap() -> void:
	var e := InputEventKey.new()
	e.keycode = KEY_ENTER; e.pressed = true
	root.push_input(e)

func run() -> void:
	await process_frame
	root.size = Vector2i(2340, 1080)
	Catalog.ensure()
	Herald.on = true
	main = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await process_frame

	print("== riprese intere")
	var h := start("gara", "nastro_aurora")
	check(h.title == Catalog.tracks[index("nastro_aurora")].nome and h.chips == (["150 CC", "8 PILOTI", "3 GIRI"] as Array[String]), "nome, cilindrata, piloti e giri: %s" % [h.chips])
	check(main.race == null, "il sipario cala prima di costruire la pista")
	check(await until(func() -> bool: return h.stage == 2, 60.0), "pista costruita, partono le riprese")
	var r: Race = main.race
	var fog := h._fog
	check(h.full and r.world.time == -RaceWorld.COUNTDOWN, "prima volta: riprese intere")
	var t0 := r.world.time
	var seen := {}
	var thin := 9.0
	var sunk := 0
	while is_instance_valid(h) and h.stage == 2:
		seen[0 if h._shot < Herald.SHOTS[0] else 1 if h._shot < Herald.SHOTS[0] + Herald.SHOTS[1] else 2] = true
		thin = minf(thin, r.track_view.air.fog_density)
		sunk += int(not r.cam.global_position.is_finite())
		if r.world.time != t0: break
		await process_frame
	check(seen.size() == 3 and sunk == 0, "tre riprese, telecamera sempre valida")
	check(r.herald == null and r.hud.visible, "finite le riprese tornano i comandi")
	check(thin < fog * 0.5 and is_equal_approx(r.track_view.air.fog_density, fog), "foschia leggera dall'alto, quella vera in gara")
	check(await until(func() -> bool: return r.world.time > t0, 5.0), "la gara comincia solo dopo")

	print("== rivincita")
	main.end_race()
	await process_frame
	h = start("gara", "nastro_aurora")
	check(not h.full, "stessa pista: solo la discesa sulla griglia")
	check(await until(func() -> bool: return h.stage == 2, 60.0) and h._shot >= Herald.SHOTS[0] + Herald.SHOTS[1], "salta le prime due riprese")

	print("== saltare")
	main.end_race()
	await process_frame
	h = start("gara", "canyon_rosso")
	tap()
	await process_frame
	check(is_instance_valid(h) and h.stage < 2, "durante la costruzione il tocco non fa danni")
	await until(func() -> bool: return h.stage == 2, 60.0)
	tap()
	await process_frame
	await process_frame
	check(main.race.herald == null and not main.herald and main.race.hud.visible, "un tocco durante le riprese fa partire la gara")
	check(main.race.pause_box == null, "e non apre la pausa")
	main.end_race()
	await process_frame
	h = start("gara", "nastro_aurora")
	await until(func() -> bool: return h.stage == 2, 60.0)
	main.race.toggle_pause()
	check(main.race.herald == null and main.race.pause_box == null, "il tasto indietro salta le riprese")

	print("== uscire mentre si costruisce")
	main.end_race()
	await process_frame
	start("gara", "canyon_rosso")
	main.end_race()
	for q in 6: await process_frame
	check(main.race == null and not main._busy(), "la gara annullata non nasce dopo")

	print("== eliminazione")
	h = start("eliminazione", "nastro_aurora")
	check(await until(func() -> bool: return not is_instance_valid(h) or h.stage == 2, 150.0), "tutte le mappe pronte prima delle riprese")
	r = main.race
	t0 = r.world.time
	check(main.relay != null and main.relay.ready_, "le mappe ci sono")
	tap()
	check(await until(func() -> bool: return r.world.time > t0, 10.0), "poi si corre")
	main.end_race()

	print("== fantasmi di prima")
	ghosts()
	print("PROVE FALLITE: %d" % bad)
	quit(bad)

## Un giro registrato su un tracciato che non c'e' piu' si scarta; uno sulla stessa strada senza dislivelli resta.
func ghosts() -> void:
	var road := TrackPath.new(Catalog.tracks[index("nastro_aurora")])
	var plain: Dictionary = road.data.duplicate()
	plain.erase("rilievi"); plain.erase("pieghe")
	var flat := TrackPath.new(plain)
	for moved: bool in [false, true]:
		var p := PackedFloat32Array()
		for i in 300:
			var at := flat.point(flat.length * i / 300.0)
			if moved and i > 60 and i < 120: at.x += 60.0
			p.append_array([at.x, at.y, at.z, 0.0])
		DirAccess.make_dir_recursive_absolute(Ghost.DIR)
		var f := FileAccess.open(Ghost.file("prova", "150", false), FileAccess.WRITE)
		f.store_var({"tempo": 50.0, "pilota": "x", "kart": "y", "punti": p}); f.close()
		var g := Ghost.new()
		root.add_child(g)
		g.setup("prova", "150", false, road)
		check(g.best.is_empty() == moved, "tracciato cambiato: si riparte da capo" if moved else "stessa strada: il fantasma resta")
		g.show_at(1.0, Vector3.ZERO)
		g.queue_free()
	DirAccess.remove_absolute(Ghost.file("prova", "150", false))

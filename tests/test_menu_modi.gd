extends SceneTree
## Ogni modalita' come la vive chi gioca da solo: scelta nel menu, gara, risultati, tappa seguente, eliminazione e ritorno al menu.

var bad := 0
var main: Node

func check(ok: bool, what: String) -> void:
	bad += int(not ok)
	print(("  ok   " if ok else "  FALLITA  ") + what)

func _init() -> void:
	run()

func frames(n := 2) -> void:
	for q in n:
		await process_frame

## Tocca il punto dello schermo in cui sta il pulsante, come fa test_menu.
func tap(b: Control) -> void:
	if b == null:
		check(false, "pulsante mancante")
		return
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = b.get_global_rect().get_center()
		e.global_position = e.position
		e.pressed = down
		root.push_input(e, true)
	await frames()

func find(id: String) -> Control:
	return main.page.find_child(id, true, false)

func inside(c: Control) -> bool:
	return c != null and Rect2(Vector2.ZERO, root.get_visible_rect().size).encloses(c.get_global_rect())

## Pulsante dei risultati con questo testo.
func after(s: String) -> Button:
	for b: Button in main.race.results.find_children("*", "Button", true, false):
		if b.text == s:
			return b
	return null

## Sceglie la modalita' e arriva all'ultimo passo del menu.
func choose(id: String) -> void:
	if main.page.step > 0:
		main.page.show_step(0)
		await frames()
	await tap(find("ModeSolo"))
	await tap(find("ModePick"))
	check(inside(find("Mode_allenamento")) and inside(find("ModesClose")), "elenco delle modalita' tutto dentro lo schermo")
	await tap(find("Mode_" + id))
	check(Settings.v.mode == id and inside(find("Next")) and inside(find("Extra")), id + ": scelta con un tocco, tutto dentro lo schermo")
	for i in 3:
		await tap(find("Next"))
	check(main.page.step == 3 and inside(find("Next")), id + ": passo del circuito dentro lo schermo")

## Manda avanti la gara senza aspettare l'orologio. good = chi gioca guida bene, altrimenti sta fermo.
func drive(good: bool, limit := 600.0) -> void:
	var r: Race = main.race
	r.set_physics_process(false)
	var d := BotDriver.new()
	d.skill = 1.0
	r.pilot = func() -> KartInput: return d.think(r.me(), r.world) if good else KartInput.new()
	while r.world.time < limit and not r.results:
		r._physics_process(RaceWorld.DT)
		if r.world.tick % 600 == 0:
			await process_frame
	await frames()
	check(r.results != null, "%s: finita dopo %.0f s" % [r.mode, r.world.time])

func titles() -> String:
	return " | ".join(main.race.results.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text))

func run() -> void:
	await process_frame
	root.size = Vector2i(2340, 1080)
	Settings.load_file()
	for q: Array in [["character", 8], ["kart", 3], ["track", 0], ["arena", 0], ["cc", "150"], ["laps", 1], ["mode", "gara"], ["bot_level", 0], ["cup", 0], ["picks", []], ["team", 1]]:
		Settings.put(q[0], q[1])
	main = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await frames()

	print("== torneo su misura")
	await choose("torneo")
	await tap(find("Cup1"))
	check(Settings.v.cup == 1 and main.page._cup_tracks().size() == 4, "coppa pronta scelta")
	await tap(find("Cup3"))
	for t in [2, 5, 2, 0]: # la terza e' un ripensamento
		await tap(find("Track%d" % t))
	check(Array(Settings.v.picks) == [5, 0], "piste scelte a mano: %s" % [Settings.v.picks])
	await tap(find("Next"))
	check(main.race.mode == "torneo" and main.race.world.track.data.id == Catalog.tracks[5].id, "si comincia dalla prima scelta")
	var first: Array = main.race.info.serie.piste
	for leg in 4:
		if leg > 0: # basta una gara vera: le altre si chiudono subito
			main.race.close_race()
			await frames()
		else:
			await drive(true)
		check(int(main.race.info.serie.tappa) == leg and main.race.info.serie.piste == first, "gara %d di 4" % (leg + 1))
		if leg < 3:
			await tap(after("PROSSIMA GARA"))
	var points := 0
	for t: Dictionary in Modes.table(main.race.info, main.race.world.order):
		points += t.punti
	check(points == 58 * 4 and after("PROSSIMA GARA") == null and "classifica finale" in titles(), "alla fine la classifica somma quattro gare: %d punti" % points)
	await tap(after("GIOCA ANCORA"))
	check(main.race != null and int(main.race.info.serie.tappa) == 0, "gioca ancora: torneo nuovo")
	main.race.quit_race.emit()
	await frames()

	print("== eliminazione")
	await choose("eliminazione")
	await tap(find("Next"))
	check(main.race.world.karts.size() == 20 and main.relay != null, "20 kart al via") # il resto in tests/test_portale.gd
	for q in 30:
		if main.relay.ready_:
			break
		await process_frame
	check(main.relay.ready_ and main.relay.legs.size() == 4, "le quattro mappe sono pronte")
	var r: Race = main.race
	r.toggle_pause()
	var clock: float = r.world.time
	await frames(10)
	check(main.relay.paused and is_equal_approx(r.world.time, clock) and main.pad_scope() == r.pause_box, "la pausa ferma tutte le mappe")
	r.pause_box.leave.emit()
	await frames()
	check(main.race == null and main.relay == null and main.page is MenuFlow, "menu")

	print("== gran premio")
	await choose("granpremio")
	check(inside(find("LapsMore")), "i giri della gara si scelgono")
	await tap(find("Next"))
	r = main.race
	check(r.world.alone and r.touch.no_items and r.world.laps() == QualyRules.LAPS, "si comincia dalla qualifica, senza cubi")
	for q in 200:
		r._physics_process(RaceWorld.DT)
	r._process(0.02)
	check(range(8).all(func(i: int) -> bool: return i == r.mine or r.views[i].visible == (r.views[i].position.distance_to(r.views[r.mine].position) > 9.5) or absf(r.views[i].position.distance_to(r.views[r.mine].position) - 9.5) < 2.0), "chi e' addosso non si vede, chi e' lontano si'")
	await drive(true)
	var slot := r.world.order.find(r.own)
	check("GRIGLIA DI PARTENZA" in titles() and ("POLE" in titles() if slot == 0 else "PARTI %d°" % (slot + 1) in titles()), "risultati della qualifica: %d° tempo" % (slot + 1))
	await tap(after("VIA ALLA GARA"))
	check(main.race != r and not main.race.world.alone and main.race.own == slot, "in gara si parte dal posto conquistato")
	r = main.race
	await drive(true)
	check(after("GIOCA ANCORA") != null and r.grid_info.size() == 8, "dopo la gara si rigioca")
	await tap(after("MENU"))

	print("== squadre")
	await choose("squadre")
	await tap(find("Next"))
	r = main.race
	check(r.world.teams.count(0) == 4 and r.world.teams.count(1) == 4 and r.world.teams[r.own] == 1, "4 contro 4, nella squadra chiesta")
	await drive(true)
	check("VINCONO I" in titles(), "vince una squadra")
	await tap(after("MENU"))

	for id: String in ["battaglia"]:
		print("== " + id)
		await choose(id)
		check(find("LapsMore") == null and find("Times") == null, "niente giri ne' tempi in un'arena")
		await tap(find("Track%d" % 1))
		await tap(find("Next"))
		r = main.race
		check(r.world.track.data.id == Catalog.arenas[1].id, "nell'arena scelta")
		r.me().lives = 1 # fermo in mezzo agli altri: un colpo solo e si e' fuori quasi sempre
		await drive(false)
		# a tempo scaduto si puo' essere ancora dentro, e allora non si guarda nessuno
		var gone: bool = r.world.karts[r.own].out # non me(): da eliminati e' il kart che si sta seguendo
		check(r.watch == gone, "chi resta fuori guarda la fine (%s)" % ("fuori" if gone else "ancora dentro"))
		await tap(after("GIOCA ANCORA"))
		check(main.race != r and main.race.mode == id, "e si rigioca")
		main.race.quit_race.emit()
		await frames()

	print("== a sorpresa")
	await choose("sorpresa")
	await tap(find("Next"))
	r = main.race
	check(r.info.twist in Twists.LIST, "regola: %s" % r.info.twist)
	await drive(true)
	check(str(Twists.LIST[r.info.twist].nome).to_lower() in titles() and not r.record, "scritta nei risultati, senza toccare i record")
	await tap(after("MENU"))

	print("== contro il tempo")
	await choose("tempo")
	await tap(find("Next"))
	r = main.race
	check(r.world.karts.size() == 1, "da soli")
	await drive(true, 900.0)
	var top := Records.farthest(r.world.track.data.id, "150")
	check(not top.is_empty() and absf(top.tempo - r.world.rules.distance()) < 1.0 and r.record, "record di distanza salvato: %s m" % top.get("tempo", 0))
	await tap(after("RIPROVA"))
	check(main.race.mode == "tempo", "riprova")
	main.race.quit_race.emit()
	await frames()

	print("== fantasma")
	Settings.put("ghost", true)
	await choose("allenamento")
	await tap(find("Next"))
	r = main.race
	r.set_physics_process(false)
	var d := BotDriver.new()
	r.pilot = func() -> KartInput: return d.think(r.me(), r.world)
	while r.laps_done().size() < 1 and r.world.time < 300.0:
		r._physics_process(RaceWorld.DT)
	main.race.again.emit()
	await frames()
	r = main.race
	r.set_physics_process(false)
	r.pilot = func() -> KartInput: return KartInput.new()
	while r.world.time < 6.0:
		r._physics_process(RaceWorld.DT)
	r._process(0.02)
	var far: float = r.ghost._model.global_position.distance_to(r.me().pos) if r.ghost._model else 0.0
	check(r.ghost.visible and far > 20.0, "il fantasma del record corre davanti a chi sta fermo: %.0f m dopo 6 s" % far)
	r.quit_race.emit()
	await frames()
	print("PROVE FALLITE: %d" % bad)
	quit(bad)

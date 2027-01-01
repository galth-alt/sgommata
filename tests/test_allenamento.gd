extends SceneTree
## Allenamento, tempi e risultati: giri liberi da soli, cubi a scelta, record salvati e ordinati, schermate di fine gara e classifica. Con -- cartella salva anche le foto (serve uno schermo).

var bad := 0
var dir := ""

func check(ok: bool, what: String) -> void:
	bad += int(not ok)
	print(("  ok   " if ok else "  FALLITA  ") + what)

func _init() -> void:
	run()

func shot(id: String, wait := 30) -> void:
	for q in wait:
		await process_frame
	if dir != "":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s.png" % [dir, id])

func texts(n: Node) -> String:
	var out := ""
	for l in n.find_children("*", "Label", true, false) + n.find_children("*", "Button", true, false):
		out += l.text + "\n"
	return out

func press(n: Node, s: String) -> bool:
	for b: Button in n.find_children("*", "Button", true, false):
		if b.text.begins_with(s) and b.is_visible_in_tree():
			b.pressed.emit()
			return true
	return false

## Porta avanti la gara senza aspettare il tempo vero: guida un bot al posto delle dita.
func drive(r: Race, until: Callable, most := 400.0) -> void:
	var d := BotDriver.new()
	d.skill = 1.0
	r.set_physics_process(false)
	r.pilot = func() -> KartInput: return d.think(r.me(), r.world)
	while not until.call() and r.world.time < most:
		r._physics_process(RaceWorld.DT)

func run() -> void:
	await process_frame
	if not OS.get_cmdline_user_args().is_empty():
		dir = OS.get_cmdline_user_args()[0]
	root.size = Vector2i(2340, 1080)
	Catalog.ensure()
	DirAccess.remove_absolute(Records.PATH)

	print("== tempi")
	check(Records.add("x", "100", false, "a", "k1", 50.0, "") == 1 and Records.add("x", "100", false, "a", "k2", 52.0, "") == 2, "due kart, in ordine di tempo")
	check(Records.add("x", "100", false, "a", "k2", 53.0, "") == 0 and Records.add("x", "100", false, "a", "k2", 49.0, "") == 1, "lo stesso kart resta una volta sola, con il giro migliore")
	check(Records.list("x", "100", false).size() == 2 and Records.best("x", "100", true).is_empty() and Records.best("x", "200", false).is_empty(), "con cubi e altre cilindrate hanno classifiche separate")
	for i in 14:
		Records.add("x", "100", false, "p%d" % i, "k", 60.0 - i * 0.1, "")
	check(Records.list("x", "100", false).size() == Records.KEEP, "restano i primi dieci")
	Records._ready = false
	check(Records.best("x", "100", false).get("tempo") == 49.0, "riletti dal telefono dopo un riavvio")
	var f := FileAccess.open(Records.PATH, FileAccess.WRITE); f.store_string("{\"x|100|puliti\": [3, {\"tempo\": \"ciao\"}], \"y\": 4}"); f.close()
	Records._ready = false
	check(Records.list("x", "100", false).is_empty(), "un file rovinato non blocca il gioco")
	DirAccess.remove_absolute(Records.PATH)
	Records._ready = false

	print("== allenamento")
	var opt := {"track": 11, "character": 8, "kart": 0, "cc": "150", "train_cubes": false}
	var r := Race.new()
	root.add_child(r)
	r.practice(opt)
	check(r.world.karts.size() == 1 and r.world.items.boxes.is_empty() and r.track_view.boxes.is_empty(), "da soli e senza cubi")
	var most: int = Catalog.tracks[11].laps + 1
	drive(r, func() -> bool: return r.laps_done().size() >= most, 900.0)
	check(r.laps_done().size() == most and r.me().finish_time < 0.0 and r.results == null, "si continua a girare oltre i giri della gara: %s" % [r.laps_done()])
	var sum := 0.0
	for x in r.laps_done():
		sum += x
	check(absf(sum - r.world.marks[0][-1]) < 0.01 and r.best_lap() > 10.0, "la somma dei giri e' il tempo totale")
	var top := Records.best("nastro_aurora", "150", false)
	check(is_equal_approx(top.tempo, r.best_lap()) and top.kart == Catalog.karts[0].id and r.record, "miglior giro nei record, con il kart usato")
	await shot("allenamento")
	r.toggle_pause()
	r.pause_box.leave.emit()
	check(r.results != null and "ALLENAMENTO" in texts(r.results) and "I TUOI GIRI" in texts(r.results), "uscendo si vedono i propri giri")
	await shot("fine_allenamento", 90)
	check(press(r.results, "TEMPI") and Records.kart_name(top.kart) in texts(r.results.board), "classifica dei tempi con il kart")
	await shot("tempi")
	r.results.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	var out := [0, 0]
	r.quit_race.connect(func() -> void: out[0] += 1)
	r.home.connect(func() -> void: out[0] += 1)
	r.again.connect(func() -> void: out[1] += 1)
	await process_frame
	check(out == [0, 0], "indietro chiude prima la classifica dei tempi")
	press(r.results, "RIPROVA"); press(r.results, "HOME")
	check(out == [1, 1], "riprova e home")
	r.queue_free()
	await process_frame

	print("== allenamento con i cubi")
	opt.train_cubes = true
	r = Race.new()
	root.add_child(r)
	r.practice(opt)
	check(not r.world.items.boxes.is_empty(), "i cubi ci sono")
	var got := {}
	for q in 400:
		got[Catalog.items[r.world.items.roll(0)].uso] = true
	check(got.keys().all(func(u: String) -> bool: return u in ["turbo", "dorato", "lucente"]) and got.size() == 3, "danno solo oggetti utili da soli: %s" % [got.keys()])
	r.pilot = Callable()
	r.toggle_pause()
	out = [0, 0]
	r.quit_race.connect(func() -> void: out[0] += 1)
	r.pause_box.leave.emit()
	check(out[0] == 1 and r.results == null, "senza giri completati si esce subito")
	r.queue_free()
	await process_frame

	print("== fine gara")
	for t: int in ([0] if dir == "" else [0, 5, 7, 9, 11]):
		seed(4)
		r = Race.new()
		root.add_child(r)
		r.start({"track": t, "character": 8, "kart": 0, "cc": "150", "bot_level": 1})
		drive(r, func() -> bool: return r.me().finish_time >= 0.0)
		for q in 50:
			r._physics_process(RaceWorld.DT)
			r._process(1.0 / 60.0)
		check(r.banner != null and not r.touch.visible, "arrivo: fascia del traguardo, comandi spenti")
		await shot("arrivo_%d" % t, 4)
		drive(r, func() -> bool: return r.results != null)
		var all := texts(r.results)
		check(r.podium.models.size() == 3 and "CLASSIFICA" in all and "MIGLIOR GIRO" in all and "TU" in all, "podio con tre kart e classifica")
		check(r.best_lap() > 0.0 and not Records.best(Catalog.tracks[t].id, "150", true).is_empty(), "anche la gara singola aggiorna i tempi, fra quelli con i cubi")
		var box := Rect2(Vector2.ZERO, root.get_visible_rect().size)
		await process_frame
		for b: Button in r.results.find_children("*", "Button", true, false):
			check(box.encloses(b.get_global_rect()), "pulsante dentro lo schermo: " + b.text)
		await shot("risultati_%d" % t, 90)
		r.queue_free()
		await process_frame
	print("PROVE FALLITE: %d" % bad)
	quit(bad)

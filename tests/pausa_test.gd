extends SceneTree
## Stanza online con il gioco ridotto a icona: tests/pausa_test.sh congela davvero il processo di chi ospita, come fa Android, e poi quello di un ospite.

var role := ""
var main: Node
var dir := ""
var bad := 0

func check(ok: bool, what: String) -> void:
	bad += int(not ok)
	print("[%s] %s %s" % [role, "ok     " if ok else "FALLITA", what])

func _init() -> void:
	run()

func until(f: Callable, sec: float) -> bool:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < sec * 1000.0:
		if f.call():
			return true
		await process_frame
	return false

func mark(what: String, body := "x") -> void:
	var f := FileAccess.open(dir + "/" + what, FileAccess.WRITE)
	f.store_string(body)
	f.close()

func marked(what: String) -> Callable:
	return func() -> bool: return FileAccess.file_exists(dir + "/" + what)

func run() -> void:
	var a := OS.get_cmdline_user_args() # ruolo, indirizzo del server, cartella dei segnali
	role = a[0]
	dir = a[2]
	await process_frame
	Catalog.ensure()
	main = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	var net: Net = main.net
	net.far_url = a[1]
	net.far_stun = []
	Settings.v.uid = "prova-" + role
	Settings.v.nome = role
	var asked := []
	net.waiting.connect(func(why: String) -> void: asked.append(why))
	var here := func(n: int) -> Callable: return func() -> bool: return net.online and net.players.size() == n and main.page.name == "Stanza"
	if role == "host":
		net.host_far(main.profile())
		check(await until(here.call(1), 12.0), "stanza aperta, codice %s" % net.address)
		var code := net.address
		mark("codice.tmp", code)
		DirAccess.rename_absolute(dir + "/codice.tmp", dir + "/codice")
		await until(here.call(2), 20.0)
		mark("congela_host")
		var t := Time.get_ticks_msec()
		await until(func() -> bool:
			var gap := Time.get_ticks_msec() - t
			t = Time.get_ticks_msec()
			return gap > 15000, 60.0)
		check(await until(here.call(3), 20.0) and net.address == code, "tornato dall'icona: stessa stanza %s, amici rientrati %d" % [net.address, net.players.size() - 1])
		mark("tutti")
		await until(marked("rientrato"), 60.0)
		check(net.players.size() == 3, "amico tornato dall'icona, nessun doppione")
		net.write("si parte")
		await create_timer(1.0).timeout
		net.launch()
		await until(func() -> bool: return main.race and main.race.world.time > 3.0, 40.0)
		check(net.all_ready(), "tutti in gara")
		mark("fine")
		await create_timer(2.0).timeout
		net.close()
		await create_timer(0.5).timeout
	else:
		await until(marked("codice"), 20.0)
		if role == "amico2": # arriva mentre chi ospita e' su un'altra app
			await until(marked("host_congelato"), 40.0)
		main.enter(FileAccess.get_file_as_string(dir + "/codice"), true)
		if role == "amico2":
			check(await until(func() -> bool: return asked.any(func(s: String) -> bool: return s.begins_with("Chi ospita")), 15.0) and main.page.name == "Attesa", "arrivato mentre chi ospita e' via: aspetto")
		else:
			check(await until(here.call(2), 20.0), "entrato")
		check(await until(here.call(3), 60.0), "in stanza con tutti, avvisi: %s" % [asked])
		if role == "amico1":
			await until(marked("tutti"), 20.0)
			mark("congela_amico1")
			var t := Time.get_ticks_msec()
			await until(func() -> bool:
				var gap := Time.get_ticks_msec() - t
				t = Time.get_ticks_msec()
				return gap > 15000, 60.0)
			await until(func() -> bool: return not net.online, 5.0)
			check(await until(here.call(3), 20.0), "tornato dall'icona, di nuovo in stanza")
			await create_timer(1.0).timeout
			mark("rientrato")
		check(await until(func() -> bool: return net.chat.any(func(m: Array) -> bool: return m == ["host", "si parte"]), 60.0), "messaggi di nuovo in arrivo")
		check(await until(func() -> bool: return main.race and main.race.racer and not main.race.racer.snaps.is_empty(), 40.0), "in gara")
		await until(marked("fine"), 40.0)
		check(await until(func() -> bool: return not net.online and main.page and main.page.name == "Amici", 40.0), "chi ospita esce apposta: stanza chiusa")
	quit(bad)

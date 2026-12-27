extends SceneTree
## Partita online vera: tre copie del gioco che si trovano con il server delle stanze. amico1 trova la strada diretta e a meta' gara la perde, amico2 passa sempre dal server. Uso: tests/online_test.sh

var role := ""
var main: Node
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

func run() -> void:
	var a := OS.get_cmdline_user_args() # ruolo, indirizzo del server, file dove chi ospita scrive il codice, ritardo
	role = a[0]
	await process_frame
	Catalog.ensure()
	Catalog.tracks[0].laps = 1
	main = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	var net: Net = main.net
	net.far_url = a[1]
	net.far_stun = [] # sullo stesso computer bastano gli indirizzi di casa
	DirectLink.allowed = role != "amico2"
	net.sim_lag = float(a[3])
	Settings.v.uid = "prova-" + role
	Settings.v.nome = role
	if role == "host":
		main.friends()
		for b: Button in main.page.find_children("*", "Button", true, false):
			if b.text == "CREA UNA STANZA ONLINE": b.pressed.emit()
		check(await until(func() -> bool: return net.hosting and main.page.name == "Stanza", 12.0), "stanza online aperta, codice %s" % net.address)
		check(RoomCode.is_far(net.address) and RoomCode.decode(net.address) == "", "il codice online non si confonde con quello del Wi-Fi")
		var f := FileAccess.open(a[2], FileAccess.WRITE)
		f.store_string(net.address)
		f.close()
		check(await until(func() -> bool: return net.players.size() == 3, 25.0), "tre giocatori in stanza")
		net.update_setup("track", 0)
		net.update_setup("cc", "150")
		net.write("ciao da lontano")
		await create_timer(1.0).timeout
		net.launch()
	else:
		check(await until(func() -> bool: return FileAccess.get_file_as_string(a[2]).length() == 5 if FileAccess.file_exists(a[2]) else false, 20.0), "codice ricevuto")
		if role == "amico1": # prima sbaglia codice: deve tornare alla schermata con la spiegazione
			var why := [""]
			var hear := func(s: String) -> void: why[0] = s
			net.failed.connect(hear)
			main.enter("22222", true)
			check(await until(func() -> bool: return why[0] != "", 8.0) and why[0].begins_with("Nessuna stanza") and main.page.name == "Amici", "codice sbagliato: %s" % why[0])
			net.failed.disconnect(hear)
		main.enter(FileAccess.get_file_as_string(a[2]), true)
		check(await until(func() -> bool: return net.online and net.chat.any(func(m: Array) -> bool: return m == ["host", "ciao da lontano"]), 25.0), "in stanza, messaggio ricevuto")
	check(await until(func() -> bool: return main.race != null, 25.0), "gara avviata")
	if main.race == null:
		quit(1)
		return
	var r: Race = main.race
	var b := BotDriver.new()
	b.skill = 0.9
	b.lane = {"host": 0.0, "amico1": 3.0, "amico2": -3.0}[role]
	r.pilot = func() -> KartInput: return b.think(r.me(), r.world)
	await until(func() -> bool: return r.world.time > 12.0, 40.0)
	if role == "amico1":
		var way: DirectLink = net._far_peer.direct
		check(way.up(1) and way.ways[1].newest > 100, "strada diretta: %d fotografie, %s" % [way.ways[1].newest, net.far_state()])
		way.stop() # come se il router chiudesse la porta
		var tick: int = r.racer.snaps[-1].tick
		check(await until(func() -> bool: return r.racer.snaps[-1].tick > tick + 60, 5.0), "strada diretta caduta: la gara continua dal server, %s" % net.far_state())
	if role == "amico2":
		check(not net._far_peer.direct.up(1), "senza strada diretta: %s" % net.far_state())
		var at := r.me().progress
		net.multiplayer.multiplayer_peer.close()
		net._drop()
		check(await until(func() -> bool: return net.lost_time < 0.0 and not r.racer.snaps.is_empty(), 15.0), "caduto a %.0f m e rientrato in gara" % at)
		await create_timer(1.0).timeout
		check(r.me().progress > at - 5.0, "ripreso a %.0f m, non da capo" % r.me().progress)
		r.racer.worst = 0.0
	check(await until(func() -> bool: return r.results != null, 120.0), "gara conclusa, classifica: %s" % [r.world.order])
	check(r.me().finish_time > 0.0, "arrivato in %.2f s" % r.me().finish_time)
	if r.racer:
		print("[%s] predizione: %d correzioni sopra 0,5 m su %d fotografie (massima %.1f m)" % [role, r.racer.jolts, r.racer.taken, r.racer.worst])
	r.quit_race.emit()
	await create_timer(1.0).timeout
	check(net.online and main.page != null and main.page.name == "Stanza", "tornato nella stanza")
	if role == "host":
		await create_timer(1.0).timeout
		net.close()
		await create_timer(0.5).timeout
	else:
		check(await until(func() -> bool: return not net.online and main.page.name == "Amici", 25.0), "host chiude: torno alla schermata amici")
	quit(bad)

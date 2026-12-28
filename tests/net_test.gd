extends SceneTree
## Partita vera fra processi separati. Uso: tests/net_test.sh [perdita] [ritardo]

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
	var a := OS.get_cmdline_user_args()
	role = a[0]
	await process_frame
	Catalog.ensure()
	Catalog.tracks[0].laps = 1
	main = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	var net: Net = main.net
	Settings.v.uid = "prova-" + role
	Settings.v.nome = role
	Settings.v.character = {"host": 1, "amico1": 7, "amico2": 15}[role]
	net.sim_loss = float(a[1])
	net.sim_lag = float(a[2])
	var heard := [""]
	net.said.connect(func(w: String, t: String) -> void: heard[0] = w + ": " + t)
	if role == "host":
		check(net.host(main.profile()), "stanza aperta")
		main.room()
		check(await until(func() -> bool: return net.players.size() == 3, 20.0), "tre giocatori in stanza")
		net.update_setup("track", 0)
		net.update_setup("cc", "150")
		net.update_setup("laps", 2)
		net.say(0)
		main.talk.input.text = "[b]Ciao\na tutti[/b]   "
		main.talk.send()
		check(await until(func() -> bool: return net.chat.any(func(m: Array) -> bool: return m[0] == "amico1" and m[1] == "eccomi"), 8.0), "messaggio scritto da un amico")
		await create_timer(0.5).timeout
		net.launch()
	elif role == "amico1":
		await create_timer(1.0).timeout
		main.friends()
		var seen := await until(func() -> bool: return net.rooms.size() > 0, 6.0)
		check(seen, "stanza trovata da sola: %s" % net.rooms)
		main.enter(net.rooms.keys()[0] if seen else "127.0.0.1")
	else:
		await create_timer(1.5).timeout
		main.enter(RoomCode.decode(RoomCode.encode("127.0.0.1")))
	if role == "amico1":
		check(await until(func() -> bool: return net.chat.size() >= 2, 20.0), "messaggi ricevuti in stanza")
		check(net.chat.any(func(m: Array) -> bool: return m == ["host", "[b]Ciao a tutti[/b]"]), "testo mostrato com'e', senza a capo: %s" % [net.chat])
		main.talk.input.text = "bozza"
		net.lobby_changed.emit()
		check(main.talk.input.text == "bozza", "la stanza si aggiorna e il testo iniziato resta")
		main.talk.input.text = "eccomi"
		main.talk.send()
		net.write("troppo in fretta")
	check(await until(func() -> bool: return main.race != null, 25.0), "gara avviata")
	if main.race == null:
		quit(1)
		return
	var r: Race = main.race
	check(r.world.laps() == 2, "due giri, come scelto da chi ospita")
	var b := BotDriver.new()
	b.skill = 0.9
	b.lane = {"host": 0.0, "amico1": 3.0, "amico2": -3.0}[role]
	r.pilot = func() -> KartInput: return b.think(r.me(), r.world)
	if role != "host":
		check(heard[0] == "host: Ciao!", "chat rapida ricevuta")
	await until(func() -> bool: return r.world.time > 12.0, 40.0)
	var got := [0]
	if role == "amico2":
		var at := r.me().progress
		net.multiplayer.multiplayer_peer.close()
		net._drop()
		check(await until(func() -> bool: return net.lost_time < 0.0 and not r.racer.snaps.is_empty(), 15.0), "caduto a %.0f m e rientrato in gara" % at)
		await create_timer(1.0).timeout
		check(r.me().progress > at - 5.0, "ripreso a %.0f m, non da capo" % r.me().progress)
		r.racer.worst = 0.0
	check(await until(func() -> bool: return r.results != null, 240.0), "gara conclusa, classifica: %s" % [r.world.order])
	check(r.me().lap == 2, "arrivo dopo il secondo giro")
	check(r.me().finish_time > 0.0, "arrivato in %.2f s, posizione %d" % [r.me().finish_time, r.world.order.find(r.mine) + 1])
	if r.racer:
		print("[%s] predizione: %d correzioni sopra 0,5 m su %d fotografie (massima %.1f m)" % [role, r.racer.jolts, r.racer.taken, r.racer.worst])
	r.quit_race.emit()
	await create_timer(1.0).timeout
	check(net.online and main.page != null and main.page.name == "Stanza", "tornato nella stanza")
	if role == "host":
		await create_timer(1.0).timeout
		main.net.close()
	else:
		check(await until(func() -> bool: return not net.online and main.page.name == "Amici", 25.0), "host chiude: torno alla ricerca stanze")
	quit(bad)

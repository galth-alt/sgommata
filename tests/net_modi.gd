extends SceneTree
## Modalita' fra telefoni diversi: eliminazione a 20 (due giocatori fuori al primo taglio che poi guardano) e battaglia. Uso: tests/net_modi.sh [perdita] [ritardo]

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

## Solo amico2 guida: gli altri due restano fermi al via.
func wheel(r: Race) -> void:
	var b := BotDriver.new()
	r.pilot = func() -> KartInput: return b.think(r.me(), r.world) if role == "amico2" else KartInput.new()

func ended(r: Race, what: String, sec: float) -> void:
	check(await until(func() -> bool: return r.results != null, sec), what + ": conclusa")
	print("ORDINE %s %s" % [what, r.world.order]) # net_modi.sh: uguale su tutti

func run() -> void:
	var a := OS.get_cmdline_user_args()
	role = a[0]
	await process_frame
	Catalog.ensure()
	main = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	var net: Net = main.net
	Settings.v.uid = "modi-" + role
	Settings.v.nome = role
	Settings.v.character = {"host": 1, "amico1": 7, "amico2": 15}[role]
	net.sim_loss = float(a[1])
	net.sim_lag = float(a[2])
	if role == "host":
		check(net.host(main.profile()), "stanza aperta")
		main.room()
		check(await until(func() -> bool: return net.players.size() == 3, 20.0), "tre giocatori in stanza")
		for q: Array in [["track", 0], ["cc", "150"], ["laps", 1], ["bot_level", 0], ["mode", "eliminazione"]]:
			net.update_setup(q[0], q[1])
		await create_timer(1.0).timeout
		net.launch()
	else:
		await create_timer(1.5).timeout
		main.enter("127.0.0.1")
	check(await until(func() -> bool: return main.race != null, 25.0), "eliminazione avviata")
	if main.race == null:
		quit(1)
		return
	var r: Race = main.race
	wheel(r)
	check(r.world.karts.size() == 20, "20 kart")
	if role == "host":
		await until(func() -> bool: return r.world.time > 5.0, 30.0)
		var size := Snap.write(r.world, 0, 0, 0).size()
		check(size < 1392, "una fotografia di 20 kart sta in un pacchetto: %d byte" % size)
	var y: Relay = main.relay
	var out := role != "amico2"
	check(await until(func() -> bool: return y.gates.size() > 0 and y.gates[0].shut, 260.0), "primo portale chiuso")
	print("ORDINE primo portale %s %s" % [y.gates[0].via, y.gates[0].order])
	check((y.gates[0].order.find(r.own) >= 15) == out, "%s: arrivato %d°" % ["eliminato" if out else "salvo", y.gates[0].order.find(r.own) + 1])
	check(await until(func() -> bool: return main.race.leg == 1, 10.0), "nella seconda mappa senza schermate in mezzo")
	r = main.race
	check(r.world.karts.size() == 15 and int(r.info.track) != 0, "in 15 su un'altra mappa")
	check(r.watch == out and (r.bar != null) == out, "chi e' fuori guarda, chi e' dentro corre")
	print("ORDINE seconda griglia %s" % [r.grid_info.map(func(g: Dictionary) -> int: return g.n)])
	var at: float = r.world.time
	check(await until(func() -> bool: return r.world.time > at + 8.0, 60.0), "la gara avanza per tutti")
	if out:
		r.follow()
	check(r.me().progress > 50.0 and r.me().speed > 3.0, "si corre, o si vedono correre gli altri: %.0f m" % r.me().progress)
	if role == "amico2":
		check(r.racer.taken > 100 and r.racer.jolts < r.racer.taken / 10, "il proprio kart continua a rispondere subito: %d correzioni grandi su %d" % [r.racer.jolts, r.racer.taken])
	await create_timer(4.0).timeout
	if role == "host":
		main.relay.conclude()
	check(await until(func() -> bool: return main.race.results != null, 30.0), "risultati per tutti")
	r = main.race
	print("ORDINE finale %s" % [r.world.order])
	await create_timer(1.0).timeout
	r.quit_race.emit()
	await create_timer(1.0).timeout
	check(net.online and main.page != null and main.page.name == "Stanza", "tornato nella stanza")

	if role == "host":
		await create_timer(1.0).timeout
		net.update_setup("mode", "battaglia")
		net.update_setup("arena", 1)
		await create_timer(1.0).timeout
		net.launch()
	check(await until(func() -> bool: return main.race != null, 25.0), "battaglia avviata")
	if main.race == null:
		quit(1)
		return
	r = main.race
	wheel(r)
	check(r.world.arena() and r.world.karts.size() == 8 and r.world.track.data.id == Catalog.arenas[1].id, "8 kart nell'arena scelta")
	await ended(r, "battaglia", 260.0)
	print("ORDINE palloncini %s" % [r.world.karts.map(func(k: KartSim) -> int: return k.lives)])
	r.quit_race.emit()
	await create_timer(2.0).timeout
	if role == "host":
		await create_timer(1.0).timeout
		net.close()
	quit(bad)

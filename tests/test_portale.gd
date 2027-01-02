extends SceneTree
## Eliminazione senza pause (game/relay.gd): chi si salva attraversa il portale e prosegue, chi e' fuori guarda, apre la classifica ed esce.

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

func go(good: bool) -> Relay:
	main.go()
	var y: Relay = main.relay
	y.set_physics_process(false)
	for q in 30:
		if y.ready_:
			break
		await process_frame
	var d := BotDriver.new()
	d.skill = 1.0
	main.race.pilot = func() -> KartInput: return d.think(main.race.me(), main.race.world) if good else KartInput.new()
	return y

func press(id: String) -> void:
	var b: Button = y_find(id)
	check(b != null and b.is_visible_in_tree(), "pulsante " + id)
	if b:
		b.pressed.emit()
	await frames()

func y_find(id: String) -> Button:
	return main.race.hud.find_child(id, true, false)

func run() -> void:
	await process_frame
	root.size = Vector2i(2340, 1080)
	Settings.load_file()
	for q: Array in [["character", 8], ["kart", 3], ["track", 0], ["cc", "150"], ["laps", 1], ["mode", "eliminazione"], ["bot_level", 0]]:
		Settings.put(q[0], q[1])
	main = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await frames()

	print("== passare")
	var y := await go(true)
	check(y.ready_ and y.legs.size() == 4 and y.gates.size() == 3, "quattro mappe pronte prima del via")
	check(y.legs[0].world.karts.size() == 20 and y.legs[1].world.karts.is_empty() and y.legs[0].world.time < -2.9, "in 20 sulla prima, le altre aspettano")
	var hops := []
	y.moved.connect(func(r: Race) -> void: hops.append(r))
	var still := 0 ## passi con il proprio kart fermo dopo il via
	var eye := Vector3.ZERO
	var jolt := 0.0
	var late := 0
	var worst := 0.0
	var awake := 0 ## passi da quando la telecamera e' accesa: lontano dai portali qui sta ferma, e all'inizio deve raggiungere il kart
	var n := 0
	while not main.race.results and n < 60 * 1500:
		n += 1
		var r: Race = main.race
		var k := r.me()
		var was := [k.pos, k.speed, k.item, k.boost, r.leg, k.yaw, k.out]
		y._physics_process(RaceWorld.DT)
		if main.race != r: # appena passato
			var now: Race = main.race
			var g := y.gates[r.leg]
			var x := now.me()
			var sent := g.into * k.pos
			# chi e' appena stato colpito (invuln) arriva piano: deve restare uguale la velocita', non essere alta
			check((x.speed > 15.0 or k.invuln > 0.0) and absf(x.speed - k.speed) < 0.01 and x.item == k.item and is_equal_approx(x.boost, k.boost), "mappa %d: dentro il portale a %.0f m/s, oggetti ed effetti conservati" % [now.leg + 1, x.speed])
			check(Vector2(sent.x - x.pos.x, sent.z - x.pos.z).length() < 5.0 and absf(wrapf(k.yaw + g.turn - x.yaw, -PI, PI)) < 0.001, "posizione e direzione combaciano: scarto %.2f m" % sent.distance_to(x.pos))
			check(now.touch == r.touch and now.touch.visible and now.hud.visible and not r.hud.visible and now.own == now.mine and not now.watch, "stessi comandi, scritte della mappa nuova")
			check(x.lap == 0 and x.progress >= 0.0 and x.progress < 12.0 and now.since() < 0.05, "si riparte dal primo giro senza conto alla rovescia")
		if r.world.time > 3.0 and k.speed < 0.5 and k.spin <= 0.0 and not k.lost():
			still += 1
		# la telecamera si controlla solo vicino ai portali: altrove non serve
		var w := main.race.world as RaceWorld
		var near: bool = w.laps() * w.track.length - main.race.me().progress < 60.0 or (main.race.leg > 0 and main.race.since() < 2.0)
		if near and not main.race.results:
			for v: Race in y.legs:
				if v.is_processing() and v.world.karts.size() > 0:
					v._process(0.016)
			y._process(0.016)
			var c: Vector3 = y.legs[y.seen].cam.global_position
			if y.seen < y.cur:
				late += 1
			awake += 1
			if awake > 30 and eye != Vector3.ZERO and y.seen == int(y.get_meta("vista", y.seen)):
				jolt = maxf(jolt, c.distance_to(eye))
			elif eye != Vector3.ZERO and y.seen != int(y.get_meta("vista", y.seen)): # cambio di mappa: la stessa telecamera, riportata di qua
				var moved_: float = c.distance_to(y.gates[y.seen - 1].into * eye)
				worst = maxf(worst, moved_)
				check(y.seen == 0 or root.disable_3d, "lo schermo mostra la mappa %d" % (y.seen + 1))
			y.set_meta("vista", y.seen)
			eye = c
		else:
			eye = Vector3.ZERO
			awake = 0
		if n % 600 == 0:
			await process_frame
	check(hops.size() == 3, "tre portali attraversati: %d" % hops.size())
	check(still < 30, "mai fermi dopo il via: %d passi" % still)
	check(late > 2 and late < 200, "la telecamera attraversa dopo il kart: %d fotogrammi in tutto" % late)
	check(jolt < 2.5 and worst < 2.5, "telecamera senza strappi: %.2f m in corsa, %.2f m al cambio" % [jolt, worst])
	for g in 3:
		var a: Race = y.legs[g]
		var b: Race = y.legs[g + 1]
		var want: Array = Modes.next(a.info, y.gates[g].order).grid.map(func(q: Dictionary) -> int: return q.n)
		check(y.gates[g].via.size() == [15, 10, 5][g] and b.grid_info.map(func(q: Dictionary) -> int: return q.n) == want and b.info.serie.fuori.size() == [5, 10, 15][g], "portale %d: passano in %d, griglia e classifica coerenti" % [g + 1, y.gates[g].via.size()])
	check(main.race.leg == 3 and main.race.results != null and main.race.world.karts.size() == 5, "risultati dopo la finale a 5")
	var texts := " | ".join(main.race.results.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text))
	check("ELIMINATI" in texts and "TU" in texts, "classifica di tutti e venti")
	main.race.again.emit()
	await frames(3)
	check(main.relay != y and main.race.leg == 0 and not root.disable_3d, "gioca ancora: si ricomincia dalla prima mappa")

	print("== passare con la pausa aperta")
	y = main.relay
	y.set_physics_process(false)
	while not y.ready_:
		await process_frame
	var old: Race = main.race
	old.toggle_pause()
	y.paused = false # con gli amici la pausa non ferma la gara
	check(not y.touch.visible and y.sound._hushed, "in pausa: niente comandi ne' effetti")
	y._admit(0, old.mine)
	await frames()
	check(main.race.leg == 1 and old.pause_box == null and y.touch.visible and not y.sound._hushed and not y.paused, "di la' tornano comandi e suoni")
	y.ports[1].size = Vector2i(1170, 540) # l'immagine della mappa puo' avere misure diverse dallo schermo
	main.race._process(0.016)
	var arcs: RivalTags = main.race.gui.tags
	var spot := arcs.ground(0.0, 0.0) / arcs.size
	check(absf(spot.x - 0.5) < 0.1 and spot.y > 0.5 and spot.y < 0.95, "gli archi dei rivali restano attorno al kart: %s" % spot)

	print("== restare fuori")
	main.end_race()
	await frames()
	y = await go(false)
	var first: Race = main.race
	n = 0
	while main.race == first and n < 60 * 400:
		n += 1
		y._physics_process(RaceWorld.DT)
		if n % 600 == 0:
			await process_frame
	check("ELIMINATO" in first.big.text and main.race.leg == 1 and main.race.watch and main.race.own == -1, "fermi al via: eliminati, e si guarda la mappa dopo")
	check(y.seen == 1 and not y.touch.visible and main.race.bar != null and main.race.pad_scope() == main.race.bar, "niente comandi, solo i pulsanti di chi guarda")
	for q in 5:
		y._physics_process(RaceWorld.DT)
	var who: int = main.race.mine
	await press("GuardaCambia")
	check(main.race.mine != who, "si cambia kart")
	await press("GuardaClassifica")
	var t: LiveTable = main.race.table
	check(t != null and main.race.pad_scope() == t and t.rows.get_children().any(func(c: Control) -> bool: return c.has_meta("mia")), "la classifica si apre e c'e' anche chi e' fuori")
	var before: float = main.race.world.time
	for q in 60:
		y._physics_process(RaceWorld.DT)
	check(main.race.world.time > before + 0.9, "sotto la gara continua")
	await press("ClassificaChiudi")
	check(main.race.table == null and main.race.bar.visible, "si torna a guardare")
	n = 0
	while main.race.leg < 3 and n < 60 * 900: # seguendo gli altri si attraversano i portali
		n += 1
		y._physics_process(RaceWorld.DT)
		if n % 600 == 0:
			await process_frame
	check(main.race.leg == 3 and main.race.watch and main.race.bar != null, "chi guarda arriva fino alla finale")
	await press("GuardaEsci")
	await frames()
	check(main.race == null and main.relay == null and main.page is MenuFlow and not root.disable_3d, "ESCI riporta al menu")
	print("PROVE FALLITE: %d" % bad)
	quit(bad)

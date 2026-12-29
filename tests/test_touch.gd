extends SceneTree
## Comandi a schermo: devono stare dentro lo schermo e rispondere a dita vere (eventi touch), a varie proporzioni.

var bad := 0
func check(ok: bool, what: String) -> void:
	bad += int(not ok)
	print(("  ok   " if ok else "  FALLITA  ") + what)

func finger(i: int, p: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i; e.position = p; e.pressed = down
	root.push_input(e, true)

func _init() -> void:
	run()

func steps(n: int) -> void:
	for q in n:
		await physics_frame
	await process_frame

func run() -> void:
	await process_frame
	Catalog.ensure()
	for win: Vector2i in [Vector2i(3120, 1440), Vector2i(2340, 1080), Vector2i(1600, 720), Vector2i(1920, 1200)]:
		root.size = win
		Settings.v.auto_gas = false
		Settings.v.gyro = false
		Settings.v.steer_mode = 0
		var r := Race.new()
		root.add_child(r)
		r.start({"track": 0, "character": 8, "kart": 0, "cc": "100"}, 0)
		await steps(3)
		var view := r.touch.get_viewport_rect().size
		print("== finestra %s, area %s, comandi %s" % [win, view, r.touch.size])
		check(r.touch.size.is_equal_approx(view) and r.big.size.is_equal_approx(view), "i riquadri coprono tutto lo schermo")
		var b := r.touch.buttons()
		var inside := b.has("gas")
		var ids := b.keys()
		for x: String in ids:
			inside = inside and Rect2(Vector2.ZERO, view).encloses(Rect2(b[x][0] - Vector2.ONE * b[x][1], Vector2.ONE * b[x][1] * 2))
			for y: String in ids:
				if x != y:
					inside = inside and (b[x][0] as Vector2).distance_to(b[y][0]) > b[x][1] + b[y][1]
		check(inside, "gas, freno, drift, oggetto e pausa visibili e non sovrapposti")
		r.world.tick = 170
		await steps(20)
		finger(0, b.gas[0], true)
		await steps(90)
		check(r.me().speed > 12.0, "GAS premuto: %.0f m/s" % r.me().speed)
		var yaw := r.me().yaw
		finger(1, Vector2(200, view.y - 150), true)
		var d := InputEventScreenDrag.new()
		d.index = 1; d.position = Vector2(380, view.y - 150)
		root.push_input(d, true)
		await steps(20)
		check(wrapf(r.me().yaw - yaw, -PI, PI) < -0.1, "dito a destra: il kart gira a destra")
		finger(2, b.drift[0], true)
		await steps(20)
		check(r.me().drift_dir == 1, "DRIFT con tre dita insieme")
		await steps(16)
		check(r.touch.charge > 0.01, "la carica dello scatto si vede sul pulsante (%.0f%%)" % (r.touch.charge * 100))
		r.me().drift_charge = 2.0 # la durata necessaria la prova run_tests; qui conta il rilascio del pulsante
		finger(2, Vector2.ZERO, false)
		await steps(2)
		check(r.me().mini > 0.2, "rilascio DRIFT: scatto di %.2f s" % r.me().mini)
		finger(1, Vector2.ZERO, false)
		Settings.v.steer_mode = 1
		await steps(20)
		check(absf(r.touch.inp.steer) < 0.01, "frecce: nessun dito, sterzo fermo")
		finger(1, r.touch.arrow(-1), true)
		await steps(4)
		var tap := r.touch.inp.steer
		await steps(40)
		check(tap < 0.0 and tap > -0.6 and r.touch.inp.steer == -1.0, "freccia sinistra: colpetto %.2f, tenuta %.2f" % [tap, r.touch.inp.steer])
		var e2 := InputEventScreenDrag.new()
		e2.index = 1; e2.position = r.touch.arrow(1)
		root.push_input(e2, true)
		await steps(40)
		check(r.touch.inp.steer == 1.0, "il dito scivola sulla freccia destra")
		check(r.touch.arrow(-1).x - 104 > 0 and r.touch.arrow(1).x + 104 < view.x * 0.5, "frecce dentro la meta sinistra")
		for i in 3:
			finger(i, Vector2.ZERO, false)
		finger(0, b.brake[0], true)
		await steps(150)
		check(r.me().speed < 0.0, "FRENO: si ferma e fa retromarcia")
		finger(0, b.brake[0], false)
		check(not b.has("gyro"), "in gara niente pulsante del giroscopio")
		finger(0, b.pause[0], true); finger(0, b.pause[0], false)
		await steps(3)
		check(r.pause_box != null and Rect2(Vector2.ZERO, view).encloses(r.pause_box.find_child("Card", true, false).get_global_rect()), "pausa aperta e tutta dentro lo schermo")
		var bus := AudioServer.get_bus_index(Sound.BUS)
		check(AudioServer.is_bus_mute(bus) and r.sound.engine.low.bus == Sound.BUS and r.sound.music.bus == &"Master", "in pausa tace tutto tranne la musica")
		r.pause_box.steer_buttons[2].pressed.emit()
		await steps(3)
		check(Settings.v.gyro and r.pause_box.needle != null and Rect2(Vector2.ZERO, view).encloses(r.pause_box.find_child("Card", true, false).get_global_rect()), "il giroscopio si accende dalla pausa e le sue regolazioni ci stanno")
		r.toggle_pause()
		check(not AudioServer.is_bus_mute(bus), "riprendendo i suoni tornano")
		r.queue_free()
		await process_frame
	root.size = Vector2i(3120, 1440)
	var m: Node = load("res://game/main.tscn").instantiate()
	root.add_child(m)
	await process_frame
	await process_frame
	for i in 4:
		m.page.show_step(i)
		await process_frame
		await process_frame
		var full: Vector2 = m.page.get_viewport_rect().size
		var out := []
		for c: Control in m.page.find_children("*", "Control", true, false):
			if c is Button or c is Slider or c is Label:
				if c.is_visible_in_tree() and not Rect2(Vector2.ZERO, full).grow(1).encloses(c.get_global_rect()):
					out.append(c.name)
		check(out.is_empty(), "menu, passo %d: tutto dentro lo schermo %s" % [i + 1, out])
	for go: String in ["friends"]:
		m.call(go)
		await process_frame
		await process_frame
		var area: Vector2 = m.box.get_viewport_rect().size
		check(Rect2(Vector2.ZERO, area).encloses(m.box.get_global_rect()), "schermata %s tutta visibile: %s su %s" % [go, m.box.get_global_rect(), area])
	m.net.close()
	print("PROVE FALLITE: %d" % bad)
	quit(bad)

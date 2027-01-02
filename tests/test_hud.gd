extends SceneTree
## I tre stili dell'HUD: tutto dentro lo schermo e non accavallato, scritte che stanno nei riquadri, scelta dalle opzioni e dalla pausa,
## Personalizza (trascinare, grandezza, trasparenza, ripristino) e comandi che rispondono nel posto nuovo.

var bad := 0
func check(ok: bool, what: String) -> void:
	bad += int(not ok)
	print(("  ok   " if ok else "  FALLITA  ") + what)

func finger(i: int, p: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i; e.position = p; e.pressed = down
	root.push_input(e, true)

func mouse(p: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.position = p; e.global_position = p; e.pressed = down
	root.push_input(e, true)

func drag(from: Vector2, to: Vector2) -> void:
	mouse(from, true)
	for q in 4:
		var e := InputEventMouseMotion.new()
		e.button_mask = MOUSE_BUTTON_MASK_LEFT
		e.position = from.lerp(to, (q + 1) / 4.0); e.global_position = e.position
		root.push_input(e, true)
	mouse(to, false)

func frames(n := 3) -> void:
	for q in n: await process_frame

func _init() -> void:
	run()

func run() -> void:
	await process_frame
	Catalog.ensure()
	Settings.v.auto_gas = true; Settings.v.gyro = false; Settings.v.steer_mode = 1; Settings.v.standings = true
	check(HudLayout.style() == "fascia", "di base c'e' la Fascia unica")
	places()
	words()
	await extremes()
	await race("gara")
	await race("allenamento")
	await race("tempo")
	await race("granpremio")
	await race("squadre")
	await menu()
	print("PROVE FALLITE: %d" % bad)
	quit(bad)

## Posti di partenza, su schermi di varie proporzioni.
func places() -> void:
	for st: String in HudLayout.STYLES:
		for auto: bool in [true, false]:
			for mode in 2:
				Settings.v.auto_gas = auto; Settings.v.steer_mode = mode
				for area: Vector2 in [Vector2(1600, 720), Vector2(1600, 738), Vector2(1600, 1000), Vector2(1780, 720)]:
					for solo: bool in [false, true]:
						var all := HudLayout.spec(st, solo)
						var ids := HudLayout.ids(st).filter(func(id: String) -> bool: return not solo or id != "classifica")
						var wrong := []
						for id: String in ids:
							var e: Array = all[id]
							var c: Vector2 = (e[0] as Vector2) * area + e[1]
							var r := Rect2(c - e[2] * 0.5, e[2])
							if not Rect2(Vector2.ZERO, area).encloses(r): wrong.append(id + " fuori")
							for o: String in ids:
								if o <= id: continue
								var f: Array = all[o]
								var d: Vector2 = (f[0] as Vector2) * area + f[1]
								var both := id in HudLayout.TOUCH and o in HudLayout.TOUCH
								if c.distance_to(d) < (e[2].x + f[2].x) * 0.5 if both else r.intersects(Rect2(d - f[2] * 0.5, f[2])): wrong.append(id + " su " + o)
						if not wrong.is_empty() or area.x > 1700 and solo:
							check(wrong.is_empty(), "%s, gas %s, %s, %s: %s" % [st, "automatico" if auto else "manuale", "frecce" if mode == 1 else "slider", area, wrong if wrong else "ogni cosa al suo posto"])
	Settings.v.auto_gas = true; Settings.v.steer_mode = 1

## Le scritte piu' lunghe possibili stanno nei loro riquadri.
func words() -> void:
	var w := HudSkin.wide
	var all := [
		["fascia: 20° a rischio", w.call("20°", 62) + 10.0 + w.call("a rischio", 30), 190.0],
		["fascia: Giro 6", w.call("Giro 6", 30) + 128.0, 226.0],
		["fascia: Giro 12 di 12", w.call("Giro 12 di 12", 32), 226.0],
		["fascia: tempo", HudSkin.clock_wide("12:48.88", 42), 196.0],
		["fascia: tempo in allenamento", HudSkin.clock_wide("0:58.88", 56), 224.0],
		["fascia: Giro 99", w.call("Giro 99", 34), 132.0],
		["fascia: record", w.call("Record", 30) + 10.0 + HudSkin.clock_wide("1:48.88", 32), 250.0],
		["fascia: record mancante", w.call("Record ancora da fare", 30), 250.0],
		["pulito: giro", w.call("Giro 3 di 12", 32), 156.0],
		["pulito: nome", w.call("Capitan", 27), 106.0],
		["pulito: posizione", w.call("20°", 124) + 14.0 + w.call("a rischio", 34), 300.0],
		["fumetto: posizione", w.call("3°", 112) + 4.0 + w.call("/8", 36), 172.0],
		["fumetto: posizione a due cifre", w.call("20°", 86) + 4.0 + w.call("/20", 36), 176.0],
		["fumetto: giro", w.call("Giro 3/12", 36), 176.0],
		["fumetto: tempo", HudSkin.clock_wide("1:48.88", 36), 172.0],
		["fumetto: tempo in allenamento", HudSkin.clock_wide("0:58.88", 76), 282.0],
		["fumetto: giro in allenamento", w.call("Giro 99", 36), 136.0],
		["fumetto: record mancante", 24.0 + w.call("Record ancora da fare", 30), 286.0],
	]
	var out := []
	for q: Array in all:
		if q[1] > q[2]: out.append("%s %.0f > %.0f" % q)
	check(out.is_empty(), "le scritte stanno nei riquadri %s" % [out])
	var tight := []
	for st: String in HudLayout.STYLES: # il nome deve stare nella parte bassa del cerchio
		for id: String in HudSkin.WORDS:
			var r: float = HudLayout.spec(st)[id][2].x * 0.5
			var low := r * 0.32 + HudSkin.word_size(id) * 0.9
			if low >= r or w.call(HudSkin.WORDS[id], HudSkin.word_size(id)) * 0.5 > sqrt(r * r - low * low): tight.append(st + " " + id)
	check(tight.is_empty(), "i nomi dei pulsanti stanno nei cerchi %s" % [tight])
	var long := []
	for c: Dictionary in Catalog.characters:
		if w.call(HudSkin.short_name(c.nome), 28) > 114.0: long.append(c.nome)
	check(long.is_empty(), "i nomi dei piloti stanno nelle righe %s" % [long])

## Ogni elemento si disegna anche nei casi rari: qui un errore si vede nel registro.
func extremes() -> void:
	var drawn := [0]
	for st: String in HudLayout.STYLES:
		var line := {"kind": "gara", "big": "12°", "of": "su 20", "short": "/20", "risk": 1, "lap": 9, "laps": 12, "time": "1:12.48", "record": ""}
		var solo := line.merged({"kind": "solo", "risk": 0, "lap": 3}, true)
		var far := line.merged({"kind": "metri", "risk": 0, "lap": 0, "time": "1240 m", "record": "2310 m"}, true)
		var row := {"place": 12, "who": 3, "name": "Biscotto", "more": "1:12.48", "own": false, "team": 1, "cut": true}
		var cases := {"fascia": [line, solo, far, solo.merged({"record": "0:41.20"}, true)], "posizione": [line, solo, far], "giro": [line, solo], "tempo": [line, solo, far],
			"classifica": [[row, row.merged({"own": true, "team": -1}, true)]], "centro": [{"conto": "4.2", "caldo": 1, "dono": "+6.1"}, {"scia": 1.0, "scatto": true}, {"punti": [12, 9]}],
			"item": [{"lit": true, "item": "", "n": 0, "left": 0.2, "blink": true}, {"lit": false, "item": "tris", "n": 3, "left": 0.0, "blink": false}],
			"drift": [{"lit": true, "charge": 0.6, "level": 2, "stunt": true, "beat": 0.4}], "sterzo": [{"side": -1}, {"side": 1}], "sx": [{"lit": true}], "slider": [{"knob": -1.0}]}
		for id: String in HudLayout.spec(st):
			for d: Variant in cases.get(id, [HudSkin.sample(st, id), {"lit": true}] if id in HudLayout.TOUCH or id == "dx" else [HudSkin.sample(st, id)]):
				var p := HudPiece.new(id)
				root.add_child(p)
				p.arrange(st, Vector2(1600, 720), HudLayout.spec(st)[id])
				p.feed(d)
				p.draw.connect(func() -> void: drawn[0] += 1)
				await process_frame
				await process_frame
				p.free()
	check(drawn[0] > 70, "disegnati %d casi" % drawn[0])

## Una gara vera per modalita': ogni stile si disegna e i dati sono quelli giusti.
func race(mode: String) -> void:
	var opt := {"track": 0, "character": 7, "kart": 0, "cc": "100", "bot_level": 1, "mode": mode, "laps": 0, "cup": 0, "picks": [], "team": 0}
	var r := Race.new()
	root.add_child(r)
	if mode == "allenamento": r.practice({"track": 0, "character": 7, "kart": 0, "cc": "100", "train_cubes": false, "ghost": false})
	else: r.begin(Race.solo(opt, 5), Race.solo(opt, 5).grid.find_custom(func(g: Dictionary) -> bool: return g.uid == "io"))
	r.set_physics_process(false)
	r.world.tick = 400; r.world.time = 400 * RaceWorld.DT - RaceWorld.COUNTDOWN # semaforo gia' andato via
	r.touch.countdown = false
	for st: String in HudLayout.STYLES:
		HudLayout.choose(st)
		r.gui.threat = {"id": "girandola", "near": 0.5}
		await frames(4)
		r.touch.sample(1.0 / 60.0)
		await frames(2)
		var p: Dictionary = r.gui.pieces
		var big: HudPiece = p.fascia if st == "fascia" else p.posizione
		var kind: String = {"allenamento": "solo", "tempo": "metri"}.get(mode, "gara")
		check(big.visible and big.data.kind == kind and p.mappa.visible and p.mappa.track.size() > 10, "%s, %s: numeri e minimappa" % [mode, HudLayout.STYLES[st]])
		if kind == "gara":
			var rows: Array = p.classifica.data
			var me := rows.filter(func(q: Dictionary) -> bool: return q.own)
			check(p.classifica.visible and rows.size() == (5 if st == "fascia" else (3 if st == "fumetto" or r.world.alone else mini(2, r.gui.shown().size()))) and (me.size() == 1) == (st != "pulito" or r.world.alone), "%d righe in classifica" % rows.size())
			check(big.data.big == "%d°" % (r.world.order.find(r.mine) + 1), "posizione %s" % big.data.big)
			var inside := true
			for d: Array in p.mappa.data: inside = inside and Rect2(Vector2.ZERO, HudSkin.MAP).has_point(d[0])
			check(inside and p.mappa.data.size() == r.world.karts.size(), "tutti i kart dentro la minimappa")
		else:
			check(not p.classifica.visible and (p.centro.visible == (mode == "tempo")), "da soli niente classifica")
		check(not r.touch.pieces.gas.visible and not r.touch.buttons().has("gas"), "col gas automatico il pulsante sparisce dopo il via")
		r.touch.countdown = true
		check(r.touch.buttons().has("gas"), "ma prima del via c'e', per lo scatto")
		r.touch.countdown = false
	if mode == "squadre": check(r.gui.pieces.centro.visible and r.gui.pieces.centro.data.has("punti"), "punti delle squadre")
	if mode == "gara": await pause(r)
	HudLayout.choose("fascia")
	r.queue_free()
	await frames()

## Dalla pausa: HUD, stile, Personalizza; poi i comandi rispondono dove sono stati messi.
func pause(r: Race) -> void:
	HudLayout.choose("fumetto")
	await frames()
	r.toggle_pause()
	await frames()
	r.pause_box.find_child("HudOpen", true, false).pressed.emit()
	await frames()
	var p: HudPanel = r.pause_box.get_node("Hud")
	var view := root.get_visible_rect()
	check(r.pad_scope() == p and view.encloses(p.find_child("HudCard", true, false).get_global_rect()), "dalla pausa si apre HUD, tutto dentro lo schermo")
	p.tiles.pulito.pressed.emit()
	check(HudLayout.style() == "pulito", "si sceglie Pulito")
	p.edit()
	await frames()
	var e: HudEditor = p.get_node("Editor")
	check(r.pad_scope() == e and view.encloses(e.panel.get_global_rect()), "Personalizza: riquadro dentro lo schermo")
	check(e.clashes().is_empty(), "nessun comando accavallato in partenza")
	var b: Rect2 = e.preview.pieces.drift.bounds()
	var to := Vector2(view.size.x * 0.5, 300)
	drag(b.get_center() + Vector2(20, 10), to + Vector2(20, 10))
	check(e.at == "drift" and e.panel.visible and e.preview.pieces.drift.bounds().get_center().distance_to(to) < 1.0, "trascinato Drift in mezzo allo schermo")
	check(not e.panel.get_rect().intersects(e.preview.pieces.drift.bounds()), "il riquadro si sposta e non lo copre")
	e.sizes.value = 1.5
	e.fades.value = 0.6
	await frames()
	b = e.preview.pieces.drift.bounds()
	check(is_equal_approx(b.size.x, 184.0 * 1.5) and is_equal_approx(e.preview.pieces.drift.modulate.a, 0.4), "grande il 150%, trasparente al 60%")
	drag(b.get_center(), Vector2(-500, -500))
	check(view.encloses(e.preview.pieces.drift.bounds().grow(-0.5)), "non si puo' portare fuori dallo schermo")
	drag(e.preview.pieces.drift.bounds().get_center(), to)
	mouse(b.get_center(), true); mouse(b.get_center(), false)
	check(e.preview.pieces.drift.bounds().get_center().distance_to(to) < 1.0, "fra due sovrapposti si trascina quello scelto")
	e.pick("posizione")
	e.move_to(Vector2(800, 640))
	e.pick("sx"); e.move_to(Vector2(200, 300))
	e.pick("dx"); e.move_to(Vector2(view.size.x - 200, 300))
	e.close()
	p.close()
	await frames()
	Settings.v.hud_custom = {}
	Settings.load_file()
	check(HudLayout.custom("pulito", "drift")[2] == 1.5 and HudLayout.custom("fumetto", "drift") == [0.0, 0.0, 1.0, 1.0], "resta salvato sul telefono, e gli altri stili non cambiano")
	HudLayout.version += 1
	r.toggle_pause()
	await frames()
	r.touch.sample(1.0 / 60.0)
	check(r.gui.pieces.posizione.bounds().get_center().distance_to(Vector2(800, 640)) < 1.0, "la posizione si legge nel posto nuovo")
	check(r.touch.buttons().drift[0].distance_to(to) < 1.0 and is_equal_approx(r.touch.buttons().drift[1], 138.0), "in gara Drift e' nel posto nuovo, grande uguale")
	finger(0, to + Vector2(120, 0), true)
	check(r.touch.sample(1.0 / 60.0).drift, "e risponde li'")
	finger(0, to, false)
	finger(1, r.touch.arrow(1), true)
	for q in 40: r.touch.sample(1.0 / 60.0)
	check(r.touch.inp.steer == 1.0, "freccia destra portata dall'altra parte: sterza a destra")
	finger(1, Vector2.ZERO, false)
	finger(1, r.touch.arrow(-1), true)
	for q in 60: r.touch.sample(1.0 / 60.0)
	check(r.touch.inp.steer == -1.0, "freccia sinistra: a sinistra")
	finger(1, Vector2.ZERO, false)
	finger(1, Vector2(view.size.x * 0.5, 690), true)
	check(r.touch.steer_touch < 0, "con le frecce ai due lati un tocco in mezzo non sterza")
	finger(1, Vector2.ZERO, false)
	HudLayout.reset("pulito")
	r.touch.sample(1.0 / 60.0)
	check(r.touch.buttons().drift[1] == 92.0, "Ripristina tutto rimette i posti di partenza")

## Dalle opzioni del menu, con il tasto indietro.
func menu() -> void:
	var main: Node = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	Settings.v.steer_mode = 0 # dopo: la schermata rilegge le preferenze
	await frames()
	main.menu(0)
	await frames()
	var m: MenuFlow = main.page
	m._open_options()
	await frames()
	var view := root.get_visible_rect()
	var out := []
	for c: Control in m.options.find_children("*", "Control", true, false):
		if (c is Button or c is Slider or c is Label) and c.is_visible_in_tree() and not view.encloses(c.get_global_rect()): out.append(c.name)
	check(out.is_empty(), "opzioni: tutto dentro lo schermo %s" % [out])
	m.options.find_child("HudOpen", true, false).pressed.emit()
	await frames()
	var p: HudPanel = m.get_node("Hud")
	p.edit()
	await frames()
	check(m.pad_scope() == p.get_node("Editor") and p.get_node("Editor").preview.pieces.has("slider"), "dalle opzioni si personalizza, slider compreso")
	m.previous()
	check(m.has_node("Hud") and m.pad_scope() == p, "indietro: si torna alla scelta")
	m.previous()
	check(not m.has_node("Hud") and is_instance_valid(m.options), "indietro: si torna alle opzioni")
	main.queue_free()
	await frames()

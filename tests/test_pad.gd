extends SceneTree
## Gamepad: dal menu alla gara, pausa e ritorno, usando soltanto eventi di un pad. Poi tasti cambiati, assi strani, pad-tastiera e schermata iniziale.

var bad := 0
var main: Node

func check(ok: bool, what: String) -> void:
	bad += int(not ok)
	print(("  ok   " if ok else "  FALLITA  ") + what)

func _init() -> void:
	run()

func frames(n := 3) -> void:
	for q in n:
		await process_frame

func button(i: int, down: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.device = 3; e.button_index = i as JoyButton; e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func axis(i: int, v: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.device = 3; e.axis = i as JoyAxis; e.axis_value = v
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func key(k: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = k; e.physical_keycode = k; e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func tap(i: int) -> void:
	button(i, true)
	await frames()
	button(i, false)
	await frames()

func pad() -> Pad:
	return main.get_node("Pad")

func on(id: String) -> bool:
	return is_instance_valid(pad().at) and pad().at.name == id

## Ogni elemento della schermata si raggiunge con le quattro direzioni partendo da quello iniziale.
func reach(scope: Control) -> Array:
	var all := Pad.choices(scope)
	var got := {pad().at: true}
	var todo := [pad().at]
	while not todo.is_empty():
		var c: Control = todo.pop_back()
		for d: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var to := Pad.neighbour(c, all, d)
			if to and not got.has(to):
				got[to] = true
				todo.append(to)
	return all.filter(func(c: Control) -> bool: return not got.has(c)).map(func(c: Control) -> String: return str(c.name) + " " + (c.text if c is Button else ""))

func run() -> void:
	await process_frame
	root.size = Vector2i(2340, 1080)
	for k: Array in [["character", 0], ["kart", 0], ["track", 0], ["mode", "gara"], ["pad", {}], ["pads", {}], ["pad_type", "auto"], ["auto_gas", false], ["gyro", false], ["steer_mode", 1], ["laps", 0], ["nome", "Prova"]]:
		Settings.put(k[0], k[1])
	main = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await frames()
	await menus()
	await race()
	await change_keys()
	await types()
	await rooms()
	main.queue_free()
	await frames()
	await title()
	print("PROVE FALLITE: %d" % bad)
	quit(bad)

func menus() -> void:
	print("== menu")
	var m: MenuFlow = main.page
	check(not Pad.active and pad().at == null, "senza pad non si vede nessuna selezione")
	button(12, true); await frames(); button(12, false); await frames()
	check(Pad.active and is_instance_valid(pad().at), "al primo tocco del pad compare la selezione")
	pad().at = m.find_child("OptionsOpen", true, false)
	var lost := reach(m)
	check(lost.is_empty(), "passo 1: tutto raggiungibile %s" % [lost])
	await tap(0)
	check(is_instance_valid(m.options) and m.options.is_ancestor_of(pad().at), "la conferma apre le opzioni e la selezione ci entra")
	lost = reach(m.options)
	check(lost.is_empty(), "opzioni: tutte raggiungibili %s" % [lost])
	await tap(1)
	check(m.options == null and on("OptionsOpen"), "indietro chiude il riquadro e si torna dov'era")
	await tap(0)
	pad().at = m.find_child("PadOpen", true, false)
	await tap(0)
	check(m.pad_scope() is PadPanel and reach(m.pad_scope()).is_empty(), "comandi del gamepad aperti e raggiungibili")
	var view := root.get_visible_rect()
	check(Pad.choices(m.pad_scope()).all(func(c: Control) -> bool: return view.encloses(c.get_global_rect())), "e tutti dentro lo schermo")
	await tap(1)
	check(m.pad_scope() == m.options, "indietro li chiude e si torna alle opzioni")
	check(Pad.choices(m).all(func(c: Control) -> bool: return view.encloses(c.get_global_rect())), "il menu sta ancora nello schermo")
	var s: Slider = m.find_children("*", "HSlider", true, false)[0]
	var was := s.value
	pad().at = s
	await tap(13)
	check(s.value < was, "volume regolato con la croce: %.2f -> %.2f" % [was, s.value])
	s.value = was
	await tap(1)
	check(m.pad_scope() == m, "e da lì al menu")
	pad().at = m.forward
	for i in 3:
		await tap(0)
		check(m.step == i + 1 and on("Next"), "passo %d, pronti ad andare avanti" % (i + 2))
		lost = reach(m)
		check(lost.is_empty(), "tutto raggiungibile %s" % [lost])
	await tap(1)
	check(m.step == 2, "indietro: un passo")
	pad().at = m.choice_buttons[0]
	button(14, true)
	await frames(2)
	check(pad().at == m.choice_buttons[1], "croce a destra: il kart accanto")
	button(14, false)
	await frames()
	pad().at = m.choice_buttons[0]
	axis(1, 0.9); await frames(2); axis(1, 0.0); await frames()
	check(pad().at == m.choice_buttons[5], "levetta giù: la riga sotto")
	await tap(0)
	check(int(Settings.v.kart) == 5, "conferma: kart scelto")
	pad().at = m.forward
	await tap(0)

func race() -> void:
	print("== gara")
	await tap(0)
	check(main.race != null, "ENTRA NELLA GARA dal pad")
	var r: Race = main.race
	await frames()
	check(main.pad_scope() == null and pad().at == null, "in gara nessuna selezione")
	r.set_physics_process(false)
	var t: TouchControls = r.touch
	t.countdown = false
	var idle := t.sample(1.0 / 60.0)
	check(not idle.gas and not idle.brake and not idle.drift and not idle.item and idle.steer == 0.0, "pad fermo: nessun comando")
	for q: Array in [[0, "gas"], [1, "brake"], [10, "drift"], [9, "item"], [2, "item"]]:
		button(q[0], true)
		check(t.sample(1.0 / 60.0).get(q[1]), "%s -> %s" % [Pad.label("b%d" % q[0]), q[1]])
		button(q[0], false)
		check(not t.sample(1.0 / 60.0).get(q[1]), "e lasciato si ferma")
	axis(5, 0.9)
	check(t.sample(1.0 / 60.0).gas, "grilletto destro: gas")
	axis(5, 0.0); axis(4, 0.9)
	Settings.v.auto_gas = true
	var b := t.sample(1.0 / 60.0)
	check(b.brake and not b.gas, "grilletto sinistro: freno, anche con il gas automatico")
	axis(4, 0.0)
	check(t.sample(1.0 / 60.0).gas, "poi il gas automatico riprende")
	Settings.v.auto_gas = false
	axis(0, 0.1)
	check(t.sample(1.0 / 60.0).steer == 0.0, "levetta appena storta: dritto")
	axis(0, 0.5)
	var half := t.sample(1.0 / 60.0).steer
	axis(0, -1.0)
	check(half > 0.1 and half < 0.6 and t.sample(1.0 / 60.0).steer == -1.0, "levetta: a metà %.2f, in fondo -1" % half)
	axis(0, 0.0)
	button(14, true)
	var first := t.sample(1.0 / 60.0).steer
	for q in 40: t.sample(1.0 / 60.0)
	check(first > 0.0 and first < 0.5 and t.inp.steer == 1.0, "croce: colpetto %.2f, tenuta 1" % first)
	button(14, false)
	for q in 30: t.sample(1.0 / 60.0)
	check(t.inp.steer == 0.0, "lasciata torna dritto")
	button(3, true)
	check(t.looking(), "guarda dietro")
	button(3, false)
	await tap(6)
	check(r.pause_box != null, "pausa dal pad")
	await frames()
	check(on("Resume"), "la selezione parte da RIPRENDI")
	var lost := reach(r.pause_box)
	check(lost.is_empty(), "pausa: tutto raggiungibile %s" % [lost])
	var view := root.get_visible_rect()
	check(Pad.choices(r.pause_box).all(func(c: Control) -> bool: return view.encloses(c.get_global_rect())), "e tutto dentro lo schermo")
	await tap(1)
	check(r.pause_box == null and main.race == r, "FRENO riprende la gara")
	await tap(6); await tap(6)
	check(r.pause_box == null, "PAUSA due volte: apre e chiude")
	var e := InputEventScreenTouch.new()
	e.position = Vector2(900, 300); e.pressed = true
	root.push_input(e, true)
	check(not Pad.active, "toccando lo schermo tornano i pulsanti")
	e = e.duplicate(); e.pressed = false
	root.push_input(e, true)
	button(0, true); button(0, false)
	Input.joy_connection_changed.emit(3, false)
	await frames()
	check(r.pause_box != null and not Pad.active, "pad scollegato: la gara va in pausa")
	r.toggle_pause()
	r.show_results()
	await tap(12)
	check(main.pad_scope() is ResultsView and is_instance_valid(pad().at) and pad().at.has_meta("principale"), "risultati: si parte dal pulsante principale")
	lost = reach(r.results)
	check(lost.is_empty(), "risultati: tutto raggiungibile %s" % [lost])
	await tap(1)
	await frames(4)
	check(current_scene.scene_file_path == "res://boot/title.tscn", "a gara finita, indietro: alla schermata iniziale")
	change_scene_to_file("res://game/main.tscn")
	await frames(4)
	main = current_scene

func change_keys() -> void:
	print("== tasti cambiati")
	var p := PadPanel.open(main.page)
	await tap(12)
	p._ask("gas")
	await tap(7)
	check(Pad.codes("gas") == ["b7"] and p.waiting == "", "gas su un altro tasto")
	button(7, true)
	check(Pad.held("gas"), "e funziona")
	button(7, false)
	button(0, true)
	check(not Pad.held("gas"), "quello di prima non fa più gas")
	button(0, false)
	await frames()
	check(not is_instance_valid(p) and main.pad_scope() == main.page, "ma nei menu conferma ancora: FATTO chiude")
	p = PadPanel.open(main.page)
	await frames()
	p._ask("drift")
	await tap(9)
	check(Pad.codes("drift") == ["b9"] and Pad.codes("item") == ["b2"], "un tasto già usato passa al comando nuovo")
	axis(7, -1.0)
	p._ask("brake")
	axis(7, -0.98)
	check(p.waiting == "brake", "un grilletto che da fermo sta a -1 non viene preso per sbaglio")
	axis(7, 1.0)
	check(Pad.codes("brake") == ["a7+"] and Pad.held("brake"), "premuto sì")
	axis(7, -1.0)
	check(not Pad.held("brake"), "e lasciato si ferma")
	p._ask("item")
	key(KEY_M, true)
	check(Pad.codes("item") == ["k%d" % KEY_M] and Pad.held("item"), "pad che si presenta come tastiera")
	key(KEY_M, false)
	var file := ConfigFile.new()
	file.load(Settings.PATH)
	check(file.get_value("s", "pads") == Settings.v.pads and Settings.v.pads.has("xbox"), "scelte salvate sul telefono")
	p._reset()
	check(Pad.codes("gas") == Pad.START.gas, "tasti di partenza rimessi")
	p.close()
	axis(7, 0.0)
	for code: String in Pad.codes_all():
		check(Pad.label(code) != "", "%s = %s" % [code, Pad.label(code)])

## PlayStation, Xbox, esterno: nomi, tasti di partenza e modifiche separate.
func types() -> void:
	print("== tipo di pad")
	for q: Array in [["Sony Interactive Entertainment DualSense Wireless Controller", "play"], ["Wireless Controller", "play"], ["PS4 Controller", "play"], ["Xbox Wireless Controller", "xbox"], ["Microsoft X-Box 360 pad", "xbox"], ["GameSir-G8", "esterno"], ["ipega PG-9083S", "esterno"], ["Nintendo Switch Pro Controller", "nintendo"], ["", "xbox"]]:
		check(Pad.kind_of(q[0]) == q[1], "\"%s\" -> %s" % q)
	var p := PadPanel.open(main.page)
	await tap(12)
	check(p.types.size() == 4 and reach(p).is_empty(), "i quattro tipi si raggiungono col pad")
	var view := root.get_visible_rect()
	check(Pad.choices(p).all(func(c: Control) -> bool: return view.encloses(c.get_global_rect())), "e stanno nello schermo")
	for q: Array in [["play", "Croce  o  R2", "Options  o  Share"], ["xbox", "A  o  RT", "Menu  o  Vista"], ["esterno", "A  o  R2", "Start  o  Select"]]:
		pad().at = p.types[q[0]]
		await tap(0)
		check(Settings.v.pad_type == q[0] and p.rows.gas.text.ends_with(q[1]) and p.rows.pause.text.ends_with(q[2]), "%s: gas %s, pausa %s" % [q[0], p.rows.gas.text.get_slice("\n", 1), p.rows.pause.text.get_slice("\n", 1)])
	button(16, true); button(15, true)
	check(Pad.held("gas") and Pad.held("brake"), "esterno: grilletti senza corsa = gas e freno")
	button(16, false); button(15, false)
	await frames()
	check(not is_instance_valid(p), "nei menu L2 torna indietro come il freno")
	p = PadPanel.open(main.page)
	await frames()
	p._ask("drift"); await tap(8)
	check(Pad.codes("drift") == ["b8"], "drift cambiato sull'esterno")
	p._type("play")
	check(Pad.codes("drift") == Pad.START.drift, "la PlayStation tiene il suo")
	p._type("esterno")
	check(Pad.codes("drift") == ["b8"], "tornando all'esterno la modifica c'è ancora")
	p._reset()
	check(Pad.codes("drift") == Pad.START.drift and Pad.codes("gas") == Pad.OWN.esterno.gas, "rimessi i tasti di partenza dell'esterno")
	Settings.v.pads = {}; Settings.v.pad = {"drift": ["b7"]}
	check(Pad.codes("drift") == ["b7"], "chi aveva già cambiato i tasti li ritrova")
	p._reset()
	check(Pad.codes("drift") == Pad.START.drift, "e può rimetterli a posto")
	Settings.put("pad", {}); Settings.put("pads", {}); p._type("auto")
	p.close()

func rooms() -> void:
	print("== amici")
	main.friends()
	await tap(12)
	var lost := reach(main.page)
	check(lost.is_empty(), "amici: tutto raggiungibile %s" % [lost])
	pad().at = main.page.find_children("*", "LineEdit", true, false)[0]
	await tap(0)
	check(pad()._typing(), "conferma sul nome: si scrive")
	pad().at.release_focus()
	await tap(1)
	check(main.page is MenuFlow, "indietro: al menu")
	main.screen("Stanza")
	var got := [-1]
	main.pick(main.box, "Pista", ["uno", "due", "tre"], 0, func(i: int) -> void: got[0] = i)
	main.button("Altro", func() -> void: pass)
	await tap(12)
	var o: OptionButton = main.page.find_children("*", "OptionButton", true, false)[0]
	pad().at = o
	await tap(0)
	check(main.pad_scope() is PickList and on("Voce0"), "stanza: la conferma apre l'elenco, sulla voce attuale")
	await tap(12)
	await tap(0)
	check(got[0] == 1 and o.selected == 1 and main.pad_scope() == main.page and pad().at == o, "giù e conferma: seconda voce (%d)" % got[0])
	await tap(0); await tap(1)
	check(main.pad_scope() == main.page and main.page.name == "Stanza", "indietro chiude solo l'elenco")
	main.menu()

func title() -> void:
	print("== schermata iniziale")
	var t: Control = load("res://boot/title.gd").new()
	root.add_child(t)
	await frames()
	if is_instance_valid(t.popup):
		await tap(0)
	check(not is_instance_valid(t.popup), "conferma chiude le novità")
	await tap(12)
	check(t.chosen == t.play, "la selezione parte da GIOCA")
	for q in 3: await tap(12)
	check(t.chosen == t.news, "giù fino a NOVITÀ")
	await tap(0)
	check(is_instance_valid(t.popup), "conferma le apre")
	await tap(1)
	check(not is_instance_valid(t.popup), "indietro le chiude")
	axis(1, -1.0); axis(1, 0.0)
	check(t.chosen != t.news, "anche con la levetta")
	t.queue_free()

extends SceneTree
## Percorre i menu come chi gioca: avanti, indietro, scelte che restano, gara e stanza che le ricevono. Il layout lo prova test_touch.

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

## Tocca davvero il punto dello schermo in cui sta il pulsante: se e' coperto, spento o fuori posto non succede nulla.
func tap(b: Control) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = b.get_global_rect().get_center(); e.global_position = e.position
		e.pressed = down
		root.push_input(e, true)
	await frames()

func find(id: String) -> Control:
	return main.page.find_child(id, true, false)

## Pulsante con questo testo (o che comincia cosi').
func by_text(s: String) -> Button:
	for b: Button in main.page.find_children("*", "Button", true, false):
		if b.text.begins_with(s) and b.is_visible_in_tree():
			return b
	return null

func chosen(list: Array) -> Array:
	var out := []
	for i in list.size():
		if list[i].get_theme_stylebox("normal").bg_color == MenuStyle.ACCENT:
			out.append(i)
	return out

func run() -> void:
	await process_frame
	root.size = Vector2i(2340, 1080)
	Settings.put("character", 0); Settings.put("kart", 0); Settings.put("track", 0); Settings.put("cc", "100"); Settings.put("standings", true)
	main = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await frames()
	var m: MenuFlow = main.page

	print("== avanti, scegliendo")
	check(m.step == 0 and find("Back").disabled and by_text("PILOTA").disabled, "si parte dal primo passo: niente indietro, niente salti in avanti")
	await tap(by_text("150 cc"))
	await tap(by_text("Classifica in gara"))
	check(Settings.v.cc == "150" and not Settings.v.standings, "cilindrata e classifica cambiate con un tocco")
	await tap(find("Next"))
	check(m.step == 1, "passo 2: pilota")
	await tap(find("Choice5"))
	await tap(find("Next"))
	check(m.step == 2 and Settings.v.character == 5 and Settings.v.kart == 0, "passo 3: kart, e la scelta del pilota non tocca il kart")
	await tap(find("Choice7"))
	await tap(find("Next"))
	check(m.step == 3 and Settings.v.kart == 7 and Settings.v.character == 5, "passo 4: circuito, e la scelta del kart non tocca il pilota")
	for i in Catalog.tracks.size():
		await tap(find("Track%d" % i))
		if Settings.v.track != i or chosen(m.circuit_buttons) != [i] or m.scenic_title.text != str(Catalog.tracks[i].nome).to_upper():
			check(false, "circuito %d: scelto %s, evidenziato %s, titolo %s" % [i, Settings.v.track, chosen(m.circuit_buttons), m.scenic_title.text])
	await tap(find("Track3"))
	check(Settings.v.track == 3, "ogni circuito si sceglie e mostra il suo nome")

	print("== indietro, ritrovando le scelte")
	await tap(find("Back"))
	check(m.step == 2 and chosen(m.choice_buttons) == [7] and m.detail_name.text == str(Catalog.karts[7].nome).to_upper(), "kart ancora scelto")
	await tap(find("Back"))
	check(m.step == 1 and chosen(m.choice_buttons) == [5] and m.detail_name.text == str(Catalog.characters[5].nome).to_upper(), "pilota ancora scelto")
	await tap(find("Back"))
	check(m.step == 0 and by_text("Classifica in gara").text.ends_with("NO") and "150 cc" in m.nav_status.text, "impostazioni ancora scelte")

	print("== altri modi di muoversi")
	await tap(find("Next"))
	await tap(find("Choice0"))
	await tap(by_text("‹   PRECEDENTE"))
	check(Settings.v.character == Catalog.characters.size() - 1, "prima del primo pilota c'e' l'ultimo")
	await tap(by_text("SUCCESSIVO"))
	check(Settings.v.character == 0, "e dopo l'ultimo il primo")
	await tap(find("Choice5"))
	await tap(find("Next"))
	main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await frames()
	check(main.page == m and m.step == 1, "tasto indietro di Android: un passo, senza uscire dal menu")
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE; esc.pressed = true
	root.push_input(esc)
	await frames()
	check(m.step == 0, "Esc: un passo")
	await tap(find("Next")); await tap(find("Next")); await tap(find("Next"))
	await tap(by_text("CONFIGURA"))
	check(m.step == 0, "dalla barra in alto si torna al primo passo")
	for k: String in ["character", "kart", "track", "cc", "standings"]:
		var file := ConfigFile.new()
		file.load(Settings.PATH)
		check(file.get_value("s", k) == Settings.v[k], "salvato sul telefono: %s = %s" % [k, Settings.v[k]])

	print("== gara e ritorno")
	for i in 3:
		await tap(find("Next"))
	await tap(find("Next"))
	var r: Race = main.race
	check(r != null, "la gara parte")
	if r == null:
		quit(bad)
		return
	check(r.world.track.data.id == Catalog.tracks[3].id and r.grid_info[r.mine].character == 5 and r.grid_info[r.mine].kart == 7, "con circuito, pilota e kart scelti")
	check(is_equal_approx(r.me().specs.vmax, KartSpecs.make(Catalog.characters[5], Catalog.karts[7], "150").vmax), "alla cilindrata scelta")
	r.quit_race.emit()
	await frames()
	check(main.race == null and main.page is MenuFlow and [Settings.v.character, Settings.v.kart, Settings.v.track, Settings.v.cc] == [5, 7, 3, "150"], "uscendo si torna al menu con le stesse scelte")

	print("== stanza")
	await tap(find("ModeMulti"))
	for i in 4:
		await tap(find("Next"))
	check(main.page.name == "Amici" and main.race == null, "in multiplayer l'ultimo passo porta agli amici, non in gara")
	await tap(by_text("CREA UNA STANZA"))
	var net: Net = main.net
	check(main.page.name == "Stanza" and net.setup.track == 3 and net.setup.cc == "150", "la stanza nasce con circuito e cilindrata scelti")
	check(net.profile.character == 5 and net.profile.kart == 7, "e con pilota e kart scelti")
	await tap(by_text("Esci dalla stanza"))
	check(main.page is MenuFlow and not net.online and Settings.v.track == 3, "uscendo dalla stanza si torna al menu")
	print("PROVE FALLITE: %d" % bad)
	quit(bad)

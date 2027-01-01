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
		if b.text.begins_with(s) and not b.is_queued_for_deletion() and b.is_visible_in_tree():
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
	Settings.put("character", 0); Settings.put("kart", 0); Settings.put("track", 0); Settings.put("cc", "100"); Settings.put("standings", true); Settings.put("laps", 0); Settings.put("mode", "gara")
	main = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await frames()
	var m: MenuFlow = main.page

	print("== avanti, scegliendo")
	check(m.step == 0 and by_text("‹   SCHERMATA INIZIALE") != null and find("Home") == null and by_text("PILOTA").disabled, "si parte dal primo passo: un solo pulsante per la schermata iniziale, niente salti in avanti")
	await tap(by_text("150"))
	await tap(find("OptionsOpen"))
	await tap(by_text("Classifica durante la gara"))
	await tap(find("OptionsClose"))
	check(find("Options") == null and Settings.v.cc == "150" and not Settings.v.standings, "cilindrata e classifica cambiate con un tocco")
	await tap(find("Next"))
	check(m.step == 1, "passo 2: pilota")
	await tap(find("Choice5"))
	check(m.showroom.mode == 1 and m.showroom.model.legs.size() == 2 and m.showroom.model.wheels.is_empty(), "sul palco il pilota da solo, in piedi: niente kart")
	var arm: Vector3 = m.showroom.model.arms[0].rotation
	await frames(6)
	check(m.showroom.model.arms[0].rotation != arm, "e si muove")
	await tap(find("Next"))
	check(m.showroom.mode == 2 and m.showroom.model.driver.visible and not m.showroom.model.wheels.is_empty(), "poi il kart, con il pilota scelto dentro")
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

	check(m.laps_text.text == "3 GIRI", "giri: si parte dal numero consigliato")
	await tap(find("Track9"))
	check(m.laps_text.text == "2 GIRI", "che cambia con la pista")
	await tap(find("Track3"))
	for i in 9: await tap(find("LapsMore"))
	check(Settings.v.laps == 9 and find("LapsMore").disabled, "al massimo 9")
	for i in 10: await tap(find("LapsLess"))
	check(Settings.v.laps == 1 and find("LapsLess").disabled and m.laps_text.text == "1 GIRO", "almeno 1")
	await tap(find("LapsMore")); await tap(find("LapsMore"))
	check(Settings.v.laps == 0, "tornando al consigliato si segue di nuovo la pista")
	await tap(find("LapsMore")); await tap(find("LapsMore"))
	await tap(find("Track9"))
	check(m.laps_text.text == "5 GIRI", "i giri scelti restano cambiando pista")
	await tap(find("Track3"))
	check(Rect2(Vector2.ZERO, root.get_visible_rect().size).encloses(find("Next").get_global_rect()), "tutto dentro lo schermo")

	print("== indietro, ritrovando le scelte")
	await tap(find("Back"))
	check(m.step == 2 and chosen(m.choice_buttons) == [7] and m.detail_name.text == str(Catalog.karts[7].nome).to_upper(), "kart ancora scelto")
	await tap(find("Back"))
	check(m.step == 1 and chosen(m.choice_buttons) == [5] and m.detail_name.text == str(Catalog.characters[5].nome).to_upper(), "pilota ancora scelto")
	await tap(find("Back"))
	check(m.step == 0 and "150 cc" in m.nav_status.text, "impostazioni ancora scelte")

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
	await tap(by_text("GARA"))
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
	check(is_equal_approx(r.me().specs.vmax, KartSpecs.make(Catalog.karts[7], "150").vmax), "alla cilindrata scelta")
	check(r.world.laps() == 5, "con i giri scelti")
	r.quit_race.emit()
	await frames()
	check(main.race == null and main.page is MenuFlow and [Settings.v.character, Settings.v.kart, Settings.v.track, Settings.v.cc] == [5, 7, 3, "150"], "uscendo si torna al menu con le stesse scelte")

	print("== allenamento")
	check(not by_text("Cubi"), "la scelta dei cubi compare solo in allenamento")
	await tap(find("Mode_allenamento"))
	check(chosen(main.page.mode_buttons) == [7] and main.page.mode_name.text == "ALLENAMENTO", "scelta la modalita' si accende solo il suo riquadro")
	var cubes_were: bool = Settings.v.train_cubes
	await tap(by_text("Cubi"))
	check(Settings.v.train_cubes != cubes_were and Rect2(Vector2.ZERO, root.get_visible_rect().size).encloses(find("Next").get_global_rect()), "cubi scelti con un tocco, tutto dentro lo schermo")
	Settings.put("train_cubes", false)
	for i in 3:
		await tap(find("Next"))
	check(find("LapsMore") == null, "in allenamento i giri non si scelgono: sono liberi")
	await tap(find("Times"))
	check(main.page.find_child("Tempi", true, false) != null, "dal circuito si apre la classifica dei tempi")
	main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await frames()
	check(main.page.step == 3 and main.page.find_child("Tempi", true, false) == null, "indietro la chiude e resta sul circuito")
	await tap(find("Next"))
	check(main.race != null and main.race.training and not main.race.cubes and main.race.world.karts.size() == 1, "parte l'allenamento: da soli, senza cubi")
	main.race.again.emit()
	await frames()
	check(main.race != null and main.race.training, "riprova: di nuovo in allenamento")
	main.race.quit_race.emit()
	await frames()
	check(main.page.practice, "tornando al menu l'allenamento resta scelto")

	print("== stanza")
	await tap(find("ModeMulti"))
	for i in 4:
		await tap(find("Next"))
	check(main.page.name == "Amici" and main.race == null, "in multiplayer l'ultimo passo porta agli amici, non in gara")
	await tap(by_text("CREA UNA STANZA"))
	var net: Net = main.net
	check(main.page.name == "Stanza" and net.setup.track == 3 and net.setup.cc == "150", "la stanza nasce con circuito e cilindrata scelti")
	check(net.setup.laps == 5, "e con i giri scelti")
	var rounds: OptionButton = main.page.find_children("*", "OptionButton", true, false).filter(func(o: OptionButton) -> bool: return o.get_item_text(0).begins_with("Consigliati"))[0]
	check(rounds.selected == 5 and rounds.item_count == 10, "chi ospita vede i giri e puo' cambiarli")
	rounds.item_selected.emit(2)
	await frames()
	check(net.setup.laps == 2, "cambiati nella stanza")
	check(net.profile.character == 5 and net.profile.kart == 7, "e con pilota e kart scelti")
	await tap(by_text("Esci dalla stanza"))
	check(main.page.name == "Amici" and not net.online, "uscendo dalla stanza si torna agli amici, a rete chiusa")
	await tap(by_text("CREA UNA STANZA"))
	check(net.online, "e se ne puo' aprire subito un'altra")
	main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await frames()
	check(main.page.name == "Amici" and not net.online, "tasto indietro di Android dalla stanza: agli amici")
	await tap(by_text("Indietro"))
	m = main.page as MenuFlow
	check(m != null and m.step == 3 and m.local_multi and Settings.v.track == 3, "dagli amici si torna al circuito, ancora in multiplayer")

	print("== schermata iniziale e ritorno")
	main.queue_free()
	await frames()
	for way in ["pulsante in alto", "pulsante in basso", "tasto indietro", "Esc"]:
		change_scene_to_file("res://game/main.tscn")
		await frames(4)
		main = current_scene
		m = main.page
		if way == "pulsante in alto":
			await tap(find("ModeMulti"))
			for i in 4:
				await tap(find("Next"))
			await tap(by_text("CREA UNA STANZA"))
			main.back(); await frames()
			main.back(); await frames()
			await tap(find("Home"))
		elif way == "pulsante in basso":
			await tap(find("Back"))
		elif way == "tasto indietro":
			main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
		else:
			root.push_input(esc)
		await frames(4)
		check(current_scene != null and current_scene.scene_file_path == "res://boot/title.tscn" and root.find_children("*", "Net", true, false).is_empty(), way + ": schermata iniziale, senza stanze rimaste aperte")
	var title := current_scene
	title.updater.manifest = {"versione": "0", "byte": 1}
	title._finished("")
	check(title.reopen and "riapri" in title.status.text, "aggiornando dopo aver giocato chiede di riaprire il gioco")
	title.reopen = false
	title._close_news()
	title._play()
	await frames(4)
	m = current_scene.page
	check(m.step == 0 and [Settings.v.character, Settings.v.kart, Settings.v.track, Settings.v.cc] == [5, 7, 3, "150"], "GIOCA riapre il menu con le stesse scelte")
	print("PROVE FALLITE: %d" % bad)
	quit(bad)

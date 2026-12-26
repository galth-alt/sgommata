extends SceneTree
## Una fase della prova di aggiornamento; la lancia tests/update_test.sh sul gioco esportato.

var bad := 0

func check(ok: bool, what: String) -> void:
	bad += int(not ok)
	print(("  ok   " if ok else "  FALLITA  ") + what)

func _init() -> void:
	run()

func until(f: Callable) -> void:
	for i in 1200:
		if f.call(): return
		await process_frame
		OS.delay_msec(5)

func run() -> void:
	await process_frame
	var phase := OS.get_cmdline_user_args()[0]
	var U: GDScript = load("res://boot/updater.gd")
	var old: String = U.current_version()
	if phase == "guasto": # due avvii finiti male
		U.begin("gioco"); U.begin("gioco")
	change_scene_to_file("res://boot/boot.tscn")
	await until(func() -> bool: return current_scene != null and current_scene.name == "Title" and current_scene.mode != "attesa")
	var t: Node = current_scene
	print("  -- ", phase, " (", old, ")")
	match phase:
		"rovinato":
			check(t.popup != null, "primo avvio: le novita' si aprono da sole")
			t._close_news()
			check(t.mode == "nuova" and "99.0.0" in t.update.text, "trova la versione nuova: " + t.update.text)
			t._update()
			await until(func() -> bool: return t.mode != "scarica")
			check(t.update.text == "RIPROVA" and U.current_version() == old, "file corrotto rifiutato: " + t.status.text)
		"aggiorna":
			check(t.popup == null, "novita' gia' viste: non si riaprono")
			t._update()
			await until(func() -> bool: return t.mode != "scarica")
			check(U.current_version() == "99.0.0" and "99.0.0" in t.version.text, "aggiornato: " + t.version.text)
			check(t.popup != null, "novita' della versione nuova mostrate")
			t._close_news()
			await play(t)
		"riavvio":
			check(U.current_version() == "99.0.0", "dopo la riapertura resta la 99.0.0")
			check(t.mode == "controllo" and t.popup == null, "gia' aggiornato: " + t.status.text)
			await play(t)
		"guasto":
			check(U.rolled_back == "99.0.0" and U.current_version() != "99.0.0" and "bloccava" in t.status.text, "versione che si blocca: " + t.status.text)
		"apk":
			check(t.mode == "apk", "guscio troppo vecchio: " + t.update.text)
		"offline":
			check(t.mode == "controllo" and not t.play.disabled and not t.update.disabled, "senza rete si gioca lo stesso: " + t.status.text)
	quit(bad)

func play(t: Node) -> void:
	t._play()
	await until(func() -> bool: return current_scene != null and current_scene.name == "Main")
	check(current_scene.get_meta("prova", "") == "nuova7", "GIOCA apre il codice nuovo, anche con classi aggiunte")
	var c := ConfigFile.new(); c.load("user://update/stato.cfg")
	check(int(c.get_value("prove", "gioco", 0)) == 0 and int(c.get_value("prove", "avvio", 0)) == 0, "avvio riuscito registrato")

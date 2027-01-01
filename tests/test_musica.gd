extends SceneTree
## Musica dei menu (schermata iniziale, menu, silenzio in gara, ritorno) e motori muti fino al semaforo.

var bad := 0

func check(ok: bool, what: String) -> void:
	bad += int(not ok)
	print(("  ok   " if ok else "  FALLITA  ") + what)

func _init() -> void:
	run()

func wait(sec: float) -> void:
	var till := Time.get_ticks_msec() + int(sec * 1000.0)
	while Time.get_ticks_msec() < till:
		await process_frame

func loud(p: AudioStreamPlayer) -> float:
	return db_to_linear(p.volume_db)

func run() -> void:
	await process_frame
	Settings.load_file()
	Settings.put("vol_music", 0.6); Settings.put("mode", "gara"); Settings.put("vol_fx", 0.8)
	change_scene_to_file("res://boot/title.tscn")
	await wait(1.0)
	var m: AudioStreamPlayer = root.get_node("MusicaMenu")
	check(m.playing and not m.stream_paused and loud(m) > 0.1, "schermata iniziale: musica a %.2f" % loud(m))
	change_scene_to_file("res://game/main.tscn")
	await wait(0.3)
	check(root.find_children("MusicaMenu*", "", true, false).size() == 1 and root.get_node("MusicaMenu") == m and not m.stream_paused, "nel menu continua la stessa, senza ripartire")
	Settings.put("vol_music", 0.0)
	await wait(0.8)
	check(m.stream_paused, "volume della musica a zero: tace")
	Settings.put("vol_music", 0.6)
	await wait(0.8)
	check(not m.stream_paused and loud(m) > 0.1, "rialzandolo torna")

	var main := current_scene
	Herald.on = true
	Herald.last = ""
	main.go()
	var top := 0.0
	var seen := 0
	var till := Time.get_ticks_msec() + 60000
	while Time.get_ticks_msec() < till and (main.race == null or main.race.herald != null or main.race.world.time <= -RaceWorld.COUNTDOWN):
		await process_frame
		if main.race:
			seen += 1
			top = maxf(top, maxf(loud(main.race.sound.engine.low), loud(main.race.sound.engine.high)))
	check(seen > 20 and top < 0.01, "riprese della pista: motori muti in %d fotogrammi (%.4f)" % [seen, top])
	check(m.stream_paused and main.race.sound.music.playing, "e si sente solo la musica della pista")
	await wait(0.5)
	check(main.race.world.time < 0.0 and maxf(loud(main.race.sound.engine.low), loud(main.race.sound.engine.high)) > 0.02, "al semaforo i motori si accendono")
	main.race.quit_race.emit()
	await wait(0.8)
	check(not m.stream_paused and loud(m) > 0.1, "uscendo torna la musica del menu")
	Herald.on = false
	print("PROVE FALLITE: %d" % bad)
	quit(bad)

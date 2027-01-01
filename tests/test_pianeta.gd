extends SceneTree
## Pianetino della schermata iniziale: un kart solo, piano, che cambia pilota e veicolo soltanto quando il pianeta lo copre.

var bad := 0

func check(ok: bool, what: String) -> void:
	bad += int(not ok)
	print(("  ok   " if ok else "  FALLITA  ") + what)

func _init() -> void:
	run()

func run() -> void:
	await process_frame
	root.size = Vector2i(2340, 1080)
	var t: Control = load("res://boot/title.tscn").instantiate()
	root.add_child(t)
	for q in 3: await process_frame
	t._close_news()
	await process_frame
	var p: SubViewportContainer = t.planet
	p.set_process(false)
	check(p.names.pilota.size() == 20 and p.names.kart.size() == 20, "piloti e kart pronti: %d e %d" % [p.names.pilota.size(), p.names.kart.size()])
	for f in DirAccess.get_files_at("res://data/"):
		for q: Array in [["characters.json", "pilota"], ["karts.json", "kart"]]:
			if f == q[0]:
				for e: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://data/" + f)):
					if not e.id in p.names[q[1]]: check(false, "manca %s: rilancia tools/make_titolo.gd" % e.id)
	var road: float = p.gone - p.back
	check(road > 2.5 and road < TAU - 0.3, "strada in vista: %.2f radianti, %.0f secondi" % [road, road / p.PACE])
	check(not p.covered(0.0) and p.covered(p.gone) and p.covered(p.back), "in cima si vede, dove sparisce e dove rispunta no")
	var seen := {p.who: true}; var cars := {p.what: true}
	var swaps := 0; var alone := true; var hid := true
	var who: String = p.who; var what: String = p.what; var was: float = p.at
	var screen := root.get_visible_rect().size
	var low := 0.0; var high := INF; var apart := true
	for i in int(21 * road / p.PACE / 0.1):
		p._process(0.1)
		alone = alone and p.rider.get_child_count() == 1
		if p.who != who or p.what != what:
			swaps += 1
			hid = hid and p.covered(was + p.PACE * 0.1) and p.covered(p.at) and p.who != who and p.what != what
			who = p.who; what = p.what
			seen[who] = true; cars[what] = true
		elif p.at < was: hid = false
		was = p.at
		if i < int(road / p.PACE / 0.1):
			var s: Vector2 = p.cam.unproject_position(p.kart.global_position) * screen.y / p.vp.size.y
			low = maxf(low, s.y); high = minf(high, s.y)
			if not p.covered(p.at): apart = apart and s.x > screen.x * 0.42 and s.x < screen.x
	check(swaps >= 20, "cambi: %d" % swaps)
	check(alone, "sempre un kart solo")
	check(hid, "cambiano insieme, e solo quando non si vede")
	check(seen.size() == 20 and cars.size() == 20, "in 20 giri passano tutti: %d piloti, %d kart" % [seen.size(), cars.size()])
	check(high < screen.y * 0.3 and low > screen.y * 0.8, "va da sopra a sotto: da %d a %d su %d" % [high, low, screen.y])
	check(apart, "il kart sta a destra, lontano dai pulsanti")
	for shape: Vector2i in [Vector2i(2340, 1080), Vector2i(1920, 1200), Vector2i(3120, 1440)]:
		root.size = shape
		t.status.text = "Non riesco a controllare gli aggiornamenti. Puoi giocare lo stesso."
		for q in 3: await process_frame
		var view := root.get_visible_rect()
		for b: Control in [t.play, t.update, t.news, t.status, t.version]:
			if not view.encloses(b.get_global_rect()): check(false, "%s: '%s' esce dallo schermo" % [shape, b.text])
		var d: Vector3 = p.disc()
		check(t.play.get_global_rect().end.x < d.x - d.z * 1.05 and d.x + d.z < view.size.x, "%s: pianeta intero, pulsanti liberi" % shape)
	print("PROVE FALLITE: %d" % bad)
	t.queue_free()
	await process_frame
	quit(bad)

extends SceneTree
## Saltino del drift e cono delle squadre: si vedono, e non cambiano la guida.

var bad := 0

func check(ok: bool, what: String) -> void:
	bad += int(not ok)
	print(("  ok   " if ok else "  FALLITA  ") + what)

func _init() -> void:
	run()

func view(w: RaceWorld, ch := 0) -> KartView:
	var v := KartView.new()
	root.add_child(v)
	v.setup(w.karts[0], Catalog.characters[ch], Catalog.karts[0])
	return v

func world() -> RaceWorld:
	var w := RaceWorld.new(Catalog.tracks[0], 1)
	w.add_kart(Catalog.karts[0], "150")
	return w

func run() -> void:
	await process_frame
	Catalog.ensure()
	print("== saltino")
	var w := world()
	var v := view(w)
	w.time = 0.0
	var inp := KartInput.new()
	inp.gas = true
	for q in 420: # conto alla rovescia compreso
		w.step([inp]); v.push(); v.draw_at(1.0, RaceWorld.DT)
	check(v.hop <= 0.0 and v.model.position.y < 0.001, "senza tasto le ruote restano a terra")
	var lands := v.lands
	inp.drift = true
	var high := 0.0
	var ticks := 0
	var shade := 0.0
	for q in 60:
		w.step([inp]); v.push(); v.draw_at(1.0, RaceWorld.DT)
		high = maxf(high, v.model.position.y)
		ticks += int(v.model.position.y > 0.001)
		shade = maxf(shade, absf(v.shade.global_position.y - w.karts[0].loc.h))
	check(high > 0.2 and high < 0.3, "premendo il drift il kart salta: %.2f m" % high)
	check(ticks >= 10 and ticks <= 20 and v.model.position.y < 0.001, "e torna giu' anche tenendo premuto: %.2f s" % (ticks * RaceWorld.DT))
	check(v.lands == lands + 1, "un solo atterraggio")
	check(shade < 0.15, "l'ombra resta a terra")
	inp.drift = false
	w.step([inp]); v.push(); v.draw_at(1.0, RaceWorld.DT)
	inp.drift = true
	w.step([inp]); v.push(); v.draw_at(1.0, RaceWorld.DT)
	check(v.hop > 0.0, "ripremendo salta di nuovo")
	# un kart guidato da un altro telefono: il tasto non si sa, la derapata si'
	var far := world()
	var o := view(far)
	far.karts[0].speed = 20.0
	o.push()
	far.karts[0].drift_dir = 1
	o.push()
	check(o.hop > 0.0, "si vede saltare anche un amico in rete")

	print("== cono delle squadre")
	var low := 9.0
	var top := 0.0
	for ch in Catalog.characters.size():
		for ka in Catalog.karts.size():
			var m := KartView.new()
			root.add_child(m)
			m.setup(far.karts[0], Catalog.characters[ch], Catalog.karts[ka])
			var b := KartBadge.new()
			m.add_child(b)
			b.setup(m, ch % 2)
			low = minf(low, b.position.y - KartBadge.top(m.close))
			top = maxf(top, b.position.y)
			m.free()
	check(low > 0.15 and top < 3.5, "la punta sta sopra la testa di tutti: almeno %.2f m, al massimo a %.2f m da terra" % [low, top])
	var a := KartBadge.cone(0).surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array
	var down := 0.0
	var up := 0.0
	for p in a:
		if p.y < 0.01: down = maxf(down, Vector2(p.x, p.z).length())
		if p.y > KartBadge.TALL - 0.01: up = maxf(up, Vector2(p.x, p.z).length())
	check(down < 0.001 and up > 0.3, "punta in basso, base in alto")
	w.free_refs(); far.free_refs()
	print("PROVE FALLITE: %d" % bad)
	quit(bad)

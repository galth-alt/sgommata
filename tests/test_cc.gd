extends SceneTree
## Cilindrate 500 e 1000: si va davvero piu' forte, i bot finiscono ogni pista e gli oggetti lanciati restano piu' veloci dei kart. Uso: -s tests/test_cc.gd

var bad := 0

func check(ok: bool, what: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FALLITA", what])
	bad += int(not ok)

func _init() -> void:
	Catalog.ensure()
	print("== cilindrate")
	var last := 0.0
	for cc: String in Catalog.phys.cc:
		var s := KartSpecs.make(Catalog.characters[8], Catalog.karts[0], cc)
		check(s.vmax > last, "%s cc: %.0f km/h" % [cc, s.vmax * 3.6])
		last = s.vmax
		var w := RaceWorld.new(Catalog.tracks[0])
		w.add_kart(Catalog.characters[8], Catalog.karts[0], cc)
		for it: Dictionary in Catalog.items:
			if it.has("velocita") and float(it.velocita) * w.pace < s.vmax * 1.2:
				check(false, "%s cc: %s piu' lento dei kart" % [cc, it.nome])
		w.free_refs()
	var level: int = Catalog.phys.bot_levels.size() - 2
	for t in Catalog.tracks.size():
		var line := ""
		var before := INF
		var ok := true
		for cc: String in ["200", "500", "1000"]:
			var r := lap(t, cc, level)
			line += "  %s cc 1o %.1f 8o %.1f muri %d cadute %d fermi %d |" % [cc, r.first, r.last, r.walls, r.falls, r.stuck]
			ok = ok and r.done and r.first < before
			before = r.first
		check(ok, "%-18s%s" % [Catalog.tracks[t].id, line])
	print("PROVE FALLITE: %d" % bad)
	quit(bad)

## Un giro con otto bot.
func lap(track: int, cc: String, level: int) -> Dictionary:
	var data: Dictionary = Catalog.tracks[track].duplicate()
	data.laps = 1
	var w := RaceWorld.new(data, 3)
	var b: Array[BotDriver] = []
	for i in 8:
		w.add_kart(Catalog.characters[(8 + i * 5) % 20], Catalog.karts[i * 3 % 20], cc)
		var d := BotDriver.new()
		d.set_level(level, i, 8)
		d.lane = [-2.5, 2.5, 0.0, -3.5, 3.5, 1.0, -1.0, 0.0][i]
		b.append(d)
	var out := {"walls": 0, "falls": 0, "stuck": 0, "first": INF, "last": 0.0}
	while w.time < 300.0 and not w.finished():
		var ins := []
		for i in 8:
			var had := w.karts[i].events & KartSim.Ev.RESPAWN
			ins.append(b[i].think(w.karts[i], w))
			out.stuck += int(not had and w.karts[i].events & KartSim.Ev.RESPAWN != 0)
		w.step(ins)
		for k in w.karts:
			out.walls += int(k.events & KartSim.Ev.WALL != 0)
			out.falls += int(k.events & KartSim.Ev.FALL != 0)
	out.done = w.finished()
	for k in w.karts:
		if k.finish_time >= 0.0:
			out.first = minf(out.first, k.finish_time)
			out.last = maxf(out.last, k.finish_time)
	w.free_refs()
	return out

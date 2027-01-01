extends SceneTree
## La Gazzosa porta alle spalle del primo ma non lo supera e non lo tocca: ogni pista, cilindrate e distacchi diversi, con il primo guidato da un bot.

const CALM_AFTER := 1.0 ## secondi dopo la fine in cui lo slancio potrebbe ancora far passare

func _init() -> void:
	Catalog.ensure()
	var bad := 0
	for cc: String in ["100", "200", "1000"]:
		var passed := 0
		var touched := 0
		var runs := 0
		var closest := INF
		var ends := []
		var longest := 0.0
		var where := []
		for t in Catalog.tracks.size():
			for start in 4:
				for gap: float in [25.0, 80.0, 160.0]:
					var o := _run(t, cc, start, gap)
					runs += 1
					passed += int(o.passed)
					touched += int(o.touched)
					closest = minf(closest, o.closest)
					longest = maxf(longest, o.secs)
					if gap < 100.0:
						ends.append(o.end)
					if o.passed or o.touched:
						where.append("%s/%d/%d" % [Catalog.tracks[t].id, start, int(gap)])
		ends.sort()
		var ok: bool = passed == 0 and touched == 0 and ends[ends.size() / 2] < 45.0
		bad += int(not ok)
		print("%s  %4s cc: %d prove, primo superato %d, toccato %d; distanza minima %.1f m, a fine effetto %.1f m (mediana), durata massima %.1f s  %s" % ["ok     " if ok else "FALLITA", cc, runs, passed, touched, closest, ends[ends.size() / 2], longest, where.slice(0, 8)])
	quit(bad)

func _run(t: int, cc: String, start: int, gap: float) -> Dictionary:
	var w := RaceWorld.new(Catalog.tracks[t], 3)
	w.items.boxes.clear()
	for i in 2:
		w.add_kart(Catalog.karts[[0, 5][i]], cc)
	var bots := [BotDriver.new(), BotDriver.new()]
	w.time = 0.0
	w.tick = int(RaceWorld.COUNTDOWN / RaceWorld.DT)
	var s := w.track.length * (start + 0.35) / 4.0
	_put(w.karts[0], s)
	_put(w.karts[1], s + gap)
	var k := w.karts[0]
	var g := w.karts[1]
	for q in 30: # il primo e' gia' lanciato
		w.step([KartInput.new(), bots[1].think(g, w)])
	_put(k, g.progress - gap)
	k.speed = k.specs.vmax * 0.8
	k.ride(5.0)
	var out := {"passed": false, "touched": false, "closest": INF, "end": 0.0, "secs": 0.0}
	var after := 0.0
	while after < CALM_AFTER and out.secs < 25.0:
		var stuck := g.lost() or g.spin > 0.0 # se sbaglia da solo, passarlo e' giusto
		w.step([bots[0].think(k, w), bots[1].think(g, w)])
		var d := g.progress - k.progress
		if k.rocket > 0.0:
			out.secs += RaceWorld.DT
			out.end = d
		else:
			after += RaceWorld.DT
		if g.events & KartSim.Ev.SPIN and k.rocket > 0.0 and absf(d) < 6.0:
			out.touched = true
		stuck = stuck or (g.events & KartSim.Ev.WALL != 0 and g.speed < g.specs.vmax * 0.5) # botta al muro: e' quasi fermo per colpa sua
		if stuck:
			break
		out.closest = minf(out.closest, d)
		out.passed = out.passed or d < 0.0
	w.free_refs()
	return out

func _put(k: KartSim, s: float) -> void:
	k.place(s, 0.0)
	k.progress = s
	k.speed = k.specs.vmax * 0.8

extends SceneTree
## Regole delle modalita', senza schermo: preparazione delle partite, torneo, eliminazione, squadre, arene, contro il tempo, gare a sorpresa.

var bad := 0
const ME := {"uid": "io", "nome": "", "character": 8, "kart": 0}

func check(ok: bool, what: String) -> void:
	bad += int(not ok)
	print(("  ok   " if ok else "  FALLITA  ") + what)

func opt(mode: String, more := {}) -> Dictionary:
	var o := {"mode": mode, "track": 0, "arena": 0, "cc": "150", "bot_level": 2, "laps": 0, "cup": 0}
	o.merge(more, true)
	return o

func world(info: Dictionary) -> RaceWorld:
	var w := RaceWorld.new(Modes.course(info), info.seed)
	w.race_laps = info.laps
	for g: Dictionary in info.grid:
		w.add_kart(Catalog.karts[g.kart], info.cc, info.grid.size())
	Modes.rule(w, info)
	return w

## Fa correre solo bot finche' stop() non dice basta; torna i secondi di gara.
func drive(w: RaceWorld, info: Dictionary, limit: float, stop: Callable) -> float:
	var bots: Array[BotDriver] = []
	for i in w.karts.size():
		var d := BotDriver.new()
		d.set_level(info.bot_level, int(info.grid[i].get("forza", 0)), maxi(info.bots, 1))
		d.lane = [-2.5, 2.5, 0.0, -3.5, 3.5, 1.0, -1.0, 0.0][i % 8]
		bots.append(d)
	while w.time < limit and not stop.call():
		var ins := []
		for i in w.karts.size():
			ins.append(bots[i].think(w.karts[i], w))
		w.step(ins)
	return w.time

func _init() -> void:
	Catalog.ensure()
	print("== preparazione")
	for m in Modes.LIST:
		if m.id == "allenamento":
			continue
		var info := Modes.plan(opt(m.id), [ME], 5)
		var who := {}
		for g: Dictionary in info.grid:
			who[g.character] = true
		check(info.grid.size() == Modes.field(m.id) and who.size() == info.grid.size() and Modes.seat(info, "io") >= 0, "%-14s %d kart, tutti con un pilota diverso" % [m.id, info.grid.size()])
		check(str(info) == str(Modes.plan(opt(m.id), [ME], 5)), "%-14s stesso seme, stessa partita" % m.id)
	check(Modes.cuts(20) == [15, 10, 5] and Modes.cuts(8) == [6, 4, 2] and Modes.cuts(3) == [2] and Modes.cuts(2) == [], "chi passa: da 20 %s, da 8 %s, da 3 %s" % [Modes.cuts(20), Modes.cuts(8), Modes.cuts(3)])
	var cups := []
	for c in Modes.CUPS:
		for t: String in c.piste:
			cups.append(t)
	check(cups.size() == 12 and Catalog.tracks.all(func(t: Dictionary) -> bool: return t.id in cups), "le tre coppe usano tutte le piste, una volta sola")
	var own := Modes.plan(opt("torneo", {"cup": 3, "picks": [7, 2]}), [ME], 9)
	check(own.serie.piste.slice(0, 2) == [7, 2] and own.serie.piste.size() == 4 and own.track == 7, "torneo su misura: %s" % [own.serie.piste])

	print("== torneo")
	var info := Modes.plan(opt("torneo"), [ME], 3)
	var total := {}
	var legs := 0
	while true:
		legs += 1
		var order := range(8)
		order.reverse() if legs % 2 else order.sort()
		for p in 8:
			var n: int = info.grid[order[p]].n
			total[n] = int(total.get(n, 0)) + Modes.POINTS[p]
		var t := Modes.table(info, order)
		check(t.size() == 8 and t.all(func(r: Dictionary) -> bool: return r.punti == total[r.g.n]) and range(7).all(func(i: int) -> bool: return t[i].punti >= t[i + 1].punti), "tappa %d su %s: punti giusti e in ordine, primo con %d" % [legs, Catalog.tracks[info.track].id, t[0].punti])
		var more := Modes.next(info, order)
		if more.is_empty():
			break
		check(more.grid[0].n == info.grid[order[0]].n and more.track != info.track, "chi ha vinto parte davanti, su un'altra pista")
		info = more
	check(legs == 4, "quattro gare")

	print("== eliminazione")
	info = Modes.plan(opt("eliminazione", {"track": 4}), [ME], 11)
	var sizes := []
	var maps := {}
	while true:
		sizes.append(info.grid.size())
		maps[info.track] = true
		var w := world(info)
		var need: int = info.serie.salvi if info.serie.salvi > 0 else 1
		var t0 := Time.get_ticks_usec()
		var sec := drive(w, info, 400.0, func() -> bool: return w.karts.filter(func(k: KartSim) -> bool: return k.finish_time >= 0.0).size() >= need)
		var ms := (Time.get_ticks_usec() - t0) / 1000.0 / w.tick
		var home := w.karts.filter(func(k: KartSim) -> bool: return k.finish_time >= 0.0).size()
		check(home >= need, "%d kart su %s, %d giri: i primi %d in %.0f s (%.2f ms/passo)" % [info.grid.size(), Catalog.tracks[info.track].id, w.laps(), need, sec, ms])
		var out: Array = Modes.table(info, w.order).filter(func(r: Dictionary) -> bool: return r.fuori)
		var more := Modes.next(info, w.order)
		w.free_refs()
		if more.is_empty():
			break
		check(more.grid.size() == need and more.grid.size() + more.serie.fuori.size() == 20 and out.size() == 20 - need, "restano in %d, fuori in tutto %d" % [more.grid.size(), more.serie.fuori.size()])
		check(("io" in more.watch) == (Modes.seat(more, "io") < 0), "chi e' fuori guarda, chi e' dentro corre")
		info = more
	check(sizes == [20, 15, 10, 5] and maps.size() == 4 and maps.has(4), "20, 15, 10, 5: a ogni taglio una mappa nuova")

	print("== gran premio")
	grand_prix()

	print("== squadre")
	info = Modes.plan(opt("squadre"), [ME.merged({"team": 1}), {"uid": "b", "nome": "B", "character": 1, "kart": 1, "team": 1}], 4)
	var reds: int = info.grid.filter(func(g: Dictionary) -> bool: return g.team == 0).size()
	check(reds == 4 and info.grid[Modes.seat(info, "io")].team == 1 and info.grid[Modes.seat(info, "b")].team == 1, "quattro contro quattro, ognuno nella squadra scelta")
	var many := range(6).map(func(i: int) -> Dictionary: return {"uid": "p%d" % i, "nome": "", "character": i, "kart": i, "team": 0})
	check(Modes.plan(opt("squadre"), many, 4).grid.filter(func(g: Dictionary) -> bool: return g.team == 0).size() == 4, "se in troppi scelgono la stessa, gli ultimi passano all'altra")
	check(Modes.plan(opt("squadre", {"bots": false}), many.slice(0, 3), 4).grid.size() == 4, "in tre senza bot: un bot pareggia le squadre")
	friendly()

	print("== arene")
	for a in Catalog.arenas.size():
		arena("battaglia", a)

	print("== contro il tempo")
	for t in [0, 5, 11]:
		info = Modes.plan(opt("tempo", {"track": t}), [ME], 2)
		info.grid = [ME.merged({"n": 0, "forza": 0})]
		var w := world(info)
		var sec := drive(w, info, 900.0, func() -> bool: return w.rules.over)
		check(w.rules.over and sec > 40.0 and w.karts[0].finish_time >= 0.0, "%s: un bot bravo dura %.0f s, %.0f m, %d traguardi" % [Catalog.tracks[t].id, sec, w.rules.distance(), w.rules.passed])
		w.free_refs()

	print("== a sorpresa")
	var seen := {}
	for sd in 60:
		seen[Modes.plan(opt("sorpresa", {"track": sd % 12}), [ME], sd).twist] = true
	check(seen.size() == Twists.LIST.size(), "escono tutte: %s" % [seen.keys()])
	for t in Catalog.tracks.size():
		if Twists.reversible(Catalog.tracks[t]):
			backwards(t)
	info = Modes.plan(opt("gara"), [ME], 6)
	for tw: String in ["gazzosa", "gomme", "turbo", "puliti"]:
		info.twist = tw
		var w := world(info)
		var got := {}
		for r in 40:
			if w.items.on:
				got[Catalog.items[w.items.roll(r % 8)].id] = true
		check(got.keys().all(func(k: String) -> bool: return Twists.ONLY[tw].has(k)) and w.items.boxes.is_empty() == (tw == "puliti"), "%s: %s" % [tw, got.keys()])
		w.free_refs()
	print("PROVE FALLITE: %d" % bad)
	quit(bad)

## Qualifica: kart sovrapposti che non si toccano, classifica per giro migliore, griglia della gara nello stesso ordine.
func grand_prix() -> void:
	var info := Modes.plan(opt("granpremio", {"track": 0, "laps": 2}), [ME], 8)
	var w := world(info)
	check(Modes.qualifying(info) and w.alone and w.laps() == QualyRules.LAPS and not w.items.on, "prima fase: %d giri, senza cubi" % w.laps())
	check(w.karts.all(func(k: KartSim) -> bool: return k.pos.is_equal_approx(w.karts[0].pos)), "tutti dallo stesso punto")
	# quello che un kart fa in mezzo agli altri deve essere identico a quello che fa da solo
	var single := info.duplicate(true)
	single.grid = [info.grid[3]]
	var s := world(single)
	var a := BotDriver.new()
	var b := BotDriver.new()
	var rest := BotDriver.new()
	var off := 0.0
	while w.time < 60.0:
		var ins := []
		for i in w.karts.size():
			ins.append(a.think(w.karts[3], w) if i == 3 else rest.think(w.karts[i], w))
		w.step(ins)
		s.step([b.think(s.karts[0], s)])
		off = maxf(off, w.karts[3].pos.distance_to(s.karts[0].pos))
	check(off < 0.001, "in mezzo agli altri come da solo: scarto %.4f m in un minuto" % off)
	w.free_refs(); s.free_refs()
	w = world(info)
	drive(w, info, 600.0, w.finished)
	var best: Array = w.order.map(func(i: int) -> float: return w.rules.best[i])
	var real := range(8).all(func(i: int) -> bool: return is_equal_approx(w.rules.best[i], Array(w.lap_times(i)).min()) and w.lap_times(i).size() == QualyRules.LAPS)
	check(w.finished() and real and range(7).all(func(p: int) -> bool: return best[p] <= best[p + 1]), "in ordine di giro migliore: pole %.2f, ultimo %.2f" % [best[0], best[-1]])
	var photo := Snap.read(Snap.write(w, 0, 0, 0), 8, 0)
	check(not photo.is_empty() and range(8).all(func(i: int) -> bool: return is_equal_approx(photo.best[i], w.rules.best[i])), "i tempi arrivano anche agli altri telefoni")
	var race := Modes.next(info, w.order)
	check(range(8).all(func(p: int) -> bool: return race.grid[p].n == info.grid[w.order[p]].n) and race.track == info.track, "in gara si parte nell'ordine delle qualifiche, sulla stessa pista")
	w.free_refs()
	w = world(race)
	check(not w.alone and w.items.on and w.laps() == 2 and w.karts[0].progress > w.karts[1].progress and Modes.last_leg(race), "seconda fase: gara normale con i giri scelti, la pole davanti")
	w.free_refs()

## Un copertone lanciato contro un compagno lo attraversa, contro un avversario no.
func friendly() -> void:
	var out := []
	for foe in [false, true]:
		var info := Modes.plan(opt("squadre"), [ME], 4)
		var w := world(info)
		w.items.boxes.clear()
		w.tick = 400
		var a := 0
		var b := 1
		for i in range(1, 8):
			if (info.grid[i].team != info.grid[a].team) == foe:
				b = i
		for i in 8:
			w.karts[i].place(400.0 + i * 40.0, 5.0)
			w.karts[i].progress = 400.0 + i * 40.0
		w.karts[a].place(100.0, 0.0); w.karts[a].progress = 100.0
		w.karts[b].place(112.0, 0.0); w.karts[b].progress = 112.0
		w._rank()
		var kind := range(Catalog.items.size()).filter(func(n: int) -> bool: return Catalog.items[n].id == "copertone")[0] as int
		w.items._shoot(a, kind, Catalog.items[kind], 1.0)
		var idle := []
		for i in 8:
			idle.append(KartInput.new())
		var hurt := false
		for q in 60:
			w.step(idle)
			hurt = hurt or w.karts[b].spin > 0.0
		out.append(hurt)
		w.free_refs()
	check(out == [false, true], "gli oggetti colpiscono gli avversari e non i compagni")

func arena(mode: String, a: int) -> void:
	var info := Modes.plan(opt(mode, {"arena": a}), [ME], 20 + a)
	var w := world(info)
	var walls := [0]
	var far := [0.0]
	var bots_time := drive(w, info, 400.0, func() -> bool:
		for k in w.karts:
			walls[0] += int(k.events & KartSim.Ev.WALL != 0)
			far[0] = maxf(far[0], absf(k.loc.lat) - k.loc.limit)
		return w.rules.over)
	var last: int = w.rules.alive().size()
	var popped := 0
	for h in w.rules.hits:
		popped += h
	check(w.rules.over and far[0] < 0.1, "%-9s %-16s finita in %.0f s, rimasti %d, colpi a segno %d, urti ai muri %d" % [mode, Catalog.arenas[a].id, bots_time, last, popped, walls[0]])
	check(popped >= 6, "i bot si colpiscono davvero")
	check(w.order[-1] == w.rules.gone[0] if not w.rules.gone.is_empty() else true, "il primo eliminato e' ultimo")
	w.free_refs()

func backwards(t: int) -> void:
	var data := Twists.backwards(Catalog.tracks[t])
	var a := TrackPath.new(Catalog.tracks[t])
	var b := TrackPath.new(data)
	var off := 0.0
	for q in 60: # stesso asfalto, verso opposto
		var p := a.point(a.length * q / 60.0)
		off = maxf(off, p.distance_to(b.point(b.length * (1.0 - q / 60.0))))
	var info := {"mode": "gara", "track": t, "arena": -1, "cc": "150", "bot_level": 2, "laps": 1, "seed": 4, "twist": "contrario", "bots": 3, "grid": []}
	for i in 3:
		info.grid.append({"character": i, "kart": i, "forza": i})
	var w := world(info)
	var sec := drive(w, info, 300.0, w.finished)
	check(off < 6.0 and w.finished(), "%-18s al contrario: scarto %.1f m, tre bot arrivano in %.0f s" % [Catalog.tracks[t].id, off, sec])
	w.free_refs()

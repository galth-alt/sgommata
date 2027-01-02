extends SceneTree
## Salti acrobatici: si vola dritti e si atterra in pista a ogni cilindrata, nei due versi; l'acrobazia finita da' lo scatto, quella interrotta no; i bot le fanno; lo stato passa per la rete.

var bad := 0

func check(ok: bool, what: String) -> void:
	print(("ok      " if ok else "FALLITA ") + what)
	bad += int(not ok)

func _init() -> void:
	Catalog.ensure()
	var found := 0
	for d: Dictionary in Catalog.tracks:
		if not d.ramps.any(func(r: Dictionary) -> bool: return r.get("salto", false)): continue
		found += 1
		for back: bool in [false, true]:
			if back and not Twists.reversible(d): continue
			var t: Dictionary = Twists.backwards(d) if back else d
			_place(t, back)
			for which in t.ramps.size():
				for cc: String in ["50", "150", "1000"]:
					_flight(t, back, cc, which)
	check(found >= 4, "%d piste con un salto acrobatico" % found)
	_rules()
	_traps()
	_bots()
	_soar()
	_net()
	quit(1 if bad else 0)

func _world(t: Dictionary, n := 1, cc := "150") -> RaceWorld:
	var w := RaceWorld.new(t, 5)
	for i in n: w.add_kart(Catalog.karts[i], cc)
	w.items.on = false
	w.tick = 200; w.time = 0.4
	return w

func _ramp(w: RaceWorld, which := 0) -> Dictionary:
	return w.track.ramps.filter(func(r: Dictionary) -> bool: return r.stunt)[which]

## Nella zona di rincorsa, volo e atterraggio niente curve strette, cubi irraggiungibili o ostacoli.
func _place(t: Dictionary, back: bool) -> void:
	var tr := TrackPath.new(t)
	var name := "%-18s %s" % [t.id, "contrario" if back else "normale  "]
	for r: Dictionary in tr.ramps:
		if not r.stunt: continue
		var bend := 0.0
		for m in range(-25, 52, 2): bend = maxf(bend, absf(tr.main.curv[tr.main.wrap_i(int((r.s + m) / tr.main.step))]))
		var clear := true
		for at: float in t.item_rows: clear = clear and _off(at * tr.length - r.s, tr.length, -17.0, 40.0)
		for o: Dictionary in t.obstacles: clear = clear and _off(float(o.at) * tr.length - r.s, tr.length, -25.0, 60.0)
		check(bend < 1.0 / 60.0 and clear, "%s: curva massima nel salto 1/%d, zona libera %s" % [name, int(1.0 / maxf(bend, 0.0001)), clear])

func _off(d: float, l: float, lo: float, hi: float) -> bool:
	d = wrapf(d, -l * 0.5, l * 0.5)
	return d < lo or d > hi

## Salta con il pilota automatico e dice dove e come si atterra. how: "" niente acrobazie, "una", "tardi" (non finisce in tempo)
func _jump(t: Dictionary, cc := "150", how := "", which := 0) -> Dictionary:
	var w := _world(t, 1, cc)
	var k := w.karts[0]
	var r := _ramp(w, which)
	k.place(r.s - 60.0, 1.5); k.progress = r.s - 60.0
	k.speed = k.specs.vmax
	var d := BotDriver.new()
	var out := {"volo": 0.0, "alto": 0.0, "lat": 0.0, "scatto": 0.0, "eventi": 0, "metri": 0.0, "muro": false}
	var from := 0.0
	for i in 1500:
		var inp := d.think(k, w)
		if k.glide > 0.0: inp.drift = (how == "una" and k.stunts == 0) or (how == "tardi" and k.stunts == 0 and k.air_left() < k.stunt_time() * 0.6)
		var flying := k.glide > 0.0
		k.events = 0
		k.step(inp, RaceWorld.DT)
		if k.glide > 0.0:
			if not flying: from = k.progress
			out.volo += RaceWorld.DT
			out.alto = maxf(out.alto, k.pos.y - k.loc.h)
			out.muro = out.muro or k.events & KartSim.Ev.WALL != 0
		out.eventi |= k.events
		if flying and k.glide <= 0.0:
			out.metri = k.progress - from
			out.lat = absf(k.loc.lat) - k.loc.half
			out.scatto = k.boost
			break
	w.free_refs()
	return out

func _flight(t: Dictionary, back: bool, cc: String, which: int) -> void:
	var o := _jump(t, cc, "", which)
	var w := _world(t, 1, cc); var far: float = _ramp(w).far; w.free_refs()
	if far > 0.0: # la grande planata: sempre nello stesso posto, circa dieci secondi a 150 cc
		check(o.metri > 230.0 and o.metri < 310.0 and o.lat < 0.0 and (cc != "150" or absf(o.volo - 10.0) < 0.8), "%-18s GRANDE PLANATA %4s cc: vola %.0f m in %.2f s, alto fino a %.1f m, atterra %.1f m dentro la strada" % [t.id, cc, o.metri, o.volo, o.alto, -o.lat])
		return
	check(o.metri > 32.0 and o.metri < 62.0 and o.lat < 0.0 and not o.muro and o.alto > 3.5, "%-18s %s %4s cc: vola %.0f m in %.2f s, alto %.1f m, atterra %.1f m dentro la strada" % [t.id, "contrario" if back else "normale  ", cc, o.metri, o.volo, o.alto, -o.lat])

func _rules() -> void:
	var t: Dictionary = Catalog.by_id(Catalog.tracks, "corso_tramonto")
	var none := _jump(t); var one := _jump(t, "150", "una"); var late := _jump(t, "150", "tardi")
	check(none.scatto == 0.0 and none.eventi & KartSim.Ev.TRICK == 0, "senza acrobazia: nessuno scatto")
	check(one.scatto > 0.3 and one.eventi & KartSim.Ev.TRICK != 0, "acrobazia finita: scatto di %.2f s" % one.scatto)
	check(late.eventi & KartSim.Ev.STUNT != 0 and late.scatto == 0.0, "acrobazia interrotta dall'atterraggio: nessuno scatto")
	var w := _world(t)
	var k := w.karts[0]; var r := _ramp(w)
	k.place(r.s - 4.0, 0.0); k.speed = 5.0
	var inp := KartInput.new()
	var glid := false
	for i in 200:
		k.step(inp, RaceWorld.DT)
		glid = glid or k.glide > 0.0
	check(not glid and k.grounded, "troppo piano: si scende dalla rampa senza volare")
	k.place(r.s - 40.0, 0.0); k.speed = k.specs.vmax; inp.gas = true
	while k.glide <= 0.0: k.step(inp, RaceWorld.DT)
	k.ride(3.0)
	check(k.glide == 0.0, "la Gazzosa usata in volo chiude le ali")
	w.free_refs()

## Ruscelli e spuntoni: chi vola li scavalca senza toccarli, chi scende piano dalla rampa ci finisce dentro e ne esce.
func _traps() -> void:
	var seen := 0
	for d: Dictionary in Catalog.tracks:
		for which in d.ramps.size():
			if not d.ramps[which].has("sotto"): continue
			seen += 1
			for how: String in ["volo", "piano"]:
				var w := _world(d); var k := w.karts[0]; var r := _ramp(w, which); var bot := BotDriver.new()
				var start: float = r.s - (60.0 if how == "volo" else 4.0)
				k.place(start, 0.0); k.progress = start
				k.speed = k.specs.vmax if how == "volo" else 4.0
				var spins := 0; var wet := 0; var out := false
				for i in 60 * 14:
					var inp := bot.think(k, w)
					k.events = 0
					k.step(inp, RaceWorld.DT)
					spins += int(k.events & KartSim.Ev.SPIN != 0)
					wet += int(k.grounded and k.loc.surface in ["acqua", "spuntoni"])
					if k.progress > r.s + 60.0:
						out = true
						break
				if how == "volo": check(out and spins == 0 and wet == 0, "%-18s %s: in volo non si tocca" % [d.id, r.under])
				else: check(out and wet > 20 and spins == int(r.under == "spuntoni"), "%-18s %s: piano ci si finisce (%d passi, %d testacoda) e se ne esce" % [d.id, r.under, wet, spins])
				w.free_refs()
	check(seen >= 4, "%d insidie sotto i salti" % seen)

func _bots() -> void:
	var w := _world(Catalog.by_id(Catalog.tracks, "rovine_perdute"), 8)
	var ds: Array[BotDriver] = []
	for i in 8:
		var d := BotDriver.new(); d.set_level(2, i, 8); ds.append(d)
	var tricks := 0; var landed := 0; var flights := 0
	for s in 60 * 75:
		var ins := []
		for i in 8: ins.append(ds[i].think(w.karts[i], w))
		var air := w.karts.map(func(k: KartSim) -> bool: return k.glide > 0.0)
		w.step(ins)
		for i in 8:
			var k := w.karts[i]
			tricks += int(k.events & KartSim.Ev.STUNT != 0); landed += int(k.events & KartSim.Ev.TRICK != 0)
			flights += int(k.glide > 0.0 and not air[i])
	check(flights >= 8 and landed >= flights * 0.7, "bot: %d voli, %d acrobazie, %d atterraggi premiati" % [flights, tricks, landed])
	w.free_refs()

## La grande planata in gara: chi arriva piano, saltellando o viene colpito in volo atterra comunque in pista; otto bot la fanno tutti.
func _soar() -> void:
	var t: Dictionary = Catalog.by_id(Catalog.tracks, "nastro_aurora")
	for how: String in ["lento", "saltello", "colpito", "turbo"]:
		var w := _world(t)
		var k := w.karts[0]; var r := _ramp(w); var d := BotDriver.new()
		k.place(r.s - 9.0, 0.0); k.progress = r.s - 9.0
		k.speed = 4.0 if how == "lento" else k.specs.vmax
		var air := 0; var fell := false; var flew := false; var away := 0.0
		for i in 60 * 25:
			var inp := d.think(k, w)
			if how == "saltello" and k.glide <= 0.0 and not flew: inp.drift = k.progress > r.s - 2.5
			k.events = 0
			if how == "colpito" and k.glide > 0.0 and air == 180: k.hit()
			if how == "turbo" and k.glide > 0.0 and air % 60 == 0: k.add_boost(1.25)
			k.step(inp, RaceWorld.DT)
			fell = fell or k.events & KartSim.Ev.FALL != 0
			if k.glide > 0.0: air += 1; flew = true; away = k.progress - r.s
			elif flew and k.grounded: break
		check(flew and not fell and k.grounded and away < 355.0, "grande planata, %s: %.1f s in aria, atterra a %.0f m dalla rampa" % [how, air / 60.0, away])
		w.free_refs()
	var w := _world(t, 8)
	var ds: Array[BotDriver] = []
	for i in 8:
		var d := BotDriver.new(); d.set_level(2, i, 8); ds.append(d)
	var flown := {}; var falls := 0; var hits := 0
	for s in 60 * 70:
		var ins := []
		for i in 8: ins.append(ds[i].think(w.karts[i], w))
		w.step(ins)
		for i in 8:
			if w.karts[i].glide > 0.0: flown[i] = true
			falls += int(w.karts[i].events & KartSim.Ev.FALL != 0)
			hits += int(w.karts[i].glide > 0.0 and w.karts[i].events & KartSim.Ev.SPIN != 0)
	check(flown.size() == 8 and falls <= 2, "grande planata: %d bot su 8 la fanno, %d cadute nel vuoto, %d colpiti dalle meduse in volo" % [flown.size(), falls, hits])
	w.free_refs()

func _net() -> void:
	var w := _world(Catalog.by_id(Catalog.tracks, "corso_tramonto"), 2)
	var k := w.karts[1]
	for dir: int in [-1, 0, 1]:
		k.glide = 1.1; k.stunt_t = 0.3; k.stunts = 2; k.drift_dir = dir
		var d := Snap.read(Snap.write(w, 1, 0, 0), 2, w.items.boxes.size())
		var x: Dictionary = d.karts[1] if not d.is_empty() else {}
		var twin := KartSim.new(k.specs, w.track)
		if not d.is_empty(): twin.restore(d.own)
		check(not d.is_empty() and x.drift_dir == dir and x.stunts == 2 and x.stunt_t > 0.0 and x.glide > 0.0 and twin.snapshot() == k.snapshot(), "rete: volo, acrobazia e derapata %d arrivano uguali" % dir)
	w.free_refs()

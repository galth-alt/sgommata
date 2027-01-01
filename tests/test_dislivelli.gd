extends SceneTree
## Dislivelli e curve inclinate: forma della strada, terreno sotto di lei, effetto sulla velocita', saltini, bot, verso contrario, fantasma. Montecarlo, Spa e Shanghai devono restare piatte nella guida.

const UNTOUCHED := ["montecarlo", "spa", "shanghai"]
var bad := 0

func check(ok: bool, what: String) -> void:
	bad += int(not ok)
	print(("ok      " if ok else "FALLITA ") + what)

func _init() -> void: run()

func plain(d: Dictionary) -> Dictionary:
	var o := d.duplicate()
	o.erase("rilievi"); o.erase("pieghe")
	return o

func run() -> void:
	await process_frame
	Catalog.ensure()
	var bowls := 0
	for d: Dictionary in Catalog.tracks:
		var t := TrackPath.new(d)
		if d.id in UNTOUCHED:
			var same := TrackPath.new(plain(d))
			check(not t.hilly and t.main.pts == same.main.pts, "%s non e' cambiata" % d.id)
			continue
		check(t.hilly, "%s ha dislivelli" % d.id)
		for p: Dictionary in d.pieghe: bowls += int(p.gradi >= 25)
		_shape(d, t)
		if Twists.reversible(d): _back(d, t)
		_race(d, "150")
		_race(d, "1000")
	check(bowls == 2, "curve paraboliche ripide: %d" % bowls)
	_speed()
	_hop()
	_ghost()
	if not OS.get_cmdline_user_args().has("veloce"): await _ground()
	print("TUTTO OK" if bad == 0 else "%d FALLITE" % bad)
	quit(bad)

func _shape(d: Dictionary, t: TrackPath) -> void:
	var was := TrackPath.new(plain(d))
	var m := t.main
	var steep := 0.0; var wrong := 0.0; var moved := 0.0
	for i in m.n:
		if t.soar(i * m.step) > 0.0 and t.soar(i * m.step - 75.0) == 0.0: continue # il dirupo sotto la grande rampa
		var j := m.wrap_i(i + 1)
		for l: float in [-1.0, 0.0, 1.0]: # anche sui bordi, che in una parabolica salgono piu' del centro
			steep = maxf(steep, absf(m.side(j, l * m.half).y - m.side(i, l * m.half).y) / m.step * (1.0 if l == 0.0 else 0.56))
		for l: float in [-0.9, 0.5]:
			var loc := t.loc_at(i * m.step, l * m.limit)
			wrong = maxf(wrong, absf(loc.h - t.point(i * m.step, l * m.limit).y))
	for b in t.branches.size():
		for i in t.branches[b].n:
			var p := t.branches[b].pts[i]
			if _far(p, m): # accanto al giro il taglio ne segue la quota: e' giusto che si muova con lui
				moved = maxf(moved, absf(p.y - was.branches[b].pts[i].y))
	check(steep < 0.25, "%s: pendenza massima %d%%" % [d.id, steep * 100])
	check(wrong < 0.25, "%s: point e locate danno la stessa quota (scarto %.2f m)" % [d.id, wrong])
	check(moved < 0.1, "%s: le scorciatoie non si sono spostate (%.2f m)" % [d.id, moved])
	var flat := true
	for o: float in [t.length - 101.0, t.length - 50.0, 0.0, 15.0]: flat = flat and absf(t.point(o, 5.0).y - was.point(o, 5.0).y) < 0.01
	check(flat, "%s: griglia e traguardo come prima" % d.id)

func _far(p: Vector3, m: TrackPath.Strip) -> bool:
	for q in m.pts:
		if Vector2(p.x - q.x, p.z - q.z).length() < m.limit + 22.0: return false
	return true

func _back(d: Dictionary, t: TrackPath) -> void:
	var r := TrackPath.new(Twists.backwards(d))
	var off := 0.0
	for s in range(20, int(t.length) - 20, 7):
		for l: float in [-6.0, 6.0]: off = maxf(off, absf(t.point(s, l).y - t.ramp_height(s) - r.point(t.length - s, -l).y + r.ramp_height(t.length - s)))
	check(off < 0.9, "%s al contrario: stessa strada (scarto %.2f m)" % [d.id, off])

## Un giro di otto bot: nessuno resta bloccato, e sulle curve inclinate e sui dislivelli si va a sbattere non piu' di prima.
func _race(d: Dictionary, cc: String) -> void:
	var res := []
	for data: Dictionary in [plain(d), d]:
		var w := RaceWorld.new(data, 3)
		w.race_laps = 1
		w.items.on = false
		w.items.boxes.clear()
		var bots: Array[BotDriver] = []
		for i in 8:
			w.add_kart(Catalog.karts[i], cc)
			var b := BotDriver.new()
			b.lane = [-2.5, 2.5, 0.0, -3.5, 3.5, 1.0, -1.0, 0.0][i]
			bots.append(b)
		var walls := 0; var falls := 0; var air := 0; var tot := 0; var under := 0.0
		while not w.finished() and w.time < 240.0:
			var ins := []
			for i in 8: ins.append(bots[i].think(w.karts[i], w))
			w.step(ins)
			for k in w.karts:
				walls += int(k.events & KartSim.Ev.WALL != 0)
				falls += int(k.events & KartSim.Ev.FALL != 0)
				if k.finish_time < 0.0 and not k.lost() and w.time > 0.0:
					tot += 1
					air += int(not k.grounded and k.glide <= 0.0)
					under = maxf(under, k.loc.h - k.pos.y)
		var times := w.karts.map(func(k: KartSim) -> float: return k.finish_time if k.finish_time > 0.0 else 999.0)
		res.append([times.min(), times.max(), walls, falls, 100.0 * air / maxi(tot, 1), under])
		w.free_refs()
	check(res[1][1] < 240.0 and res[1][2] <= res[0][2] + 6 and res[1][3] <= res[0][3] + 2 and res[1][5] < 1.0, "%s %s cc: primo %.1f s (era %.1f), ultimo %.1f (%.1f), urti %d (%d), cadute %d (%d), in aria %.1f%% (%.1f%%), sotto la strada %.2f m (%.2f)" % [d.id, cc, res[1][0], res[0][0], res[1][1], res[0][1], res[1][2], res[0][2], res[1][3], res[0][3], res[1][4], res[0][4], res[1][5], res[0][5]])

## Velocita' che si raggiunge in salita, in piano e in discesa, tutto il resto uguale.
func _speed() -> void:
	var t := TrackPath.new(Catalog.by_id(Catalog.tracks, "canyon_rosso"))
	var top := []
	for how: float in [0.0, 0.2, -0.2]:
		for i in t.main.n:
			t.slope[i] = how; t.fall[i] = maxf(-how, 0.0)
		var k := KartSim.new(KartSpecs.make(Catalog.karts[0], "150"), t)
		k.place(30.0, 0.0)
		k.speed = k.specs.vmax
		var inp := KartInput.new(); inp.gas = true
		for q in 120:
			k.yaw = atan2(-k.loc.tan.x, -k.loc.tan.z); k.vyaw = k.yaw
			k.step(inp, RaceWorld.DT)
		top.append(k.speed / k.specs.vmax)
	check(top[1] < top[0] and top[1] > top[0] * 0.98, "salita al 20%%: %.1f%% della velocita' in piano" % (100.0 * top[1] / top[0]))
	check(top[2] > top[0] * 1.07 and top[2] < top[0] * 1.15, "discesa al 20%%: %.1f%%" % (100.0 * top[2] / top[0]))

func _hop() -> void:
	for id: String in ["vetta_cristallo", "bosco_lucciole", "fabbrica_neon"]:
		for cc: String in ["50", "150", "1000"]:
			var t := TrackPath.new(Catalog.by_id(Catalog.tracks, id))
			var k := KartSim.new(KartSpecs.make(Catalog.karts[0], cc), t)
			k.place(t.lips[0] - 25.0, 0.0)
			k.speed = k.specs.vmax
			var inp := KartInput.new(); inp.gas = true
			var hops := 0; var high := 0.0; var air := 0
			while k.loc.s < t.lips[-1] + 20.0:
				k.yaw = atan2(-k.loc.tan.x, -k.loc.tan.z); k.vyaw = k.yaw
				var was := k.grounded
				k.step(inp, RaceWorld.DT)
				hops += int(was and not k.grounded)
				air += int(not k.grounded)
				high = maxf(high, k.pos.y - k.loc.h)
			check(hops >= (1 if cc == "1000" else t.lips.size()) and high > 0.1 and high < (2.6 if cc == "1000" else 1.6), "%s %s cc: %d saltini su %d creste, %.2f s l'uno, alti fino a %.2f m" % [id, cc, hops, t.lips.size(), air / 60.0 / maxi(hops, 1), high])

## Un fantasma salvato prima dei dislivelli deve correre sulla strada nuova.
func _ghost() -> void:
	var d: Dictionary = Catalog.by_id(Catalog.tracks, "canyon_rosso")
	var was := TrackPath.new(plain(d)); var now := TrackPath.new(d)
	var g := Ghost.new()
	var p := PackedFloat32Array()
	for s in range(0, int(was.length), 3):
		var q := was.point(s, 4.0)
		p.append_array([q.x, q.y, q.z, 0.0])
	g.best = {"tempo": 60.0, "pilota": "", "kart": "", "punti": p}
	g._shape = Ghost.shape(now)
	g._lay(now)
	var off := 0.0
	for i in p.size() / 4: off = maxf(off, absf(g.best.punti[i * 4 + 1] - now.point(i * 3, 4.0).y))
	check(off < 0.4, "fantasma registrato prima: sta sulla strada nuova (scarto %.2f m)" % off)
	g.free()

## Il terreno disegnato non deve spuntare dall'asfalto.
func _ground() -> void:
	for d: Dictionary in Catalog.tracks:
		if d.id in UNTOUCHED or d.get("sospesa", false): continue
		var w := RaceWorld.new(d, 1)
		var v := TrackView.new()
		root.add_child(v)
		v.build(w)
		await process_frame
		var land := v.get_node("Landscape") as Landscape
		var m := w.track.main
		var over := -INF; var at := 0.0
		for i in m.n:
			for l: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
				var p := m.side(i, l * m.limit)
				var up := maxf(land.relief.height_at(Vector2(p.x, p.z)), v.floor_y) - p.y
				if up > over: over = up; at = i * m.step
		check(over < 0.0, "%s: il terreno resta sotto la strada (almeno %.2f m, a %d m)" % [d.id, -over, at])
		v.queue_free()
		await process_frame
		w.free_refs()

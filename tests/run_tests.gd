extends SceneTree
## Suite senza grafica: godot --headless --path . -s tests/run_tests.gd   (exit code = prove fallite)

var fails := 0

func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
	print(("  ok   " if ok else "  FALLITA  ") + what)

func _init() -> void:
	Catalog.ensure()
	print("== cataloghi")
	var e := Catalog.validate()
	check(e.is_empty(), "12 piste, 20 piloti, 20 kart validi %s" % [e])
	test_driving()
	test_chain()
	test_feel()
	test_slip()
	test_contacts()
	test_items()
	test_input()
	test_start()
	test_gyro()
	test_races()
	test_levels()
	test_shortcuts()
	test_branch_height()
	test_fall()
	test_cheat()
	test_determinism()
	test_balance()
	print("\nPROVE FALLITE: %d" % fails)
	quit(fails)

func world(track := 0, n := 1, cc := "150", ch := 8, ka := 0) -> RaceWorld:
	var w := RaceWorld.new(Catalog.tracks[track])
	for i in n:
		w.add_kart(Catalog.characters[(ch + i * 5) % 20], Catalog.karts[(ka + i * 3) % 20], cc)
	return w

func bots(w: RaceWorld, skill := 1.0, cut := false) -> Array:
	var a := []
	for i in w.karts.size():
		var b := BotDriver.new()
		b.skill = skill - i * 0.06
		b.lane = [-2.5, 2.5, 0.0, -4.0, 4.0, 1.0, -1.0, 3.0][i % 8] if w.karts.size() > 1 else 0.0
		b.always_cut = cut
		a.append(b)
	return a

func run(w: RaceWorld, b: Array, limit := 420.0, stats := {}) -> bool:
	while w.time < limit and not w.finished():
		var ins := []
		for i in w.karts.size():
			ins.append(b[i].think(w.karts[i], w))
		w.step(ins)
		for k in w.karts:
			for ev: int in stats:
				if k.events & ev:
					stats[ev] += 1
	return w.finished()

func test_driving() -> void:
	print("== guida")
	var w := world(0)
	var k := w.karts[0]
	var i := KartInput.new()
	while w.time < 0.0:
		w.step([i])
	i.gas = true
	for q in 240:
		w.step([i])
	check(k.speed > k.specs.vmax * 0.93, "rettilineo: %.1f m/s su %.1f dopo 4 s" % [k.speed, k.specs.vmax])
	var last := 0.0
	for sec: float in [0.2, 0.6, 1.2, 2.0, 3.5]:
		var t := KartSim.new(k.specs, w.track)
		t.place(8.0, 0.0)
		i.drift = true; i.steer = 0.6
		for q in int(sec * 60):
			t.speed = 25.0
			t.step(i, RaceWorld.DT)
			t.pos = w.track.point(8.0); t.loc = w.track.loc_at(8.0) # banco prova: conta solo la carica
		i.drift = false
		t.step(i, RaceWorld.DT)
		check(t.mini > last if sec > 1.0 else t.mini == 0.0, "drift di %.1f s -> scatto di %.2f s" % [sec, t.mini])
		last = t.mini
	var fast := KartSim.new(k.specs, w.track)
	fast.place(8.0, 0.0)
	fast.speed = 25.0
	fast.mini = 1.0
	i.steer = 0.0
	for q in 30:
		fast.step(i, RaceWorld.DT)
	check(fast.speed > k.specs.vmax * 1.12 and fast.speed < k.specs.vmax * 1.2, "velocita nello scatto %.1f su %.1f (fungo %.1f)" % [fast.speed, k.specs.vmax, k.specs.vmax * 1.28])

## Cinque drift di fila, con il pulsante lasciato per soli 3 passi: ognuno deve partire e dare il suo scatto.
func test_chain() -> void:
	print("== drift consecutivi")
	for swap in [false, true]:
		var w := world(0)
		var t := KartSim.new(w.karts[0].specs, w.track)
		t.place(8.0, 0.0)
		var i := KartInput.new()
		i.gas = true
		var good := 0
		var slowest := 0
		for n in 5:
			var side := -1 if swap and n % 2 else 1
			i.steer = 0.7 * side
			i.drift = true
			var wait := 0
			for q in 90:
				t.speed = 25.0
				t.step(i, RaceWorld.DT)
				t.pos = w.track.point(8.0); t.loc = w.track.loc_at(8.0)
				wait += int(t.drift_dir != side)
			slowest = maxi(slowest, wait)
			i.drift = false
			t.mini = 0.0
			t.step(i, RaceWorld.DT)
			good += int(t.mini > 0.0)
			for q in 2: t.step(i, RaceWorld.DT)
		check(good == 5 and slowest <= 15, "%s: %d scatti su 5, il drift riparte al massimo dopo %.2f s" % ["alternando i lati" if swap else "stesso lato", good, slowest / 60.0])

func test_feel() -> void:
	print("== drift proporzionale e aiuto in curva")
	var tab: GDScript = load("res://tests/drift_table.gd")
	var last := -1.0
	var ok := true
	for s: float in [0.0, 0.25, 0.5, 0.75, 1.0]:
		var d: float = tab.rate(s, true)
		ok = ok and d > last + 0.2 and d > tab.rate(s, false)
		last = d
	check(ok, "piu sterzo = piu curva, sempre un po' piu stretta del normale")
	check(tab.rate(0.0, true) < tab.rate(0.5, false), "sterzo al centro in drift: piega poco")
	check(absf(tab.rate(-1.0, true)) < tab.rate(0.25, true), "controsterzo: il drift si raddrizza senza cambiare lato (%.2f)" % tab.rate(-1.0, true))
	var out := [0, 0]
	var run := [0.0, 0.0]
	for help in 2: # guidatore impreciso: corregge ogni 0,6 s e spesso sbaglia mira
		for t in Catalog.tracks.size():
			var w := world(t)
			w.track.data = w.track.data.duplicate(); w.track.data.obstacles = []
			w.items.on = false
			w.tick = 200
			var k := w.karts[0]
			var rng := RandomNumberGenerator.new()
			rng.seed = 9
			var st := 0.0
			for q in 60 * 40:
				if q % 36 == 0:
					var to := w.track.point(k.loc.s + 17.0, rng.randf_range(-5, 5)) - k.pos
					st = clampf(wrapf(k.vyaw - atan2(-to.x, -to.z), -PI, PI) * 1.3, -1, 1)
				var j := KartInput.new()
				j.gas = true; j.steer = st
				if help:
					SteerAssist.apply(k, j)
				w.step([j])
				out[help] += int(k.loc.surface == "fuori")
			run[help] += k.progress
	check(out[1] < out[0] * 0.75 and run[1] > run[0], "guida imprecisa, tempo fuori strada: %.0f s senza aiuto, %.0f s con aiuto (strada fatta %+.1f%%)" % [out[0] / 60.0, out[1] / 60.0, (run[1] / run[0] - 1.0) * 100.0])

## La scia la prende solo chi insegue: chi ha i rivali alle spalle o di fianco non deve ricevere nulla.
func test_slip() -> void:
	print("== scia")
	for c: Array in [["rivale 8 m davanti", 8.0, 0.0, true], ["rivale 8 m dietro", -8.0, 0.0, false], ["rivale appena dietro", -2.6, 0.6, false], ["rivale di fianco", 0.5, 2.2, false], ["rivale davanti ma in un'altra corsia", 8.0, 5.0, false]]:
		var w := world(0, 2)
		w.tick = 300
		w.items.on = false
		var i := KartInput.new()
		i.gas = true
		var got := false
		var lamp := 0.0
		for q in 150:
			for n in 2:
				var k := w.karts[n]
				k.pos = w.track.point(20.0 + (c[1] if n else 0.0), c[2] if n else 0.0)
				k.loc = w.track.loc_at(20.0 + (c[1] if n else 0.0), c[2] if n else 0.0)
				k.yaw = atan2(-k.loc.tan.x, -k.loc.tan.z); k.vyaw = k.yaw
				k.speed = 24.0
			w.step([i, i])
			got = got or w.karts[0].events & KartSim.Ev.SLIP != 0
			lamp = maxf(lamp, w.karts[0].slip)
		check(got == c[3] and (lamp > 0.0) == c[3], "%s: %s" % [c[0], "scatto" if got else "niente scia"])

## I kart sono piu' lunghi che larghi: in fila si toccano a 2,6 m, affiancati a 1,6 m.
func test_contacts() -> void:
	print("== contatti fra kart")
	for c: Array in [["in fila", 2.2, 0.0, 2.6], ["affiancati", 0.0, 1.3, 1.6]]:
		var w := world(0, 2)
		w.tick = 300
		for n in 2:
			w.karts[n].place(20.0 + c[1] * n, c[2] * n)
		w._contacts()
		var d := w.karts[0].pos.distance_to(w.karts[1].pos)
		check(d > c[3] and d < c[3] + 0.4, "%s: si separano a %.2f m" % [c[0], d])

func test_items() -> void:
	print("== oggetti")
	var none := KartInput.new()
	var press := KartInput.new()
	press.item = true
	for n in Catalog.items.size():
		var w := world(0, 3)
		w.tick = 300
		w.items.boxes.clear()
		for q in 3:
			w.karts[q].place(40.0 + q * 12.0, 0.0)
			w.karts[q].progress = 40.0 + q * 12.0
		w.step([none, none, none])
		var me := w.karts[1]
		me.item = n
		me.item_n = int(Catalog.items[n].n)
		w.step([none, press, none])
		var ok := false
		var front := w.karts[2]
		var hits := [0, 0, 0]
		var b0 := me.boost
		var sh := me.shield > 0.0
		if Catalog.items[n].uso == "trappola":
			w.karts[0].speed = 25.0
		for q in 200:
			w.step([none, none, none])
			for z in 3:
				hits[z] += int(w.karts[z].events & KartSim.Ev.SPIN != 0)
		match Catalog.items[n].uso:
			"turbo", "dorato": ok = b0 > 0.9
			"scudo": ok = sh and not me.hit()
			"trappola": ok = hits[0] == 1 and hits[1] == 0
			"colpo", "inseguitore": ok = hits[2] == 1 and hits[1] == 0
			"rallenta": ok = front.slow > 0.0 and w.karts[0].slow <= 0.0
		check(ok, "%-13s urti %s, in mano dopo l'uso: %d" % [Catalog.items[n].nome, hits, me.item_n])
	for t in Catalog.tracks.size(): # il calabrone deve raggiungere il bersaglio lontano su ogni pista
		var w := world(t, 2)
		w.track.data = w.track.data.duplicate(); w.track.data.obstacles = []
		w.tick = 300
		w.items.boxes.clear()
		w.karts[0].place(20.0, 0.0); w.karts[0].progress = 20.0
		w.karts[1].place(170.0, 3.0); w.karts[1].progress = 170.0
		w.step([none, none])
		w.karts[0].item = 5; w.karts[0].item_n = 1
		w.step([press, none])
		var got := false
		for q in 420:
			w.step([none, none])
			got = got or w.karts[1].events & KartSim.Ev.SPIN != 0
		check(got, "calabrone a 150 m di distanza, %s" % w.track.data.id)

func test_input() -> void:
	print("== comandi in rete")
	var a := KartInput.new()
	var b := KartInput.new()
	var ok := true
	for v in 4096:
		b.unpack(v if v & 255 else v | 1)
		a.unpack(b.pack())
		ok = ok and a.pack() == b.pack() and absf(a.steer - b.steer) < 0.001
	check(ok, "impacchettamento in 2 byte senza perdite")

func test_start() -> void:
	print("== partenza (boost gratuiti accesi per la prova)")
	Catalog.phys.free_boosts = true
	for c: Array in [[0.6, true, false], [0.1, false, false], [2.5, false, true]]:
		var w := world(0)
		var i := KartInput.new()
		while w.time < 0.02:
			i.gas = -w.time <= c[0]
			w.step([i])
		check((w.karts[0].boost > 0.0) == c[1] and (w.karts[0].stall > 0.0) == c[2], "gas %.1f s prima del via: turbo %s, stallo %s" % c)
	Catalog.phys.free_boosts = false

func test_races() -> void:
	print("== gare: 8 bot, 3 giri, 150cc")
	for t in Catalog.tracks.size():
		var w := world(t, 8)
		var st := {KartSim.Ev.WALL: 0, KartSim.Ev.TURBO: 0, KartSim.Ev.SPIN: 0, KartSim.Ev.ITEM: 0, KartSim.Ev.BLOCK: 0, KartSim.Ev.RESPAWN: 0}
		var t0 := Time.get_ticks_usec()
		var done := run(w, bots(w), 420.0, st)
		var us := float(Time.get_ticks_usec() - t0) / w.tick
		check(done, "%-18s 1o %5.1f s  8o %5.1f s | muri %3d turbo %3d testacoda %2d oggetti %2d parate %2d respawn %d | %.2f ms/passo" % [
			w.track.data.id, w.karts[w.order[0]].finish_time, w.karts[w.order[7]].finish_time, st[16], st[8], st[32], st[16384], st[32768], st[8192], us / 1000.0])

## Ogni livello dei bot deve essere davvero piu' veloce del precedente, sia il primo sia l'ultimo del gruppo.
func test_levels() -> void:
	print("== difficolta' dei bot (7 bot, 1 giro, 3 piste)")
	var last := [INF, INF]
	for level in Catalog.phys.bot_levels.size():
		var t := [0.0, 0.0]
		for id in [0, 5, 7]:
			var w := world(id, 7)
			w.track.data = w.track.data.duplicate(); w.track.data.laps = 1
			var b := bots(w)
			for i in 7:
				b[i].set_level(level, i, 7)
				w.karts[i].specs.vmax *= maxf(b[i].pace, 1.0)
			run(w, b, 300.0)
			t[0] += w.karts[w.order[0]].finish_time
			t[1] += w.karts[w.order[6]].finish_time
		check(t[0] < last[0] - 1.5 and t[1] < last[1] - 1.5, "%-9s primo %.1f s, ultimo %.1f s" % [Catalog.phys.bot_levels[level].nome, t[0], t[1]])
		last = t

func test_shortcuts() -> void:
	print("== scorciatoie (percorse in turbo rispetto alla strada)")
	for t in Catalog.tracks.size():
		if Catalog.tracks[t].shortcuts.is_empty(): # Montecarlo: tracciato reale, senza tagli
			continue
		var res := []
		for mode in 3: # 0 strada, 1 taglio in turbo, 2 taglio senza turbo
			var cut := mode > 0
			var w := world(t)
			w.track.data = w.track.data.duplicate()
			w.track.data.obstacles = []
			var k := w.karts[0]
			var br := w.track.branches[0]
			k.place(br.from_s - 20.0, 0.0)
			k.progress = br.from_s - 20.0
			k.speed = 25.0
			w.tick = 200
			var b := bots(w, 1.0, cut)
			var used := false
			var end := br.from_s + br.span + 20.0
			var c := 0
			while k.progress < end and c < 3000:
				if mode == 1 and k.loc.branch == 0:
					k.add_boost(0.1)
				w.step([b[0].think(k, w)])
				used = used or k.loc.branch == 0
				c += 1
			res.append([c / 60.0, used, k.progress >= end and k.progress < end + 5.0])
		check(res[1][1] and res[1][2] and not res[0][1] and res[2][1] and res[1][0] < res[0][0] - 1.0, "%-18s strada %.1f s, taglio in turbo %.1f s, senza turbo %.1f s%s" % [Catalog.tracks[t].id, res[0][0], res[1][0], res[2][0], "  (conviene anche senza turbo)" if res[2][0] < res[0][0] - 0.4 else ""])

## Finche' taglio e strada sono vicini devono stare alla stessa quota, altrimenti i kart finiscono sotto il taglio.
func test_branch_height() -> void:
	print("== quota delle scorciatoie")
	for d: Dictionary in Catalog.tracks:
		var t := TrackPath.new(d)
		for b in t.branches:
			var worst := 0.0
			for i in b.n:
				var best := INF
				var h := 0.0
				for q in t.main.n:
					var l := Vector2(t.main.pts[q].x - b.pts[i].x, t.main.pts[q].z - b.pts[i].z).length()
					if l < best and absf(t.main.pts[q].y - b.pts[i].y) < 5.0:
						best = l
						h = t.main.pts[q].y + t.ramp_height(q * t.main.step)
				if best < t.main.limit + b.half:
					worst = maxf(worst, absf(h - b.pts[i].y))
			check(worst < 0.35, "%-18s scarto massimo dalla strada %.2f m" % [d.id, worst])

## Pista sospesa: si cade, si torna con le lanterne poco prima del punto di uscita, senza guadagnare strada.
func test_fall() -> void:
	print("== caduta nel vuoto e ritorno")
	for t in Catalog.tracks.size():
		if not Catalog.tracks[t].get("sospesa", false):
			continue
		var w := world(t, 2)
		w.tick = 300
		var k := w.karts[0]
		k.place(60.0, 0.0); k.progress = 60.0; k.speed = 25.0
		w.karts[1].place(200.0, 0.0); w.karts[1].progress = 200.0
		var i := KartInput.new()
		i.gas = true; i.steer = 1.0
		var none := KartInput.new()
		var low := INF
		var fell := 0
		var landed := -1.0
		for q in 420:
			w.step([i, none])
			if k.events & KartSim.Ev.FALL:
				fell += 1
				landed = -1.0
				i.gas = false; i.steer = 0.0
			low = minf(low, k.pos.y - k.loc.h)
			if fell and not k.lost() and landed < 0.0:
				landed = q / 60.0
		check(fell == 1 and low < -15.0, "una caduta, fino a %.0f m sotto la pista" % -low)
		check(not k.lost() and k.grounded and absf(k.loc.lat) < 2.0 and k.progress < 110.0, "di nuovo al centro della pista, avanzamento %.0f m" % k.progress)
		var again := KartSim.new(k.specs, w.track)
		k.pos = w.track.point(100.0, w.track.main.limit + 1.0); k.loc = w.track.loc_at(100.0, w.track.main.limit + 1.0)
		k._drop()
		again.restore(k.snapshot())
		for q in 200:
			k.step(none, RaceWorld.DT); again.step(none, RaceWorld.DT)
		check(k.pos.distance_to(again.pos) < 0.01, "la caduta si ripete identica in rete")

func test_cheat() -> void:
	print("== anti-cheat")
	var w := world(0)
	var k := w.karts[0]
	var i := KartInput.new()
	w.tick = 300
	for s in [300.0, 600.0, 900.0, 5.0, 300.0, 600.0, 900.0, 5.0]:
		k.pos = w.track.point(s); k.loc = w.track.loc_at(s)
		var before := k.progress
		k.pos = w.track.point(s + 200.0)
		k.loc.main_i = w.track.main.wrap_i(int((s + 200.0) / w.track.main.step))
		w.step([i])
		check(absf(k.progress - before) < 1.0, "teletrasporto a %d m ignorato" % s) if s == 300.0 else null
	check(k.lap == 0, "nessun giro ottenuto saltando di posizione")
	var r := world(0)
	r.tick = 300
	i.brake = true
	for q in 60 * 200:
		var kk := r.karts[0]
		i.steer = clampf(wrapf(atan2(-kk.loc.tan.x, -kk.loc.tan.z) - kk.yaw, -PI, PI) * 3.0 + kk.loc.lat * 0.15, -1, 1)
		r.step([i])
	check(r.karts[0].lap == 0 and r.karts[0].progress < -100.0, "retromarcia sul traguardo: nessun giro (avanzamento %d m)" % r.karts[0].progress)

func test_determinism() -> void:
	print("== determinismo e ripristino stato")
	var h := []
	for q in 2:
		var w := world(4, 8)
		run(w, bots(w), 60.0)
		h.append(hash(w.karts.map(func(k: KartSim) -> Array: return k.snapshot())))
	check(h[0] == h[1], "due esecuzioni identiche dopo 60 s con 8 kart")
	var a := world(3)
	run(a, bots(a), 20.0)
	var k2 := KartSim.new(a.karts[0].specs, a.track)
	k2.restore(a.karts[0].snapshot())
	var i := KartInput.new()
	i.gas = true; i.steer = 0.3
	for q in 60:
		a.karts[0].step(i, RaceWorld.DT)
		k2.step(i, RaceWorld.DT)
	check(a.karts[0].pos.distance_to(k2.pos) < 0.01, "stato ripristinato segue la stessa traiettoria (scarto %.4f m)" % a.karts[0].pos.distance_to(k2.pos))

func test_balance() -> void:
	print("== equilibrio (somma di 3 piste, 1 giro, bot identico)")
	for g: Array in [["piloti", 20], ["kart", 20]]:
		var rows := []
		for n in 20:
			var tot := 0.0
			for t in [0, 2, 4]:
				var w := world(t, 1, "150", n if g[0] == "piloti" else 8, 0 if g[0] == "piloti" else n)
				w.track.data = w.track.data.duplicate()
				w.track.data.obstacles = []
				w.track.data.laps = 1
				run(w, bots(w), 150.0)
				tot += w.karts[0].finish_time if w.karts[0].finish_time > 0.0 else 999.0
			rows.append([tot, (Catalog.characters if g[0] == "piloti" else Catalog.karts)[n].id])
		rows.sort()
		var spread := (float(rows[-1][0]) / float(rows[0][0]) - 1.0) * 100.0
		check(spread < 6.0, "%s: distacco %.1f%%  migliore %s %.1f  peggiore %s %.1f" % [g[0], spread, rows[0][1], rows[0][0], rows[-1][1], rows[-1][0]])

func test_gyro() -> void:
	print("== giroscopio (sensori simulati)")
	var g := GyroSteer.new()
	var feel := func(deg: float, sec: float, spin := 0.0) -> float:
		var v := 0.0
		for q in int(sec * 60):
			var a := deg_to_rad(deg)
			v = g.update(Vector3(sin(a), -cos(a) * 0.7, -cos(a) * 0.714) * 9.8, Vector3(0, 0, spin), 1.0 / 60.0, 0.08, 1.0, false)
		return v
	check(feel.call(0.0, 1.0) == 0.0, "telefono dritto: sterzo 0")
	check(feel.call(25.0, 1.0) > 0.7, "inclinato a destra 25 gradi: sterzo %.2f" % feel.call(25.0, 1.0))
	check(feel.call(-25.0, 1.0) < -0.7, "inclinato a sinistra")
	feel.call(10.0, 2.0)
	g.calibrate()
	check(feel.call(10.0, 1.0) == 0.0 and feel.call(35.0, 1.0) > 0.7, "calibrazione: 10 gradi diventa il centro")
	for q in 60:
		g.update(Vector3.ZERO, Vector3.ZERO, 1.0 / 60.0, 0.08, 1.0, false)
	check(not g.available, "sensore muto per 1 s: ritorno al touch")

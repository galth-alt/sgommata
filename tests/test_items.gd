extends SceneTree
## Oggetti: ogni uso, chi vince fra gli effetti, urti a ogni velocita' e quota, probabilita', fotografia di rete. Uso: -s tests/test_items.gd

var bad := 0
var none := KartInput.new()
var press := KartInput.new()
var gas := KartInput.new()

func check(ok: bool, what: String) -> void:
	bad += int(not ok)
	print(("  ok   " if ok else "  FALLITA  ") + what)

func _init() -> void:
	Catalog.ensure()
	press.item = true
	gas.gas = true
	test_complete()
	test_uses()
	test_priority()
	test_sweep()
	test_levels()
	test_homing()
	test_edges()
	test_hunter()
	test_rocket()
	test_run_over()
	test_star()
	test_pie()
	test_odds()
	test_snap()
	print("PROVE FALLITE: %d" % bad)
	quit(bad)

func kind(id: String) -> int:
	for i in Catalog.items.size():
		if Catalog.items[i].id == id:
			return i
	return -1

func world(track: int, n: int, clear := true) -> RaceWorld:
	var w := RaceWorld.new(Catalog.tracks[track])
	for i in n:
		w.add_kart(Catalog.karts[i * 3 % 20], "150")
	w.tick = 300
	if clear:
		w.items.boxes.clear()
		w.track.data = w.track.data.duplicate()
		w.track.data.obstacles = []
	return w

func put(w: RaceWorld, i: int, s: float, lat := 0.0, speed := 0.0) -> void:
	w.karts[i].place(s, lat)
	w.karts[i].progress = s
	w.karts[i].speed = speed

func arm(w: RaceWorld, i: int, id: String) -> void:
	w.karts[i].item = kind(id)
	w.karts[i].item_n = int(Catalog.items[kind(id)].n)

## Comandi: tutti fermi (o a gas) e preme il tasto oggetto solo chi.
func ins(w: RaceWorld, who := -1, other: KartInput = null) -> Array:
	var a := []
	for i in w.karts.size():
		a.append(press if i == who else (other if other else none))
	return a

func hits(w: RaceWorld, steps: int, inputs: Array) -> Array:
	var h := []
	h.resize(w.karts.size())
	h.fill(0)
	for q in steps:
		w.step(inputs)
		for i in h.size():
			h[i] += int(w.karts[i].events & KartSim.Ev.SPIN != 0)
	return h

## Aggiungere un oggetto a meta' (dati senza funzione, icona, modello o suono) deve saltare fuori qui.
func test_complete() -> void:
	print("== ogni oggetto ha tutto")
	var w := world(0, 1)
	for it: Dictionary in Catalog.items:
		var lack := []
		if not w.items.has_method("_usa_" + str(it.uso)): lack.append("funzione d'uso")
		if it.has("raggio"):
			if not w.items.has_method("_muovi_" + str(it.uso)): lack.append("movimento")
			if not ItemArt.has_model(it.id): lack.append("modello")
			if not it.has("alto"): lack.append("altezza")
		if not ItemIcons.has(it.id): lack.append("icona")
		if not ResourceLoader.exists("res://audio/%s.wav" % it.suono): lack.append("suono")
		check(lack.is_empty(), "%s %s" % [it.nome, lack if lack else ""])

func test_uses() -> void:
	print("== uso")
	for it: Dictionary in Catalog.items:
		var w := world(0, 3)
		for q in 3:
			put(w, q, 40.0 + q * 12.0)
		w.step(ins(w))
		arm(w, 1, it.id)
		w.step(ins(w, 1))
		var me := w.karts[1]
		var front := w.karts[2]
		var back := w.karts[0]
		var now := [me.boost, me.shield, me.rocket, me.star, front.slow, back.slow, front.cream, back.cream]
		if it.uso == "trappola":
			back.speed = 25.0
		var h := hits(w, 260, ins(w))
		var ok := false
		match it.uso:
			"turbo", "dorato": ok = now[0] > 0.9
			"scudo": ok = now[1] > 0.0
			"trappola": ok = h == [1, 0, 0]
			"colpo", "inseguitore": ok = h == [0, 0, 1]
			"rallenta": ok = now[4] > 0.0 and now[5] <= 0.0
			"caccia": ok = h == [0, 0, 1]
			"razzo": ok = now[2] > 0.0
			"lucente": ok = now[3] > 0.0
			"torta": ok = now[6] > 0.0 and now[7] <= 0.0
		check(ok, "%-16s colpiti %s, in mano dopo l'uso: %d" % [it.nome, h, me.item_n])

func test_priority() -> void:
	print("== chi vince fra gli effetti")
	var attacks := {"urto": func(k: KartSim) -> void: k.hit(), "Temporale": func(k: KartSim) -> void: k.strike(3.5), "Torta": func(k: KartSim) -> void: k.pie(5.0), "Girandola": func(k: KartSim) -> void: k.hit(1.5)}
	for name_: String in attacks:
		var f: Callable = attacks[name_]
		var out := []
		for state in ["niente", "Bolla", "Discosfera", "Gazzosa", "Discosfera+Bolla"]:
			var k := world(0, 1).karts[0]
			k.speed = 20.0
			if "Bolla" in state: k.shield = 5.0
			if "Disco" in state: k.shine(5.0)
			if state == "Gazzosa": k.ride(5.0)
			f.call(k)
			out.append([k.spin > 0.0 or k.slow > 0.0 or k.cream > 0.0, k.shield > 0.0])
		check(out == [[true, false], [false, false], [false, false], [false, false], [false, true]], "%s: colpisce solo chi e' senza difese; la Bolla si consuma, ma non sotto la Discosfera" % name_)
	var k := world(0, 1).karts[0]
	k.strike(3.5); k.pie(5.0); k.hit()
	k.shine(5.0)
	check(k.slow == 0.0 and k.cream == 0.0 and k.spin == 0.0, "Discosfera e Gazzosa cancellano fulmine, panna e testacoda in corso")
	k.ride(5.0)
	check(k.star == 0.0 and k.rocket > 0.0, "la Gazzosa prende il posto della Discosfera")

## Oggetto e kart che si incrociano a ogni velocita': confronto con una simulazione fittissima dello stesso incrocio.
func test_sweep() -> void:
	print("== urti ad alta velocita'")
	var k := world(0, 1).karts[0]
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var wrong := 0
	var missed_old := 0
	var touched := 0
	for q in 4000:
		k.yaw = rng.randf() * TAU
		k.pos = Vector3.ZERO
		var was := -KartSim.dir(k.yaw + rng.randf_range(-0.3, 0.3)) * rng.randf_range(0.0, 1.2) + Vector3(0, rng.randf_range(-0.2, 0.2), 0)
		var a := Vector3(rng.randf_range(-3, 3), rng.randf_range(-3, 3), rng.randf_range(-3, 3))
		var b := a + Vector3(rng.randf_range(-3, 3), rng.randf_range(-0.3, 0.3), rng.randf_range(-3, 3))
		var fine := false
		var f := KartSim.dir(k.yaw) * 0.5
		var nearest := INF
		for s in 401:
			var d: Vector3 = a.lerp(b, s / 400.0) - was.lerp(k.pos, s / 400.0)
			for c: Vector3 in [d - f, d + f]:
				if d.y < ItemHit.TALL and d.y > -1.2:
					nearest = minf(nearest, Vector2(c.x, c.z).length())
		fine = nearest < 1.42
		var got := ItemHit.kart(k, was, a, b, 0.6, 1.2)
		touched += int(fine)
		if got != fine and absf(nearest - 1.42) > 0.01:
			wrong += 1
		if fine and not (absf(b.y) < 1.6 and Vector2(b.x, b.z).length() < 1.7):
			missed_old += 1
	check(wrong == 0, "4000 incroci a caso, %d contatti: %d errori (col vecchio controllo sul solo punto d'arrivo %d sarebbero sfuggiti)" % [touched, wrong, missed_old])
	for speed: float in [0.0, 27.0, 46.0]: # copertone contro kart che arriva in senso opposto
		for lat: float in [0.0, 1.2, 1.7]:
			var w := world(0, 2)
			put(w, 0, 60.0)
			put(w, 1, 90.0, lat, speed)
			w.karts[1].yaw += PI; w.karts[1].vyaw += PI
			arm(w, 0, "copertone")
			w.step(ins(w, 0))
			var h := hits(w, 60, ins(w, -1, gas if speed > 0.0 else none))
			check((h[1] == 1) == (lat < 1.4), "copertone contro kart a %d m/s in senso opposto, scostato %.1f m: %s" % [speed, lat, "colpito" if h[1] else "mancato"])

func test_levels() -> void:
	print("== salti e livelli diversi")
	var w := world(0, 2)
	for c: Array in [["a terra", 0.0, true], ["saltello di 0,3 m", 0.3, true], ["in volo a 2 m", 2.0, false], ["ponte 5 m sopra", 5.0, false], ["strada 5 m sotto", -5.0, false]]:
		put(w, 0, 60.0)
		var k := w.karts[0]
		k.invuln = 0.0; k.spin = 0.0
		k.pos.y += c[1]
		var p := w.track.point(60.0)
		var hit: bool = ItemHit.kart(k, k.pos, p, p, 0.6, 0.7)
		check(hit == c[2], "saponetta e kart %s: %s" % [c[0], "tocca" if hit else "non tocca"])
	for d: float in [-0.6, 0.0, 0.6]: # in derapata il kart e' di traverso: il muso sporge di piu'
		put(w, 0, 60.0)
		var k := w.karts[0]
		k.yaw += d
		var p := k.pos + KartSim.dir(k.yaw) * 1.8
		check(ItemHit.kart(k, k.pos, p, p, 0.6, 0.7), "muso girato di %.1f rad: la saponetta sotto il muso tocca" % d)

func test_homing() -> void:
	print("== calabrone e girandola su ogni pista")
	for t in Catalog.tracks.size():
		for id: String in ["calabrone", "girandola"]:
			var w := world(t, 2)
			put(w, 0, 20.0)
			put(w, 1, 170.0, 3.0)
			w.step(ins(w))
			arm(w, 0, id)
			w.step(ins(w, 0))
			var h := hits(w, 600, ins(w))
			check(h[1] == 1 and h[0] == 0, "%s a 150 m di distanza, %s" % [id, w.track.data.id])

func test_edges() -> void:
	print("== muri, vuoto, ostacoli, oggetti fra loro")
	var w := world(0, 1)
	put(w, 0, 60.0)
	w.karts[0].yaw -= 1.0
	arm(w, 0, "copertone")
	w.step(ins(w, 0))
	var out := 0.0
	var turned := false
	var first: Vector3 = w.items.things[0].dir
	for q in 120:
		w.step(ins(w))
		if w.items.things:
			out = maxf(out, absf(w.items.things[0].loc.lat) - w.items.things[0].loc.limit)
			turned = turned or first.dot(w.items.things[0].dir) < 0.9
	check(turned and out < 0.05, "il copertone rimbalza sul muro senza oltrepassarlo")
	var a := world(Catalog.tracks.size() - 1, 1)
	put(a, 0, 60.0)
	a.karts[0].yaw -= 1.2
	arm(a, 0, "copertone")
	a.step(ins(a, 0))
	var low := INF
	for q in 100:
		a.step(ins(a))
		for t: Dictionary in a.items.things:
			low = minf(low, t.pos.y - t.loc.h)
	check(a.items.things.is_empty() and low < -3.0, "su Nastro d'Arcobaleno il copertone cade nel vuoto (%.0f m)" % low)
	var b := world(0, 2)
	put(b, 0, 60.0); put(b, 1, 100.0)
	arm(b, 1, "saponetta")
	b.step(ins(b, 1))
	arm(b, 0, "copertone")
	b.step(ins(b, 0))
	var h := hits(b, 60, ins(b))
	check(b.items.things.is_empty() and h == [0, 0], "copertone contro saponetta: spariscono entrambi, nessun kart colpito")
	var c := world(0, 1, false)
	var o: Dictionary = c.track.data.obstacles[0]
	var os := float(o.at) * c.track.length
	put(c, 0, os - 25.0)
	arm(c, 0, "calabrone")
	c.step(ins(c, 0))
	for q in 90:
		var op := c.track.obstacle_pos(o, c.time)
		if c.items.things: # lo si tiene in rotta contro l'ostacolo, che si muove
			c.items.things[0].pos.x = move_toward(c.items.things[0].pos.x, op.x, 1.0)
			c.items.things[0].pos.z = move_toward(c.items.things[0].pos.z, op.z, 1.0)
		c.step(ins(c))
	check(c.items.things.is_empty(), "contro un ostacolo della pista l'oggetto si ferma")
	var own := world(0, 1)
	put(own, 0, 60.0)
	arm(own, 0, "saponetta")
	own.step(ins(own, 0))
	check(hits(own, 60, ins(own))[0] == 0, "la propria saponetta non scatta appena posata")
	put(own, 0, 40.0, 0.0, 25.0)
	check(hits(own, 90, ins(own, -1, gas))[0] == 1, "ma se ci si torna sopra si scivola")

func _hunt(track: int, defend: Callable, speed := 27.0) -> Dictionary:
	var w := world(track, 3)
	put(w, 0, 20.0); put(w, 1, 60.0); put(w, 2, 120.0, 0.0, speed)
	w.step(ins(w))
	arm(w, 0, "girandola")
	w.step(ins(w, 0))
	var bot := BotDriver.new()
	var out := {"hits": 0, "warn": 0.0, "world": w, "over": 0.0}
	for q in 60 * 14:
		var a := ins(w)
		a[2] = bot.think(w.karts[2], w)
		a[2].item = false
		a[2].drift = false # lo scatto di uscita da una derapata e' gia' una schivata
		var t: Dictionary = w.items.things[0] if w.items.things else {}
		if t and t.fase > 0:
			out.warn += RaceWorld.DT
		defend.call(w, t, a)
		w.step(a)
		out.hits += int(w.karts[2].events & KartSim.Ev.SPIN != 0)
		if t.is_empty():
			break
	return out

func test_hunter() -> void:
	print("== girandola")
	var nothing := func(_w: RaceWorld, _t: Dictionary, _a: Array) -> void: pass
	var caught := 0
	var warn := INF
	for t in Catalog.tracks.size():
		var r := _hunt(t, nothing)
		caught += int(r.hits == 1)
		warn = minf(warn, r.warn)
	check(caught >= Catalog.tracks.size() - 1, "chi non si difende viene raggiunto in corsa: %d piste su %d" % [caught, Catalog.tracks.size()])
	check(warn > 1.5, "avviso prima del botto: almeno %.1f s" % warn)
	var dodge := _hunt(0, func(w: RaceWorld, t: Dictionary, _a: Array) -> void:
		if t and t.fase == 2 and w.karts[2].boost <= 0.0 and t.t < 0.35 and t.t > 0.2: w.karts[2].mushroom())
	check(dodge.hits == 0, "uno scatto durante il tuffo la fa cadere a vuoto")
	var bubble := _hunt(0, func(w: RaceWorld, t: Dictionary, _a: Array) -> void:
		if t and t.fase == 1: w.karts[2].shield = 3.0)
	check(bubble.hits == 0, "la Bolla la ferma")
	var swap := _hunt(0, func(w: RaceWorld, t: Dictionary, _a: Array) -> void:
		if t and t.fase == 0 and t.prog > 80.0 and w.karts[1].progress < 100.0: put(w, 1, w.karts[2].progress + 60.0))
	check(swap.world.items.things.is_empty(), "il primo cambia mentre vola: passa al nuovo primo e finisce (colpi al vecchio primo: %d)" % swap.hits)
	var w := world(0, 2)
	put(w, 0, 20.0); put(w, 1, 200.0)
	w.step(ins(w))
	arm(w, 0, "girandola")
	w.step(ins(w, 0))
	put(w, 0, 260.0)
	var h := hits(w, 60, ins(w))
	check(w.items.things.is_empty() and h == [0, 0], "chi l'ha lanciata passa in testa: si spegne senza danni")
	var f := world(Catalog.tracks.size() - 1, 2)
	put(f, 0, 20.0); put(f, 1, 120.0)
	f.step(ins(f))
	arm(f, 0, "girandola")
	f.step(ins(f, 0))
	var fell := false
	for q in 900:
		if f.items.things and f.items.things[0].fase == 1 and not fell:
			f.karts[1]._drop()
			fell = true
		f.step(ins(f))
	check(fell and f.items.things.is_empty(), "il bersaglio cade nel vuoto: la girandola lo aspetta e non resta appesa")

func test_rocket() -> void:
	print("== gazzosa: su ogni pista, da punti diversi")
	for t in Catalog.tracks.size():
		var worst := 0.0
		var fell := 0
		var crash := 0
		var longest := 0.0
		var gain := INF
		for c in 14:
			var w := world(t, 2, false)
			w.items.boxes.clear()
			var s := w.track.length * (c + 0.3) / 14.0
			put(w, 0, s, [-5.0, 0.0, 5.0][c % 3], 20.0)
			put(w, 1, s + 900.0)
			var k := w.karts[0]
			if c == 13 and w.track.branches: # partenza da dentro una scorciatoia
				var b := w.track.branches[0]
				k.loc.main_i = w.track.main.wrap_i(int((b.from_s + b.span * 0.5) / w.track.main.step))
				k.pos = b.pts[b.n / 2]
				w.track.locate(k.loc, k.pos)
				k.progress = k.loc.s
			w.step(ins(w))
			arm(w, 0, "gazzosa")
			w.step(ins(w, 0))
			var from := k.progress
			var secs := 0.0
			while k.rocket > 0.0 and secs < 20.0:
				w.step(ins(w))
				secs += RaceWorld.DT
				worst = maxf(worst, absf(k.loc.lat) - k.loc.half)
				crash += int(k.events & KartSim.Ev.SPIN != 0)
			longest = maxf(longest, secs)
			gain = minf(gain, (k.progress - from) / secs / k.specs.vmax)
			for q in 180: # e poi chi guida non tocca nulla: non deve cadere subito
				w.step(ins(w, -1, gas if q < 60 else none))
				fell += int(k.events & KartSim.Ev.FALL != 0 and q < 90)
		check(worst <= 0.01 and crash == 0 and fell == 0 and longest < 12.0 and gain > 1.3, "%-18s mai fuori strada (margine %.1f m), dura al massimo %.1f s, %.2f volte la velocita' massima, cadute dopo: %d" % [Catalog.tracks[t].id, -worst, longest, gain, fell])
	var w := world(0, 3) # il terzo e' il primo, lontano: chi sta in mezzo viene travolto
	put(w, 0, 60.0, 0.0, 26.0); put(w, 1, 80.0, 0.0, 20.0); put(w, 2, 700.0)
	w.step(ins(w))
	w.karts[0].ride(5.0)
	var h := hits(w, 90, ins(w, -1, gas))
	check(h == [0, 1, 0], "chi viene toccato finisce in testacoda")
	var e := world(0, 2)
	put(e, 0, 200.0); put(e, 1, 100.0)
	e.step(ins(e))
	arm(e, 0, "gazzosa")
	e.step(ins(e, 0))
	for q in 150:
		e.step(ins(e))
	check(e.karts[0].rocket <= 0.0, "a chi e' gia' primo si spegne subito")

## Travolto da dietro: mai piu' veloce di quanto andrebbe da solo, con o senza Bolla, da Gazzosa o Discosfera.
func test_run_over() -> void:
	print("== travolto da dietro")
	for power: String in ["ride", "shine"]:
		for safe in [false, true]:
			var worst := 0.0
			var spins := 0
			var passed := 0
			for lat: float in [0.0, 0.8, 1.5]:
				var w := world(0, 3)
				put(w, 0, 40.0, 0.0, 40.0); put(w, 1, 46.0, lat, 24.0); put(w, 2, 400.0, 0.0, 26.0)
				w.karts[0].call(power, 5.0)
				if safe: w.karts[1].invuln = 5.0
				for q in 90:
					w.step(ins(w, -1, gas))
					worst = maxf(worst, w.karts[1].speed / w.karts[1].specs.vmax)
					spins += int(w.karts[1].events & KartSim.Ev.SPIN != 0)
				passed += int(w.karts[0].progress > w.karts[1].progress)
			check(worst <= 1.001 and passed == 3 and spins == (0 if safe else 3), "%s, %s: al massimo %.2f della sua velocita', testacoda %d, superato %d volte su 3" % [power, "intoccabile" if safe else "colpito", worst, spins, passed])

func test_star() -> void:
	print("== discosfera")
	var speeds := []
	for on in [false, true]:
		for lat: float in [0.0, float(Catalog.tracks[0].width) * 0.5 + 0.8]:
			var w := world(0, 1)
			put(w, 0, 20.0, lat, 20.0)
			var k := w.karts[0]
			if on: k.star = 9.0
			for q in 100:
				k.loc = w.track.loc_at(20.0, lat); k.pos = w.track.point(20.0, lat)
				k.yaw = atan2(-k.loc.tan.x, -k.loc.tan.z); k.vyaw = k.yaw
				w.step([gas])
			speeds.append(k.speed / k.specs.vmax)
	check(speeds[1] < 0.8 and speeds[3] > 1.1 and speeds[2] > 1.1, "velocita' strada/fuori: senza %.2f / %.2f, con %.2f / %.2f" % speeds)
	var w := world(0, 2)
	put(w, 0, 60.0, 0.0, 26.0); put(w, 1, 66.0, 0.0, 20.0)
	w.karts[0].shine(7.0)
	check(hits(w, 60, ins(w, -1, gas)) == [0, 1], "urta un rivale: va in testacoda solo lui")
	var o := world(0, 1, false)
	o.items.boxes.clear()
	var ob: Dictionary = o.track.data.obstacles[0]
	var inside := 0
	var spun := 0
	for q in 200:
		var at := o.track.obstacle_pos(ob, o.time)
		var k := o.karts[0]
		if q % 50 == 0:
			put(o, 0, float(ob.at) * o.track.length - 8.0, 0.0, 26.0)
			k.shine(7.0)
		var to := at - k.pos
		k.yaw = atan2(-to.x, -to.z); k.vyaw = k.yaw
		o.step([gas])
		at = o.track.obstacle_pos(ob, o.time)
		inside += int(Vector2(k.pos.x - at.x, k.pos.z - at.z).length() < float(ob.r) + 0.8 and absf(k.pos.y - at.y) < 1.0)
		spun += int(k.spin > 0.0)
	check(inside == 0 and spun == 0, "un ostacolo resta solido: niente testacoda, ma non lo si attraversa")
	var a := world(Catalog.tracks.size() - 1, 1)
	put(a, 0, 60.0, 0.0, 26.0)
	a.karts[0].shine(7.0)
	a.karts[0].yaw -= 1.3; a.karts[0].vyaw -= 1.3
	var fell := false
	for q in 60:
		a.step([gas])
		fell = fell or a.karts[0].events & KartSim.Ev.FALL != 0
	check(fell and a.karts[0].star == 0.0, "nel vuoto si cade lo stesso, e l'effetto finisce")

func test_pie() -> void:
	print("== torta in faccia")
	var k := world(0, 1).karts[0]
	k.pie(5.0)
	k.mushroom()
	check(k.cream < 3.7 and k.cream > 3.5, "uno scatto soffia via la panna: da 5 a %.1f s" % k.cream)
	var t := []
	for on in [false, true]:
		var w := world(0, 1)
		put(w, 0, 10.0, 0.0, 25.0)
		var b := BotDriver.new()
		var walls := 0
		for q in 60 * 30:
			if on and q % 600 == 0:
				w.karts[0].pie(5.0)
			w.step([b.think(w.karts[0], w)])
			walls += int(w.karts[0].events & KartSim.Ev.WALL != 0)
		t.append([w.karts[0].progress, walls])
	var loss: float = 1.0 - t[1][0] / t[0][0]
	check(loss > 0.003 and loss < 0.12, "un bot con la torta perde strada senza fermarsi: %.1f%% (con 3 torte in 30 s), urti %d" % [loss * 100.0, t[1][1]])

func test_odds() -> void:
	print("== probabilita' (8 kart distanziati di 20 m, a meta' gara)")
	var w := world(0, 8)
	for i in 8:
		put(w, i, w.track.length * 1.5 - i * 20.0)
	w._rank()
	var table := []
	for i in 8:
		var p := ItemOdds.weights(w, i, w.items)
		var tot := 0.0
		for x in p: tot += x
		table.append(Array(p).map(func(x: float) -> float: return x / tot * 100.0))
	for n in Catalog.items.size():
		print("  %-16s" % Catalog.items[n].nome + "".join(table.map(func(r: Array) -> String: return "%5.0f" % r[n])))
	var strong := func(r: Array) -> float:
		var s := 0.0
		for n in r.size():
			s += r[n] if int(Catalog.items[n].forza) >= 3 else 0.0
		return s
	check(strong.call(table[0]) == 0.0, "il primo non riceve oggetti potenti")
	var rising := true
	for i in range(1, 8):
		rising = rising and strong.call(table[i]) >= strong.call(table[i - 1]) - 0.01
	check(rising and strong.call(table[7]) > 45.0, "piu' si e' indietro, piu' sono potenti: %.0f%% all'ultimo" % strong.call(table[7]))
	var close := w.karts[7].progress
	put(w, 7, w.karts[6].progress - 2.0)
	var near: float = ItemOdds.need(w, 7)
	put(w, 7, close - 200.0)
	check(ItemOdds.need(w, 7) >= near, "a parita' di posto conta il distacco")
	w.items.give(7, kind("girandola"))
	check(ItemOdds.weights(w, 6, w.items)[kind("girandola")] == 0.0, "due girandole non escono di seguito")
	put(w, 7, 30.0)
	check(ItemOdds.weights(w, 7, w.items)[kind("temporale")] == 0.0, "niente Temporale appena partiti")

func test_snap() -> void:
	print("== fotografia di rete")
	for t in Catalog.tracks.size():
		var w := world(t, 8, false)
		for i in w.items.boxes.size():
			w.items.boxes[i].wait = 1.0 if i % 3 == 0 else 0.0
		var spots := []
		for q in 12:
			put(w, 0, w.track.length * q / 12.0)
			w.items._usa_trappola(0, 3, Catalog.items[3], false)
			spots.append(w.items.things[-1].pos)
		w.karts[3].star = 5.0; w.karts[4].rocket = 3.0; w.karts[5].cream = 2.0
		var data := Snap.write(w, 0, 0, 0)
		var s := Snap.read(data, 8, w.items.boxes.size())
		var ok: bool = not s.is_empty() and s.things.size() == 12
		var far := 0.0
		if ok:
			for i in w.items.boxes.size():
				ok = ok and (s.boxes[i / 8] >> (i % 8) & 1 == 1) == (i % 3 != 0)
			for q in 12:
				far = maxf(far, spots[q].distance_to(s.things[q].pos))
			ok = ok and s.karts[3].powers == 3 and s.karts[4].powers == 4 and s.karts[5].powers == 8
		check(ok and far < 0.05, "%-18s %d cubi, 12 oggetti: scarto massimo %.3f m, %d byte" % [Catalog.tracks[t].id, w.items.boxes.size(), far, data.size()])

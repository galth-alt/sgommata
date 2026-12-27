extends SceneTree
## Bordi, quote, cadute e rientri di tutte le piste: cio' che si vede deve essere cio' che si tocca. Uso: -s tests/test_limits.gd

var bad := 0

func check(ok: bool, what: String) -> void:
	bad += int(not ok)
	print(("  ok   " if ok else "  FALLITA  ") + what)

func add(w: RaceWorld, cc := "150") -> KartSim:
	w.add_kart(Catalog.characters[8], Catalog.karts[0], cc)
	return w.karts[-1]

func _init() -> void:
	Catalog.ensure()
	print("== spostandosi di lato, da un bordo all'altro (ogni 2 m di strada e di scorciatoia)")
	for t in Catalog.tracks.size():
		edges(TrackPath.new(Catalog.tracks[t]))
	print("== incroci, gallerie, ostacoli, rientri")
	for t in Catalog.tracks.size():
		spaces(RaceWorld.new(Catalog.tracks[t]))
	print("== un kart spinto contro ogni bordo")
	for t in Catalog.tracks.size():
		shove(t)
	print("== orlo di Nastro d'Aurora")
	aurora()
	print("PROVE FALLITE: %d" % bad)
	quit(bad)

## Nessuno scalino di quota e nessuno strappo di lato; dove il bordo ferma il kart c'e' il muretto (TrackPath.walled) e viceversa.
func edges(t: TrackPath) -> void:
	var stair := 0.0
	var tear := 0.0
	var where := ""
	var open_ := 0
	for b in range(-1, t.branches.size()):
		var st := t.main if b < 0 else t.branches[b]
		for i in (st.n if st.closed else st.n - 1):
			for side: float in [-1.0, 1.0]:
				open_ += int(not t.walled(b, i, side))
				var loc := TrackPath.Loc.new()
				loc.branch = b
				loc.main_i = i if b < 0 else t.main.wrap_i(int((st.from_s + st.span * i / (st.n - 1)) / t.main.step))
				t.locate(loc, st.pts[i])
				var h := loc.h
				var x := 0.0
				while x < st.limit + 6.0:
					x += 0.25
					var p := st.pts[i] + st.right[i] * side * x
					t.locate(loc, p)
					stair = maxf(stair, absf(loc.h - h))
					h = loc.h
					var over := absf(loc.lat) - loc.limit
					if over > 0.0:
						if over > tear:
							tear = over
							where = "striscia %d campione %d lato %d" % [b, i, side]
						break
	check(stair < 0.3 and tear < 0.8, "%-18s scalino massimo %.2f m, spostamento massimo al bordo %.2f m (%s), %d tratti aperti" % [t.data.id, stair, tear, where, open_])

func spaces(w: RaceWorld) -> void:
	var t := w.track
	var m := t.main
	var over := INF
	for i in m.n:
		for j in range(i + 1, m.n):
			if mini(j - i, m.n - j + i) * m.step < 60.0:
				continue
			var q := m.pts[i] - m.pts[j]
			if Vector2(q.x, q.z).length() < m.limit * 2.0 + 2.0:
				over = minf(over, absf(q.y))
	var narrow := INF
	for o: Dictionary in t.data.obstacles: # quanta strada resta libera accanto a un ostacolo, dalla parte piu' larga
		narrow = minf(narrow, m.limit - float(o.r) + absf(float(o.lat)))
	var back := true
	for q in 60: # si rientra al centro, a terra, senza ostacoli addosso
		var k: KartSim = w.karts[0] if w.karts else add(w)
		k.progress = t.length * q / 60.0
		k.respawn()
		back = back and absf(k.loc.lat) < 0.2 and absf(k.pos.y - k.loc.h) < 0.05 and k.wheels_on() == 4
	check(over > 5.0 and narrow > 2.0 and back, "%-18s dislivello minimo agli incroci %s, varco minimo accanto agli ostacoli %s, 60 rientri a posto" % [t.data.id, "nessuno" if over == INF else "%.1f m" % over, "nessuno" if narrow == INF else "%.1f m" % narrow])

## Un kart senza rivali spinto ai due bordi per tutto il giro, a velocita' piena e in turbo.
func shove(id: int) -> void:
	var out := 0
	var falls := 0
	var stuck := 0
	var jump := 0.0
	for side: float in [-1.0, 1.0]:
		var w := RaceWorld.new(Catalog.tracks[id])
		var k := add(w, "200")
		var inp := KartInput.new()
		inp.gas = true
		var t := w.track
		var edge := t.main.limit - (1.6 if t.open else -1.5)
		var slow := 0
		for q in 60 * 120:
			var to := t.point(k.loc.s + 7.0 + k.speed * 0.25, side * edge) - k.pos
			inp.steer = clampf(wrapf(k.vyaw - atan2(-to.x, -to.z), -PI, PI) * 3.0, -1, 1)
			if q % 300 == 0 and w.time > 3.0 and not k.lost():
				k.add_boost(1.0)
			var was := k.pos
			w.step([inp])
			if k.events & KartSim.Ev.FALL:
				falls += 1
			if k.lost() or k.events & KartSim.Ev.RESPAWN:
				continue
			jump = maxf(jump, k.pos.distance_to(was))
			out += int(not t.open and absf(k.loc.lat) > k.loc.limit + 0.01)
			slow = slow + 1 if w.time > 4.0 and k.speed < 2.0 else 0
			stuck = maxi(stuck, slow)
	check(out == 0 and jump < 2.0 and stuck < 240 and (falls == 0 or Catalog.tracks[id].get("sospesa", false)), "%-18s mai oltre il bordo, mai fermo (%.1f s), spostamento massimo in un passo %.2f m, cadute %d" % [Catalog.tracks[id].id, stuck / 60.0, jump, falls])

func aurora() -> void:
	var id := Catalog.tracks.size() - 1
	var t := TrackPath.new(Catalog.tracks[id])
	var early := 0 # cade con almeno due ruote sulla strada
	var late := 0 # resta su con meno di due
	var tot := 0
	var w := RaceWorld.new(Catalog.tracks[id])
	var k := add(w)
	for i in range(0, t.main.n, 7): # giro intero, quindi anche curve e dislivelli
		for a in 8:
			for q in 13:
				for side: float in [-1.0, 1.0]:
					k.progress = i * t.main.step
					k.place(k.progress, side * (t.main.limit - 1.2 + q * 0.2))
					k.stall = 0.0
					k.events = 0
					k.yaw += TAU * a / 8.0
					k.vyaw = k.yaw
					var on := k.wheels_on()
					k.step(KartInput.new(), RaceWorld.DT)
					tot += 1
					early += int(on >= 2 and k.fall > 0.0)
					late += int(on < 2 and k.fall <= 0.0)
	check(early == 0 and late == 0, "%d pose sull'orlo: mai caduto con almeno due ruote sulla strada, sempre caduto con meno (%d, %d)" % [tot, early, late])
	# saltello oltre l'orlo e ritorno: in volo non si cade
	k.fall = 0.0
	k.progress = 40.0
	k.place(40.0, t.main.limit - 0.3)
	k.stall = 0.0
	k.grounded = false
	k.vy = 5.0
	var far := 0.0
	var fell := false
	for q in 40:
		var x := lerpf(-0.3, 1.6, sin(PI * minf(q / 18.0, 1.0)))
		var p := t.point(40.0, t.main.limit + x)
		k.pos = Vector3(p.x, k.pos.y, p.z)
		k.step(KartInput.new(), RaceWorld.DT)
		far = maxf(far, k.loc.lat - k.loc.limit)
		fell = fell or k.fall > 0.0
	check(far > 1.4 and not fell and k.grounded, "saltello %.1f m oltre l'orlo e rientro: nessuna caduta" % far)
	# con mezzo kart fuori si puo' ancora sterzare e tornare
	k.place(40.0, t.main.limit + 0.4)
	k.stall = 0.0
	k.speed = 18.0
	var inp := KartInput.new()
	inp.gas = true
	fell = false
	for q in 90:
		var to := t.point(k.loc.s + 14.0, 0.0) - k.pos
		inp.steer = clampf(wrapf(k.vyaw - atan2(-to.x, -to.z), -PI, PI) * 3.0, -1, 1)
		k.step(inp, RaceWorld.DT)
		fell = fell or k.fall > 0.0
	check(not fell and k.loc.lat < t.main.limit - 1.0, "centro del kart 0.4 m fuori, si sterza verso la pista: recuperato (ora a %.1f m dal centro)" % k.loc.lat)

class_name BotDriver
extends RefCounted
## Pilota automatico: segue la linea, frena per la curvatura, usa drift e scorciatoie.

var lane := 0.0
var skill := 1.0 ## 0..1
var take_shortcut := false ## conosce i tagli, ma ci entra solo con una spinta in corso o un fungo in mano
var pace := 1.0 ## parte della velocita' massima che usa; appena sopra 1 solo nel livello Campione
var always_cut := false ## solo prove: taglia comunque
var inp := KartInput.new()
var _stuck := 0.0
var _hold := 0.0
var _arena: ArenaBot

## Prepara il pilota n (0 = il piu' forte) di un gruppo di tot, secondo data/physics.json -> bot_levels.
func set_level(level: int, n: int, tot: int) -> void:
	var l: Dictionary = Catalog.phys.bot_levels[clampi(level, 0, Catalog.phys.bot_levels.size() - 1)]
	var f := float(n) / maxf(tot - 1, 1.0)
	skill = lerpf(l.skill[0], l.skill[1], f)
	pace = lerpf(l.ritmo[0], l.ritmo[1], f)
	take_shortcut = n < int(l.tagli)

func think(k: KartSim, w: RaceWorld) -> KartInput:
	if w.arena():
		if _arena == null:
			_arena = ArenaBot.new()
			_arena.skill = skill
		return _arena.drive(w.karts.find(k), k, w)
	var tr := w.track
	if w.time < 0.0:
		inp.gas = -w.time < lerpf(0.25, 0.7, skill)
		return inp
	var look := 6.0 + k.speed * 0.42
	var aim := _aim(k, tr, look)
	var to := aim - k.pos
	var err := wrapf(k.vyaw - atan2(-to.x, -to.z), -PI, PI) # + = serve destra
	# schiva gli ostacoli davanti
	var f := KartSim.dir(k.vyaw)
	for o in w.obstacles_ahead():
		var d := o - k.pos
		if d.length_squared() > 324.0 * w.pace * w.pace:
			continue
		var side := d.dot(Vector3(-f.z, 0, f.x))
		if d.dot(f) > 1.0 and d.length() < 18.0 * w.pace and absf(side) < 3.4:
			err += (-0.3 if side > 0.0 else 0.3) * skill
	if k.cream > 0.0: # torta in faccia: mira peggio e alza il piede, come chi vede poco. Con il finire dell'effetto passa
		err += sin(w.time * 2.7 + lane) * 0.16 * minf(k.cream, 1.0)
	# curvatura massima e media in arrivo
	var peak := 0.0
	var mean := 0.0
	var st := tr.main if k.loc.branch < 0 else tr.branches[k.loc.branch]
	for q in 12:
		var c := st.curv[st.wrap_i(k.loc.i + int(q * 2 * w.pace))] # piu' forte si va, piu' lontano si guarda
		peak = maxf(peak, absf(c))
		mean += c / 12.0
	var vsafe := k.specs.turn * lerpf(1.05, 1.45, skill) * (1.0 + absf(k.loc.bank) * float(Catalog.phys.pendenza.appoggio)) / maxf(peak, 0.001)
	if k.cream > 0.0:
		vsafe *= 0.85
	inp.gas = k.speed < minf(vsafe, k.specs.vmax * minf(pace, 1.0) * k.hill() if pace < 1.0 and k.star <= 0.0 else INF)
	if k.cream > 0.0 and k.speed > k.specs.vmax * 0.9:
		inp.gas = false
	inp.brake = k.speed > vsafe * 1.25
	if k.drift_dir == 0:
		inp.steer = clampf(err * 3.0, -1, 1)
		inp.drift = skill > 0.3 and absf(mean) > 0.022 and signf(mean) == signf(err) and absf(err) > 0.1 and k.speed > k.specs.vmax * 0.6 and not k.held_drift
	else:
		inp.steer = clampf(err * 4.0, -1, 1)
		inp.drift = mean * k.drift_dir > 0.008 and err * k.drift_dir > -0.25 and k.drift_level < 3
	if k.trick and not k.grounded:
		inp.drift = not k.held_drift
	if k.glide > 0.0: # in volo: un'acrobazia se resta il tempo di finirla; i piu' bravi ne provano di piu'
		inp.drift = not k.held_drift and k.stunt_t <= 0.0 and k.stunts < 1 + int(skill * 2.0) and k.air_left() > k.stunt_time() * lerpf(1.6, 1.15, skill)
	inp.item = _item(k, w, mean)
	_stuck = _stuck + RaceWorld.DT if k.speed < 1.5 and k.spin <= 0.0 and k.stall <= 0.0 else 0.0
	if _stuck > 2.5:
		_stuck = 0.0
		k.respawn()
	return inp

func _aim(k: KartSim, tr: TrackPath, look: float) -> Vector3:
	for b in tr.branches.size():
		var st := tr.branches[b]
		var into := fposmod(k.loc.s - st.from_s + 30.0, tr.length) - 30.0
		if (k.loc.branch == b or (into < 85.0 and _cuts(k))) and into + look > 0.0:
			var at := k.loc.i * st.step if k.loc.branch == b else into
			if at + look < st.length:
				return st.pts[st.wrap_i(int((at + look) / st.step))]
			return tr.point(st.from_s + st.span + at + look - st.length)
	return tr.point(k.loc.s + look, _strip_lane(k, tr, look))

## Se davanti c'e' una striscia dello scatto ci si sposta sopra: i piu' bravi sempre, gli altri solo se e' dalla loro parte.
func _strip_lane(k: KartSim, tr: TrackPath, look: float) -> float:
	if not Catalog.phys.strisce or skill < 0.3:
		return lane
	for p: Dictionary in tr.pads:
		if fposmod(p.s + p.len - k.loc.s, tr.length) < look + 28.0 and (skill > 0.7 or p.lat * lane > 0.0):
			return p.lat
	return lane

func _cuts(k: KartSim) -> bool:
	if always_cut or not take_shortcut:
		return always_cut
	return k.boost > 0.5 or (k.item >= 0 and k.roulette <= 0.0 and Catalog.items[k.item].uso in ["turbo", "dorato"])

## Usa l'oggetto quando serve, dopo un attimo di riflessione che dipende dall'abilita.
func _item(k: KartSim, w: RaceWorld, bend: float) -> bool:
	if k.item < 0 or k.roulette > 0.0:
		_hold = 0.0
		return false
	_hold += RaceWorld.DT
	if k.held_item or _hold < lerpf(2.5, 0.6, skill):
		return false
	var f := KartSim.dir(k.yaw)
	match Catalog.items[k.item].uso:
		"turbo", "dorato":
			if skill > 0.6 and _targeted(k, w): # scatta mentre la Girandola si tuffa
				return k.boost <= 0.0
			return k.boost <= 0.0 and (absf(bend) < 0.012 or k.loc.surface == "fuori" or k.loc.branch >= 0)
		"trappola":
			for o in w.karts:
				var d := k.pos - o.pos
				if o != k and d.length() < 14.0 and d.dot(f) > 2.0:
					return true
			return _hold > 9.0
		"colpo":
			for o in w.karts:
				var d := o.pos - k.pos
				if o != k and d.length() < 28.0 and d.normalized().dot(f) > 0.985:
					return true
			return _hold > 9.0
		"inseguitore":
			return w.karts[w.order[0]] != k
		"caccia", "torta", "rallenta", "razzo":
			return w.karts[w.order[0]] != k or _hold > 12.0
		"scudo":
			return _targeted(k, w) or _hold > lerpf(2.0, 5.0, skill)
	return _hold > 2.0

func _targeted(k: KartSim, w: RaceWorld) -> bool:
	for t: Dictionary in w.items.things:
		if t.fase > 0 and Catalog.items[t.kind].uso == "caccia" and w.karts[t.target] == k:
			return t.fase == 2 or Catalog.items[k.item].uso == "scudo"
	return false

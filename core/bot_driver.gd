class_name BotDriver
extends RefCounted
## Pilota automatico: segue la linea, frena per la curvatura, usa drift e scorciatoie.

var lane := 0.0
var skill := 1.0 ## 0..1
var take_shortcut := false
var inp := KartInput.new()
var _stuck := 0.0
var _hold := 0.0

func think(k: KartSim, w: RaceWorld) -> KartInput:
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
		if d.length_squared() > 324.0:
			continue
		var side := d.dot(Vector3(-f.z, 0, f.x))
		if d.dot(f) > 1.0 and d.length() < 18.0 and absf(side) < 3.4:
			err += (-0.3 if side > 0.0 else 0.3) * skill
	# curvatura massima e media in arrivo
	var peak := 0.0
	var mean := 0.0
	var st := tr.main if k.loc.branch < 0 else tr.branches[k.loc.branch]
	for q in 12:
		var c := st.curv[st.wrap_i(k.loc.i + q * 2)]
		peak = maxf(peak, absf(c))
		mean += c / 12.0
	var vsafe := k.specs.turn * lerpf(1.05, 1.45, skill) / maxf(peak, 0.001)
	inp.gas = k.speed < vsafe
	inp.brake = k.speed > vsafe * 1.25
	if k.drift_dir == 0:
		inp.steer = clampf(err * 3.0, -1, 1)
		inp.drift = skill > 0.3 and absf(mean) > 0.022 and signf(mean) == signf(err) and absf(err) > 0.1 and k.speed > k.specs.vmax * 0.6 and not k.held_drift
	else:
		inp.steer = clampf(err * 4.0, -1, 1)
		inp.drift = mean * k.drift_dir > 0.008 and err * k.drift_dir > -0.25 and k.drift_level < 3
	if k.trick and not k.grounded:
		inp.drift = not k.held_drift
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
		if (k.loc.branch == b or (take_shortcut and into < 85.0)) and into + look > 0.0:
			var at := k.loc.i * st.step if k.loc.branch == b else into
			if at + look < st.length:
				return st.pts[st.wrap_i(int((at + look) / st.step))]
			return tr.point(st.from_s + st.span + at + look - st.length)
	return tr.point(k.loc.s + look, lane)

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
			return k.boost <= 0.0 and (absf(bend) < 0.012 or k.loc.surface in ["fuori", "taglio"])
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
			return w.order[0] >= 0 and w.karts[w.order[0]] != k
	return _hold > 2.0

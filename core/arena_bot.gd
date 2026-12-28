class_name ArenaBot
extends RefCounted
## Pilota automatico delle arene: cerca un cubo se non ha niente in mano, altrimenti da' la caccia al kart piu' vicino. Con la bomba insegue, senza la bomba scappa da chi ce l'ha.

var skill := 1.0
var inp := KartInput.new()
var _hold := 0.0
var _stuck := 0.0
var _back := 0.0
var _prey := -1
var _think := 0.0

func drive(i: int, k: KartSim, w: RaceWorld) -> KartInput:
	inp.drift = false
	if w.time < 0.0 or k.out:
		inp.gas = false
		inp.item = false
		return inp
	_think -= RaceWorld.DT
	if _prey < 0 or w.karts[_prey].out or _think <= 0.0:
		_prey = _nearest(i, w)
		_think = lerpf(2.5, 0.7, skill)
	var rules: ArenaRules = w.rules
	var goal := k.pos + KartSim.dir(k.yaw) * 10.0
	var bomber := rules.holder() if rules.kind == "bomba" else -1
	if bomber >= 0 and bomber != i and _ring(w, k, w.karts[bomber]) < 34.0: # via, dall'altra parte
		var away := -signf(wrapf(w.karts[bomber].loc.s - k.loc.s, -w.track.length * 0.5, w.track.length * 0.5))
		goal = w.track.point(k.loc.s + (away if away != 0.0 else 1.0) * 14.0, lerpf(k.loc.lat, w.track.main.half * 0.55 * (1.0 if i % 2 else -1.0), 0.4))
	elif bomber != i and k.item < 0 and k.roulette <= 0.0:
		goal = _box(k, w)
	elif _prey >= 0:
		var foe := w.karts[_prey]
		var lead := foe.pos + KartSim.dir(foe.vyaw) * foe.speed * clampf(foe.pos.distance_to(k.pos) / 45.0, 0.0, 0.8) * skill
		goal = ArenaRules.toward(w.track, k.loc, foe.loc, lead)
	var to := goal - k.pos
	var err := wrapf(k.yaw - atan2(-to.x, -to.z), -PI, PI)
	if absf(k.loc.lat) > k.loc.limit - 3.5: # vicino al muro: prima di tutto staccarsene
		var inward := -k.loc.right * signf(k.loc.lat)
		if KartSim.dir(k.yaw).dot(inward) < 0.25:
			var slide := (inward + KartSim.dir(k.yaw)).normalized()
			err = wrapf(k.yaw - atan2(-slide.x, -slide.z), -PI, PI)
	if k.cream > 0.0:
		err += sin(w.time * 2.7 + i) * 0.2
	inp.steer = clampf(err * 2.6, -1.0, 1.0)
	inp.gas = absf(err) < 1.1 or k.speed < k.specs.vmax * 0.5
	inp.brake = absf(err) > 1.9 and k.speed > k.specs.vmax * 0.55
	_stuck = _stuck + RaceWorld.DT if absf(k.speed) < 2.0 and k.spin <= 0.0 else 0.0
	if _stuck > 0.8:
		_stuck = 0.0
		_back = 0.7
	if _back > 0.0: # contro un muro: indietro e si gira
		_back -= RaceWorld.DT
		inp.gas = false
		inp.brake = true
		inp.steer = -inp.steer
	inp.item = _item(i, k, w)
	return inp

func _nearest(i: int, w: RaceWorld) -> int:
	var best := -1
	var bd := INF
	for j in w.karts.size():
		var o := w.karts[j]
		if j != i and not o.out:
			var d := o.pos.distance_to(w.karts[i].pos) * (1.6 if o.invuln > 0.6 else 1.0)
			if d < bd:
				bd = d
				best = j
	return best

func _ring(w: RaceWorld, a: KartSim, b: KartSim) -> float:
	return absf(wrapf(b.loc.s - a.loc.s, -w.track.length * 0.5, w.track.length * 0.5)) + absf(a.loc.lat - b.loc.lat) * 0.5

func _box(k: KartSim, w: RaceWorld) -> Vector3:
	var best := k.pos + KartSim.dir(k.yaw) * 10.0
	var at := k.loc
	var bd := INF
	for b: Dictionary in w.items.boxes:
		if b.wait <= 0.0:
			var to: Vector3 = b.pos - k.pos
			var d := to.length() * (1.0 if to.dot(KartSim.dir(k.yaw)) > 0.0 else 2.2)
			if d < bd:
				bd = d
				best = b.pos
				at = TrackPath.spot(b.s, b.lat)
	return ArenaRules.toward(w.track, k.loc, at, best)

func _item(i: int, k: KartSim, w: RaceWorld) -> bool:
	if k.item < 0 or k.roulette > 0.0:
		_hold = 0.0
		return false
	_hold += RaceWorld.DT
	if k.held_item or _hold < lerpf(1.8, 0.4, skill):
		return false
	var f := KartSim.dir(k.yaw)
	match Catalog.items[k.item].uso:
		"colpo", "inseguitore":
			for o in w.karts:
				var d := o.pos - k.pos
				if o != k and not o.out and d.length() < 34.0 and d.normalized().dot(f) > (0.975 if Catalog.items[k.item].uso == "colpo" else 0.6):
					return true
			return _hold > 10.0
		"trappola":
			for o in w.karts:
				var d := k.pos - o.pos
				if o != k and not o.out and d.length() < 14.0 and d.dot(f) > 2.0:
					return true
			return _hold > 6.0
		"turbo", "dorato":
			return k.boost <= 0.0 and absf(inp.steer) < 0.5
	return _hold > 1.2

class_name RaceWorld
extends RefCounted
## Gara completa e autorevole: via, contatti, scia, ostacoli, checkpoint, giri, classifica. Gira sull'host.

const DT := 1.0 / 60.0
const COUNTDOWN := 3.0
const CHECKPOINTS := 8

var track: TrackPath
var karts: Array[KartSim] = []
var order: Array[int] = []
var time := -COUNTDOWN ## 0 = via
var tick := 0
var gas_since: PackedFloat32Array = [] ## da quando ogni pilota tiene il gas prima del via
var items: ItemSystem
const MAX_LAPS := 9
var race_laps := 0 ## giri scelti da chi gioca; 0 = quelli consigliati per la pista
var endless := false ## allenamento: si gira finche' si vuole
var alone := false ## qualifica: i kart si attraversano e non si danno la scia
var rules: RefCounted ## ArenaRules, ClockRules o QualyRules; null = gara normale
var only := {} ## se non e' vuoto, dai cubi escono solo questi oggetti: id -> peso
var teams := PackedInt32Array() ## squadra di ogni kart; vuoto = ognuno per se'
var marks: Array[PackedFloat32Array] = [] ## per ogni kart, a che ora ha chiuso ciascun giro (solo dove la gara viene calcolata, non dagli ospiti)
var born := PackedFloat32Array() ## a che ora ogni kart e' entrato in questa mappa; 0 = era al via
var pace := 1.0 ## quanto si va piu' forte della 200 cc: oggetti lanciati e colpo d'occhio dei bot si adeguano
var _ahead := PackedVector3Array() ## ostacoli fra 0.4 s, calcolati una volta per passo per tutti i bot
var _ahead_tick := -1

func _init(track_data: Dictionary, sd := 1) -> void:
	track = TrackPath.new(track_data)
	items = ItemSystem.new(self, sd)

## field = quanti partono: in tanti le file si stringono, cosi' l'ultimo resta sul rettilineo del via (`griglia` in data/physics.json).
func add_kart(kart: Dictionary, cc: String, field := 8) -> int:
	pace = maxf(pace, float(Catalog.phys.cc[cc]) / float(Catalog.phys.cc["200"]))
	var i := karts.size()
	var k := KartSim.new(KartSpecs.make(kart, cc), track)
	var grid: Dictionary = Catalog.phys.griglia
	var back := float(grid.primo) + i * minf(float(grid.passo), (float(grid.fondo) - float(grid.primo)) / maxf(field - 1.0, 1.0))
	k.place(-back, (-1 if i % 2 == 0 else 1) * track.main.half * 0.4)
	k.progress = -back
	karts.append(k)
	order.append(i)
	marks.append(PackedFloat32Array())
	gas_since.append(-1.0)
	born.append(0.0)
	return i

## Mappa in cui si entra gia' in corsa: niente conto alla rovescia, i kart arrivano uno alla volta con admit().
func flying() -> void:
	tick = int(round(COUNTDOWN / DT))
	time = 0.0

func admit(k: KartSim) -> int:
	var i := karts.size()
	karts.append(k)
	order.append(i)
	marks.append(PackedFloat32Array())
	gas_since.append(-1.0)
	born.append(time)
	return i

## Scioglie il riferimento circolare mondo <-> oggetti.
func free_refs() -> void:
	items.world = null

func laps() -> int:
	return 1 << 30 if endless else laps_for(track.data, race_laps)

static func laps_for(data: Dictionary, choice: int) -> int:
	return clampi(choice, 1, MAX_LAPS) if choice > 0 else int(data.laps)

## Durata dei giri completati da un kart.
func lap_times(i: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for n in marks[i].size():
		out.append(marks[i][n] - (marks[i][n - 1] if n > 0 else born[i]))
	return out

func finished() -> bool:
	return karts.all(func(k: KartSim) -> bool: return k.finish_time >= 0.0)

func step(inputs: Array) -> void:
	tick += 1
	time = tick * DT - COUNTDOWN
	for k in karts:
		k.events = 0
	if time < 0.0:
		for i in karts.size():
			if not (inputs[i] as KartInput).gas:
				gas_since[i] = -1.0
			elif gas_since[i] < 0.0:
				gas_since[i] = -time
		return
	var free: bool = Catalog.phys.free_boosts
	if free and tick == int(round(COUNTDOWN / DT)):
		_launch()
	for i in karts.size():
		karts[i].step(inputs[i], DT)
	if not alone:
		_contacts()
		_slipstream(inputs)
	_obstacles()
	items.step(inputs, DT)
	if not arena():
		for i in karts.size():
			_laps(i)
	if rules:
		rules.step(DT)
	_rank()

func arena() -> bool:
	return rules != null and rules.arena

## Compagni di squadra: gli oggetti e gli urti di uno non fanno danno all'altro.
func mates(a: int, b: int) -> bool:
	return a != b and a >= 0 and b >= 0 and not teams.is_empty() and teams[a] == teams[b]

func _launch() -> void:
	var p := Catalog.phys
	for i in karts.size():
		var g := gas_since[i]
		if g >= float(p.rocket_window[0]) and g <= float(p.rocket_window[1]):
			karts[i].add_boost(p.rocket_boost)
			karts[i].events |= KartSim.Ev.TURBO
		elif g >= float(p.stall_before):
			karts[i].stall = p.stall_time
			karts[i].events |= KartSim.Ev.STALL

## Ogni kart e' lungo, non tondo: due cerchi, uno sul muso e uno sulla coda. Si separa la coppia di cerchi piu' vicina.
func _contacts() -> void:
	var r := float(Catalog.phys.body_radius) * 2.0
	var half := float(Catalog.phys.body_offset)
	var reach := pow(r + half * 2.0, 2.0)
	for i in karts.size():
		for j in range(i + 1, karts.size()):
			var a := karts[i]
			var b := karts[j]
			var d := b.pos - a.pos
			if absf(d.y) > 1.5 or a.lost() or b.lost():
				continue
			d.y = 0.0
			if d.length_squared() >= reach:
				continue
			var fa := KartSim.dir(a.yaw) * half
			var fb := KartSim.dir(b.yaw) * half
			var near := Vector3.INF
			for x: Vector3 in [d + fb - fa, d + fb + fa, d - fb - fa, d - fb + fa]:
				if x.length_squared() < near.length_squared():
					near = x
			var l := near.length()
			if l >= r:
				continue
			var nrm := near / l if l > 0.001 else a.loc.right
			var share := b.specs.mass / (a.specs.mass + b.specs.mass)
			if a.mighty() != b.mighty(): # Gazzosa o Discosfera: chi le ha non si sposta, l'altro va in testacoda (i compagni no)
				var hurt := b if a.mighty() else a
				if not mates(i, j):
					share = 0.0 if a.mighty() else 1.0
					hurt.struck = i if a.mighty() else j
					hurt.hit()
				var away := nrm if a.mighty() else -nrm
				if away.dot(hurt.loc.tan) > 0.0: # preso da dietro
					_run_over(hurt, away, r - l)
					continue
			a.pos -= nrm * (r - l) * share
			b.pos += nrm * (r - l) * (1.0 - share)
			var rel := (KartSim.dir(a.vyaw) * a.speed - KartSim.dir(b.vyaw) * b.speed).dot(nrm)
			if rel > 0.0:
				_push(a, -nrm * rel * share * 1.2)
				_push(b, nrm * rel * (1.0 - share) * 1.2)

## Chi e' preso da dietro da Gazzosa o Discosfera si sposta di lato e basta: spinto in avanti ci guadagnerebbe strada e velocita'.
func _run_over(k: KartSim, away: Vector3, deep: float) -> void:
	var x := away.dot(k.loc.right)
	var side := signf(x) if absf(x) > 0.05 else (-1.0 if k.loc.lat > 0.0 else 1.0) # in pieno: verso il centro della strada
	k.pos += k.loc.right * side * maxf(absf(x) * deep, minf(deep, float(Catalog.phys.ram_aside) * DT))

func _push(k: KartSim, dv: Vector3) -> void:
	var v := KartSim.dir(k.vyaw) * k.speed + dv
	if k.speed > 1.0 and v.dot(KartSim.dir(k.yaw)) > 0.0:
		k.speed = v.length()
		k.vyaw = atan2(-v.x, -v.z)

func _slip_strength(a: KartSim, b: KartSim) -> float:
	var p := Catalog.phys
	if a == b or a.loc.branch != b.loc.branch or b.lost() or not b.grounded or b.finish_time >= 0.0:
		return 0.0
	if a.pos.distance_squared_to(b.pos) > pow(float(p.slip_max) + float(p.slip_height) + float(p.slip_width) + 1.0, 2.0): # troppo lontani: inutile fare i conti
		return 0.0
	if b.speed < b.specs.vmax * float(p.slip_leader_speed_min) or b.spin > 0.0 or b.stall > 0.0 or b.loc.surface == "fuori":
		return 0.0
	var gap := wrapf(b.loc.s - a.loc.s, -track.length * 0.5, track.length * 0.5)
	if gap <= 0.0: # la scia la da' solo chi e' davanti lungo la pista
		return 0.0
	var aft := KartSim.dir(a.vyaw)
	var lead := KartSim.dir(b.vyaw)
	var alignment := aft.dot(lead)
	if alignment < float(p.slip_alignment):
		return 0.0
	var separation := b.pos - a.pos
	if absf(separation.y) > float(p.slip_height) + (gap * 0.25 if track.hilly and gap < 20.0 else 0.0): # su una salita chi e' davanti sta anche piu' in alto
		return 0.0
	separation.y = 0.0
	var along := separation.dot(lead)
	if along < float(p.slip_min) or along > float(p.slip_max) or separation.dot(aft) < float(p.slip_min) or separation.dot(KartSim.dir(a.yaw)) < float(p.slip_min):
		return 0.0
	var lateral := absf(separation.dot(Vector3(-lead.z, 0.0, lead.x)))
	var width := lerpf(float(p.slip_width_near), float(p.slip_width), clampf(inverse_lerp(float(p.slip_min), float(p.slip_max), along), 0.0, 1.0))
	if lateral >= width:
		return 0.0
	var distance_quality := 1.0 - clampf(absf(along - float(p.slip_ideal)) / (float(p.slip_ideal) - float(p.slip_min) if along < float(p.slip_ideal) else float(p.slip_max) - float(p.slip_ideal)), 0.0, 1.0)
	var center_quality := 1.0 - lateral / width
	var heading_quality := clampf(inverse_lerp(float(p.slip_alignment), 1.0, alignment), 0.0, 1.0)
	return lerpf(float(p.slip_charge_min), 1.0, 0.5 * distance_quality + 0.3 * center_quality + 0.2 * heading_quality)

func _slipstream(inputs: Array) -> void:
	var p := Catalog.phys
	var rewards: Array[KartSim] = []
	for i in karts.size():
		var a := karts[i]
		var inp: KartInput = inputs[i]
		var disqualified: bool = not p.slip_enabled or a.finish_time >= 0.0 or a.lost() or a.spin > 0.0 or a.stall > 0.0 or a.slow > 0.0 or a.mighty() or a.boost > 0.0 or a.mini > 0.0 or a.strip > 0.0 or (a.events & (KartSim.Ev.WALL | KartSim.Ev.SPIN | KartSim.Ev.RESPAWN)) != 0
		if disqualified or inp.brake:
			a.slip = 0.0
			continue
		var strength := 0.0
		if inp.gas and a.grounded and a.loc.surface != "fuori" and a.speed >= a.specs.vmax * float(p.slip_speed_min):
			for b in karts:
				strength = maxf(strength, _slip_strength(a, b))
		if strength > 0.0:
			a.slip = minf(float(p.slip_time), a.slip + strength * DT)
			if a.slip >= float(p.slip_time) - 1e-05:
				rewards.append(a)
		else:
			a.slip = maxf(0.0, a.slip - float(p.slip_decay) * DT)
	for a in rewards:
		a.slip = 0.0
		a.add_boost(float(p.slip_boost))
		a.events |= KartSim.Ev.SLIP

func obstacles_ahead() -> PackedVector3Array:
	if _ahead_tick != tick:
		_ahead_tick = tick
		_ahead.clear()
		for o: Dictionary in track.data.obstacles:
			_ahead.append(track.obstacle_pos(o, time + 0.4))
	return _ahead

func _obstacles() -> void:
	for o: Dictionary in track.data.obstacles:
		var op := track.obstacle_pos(o, time)
		for k in karts:
			if k.lost():
				continue
			var d := k.pos - op
			if absf(d.x) < 5.0 and absf(d.z) < 5.0 and d.y > -1.5 and d.y < float(o.h) \
					and Vector2(d.x, d.z).length() < float(o.r) + float(Catalog.phys.kart_radius):
				if k.mighty():
					_shove(k, d, float(o.r) + float(Catalog.phys.kart_radius))
				else:
					k.hit()
			elif k.rocket > 0.0: # la Gazzosa si sposta in anticipo e passa di fianco
				var along := d.dot(k.loc.tan)
				if along < 0.0 and along > -16.0 and absf(d.y) < 4.0:
					var side := d.dot(k.loc.right)
					if absf(side) < float(o.r) + float(Catalog.phys.kart_radius) + 0.4:
						k.pos += k.loc.right * (1.0 if side >= 0.0 else -1.0) * float(Catalog.phys.rocket_dodge) * DT
						track.locate(k.loc, k.pos)

## Un ostacolo resta solido anche per chi e' invulnerabile: lo si costeggia, perdendo la velocita' con cui ci si andava contro.
func _shove(k: KartSim, d: Vector3, reach: float) -> void:
	d.y = 0.0
	var n := d.normalized() if d.length() > 0.01 else k.loc.right
	if k.rocket > 0.0: # solo di lato: spinta indietro resterebbe ferma contro l'ostacolo
		n = k.loc.right * (1.0 if d.dot(k.loc.right) >= 0.0 else -1.0)
	k.pos += n * (reach - d.length())
	track.locate(k.loc, k.pos)
	if k.rocket <= 0.0:
		var into := -KartSim.dir(k.vyaw).dot(n) * k.speed
		if into > 0.0:
			var v := KartSim.dir(k.vyaw) * k.speed + n * into
			k.speed = v.length()
			if k.speed > 0.5:
				k.vyaw = atan2(-v.x, -v.z)
			if into > 5.0:
				k.events |= KartSim.Ev.WALL

func _laps(i: int) -> void:
	var k := karts[i]
	if k.finish_time >= 0.0:
		return
	var cp := int(floorf(k.progress / (track.length / CHECKPOINTS)))
	if cp > k.best_cp:
		k.best_cp = cp
	var l := k.best_cp / CHECKPOINTS
	if l > k.lap:
		k.lap = l
		marks[i].append(time - clampf((k.progress - l * track.length) / maxf(k.speed, 1.0), 0.0, DT)) # l'istante esatto della linea, fra un passo e l'altro
		k.events |= KartSim.Ev.LAP
		if l >= laps():
			k.finish_time = time
			k.events |= KartSim.Ev.FINISH

func _rank() -> void:
	if rules and rules.has_method("rank"):
		rules.rank(order)
		return
	order.sort_custom(func(a: int, b: int) -> bool:
		var x := karts[a]
		var y := karts[b]
		if (x.finish_time >= 0.0) != (y.finish_time >= 0.0):
			return x.finish_time >= 0.0
		if x.finish_time >= 0.0 and x.finish_time != y.finish_time:
			return x.finish_time < y.finish_time
		if x.progress != y.progress and x.finish_time < 0.0:
			return x.progress > y.progress
		return a < b)

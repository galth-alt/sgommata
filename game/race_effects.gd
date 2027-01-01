class_name RaceEffects
extends RefCounted
## Suoni, scintille, vibrazioni e scritte dei giri durante la gara. Legge lo stato della gara e non cambia mai la simulazione.

var race: Race
var last_lap := 0
var seen := {} ## contatori gia mostrati, per kart
var box_on: Array[bool] = []
var beep := 4 ## ultimo numero del conto alla rovescia suonato; 0 = via, -1 = arrivato
var was_item := -1 ## oggetto in mano al passo prima: serve a capire quando viene usato
var was_n := 0
var was_roll := false
var jumps := {} ## kart -> acrobazie gia' mostrate
var bodies := {} ## corpi in pista visti al passo prima: id -> dati
var powered := {} ## kart -> Discosfera o Gazzosa gia' annunciate
var was_cream := 0.0
var was_stunts := 0 ## acrobazie del volo in corso, da nominare all'atterraggio
var flying := false
var _alarm := 0.0
var _slow := 0.0

func _init(r: Race) -> void:
	race = r

## Si entra in una mappa gia' in corsa: cio' che e' successo prima non va mostrato, e non c'e' conto alla rovescia.
func catch_up() -> void:
	beep = 0
	last_lap = race.me().lap
	for i in race.views.size():
		var v := race.views[i]
		seen[i] = [v.hits, v.boosts, v.lands, v.exits]
	var k := race.me()
	was_roll = k.roulette > 0.0
	was_item = k.item
	was_n = k.item_n
	was_cream = k.cream
	_slow = k.slow
	flying = k.glide > 0.0
	for t: Dictionary in race.things():
		bodies[t.id] = t

## Una volta per passo di fisica. e = eventi (KartSim.Ev) del kart di chi gioca.
func play(e: int) -> void:
	_effects(e)
	if e & KartSim.Ev.SLIP and race.me().boost > 0.0:
		race.gui.slipstream_burst()
	if e & (KartSim.Ev.SPIN | KartSim.Ev.WALL):
		Input.vibrate_handheld(120)
	elif e & (KartSim.Ev.TURBO | KartSim.Ev.PAD | KartSim.Ev.TRICK | KartSim.Ev.BLOCK | KartSim.Ev.SLIP):
		Input.vibrate_handheld(35)
	if not race.watch and race.me().lap > last_lap and race.me().finish_time < 0.0:
		last_lap = race.me().lap
		race.big.text = "ULTIMO GIRO" if last_lap == race.world.laps() - 1 else "GIRO %d" % (last_lap + 1)
		race.flash = 1.4
		race.sound.play("giro")
		if last_lap == race.world.laps() - 1:
			race.sound.hurry()

## Decollo del proprio kart e nome dell'acrobazia riuscita.
func _stunts(e: int) -> void:
	var k := race.me()
	if (k.glide > 0.0) != flying:
		flying = k.glide > 0.0
		if flying:
			race.sound.play("lancio", 0.9, 0.8)
			race.shake = maxf(race.shake, 0.3)
	if e & KartSim.Ev.TRICK and was_stunts > 0:
		race.big.text = ["ACROBAZIA!", "DOPPIA ACROBAZIA!", "TRIPLA ACROBAZIA!"][was_stunts - 1]
		race.flash = maxf(race.flash, 0.9)
	was_stunts = k.stunts - int(k.stunt_t > 0.0) if flying else 0

## Suoni ed esplosioni: si ricavano dai cambi di stato, quindi valgono uguali per host e ospiti.
func _effects(e: int) -> void:
	for i in race.views.size():
		var v := race.views[i]
		var old: Array = seen.get(i, [0, 0, 0, 0])
		var own := i == race.mine
		var loud := 1.0 if own else clampf(1.0 - v.sim.pos.distance_to(race.me().pos) / 40.0, 0, 1) * 0.6
		if v.hits != old[0]:
			Fx.burst(race, "urto", v.sim.pos + Vector3(0, 0.9, 0))
			race.sound.play("urto", loud)
			if own:
				race.shake = 1.0
		if v.boosts != old[1]:
			race.sound.play("turbo", loud)
			if own:
				race.shake = maxf(race.shake, 0.45)
		if v.lands != old[2]:
			if v.near:
				Fx.burst(race, "tonfo", v.sim.pos + Vector3(0, 0.15, 0), v.dust())
			if own:
				race.sound.play("atterra", 0.5)
		if v.exits != old[3]:
			race.sound.play("turbo", loud * 0.55, 1.35)
			if own:
				race.shake = maxf(race.shake, 0.25)
		seen[i] = [v.hits, v.boosts, v.lands, v.exits]
		if v.stunt and v.stunt.started != jumps.get(i, 0):
			jumps[i] = v.stunt.started
			if v.near:
				Fx.burst(race, "acrobazia", v.sim.pos + Vector3(0, 1.0, 0))
			race.sound.play("salto", loud, 0.95 + 0.17 * v.sim.stunts)
	_stunts(e)
	race.skids.step(race.views, race.world.time)
	for i in race.world.items.boxes.size():
		var on: bool = race.world.items.boxes[i].wait <= 0.0
		if i >= box_on.size():
			box_on.append(on)
		if box_on[i] and not on:
			var p: Vector3 = race.world.items.boxes[i].pos
			var d := p.distance_to(race.me().pos)
			if d < 60.0:
				Fx.burst(race, "cubo", p + Vector3(0, 1.0, 0))
				race.sound.play("cubo", clampf(1.0 - d / 40.0, 0, 1))
		box_on[i] = on
	var k := race.me()
	if e & KartSim.Ev.WALL:
		Fx.burst(race, "striscio", k.pos + Vector3(0, 0.5, 0) + k.loc.right * signf(k.loc.lat) * 0.8)
		race.shake = maxf(race.shake, 0.6)
		race.sound.play("urto", 0.6, 0.8)
	if e & KartSim.Ev.FALL:
		race.sound.play("caduta", 0.9)
		Input.vibrate_handheld(180)
	if e & KartSim.Ev.RESPAWN and race.world.track.open:
		race.sound.play("lanterne", 0.8)
		race.gui.flash = Color(0.02, 0.05, 0.16, 1.0)
		race.cam_yaw = race.me().yaw
	if e & KartSim.Ev.HOP:
		race.sound.play("salto", 0.4)
	if e & KartSim.Ev.GATE:
		race.sound.play("pronto", 0.8, 1.2)
		race.gui.gift()
	if e & KartSim.Ev.BLOCK:
		race.sound.play("scudo", 0.9, 1.4)
		race.gui.flash = Color(0.5, 0.9, 1.0, 0.35)
	# oggetto in mano: pronto, usato
	if was_roll and k.roulette <= 0.0 and k.item >= 0:
		race.sound.play("pronto", 0.6)
	if was_item >= 0 and not was_roll and (k.item != was_item or k.item_n < was_n) and k.finish_time < 0.0:
		var it: Dictionary = Catalog.items[was_item]
		if it.uso == "rallenta":
			race.gui.flash = Color(0.95, 0.95, 1.0, 0.5)
		if not it.has("raggio") and not it.uso in ["turbo", "dorato", "lucente", "razzo"]: # gli altri suonano da _bodies, _powers o dallo scatto
			race.sound.play(it.suono)
	was_roll = k.roulette > 0.0
	was_item = k.item
	was_n = k.item_n
	if k.slow > _slow:
		race.gui.flash = Color(0.95, 0.95, 1.0, 0.5)
		race.sound.play("tuono", 0.8)
	_slow = k.slow
	_bodies()
	_powers()
	_pie(k)
	var left := int(ceilf(-race.world.time))
	if race.world.time < 0.0 and left < beep and left > 0 and left <= 3:
		beep = left
		race.sound.play("conto", 0.7)
	elif race.world.time >= 0.0 and beep > 0:
		beep = 0
		race.sound.play("via", 0.8)
	if k.finish_time >= 0.0 and beep == 0 and not race.watch:
		beep = -1
		race.sound.play("arrivo")
		Fx.burst(race, "coriandoli", k.pos + Vector3(0, 5, 0) + KartSim.dir(k.yaw) * 6.0)

func _loud(p: Vector3, reach := 45.0) -> float:
	return clampf(1.0 - p.distance_to(race.me().pos) / reach, 0.0, 1.0)

## Corpi in pista: suono quando nascono, scoppio quando spariscono, allarme se uno punta chi gioca. Vale uguale per host e ospiti.
func _bodies() -> void:
	var now := {}
	var threat := {}
	for t: Dictionary in race.things():
		now[t.id] = t
		var it: Dictionary = Catalog.items[t.kind]
		if not bodies.has(t.id):
			race.sound.play(it.suono, _loud(t.pos))
		if t.target == race.mine and it.uso in ["caccia", "inseguitore"]:
			var near := _loud(t.pos, 70.0)
			if near > 0.0 and (threat.is_empty() or it.uso == "caccia"):
				threat = {"id": it.id, "near": 1.0 if t.fase > 0 else near * 0.8}
	for id: int in bodies:
		if not now.has(id):
			var t: Dictionary = bodies[id]
			var it: Dictionary = Catalog.items[t.kind]
			var big: bool = it.uso == "caccia" and t.fase == 2
			var kind: String = it.fine if big or it.uso != "caccia" else "bolle"
			if t.pos.distance_to(race.me().pos) < 90.0:
				Fx.burst(race, kind, t.pos + Vector3(0, 0.5, 0))
			race.sound.play("fuochi" if big else ("bolle" if kind == "bolle" else "urto"), _loud(t.pos, 80.0 if big else 45.0) * (1.0 if big else 0.6))
			if big:
				race.shake = maxf(race.shake, _loud(t.pos, 25.0))
	bodies = now
	race.gui.threat = threat
	_alarm -= RaceWorld.DT
	if threat and _alarm <= 0.0:
		_alarm = lerpf(0.75, 0.16, threat.near)
		race.sound.play("allarme", 0.45, 1.0 + 0.3 * float(threat.near))
		if threat.near >= 1.0:
			Input.vibrate_handheld(30)

func _powers() -> void:
	for i in race.world.karts.size():
		var k := race.world.karts[i]
		var now := "gazzosa" if k.rocket > 0.0 else ("disco" if k.star > 0.0 else "")
		if now != powered.get(i, ""):
			powered[i] = now
			if now != "" and i != race.mine:
				race.sound.play(now, _loud(k.pos) * 0.7)
	var k := race.me()
	race.sound.power(powered.get(race.mine, ""),k.rocket <= 0.0 and k.star < float(Catalog.phys.star_warn))

func _pie(k: KartSim) -> void:
	if k.cream > was_cream + 0.5:
		race.sound.play("torta")
		race.splat.throw(k.cream)
	was_cream = k.cream

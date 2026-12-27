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

func _init(r: Race) -> void:
	race = r

## Una volta per passo di fisica. e = eventi (KartSim.Ev) del kart di chi gioca.
func play(e: int) -> void:
	_effects(e)
	if e & KartSim.Ev.SLIP and race.me().boost > 0.0:
		race.gui.slipstream_burst()
	if e & (KartSim.Ev.SPIN | KartSim.Ev.WALL):
		Input.vibrate_handheld(120)
	elif e & (KartSim.Ev.TURBO | KartSim.Ev.PAD | KartSim.Ev.TRICK | KartSim.Ev.BLOCK | KartSim.Ev.SLIP):
		Input.vibrate_handheld(35)
	if race.me().lap > last_lap and race.me().finish_time < 0.0:
		last_lap = race.me().lap
		race.big.text = "ULTIMO GIRO" if last_lap == race.world.laps() - 1 else "GIRO %d" % (last_lap + 1)
		race.flash = 1.4
		race.sound.play("giro")
		if last_lap == race.world.laps() - 1:
			race.sound.hurry()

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
		if v.lands != old[2] and own:
			race.sound.play("atterra", 0.5)
		if v.exits != old[3]:
			race.sound.play("turbo", loud * 0.55, 1.35)
			if own:
				race.shake = maxf(race.shake, 0.25)
		seen[i] = [v.hits, v.boosts, v.lands, v.exits]
		if v.near and v.sim.drift_dir != 0 and v.sim.grounded and race.world.tick % 2 == 0:
			race.skids.add(v.sim)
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
	if e & KartSim.Ev.BLOCK:
		race.sound.play("scudo", 0.9, 1.4)
		race.gui.flash = Color(0.5, 0.9, 1.0, 0.35)
	# oggetto in mano: pronto, usato
	if was_roll and k.roulette <= 0.0 and k.item >= 0:
		race.sound.play("pronto", 0.6)
	if was_item >= 0 and not was_roll and (k.item != was_item or k.item_n < was_n) and k.finish_time < 0.0:
		match Catalog.items[was_item].uso:
			"scudo": race.sound.play("scudo")
			"rallenta":
				race.sound.play("tuono")
				race.gui.flash = Color(0.95, 0.95, 1.0, 0.8)
			"trappola", "colpo", "inseguitore": race.sound.play("lancio")
	was_roll = k.roulette > 0.0
	was_item = k.item
	was_n = k.item_n
	if k.slow > 3.4:
		race.gui.flash = Color(0.95, 0.95, 1.0, 0.8)
		race.sound.play("tuono", 0.3)
	var left := int(ceilf(-race.world.time))
	if race.world.time < 0.0 and left < beep and left > 0 and left <= 3:
		beep = left
		race.sound.play("conto", 0.7)
	elif race.world.time >= 0.0 and beep > 0:
		beep = 0
		race.sound.play("via", 0.8)
	if k.finish_time >= 0.0 and beep == 0:
		beep = -1
		race.sound.play("arrivo")
		Fx.burst(race, "coriandoli", k.pos + Vector3(0, 5, 0) + KartSim.dir(k.yaw) * 6.0)

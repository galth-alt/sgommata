class_name KartSim
extends RefCounted
## Fisica arcade di un kart: deterministica e senza nodi. La usano host, client (predizione), bot e test.

enum Ev { HOP = 1, DRIFT = 2, LEVEL = 4, TURBO = 8, WALL = 16, SPIN = 32, PAD = 64, TRICK = 128, LAND = 256, SLIP = 512, LAP = 1024, FINISH = 2048, STALL = 4096, RESPAWN = 8192, ITEM = 16384, BLOCK = 32768, FALL = 65536 }

var specs: KartSpecs
var track: TrackPath
var loc := TrackPath.Loc.new()

var pos := Vector3.ZERO
var yaw := 0.0 ## muso
var vyaw := 0.0 ## direzione reale del moto
var speed := 0.0
var vy := 0.0
var grounded := true
var drift_dir := 0
var drift_amt := 0.0 ## 0..1: il drift entra ed esce in modo graduale
var steer_now := 0.0 ## sterzo ammorbidito
var drift_charge := 0.0
var drift_level := 0
var boost := 0.0
var mini := 0.0 ## scatto di uscita dal drift: piu debole del fungo e inutile fuori strada
var spin := 0.0
var invuln := 0.0
var stall := 0.0
var slip := 0.0
var trick := false
var held_drift := false
var ground_vy := 0.0
var item := -1 ## indice in Catalog.items
var item_n := 0
var roulette := 0.0
var golden := 0.0
var shield := 0.0
var slow := 0.0
var held_item := false
var fall := 0.0 ## secondi che restano di caduta nel vuoto (solo piste sospese)
var back := 0.0 ## secondi che restano di discesa con le lanterne
var progress := 0.0 ## metri percorsi validi; negativo prima del via
var best_cp := 0
var lap := 0
var finish_time := -1.0
var events := 0

func _init(sp: KartSpecs, tr: TrackPath) -> void:
	specs = sp
	track = tr

static func dir(a: float) -> Vector3:
	return Vector3(-sin(a), 0, -cos(a))

func place(s: float, lat: float) -> void:
	pos = track.point(s, lat)
	loc = track.loc_at(s, lat)
	yaw = atan2(-loc.tan.x, -loc.tan.z)
	vyaw = yaw
	speed = 0.0; vy = 0.0; ground_vy = 0.0
	grounded = true
	fall = 0.0; back = 0.0; trick = false
	drift_dir = 0; drift_charge = 0.0; drift_level = 0; boost = 0.0; mini = 0.0; spin = 0.0; slip = 0.0; drift_amt = 0.0; steer_now = 0.0

func respawn() -> void:
	place(progress, 0.0)
	invuln = 1.5
	events |= Ev.RESPAWN

## Fuori gioco: sta cadendo o sta tornando in pista.
func lost() -> bool:
	return fall > 0.0 or back > 0.0

func _drop() -> void:
	fall = Catalog.phys.fall_time
	grounded = false
	trick = false
	boost = 0.0; mini = 0.0; slip = 0.0; spin = 0.0
	_end_drift(false, true)
	events |= Ev.FALL

## Caduta e ritorno: si precipita, poi le lanterne posano il kart al centro della pista, poco prima del punto di uscita.
func _lost_step(dt: float) -> void:
	var p := Catalog.phys
	if fall > 0.0:
		fall = maxf(fall - dt, 0.0)
		vy = maxf(vy - float(p.gravity) * dt, -40.0)
		speed = move_toward(speed, 0.0, float(p.coast) * dt)
		pos += dir(vyaw) * speed * dt
		pos.y += vy * dt
		if fall <= 0.0:
			progress -= float(p.fall_setback)
			respawn()
			back = p.back_time
			grounded = false
	else:
		back = maxf(back - dt, 0.0)
		if back <= 0.0:
			grounded = true
			invuln = 1.5
	if back > 0.0:
		pos.y = loc.h + float(p.back_height) * smoothstep(0.0, 1.0, back / float(p.back_time))
	elif grounded:
		pos.y = loc.h

func add_boost(t: float) -> void:
	boost = maxf(boost, t)

func mushroom() -> void:
	add_boost(float(Catalog.phys.mushroom_boost) * specs.turbo)
	events |= Ev.TURBO

func strike(t: float) -> void:
	if shield > 0.0:
		shield = 0.0
		events |= Ev.BLOCK
		return
	slow = t
	boost = 0.0
	mini = 0.0
	slip = 0.0
	_end_drift(false, true)
	events |= Ev.SPIN

func hit() -> bool:
	if invuln > 0.0:
		return false
	if shield > 0.0:
		shield = 0.0
		invuln = 0.8
		events |= Ev.BLOCK
		return false
	spin = Catalog.phys.spin_time
	invuln = Catalog.phys.spin_invuln
	speed *= 0.3
	boost = 0.0
	mini = 0.0
	slip = 0.0
	_end_drift(false, true)
	events |= Ev.SPIN
	return true

func slip_progress() -> float:
	return clampf(slip / maxf(float(Catalog.phys.slip_time), 0.001), 0.0, 1.0) if Catalog.phys.slip_enabled else 0.0

## Quanto a lungo spingerebbe lo scatto se si lasciasse il drift adesso: cresce di continuo con la carica.
func exit_time() -> float:
	var p := Catalog.phys
	if not p.drift_exit or drift_charge < float(p.drift_exit_min):
		return 0.0
	var amount := clampf(inverse_lerp(float(p.drift_exit_min), float(p.drift_levels[2]), drift_charge), 0.0, 1.0)
	return lerpf(p.drift_exit_time[0], p.drift_exit_time[1], pow(amount, float(p.drift_reward_curve))) * specs.turbo

## 0..1, per il disegno sul pulsante
func charge() -> float:
	var p := Catalog.phys
	return clampf(drift_charge / maxf(float(p.drift_levels[2]), 0.001), 0.0, 1.0)

func _end_drift(reward: bool, abrupt := false) -> void:
	if drift_dir != 0 and reward:
		var duration := exit_time()
		if duration > 0.0:
			mini = maxf(mini, duration)
			events |= Ev.TURBO
	drift_dir = 0
	drift_charge = 0.0
	drift_level = 0
	if abrupt:
		drift_amt = 0.0

func step(inp: KartInput, dt: float) -> void:
	var p := Catalog.phys
	boost = maxf(boost - dt, 0.0)
	mini = maxf(mini - dt, 0.0)
	spin = maxf(spin - dt, 0.0)
	invuln = maxf(invuln - dt, 0.0)
	stall = maxf(stall - dt, 0.0)
	shield = maxf(shield - dt, 0.0)
	slow = maxf(slow - dt, 0.0)
	if lost():
		held_drift = inp.drift
		_lost_step(dt)
		return
	var free: bool = p.free_boosts
	var ctl := spin <= 0.0 and stall <= 0.0
	var requested_steer := clampf(inp.steer, -1.0, 1.0) if ctl else 0.0
	var steer_speed := float(p.steer_speed)
	var drift_control := (inp.drift and ctl and not inp.brake and speed > specs.vmax * float(p.drift_min_speed)) or absf(drift_amt) > 0.001
	if drift_control:
		var side := signf(drift_amt) if absf(drift_amt) > 0.001 else signf(requested_steer)
		var correcting := is_zero_approx(requested_steer) or requested_steer * side < steer_now * side
		steer_speed = float(p.drift_recover_steer_speed if correcting else p.drift_steer_speed)
	steer_now = move_toward(steer_now, requested_steer, steer_speed * dt)
	var steer := steer_now
	var surf: Dictionary = p.surfaces[loc.surface]

	# --- motore ---
	var k := float(surf.speed)
	k += (1.0 - k) * specs.traction
	var normal_top := specs.vmax * k * (float(p.slow_factor) if slow > 0.0 else 1.0)
	var top := normal_top
	var loss_blend := smoothstep(0.0, 1.0, absf(drift_amt))
	var inside := maxf(0.0, steer * signf(drift_amt))
	var drift_loss := lerpf(float(p.drift_speed_loss[0]), float(p.drift_speed_loss[1]), inside) * loss_blend
	var drift_top := normal_top * (1.0 - drift_loss)
	if boost > 0.0:
		top = specs.vmax * float(p.boost_speed) # il turbo annulla la penalita del fondo
		speed = move_toward(speed, top, float(p.boost_accel) * dt)
	elif mini > 0.0 and ctl and not inp.brake:
		top *= float(p.drift_exit_speed)
		speed = move_toward(speed, top, (float(p.drift_exit_accel) if speed < top else float(p.overspeed_decay)) * dt)
	elif not ctl:
		speed = move_toward(speed, 0.0, float(p.coast) * dt)
	elif inp.brake:
		speed = move_toward(speed, -float(p.reverse_max), (float(p.brake) if speed > 0.0 else specs.accel) * dt)
	elif inp.gas:
		top = drift_top
		if speed < top:
			speed = minf(speed + specs.accel * maxf(1.15 - speed / top, 0.12) * dt, top)
		else:
			var decay := float(p.drift_decel) if drift_loss > 0.001 and speed <= normal_top + 0.01 else float(p.overspeed_decay)
			speed = move_toward(speed, top, decay * dt)
	else:
		speed = move_toward(speed, 0.0, float(p.coast) * dt)
	var fast := speed > specs.vmax * float(p.drift_min_speed)
	var eligible := ctl and fast and not inp.brake

	# --- hop, drift e salto con acrobazia ---
	var pressed := inp.drift and not held_drift
	held_drift = inp.drift
	if pressed and ctl:
		if grounded:
			vy = float(p.drift_hop_speed if eligible else p.hop_speed)
			grounded = false
			trick = false
			events |= Ev.HOP
		elif trick:
			trick = false
			if free:
				add_boost(p.trick_boost)
				events |= Ev.TRICK
	if drift_dir != 0:
		if not eligible:
			_end_drift(false)
		elif not inp.drift:
			_end_drift(true)
	elif inp.drift and eligible and absf(requested_steer) > float(p.drift_min_steer) and absf(steer) > float(p.drift_min_steer) and requested_steer * steer > 0.0:
		# si riparte anche mentre il kart si sta ancora raddrizzando dal drift precedente, dalla stessa parte o dall'altra
		drift_dir = 1 if steer > 0.0 else -1 # la carica resta: una esse vale come un drift lungo
		events |= Ev.DRIFT
	var signed_target := float(drift_dir)
	var ease := float(p.drift_ease) if drift_dir != 0 and drift_amt * drift_dir >= 0.0 else float(p.drift_release_ease)
	drift_amt = move_toward(drift_amt, signed_target, ease * dt)

	# --- sterzo ---
	# in drift la curva resta proporzionale allo sterzo: al centro piega appena, a fondo stringe piu del normale
	var rate := steer * specs.turn * clampf(speed / 7.0, -1.0, 1.0)
	var drift_side := signf(drift_amt)
	var blend := smoothstep(0.0, 1.0, absf(drift_amt))
	var relative := clampf(steer * drift_side, -1.0, 1.0)
	if blend > 0.0:
		var turn := lerpf(float(p.drift_counter_turn), float(p.drift_turn[0]), 1.0 + relative) if relative < 0.0 else lerpf(float(p.drift_turn[0]), float(p.drift_turn[1]), relative)
		var speed_scale := clampf(speed / specs.vmax, 0.68, 1.0)
		rate = lerpf(rate, drift_side * specs.turn * turn * speed_scale, blend)
	if drift_dir != 0 and grounded and p.drift_exit and loc.surface != "fuori" and not loc.surface.begins_with("taglio"):
		var quality := smoothstep(float(p.drift_charge_soft[0]), float(p.drift_charge_soft[1]), relative)
		var buildup := smoothstep(0.1, 0.7, absf(drift_amt))
		var gain := lerpf(p.drift_charge[0], p.drift_charge[1], quality) * buildup
		drift_charge = minf(float(p.drift_levels[2]), drift_charge + gain * dt)
		var lv := 0
		for threshold: float in p.drift_levels:
			lv += int(drift_charge >= threshold)
		if lv > drift_level:
			drift_level = lv
			events |= Ev.LEVEL
	if not grounded:
		rate *= float(p.air_turn)
	if drift_dir == 0 and grounded and blend > 0.0:
		yaw = lerp_angle(yaw, vyaw, 1.0 - exp(-float(p.drift_align) * blend * dt))
	yaw = wrapf(yaw - rate * dt, -PI, PI)
	var slip_angle := lerpf(0.0, float(p.drift_slip_min), 1.0 + relative) if relative < 0.0 else lerpf(float(p.drift_slip_min), float(p.drift_slip), relative)
	var target := yaw + drift_side * blend * slip_angle
	if grounded:
		var grip := float(surf.grip)
		grip += (9.0 - grip) * specs.traction
		grip *= lerpf(1.0, float(p.drift_grip), blend)
		vyaw = lerp_angle(vyaw, target, 1.0 - exp(-grip * dt))

	# --- moto, bordi ---
	var prev_s := loc.s
	pos += dir(vyaw) * speed * dt
	track.locate(loc, pos)
	if track.open and absf(loc.lat) > loc.limit:
		_drop()
		return
	if absf(loc.lat) > loc.limit:
		var side := signf(loc.lat)
		pos -= loc.right * (loc.lat - side * loc.limit)
		var v := dir(vyaw) * speed
		var into := v.dot(loc.right) * side
		if into > 0.0:
			v -= loc.right * into * side * 1.15
			var sgn := signf(speed) if speed != 0.0 else 1.0
			var loss := clampf(into / maxf(absf(speed), 1.0), 0, 1)
			speed = v.length() * (1.0 - loss * float(p.wall_loss)) * sgn
			if v.length_squared() > 0.01:
				var along := atan2(-v.x * sgn, -v.z * sgn)
				vyaw = along
				yaw = lerp_angle(yaw, along, 0.35)
			if into > 5.0:
				events |= Ev.WALL
				_end_drift(false, true)
				mini = 0.0
		loc.lat = side * loc.limit

	# --- quota: segue la strada, decolla da rampe e dossi ---
	var h := loc.h
	if grounded:
		if h < pos.y - float(p.stick_drop):
			grounded = false
			vy = maxf(ground_vy, 0.0)
			trick = true
		else:
			ground_vy = lerpf(ground_vy, (h - pos.y) / dt, 0.4)
			pos.y = h
	if not grounded:
		vy -= float(p.gravity) * dt
		pos.y += vy * dt
		if pos.y <= h and vy <= 0.0:
			pos.y = h
			grounded = true
			trick = false
			ground_vy = 0.0
			vy = 0.0
			events |= Ev.LAND

	# --- avanzamento: i salti di posizione impossibili non contano ---
	var ds := wrapf(loc.s - prev_s, -track.length * 0.5, track.length * 0.5)
	if absf(ds) > 45.0:
		respawn()
		return
	progress += ds
	if free and grounded and loc.branch < 0 and track.on_pad(loc.s, loc.lat):
		if boost < 0.2:
			events |= Ev.PAD
		add_boost(p.pad_boost)

## Stato completo per rete e verifica di determinismo.
func snapshot() -> Array:
	return [pos, yaw, vyaw, speed, vy, grounded, drift_dir, drift_charge, drift_level, boost, spin, invuln, stall, slip, trick, held_drift, ground_vy, progress, best_cp, lap, finish_time, loc.branch, loc.main_i,
		item, item_n, roulette, golden, shield, slow, held_item, drift_amt, steer_now, mini, fall, back]

func restore(a: Array) -> void:
	pos = a[0]; yaw = a[1]; vyaw = a[2]; speed = a[3]; vy = a[4]; grounded = a[5]
	drift_dir = a[6]; drift_charge = a[7]; drift_level = a[8]; boost = a[9]; spin = a[10]; invuln = a[11]
	stall = a[12]; slip = a[13]; trick = a[14]; held_drift = a[15]; ground_vy = a[16]
	progress = a[17]; best_cp = a[18]; lap = a[19]; finish_time = a[20]
	loc.branch = a[21]; loc.main_i = a[22]
	item = a[23]; item_n = a[24]; roulette = a[25]; golden = a[26]; shield = a[27]; slow = a[28]; held_item = a[29]; drift_amt = a[30]; steer_now = a[31]; mini = a[32]; fall = a[33]; back = a[34]
	track.locate(loc, pos)

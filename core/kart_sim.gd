class_name KartSim
extends RefCounted
## Fisica arcade di un kart: deterministica e senza nodi. La usano host, client (predizione), bot e test.

enum Ev { HOP = 1, DRIFT = 2, LEVEL = 4, TURBO = 8, WALL = 16, SPIN = 32, PAD = 64, TRICK = 128, LAND = 256, SLIP = 512, LAP = 1024, FINISH = 2048, STALL = 4096, RESPAWN = 8192, ITEM = 16384, BLOCK = 32768, FALL = 65536, CREAM = 131072, GATE = 262144, STUNT = 524288 }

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
var strip := 0.0 ## scatto delle strisce a terra: il piu' debole di tutti
var mini := 0.0 ## scatto di uscita dal drift: piu debole del fungo e inutile fuori strada
var spin := 0.0
var invuln := 0.0
var stall := 0.0
var slip := 0.0
var trick := false
var held_drift := false
var glide := 0.0 ## salto acrobatico in corso: ritmo del volo (1 = kart a 26 m/s); 0 = non sta planando
var stunt_t := 0.0 ## secondi che mancano alla fine dell'acrobazia in corso
var stunts := 0 ## acrobazie iniziate in questo volo; quella non finita all'atterraggio non vale
var ground_vy := 0.0
var item := -1 ## indice in Catalog.items
var item_n := 0
var roulette := 0.0
var golden := 0.0
var shield := 0.0
var slow := 0.0
var rocket := 0.0 ## Gazzosa: secondi di guida automatica che restano
var leash := 0.0 ## Gazzosa: velocita' massima concessa mentre ci si avvicina al primo; 0 = nessun limite (la decide ItemSystem)
var star := 0.0 ## Discosfera: secondi di potenziamento che restano
var cream := 0.0 ## Torta in faccia: secondi di visuale sporca (i bot guidano peggio)
var handoff := 0.0 ## dopo la Gazzosa: il controllo torna a chi guida un po' alla volta
var held_item := false
var fall := 0.0 ## secondi che restano di caduta nel vuoto (solo piste sospese)
var back := 0.0 ## secondi che restano di discesa con le lanterne
var out := false ## fuori da questa mappa: non corre e non si tocca piu'
var struck := -1 ## di chi era l'oggetto che l'ha appena colpito; lo azzera chi lo legge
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
	_fold()
	drift_dir = 0; drift_charge = 0.0; drift_level = 0; boost = 0.0; mini = 0.0; strip = 0.0; spin = 0.0; slip = 0.0; rocket = 0.0; handoff = 0.0; drift_amt = 0.0; steer_now = 0.0

## Prosegue la corsa di `from` da un'altra mappa, appena oltre la linea: stessa velocita', stessi oggetti ed effetti. into = da quella mappa a questa.
func cross(from: KartSim, into: Transform3D) -> void:
	var p := into * from.pos - track.point(0.0)
	var wide := (track.main.half if track.open else track.main.limit) - 0.8 # le strade non sono larghe uguali
	place(clampf(p.dot(track.main.tan[0]), 0.0, 12.0), clampf(p.dot(track.main.right[0]), -wide, wide))
	progress = loc.s if loc.s < track.length * 0.5 else 0.0
	var turn := into.basis.get_euler().y
	var a := from.snapshot()
	a[0] = pos + Vector3.UP * maxf(from.pos.y - from.loc.h, 0.0)
	a[1] = wrapf(from.yaw + turn, -PI, PI)
	a[2] = wrapf(from.vyaw + turn, -PI, PI)
	a[17] = progress; a[18] = 0; a[19] = 0; a[20] = -1.0
	a[21] = -1; a[22] = loc.main_i
	a[33] = 0.0; a[34] = 0.0; a[39] = 0.0 # cadute e guinzaglio della Gazzosa riguardavano la mappa di prima
	if from.finish_time < 0.0: # ammesso a tempo scaduto, da un punto qualunque della mappa
		a[1] = yaw; a[2] = vyaw; a[4] = 0.0; a[5] = true
		a[0] = pos
		a[3] = maxf(from.speed, specs.vmax * 0.6)
	restore(a)

func respawn() -> void:
	place(progress, 0.0)
	invuln = 1.5
	events |= Ev.RESPAWN

## Fuori gioco: sta cadendo, sta tornando in pista o e' stato eliminato.
func lost() -> bool:
	return out or fall > 0.0 or back > 0.0

func _drop() -> void:
	fall = Catalog.phys.fall_time
	grounded = false
	trick = false
	_fold()
	boost = 0.0; mini = 0.0; strip = 0.0; slip = 0.0; spin = 0.0; star = 0.0; handoff = 0.0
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
	if boost <= 0.0:
		_wash()
	boost = maxf(boost, t)

## Ogni spinta soffia via un po' di panna dalla visuale.
func _wash() -> void:
	cream = maxf(cream - float(Catalog.phys.cream_wash), 0.0)

# ---------- effetti degli oggetti ----------
# Chi vince: caduta > Gazzosa > Discosfera > Bolla > colpo. Con Gazzosa e Discosfera gli attacchi non fanno nulla e la Bolla non si consuma;
# la Bolla ferma un solo attacco, di qualunque tipo; dopo un colpo si e' intoccabili per spin_invuln secondi.

## Gazzosa o Discosfera attive: nessun attacco ha effetto e chi viene toccato e' travolto.
func mighty() -> bool:
	return rocket > 0.0 or star > 0.0

func _heal() -> void:
	spin = 0.0; stall = 0.0; slow = 0.0; cream = 0.0; slip = 0.0

func ride(t: float) -> void:
	_heal()
	_end_drift(false, true)
	boost = 0.0; mini = 0.0; strip = 0.0; star = 0.0; handoff = 0.0
	trick = false
	_fold()
	rocket = t
	leash = 0.0

func shine(t: float) -> void:
	_heal()
	star = t

## La Bolla assorbe un attacco e scoppia.
func _absorb() -> bool:
	if shield <= 0.0:
		return false
	shield = 0.0
	invuln = maxf(invuln, 0.8)
	events |= Ev.BLOCK
	return true

func pie(t: float) -> void:
	if mighty() or lost() or _absorb():
		return
	cream = t
	events |= Ev.CREAM

func mushroom() -> void:
	add_boost(float(Catalog.phys.mushroom_boost) * specs.turbo)
	events |= Ev.TURBO

func strike(t: float) -> void:
	if mighty() or lost() or _absorb():
		return
	slow = t
	stunt_t = 0.0; stunts = 0
	boost = 0.0
	mini = 0.0
	strip = 0.0
	slip = 0.0
	_end_drift(false, true)
	events |= Ev.SPIN

## Testacoda. force > 1 = colpo piu' lungo (Girandola). Vero se ha avuto effetto.
func hit(force := 1.0) -> bool:
	if mighty() or invuln > 0.0 or _absorb():
		return false
	spin = float(Catalog.phys.spin_time) * force
	invuln = float(Catalog.phys.spin_invuln) + spin - float(Catalog.phys.spin_time)
	handoff = 0.0
	speed *= 0.3
	stunt_t = 0.0; stunts = 0 # il volo continua, il premio no
	boost = 0.0
	mini = 0.0
	strip = 0.0
	slip = 0.0
	_end_drift(false, true)
	events |= Ev.SPIN
	return true

# ---------- salti acrobatici ----------
# La rampa lancia sempre alla stessa distanza: chi va piu' forte (500 e 1000 cc) vola con lo stesso arco, solo piu' in fretta.

func _launch() -> void:
	var a: Dictionary = Catalog.phys.stunt
	glide = clampf(speed / float(a.velocita), a.ritmo[0], a.ritmo[1])
	vy = float(a.lancio) * glide
	trick = false
	stunt_t = 0.0; stunts = 0

func _fold() -> void:
	glide = 0.0; stunt_t = 0.0; stunts = 0

func stunt_time() -> float:
	return float(Catalog.phys.stunt.durata) / maxf(glide, 0.1)

## Gravita' mentre si plana: dopo la grande rampa e' molto piu' leggera.
func _pull() -> float:
	var g := track.soar(loc.s)
	return g if g > 0.0 else float(Catalog.phys.stunt.gravita)

## Fra quanti secondi si tocca terra, se la strada resta alla quota di adesso.
func air_left() -> float:
	var g := _pull() * glide * glide
	return (vy + sqrt(maxf(vy * vy + 2.0 * g * maxf(pos.y - loc.h, 0.0), 0.0))) / g if glide > 0.0 else 0.0

func _touch_down() -> void:
	var done := stunts - int(stunt_t > 0.0)
	_fold()
	if done > 0:
		add_boost(float(Catalog.phys.stunt.scatto[done]) * specs.turbo)
		events |= Ev.TRICK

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

## Quanto la pendenza cambia la velocita' massima: 1 in piano, appena meno in salita, di piu' in discesa e per un attimo dopo.
func hill() -> float:
	if not track.hilly or loc.branch >= 0 or glide > 0.0 or dir(vyaw).dot(loc.tan) < 0.3:
		return 1.0
	var p: Dictionary = Catalog.phys.pendenza
	return 1.0 + track.fall[loc.main_i] * float(p.giu) - maxf(track.slope[loc.main_i], 0.0) * float(p.su)

func _end_drift(reward: bool, abrupt := false) -> void:
	if drift_dir != 0 and reward:
		var duration := exit_time()
		if duration > 0.0:
			mini = maxf(mini, duration)
			_wash()
			events |= Ev.TURBO
	drift_dir = 0
	drift_charge = 0.0
	drift_level = 0
	if abrupt:
		drift_amt = 0.0

func step(inp: KartInput, dt: float) -> void:
	if out:
		return
	var p := Catalog.phys
	boost = maxf(boost - dt, 0.0)
	mini = maxf(mini - dt, 0.0)
	strip = maxf(strip - dt, 0.0)
	spin = maxf(spin - dt, 0.0)
	invuln = maxf(invuln - dt, 0.0)
	stall = maxf(stall - dt, 0.0)
	shield = maxf(shield - dt, 0.0)
	slow = maxf(slow - dt, 0.0)
	star = maxf(star - dt, 0.0)
	cream = maxf(cream - dt, 0.0)
	if lost():
		held_drift = inp.drift
		_lost_step(dt)
		return
	if rocket > 0.0:
		held_drift = inp.drift
		_rocket_step(dt)
		return
	handoff = maxf(handoff - dt, 0.0)
	var free: bool = p.free_boosts
	var ctl := spin <= 0.0 and stall <= 0.0
	var requested_steer := clampf(inp.steer, -1.0, 1.0) if ctl else 0.0
	if handoff > 0.0: # subito dopo la Gazzosa la strada la tiene ancora il pilota automatico, poi sempre meno
		var to := track.point(loc.s + 6.0 + speed * 0.4) - pos
		var auto := clampf(wrapf(vyaw - atan2(-to.x, -to.z), -PI, PI) * 3.0, -1.0, 1.0)
		requested_steer = lerpf(requested_steer, auto, handoff / float(p.handoff_time))
	var steer_speed := float(p.steer_speed)
	var drift_control := (inp.drift and ctl and not inp.brake and speed > specs.vmax * float(p.drift_min_speed)) or absf(drift_amt) > 0.001
	if drift_control:
		var side := signf(drift_amt) if absf(drift_amt) > 0.001 else signf(requested_steer)
		var correcting := is_zero_approx(requested_steer) or requested_steer * side < steer_now * side
		steer_speed = float(p.drift_recover_steer_speed if correcting else p.drift_steer_speed)
	steer_now = move_toward(steer_now, requested_steer, steer_speed * dt)
	var steer := steer_now
	var surf: Dictionary = p.surfaces[loc.surface]
	var from := loc.surface
	var flew := not grounded

	# --- motore ---
	var k := float(surf.speed)
	k += (1.0 - k) * (1.0 if star > 0.0 or glide > 0.0 else specs.traction) # con la Discosfera, o in volo, ogni fondo e' asfalto
	var normal_top := specs.vmax * k * (float(p.slow_factor) if slow > 0.0 else 1.0) * (float(p.star_speed) if star > 0.0 else 1.0)
	var hill_ := hill()
	normal_top *= hill_
	var boost_top := specs.vmax * float(p.boost_speed) * hill_
	var top := normal_top
	var loss_blend := smoothstep(0.0, 1.0, absf(drift_amt))
	var inside := maxf(0.0, steer * signf(drift_amt))
	var drift_loss := lerpf(float(p.drift_speed_loss[0]), float(p.drift_speed_loss[1]), inside) * loss_blend
	var drift_top := normal_top * (1.0 - drift_loss)
	if boost > 0.0:
		top = boost_top # il turbo annulla la penalita del fondo
		speed = move_toward(speed, top, float(p.boost_accel) * specs.push * dt)
	elif mini > 0.0 and ctl and not inp.brake:
		top = minf(top * float(p.drift_exit_speed), boost_top)
		speed = move_toward(speed, top, (float(p.drift_exit_accel) * specs.push if speed < top else float(p.overspeed_decay)) * dt)
	elif strip > 0.0 and ctl and not inp.brake:
		top = minf(top * float(p.pad_speed), boost_top)
		speed = move_toward(speed, top, (float(p.boost_accel) * specs.push if speed < top else float(p.overspeed_decay)) * dt)
	elif not ctl:
		speed = move_toward(speed, 0.0, float(p.coast) * dt)
	elif inp.brake:
		speed = move_toward(speed, -float(p.reverse_max), (float(p.brake) * specs.push if speed > 0.0 else specs.accel) * dt)
	elif inp.gas or handoff > 0.0:
		top = drift_top
		if speed < top:
			speed = minf(speed + specs.accel * (float(p.star_accel) if star > 0.0 else 1.0) * maxf(1.15 - speed / top, 0.12) * dt, top)
		else:
			var decay := float(p.drift_decel) if drift_loss > 0.001 and speed <= normal_top + 0.01 else float(p.overspeed_decay)
			speed = move_toward(speed, top, decay * dt)
	else:
		speed = move_toward(speed, 0.0, float(p.coast) * dt)
	if hill_ > 1.0 and ctl and inp.gas and not inp.brake and grounded and speed > 0.0 and speed < top: # la discesa spinge
		speed = minf(speed + (hill_ - 1.0) * float(p.pendenza.spinta) * specs.push * dt, top)
	var fast := speed > specs.vmax * float(p.drift_min_speed)
	var eligible := ctl and fast and not inp.brake

	# --- hop, drift e salto con acrobazia ---
	var pressed := inp.drift and not held_drift
	held_drift = inp.drift
	stunt_t = maxf(stunt_t - dt, 0.0)
	if pressed and ctl:
		if glide > 0.0:
			if stunt_t <= 0.0 and stunts < int(p.stunt.massimo):
				stunts += 1
				stunt_t = stunt_time()
				events |= Ev.STUNT
		elif grounded:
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
	elif glide <= 0.0 and inp.drift and eligible and absf(requested_steer) > float(p.drift_min_steer) and absf(steer) > float(p.drift_min_steer) and requested_steer * steer > 0.0:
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
	elif loc.bank * rate < 0.0: # curva inclinata dalla parte giusta: la strada tiene il kart e si gira piu' stretto
		rate *= 1.0 + absf(loc.bank) * float(p.pendenza.appoggio)
	if drift_dir == 0 and grounded and blend > 0.0:
		yaw = lerp_angle(yaw, vyaw, 1.0 - exp(-float(p.drift_align) * blend * dt))
	yaw = wrapf(yaw - rate * dt, -PI, PI)
	var slip_angle := lerpf(0.0, float(p.drift_slip_min), 1.0 + relative) if relative < 0.0 else lerpf(float(p.drift_slip_min), float(p.drift_slip), relative)
	var target := yaw + drift_side * blend * slip_angle
	if grounded:
		var grip := float(surf.grip)
		grip += (9.0 - grip) * (1.0 if star > 0.0 else specs.traction)
		grip *= lerpf(1.0, float(p.drift_grip), blend)
		vyaw = lerp_angle(vyaw, target, 1.0 - exp(-grip * dt))

	elif glide > 0.0: # le ali fanno virare: in volo si puo' correggere la traiettoria
		vyaw = lerp_angle(vyaw, yaw, 1.0 - exp(-float(p.stunt.sterzo) * glide * dt))

	# --- moto, bordi ---
	var prev_s := loc.s
	pos += dir(vyaw) * speed * dt
	track.locate(loc, pos)
	var adrift := track.open and wheels_on() < 2 # sotto le ruote non c'e' piu' strada
	if adrift and grounded:
		_drop()
		return
	if absf(loc.lat) > loc.limit and not track.open:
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
			if loc.branch < 0 and track.stunt_edge(loc.s) and (speed > specs.vmax * float(p.stunt.minima) or track.soar(loc.s) > 0.0):
				_launch()
		else:
			ground_vy = lerpf(ground_vy, (h - pos.y) / dt, 0.4)
			pos.y = h
			if loc.branch < 0 and not track.lips.is_empty() and speed > specs.vmax * float(p.stunt.minima) and track.lip_between(prev_s, loc.s):
				grounded = false
				vy = float(p.pendenza.lancio) * clampf(float(p.stunt.velocita) / speed, float(p.pendenza.smorza), 1.0) # piu' si e' veloci, piu' la discesa scappa da sotto: si salta meno
	elif glide <= 0.0 and loc.branch < 0 and track.soar(loc.s) > 0.0 and track.stunt_edge(loc.s): # dalla grande rampa si plana sempre, anche arrivandoci con un saltello: sotto c'e' il dirupo
		_launch()
	if not grounded:
		vy -= (_pull() * glide * glide if glide > 0.0 else float(p.gravity)) * dt
		pos.y += vy * dt
		if pos.y <= h and vy <= 0.0:
			if adrift: # in volo si puo' ancora rientrare: si cade solo quando si doveva toccare terra
				_drop()
				return
			pos.y = h
			grounded = true
			trick = false
			ground_vy = 0.0
			vy = 0.0
			events |= Ev.LAND
			if glide > 0.0:
				_touch_down()

	if grounded and loc.surface == "spuntoni" and (flew or from != "spuntoni"): # un colpo solo, entrandoci: poi se ne esce piano
		hit()
	if _advance(prev_s) and p.strisce and grounded and loc.branch < 0 and track.on_pad(loc.s, loc.lat):
		if strip < 0.2:
			events |= Ev.PAD
			_wash()
		strip = float(p.pad_boost)

## Avanzamento lungo il giro: i salti di posizione impossibili non contano.
func _advance(prev_s: float) -> bool:
	var ds := wrapf(loc.s - prev_s, -track.length * 0.5, track.length * 0.5)
	if absf(ds) > 45.0:
		respawn()
		return false
	progress += ds
	return true

## Quante ruote poggiano sulla strada, contando dove punta il muso: il centro da solo faceva cadere con mezzo kart ancora in pista.
func wheels_on() -> int:
	if absf(loc.lat) < loc.limit - 1.0:
		return 4
	var p := Catalog.phys
	var f := dir(yaw)
	var along := f.dot(loc.right) * float(p.wheel_base)
	var across := Vector3(-f.z, 0, f.x).dot(loc.right) * float(p.wheel_track)
	var n := 0
	for x: float in [along + across, along - across, across - along, -along - across]:
		n += int(absf(loc.lat + x) <= loc.limit)
	return n

## Volo della Gazzosa: segue il centro della strada (o del taglio in cui si trova) metro per metro, quindi nessuna curva puo' buttarla fuori.
func _rocket_step(dt: float) -> void:
	var p := Catalog.phys
	var calm := float(p.rocket_calm)
	var left := rocket - dt
	rocket = maxf(left, 0.0) if rocket < calm or left >= calm or _can_land() else calm # aspetta un punto sicuro per finire
	var top := specs.vmax * lerpf(float(p.rocket_end_speed), float(p.rocket_speed), clampf(rocket / calm, 0.0, 1.0))
	if rocket == calm: # nell'attesa va piu' piano: finire vicino a una curva non deve essere un premio
		top = specs.vmax * float(p.rocket_wait_speed)
	if leash > 0.0:
		top = minf(top, leash)
	speed = move_toward(speed, top, float(p.rocket_accel) * specs.push * dt)
	var prev_s := loc.s
	var go := speed * dt
	var lat := move_toward(loc.lat, 0.0, (absf(loc.lat) * 3.0 + 0.5) * dt)
	var goal: Vector3
	if loc.branch >= 0:
		var st := track.branches[loc.branch]
		var d := track.along(loc) + go
		goal = track.branch_point(st, d, lat) if d < st.length else track.point(st.from_s + st.span + d - st.length, lat)
	else:
		goal = track.point(loc.s + go, lat)
	var step_ := Vector3(goal.x - pos.x, 0, goal.z - pos.z)
	if step_.length_squared() > 1e-6:
		vyaw = lerp_angle(vyaw, atan2(-step_.x, -step_.z), 1.0 - exp(-14.0 * dt))
		yaw = vyaw
	var y := maxf(goal.y, pos.y - float(p.rocket_sink) * dt) # sale con la strada, dopo una rampa plana
	ground_vy = lerpf(ground_vy, (y - pos.y) / dt, 0.4)
	pos = Vector3(goal.x, y, goal.z)
	grounded = y <= goal.y + 0.02
	vy = 0.0
	steer_now = 0.0
	track.locate(loc, pos)
	if not _advance(prev_s):
		return
	if rocket <= 0.0:
		handoff = p.handoff_time
		invuln = maxf(invuln, float(p.handoff_time))

## Si puo' ridare il volante: strada principale, a terra, al centro, e davanti niente rampe ne' curve strette.
func _can_land() -> bool:
	var p := Catalog.phys
	if loc.branch >= 0 or not grounded or absf(loc.lat) > 2.0:
		return false
	var m := track.main
	for q in range(0, int(float(p.rocket_clear) / m.step)):
		var i := m.wrap_i(loc.main_i + q)
		if absf(m.curv[i]) > float(p.rocket_land_curv) or track.ramp_height(i * m.step) > 0.0:
			return false
	return true

## Stato completo per rete e verifica di determinismo.
func snapshot() -> Array:
	return [pos, yaw, vyaw, speed, vy, grounded, drift_dir, drift_charge, drift_level, boost, spin, invuln, stall, slip, trick, held_drift, ground_vy, progress, best_cp, lap, finish_time, loc.branch, loc.main_i,
		item, item_n, roulette, golden, shield, slow, held_item, drift_amt, steer_now, mini, fall, back, rocket, star, cream, handoff, leash, glide, stunt_t, stunts, strip]

const SNAPSHOT := 44 ## quanti valori: li controlla net/snap.gd

func restore(a: Array) -> void:
	pos = a[0]; yaw = a[1]; vyaw = a[2]; speed = a[3]; vy = a[4]; grounded = a[5]
	drift_dir = a[6]; drift_charge = a[7]; drift_level = a[8]; boost = a[9]; spin = a[10]; invuln = a[11]
	stall = a[12]; slip = a[13]; trick = a[14]; held_drift = a[15]; ground_vy = a[16]
	progress = a[17]; best_cp = a[18]; lap = a[19]; finish_time = a[20]
	loc.branch = a[21]; loc.main_i = a[22]
	item = a[23]; item_n = a[24]; roulette = a[25]; golden = a[26]; shield = a[27]; slow = a[28]; held_item = a[29]; drift_amt = a[30]; steer_now = a[31]; mini = a[32]; fall = a[33]; back = a[34]
	rocket = a[35]; star = a[36]; cream = a[37]; handoff = a[38]; leash = a[39]
	glide = a[40]; stunt_t = a[41]; stunts = a[42]; strip = a[43]
	track.locate(loc, pos)

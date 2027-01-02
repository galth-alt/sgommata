class_name TouchControls
extends Control
## Comandi a schermo: sterzo e pulsanti dove dice HudLayout, disegnati da HudPiece. Il giroscopio sostituisce solo lo sterzo.
## Un dito sullo slider vince sempre sul giroscopio: il ritorno al touch e immediato.

signal pause_pressed

const TRAVEL := 190.0 ## corsa per sterzo pieno; la sensibilita la accorcia o allunga
var inp := KartInput.new()
var gyro := GyroSteer.new()
var steer_touch := -1
var origin := Vector2.ZERO
var knob := 0.0
var countdown := true ## prima del via il gas e sempre manuale: serve per il rocket start
var held := {} ## indice dito -> id pulsante
var item := -1 ## oggetto da mostrare sul pulsante; -1 = vuoto
var item_n := 0
var no_items := false ## allenamento senza cubi: il pulsante OGGETTO non serve
var left := 0.0 ## parte che resta del potenziamento in corso, disegnata attorno a OGGETTO
var stunt := false ## in volo, con il tempo per un'acrobazia: DRIFT lampeggia
var charge := 0.0 ## carica dello scatto, disegnata attorno a DRIFT
var level := 0
var finger := Vector2.ZERO
var press := 0.0 ## frecce: quanto si e gia sterzato
var cross := false ## lo sterzo a scatti arriva dalla croce del gamepad
var pieces := {} ## id -> HudPiece
var _stamp := ""

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	gyro.center = Settings.v.gyro_center

## Pulsanti che si possono premere adesso: id -> [centro, raggio].
func buttons() -> Dictionary:
	var st := HudLayout.style()
	var all := HudLayout.spec(st)
	var b := {}
	for id: String in HudLayout.TOUCH:
		if (id == "item" and no_items) or (id == "gas" and Settings.v.auto_gas and not countdown): # col gas automatico il pulsante serve solo per lo scatto al via
			continue
		var p := HudLayout.place(st, id, size, all[id])
		b[id] = [p[0], p[1].x * 0.5 * p[2]]
	return b

## Guarda dietro finche' si tiene premuto (tasto C sul computer). Riguarda solo la telecamera: non entra in KartInput e non viaggia in rete.
func looking() -> bool:
	return is_visible_in_tree() and ("look" in held.values() or Input.is_key_pressed(KEY_C) or Pad.held("look"))

func _input(e: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if e is InputEventScreenTouch:
		if not e.pressed:
			release(e.index)
			return
		var id := hit(e.position)
		if id == "pause":
			clear()
			pause_pressed.emit()
			return
		if id != "":
			held[e.index] = id
			return
		if steer_touch < 0 and _steers(e.position):
			steer_touch = e.index
			origin = e.position
			finger = e.position
			knob = 0.0
	elif e is InputEventScreenDrag and e.index == steer_touch:
		finger = e.position
		var reach: float = TRAVEL / Settings.v.touch_sens
		knob = clampf((e.position.x - origin.x) / reach, -1, 1)
		# oltre il fondo corsa il centro segue il dito: tornare indietro risponde subito
		origin.x = clampf(origin.x, e.position.x - reach, e.position.x + reach)

## Il pulsante sotto il dito; se due si toccano vince il piu' vicino.
func hit(p: Vector2) -> String:
	var all := buttons()
	var out := ""
	var best := 1.2
	for id: String in all:
		var d := p.distance_to(all[id][0]) / float(all[id][1])
		if d < best:
			best = d
			out = id
	return out

## Si sterza toccando lo sterzo o il resto della sua meta' di schermo: in corsa non si guarda dove si mette il dito.
func _steers(p: Vector2) -> bool:
	var half := size.x * 0.5
	if Settings.v.steer_mode == 0:
		var st := HudLayout.style()
		return (HudLayout.place(st, "slider", size, HudLayout.spec(st).slider)[0].x < half) == (p.x < half)
	var a := arrow(-1)
	var b := arrow(1)
	if (a.x < half) == (b.x < half) and (p.x < half) == (a.x < half):
		return true
	return minf(p.distance_to(a), p.distance_to(b)) < arrow_size() * 1.5 # frecce ai due lati: conta solo chi ci sta vicino

## Da che parte sterza il dito: la freccia piu' vicina.
func side_of(p: Vector2) -> int:
	return -1 if p.distance_squared_to(arrow(-1)) < p.distance_squared_to(arrow(1)) else 1

func release(i: int) -> void:
	held.erase(i)
	if i == steer_touch:
		steer_touch = -1
		knob = 0.0

func clear() -> void:
	held.clear()
	steer_touch = -1
	knob = 0.0

func toggle_gyro() -> void:
	Settings.put("gyro", not Settings.v.gyro)
	if Settings.v.gyro:
		calibrate()

func calibrate() -> void:
	gyro.calibrate()
	Settings.put("gyro_center", gyro.center)

func sample(dt: float) -> KartInput:
	var g := Input.get_gravity()
	if g.length() < 1.0:
		g = Input.get_accelerometer()
	var tilt := gyro.update(g, Input.get_gyroscope(), dt, Settings.v.gyro_deadzone, Settings.v.gyro_sens, Settings.v.gyro_invert)
	inp.steer = 0.0
	_arrows(dt)
	if Settings.v.steer_mode == 1 and (steer_touch >= 0 or press != 0.0) and not (steer_touch < 0 and Settings.v.gyro and gyro.available):
		inp.steer = press
	elif steer_touch >= 0:
		inp.steer = signf(knob) * pow(absf(knob), 1.35) # fine al centro, pieno in fondo
	elif Settings.v.gyro and gyro.available:
		inp.steer = tilt
	var on := held.values()
	inp.drift = "drift" in on or Input.is_key_pressed(KEY_SPACE)
	inp.brake = "brake" in on or Input.is_key_pressed(KEY_DOWN)
	inp.item = "item" in on or Input.is_key_pressed(KEY_X)
	inp.gas = "gas" in on or Input.is_key_pressed(KEY_UP) or (Settings.v.auto_gas and not countdown and not inp.brake)
	if Pad.active:
		inp.drift = inp.drift or Pad.held("drift")
		inp.item = inp.item or Pad.held("item")
		inp.brake = inp.brake or Pad.held("brake")
		inp.gas = (inp.gas or Pad.held("gas")) if not (Pad.held("brake") and not Pad.held("gas") and Settings.v.auto_gas) else false
		var stick := Pad.stick()
		if stick != 0.0:
			inp.steer = stick
		elif cross:
			inp.steer = press
	var keys := float(Input.is_key_pressed(KEY_RIGHT)) - float(Input.is_key_pressed(KEY_LEFT))
	if keys != 0.0:
		inp.steer = keys
	_feed()
	return inp

## Frecce: colpetto = piccola correzione, pressione tenuta = sterzo che cresce fino in fondo. Il dito puo scivolare da una all'altra.
func arrow(d: float) -> Vector2:
	var st := HudLayout.style()
	if st != "fascia":
		var id := "sx" if d < 0.0 else "dx"
		return HudLayout.place(st, id, size, HudLayout.spec(st)[id])[0]
	var p := HudLayout.place(st, "sterzo", size, HudLayout.spec(st).sterzo)
	return p[0] + Vector2(d * 110.0 * p[2], 0)

func arrow_size() -> float:
	var st := HudLayout.style()
	var id := "sterzo" if st == "fascia" else "sx"
	return (80.0 if st == "fascia" else 92.0) * HudLayout.custom(st, id)[2]

func _arrows(dt: float) -> void:
	var want := 0.0
	if steer_touch >= 0 and Settings.v.steer_mode == 1:
		want = side_of(finger)
	var d := Pad.cross() if Pad.active and want == 0.0 else 0.0
	if d != 0.0:
		want = d
		cross = true
	elif press == 0.0 or want != 0.0:
		cross = false
	var sens: float = Settings.v.touch_sens
	if want == 0.0 or want * press < 0.0:
		press = move_toward(press, 0.0, 9.0 * dt)
	else:
		press = move_toward(press, want, (6.0 if absf(press) < 0.45 else 1.7) * sens * dt)

## Mette pulsanti e sterzo al loro posto; se e' cambiato lo stile (o il modo di sterzare) li rifa'.
func _arrange() -> void:
	var now := HudLayout.stamp(size)
	if now == _stamp:
		return
	_stamp = now
	var st := HudLayout.style()
	var ids := HudLayout.ids(st).filter(func(id: String) -> bool: return id in HudLayout.TOUCH or id in HudLayout.STEER)
	if ids != pieces.keys():
		for p: HudPiece in pieces.values():
			remove_child(p)
			p.queue_free()
		pieces.clear()
		for id: String in ids:
			pieces[id] = HudPiece.new(id)
			add_child(pieces[id])
	var all := HudLayout.spec(st)
	for id: String in pieces: pieces[id].arrange(st, size, all[id])

func _feed() -> void:
	_arrange()
	var on := held.values()
	var there := buttons()
	var ms := Time.get_ticks_msec()
	for id: String in pieces:
		var p: HudPiece = pieces[id]
		if id in HudLayout.STEER:
			p.feed(null if Pad.active else _steer_data(id))
			if id == "slider" and steer_touch >= 0: p.position = origin - p.size * 0.5 # lo slider va dove si e' appoggiato il dito
			elif id == "slider": p.position = HudLayout.place(p.style, id, size, HudLayout.spec(p.style)[id])[0] - p.size * 0.5
			continue
		if not there.has(id) or (Pad.active and id in ["gas", "brake", "look"]): # col gamepad restano solo quelli che dicono qualcosa
			p.feed(null)
			continue
		var d := {"lit": id in on or (id == "gas" and inp.gas) or (id == "drift" and inp.drift) or (id == "item" and inp.item) or (id == "look" and looking())}
		if id == "item":
			d.merge({"item": Catalog.items[item].id if item >= 0 else "", "n": item_n, "left": left, "blink": left < 0.28 and fmod(ms * 0.005, 1.0) < 0.5})
		elif id == "drift":
			d.merge({"charge": charge, "level": level, "stunt": stunt, "beat": 0.5 + 0.5 * sin(ms * 0.02) if stunt else 0.0})
		p.feed(d)

func _steer_data(id: String) -> Dictionary:
	if id == "slider": return {"knob": knob if steer_touch >= 0 else inp.steer}
	var side := side_of(finger) if steer_touch >= 0 else 0
	return {"side": side} if id == "sterzo" else {"lit": side == (-1 if id == "sx" else 1)}

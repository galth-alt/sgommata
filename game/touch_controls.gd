class_name TouchControls
extends Control
## Comandi a schermo: slider mobile a sinistra, pulsanti a destra. Il giroscopio sostituisce solo lo sterzo.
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
var charge := 0.0 ## carica dello scatto, disegnata attorno a DRIFT
var level := 0
var finger := Vector2.ZERO
var press := 0.0 ## frecce: quanto si e gia sterzato
var font := ThemeDB.fallback_font

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	gyro.center = Settings.v.gyro_center

func buttons() -> Dictionary:
	var s := size
	var b := {
		"drift": [Vector2(s.x - 130, s.y - 130), 92.0, "DRIFT"],
		"brake": [Vector2(s.x - 330, s.y - 90), 62.0, "FRENO"],
		"item": [Vector2(s.x - 130, s.y - 330), 66.0, "OGGETTO"],
		"gyro": [Vector2(s.x - 210, 60), 42.0, "GYRO"],
		"pause": [Vector2(s.x - 90, 60), 42.0, "II"],
	}
	b["gas"] = [Vector2(s.x - 330, s.y - 250), 72.0, "GAS AUTO" if Settings.v.auto_gas and not countdown else "GAS"]
	return b

func _input(e: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if e is InputEventScreenTouch:
		if not e.pressed:
			release(e.index)
			return
		for id: String in buttons():
			var b: Array = buttons()[id]
			if e.position.distance_to(b[0]) < b[1] * 1.2:
				if id == "gyro":
					toggle_gyro()
				elif id == "pause":
					clear()
					pause_pressed.emit()
				else:
					held[e.index] = id
				return
		if steer_touch < 0 and e.position.x < size.x * 0.5:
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
	var keys := float(Input.is_key_pressed(KEY_RIGHT)) - float(Input.is_key_pressed(KEY_LEFT))
	if keys != 0.0:
		inp.steer = keys
	queue_redraw()
	return inp

## Frecce: colpetto = piccola correzione, pressione tenuta = sterzo che cresce fino in fondo. Il dito puo scivolare da una all'altra.
func arrow(d: float) -> Vector2:
	return Vector2(270 + d * 120, size.y - 135)

func _arrows(dt: float) -> void:
	var want := 0.0
	if steer_touch >= 0 and Settings.v.steer_mode == 1:
		want = -1.0 if finger.x < arrow(0).x else 1.0
	var sens: float = Settings.v.touch_sens
	if want == 0.0 or want * press < 0.0:
		press = move_toward(press, 0.0, 9.0 * dt)
	else:
		press = move_toward(press, want, (6.0 if absf(press) < 0.45 else 1.7) * sens * dt)

func _draw() -> void:
	var on := held.values()
	for id: String in buttons():
		var b: Array = buttons()[id]
		var lit: bool = id in on or (id == "gyro" and Settings.v.gyro) or (id == "gas" and inp.gas)
		var tone: Color = {"drift": Color("38a9ff"), "gas": Color("35c46a"), "brake": Color("ef4b55"), "item": Color("a15cff")}.get(id, Color("5b6480"))
		draw_circle(b[0] + Vector2(0, 6), b[1], Color(0.05, 0.03, 0.1, 0.45))
		draw_circle(b[0] + (Vector2(0, 4) if lit else Vector2.ZERO), b[1], Color(tone.lightened(0.25), 0.92) if lit else Color(tone, 0.55))
		draw_arc(b[0], b[1], 0, TAU, 40, Color(1, 1, 1, 0.8), 3, true)
		if id == "item" and item >= 0:
			ItemArt.icon(self, Catalog.items[item].id, b[0], b[1] * 0.62)
			if item_n > 1:
				draw_string(font, b[0] + Vector2(28, 50), "x%d" % item_n, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Color.WHITE)
			continue
		var w := font.get_string_size(b[2], HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		draw_string(font, b[0] + Vector2(-w / 2, 8), b[2], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color.WHITE)
	if charge > 0.0:
		var b: Array = buttons().drift
		draw_arc(b[0], b[1] + 12, -PI / 2, -PI / 2 + TAU * charge, 48, KartView.LEVELS[level - 1] if level > 0 else Color.WHITE, 12, true)
	if Settings.v.steer_mode == 1:
		for d: float in [-1.0, 1.0]:
			var p := arrow(d)
			var on_ := steer_touch >= 0 and (finger.x < arrow(0).x) == (d < 0.0)
			draw_circle(p + Vector2(0, 6), 104, Color(0.05, 0.03, 0.1, 0.45))
			draw_circle(p, 104, Color("ffc93c", 0.92) if on_ else Color(1, 1, 1, 0.3))
			draw_colored_polygon(PackedVector2Array([p + Vector2(d * 56, 0), p + Vector2(-d * 32, -54), p + Vector2(-d * 32, 54)]), Color("2a1b4a") if on_ else Color(1, 1, 1, 0.95))
		return
	var c := origin if steer_touch >= 0 else Vector2(290, size.y - 120)
	draw_line(c - Vector2(TRAVEL, 0), c + Vector2(TRAVEL, 0), Color(1, 1, 1, 0.45), 10, true)
	for d: float in [-1.0, 1.0]:
		var tip := c + Vector2(d * (TRAVEL + 62), 0)
		draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-d * 34, -28), tip + Vector2(-d * 34, 28)]), Color(1, 1, 1, 0.8))
	draw_string(font, c + Vector2(-60, -60), "STERZO", HORIZONTAL_ALIGNMENT_CENTER, 120, 24, Color(1, 1, 1, 0.8))
	draw_circle(c + Vector2((knob if steer_touch >= 0 else inp.steer) * TRAVEL, 0), 40, Color(1, 1, 1, 0.8))

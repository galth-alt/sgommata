class_name OptionsPanel
extends PanelContainer
## Pausa e impostazioni. Ogni modifica vale subito.

signal closed
signal leave

var touch: TouchControls
var needle := HSlider.new()

func setup(t: TouchControls, in_race: bool) -> void:
	touch = t
	set_anchors_and_offsets_preset(PRESET_CENTER, PRESET_MODE_MINSIZE)
	grow_horizontal = GROW_DIRECTION_BOTH
	grow_vertical = GROW_DIRECTION_BOTH
	custom_minimum_size = Vector2(820, 0)
	var m := MarginContainer.new()
	for s: String in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + s, 24)
	add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	m.add_child(v)
	toggle(v, "Sterzo con giroscopio", "gyro")
	needle.min_value = -1; needle.max_value = 1; needle.step = 0.01; needle.editable = false
	row(v, "Prova inclinazione", needle)
	button(v, "Calibra: questa posizione e il centro", touch.calibrate)
	slider(v, "Sensibilita", "gyro_sens", 0.5, 2.0)
	slider(v, "Zona morta", "gyro_deadzone", 0.0, 0.3)
	toggle(v, "Inverti giroscopio", "gyro_invert")
	var o := OptionButton.new()
	for s: String in ["Slider", "Due frecce"]:
		o.add_item(s)
	o.selected = Settings.v.steer_mode
	o.item_selected.connect(func(i: int) -> void: Settings.put("steer_mode", i))
	row(v, "Sterzo touch", o)
	slider(v, "Sensibilita sterzo touch", "touch_sens", 0.6, 1.8)
	toggle(v, "Aiuto in curva", "assist")
	toggle(v, "Acceleratore automatico", "auto_gas")
	toggle(v, "Classifica durante la gara", "standings")
	slider(v, "Volume effetti", "vol_fx", 0.0, 1.0)
	slider(v, "Volume musica", "vol_music", 0.0, 1.0)
	button(v, "Riprendi" if in_race else "Chiudi", func() -> void: closed.emit())
	if in_race:
		button(v, "Esci dalla gara", func() -> void: leave.emit())

func _process(dt: float) -> void:
	var g := Input.get_gravity()
	if g.length() < 1.0:
		g = Input.get_accelerometer()
	needle.value = touch.gyro.update(g, Input.get_gyroscope(), dt, Settings.v.gyro_deadzone, Settings.v.gyro_sens, Settings.v.gyro_invert)

func row(v: Control, text: String, c: Control) -> void:
	var h := HBoxContainer.new()
	var l := Label.new()
	l.text = text
	l.custom_minimum_size.x = 380
	c.size_flags_horizontal = SIZE_EXPAND_FILL
	c.custom_minimum_size.y = 39
	h.add_child(l)
	h.add_child(c)
	v.add_child(h)

func toggle(v: Control, text: String, key: String) -> void:
	var c := CheckButton.new()
	c.button_pressed = Settings.v[key]
	c.toggled.connect(func(on: bool) -> void: Settings.put(key, on))
	row(v, text, c)

func slider(v: Control, text: String, key: String, a: float, b: float) -> void:
	var s := HSlider.new()
	s.min_value = a; s.max_value = b; s.step = 0.01
	s.value = Settings.v[key]
	s.value_changed.connect(func(x: float) -> void: Settings.put(key, x))
	row(v, text, s)

func button(v: Control, text: String, f: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.y = 47
	b.pressed.connect(f)
	v.add_child(b)

class_name OptionsPanel
extends Control
## Menu di pausa: a sinistra dove si e' e cosa fare, a destra sterzo, aiuti e volumi. Ogni modifica vale subito.

signal closed
signal leave

const EXIT := Color("e05261")
var touch: TouchControls
var needle: HSlider ## quanto e' inclinato il telefono, solo con il giroscopio
var steer_box: VBoxContainer ## regolazioni dello sterzo scelto
var steer_buttons: Array[Button] = []

## place = nome della pista, state = giro e posizione, live = in rete la gara non si ferma.
func setup(t: TouchControls, place := "", state := "", live := false) -> void:
	touch = t
	theme = MenuStyle.theme()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var veil := ColorRect.new()
	veil.color = Color(0.03, 0.05, 0.1, 0.62)
	add_child(veil)
	veil.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var centre := CenterContainer.new()
	add_child(centre)
	centre.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var card := PanelContainer.new()
	card.name = "Card"
	card.custom_minimum_size = Vector2(1120, 560)
	var look := MenuStyle.flat(Color(MenuStyle.BG, 0.96), MenuStyle.ACCENT, 2, 22, 22)
	look.shadow_color = Color(0, 0, 0, 0.45)
	look.shadow_size = 24
	card.add_theme_stylebox_override("panel", look)
	centre.add_child(card)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 22)
	card.add_child(h)
	_side(h, place, state, live)
	_settings(h)

func _side(h: Control, place: String, state: String, live: bool) -> void:
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = 330
	v.add_theme_constant_override("separation", 10)
	h.add_child(v)
	v.add_child(MenuStyle.label("PAUSA", 72, MenuStyle.ACCENT, true))
	v.add_child(MenuStyle.label(place.to_upper(), 30, MenuStyle.WHITE, true))
	v.add_child(MenuStyle.label(state, 22, MenuStyle.MINT, false, true))
	if live:
		var note := MenuStyle.label("Gli altri stanno ancora correndo.", 19, MenuStyle.MUTED)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(note)
	MenuStyle.spacer(v, false)
	var go := MenuStyle.button("RIPRENDI", closed.emit, true, 92)
	go.name = "Resume"
	go.add_theme_font_override("font", MenuStyle.HEAD)
	go.add_theme_font_size_override("font_size", 40)
	v.add_child(go)
	var pads := MenuStyle.button("GAMEPAD  ›", func() -> void: PadPanel.open(self), false, 50)
	pads.name = "PadOpen"
	var two := HBoxContainer.new()
	two.add_theme_constant_override("separation", 10)
	v.add_child(two)
	var look := MenuStyle.button("HUD  ›", func() -> void: HudPanel.open(self), false, 50)
	look.name = "HudOpen"
	for b: Button in [look, pads]:
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		two.add_child(b)
	var out := MenuStyle.button("ESCI DALLA GARA", leave.emit, false, 58)
	out.name = "Leave"
	out.add_theme_stylebox_override("normal", MenuStyle.flat(Color(EXIT, 0.14), EXIT, 2, 9, 8))
	out.add_theme_stylebox_override("hover", MenuStyle.flat(Color(EXIT, 0.3), EXIT, 2, 9, 8))
	v.add_child(out)

## Il riquadro aperto sopra la pausa, altrimenti la pausa.
func pad_scope() -> Control:
	if has_node("Hud"): return get_node("Hud").pad_scope()
	return get_node("Gamepad") if has_node("Gamepad") else self

func _settings(h: Control) -> void:
	var v := VBoxContainer.new()
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 12)
	h.add_child(v)
	var steer := _section(v, "STERZO")
	steer.get_parent().size_flags_vertical = SIZE_EXPAND_FILL
	steer_buttons = MenuStyle.choice(steer, ["Slider", "Due frecce", "Giroscopio"], 2 if Settings.v.gyro else int(Settings.v.steer_mode), _steer)
	steer_box = VBoxContainer.new()
	steer_box.add_theme_constant_override("separation", 6)
	steer.add_child(steer_box)
	_steer_rows()
	var helps := _section(v, "AIUTI")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	helps.add_child(row)
	MenuStyle.switch(row, "Gas automatico", "auto_gas")
	MenuStyle.switch(row, "Aiuto in curva", "assist")
	MenuStyle.switch(row, "Classifica", "standings")
	var audio := _section(v, "AUDIO")
	var both := HBoxContainer.new()
	both.add_theme_constant_override("separation", 24)
	audio.add_child(both)
	MenuStyle.slider(both, "Effetti e motore", "vol_fx")
	MenuStyle.slider(both, "Musica", "vol_music")

func _section(v: Control, title: String) -> VBoxContainer:
	var box := MenuStyle.panel(v, MenuStyle.PANEL, 14)
	box.get_parent().size_flags_vertical = SIZE_FILL
	box.add_theme_constant_override("separation", 6)
	box.add_child(MenuStyle.label(title, 24, MenuStyle.MINT, true))
	return box

func _steer(i: int) -> void:
	if (i == 2) != bool(Settings.v.gyro):
		touch.toggle_gyro() # accendendolo, la posizione di adesso diventa il centro
	if i < 2:
		Settings.put("steer_mode", i)
	_steer_rows()

func _steer_rows() -> void:
	needle = null
	for c in steer_box.get_children():
		steer_box.remove_child(c)
		c.queue_free()
	if not Settings.v.gyro:
		MenuStyle.slider(steer_box, "Sensibilità", "touch_sens", 0.6, 1.8)
		return
	var two := HBoxContainer.new()
	two.add_theme_constant_override("separation", 24)
	steer_box.add_child(two)
	MenuStyle.slider(two, "Sensibilità", "gyro_sens", 0.5, 2.0)
	MenuStyle.slider(two, "Zona ferma al centro", "gyro_deadzone", 0.0, 0.3)
	needle = HSlider.new()
	needle.min_value = -1; needle.max_value = 1; needle.step = 0.01
	needle.editable = false
	needle.size_flags_horizontal = SIZE_EXPAND_FILL
	needle.size_flags_vertical = SIZE_SHRINK_CENTER
	var test := HBoxContainer.new()
	test.add_theme_constant_override("separation", 12)
	steer_box.add_child(test)
	test.add_child(MenuStyle.label("Prova a inclinare", 20, MenuStyle.MUTED, false, true))
	test.add_child(needle)
	var last := HBoxContainer.new()
	last.add_theme_constant_override("separation", 8)
	steer_box.add_child(last)
	var fix := MenuStyle.button("Questo è il centro", touch.calibrate, false, 48)
	fix.size_flags_horizontal = SIZE_EXPAND_FILL
	last.add_child(fix)
	MenuStyle.switch(last, "Inverti", "gyro_invert")

func _process(dt: float) -> void:
	if needle == null:
		return
	var g := Input.get_gravity()
	if g.length() < 1.0:
		g = Input.get_accelerometer()
	needle.value = touch.gyro.update(g, Input.get_gyroscope(), dt, Settings.v.gyro_deadzone, Settings.v.gyro_sens, Settings.v.gyro_invert)

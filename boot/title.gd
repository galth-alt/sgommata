extends Control
## Schermata iniziale: GIOCA, AGGIORNA, NOVITA'. Al primo avvio di una versione nuova mostra da sola le novita'.
## Sta in boot/: vale la regola scritta in boot.gd (nessuna classe del gioco, solo font, file di questa cartella e modelli pronti di art/titolo/).

const Updater := preload("res://boot/updater.gd")
const Musica := preload("res://boot/musica.gd")
const HEAD := preload("res://art/menu/Heading.ttf")
const TEXT := preload("res://art/menu/Text.ttf")
const BOLD := preload("res://art/menu/TextBold.ttf")
const Pianeta := preload("res://boot/pianeta.gd")
const STARS := 170
const SEEN := "user://title.cfg" ## ultima versione di cui si sono viste le novita'
const INK := Color("2a1040")
const YELLOW := Color("ffd23f")

var updater: Node
var planet: Pianeta
var logo: Control
var play: Button
var update: Button
var news: Button
var status: Label
var version: Label
var bar: ProgressBar
var popup: Control
var mode := "controllo" ## cosa fa il pulsante AGGIORNA: controllo, nuova, apk, scarica
var _t := 0.0
var chosen: Button ## pulsante scelto col gamepad
var notes: ScrollContainer
var _tilt := 0 ## levetta: su o giu', per contare una spinta sola
var reopen := false ## aggiornato dopo aver gia' giocato: le classi vecchie sono in memoria, serve riaprire il gioco

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var c := ConfigFile.new()
	c.load("user://settings.cfg")
	Musica.of(get_tree()).want = clampf(float(c.get_value("s", "vol_music", 0.6)), 0.0, 1.0) # il volume scelto nel gioco
	planet = Pianeta.new(int(c.get_value("s", "quality", 1)))
	add_child(planet)
	planet.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	logo = Control.new()
	logo.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(logo)
	logo.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	logo.draw.connect(_draw_logo)
	updater = Updater.new()
	add_child(updater)
	updater.checked.connect(_checked)
	updater.finished.connect(_finished)
	var col := VBoxContainer.new()
	col.name = "Pulsanti"
	add_child(col)
	col.anchor_left = 0.045; col.anchor_right = 0.4; col.anchor_top = 0.5; col.anchor_bottom = 0.95
	col.add_theme_constant_override("separation", 14)
	play = _button("GIOCA", 92, 46, YELLOW, INK, _play)
	update = _button("AGGIORNA", 66, 24, Color("19b5c9"), Color.WHITE, _update)
	news = _button("NOVITÀ", 66, 24, Color(INK, 0.55), Color.WHITE, show_news)
	col.add_child(play)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	col.add_child(row)
	for b: Button in [update, news]:
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(b)
	update.size_flags_stretch_ratio = 2.4
	bar = ProgressBar.new()
	bar.max_value = 1.0
	bar.show_percentage = false
	bar.custom_minimum_size.y = 10
	bar.modulate.a = 0.0
	col.add_child(bar)
	status = _label("", 22, Color.WHITE)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(status)
	version = _label("", 20, Color(1, 1, 1, 0.75))
	add_child(version)
	version.position = Vector2(40, 24)
	version.text = "Versione " + Updater.current_version()
	Updater.passed("avvio")
	if Updater.rolled_back != "":
		status.text = "La versione %s si bloccava: sono tornato alla %s." % [Updater.rolled_back, Updater.current_version()]
	elif _seen() != Updater.current_version():
		show_news()
	_check()

func _process(dt: float) -> void:
	_t += dt
	if mode == "scarica":
		bar.value = updater.progress()
	queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if is_instance_valid(popup):
			_close_news()
		else:
			get_tree().quit()

# ---------- gamepad ----------
# In gioco c'e' game/pad.gd, che qui non si puo' nominare: bastano su, giu', conferma e indietro.

func _input(e: InputEvent) -> void:
	if (e is InputEventScreenTouch or e is InputEventMouseButton) and e.pressed:
		_choose(null)
		return
	var way := 0
	var yes := false
	var no := false
	if e is InputEventJoypadMotion:
		if e.axis != JOY_AXIS_LEFT_Y:
			return
		var now := int(signf(e.axis_value)) if absf(e.axis_value) > 0.5 else 0
		if now != _tilt:
			way = now
		_tilt = now
	elif e is InputEventJoypadButton and e.pressed:
		way = int(e.button_index in [JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_RIGHT]) - int(e.button_index in [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_LEFT])
		yes = e.button_index in [JOY_BUTTON_A, JOY_BUTTON_START]
		no = e.button_index == JOY_BUTTON_B
	elif e is InputEventKey and e.pressed and not e.echo: # certi pad si presentano come tastiera
		way = int(e.keycode in [KEY_DOWN, KEY_RIGHT]) - int(e.keycode in [KEY_UP, KEY_LEFT])
		yes = e.keycode == KEY_ENTER
	if way == 0 and not yes and not no:
		return
	get_viewport().set_input_as_handled()
	if is_instance_valid(popup):
		if way != 0:
			notes.scroll_vertical += way * 160
		else:
			_close_news()
		return
	if no:
		return
	var all := [play, update, news].filter(func(b: Button) -> bool: return not b.disabled)
	if all.is_empty():
		return
	if not chosen in all:
		_choose(all[0])
		if yes and all[0] == play: # senza aver ancora scelto nulla, conferma = GIOCA
			play.pressed.emit()
	elif yes:
		chosen.pressed.emit()
	else:
		_choose(all[clampi(all.find(chosen) + way, 0, all.size() - 1)])

func _choose(b: Button) -> void:
	for x: Button in [play, update, news]:
		for state in ["normal", "hover"]:
			var s: StyleBoxFlat = x.get_theme_stylebox(state)
			s.border_color = Color.WHITE
			s.set_border_width_all(6 if x == b else 0)
	chosen = b

# ---------- pulsanti ----------

func _play() -> void:
	if reopen:
		get_tree().quit()
		return
	Updater.begin("gioco") # main.gd lo azzera quando il menu e' aperto
	get_tree().change_scene_to_file("res://game/main.tscn")

func _update() -> void:
	match mode:
		"nuova":
			mode = "scarica"
			play.disabled = true
			update.disabled = true
			update.text = "SCARICO..."
			status.text = ""
			bar.modulate.a = 1.0
			updater.download()
		"apk":
			OS.shell_open(Updater.repo_url() + "/releases/latest")
		"controllo":
			_check()

func _check() -> void:
	mode = "attesa"
	update.disabled = true
	update.text = "CONTROLLO..."
	updater.check()

func _checked(state: String) -> void:
	update.disabled = false
	mode = "controllo"
	match state:
		"nuova":
			mode = "nuova"
			update.text = "AGGIORNA ALLA %s" % updater.manifest.versione
			if Updater.rolled_back != updater.manifest.versione: # altrimenti resta scritto che si bloccava
				status.text = "%s  (%.1f MB)" % [updater.manifest.get("titolo", ""), float(updater.manifest.byte) / 1048576.0]
		"apk":
			mode = "apk"
			update.text = "SCARICA LA %s" % updater.manifest.versione
			status.text = "Questa versione va installata da capo: apro la pagina per scaricarla."
		"ok":
			update.text = "CONTROLLA AGGIORNAMENTI"
			status.text = "Hai l'ultima versione." if Updater.rolled_back == "" else status.text
		_:
			update.text = "CONTROLLA AGGIORNAMENTI"
			status.text = "Non riesco a controllare gli aggiornamenti. Puoi giocare lo stesso."

func _finished(error: String) -> void:
	bar.modulate.a = 0.0
	play.disabled = false
	update.disabled = false
	if error != "":
		mode = "nuova"
		update.text = "RIPROVA"
		status.text = error
		return
	mode = "controllo"
	update.text = "CONTROLLA AGGIORNAMENTI"
	status.text = "Aggiornato!"
	if get_tree().root.has_meta("gioco_aperto"):
		reopen = true
		update.disabled = true
		play.text = "CHIUDI IL GIOCO"
		status.text = "Aggiornato! Chiudi e riapri Sgommata! per usare la versione nuova."
	version.text = "Versione " + Updater.current_version()
	show_news()

# ---------- novita' ----------

func show_news() -> void:
	_close_news()
	popup = ColorRect.new()
	popup.name = "Novita"
	popup.color = Color(0.06, 0.03, 0.12, 0.82)
	add_child(popup)
	popup.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _box(Color("2b2147"), 22, 28))
	popup.add_child(panel)
	panel.anchor_left = 0.18; panel.anchor_right = 0.82; panel.anchor_top = 0.07; panel.anchor_bottom = 0.93
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)
	v.add_child(_label("NOVITÀ", 50, YELLOW, HEAD))
	var scroll := ScrollContainer.new()
	notes = scroll
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)
	for n: Dictionary in Updater.notes():
		list.add_child(_label("%s  ·  %s" % [n.versione, n.titolo], 28, Color("75dfdf"), BOLD))
		for line: String in n.novita:
			var l := _label("•  " + line, 24, Color.WHITE)
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			list.add_child(l)
		var gap := Control.new()
		gap.custom_minimum_size.y = 14
		list.add_child(gap)
	v.add_child(_button("OK" if reopen else "OK, SI CORRE!", 66, 30, YELLOW, INK, _close_news))

func _close_news() -> void:
	if not is_instance_valid(popup):
		return
	popup.queue_free()
	popup = null
	var c := ConfigFile.new()
	c.set_value("t", "viste", Updater.current_version())
	c.save(SEEN)

func _seen() -> String:
	var c := ConfigFile.new()
	c.load(SEEN)
	return c.get_value("t", "viste", "")

# ---------- disegno ----------

func _draw() -> void:
	var w := size.x; var h := size.y
	for q: Array in [[0.0, 0.55, Color("1b0f3d"), Color("5b2a86")], [0.55, 1.0, Color("5b2a86"), Color("e0607e")]]:
		draw_polygon([Vector2(0, h * q[0]), Vector2(w, h * q[0]), Vector2(w, h * q[1]), Vector2(0, h * q[1])], [q[2], q[2], q[3], q[3]])
	for i in STARS: # sempre le stesse, ognuna con il suo luccichio
		var p := Vector2(fposmod(i * 0.61803, 1.0) * w, fposmod(i * 0.75488 + 0.13, 1.0) * h)
		draw_circle(p, 0.8 + fposmod(i * 0.37, 1.0) * 1.9, Color(1, 1, 1, 0.45 + 0.4 * sin(_t * (0.6 + fposmod(i * 0.29, 1.0)) + i)))
	var d := planet.disc()
	draw_circle(Vector2(d.x, d.y), d.z * 1.62, Color(1, 0.75, 0.6, 0.09))
	draw_circle(Vector2(d.x, d.y), d.z * 1.4, Color(1, 0.8, 0.7, 0.11))

## Il nome, sopra al pianeta.
func _draw_logo() -> void:
	var w := size.x; var h := size.y
	var fs := int(minf(h * 0.235, w * 0.108))
	var s := "SGOMMATA!"
	logo.draw_set_transform_matrix(Transform2D(-0.07, Vector2.ONE, -0.16, Vector2(w * 0.04, h * 0.375)))
	for d in range(12, -1, -1):
		logo.draw_string_outline(HEAD, Vector2(d * 0.7, d), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 20, INK)
	logo.draw_string_outline(HEAD, Vector2.ZERO, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6, Color.WHITE)
	logo.draw_string(HEAD, Vector2.ZERO, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, YELLOW)

func _label(s: String, px: int, c: Color, font: Font = TEXT) -> Label:
	var l := Label.new()
	l.text = s
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", c)
	return l

func _box(c: Color, radius: int, pad: int) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = c
	b.set_corner_radius_all(radius)
	b.set_content_margin_all(pad)
	return b

func _button(s: String, h: int, px: int, c: Color, ink: Color, f: Callable) -> Button:
	var b := Button.new()
	b.text = s
	b.custom_minimum_size.y = h
	b.add_theme_font_override("font", HEAD if px > 40 else BOLD)
	b.add_theme_font_size_override("font_size", px)
	b.add_theme_stylebox_override("normal", _box(c, 18, 8))
	b.add_theme_stylebox_override("hover", _box(c.lightened(0.08), 18, 8))
	b.add_theme_stylebox_override("pressed", _box(c.darkened(0.2), 18, 8))
	b.add_theme_stylebox_override("disabled", _box(Color(c, c.a * 0.45), 18, 8))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, ink)
	b.add_theme_color_override("font_disabled_color", Color(ink, 0.6))
	b.pressed.connect(f)
	return b

class_name MenuFlow
extends Control
## Menu principale in 4 passi (0 configura, 1 pilota, 2 kart, 3 circuito). Scrive le scelte in Settings; emette solo o multi_selected alla fine.

signal solo
signal multi_selected
signal home ## torna alla schermata iniziale
var step := 0
var start := 0 ## passo da cui si apre
var local_multi := false
var practice := false ## singolo: allenamento, senza rivali
var board: RecordsView ## classifica dei tempi aperta sopra il menu
var cubes_row: HBoxContainer
var map_record: Label
var web_mode := false
var menu_root: VBoxContainer
var body: HBoxContainer
var forward: Button
var mode_buttons: Array[Button] = []
var mode_note: Label
var showroom: MenuShowroom
var choice_buttons: Array[Button] = []
var detail_name: Label
var detail_sub: Label
var detail_hint: Label
var stat_row: HBoxContainer
var nav_status: Label
var course_length := 0.0
var circuit_buttons: Array[Button] = []
var circuit: MenuCircuit
var scenic: MenuScenery
var scenic_name: Label
var scenic_title: Label
var scenic_status: Label
var map_name: Label
var map_info: Label
var laps_text: Label
var laps_less: Button
var laps_more: Button
var map_surface: Label
var map_diff: Label
var sector := 0
var sector_buttons: Array[Button] = []
var districts: Dictionary = {}
const LABELS := ["Velocità", "Acceleraz.", "Sterzo", "Peso", "Miniturbo", "Trazione"]
const TRACK_COLORS: Array[Color] = [Color("ffc373"), Color("67d1ff"), Color("97e6a3"), Color("c2e9ff"), Color("ff8b57"), Color("ff6b78"), Color("f0915a"), Color("5fe8dc"), Color("b7dc7a"), Color("f2c230"), Color("ff7f78"), Color("8dffe0")]
const STEPS := ["CONFIGURA", "PILOTA", "KART", "CIRCUITO"]
const HEADINGS := ["IMPOSTA LA GARA", "SCEGLI IL PILOTA", "SCEGLI IL KART", "SCEGLI IL CIRCUITO"]
const SHORT_STEP := ["Modalità e comandi", "20 piloti disponibili", "20 veicoli disponibili", "12 circuiti disponibili"]
const KEYS := ["velocita", "accelerazione", "maneggevolezza", "peso", "miniturbo", "trazione"]

func _ready() -> void:
	web_mode = OS.has_feature("web")
	theme = MenuStyle.theme()
	districts = JSON.parse_string(FileAccess.get_file_as_string("res://data/landscapes.json"))
	Settings.v.character = clampi(int(Settings.v.character), 0, Catalog.characters.size() - 1)
	Settings.v.kart = clampi(int(Settings.v.kart), 0, Catalog.karts.size() - 1)
	Settings.v.track = clampi(int(Settings.v.track), 0, Catalog.tracks.size() - 1)
	if not Catalog.phys.cc.has(Settings.v.cc): Settings.v.cc = "100"
	show_step(start)

func show_step(i: int) -> void:
	step = clampi(i, 0, 3)
	for n in get_children():
		remove_child(n); n.queue_free()
	var bg := MenuBackdrop.new()
	add_child(bg); bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var margin := MarginContainer.new()
	add_child(margin); margin.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for s in ["left", "right"]: margin.add_theme_constant_override("margin_" + s, 38)
	for s in ["top", "bottom"]: margin.add_theme_constant_override("margin_" + s, 18)
	menu_root = VBoxContainer.new()
	menu_root.add_theme_constant_override("separation", 10)
	margin.add_child(menu_root)
	_header()
	var title := HBoxContainer.new()
	title.alignment = BoxContainer.ALIGNMENT_CENTER
	title.add_theme_constant_override("separation", 18)
	menu_root.add_child(title)
	title.add_child(MenuStyle.label(HEADINGS[step], 52, MenuStyle.WHITE, true))
	MenuStyle.spacer(title)
	var desc := MenuStyle.label(SHORT_STEP[step], 22, MenuStyle.MUTED)
	desc.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_child(desc)
	body = HBoxContainer.new()
	body.name = "Content"
	body.size_flags_vertical = SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	menu_root.add_child(body)
	match step:
		0: _configuration()
		1, 2: _roster()
		3: _courses()
	_footer()

func _header() -> void:
	var h := HBoxContainer.new()
	h.custom_minimum_size.y = 50
	h.add_theme_constant_override("separation", 16)
	menu_root.add_child(h)
	if step > 0: # al primo passo ci pensa il pulsante in basso
		var start_screen := MenuStyle.button("‹‹  INIZIO", home.emit, false, 45)
		start_screen.name = "Home"
		start_screen.custom_minimum_size.x = 130
		start_screen.add_theme_font_size_override("font_size", 19)
		h.add_child(start_screen)
	var logo := MenuStyle.label("SGOMMATA!", 42, MenuStyle.ACCENT, true)
	h.add_child(logo)
	MenuStyle.spacer(h)
	for i in STEPS.size():
		var b := MenuStyle.button(STEPS[i], show_step.bind(i), false, 45)
		b.custom_minimum_size.x = 124
		b.disabled = i > step
		b.add_theme_font_size_override("font_size", 19)
		MenuStyle.select_button(b, i == step)
		h.add_child(b)
	MenuStyle.spacer(h)
	nav_status = MenuStyle.label(" ", 19, MenuStyle.MINT, false, true)
	nav_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(nav_status)
	_status()

func _status() -> void:
	if is_instance_valid(nav_status):
		nav_status.text = ("MULTIPLAYER" if local_multi else ("ALLENAMENTO" if practice else "SINGOLO")) + "  •  " + str(Settings.v.cc) + " cc"

func _footer() -> void:
	var foot := HBoxContainer.new()
	foot.custom_minimum_size.y = 54
	foot.add_theme_constant_override("separation", 12)
	menu_root.add_child(foot)
	var back := MenuStyle.button("‹   INDIETRO" if step > 0 else "‹   SCHERMATA INIZIALE", previous, false, 54)
	back.name = "Back"
	back.custom_minimum_size.x = 190
	foot.add_child(back)
	var summary := MenuStyle.label("", 20, MenuStyle.MUTED)
	if step == 0: summary.text = "PC: frecce · Spazio drift · X oggetto · Esc pausa" if web_mode else "Scegli la tua modalità e le preferenze di guida."
	elif step == 1: summary.text = "Seleziona un pilota per esaminarlo in 3D."
	elif step == 2: summary.text = "Le prestazioni in gara combinano pilota e kart."
	else: summary.text = "Quadrato: partenza  ·  Punti: scorci"
	foot.add_child(summary)
	summary.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	MenuStyle.spacer(foot)
	var cap: String = ["SCEGLI PILOTA  ›", "SCEGLI KART  ›", "SCEGLI CIRCUITO  ›", "ENTRA NELLA GARA  ›"][step]
	if step == 3 and local_multi: cap = "VAI ALLA STANZA  ›"
	elif step == 3 and practice: cap = "INIZIA A GIRARE  ›"
	forward = MenuStyle.button(cap, advance, true, 56)
	forward.name = "Next"
	forward.custom_minimum_size.x = 275
	foot.add_child(forward)

func advance() -> void:
	if step < 3: show_step(step + 1)
	elif local_multi and not web_mode: multi_selected.emit()
	else: solo.emit()

func previous() -> void:
	if is_instance_valid(board) and not board.is_queued_for_deletion(): board.close()
	elif step > 0: show_step(step - 1)
	else: home.emit()

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and race_menu_active():
		if event.keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled() # prima: previous() puo' togliere il menu dalla scena
			previous()

func race_menu_active() -> bool:
	return is_inside_tree() and visible and not is_queued_for_deletion()

func _configuration() -> void:
	var left := MenuStyle.panel(body, Color("11283a"), 18)
	left.get_parent().custom_minimum_size.x = 620
	var hero := HBoxContainer.new()
	left.add_child(hero)
	hero.add_child(MenuStyle.label("LA TUA PROSSIMA GARA", 30, MenuStyle.MINT, true))
	MenuStyle.spacer(hero)
	hero.add_child(MenuStyle.label("20 kart, 12 circuiti", 20, MenuStyle.MUTED, true))
	showroom = MenuShowroom.new()
	showroom.custom_minimum_size.y = 130
	showroom.size_flags_vertical = SIZE_EXPAND_FILL
	left.add_child(showroom)
	showroom.show_model(0)
	var heading := MenuStyle.label("MODALITÀ DI GIOCO", 24, MenuStyle.WHITE, false, true)
	left.add_child(heading)
	var modes := HBoxContainer.new()
	modes.add_theme_constant_override("separation", 10)
	left.add_child(modes)
	mode_buttons.clear()
	for i in 3:
		var s: String = ["SINGOLO\nContro 7 rivali", "ALLENAMENTO\nDa solo, a tempo", "MULTIPLAYER\nVicini o online"][i]
		var b := MenuStyle.button(s, _choose_mode.bind(i), false, 78)
		b.name = ["ModeSolo", "ModeTraining", "ModeMulti"][i]
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 20)
		if i == 2 and web_mode: b.disabled = true
		modes.add_child(b)
		mode_buttons.append(b)
	mode_note = MenuStyle.label("", 19, MenuStyle.MUTED)
	mode_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mode_note.custom_minimum_size.y = 26
	left.add_child(mode_note)
	cubes_row = HBoxContainer.new()
	cubes_row.name = "CubesRow"
	left.add_child(cubes_row)
	_toggle(cubes_row, "Cubi dei potenziamenti", "train_cubes")
	_choose_mode(2 if local_multi else int(practice))
	var right := MenuStyle.panel(body, MenuStyle.PANEL, 20)
	right.get_parent().size_flags_stretch_ratio = 1.18
	right.add_child(MenuStyle.label("IMPOSTAZIONI", 30, MenuStyle.MINT, true))
	right.add_child(MenuStyle.label("Cilindrata", 22, MenuStyle.WHITE, false, true))
	var cc := HBoxContainer.new()
	cc.add_theme_constant_override("separation", 9)
	right.add_child(cc)
	var cc_buttons: Array[Button] = []
	for k: String in Catalog.phys.cc:
		var b := MenuStyle.button(k + " cc", func() -> void:
			Settings.put("cc", k)
			for other in cc_buttons: MenuStyle.select_button(other, other.text == k + " cc")
			_status(), false, 53)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		MenuStyle.select_button(b, Settings.v.cc == k)
		cc.add_child(b); cc_buttons.append(b)
	var choices := HBoxContainer.new()
	choices.add_theme_constant_override("separation", 12)
	right.add_child(choices)
	var a := VBoxContainer.new(); a.size_flags_horizontal = SIZE_EXPAND_FILL; choices.add_child(a)
	var bcol := VBoxContainer.new(); bcol.size_flags_horizontal = SIZE_EXPAND_FILL; choices.add_child(bcol)
	_option(a, "Qualità grafica", ["Bassa", "Media", "Alta"], int(Settings.v.quality), func(v: int) -> void: Settings.put("quality", v))
	var foes := VBoxContainer.new(); foes.size_flags_horizontal = SIZE_EXPAND_FILL; choices.add_child(foes)
	_option(foes, "Difficoltà dei bot", Catalog.phys.bot_levels.map(func(l: Dictionary) -> String: return l.nome), int(Settings.v.bot_level), func(v: int) -> void: Settings.put("bot_level", v))
	_option(bcol, "Sterzo", ["Slider", "Due frecce", "Giroscopio"], 2 if Settings.v.gyro else int(Settings.v.steer_mode), func(v: int) -> void:
		Settings.put("gyro", v == 2)
		if v < 2: Settings.put("steer_mode", v))
	var checkrow := HBoxContainer.new()
	checkrow.add_theme_constant_override("separation", 10)
	right.add_child(checkrow)
	_toggle(checkrow, "Gas automatico", "auto_gas")
	_toggle(checkrow, "Aiuto in curva", "assist")
	_toggle(checkrow, "Classifica in gara", "standings")
	var sound := HBoxContainer.new()
	sound.add_theme_constant_override("separation", 20)
	right.add_child(sound)
	_slider(sound, "Effetti sonori", "vol_fx")
	_slider(sound, "Musica", "vol_music")
	var fps_row := HBoxContainer.new()
	right.add_child(fps_row)
	fps_row.add_child(MenuStyle.label("Limite FPS", 20, MenuStyle.MUTED, false, true))
	MenuStyle.spacer(fps_row)
	var o := OptionButton.new()
	for f in [30, 60, 120]: o.add_item(str(f) + " FPS", f)
	o.selected = maxi([30, 60, 120].find(int(Settings.v.fps)), 0)
	o.custom_minimum_size = Vector2(184, 43)
	o.item_selected.connect(func(i: int) -> void:
		var f: int = o.get_item_id(i)
		Settings.put("fps", f); Engine.max_fps = f)
	fps_row.add_child(o)
	MenuStyle.spacer(right, false)

## 0 singolo, 1 allenamento, 2 multiplayer.
func _choose_mode(m: int) -> void:
	local_multi = m == 2 and not web_mode
	practice = m == 1
	for i in mode_buttons.size():
		MenuStyle.select_button(mode_buttons[i], i == (2 if local_multi else int(practice)))
	cubes_row.visible = practice
	mode_note.text = ("Multiplayer LAN disponibile nell\'app nativa; l\'HTML funziona in singolo." if web_mode else ("Crea una stanza o entra in quella di un amico, vicino o online." if local_multi else "Nessun rivale e giri liberi: conta solo il cronometro." if practice else "Gareggia contro 7 avversari controllati dal gioco."))
	_status()

func _option(v: VBoxContainer, title: String, values: Array, selected: int, cb: Callable) -> void:
	v.add_child(MenuStyle.label(title, 20, MenuStyle.MUTED, false, true))
	var o := OptionButton.new()
	o.custom_minimum_size.y = 49
	o.size_flags_horizontal = SIZE_EXPAND_FILL
	for val in values: o.add_item(str(val))
	o.selected = clampi(selected, 0, values.size() - 1)
	o.item_selected.connect(cb)
	v.add_child(o)

func _toggle(v: Control, title: String, key: String) -> void:
	var b := Button.new()
	b.custom_minimum_size.y = 48
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	b.add_theme_font_override("font", MenuStyle.BOLD)
	b.text = title + "  " + ("SÌ" if Settings.v[key] else "NO")
	MenuStyle.select_button(b, bool(Settings.v[key]))
	b.pressed.connect(func() -> void:
		Settings.put(key, not Settings.v[key])
		b.text = title + "  " + ("SÌ" if Settings.v[key] else "NO")
		MenuStyle.select_button(b, bool(Settings.v[key])))
	v.add_child(b)

func _slider(parent: Control, title: String, key: String) -> void:
	var v := VBoxContainer.new()
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	parent.add_child(v)
	var row := HBoxContainer.new()
	v.add_child(row)
	row.add_child(MenuStyle.label(title, 20, MenuStyle.MUTED, false, true))
	MenuStyle.spacer(row)
	var number := MenuStyle.label(str(int(round(Settings.v[key] * 100))) + "%", 20, MenuStyle.WHITE)
	row.add_child(number)
	var s := HSlider.new()
	s.min_value = 0; s.max_value = 1; s.step = 0.05; s.value = Settings.v[key]
	s.custom_minimum_size.y = 38
	s.value_changed.connect(func(x: float) -> void:
		Settings.put(key, x)
		number.text = str(int(round(x * 100))) + "%")
	v.add_child(s)

func _roster() -> void:
	var left := MenuStyle.panel(body, Color("10283a"), 18)
	left.get_parent().custom_minimum_size.x = 540
	left.get_parent().size_flags_stretch_ratio = 0.85
	detail_sub = MenuStyle.label("", 23, MenuStyle.MINT, false, true)
	left.add_child(detail_sub)
	detail_name = MenuStyle.label("", 48, MenuStyle.WHITE, true)
	left.add_child(detail_name)
	showroom = MenuShowroom.new()
	showroom.custom_minimum_size.y = 190
	showroom.size_flags_vertical = SIZE_EXPAND_FILL
	left.add_child(showroom)
	detail_hint = MenuStyle.label("", 20, MenuStyle.MUTED)
	detail_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail_hint.custom_minimum_size.y = 42
	left.add_child(detail_hint)
	var arrows := HBoxContainer.new()
	arrows.add_theme_constant_override("separation", 8)
	left.add_child(arrows)
	var prev := MenuStyle.button("‹   PRECEDENTE", _cycle.bind(-1), false, 45)
	var next := MenuStyle.button("SUCCESSIVO   ›", _cycle.bind(1), false, 45)
	prev.size_flags_horizontal = SIZE_EXPAND_FILL; next.size_flags_horizontal = SIZE_EXPAND_FILL
	arrows.add_child(prev); arrows.add_child(next)
	var right := MenuStyle.panel(body, MenuStyle.PANEL, 16)
	right.get_parent().size_flags_stretch_ratio = 1.3
	right.add_child(MenuStyle.label("ROSTER PILOTI" if step == 1 else "GARAGE VEICOLI", 30, MenuStyle.MINT, true))
	var roster := GridContainer.new()
	roster.columns = 4
	roster.size_flags_vertical = SIZE_EXPAND_FILL
	roster.add_theme_constant_override("h_separation", 7); roster.add_theme_constant_override("v_separation", 7)
	right.add_child(roster)
	choice_buttons.clear()
	var list: Array = Catalog.characters if step == 1 else Catalog.karts
	for i in list.size():
		var e: Dictionary = list[i]
		var b := MenuStyle.button(str(e.nome), _select_roster.bind(i), false, 44)
		b.name = "Choice%d" % i
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.size_flags_vertical = SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 21)
		roster.add_child(b); choice_buttons.append(b)
	var gap := Control.new(); gap.custom_minimum_size.y = 3; gap.mouse_filter = MOUSE_FILTER_IGNORE; right.add_child(gap)
	right.add_child(MenuStyle.label("STATISTICHE DEL PILOTA" if step == 1 else "PRESTAZIONI COMBINATE", 22, MenuStyle.WHITE, false, true))
	stat_row = HBoxContainer.new()
	stat_row.add_theme_constant_override("separation", 8)
	right.add_child(stat_row)
	_update_roster()

func _cycle(d: int) -> void:
	var list: Array = Catalog.characters if step == 1 else Catalog.karts
	var i: int = Settings.v.character if step == 1 else Settings.v.kart
	_select_roster(posmod(i + d, list.size()))

func _select_roster(i: int) -> void:
	Settings.put("character" if step == 1 else "kart", i)
	_update_roster()

func _update_roster() -> void:
	var list: Array = Catalog.characters if step == 1 else Catalog.karts
	var i: int = Settings.v.character if step == 1 else Settings.v.kart
	var e: Dictionary = list[i]
	for j in choice_buttons.size():
		var button := choice_buttons[j]
		MenuStyle.select_button(button, i == j)
		var style: StyleBoxFlat = button.get_theme_stylebox("normal").duplicate()
		style.border_width_left = 5
		style.border_color = Color(list[j].colori[0]).lightened(0.12)
		button.add_theme_stylebox_override("normal", style)
	detail_name.text = str(e.nome).to_upper()
	detail_sub.text = ("%s  ·  %d / %d" % [str(e.classe if step == 1 else e.categoria).capitalize(), i + 1, list.size()])
	detail_hint.text = str(e.tratto).capitalize() if step == 1 else ("Pilota: " + str(Catalog.characters[Settings.v.character].nome) + "  •  " + str(e.forma).capitalize())
	showroom.show_model(step)
	for n in stat_row.get_children():
		stat_row.remove_child(n); n.queue_free()
	for j in KEYS.size():
		var v := VBoxContainer.new()
		v.size_flags_horizontal = SIZE_EXPAND_FILL
		v.add_theme_constant_override("separation", 3)
		stat_row.add_child(v)
		v.add_child(MenuStyle.label(LABELS[j], 18, MenuStyle.MUTED, false, true))
		var raw := float(e.stats[KEYS[j]])
		var person := float(Catalog.characters[Settings.v.character].stats[KEYS[j]])
		var value := raw if step == 1 else (raw + person) * 0.5
		var textval: String = ("%d" % int(value)) if is_equal_approx(value, round(value)) else ("%.1f" % value)
		v.add_child(MenuStyle.label(textval + "/10", 28, MenuStyle.WHITE, true))
		var bar := ProgressBar.new()
		bar.max_value = 10; bar.value = value; bar.show_percentage = false; bar.custom_minimum_size.y = 7
		v.add_child(bar)
		if step == 2: v.add_child(MenuStyle.label("Kart %d · P %d" % [int(raw), int(person)], 15, MenuStyle.MUTED))

func _courses() -> void:
	var left := MenuStyle.panel(body, MenuStyle.PANEL, 14)
	left.get_parent().custom_minimum_size.x = 390
	left.get_parent().size_flags_horizontal = SIZE_SHRINK_BEGIN
	left.add_child(MenuStyle.label("CIRCUITI", 29, MenuStyle.MINT, true))
	circuit_buttons.clear()
	var grid := GridContainer.new() # due colonne: i pulsanti restano grandi anche con dieci piste
	grid.columns = 2
	grid.size_flags_vertical = SIZE_EXPAND_FILL
	left.add_child(grid)
	for i in Catalog.tracks.size():
		var e: Dictionary = Catalog.tracks[i]
		var b := MenuStyle.button(str(e.nome), _select_course.bind(i), false, 64)
		b.name = "Track%d" % i
		b.custom_minimum_size.x = 178
		b.add_theme_font_size_override("font_size", 20)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.size_flags_vertical = SIZE_EXPAND_FILL
		grid.add_child(b); circuit_buttons.append(b)
	var mid := MenuStyle.panel(body, Color("11283a"), 14)
	mid.get_parent().size_flags_stretch_ratio = 1.6
	scenic_title = MenuStyle.label("", 36, MenuStyle.WHITE, true)
	mid.add_child(scenic_title)
	var image := Control.new()
	image.clip_contents = true
	image.size_flags_vertical = SIZE_EXPAND_FILL
	image.custom_minimum_size.y = 250
	mid.add_child(image)
	scenic = MenuScenery.new()
	image.add_child(scenic); scenic.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	scenic_status = MenuStyle.label("Caricamento anteprima...", 22, MenuStyle.WHITE, false, true)
	scenic_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	scenic_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	image.add_child(scenic_status)
	scenic_status.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	scenic.preview_ready.connect(func() -> void: scenic_status.hide())
	var viewrow := HBoxContainer.new()
	viewrow.add_theme_constant_override("separation", 8)
	mid.add_child(viewrow)
	var prev := MenuStyle.button("‹", _sector.bind(-1), false, 49)
	var next := MenuStyle.button("›", _sector.bind(1), false, 49)
	prev.custom_minimum_size.x = 54; next.custom_minimum_size.x = 54
	viewrow.add_child(prev)
	scenic_name = MenuStyle.label("", 20, MenuStyle.WHITE, false, true)
	scenic_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	scenic_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	scenic_name.size_flags_horizontal = SIZE_EXPAND_FILL
	viewrow.add_child(scenic_name); viewrow.add_child(next)
	var sectors := HBoxContainer.new()
	mid.add_child(sectors)
	sector_buttons.clear()
	for i in 4:
		var b := MenuStyle.button("Scorcio " + str(i + 1), _set_sector.bind(i), false, 39)
		b.add_theme_font_size_override("font_size", 17)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		sectors.add_child(b); sector_buttons.append(b)
	var right := MenuStyle.panel(body, MenuStyle.PANEL, 14)
	right.get_parent().custom_minimum_size.x = 365
	right.get_parent().size_flags_stretch_ratio = 0.85
	right.add_child(MenuStyle.label("TRACCIATO", 29, MenuStyle.MINT, true))
	circuit = MenuCircuit.new()
	circuit.custom_minimum_size = Vector2(300, 120)
	circuit.size_flags_vertical = SIZE_EXPAND_FILL
	right.add_child(circuit)
	map_name = MenuStyle.label("", 25, MenuStyle.WHITE, true)
	right.add_child(map_name)
	map_info = MenuStyle.label("", 20, MenuStyle.WHITE, false, true)
	right.add_child(map_info)
	if not practice: _laps_row(right)
	map_surface = MenuStyle.label("", 19, MenuStyle.MUTED)
	right.add_child(map_surface)
	map_diff = MenuStyle.label("", 20, MenuStyle.ACCENT, false, true)
	right.add_child(map_diff)
	map_record = MenuStyle.label("", 20, MenuStyle.MINT, false, true)
	right.add_child(map_record)
	var times := MenuStyle.button("CLASSIFICA TEMPI", _open_board, false, 48)
	times.name = "Times"
	right.add_child(times)
	_update_course()

## Quanti giri fare: − numero +.
func _laps_row(v: Control) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	v.add_child(h)
	laps_less = MenuStyle.button("−", _change_laps.bind(-1), false, 56)
	laps_more = MenuStyle.button("+", _change_laps.bind(1), false, 56)
	laps_less.name = "LapsLess"; laps_more.name = "LapsMore"
	laps_text = MenuStyle.label("", 24, MenuStyle.WHITE, true)
	laps_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	laps_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	laps_text.size_flags_horizontal = SIZE_EXPAND_FILL
	laps_text.size_flags_vertical = SIZE_FILL
	for b: Button in [laps_less, laps_more]:
		b.custom_minimum_size.x = 72
		b.add_theme_font_size_override("font_size", 34)
	h.add_child(laps_less); h.add_child(laps_text); h.add_child(laps_more)

func _change_laps(delta: int) -> void:
	var e: Dictionary = Catalog.tracks[Settings.v.track]
	var n := clampi(RaceWorld.laps_for(e, int(Settings.v.laps)) + delta, 1, RaceWorld.MAX_LAPS)
	Settings.put("laps", 0 if n == int(e.laps) else n) # tornando al numero consigliato si segue di nuovo quello di ogni pista
	_show_laps()

func _show_laps() -> void:
	var e: Dictionary = Catalog.tracks[Settings.v.track]
	var n := RaceWorld.laps_for(e, int(Settings.v.laps))
	map_info.text = "%.2f km / giro" % (course_length / 1000.0) + ("" if practice else "  •  %.1f km di gara" % (course_length * n / 1000.0))
	if practice: return
	laps_text.text = "1 GIRO" if n == 1 else "%d GIRI" % n
	laps_less.disabled = n == 1
	laps_more.disabled = n == RaceWorld.MAX_LAPS

## La classifica che riguarda cio' che si sta per fare: in gara i cubi ci sono sempre.
func _open_board() -> void:
	board = RecordsView.open(self, int(Settings.v.track), str(Settings.v.cc), not practice or bool(Settings.v.train_cubes))

func _select_course(i: int) -> void:
	if i == int(Settings.v.track): return
	Settings.put("track", i)
	_update_course()

func _update_course() -> void:
	var i: int = Settings.v.track
	var e: Dictionary = Catalog.tracks[i]
	for j in circuit_buttons.size(): MenuStyle.select_button(circuit_buttons[j], i == j)
	var t := TrackPath.new(e)
	var lo := INF; var hi := -INF
	for p in t.main.pts:
		lo = minf(lo, p.y); hi = maxf(hi, p.y)
	circuit.set_course(t, TRACK_COLORS[i])
	map_name.text = str(e.tema)
	course_length = t.length
	_show_laps()
	map_surface.text = "Dislivello %.0f m  ·  %s" % [hi - lo, str(e.surface).capitalize()]
	map_diff.text = "Difficoltà  " + str(int(e.diff)) + "/5"
	var top := Records.best(e.id, str(Settings.v.cc), not practice or bool(Settings.v.train_cubes))
	map_record.text = "Record: nessuno" if top.is_empty() else "Record  %s  ·  %s" % [Race.clock(top.tempo), Records.kart_name(top.kart)]
	scenic_title.text = str(e.nome).to_upper()
	scenic_title.add_theme_color_override("font_color", TRACK_COLORS[i])
	sector = 0
	scenic_status.show()
	scenic.set_course(i)
	_set_sector(0)

func _sector(delta: int) -> void:
	_set_sector(posmod(sector + delta, 4))

func _set_sector(i: int) -> void:
	sector = i
	for j in sector_buttons.size(): MenuStyle.select_button(sector_buttons[j], j == i)
	var e: Dictionary = Catalog.tracks[Settings.v.track]
	var names: Array = districts[e.id].districts
	scenic_name.text = str(names[sector].name) + "  ·  " + str(sector + 1) + "/4"
	circuit.select_sector(sector)
	if scenic.course == int(Settings.v.track):
		scenic.look_sector(sector)

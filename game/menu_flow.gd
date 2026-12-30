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
var extra: HBoxContainer ## scelte che riguardano solo certe modalita'
var people_buttons: Array[Button] = [] ## da solo, con gli amici
var cup_buttons: Array[Button] = []
var map_record: Label
var web_mode := false
var menu_root: VBoxContainer
var body: HBoxContainer
var forward: Button
var mode_pick: Button ## dice la modalita' scelta e apre l'elenco
var modes_box: Control ## elenco delle modalita' aperto sopra il menu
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
	Settings.v.arena = clampi(int(Settings.v.arena), 0, Catalog.arenas.size() - 1)
	Settings.v.mode = Modes.by_id(str(Settings.v.mode)).id
	if local_multi and not Modes.by_id(Settings.v.mode).amici: Settings.v.mode = "gara"
	practice = Settings.v.mode == "allenamento"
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
	var arena := step == 3 and _in_arena()
	title.add_child(MenuStyle.label("SCEGLI L'ARENA" if arena else ("SCEGLI LA COPPA" if step == 3 and Settings.v.mode == "torneo" else HEADINGS[step]), 52, MenuStyle.WHITE, true))
	MenuStyle.spacer(title)
	var desc := MenuStyle.label("%d arene disponibili" % Catalog.arenas.size() if arena else SHORT_STEP[step], 22, MenuStyle.MUTED)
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
		nav_status.text = str(Modes.by_id(Settings.v.mode).nome) + ("  •  CON GLI AMICI" if local_multi else "") + "  •  " + str(Settings.v.cc) + " cc"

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
	elif Settings.v.mode == "eliminazione": summary.text = "È la prima mappa: a ogni taglio se ne aggiunge una a sorpresa."
	elif Settings.v.mode == "torneo": summary.text = "LE MIE: tocca quattro piste nell'ordine che vuoi. Se ne mancano, le scelgo io."
	elif Settings.v.mode == "sorpresa": summary.text = "La regola la scopri al semaforo."
	elif _in_arena(): summary.text = "Tutta l'arena è pista: gira dove vuoi, anche contromano."
	else: summary.text = "Quadrato: partenza  ·  Punti: scorci"
	foot.add_child(summary)
	summary.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	MenuStyle.spacer(foot)
	var cap: String = ["SCEGLI PILOTA  ›", "SCEGLI KART  ›", "SCEGLI CIRCUITO  ›", "ENTRA NELLA GARA  ›"][step]
	if step == 3 and local_multi: cap = "VAI ALLA STANZA  ›"
	elif step == 3 and practice: cap = "INIZIA A GIRARE  ›"
	elif step == 3 and Settings.v.mode in ["battaglia", "bomba"]: cap = "ENTRA NELL'ARENA  ›"
	elif step == 3 and Settings.v.mode == "torneo": cap = "INIZIA IL TORNEO  ›"
	forward = MenuStyle.button(cap, advance, true, 56)
	forward.name = "Next"
	forward.custom_minimum_size.x = 275
	foot.add_child(forward)

func advance() -> void:
	if step < 3: show_step(step + 1)
	elif local_multi and not web_mode: multi_selected.emit()
	else: solo.emit()

func previous() -> void:
	if has_node("Gamepad"): get_node("Gamepad").close()
	elif is_instance_valid(modes_box): close_modes()
	elif is_instance_valid(board) and not board.is_queued_for_deletion(): board.close()
	elif step > 0: show_step(step - 1)
	else: home.emit()

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and race_menu_active():
		if event.keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled() # prima: previous() puo' togliere il menu dalla scena
			previous()

## Il riquadro aperto sopra il menu, altrimenti il menu.
func pad_scope() -> Control:
	if has_node("Gamepad"): return get_node("Gamepad")
	if is_instance_valid(modes_box): return modes_box
	if is_instance_valid(board) and not board.is_queued_for_deletion(): return board
	return self

func race_menu_active() -> bool:
	return is_inside_tree() and visible and not is_queued_for_deletion()

## Primo passo: a sinistra che gara si fa, a destra come si guida, si vede e si sente.
func _configuration() -> void:
	var left := MenuStyle.panel(body, Color("11283a"), 18)
	left.get_parent().custom_minimum_size.x = 620
	left.add_theme_constant_override("separation", 7)
	left.add_child(MenuStyle.label("LA GARA", 30, MenuStyle.MINT, true))
	var people := HBoxContainer.new()
	people.add_theme_constant_override("separation", 8)
	left.add_child(people)
	people_buttons.clear()
	for i in 2:
		var b := MenuStyle.button(["DA SOLO", "CON GLI AMICI"][i], _choose_people.bind(i == 1), false, 52)
		b.name = ["ModeSolo", "ModeMulti"][i]
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.disabled = i == 1 and web_mode
		people.add_child(b)
		people_buttons.append(b)
	mode_pick = MenuStyle.button("", _open_modes, true, 84)
	mode_pick.name = "ModePick"
	mode_pick.add_theme_font_size_override("font_size", 23)
	left.add_child(mode_pick)
	extra = HBoxContainer.new()
	extra.name = "Extra"
	extra.custom_minimum_size.y = 48 # lo spazio resta: cambiando modalita' il resto non salta
	extra.add_theme_constant_override("separation", 8)
	left.add_child(extra)
	MenuStyle.spacer(left, false)
	left.add_child(MenuStyle.label("Cilindrata (cc)", 20, MenuStyle.MUTED, false, true))
	var sizes: Array = Catalog.phys.cc.keys()
	MenuStyle.choice(left, sizes, sizes.find(Settings.v.cc), func(i: int) -> void:
		Settings.put("cc", sizes[i])
		_status())
	left.add_child(MenuStyle.label("Difficoltà dei bot", 20, MenuStyle.MUTED, false, true))
	MenuStyle.choice(left, Catalog.phys.bot_levels.map(func(l: Dictionary) -> String: return l.nome), int(Settings.v.bot_level), func(i: int) -> void: Settings.put("bot_level", i))
	_choose_people(local_multi)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = SIZE_EXPAND_FILL
	right.size_flags_stretch_ratio = 1.18
	right.add_theme_constant_override("separation", 10)
	body.add_child(right)
	var drive := _section(right, "COMANDI")
	MenuStyle.choice(drive, ["Slider", "Due frecce", "Giroscopio"], 2 if Settings.v.gyro else int(Settings.v.steer_mode), func(i: int) -> void:
		Settings.put("gyro", i == 2)
		if i < 2: Settings.put("steer_mode", i))
	var helps := HBoxContainer.new()
	helps.add_theme_constant_override("separation", 8)
	drive.add_child(helps)
	MenuStyle.switch(helps, "Gas automatico", "auto_gas")
	MenuStyle.switch(helps, "Aiuto in curva", "assist")
	var pads := MenuStyle.button("Gamepad  ›", func() -> void: PadPanel.open(self), false, 48)
	pads.name = "PadOpen"
	pads.size_flags_horizontal = SIZE_EXPAND_FILL
	pads.add_theme_font_size_override("font_size", 20)
	helps.add_child(pads)
	var view := _section(right, "GRAFICA")
	var both := HBoxContainer.new()
	both.add_theme_constant_override("separation", 18)
	view.add_child(both)
	var a := _titled(both, "Qualità")
	MenuStyle.choice(a, ["Bassa", "Media", "Alta"], int(Settings.v.quality), func(i: int) -> void: Settings.put("quality", i))
	var rates := [30, 60, 120]
	var c := _titled(both, "Fotogrammi al secondo (FPS)")
	MenuStyle.choice(c, rates, maxi(rates.find(int(Settings.v.fps)), 0), func(i: int) -> void:
		Settings.put("fps", rates[i])
		Engine.max_fps = rates[i])
	MenuStyle.switch(view, "Classifica durante la gara", "standings")
	var sound := _section(right, "AUDIO")
	var vols := HBoxContainer.new()
	vols.add_theme_constant_override("separation", 24)
	sound.add_child(vols)
	MenuStyle.slider(vols, "Effetti e motore", "vol_fx")
	MenuStyle.slider(vols, "Musica", "vol_music")

func _section(v: Control, title: String) -> VBoxContainer:
	var box := MenuStyle.panel(v, MenuStyle.PANEL, 12)
	box.add_theme_constant_override("separation", 6)
	box.add_child(MenuStyle.label(title, 26, MenuStyle.MINT, true))
	return box

func _titled(h: Control, title: String) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 2)
	h.add_child(v)
	v.add_child(MenuStyle.label(title, 20, MenuStyle.MUTED, false, true))
	return v

## Tutte le modalita' in un riquadro sopra il menu: si tocca quella voluta e si torna.
func _open_modes() -> void:
	close_modes()
	modes_box = Control.new()
	modes_box.name = "Modes"
	add_child(modes_box)
	modes_box.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var veil := ColorRect.new()
	veil.color = Color(0.03, 0.05, 0.1, 0.8)
	modes_box.add_child(veil)
	veil.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var margin := MarginContainer.new()
	modes_box.add_child(margin)
	margin.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for q in ["left", "right"]: margin.add_theme_constant_override("margin_" + q, 90)
	for q in ["top", "bottom"]: margin.add_theme_constant_override("margin_" + q, 34)
	var v := MenuStyle.panel(margin, MenuStyle.BG, 22)
	var top := HBoxContainer.new()
	v.add_child(top)
	top.add_child(MenuStyle.label("MODALITÀ DI GARA", 42, MenuStyle.ACCENT, true))
	MenuStyle.spacer(top)
	var shut := MenuStyle.button("CHIUDI", close_modes, false, 52)
	shut.name = "ModesClose"
	shut.custom_minimum_size.x = 150
	top.add_child(shut)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.size_flags_vertical = SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	v.add_child(grid)
	for m in Modes.LIST:
		var off: bool = local_multi and not m.amici
		var here: bool = Settings.v.mode == m.id
		var b := MenuStyle.button("", func() -> void:
			_choose_mode(m.id)
			close_modes(), false, 120)
		b.name = "Mode_" + str(m.id)
		b.disabled = off
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.size_flags_vertical = SIZE_EXPAND_FILL
		MenuStyle.select_button(b, here)
		grid.add_child(b)
		var text := VBoxContainer.new()
		text.mouse_filter = MOUSE_FILTER_IGNORE
		text.alignment = BoxContainer.ALIGNMENT_CENTER
		text.add_theme_constant_override("separation", 2)
		b.add_child(text)
		text.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 14)
		text.add_child(MenuStyle.label(m.nome, 28, MenuStyle.BG if here else (MenuStyle.MUTED if off else MenuStyle.WHITE), true))
		var note := MenuStyle.label("Solo in singolo" if off else str(m.nota), 18, Color(MenuStyle.BG, 0.85) if here else MenuStyle.MUTED)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.add_child(note)

func close_modes() -> void:
	if is_instance_valid(modes_box):
		remove_child(modes_box)
		modes_box.queue_free()
	modes_box = null

func _choose_people(friends: bool) -> void:
	local_multi = friends and not web_mode
	for i in 2:
		MenuStyle.select_button(people_buttons[i], (i == 1) == local_multi)
	_choose_mode(str(Settings.v.mode) if not local_multi or Modes.by_id(Settings.v.mode).amici else "gara")

func _choose_mode(id: String) -> void:
	if Settings.v.mode != id:
		Settings.put("mode", id)
	practice = id == "allenamento"
	var m := Modes.by_id(id)
	mode_pick.text = "MODALITÀ DI GARA:  %s  ›\n%s" % [m.nome, m.sotto]
	for c in extra.get_children():
		extra.remove_child(c)
		c.queue_free()
	if practice:
		MenuStyle.switch(extra, "Cubi", "train_cubes")
		MenuStyle.switch(extra, "Fantasma del record", "ghost")
	elif id == "squadre":
		var teams := MenuStyle.choice(extra, Modes.TEAMS.map(func(t: String) -> String: return "SEI NEI " + t), int(Settings.v.team), func(t: int) -> void: Settings.put("team", t))
		for t in 2:
			teams[t].name = "Squadra%d" % t
	_status()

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
	var cup: bool = Settings.v.mode == "torneo"
	left.add_child(MenuStyle.label("COPPA" if cup else ("ARENE" if _in_arena() else "CIRCUITI"), 29, MenuStyle.MINT, true))
	circuit_buttons.clear()
	cup_buttons.clear()
	if cup and not _cup_tracks().is_empty() and not int(Settings.v.track) in _cup_tracks(): # si apre su una pista della coppa
		Settings.put("track", int(_cup_tracks()[0]))
	if cup:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		left.add_child(row)
		for i in Modes.CUPS.size() + 1:
			var b := MenuStyle.button(["SOLE", "LUNA", "FUOCO", "LE MIE"][i], _select_cup.bind(i), false, 48)
			b.name = "Cup%d" % i
			b.size_flags_horizontal = SIZE_EXPAND_FILL
			b.add_theme_font_size_override("font_size", 19)
			row.add_child(b); cup_buttons.append(b)
	var grid := GridContainer.new() # due colonne: i pulsanti restano grandi anche con dieci piste
	grid.columns = 1 if _in_arena() else 2
	grid.size_flags_vertical = SIZE_EXPAND_FILL
	left.add_child(grid)
	for i in _courses_list().size():
		var e: Dictionary = _courses_list()[i]
		var b := MenuStyle.button(str(e.nome), _select_course.bind(i), false, 56)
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
	if _has_laps(): _laps_row(right)
	map_surface = MenuStyle.label("", 19, MenuStyle.MUTED)
	right.add_child(map_surface)
	map_diff = MenuStyle.label("", 20, MenuStyle.ACCENT, false, true)
	right.add_child(map_diff)
	map_record = MenuStyle.label("", 20, MenuStyle.MINT, false, true)
	right.add_child(map_record)
	if not _in_arena() and Settings.v.mode != "tempo":
		var times := MenuStyle.button("CLASSIFICA TEMPI", _open_board, false, 48)
		times.name = "Times"
		right.add_child(times)
	_update_course()

func _in_arena() -> bool:
	return Modes.in_arena(Settings.v.mode)

func _courses_list() -> Array:
	return Catalog.arenas if _in_arena() else Catalog.tracks

func _course() -> int:
	return int(Settings.v.arena if _in_arena() else Settings.v.track)

func _has_laps() -> bool:
	return not practice and not _in_arena() and Settings.v.mode != "tempo"

func _select_cup(i: int) -> void:
	Settings.put("cup", i)
	if i < Modes.CUPS.size(): # si guarda subito la prima pista della coppa
		Settings.put("track", Catalog.tracks.find(Catalog.by_id(Catalog.tracks, Modes.CUPS[i].piste[0])))
	_update_course()

## Le piste del torneo scelto, nell'ordine in cui si corrono; vuoto nelle altre modalita'.
func _cup_tracks() -> Array:
	if Settings.v.mode != "torneo":
		return []
	if int(Settings.v.cup) >= Modes.CUPS.size():
		return Settings.v.picks
	return Modes.CUPS[int(Settings.v.cup)].piste.map(func(t: String) -> int: return Catalog.tracks.find(Catalog.by_id(Catalog.tracks, t)))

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
	var n := clampi(Modes.laps_of(Settings.v.mode, e, int(Settings.v.laps)) + delta, 1, RaceWorld.MAX_LAPS)
	Settings.put("laps", 0 if n == Modes.laps_of(Settings.v.mode, e, 0) else n) # tornando al numero consigliato si segue di nuovo quello di ogni pista
	_show_laps()

func _show_laps() -> void:
	var e: Dictionary = Catalog.tracks[Settings.v.track]
	var n := Modes.laps_of(Settings.v.mode, e, int(Settings.v.laps))
	if _in_arena():
		map_info.text = "%d cubi, nessun traguardo" % (_courses_list()[_course()].item_rows.size() * 4)
		return
	map_info.text = "%.2f km / giro" % (course_length / 1000.0) + ("" if not _has_laps() else "  •  %.1f km di gara" % (course_length * n / 1000.0))
	if not _has_laps(): return
	laps_text.text = "1 GIRO" if n == 1 else "%d GIRI" % n
	laps_less.disabled = n == 1
	laps_more.disabled = n == RaceWorld.MAX_LAPS

## La classifica che riguarda cio' che si sta per fare: in gara i cubi ci sono sempre.
func _open_board() -> void:
	board = RecordsView.open(self, int(Settings.v.track), str(Settings.v.cc), not practice or bool(Settings.v.train_cubes))

func _select_course(i: int) -> void:
	if Settings.v.mode == "torneo" and int(Settings.v.cup) >= Modes.CUPS.size():
		var mine: Array = Settings.v.picks.duplicate()
		if i in mine: mine.erase(i)
		elif mine.size() < Modes.LEGS: mine.append(i)
		Settings.put("picks", mine)
	elif i == _course(): return
	Settings.put("arena" if _in_arena() else "track", i)
	_update_course()

func _update_course() -> void:
	var i := _course()
	var e: Dictionary = _courses_list()[i]
	var cup := _cup_tracks()
	for j in cup_buttons.size(): MenuStyle.select_button(cup_buttons[j], int(Settings.v.cup) == j)
	for j in circuit_buttons.size():
		MenuStyle.select_button(circuit_buttons[j], (i == j) if Settings.v.mode != "torneo" else (j in cup))
		circuit_buttons[j].text = ("%d · " % (cup.find(j) + 1) if j in cup else "") + str(_courses_list()[j].nome)
	var tint: Color = Color(e.look.bordo) if _in_arena() else TRACK_COLORS[i]
	var t := TrackPath.new(e)
	var lo := INF; var hi := -INF
	for p in t.main.pts:
		lo = minf(lo, p.y); hi = maxf(hi, p.y)
	circuit.set_course(t, tint)
	map_name.text = str(e.tema)
	course_length = t.length
	_show_laps()
	if _in_arena():
		map_surface.text = "Fino a 8 kart"
		map_diff.text = "Durata massima 3 minuti" if Settings.v.mode == "battaglia" else "Una bomba dopo l'altra"
		map_record.text = ""
	else:
		map_surface.text = "Dislivello %.0f m  ·  %s" % [hi - lo, str(e.surface).capitalize()]
		map_diff.text = "Difficoltà  " + str(int(e.diff)) + "/5"
		var far: bool = Settings.v.mode == "tempo"
		var top := Records.farthest(e.id, str(Settings.v.cc)) if far else Records.best(e.id, str(Settings.v.cc), not practice or bool(Settings.v.train_cubes))
		map_record.text = "Record: nessuno" if top.is_empty() else "Record  %s  ·  %s" % ["%d m" % int(top.tempo) if far else Race.clock(top.tempo), Records.kart_name(top.kart)]
	scenic_title.text = str(e.nome).to_upper()
	scenic_title.add_theme_color_override("font_color", tint)
	sector = 0
	scenic_status.show()
	scenic.set_course(i, e)
	_set_sector(0)

func _sector(delta: int) -> void:
	_set_sector(posmod(sector + delta, 4))

func _set_sector(i: int) -> void:
	sector = i
	for j in sector_buttons.size(): MenuStyle.select_button(sector_buttons[j], j == i)
	var e: Dictionary = _courses_list()[_course()]
	var names: Array = districts[e.get("paesaggio", e.id)].districts
	scenic_name.text = str(names[sector].name) + "  ·  " + str(sector + 1) + "/4"
	circuit.select_sector(sector)
	if scenic.course == _course():
		scenic.look_sector(sector)

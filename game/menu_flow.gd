class_name MenuFlow
extends Control
## Menu principale in 4 passi (0 gara, 1 pilota, 2 kart, 3 circuito): i riquadri a sinistra, cio' che si e' scelto in grande a destra. Scrive le scelte in Settings; emette solo o multi_selected alla fine.

signal solo
signal multi_selected
signal home ## torna alla schermata iniziale
var step := 0
var start := 0 ## passo da cui si apre
var local_multi := false
var practice := false ## singolo: allenamento, senza rivali
var board: RecordsView ## classifica dei tempi aperta sopra il menu
var options: MenuOptions ## comandi, grafica e audio aperti sopra il menu
var backdrop: MenuBackdrop
var extra: HBoxContainer ## scelte che riguardano solo certe modalita'
var people_buttons: Array[Button] = [] ## da solo, con gli amici
var mode_buttons: Array[Button] = []
var mode_icon: ModeIcon
var mode_name: Label
var mode_note: Label
var cup_buttons: Array[Button] = []
var map_record: Label
var web_mode := false
var menu_root: VBoxContainer
var body: HBoxContainer
var forward: Button
var showroom: MenuShowroom
static var _spun := false ## ha gia' girato un modello: il suggerimento non serve piu'
var choice_buttons: Array[Button] = []
var detail_name: Label
var detail_sub: Label
var detail_hint: Label
var stat_row: GridContainer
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
var sector := 0
var districts: Dictionary = {}
const LABELS := ["Velocità", "Acceleraz.", "Sterzo", "Peso", "Miniturbo", "Trazione"]
const TRACK_COLORS: Array[Color] = [Color("ffc373"), Color("67d1ff"), Color("97e6a3"), Color("c2e9ff"), Color("ff8b57"), Color("ff6b78"), Color("f0915a"), Color("5fe8dc"), Color("b7dc7a"), Color("f2c230"), Color("ff7f78"), Color("8dffe0")]
const MODE_COLORS: Array[Color] = [Color("d8402c"), Color("7b3fc4"), Color("c47a12"), Color("c22d6b"), Color("2f62c9"), Color("1e9180"), Color("b8502a"), Color("5a59b8")] ## nell'ordine di Modes.LIST
const STEPS := ["GARA", "PILOTA", "KART", "CIRCUITO"]
const KEYS := ["velocita", "accelerazione", "maneggevolezza", "peso", "miniturbo", "trazione"]
const SHOW := 700.0 ## larghezza della parte destra
const PORTRAIT := "res://art/menu/ritratti/%s_%s.png" ## li disegna tools/render_ritratti.gd

func _ready() -> void:
	web_mode = OS.has_feature("web")
	theme = MenuStyle.theme()
	districts = JSON.parse_string(FileAccess.get_file_as_string("res://data/landscapes.json"))
	Settings.v.character = clampi(int(Settings.v.character), 0, Catalog.characters.size() - 1)
	Settings.v.kart = clampi(int(Settings.v.kart), 0, Catalog.karts.size() - 1)
	Settings.v.track = clampi(int(Settings.v.track), 0, Catalog.tracks.size() - 1)
	Settings.v.mode = Modes.by_id(str(Settings.v.mode)).id
	if local_multi and not Modes.by_id(Settings.v.mode).amici: Settings.v.mode = "gara"
	practice = Settings.v.mode == "allenamento"
	if not Catalog.phys.cc.has(Settings.v.cc): Settings.v.cc = "100"
	show_step(start)

func show_step(i: int) -> void:
	step = clampi(i, 0, 3)
	for n in get_children():
		if n != backdrop: # resta: cambia colore sfumando
			remove_child(n); n.queue_free()
	if not backdrop:
		backdrop = MenuBackdrop.new()
		backdrop.center = Vector2(0.75, 0.45)
		add_child(backdrop); backdrop.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	if step == 3: _panorama()
	var margin := MarginContainer.new()
	add_child(margin); margin.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for s in ["left", "right"]: margin.add_theme_constant_override("margin_" + s, 38)
	for s in ["top", "bottom"]: margin.add_theme_constant_override("margin_" + s, 18)
	menu_root = VBoxContainer.new()
	menu_root.add_theme_constant_override("separation", 12)
	margin.add_child(menu_root)
	_header()
	body = HBoxContainer.new()
	body.name = "Content"
	body.size_flags_vertical = SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 26)
	menu_root.add_child(body)
	match step:
		0: _modes()
		1, 2: _roster()
		3: _courses()
	_footer()

func _header() -> void:
	var h := HBoxContainer.new()
	h.custom_minimum_size.y = 46
	h.add_theme_constant_override("separation", 10)
	menu_root.add_child(h)
	for i in STEPS.size():
		var b := MenuStyle.button(STEPS[i], show_step.bind(i), false, 46)
		b.custom_minimum_size.x = 130
		b.disabled = i > step
		b.add_theme_font_size_override("font_size", 20)
		MenuStyle.select_tile(b, i == step)
		MenuStyle.ink(b, i == step)
		h.add_child(b)
	MenuStyle.spacer(h)
	nav_status = MenuStyle.label(" ", 20, MenuStyle.WHITE, false, true)
	nav_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(nav_status)
	_status()

func _status() -> void:
	if is_instance_valid(nav_status):
		nav_status.text = str(Modes.by_id(Settings.v.mode).nome) + ("  •  CON GLI AMICI" if local_multi else "") + "  •  " + str(Settings.v.cc) + " cc"

func _footer() -> void:
	var foot := HBoxContainer.new()
	foot.custom_minimum_size.y = 56
	foot.add_theme_constant_override("separation", 10)
	menu_root.add_child(foot)
	var back := _glass("‹   INDIETRO" if step > 0 else "‹   SCHERMATA INIZIALE", previous, 56)
	back.name = "Back"
	back.custom_minimum_size.x = 170
	foot.add_child(back)
	if step > 0: # al primo passo ci pensa il pulsante qui sopra
		var start_screen := _glass("‹‹  INIZIO", home.emit, 56)
		start_screen.name = "Home"
		start_screen.custom_minimum_size.x = 140
		foot.add_child(start_screen)
	else:
		var more := _glass("OPZIONI", _open_options, 56)
		more.name = "OptionsOpen"
		more.custom_minimum_size.x = 170
		foot.add_child(more)
	var summary := MenuStyle.label("", 20, MenuStyle.WHITE)
	if step == 0 and web_mode: summary.text = "PC: frecce · Spazio drift · X oggetto · Esc pausa"
	elif step == 1: summary.text = "Cambia solo l'aspetto: scegli chi ti piace."
	elif step == 2: summary.text = "Le prestazioni in gara dipendono solo dal kart."
	elif step == 3 and Settings.v.mode == "eliminazione": summary.text = "È la prima mappa: a ogni taglio se ne aggiunge una a sorpresa."
	elif step == 3 and Settings.v.mode == "granpremio": summary.text = "Prima %d giri di qualifica, poi la gara con i giri scelti qui." % QualyRules.LAPS
	elif step == 3 and Settings.v.mode == "torneo": summary.text = "LE MIE: tocca quattro piste in ordine. Se ne mancano, le scelgo io."
	elif step == 3 and Settings.v.mode == "sorpresa": summary.text = "La regola la scopri al semaforo."
	foot.add_child(summary)
	summary.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	MenuStyle.spacer(foot)
	var cap: String = ["SCEGLI PILOTA  ›", "SCEGLI KART  ›", "SCEGLI CIRCUITO  ›", "ENTRA NELLA GARA  ›"][step]
	if step == 3 and local_multi: cap = "VAI ALLA STANZA  ›"
	elif step == 3 and practice: cap = "INIZIA A GIRARE  ›"
	elif step == 3 and Settings.v.mode == "granpremio": cap = "VAI ALLA QUALIFICA  ›"
	elif step == 3 and Settings.v.mode == "torneo": cap = "INIZIA IL TORNEO  ›"
	forward = MenuStyle.button(cap, advance, true, 56)
	forward.name = "Next"
	forward.custom_minimum_size.x = 290
	foot.add_child(forward)

## Pulsante secondario: lascia vedere lo sfondo.
func _glass(s: String, action: Callable, height := 48) -> Button:
	var b := MenuStyle.button(s, action, false, height)
	MenuStyle.select_tile(b, false)
	return b

func advance() -> void:
	if step < 3: show_step(step + 1)
	elif local_multi and not web_mode: multi_selected.emit()
	else: solo.emit()

func previous() -> void:
	if has_node("Gamepad"): get_node("Gamepad").close()
	elif has_node("Hud"): get_node("Hud").back()
	elif is_instance_valid(options): close_options()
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
	if has_node("Hud"): return get_node("Hud").pad_scope()
	if is_instance_valid(options): return options
	if is_instance_valid(board) and not board.is_queued_for_deletion(): return board
	return self

func race_menu_active() -> bool:
	return is_inside_tree() and visible and not is_queued_for_deletion()

func _open_options() -> void:
	close_options()
	options = MenuOptions.new()
	options.name = "Options"
	options.gamepad.connect(func() -> void: PadPanel.open(self))
	options.hud.connect(func() -> void: HudPanel.open(self))
	options.closed.connect(close_options)
	add_child(options)
	options.set_anchors_and_offsets_preset(PRESET_FULL_RECT)

func close_options() -> void:
	if is_instance_valid(options):
		remove_child(options)
		options.queue_free()
	options = null

## Le due meta' di ogni passo: a sinistra i riquadri, a destra lo spettacolo.
func _halves() -> Array[VBoxContainer]:
	var out: Array[VBoxContainer] = []
	for i in 2:
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 10)
		if i == 0: v.size_flags_horizontal = SIZE_EXPAND_FILL
		else: v.custom_minimum_size.x = SHOW
		body.add_child(v)
		out.append(v)
	return out

func _grid(parent: Control, columns: int) -> GridContainer:
	var g := GridContainer.new()
	g.columns = columns
	g.size_flags_vertical = SIZE_EXPAND_FILL
	g.add_theme_constant_override("h_separation", 9); g.add_theme_constant_override("v_separation", 9)
	parent.add_child(g)
	return g

## Riquadro con una figura e il nome sotto. Se la figura e' un disegno a un colore cambia tinta con la scritta.
func _tile(parent: Control, id: String, title: String, picture: Control, one_color: bool, action: Callable) -> Button:
	var b := MenuStyle.tile(action)
	b.name = id
	parent.add_child(b)
	picture.mouse_filter = MOUSE_FILTER_IGNORE
	b.add_child(picture)
	picture.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	picture.offset_left = 8; picture.offset_right = -8; picture.offset_top = 10 if one_color else 3; picture.offset_bottom = -36 if one_color else -27
	var l := MenuStyle.label(title, 21, Color.WHITE, true)
	l.name = "Nome"
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.clip_text = true
	b.add_child(l)
	l.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	l.offset_left = 4; l.offset_right = -4; l.offset_top = -31; l.offset_bottom = -3
	b.set_meta("testi", [l, picture] if one_color else [l])
	return b

## Primo passo: che gara si fa.
func _modes() -> void:
	var half := _halves()
	var left := half[0]
	var people := HBoxContainer.new()
	people.add_theme_constant_override("separation", 9)
	left.add_child(people)
	people_buttons.clear()
	for i in 2:
		var b := MenuStyle.button(["DA SOLO", "CON GLI AMICI"][i], _choose_people.bind(i == 1), false, 54)
		b.name = ["ModeSolo", "ModeMulti"][i]
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.disabled = i == 1 and web_mode
		people.add_child(b)
		people_buttons.append(b)
	var grid := _grid(left, 4)
	grid.name = "Modes"
	mode_buttons.clear()
	for m in Modes.LIST:
		mode_buttons.append(_tile(grid, "Mode_" + str(m.id), m.nome, ModeIcon.new(m.id), true, _choose_mode.bind(str(m.id))))
	var rules := HBoxContainer.new()
	rules.add_theme_constant_override("separation", 26)
	left.add_child(rules)
	var sizes: Array = Catalog.phys.cc.keys()
	MenuStyle.choice(MenuStyle.titled(rules, "Cilindrata (cc)"), sizes, sizes.find(Settings.v.cc), func(i: int) -> void:
		Settings.put("cc", sizes[i])
		_status())
	MenuStyle.choice(MenuStyle.titled(rules, "Difficoltà dei bot"), Catalog.phys.bot_levels.map(func(l: Dictionary) -> String: return l.nome), int(Settings.v.bot_level), func(i: int) -> void: Settings.put("bot_level", i))
	var right := half[1]
	mode_icon = ModeIcon.new()
	mode_icon.size_flags_vertical = SIZE_EXPAND_FILL
	right.add_child(mode_icon)
	mode_name = MenuStyle.label("", 110, MenuStyle.WHITE, true)
	mode_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	right.add_child(mode_name)
	mode_note = MenuStyle.label("", 24, MenuStyle.WHITE)
	mode_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mode_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mode_note.custom_minimum_size.y = 76 # due righe sempre: cambiando modalita' il resto non salta
	right.add_child(mode_note)
	extra = HBoxContainer.new()
	extra.name = "Extra"
	extra.custom_minimum_size.y = 50
	extra.add_theme_constant_override("separation", 8)
	right.add_child(extra)
	_choose_people(local_multi)

func _choose_people(friends: bool) -> void:
	local_multi = friends and not web_mode
	for i in 2:
		MenuStyle.select_tile(people_buttons[i], (i == 1) == local_multi)
		MenuStyle.ink(people_buttons[i], (i == 1) == local_multi)
	_choose_mode(str(Settings.v.mode) if not local_multi or Modes.by_id(Settings.v.mode).amici else "gara")

func _choose_mode(id: String) -> void:
	if Settings.v.mode != id:
		Settings.put("mode", id)
	practice = id == "allenamento"
	for i in mode_buttons.size():
		var q: Dictionary = Modes.LIST[i]
		var off: bool = local_multi and not q.amici
		mode_buttons[i].disabled = off
		mode_buttons[i].modulate.a = 0.45 if off else 1.0
		(mode_buttons[i].get_node("Nome") as Label).text = "SOLO IN SINGOLO" if off else str(q.nome)
		MenuStyle.select_tile(mode_buttons[i], q.id == id)
		if q.id == id: backdrop.go_to(MODE_COLORS[i])
	var m := Modes.by_id(id)
	mode_icon.id = id
	mode_icon.queue_redraw()
	MenuStyle.fit(mode_name, m.nome, SHOW, 110)
	mode_note.text = m.nota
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

## Secondo e terzo passo: venti ritratti a sinistra; a destra il pilota da solo, oppure il kart con dentro il pilota scelto.
func _roster() -> void:
	var half := _halves()
	var list: Array = Catalog.characters if step == 1 else Catalog.karts
	var grid := _grid(half[0], 5)
	choice_buttons.clear()
	for i in list.size():
		var face := TextureRect.new()
		face.texture = load(PORTRAIT % ["p" if step == 1 else "k", list[i].id])
		face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		choice_buttons.append(_tile(grid, "Choice%d" % i, str(list[i].nome), face, false, _select_roster.bind(i)))
	var right := half[1]
	var stage := Control.new()
	stage.size_flags_vertical = SIZE_EXPAND_FILL
	stage.mouse_filter = MOUSE_FILTER_IGNORE
	right.add_child(stage)
	detail_name = MenuStyle.label("", 150, MenuStyle.WHITE, true) # dietro: il personaggio ci sta davanti
	detail_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stage.add_child(detail_name)
	detail_name.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
	detail_name.offset_top = 6
	showroom = MenuShowroom.new()
	stage.add_child(showroom)
	showroom.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	showroom.offset_top = 96
	if not _spun: # finche' non ci ha provato una volta
		var tip := MenuStyle.label("‹  Trascina per girarlo  ›", 17, MenuStyle.WHITE)
		tip.name = "Gira"
		tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tip.mouse_filter = MOUSE_FILTER_IGNORE
		stage.add_child(tip)
		tip.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
		tip.offset_top = -24; tip.offset_bottom = 0
		showroom.turned.connect(func() -> void:
			_spun = true
			tip.hide())
	detail_sub = MenuStyle.label("", 20, MenuStyle.WHITE, false, true)
	detail_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stage.add_child(detail_sub)
	detail_sub.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
	detail_sub.offset_top = -8
	stat_row = GridContainer.new()
	stat_row.columns = 3
	stat_row.add_theme_constant_override("h_separation", 22)
	if step == 2: right.add_child(stat_row) # i piloti sono solo aspetto: niente numeri
	else: stage.add_child(stat_row)
	var arrows := HBoxContainer.new()
	arrows.add_theme_constant_override("separation", 10)
	right.add_child(arrows)
	arrows.add_child(_glass("‹   PRECEDENTE", _cycle.bind(-1)))
	detail_hint = MenuStyle.label("", 18, MenuStyle.WHITE)
	detail_hint.size_flags_horizontal = SIZE_EXPAND_FILL
	detail_hint.size_flags_vertical = SIZE_FILL
	detail_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	detail_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	detail_hint.clip_text = true
	arrows.add_child(detail_hint)
	arrows.add_child(_glass("SUCCESSIVO   ›", _cycle.bind(1)))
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
	for j in choice_buttons.size(): MenuStyle.select_tile(choice_buttons[j], i == j)
	var tint := MenuStyle.tint(e.colori)
	backdrop.go_to(tint)
	MenuStyle.fit(detail_name, str(e.nome).to_upper(), SHOW, 150)
	detail_sub.text = "%s  ·  %d / %d" % ["Pilota" if step == 1 else str(e.categoria).capitalize(), i + 1, list.size()]
	detail_hint.text = str(e.tratto).left(1).to_upper() + str(e.tratto).substr(1) if step == 1 else "Alla guida: " + str(Catalog.characters[Settings.v.character].nome)
	showroom.show_model(step, tint)
	for n in stat_row.get_children():
		stat_row.remove_child(n); n.queue_free()
	for j in KEYS.size() if step == 2 else 0:
		var v := VBoxContainer.new()
		v.size_flags_horizontal = SIZE_EXPAND_FILL
		v.add_theme_constant_override("separation", 0)
		stat_row.add_child(v)
		var value := int(e.stats[KEYS[j]])
		v.add_child(MenuStyle.label("%s  %d" % [LABELS[j], value], 18, MenuStyle.WHITE, false, true))
		var bar := ProgressBar.new()
		bar.max_value = 10; bar.value = value; bar.show_percentage = false; bar.custom_minimum_size.y = 8
		v.add_child(bar)

## Ultimo passo, sotto a tutto: la pista vera a schermo intero, scurita dove ci sono le scritte.
func _panorama() -> void:
	scenic = MenuScenery.new()
	add_child(scenic); scenic.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	scenic.hide() # finche' non e' pronta si vede il colore della pista
	for side in 3: # a sinistra i riquadri, sopra e sotto le scritte
		var g := Gradient.new()
		g.set_color(0, Color(MenuStyle.BG, 0.88 if side == 0 else 0.7)); g.set_color(1, Color(MenuStyle.BG, 0.0))
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill_from = [Vector2(0.3, 0), Vector2(0, 1), Vector2(0, 0)][side]
		t.fill_to = [Vector2(1, 0), Vector2(0, 0), Vector2(0, 1)][side]
		var veil := TextureRect.new()
		veil.texture = t
		veil.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		veil.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(veil)
		veil.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		if side == 0: veil.anchor_right = 0.68
		elif side == 1: veil.anchor_top = 0.5
		else: veil.anchor_bottom = 0.4

func _courses() -> void:
	var half := _halves()
	var left := half[0]
	var cup: bool = Settings.v.mode == "torneo"
	cup_buttons.clear()
	if cup and not _cup_tracks().is_empty() and not int(Settings.v.track) in _cup_tracks(): # si apre su una pista della coppa
		Settings.put("track", int(_cup_tracks()[0]))
	if cup:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 9)
		left.add_child(row)
		for i in Modes.CUPS.size() + 1:
			var b := MenuStyle.button(["COPPA DEL SOLE", "COPPA DELLA LUNA", "COPPA DEL FUOCO", "LE MIE"][i], _select_cup.bind(i), false, 50)
			b.name = "Cup%d" % i
			b.size_flags_horizontal = SIZE_EXPAND_FILL
			b.add_theme_font_size_override("font_size", 17)
			row.add_child(b); cup_buttons.append(b)
	var grid := _grid(left, 4)
	circuit_buttons.clear()
	for i in Catalog.tracks.size():
		var e: Dictionary = Catalog.tracks[i]
		circuit_buttons.append(_tile(grid, "Track%d" % i, str(e.nome), TrackIcon.new(e), true, _select_course.bind(i)))
	var right := half[1]
	scenic_title = MenuStyle.label("", 100, MenuStyle.WHITE, true)
	scenic_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right.add_child(scenic_title)
	map_name = MenuStyle.label("", 23, MenuStyle.WHITE, false, true)
	map_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right.add_child(map_name)
	scenic_status = MenuStyle.label("Caricamento...", 22, MenuStyle.WHITE, false, true)
	scenic_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	scenic_status.size_flags_vertical = SIZE_EXPAND_FILL
	right.add_child(scenic_status)
	scenic.preview_ready.connect(func() -> void:
		scenic.show()
		scenic_status.text = "")
	var low := HBoxContainer.new()
	low.add_theme_constant_override("separation", 18)
	right.add_child(low)
	circuit = MenuCircuit.new()
	circuit.custom_minimum_size = Vector2(270, 200)
	low.add_child(circuit)
	var facts := VBoxContainer.new()
	facts.size_flags_horizontal = SIZE_EXPAND_FILL
	facts.alignment = BoxContainer.ALIGNMENT_END
	facts.add_theme_constant_override("separation", 7)
	low.add_child(facts)
	map_info = MenuStyle.label("", 20, MenuStyle.WHITE, false, true)
	facts.add_child(map_info)
	map_record = MenuStyle.label("", 20, MenuStyle.WHITE)
	facts.add_child(map_record)
	if _has_laps(): _laps_row(facts)
	var last := HBoxContainer.new()
	last.add_theme_constant_override("separation", 8)
	facts.add_child(last)
	if Settings.v.mode != "tempo":
		var times := _glass("TEMPI", _open_board)
		times.name = "Times"
		last.add_child(times)
	last.add_child(_glass("‹", _sector.bind(-1)))
	scenic_name = MenuStyle.label("", 18, MenuStyle.WHITE)
	scenic_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	scenic_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	scenic_name.size_flags_horizontal = SIZE_EXPAND_FILL
	scenic_name.size_flags_vertical = SIZE_FILL
	scenic_name.clip_text = true
	last.add_child(scenic_name)
	last.add_child(_glass("›", _sector.bind(1)))
	for b: Button in [last.get_child(-1), last.get_child(-3)]: b.custom_minimum_size.x = 54
	_update_course()

func _has_laps() -> bool:
	return not practice and Settings.v.mode != "tempo"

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
	laps_less = _glass("−", _change_laps.bind(-1), 54)
	laps_more = _glass("+", _change_laps.bind(1), 54)
	laps_less.name = "LapsLess"; laps_more.name = "LapsMore"
	laps_text = MenuStyle.label("", 28, MenuStyle.WHITE, true)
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
	map_info.text = "%.2f km a giro" % (course_length / 1000.0) + ("" if not _has_laps() else "  •  %.1f km di gara" % (course_length * n / 1000.0))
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
	elif i == int(Settings.v.track): return
	Settings.put("track", i)
	_update_course()

func _update_course() -> void:
	var i := int(Settings.v.track)
	var e: Dictionary = Catalog.tracks[i]
	var cup := _cup_tracks()
	for j in cup_buttons.size(): MenuStyle.select_button(cup_buttons[j], int(Settings.v.cup) == j)
	for j in circuit_buttons.size():
		MenuStyle.select_tile(circuit_buttons[j], (i == j) if Settings.v.mode != "torneo" else (j in cup))
		(circuit_buttons[j].get_node("Nome") as Label).text = ("%d · " % (cup.find(j) + 1) if j in cup else "") + str(Catalog.tracks[j].nome)
	backdrop.go_to(MenuStyle.tint([TRACK_COLORS[i]]))
	var t := TrackPath.new(e)
	circuit.set_course(t, TRACK_COLORS[i])
	map_name.text = "%s  ·  difficoltà %d/5" % [e.tema, int(e.diff)]
	course_length = t.length
	_show_laps()
	var far: bool = Settings.v.mode == "tempo"
	var top := Records.farthest(e.id, str(Settings.v.cc)) if far else Records.best(e.id, str(Settings.v.cc), not practice or bool(Settings.v.train_cubes))
	map_record.text = "Record: nessuno" if top.is_empty() else "Record  %s  ·  %s" % ["%d m" % int(top.tempo) if far else Race.clock(top.tempo), Records.kart_name(top.kart)]
	MenuStyle.fit(scenic_title, str(e.nome).to_upper(), SHOW, 100)
	scenic_status.text = "Caricamento..."
	scenic.set_course(i, e)
	_set_sector(0)

func _sector(delta: int) -> void:
	_set_sector(posmod(sector + delta, 4))

func _set_sector(i: int) -> void:
	sector = i
	var e: Dictionary = Catalog.tracks[int(Settings.v.track)]
	var names: Array = districts[e.get("paesaggio", e.id)].districts
	scenic_name.text = str(names[sector].name)
	circuit.select_sector(sector)
	if scenic.course == int(Settings.v.track):
		scenic.look_sector(sector)

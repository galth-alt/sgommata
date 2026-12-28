class_name RecordsView
extends Control
## Classifica dei tempi: a sinistra le piste con il loro record, a destra i migliori giri con pilota e kart. Si apre sopra i menu e i risultati.

signal closed

var track := 0
var cc := "100"
var cubes := false
var body: HBoxContainer

static func open(parent: Control, at: int, cc_: String, cubes_: bool) -> RecordsView:
	var v := RecordsView.new()
	v.track = at
	v.cc = cc_
	v.cubes = cubes_
	v.name = "Tempi"
	parent.add_child(v)
	v.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	return v

func close() -> void:
	closed.emit()
	queue_free()

func _ready() -> void:
	theme = MenuStyle.theme()
	mouse_filter = MOUSE_FILTER_STOP # cio' che sta sotto non riceve tocchi
	var bg := MenuBackdrop.new()
	add_child(bg)
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var margin := MarginContainer.new()
	add_child(margin)
	margin.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for s in ["left", "right"]: margin.add_theme_constant_override("margin_" + s, 38)
	for s in ["top", "bottom"]: margin.add_theme_constant_override("margin_" + s, 18)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	margin.add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	v.add_child(head)
	var back := MenuStyle.button("‹   INDIETRO", close, false, 54)
	back.name = "TempiIndietro"
	back.custom_minimum_size.x = 170
	head.add_child(back)
	head.add_child(MenuStyle.label("CLASSIFICA TEMPI", 42, MenuStyle.ACCENT, true))
	MenuStyle.spacer(head)
	var note := MenuStyle.label("Miglior giro su questo telefono", 20, MenuStyle.MUTED)
	note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	head.add_child(note)
	body = HBoxContainer.new()
	body.size_flags_vertical = SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	v.add_child(body)
	_fill()

func _fill() -> void:
	for c in body.get_children():
		body.remove_child(c)
		c.queue_free()
	var left := MenuStyle.panel(body, MenuStyle.PANEL, 12)
	left.get_parent().size_flags_stretch_ratio = 0.85
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_vertical = SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 7)
	grid.add_theme_constant_override("v_separation", 7)
	left.add_child(grid)
	for i in Catalog.tracks.size():
		var e: Dictionary = Catalog.tracks[i]
		var top := Records.best(e.id, cc, cubes)
		var b := MenuStyle.button("%s\n%s" % [e.nome, "—" if top.is_empty() else "%s  ·  %s" % [Race.clock(top.tempo), Records.kart_name(top.kart)]], _pick.bind(i), false, 70)
		b.name = "Tempo%d" % i
		b.add_theme_font_size_override("font_size", 19)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.size_flags_vertical = SIZE_EXPAND_FILL
		b.clip_text = true
		MenuStyle.select_button(b, i == track)
		grid.add_child(b)
	var right := MenuStyle.panel(body, Color("11283a"), 14)
	right.add_theme_constant_override("separation", 7)
	var filters := HBoxContainer.new()
	filters.add_theme_constant_override("separation", 6)
	right.add_child(filters)
	for k: String in Catalog.phys.cc:
		var b := MenuStyle.button(k, _set_cc.bind(k), false, 46)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 20)
		MenuStyle.select_button(b, k == cc)
		filters.add_child(b)
	var c := MenuStyle.button("CON CUBI" if cubes else "SENZA CUBI", _set_cubes, false, 46)
	c.name = "TempiCubi"
	c.custom_minimum_size.x = 160
	c.add_theme_font_size_override("font_size", 20)
	filters.add_child(c)
	right.add_child(MenuStyle.label("%s  ·  %s cc" % [str(Catalog.tracks[track].nome).to_upper(), cc], 30, MenuStyle.MINT, true))
	var l := Records.list(Catalog.tracks[track].id, cc, cubes)
	if l.is_empty():
		MenuStyle.spacer(right, false)
		var empty := MenuStyle.label("Nessun tempo ancora.\nFai un giro in ALLENAMENTO%s." % (" con i cubi, o una gara singola" if cubes else " senza cubi"), 24, MenuStyle.MUTED)
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		right.add_child(empty)
		MenuStyle.spacer(right, false)
		return
	for i in l.size():
		var e: Dictionary = l[i]
		var gap := "" if i == 0 else "+%.2f" % (e.tempo - l[0].tempo)
		right.add_child(ResultsView.line(i + 1, Records.kart_name(e.kart), Records.driver_name(e.pilota), _color(e.pilota), gap, Race.clock(e.tempo), i == 0, 42))

static func _color(driver: String) -> Color:
	var ch := Catalog.by_id(Catalog.characters, driver)
	return Color(ch.colori[0]) if not ch.is_empty() else MenuStyle.LINE

func _pick(i: int) -> void:
	track = i
	_fill()

func _set_cc(k: String) -> void:
	cc = k
	_fill()

func _set_cubes() -> void:
	cubes = not cubes
	_fill()

class_name LiveTable
extends Control
## Classifica da guardare a gara in corso, per chi e' stato eliminato: chi corre ancora, aggiornata ogni secondo, e sotto chi e' fuori.

signal closed
signal leave
var race: Race
var rows := VBoxContainer.new()
var _t := 0.0

func setup(r: Race) -> void:
	race = r
	name = "Classifica"
	theme = MenuStyle.theme()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var veil := ColorRect.new()
	veil.color = Color(0.03, 0.05, 0.1, 0.5)
	add_child(veil)
	veil.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", MenuStyle.flat(Color(MenuStyle.BG, 0.94), MenuStyle.LINE, 1, 16, 16))
	add_child(p)
	p.set_anchors_preset(PRESET_FULL_RECT)
	p.anchor_left = 0.5; p.anchor_right = 0.5
	p.offset_left = -430; p.offset_right = 430; p.offset_top = 22; p.offset_bottom = -22
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	p.add_child(v)
	v.add_child(MenuStyle.label("CLASSIFICA", 34, MenuStyle.MINT, true))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	rows.size_flags_horizontal = SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 5)
	scroll.add_child(rows)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 12)
	v.add_child(foot)
	for q: Array in [["ESCI", leave.emit, "ClassificaEsci", false], ["TORNA ALLA GARA", closed.emit, "ClassificaChiudi", true]]:
		var b := MenuStyle.button(q[0], q[1], q[3], 62)
		b.name = q[2]
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		foot.add_child(b)
	_fill()

func _process(dt: float) -> void:
	_t += dt
	if _t > 1.0:
		_t = 0.0
		_fill()

func _fill() -> void:
	for c in rows.get_children():
		rows.remove_child(c)
		c.queue_free()
	var w := race.world
	for p in w.order.size():
		var k := w.karts[w.order[p]]
		_row(p + 1, race.grid_info[w.order[p]], "arrivato" if k.finish_time >= 0.0 else "giro %d" % clampi(k.lap + 1, 1, w.laps()))
	var out: Array = race.info.serie.fuori
	if not out.is_empty():
		rows.add_child(MenuStyle.label("ELIMINATI", 22, Color("ff6a5c"), true))
	for i in out.size():
		_row(race.expected() + i + 1, out[i], "")

func _row(place: int, g: Dictionary, state: String) -> void:
	var own: bool = race.relay != null and str(g.uid) != "" and g.uid == race.relay.uid
	var who := ("TU" if race.net == null else str(g.nome) + "  (tu)") if own else str(g.nome)
	rows.add_child(ResultsView.line(place, who, Catalog.karts[g.kart].nome, Color(Catalog.characters[g.character].colori[0]), "", state, own, 46))

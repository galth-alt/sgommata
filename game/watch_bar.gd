class_name WatchBar
extends Control
## Per chi e' fuori e guarda gli altri: chi si sta seguendo, pulsante per cambiare kart e per uscire.

signal change
signal leave
signal standings
var board: Button ## classifica: solo dove la gara continua per un pezzo (Eliminazione)
var who := Label.new()
var out: Button

func _ready() -> void:
	theme = MenuStyle.theme()
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	add_child(h)
	h.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	h.offset_left = 40; h.offset_right = -40; h.offset_top = -92; h.offset_bottom = -26
	out = MenuStyle.button("ESCI", leave.emit, false, 64)
	out.name = "GuardaEsci"
	out.custom_minimum_size.x = 230
	h.add_child(out)
	board = MenuStyle.button("CLASSIFICA", standings.emit, false, 64)
	board.name = "GuardaClassifica"
	board.custom_minimum_size.x = 230
	board.hide()
	h.add_child(board)
	who.size_flags_horizontal = SIZE_EXPAND_FILL
	who.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	who.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	who.add_theme_font_size_override("font_size", 28)
	who.add_theme_constant_override("outline_size", 10)
	who.add_theme_color_override("font_outline_color", Color("0b1430"))
	h.add_child(who)
	var next := MenuStyle.button("CAMBIA KART  ›", change.emit, true, 64)
	next.name = "GuardaCambia"
	next.custom_minimum_size.x = 230
	h.add_child(next)

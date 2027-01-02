class_name HudPiece
extends Control
## Un elemento dell'HUD: sta dove dice HudLayout, grande e trasparente quanto si e' scelto, e si ridisegna solo quando cambia cio' che mostra.

var id := ""
var style := ""
var data: Variant ## cosa mostrare; null = niente. Le forme sono in HudSkin.sample
var track := PackedVector2Array() ## solo minimappa: il disegno della pista, che non cambia mai
var bridges: Array[PackedVector2Array] = []
var _dots: Control ## solo minimappa: i kart, su un foglio a parte perche' si muovono sempre

func _init(what: String) -> void:
	id = what
	name = "Hud_" + what
	mouse_filter = MOUSE_FILTER_IGNORE
	if id == "mappa":
		_dots = Control.new()
		_dots.mouse_filter = MOUSE_FILTER_IGNORE
		_dots.draw.connect(func() -> void: HudSkin.dots(_dots, style, self))
		add_child(_dots)

func arrange(st: String, area: Vector2, e: Array) -> void:
	var p := HudLayout.place(st, id, area, e)
	style = st
	size = p[1]
	pivot_offset = size * 0.5
	scale = Vector2.ONE * p[2]
	position = p[0] - size * 0.5
	modulate.a = p[3]
	_redraw(true)

func feed(x: Variant) -> void:
	visible = x != null
	if x == null or (data != null and x == data):
		return
	var first := data == null
	data = x
	_redraw(first)

func _redraw(all: bool) -> void:
	if all or _dots == null: queue_redraw()
	if _dots: _dots.queue_redraw()

## Lo spazio che occupa davvero, ingrandimento compreso.
func bounds() -> Rect2:
	return Rect2(position + size * 0.5 * (Vector2.ONE - scale), size * scale)

func _draw() -> void:
	if style != "" and data != null:
		HudSkin.draw(self, style, id, size, data)

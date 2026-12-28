class_name FinishBanner
extends Control
## Il momento dell'arrivo: una fascia che attraversa lo schermo con posizione e tempo, mentre la telecamera gira attorno al kart.

var place := 1
var time := 0.0
var wait := false ## in multiplayer si aspettano gli altri
var title := "" ## al posto di TRAGUARDO!, senza posizione
var value := "" ## al posto del tempo
var _t := 0.0

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)

func _process(dt: float) -> void:
	_t += dt
	queue_redraw()

func _draw() -> void:
	var go := 1.0 - pow(1.0 - clampf(_t / 0.35, 0.0, 1.0), 3.0)
	var w := size.x
	var y := size.y * 0.8
	var color := Podium.METAL[place - 1] if place <= 3 else MenuStyle.MINT
	draw_rect(Rect2(0, y - 62, w * go, 124), Color(0.04, 0.07, 0.13, 0.88))
	draw_rect(Rect2(0, y - 70, w * go, 8), color)
	draw_rect(Rect2(0, y + 62, w * go, 8), color)
	if _t < 0.2:
		return
	var a := clampf((_t - 0.2) / 0.25, 0.0, 1.0)
	var slide := (1.0 - a) * 70.0
	var head := MenuStyle.HEAD
	var mid := w * 0.5
	if title == "":
		draw_string(head, Vector2(mid - 420 - slide, y + 32), "%d°" % place, HORIZONTAL_ALIGNMENT_RIGHT, 190, 84, Color(color, a))
	draw_string(head, Vector2(mid - 205 - slide, y + 4), title if title != "" else ("VITTORIA!" if place == 1 else "TRAGUARDO!"), HORIZONTAL_ALIGNMENT_LEFT, -1, 52, Color(MenuStyle.WHITE, a))
	draw_string(MenuStyle.BOLD, Vector2(mid - 203 - slide, y + 40), "Aspetto gli altri piloti..." if wait else "Fra un attimo la classifica", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(MenuStyle.MUTED, a))
	draw_string(head, Vector2(mid + 180 + slide, y + 20), value if value != "" else Race.clock(time), HORIZONTAL_ALIGNMENT_LEFT, -1, 52, Color(MenuStyle.WHITE, a))

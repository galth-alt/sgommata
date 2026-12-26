class_name MenuBackdrop
extends Control
## Sfondo disegnato dei menu.

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), MenuStyle.BG)
	var w := size.x; var h := size.y
	draw_colored_polygon(PackedVector2Array([Vector2(w * 0.5, 0), Vector2(w, 0), Vector2(w, h), Vector2(w * 0.22, h)]), Color("101d2d"))
	draw_colored_polygon(PackedVector2Array([Vector2(w * 0.89, 0), Vector2(w, 0), Vector2(w, h * 0.42), Vector2(w * 0.7, h)]), Color("162b3b"))
	for i in 8:
		var x := w * 0.8 + float(i) * 24.0
		draw_line(Vector2(x, 0), Vector2(x - h * 0.5, h), Color(0.34, 0.64, 0.7, 0.055), 2.0, true)
	draw_rect(Rect2(0, 0, w, 5), MenuStyle.ACCENT)
	draw_rect(Rect2(0, h - 4, w, 4), Color("263a4d"))

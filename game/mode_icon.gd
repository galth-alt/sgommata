class_name ModeIcon
extends Control
## Disegni delle modalita' di gara, in un quadrato di 100 x 100 ingrandito quanto serve. Un colore solo: lo cambia modulate.

var id := "gara"

func _init(mode := "gara") -> void:
	id = mode
	mouse_filter = MOUSE_FILTER_IGNORE

func _draw() -> void:
	var s := minf(size.x, size.y) / 100.0
	draw_set_transform(size * 0.5 - Vector2(50, 50) * s, 0.0, Vector2(s, s))
	var w := Color.WHITE
	match id:
		"gara": # bandiera a scacchi
			_line([22, 12, 22, 92], 7)
			for y in 4:
				for x in 5:
					if (x + y) % 2 == 0: draw_rect(Rect2(26 + x * 12, 14 + y * 12, 12, 12), w)
			_line([26, 14, 86, 14, 86, 62, 26, 62], 4)
		"granpremio": # cronometro
			draw_arc(Vector2(50, 56), 32, 0, TAU, 40, w, 8, true)
			_line([42, 10, 58, 10], 8); _line([50, 10, 50, 22], 7); _line([78, 24, 84, 30], 8); _line([50, 56, 64, 42], 7)
			draw_circle(Vector2(50, 56), 6, w)
		"torneo": # coppa
			draw_colored_polygon([Vector2(28, 14), Vector2(72, 14), Vector2(69, 40), Vector2(60, 55), Vector2(40, 55), Vector2(31, 40)], w)
			draw_arc(Vector2(28, 27), 12, PI * 0.5, PI * 1.5, 16, w, 6, true); draw_arc(Vector2(72, 27), 12, -PI * 0.5, PI * 0.5, 16, w, 6, true)
			_line([50, 54, 50, 74], 9); draw_rect(Rect2(32, 73, 36, 12), w)
		"eliminazione": # gradini che si restringono, e uno solo in cima
			for i in 4: draw_rect(Rect2(10 + i * 10, 78 - i * 17, 80 - i * 20, 12), w)
			draw_circle(Vector2(50, 15), 8, w)
		"squadre": # due scudi
			for x: float in [6.0, 52.0]:
				draw_colored_polygon([Vector2(x, 24), Vector2(x + 42, 24), Vector2(x + 42, 54), Vector2(x + 21, 82), Vector2(x, 54)], Color(w, 1.0 if x < 50.0 else 0.55))
		"sorpresa": # cubo con il punto interrogativo
			_line([16, 18, 84, 18, 84, 86, 16, 86, 16, 14.5], 7)
			draw_arc(Vector2(50, 42), 13, -PI, PI * 0.45, 24, w, 8, true); _line([54, 53, 50, 60, 50, 65], 8); draw_circle(Vector2(50, 75), 5, w)
		"tempo": # clessidra
			_line([22, 12, 78, 12], 8); _line([22, 88, 78, 88], 8)
			draw_colored_polygon([Vector2(30, 18), Vector2(70, 18), Vector2(50, 50)], Color(w, 0.55)); draw_colored_polygon([Vector2(50, 50), Vector2(72, 84), Vector2(28, 84)], w)
			_line([29, 16, 50, 50, 29, 84], 5); _line([71, 16, 50, 50, 71, 84], 5)
		"allenamento": # fantasma
			var pts := PackedVector2Array()
			for i in 17: pts.append(Vector2(50, 44) + Vector2.from_angle(PI + PI * i / 16.0) * 30)
			for q: Vector2 in [Vector2(80, 88), Vector2(70, 78), Vector2(60, 88), Vector2(50, 78), Vector2(40, 88), Vector2(30, 78), Vector2(20, 88)]: pts.append(q)
			draw_polyline(pts + PackedVector2Array([pts[0]]), w, 7, true)
			draw_circle(Vector2(40, 44), 6, w); draw_circle(Vector2(60, 44), 6, w)

func _line(xy: Array, width: float) -> void:
	var pts := PackedVector2Array()
	for i in xy.size() / 2: pts.append(Vector2(xy[i * 2], xy[i * 2 + 1]))
	draw_polyline(pts, Color.WHITE, width, true)

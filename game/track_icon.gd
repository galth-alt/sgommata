class_name TrackIcon
extends Control
## La forma di una pista, piccola: per i riquadri del menu. Un colore solo: lo cambia modulate.

var shape := PackedVector2Array()

func _init(data: Dictionary) -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	var box := Rect2(float(data.points[0][0]), float(data.points[0][1]), 0, 0)
	for p: Array in data.points: box = box.expand(Vector2(p[0], p[1]))
	for p: Array in data.points: shape.append(Vector2(p[0], p[1]) - box.get_center())
	shape.append(shape[0])

func _draw() -> void:
	var most := Vector2.ONE
	for p in shape: most = most.max(p.abs())
	var k := minf((size.x * 0.5 - 6.0) / most.x, (size.y * 0.5 - 6.0) / most.y)
	var pts := PackedVector2Array()
	for p in shape: pts.append(size * 0.5 + p * k)
	draw_polyline(pts, Color.WHITE, 5.0, true)

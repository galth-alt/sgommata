class_name MenuBackdrop
extends Control
## Sfondo dei menu: un faro di colore che cambia con il personaggio, il kart o la pista scelti.

var tint := MenuStyle.tint(Catalog.characters[clampi(int(Settings.v.character), 0, Catalog.characters.size() - 1)].colori)
var center := Vector2(0.5, 0.45) ## dove batte la luce, in parti dello schermo
var _from := tint
var _t := 1.0

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)
	set_process(false)

func go_to(c: Color) -> void:
	_from = _now()
	tint = c
	_t = 0.0
	set_process(true)

func _now() -> Color:
	return _from.lerp(tint, smoothstep(0.0, 1.0, _t))

func _process(dt: float) -> void:
	_t = minf(_t + dt * 3.0, 1.0)
	queue_redraw()
	if _t >= 1.0: # fermo: non si ridisegna piu'
		set_process(false)

func _draw() -> void:
	var c := _now()
	var at := size * center
	var radius: Array[float] = [1.3, 0.95, 0.66, 0.4, 0.0] # in larghezze di schermo, da fuori al centro
	var tone: Array[Color] = [c.darkened(0.55), c.darkened(0.38), c.darkened(0.16), c, c.lightened(0.22)]
	draw_rect(Rect2(Vector2.ZERO, size), tone[0])
	for k in 4: # anelli sfumati da un colore al seguente
		for i in 40:
			var a := Vector2.from_angle(TAU * i / 40.0) * size.x
			var b := Vector2.from_angle(TAU * (i + 1) / 40.0) * size.x
			var near := radius[k + 1]
			if near > 0.0:
				draw_polygon([at + a * radius[k], at + b * radius[k], at + b * near, at + a * near], [tone[k], tone[k], tone[k + 1], tone[k + 1]])
			else:
				draw_polygon([at + a * radius[k], at + b * radius[k], at], [tone[k], tone[k], tone[k + 1]])

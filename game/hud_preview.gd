class_name HudPreview
extends Control
## Un HUD con dati finti sopra una strada disegnata: serve a scegliere lo stile (HudPanel) e a spostare gli elementi (HudEditor).

var style := ""
var pieces := {} ## id -> HudPiece
var _kart: Texture2D

## area = misure dello schermo da imitare.
func build(st: String, area: Vector2) -> void:
	style = st
	size = area
	mouse_filter = MOUSE_FILTER_IGNORE
	for c in get_children():
		remove_child(c)
		c.queue_free()
	pieces.clear()
	_kart = load(MenuFlow.PORTRAIT % ["k", Catalog.karts[clampi(Settings.v.kart, 0, Catalog.karts.size() - 1)].id])
	var line := PackedVector2Array()
	for p: Array in Catalog.tracks[clampi(Settings.v.track, 0, Catalog.tracks.size() - 1)].points: line.append(Vector2(p[0], p[1]))
	line.append(line[0])
	for id: String in HudLayout.ids(st):
		var p := HudPiece.new(id)
		add_child(p)
		pieces[id] = p
		if id == "mappa": p.track = HudSkin.shrink(line)[0]
		var d: Variant = HudSkin.sample(st, id)
		if id == "mappa":
			for q in 4: d.append([p.track[(q * 3 + 2) % p.track.size()], Color(Catalog.characters[q * 3].colori[0]), q == 3])
		p.feed(d)
	arrange()
	queue_redraw()

func arrange() -> void:
	var all := HudLayout.spec(style)
	for id: String in pieces: pieces[id].arrange(style, size, all[id])

func _draw() -> void:
	var w := size.x
	var h := size.y
	var sky := h * 0.44
	var quad := func(a: Array, top: Color, low: Color) -> void:
		draw_polygon(PackedVector2Array(a), PackedColorArray([top, top, low, low]))
	quad.call([Vector2.ZERO, Vector2(w, 0), Vector2(w, sky), Vector2(0, sky)], Color("5a3a86"), Color("ff9b7a"))
	draw_circle(Vector2(w * 0.62, sky - 10), 74, Color("ffe3a8"))
	for m: Array in [[0.0, 0.3, 120.0], [0.2, 0.52, 84.0], [0.66, 0.98, 128.0]]:
		draw_colored_polygon(PackedVector2Array([Vector2(w * m[0], sky), Vector2(w * (m[0] + m[1]) * 0.5, sky - m[2]), Vector2(w * m[1], sky)]), Color("7c4a86"))
	quad.call([Vector2(0, sky), Vector2(w, sky), Vector2(w, h), Vector2(0, h)], Color("4f8a5c"), Color("2f6345"))
	var c := w * 0.5
	quad.call([Vector2(c - 74, sky), Vector2(c + 74, sky), Vector2(c + w * 0.49, h), Vector2(c - w * 0.49, h)], Color("fdf8ff"), Color("ff7a5c"))
	quad.call([Vector2(c - 66, sky), Vector2(c + 66, sky), Vector2(c + w * 0.455, h), Vector2(c - w * 0.455, h)], Color("6a6280"), Color("443d59"))
	for q: Array in [[0.02, 0.07], [0.14, 0.24], [0.38, 0.58]]:
		var a := lerpf(sky, h, q[0])
		var b := lerpf(sky, h, q[1])
		var s: float = 2.0 + 8.0 * q[0]
		var t: float = 2.0 + 8.0 * q[1]
		draw_colored_polygon(PackedVector2Array([Vector2(c - s, a), Vector2(c + s, a), Vector2(c + t, b), Vector2(c - t, b)]), Color(1, 1, 1, 0.75))
	if _kart:
		var k := minf(210.0, h * 0.3)
		draw_texture_rect(_kart, Rect2(c - k * 0.5, h * 0.79 - k * 0.5, k, k), false)

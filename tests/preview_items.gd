extends SceneTree
## Tavola degli oggetti senza scheda grafica: docs/oggetti.png (icone, modelli in pista, effetti addosso al kart). Uso: -s tests/preview_items.gd

func _init() -> void:
	run()

func run() -> void:
	await process_frame
	Catalog.ensure()
	var n := Catalog.items.size()
	var sheet := Image.create(n * 160, 860, false, Image.FORMAT_RGB8)
	sheet.fill(Color("3b4a63"))
	for small in 2: # grande e alla misura vera del pulsante
		var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="160">' % (n * 160)
		for i in n:
			var k := 62.0 if small == 0 else 34.0
			svg += '<circle cx="%d" cy="80" r="%d" fill="#a15cff" fill-opacity="0.6"/>' % [i * 160 + 80, int(k * 1.2)]
			for s: Array in ItemIcons.shapes(Catalog.items[i].id):
				var d := ""
				for p: Vector2 in s[0]:
					d += ("M" if d == "" else "L") + "%.2f %.2f" % [i * 160 + 80 + p.x * k, 80 + p.y * k]
				svg += '<path d="%sZ" fill="#%s"/>' % [d, (s[1] as Color).to_html(false)]
		var img := Image.new()
		img.load_svg_from_string(svg + "</svg>")
		img.convert(Image.FORMAT_RGBA8)
		var solid := Image.create(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8)
		solid.fill(Color("3b4a63"))
		solid.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i.ZERO)
		solid.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(solid, Rect2i(0, 0, n * 160, 160), Vector2i(0, small * 160))
	var at := 0
	for it: Dictionary in Catalog.items:
		if it.has("raggio"):
			var m := ItemArt.thing(it.id)
			root.add_child(m)
			await process_frame
			_shot(sheet, m, Vector2i(at * 270, 320), 0.7, 3.6)
			m.free()
			at += 1
	var w := RaceWorld.new(Catalog.tracks[0])
	w.add_kart(Catalog.characters[8], Catalog.karts[0], "150")
	for state in 6:
		var v := KartView.new()
		root.add_child(v)
		var k := w.karts[0]
		k.shield = 5.0 if state == 0 else 0.0
		k.rocket = 5.0 if state in [1, 2] else 0.0
		k.star = 5.0 if state == 3 else 0.0
		k.slow = 3.0 if state == 4 else 0.0
		k.cream = 4.0 if state == 5 else 0.0
		v.setup(k, Catalog.characters[8], Catalog.karts[0])
		v.powers._t = 0.05
		v.draw_at(1.0, 0.0)
		v.transform = Transform3D.IDENTITY
		await process_frame
		_shot(sheet, v, Vector2i(state * 270, 590), 1.2, 6.6, state != 2)
		v.free()
	sheet.save_png("res://docs/oggetti.png")
	w.free_refs()
	quit()

func _shot(sheet: Image, m: Node3D, at: Vector2i, y: float, far: float, front := true) -> void:
	var dir := Vector3(-0.75, 0.42, -1.0) if front else Vector3(0.45, 0.5, 1.2)
	var eye := dir.normalized() * far + Vector3(0, y, 0)
	var img := Preview.shot(m, Transform3D(Basis.IDENTITY, eye).looking_at(Vector3(0, y, 0)), 36, 266, 264, [Color("5b6fa8"), Color("9fb2dc")], Vector3(-0.4, 0.8, -0.45).normalized(), Color.WHITE, 0.0)
	sheet.blit_rect(img, Rect2i(0, 0, 266, 264), at)

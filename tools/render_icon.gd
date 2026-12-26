extends SceneTree
## Converte gli SVG di tools/make_icon.py nei PNG richiesti da Android (icona adattiva + icona classica).

func _init() -> void:
	for job: Array in [["art/icona/sfondo", 432], ["art/icona/davanti", 432], ["art/icona/mono", 432], ["icon", 192]]:
		var img := Image.new()
		img.load_svg_from_string(FileAccess.get_file_as_string("res://%s.svg" % job[0]), job[1] / 432.0)
		img.save_png("res://art/icona/%s.png" % ("classica" if job[0] == "icon" else job[0].get_file()))
	# anteprima: ritaglio tondo come sulla schermata Home
	var a := Image.load_from_file("res://art/icona/sfondo.png"); var b := Image.load_from_file("res://art/icona/davanti.png")
	a.convert(Image.FORMAT_RGBA8); b.convert(Image.FORMAT_RGBA8)
	a.blend_rect(b, Rect2i(0, 0, 432, 432), Vector2i.ZERO)
	var c := a.get_region(Rect2i(72, 72, 288, 288))
	for y in 288:
		for x in 288:
			if Vector2(x - 144, y - 144).length() > 144.0:
				c.set_pixel(x, y, Color.TRANSPARENT)
	DirAccess.make_dir_recursive_absolute("res://docs")
	c.save_png("res://docs/icona.png")
	quit()

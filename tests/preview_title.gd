extends SceneTree
## Immagine approssimata della schermata iniziale e delle novita' (docs/titolo_N.png) senza scheda grafica: ricalca title.gd in SVG.

var svg := ""

func hexa(c: Color) -> String:
	return 'fill="#%s" fill-opacity="%.3f"' % [c.to_html(false), c.a]

func words(font: Font, s: String, px: int, at: Vector2, c: Color, line := 0.0, extra := "") -> void:
	var ts := TextServerManager.get_primary_interface()
	var tl := TextLine.new(); tl.add_string(s, font, px)
	var x := at.x; var d := ""
	for g: Dictionary in ts.shaped_text_get_glyphs(tl.get_rid()):
		var k := ts.font_get_glyph_contours(g.font_rid, px, g.index)
		if not k.is_empty():
			var a := 0
			for e: int in k.contours:
				var raw: Array = []
				for i in range(a, e + 1): raw.append(k.points[i])
				a = e + 1
				var full: Array = []
				for i in raw.size(): # punti di controllo consecutivi: in mezzo c'e' un punto della curva
					var p: Vector3 = raw[i]; var q: Vector3 = raw[(i + 1) % raw.size()]
					full.append(p)
					if int(p.z) == TextServer.CONTOUR_CURVE_TAG_OFF_CONIC and int(q.z) == TextServer.CONTOUR_CURVE_TAG_OFF_CONIC:
						full.append(Vector3((p.x + q.x) / 2, (p.y + q.y) / 2, TextServer.CONTOUR_CURVE_TAG_ON))
				while int(full[0].z) != TextServer.CONTOUR_CURVE_TAG_ON: full.append(full.pop_front())
				full.append(full[0])
				d += "M%.1f %.1f" % [x + full[0].x, at.y + full[0].y]
				var i := 1
				while i < full.size():
					if int(full[i].z) == TextServer.CONTOUR_CURVE_TAG_ON:
						d += "L%.1f %.1f" % [x + full[i].x, at.y + full[i].y]; i += 1
					else:
						d += "Q%.1f %.1f %.1f %.1f" % [x + full[i].x, at.y + full[i].y, x + full[i + 1].x, at.y + full[i + 1].y]; i += 2
				d += "Z"
		x += g.advance * g.repeat
	svg += '<path d="%s" %s %s %s/>' % [d, hexa(c), 'stroke="#%s" stroke-width="%.1f" stroke-linejoin="round"' % [c.to_html(false), line] if line > 0 else "", extra]

func controls(n: Node) -> void:
	for c in n.get_children():
		if c is Control and c.is_visible_in_tree() and c.modulate.a > 0.0:
			var r: Rect2 = c.get_global_rect()
			var sb: StyleBox = null
			if c is Button: sb = c.get_theme_stylebox("disabled" if c.disabled else "normal")
			if c is PanelContainer: sb = c.get_theme_stylebox("panel")
			if c is ColorRect: svg += '<rect x="0" y="0" width="1600" height="738" %s/>' % hexa(c.color)
			if sb is StyleBoxFlat: svg += '<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" rx="%d" %s/>' % [r.position.x, r.position.y, r.size.x, r.size.y, sb.corner_radius_top_left, hexa(sb.bg_color)]
			if c is Button or c is Label:
				var f: Font = c.get_theme_font("font"); var px: int = c.get_theme_font_size("font_size")
				var w := f.get_string_size(c.text, 0, -1, px).x
				var mid: bool = c is Button or c.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER
				if r.position.y < 738: words(f, c.text, px, Vector2(r.position.x + ((r.size.x - w) / 2 if mid else 0.0), r.get_center().y - f.get_height(px) / 2 + f.get_ascent(px)), c.get_theme_color("font_color"))
		controls(c)

func _init() -> void:
	run()

func run() -> void:
	await process_frame
	root.size = Vector2i(3120, 1440)
	var t: Control = load("res://boot/title.tscn").instantiate()
	root.add_child(t)
	for i in 3: await process_frame
	t.updater.manifest = {"versione": "0.6.1", "titolo": "Esempio di aggiornamento", "byte": 2200000}
	t._checked("nuova")
	for shot in 2:
		if shot == 0: t._close_news()
		else: t.show_news()
		for i in 3: await process_frame
		var w := t.size.x; var h := t.size.y; var m := Vector2(w * 0.28, h * 0.62)
		svg = '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d"><defs><linearGradient id="g" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#ffa52e"/><stop offset="1" stop-color="#d92f3f"/></linearGradient></defs><rect width="%d" height="%d" fill="url(#g)"/>' % [w, h, w, h]
		for i in 14:
			var a := m + Vector2.from_angle(TAU * i / 14) * w * 1.4; var b := m + Vector2.from_angle(TAU * i / 14 + TAU / 28) * w * 1.4
			svg += '<path d="M%f %fL%f %fL%f %fZ" fill="#ffdb4d" fill-opacity="0.2"/>' % [m.x, m.y, a.x, a.y, b.x, b.y]
		svg += '<path d="M%f 0H%fV%fH%fZ" fill="#1b1230" fill-opacity="0.55"/>' % [w * 0.52, w, h, w * 0.44]
		var s := h * 1.12 / 432.0
		var art := FileAccess.get_file_as_string("res://art/icona/davanti.svg")
		svg += '<g transform="translate(%f %f) scale(%f)">%s</g>' % [m.x - 216 * s, m.y - 216 * s, s, art.substr(art.find(">") + 1).replace("</svg>", "")]
		var fs := int(h * 0.205); var tw: float = t.HEAD.get_string_size("SGOMMATA!", 0, -1, fs).x
		svg += '<g transform="translate(%f %f) rotate(-2.86)">' % [w * 0.745, h * 0.33]
		words(t.HEAD, "SGOMMATA!", fs, Vector2(-tw / 2, 7), t.INK, 34.0); words(t.HEAD, "SGOMMATA!", fs, Vector2(-tw / 2, 7), Color("e8324a")); words(t.HEAD, "SGOMMATA!", fs, Vector2(-tw / 2, 0), t.YELLOW)
		svg += "</g>"
		controls(t)
		var img := Image.new()
		img.load_svg_from_string(svg + "</svg>", 0.75)
		img.save_png("res://docs/titolo_%d.png" % (shot + 1))
	quit()

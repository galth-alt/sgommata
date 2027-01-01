class_name MenuStyle
extends RefCounted
## Stile comune dei menu: colori, font, tema e costruttori di pulsanti, etichette e pannelli.

const BG := Color("1b1126") ## inchiostro: fondo dei riquadri e scritte sul bianco
const PANEL := Color("2a1b38")
const PANEL_LIGHT := Color("3b294d")
const LINE := Color("5a4470")
const WHITE := Color("fdf8ff")
const MUTED := Color("d3c6de")
const ACCENT := Color("ffffff") ## scelto, o da premere
const MINT := Color("ffb391") ## titoletti
const GLASS := Color(0.07, 0.03, 0.1, 0.4) ## riquadri che lasciano passare il colore dello sfondo
const FONT := preload("res://art/menu/Text.ttf")
const BOLD := preload("res://art/menu/TextBold.ttf")
const HEAD := preload("res://art/menu/Heading.ttf")

static func flat(bg: Color, edge := Color.TRANSPARENT, width := 1, radius := 10, pad := 14) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = edge
	s.set_border_width_all(width)
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad; s.content_margin_right = pad
	s.content_margin_top = pad; s.content_margin_bottom = pad
	return s

static func theme() -> Theme:
	var t := Theme.new()
	t.default_font = FONT
	t.default_font_size = 22
	for kind in ["Button", "OptionButton", "CheckButton", "LineEdit"]:
		t.set_color("font_color", kind, WHITE)
		t.set_color("font_hover_color", kind, WHITE)
		t.set_color("font_pressed_color", kind, BG)
		t.set_color("font_disabled_color", kind, Color("8d7c9e"))
	t.set_stylebox("normal", "Button", flat(PANEL_LIGHT, LINE, 1, 9, 10))
	t.set_stylebox("hover", "Button", flat(Color("54396c"), MINT, 1, 9, 10))
	t.set_stylebox("pressed", "Button", flat(ACCENT, ACCENT, 1, 9, 10))
	t.set_stylebox("disabled", "Button", flat(Color("241830"), Color("3a2a4b"), 1, 9, 10))
	t.set_stylebox("focus", "Button", flat(Color.TRANSPARENT, MINT, 2, 9, 0))
	t.set_stylebox("normal", "OptionButton", flat(PANEL_LIGHT, LINE, 1, 9, 10))
	t.set_stylebox("hover", "OptionButton", flat(Color("54396c"), MINT, 1, 9, 10))
	t.set_stylebox("pressed", "OptionButton", flat(PANEL_LIGHT, MINT, 1, 9, 10))
	t.set_stylebox("focus", "OptionButton", flat(Color.TRANSPARENT, MINT, 2, 9, 0))
	t.set_color("font_pressed_color", "OptionButton", WHITE)
	t.set_stylebox("panel", "PopupMenu", flat(PANEL_LIGHT, LINE, 2, 10, 8))
	t.set_stylebox("hover", "PopupMenu", flat(Color("64477d"), Color.TRANSPARENT, 0, 6, 6))
	t.set_color("font_color", "PopupMenu", WHITE)
	t.set_color("font_hover_color", "PopupMenu", WHITE)
	t.set_constant("v_separation", "PopupMenu", 10)
	t.set_stylebox("normal", "LineEdit", flat(PANEL_LIGHT, LINE, 1, 9, 12))
	t.set_stylebox("focus", "LineEdit", flat(PANEL_LIGHT, MINT, 2, 9, 12))
	t.set_stylebox("panel", "PanelContainer", flat(PANEL, LINE, 1, 14, 18))
	t.set_stylebox("background", "ProgressBar", flat(Color(0, 0, 0, 0.35), Color.TRANSPARENT, 0, 4, 0))
	t.set_stylebox("fill", "ProgressBar", flat(MINT, Color.TRANSPARENT, 0, 4, 0))
	return t

static func label(s: String, sz := 22, color := WHITE, heading := false, bold := false) -> Label:
	var l := Label.new()
	l.text = s
	l.add_theme_font_override("font", HEAD if heading else (BOLD if bold else FONT))
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

static func select_button(b: Button, active: bool, primary := false) -> void:
	var color := ACCENT if (active or primary) else PANEL_LIGHT
	var ink := BG if (active or primary) else WHITE
	b.add_theme_stylebox_override("normal", flat(color, ACCENT if (active or primary) else LINE, 1, 9, 8))
	b.add_theme_stylebox_override("hover", flat(color.lightened(0.1), MINT, 1, 9, 8))
	b.add_theme_stylebox_override("pressed", flat(ACCENT.darkened(0.13), ACCENT, 1, 9, 8))
	b.add_theme_color_override("font_color", ink)
	b.add_theme_color_override("font_hover_color", ink)
	b.add_theme_color_override("font_pressed_color", BG)
	b.add_theme_color_override("font_focus_color", ink)

## Riquadro di un elenco: vetro scuro, bianco quando e' scelto. Le scritte dentro (meta "testi") cambiano con lui.
static func select_tile(b: Button, active: bool) -> void:
	var ink := BG if active else WHITE
	b.add_theme_stylebox_override("normal", flat(ACCENT if active else GLASS, ACCENT, 0, 16, 8))
	b.add_theme_stylebox_override("hover", flat(ACCENT if active else Color(GLASS, 0.6), ACCENT, 0, 16, 8))
	b.add_theme_stylebox_override("pressed", flat(ACCENT.darkened(0.13), ACCENT, 0, 16, 8))
	for l: CanvasItem in b.get_meta("testi", []):
		l.modulate = Color(ink, l.get_meta("forza", 1.0))

static func tile(action: Callable) -> Button:
	var b := Button.new()
	b.clip_contents = true
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_EXPAND_FILL
	b.pressed.connect(action)
	return b

## Colore della scritta di un pulsante: scura sul bianco, chiara sul resto.
static func ink(b: Button, active: bool) -> void:
	for k in ["font_color", "font_hover_color", "font_focus_color"]: b.add_theme_color_override(k, BG if active else WHITE)

## Colonna con un titoletto, dentro una riga.
static func titled(h: Control, title: String) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 3)
	h.add_child(v)
	v.add_child(label(title, 20, WHITE, false, true))
	return v

## Scritta grande quanto serve per stare in quella larghezza.
static func fit(l: Label, s: String, wide: float, most: int) -> void:
	l.text = s
	var w := HEAD.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 100).x
	l.add_theme_font_size_override("font_size", mini(most, int(wide * 97.0 / maxf(w, 1.0))))

## Il colore che prende il menu: quello del personaggio (o della pista), mai cosi' chiaro da nascondere le scritte bianche.
static func tint(colors: Array) -> Color:
	var c := Color(colors[0])
	for q: Variant in colors:
		if Color(q).s > 0.4 and Color(q).v > 0.35:
			c = Color(q)
			break
	return Color.from_hsv(c.h, clampf(c.s, 0.45, 0.82), clampf(c.v, 0.5, 0.72 if c.h > 0.08 and c.h < 0.5 else 0.82))

static func button(s: String, action: Callable, primary := false, height := 52) -> Button:
	var b := Button.new()
	b.text = s
	b.custom_minimum_size.y = height
	b.add_theme_font_override("font", BOLD)
	b.add_theme_font_size_override("font_size", 22)
	select_button(b, false, primary)
	if primary: b.set_meta("principale", true) # col gamepad si parte da qui
	b.pressed.connect(action)
	return b

static func panel(parent: Control, bg := PANEL, pad := 18) -> VBoxContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", flat(bg, LINE, 1, 14, pad))
	parent.add_child(p)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	return v

static func spacer(v: Control, horizontal := true) -> Control:
	var c := Control.new()
	if horizontal: c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else: c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(c)
	return c

## Pulsanti affiancati di cui uno solo acceso.
static func choice(parent: Control, values: Array, selected: int, action: Callable, height := 48) -> Array[Button]:
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 6)
	parent.add_child(row)
	var all: Array[Button] = []
	for i in values.size():
		var b := button(str(values[i]), func() -> void:
			for j in all.size(): select_button(all[j], j == i)
			action.call(i), false, height)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 20)
		select_button(b, i == selected)
		row.add_child(b)
		all.append(b)
	return all

## Acceso o spento, legato a una voce delle impostazioni.
static func switch(parent: Control, title: String, key: String) -> Button:
	var b := Button.new()
	b.custom_minimum_size.y = 48
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_override("font", BOLD)
	b.add_theme_font_size_override("font_size", 20)
	var show := func() -> void:
		b.text = title + "  " + ("SÌ" if Settings.v[key] else "NO")
		select_button(b, bool(Settings.v[key]))
	show.call()
	b.pressed.connect(func() -> void:
		Settings.put(key, not Settings.v[key])
		show.call())
	parent.add_child(b)
	return b

static func slider(parent: Control, title: String, key: String, lo := 0.0, hi := 1.0) -> HSlider:
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 0)
	parent.add_child(v)
	var row := HBoxContainer.new()
	v.add_child(row)
	row.add_child(label(title, 20, MUTED, false, true))
	spacer(row)
	var number := label("%d%%" % roundi(Settings.v[key] * 100), 20, WHITE)
	row.add_child(number)
	var s := HSlider.new()
	s.min_value = lo; s.max_value = hi; s.step = 0.05 if hi - lo > 0.5 else 0.01
	s.value = Settings.v[key]
	s.custom_minimum_size.y = 36
	s.value_changed.connect(func(x: float) -> void:
		Settings.put(key, x)
		number.text = "%d%%" % roundi(x * 100))
	v.add_child(s)
	return s

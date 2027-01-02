class_name HudEditor
extends Control
## Personalizza: si trascina ogni elemento dell'HUD dove si vuole e se ne cambiano grandezza e trasparenza. Vale per lo stile scelto.

signal closed

const EDGE := Color("ffc93c")
var preview := HudPreview.new()
var over := Control.new() ## contorni, sopra agli elementi
var panel: PanelContainer
var title: Label
var hint: Label
var sizes: HSlider
var fades: HSlider
var size_text: Label
var fade_text: Label
var one: Button
var at := "" ## elemento scelto
var _from := Vector2.ZERO ## dal dito al centro dell'elemento che si trascina
var _drag := false
var _moved := false
var _down := Vector2.ZERO
var _loading := false ## i cursori si stanno solo allineando all'elemento scelto

func _ready() -> void:
	theme = MenuStyle.theme()
	mouse_filter = MOUSE_FILTER_STOP
	add_child(preview)
	over.mouse_filter = MOUSE_FILTER_IGNORE
	over.draw.connect(_outlines)
	add_child(over)
	over.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_panel()
	resized.connect(_fit)
	_fit()
	pick(HudLayout.ids(HudLayout.style())[0])

func _fit() -> void:
	preview.build(HudLayout.style(), get_viewport_rect().size)
	_move_panel()

func _panel() -> void:
	panel = PanelContainer.new()
	panel.name = "EditorCard"
	panel.custom_minimum_size.x = 600
	panel.add_theme_stylebox_override("panel", MenuStyle.flat(Color(MenuStyle.BG, 0.94), MenuStyle.LINE, 2, 16, 16))
	add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	panel.add_child(v)
	title = MenuStyle.label("", 30, MenuStyle.WHITE, true)
	title.clip_text = true
	v.add_child(title)
	hint = MenuStyle.label("", 19, MenuStyle.MUTED)
	v.add_child(hint)
	var two := HBoxContainer.new()
	two.add_theme_constant_override("separation", 22)
	v.add_child(two)
	var a := _slider(two, "Grandezza", HudLayout.BIG.x, HudLayout.BIG.y)
	var b := _slider(two, "Trasparenza", 0.0, 1.0 - HudLayout.FAINT)
	sizes = a[0]; size_text = a[1]; sizes.name = "HudSize"
	fades = b[0]; fade_text = b[1]; fades.name = "HudFade"
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	v.add_child(foot)
	one = MenuStyle.button("Ripristina questo", _reset_one, false, 52)
	one.name = "HudResetOne"
	var all := MenuStyle.button("Ripristina tutto", _reset_all, false, 52)
	all.name = "HudResetAll"
	var done := MenuStyle.button("FATTO", close, true, 52)
	done.name = "HudDone"
	for q: Button in [one, all, done]:
		q.size_flags_horizontal = SIZE_EXPAND_FILL
		q.add_theme_font_size_override("font_size", 20)
		foot.add_child(q)

func _slider(row: Control, what: String, lo: float, hi: float) -> Array:
	var v := VBoxContainer.new()
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 0)
	row.add_child(v)
	var h := HBoxContainer.new()
	v.add_child(h)
	h.add_child(MenuStyle.label(what, 20, MenuStyle.MUTED, false, true))
	MenuStyle.spacer(h)
	var n := MenuStyle.label("", 20)
	h.add_child(n)
	var s := HSlider.new()
	s.min_value = lo; s.max_value = hi; s.step = 0.05
	s.custom_minimum_size.y = 44
	s.value_changed.connect(func(_x: float) -> void: _slide())
	s.drag_ended.connect(func(_c: bool) -> void:
		HudLayout.save()
		_move_panel())
	v.add_child(s)
	return [s, n]

func pick(id: String) -> void:
	at = id
	title.text = HudLayout.NAMES[id]
	var c := HudLayout.custom(preview.style, id)
	_loading = true
	sizes.value = c[2]
	fades.value = 1.0 - c[3]
	_loading = false
	_texts()

func _texts() -> void:
	size_text.text = "%d%%" % roundi(sizes.value * 100)
	fade_text.text = "%d%%" % roundi(fades.value * 100)
	one.disabled = HudLayout.custom(preview.style, at) == [0.0, 0.0, 1.0, 1.0]
	var bad := not clashes().is_empty()
	hint.text = "Due comandi si toccano: vale il più vicino al dito" if bad else "Tocca un elemento e trascinalo dove vuoi"
	hint.add_theme_color_override("font_color", Color("ff8a7a") if bad else MenuStyle.MUTED)
	over.queue_redraw()

func _slide() -> void:
	if _loading:
		return
	var c := HudLayout.custom(preview.style, at)
	_apply([c[0], c[1], snappedf(sizes.value, 0.05), snappedf(1.0 - fades.value, 0.05)])

func _apply(c: Array) -> void:
	HudLayout.change(preview.style, at, c)
	preview.arrange()
	_texts()

## Il centro dell'elemento scelto va in p, senza uscire dallo schermo.
func move_to(p: Vector2) -> void:
	var e: Array = HudLayout.spec(preview.style)[at]
	var c := HudLayout.custom(preview.style, at)
	var d := HudLayout.inside(p, e[2] * c[2], preview.size) - (e[0] as Vector2) * preview.size - (e[1] as Vector2)
	_apply([snappedf(d.x, 0.5), snappedf(d.y, 0.5), c[2], c[3]])

## L'elemento sotto il dito: se sono sovrapposti il piu' piccolo, che altrimenti non si riprenderebbe piu'.
func under(p: Vector2) -> String:
	var out := ""
	var least := INF
	for id: String in preview.pieces:
		var r: Rect2 = preview.pieces[id].bounds()
		if r.grow(8).has_point(p) and r.get_area() < least:
			least = r.get_area()
			out = id
	return out

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			var id := under(e.position)
			_moved = false
			_down = e.position
			if at != "" and preview.pieces[at].bounds().has_point(e.position): id = at # chi e' gia' scelto si trascina anche se sotto c'e' altro
			if id != "":
				pick(id)
				_drag = true
				_from = preview.pieces[id].bounds().get_center() - e.position
		elif _drag:
			_drag = false
			if not _moved: pick(under(e.position)) # un tocco senza trascinare passa a quello sotto
			panel.show()
			HudLayout.save()
			_move_panel()
	elif e is InputEventMouseMotion and _drag:
		if not _moved and e.position.distance_to(_down) < 8.0: return # il dito trema sempre un po'
		_moved = true
		panel.hide() # mentre si trascina lo schermo e' tutto libero
		move_to(e.position + _from)

## Coppie di comandi che si accavallano.
func clashes() -> Array:
	var ids := preview.pieces.keys().filter(func(id: String) -> bool: return id in HudLayout.TOUCH or id in HudLayout.STEER)
	var out := []
	for i in ids.size():
		for j in range(i + 1, ids.size()):
			var a: Rect2 = preview.pieces[ids[i]].bounds()
			var b: Rect2 = preview.pieces[ids[j]].bounds()
			var near := a.intersects(b)
			if near and ids[i] in HudLayout.TOUCH and ids[j] in HudLayout.TOUCH: # fra due tondi conta la distanza, non il riquadro
				near = a.get_center().distance_to(b.get_center()) < (a.size.x + b.size.x) * 0.5
			if near: out.append([ids[i], ids[j]])
	return out

func _outlines() -> void:
	var bad := {}
	for q: Array in clashes():
		for id: String in q: bad[id] = true
	for id: String in preview.pieces:
		var r: Rect2 = preview.pieces[id].bounds().grow(5)
		var col := Color("ff5d4d") if bad.has(id) else (EDGE if id == at else Color(1, 1, 1, 0.45))
		over.draw_rect(r, Color(0, 0, 0, 0.35), false, 5.0 if id == at else 3.0)
		over.draw_rect(r, col, false, 4.0 if id == at else 1.5)

## Il riquadro sta dove copre meno elementi, e mai quello scelto.
func _move_panel() -> void:
	panel.reset_size()
	var full := preview.size
	var box := panel.get_combined_minimum_size()
	var best := Vector2.ZERO
	var least := INF
	for y in 7:
		for x in 9:
			var p := Vector2(16, 16) + (full - box - Vector2(32, 32)) * Vector2(x / 8.0, y / 6.0)
			var r := Rect2(p, box)
			var cost := p.distance_to((full - box) * 0.5) * 2.0
			for id: String in preview.pieces:
				cost += r.intersection((preview.pieces[id] as HudPiece).bounds()).get_area() * (50.0 if id == at else 1.0)
			if cost < least:
				least = cost
				best = p
	panel.position = best

func _reset_one() -> void:
	HudLayout.change(preview.style, at, [0.0, 0.0, 1.0, 1.0])
	HudLayout.save()
	preview.arrange()
	pick(at)
	_move_panel()

func _reset_all() -> void:
	HudLayout.reset(preview.style)
	preview.arrange()
	pick(at)
	_move_panel()

func close() -> void:
	HudLayout.save()
	closed.emit()
	get_parent().remove_child(self)
	queue_free()

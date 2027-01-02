class_name HudPanel
extends Control
## Scelta dell'HUD: i tre stili in anteprima, con gli spostamenti gia' fatti, e il passaggio a Personalizza. Si apre dalle opzioni e dalla pausa.

const SHOT := Vector2(1600, 720) ## schermo imitato nelle anteprime
var tiles := {} ## stile -> pulsante
var shots := {} ## stile -> HudPreview

static func open(parent: Control) -> HudPanel:
	var p := HudPanel.new()
	p.name = "Hud"
	parent.add_child(p)
	p.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	return p

func _ready() -> void:
	theme = MenuStyle.theme()
	Catalog.ensure()
	var veil := ColorRect.new()
	veil.color = Color(MenuStyle.BG, 0.85)
	add_child(veil)
	veil.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var centre := CenterContainer.new()
	add_child(centre)
	centre.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var card := PanelContainer.new()
	card.name = "HudCard"
	card.add_theme_stylebox_override("panel", MenuStyle.flat(MenuStyle.BG, MenuStyle.LINE, 1, 18, 24))
	centre.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	card.add_child(v)
	v.add_child(MenuStyle.label("HUD", 46, MenuStyle.WHITE, true))
	v.add_child(MenuStyle.label("Scegli come vedere comandi e informazioni in gara. Ogni stile ricorda le tue modifiche.", 21, MenuStyle.MUTED))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	v.add_child(row)
	var wide := 440.0
	for st: String in HudLayout.STYLES:
		var b := MenuStyle.tile(_choose.bind(st))
		b.name = "Hud_" + st
		b.custom_minimum_size = Vector2(wide + 20, wide * SHOT.y / SHOT.x + 70)
		row.add_child(b)
		tiles[st] = b
		var frame := Control.new()
		frame.clip_contents = true
		frame.mouse_filter = MOUSE_FILTER_IGNORE
		frame.position = Vector2(10, 10)
		frame.size = Vector2(wide, wide * SHOT.y / SHOT.x)
		b.add_child(frame)
		var shot := HudPreview.new()
		frame.add_child(shot)
		shot.build(st, SHOT)
		shot.scale = Vector2.ONE * wide / SHOT.x
		shots[st] = shot
		var l := MenuStyle.label(HudLayout.STYLES[st], 34, MenuStyle.WHITE, true)
		b.add_child(l)
		l.position = Vector2(20, frame.size.y + 14)
		b.set_meta("testi", [l])
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 14)
	v.add_child(foot)
	for q: Array in [["PERSONALIZZA", edit, "HudEdit", false], ["FATTO", close, "HudClose", true]]:
		var b := MenuStyle.button(q[0], q[1], q[3], 60)
		b.name = q[2]
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		foot.add_child(b)
	_show()

func _show() -> void:
	for st: String in tiles: MenuStyle.select_tile(tiles[st], st == HudLayout.style())

func _choose(st: String) -> void:
	HudLayout.choose(st)
	_show()

## Sposta, ingrandisce e sfuma gli elementi dello stile scelto.
func edit() -> void:
	var e := HudEditor.new()
	e.name = "Editor"
	add_child(e)
	e.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	e.closed.connect(func() -> void: shots[HudLayout.style()].arrange())

func pad_scope() -> Control:
	return get_node("Editor") if has_node("Editor") else self

func back() -> void:
	if has_node("Editor"): get_node("Editor").close()
	else: close()

func close() -> void:
	get_parent().remove_child(self)
	queue_free()

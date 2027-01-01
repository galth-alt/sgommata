class_name PadPanel
extends Control
## Comandi del gamepad: che tipo di pad si usa, quali tasti fanno cosa, e come cambiarli. Le righe si accendono mentre si preme, cosi' si prova subito.

var pad: Pad
var rows := {} ## comando -> pulsante
var types := {} ## tipo di pad -> pulsante
var head: Label
var waiting := "" ## comando a cui si sta dando un tasto

static func open(parent: Control) -> PadPanel:
	var p := PadPanel.new()
	p.name = "Gamepad"
	parent.add_child(p)
	p.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	return p

func _ready() -> void:
	theme = MenuStyle.theme()
	pad = get_tree().root.find_child("Pad", true, false)
	var veil := ColorRect.new()
	veil.color = Color(0.03, 0.05, 0.1, 0.8)
	add_child(veil)
	veil.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var margin := MarginContainer.new()
	add_child(margin)
	margin.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for q in ["left", "right"]: margin.add_theme_constant_override("margin_" + q, 130)
	for q in ["top", "bottom"]: margin.add_theme_constant_override("margin_" + q, 46)
	var v := MenuStyle.panel(margin, MenuStyle.BG, 22)
	v.add_child(MenuStyle.label("GAMEPAD", 42, MenuStyle.ACCENT, true))
	head = MenuStyle.label("", 21, MenuStyle.MINT, false, true)
	head.clip_text = true
	v.add_child(head)
	var pick := HBoxContainer.new()
	pick.add_theme_constant_override("separation", 10)
	v.add_child(pick)
	for t: String in Pad.TYPES:
		var c := MenuStyle.button(Pad.TYPES[t], _type.bind(t), false, 56)
		c.name = "PadType_" + t
		c.size_flags_horizontal = SIZE_EXPAND_FILL
		pick.add_child(c)
		types[t] = c
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_vertical = SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	v.add_child(grid)
	for a: String in Pad.ACTIONS:
		var b := MenuStyle.button("", _ask.bind(a), false, 60)
		b.name = "Pad_" + a
		b.clip_text = true
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.size_flags_vertical = SIZE_EXPAND_FILL
		grid.add_child(b)
		rows[a] = b
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 10)
	v.add_child(foot)
	var again := MenuStyle.button("RIMETTI I TASTI DI PARTENZA", _reset, false, 56)
	again.name = "PadReset"
	again.size_flags_horizontal = SIZE_EXPAND_FILL
	foot.add_child(again)
	var shut := MenuStyle.button("FATTO", close, true, 56)
	shut.name = "PadClose"
	shut.size_flags_horizontal = SIZE_EXPAND_FILL
	foot.add_child(shut)
	_show()

func _type(t: String) -> void:
	_stop()
	Settings.put("pad_type", t)
	_show()

func _show() -> void:
	for t: String in types:
		MenuStyle.select_button(types[t], t == Settings.v.pad_type)
	for a: String in rows:
		rows[a].text = Pad.ACTIONS[a] + "\n" + ("Premi il tasto che vuoi..." if a == waiting else "  o  ".join(Pad.labels(a)) if not Pad.codes(a).is_empty() else "nessun tasto")
	if waiting != "":
		head.text = "Tocca lo schermo per annullare."
	elif Pad.title() == "":
		head.text = "Nessun pad collegato: abbinalo dal Bluetooth del telefono o usa il cavo. Il tipo puoi già sceglierlo."
	else:
		head.text = "%s%s. Scegli un comando, poi premi il tasto che vuoi. Nei menu: GAS conferma, FRENO torna indietro." % [Pad.title(), " (riconosciuto: %s)" % Pad.TYPES[Pad.type()].capitalize() if Settings.v.pad_type == "auto" else ""]

func _process(_dt: float) -> void:
	for a: String in rows:
		var lit := a == waiting or (waiting == "" and Pad.held(a))
		if rows[a].get_meta("lit", false) != lit:
			rows[a].set_meta("lit", lit)
			MenuStyle.select_button(rows[a], lit)
	if waiting == "" and Engine.get_process_frames() % 30 == 0:
		_show() # il pad si puo' collegare mentre la schermata e' aperta

func _ask(a: String) -> void:
	if pad == null:
		return
	waiting = a
	pad.listen(func(code: String) -> void:
		Pad.assign(waiting, code)
		waiting = ""
		_show())
	_show()

func _input(e: InputEvent) -> void:
	if waiting != "" and (e is InputEventScreenTouch or e is InputEventMouseButton) and e.pressed:
		get_viewport().set_input_as_handled()
		_stop()

func _stop() -> void:
	waiting = ""
	if pad:
		pad.catch_ = Callable()
	_show()

func _reset() -> void:
	Pad.reset()
	_show()

func close() -> void:
	_stop()
	get_parent().remove_child(self)
	queue_free()

class_name MenuOptions
extends Control
## Opzioni aperte sopra il menu: come si guida, si vede e si sente. In gara c'e' game/options_panel.gd.

signal closed
signal gamepad ## vuole la schermata dei tasti del pad
signal hud ## vuole la schermata dell'HUD

func _ready() -> void:
	theme = MenuStyle.theme()
	var veil := ColorRect.new()
	veil.color = Color(MenuStyle.BG, 0.8)
	add_child(veil)
	veil.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var margin := MarginContainer.new()
	add_child(margin)
	margin.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for q in ["left", "right"]: margin.add_theme_constant_override("margin_" + q, 170)
	for q in ["top", "bottom"]: margin.add_theme_constant_override("margin_" + q, 40)
	var v := MenuStyle.panel(margin, MenuStyle.BG, 24)
	var top := HBoxContainer.new()
	v.add_child(top)
	top.add_child(MenuStyle.label("OPZIONI", 46, MenuStyle.WHITE, true))
	MenuStyle.spacer(top)
	var shut := MenuStyle.button("CHIUDI", closed.emit, true, 52)
	shut.name = "OptionsClose"
	shut.custom_minimum_size.x = 150
	top.add_child(shut)
	v.add_child(MenuStyle.label("COMANDI", 26, MenuStyle.MINT, true))
	MenuStyle.choice(v, ["Slider", "Due frecce", "Giroscopio"], 2 if Settings.v.gyro else int(Settings.v.steer_mode), func(i: int) -> void:
		Settings.put("gyro", i == 2)
		if i < 2: Settings.put("steer_mode", i))
	var helps := _row(v)
	MenuStyle.switch(helps, "Gas automatico", "auto_gas")
	MenuStyle.switch(helps, "Aiuto in curva", "assist")
	var pads := MenuStyle.button("Gamepad  ›", gamepad.emit, false, 48)
	pads.name = "PadOpen"
	pads.size_flags_horizontal = SIZE_EXPAND_FILL
	pads.add_theme_font_size_override("font_size", 20)
	helps.add_child(pads)
	MenuStyle.spacer(v, false)
	v.add_child(MenuStyle.label("GRAFICA", 26, MenuStyle.MINT, true))
	var view := _row(v)
	MenuStyle.choice(MenuStyle.titled(view, "Qualità"), ["Bassa", "Media", "Alta"], int(Settings.v.quality), func(i: int) -> void: Settings.put("quality", i))
	var rates := [30, 60, 120]
	MenuStyle.choice(MenuStyle.titled(view, "Fotogrammi al secondo (FPS)"), rates, maxi(rates.find(int(Settings.v.fps)), 0), func(i: int) -> void:
		Settings.put("fps", rates[i])
		Engine.max_fps = rates[i])
	var live := _row(v)
	var look := MenuStyle.button("HUD  ›", hud.emit, false, 48)
	look.name = "HudOpen"
	look.size_flags_horizontal = SIZE_EXPAND_FILL
	look.add_theme_font_size_override("font_size", 20)
	live.add_child(look)
	MenuStyle.switch(live, "Classifica durante la gara", "standings")
	MenuStyle.spacer(v, false)
	v.add_child(MenuStyle.label("AUDIO", 26, MenuStyle.MINT, true))
	var vols := _row(v)
	MenuStyle.slider(vols, "Effetti e motore", "vol_fx")
	MenuStyle.slider(vols, "Musica", "vol_music")

func _row(v: Control) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 18)
	v.add_child(h)
	return h

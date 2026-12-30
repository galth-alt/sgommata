class_name PickList
extends Control
## Le voci di una tendina come elenco di pulsanti: la tendina di Godot non si comanda col gamepad.

static func open(page: Control, o: OptionButton) -> void:
	var p := PickList.new()
	p.name = "Elenco"
	page.add_child(p)
	p.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	p.theme = MenuStyle.theme()
	var veil := ColorRect.new()
	veil.color = Color(0.03, 0.05, 0.1, 0.8)
	p.add_child(veil)
	veil.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var margin := MarginContainer.new()
	p.add_child(margin)
	margin.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for q in ["left", "right"]: margin.add_theme_constant_override("margin_" + q, 160)
	for q in ["top", "bottom"]: margin.add_theme_constant_override("margin_" + q, 50)
	var v := MenuStyle.panel(margin, MenuStyle.BG, 20)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 2 if o.item_count > 6 else 1
	grid.size_flags_horizontal = SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	scroll.add_child(grid)
	for i in o.item_count:
		var b := MenuStyle.button(o.get_item_text(i), func() -> void:
			p.close()
			if is_instance_valid(o): # la stanza puo' essersi ridisegnata nel frattempo
				o.select(i)
				o.item_selected.emit(i), i == o.selected, 56)
		b.name = "Voce%d" % i
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		grid.add_child(b)

func close() -> void:
	get_parent().remove_child(self)
	queue_free()

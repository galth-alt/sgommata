extends SceneTree
## Pilota e kart si girano nel menu trascinando: seguono il dito, restano dove li si lascia, poi riprendono da soli. La coda di Pinolo nasce in fondo alla schiena.

var bad := 0

func check(ok: bool, what: String) -> void:
	bad += int(not ok)
	print(("  ok   " if ok else "  FALLITA  ") + what)

func _init() -> void:
	run()

func run() -> void:
	await process_frame
	Catalog.ensure()
	for which: int in [1, 2]:
		var name: String = ["", "pilota", "kart"][which]
		var show := MenuShowroom.new()
		root.add_child(show)
		show.size = Vector2(800, 500)
		show.show_model(which)
		show.set_process(false)
		for i in 60: show._pose(1.0 / 60.0)
		var from := show.stage.rotation.y
		_press(show, true)
		for i in 20:
			_drag(show, 10.0)
			show._pose(1.0 / 60.0)
		var moved := show.stage.rotation.y - from
		check(moved > 1.2 and moved < 2.6, "%s: il dito lo gira (%.1f radianti per un quarto di palco)" % [name, moved])
		show._push = 0.0
		_press(show, false)
		var left := show.stage.rotation.y
		for i in 60: show._pose(1.0 / 60.0)
		check(absf(show.stage.rotation.y - left) < 0.05, "%s: resta dove lo si lascia" % name)
		for i in 60 * 5: show._pose(1.0 / 60.0)
		if which == 1: check(absf(show.turn) < 0.05, "pilota: dopo un po' torna di fronte")
		else: check(absf(angle_difference(show.stage.rotation.y, left)) > 0.3, "kart: dopo un po' riprende a girare")
		_drag(show, 200.0)
		check(absf(show.turn) < 2.0 or which == 2, "%s: senza premere non si gira" % name)
		show.free()
	var ch: Dictionary = Catalog.by_id(Catalog.characters, "pinolo")
	for seated: bool in [false, true]:
		var m := KartModel.new()
		root.add_child(m)
		if seated: m.build(ch, Catalog.karts[0])
		else: m.stand(ch)
		var low := INF
		for n: MeshInstance3D in m.driver.find_children("*", "MeshInstance3D", true, false) + m.tail.get_children():
			if m.tail.is_ancestor_of(n): low = minf(low, (m.tail.transform * n.get_aabb()).position.y)
		check(low < (0.35 if seated else 0.0) and m.head.position.y > low + 0.1, "coda di Pinolo %s: parte da %.2f, il collo e' a %.2f" % ["alla guida" if seated else "in piedi", low, m.head.position.y])
		m.free()
	print("PROVE FALLITE: %d" % bad)
	quit(bad)

func _press(show: MenuShowroom, on: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = on
	show.gui_input.emit(e)

func _drag(show: MenuShowroom, by: float) -> void:
	var e := InputEventMouseMotion.new()
	e.relative = Vector2(by, 0)
	show.gui_input.emit(e)

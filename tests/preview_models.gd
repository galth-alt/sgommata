extends SceneTree
## Provini dei modelli: docs/modelli.png (davanti e dietro)

func _init() -> void:
	run()

func run() -> void:
	await process_frame
	Catalog.ensure()
	var sheet := Image.create(1600, 1240, false, Image.FORMAT_RGB8)
	var pairs := [["rada", "classico"], ["magmo", "forgia"], ["pinolo", "teiera"], ["bruno", "freccia"], ["saetta", "dunaro"], ["ferrone", "rinoceronte"], ["mirto", "neon"], ["capitan_scoglio", "bolide"]]
	var tris := 0
	for i in pairs.size():
		var m := KartModel.new()
		root.add_child(m)
		m.build(Catalog.by_id(Catalog.characters, pairs[i][0]), Catalog.by_id(Catalog.karts, pairs[i][1]))
		m.animate(0.016, 10.0, 0.0, 0, i == 0, false)
		await process_frame
		for n: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
			tris += n.mesh.get_faces().size() / 3
		for v in 2:
			var dir := Vector3(-0.75, 0.42, -1.0) if v == 0 else Vector3(0.35, 0.5, 1.2)
			var eye := dir.normalized() * 5.2 + Vector3(0, 0.75, 0)
			var img := Preview.shot(m, Transform3D(Basis.IDENTITY, eye).looking_at(Vector3(0, 0.75, 0)), 36, 400, 310, [Color("5b6fa8"), Color("9fb2dc")], Vector3(-0.4, 0.8, -0.45 if v == 0 else 0.45).normalized(), Color.WHITE, 0.0)
			sheet.blit_rect(img, Rect2i(0, 0, 400, 310), Vector2i(i % 4 * 400, i / 4 * 620 + v * 310))
		m.free()
	sheet.save_png("res://docs/modelli.png")
	print("triangoli medi per kart+pilota: ", tris / pairs.size())
	quit()

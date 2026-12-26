extends SceneTree
## Costruisce davvero le scene di gara di tutte le piste (senza schermo): trova errori di script, non difetti visivi.

func _init() -> void:
	run()

func run() -> void:
	await process_frame
	Catalog.ensure()
	var bad := 0
	for t in Catalog.tracks.size():
		var r := Race.new()
		root.add_child(r)
		var t0 := Time.get_ticks_msec()
		r.start({"track": t, "character": t * 2 % 20, "kart": 19 - t * 2 % 20, "cc": "150"})
		var ms := Time.get_ticks_msec() - t0
		var tris := 0
		for n: MeshInstance3D in r.track_view.find_children("*", "MeshInstance3D", true, false):
			tris += n.mesh.get_faces().size() / 3
		for q in 260:
			await physics_frame
		r.toggle_pause()
		await process_frame
		r.touch.toggle_gyro()
		r.touch.toggle_gyro()
		r.toggle_pause()
		await process_frame
		var ok := r.world.time > 0.5 and r.me().stall <= 0.0 and r.me().speed > 8.0 and r.pause_box == null
		bad += int(not ok)
		print("%s %-18s costruita in %4d ms, %6d triangoli di pista, giocatore a %.0f m" % ["ok  " if ok else "FALLITA", Catalog.tracks[t].id, ms, tris, r.me().progress])
		r.queue_free()
		await process_frame
	change_scene_to_file("res://game/main.tscn")
	for q in 5:
		await process_frame
	current_scene.go()
	for q in 5:
		await process_frame
	print("menu -> gara: ", "ok" if current_scene.race != null else "FALLITO")
	quit(bad)

extends SceneTree
## Quanto disegna davvero la scheda grafica lungo un giro, ombre e semplificazioni da lontano comprese: a differenza di tests/misure.gd serve uno schermo, anche finto.
## Uso: godot --path . --resolution 1600x738 -s tests/misure_schermo.gd -- [qualita' 0..2] [id pista...]

const SHOTS := 8

func _init() -> void: run()

func run() -> void:
	await process_frame
	Catalog.ensure()
	var a := OS.get_cmdline_user_args()
	Settings.v.quality = int(a[0]) if a.size() > 0 else 1
	root.mesh_lod_threshold = Race.LOD * root.size.x / 1600.0 # come in gara
	print("pista              costruzione | chiamate media/max | triangoli media/max   (qualita' %d)" % Settings.v.quality)
	for data: Dictionary in Catalog.tracks:
		if a.size() > 1 and not data.id in a.slice(1): continue
		var w := RaceWorld.new(data, 1)
		var t := Time.get_ticks_msec()
		var v := TrackView.new(); root.add_child(v); v.build(w)
		t = Time.get_ticks_msec() - t
		var cam := Camera3D.new(); root.add_child(cam); cam.fov = 72; cam.far = 900; cam.make_current()
		var calls := []; var tris := []
		for q in SHOTS:
			var i := w.track.main.wrap_i(int(float(q) / SHOTS * w.track.main.n))
			var p := w.track.main.pts[i] + Vector3.UP * 3.0
			cam.look_at_from_position(p, p + w.track.main.tan[i] * 10.0)
			for f in 2: await process_frame
			await RenderingServer.frame_post_draw
			calls.append(int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)))
			tris.append(int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)))
		print("%-18s %6d ms | %5d %5d | %8d %8d" % [data.id, t, calls.reduce(func(x: int, y: int) -> int: return x + y) / SHOTS, calls.max(), tris.reduce(func(x: int, y: int) -> int: return x + y) / SHOTS, tris.max()])
		v.free(); cam.free()
		w.free_refs()
		await process_frame
	quit()

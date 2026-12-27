extends SceneTree
## Fotografa la gara vera (serve uno schermo, anche finto). Uso: -s tests/foto.gd -- cartella qualita pista:secondi[:dietro|alto|lato] ...

func _init() -> void:
	run()

func run() -> void:
	await process_frame
	Catalog.ensure()
	var a := OS.get_cmdline_user_args()
	Settings.v.quality = int(a[1])
	Settings.v.standings = false
	root.size = Vector2i(1600, 720)
	for spec in a.slice(2):
		var q := spec.split(":")
		var r := Race.new()
		root.add_child(r)
		seed(5)
		r.start({"track": int(q[0]), "character": 8, "kart": 0, "cc": "150"})
		r.set_physics_process(false)
		r.set_process(false)
		var pilot := BotDriver.new()
		while r.world.time < float(q[1]):
			var ins := []
			for i in r.world.karts.size():
				ins.append((pilot if i == r.mine else r.drivers[i]).think(r.world.karts[i], r.world))
			r.world.step(ins)
			r.effects.play(r.me().events)
			for v in r.views:
				v.push()
			if r.world.time > float(q[1]) - 1.5: # gli ultimi istanti si disegnano: particelle, scie, telecamera
				r._process(1.0 / 60.0)
				if r.world.tick % 3 == 0:
					await process_frame
		if q.size() > 3: # evento forzato, per vedere un effetto
			r.me().call(q[3], 5.0)
			r.effects.play(0)
			for n in 24:
				r._process(1.0 / 60.0)
				await process_frame
		var k := r.me()
		var way: String = q[2] if q.size() > 2 else ""
		var f := KartSim.dir(k.yaw)
		var s := Vector3(-f.z, 0, f.x)
		match way:
			"alto": r.cam.look_at_from_position(k.pos - f * 26 + Vector3(0, 20, 0), k.pos + f * 14)
			"lato": r.cam.look_at_from_position(k.pos + s * 5.0 + f * 3.2 + Vector3(0, 2.0, 0), k.pos + Vector3(0, 0.8, 0))
			"fronte": r.cam.look_at_from_position(k.pos + f * 5.5 + s * 1.6 + Vector3(0, 1.7, 0), k.pos + Vector3(0, 0.9, 0))
			"bordo": r.cam.look_at_from_position(k.pos + s * 6.0 + Vector3(0, 2.2, 0), k.pos + s * 26.0 + f * 16 + Vector3(0, 1.5, 0))
			"sole": r.cam.look_at_from_position(k.pos + Vector3(0, 3.2, 0), k.pos + Vector3(0, 3.2, 0) + r.track_view.get_node("Sole").global_transform.basis.z * Vector3(1, 0.35, 1) * 20)
		for n in 8:
			await process_frame
		var knobs := OS.get_environment("FOTO_SOLE") # prove sull'ombra: "proprieta=valore;..." una foto per ogni gruppo separato da |
		if knobs != "":
			var num := 0
			for group in knobs.split("|"):
				for pair in group.split(";"):
					var kv := pair.split("=")
					r.track_view.get_node("Sole").set(kv[0], float(kv[1]))
				for n in 3: await process_frame
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("%s/sole_%d.png" % [a[0], num])
				num += 1
		await RenderingServer.frame_post_draw
		var name_ := "%s/%s_%s%s.png" % [a[0], r.world.track.data.id, q[1], "_" + way if way else ""]
		root.get_texture().get_image().save_png(name_)
		print("foto ", name_)
		r.queue_free()
		await process_frame
	quit()

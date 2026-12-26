extends SceneTree
## Fotogrammi di gara senza scheda grafica: docs/gara_N.png. Uso: -- pista secondi...

func _init() -> void:
	run()

func run() -> void:
	await process_frame
	Catalog.ensure()
	var a := OS.get_cmdline_user_args()
	var r := Race.new()
	root.add_child(r)
	r.set_physics_process(false)
	r.start({"track": int(a[0]), "character": 8, "kart": 0, "cc": "150"})
	r.world.items.on = true
	var bots: Array = r.drivers
	for n in range(1, a.size()):
		while r.world.time < float(a[n]):
			var ins := []
			for i in r.world.karts.size():
				ins.append(bots[i].think(r.world.karts[i], r.world))
			r.world.step(ins)
			for v in r.views:
				v.push()
			r._process(1.0 / 60.0)
		var look: Dictionary = r.world.track.data.look
		var sun := Basis.from_euler(Vector3(deg_to_rad(look.sole[0]), deg_to_rad(look.sole[1]), 0)).z
		var img := Preview.shot(r, r.cam.global_transform, r.cam.fov, 960, 442, [Color(look.cielo), Color(look.orizzonte)], sun, Color(look.orizzonte), look.nebbia)
		img.save_png("res://docs/gara_%d.png" % n)
	r.queue_free()
	await process_frame
	quit()

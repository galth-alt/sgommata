extends SceneTree
## Misura il peso di ogni pista: tempi di costruzione e di calcolo, e quanto la scheda grafica deve disegnare lungo un giro. Uso: -s tests/misure.gd

func _init() -> void: run()

func run() -> void:
	await process_frame
	Catalog.ensure()
	print("pista              tracciato  scenario | chiamate media/max | triangoli media/max | calcolo 8 kart, impronta della gara")
	for data: Dictionary in Catalog.tracks:
		var a := Time.get_ticks_usec()
		var w := RaceWorld.new(data, 1)
		var b := Time.get_ticks_usec()
		var v := TrackView.new(); root.add_child(v); v.build(w)
		var c := Time.get_ticks_usec()
		var seen := _lap(v, w)
		v.free()
		var bots: Array[BotDriver] = []
		for i in 8:
			w.add_kart(Catalog.characters[i], Catalog.karts[i], "150")
			var d := BotDriver.new(); d.skill = 0.85 - i * 0.08; bots.append(d)
		var steps := 2400
		var t := Time.get_ticks_usec()
		for s in steps:
			var ins := []
			for i in 8: ins.append(bots[i].think(w.karts[i], w))
			w.step(ins)
		t = Time.get_ticks_usec() - t
		var mark := []
		for k in w.karts: mark.append(k.snapshot())
		print("%-18s %6d ms %6d ms | %5d %5d | %7d %7d | %.3f ms  %x" % [data.id, (b - a) / 1000, (c - b) / 1000, seen[0], seen[1], seen[2], seen[3], t / 1000.0 / steps, hash(mark)])
		w.free_refs()
	quit()

## Conta cio' che entra nell'inquadratura da 24 punti della pista (senza ombre).
func _lap(v: Node3D, w: RaceWorld) -> Array:
	var cam := Camera3D.new(); root.add_child(cam); cam.fov = 75; cam.far = 900
	var list := []
	for g: GeometryInstance3D in v.find_children("*", "GeometryInstance3D", true, false):
		var mesh: Mesh = null; var n := 1
		if g is MeshInstance3D: mesh = g.mesh
		elif g is MultiMeshInstance3D: mesh = g.multimesh.mesh; n = g.multimesh.instance_count
		if mesh == null or not g.is_visible_in_tree(): continue
		var tris := 0
		for s in mesh.get_surface_count():
			var arr := mesh.surface_get_arrays(s)
			var ix: Variant = arr[Mesh.ARRAY_INDEX]
			tris += (ix.size() if ix != null and ix.size() > 0 else arr[Mesh.ARRAY_VERTEX].size()) / 3
		var box: AABB = mesh.get_aabb()
		if g is MultiMeshInstance3D:
			var spots: Array = g.get_meta("spots", []) # senza schermo il MultiMesh non conserva le posizioni
			if spots.is_empty(): continue
			box = spots[0] * mesh.get_aabb()
			for x: Transform3D in spots: box = box.merge(x * mesh.get_aabb())
		list.append([g.global_transform * box, tris * n, g.visibility_range_end])
	var out := [0, 0, 0, 0]; const SHOTS := 24
	for q in SHOTS:
		var i := w.track.main.wrap_i(int(float(q) / SHOTS * w.track.main.n))
		var p := w.track.main.pts[i] + Vector3.UP * 3.0
		cam.look_at_from_position(p, p + w.track.main.tan[i] * 10.0)
		var planes := cam.get_frustum()
		var calls := 0; var tris := 0
		for e: Array in list:
			var box: AABB = e[0]
			if e[2] > 0.0 and box.get_center().distance_to(p) > e[2]: continue
			var hit := true
			for pl: Plane in planes:
				if pl.is_point_over(box.get_support(-pl.normal)): hit = false; break
			if hit: calls += 1; tris += e[1]
		out[0] += calls; out[2] += tris; out[1] = maxi(out[1], calls); out[3] = maxi(out[3], tris)
	out[0] /= SHOTS; out[2] /= SHOTS
	cam.free()
	return out

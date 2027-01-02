extends SceneTree
## Gli elementi spettacolari delle mappe (art/meraviglie.gd, art/lucciole.gd) non entrano mai nella strada ne' nelle scorciatoie.

const FREE := 2.0 ## metri minimi dal muretto
const TALL := 9.0 ## cio' che sta piu' in alto passa sopra la strada senza disturbare

var bad := 0

func check(ok: bool, what: String) -> void:
	bad += int(not ok)
	print(("  ok   " if ok else "  FALLITA  ") + what)

func _init() -> void:
	run()

func run() -> void:
	await process_frame
	Catalog.ensure()
	for data: Dictionary in Catalog.tracks:
		var w := RaceWorld.new(data, 1)
		var v := TrackView.new()
		root.add_child(v)
		v.build(w)
		var t := w.track
		for name: String in ["Meraviglia", "Lucciole"]:
			var spot := v.find_child(name, true, false)
			if spot == null: continue
			for n: Node in spot.find_children("*", "MeshInstance3D", true, false):
				var m := n as MeshInstance3D
				var mat := m.material_override as ShaderMaterial
				if mat and mat.get_shader_parameter("raggio") != null: continue # vola: la forma vera la fa la scheda grafica, ben sopra la strada
				var near := _gap(t, m)
				check(near > FREE, "%-18s %s: a %.1f m dalla strada" % [data.id, m.name, near])
		v.free()
		w.free_refs()
	print("PROVE FALLITE: %d" % bad)
	quit(bad)

## Distanza minima fra il modello e il bordo di una strada, contando solo cio' che sta alla sua altezza. Si guardano anche i punti dentro i triangoli grandi.
func _gap(t: TrackPath, m: MeshInstance3D) -> float:
	var cells := {} # punti della strada divisi in caselle, per cercare in fretta
	const SIDE := 40.0
	for st: TrackPath.Strip in [t.main] + t.branches:
		for i in range(0, st.n, 2):
			var p := st.pts[i]
			var key := Vector2i(floori(p.x / SIDE), floori(p.z / SIDE))
			if not cells.has(key): cells[key] = []
			cells[key].append([p, st.limit + TrackView.WALL])
	var best := 99.0
	for s in m.mesh.get_surface_count():
		var a := m.mesh.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] else PackedInt32Array(range(v.size()))
		for q in range(0, idx.size(), 3):
			var x := m.transform * v[idx[q]]; var y := m.transform * v[idx[q + 1]]; var z := m.transform * v[idx[q + 2]]
			var parts := clampi(ceili(maxf(x.distance_to(y), maxf(y.distance_to(z), z.distance_to(x))) / 6.0), 1, 24)
			for i in parts + 1:
				for j in parts + 1 - i:
					var p := x + (y - x) * (float(i) / parts) + (z - x) * (float(j) / parts)
					var c := Vector2i(floori(p.x / SIDE), floori(p.z / SIDE))
					for dx in [-1, 0, 1]:
						for dz in [-1, 0, 1]:
							for r: Array in cells.get(c + Vector2i(dx, dz), []):
								var o: Vector3 = r[0]
								if p.y > o.y - 1.0 and p.y < o.y + TALL: best = minf(best, Vector2(p.x - o.x, p.z - o.z).length() - float(r[1]))
	return best

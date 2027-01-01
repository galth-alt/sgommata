class_name CourseRelief
extends RefCounted
## Terreno collinare: una griglia di altezze che sale verso i tratti alti della pista restando sempre sotto la strada.

const GRID := 8.0
const CELL := 32.0
const REACH := 91.0
var origin := Vector2.ZERO
var nx := 0
var nz := 0
var base_y := 0.0
var heights := PackedFloat32Array()
var mesh: ArrayMesh
var harbor: Harbor ## se presente, sul mare non c'e' terreno
var buckets := {}
var tops: Dictionary[Vector2i, Vector2] = {}

func build(t: TrackPath, y: float, color: Color) -> void:
	base_y = y + 0.035
	var lo := Vector2(INF, INF); var hi := Vector2(-INF, -INF)
	for st: TrackPath.Strip in [t.main] + t.branches:
		for i in range(0, st.n, 2):
			var p := st.pts[i]
			p.y = st.low(i) # sotto una curva inclinata il terreno deve restare sotto il bordo basso
			var v := Vector2(p.x, p.z)
			lo = lo.min(v); hi = hi.max(v)
			var key := Vector2i(floori(v.x / CELL), floori(v.y / CELL))
			if not buckets.has(key): buckets[key] = PackedVector4Array()
			buckets[key].append(Vector4(p.x, p.y, p.z, st.limit))
			tops[key] = tops.get(key, Vector2(-INF, 0.0)).max(Vector2(p.y, st.limit + GRID * 1.6 + 4.0))
	origin = Vector2(floorf((lo.x - REACH - 12) / GRID), floorf((lo.y - REACH - 12) / GRID)) * GRID
	nx = ceili((hi.x + REACH + 12 - origin.x) / GRID) + 1
	nz = ceili((hi.y + REACH + 12 - origin.y) / GRID) + 1
	var rows: Array[PackedFloat32Array] = []
	rows.resize(nz)
	var job := WorkerThreadPool.add_group_task(func(z: int) -> void: # una riga per volta, su piu' processori
		var row := PackedFloat32Array()
		row.resize(nx)
		for x in nx: row[x] = _field(origin + Vector2(x, z) * GRID)
		rows[z] = row, nz, -1, true)
	WorkerThreadPool.wait_for_group_task_completion(job)
	heights.clear()
	for row in rows: heights.append_array(row)
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	verts.resize(nx * nz); cols.resize(nx * nz)
	for z in nz:
		for x in nx:
			var v := origin + Vector2(x, z) * GRID
			var i := z * nx + x
			var h := heights[i]
			verts[i] = Vector3(v.x, h, v.y)
			cols[i] = color.lerp(color.lightened(0.13), clampf((h - base_y) / 60.0, 0.0, 1.0))
	var norms := PackedVector3Array()
	norms.resize(verts.size())
	for z in nz:
		for x in nx:
			var i := z * nx + x
			var west := heights[z * nx + maxi(0, x - 1)]
			var east := heights[z * nx + mini(nx - 1, x + 1)]
			var north := heights[maxi(0, z - 1) * nx + x]
			var south := heights[mini(nz - 1, z + 1) * nx + x]
			norms[i] = Vector3(west - east, 2.0 * GRID, north - south).normalized()
	var idx := PackedInt32Array()
	for z in nz - 1:
		for x in nx - 1:
			var i := z * nx + x
			var a := i; var b := i + 1; var c := i + nx; var d := i + nx + 1
			if maxf(maxf(heights[a], heights[b]), maxf(heights[c], heights[d])) < base_y + 0.12:
				continue
			idx.append_array([a, b, c, b, d, c])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts; arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols; arrays[Mesh.ARRAY_INDEX] = idx
	mesh = ArrayMesh.new()
	if not idx.is_empty(): mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	buckets.clear(); tops.clear()

func _field(v: Vector2) -> float:
	if harbor and (harbor.wet(v) or harbor.side(v, GRID * 1.8) != 0): # riva piatta: la fa Harbor
		return base_y
	var key := Vector2i(floori(v.x / CELL), floori(v.y / CELL))
	var raised := base_y
	var cap := INF
	for dz in range(-3, 4):
		for dx in range(-3, 4):
			var slot := key + Vector2i(dx, dz)
			if not buckets.has(slot): continue
			var top := tops[slot] # x = quota piu' alta della casella, y = distanza sotto cui la strada fa da tetto
			var gx := maxf(maxf(slot.x * CELL - v.x, v.x - (slot.x + 1) * CELL), 0.0)
			var gz := maxf(maxf(slot.y * CELL - v.y, v.y - (slot.y + 1) * CELL), 0.0)
			var gap := gx * gx + gz * gz
			if gap > REACH * REACH or (gap > top.y * top.y and top.x - 2.0 <= raised): continue # non cambierebbe nulla
			var list: PackedVector4Array = buckets[slot]
			for q in list:
				var ds := Vector2(q.x - v.x, q.z - v.y).length_squared()
				if ds > REACH * REACH: continue
				var edge := q.w + GRID * 1.6 + 3.0
				if q.y - 2.0 <= raised and ds > edge * edge + 1.0: continue
				var d := sqrt(ds)
				if d < edge:
					cap = minf(cap, q.y - 2.0)
				var rise := maxf(q.y - 2.0 - base_y, 0.0)
				var w := 1.0 - smoothstep(edge, REACH, d)
				raised = maxf(raised, base_y + rise * w)
	return maxf(base_y, minf(raised, cap))

func height_at(v: Vector2) -> float:
	var f := (v - origin) / GRID
	var x := floori(f.x); var z := floori(f.y)
	if x < 0 or z < 0 or x >= nx - 1 or z >= nz - 1: return base_y
	var u := f.x - x; var w := f.y - z
	var i := z * nx + x
	var a := heights[i]; var b := heights[i + 1]; var c := heights[i + nx]; var d := heights[i + nx + 1]
	if u + w <= 1.0: return a + (b - a) * u + (c - a) * w
	return d + (c - d) * (1.0 - u) + (b - d) * (1.0 - w)

func footprint(v: Vector2, r: float) -> Vector2:
	var h := height_at(v)
	var lo := h; var hi := h
	for i in 12:
		var a := float(i) * TAU / 12
		var y := height_at(v + Vector2(cos(a), sin(a)) * r)
		lo = minf(lo, y); hi = maxf(hi, y)
	return Vector2(lo, hi)

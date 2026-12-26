class_name Preview
## Disegnatore minimo su CPU: serve a controllare forme, colori e inquadrature senza scheda grafica. Niente particelle, ombre o bagliore.

static func shot(root: Node, cam: Transform3D, fov: float, w: int, h: int, sky: Array, sun: Vector3, fog: Color, dens: float) -> Image:
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	for y in h:
		var cc: Color = (sky[1] as Color).lerp(sky[0], clampf(1.0 - float(y) / (h * 0.5), 0, 1))
		for x in w:
			img.set_pixel(x, y, cc)
	var z := PackedFloat32Array()
	z.resize(w * h)
	z.fill(1e9)
	var inv := cam.affine_inverse()
	var f := h * 0.5 / tan(deg_to_rad(fov) * 0.5)
	for m: Node in root.find_children("*", "VisualInstance3D", true, false):
		if not (m as Node3D).is_visible_in_tree():
			continue
		if m is MeshInstance3D and m.mesh:
			var far: float = m.visibility_range_end
			if far > 0.0 and (m.global_transform * m.mesh.get_aabb()).get_center().distance_to(cam.origin) > far: continue
			_mesh(img, z, m.mesh, m.material_override, inv * m.global_transform, m.global_transform.basis, Color.WHITE, f, w, h, sun, fog, dens)
		elif m is MultiMeshInstance3D:
			for x: Transform3D in m.get_meta("spots", []): # senza GPU il MultiMesh non conserva le posizioni
				var t := x
				var q := inv * t.origin
				if q.z < 20.0 and q.length() < 320.0:
					_mesh(img, z, m.multimesh.mesh, m.material_override, inv * t, t.basis, Color(0.6, 0.6, 0.65) if m.multimesh.use_colors else Color.WHITE, f, w, h, sun, fog, dens)
	return img

static func _mesh(img: Image, zb: PackedFloat32Array, mesh: Mesh, mat: Material, t: Transform3D, wb: Basis, tint: Color, f: float, w: int, h: int, sun: Vector3, fog: Color, dens: float) -> void:
	for s in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var nn: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var col: PackedColorArray = a[Mesh.ARRAY_COLOR] if a[Mesh.ARRAY_COLOR] else PackedColorArray()
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] else PackedInt32Array(range(v.size()))
		var base := Color.WHITE
		var lit := true
		var both := false
		if mat is StandardMaterial3D:
			base = mat.albedo_color.clamp()
			lit = mat.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED
			both = mat.cull_mode == BaseMaterial3D.CULL_DISABLED
			if mat.transparency != 0:
				base.a = minf(base.a, 0.5)
		elif mat is ShaderMaterial:
			base = mat.get_meta("preview", Color.WHITE)
			lit = mat.get_meta("lit", true)
			both = true
		var nb := wb.inverse().transposed()
		var cv := PackedVector3Array()
		for q in v:
			cv.append(t * q)
		for i in range(0, ix.size(), 3):
			var poly := []
			var tri: Array[Vector3] = [cv[ix[i]], cv[ix[i + 1]], cv[ix[i + 2]]]
			if tri[0].z > -0.3 and tri[1].z > -0.3 and tri[2].z > -0.3:
				continue
			for k in 3: # taglio sul piano vicino
				var p0: Vector3 = tri[k]
				var p1: Vector3 = tri[(k + 1) % 3]
				if p0.z <= -0.3:
					poly.append(p0)
				if (p0.z <= -0.3) != (p1.z <= -0.3):
					poly.append(p0.lerp(p1, (-0.3 - p0.z) / (p1.z - p0.z)))
			var c := base * tint
			if col.size() > 0:
				c = c * (col[ix[i]] + col[ix[i + 1]] + col[ix[i + 2]]) / 3.0
			if lit:
				var n := (nb * (nn[ix[i]] + nn[ix[i + 1]] + nn[ix[i + 2]])).normalized()
				var l := 0.5 + 0.55 * maxf(n.dot(sun), 0.0) + 0.08 * n.y
				c = Color(c.r * l, c.g * l, c.b * l)
			var dist := -(tri[0].z + tri[1].z + tri[2].z) / 3.0
			c = c.lerp(fog, 1.0 - exp(-dens * maxf(dist, 0.0))).clamp()
			for k in range(1, poly.size() - 1):
				_fill(img, zb, poly[0], poly[k], poly[k + 1], c, base.a, both, f, w, h)

static func _fill(img: Image, zb: PackedFloat32Array, a: Vector3, b: Vector3, c: Vector3, col: Color, alpha: float, both: bool, f: float, w: int, h: int) -> void:
	var A := Vector2(w * 0.5 + a.x * f / -a.z, h * 0.5 - a.y * f / -a.z)
	var B := Vector2(w * 0.5 + b.x * f / -b.z, h * 0.5 - b.y * f / -b.z)
	var C := Vector2(w * 0.5 + c.x * f / -c.z, h * 0.5 - c.y * f / -c.z)
	var ar := (B - A).cross(C - A)
	if absf(ar) < 0.01 or (ar < 0.0 and not both): # y in basso: orario = positivo
		return
	var x0 := maxi(int(minf(A.x, minf(B.x, C.x))), 0)
	var x1 := mini(int(maxf(A.x, maxf(B.x, C.x))) + 1, w - 1)
	var y0 := maxi(int(minf(A.y, minf(B.y, C.y))), 0)
	var y1 := mini(int(maxf(A.y, maxf(B.y, C.y))) + 1, h - 1)
	var ia := 1.0 / -a.z
	var ib := 1.0 / -b.z
	var ic := 1.0 / -c.z
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var P := Vector2(x + 0.5, y + 0.5)
			var u := (B - P).cross(C - P) / ar
			var v := (C - P).cross(A - P) / ar
			var q := 1.0 - u - v
			if u < 0.0 or v < 0.0 or q < 0.0:
				continue
			var d := 1.0 / (u * ia + v * ib + q * ic)
			var i := y * w + x
			if d < zb[i]:
				if alpha < 0.99:
					img.set_pixel(x, y, img.get_pixel(x, y).lerp(col, alpha))
				else:
					zb[i] = d
					img.set_pixel(x, y, col)

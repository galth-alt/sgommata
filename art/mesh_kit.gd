class_name MeshKit
extends RefCounted
## Costruisce modelli morbidi da cartone animato fondendo tante forme in una sola mesh con colori per vertice.

var p := PackedVector3Array()
var n := PackedVector3Array()
var c := PackedColorArray()
var idx := PackedInt32Array()
var far: Array[PackedInt32Array] = [] ## stessi vertici, meno triangoli: una lista per ogni misura di FAR; vuoto = nessuna semplificazione
const FAR: Array[float] = [0.12, 0.4, 1.3, 4.0] ## di quanti metri puo' sbagliare la forma semplificata: il motore la usa quando l'errore e' sotto il pixel
static var _toon: ShaderMaterial
static var _toon_far: ShaderMaterial
static var _line: StandardMaterial3D
static var _glow: StandardMaterial3D
static var _flame: StandardMaterial3D
static var _matte: StandardMaterial3D

static func _pw(v: float, e: float) -> float:
	return signf(v) * pow(absf(v), e)

## Dettaglio dei modelli in costruzione: sopra 1 le forme hanno piu' lati e spigoli piu' morbidi. Lo alza KartModel, che poi lo rimette a 1.
static var detail := 1.0
static var _units := {} ## forme gia' calcolate, da spostare e ridimensionare: evita migliaia di potenze a modello

static func _unit(e: float, seg: int, rings: int) -> Array:
	var key := Vector3i(roundi(e * 1000.0), seg, rings)
	if not _units.has(key):
		var v := PackedVector3Array()
		var m := PackedVector3Array()
		for r in rings + 1:
			var la := -PI / 2 + PI * r / rings
			for s in seg + 1:
				var lo := TAU * s / seg
				var cl := cos(la) if r > 0 and r < rings else 0.0
				v.append(Vector3(_pw(cl, e) * _pw(cos(lo), e), _pw(sin(la), e), _pw(cl, e) * _pw(sin(lo), e)))
				m.append(Vector3(_pw(cl, 2 - e) * _pw(cos(lo), 2 - e), _pw(sin(la), 2 - e), _pw(cl, 2 - e) * _pw(sin(lo), 2 - e)))
		_units[key] = [v, m]
	return _units[key]

## Lati dopo il dettaglio, sempre pari.
static func _more(sides: int, least := 6) -> int:
	return sides if detail == 1.0 else maxi(int(roundf(sides * detail * 0.5)) * 2, least)

## Superellissoide: e = 1 uovo, 0.3 scatola con angoli tondi.
func blob(pos: Vector3, size: Vector3, col: Color, e := 0.45, b := Basis.IDENTITY, seg := 14, rings := 8) -> MeshKit:
	var base := p.size()
	var h := size * 0.5
	if detail != 1.0:
		seg = _more(seg)
		rings = _more(rings, 4)
		e = lerpf(e, 1.0, 0.16) # la stessa morbidezza da vicino e da lontano
	var unit := _unit(e, seg, rings)
	var uv: PackedVector3Array = unit[0]
	var un: PackedVector3Array = unit[1]
	for i in uv.size():
		p.append(pos + b * (uv[i] * h))
		n.append((b * (un[i] / h)).normalized())
		c.append(col)
	_grid(base, rings, seg)
	return self

## Solido di rotazione attorno a Y: profilo di punti (raggio, altezza).
func lathe(prof: Array, col: Color, t := Transform3D.IDENTITY, seg := 16) -> MeshKit:
	seg = _more(seg)
	var base := p.size()
	for r in prof.size():
		var a: Vector2 = prof[maxi(r - 1, 0)]
		var z: Vector2 = prof[mini(r + 1, prof.size() - 1)]
		var d := (z - a).normalized()
		for s in seg + 1:
			var lo := TAU * s / seg
			var u := Vector3(cos(lo), 0, sin(lo))
			p.append(t * (u * prof[r].x + Vector3(0, prof[r].y, 0)))
			n.append((t.basis * (u * d.y - Vector3(0, d.x, 0))).normalized())
			c.append(col)
	_grid(base, prof.size() - 1, seg)
	return self

func tube(a: Vector3, z: Vector3, r0: float, r1: float, col: Color, seg := 12) -> MeshKit:
	var d := z - a
	var l := d.length()
	return lathe([Vector2(0, 0), Vector2(r0 * 0.92, 0), Vector2(r0, r0 * 0.1), Vector2(r1, l - r1 * 0.1), Vector2(r1 * 0.92, l), Vector2(0, l)], col, Transform3D(Basis(Quaternion(Vector3.UP, d / l)) if absf(d.normalized().y + 1.0) > 0.001 else Basis(Vector3.RIGHT, PI), a), seg)

func ring(t: Transform3D, r: float, thick: float, col: Color, from := 0.0, to := TAU) -> MeshKit:
	var base := p.size()
	var seg := 18
	for s in seg + 1:
		var a := lerpf(from, to, float(s) / seg)
		var u := Vector3(cos(a), 0, sin(a))
		for k in 9:
			var q := TAU * k / 8
			p.append(t * (u * (r + cos(q) * thick) + Vector3(0, sin(q) * thick, 0)))
			n.append((t.basis * (u * cos(q) + Vector3(0, sin(q), 0))).normalized())
			c.append(col)
	_grid(base, seg, 8)
	return self

func tri(a: Vector3, b: Vector3, z: Vector3, col: Color) -> MeshKit:
	var nn := (z - a).cross(b - a).normalized()
	for v: Vector3 in [a, b, z]:
		idx.append(p.size())
		p.append(v); n.append(nn); c.append(col)
	return self

## Quattro vertici se il quadrilatero e' piano, altrimenti due triangoli con luce propria.
func quad(a: Vector3, b: Vector3, z: Vector3, d: Vector3, col: Color) -> MeshKit:
	var n0 := (z - a).cross(b - a).normalized()
	if n0.dot((d - a).cross(z - a).normalized()) < 0.9999:
		return tri(a, b, z, col).tri(a, z, d, col)
	return _four(a, b, z, d, n0, col)

## Come quad, ma sempre con quattro vertici: per la strada, dove i pezzi sono quasi piani.
func plate(a: Vector3, b: Vector3, z: Vector3, d: Vector3, col: Color) -> void:
	_four(a, b, z, d, (z - a).cross(b - d).normalized(), col)

func _four(a: Vector3, b: Vector3, z: Vector3, d: Vector3, nn: Vector3, col: Color) -> MeshKit:
	var i := p.size()
	p.append(a); p.append(b); p.append(z); p.append(d)
	n.append(nn); n.append(nn); n.append(nn); n.append(nn)
	c.append(col); c.append(col); c.append(col); c.append(col)
	idx.append(i); idx.append(i + 1); idx.append(i + 2)
	idx.append(i); idx.append(i + 2); idx.append(i + 3)
	return self

## Aggiunge una copia di un altro modello, spostata da t.
func add(o: MeshKit, t: Transform3D) -> void:
	var base := p.size()
	var from := idx.size()
	p.append_array(t * o.p)
	n.append_array(Transform3D(t.basis.inverse().transposed() * Basis.from_scale(Vector3.ONE * pow(t.basis.determinant(), 1.0 / 3.0)), Vector3.ZERO) * o.n)
	c.append_array(o.c)
	idx.append_array(o.idx)
	for i in range(from, idx.size()):
		idx[i] += base
	if far.is_empty() and not o.far.is_empty(): # cio' che c'era prima resta intero a ogni distanza
		for l in FAR.size(): far.append(idx.slice(0, from))
	for l in far.size():
		var at := far[l].size()
		far[l].append_array(o.far[l] if not o.far.is_empty() else o.idx)
		for i in range(at, far[l].size()):
			far[l][i] += base

## Prepara le versioni da lontano. Le calcola il motore, in circa un millesimo di secondo a modello.
func simplify() -> MeshKit:
	var maker := ImporterMesh.new()
	maker.add_surface(Mesh.PRIMITIVE_TRIANGLES, _arrays())
	maker.generate_lods(60.0, 25.0, [])
	far.clear()
	for size in FAR:
		var best := idx
		for l in maker.get_surface_lod_count(0):
			if maker.get_surface_lod_size(0, l) <= size: best = maker.get_surface_lod_indices(0, l)
		far.append(best)
	return self

func _arrays() -> Array:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = p; a[Mesh.ARRAY_NORMAL] = n; a[Mesh.ARRAY_COLOR] = c; a[Mesh.ARRAY_INDEX] = idx
	return a

func bounds() -> AABB:
	if p.is_empty():
		return AABB()
	var box := AABB(p[0], Vector3.ZERO)
	for q in p: box = box.expand(q)
	return box

func _grid(base: int, rows: int, cols: int) -> void:
	for r in rows:
		for s in cols:
			var i := base + r * (cols + 1) + s
			_face(i, i + 1, i + cols + 2)
			_face(i, i + cols + 2, i + cols + 1)

func _face(a: int, b: int, z: int) -> void:
	var g := (p[z] - p[a]).cross(p[b] - p[a]) # in Godot il davanti e in senso orario
	if g.length_squared() < 1e-14:
		return
	if g.dot(n[a] + n[b] + n[z]) < 0.0:
		idx.append_array([a, z, b])
	else:
		idx.append_array([a, b, z])

func mesh() -> ArrayMesh:
	var m := ArrayMesh.new()
	if idx.is_empty():
		return m
	var lods := {}
	var last := idx.size()
	for l in far.size():
		if far[l].size() < last * 0.9 and not far[l].is_empty(): # un gradino che non toglie quasi nulla e' solo memoria
			lods[FAR[l]] = far[l]
			last = far[l].size()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _arrays(), [], lods)
	return m

func node(mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh()
	m.material_override = mat
	return m

## Kart, piloti, oggetti: materiali di Materia.KART con contorno scuro.
static func toon() -> ShaderMaterial:
	if _toon == null:
		_line = StandardMaterial3D.new()
		_line.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_line.albedo_color = Color("1a1220")
		_line.cull_mode = BaseMaterial3D.CULL_FRONT
		_line.grow = true
		_line.grow_amount = 0.018
		_toon = Materia.kart()
		_toon.next_pass = _line
	return _toon

## Lo stesso senza contorno, che da lontano e' piu' sottile di un pixel e raddoppierebbe il lavoro.
static func toon_far() -> ShaderMaterial:
	if _toon_far == null:
		_toon_far = Materia.make(Materia.KART)
		Materia._mats.append(_toon_far)
	return _toon_far

static func matte() -> StandardMaterial3D:
	if _matte == null:
		_matte = StandardMaterial3D.new()
		_matte.vertex_color_use_as_albedo = true
		_matte.vertex_color_is_srgb = true
		_matte.roughness = 0.95
	return _matte

static func flame() -> StandardMaterial3D:
	if _flame == null:
		_flame = glow().duplicate()
		_flame.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_flame.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_flame.albedo_color = Color(1.4, 1.4, 1.4, 0.7)
	return _flame

## Si illumina da solo: con il bagliore attivo sembra incandescente.
static func glow() -> StandardMaterial3D:
	if _glow == null:
		_glow = StandardMaterial3D.new()
		_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_glow.vertex_color_use_as_albedo = true
		_glow.vertex_color_is_srgb = true
		_glow.albedo_color = Color(1.7, 1.7, 1.7)
	return _glow

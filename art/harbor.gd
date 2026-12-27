class_name Harbor
extends RefCounted
## Mare e banchine accanto alla pista (dati "mare" in tracks.json: tratto {from, to} con il mare a sinistra, larghezza della riva).
## Il mare e' un poligono in pianta (x, z); la terraferma e' tutto il resto, tagliata lungo la riva.

const DEPTH := 3.0 ## quanto l'acqua sta sotto la terraferma
const FAR := 4000.0

var sea := PackedVector2Array()
var floor_y := 0.0
var box := Rect2()

func _init(t: TrackPath, y: float) -> void:
	floor_y = y
	var d: Dictionary = t.data.mare
	var a := int(float(d.from) * t.main.n); var b := int(float(d.to) * t.main.n)
	var road := PackedVector2Array()
	for i in range(0, t.main.n, 3):
		road.append(flat(t.main.pts[i]))
	road.append(road[0])
	var open := PackedVector2Array()
	for i in range(a, b, 3):
		open.append(flat(t.main.pts[i]))
	var p := open[0]; var q := open[-1]
	open.append_array([Vector2(q.x + 40, q.y + FAR), Vector2(p.x + FAR, q.y + FAR), Vector2(p.x + FAR, p.y - FAR * 0.35)])
	var pieces: Array[PackedVector2Array] = [open]
	for shore in Geometry2D.offset_polyline(road, t.main.limit + float(d.riva), Geometry2D.JOIN_ROUND, Geometry2D.END_ROUND):
		if Geometry2D.is_polygon_clockwise(shore): # contorno interno: il lato dentro al giro resta terra comunque
			continue
		var next: Array[PackedVector2Array] = []
		for piece in pieces:
			next.append_array(Geometry2D.clip_polygons(piece, shore))
		pieces = next
	for piece in pieces:
		if area(piece) > area(sea):
			sea = piece
	box = Rect2(sea[0], Vector2.ZERO)
	for v in sea: box = box.expand(v)

static func flat(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)

static func area(p: PackedVector2Array) -> float:
	var s := 0.0
	for i in p.size():
		s += p[i].cross(p[(i + 1) % p.size()])
	return absf(s) * 0.5

func wet(p: Vector2) -> bool:
	return box.has_point(p) and Geometry2D.is_point_in_polygon(p, sea)

## 1 = cerchio tutto in acqua, 0 = tutto a terra, -1 = a cavallo della riva.
func side(p: Vector2, r: float) -> int:
	if not box.grow(r).has_point(p):
		return 0
	var w := wet(p)
	for i in 8:
		if wet(p + Vector2.from_angle(TAU * i / 8) * r) != w:
			return -1
	return int(w)

## Terraferma piatta e muro della banchina.
func node(size: Rect2, ground: Color) -> Node3D:
	var root := Node3D.new()
	root.name = "Harbor"
	var land := MeshKit.new()
	var r := size.grow(700.0)
	for piece in Geometry2D.clip_polygons(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]), sea):
		var id := Geometry2D.triangulate_polygon(piece)
		for i in range(0, id.size(), 3):
			land.tri(lift(piece[id[i]], 0.02), lift(piece[id[i + 1]], 0.02), lift(piece[id[i + 2]], 0.02), ground)
	for i in land.n.size(): # il verso dei triangoli dipende dal taglio: il suolo guarda sempre in su
		land.n[i] = Vector3.UP
	var m := land.node(Materia.scene())
	m.material_override = Materia.terrain(ground, "porto", true)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(m)
	var quay := MeshKit.new()
	for i in sea.size():
		var a := sea[i]; var b := sea[(i + 1) % sea.size()]
		if a.distance_to(b) > 200.0 or not r.has_point(a): # lati lontani del poligono: mare aperto
			continue
		var into := (b - a).normalized().orthogonal() * 0.9
		if wet((a + b) * 0.5 + into):
			into = -into
		both(quay, lift(a, 0.35), lift(b, 0.35), lift(b, -DEPTH - 1.0), lift(a, -DEPTH - 1.0), Color("cdbfa6"))
		both(quay, lift(a, 0.35), lift(b, 0.35), lift(b + into, 0.35), lift(a + into, 0.35), Color("f3ead6"))
		both(quay, lift(a + into, 0.35), lift(b + into, 0.35), lift(b + into, 0.0), lift(a + into, 0.0), Color("d9ccb2"))
	root.add_child(quay.node(Materia.scene()))
	return root

func lift(p: Vector2, h: float) -> Vector3:
	return Vector3(p.x, floor_y + h, p.y)

static func both(k: MeshKit, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	k.quad(a, b, c, d, col)
	k.quad(d, c, b, a, col)

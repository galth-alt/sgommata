extends SceneTree
## Modelli dei piloti, controllati con i numeri: ogni pezzo deve toccarne un altro, spuntare abbastanza da vedersi senza sfarfallare, e il kart non deve attraversare la testa.
## Uso: ... -s tests/test_piloti.gd [-- tutto]   (tutto = elenca anche i pezzi a posto)

const PROUD := 0.006 ## metri: sotto questa misura un dettaglio e la superficie su cui poggia si contendono gli stessi pixel
var bad := 0
var chatty := false

func check(ok: bool, what: String) -> void:
	bad += int(not ok)
	if not ok or chatty:
		print(("  ok   " if ok else "  FALLITA  ") + what)

## Un pezzo = un solido chiuso (blob, lathe, tube...): vertici, triangoli e riquadro, nel sistema di chi guida.
class Part:
	var p := PackedVector3Array()
	var idx := PackedInt32Array()
	var box := AABB()
	var name := ""
	var shine := false

	func points() -> PackedVector3Array:
		var out := p.duplicate()
		for i in range(0, idx.size(), 3):
			out.append((p[idx[i]] + p[idx[i + 1]] + p[idx[i + 2]]) / 3.0)
		return out

	## Dentro il solido: quante facce attraversa un raggio. Tre raggi, decide la maggioranza.
	func holds(q: Vector3) -> bool:
		if not box.has_point(q):
			return false
		var yes := 0
		for d: Vector3 in [Vector3(1, 0.0137, 0.0071), Vector3(0.0093, 1, 0.0171), Vector3(0.0059, 0.0113, 1)]:
			var hit := 0
			for i in range(0, idx.size(), 3):
				hit += int(Geometry3D.ray_intersects_triangle(q, d, p[idx[i]], p[idx[i + 1]], p[idx[i + 2]]) != null)
			yes += hit % 2
		return yes >= 2

func _init() -> void:
	chatty = "tutto" in OS.get_cmdline_user_args()
	Catalog.ensure()
	Settings.v.quality = 1
	var karts := {} ## una forma di kart per tipo di carrozzeria
	for id: String in ["classico", "rinoceronte", "dunaro", "freccia", "teiera", "forgia"]:
		karts[id] = Catalog.by_id(Catalog.karts, id)
	for ch: Dictionary in Catalog.characters:
		print("== %s" % ch.nome)
		for id: String in karts:
			look(ch, karts[id], id)
	print("PROVE FALLITE: %d" % bad)
	quit(bad)

func look(ch: Dictionary, ka: Dictionary, id: String) -> void:
	var m := KartModel.new()
	m.build(ch, ka)
	var own: Array[Part] = []
	var top: Array[Part] = []
	var car: Array[Part] = []
	for n: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
		if _under(n, m.flames):
			continue
		var t := n.transform
		var q: Node = n.get_parent()
		while q != m:
			t = (q as Node3D).transform * t
			q = q.get_parent()
		var list := split(n, t)
		if m.driver.is_ancestor_of(n):
			own.append_array(list)
			if m.head.is_ancestor_of(n) or (m.tail and m.tail.is_ancestor_of(n)):
				top.append_array(list)
		else:
			car.append_array(list)
	if id == "classico": # il pilota in se' e' uguale su ogni kart
		for a in own:
			var joined := false
			var out := 0
			for v in a.points():
				var deep := false
				for b in own:
					if b != a and b.holds(v):
						deep = true
						break
				out += int(not deep)
				joined = joined or deep
			if not joined: # forse e' l'altro a entrare in questo
				for b in own:
					if b != a and b.box.intersects(a.box):
						for v in b.p:
							if a.holds(v):
								joined = true
								break
					if joined:
						break
			check(joined, "%s %s: staccato dal resto" % [ch.nome, a.name])
			check(out > 0 or a.box.size.length() < 0.08, "%s %s: del tutto nascosto" % [ch.nome, a.name])
			_flicker(ch.nome, a, own)
	for h in top: # testa: niente del kart ci passa attraverso, anche girandola
		for c in car:
			if not c.box.intersects(h.box.grow(0.02)):
				continue
			var inside := 0
			for v in c.p:
				inside += int(h.holds(v))
			check(inside < 5, "%s su %s: %s del kart dentro %s della testa (%d punti)" % [ch.nome, id, c.name, h.name, inside])
	m.free()

## Un pezzo che esce di pochissimo, o che e' sepolto per meno di niente, sfarfalla: conta il punto che sporge di piu'.
func _flicker(who: String, a: Part, own: Array[Part]) -> void:
	for b in own:
		if b == a or not b.box.intersects(a.box) or b.box.size.length() < a.box.size.length() * 1.3:
			continue
		var proud := 0.0
		var shared := false
		for v in a.points():
			if b.holds(v):
				shared = true
				continue
			proud = maxf(proud, _gap(v, b))
		if shared:
			check(proud > PROUD, "%s %s sporge solo %.1f mm da %s" % [who, a.name, proud * 1000.0, b.name])

func _gap(v: Vector3, b: Part) -> float:
	var best := INF
	for i in range(0, b.idx.size(), 3):
		var q := _nearest(v, b.p[b.idx[i]], b.p[b.idx[i + 1]], b.p[b.idx[i + 2]])
		best = minf(best, q.distance_to(v))
		if best < 0.0005:
			break
	return best

static func _nearest(v: Vector3, a: Vector3, b: Vector3, c: Vector3) -> Vector3:
	var n := (b - a).cross(c - a)
	if n.length_squared() > 1e-16:
		n = n.normalized()
		var q := v - n * (v - a).dot(n)
		if (b - a).cross(q - a).dot(n) >= 0.0 and (c - b).cross(q - b).dot(n) >= 0.0 and (a - c).cross(q - c).dot(n) >= 0.0:
			return q
	var best := Geometry3D.get_closest_point_to_segment(v, a, b)
	for s: Array in [[b, c], [c, a]]:
		var q := Geometry3D.get_closest_point_to_segment(v, s[0], s[1])
		if q.distance_squared_to(v) < best.distance_squared_to(v):
			best = q
	return best

func _under(n: Node, list: Array[Node3D]) -> bool:
	for f in list:
		if f.is_ancestor_of(n):
			return true
	return false

## Divide una mesh nei solidi che la compongono: ogni forma di MeshKit ha vertici suoi, messi in fila.
func split(n: MeshInstance3D, t: Transform3D) -> Array[Part]:
	var a := n.mesh.surface_get_arrays(0)
	var p: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var root := PackedInt32Array(range(p.size()))
	var find := func(i: int) -> int:
		while root[i] != i:
			root[i] = root[root[i]]
			i = root[i]
		return i
	var at := {} # le forme chiuse si ricuciono dove i vertici coincidono
	for i in range(0, idx.size(), 3):
		for q in 2:
			var x: int = find.call(idx[i])
			var y: int = find.call(idx[i + q + 1])
			if x != y:
				root[maxi(x, y)] = mini(x, y)
	var out: Array[Part] = []
	var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
	for i in range(0, idx.size(), 3):
		var r: int = find.call(idx[i])
		if not at.has(r):
			at[r] = Part.new()
			out.append(at[r])
			at[r].set_meta("new", {})
		var part: Part = at[r]
		var seen: Dictionary = part.get_meta("new")
		for q in 3:
			var v := idx[i + q]
			if not seen.has(v):
				seen[v] = part.p.size()
				part.p.append(t * p[v])
			part.idx.append(seen[v])
		if part.name == "":
			part.name = c[idx[i]].to_html(false)
	for part in out:
		part.box = AABB(part.p[0], Vector3.ZERO)
		for v in part.p:
			part.box = part.box.expand(v)
		part.name = "[#%s %s %s]" % [part.name, part.box.get_center().snappedf(0.01), part.box.size.snappedf(0.01)]
		part.shine = n.material_override == MeshKit.glow()
	return out

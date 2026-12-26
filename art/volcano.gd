class_name VolcanoScenery
## NON USATO dalla 0.5.8 (sostituito da Landscape): tenuto perche contiene lo scenario di lava animata.
## Scenario di Cuore del Vulcano: mare di lava, vulcano in eruzione, archi di roccia, colonne di basalto, fontane.

static func build(v: TrackView) -> void:
	var t := v.world.track
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var low := int(Settings.v.quality) == 0
	_mountain(v, Vector3(395, v.floor_y - 2, -70), 190, 150, rng)
	_mountain(v, Vector3(-330, v.floor_y - 2, -330), 130, 84, rng)
	var plume := Fx.make("pennacchio")
	v.add_child(plume)
	plume.position = Vector3(395, 140, -70)
	# tre sagome di roccia, ripetute con misure diverse
	for kind in 3:
		var k := MeshKit.new()
		if kind < 2:
			_rock(k, Vector3.ZERO, Vector3(1, 1, 1), Color("40303a") if kind == 0 else Color("55383a"), rng)
		else: # colonne di basalto
			for i in 7:
				var o := Vector3.ZERO if i == 0 else Basis(Vector3.UP, TAU * i / 6) * Vector3(0.36, 0, 0)
				var h := rng.randf_range(0.45, 1.0) if i else 1.1
				k.lathe([Vector2(0.2, -0.5), Vector2(0.2, h - 0.5), Vector2(0.17, h - 0.46), Vector2(0, h - 0.46)], Color("4a3a48").lightened(rng.randf() * 0.12), Transform3D(Basis.IDENTITY, o), 6)
		var spots: Array[Transform3D] = []
		for i in range(kind * 2, t.main.n, 7 if not low else 14):
			for s: float in [-1.0, 1.0]:
				if rng.randf() < 0.35:
					continue
				var p := t.main.pts[i] + t.main.right[i] * s * (t.main.limit + rng.randf_range(4.5, 30))
				if v._near_road(p, t.main.limit + 3.6):
					continue
				var top := t.main.pts[i].y + rng.randf_range(0.5, 7.0)
				var h := top - v.floor_y + 1.5
				var w := rng.randf_range(4, 8) if kind < 2 else rng.randf_range(4, 7)
				spots.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled_local(Vector3(w, h, w)), Vector3(p.x, v.floor_y - 1.0 + h * 0.5, p.z)))
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = k.mesh()
		mm.instance_count = spots.size()
		for i in spots.size():
			mm.set_instance_transform(i, spots[i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.set_meta("spots", spots)
		mi.material_override = MeshKit.matte()
		v.add_child(mi)
	for at: float in [0.16, 0.565, 0.9]:
		_arch(v, at * t.length, rng)
	if not low:
		for at: float in [0.05, 0.2, 0.42, 0.8]:
			var i := t.main.wrap_i(int(at * t.main.n))
			for s: float in [-1.0, 1.0]:
				var p := t.main.pts[i] + t.main.right[i] * s * 21.0
				if not v._near_road(p, t.main.limit + 6.0):
					var f := Fx.make("fontana")
					v.add_child(f)
					f.position = Vector3(p.x, v.floor_y, p.z)
					break

static func _rock(k: MeshKit, at: Vector3, size: Vector3, col: Color, rng: RandomNumberGenerator, rot := 0.0) -> void:
	var seg := 8
	var rings := 5
	var pts := []
	for r in rings + 1:
		var row := []
		var la := -PI / 2 + PI * r / rings
		for s in seg:
			var lo := TAU * s / seg + r * 0.3 + rot
			var j := rng.randf_range(0.78, 1.12)
			row.append(at + Vector3(cos(la) * cos(lo) * j, sin(la) * rng.randf_range(0.88, 1.05), cos(la) * sin(lo) * j) * size * 0.5)
		pts.append(row)
	for r in rings:
		for s in seg:
			var a: Vector3 = pts[r][s]
			var b: Vector3 = pts[r][(s + 1) % seg]
			var c: Vector3 = pts[r + 1][(s + 1) % seg]
			var d: Vector3 = pts[r + 1][s]
			# in basso la roccia prende la luce della lava
			var warm := col.lerp(Color("b3401c"), clampf(0.55 - float(r) / rings, 0, 1)).lightened(rng.randf() * 0.07)
			_out(k, a, b, c, at, warm)
			_out(k, a, c, d, at, warm)

static func _out(k: MeshKit, a: Vector3, b: Vector3, c: Vector3, center: Vector3, col: Color) -> void:
	if (c - a).cross(b - a).dot((a + b + c) / 3.0 - center) < 0.0:
		k.tri(a, c, b, col)
	else:
		k.tri(a, b, c, col)

static func _mountain(v: TrackView, at: Vector3, r: float, h: float, rng: RandomNumberGenerator) -> void:
	var k := MeshKit.new()
	var g := MeshKit.new()
	var seg := 40
	var rows := 12
	var pts := []
	for y in rows + 1:
		var f := float(y) / rows
		var row := []
		for s in seg:
			var a := TAU * s / seg
			var rr := lerpf(r, r * 0.17, pow(f, 0.62)) * (1.0 + 0.09 * sin(a * 7.0 + y * 0.35) + rng.randf_range(-0.03, 0.03))
			row.append(Vector3(cos(a) * rr, f * h + (rng.randf_range(-3, 5) if y == rows else 0.0), sin(a) * rr))
		pts.append(row)
	for y in rows:
		for s in seg:
			var a: Vector3 = pts[y][s]
			var b: Vector3 = pts[y][(s + 1) % seg]
			var c: Vector3 = pts[y + 1][(s + 1) % seg]
			var d: Vector3 = pts[y + 1][s]
			var stream := (s + int(sin(y * 0.9 + s / 8) * 1.4)) % 8 == 0 and y > (s / 8) % 4
			var f := float(y) / rows
			var col := Color("ff9a2a").lerp(Color("ff4a14"), 1.0 - f) if stream else Color("35242c").lerp(Color("6b3a34"), f * 0.6).lightened(rng.randf() * 0.05)
			var into := g if stream else k
			_out(into, a, b, c, Vector3(0, -h, 0), col)
			_out(into, a, c, d, Vector3(0, -h, 0), col)
	g.lathe([Vector2(0, h * 0.965), Vector2(r * 0.19, h * 0.975)], Color("ffb52e"), Transform3D.IDENTITY, 20)
	for q: Array in [[k, MeshKit.matte()], [g, MeshKit.glow()]]:
		var m: MeshInstance3D = q[0].node(q[1])
		m.position = at
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		v.add_child(m)

static func _arch(v: TrackView, s: float, rng: RandomNumberGenerator) -> void:
	var t := v.world.track
	var i := t.main.wrap_i(int(s / t.main.step))
	var r := t.main.right[i]
	var o := t.main.pts[i]
	var k := MeshKit.new()
	var half := t.main.limit + 2.6
	for q in 13:
		var a := PI * q / 12.0
		var p := o + r * -cos(a) * half + Vector3(0, sin(a) * 10.5 - (2.0 if q in [0, 12] else 0.0), 0)
		_rock(k, p, Vector3.ONE * rng.randf_range(4.0, 5.2), Color("4b343a"), rng, q)
	for sd: float in [-1.0, 1.0]:
		var p := o + r * sd * (half + 0.8)
		var h := p.y - v.floor_y + 3.0
		_rock(k, Vector3(p.x, p.y - h * 0.5 + 1.0, p.z), Vector3(6, h + 2, 6), Color("4b343a"), rng)
	v.add_child(k.node(MeshKit.matte()))

## Ostacoli della pista: roccia incandescente e getto di lava.
static func lapillo(o: Dictionary) -> Node3D:
	var n := Node3D.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var k := MeshKit.new()
	_rock(k, Vector3.ZERO, Vector3.ONE * float(o.r) * 2.1, Color("4a2a26"), rng)
	var g := MeshKit.new()
	for i in 9:
		var d := Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()
		g.blob(d * float(o.r) * 0.93, Vector3.ONE * rng.randf_range(0.3, 0.6), Color("ff8a1f"), 1.0, Basis.IDENTITY, 7, 5)
	var ball := Node3D.new()
	ball.name = "Rotola"
	ball.add_child(k.node(MeshKit.toon()))
	ball.add_child(g.node(MeshKit.glow()))
	n.add_child(ball)
	n.add_child(Fx.make("fuoco"))
	return n

static func geyser(o: Dictionary) -> Node3D:
	var n := Node3D.new()
	var h: float = o.h
	var k := MeshKit.new()
	k.lathe([Vector2(float(o.r) * 1.5, -h * 0.5), Vector2(float(o.r) * 0.95, -h * 0.5 + 0.7), Vector2(float(o.r) * 0.6, -h * 0.5 + 0.8)], Color("4a2a26"), Transform3D.IDENTITY, 14)
	n.add_child(k.node(MeshKit.toon()))
	var g := MeshKit.new()
	g.lathe([Vector2(float(o.r) * 0.62, -h * 0.5 + 0.6), Vector2(float(o.r) * 0.42, 0.2), Vector2(float(o.r) * 0.55, h * 0.4), Vector2(0, h * 0.62)], Color("ff9a2a"), Transform3D.IDENTITY, 14)
	n.add_child(g.node(MeshKit.glow()))
	var f := Fx.make("fontana")
	f.scale_amount_max = 0.7; f.scale_amount_min = 0.3; f.initial_velocity_max = 7.0; f.initial_velocity_min = 4.0
	n.add_child(f)
	return n

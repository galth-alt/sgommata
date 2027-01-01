extends SceneTree
## Geometria: raggio minimo, distanza fra tratti vicini, pendenza. Disegna docs/piste.png.

func _init() -> void:
	Catalog.ensure()
	var img := Image.create(1750, 1140, false, Image.FORMAT_RGB8)
	img.fill(Color("15182a"))
	var idx := 0
	var bad := 0
	for d: Dictionary in Catalog.tracks:
		var t := TrackPath.new(d)
		var m := t.main
		var kmax := 0.0
		var slope := 0.0
		var gap := INF
		var gap_at := Vector3.ZERO
		for i in m.n:
			kmax = maxf(kmax, absf(m.curv[i]))
			if not t.stunt_edge(i * m.step) and not _cliff(t, i * m.step):
				slope = maxf(slope, absf(m.pts[m.wrap_i(i + 1)].y - m.pts[i].y) / m.step)
			for j in range(i + 1, m.n):
				var arc := mini(j - i, m.n - j + i) * m.step
				var q := m.pts[i] - m.pts[j]
				var l := Vector2(q.x, q.z).length()
				if arc > 70.0 and absf(q.y) < 5.0 and l < gap:
					gap = l
					gap_at = m.pts[i]
		var good := 1.0 / kmax > m.limit + 1.0 and gap > m.limit * 2.0 + 1.0 and slope < 0.25
		bad += int(not good)
		print("%-20s %5.0f m  raggio min %4.1f  distanza min %5.1f %s  pendenza max %2.0f%%  %s" % [d.id, m.length, 1.0 / kmax, gap, gap_at, slope * 100, "ok" if good else "DA CORREGGERE"])
		draw(img, t, Vector2i(idx % 5 * 350, idx / 5 * 380))
		idx += 1
	img.save_png("res://docs/piste.png")
	quit(bad)

## Il dirupo sotto una grande rampa: ci si vola sopra, puo' essere ripido quanto vuole.
static func _cliff(t: TrackPath, s: float) -> bool:
	return t.soar(s) > 0.0 and t.soar(s - 75.0) == 0.0

func draw(img: Image, t: TrackPath, o: Vector2i) -> void:
	var r := Rect2(t.main.pts[0].x, t.main.pts[0].z, 0, 0)
	for p in t.main.pts:
		r = r.expand(Vector2(p.x, p.z))
	var k := minf(310.0 / r.size.x, 340.0 / r.size.y)
	for b in t.branches:
		strip(img, b, Color("ffc93c"), o, r, k)
	strip(img, t.main, Color(t.data.look.orizzonte), o, r, k)
	for ob: Dictionary in t.data.obstacles:
		dot(img, t.point(float(ob.at) * t.length), 3, Color.RED, o, r, k)
	for p: Dictionary in t.pads:
		dot(img, t.point(p.s, p.lat), 3, Color("19c0ff"), o, r, k)
	for p: Dictionary in t.ramps:
		dot(img, t.point(p.s), 3, Color("30d060"), o, r, k)
	dot(img, t.point(0), 5, Color.BLACK, o, r, k)

func strip(img: Image, s: TrackPath.Strip, c: Color, o: Vector2i, r: Rect2, k: float) -> void:
	for p in s.pts:
		dot(img, p, int(s.half * k), c, o, r, k)

func dot(img: Image, p: Vector3, rad: int, c: Color, o: Vector2i, r: Rect2, k: float) -> void:
	var q := (Vector2(p.x, p.z) - r.position) * k
	img.fill_rect(Rect2i(o + Vector2i(20, 20) + Vector2i(q) - Vector2i(rad, rad), Vector2i(rad, rad) * 2), c)

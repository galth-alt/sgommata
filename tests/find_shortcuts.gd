extends SceneTree
## Cerca per ogni pista con tagli la scorciatoia migliore e scrive data/shortcuts.json; poi python3 tools/make_curve.py --tagli la mette in data/tracks.json.

func _init() -> void:
	Catalog.ensure()
	var out := {}
	for d: Dictionary in Catalog.tracks:
		if d.get("solo_pista", false):
			continue
		d.shortcuts = []
		var t := TrackPath.new(d)
		var best := {}
		var score := 0.0
		for a in range(4, 90, 1):
			for w in range(7, 24, 1):
				if a + w > 96:
					break
				var b := t.make_branch(a / 100.0, (a + w) / 100.0, "taglio", false)
				var gain := b.span - b.length
				var ratio := b.length / b.span
				if ratio > 0.8 or ratio < 0.5 or gain < score or gain > 130.0 or not bends(b) or not ok(t, t.make_branch(a / 100.0, (a + w) / 100.0, "taglio")):
					continue
				score = gain
				best = {"from": a / 100.0, "to": (a + w) / 100.0, "surface": "taglio"}
		print("%-20s lungh %4d m  guadagno %3d m  %s" % [d.id, t.length, score, best])
		out[d.id] = [] if best.is_empty() else [best]
	var f := FileAccess.open("res://data/shortcuts.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(out, " ") + "\n")
	quit()

func bends(b: TrackPath.Strip) -> bool:
	for c in b.curv:
		if absf(c) > 1.0 / 14.0:
			return false
	return true

func ok(t: TrackPath, b: TrackPath.Strip) -> bool:
	for z: Array in [[b.from_s, 14.0], [b.from_s + b.span, 14.0]]: # niente rampe agli innesti
		for r: Dictionary in t.ramps:
			if absf(wrapf(z[0] - r.s, -t.length / 2, t.length / 2)) < z[1] + 20.0:
				return false
	var first := -1 # tratto in cui le due strade sono davvero separate: unico, e vicino agli innesti
	var last := -1
	var apart := 0
	var rejoined := false
	var left := false
	var clear := t.main.limit + b.limit + 2.0
	for i in b.n:
		if i > 0 and absf(b.pts[i].y - b.pts[i - 1].y) / b.step > 0.2:
			return false
		var bd := INF
		var bj := 0
		for j in t.main.n:
			var q := t.main.pts[j]
			var l := Vector2(q.x - b.pts[i].x, q.z - b.pts[i].z).length()
			if l < bd:
				bd = l
				bj = j
		var into := fposmod(bj * t.main.step - b.from_s, t.length)
		if bd < t.main.half and (into > b.span + 4.0 and into < t.length - 4.0):
			return false
		if bd > t.main.half + b.half:
			first = i if first < 0 else first
			last = i
			apart += 1
		if bd > clear:
			if rejoined:
				return false
			left = true
		elif left:
			rejoined = true # un solo tratto separato, poi si resta agganciati
		if bd < clear and absf(t.main.pts[bj].y - b.pts[i].y) > 0.8:
			return false
	return left and apart == last - first + 1 and first * b.step < 60.0 and (b.n - last) * b.step < 60.0

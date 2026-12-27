class_name Hideout
## Nasconde le scorciatoie: ciuffi che si attraversano davanti all'ingresso e all'uscita, e altri identici lungo la pista per confondere.

## scenario -> colori, squadratura delle forme (1 = tonda, 0.3 = scatola), altezza
const LOOKS := {
	"palazzi": [["5d8f4e", "74a85c", "4c7a45"], 0.8, 1.9], "scogli": [["4f9a5a", "7dbb68", "3f8450"], 0.85, 1.9], "alberi": [["1f4a32", "2f6a44", "3c7f55"], 0.9, 2.1],
	"pini": [["f2f9fd", "dcebf4", "ffffff"], 1.0, 1.8], "rocce": [["4a3540", "5c434e", "3a2a34"], 0.95, 2.0], "canyon": [["b08a4e", "8f8a4a", "c79a58"], 0.95, 1.9],
	"fabbrica": [["b98a55", "a67845", "cfa069"], 0.3, 1.9], "rovine": [["3f8a4a", "58a552", "2f6f40"], 0.9, 2.1],
}

static func build(t: TrackPath, grid: RoadGrid, scenario: String) -> Node3D:
	var root := Node3D.new()
	root.name = "Hideouts"
	if t.branches.is_empty() or not LOOKS.has(scenario):
		return root
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(t.data.id)) + 5
	var look: Array = LOOKS[scenario]
	for b in t.branches.size():
		var st := t.branches[b]
		for from_end: bool in [false, true]:
			var k := MeshKit.new()
			for q in st.n: # primo punto in cui il taglio e' uscito dalla strada
				var i := st.n - 1 - q if from_end else q
				if grid.near(0, st.pts[i], t.main.limit + 1.2, -4.0, 4.0):
					continue
				for row in 3:
					var j := st.wrap_i(i + (-row if from_end else row))
					_row(k, st.pts[j], st.right[j], st.limit + 1.4, look, rng, row * 0.35)
				break
			if not k.idx.is_empty():
				root.add_child(k.node(Materia.scene()))
	# ciuffi finti, fuori dai muretti: visti da lontano sono uguali a quelli veri
	var fake := MeshKit.new()
	var count := int(t.length / 105.0)
	for n in count:
		var i := t.main.wrap_i(int((n + 0.5) / count * t.main.n))
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		var p := t.main.pts[i] + t.main.right[i] * side * (t.main.limit + 2.6)
		var clear := true
		for b in t.branches.size():
			clear = clear and not grid.near(b + 1, p, t.branches[b].limit + 5.0, -4.0, 4.0)
		for m in t.main.n: # non deve invadere un altro tratto della pista
			if absi(m - i) > 12 and absi(m - i) < t.main.n - 12 and Vector2(t.main.pts[m].x - p.x, t.main.pts[m].z - p.z).length() < t.main.limit + 6.0:
				clear = false
				break
		if clear:
			_row(fake, p, t.main.tan[i], 4.4, look, rng, 0.0)
	if not fake.idx.is_empty():
		root.add_child(fake.node(Materia.scene()))
	return root

static func _row(k: MeshKit, at: Vector3, across: Vector3, half: float, look: Array, rng: RandomNumberGenerator, lift: float) -> void:
	var count := int(ceilf(half * 2.0 / 1.25))
	for i in count + 1:
		var h: float = float(look[2]) * rng.randf_range(0.8, 1.15) + lift * 0.4
		var w := rng.randf_range(1.6, 2.1)
		var p := at + across * lerpf(-half, half, float(i) / count) + Vector3(0, h * 0.34, 0)
		var c := Color(look[0][rng.randi() % 3])
		if look[1] < 0.5:
			k.blob(p, Vector3(w, h, w), Materia.di(c, Materia.LEGNO), look[1], Basis(Vector3.UP, rng.randf() * TAU), 9, 6)
		else:
			Forme.foliage(k, p, Vector3(w, h, w), c, 9, 6)

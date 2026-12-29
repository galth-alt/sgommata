extends SceneTree
## Strisce dello scatto: su ogni pista e nei due versi chi ci passa sopra parte, chi passa accanto no, e non stanno in curva ne' sopra i cubi.

var bad := 0

func check(ok: bool, what: String) -> void:
	bad += int(not ok)
	print(("ok      " if ok else "FALLITA ") + what)

## Massimo scatto di un kart che percorre dritto il tratto della striscia, a lat metri dal centro.
func ride(t: Dictionary, pad: Dictionary, lat: float) -> float:
	var w := RaceWorld.new(t, 1)
	w.add_kart(Catalog.characters[8], Catalog.karts[0], "150")
	w.items.on = false
	w.items.boxes.clear()
	w.tick = 240
	var k := w.karts[0]
	k.place(pad.s - 12.0, lat)
	k.speed = 22.0
	var top := 0.0
	for q in 80:
		var i := KartInput.new()
		i.gas = true
		k.yaw = atan2(-k.loc.tan.x, -k.loc.tan.z)
		k.vyaw = k.yaw
		w.step([i])
		top = maxf(top, k.strip)
	w.free_refs()
	return top

func _init() -> void:
	Catalog.ensure()
	for data: Dictionary in Catalog.tracks:
		for way in 2:
			if way == 1 and not Twists.reversible(data):
				continue
			var t := data if way == 0 else Twists.backwards(data)
			var path := TrackPath.new(t)
			var taken := 0
			var clean := 0
			var straight := true
			var apart := true
			for p: Dictionary in path.pads:
				taken += int(ride(t, p, p.lat) > 0.5)
				clean += int(ride(t, p, -p.lat) <= 0.0)
				for q in 12:
					straight = straight and absf(path.main.curv[path.main.wrap_i(int((p.s + q * 2.0) / path.main.step))]) < 1.0 / 30.0
				for x: float in t.item_rows:
					apart = apart and absf(wrapf(p.s + p.len * 0.5 - x * path.length, -path.length * 0.5, path.length * 0.5)) > 8.0
			var n := path.pads.size()
			check(n >= 4 and taken == n and clean == n and straight and apart, "%-18s %s: %d strisce, scatto preso %d, lato libero %d" % [t.id, ["normale  ", "contrario"][way], n, taken, clean])
	print("PROVE FALLITE: %d" % bad)
	quit(bad)

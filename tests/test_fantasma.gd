extends SceneTree
## Fantasma dell'allenamento: fra un punto registrato e l'altro deve seguire la curva vera e muoversi senza strappi, a ogni cilindrata.

var bad := 0

func check(ok: bool, what: String) -> void:
	bad += int(not ok)
	print(("  ok   " if ok else "  FALLITA  ") + what)

func _init() -> void:
	Catalog.ensure()
	for cc: String in ["150", "1000"]:
		for t: int in [0, 4]:
			follow(t, cc)
	print("PROVE FALLITE: %d" % bad)
	quit(bad)

func follow(t: int, cc: String) -> void:
	var w := RaceWorld.new(Catalog.tracks[t], 3)
	w.endless = true
	w.items.boxes.clear()
	w.add_kart(Catalog.karts[0], cc)
	var d := BotDriver.new()
	var g := Ghost.new()
	var real := PackedVector3Array() # dove il kart era davvero, a ogni passo
	for n in 60 * 40:
		w.step([d.think(w.karts[0], w)])
		if w.time >= 0.0:
			g.record(w.karts[0])
			real.append(w.karts[0].pos)
	var far := 0.0 ## quanto si stacca dal giro vero
	var jerk := 0.0 ## quanto cambia lo spostamento fra un fotogramma e il dopo (a 120 al secondo)
	var flat := 0.0 ## lo stesso scarto unendo i punti con linee dritte
	var was := Vector3.ZERO
	var step := Vector3.ZERO
	for q in range(240, (real.size() - 20) * 2):
		var f := q * 0.5 / Ghost.EVERY
		var p := Ghost.at(g._now, f).origin
		var i := int(f) * Ghost.EVERY
		if q % 2 == 0:
			far = maxf(far, p.distance_to(real[q / 2]))
			flat = maxf(flat, real[i].lerp(real[i + Ghost.EVERY], f - int(f)).distance_to(real[q / 2]))
		if q > 241:
			jerk = maxf(jerk, (p - was - step).length())
		step = p - was
		was = p
	# sui dislivelli il kart si stacca e ricade di netto: li' la curva puo' scostarsi qualche centimetro piu' delle linee dritte
	check(far < 0.4 and far < flat + 0.1 and jerk < 0.1, "%-16s %4s cc: scarto massimo %.2f m (con linee dritte %.2f m), strappo massimo %.3f m" % [Catalog.tracks[t].id, cc, far, flat, jerk])
	g.free()
	w.free_refs()

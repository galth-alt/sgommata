extends SceneTree
## Griglia di partenza: abbastanza spazio fra un kart e l'altro su ogni pista, anche in venti, e nessuno che parta su una rampa, contro un ostacolo o in un taglio.

const AHEAD := 8.0 ## metri minimi dal kart davanti nella stessa fila (in curva, dentro, si accorcia)
const CLEAR := 7.5 ## e da quello di fianco

var bad := 0

func check(ok: bool, what: String) -> void:
	bad += int(not ok)
	print(("  ok   " if ok else "  FALLITA  ") + what)

func _init() -> void:
	Catalog.ensure()
	for t: Dictionary in Catalog.tracks:
		for n: int in [Modes.FIELD, Modes.CROWD]:
			line_up(t, n)
	print("PROVE FALLITE: %d" % bad)
	quit(bad)

func line_up(t: Dictionary, n: int) -> void:
	var w := RaceWorld.new(t)
	for i in n:
		w.add_kart(Catalog.karts[i], "150", n)
	var near := INF
	var ahead := INF
	var faults := []
	for i in w.karts.size():
		var k := w.karts[i]
		for j in i:
			near = minf(near, k.pos.distance_to(w.karts[j].pos))
		if i > 1:
			ahead = minf(ahead, k.pos.distance_to(w.karts[i - 2].pos))
		if absf(k.loc.lat) > w.track.main.half - 1.0 or k.loc.branch >= 0:
			faults.append("%d fuori strada" % i)
		for r: Dictionary in w.track.ramps:
			var d := fposmod(k.loc.s - (float(r.s) - float(r.len)), w.track.length)
			if d < float(r.len) + 3.0 or d > w.track.length - 2.0:
				faults.append("%d su una rampa" % i)
		for o: Dictionary in t.obstacles:
			for q in 40: # si muovono: si guarda un po' di tempo prima e dopo il via
				if k.pos.distance_to(w.track.obstacle_pos(o, q * 0.25 - 3.0)) < float(o.r) + 2.0:
					faults.append("%d contro un ostacolo" % i)
					break
	check(near > CLEAR and ahead > AHEAD and faults.is_empty(), "%-18s in %2d: in fila a %.1f m, di fianco a %.1f m, ultimo a %.0f m dalla linea %s" % [t.id, n, ahead, near, -w.karts[-1].progress, faults])
	w.free_refs()

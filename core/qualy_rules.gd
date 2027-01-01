class_name QualyRules
extends RefCounted
## Qualifica del Gran Premio: ognuno gira come se fosse da solo (niente urti, scie ne' cubi) e conta solo il giro piu' veloce.

const LAPS := 3
const SIDE := 1.9 ## metri fra un kart e quello accanto al via, se la strada basta
var world: WeakRef
var left := 0.0 ## non serve qui: la fotografia di rete lo chiede a tutte le regole
var best := PackedFloat32Array() ## giro piu' veloce di ogni kart; -1 = ancora nessuno

func _init(w: RaceWorld) -> void:
	world = weakref(w)
	w.alone = true
	w.race_laps = LAPS
	w.items.on = false
	w.items.boxes.clear()
	var first := float(Catalog.phys.griglia.primo)
	var n := w.karts.size()
	var gap := minf(SIDE, (w.track.main.half * 2.0 - 2.4) / maxf(n - 1, 1.0))
	for i in n: # tutti in fila sulla stessa linea: nessuno ha un primo giro piu' corto, e si vedono tutti
		var k := w.karts[i]
		k.place(-first, (i - (n - 1) * 0.5) * gap)
		k.progress = -first
		best.append(-1.0)

func step(_dt: float) -> void:
	var w: RaceWorld = world.get_ref()
	for i in w.karts.size():
		if w.karts[i].events & KartSim.Ev.LAP:
			var t := w.lap_times(i)[-1]
			best[i] = t if best[i] < 0.0 else minf(best[i], t)

## Davanti il giro migliore; chi non ne ha ancora uno sta dietro, secondo la strada fatta.
func rank(order: Array[int]) -> void:
	var w: RaceWorld = world.get_ref()
	order.sort_custom(func(a: int, b: int) -> bool:
		if (best[a] > 0.0) != (best[b] > 0.0):
			return best[a] > 0.0
		if best[a] != best[b]:
			return best[a] < best[b]
		if best[a] < 0.0 and w.karts[a].progress != w.karts[b].progress:
			return w.karts[a].progress > w.karts[b].progress
		return a < b)

class_name ClockRules
extends RefCounted
## Contro il tempo: si parte con pochi secondi, ogni traguardo intermedio (RaceWorld.CHECKPOINTS a giro) ne aggiunge, sempre meno. Quando finiscono conta la strada fatta.

const START := 5.0 ## oltre al tempo del primo tratto
const EASY := 0.72 ## al primo traguardo il tempo basta andando a questa parte della velocita' massima...
const HARDER := 0.045 ## ...e a ogni traguardo ne serve un po' di piu'

const arena := false
var world: WeakRef
var left := 0.0
var passed := 0
var bonus := 0.0 ## secondi appena guadagnati, per la scritta
var over := false

func _init(w: RaceWorld) -> void:
	world = weakref(w)
	w.endless = true
	left = START + gift(0, w.karts[0].specs.vmax) # le piste lunghe hanno tratti piu' lunghi

func gift(n: int, vmax: float) -> float:
	var w: RaceWorld = world.get_ref()
	return w.track.length / RaceWorld.CHECKPOINTS / (vmax * (EASY + HARDER * n))

func step(dt: float) -> void:
	if over:
		return
	var w: RaceWorld = world.get_ref()
	var k := w.karts[0]
	left = maxf(left - dt, 0.0)
	while k.best_cp > passed:
		bonus = gift(passed, k.specs.vmax)
		left += bonus
		passed += 1
		k.events |= KartSim.Ev.GATE
	if left <= 0.0:
		over = true
		k.finish_time = w.time
		k.events |= KartSim.Ev.FINISH

## Metri percorsi.
func distance() -> float:
	var w: RaceWorld = world.get_ref()
	return maxf(w.karts[0].progress, 0.0)

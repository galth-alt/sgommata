class_name ArenaRules
extends RefCounted
## Regole dell'arena, Battaglia: 3 palloncini a testa. Decide solo l'host.
## Agli altri telefoni arrivano `out` e `lives` di ogni kart e il tempo in `left` (net/snap.gd).

const LIVES := 3
const MATCH := 180.0 ## durata massima di una battaglia
## Oggetti che in un'arena hanno senso, con i loro pesi.
const ITEMS := {"peperino": 2.0, "tris": 1.0, "saponetta": 3.0, "copertone": 5.0, "calabrone": 3.0, "bolla": 1.5, "discosfera": 0.7, "torta": 0.8}

const arena := true
var world: WeakRef
var left := MATCH ## tempo che resta
var hits := PackedInt32Array() ## palloncini fatti scoppiare agli altri
var gone: Array[int] = [] ## eliminati, dal primo
var over := false

func _init(w: RaceWorld) -> void:
	world = weakref(w)
	hits.resize(w.karts.size())
	w.only = ITEMS
	for i in w.karts.size(): # tutt'intorno, nei due versi
		var s := w.track.length * i / w.karts.size()
		w.karts[i].place(s, (-1.0 if i % 2 == 0 else 1.0) * w.track.main.half * 0.35)
		w.karts[i].progress = s
		if i % 2:
			w.karts[i].yaw = wrapf(w.karts[i].yaw + PI, -PI, PI)
			w.karts[i].vyaw = w.karts[i].yaw
		w.karts[i].lives = LIVES

func alive() -> Array[int]:
	var out: Array[int] = []
	var w: RaceWorld = world.get_ref()
	for i in w.karts.size():
		if not w.karts[i].out:
			out.append(i)
	return out

func step(dt: float) -> void:
	if over:
		return
	var w: RaceWorld = world.get_ref()
	left = maxf(left - dt, 0.0)
	for i in alive():
		var k := w.karts[i]
		if k.events & KartSim.Ev.SPIN and k.spin > 0.0:
			k.lives -= 1
			if k.struck >= 0 and k.struck != i:
				hits[k.struck] += 1
			if k.lives <= 0:
				_leave(i)
		k.struck = -1
	over = alive().size() <= 1 or left <= 0.0

func _leave(i: int) -> void:
	var w: RaceWorld = world.get_ref()
	w.karts[i].out = true
	w.karts[i].speed = 0.0
	w.karts[i].lives = 0
	w.items.drop(w.karts[i])
	gone.append(i)

## Prima chi e' ancora dentro (piu' palloncini, poi piu' colpi messi a segno), poi gli eliminati dall'ultimo al primo.
func rank(order: Array[int]) -> void:
	var w: RaceWorld = world.get_ref()
	order.sort_custom(func(a: int, b: int) -> bool:
		var x := w.karts[a]
		var y := w.karts[b]
		if x.out != y.out:
			return y.out
		if x.out:
			return gone.find(a) > gone.find(b)
		if x.lives != y.lives:
			return x.lives > y.lives
		if hits[a] != hits[b]:
			return hits[a] > hits[b]
		return a < b)

## Verso dove puntare per raggiungere un kart senza sbattere contro il centro dell'arena: dritto se e' vicino, altrimenti girando dalla parte piu' corta.
static func toward(t: TrackPath, from: TrackPath.Loc, to: TrackPath.Loc, at: Vector3) -> Vector3:
	var ds := wrapf(to.s - from.s, -t.length * 0.5, t.length * 0.5)
	if absf(ds) < t.main.half * 0.8:
		return at
	return t.point(from.s + signf(ds) * 13.0, lerpf(from.lat, to.lat, 0.3))

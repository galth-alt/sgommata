class_name ArenaRules
extends RefCounted
## Regole delle arene: Battaglia (3 palloncini a testa) e Bomba (chi ce l'ha quando scoppia e' fuori). Decide solo l'host.
## Agli altri telefoni arrivano `out`, `lives` e `bomb` di ogni kart e il tempo in `left` (net/snap.gd).

const LIVES := 3
const MATCH := 180.0 ## durata massima di una battaglia
const FUSE := [24.0, 13.0] ## miccia della prima e dell'ultima bomba
const CALM := 1.0 ## dopo un passaggio la bomba non cambia mano per un attimo
const REST := 2.5 ## fra uno scoppio e la bomba seguente
## Oggetti che in un'arena hanno senso, con i loro pesi.
const ITEMS := {"peperino": 2.0, "tris": 1.0, "saponetta": 3.0, "copertone": 5.0, "calabrone": 3.0, "bolla": 1.5, "discosfera": 0.7, "torta": 0.8}
const ITEMS_BOMB := {"peperino": 3.0, "tris": 2.0, "saponetta": 3.0, "copertone": 3.0, "calabrone": 2.0, "torta": 1.0}

const arena := true
var world: WeakRef
var kind := "battaglia"
var left := MATCH ## battaglia: tempo che resta. Bomba: miccia
var hits := PackedInt32Array() ## palloncini fatti scoppiare agli altri
var gone: Array[int] = [] ## eliminati, dal primo
var over := false
var _calm := 0.0
var _rest := 0.0
var rng := RandomNumberGenerator.new()

func _init(w: RaceWorld, k: String, sd: int) -> void:
	world = weakref(w)
	kind = k
	rng.seed = sd
	hits.resize(w.karts.size())
	w.only = ITEMS if k == "battaglia" else ITEMS_BOMB
	for i in w.karts.size(): # tutt'intorno, nei due versi
		var s := w.track.length * i / w.karts.size()
		w.karts[i].place(s, (-1.0 if i % 2 == 0 else 1.0) * w.track.main.half * 0.35)
		w.karts[i].progress = s
		if i % 2:
			w.karts[i].yaw = wrapf(w.karts[i].yaw + PI, -PI, PI)
			w.karts[i].vyaw = w.karts[i].yaw
		w.karts[i].lives = LIVES if k == "battaglia" else 0
	if k == "bomba":
		_arm()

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
	if kind == "battaglia":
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
	else:
		_bomb(w, dt)
	over = alive().size() <= 1 or (kind == "battaglia" and left <= 0.0)

func _bomb(w: RaceWorld, dt: float) -> void:
	if _rest > 0.0:
		_rest -= dt
		if _rest <= 0.0:
			_arm()
		return
	left = maxf(left - dt, 0.0)
	_calm -= dt
	var who := holder()
	if who < 0:
		return
	if _calm <= 0.0:
		for t: Vector2i in w.touches:
			if t.x == who or t.y == who:
				var to := t.y if t.x == who else t.x
				w.karts[who].bomb = false
				w.karts[to].bomb = true
				w.karts[who].invuln = maxf(w.karts[who].invuln, CALM)
				w.karts[who].add_boost(0.7) # chi se ne libera scappa
				_calm = CALM
				return
	if left <= 0.0:
		w.karts[who].bomb = false
		_leave(who)
		_rest = REST

## Consegna una bomba nuova a uno di quelli rimasti.
func _arm() -> void:
	var w: RaceWorld = world.get_ref()
	var who := alive()
	if who.size() < 2:
		return
	w.karts[who[rng.randi_range(0, who.size() - 1)]].bomb = true
	left = lerpf(FUSE[0], FUSE[1], clampf(gone.size() / maxf(w.karts.size() - 2.0, 1.0), 0.0, 1.0))
	_calm = CALM

func holder() -> int:
	var w: RaceWorld = world.get_ref()
	for i in w.karts.size():
		if w.karts[i].bomb:
			return i
	return -1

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

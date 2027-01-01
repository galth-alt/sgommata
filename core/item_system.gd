class_name ItemSystem
extends RefCounted
## Cubi, oggetti in mano e corpi in pista (trappole, colpi, girandola). Decide solo l'host; i client ricevono lo stato gia' deciso.
##
## Per aggiungere un oggetto: una voce in data/items.json; se il suo "uso" e' nuovo, una funzione _usa_<uso> qui e, se lascia un corpo in pista,
## una _muovi_<uso>. Poi icona, modello e suono (game/item_icons.gd, game/item_art.gd, tools/make_audio.py). tests/test_items.gd controlla che non manchi nulla.
## Probabilita': core/item_odds.gd. Forme di collisione: core/item_hit.gd. Cosa succede a chi viene colpito: core/kart_sim.gd.

const BOX_R := 1.05
const BOX_TALL := 2.4
const ROULETTE := 1.2
const MAX_TRAPS := 24
const DROP := 14.0 ## m/s con cui un oggetto lanciato in salto torna a terra

var world: RaceWorld
var rng := RandomNumberGenerator.new()
var on := true
var boxes: Array = [] ## {pos, wait, by}: by = chi l'ha preso per ultimo
var late := {} ## kart -> quanti secondi fa e' la pista che vede il suo giocatore (ospiti in rete)
var things: Array = [] ## corpi in pista: {id, kind, pos, owner, arm, ttl, fase, target...}
var last := {} ## kart -> ultimo oggetto pescato
var ready_at := {} ## oggetto -> ora da cui si puo' di nuovo pescare
var _next := 0
var _was := PackedVector3Array() ## posizioni dei kart al passo prima

func _init(w: RaceWorld, sd: int) -> void:
	world = w
	rng.seed = sd
	for at: float in w.track.data.item_rows:
		for l: float in [-0.66, -0.22, 0.22, 0.66]:
			boxes.append({"pos": w.track.point(at * w.track.length, l * w.track.main.half), "wait": 0.0, "by": -1, "s": at * w.track.length, "lat": l * w.track.main.half})

func step(inputs: Array, dt: float) -> void:
	if not on:
		return
	if _was.size() != world.karts.size():
		_was.resize(world.karts.size())
		for i in world.karts.size():
			_was[i] = world.karts[i].pos
	for i in world.karts.size(): # chi e' stato rimesso in pista non ha "percorso" il salto
		if _was[i].distance_squared_to(world.karts[i].pos) > 16.0:
			_was[i] = world.karts[i].pos
	_boxes(dt)
	for i in world.karts.size():
		_hand(i, inputs[i], dt)
	for q in range(things.size() - 1, -1, -1):
		if not _thing(things[q], dt):
			things[q].via = true
	things = things.filter(func(t: Dictionary) -> bool: return not t.via)
	for i in world.karts.size():
		_was[i] = world.karts[i].pos

# ---------- cubi e mano ----------

func _boxes(dt: float) -> void:
	for b: Dictionary in boxes:
		b.wait = maxf(b.wait - dt, 0.0)
		if b.wait > 1e-06:
			_shared(b)
			continue
		b.wait = 0.0
		var at: Vector3 = b.pos
		for i in world.karts.size():
			var k := world.karts[i]
			if absf(k.pos.x - at.x) > 4.0 or absf(k.pos.z - at.z) > 4.0 or k.lost() or not ItemHit.kart(k, _was[i], at, at, BOX_R, BOX_TALL):
				continue
			b.wait = float(Catalog.phys.item_box_respawn)
			b.by = i
			_draw(i)
			break

func _draw(i: int) -> void:
	var k := world.karts[i]
	if k.item < 0 and k.finish_time < 0.0:
		give(i, roll(i))
		k.roulette = ROULETTE

## Cubo appena preso da un altro: chi gioca da ospite sul suo schermo lo vede ancora, quindi se ci passa sopra vale anche per lui.
func _shared(b: Dictionary) -> void:
	var gone := float(Catalog.phys.item_box_respawn) - float(b.wait)
	var at: Vector3 = b.pos
	for i: int in late:
		if i != b.by and i < world.karts.size() and gone <= minf(late[i], float(Catalog.phys.item_box_late)):
			var k := world.karts[i]
			if k.item < 0 and not k.lost() and ItemHit.kart(k, _was[i], at, at, BOX_R, BOX_TALL):
				_draw(i)

func _hand(i: int, inp: KartInput, dt: float) -> void:
	var k := world.karts[i]
	k.roulette = maxf(k.roulette - dt, 0.0)
	if k.golden > 0.0:
		k.golden -= dt
		if k.golden <= 0.0:
			drop(k)
	if k.rocket > 0.0:
		_leash(i)
	if inp.item and not k.held_item and k.item >= 0 and k.roulette <= 0.0 and k.spin <= 0.0 and k.rocket <= 0.0 and k.finish_time < 0.0 and not k.lost():
		use(i, inp.brake)
	k.held_item = inp.item

## La Gazzosa fa recuperare, non vincere: chi la usa frena quando arriva alle spalle del primo, prende la sua andatura e l'effetto finisce li', senza sorpassarlo ne' toccarlo.
func _leash(i: int) -> void:
	var p := Catalog.phys
	var k := world.karts[i]
	var first: KartSim = null
	for j in world.karts.size():
		var o := world.karts[j]
		if j != i and o.finish_time < 0.0 and (first == null or o.progress > first.progress):
			first = o
	if first == null: # in gara c'e' solo lui: nessuno da raggiungere
		k.leash = 0.0
		return
	var pace_ := clampf(first.speed, 0.0, first.specs.vmax * float(p.boost_speed))
	var behind := maxf(float(p.rocket_gap), pace_ * float(p.rocket_gap_time))
	var gap := first.progress - k.progress - behind
	if gap <= 0.0:
		k.rocket = minf(k.rocket, float(p.rocket_calm) + 0.01)
	# quanto si puo' andare forte potendo ancora frenare in tempo; mai fermi, neanche dietro a un primo in testacoda
	k.leash = maxf(pace_ + (sqrt(2.0 * float(p.rocket_brake) * k.specs.push * gap) if gap > 0.0 else gap), k.specs.vmax * 0.5)
	if first.progress < k.progress: # gia' primo
		k.leash = k.specs.vmax

func roll(i: int) -> int:
	return ItemOdds.pick(ItemOdds.weights(world, i, self), rng.randf())

func give(i: int, kind: int) -> void:
	var it: Dictionary = Catalog.items[kind]
	world.karts[i].item = kind
	world.karts[i].item_n = int(it.n)
	last[i] = kind
	if it.has("attesa"):
		ready_at[kind] = world.time + float(it.attesa)

func drop(k: KartSim) -> void:
	k.item = -1; k.item_n = 0; k.golden = 0.0

func use(i: int, back: bool) -> void:
	var k := world.karts[i]
	var kind := k.item
	var it: Dictionary = Catalog.items[kind]
	k.events |= KartSim.Ev.ITEM
	if it.uso != "dorato":
		k.item_n -= 1
		if k.item_n <= 0:
			drop(k)
	call("_usa_" + str(it.uso), i, kind, it, back)

# ---------- un uso per funzione ----------

func _usa_turbo(i: int, _kind: int, _it: Dictionary, _back: bool) -> void:
	world.karts[i].mushroom()

func _usa_dorato(i: int, _kind: int, it: Dictionary, _back: bool) -> void:
	var k := world.karts[i]
	if k.golden <= 0.0:
		k.golden = it.durata
	k.mushroom()

func _usa_scudo(i: int, _kind: int, it: Dictionary, _back: bool) -> void:
	world.karts[i].shield = it.durata

func _usa_razzo(i: int, _kind: int, it: Dictionary, _back: bool) -> void:
	world.karts[i].ride(it.durata)

func _usa_lucente(i: int, _kind: int, it: Dictionary, _back: bool) -> void:
	world.karts[i].shine(it.durata)

func _usa_rallenta(i: int, _kind: int, it: Dictionary, _back: bool) -> void:
	for k in _ahead(i):
		k.struck = i
		k.strike(it.durata)

func _usa_torta(i: int, _kind: int, it: Dictionary, _back: bool) -> void:
	for k in _ahead(i):
		k.pie(it.durata)

func _usa_trappola(i: int, kind: int, _it: Dictionary, _back: bool) -> void:
	var k := world.karts[i]
	var loc := _loc(k)
	var p := k.pos - KartSim.dir(k.yaw) * 2.6
	world.track.locate(loc, p)
	var over := absf(loc.lat) - (loc.limit - 0.6)
	if over > 0.0: # mai oltre il muro o nel vuoto
		p -= loc.right * signf(loc.lat) * over
	p.y = loc.h
	_add(kind, i, p, {"arm": 0.6})
	var traps := things.filter(func(t: Dictionary) -> bool: return Catalog.items[t.kind].uso == "trappola")
	if traps.size() > MAX_TRAPS:
		things.erase(traps[0])

func _usa_colpo(i: int, kind: int, it: Dictionary, back: bool) -> void:
	_shoot(i, kind, it, -1.0 if back else 1.0)

func _usa_inseguitore(i: int, kind: int, it: Dictionary, _back: bool) -> void:
	_shoot(i, kind, it, 1.0)

func _usa_caccia(i: int, kind: int, it: Dictionary, _back: bool) -> void:
	var k := world.karts[i]
	_add(kind, i, k.pos + Vector3.UP * 1.5, {"ttl": it.durata, "prog": k.progress, "lat": k.loc.lat, "up": 1.5, "t": 0.0, "from": Vector3.ZERO, "goal": Vector3.ZERO})

func _shoot(i: int, kind: int, it: Dictionary, way: float) -> void:
	var k := world.karts[i]
	var d := KartSim.dir(k.yaw) * way
	_add(kind, i, k.pos + d * 2.4, {"dir": d, "loc": _loc(k), "target": _prey(i), "ttl": it.durata, "arm": 0.3})

## Chi punta il Calabrone: in gara il primo avversario davanti, in un'arena il kart piu' vicino, meglio se di fronte.
func _prey(i: int) -> int:
	if world.arena():
		var k := world.karts[i]
		var best := -1
		var bd := INF
		for j in world.karts.size():
			var o := world.karts[j]
			if j != i and not o.lost():
				var to := o.pos - k.pos
				var d := to.length() * (1.0 if to.dot(KartSim.dir(k.yaw)) > 0.0 else 2.5)
				if d < bd:
					bd = d
					best = j
		return best
	for r in range(world.order.find(i) - 1, -1, -1):
		if not world.mates(i, world.order[r]):
			return world.order[r]
	return -1

## Gli avversari ancora in gara davanti a i; in un'arena, tutti gli altri.
func _ahead(i: int) -> Array[KartSim]:
	var out: Array[KartSim] = []
	for j: int in world.order:
		if j == i:
			if world.arena():
				continue
			break
		if world.karts[j].finish_time < 0.0 and not world.karts[j].out and not world.mates(i, j):
			out.append(world.karts[j])
	return out

static func _loc(k: KartSim) -> TrackPath.Loc:
	var l := TrackPath.Loc.new()
	l.branch = k.loc.branch
	l.main_i = k.loc.main_i
	return l

func _add(kind: int, owner: int, pos: Vector3, more := {}) -> void:
	_next = (_next + 1) % 256
	var t := {"id": _next, "kind": kind, "pos": pos, "owner": owner, "arm": 0.0, "ttl": INF, "fase": 0, "target": -1, "via": false}
	t.merge(more, true)
	things.append(t)

func flying(uso: String) -> bool:
	return things.any(func(t: Dictionary) -> bool: return Catalog.items[t.kind].uso == uso)

# ---------- corpi in pista ----------

## Muove un corpo e ne controlla gli urti. Falso = sparisce.
func _thing(t: Dictionary, dt: float) -> bool:
	if t.via:
		return false
	var it: Dictionary = Catalog.items[t.kind]
	var from: Vector3 = t.pos
	t.ttl -= dt
	t.arm -= dt
	if t.ttl <= 0.0 or not call("_muovi_" + str(it.uso), t, it, dt):
		return false
	if it.uso == "caccia": # vola sopra tutti: conta solo la sua esplosione
		return true
	for j in world.karts.size():
		if j == t.owner and (t.arm > 0.0 or it.uso == "inseguitore"): # il calabrone non punge mai chi l'ha liberato
			continue
		if world.mates(t.owner, j):
			continue
		var k := world.karts[j]
		if not k.lost() and absf(k.pos.x - from.x) < 6.0 and absf(k.pos.z - from.z) < 6.0 and ItemHit.kart(k, _was[j], from, t.pos, it.raggio, it.alto):
			k.struck = t.owner
			k.hit()
			return false
	if it.uso != "trappola":
		for o: Dictionary in things: # colpo contro trappola o colpo contro colpo: spariscono entrambi
			var ot: Dictionary = Catalog.items[o.kind]
			if o != t and not o.via and ot.uso != "caccia" and ItemHit.sweep(from - o.pos, t.pos - o.pos, float(it.raggio) + float(ot.raggio), it.alto, ot.alto):
				o.via = true
				return false
		for o: Dictionary in world.track.data.obstacles:
			var op := world.track.obstacle_pos(o, world.time)
			if ItemHit.sweep(from - op, t.pos - op, float(it.raggio) + float(o.r), it.alto, o.h):
				return false
	return true

func _muovi_trappola(_t: Dictionary, _it: Dictionary, _dt: float) -> bool:
	return true

## Rotola dritto e rimbalza sui muri; dove i muri non ci sono, cade.
func _muovi_colpo(t: Dictionary, it: Dictionary, dt: float) -> bool:
	if t.fase == 1:
		t.vy -= 32.0 * dt
		t.pos += (t.dir as Vector3) * float(it.velocita) * world.pace * 0.6 * dt + Vector3.UP * t.vy * dt
		return true
	var loc: TrackPath.Loc = t.loc
	if not _run(t, it, dt):
		if world.track.open:
			t.fase = 1
			t.vy = 0.0
			t.ttl = minf(t.ttl, 1.2)
			return true
		var sd := signf(loc.lat)
		t.pos -= loc.right * (loc.lat - sd * loc.limit)
		var into := (t.dir as Vector3).dot(loc.right) * sd
		if into > 0.0:
			t.dir = (t.dir - loc.right * sd * into * 2.0).normalized()
		loc.lat = sd * loc.limit
	return true

## Segue la strada verso chi precede e negli ultimi metri punta il kart.
func _muovi_inseguitore(t: Dictionary, it: Dictionary, dt: float) -> bool:
	var loc: TrackPath.Loc = t.loc
	var tg: KartSim = world.karts[t.target] if t.target >= 0 else null
	var aim: Vector3
	if tg and not tg.lost() and tg.pos.distance_to(t.pos) < 22.0 and absf(tg.pos.y - (t.pos as Vector3).y) < 5.0:
		aim = tg.pos
	elif tg and world.arena():
		aim = ArenaRules.toward(world.track, loc, tg.loc, tg.pos)
	elif loc.branch >= 0:
		var st := world.track.branches[loc.branch]
		aim = st.pts[mini(loc.i + 6, st.n - 1)] + st.tan[st.n - 1] * (6.0 if loc.i + 6 >= st.n else 0.0)
	else:
		aim = world.track.point(loc.s + 10.0)
	var d := aim - (t.pos as Vector3)
	d.y = 0.0
	if d.length() > 0.1:
		t.dir = d.normalized()
	if not _run(t, it, dt):
		t.pos -= loc.right * (loc.lat - signf(loc.lat) * loc.limit)
	return true

## Avanza lungo dir restando alla quota della strada. Falso = ha superato il bordo.
func _run(t: Dictionary, it: Dictionary, dt: float) -> bool:
	var loc: TrackPath.Loc = t.loc
	var y: float = t.pos.y
	t.pos += (t.dir as Vector3) * float(it.velocita) * world.pace * dt
	world.track.locate(loc, t.pos)
	t.pos.y = maxf(loc.h, y - DROP * dt)
	return absf(loc.lat) <= loc.limit

## Girandola: 0 corre lungo la pista verso il primo, 1 gli resta sopra e avvisa, 2 si tuffa dove sara' fra un attimo.
## Il punto del tuffo e' deciso all'inizio e conta la velocita' normale: uno scatto (o una frenata secca) in quel momento la fa cadere a vuoto.
func _muovi_caccia(t: Dictionary, it: Dictionary, dt: float) -> bool:
	var first := -1
	for j: int in world.order:
		if world.karts[j].finish_time < 0.0 and not world.mates(t.owner, j):
			first = j
			break
	match int(t.fase):
		0:
			t.target = first
			if first < 0 or first == t.owner: # chi l'ha lanciata e' gia' in testa: si spegne
				return false
			var g := world.karts[first]
			var gap: float = g.progress - t.prog
			t.prog += clampf(gap, 0.0, float(it.velocita) * world.pace * dt) # se il primo e' piu' indietro lo aspetta, non torna indietro
			t.lat = move_toward(t.lat, 0.0, 4.0 * dt)
			t.up = move_toward(t.up, 2.4, 3.0 * dt)
			t.pos = world.track.point(t.prog, t.lat) + Vector3.UP * t.up
			if absf(gap) < float(it.aggancio) and not g.lost():
				t.fase = 1
				t.t = it.mira
				t.from = t.pos - g.pos
		1:
			var g := world.karts[t.target]
			if g.lost() or g.finish_time >= 0.0: # bersaglio caduto o arrivato: si riparte dal nuovo primo
				t.fase = 0
				t.prog = g.progress
				t.lat = 0.0
				t.up = float(it.quota)
				return true
			t.t -= dt
			t.from = (t.from as Vector3).lerp(Vector3.UP * float(it.quota), 1.0 - exp(-7.0 * dt))
			t.pos = g.pos + t.from
			if t.t <= 0.0:
				t.fase = 2
				t.t = 0.0
				t.from = t.pos
				t.goal = _where(g, float(it.caduta))
		2:
			t.t += dt / float(it.caduta)
			var f := minf(t.t, 1.0)
			t.pos = (t.from as Vector3).lerp(t.goal, f)
			t.pos.y = lerpf(t.from.y, t.goal.y, f * f)
			if t.t >= 1.0:
				for q in world.karts.size():
					var k := world.karts[q]
					if world.mates(t.owner, q):
						continue
					var d: Vector3 = k.pos - t.goal
					if not k.lost() and absf(d.y) < 3.0 and Vector2(d.x, d.z).length() < float(it.scoppio):
						k.hit(it.danno)
				return false
	return true

func _where(k: KartSim, t: float) -> Vector3:
	var go := clampf(k.speed, 0.0, k.specs.vmax) * t
	return world.track.point(k.loc.s + go, k.loc.lat) if k.loc.branch < 0 else k.pos + KartSim.dir(k.vyaw) * go

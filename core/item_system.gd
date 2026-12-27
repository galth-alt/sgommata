class_name ItemSystem
extends RefCounted
## Cubi, oggetti in mano, trappole e colpi in volo. Decide solo l'host; i client ricevono lo stato gia deciso.

const PICK_R := 1.9
const RESPAWN := 1.5
const ROULETTE := 1.2
const MAX_TRAPS := 24

var world: RaceWorld
var rng := RandomNumberGenerator.new()
var on := true
var boxes: Array = [] ## {pos, wait}
var traps: Array = [] ## {kind, pos, owner, arm}
var shots: Array = [] ## {kind, pos, dir, loc, owner, target, ttl, arm}

func _init(w: RaceWorld, sd: int) -> void:
	world = w
	rng.seed = sd
	for at: float in w.track.data.item_rows:
		for l: float in [-0.66, -0.22, 0.22, 0.66]:
			boxes.append({"pos": w.track.point(at * w.track.length, l * w.track.main.half), "wait": 0.0})

func step(inputs: Array, dt: float) -> void:
	if not on:
		return
	for b: Dictionary in boxes:
		b.wait = maxf(b.wait - dt, 0.0)
		if b.wait > 1e-06:
			continue
		b.wait = 0.0
		var at: Vector3 = b.pos
		for k in world.karts:
			if absf(k.pos.x - at.x) < PICK_R and k.pos.distance_to(at) < PICK_R:
				b.wait = float(Catalog.phys.get("item_box_respawn", RESPAWN))
				if k.item < 0 and k.finish_time < 0.0:
					k.item = roll(world.order.find(world.karts.find(k)))
					k.item_n = int(Catalog.items[k.item].n)
					k.roulette = ROULETTE
				break
	for i in world.karts.size():
		var k := world.karts[i]
		k.roulette = maxf(k.roulette - dt, 0.0)
		if k.golden > 0.0:
			k.golden -= dt
			if k.golden <= 0.0:
				drop(k)
		var inp: KartInput = inputs[i]
		if inp.item and not k.held_item and k.item >= 0 and k.roulette <= 0.0 and k.spin <= 0.0 and k.finish_time < 0.0:
			use(i, inp.brake)
		k.held_item = inp.item
	_traps(dt)
	_shots(dt)

## Chi e indietro riceve oggetti piu forti. In pochi giocatori l'effetto e attenuato.
func roll(rank: int) -> int:
	var f := clampf(float(rank) / maxf(world.karts.size() - 1, 4.0), 0, 1) * 2.0
	var a := mini(int(f), 1)
	var tot := 0.0
	var w := []
	for it: Dictionary in Catalog.items:
		var x := lerpf(it.pesi[a], it.pesi[a + 1], f - a)
		w.append(x)
		tot += x
	var r := rng.randf() * tot
	for i in w.size():
		r -= w[i]
		if r < 0.0:
			return i
	return 0

func drop(k: KartSim) -> void:
	k.item = -1; k.item_n = 0; k.golden = 0.0

func use(i: int, back: bool) -> void:
	var k := world.karts[i]
	var it: Dictionary = Catalog.items[k.item]
	var kind := k.item
	k.events |= KartSim.Ev.ITEM
	if it.uso == "dorato":
		if k.golden <= 0.0:
			k.golden = it.durata
		k.mushroom()
		return
	k.item_n -= 1
	if k.item_n <= 0:
		drop(k)
	var f := KartSim.dir(k.yaw)
	match it.uso:
		"turbo":
			k.mushroom()
		"trappola":
			var p := k.pos - f * 2.6
			p.y = k.loc.h
			traps.append({"kind": kind, "pos": p, "owner": i, "arm": 0.6})
			if traps.size() > MAX_TRAPS:
				traps.pop_front()
		"scudo":
			k.shield = it.durata
		"rallenta":
			for j: int in world.order:
				if j == i:
					break
				world.karts[j].strike(it.durata)
		"colpo", "inseguitore":
			var d := -f if back and it.uso == "colpo" else f
			var l := TrackPath.Loc.new()
			l.branch = k.loc.branch
			l.main_i = k.loc.main_i
			var r := world.order.find(i)
			shots.append({"kind": kind, "pos": k.pos + d * 2.4, "dir": d, "loc": l, "owner": i, "target": world.order[r - 1] if r > 0 else -1, "ttl": it.durata, "arm": 0.3})

func _near(pos: Vector3, owner: int, arm: float, r: float) -> KartSim:
	for j in world.karts.size():
		var k := world.karts[j]
		if not k.lost() and (j != owner or arm <= 0.0) and absf(k.pos.y - pos.y) < 1.6 and Vector2(k.pos.x - pos.x, k.pos.z - pos.z).length() < r:
			return k
	return null

func _traps(dt: float) -> void:
	for q in range(traps.size() - 1, -1, -1):
		var t: Dictionary = traps[q]
		t.arm -= dt
		var k := _near(t.pos, t.owner, t.arm, 1.5)
		if k:
			k.hit()
			traps.remove_at(q)

func _shots(dt: float) -> void:
	for q in range(shots.size() - 1, -1, -1):
		var s: Dictionary = shots[q]
		var it: Dictionary = Catalog.items[s.kind]
		s.ttl -= dt
		s.arm -= dt
		var loc: TrackPath.Loc = s.loc
		if it.uso == "inseguitore":
			var aim: Vector3
			var tg: KartSim = world.karts[s.target] if s.target >= 0 else null
			if tg and tg.pos.distance_to(s.pos) < 22.0:
				aim = tg.pos
			elif loc.branch >= 0:
				var st := world.track.branches[loc.branch]
				aim = st.pts[mini(loc.i + 6, st.n - 1)] + st.tan[st.n - 1] * (6.0 if loc.i + 6 >= st.n else 0.0)
			else:
				aim = world.track.point(loc.s + 10.0)
			var d := aim - (s.pos as Vector3)
			d.y = 0.0
			if d.length() > 0.1:
				s.dir = d.normalized()
		s.pos += s.dir * float(it.velocita) * dt
		world.track.locate(loc, s.pos)
		if absf(loc.lat) > loc.limit:
			var sd := signf(loc.lat)
			s.pos -= loc.right * (loc.lat - sd * loc.limit)
			var into := (s.dir as Vector3).dot(loc.right) * sd
			if into > 0.0:
				s.dir = (s.dir - loc.right * sd * into * 2.0).normalized()
		s.pos.y = loc.h
		var k := _near(s.pos, s.owner, s.arm, 1.7)
		if k:
			k.hit()
		var t := -1
		for x in traps.size(): # un colpo spazza via le trappole
			if (traps[x].pos as Vector3).distance_to(s.pos) < 1.3:
				t = x
		if t >= 0:
			traps.remove_at(t)
		if k or t >= 0 or s.ttl <= 0.0:
			shots.remove_at(q)

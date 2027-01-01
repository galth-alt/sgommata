class_name NetRacer
extends RefCounted
## Lato client: il proprio kart risponde subito (predizione + correzione), gli altri scorrono 100 ms indietro (interpolazione).

const BEHIND := 6.0 ## passi di ritardo per i kart altrui
const TRUST := 0.8 ## secondi entro cui chi ospita conferma un cubo toccato qui

var w: RaceWorld
var mine: int
var watch := false ## si guarda soltanto: nessun kart proprio da prevedere
var seq := 0
var sent: Array = [] ## [seq, comando] non ancora confermati
var snaps: Array = []
var view_tick := -1.0
var things: Array = []
var shift := Vector3.ZERO ## errore visivo da riassorbire
var worst := 0.0 ## per le prove: correzione massima, quante sopra 0,5 m, quante in tutto
var jolts := 0
var taken := 0
var events := 0
var grabbed := {} ## cubo toccato qui e non ancora confermato -> secondi che restano: sparisce subito, senza aspettare la rete
var hope := 0.0 ## finche' > 0 l'oggetto e' in arrivo: si mostra gia' la girandola delle icone

func _init(world: RaceWorld, i: int) -> void:
	w = world
	mine = i

## Il proprio kart, o quello che si guarda, e' passato in questa mappa: i comandi gia' spediti continuano a contare.
func take_over(old: NetRacer, i: int, only_watch: bool) -> void:
	mine = i
	watch = only_watch
	seq = old.seq
	sent = old.sent.duplicate()
	shift = w.karts[i].pos * 0.0

func own_input(inp: KartInput) -> PackedInt32Array:
	seq += 1
	sent.append([seq, inp.pack()])
	if sent.size() > 120:
		sent.pop_front()
	var last := PackedInt32Array()
	for x: Array in sent.slice(-8):
		last.append(x[1])
	return last

## Passo dell'ultima fotografia arrivata; 0 = nessuna.
func seen() -> int:
	return int(snaps[-1].tick) if not snaps.is_empty() else 0

func step(inp: KartInput, data: PackedByteArray) -> void:
	var was := w.karts[mine].pos
	_step(inp, data)
	if not watch:
		_grab(was)

## Cubi toccati dal proprio kart: qui si tolgono e basta, cosa esce lo decide chi ospita.
func _grab(was: Vector3) -> void:
	var k := w.karts[mine]
	hope = maxf(hope - RaceWorld.DT, 0.0) if k.item < 0 else 0.0
	for q: int in grabbed.keys():
		grabbed[q] -= RaceWorld.DT
		if grabbed[q] <= 0.0:
			grabbed.erase(q)
	if w.time < 0.0 or k.lost() or k.finish_time >= 0.0 or was.distance_squared_to(k.pos) > 16.0:
		return
	for q in w.items.boxes.size():
		var b: Dictionary = w.items.boxes[q]
		var at: Vector3 = b.pos
		if b.wait > 0.0 or absf(k.pos.x - at.x) > 4.0 or absf(k.pos.z - at.z) > 4.0 or not ItemHit.kart(k, was, at, at, ItemSystem.BOX_R, ItemSystem.BOX_TALL):
			continue
		b.wait = 1.0
		grabbed[q] = TRUST
		if k.item < 0:
			hope = TRUST

func _step(inp: KartInput, data: PackedByteArray) -> void:
	events = 0
	var k := w.karts[mine]
	var ended := k.finish_time >= 0.0
	w.tick += 1
	if watch:
		var seen := Snap.read(data, w.karts.size(), w.items.boxes.size()) if not data.is_empty() else {}
		if not seen.is_empty() and (snaps.is_empty() or seen.tick > snaps[-1].tick):
			_keep(seen)
			w.tick = seen.tick
			_state(seen)
		if not snaps.is_empty():
			w.time = w.tick * RaceWorld.DT - RaceWorld.COUNTDOWN
		return _others()
	if not data.is_empty():
		var s := Snap.read(data, w.karts.size(), w.items.boxes.size())
		if not s.is_empty() and (snaps.is_empty() or s.tick > snaps[-1].tick):
			_take(s, inp)
			if k.finish_time < 0.0:
				return _others()
	if not ended and k.finish_time < 0.0 and not snaps.is_empty():
		w.time = w.tick * RaceWorld.DT - RaceWorld.COUNTDOWN
		if w.time >= 0.0:
			k.step(inp, RaceWorld.DT)
	_others()

func _keep(s: Dictionary) -> void:
	snaps.append(s)
	if snaps.size() > 30:
		snaps.pop_front()
	for i in s.karts.size(): # cio' che decidono le regole vale subito, anche per il proprio kart
		var bits: int = s.karts[i].powers
		w.karts[i].out = bits >> 4 & 1 != 0
		w.karts[i].lives = bits >> 5 & 3
	if w.rules:
		w.rules.left = s.left
		if w.rules is QualyRules and s.best.size() == w.karts.size():
			w.rules.best = s.best

func _take(s: Dictionary, inp: KartInput) -> void:
	_keep(s)
	events = s.events
	var k := w.karts[mine]
	# confronto alla pari: prima dove saremmo arrivati da soli in questo passo, poi dove dice l'host
	if k.finish_time < 0.0 and snaps.size() > 1 and w.tick * RaceWorld.DT - RaceWorld.COUNTDOWN >= 0.0:
		k.step(inp, RaceWorld.DT)
	var before := k.pos
	var pending := sent.filter(func(x: Array) -> bool: return x[0] > s.ack)
	sent = pending
	k.restore(s.own)
	w.tick = s.tick
	var i := KartInput.new()
	if k.finish_time < 0.0:
		for x: Array in pending:
			w.tick += 1
			if w.tick * RaceWorld.DT - RaceWorld.COUNTDOWN >= 0.0:
				i.unpack(x[1])
				k.step(i, RaceWorld.DT)
	w.time = w.tick * RaceWorld.DT - RaceWorld.COUNTDOWN
	var jump := before - k.pos
	if k.finish_time >= 0.0:
		shift = Vector3.ZERO # arrivato: il kart passa al pilota automatico dell'host
		sent.clear()
	elif jump.length() < 8.0:
		shift += jump
		if w.time > 0.5:
			worst = maxf(worst, jump.length())
			jolts += int(jump.length() > 0.5)
			taken += 1
	_state(s)

func _state(s: Dictionary) -> void:
	for q in w.items.boxes.size():
		var there: bool = s.boxes[q / 8] >> (q % 8) & 1
		if not there:
			grabbed.erase(q) # confermato
		w.items.boxes[q].wait = 0.0 if there and not grabbed.has(q) else 1.0
	_take_things(s)
	for q in s.order.size():
		w.order[q] = s.order[q]

## Gli oggetti arrivano 30 volte al secondo: dalla posizione di prima si ricava la velocita' e fra due fotografie avanzano da soli.
func _take_things(s: Dictionary) -> void:
	var old := {}
	if snaps.size() > 1:
		for t: Dictionary in snaps[-2].things:
			old[t.id] = t
	things = []
	for t: Dictionary in s.things:
		var v := Vector3.ZERO
		if old.has(t.id) and old[t.id].kind == t.kind:
			v = (t.pos - old[t.id].pos) / maxf(s.tick - snaps[-2].tick, 1.0)
		var x := t.duplicate()
		x.vel = v if v.length() < 2.0 else Vector3.ZERO
		things.append(x)

func _others() -> void:
	for t: Dictionary in things:
		t.pos += t.vel
		t.vel *= 0.93 # se le fotografie tardano si ferma, non scappa via
	shift *= 0.86
	if snaps.is_empty():
		return
	var goal: float = snaps[-1].tick - BEHIND
	view_tick += 1.0
	view_tick = goal if absf(goal - view_tick) > 20.0 else lerpf(view_tick, goal, 0.06)
	var a: Dictionary = snaps[0]
	var b: Dictionary = snaps[0]
	for s: Dictionary in snaps:
		b = s
		if s.tick >= view_tick:
			break
		a = s
	var f := clampf((view_tick - a.tick) / maxf(b.tick - a.tick, 1.0), 0, 1)
	for i in w.karts.size():
		if i == mine and not watch and w.karts[i].finish_time < 0.0:
			continue
		var k := w.karts[i]
		if i >= b.karts.size(): # appena arrivato dal portale: in quella fotografia non c'era
			continue
		var x: Dictionary = a.karts[i] if i < a.karts.size() else b.karts[i]
		var y: Dictionary = b.karts[i]
		k.pos = x.pos.lerp(y.pos, f) if x.pos.distance_to(y.pos) < 15.0 else y.pos
		k.yaw = lerp_angle(x.yaw, y.yaw, f)
		k.vyaw = lerp_angle(x.vyaw, y.vyaw, f)
		k.speed = y.speed; k.ground_vy = y.ground_vy; k.drift_dir = y.drift_dir; k.spin = y.spin
		k.glide = y.glide; k.strip = y.strip; k.stunt_t = y.stunt_t; k.stunts = y.stunts
		var ease := float(Catalog.phys.drift_ease) if k.drift_dir != 0 else float(Catalog.phys.drift_release_ease)
		k.drift_amt = move_toward(k.drift_amt, float(k.drift_dir), ease * RaceWorld.DT)
		k.progress = y.progress; k.lap = y.lap; k.finish_time = y.finish
		if k.loc.branch < 0:
			k.loc.main_i = w.track.main.wrap_i(int(fposmod(k.progress, w.track.length) / w.track.main.step))
		w.track.locate(k.loc, k.pos) # serve per polvere e suoni
		k.grounded = y.flags & 1 != 0; k.boost = float(y.flags >> 1 & 1); k.mini = float(y.flags >> 5 & 1); k.drift_level = y.flags >> 6; k.shield = float(y.flags >> 2 & 1); k.slow = float(y.flags >> 3 & 1)
		k.star = (float(Catalog.phys.star_warn) + 1.0 if y.powers & 2 else 0.5) if y.powers & 1 else 0.0
		k.rocket = float(y.powers >> 2 & 1); k.cream = float(y.powers >> 3 & 1)

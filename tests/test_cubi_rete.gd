extends SceneTree
## Cubi presi da chi e' ospite nella stanza di un altro: cio' che si tocca sul proprio schermo deve arrivare davvero in mano, anche con la rete lenta.
## Due mondi nello stesso processo (chi ospita e l'ospite), uniti da una rete finta con ritardo e pacchetti persi.

const SECONDS := 100.0
const KARTS := 4
const ROWS := 32
const PATIENCE := 60 ## passi entro cui l'oggetto deve arrivare

var bad := 0

func check(ok: bool, what: String) -> void:
	bad += int(not ok)
	print(("  ok   " if ok else "  FALLITA  ") + what)

func _init() -> void:
	run.call_deferred()

func run() -> void:
	Catalog.ensure()
	for q: Array in [[0.0, 0.0], [0.05, 0.02], [0.1, 0.05], [0.15, 0.05]]:
		var sum := {"toccati": 0, "persi": 0, "attesa": 0.0, "gia_preso": 0, "mancato": 0, "subito": 0}
		for t: int in [0, 3, 6]:
			var one := play(t, q[0], q[1])
			for k: String in sum:
				sum[k] += one[k]
		check(sum.toccati > 30 and sum.persi * 50 <= sum.toccati and sum.subito == sum.toccati, "ritardo %3d ms, persi %d%%: %d cubi toccati, %d a vuoto (%d gia' presi da altri, %d mancati), %d mostrati subito, oggetto dopo %d ms" % [q[0] * 1000, q[1] * 100, sum.toccati, sum.persi, sum.gia_preso, sum.mancato, sum.subito, 1000.0 * sum.attesa / maxf(sum.toccati - sum.persi, 1.0)])
	print("PROVE FALLITE: %d" % bad)
	quit(bad)

func play(t: int, lag: float, loss: float) -> Dictionary:
	var out := {"toccati": 0, "persi": 0, "attesa": 0.0, "gia_preso": 0, "mancato": 0, "subito": 0}
	var dice := RandomNumberGenerator.new()
	dice.seed = 7
	var host := world(t)
	var guest := world(t)
	var net := Net.new()
	root.add_child(net)
	net.hosting = true
	var me := 2 # segue il kart 1, che punta gli stessi cubi
	var racer := NetRacer.new(guest, me)
	var bots := []
	for i in KARTS:
		var d := BotDriver.new()
		d.lane = [-0.22, 0.22, 0.22, -0.22][i] * host.track.main.half
		bots.append(d)
	var far := KartInput.new()
	var up := []
	var down := []
	var heard := 0
	var open := {} # cubo toccato che non ha ancora dato l'oggetto
	for n in int(SECONDS / RaceWorld.DT):
		# chi ospita
		while not up.is_empty() and up[0][0] <= n:
			net.callv("input_up", up.pop_front()[1])
		net.take_input(0, far)
		host.items.late[me] = net.late_of(0, host.tick)
		var ins := []
		for i in KARTS:
			ins.append(far if i == me else bots[i].think(host.karts[i], host))
		host.step(ins)
		heard |= host.karts[me].events
		if n % 2 == 0:
			if dice.randf() >= loss:
				down.append([n + delay(lag, dice), Snap.write(host, me, net.ack_of(0), heard)])
			heard = 0
		# l'ospite
		var data := PackedByteArray()
		while not down.is_empty() and down[0][0] <= n:
			data = down.pop_front()[1]
		var k := guest.karts[me]
		var inp: KartInput = bots[me].think(k, guest) if guest.time > -1.0 else KartInput.new()
		inp.item = k.item >= 0 and k.roulette <= 0.0 and n % 2 == 0 # si libera subito la mano per il cubo dopo
		var last := racer.own_input(inp)
		if dice.randf() >= loss:
			up.append([n + delay(lag, dice), sending(racer, last)])
		var was := k.pos
		var shown := guest.items.boxes.map(func(b: Dictionary) -> bool: return b.wait <= 0.0)
		racer.step(inp, data)
		if not open.is_empty():
			if k.item >= 0:
				out.attesa += (n - int(open.n)) * RaceWorld.DT
				open = {}
			else:
				var b: Dictionary = host.items.boxes[open.q]
				var h := host.karts[me]
				if h.pos.distance_to(b.pos) < 3.0:
					open.near = true
				if n - int(open.n) > PATIENCE:
					out.persi += 1
					out["gia_preso" if open.near else "mancato"] += 1
					open = {}
		elif guest.time > 1.0 and k.item < 0 and k.roulette <= 0.0 and not k.lost() and k.finish_time < 0.0 and was.distance_to(k.pos) < 4.0:
			for q in shown.size():
				var at: Vector3 = guest.items.boxes[q].pos
				if guest.items.boxes[q].wait > 0.0 and not racer.grabbed.has(q): # sparito dallo schermo proprio adesso
					continue
				if shown[q] and at.distance_to(k.pos) < 5.0 and ItemHit.kart(k, was, at, at, ItemSystem.BOX_R, ItemSystem.BOX_TALL):
					out.toccati += 1
					out.subito += int(guest.items.boxes[q].wait > 0.0 and racer.hope > 0.0)
					open = {"n": n, "q": q, "near": false}
					break
	host.free_refs()
	guest.free_refs()
	net.free()
	return out

func sending(racer: NetRacer, last: PackedInt32Array) -> Array:
	return [racer.seq, last, racer.seen()]

func world(t: int) -> RaceWorld:
	var data: Dictionary = Catalog.tracks[t].duplicate()
	data.item_rows = range(ROWS).map(func(i: int) -> float: return (i + 0.5) / ROWS) # tante file: piu' casi da contare
	var w := RaceWorld.new(data, 11)
	w.endless = true
	w.only = {"peperino": 1.0} # si usa subito e lascia la mano libera
	for i in KARTS:
		w.add_kart(Catalog.karts[i], "100")
	return w

func delay(lag: float, dice: RandomNumberGenerator) -> int:
	return int(round(lag * dice.randf_range(0.8, 1.2) / RaceWorld.DT)) + 1

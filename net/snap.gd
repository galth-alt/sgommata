class_name Snap
## Fotografia compatta della gara spedita dall'host. ~37 byte per kart, piu lo stato completo del kart di chi riceve.

const GRID := 32.0 ## passi per metro delle posizioni degli oggetti: 16 bit bastano fino a 1023 m (Spa arriva a 916)
const MIN_KART := 37

static func write(w: RaceWorld, mine: int, ack: int, events: int) -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	b.put_u32(w.tick)
	b.put_u8(w.karts.size())
	b.put_half(w.rules.left if w.rules else 0.0)
	for i in w.karts.size():
		var k := w.karts[i]
		b.put_float(k.pos.x); b.put_float(k.pos.y); b.put_float(k.pos.z)
		b.put_16(int(k.yaw * 10000.0)); b.put_16(int(k.vyaw * 10000.0))
		b.put_half(k.speed); b.put_half(k.ground_vy)
		b.put_u8(int(k.grounded) | int(k.boost > 0.0) << 1 | int(k.shield > 0.0) << 2 | int(k.slow > 0.0) << 3 | int(k.golden > 0.0) << 4 | int(k.mini > 0.0) << 5 | k.drift_level << 6)
		b.put_u8(int(k.star > 0.0) | int(k.star > float(Catalog.phys.star_warn)) << 1 | int(k.rocket > 0.0) << 2 | int(k.cream > 0.0) << 3 | int(k.out) << 4 | clampi(k.lives, 0, 3) << 5)
		b.put_u8((k.drift_dir + 1) | k.stunts << 2 | int(k.stunt_t > 0.0) << 4 | int(k.glide > 0.0) << 5 | int(k.strip > 0.0) << 6)
		b.put_half(k.spin)
		b.put_float(k.progress)
		b.put_u8(k.lap)
		b.put_float(k.finish_time)
		b.put_u8(w.order[i])
	for from in range(0, w.items.boxes.size(), 8): # un byte ogni 8 cubi: quanti ne servono alla pista
		var mask := 0
		for i in range(from, mini(from + 8, w.items.boxes.size())):
			mask |= int(w.items.boxes[i].wait <= 0.0) << (i - from)
		b.put_u8(mask)
	b.put_u8(mini(w.items.things.size(), 255))
	for t: Dictionary in w.items.things.slice(0, 255):
		b.put_u8(t.id)
		b.put_u8(t.kind)
		b.put_u8(int(t.fase) | (int(t.target) + 1) << 4)
		for v: float in [t.pos.x, t.pos.y, t.pos.z]:
			b.put_16(clampi(roundi(v * GRID), -32768, 32767))
	var best: PackedFloat32Array = w.rules.best if w.rules is QualyRules else PackedFloat32Array()
	b.put_u8(best.size())
	for t in best:
		b.put_float(t)
	b.put_u32(ack)
	b.put_u32(events)
	b.put_var(w.karts[mine].snapshot())
	return b.data_array

## Torna un dizionario vuoto se i dati non tornano.
static func read(data: PackedByteArray, n: int, boxes: int) -> Dictionary:
	var b := StreamPeerBuffer.new()
	b.data_array = data
	if data.size() < 7 + n * MIN_KART + (boxes + 7) / 8 + 1:
		return {}
	var d := {"tick": b.get_u32(), "karts": [], "order": [], "things": []}
	if b.get_u8() != n:
		return {}
	d.left = b.get_half()
	for i in n:
		var k := {"pos": Vector3(b.get_float(), b.get_float(), b.get_float()), "yaw": b.get_16() / 10000.0, "vyaw": b.get_16() / 10000.0, "speed": b.get_half(), "ground_vy": b.get_half()}
		k.flags = b.get_u8()
		k.powers = b.get_u8()
		var moves := b.get_u8()
		k.drift_dir = (moves & 3) - 1
		k.stunts = moves >> 2 & 3
		k.stunt_t = float(moves >> 4 & 1)
		k.glide = float(moves >> 5 & 1)
		k.strip = float(moves >> 6 & 1)
		k.spin = b.get_half()
		k.progress = b.get_float()
		k.lap = b.get_u8()
		k.finish = b.get_float()
		d.order.append(mini(b.get_u8(), n - 1))
		d.karts.append(k)
	d.boxes = PackedByteArray()
	for from in range(0, boxes, 8):
		d.boxes.append(b.get_u8())
	for i in b.get_u8():
		var t := {"id": b.get_u8(), "kind": mini(b.get_u8(), Catalog.items.size() - 1)}
		var more := b.get_u8()
		t.fase = more & 15
		t.target = mini((more >> 4) - 1, n - 1)
		t.pos = Vector3(b.get_16(), b.get_16(), b.get_16()) / GRID
		d.things.append(t)
	d.best = PackedFloat32Array()
	for i in b.get_u8():
		d.best.append(b.get_float())
	d.ack = b.get_u32()
	d.events = b.get_u32()
	d.own = b.get_var()
	return d if d.own is Array and d.own.size() == KartSim.SNAPSHOT else {}

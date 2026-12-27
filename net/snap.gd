class_name Snap
## Fotografia compatta della gara spedita dall'host. ~36 byte per kart, piu lo stato completo del kart di chi riceve.

static func write(w: RaceWorld, mine: int, ack: int, events: int) -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	b.put_u32(w.tick)
	b.put_u8(w.karts.size())
	for i in w.karts.size():
		var k := w.karts[i]
		b.put_float(k.pos.x); b.put_float(k.pos.y); b.put_float(k.pos.z)
		b.put_16(int(k.yaw * 10000.0)); b.put_16(int(k.vyaw * 10000.0))
		b.put_half(k.speed); b.put_half(k.ground_vy)
		b.put_u8(int(k.grounded) | int(k.boost > 0.0) << 1 | int(k.shield > 0.0) << 2 | int(k.slow > 0.0) << 3 | int(k.golden > 0.0) << 4 | int(k.mini > 0.0) << 5 | k.drift_level << 6)
		b.put_8(k.drift_dir)
		b.put_half(k.spin)
		b.put_float(k.progress)
		b.put_u8(k.lap)
		b.put_float(k.finish_time)
		b.put_u8(w.order[i])
	var mask := 0
	for i in w.items.boxes.size():
		mask |= int(w.items.boxes[i].wait <= 0.0) << i
	b.put_u32(mask)
	var things: Array = w.items.traps + w.items.shots
	b.put_u8(things.size())
	for t: Dictionary in things:
		b.put_u8(t.kind)
		b.put_16(int(t.pos.x * 40.0)); b.put_16(int(t.pos.y * 40.0)); b.put_16(int(t.pos.z * 40.0))
	b.put_u32(ack)
	b.put_u32(events)
	b.put_var(w.karts[mine].snapshot())
	return b.data_array

## Torna un dizionario vuoto se i dati non tornano.
static func read(data: PackedByteArray, n: int) -> Dictionary:
	var b := StreamPeerBuffer.new()
	b.data_array = data
	if data.size() < 5 + n * 36:
		return {}
	var d := {"tick": b.get_u32(), "karts": [], "order": [], "things": []}
	if b.get_u8() != n:
		return {}
	for i in n:
		var k := {"pos": Vector3(b.get_float(), b.get_float(), b.get_float()), "yaw": b.get_16() / 10000.0, "vyaw": b.get_16() / 10000.0, "speed": b.get_half(), "ground_vy": b.get_half()}
		k.flags = b.get_u8()
		k.drift_dir = b.get_8()
		k.spin = b.get_half()
		k.progress = b.get_float()
		k.lap = b.get_u8()
		k.finish = b.get_float()
		d.order.append(mini(b.get_u8(), n - 1))
		d.karts.append(k)
	d.boxes = b.get_u32()
	for i in b.get_u8():
		d.things.append({"kind": mini(b.get_u8(), Catalog.items.size() - 1), "pos": Vector3(b.get_16(), b.get_16(), b.get_16()) / 40.0})
	d.ack = b.get_u32()
	d.events = b.get_u32()
	d.own = b.get_var()
	return d if d.own is Array and d.own.size() == 35 else {}

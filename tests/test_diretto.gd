extends SceneTree
## Strada diretta fra due telefoni finti sullo stesso computer: aggancio, pacchetti grandi, spazzatura, chiave sbagliata, caduta e ritorno.

var bad := 0
var a := DirectLink.new()
var b := DirectLink.new()
var got: Array = []

func check(ok: bool, what: String) -> void:
	bad += int(not ok)
	print(("  ok   " if ok else "  FALLITA  ") + what)

func _init() -> void:
	run()

func turn(ms: int, both := true) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < ms:
		a.poll()
		if both: b.poll()
		await process_frame

func run() -> void:
	await process_frame
	b.arrived.connect(func(id: int, d: PackedByteArray) -> void: got.append([id, d]))
	a.start([]); b.start([])
	var key := DirectLink.new_key()
	a.open(5, key); b.open(1, key)
	var to_a := [["127.0.0.1", a._udp.get_local_port()]]
	var to_b := [["non un indirizzo", 5], "storto", ["127.0.0.1", 0], ["127.0.0.1", b._udp.get_local_port()]]
	a.places(5, to_b); b.places(1, to_a)
	check(a.ways[5].places.size() == 1, "indirizzi scritti male scartati")
	await turn(700)
	check(a.up(5) and b.up(1) and a.ping(5) >= 0.0 and a.ping(5) < 200.0, "agganciati, %.1f ms" % a.ping(5))
	var small := "ciao".to_utf8_buffer()
	var big := Crypto.new().generate_random_bytes(5000)
	a.send(5, small); a.send(5, big)
	await turn(150)
	check(got == [[1, small], [1, big]], "pacchetti piccoli e grandi arrivano interi e in ordine")
	got.clear()
	var junk := PacketPeerUDP.new()
	junk.connect_to_host("127.0.0.1", b._udp.get_local_port())
	seed(3)
	for i in 400:
		var p := PackedByteArray()
		p.resize(randi() % 40)
		for q in p.size(): p[q] = randi() % 256
		if i % 2 and p.size() > 0: p[0] = DirectLink.MAGIC
		if i % 4 == 3 and p.size() > 9: # chiave giusta, resto a caso
			for q in 8: p[q + 1] = key[q]
			p[9] = 7 if p[9] % 3 == DirectLink.DATA else p[9] % 3
		junk.put_packet(p)
	await turn(200)
	check(got.is_empty() and b.up(1), "spazzatura ignorata")
	var wrong := PackedByteArray([DirectLink.MAGIC])
	wrong.append_array(DirectLink.new_key()); wrong.append_array(PackedByteArray([DirectLink.DATA, 9, 9, 0, 0, 0, 1, 65]))
	junk.put_packet(wrong)
	await turn(100)
	check(got.is_empty(), "chiave sbagliata ignorata")
	await turn(DirectLink.LOST + 400, false)
	check(not a.up(5), "l'altro tace: strada chiusa")
	await turn(2600)
	check(a.up(5) and b.up(1), "l'altro torna: strada ripresa")
	a.stop(); b.stop()
	quit(bad)

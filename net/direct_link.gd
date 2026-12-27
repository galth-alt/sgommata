class_name DirectLink
extends RefCounted
## Strada diretta fra due telefoni lontani (UDP), senza passare dal server: porta solo i pacchetti che si possono perdere. La usa FarPeer, che intanto resta collegato al server e lo riprende se questa cade.
## Come nasce: ognuno scopre i propri indirizzi (di casa e, chiedendo a un servizio STUN, quello pubblico), li manda all'altro tramite il server, poi tutti e due bussano insieme: cosi' i router lasciano passare le risposte.

signal arrived(id: int, data: PackedByteArray)

const MAGIC := 0x53 ## primo byte di ogni pacchetto; poi 8 byte di chiave, 1 di tipo
enum { KNOCK, ANSWER, DATA }
const HEAD := 10
const PIECE := 1150 ## oltre questa misura un pacchetto rischia di non passare: si divide
const MAX_PIECES := 8
const LOST := 1200 ## ms di silenzio dopo i quali si torna al server
const BEAT := 300 ## ms fra due saluti: tengono aperti i router e misurano il ritardo
const TRY_FOR := 12000 ## ms di tentativi fitti su tutti gli indirizzi, poi uno ogni tanto
const MAX_PLACES := 8

static var allowed := true ## le prove lo spengono per simulare una rete che non lascia passare

class Way: ## una strada verso un altro giocatore
	var key := PackedByteArray()
	var places: Array = [] ## [ip, porta] dove bussare
	var to: Array = [] ## quello che risponde
	var born := 0
	var heard := -100000
	var ping := -1.0
	var beat_at := 0
	var sent := 0
	var newest := -1
	var building := -1
	var pieces := {}

var ways := {} ## id -> Way
var mine: Array = [] ## i propri indirizzi, da mandare all'altro
var _udp := PacketPeerUDP.new()
var _stun: Array = [] ## [nome, porta, id della ricerca del nome, ip]
var _ask := PackedByteArray()
var _ask_at := 0
var _public: Array = []

func start(servers: Array) -> bool:
	if not allowed or _udp.bind(0) != OK:
		return false
	_ask = PackedByteArray([0, 1, 0, 0, 0x21, 0x12, 0xA4, 0x42])
	_ask.append_array(Crypto.new().generate_random_bytes(12))
	for s: Variant in servers.slice(0, 3):
		var p := str(s).rsplit(":", true, 1)
		if p.size() == 2:
			_stun.append([p[0], int(p[1]), IP.resolve_hostname_queue_item(p[0], IP.TYPE_IPV4), ""])
	_list()
	return true

func stop() -> void:
	for s: Array in _stun:
		if s[2] != IP.RESOLVER_INVALID_ID:
			IP.erase_resolve_item(s[2])
	_stun.clear()
	ways.clear()
	_udp.close()

static func new_key() -> PackedByteArray:
	return Crypto.new().generate_random_bytes(8)

func open(id: int, key: PackedByteArray) -> void:
	if key.size() == 8 and _udp.is_bound() and not (ways.has(id) and ways[id].key == key):
		var w := Way.new()
		w.key = key
		w.born = Time.get_ticks_msec()
		ways[id] = w

## Il telefono e' tornato dopo una pausa: potrebbe aver cambiato rete.
func refresh() -> void:
	_ask_at = 0
	_list()

func forget(id: int) -> void:
	ways.erase(id)

## Indirizzi ricevuti dall'altro: si tengono solo quelli scritti bene.
func places(id: int, list: Array) -> void:
	if not ways.has(id):
		return
	var good := []
	for a: Variant in list.slice(0, MAX_PLACES):
		if a is Array and a.size() == 2 and str(a[0]).is_valid_ip_address() and int(a[1]) > 0 and int(a[1]) < 65536:
			good.append([str(a[0]), int(a[1])])
	var w: Way = ways[id]
	if good != w.places:
		w.places = good
		w.born = Time.get_ticks_msec()

func up(id: int) -> bool:
	return ways.has(id) and not ways[id].to.is_empty()

func ping(id: int) -> float:
	return ways[id].ping if up(id) else -1.0

func send(id: int, data: PackedByteArray) -> void:
	var w: Way = ways[id]
	w.sent += 1
	var n := maxi(ceili(data.size() / float(PIECE)), 1)
	if n > MAX_PIECES:
		return
	for i in n:
		var p := _packet(w, DATA)
		p.resize(HEAD + 6)
		p.encode_u32(HEAD, w.sent)
		p[HEAD + 4] = i
		p[HEAD + 5] = n
		p.append_array(data.slice(i * PIECE, (i + 1) * PIECE))
		_throw(w.to, p)

func _packet(w: Way, kind: int) -> PackedByteArray:
	var p := PackedByteArray([MAGIC])
	p.append_array(w.key)
	p.append(kind)
	return p

func _throw(place: Array, p: PackedByteArray) -> void:
	if _udp.set_dest_address(place[0], place[1]) == OK:
		_udp.put_packet(p)

func poll() -> void:
	if not _udp.is_bound():
		return
	while _udp.get_available_packet_count() > 0:
		var p := _udp.get_packet()
		var from := [_udp.get_packet_ip(), _udp.get_packet_port()]
		if p.size() >= HEAD and p[0] == MAGIC:
			_take(p, from)
		elif p.size() >= 20 and p[0] == 1 and p[1] == 1 and p.slice(4, 20) == _ask.slice(4, 20):
			_learn(p)
	var now := Time.get_ticks_msec()
	_ask_public(now)
	for id: int in ways:
		_care(ways[id], now)

func _take(p: PackedByteArray, from: Array) -> void:
	var key := p.slice(1, 9)
	for id: int in ways:
		var w: Way = ways[id]
		if w.key != key:
			continue
		var now := Time.get_ticks_msec()
		match p[9]:
			KNOCK:
				var r := p.duplicate()
				r[9] = ANSWER
				_throw(from, r)
				if not from in w.places and w.places.size() < MAX_PLACES + 4: # il router dell'altro ha usato una porta diversa da quella annunciata
					w.places.append(from)
			ANSWER:
				if p.size() >= HEAD + 8:
					var ms := (Time.get_ticks_usec() - p.decode_s64(HEAD)) / 1000.0
					if ms < 0.0 or ms > LOST:
						return
					if w.to == from:
						w.ping = lerpf(w.ping, ms, 0.2)
						w.heard = now
					elif w.to.is_empty() or ms < w.ping * 0.6: # la prima che risponde, o una molto piu' svelta
						w.to = from
						w.ping = ms
						w.heard = now
			DATA:
				w.heard = now
				_piece(id, w, p)
		return

func _piece(id: int, w: Way, p: PackedByteArray) -> void:
	if p.size() < HEAD + 6:
		return
	var n := p.decode_u32(HEAD)
	var total := p[HEAD + 5]
	if n <= w.newest or n < w.building or total < 1 or total > MAX_PIECES or p[HEAD + 4] >= total:
		return # arrivato tardi: ce n'e' gia' uno piu' nuovo
	if n > w.building:
		w.building = n
		w.pieces = {}
	w.pieces[p[HEAD + 4]] = p.slice(HEAD + 6)
	if w.pieces.size() == total:
		var whole := PackedByteArray()
		for i in total:
			if not w.pieces.has(i):
				return
			whole.append_array(w.pieces[i])
		w.newest = n
		w.pieces = {}
		arrived.emit(id, whole)

func _care(w: Way, now: int) -> void:
	if not w.to.is_empty() and now - w.heard > LOST:
		w.to = []
		w.ping = -1.0
	if now < w.beat_at:
		return
	var fresh := now - w.born < TRY_FOR
	w.beat_at = now + (BEAT if fresh or not w.to.is_empty() else 2000)
	var p := _packet(w, KNOCK)
	p.resize(HEAD + 8)
	p.encode_s64(HEAD, Time.get_ticks_usec())
	if not w.to.is_empty():
		_throw(w.to, p)
	if w.to.is_empty() or fresh:
		for a: Array in w.places:
			if a != w.to:
				_throw(a, p)

# ---------- i propri indirizzi ----------
func _list() -> void:
	mine = []
	if not _public.is_empty():
		mine.append(_public)
	for ip in RoomCode.local_ips().slice(0, 3):
		mine.append([ip, _udp.get_local_port()])
	for ip: String in IP.get_local_addresses():
		if mine.size() < MAX_PLACES - 2 and ":" in ip and ip[0] in "23": # IPv6 pubblici
			mine.append([ip, _udp.get_local_port()])

## Si richiede ogni tanto: la porta aperta nel router resta viva mentre si aspettano gli amici.
func _ask_public(now: int) -> void:
	if now < _ask_at:
		return
	_ask_at = now + (500 if _public.is_empty() else 15000)
	for s: Array in _stun:
		if s[3] == "" and s[2] != IP.RESOLVER_INVALID_ID:
			var state := IP.get_resolve_item_status(s[2])
			if state == IP.RESOLVER_STATUS_DONE:
				s[3] = IP.get_resolve_item_address(s[2])
			if state != IP.RESOLVER_STATUS_WAITING:
				IP.erase_resolve_item(s[2])
				s[2] = IP.RESOLVER_INVALID_ID
		if s[3] != "":
			_throw([s[3], s[1]], _ask)

func _learn(p: PackedByteArray) -> void:
	var at := 20
	while at + 4 <= p.size():
		var kind := p[at] << 8 | p[at + 1]
		var n := p[at + 2] << 8 | p[at + 3]
		if kind == 0x0020 and n >= 8 and at + 12 <= p.size() and p[at + 5] == 1:
			var port := (p[at + 6] << 8 | p[at + 7]) ^ 0x2112
			_public = ["%d.%d.%d.%d" % [p[at + 8] ^ 0x21, p[at + 9] ^ 0x12, p[at + 10] ^ 0xA4, p[at + 11] ^ 0x42], port]
			_list()
			return
		at += 4 + (n + 3 & ~3)

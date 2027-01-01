class_name Net
extends Node
## Gioco con amici, vicini (stesso Wi-Fi o hotspot) o lontani (FarPeer, tramite il server delle stanze). Un telefono ospita e decide tutto, gli altri mandano solo i comandi.

signal rooms_changed
signal lobby_changed
signal joined
signal failed(why: String)
signal waiting(why: String) ## stanza online: si rientra da soli, intanto si aspetta
signal race_started(info: Dictionary)
signal race_over
signal routed ## Eliminazione: qualcuno e' passato alla mappa dopo
signal said(who: String, text: String)
signal chatted ## e' cambiata la chat della stanza
const CHAT_LEN := 80
const CHAT_LINES := 40
const CHAT_WAIT := 400 ## ms fra due messaggi della stessa persona
const PORT := 41234
const FIND_PORT := 41235
const MAX_PLAYERS := 8
const PHRASES := ["Ciao!", "Pronti?", "Vai vai vai!", "Bella gara!", "Rivincita!", "Ahia!", "Ti prendo!", "Aspettatemi"]

var hosting := false
var online := false
var rooms := {} ## ip -> {nome, giocatori, in_gara, visto}
var players := {} ## id -> profilo {uid, nome, character, kart}
var setup := {"track": 0, "cc": "100", "bots": true, "bot_level": 1, "laps": 0, "mode": "gara", "arena": 0, "cup": 0, "picks": []}
var info := {} ## gara in corso
var stage := {} ## ultima tappa corsa: serve a preparare la seguente di torneo o eliminazione
var result: Array = [] ## ordine d'arrivo deciso da chi ospita
var chat: Array = [] ## [nome, testo], dal piu' vecchio
var _chat_at := {} ## id -> ora dell'ultimo messaggio
var ready_ids := {}
var inputs := {} ## id -> {ack, buf, last}
var last_snap := {} ## ultima fotografia di ogni mappa: numero -> dati
var route: Array = [] ## Eliminazione: per ogni portale, [chi e' passato, classifica quando si e' chiuso]
var address := "" ## indirizzo di chi ospita, oppure codice della stanza se far
var far := false ## stanza online, fra case diverse
var far_url := "" ## server delle stanze (data/online.json); vuoto = online spento
var far_stun: Array = []
var _far_peer: FarPeer ## ultimo collegamento online: sa perche' il server ha detto di no
var _opening: FarPeer ## stanza online che si sta aprendo: diventa la rete del gioco solo quando il server da' il codice
var profile := {}
var lost_time := -1.0 ## >= 0: sto cercando di rientrare
var _back := -1.0 ## >= 0: ospite online che rientra nella stanza, secondi di tentativi
var _told := false ## detto che chi ospita e' via
var _join_t := -1.0
var _retry := 0.0
var _finder: PacketPeerUDP
var _beacon: PacketPeerUDP
var _find_t := 0.0
var _sweep: PackedStringArray = [] ## indirizzi ancora da interrogare: molti router e telefoni scartano i broadcast
var _sweep_t := 0.0
# solo per le prove: rete cattiva simulata
var sim_loss := 0.0
var sim_lag := 0.0
var _late: Array = []

## Si gioca insieme solo con la stessa versione: anche un numero diverso nei dati farebbe divergere le gare.
static func version() -> int:
	var v := preload("res://boot/updater.gd").current_version().split(".")
	return int(v[0]) * 10000 + int(v[1]) * 100 + int(v[2])

func _ready() -> void:
	var o: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/online.json"))
	if o is Dictionary:
		far_url = str(o.get("server", ""))
		far_stun = o.get("indirizzo_pubblico", [])
	multiplayer.peer_disconnected.connect(_gone)
	multiplayer.connected_to_server.connect(func() -> void:
		if far and info.is_empty():
			_join_t = 25.0 # chi ospita puo' essere appena sparito: il server se ne accorge entro 20 s
		hello.rpc_id(1, version(), profile))
	multiplayer.connection_failed.connect(_drop)
	multiplayer.server_disconnected.connect(_drop)

# ---------- stanza ----------
func host(prof: Dictionary) -> bool:
	close()
	var p := ENetMultiplayerPeer.new()
	if p.create_server(PORT, MAX_PLAYERS - 1) != OK:
		failed.emit("Non riesco ad aprire la stanza: forse il gioco e gia aperto.")
		return false
	multiplayer.multiplayer_peer = p
	hosting = true
	online = true
	profile = clean(prof)
	players = {1: profile}
	_beacon = PacketPeerUDP.new()
	_beacon.set_broadcast_enabled(true) # su Android sblocca anche la ricezione dei broadcast
	_beacon.bind(FIND_PORT)
	lobby_changed.emit()
	return true

## Stanza online: quando il server da' il codice arriva `joined`, altrimenti `failed`.
func host_far(prof: Dictionary) -> void:
	close()
	far = true
	profile = clean(prof)
	_opening = FarPeer.new()
	_far_peer = _opening
	_far_peer.stun = far_stun
	_join_t = 10.0
	if _opening.open(far_url, version()) != OK:
		_drop()

func _opened() -> void:
	address = _opening.code
	multiplayer.multiplayer_peer = _opening
	_opening = null
	_join_t = -1.0
	hosting = true
	online = true
	players = {1: profile}
	joined.emit()

func join(ip: String, prof: Dictionary, online_room := false) -> void:
	close()
	far = online_room
	address = ip
	profile = clean(prof)
	_connect()

func _connect() -> void:
	if far:
		_far_peer = FarPeer.new()
		_far_peer.stun = far_stun
		if _far_peer.enter(far_url, address, version()) == OK:
			multiplayer.multiplayer_peer = _far_peer
			_join_t = 10.0
		else:
			_drop()
		return
	var p := ENetMultiplayerPeer.new()
	if ip_ok(address) and p.create_client(address, PORT) == OK:
		multiplayer.multiplayer_peer = p
		_join_t = 6.0
	else:
		_drop()

static func ip_ok(ip: String) -> bool:
	return ip.is_valid_ip_address()

func close() -> void:
	if _opening:
		_opening.close()
		_opening = null
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer or multiplayer.multiplayer_peer is FarPeer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	stop_find()
	if _beacon:
		_beacon.close()
		_beacon = null
	hosting = false; online = false; far = false
	chat = []; _chat_at = {}
	stage = {}; result = []
	players = {}; info = {}; ready_ids = {}; inputs = {}
	last_snap = {}; route = []
	lost_time = -1.0; _join_t = -1.0
	_back = -1.0; _told = false

## Collegamento caduto: in gara si prova a rientrare per 15 s; dalla stanza online si rientra appena possibile; altrimenti si torna al menu.
func _drop(give_up := false) -> void:
	if hosting:
		if far: # senza server la stanza online non esiste piu'
			close()
			failed.emit("Collegamento con il server perso: la stanza e stata chiusa.")
		return
	_join_t = -1.0
	if not info.is_empty():
		if lost_time < 0.0:
			lost_time = 0.0
		_retry = 1.0
		return
	if far and not give_up and _far_peer.why == "" and (_back >= 0.0 or _far_peer.code != "") and _back < 30.0:
		if _back < 0.0 or _told:
			waiting.emit("Mi ricollego alla stanza...")
		online = false
		_told = false
		_back = maxf(_back, 0.0)
		_retry = 1.5
		_far_peer.close()
		return
	var was := online or _back >= 0.0
	var why := "Stanza non raggiungibile. Siete sullo stesso Wi-Fi o hotspot?"
	if far:
		why = _far_peer.why if _far_peer.why != "" else "Server delle stanze non raggiungibile. Controlla Internet e riprova."
	close()
	failed.emit("La stanza e stata chiusa." if was else why)

func _gone(id: int) -> void:
	if hosting:
		players.erase(id)
		ready_ids.erase(id)
		inputs.erase(id)
		_push_lobby()

static func clean(p: Dictionary) -> Dictionary:
	return {
		"uid": str(p.get("uid", "")).left(24),
		"nome": str(p.get("nome", "")).strip_edges().left(14) if str(p.get("nome", "")).strip_edges() != "" else "Pilota",
		"character": clampi(int(p.get("character", 0)), 0, Catalog.characters.size() - 1),
		"kart": clampi(int(p.get("kart", 0)), 0, Catalog.karts.size() - 1),
		"team": clampi(int(p.get("team", 0)), 0, 1),
	}

@rpc("any_peer", "call_remote", "reliable")
func hello(ver: int, prof: Dictionary) -> void:
	if not hosting:
		return
	var id := multiplayer.get_remote_sender_id()
	if ver != version():
		refuse.rpc_id(id, "Avete versioni diverse del gioco: aggiornate tutti dalla schermata iniziale.")
		return
	var p := clean(prof)
	for old: int in players.keys(): # rientro: il vecchio collegamento non conta piu
		if old != 1 and old != id and players[old].uid == p.uid:
			players.erase(old)
	players[id] = p
	_push_lobby()
	if not info.is_empty() and (seat(players[id].uid) >= 0 or watching(players[id].uid)):
		start_race.rpc_id(id, info) # rientro in gara
		if not route.is_empty():
			route_down.rpc_id(id, route)

@rpc("authority", "call_remote", "reliable")
func refuse(why: String) -> void:
	close()
	failed.emit(why)

## Riga per la stanza online: come si e' collegati a ognuno e con quanto ritardo.
func far_state() -> String:
	var out := []
	for id: int in players:
		if far and online and (id != 1 if hosting else id == 1):
			var d := _far_peer.delay(id)
			out.append("%s: %s%s" % [players[id].nome, "diretto" if d.diretto else "tramite server", ", %d ms" % d.ms if d.ms >= 0 else ""])
	return "Collegamento  " + "   ".join(out) if not out.is_empty() else ""

func update_profile(prof: Dictionary) -> void:
	profile = clean(prof)
	if hosting:
		players[1] = profile
		_push_lobby()
	elif online:
		hello.rpc_id(1, version(), profile)

func update_setup(k: String, v: Variant) -> void:
	setup[k] = v
	_push_lobby()

func _push_lobby() -> void:
	lobby.rpc(players, setup)
	lobby_changed.emit()

@rpc("authority", "call_remote", "reliable")
func lobby(pl: Dictionary, st: Dictionary) -> void:
	players = pl
	setup = st
	_join_t = -1.0
	_back = -1.0
	_told = false
	if not online:
		online = true
		joined.emit()
	lobby_changed.emit()

## Messaggio scritto. Lo smista chi ospita, che firma con il nome vero: nessuno puo' parlare per un altro.
func write(text: String) -> void:
	if hosting:
		_post(1, text)
	elif online:
		chat_up.rpc_id(1, tidy(text))

static func tidy(text: String) -> String:
	var out := ""
	for ch in text.left(CHAT_LEN * 4):
		out += ch if ch.unicode_at(0) >= 32 and ch.unicode_at(0) != 127 else " " # niente a capo ne' caratteri di controllo
	return out.strip_edges().left(CHAT_LEN)

@rpc("any_peer", "call_remote", "reliable")
func chat_up(text: String) -> void:
	if hosting:
		_post(multiplayer.get_remote_sender_id(), text)

func _post(id: int, text: String) -> void:
	text = tidy(text)
	var now := Time.get_ticks_msec()
	if text == "" or not players.has(id) or now - int(_chat_at.get(id, -CHAT_WAIT)) < CHAT_WAIT:
		return
	_chat_at[id] = now
	chat_down.rpc(players[id].nome, text)
	_heard(players[id].nome, text)

@rpc("authority", "call_remote", "reliable")
func chat_down(who: String, text: String) -> void:
	_heard(who.left(14), tidy(text))

func _heard(who: String, text: String) -> void:
	chat.append([who, text])
	if chat.size() > CHAT_LINES:
		chat.pop_front()
	chatted.emit()

func say(i: int) -> void:
	if hosting:
		_spread(1, i)
	else:
		say_up.rpc_id(1, i)

@rpc("any_peer", "call_remote", "reliable")
func say_up(i: int) -> void:
	if hosting:
		_spread(multiplayer.get_remote_sender_id(), i)

func _spread(id: int, i: int) -> void:
	if players.has(id):
		say_down.rpc(players[id].nome, clampi(i, 0, PHRASES.size() - 1))
		said.emit(players[id].nome, PHRASES[clampi(i, 0, PHRASES.size() - 1)])
		_heard(players[id].nome, PHRASES[clampi(i, 0, PHRASES.size() - 1)])

@rpc("authority", "call_remote", "reliable")
func say_down(who: String, i: int) -> void:
	said.emit(who, PHRASES[clampi(i, 0, PHRASES.size() - 1)])
	_heard(who, PHRASES[clampi(i, 0, PHRASES.size() - 1)])

# ---------- gara ----------
func seat(uid: String) -> int:
	for i in info.get("grid", []).size():
		if info.grid[i].uid == uid and uid != "":
			return i
	return -1

## Eliminato in una tappa precedente: non corre ma guarda.
func watching(uid: String) -> bool:
	return uid != "" and seat(uid) < 0 and uid in info.get("watch", [])

## Il collegamento di un giocatore; 0 = bot o giocatore caduto.
func id_of(uid: String) -> int:
	for id: int in players:
		if players[id].uid == uid and uid != "":
			return id
	return 0

func push_route(r: Array) -> void:
	route = r
	route_down.rpc(r)

@rpc("authority", "call_remote", "reliable")
func route_down(r: Array) -> void:
	route = r
	routed.emit()

func launch() -> void:
	var people := []
	var used := {}
	for id: int in players:
		if not used.has(players[id].uid):
			people.append(players[id].duplicate())
			used[players[id].uid] = true
	_begin(Modes.plan(setup, people, randi()))

## Tappa seguente di torneo o eliminazione; falso se era l'ultima.
func launch_next() -> bool:
	var more := Modes.next(stage, result) if not stage.is_empty() else {}
	if more.is_empty():
		return false
	_begin(more)
	return true

func _begin(i: Dictionary) -> void:
	ready_ids = {1: true}
	inputs = {}
	route = []
	info = i
	start_race.rpc(info)
	race_started.emit(info)

@rpc("authority", "call_remote", "reliable")
func start_race(i: Dictionary) -> void:
	var again := lost_time >= 0.0 and not info.is_empty()
	lost_time = -1.0
	last_snap = {}
	if not again:
		route = []
	info = i
	if seat(profile.uid) < 0 and not watching(profile.uid):
		info = {}
		return
	if again:
		loaded()
	else:
		race_started.emit(info)

func loaded() -> void:
	if not hosting:
		im_ready.rpc_id(1)

@rpc("any_peer", "call_remote", "reliable")
func im_ready() -> void:
	ready_ids[multiplayer.get_remote_sender_id()] = true

func all_ready() -> bool:
	return players.keys().all(func(id: int) -> bool: return ready_ids.has(id) or seat(players[id].uid) < 0)

func finish_race(order: Array) -> void:
	result = order.duplicate()
	over.rpc(result)
	stage = info
	info = {}
	race_over.emit()

@rpc("authority", "call_remote", "reliable")
func over(order: Array) -> void:
	if order.size() <= info.get("grid", []).size() and range(order.size()).all(func(i: int) -> bool: return i in order):
		result = order
	stage = info
	info = {}
	lost_time = -1.0
	race_over.emit()

## Client: spedisce gli ultimi comandi, ripetuti, cosi un pacchetto perso non si nota.
## seen = passo dell'ultima fotografia vista: dice a chi ospita quanto e' vecchia la pista su questo schermo.
func send_inputs(seq: int, last: PackedInt32Array, seen: int) -> void:
	if online and lost_time < 0.0 and randf() >= sim_loss:
		_delay(func() -> void:
			if online and lost_time < 0.0:
				input_up.rpc_id(1, seq, last, seen))

@rpc("any_peer", "call_remote", "unreliable")
func input_up(seq: int, last: PackedInt32Array, seen: int) -> void:
	if not hosting or last.size() > 12:
		return
	var id := multiplayer.get_remote_sender_id()
	if not inputs.has(id):
		inputs[id] = {"ack": seq - last.size(), "buf": {}, "last": 128, "seq": 0, "seen": 0}
	var q: Dictionary = inputs[id]
	if seq > int(q.seq): # i pacchetti possono arrivare in disordine
		q.seq = seq
		q.seen = seen
	for i in last.size():
		var s := seq - last.size() + 1 + i
		if s > int(q.ack) and s < int(q.ack) + 240:
			q.buf[s] = last[i]

## Host: il prossimo comando di quel giocatore, uno per passo.
func take_input(id: int, into: KartInput) -> void:
	if inputs.has(id):
		var q: Dictionary = inputs[id]
		if not q.buf.is_empty():
			var ks: Array = q.buf.keys()
			ks.sort()
			while ks.size() > 8: # troppo indietro: recupera
				q.buf.erase(ks.pop_front())
			q.ack = ks[0]
			q.last = q.buf[ks[0]]
			q.buf.erase(ks[0])
		into.unpack(q.last)

## Host: quanti secondi fa e' la pista che quel giocatore aveva davanti quando ha dato il comando in uso adesso. tick = passo di questa gara.
func late_of(id: int, tick: int) -> float:
	if not inputs.has(id) or int(inputs[id].seen) <= 0:
		return 0.0
	return maxf(tick - int(inputs[id].seen) + inputs[id].buf.size() + 2, 0.0) * RaceWorld.DT # 2 = le fotografie partono un passo si' e uno no

func ack_of(id: int) -> int:
	return int(inputs[id].ack) if inputs.has(id) else 0

func send_snap(id: int, data: PackedByteArray, leg := 0) -> void:
	if randf() >= sim_loss:
		_delay(func() -> void:
			if players.has(id):
				snap_down.rpc_id(id, data, leg))

@rpc("authority", "call_remote", "unreliable_ordered", 1)
func snap_down(data: PackedByteArray, leg: int) -> void:
	last_snap[leg] = data

## La fotografia piu' recente di quella mappa, una volta sola; vuota se non ne sono arrivate.
func take_snap(leg := 0) -> PackedByteArray:
	var data: PackedByteArray = last_snap.get(leg, PackedByteArray())
	last_snap.erase(leg)
	return data

func _delay(f: Callable) -> void:
	if sim_lag <= 0.0:
		f.call()
	else:
		_late.append([Time.get_ticks_msec() + int(sim_lag * 1000.0 * randf_range(0.7, 1.3)), f])

# ---------- ricerca stanze ----------
func find() -> void:
	stop_find()
	rooms = {}
	_finder = PacketPeerUDP.new()
	_finder.set_broadcast_enabled(true)
	_finder.bind(0)
	_find_t = 0.0
	_sweep = []
	_sweep_t = 0.0

func stop_find() -> void:
	if _finder:
		_finder.close()
		_finder = null

func _process(dt: float) -> void:
	for i in range(_late.size() - 1, -1, -1):
		if Time.get_ticks_msec() >= int(_late[i][0]):
			var f: Callable = _late[i][1]
			_late.remove_at(i)
			f.call()
	if _opening:
		_opening.poll()
		match _opening.get_connection_status():
			MultiplayerPeer.CONNECTION_CONNECTED: _opened()
			MultiplayerPeer.CONNECTION_DISCONNECTED: _drop()
	if _beacon:
		while _beacon.get_available_packet_count() > 0:
			if _beacon.get_packet().get_string_from_utf8() == "KART?":
				_beacon.set_dest_address(_beacon.get_packet_ip(), _beacon.get_packet_port())
				_beacon.put_packet(JSON.stringify({"kart": version(), "nome": profile.nome, "giocatori": players.size(), "in_gara": not info.is_empty()}).to_utf8_buffer())
	if _finder:
		_find_t -= dt
		if _find_t <= 0.0:
			_find_t = 1.0
			var to := ["255.255.255.255"]
			for ip in RoomCode.local_ips():
				to.append(ip.get_slice(".", 0) + "." + ip.get_slice(".", 1) + "." + ip.get_slice(".", 2) + ".255")
			for ip: String in to:
				_finder.set_dest_address(ip, FIND_PORT)
				_finder.put_packet("KART?".to_utf8_buffer())
			_sweep_t -= 1.0
			if _sweep_t <= 0.0:
				_sweep_t = 3.0
				_sweep = []
				for ip in RoomCode.local_ips():
					for n in range(1, 255):
						_sweep.append(ip.substr(0, ip.rfind(".") + 1) + str(n))
			for ip: String in rooms.keys():
				if Time.get_ticks_msec() - int(rooms[ip].visto) > 7000:
					rooms.erase(ip)
					rooms_changed.emit()
		for q in mini(8, _sweep.size()):
			_finder.set_dest_address(_sweep[-1], FIND_PORT)
			_finder.put_packet("KART?".to_utf8_buffer())
			_sweep.remove_at(_sweep.size() - 1)
		while _finder.get_available_packet_count() > 0:
			var raw := _finder.get_packet()
			var d: Variant = JSON.parse_string(raw.get_string_from_utf8()) if raw.size() < 400 else null
			if d is Dictionary and d.has("kart"):
				rooms[_finder.get_packet_ip()] = {"nome": str(d.get("nome", "?")).left(14), "giocatori": int(d.get("giocatori", 1)), "in_gara": bool(d.get("in_gara", false)), "visto": Time.get_ticks_msec()}
				rooms_changed.emit()
	if far and not hosting and info.is_empty() and _far_peer and _far_peer.waiting:
		_join_t = 10.0
		_back = 0.0
		if not _told:
			_told = true
			waiting.emit("Chi ospita si e allontanato un momento. Appena torna entri da solo: puoi restare qui.")
	elif _back >= 0.0:
		_back += dt
		_retry -= dt
		if _retry <= 0.0 and _join_t <= 0.0:
			_connect()
	if _join_t > 0.0:
		_join_t -= dt
		if _join_t <= 0.0:
			_drop()
	if lost_time >= 0.0:
		lost_time += dt
		_retry -= dt
		if lost_time > 15.0:
			info = {}
			online = true
			_drop(true)
		elif _retry <= 0.0 and _join_t <= 0.0:
			_connect()

class_name FarPeer
extends MultiplayerPeerExtension
## Collegamento fra case diverse: gli stessi messaggi della rete locale, ma passando dal server delle stanze (server/stanze.py, che descrive il formato).
## I pacchetti che si possono perdere (comandi e fotografie della gara) prendono la strada diretta appena c'e' (DirectLink).

const ASIDE := 2 ## tipo di pacchetto fra FarPeer; 0 = deve arrivare, 1 = si puo' perdere
const BUSY := 12 * 1024 ## byte ancora da spedire oltre i quali si saltano i pacchetti che si possono perdere: arriverebbero vecchi

const SLEPT := 12000 ## ms senza lavorare (gioco ridotto a icona) dopo i quali il collegamento non e' piu' affidabile: si rifa' subito
const GIVE_UP := 60000 ## ms di tentativi per riprendere la propria stanza

var waiting := false ## la stanza c'e', ma chi ospita si e' allontanato: si entra quando torna
var code := "" ## codice della stanza, quando il server l'ha dato
var why := "" ## perche' il server ha detto di no
var stun: Array = [] ## servizi che dicono al telefono il suo indirizzo pubblico (data/online.json)
var direct := DirectLink.new()
var pings := {} ## id -> ms di andata e ritorno passando dal server
var _talk_at := 0
var _keys := {} ## solo chi ospita: id -> chiave della strada diretta
var _url := ""
var _key := "" ## solo chi ospita: segreto con cui riprende la stanza
var _holds := false ## il server tiene da parte la stanza se chi ospita sparisce
var _polled := 0
var _lost_at := 0 ## > 0: chi ospita sta riprendendo la stanza, da quando
var _dialed := 0
var _ws := WebSocketPeer.new()
var _first := {}
var _said := false
var _id := 0
var _status := CONNECTION_DISCONNECTED
var _inbox: Array = [] ## [mittente, si puo' perdere, dati]
var _target := 0
var _mode := TRANSFER_MODE_RELIABLE
var _channel := 0
var _refuse := false

func open(url: String, version: int) -> Error:
	_key = Crypto.new().generate_random_bytes(16).hex_encode()
	return _start(url, {"apri": version, "chiave": _key})

func enter(url: String, room: String, version: int) -> Error:
	return _start(url, {"entra": room, "v": version})

func _start(url: String, first: Dictionary) -> Error:
	_url = url
	var e := _dial(first)
	if e == OK:
		_status = CONNECTION_CONNECTING
	return e

func _dial(first: Dictionary) -> Error:
	_first = first
	_said = false
	_dialed = Time.get_ticks_msec()
	_ws = WebSocketPeer.new()
	_ws.heartbeat_interval = 5.0
	_ws.inbound_buffer_size = 1 << 18
	_ws.outbound_buffer_size = 1 << 18
	return _ws.connect_to_url(_url)

## Chi ospita ha perso il server: riprende la stessa stanza. Per il gioco non cambia niente, tranne gli ospiti, che escono e rientrano da soli.
func _redial(now: int) -> void:
	if _lost_at == 0:
		_lost_at = now
		_dialed = -100000
		for id: int in _keys.keys():
			_left(id)
	if now - _lost_at > GIVE_UP:
		_status = CONNECTION_DISCONNECTED
		direct.stop()
	elif now - _dialed > 1500:
		_dial({"riprendi": code, "chiave": _key})

func _poll() -> void:
	if _status == CONNECTION_DISCONNECTED:
		return
	var now := Time.get_ticks_msec()
	if _status == CONNECTION_CONNECTED and _lost_at == 0 and _polled > 0 and now - _polled > SLEPT:
		_ws.close(-1) # senza saluto: il saluto vuol dire "esco apposta"
	elif _lost_at > 0 and _ws.get_ready_state() != WebSocketPeer.STATE_CLOSED and now - _dialed > 6000:
		_ws.close(-1) # tentativo che non risponde
	_polled = now
	_ws.poll()
	var s := _ws.get_ready_state()
	if s == WebSocketPeer.STATE_OPEN and not _said:
		_said = true
		_ws.set_no_delay(true)
		_ws.send_text(JSON.stringify(_first))
	while _status != CONNECTION_DISCONNECTED and _ws.get_available_packet_count() > 0:
		var raw := _ws.get_packet()
		if _ws.was_string_packet():
			_notice(JSON.parse_string(raw.get_string_from_utf8()))
		elif raw.size() >= 5 and _status == CONNECTION_CONNECTED:
			if raw[4] == ASIDE:
				_aside(raw.decode_s32(0), JSON.parse_string(raw.slice(5).get_string_from_utf8()))
			else:
				_inbox.append([raw.decode_s32(0), raw[4] == 1, raw.slice(5)])
	if s == WebSocketPeer.STATE_CLOSED and _status != CONNECTION_DISCONNECTED:
		if _holds:
			_redial(now)
		else:
			_status = CONNECTION_DISCONNECTED
			direct.stop()
	if _status == CONNECTION_CONNECTED and _lost_at == 0:
		direct.poll()
		if Time.get_ticks_msec() >= _talk_at:
			_talk_at = Time.get_ticks_msec() + 1000
			for id: int in _keys if _id == 1 else [1]:
				_tell(id)

## Messaggi fra i due FarPeer, che il gioco non vede: indirizzi per la strada diretta e misura del ritardo.
## Si ripetono ogni secondo, quindi possono anche perdersi.
func _tell(id: int) -> void:
	var d := {"p": Time.get_ticks_msec()}
	if not direct.up(id):
		d.a = direct.mine
		if _id == 1:
			d.k = _keys[id].hex_encode()
	_send(id, ASIDE, JSON.stringify(d).to_utf8_buffer())

func _aside(from: int, d: Variant) -> void:
	if not d is Dictionary or (_id == 1 and not _keys.has(from)):
		return
	if d.has("q"):
		pings[from] = clampi(Time.get_ticks_msec() - int(d.q), 0, 9999)
	if d.has("p"):
		_send(from, ASIDE, JSON.stringify({"q": int(d.p)}).to_utf8_buffer())
	if _id != 1 and d.get("k") is String and d.k.length() == 16 and d.k.is_valid_hex_number():
		direct.open(1, d.k.hex_decode())
	if d.get("a") is Array:
		direct.places(from, d.a)

## Ritardo verso un giocatore: {diretto, ms}; ms < 0 se non si sa ancora.
func delay(id: int) -> Dictionary:
	return {"diretto": true, "ms": roundi(direct.ping(id))} if direct.up(id) else {"diretto": false, "ms": int(pings.get(id, -1))}

func _send(to: int, kind: int, data: PackedByteArray) -> Error:
	if _lost_at > 0:
		return OK # non c'e' nessuno ad ascoltare: chi rientra riceve tutto da capo
	var out := PackedByteArray()
	out.resize(5)
	out.encode_s32(0, to)
	out[4] = kind
	out.append_array(data)
	return _ws.send(out)

func _notice(d: Variant) -> void:
	if not d is Dictionary:
		return
	if d.has("errore"):
		why = str(d.errore).left(120)
		_close()
	elif d.has("attesa"):
		waiting = true
		code = str(d.get("codice", ""))
	elif d.has("id") and _lost_at > 0:
		_lost_at = 0
		direct.refresh()
	elif d.has("id"):
		waiting = false
		_holds = d.get("tiene") == true
		_id = int(d.id)
		code = str(d.get("codice", ""))
		_status = CONNECTION_CONNECTED
		direct.arrived.connect(func(from: int, data: PackedByteArray) -> void: _inbox.append([from, true, data]))
		direct.start(stun)
		if _id != 1:
			peer_connected.emit(1)
	elif d.has("entrato"):
		_keys[int(d.entrato)] = DirectLink.new_key()
		direct.open(int(d.entrato), _keys[int(d.entrato)])
		peer_connected.emit(int(d.entrato))
	elif d.has("uscito"):
		_left(int(d.uscito))

func _left(id: int) -> void:
	_inbox = _inbox.filter(func(m: Array) -> bool: return m[0] != id) # chi e' uscito non conta piu'
	_keys.erase(id)
	pings.erase(id)
	direct.forget(id)
	peer_disconnected.emit(id)

func _put_packet_script(data: PackedByteArray) -> Error:
	if _status != CONNECTION_CONNECTED:
		return ERR_UNCONFIGURED
	var can_drop := _mode != TRANSFER_MODE_RELIABLE
	if can_drop and direct.up(_target):
		direct.send(_target, data)
		return OK
	if can_drop and _ws.get_current_outbound_buffered_amount() > BUSY:
		return OK
	return _send(_target, int(can_drop), data)

func _get_packet_script() -> PackedByteArray:
	return _inbox.pop_front()[2] if not _inbox.is_empty() else PackedByteArray()

func _get_available_packet_count() -> int:
	return _inbox.size()

func _get_packet_peer() -> int:
	return _inbox[0][0] if not _inbox.is_empty() else 0

func _get_packet_mode() -> MultiplayerPeer.TransferMode:
	return TRANSFER_MODE_UNRELIABLE if not _inbox.is_empty() and _inbox[0][1] else TRANSFER_MODE_RELIABLE

func _get_packet_channel() -> int:
	return 0

func _get_max_packet_size() -> int:
	return 16 * 1024 - 5

func _close() -> void:
	_status = CONNECTION_DISCONNECTED
	_inbox.clear()
	direct.stop()
	_ws.close()
	_ws.poll() # il saluto parte subito: dopo nessuno lo aggiorna piu'

func _disconnect_peer(_peer: int, _force: bool) -> void:
	pass # chi ospita non caccia nessuno: chi viene rifiutato si scollega da solo

func _get_connection_status() -> MultiplayerPeer.ConnectionStatus:
	return _status

func _get_unique_id() -> int:
	return _id

func _is_server() -> bool:
	return _id == 1

func _is_server_relay_supported() -> bool:
	return false

func _set_target_peer(id: int) -> void:
	_target = id

func _set_transfer_mode(m: MultiplayerPeer.TransferMode) -> void:
	_mode = m

func _get_transfer_mode() -> MultiplayerPeer.TransferMode:
	return _mode

func _set_transfer_channel(c: int) -> void:
	_channel = c

func _get_transfer_channel() -> int:
	return _channel

func _set_refuse_new_connections(on: bool) -> void:
	_refuse = on

func _is_refusing_new_connections() -> bool:
	return _refuse

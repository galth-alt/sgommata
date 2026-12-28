class_name Records
## Migliori giri fatti su questo telefono, in user://tempi.json: una classifica per ogni pista, cilindrata e scelta dei cubi.
## Di ogni coppia pilota + kart resta solo il giro migliore: la classifica dice con quale veicolo si va piu' forte.

const PATH := "user://tempi.json"
const KEEP := 10

static var all := {} ## "pista|cc|cubi" -> [{tempo, pilota, kart, modo, data}], dal piu' veloce
static var _ready := false

static func key(track: String, cc: String, cubes: bool) -> String:
	return "%s|%s|%s" % [track, cc, "cubi" if cubes else "puliti"]

static func _load() -> void:
	if _ready:
		return
	_ready = true
	all = {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH)) if FileAccess.file_exists(PATH) else null
	if not d is Dictionary:
		return
	for k: String in d:
		if d[k] is Array:
			all[k] = d[k].filter(func(e: Variant) -> bool: return e is Dictionary and e.get("tempo") is float and e.tempo > 0.0 and e.get("pilota") is String and e.get("kart") is String)

static func list(track: String, cc: String, cubes: bool) -> Array:
	_load()
	return all.get(key(track, cc, cubes), [])

## Il record: {} se nessuno ha ancora girato.
static func best(track: String, cc: String, cubes: bool) -> Dictionary:
	var l := list(track, cc, cubes)
	return l[0] if not l.is_empty() else {}

## Aggiunge un giro. Torna il posto in classifica (1 = record), 0 se quella coppia aveva gia' fatto meglio o non entra fra i primi.
static func add(track: String, cc: String, cubes: bool, driver: String, kart: String, time: float, how: String) -> int:
	_load()
	var l := list(track, cc, cubes).duplicate()
	for e: Dictionary in l:
		if e.pilota == driver and e.kart == kart:
			if e.tempo <= time:
				return 0
			l.erase(e)
			break
	var mine := {"tempo": time, "pilota": driver, "kart": kart, "modo": how, "data": Time.get_date_string_from_system()}
	var at := 0
	while at < l.size() and l[at].tempo <= time:
		at += 1
	if at >= KEEP:
		return 0
	l.insert(at, mine)
	all[key(track, cc, cubes)] = l.slice(0, KEEP)
	_save()
	return at + 1

## Contro il tempo: la distanza record su una pista, {} se non c'e'. Sta nello stesso file, con i metri al posto dei secondi.
static func farthest(track: String, cc: String) -> Dictionary:
	_load()
	var l: Array = all.get("%s|%s|lontano" % [track, cc], [])
	return l[0] if not l.is_empty() else {}

## Torna vero se e' un record nuovo.
static func add_far(track: String, cc: String, metres: float, driver: String, kart: String) -> bool:
	var old := farthest(track, cc)
	if metres <= 0.0 or (not old.is_empty() and float(old.tempo) >= metres):
		return false
	all["%s|%s|lontano" % [track, cc]] = [{"tempo": metres, "pilota": driver, "kart": kart, "modo": "tempo", "data": Time.get_date_string_from_system()}]
	_save()
	return true

## Prima su un file a parte: se il telefono si spegne a meta' i tempi vecchi restano.
static func _save() -> void:
	var f := FileAccess.open(PATH + ".nuovo", FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(all))
	f.close()
	DirAccess.rename_absolute(PATH + ".nuovo", PATH)

static func kart_name(id: String) -> String:
	return str(Catalog.by_id(Catalog.karts, id).get("nome", id))

static func driver_name(id: String) -> String:
	return str(Catalog.by_id(Catalog.characters, id).get("nome", id))

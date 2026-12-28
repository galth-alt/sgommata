class_name Catalog
## Carica e valida i contenuti da data/*.json. Aggiungere una pista, un pilota o un kart = aggiungere una voce al JSON.

const STATS := ["velocita", "accelerazione", "maneggevolezza", "peso", "miniturbo", "trazione"]
const STAT_BUDGET := 34

static var tracks: Array = []
static var arenas: Array = [] ## anelli larghissimi per Battaglia e Bomba: stessi campi di una pista
static var characters: Array = []
static var karts: Array = []
static var items: Array = []
static var engines: Dictionary = {} ## kart -> voce del motore
static var phys: Dictionary = {}

static func ensure() -> void:
	if not phys.is_empty():
		return
	tracks = _read("tracks")
	arenas = _read("arene")
	characters = _read("characters")
	karts = _read("karts")
	items = _read("items")
	engines = _read("motori")
	phys = _read("physics")

static func _read(file: String) -> Variant:
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % file))
	assert(v != null, "JSON non valido: " + file)
	return v

static func by_id(list: Array, id: String) -> Dictionary:
	for e: Dictionary in list:
		if e.id == id:
			return e
	return {}

## Errori di catalogo leggibili; lista vuota = tutto a posto.
static func validate() -> PackedStringArray:
	ensure()
	var err := PackedStringArray()
	for pair: Array in [["piste", tracks, 12], ["personaggi", characters, 20], ["kart", karts, 20], ["oggetti", items, 12]]:
		if pair[1].size() < pair[2]:
			err.append("%s: %d su %d" % [pair[0], pair[1].size(), pair[2]])
		var seen := {}
		for e: Dictionary in pair[1]:
			if seen.has(e.id):
				err.append("id doppio: " + str(e.id))
			seen[e.id] = true
	for e: Dictionary in characters + karts:
		var sum := 0
		for k: String in STATS:
			var v := int(e.stats.get(k, 0))
			if v < 1 or v > 10:
				err.append("%s.%s fuori scala" % [e.id, k])
			sum += v
		if sum != STAT_BUDGET:
			err.append("%s: budget %d" % [e.id, sum])
	for it: Dictionary in items:
		for k: String in ["nome", "uso", "n", "forza", "pesi", "suono"]:
			if not it.has(k):
				err.append("oggetto %s: manca %s" % [it.id, k])
		if it.get("pesi", []).size() != 4:
			err.append("oggetto %s: servono 4 pesi" % it.id)
	for k: Dictionary in karts:
		if not engines.has(k.id):
			err.append("kart %s: manca la voce in motori.json" % k.id)
	for t: Dictionary in tracks + arenas:
		for k: String in ["points", "width", "surface", "look", "brano", "obstacles", "shortcuts", "laps", "item_rows"]:
			if not t.has(k):
				err.append("%s: manca %s" % [t.id, k])
		if (t.shortcuts.is_empty() or t.obstacles.is_empty()) and not t.get("solo_pista", false):
			err.append("%s: senza scorciatoia o ostacoli" % t.id)
	return err

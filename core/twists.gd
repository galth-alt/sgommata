class_name Twists
## Gare a sorpresa: ogni volta una regola diversa, estratta con il seme della gara (quindi uguale per tutti).

const LIST := {
	"contrario": {"nome": "PISTA AL CONTRARIO", "nota": "Stessa pista, altro verso"},
	"mille": {"nome": "TUTTI A 1000 CC", "nota": "Tenetevi forte"},
	"puliti": {"nome": "SENZA OGGETTI", "nota": "Niente cubi: conta solo la guida"},
	"gazzosa": {"nome": "SOLO GAZZOSA", "nota": "In ogni cubo una Gazzosa"},
	"gomme": {"nome": "PIOGGIA DI COPERTONI", "nota": "Nei cubi solo cose da lanciare"},
	"turbo": {"nome": "TURBO A VOLONTÀ", "nota": "In ogni cubo dei Peperini"},
}
const ONLY := {"gazzosa": {"gazzosa": 1.0}, "gomme": {"copertone": 3.0, "calabrone": 1.0}, "turbo": {"peperino": 1.0, "tris": 2.0, "peperino_oro": 1.0}}

static func choose(info: Dictionary, rng: RandomNumberGenerator) -> void:
	var can := LIST.keys()
	if not reversible(Catalog.tracks[info.track]):
		can.erase("contrario")
	if info.cc == "1000":
		can.erase("mille")
	info.twist = can[rng.randi_range(0, can.size() - 1)]
	if info.twist == "mille":
		info.cc = "1000"

## Con il mare il paesaggio e' costruito per un verso solo; un dirupo non si risale.
static func reversible(t: Dictionary) -> bool:
	return t.get("mare", {}).is_empty() and not t.ramps.any(func(r: Dictionary) -> bool: return r.has("volo"))

static func apply(world: RaceWorld, twist: String) -> void:
	world.only = ONLY.get(twist, world.only)
	if twist == "puliti":
		world.items.on = false
		world.items.boxes.clear()

## La stessa pista percorsa nell'altro verso: si parte dalla stessa linea.
static func backwards(t: Dictionary) -> Dictionary:
	var o := t.duplicate(true)
	o.contrario = true
	o.points = [t.points[0]]
	for i in range(t.points.size() - 1, 0, -1):
		o.points.append(t.points[i])
	var long := 0.0
	for i in t.points.size():
		var a: Array = t.points[i]
		var b: Array = t.points[(i + 1) % t.points.size()]
		long += Vector2(a[0] - b[0], a[1] - b[1]).length()
	o.ramps = o.ramps.filter(func(r: Dictionary) -> bool: return not r.get("solo_andata", false)) # al contrario finirebbero sulla griglia di partenza
	for r: Dictionary in o.ramps: # `at` e' la cima della rampa: ora si sale dall'altra parte
		r.at = fposmod(1.0 - float(r.at) + float(r.len) / long, 1.0)
	for p: Dictionary in o.pads:
		p.at = fposmod(1.0 - float(p.at) - float(p.len) / long, 1.0)
		p.lat = -float(p.lat)
	for x: Dictionary in o.obstacles:
		x.at = 1.0 - float(x.at)
		x.lat = -float(x.lat)
	for i in o.item_rows.size():
		o.item_rows[i] = 1.0 - float(o.item_rows[i])
	for z: Dictionary in o.get("zones", []) + o.get("tunnel", []):
		var was: float = z.at
		z.at = 1.0 - float(z.to)
		z.to = 1.0 - was
	for z: Dictionary in o.get("rilievi", []) + o.get("pieghe", []):
		var was: float = z.at
		z.at = 1.0 - float(z.to)
		z.to = 1.0 - was
		if z.get("tipo", "") == "gradoni": # letti dall'altro capo cominciano scendendo
			z.alto = -float(z.alto)
	for s: Dictionary in o.shortcuts:
		var was: float = s.from
		s.from = 1.0 - float(s.to)
		s.to = 1.0 - was
	return o

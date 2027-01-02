class_name HudLayout
## Dove sta ogni elemento dell'HUD in ognuno dei tre stili, e come l'ha spostato chi gioca. Il disegno e' in game/hud_skin.gd.
## Le misure sono nelle unita' dello schermo di gioco (alto 720, largo quanto serve): ogni posto parte da un angolo o dal centro in alto.

const STYLES := {"fascia": "Fascia unica", "pulito": "Pulito", "fumetto": "Fumetto"}
const NAMES := {"fascia": "Fascia con posizione, giri e tempo", "posizione": "Posizione", "giro": "Giro", "tempo": "Tempo", "classifica": "Classifica", "mappa": "Minimappa",
	"centro": "Scia, punti delle squadre, conto alla rovescia", "avviso": "Avviso di pericolo", "drift": "Drift", "brake": "Freno", "gas": "Gas", "item": "Oggetto", "look": "Guarda dietro",
	"pause": "Pausa", "sterzo": "Sterzo", "sx": "Freccia sinistra", "dx": "Freccia destra", "slider": "Sterzo"}
const TOUCH := ["drift", "brake", "gas", "item", "look", "pause"] ## pulsanti tondi
const STEER := ["sterzo", "sx", "dx", "slider"]
const BIG := Vector2(0.5, 1.8) ## quanto si puo' rimpicciolire e ingrandire un elemento
const FAINT := 0.2 ## sotto non si vedrebbe piu', e un pulsante invisibile non si ritrova
const TL := Vector2.ZERO
const TC := Vector2(0.5, 0)
const TR := Vector2(1, 0)
const BL := Vector2(0, 1)
const BR := Vector2(1, 1)
static var _specs := {} ## i posti di partenza gia' calcolati: si chiedono a ogni fotogramma
static var version := 0 ## cresce a ogni modifica: chi disegna sa quando rimettere a posto

static func style() -> String:
	return Settings.v.hud if STYLES.has(Settings.v.hud) else "fascia"

## Le scritte in alto al centro lasciano il posto alla fascia.
static func top(st: String) -> float:
	return 88.0 if st == "fascia" else 0.0

## Tutti gli elementi di uno stile, compresi quelli che si vedono solo a volte.
static func ids(st: String) -> Array:
	var out := spec(st).keys()
	var slide: bool = Settings.v.steer_mode == 0
	return out.filter(func(id: String) -> bool: return not id in STEER or (id == "slider") == slide)

## id -> [angolo di partenza, centro rispetto all'angolo, misure]. solo = allenamento e Contro il tempo: al posto della posizione c'e' un numero piu' largo.
static func spec(st: String, solo := false) -> Dictionary:
	var auto: bool = Settings.v.auto_gas # il gas automatico serve solo prima del via: il suo posto vicino al pollice va allo specchietto
	var key := [st, solo, auto]
	if _specs.has(key):
		return _specs[key]
	var o := {}
	_specs[key] = o
	match st:
		"pulito":
			_box(o, "posizione", TL, 40, 16, 300, 126)
			_box(o, "giro", TL, 46, 150, 150, 36)
			_box(o, "tempo", TL, 204, 150, 230, 36)
			_box(o, "classifica", TL, 40, 206, 250, 174)
			_box(o, "mappa", TR, -400, 26, 200, 140)
			_round(o, "pause", TR, -90, 66, 42)
			_round(o, "drift", BR, -130, -130, 92)
			_round(o, "brake", BR, -330, -90, 62)
			_round(o, "item", BR, -130, -330, 66)
			_round(o, "gas", BR, -420 if auto else -330, -250, 72)
			_round(o, "look", BR, -252, -238 if auto else -402, 44)
			_round(o, "sx", BL, 150, -135, 92)
			_round(o, "dx", BL, 372, -135, 92)
		"fumetto":
			_box(o, "posizione", TL, 44, 24, 300 if solo else 190, 96 if solo else 128)
			_box(o, "giro", TL, 360 if solo else 248, 24, 150 if solo else 190, 96 if solo else 58)
			_box(o, "tempo", TL, 34 if solo else 240, 134 if solo else 94, 300 if solo else 190, 54 if solo else 58)
			_box(o, "classifica", TL, 30, 176, 232, 160)
			_box(o, "mappa", TR, -410, 22, 244, 168)
			_round(o, "pause", TR, -84, 68, 42)
			_round(o, "drift", BR, -130, -130, 92)
			_round(o, "brake", BR, -330, -98, 66)
			_round(o, "item", BR, -130, -330, 68)
			_round(o, "gas", BR, -430 if auto else -330, -262, 72)
			_round(o, "look", BR, -258, -252 if auto else -410, 50)
			_round(o, "sx", BL, 146, -132, 92)
			_round(o, "dx", BL, 372, -132, 92)
		_:
			_box(o, "fascia", TC, -320, 18, 640, 76)
			_box(o, "classifica", TL, 30, 22, 200, 356)
			_box(o, "mappa", TR, -360, 18, 236, 168)
			_round(o, "pause", TR, -66, 60, 42)
			_round(o, "drift", BR, -124, -124, 100)
			_round(o, "brake", BR, -304 if auto else -320, -124 if auto else -86, 58)
			_round(o, "item", BR, -124, -312, 66)
			_round(o, "gas", BR, -390 if auto else -334, -262 if auto else -230, 72)
			_round(o, "look", BR, -243 if auto else -240, -243 if auto else -376, 46)
			_box(o, "sterzo", BL, 44, -208, 440, 160)
	_box(o, "slider", BL, 30, -174, 520, 108)
	_box(o, "centro", TC, -150, top(st) + 10, 300, 84)
	_box(o, "avviso", TC, -50, top(st) + 98, 100, 100)
	return o

static func _box(o: Dictionary, id: String, from: Vector2, x: float, y: float, w: float, h: float) -> void:
	o[id] = [from, Vector2(x + w * 0.5, y + h * 0.5), Vector2(w, h)]

static func _round(o: Dictionary, id: String, from: Vector2, x: float, y: float, r: float) -> void:
	o[id] = [from, Vector2(x, y), Vector2(r, r) * 2.0]

# ---------- scelte di chi gioca ----------

## Spostamento x, y dal posto di partenza, grandezza e opacita'.
static func custom(st: String, id: String) -> Array:
	var a: Variant = (Settings.v.hud_custom as Dictionary).get(st, {})
	a = a.get(id) if a is Dictionary else null
	if not a is Array or a.size() != 4:
		return [0.0, 0.0, 1.0, 1.0]
	return [float(a[0]), float(a[1]), clampf(a[2], BIG.x, BIG.y), clampf(a[3], FAINT, 1.0)]

## Solo in memoria: su disco ci va con save(), a gesto finito.
static func change(st: String, id: String, a: Array) -> void:
	var all: Dictionary = Settings.v.hud_custom
	if not all.get(st) is Dictionary:
		all[st] = {}
	if a == [0.0, 0.0, 1.0, 1.0]:
		all[st].erase(id)
	else:
		all[st][id] = a
	version += 1

static func save() -> void:
	Settings.put("hud_custom", Settings.v.hud_custom)

static func reset(st: String) -> void:
	(Settings.v.hud_custom as Dictionary).erase(st)
	version += 1
	save()

static func choose(st: String) -> void:
	version += 1
	Settings.put("hud", st)

## [centro, misure, grandezza, opacita'] di un elemento su uno schermo grande area. Non esce mai dallo schermo.
static func place(st: String, id: String, area: Vector2, e: Array) -> Array:
	var c := custom(st, id)
	return [inside((e[0] as Vector2) * area + e[1] + Vector2(c[0], c[1]), e[2] * c[2], area), e[2], c[2], c[3]]

static func inside(mid: Vector2, whole: Vector2, area: Vector2) -> Vector2:
	var h := whole * 0.5
	return Vector2(clampf(mid.x, h.x, maxf(area.x - h.x, h.x)), clampf(mid.y, h.y, maxf(area.y - h.y, h.y)))

## Cambia quando gli elementi vanno rimessi a posto.
static func stamp(area: Vector2, solo := false) -> String:
	return "%d %s %s %s %s %s" % [version, style(), area, solo, Settings.v.auto_gas, Settings.v.steer_mode]

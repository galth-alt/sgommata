class_name SplatView
extends Control
## Torta in faccia: la panna copre quasi tutta la visuale, sotto a comandi e informazioni. Le chiazze colano
## e se ne vanno una alla volta: ognuna ha un proprio istante, quindi ogni secondo tolto (con uno scatto) ne pulisce subito qualcuna.

const COVER := 0.86 ## parte dello schermo coperta: resta qualche spiraglio, in posti sempre diversi
const CELLS := Vector2i(40, 18) ## griglia con cui si misura quanto e' coperto
const BODY := 0.74 ## raggio pieno della chiazza rispetto alle punte
var spots: Array = [] ## {p, r, born, gone, shape, slide}
var left := 0.0
var _age := 0.0
var _rng := RandomNumberGenerator.new()

func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)

## Butta chiazze nei punti ancora scoperti finche' lo schermo e' quasi pieno.
static func layout(area: Vector2, secs: float, rng: RandomNumberGenerator) -> Array:
	var out := []
	var free: Array[Vector2] = []
	for y in CELLS.y:
		for x in CELLS.x:
			free.append(Vector2(x + 0.5, y + 0.5) / Vector2(CELLS) * area)
	var most := free.size() * (1.0 - COVER)
	while free.size() > most:
		var r := rng.randf_range(0.17, 0.3) * area.y
		var p := free[rng.randi() % free.size()]
		free = free.filter(func(c: Vector2) -> bool: return c.distance_to(p) > r * BODY)
		out.append({"p": p, "r": r, "born": 0.012 * out.size(), "gone": rng.randf_range(0.06, 0.6) * secs, "slide": rng.randf_range(0.05, 0.3), "shape": _shape(rng)})
	return out

## Contorno a lobi, sempre diverso: panna schizzata.
static func _shape(rng: RandomNumberGenerator) -> PackedVector2Array:
	var a := PackedVector2Array()
	var turn := [rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU]
	for i in 48:
		var t := TAU * i / 48.0
		a.append(Vector2.from_angle(t) * (0.82 + 0.08 * sin(t * 3.0 + turn[0]) + 0.06 * sin(t * 5.0 + turn[1]) + 0.05 * sin(t * 9.0 + turn[2])))
	return a

func throw(secs: float) -> void:
	_rng.randomize()
	spots = layout(size, secs, _rng)
	_age = 0.0

## cream = secondi rimasti secondo la simulazione.
func tick(dt: float, cream: float) -> void:
	_age += dt
	if left <= 0.0 and cream <= 0.0:
		return
	left = cream
	if cream <= 0.0:
		spots = []
	queue_redraw()

func _draw() -> void:
	for s: Dictionary in spots:
		var grow := smoothstep(0.0, 0.14, _age - float(s.born))
		var fade := smoothstep(0.0, 0.55, left - float(s.gone))
		if grow <= 0.0 or fade <= 0.0:
			continue
		var at: Vector2 = s.p + Vector2(0, (1.0 - fade) * 60.0 + _age * s.slide * 14.0) # scivola giu' piano
		var r: float = s.r * (grow * 1.12 - 0.12 * smoothstep(0.14, 0.3, _age - float(s.born)))
		var k := 0.55 + 0.45 * fade
		for l: Array in [[1.06, Color("d9b58e", 0.85 * fade), Vector2(0, 5)], [1.0, Color("fff3df", 0.96 * fade), Vector2.ZERO], [0.62, Color("fffdf8", 0.96 * fade), Vector2(-0.12, -0.14) * r]]:
			draw_set_transform(at + l[2], 0.0, Vector2.ONE * r * l[0] * k)
			draw_colored_polygon(s.shape, l[1])
	draw_set_transform(Vector2.ZERO)

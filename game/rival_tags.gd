class_name RivalTags
extends Control
## Bollini di chi sta dietro o di fianco: colore del suo kart, posizione in gara e metri. Il bordo va dal giallo al rosso quando si avvicina.

const FAR := 22.0 ## metri oltre i quali nessun bollino
const AHEAD := 2.5 ## chi e' davanti di piu' si vede gia' da solo
const SIDE := 4.0 ## meno di cosi' dietro = di fianco
const MOST := 3 ## i piu' vicini: di piu' sarebbe confusione
const GAP := 96.0 ## fra due bollini affiancati

var race: Race
var font := ThemeDB.fallback_font
var tags := {} ## kart -> {at, near, a, place, meters}

func setup(r: Race) -> void:
	race = r
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)

## Dove sta p rispetto a chi guarda da at verso yaw: x = metri a destra, y = metri dietro.
static func seen(at: Vector3, yaw: float, p: Vector3) -> Vector2:
	var f := KartSim.dir(yaw)
	var d := p - at
	return Vector2(d.dot(Vector3(-f.z, 0, f.x)), -d.dot(f))

## I rivali da segnalare, dal piu' vicino: [kart, dove, metri].
func rivals() -> Array:
	var out := []
	var w := race.world
	var m := race.me()
	if w.alone or w.time < 1.5 or m.finish_time >= 0.0 or m.out or m.lost() or race.watch or race.touch.looking():
		return out
	for i in w.karts.size():
		var k := w.karts[i]
		if i == race.mine or k.out or k.lost() or k.finish_time >= 0.0 or absf(k.pos.y - m.pos.y) > 6.0:
			continue
		var s := seen(m.pos, m.vyaw, k.pos)
		if s.length() > FAR or s.y < -AHEAD:
			continue
		if not w.arena() and absf(wrapf(k.loc.s - m.loc.s, -w.track.length * 0.5, w.track.length * 0.5)) > FAR * 2.0: # vicino in linea d'aria, ma su un altro tratto di pista
			continue
		out.append([i, s, s.length()])
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[2] < b[2])
	return out.slice(0, MOST)

## Sotto il kart chi insegue, piu' in alto accanto al kart chi affianca. I pulsanti restano liberi.
func spot(s: Vector2) -> Vector2:
	var t := smoothstep(SIDE + 1.0, SIDE - 1.0, s.y)
	var side := 1.0 if s.x >= 0.0 else -1.0
	var back := clampf(size.x * 0.5 + s.x * 60.0, 560.0, size.x - 460.0)
	return Vector2(lerpf(back, size.x * 0.5 + side * 235.0, t), size.y - lerpf(88.0, 410.0, t))

func tick(dt: float) -> void:
	var now := rivals()
	var places := {}
	for r: Array in now:
		places[r[0]] = spot(r[1])
	_spread(places)
	for r: Array in now:
		var i: int = r[0]
		if not tags.has(i):
			tags[i] = {"at": places[i], "a": 0.0}
		var g: Dictionary = tags[i]
		g.at = g.at.lerp(places[i], 1.0 - exp(-12.0 * dt))
		g.near = clampf(1.0 - r[2] / FAR, 0.0, 1.0)
		g.place = race.world.order.find(i) + 1
		g.meters = maxi(roundi(r[2]), 1)
	for i: int in tags.keys():
		var g: Dictionary = tags[i]
		g.a = move_toward(g.a, 1.0 if places.has(i) else 0.0, dt * 6.0)
		if g.a <= 0.0:
			tags.erase(i)
	queue_redraw()

## Due bollini alla stessa altezza non si coprono mai: si scostano l'uno dall'altro.
func _spread(places: Dictionary) -> void:
	var ids := places.keys()
	ids.sort_custom(func(a: int, b: int) -> bool: return places[a].x < places[b].x if places[a].x != places[b].x else a < b)
	for q in range(1, ids.size()):
		for p in q:
			var a: Vector2 = places[ids[p]]
			var b: Vector2 = places[ids[q]]
			if absf(a.y - b.y) < GAP + 20.0 and b.x - a.x < GAP:
				places[ids[q]].x = a.x + GAP

static func tint(near: float) -> Color:
	return Color.from_hsv((50.0 - 48.0 * near) / 360.0, 0.85, 1.0)

func _draw() -> void:
	for i: int in tags:
		var g: Dictionary = tags[i]
		var a: float = g.a
		draw_set_transform(g.at, 0.0, Vector2.ONE * (0.8 + 0.35 * g.near)) # si ingrandisce il disegno, non il carattere
		draw_circle(Vector2.ZERO, 43.0, Color(0.08, 0.05, 0.14, 0.8 * a))
		draw_circle(Vector2.ZERO, 40.0, Color(tint(g.near), a))
		draw_circle(Vector2.ZERO, 32.0, Color(Color(Catalog.karts[race.grid_info[i].kart].colori[0]), a))
		_text("%d°" % g.place, 11.0, 32, a)
		_text("%d m" % g.meters, 68.0, 25, a)
	draw_set_transform(Vector2.ZERO)

func _text(s: String, y: float, px: int, a: float) -> void:
	var p := Vector2(-font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x * 0.5, y)
	draw_string_outline(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 8, Color(0.08, 0.05, 0.14, a))
	draw_string(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(1, 1, 1, a))

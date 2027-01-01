class_name RivalTags
extends Control
## Archi per terra attorno al proprio kart, dalla parte di chi sta dietro o di fianco. Piu' il rivale e' vicino, piu' l'arco e' spesso, largo e rosso.

const FAR := 22.0 ## metri oltre i quali nessun arco
const AHEAD := 2.5 ## chi e' davanti di piu' si vede gia' da solo
const MOST := 3 ## i piu' vicini: di piu' sarebbe confusione
const RING := 1.95 ## metri dal centro del kart
const THICK := [0.07, 0.17] ## meta' spessore in metri, da lontano e da vicino
const WIDE := [0.3, 0.52] ## meta' apertura in radianti, da lontano e da vicino
const EDGE := 0.07 ## bordo scuro: si deve vedere anche su neve e sabbia
const DARK := Color(0.08, 0.05, 0.14)
const CUTS := 14 ## spicchi di ogni arco

var race: Race
var tags := {} ## kart -> {turn, near, a}: turn = da che parte, 0 = dritto dietro, positivo = a destra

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

## Da che parte del kart di chi gioca si trova p, seguendo la pendenza del kart.
static func side(me: Transform3D, p: Vector3) -> float:
	var d := me.basis.inverse() * (p - me.origin)
	return atan2(d.x, d.z)

func tick(dt: float) -> void:
	var now := {}
	var me := race.views[race.mine].transform
	for r: Array in rivals():
		var i: int = r[0]
		var turn := side(me, race.views[i].position)
		var near := clampf(1.0 - r[2] / FAR, 0.0, 1.0)
		now[i] = true
		if not tags.has(i):
			tags[i] = {"turn": turn, "near": near, "a": 0.0}
		var g: Dictionary = tags[i]
		g.turn = lerp_angle(g.turn, turn, 1.0 - exp(-14.0 * dt))
		g.near = lerpf(g.near, near, 1.0 - exp(-8.0 * dt))
	for i: int in tags.keys():
		var g: Dictionary = tags[i]
		g.a = move_toward(g.a, 1.0 if now.has(i) else 0.0, dt * 6.0)
		if g.a <= 0.0:
			tags.erase(i)
	queue_redraw()

static func tint(near: float) -> Color:
	return Color.from_hsv((50.0 - 44.0 * near) / 360.0, 0.88, 1.0)

## Un punto per terra attorno al kart, in coordinate di questo foglio. Nell'Eliminazione la telecamera sta in un'immagine con misure sue.
func ground(turn: float, far_: float) -> Vector2:
	var at := race.views[race.mine].transform * Vector3(sin(turn) * far_, 0.06, cos(turn) * far_)
	return race.cam.unproject_position(at) * size / race.cam.get_viewport().get_visible_rect().size

## Le sei file di punti di un arco, da dentro a fuori: sfumato, scuro, colore, colore, scuro, sfumato.
func shape(g: Dictionary) -> PackedVector2Array:
	var out := PackedVector2Array()
	var h := lerpf(THICK[0], THICK[1], g.near)
	var wide := lerpf(WIDE[0], WIDE[1], g.near)
	for q in CUTS + 1:
		var t := q * 2.0 / CUTS - 1.0
		var full := sqrt(1.0 - pow(t, 4.0)) # le punte si chiudono tonde
		for d: float in [-h - EDGE, -h - EDGE * 0.6, -h, h, h + EDGE * 0.6, h + EDGE]:
			out.append(ground(g.turn + t * wide, RING + d * full))
	return out

func _draw() -> void:
	if tags.is_empty() or race.cam.is_position_behind(race.views[race.mine].position):
		return
	var ids := tags.keys()
	ids.sort_custom(func(a: int, b: int) -> bool: return tags[a].near < tags[b].near) # il piu' vicino sopra a tutti
	var order := PackedInt32Array()
	for q in CUTS:
		for c in 5:
			var n := q * 6 + c
			order.append_array([n, n + 1, n + 6, n + 1, n + 7, n + 6])
	for i: int in ids:
		var g: Dictionary = tags[i]
		var mid := Color(tint(g.near), 0.95 * g.a)
		var rim := Color(DARK, 0.6 * g.a)
		var none := Color(DARK, 0.0)
		var colors := PackedColorArray()
		for q in CUTS + 1:
			colors.append_array([none, rim, mid, mid, rim, none])
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), order, shape(g), colors)

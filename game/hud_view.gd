class_name HudView
extends Control
## Posizione, classifica, giri, tempo, minimappa, linee di velocita e lampi.

var race: Race
var font := ThemeDB.fallback_font
var rows: Array = [] ## punti della pista gia in scala
var overpasses: Array[PackedVector2Array] = []
var origin := Vector2.ZERO
var k := 1.0
var rank := 0
var pop := 0.0
var speed_fx := 0.0
var wake_fx := 0.0
var wake_burst := 0.0
var flash := Color(1, 1, 1, 0)
var _t := 0.0
const ROW_TOP := 212.0
const ROW := 31.0
var _top := {} ## record della pista mostrato in allenamento
var _top_for := -1
var threat := {} ## {id, near}: oggetto che sta puntando chi gioca
var names: Array[String] = []
var row_y := PackedFloat32Array() ## dove sta ora la riga di ogni kart
const MAP := Vector2(230, 170)
var map := Control.new() ## il disegno della pista: non cambia mai, quindi si fa una volta sola

func setup(r: Race) -> void:
	race = r
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var t := r.world.track
	var box := Rect2(t.main.pts[0].x, t.main.pts[0].z, 0, 0)
	for p in t.main.pts:
		box = box.expand(Vector2(p.x, p.z))
	k = minf(MAP.x / box.size.x, MAP.y / box.size.y)
	origin = box.position
	rows = _line(t.main.pts)
	rows.append(rows[0])
	for bridge in r.track_view.bridge_decks:
		var line := PackedVector2Array()
		for p in bridge: line.append((Vector2(p.x, p.z) - origin) * k)
		if line.size() > 1: overpasses.append(line)
	for i in r.grid_info.size():
		var who: String = "TU" if i == r.mine else str(r.grid_info[i].nome)
		names.append(who if who.length() <= 14 else who.left(13) + "…")
		row_y.append(i)
	map.mouse_filter = MOUSE_FILTER_IGNORE
	map.show_behind_parent = true # i pallini dei kart stanno sopra
	map.draw.connect(_draw_map)
	add_child(map)
	resized.connect(_place_map)
	_place_map()

func _place_map() -> void:
	map.position = Vector2(size.x - 300 - MAP.x, 34)

func _draw_map() -> void:
	map.draw_polyline(PackedVector2Array(rows), Color(0.08, 0.05, 0.14, 0.75), 13, true)
	map.draw_polyline(PackedVector2Array(rows), Color(1, 1, 1, 0.92), 6, true)
	for bridge in overpasses:
		map.draw_polyline(bridge, Color("263445"), 10, true)
		map.draw_polyline(bridge, Color("a8e8f7"), 5, true)

func _line(pts: PackedVector3Array) -> Array:
	var o := []
	for i in range(0, pts.size(), 3):
		o.append((Vector2(pts[i].x, pts[i].z) - origin) * k)
	return o

func tick(dt: float, place: int, boost: bool, draft := 0.0) -> void:
	_t += dt
	if place != rank:
		rank = place
		pop = 1.0
	pop = maxf(pop - dt * 3.0, 0.0)
	speed_fx = move_toward(speed_fx, 1.0 if boost else 0.0, dt * 4.0)
	wake_fx = move_toward(wake_fx, clampf(draft, 0.0, 1.0), dt * 4.0)
	wake_burst = maxf(wake_burst - dt, 0.0)
	flash.a = maxf(flash.a - dt * 2.2, 0.0)
	for q in race.world.order.size():
		var i := race.world.order[q]
		row_y[i] = lerpf(row_y[i], q, 1.0 - exp(-12.0 * dt))
	queue_redraw()

func slipstream_burst() -> void:
	wake_burst = 0.95
	wake_fx = 0.0

func _draw_wake() -> void:
	var visual := maxf(wake_fx, wake_burst * 0.95)
	if visual <= 0.025:
		return
	var center := Vector2(size.x * 0.5, size.y * 0.48)
	for side: float in [-1.0, 1.0]:
		for i in 7:
			var phase := fposmod(_t * (0.85 + visual * 1.3) + float(i) * 0.167, 1.0)
			var direction := Vector2(side, (float(i) - 3.0) * 0.17).normalized()
			var head := center + Vector2(direction.x * size.x * (0.19 + phase * 0.32), direction.y * size.y * (0.16 + phase * 0.55))
			var tail := head - Vector2(direction.x * 64.0, direction.y * 34.0) * (0.4 + 0.95 * visual)
			var alpha := visual * (0.16 + 0.34 * sin(phase * PI))
			draw_line(tail, head, Color(0.41, 0.88, 1.0, alpha * 0.47), 5.0, true)
			draw_line(tail, head, Color(0.82, 0.98, 1.0, alpha), 1.8, true)
	var fill_amount := 1.0 if wake_burst > 0.0 else wake_fx
	var panel := Rect2(size.x * 0.5 - 98.0, 22.0, 196.0, 66.0)
	draw_style_box(_panel(), panel)
	var bar := Rect2(panel.position + Vector2(16.0, 45.0), Vector2(164.0, 7.0))
	draw_rect(bar, Color(0.38, 0.79, 0.91, 0.2))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * fill_amount, bar.size.y)), Color(0.39, 0.89, 1.0, 0.95))
	var label := "SCIA!" if wake_burst > 0.0 else "SCIA"
	var width := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 25).x
	words(label, Vector2(size.x * 0.5 - width * 0.5, 58.0), 25, Color(0.76, 0.97, 1.0), 5)

func words(s: String, p: Vector2, size_: int, c: Color, line := 10) -> void:
	draw_string_outline(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size_, line, Color("150d24"))
	draw_string(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size_, c)

func _draw() -> void:
	if race == null or race.world == null:
		return
	var w := race.world
	if speed_fx > 0.0:
		var c := size * 0.5
		var rng := RandomNumberGenerator.new()
		rng.seed = int(_t * 24.0)
		for i in 34:
			var a := rng.randf() * TAU
			var d := Vector2(cos(a), sin(a) * 0.62)
			var r0 := size.x * rng.randf_range(0.36, 0.5)
			var n := Vector2(-d.y, d.x).normalized() * rng.randf_range(2, 7)
			draw_colored_polygon(PackedVector2Array([c + d * r0, c + d * size.x * 0.75 + n, c + d * size.x * 0.75 - n]), Color(1, 0.96, 0.82, 0.42 * speed_fx))
	_draw_wake()
	if flash.a > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), flash)
	var m := race.me()
	# giri e tempo
	if race.training:
		_draw_training()
		draw_set_transform(map.position)
		_dot(race.mine, 11)
		draw_set_transform(Vector2.ZERO)
		_draw_lights()
		return
	var time := maxf(w.time, 0.0) if m.finish_time < 0.0 else m.finish_time
	draw_style_box(_panel(), Rect2(40, 22, 330, 60))
	words("GIRO %d/%d" % [clampi(m.lap + 1, 1, w.laps()), w.laps()], Vector2(60, 64), 32, Color("ffc93c"), 8)
	words(Race.clock(time), Vector2(232, 64), 32, Color.WHITE, 8)
	# posizione
	var cols: Array[Color] = [Color("ffd23f"), Color("dfe6f2"), Color("e79a5b")]
	var c := cols[rank - 1] if rank >= 1 and rank <= 3 else Color("8fd0ff")
	# si ingrandisce il disegno, non il carattere: ogni misura di carattere usata resta in memoria per sempre
	draw_set_transform(Vector2(48, 190 + pop * 8.0), 0.0, Vector2.ONE * (1.0 + pop * 46.0 / 104.0))
	words("%d°" % rank, Vector2.ZERO, 104, c, 20)
	draw_set_transform(Vector2.ZERO)
	words("/%d" % w.karts.size(), Vector2(150 + pop * 30.0, 190), 36, Color.WHITE, 10)
	if Settings.v.standings:
		_draw_standings()
	# minimappa, in alto al centro-destra
	draw_set_transform(map.position)
	for i in w.karts.size():
		if i != race.mine:
			_dot(i, 7)
	_dot(race.mine, 11)
	draw_set_transform(Vector2.ZERO)
	_draw_threat()
	_draw_lights()

## Allenamento: giro in corso, ultimo, migliore e record della pista con il suo kart. Niente posizione ne' classifica.
func _draw_training() -> void:
	var w := race.world
	var done := race.laps_done()
	var from: float = w.marks[race.mine][-1] if not done.is_empty() else 0.0
	draw_style_box(_panel(), Rect2(40, 22, 330, 60))
	words("GIRO %d" % (done.size() + 1), Vector2(60, 64), 32, Color("ffc93c"), 8)
	words(Race.clock(maxf(w.time - from, 0.0)), Vector2(232, 64), 32, Color.WHITE, 8)
	if _top_for != done.size(): # il file dei tempi si guarda una volta a giro
		_top_for = done.size()
		_top = Records.best(w.track.data.id, race.cc, race.cubes)
	var best := race.best_lap()
	var lines := [["ULTIMO", Race.clock(done[-1]) if not done.is_empty() else "—", Color.WHITE], ["MIGLIORE", Race.clock(best) if best > 0.0 else "—", Color("75dfdf")],
		["RECORD", Race.clock(_top.tempo) if not _top.is_empty() else "—", Color("ffc93c")]]
	draw_style_box(_panel(), Rect2(40, 92, 330, 142 if not _top.is_empty() else 116))
	for i in 3:
		words(lines[i][0], Vector2(60, 124 + i * 35), 19, Color("aabacc"), 5)
		words(lines[i][1], Vector2(232, 126 + i * 35), 25, lines[i][2], 6)
	if not _top.is_empty():
		words("con %s" % Records.kart_name(_top.kart), Vector2(60, 220), 19, Color("aabacc"), 5)

## Avviso di pericolo: icona, freccia verso il basso (arriva da dietro) e anello che pulsa piu' in fretta quando e' vicino.
func _draw_threat() -> void:
	if threat.is_empty():
		return
	var near: float = threat.near
	var beat := 0.5 + 0.5 * sin(_t * lerpf(8.0, 26.0, near))
	var p := Vector2(size.x * 0.5, 146.0)
	var r := 38.0 + beat * 6.0 * near
	draw_circle(p, r + 9.0, Color(0.95, 0.12, 0.2, 0.35 + 0.45 * beat))
	draw_circle(p, r, Color(0.08, 0.05, 0.14, 0.85))
	draw_arc(p, r + 9.0, -PI / 2, -PI / 2 + TAU * near, 40, Color("ffd23f"), 6.0, true)
	ItemIcons.draw(self, threat.id, p, 27.0)

## Semaforo: tre rosse una alla volta, poi tutte verdi; resta un secondo dopo il via e sale fuori dallo schermo.
func _draw_lights() -> void:
	var time := race.world.time
	if time > 1.3 or (race.racer and race.racer.snaps.is_empty()):
		return
	var on := TrackView.lit(time)
	var y := 128.0 - smoothstep(0.8, 1.3, time) * 260.0
	var x := size.x * 0.5
	draw_style_box(_lamp_box(), Rect2(x - 170, y - 62, 340, 124))
	for i in 3:
		var p := Vector2(x + (i - 1) * 104, y)
		var c := Color("35e06f") if on == 4 else (Color("ff4030") if i < on else Color("3a2430"))
		if on == 4 or i < on:
			for r: float in [62.0, 54.0]:
				draw_circle(p, r, Color(c, 0.16))
		draw_circle(p, 45, Color("0c0a14"))
		draw_circle(p, 40, c)
		draw_circle(p + Vector2(-13, -14), 10, Color(1, 1, 1, 0.45 if on == 4 or i < on else 0.1))

static var _lamp: StyleBoxFlat
static func _lamp_box() -> StyleBoxFlat:
	if _lamp == null:
		_lamp = StyleBoxFlat.new()
		_lamp.bg_color = Color("1c1a28")
		_lamp.border_color = Color("4a4660")
		_lamp.set_border_width_all(4)
		_lamp.set_corner_radius_all(34)
	return _lamp

## Classifica in tempo reale: una riga per kart, che scorre quando le posizioni cambiano.
func _draw_standings() -> void:
	var w := race.world
	for place in w.order.size():
		var i := w.order[place]
		var y := ROW_TOP + row_y[i] * ROW
		var own := i == race.mine
		draw_rect(Rect2(40, y, 236, ROW - 3), Color("ffc93c", 0.88) if own else Color(0.08, 0.05, 0.14, 0.55))
		var ink := Color("1d1430") if own else Color.WHITE
		draw_string(font, Vector2(48, y + 20), str(place + 1), HORIZONTAL_ALIGNMENT_CENTER, 22, 19, ink)
		draw_circle(Vector2(86, y + ROW * 0.5 - 1.5), 7, Color(Catalog.characters[race.grid_info[i].character].colori[0]))
		draw_string(font, Vector2(102, y + 20), names[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 19, ink)
		if w.karts[i].finish_time >= 0.0:
			draw_rect(Rect2(256, y + 7, 12, 12), Color("35c46a")) # gia' al traguardo

func _dot(i: int, r: float) -> void:
	var p := race.world.karts[i].pos
	var q := (Vector2(p.x, p.z) - origin) * k
	draw_circle(q, r + 3, Color.WHITE if i == race.mine else Color("150d24"))
	draw_circle(q, r, Color(Catalog.characters[race.grid_info[i].character].colori[0]))

static var _box: StyleBoxFlat
static func _panel() -> StyleBoxFlat:
	if _box == null:
		_box = StyleBoxFlat.new()
		_box.bg_color = Color(0.08, 0.05, 0.14, 0.62)
		_box.set_corner_radius_all(18)
	return _box

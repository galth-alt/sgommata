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
var _lap_seen := 0 ## qualifica: ultimo giro contato e a che ora e' cominciato quello in corso
var _lap_from := 0.0
var _gift := 0.0 ## secondi per cui si vede ancora quanto tempo si e' guadagnato
var threat := {} ## {id, near}: oggetto che sta puntando chi gioca
var names: Array[String] = []
var row_y := PackedFloat32Array() ## dove sta ora la riga di ogni kart
const MAP := Vector2(230, 170)
var tags := RivalTags.new()
var map := Control.new() ## il disegno della pista: non cambia mai, quindi si fa una volta sola

func setup(r: Race) -> void:
	race = r
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var t := r.world.track
	var box := Rect2(t.main.pts[0].x, t.main.pts[0].z, 0, 0)
	for p in t.main.pts:
		box = box.expand(Vector2(p.x, p.z))
	if r.world.arena(): # un'arena e' larga: la mappa arriva fino ai bordi
		box = box.grow(t.main.half)
	k = minf(MAP.x / box.size.x, MAP.y / box.size.y)
	origin = box.position
	rows = _line(t.main.pts)
	rows.append(rows[0])
	for bridge in r.track_view.bridge_decks:
		var line := PackedVector2Array()
		for p in bridge: line.append((Vector2(p.x, p.z) - origin) * k)
		if line.size() > 1: overpasses.append(line)
	for i in r.grid_info.size():
		join(i)
	map.mouse_filter = MOUSE_FILTER_IGNORE
	map.show_behind_parent = true # i pallini dei kart stanno sopra
	map.draw.connect(_draw_map)
	add_child(map)
	add_child(tags)
	tags.setup(r)
	resized.connect(_place_map)
	_place_map()

## Un kart in piu' in classifica.
func join(i: int) -> void:
	var g: Dictionary = race.grid_info[i]
	var who: String = "TU" if (g.uid == race.relay.uid if race.relay else i == race.mine) else str(g.nome)
	names.append(who if who.length() <= 14 else who.left(13) + "…")
	row_y.append(i)

func _place_map() -> void:
	map.position = Vector2(size.x - 300 - MAP.x, 34)

func _draw_map() -> void:
	if race.world.arena():
		var wide := race.world.track.main.half * 2.0 * k
		map.draw_polyline(PackedVector2Array(rows), Color(1, 1, 1, 0.92), wide + 6, true)
		map.draw_polyline(PackedVector2Array(rows), Color("2b2740"), wide, true)
		return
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
	_gift = maxf(_gift - dt, 0.0)
	tags.tick(dt)
	var list := shown()
	for q in list.size():
		var i := race.world.order[list[q]]
		row_y[i] = lerpf(row_y[i], q, 1.0 - exp(-12.0 * dt)) if absf(row_y[i] - q) < 4.0 else float(q)
	queue_redraw()

## I posti che si vedono nella classifica: tutti se sono pochi, altrimenti i primi tre, quelli attorno a chi gioca e il confine dell'eliminazione.
func shown() -> Array[int]:
	var n := race.world.order.size()
	var out: Array[int] = []
	var safe := _safe()
	for p in n:
		if n <= 9 or p < 3 or absi(p - (rank - 1)) <= (1 if safe > 0 else 2) or (safe > 0 and p in [safe - 1, safe]):
			out.append(p)
	return out

## Quanti passano il turno; 0 = nessuna eliminazione.
func _safe() -> int:
	return int(race.info.get("serie", {}).get("salvi", 0))

func gift() -> void:
	_gift = 1.6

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
	if race.mode == "tempo":
		_draw_clock()
		draw_set_transform(map.position)
		_dot(race.mine, 11)
		draw_set_transform(Vector2.ZERO)
		_draw_lights()
		_draw_notice()
		return
	var time := maxf(w.time, 0.0) if m.finish_time < 0.0 else m.finish_time
	draw_style_box(_panel(), Rect2(40, 22, 330, 60))
	if w.arena():
		words("BATTAGLIA", Vector2(60, 63), 28, Color("ffc93c"), 8)
		var hot: bool = w.rules.left < 10.0
		words(Race.clock(w.rules.left).left(4), Vector2(270, 64), 32, Color("ff6a5c") if hot else Color.WHITE, 8)
		_draw_arena(m)
	else:
		words("GIRO %d/%d" % [clampi(m.lap + 1, 1, w.laps()), w.laps()], Vector2(60, 64), 32, Color("ffc93c"), 8)
		if w.alone:
			if m.lap != _lap_seen:
				_lap_seen = m.lap
				_lap_from = w.time
			time = maxf(time - _lap_from, 0.0) if m.finish_time < 0.0 else race.best_lap()
		words(Race.clock(time), Vector2(232, 64), 32, Color.WHITE, 8)
	# posizione
	var cols: Array[Color] = [Color("ffd23f"), Color("dfe6f2"), Color("e79a5b")]
	var c := cols[rank - 1] if rank >= 1 and rank <= 3 else Color("8fd0ff")
	# si ingrandisce il disegno, non il carattere: ogni misura di carattere usata resta in memoria per sempre
	draw_set_transform(Vector2(48, 190 + pop * 8.0), 0.0, Vector2.ONE * (1.0 + pop * 46.0 / 104.0))
	words("%d°" % rank, Vector2.ZERO, 104, c, 20)
	draw_set_transform(Vector2.ZERO)
	words("/%d" % race.expected(), Vector2((150 if rank < 10 else 206) + pop * 30.0, 190), 36, Color.WHITE, 10)
	if _safe() > 0 and rank > _safe() and w.time > 0.0:
		words("A RISCHIO", Vector2(290 if rank > 9 else 236, 188), 27, Color("ff6a5c") if fmod(_t, 0.8) < 0.55 else Color("ffb0a6"), 9)
	if w.alone:
		var mine_best := race.best_lap()
		words("IL TUO MIGLIORE", Vector2(236, 156), 19, Color("aabacc"), 5)
		words(Race.clock(mine_best) if mine_best > 0.0 else "—", Vector2(236, 188), 27, Color("75dfdf"), 7)
	if race.mode == "squadre":
		_draw_teams()
	if Settings.v.standings:
		_draw_standings()
	# minimappa, in alto al centro-destra
	draw_set_transform(map.position)
	for i in w.karts.size():
		if i != race.mine and not w.karts[i].out:
			_dot(i, 7)
	_dot(race.mine, 11)
	draw_set_transform(Vector2.ZERO)
	_draw_threat()
	_draw_lights()
	_draw_notice()

## Contro il tempo: i secondi che restano, grandi, e la strada fatta.
func _draw_clock() -> void:
	var r: ClockRules = race.world.rules
	var hot := r.left < 5.0
	var c := Color("ff5d4d") if hot and fmod(_t, 0.5) < 0.3 else (Color("ffc93c") if hot else Color.WHITE)
	var s := "%.1f" % r.left
	var x := size.x * 0.5 - font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 74).x * 0.5
	if race.world.time > 1.2:
		words(s, Vector2(x, 92), 74, c, 16)
	if _gift > 0.0:
		words("+%.1f" % r.bonus, Vector2(size.x * 0.5 - 45, 140 - (1.6 - _gift) * 12.0), 40, Color(0.45, 1.0, 0.72, minf(_gift * 2.0, 1.0)), 10)
	draw_style_box(_panel(), Rect2(40, 22, 330, 104))
	words("%d m" % int(r.distance()), Vector2(60, 64), 34, Color("ffc93c"), 8)
	if _top_for != 0:
		_top_for = 0
		_top = Records.farthest(race.world.track.data.id, race.cc)
	words("RECORD  %s" % ("%d m" % int(_top.tempo) if not _top.is_empty() else "—"), Vector2(60, 106), 22, Color("75dfdf"), 6)

## Battaglia: palloncini rimasti.
func _draw_arena(m: KartSim) -> void:
	for i in ArenaRules.LIVES:
		var p := Vector2(size.x * 0.5 + (i - 1) * 54.0, 52)
		if i < m.lives:
			draw_line(p + Vector2(0, 20), p + Vector2(0, 40), Color.WHITE, 2.0, true)
			draw_circle(p, 24, Color("150d24"))
			draw_circle(p, 20, KartBadge.COLORS[i])
			draw_circle(p + Vector2(-6, -7), 5, Color(1, 1, 1, 0.6))
		else:
			draw_arc(p, 19, 0, TAU, 28, Color(1, 1, 1, 0.35), 3.0, true)

## Squadre: i punti che ognuna avrebbe se la gara finisse adesso.
func _draw_teams() -> void:
	var s := Modes.team_score(race.info, race.world.order)
	var x := size.x * 0.5
	if race.world.time < 1.4 or wake_fx > 0.05 or wake_burst > 0.0: # li' sopra c'e' il semaforo o la scia
		return
	for t in 2:
		var at := x - 122.0 + t * 126.0
		draw_style_box(_panel(), Rect2(at, 20, 118, 62))
		draw_rect(Rect2(at + 12, 74, 94, 5), Modes.TEAM_COLORS[t])
		words(str(s[t]), Vector2(at + (40 if s[t] > 9 else 50), 63), 38, Modes.TEAM_COLORS[t].lightened(0.35), 8)

## Sotto il semaforo: che gara sta per cominciare.
func _draw_notice() -> void:
	var time := race.world.time if race.leg == 0 else race.since()
	if time > 2.4 or race.mode in ["gara", "allenamento"]:
		return
	var lines := notice()
	var a := 1.0 - smoothstep(1.7, 2.4, time)
	for q in 2:
		var px: int = [46, 26][q]
		var w := MenuStyle.HEAD.get_string_size(lines[q], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var p := Vector2((size.x - w) * 0.5, 250 + q * 38)
		draw_string_outline(MenuStyle.HEAD, p, lines[q], HORIZONTAL_ALIGNMENT_LEFT, -1, px, 12, Color(0.08, 0.05, 0.14, a))
		draw_string(MenuStyle.HEAD, p, lines[q], HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color([Color("ffc93c"), Color.WHITE][q], a))

func notice() -> Array:
	var s: Dictionary = race.info.get("serie", {})
	match race.mode:
		"torneo":
			return ["GARA %d DI %d" % [int(s.tappa) + 1, s.piste.size()], str(race.world.track.data.nome)]
		"granpremio":
			if race.world.alone:
				return ["QUALIFICA", "%d giri senza urti: il più veloce decide la griglia" % QualyRules.LAPS]
			return ["LA GARA", "Parti in pole position!" if race.own == 0 else ("Parti %d°" % (race.own + 1))]
		"eliminazione":
			return ["FINALE A %d" % race.expected() if _safe() == 0 else "PASSANO I PRIMI %d" % _safe(), "In pista siete in %d" % race.expected() if race.leg == 0 else str(race.world.track.data.nome)]
		"squadre":
			return ["%s CONTRO %s" % Modes.TEAMS, "Sei nei %s" % Modes.TEAMS[race.world.teams[race.mine]]]
		"battaglia":
			return ["BATTAGLIA", "Colpisci gli altri, salva i tuoi 3 palloncini"]
		"tempo":
			return ["CONTRO IL TEMPO", "Ogni arco verde regala secondi"]
		"sorpresa":
			var t: Dictionary = Twists.LIST[race.info.twist]
			return [t.nome, t.nota]
	return ["", ""]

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
	if time > 1.3 or race.leg > 0 or (race.racer and race.racer.snaps.is_empty()):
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
	var list := shown()
	var wide := 306.0 if w.alone else 236.0
	for q in list.size():
		var place := list[q]
		var i := w.order[place]
		if _safe() > 0 and place == _safe():
			draw_rect(Rect2(40, ROW_TOP + q * ROW - 3, 236, 3), Color("ff5d4d"))
		var y := ROW_TOP + row_y[i] * ROW
		var own := i == race.mine
		draw_rect(Rect2(40, y, wide, ROW - 3), Color("ffc93c", 0.88) if own else Color(0.08, 0.05, 0.14, 0.55))
		var ink := Color("1d1430") if own else Color.WHITE
		draw_string(font, Vector2(48, y + 20), str(place + 1), HORIZONTAL_ALIGNMENT_CENTER, 22, 19, ink)
		if not w.teams.is_empty():
			draw_rect(Rect2(40, y, 5, ROW - 3), Modes.TEAM_COLORS[w.teams[i]])
		draw_circle(Vector2(86, y + ROW * 0.5 - 1.5), 7, Color(Catalog.characters[race.grid_info[i].character].colori[0]))
		draw_string(font, Vector2(102, y + 20), names[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 19, ink)
		if w.alone:
			var t := race.best_lap(i)
			draw_string(font, Vector2(262, y + 20), Race.clock(t) if t > 0.0 else "—", HORIZONTAL_ALIGNMENT_RIGHT, 78, 19, ink)
		elif w.karts[i].finish_time >= 0.0:
			draw_rect(Rect2(256, y + 7, 12, 12), Color("35c46a")) # gia' al traguardo
		elif w.karts[i].out:
			draw_line(Vector2(48, y + 14), Vector2(268, y + 14), Color(1, 1, 1, 0.6), 2.0)
		elif w.karts[i].lives > 0:
			for b in w.karts[i].lives:
				if own:
					draw_circle(Vector2(266 - b * 14, y + 14), 6.5, Color("1d1430"))
				draw_circle(Vector2(266 - b * 14, y + 14), 5, KartBadge.COLORS[b])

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

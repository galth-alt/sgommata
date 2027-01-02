class_name HudView
extends Control
## Cio' che si legge in gara: prepara i dati per ogni elemento dell'HUD (posto in hud_layout.gd, disegno in hud_skin.gd) e disegna semaforo, linee di velocita' e lampi.

var race: Race
var rank := 0
var speed_fx := 0.0
var wake_fx := 0.0
var wake_burst := 0.0
var flash := Color(1, 1, 1, 0)
var threat := {} ## {id, near}: oggetto che sta puntando chi gioca
var names: Array[String] = []
var tags := RivalTags.new()
var pieces := {} ## id -> HudPiece
var _t := 0.0
var _stamp := ""
var _style := ""
var _track := PackedVector2Array() ## il tracciato a misura di minimappa
var _bridges: Array[PackedVector2Array] = []
var _to_map := Transform2D()
var _record := "" ## tempo o metri da battere, riletto una volta a giro
var _record_for := -1
var _lap_seen := 0 ## qualifica: ultimo giro contato e a che ora e' cominciato quello in corso
var _lap_from := 0.0
var _gift := 0.0 ## secondi per cui si vede ancora quanto tempo si e' guadagnato
var _gaps := {} ## kart -> distacco in secondi, gia' scritto
var _gap_t := 0.0

func setup(r: Race) -> void:
	race = r
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var flat := func(pts: PackedVector3Array, every: int) -> PackedVector2Array:
		var o := PackedVector2Array()
		for i in range(0, pts.size(), every): o.append(Vector2(pts[i].x, pts[i].z))
		return o
	var small := HudSkin.shrink(flat.call(r.world.track.main.pts, 3))
	_track = small[0]
	_track.append(_track[0])
	_to_map = small[1]
	for bridge: PackedVector3Array in r.track_view.bridge_decks:
		if bridge.size() > 1: _bridges.append(_to_map * (flat.call(bridge, 1) as PackedVector2Array))
	for i in r.grid_info.size():
		join(i)
	add_child(tags)
	tags.setup(r)
	_arrange()

## Un kart in piu' in classifica.
func join(i: int) -> void:
	var g: Dictionary = race.grid_info[i]
	names.append("Tu" if (g.uid == race.relay.uid if race.relay else i == race.mine) else HudSkin.short_name(str(g.nome)))

func _solo() -> bool:
	return race.training or race.mode == "tempo"

## Mette ogni elemento al suo posto; se e' cambiato lo stile li rifa'.
func _arrange() -> void:
	var now := HudLayout.stamp(size, _solo())
	if now == _stamp:
		return
	_stamp = now
	var st := HudLayout.style()
	if st != _style:
		_style = st
		for p: HudPiece in pieces.values():
			remove_child(p)
			p.queue_free()
		pieces.clear()
		for id: String in HudLayout.ids(st):
			if id in HudLayout.TOUCH or id in HudLayout.STEER:
				continue
			pieces[id] = HudPiece.new(id)
			pieces[id].hide()
			add_child(pieces[id])
		pieces.mappa.track = _track
		pieces.mappa.bridges = _bridges
	var all := HudLayout.spec(st, _solo())
	for id: String in pieces: pieces[id].arrange(st, size, all[id])
	race.chat.position = Vector2(400, 30) if st == "pulito" else (Vector2(520, 30) if st == "fumetto" else Vector2(400, 104))

func tick(dt: float, place: int, boost: bool, draft := 0.0) -> void:
	_t += dt
	rank = place
	speed_fx = move_toward(speed_fx, 1.0 if boost else 0.0, dt * 4.0)
	wake_fx = move_toward(wake_fx, clampf(draft, 0.0, 1.0), dt * 4.0)
	wake_burst = maxf(wake_burst - dt, 0.0)
	flash.a = maxf(flash.a - dt * 2.2, 0.0)
	_gift = maxf(_gift - dt, 0.0)
	_gap_t -= dt
	tags.tick(dt)
	_arrange()
	_feed()
	queue_redraw()

## Dice a ogni elemento cosa mostrare; null = adesso non serve.
func _feed() -> void:
	var s := _state()
	for id in ["fascia", "posizione", "tempo"]:
		if pieces.has(id): pieces[id].feed(s)
	if pieces.has("giro"): pieces.giro.feed(s if s.lap > 0 else null)
	var rows := [] if _solo() else _rows()
	pieces.classifica.feed(rows if not rows.is_empty() else null)
	pieces.mappa.feed(_dots())
	pieces.centro.feed(_centre())
	pieces.avviso.feed(null if threat.is_empty() else {"id": threat.id, "near": threat.near, "beat": 0.5 + 0.5 * sin(_t * lerpf(8.0, 26.0, threat.near))})

func _state() -> Dictionary:
	var w := race.world
	var m := race.me()
	var out := {"kind": "gara", "big": "%d°" % rank, "of": "su %d" % race.expected(), "short": "/%d" % race.expected(), "risk": 0, "lap": clampi(m.lap + 1, 1, w.laps()), "laps": w.laps(), "time": "", "record": ""}
	if race.training:
		var done := race.laps_done()
		var from: float = w.marks[race.mine][-1] if not done.is_empty() else 0.0
		if _record_for != done.size(): # il file dei tempi si guarda una volta a giro
			_record_for = done.size()
			var top := Records.best(w.track.data.id, race.cc, race.cubes)
			var best := race.best_lap()
			if not top.is_empty(): best = minf(best, top.tempo) if best > 0.0 else float(top.tempo)
			_record = Race.clock(best) if best > 0.0 else ""
		out.merge({"kind": "solo", "lap": done.size() + 1, "time": Race.clock(maxf(w.time - from, 0.0)), "record": _record}, true)
	elif race.mode == "tempo":
		if _record_for != 0:
			_record_for = 0
			var top := Records.farthest(w.track.data.id, race.cc)
			_record = "%d m" % int(top.tempo) if not top.is_empty() else ""
		out.merge({"kind": "metri", "lap": 0, "time": "%d m" % int(w.rules.distance()), "record": _record}, true)
	else:
		var time := maxf(w.time, 0.0) if m.finish_time < 0.0 else m.finish_time
		if w.alone:
			if m.lap != _lap_seen:
				_lap_seen = m.lap
				_lap_from = w.time
			time = maxf(time - _lap_from, 0.0) if m.finish_time < 0.0 else race.best_lap()
		out.time = Race.clock(time)
		if _safe() > 0 and rank > _safe() and w.time > 0.0:
			out.risk = 1 if fmod(_t, 0.8) < 0.55 else 2
	return out

## I posti che si vedono: attorno a chi gioca, tanti quanti ne mostra lo stile. In qualifica c'e' sempre almeno il proprio tempo.
func shown() -> Array[int]:
	var n := race.world.order.size()
	var at := rank - 1
	var out: Array[int] = []
	if not Settings.v.standings:
		if race.world.alone: out.append(at)
		return out
	var many := 5 if _style == "fascia" else 3
	var from := clampi(at - many / 2, 0, maxi(n - many, 0))
	for p in range(from, mini(from + many, n)):
		if _style != "pulito" or race.world.alone or absi(p - at) == 1: # in Pulito solo chi sta subito davanti e subito dietro
			out.append(p)
	return out

func _rows() -> Array:
	var w := race.world
	if _gap_t <= 0.0: # quattro volte al secondo: piu' in fretta non si legge
		_gap_t = 0.25
		_gaps.clear()
	var out := []
	var safe := _safe()
	for p in shown():
		var i := w.order[p]
		out.append({"place": p + 1, "who": int(race.grid_info[i].character), "name": names[i], "more": _more(i), "own": i == race.mine,
			"team": int(w.teams[i]) if not w.teams.is_empty() else -1, "cut": safe > 0 and p == safe and not out.is_empty()})
	return out

## Accanto al nome: il tempo in qualifica, i secondi di distacco in Pulito.
func _more(i: int) -> String:
	var w := race.world
	if w.alone:
		var t := race.best_lap(i)
		return Race.clock(t) if t > 0.0 else "-"
	if _style != "pulito" or i == race.mine or w.time <= 0.0:
		return ""
	if not _gaps.has(i):
		var k := w.karts[i]
		var m := race.me()
		if k.finish_time >= 0.0: _gaps[i] = "arrivato"
		elif k.out: _gaps[i] = ""
		else:
			var d := k.progress - m.progress
			_gaps[i] = "%s%.1f" % ["-" if d > 0.0 else "+", absf(d) / maxf(m.speed if d > 0.0 else k.speed, 12.0)]
	return _gaps[i]

func _dots() -> Array:
	var out := []
	var w := race.world
	for i in w.karts.size():
		if i != race.mine and not w.karts[i].out and not _solo(): out.append(_dot(i))
	out.append(_dot(race.mine))
	return out

func _dot(i: int) -> Array:
	var p := race.world.karts[i].pos
	return [_to_map * Vector2(p.x, p.z), Color(Catalog.characters[race.grid_info[i].character].colori[0]), i == race.mine]

func _centre() -> Variant:
	var w := race.world
	if race.mode == "tempo":
		var left: float = w.rules.left
		return {"conto": "%.1f" % left if w.time > 1.2 else "", "caldo": 0 if left >= 5.0 else (2 if fmod(_t, 0.5) < 0.3 else 1), "dono": "+%.1f" % w.rules.bonus if _gift > 0.0 else ""}
	if maxf(wake_fx, wake_burst * 0.95) > 0.025:
		return {"scia": 1.0 if wake_burst > 0.0 else wake_fx, "scatto": wake_burst > 0.0}
	if race.mode == "squadre" and w.time >= 1.4: # prima c'e' il semaforo; i punti che ogni squadra avrebbe se la gara finisse adesso
		return {"punti": Modes.team_score(race.info, w.order)}
	return null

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

func _draw() -> void:
	if race == null or race.world == null:
		return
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
	_draw_lights()
	_draw_notice()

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
		var p := Vector2((size.x - w) * 0.5, 250 + HudLayout.top(HudLayout.style()) + q * 38)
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
		"tempo":
			return ["CONTRO IL TEMPO", "Ogni arco verde regala secondi"]
		"sorpresa":
			var t: Dictionary = Twists.LIST[race.info.twist]
			return [t.nome, t.nota]
	return ["", ""]

## Semaforo: tre rosse una alla volta, poi tutte verdi; resta un secondo dopo il via e sale fuori dallo schermo.
func _draw_lights() -> void:
	var time := race.world.time
	if time > 1.3 or race.leg > 0 or (race.racer and race.racer.snaps.is_empty()):
		return
	var on := TrackView.lit(time)
	var y := 128.0 + HudLayout.top(HudLayout.style()) - smoothstep(0.8, 1.3, time) * 360.0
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

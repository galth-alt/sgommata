class_name Herald
extends CanvasLayer
## Annuncio della pista. Prima un sipario con il nome, mentre la mappa si costruisce e la scheda grafica la guarda tutta una volta (cosi' niente compare in ritardo in gara);
## poi tre riprese dall'alto; infine la telecamera scende dietro al kart e parte il semaforo. Un tocco salta le riprese.

const SHOTS: Array[float] = [2.3, 2.6, 2.2] ## secondi: panorama, tratto piu' bello, discesa sulla griglia
const LOOKS := 12 ## da quanti punti del giro la si guarda dietro al sipario
const HAZE := 0.22 ## foschia nel panorama: da lassu' quella della gara coprirebbe la pista
const LEAST := 1.1 ## secondi: sotto, il sipario sarebbe un lampo
const SETTLE := 2.0 ## secondi al massimo ad aspettare che i fotogrammi tornino regolari

static var on := DisplayServer.get_name() != "headless" or OS.get_cmdline_user_args().has("--annuncio") ## le prove senza schermo partono subito
static var last := "" ## l'ultima pista annunciata: la rivincita salta le riprese

var info := {}
var title := ""
var theme_line := ""
var chips: Array[String] = []
var race: Race
var stage := 0 ## 0 si costruisce, 1 la scheda grafica guarda, 2 riprese, 3 finito
var full := true ## con le riprese
var _face := Control.new()
var _shape := PackedVector2Array()
var _look := {}
var _t := 0.0 ## secondi dall'inizio
var _step := 0
var _calm := 0
var _settle := 0.0
var _shot := 0.0
var _fog := 0.0 ## foschia vera della pista
var _star := 0.0 ## metri del giro dove sta il tratto da mostrare

func _init(setup: Dictionary) -> void:
	info = setup
	layer = 20
	var data: Dictionary = Modes.course(setup)
	title = str(data.nome)
	theme_line = str(data.get("tema", ""))
	_look = data.look
	full = last != str(data.id) + str(setup.get("twist", ""))
	last = str(data.id) + str(setup.get("twist", ""))
	chips = facts(setup, data)
	var box := Rect2(float(data.points[0][0]), float(data.points[0][1]), 0, 0)
	for p: Array in data.points: box = box.expand(Vector2(p[0], p[1]))
	for p: Array in data.points: _shape.append((Vector2(p[0], p[1]) - box.get_center()) / maxf(box.size.x, box.size.y * 1.25))
	_shape.append(_shape[0])

## Cilindrata, quanti corrono, quanti giri; la modalita' se non e' una gara normale.
static func facts(setup: Dictionary, data: Dictionary) -> Array[String]:
	var mode: String = setup.get("mode", "gara")
	var out: Array[String] = ["%s CC" % str(setup.cc)]
	var n: int = setup.grid.size()
	out.append("%d PILOTI" % n if n > 1 else "1 PILOTA")
	if mode == "tempo": out.append("A TEMPO")
	elif mode == "battaglia": out.append("3 PALLONCINI")
	elif setup.get("training", false): out.append("GIRI LIBERI")
	else:
		var laps := RaceWorld.laps_for(data, int(setup.get("laps", 0)))
		out.append("%d GIRI" % laps if laps > 1 else "1 GIRO")
	if setup.get("twist", "") != "": out.append(str(Twists.LIST[setup.twist].nome))
	elif not mode in ["gara", "tempo"]: out.append(str(Modes.by_id(mode).nome))
	return out

func _ready() -> void:
	add_child(_face)
	_face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_face.mouse_filter = Control.MOUSE_FILTER_STOP # i comandi di guida sotto non devono sentire le dita
	_face.draw.connect(_paint)

## La gara e' costruita: da qui e' lei a chiamare shoot a ogni fotogramma.
func take(r: Race) -> void:
	race = r
	race.hud.hide()
	_star = showpiece(race.world.track)
	_fog = race.track_view.air.fog_density
	stage = 1

## Il tratto che vale la pena mostrare: il grande salto, la curva piu' inclinata, un trampolino, la galleria; altrimenti il rettilineo piu' alto.
static func showpiece(t: TrackPath) -> float:
	for r: Dictionary in t.ramps:
		if r.far > 0.0: return r.s
	var steep := 0.0; var at := -1.0
	for p: Dictionary in t.data.get("pieghe", []):
		if float(p.gradi) > steep:
			steep = p.gradi; at = (float(p.at) + float(p.to)) * 0.5 * t.length
	if steep >= 25.0: return at
	for r: Dictionary in t.ramps:
		if r.stunt: return r.s
	for u: Dictionary in t.data.get("tunnel", []): return float(u.at) * t.length
	var top := 0
	for i in range(t.main.n / 8, t.main.n * 7 / 8):
		if t.main.pts[i].y > t.main.pts[top].y: top = i
	return top * t.main.step if top > 0 else t.length * 0.4

func _process(dt: float) -> void:
	_t += minf(dt, 0.1) # il fotogramma in cui si costruisce dura moltissimo: non deve mangiarsi l'animazione
	_face.queue_redraw()
	if stage == 1 and (race.relay == null or race.relay.ready_):
		if _step < LOOKS + 2:
			_step += 1
		else:
			_settle += dt
			_calm = _calm + 1 if dt < 0.045 else 0
			if (_calm >= 4 or _settle > SETTLE) and _t > LEAST:
				stage = 2
				_shot = 0.0 if full else SHOTS[0] + SHOTS[1]
	elif stage == 2:
		_shot += minf(dt, 0.05)
		if _shot >= _all():
			finish()

func _all() -> float:
	return SHOTS[0] + SHOTS[1] + SHOTS[2]

func skip() -> void:
	if stage == 2: finish()

func finish() -> void:
	if stage == 3: return
	stage = 3
	race.track_view.air.fog_density = _fog
	race.announced()
	queue_free()

func _input(e: InputEvent) -> void:
	if e.is_pressed() and not e.is_echo() and (e is InputEventScreenTouch or e is InputEventMouseButton or e is InputEventKey or e is InputEventJoypadButton):
		get_viewport().set_input_as_handled()
		skip()

## Mette la telecamera della gara al suo posto per questo fotogramma. Arriva gia' dietro al kart.
func shoot(cam: Camera3D) -> void:
	var t := race.world.track
	var high := _step > LOOKS if stage == 1 else _shot < SHOTS[0]
	race.track_view.air.fog_density = _fog * (HAZE if high else 1.0)
	if stage == 1:
		if _step <= LOOKS:
			var s := t.length * _step / LOOKS
			cam.look_at_from_position(_above(t.point(s, 2.0) + Vector3(0, 5, 0)), t.point(s + 40.0) + Vector3(0, 2, 0))
		elif _step == LOOKS + 1:
			_panorama(cam, t, 0.5)
		return
	if stage != 2: return
	if _shot < SHOTS[0]:
		_panorama(cam, t, _shot / SHOTS[0])
	elif _shot < SHOTS[0] + SHOTS[1]:
		_flight(cam, t, (_shot - SHOTS[0]) / SHOTS[1])
	else:
		_land(cam, t, (_shot - SHOTS[0] - SHOTS[1]) / SHOTS[2])

## Tutta la pista dall'alto, girandole attorno.
func _panorama(cam: Camera3D, t: TrackPath, u: float) -> void:
	var lo := Vector3(INF, INF, INF); var hi := -lo
	for p in t.main.pts:
		lo = lo.min(p); hi = hi.max(p)
	var mid := (lo + hi) * 0.5
	var wide := maxf(hi.x - lo.x, hi.z - lo.z)
	var a := 0.7 + 0.45 * u
	cam.fov = 58.0
	cam.look_at_from_position(mid + Vector3(cos(a), 0, sin(a)) * wide * lerpf(0.62, 0.52, u) + Vector3.UP * (wide * lerpf(0.5, 0.4, u) + hi.y - mid.y), mid - Vector3.UP * 10.0)

## Di fianco e sopra al tratto scelto, nel verso della corsa.
func _flight(cam: Camera3D, t: TrackPath, u: float) -> void:
	var jump := t.soar(_star + 1.0) > 0.0
	var s := _star + (lerpf(-45.0, 120.0, u) if jump else lerpf(-62.0, 38.0, u))
	var ahead := t.point(s + (70.0 if jump else 42.0))
	var from := t.point(s, 0.0)
	var i := t.main.wrap_i(int(fposmod(s, t.length) / t.main.step))
	var out := -signf(t.main.curv[t.main.wrap_i(int(_star / t.main.step))]) if not jump else 1.0
	if jump:
		from.y = maxf(from.y, t.flight_y(s))
		ahead.y = maxf(ahead.y, t.flight_y(s + 70.0)) - 6.0
	cam.fov = 66.0
	cam.look_at_from_position(_above(from + t.main.right[i] * out * (24.0 if jump else 7.0) + Vector3.UP * lerpf(17.0, 10.0, u)), ahead)

## Dall'alto sopra la griglia fino al posto da cui si guida.
func _land(cam: Camera3D, t: TrackPath, u: float) -> void:
	var goal := cam.global_transform
	var open_ := cam.fov
	var start := Transform3D(Basis.IDENTITY, _above(goal.origin + goal.basis.z * 34.0 + Vector3.UP * 30.0)).looking_at(t.point(-20.0))
	var f := smoothstep(0.0, 1.0, minf(u * 1.08, 1.0))
	cam.global_transform = start.interpolate_with(goal, f)
	cam.fov = lerpf(60.0, open_, f)

## Mai dentro una collina.
func _above(p: Vector3) -> Vector3:
	var land := race.track_view.get_node_or_null("Landscape") as Landscape
	if land and not race.world.track.open:
		p.y = maxf(p.y, land.relief.height_at(Vector2(p.x, p.z)) + 6.0)
	return p

# ---------- disegno ----------

func _paint() -> void:
	var size := _face.size
	var veil := 1.0 if stage < 2 else clampf(1.0 - _shot_age() / 0.45, 0.0, 1.0)
	if stage == 2: # stacco fra una ripresa e l'altra
		for cut: float in [SHOTS[0], SHOTS[0] + SHOTS[1]]:
			if full: _face.draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, clampf(1.0 - absf(_shot - cut) / 0.16, 0.0, 1.0)))
	if veil > 0.0:
		_curtain(size, veil)
	var out := clampf((_all() - _shot) / 0.5, 0.0, 1.0) if stage == 2 else 1.0
	_words(size, out)

func _shot_age() -> float:
	return _shot if full else _shot - SHOTS[0] - SHOTS[1]

func _curtain(size: Vector2, a: float) -> void:
	var top := Color(_look.cielo).darkened(0.62); var low := Color(_look.orizzonte).darkened(0.55)
	top.a = a; low.a = a
	_face.draw_polygon([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)], [top, top, low, low])
	# la sagoma della pista si disegna da sola, e una luce la percorre finche' si carica
	var mid := Vector2(size.x * 0.69, size.y * 0.42); var big := minf(size.x * 0.5, size.y * 0.95)
	var line := PackedVector2Array()
	for p in _shape: line.append(mid + p * big)
	var n := line.size()
	_face.draw_polyline(line, Color(0, 0, 0, 0.35 * a), 17.0, true)
	_face.draw_polyline(line, Color(1, 1, 1, 0.20 * a), 10.0, true)
	var until := clampi(int(n * minf(_t / 0.9, 1.0)), 2, n)
	_face.draw_polyline(line.slice(0, until), Color(MenuStyle.ACCENT, a), 6.0, true)
	var at := fposmod(_t * 0.45, 1.0) * (n - 1)
	_face.draw_circle(line[int(at)].lerp(line[mini(int(at) + 1, n - 1)], at - int(at)), 9.0, Color(1, 1, 1, a))
	_face.draw_string(MenuStyle.BOLD, Vector2(size.x * 0.69 - 200, size.y * 0.93), "PREPARO LA PISTA" + ".".repeat(1 + int(_t * 2.5) % 3), HORIZONTAL_ALIGNMENT_CENTER, 400, 22, Color(MenuStyle.WHITE, 0.75 * a))

func _words(size: Vector2, a: float) -> void:
	var go := 1.0 - pow(1.0 - clampf(_t / 0.4, 0.0, 1.0), 3.0)
	var x := size.x * 0.055 - (1.0 - go) * 90.0
	var y := size.y * 0.70
	_face.draw_polygon([Vector2(0, size.y * 0.45), Vector2(size.x, size.y * 0.45), size, Vector2(0, size.y)], [Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0.02, 0.03, 0.07, 0.62 * a), Color(0.02, 0.03, 0.07, 0.88 * a)])
	_face.draw_rect(Rect2(x, y - 86, 8, 124), Color(MenuStyle.ACCENT, a))
	_face.draw_string(MenuStyle.HEAD, Vector2(x + 26, y), title.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 92, Color(MenuStyle.WHITE, a))
	_face.draw_string(MenuStyle.FONT, Vector2(x + 28, y + 34), theme_line, HORIZONTAL_ALIGNMENT_LEFT, -1, 25, Color(MenuStyle.WHITE, 0.82 * a))
	var left := x
	for i in chips.size():
		var show_ := clampf((_t - 0.25 - i * 0.12) / 0.25, 0.0, 1.0) * a
		var wide := MenuStyle.HEAD.get_string_size(chips[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x + 40.0
		_face.draw_rect(Rect2(left, y + 62 + (1.0 - show_) * 16.0, wide, 54), Color(MenuStyle.ACCENT if i == 0 else MenuStyle.PANEL_LIGHT, show_ * (1.0 if i == 0 else 0.92)))
		_face.draw_string(MenuStyle.HEAD, Vector2(left + 20, y + 101 + (1.0 - show_) * 16.0), chips[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Color(MenuStyle.BG if i == 0 else MenuStyle.WHITE, show_))
		left += wide + 12.0
	if stage == 2:
		_face.draw_string(MenuStyle.BOLD, Vector2(size.x - 340, size.y - 30), "TOCCA PER SALTARE", HORIZONTAL_ALIGNMENT_RIGHT, 300, 20, Color(MenuStyle.WHITE, 0.7 * a))

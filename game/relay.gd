class_name Relay
extends Node
## Eliminazione senza pause: una Race per ogni mappa, tutte pronte prima del via, unite da portali sul traguardo.
##
## Chi taglia il traguardo dell'ultimo giro prosegue nella mappa dopo con la velocita' e gli oggetti che ha: per un po' due mappe corrono insieme.
## Decide chi ospita (o chi gioca da solo); gli altri telefoni ricevono l'elenco di chi e' passato (Net.route) e rifanno gli stessi passaggi.
## Ogni mappa dopo la prima sta in un SubViewport con il suo mondo 3D. Il portale e' un piano che mostra quell'immagine, presa da una telecamera
## spostata di quanto una linea di partenza dista dall'altra: cosi' quando la telecamera vera attraversa il piano non si vede lo stacco.

signal moved(r: Race) ## chi guarda e' passato a un'altra mappa

const AHEAD := 400.0 ## metri dal traguardo a cui il primo fa aprire il portale
const PLANE := 0.6 ## il piano sta appena oltre la linea
const SIZE := Vector2(44, 40)
const LIFT := 5.0 ## altezza del centro
const WAIT := 45.0 ## dopo il primo arrivato, quanto si aspettano gli altri
const LINGER := 3.0 ## dopo la chiusura, quanto si resta a vedere chi e' rimasto fuori
const SOFT := 0.7 ## risoluzione della mappa vista nel portale, rispetto a quella della gara
const ACCENT := {"palazzi": "ffb35a", "scogli": "4fd0ff", "alberi": "8dff9a", "pini": "58d0ff", "rocce": "ff6a1f", "canyon": "ffb35a", "fabbrica": "ff4fc0", "rovine": "b6ff6a", "porto": "ffd36a", "ardenne": "9fe07a", "shanghai": "ff7aa8"}

class Gate:
	var into := Transform3D.IDENTITY ## dalla mappa di qua a quella di la'
	var turn := 0.0 ## la stessa rotazione, come angolo
	var skin: ShaderMaterial
	var plane: MeshInstance3D
	var open := 0.0
	var on := false
	var via: Array[int] = [] ## posti in griglia di chi e' passato, in ordine
	var order: Array = [] ## classifica della mappa, scritta quando si chiude
	var shut := false
	var wait := 0.0
	var left := 0.0
	var jump := 0.0

const CODE := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never;
uniform sampler2D vista : source_color, filter_linear, repeat_disable;
uniform vec3 tinta : source_color;
uniform float ora = 0.0;
uniform float apri = 0.0;
varying vec2 p;
void vertex() { p = VERTEX.xy; }
// la vista e' gia' un'immagine finita: si disfa la curva dei colori che la scena le applichera' una seconda volta
vec3 disfa(vec3 y) {
	float bianco = (0.88 + 0.1 * 0.6 + 0.2 * 0.01) / (0.88 + 0.6 + 0.2 * 0.3) - 0.01 / 0.3;
	vec3 k = min(y, vec3(0.985)) * bianco + 0.01 / 0.3;
	vec3 a = 0.88 * (1.0 - k); vec3 b = 0.6 * (0.1 - k); vec3 c = 0.2 * (0.01 - 0.3 * k);
	return max((-b + sqrt(max(b * b - 4.0 * a * c, vec3(0.0)))) / (2.0 * a), vec3(0.0));
}
void fragment() {
	float r = length(p); float a = atan(p.y, p.x);
	float strappo = 1.9 * abs(sin(a * 4.0 + 0.35 * sin(ora * 0.9))) - 0.6 + 0.55 * sin(a * 13.0 + ora * 2.6) + 0.3 * sin(a * 23.0 - ora * 4.0);
	float d = (12.2 + strappo) * apri - r;
	if (d > 0.0) {
		vec2 uv = SCREEN_UV + p / max(r, 0.01) * 0.03 * smoothstep(2.4, 0.0, d) * sin(ora * 5.0 + r * 2.0); // l'orlo trema
		vec3 c = disfa(texture(vista, clamp(uv, 0.002, 0.998)).rgb);
		c = mix(c, tinta * 1.3, smoothstep(1.3, 0.0, d) * 0.85);
		ALBEDO = mix(c, vec3(1.6), smoothstep(0.42, 0.0, d));
		ALPHA = 1.0;
	} else {
		ALBEDO = mix(tinta * 1.2, vec3(1.6), exp(d * 5.0));
		ALPHA = exp(d * 1.25) * 0.85 * smoothstep(0.0, 0.06, apri);
	}
}
"""

var info := {}
var net: Net
var uid := "io"
var legs: Array[Race] = []
var ports: Array[SubViewport] = [] ## l'immagine di ogni mappa; la prima si disegna direttamente sullo schermo
var gates: Array[Gate] = []
var touch := TouchControls.new() ## uno solo: le dita restano appoggiate anche attraversando
var sound := Sound.new()
var cur := 0 ## la mappa in cui sta chi guarda
var seen := 0 ## la mappa disegnata: resta quella di prima finche' la telecamera non attraversa
var low := 0 ## le mappe in cui si corre: da low a top
var top := 0
var ready_ := false
var herald: Herald ## annuncio della prima mappa
var paused := false
var _screen := TextureRect.new()
var _t := 0.0
var _spare := 0 ## prossimo kart da preparare per la mappa dopo
var _warm := 0
var _seat := 0

func begin(setup: Dictionary, n: int, link: Net = null) -> void:
	process_priority = 10 # dopo che ogni gara ha mosso la sua telecamera
	info = setup
	net = link
	uid = str(net.profile.uid) if net else "io"
	_seat = n
	var back := CanvasLayer.new()
	back.layer = -1
	add_child(back)
	back.add_child(_screen)
	_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_screen.stretch_mode = TextureRect.STRETCH_SCALE
	_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen.hide()
	var desk := CanvasLayer.new()
	desk.layer = 2
	add_child(desk)
	desk.add_child(touch)
	_build(0)
	if net:
		net.routed.connect(catch_up)
		net.race_over.connect(_over)
	get_tree().root.size_changed.connect(_fit)

func _build(k: int) -> void:
	var r := Race.new()
	r.relay = self
	r.leg = k
	r.here = k == 0
	r.herald = herald if k == 0 else null
	var where: Node = self
	if k > 0:
		var v := SubViewport.new()
		v.own_world_3d = true
		v.size = get_tree().root.size
		v.msaa_3d = get_tree().root.msaa_3d
		v.render_target_update_mode = SubViewport.UPDATE_DISABLED
		(ports[k - 1] if k > 1 else self).add_child(v) # una dentro l'altra: cosi' la piu' lontana si disegna prima
		ports.append(v)
		where = v
	else:
		ports.append(null)
	where.add_child(r)
	r.set_physics_process(false) # i passi li da' questo nodo, in ordine
	legs.append(r)
	r.begin(info if k == 0 else Modes.leg(info, k), _seat if k == 0 else -1, net)
	r.set_process(k == 0)
	if k > 0:
		gates.append(_gate(k - 1))

## La linea di partenza come terna di assi: destra, alto, indietro.
static func frame(t: TrackPath) -> Transform3D:
	return Transform3D(Basis(t.main.right[0], Vector3.UP, -t.main.tan[0]), t.point(0.0))

func _gate(k: int) -> Gate:
	var g := Gate.new()
	var a := frame(legs[k].world.track)
	g.into = frame(legs[k + 1].world.track) * a.affine_inverse()
	g.turn = g.into.basis.get_euler().y
	g.skin = Shaders.make(CODE, Color(1, 1, 1, 0.3), false).duplicate()
	g.skin.set_shader_parameter("vista", ports[k + 1].get_texture())
	g.skin.set_shader_parameter("tinta", Color(ACCENT.get(legs[k + 1].world.track.data.look.scenario, "b98cff")))
	g.plane = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = SIZE
	g.plane.mesh = q
	g.plane.material_override = g.skin
	g.plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	legs[k].add_child(g.plane)
	g.plane.transform = a * Transform3D(Basis.IDENTITY, Vector3(0, LIFT, -PLANE))
	return g

## Prima del via: una mappa per fotogramma, poi un'occhiata a ognuna perche' la scheda video la tenga pronta.
func _prepare() -> void:
	if legs.size() < info.serie.piste.size():
		_build(legs.size())
		return
	if _warm == 0:
		Materia.sky(legs[0].world.track.data.look)
		for k in range(1, legs.size()):
			ports[k].render_target_update_mode = SubViewport.UPDATE_ONCE
	_warm += 1
	if _warm > 3:
		ready_ = true
		for g in gates:
			g.plane.visible = false
		if net:
			if legs[0].herald == null:
				net.loaded()
			catch_up()

func _fit() -> void:
	for v in ports:
		if v:
			v.size = get_tree().root.size

func last(k: int) -> bool:
	return k >= info.serie.piste.size() - 1

## Nella mappa k sono entrati tutti quelli che dovevano.
func settled(k: int) -> bool:
	return k == 0 or gates[k - 1].shut

# ---------- corsa ----------

func _physics_process(dt: float) -> void:
	if not ready_ or paused or legs[cur].herald or legs[cur].results:
		return
	for k in range(top, low - 1, -1): # prima la mappa piu' avanti: chi passa adesso vi fara' il primo passo al giro dopo
		legs[k]._physics_process(dt)
	_shells()
	for k in range(low, mini(top + 1, gates.size())):
		_tend(k, dt)

## Apertura e chiusura di un portale: uguale per tutti i telefoni, si ricava da dove sono i kart.
func _tend(k: int, dt: float) -> void:
	var g := gates[k]
	var was := g.on
	g.on = (not g.shut and (not g.via.is_empty() or _lead(k) < AHEAD)) or (cur > k and seen == k) # non si chiude in faccia a chi sta passando
	if g.on and not was and cur == k:
		sound.play("lancio", 0.8, 0.6)
	g.open = clampf(g.open + (0.9 if g.on else -2.2) * dt, 0.0, 1.0)
	if g.shut:
		g.jump -= dt
		g.left -= dt
		if g.jump <= 0.0 and cur == k:
			var b := legs[k + 1]
			b.mine = b.world.order[0]
			b.own = -1
			_move(k + 1, true)
		if g.left <= 0.0 and low == k and cur > k and seen > k:
			low = k + 1
			legs[k].hide()

## Metri che mancano al primo della mappa k.
func _lead(k: int) -> float:
	var w := legs[k].world
	var most := -INF
	for x in w.karts:
		most = maxf(most, x.progress)
	return w.laps() * w.track.length - most

## Un po' alla volta, per non far scattare la corsa: i kart della mappa dopo, ancora senza modello.
func _shells() -> void:
	if top + 1 >= legs.size() or legs[top].world.tick % 8 or not settled(top):
		return
	if _spare < legs[top].grid_info.size():
		legs[top + 1].shell(legs[top].grid_info[_spare])
		_spare += 1

## Solo chi decide la gara, dopo ogni passo della mappa di r.
func after(r: Race, dt: float) -> void:
	var g := gates[r.leg]
	if g.shut or not settled(r.leg):
		return
	var safe := int(r.info.serie.salvi)
	for i: int in r.world.order.duplicate():
		if r.world.karts[i].finish_time < 0.0 or g.via.size() >= safe:
			break
		if not i in g.via:
			_admit(r.leg, i)
			_tell()
	if g.via.is_empty():
		return
	g.wait += dt
	if g.via.size() >= safe or g.wait > WAIT or _lead(r.leg + 1) < AHEAD + 60.0: # il primo sta gia' finendo la mappa dopo: non si aspetta oltre
		close(r.leg)

func close(k: int) -> void:
	var w := legs[k].world
	for i: int in w.order.duplicate(): # se il tempo e' scaduto passa chi era piu' avanti
		if gates[k].via.size() >= int(legs[k].info.serie.salvi):
			break
		if not i in gates[k].via:
			_admit(k, i)
	_shut(k, w.order.duplicate())
	_tell()

func _tell() -> void:
	if net:
		net.push_route(gates.map(func(g: Gate) -> Array: return [g.via.duplicate(), g.order.duplicate()]))

## Gli altri telefoni: rifa' i passaggi che mancano. L'elenco e' sempre completo, quindi vale anche per chi rientra.
func catch_up() -> void:
	if not ready_ or net == null or net.hosting:
		return
	for k in mini(net.route.size(), gates.size()):
		for i: int in net.route[k][0]:
			if not i in gates[k].via and i < legs[k].world.karts.size():
				_admit(k, i)
		if not net.route[k][1].is_empty() and not gates[k].shut:
			_shut(k, net.route[k][1])

func _admit(k: int, i: int) -> void:
	var a := legs[k]
	var b := legs[k + 1]
	gates[k].via.append(i)
	if top < k + 1:
		top = k + 1
		_spare = 0
	var n := b.join(a, i, gates[k])
	if a.here and a.mine == i:
		b.mine = n
		b.own = -1 if a.watch else n
		_move(k + 1, a.watch)

func _shut(k: int, order: Array) -> void:
	var g := gates[k]
	g.shut = true
	g.order = order
	g.left = LINGER
	legs[k].world.order.assign(order)
	var more := Modes.next(legs[k].info, order)
	legs[k + 1].info.serie = more.serie
	legs[k + 1].info.watch = more.watch
	if cur == k:
		g.jump = 0.8 if legs[k].watch else LINGER
		legs[k].beaten()

func _move(to: int, watch: bool) -> void:
	var a := legs[cur]
	var turn := 0.0
	for k in range(cur, to):
		turn += gates[k].turn
	cur = to
	legs[to].enter(a, turn, watch)
	if watch and gates[to - 1].shut: # si arriva da spettatori, non attraverso il portale
		_show(to)
	moved.emit(legs[to])

# ---------- fine ----------

## Nessun giocatore vero ancora in corsa: chi decide la gara puo' chiuderla.
func alone() -> bool:
	if net == null:
		return true
	if not net.hosting:
		return false
	for k in range(low, top + 1):
		for i in legs[k].world.karts.size():
			var x := legs[k].world.karts[i]
			if not x.out and x.finish_time < 0.0 and net.id_of(legs[k].grid_info[i].uid) > 0 and not (gates.size() > k and gates[k].shut):
				return false
	return true

## Chi ospita chiude la partita con la classifica di adesso.
func conclude() -> void:
	if not settled(top):
		close(top - 1)
	legs[top].close_race()

## Arrivata la classifica finale: la mostra la mappa piu' avanti.
func _over() -> void:
	if cur < top:
		legs[top].mine = legs[top].world.order[0]
		legs[top].own = -1
		_move(top, true)
		_show(top)
	legs[cur].show_results()

# ---------- disegno ----------

func _process(dt: float) -> void:
	if not ready_:
		_prepare()
		return
	_t += dt
	var r := legs[cur]
	if r.results:
		_show(cur)
		return
	if seen < cur: # appena passati: la telecamera e' ancora di qua dal portale
		var g := gates[cur - 1]
		if _depth(cur, r.cam) < -0.3 and seen == cur - 1:
			var back := legs[seen]
			back.cam.transform = g.into.affine_inverse() * r.cam.transform
			back.cam.fov = r.cam.fov
			_look(g, cur, r.cam)
			return
		_show(cur)
	for k in gates.size():
		gates[k].plane.visible = k == cur and gates[k].open > 0.0
	if cur >= gates.size():
		return
	var g := gates[cur]
	var see := g.open > 0.0 and (g.plane.position - r.cam.position).length() < AHEAD * 1.3
	ports[cur + 1].render_target_update_mode = SubViewport.UPDATE_ALWAYS if see else SubViewport.UPDATE_DISABLED
	var b := legs[cur + 1]
	b.set_process(see)
	if see:
		b.cam.transform = g.into * r.cam.transform
		b.cam.fov = r.cam.fov
		ports[cur + 1].scaling_3d_scale = r.res * SOFT
		_look(g, cur + 1, b.cam)

## Quanto la telecamera ha superato il piano del portale da cui si entra nella mappa k; negativo = e' ancora prima.
func _depth(k: int, c: Camera3D) -> float:
	var t := legs[k].world.track
	return (c.position - t.point(0.0)).dot(t.main.tan[0]) - PLANE

## Attraverso il portale non si deve vedere cio' che sta prima della linea: si comincia a disegnare dal piano.
func _look(g: Gate, k: int, c: Camera3D) -> void:
	g.skin.set_shader_parameter("ora", _t)
	g.skin.set_shader_parameter("apri", g.open * g.open * (3.0 - 2.0 * g.open))
	var t := legs[k].world.track
	var near := INF
	for x: float in [-10.0, 0.0, 10.0]:
		near = minf(near, (t.point(0.0) + t.main.right[0] * x + t.main.tan[0] * PLANE - c.position).dot(-c.basis.z))
	c.near = clampf(near - 0.2, 0.05, 500.0)
	c.far = 900.0 + c.near

## Mette a tutto schermo la mappa k e spegne quelle prima.
func _show(k: int) -> void:
	if seen == k:
		return
	seen = k
	var c := legs[k].cam
	c.near = 0.05
	c.far = 900.0
	Materia.sky(legs[k].world.track.data.look) # i riflessi prendono il cielo della mappa in cui si corre
	for q in legs.size():
		if ports[q]:
			ports[q].render_target_update_mode = SubViewport.UPDATE_ALWAYS if q == k else SubViewport.UPDATE_DISABLED
		legs[q].set_process(q == k)
		if q < gates.size():
			gates[q].plane.visible = false
	get_tree().root.disable_3d = k > 0
	_screen.visible = k > 0
	if k > 0:
		ports[k].scaling_3d_scale = legs[k].res
		_screen.texture = ports[k].get_texture()

func _exit_tree() -> void:
	get_tree().root.disable_3d = false
	get_tree().root.scaling_3d_scale = 1.0

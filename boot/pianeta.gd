extends SubViewportContainer
## Il pianetino della schermata iniziale: gira piano, e sulla sua strada va un kart solo. Quando sparisce sotto, in cima ne spunta un altro con pilota e kart a caso.
## Sta in boot/: nessuna classe del gioco. I modelli sono scene gia' pronte di art/titolo/ (tools/make_titolo.gd).

const DIR := "res://art/titolo/"
const R := 3.09 ## raggio della strada
const SIZE := 0.66 ## kart rispetto al pianeta
const PACE := 0.24 ## radianti al secondo: un passeggio
const SPIN := 0.05 ## il pianeta gli scorre sotto
const TILT := Vector3(0.1, 0.55, -0.3) ## da che parte si guarda la strada; con y oltre 0.6 il pianeta non copre piu' il kart e non si puo' cambiare
const BOX: Array[Vector3] = [Vector3(-0.85, 0, -1.3), Vector3(0.85, 0, -1.3), Vector3(-0.85, 0, 1.3), Vector3(0.85, 0, 1.3), Vector3(-0.4, 2.1, -0.3), Vector3(0.4, 2.1, -0.3), Vector3(-0.4, 2.1, 0.7), Vector3(0.4, 2.1, 0.7), Vector3(0, 2.35, 0.6)] ## ingombro di kart e pilota, orecchie e code comprese

var vp: SubViewport
var cam: Camera3D
var axis := Node3D.new() ## inclinato: dentro, pianeta e kart girano attorno a x
var ground: Node3D
var clouds: Node3D
var puffs: Array[Node3D] = []
var rider := Node3D.new() ## sta al centro del pianeta e gira: porta in giro il kart
var kart: Node3D
var pilot: Node3D
var wheels: Array[Node3D] = []
var who := "" ## chi c'e' adesso
var what := ""
var at := 0.0 ## a che punto della strada, in radianti; 0 = in cima
var gone := 0.0 ## da qui il pianeta lo copre del tutto
var back := 0.0 ## e da qui in poi rispunta
var names := {"pilota": [], "kart": []}
var bags := {"pilota": [], "kart": []} ## chi deve ancora passare: cosi' si vedono tutti prima di ripetere
var _next: Array[String] = []
var _t := 0.0
var _puff_from := Transform3D.IDENTITY

func _init(quality := 1) -> void:
	stretch = true
	stretch_shrink = 2 if quality == 0 else 1
	mouse_filter = MOUSE_FILTER_IGNORE
	vp = SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][clampi(quality, 0, 2)]
	add_child(vp)

func _ready() -> void:
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0, 0, 0, 0)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("d8d8ff")
	e.ambient_light_energy = 0.7
	we.environment = e
	vp.add_child(we)
	for l: Array in [[Vector3(-38, 165, 0), "fff0d0", 1.5], [Vector3(-10, -60, 0), "ff8fb0", 0.9]]:
		var d := DirectionalLight3D.new()
		d.rotation_degrees = l[0]; d.light_color = Color(l[1]); d.light_energy = l[2]
		d.shadow_enabled = l[2] > 1.0
		d.directional_shadow_max_distance = 30.0
		vp.add_child(d)
	cam = Camera3D.new()
	cam.fov = 33.0
	cam.position = Vector3(0, 1.1, -14.5)
	vp.add_child(cam)
	cam.look_at(Vector3(0, 0.55, 0))
	cam.h_offset = -3.1 # il pianeta a destra, a sinistra nome e pulsanti
	axis.rotation = TILT
	vp.add_child(axis)
	var planet: Node3D = load(DIR + "pianeta.scn").instantiate()
	axis.add_child(planet)
	ground = planet.get_node("Terra")
	clouds = planet.get_node("Nuvole")
	for i in 4:
		puffs.append(ground.get_node("Sbuffo%d" % i))
	_puff_from = puffs[0].transform
	axis.add_child(rider)
	for f in ResourceLoader.list_directory(DIR):
		for kind: String in names:
			if f.begins_with(kind + "_"):
				names[kind].append(f.get_basename().trim_prefix(kind + "_"))
	_horizon()
	_pick()
	_swap()
	at = -0.55 # all'apertura e' gia' in cima, in vista
	_process(0.0)

## Il pianeta copre questo punto della strada? Vero solo se non spunta nemmeno un orecchio.
func covered(a: float) -> bool:
	var eye := cam.get_camera_transform().origin
	for q in BOX:
		var p := axis.global_transform * (Basis(Vector3.RIGHT, -a) * (q * SIZE + Vector3(0, R, 0)))
		var d := p - eye
		var u := clampf(-eye.dot(d) / d.length_squared(), 0.0, 1.0)
		if (eye + d * u).length() > 2.97:
			return false
	return true

## Dove si sparisce e dove si rispunta.
func _horizon() -> void:
	var a := 0.0
	while not covered(a) and a < TAU:
		a += 0.01
	gone = a
	while covered(a) and a < TAU * 2.0:
		a += 0.01
	back = a - 0.01 - TAU

## Il prossimo che passera': si carica mentre l'altro e' ancora in giro, senza scatti.
func _pick() -> void:
	_next.clear()
	for kind: String in names:
		if bags[kind].is_empty():
			bags[kind] = names[kind].duplicate()
			bags[kind].shuffle()
			if bags[kind].back() == (who if kind == "pilota" else what): # mai lo stesso due volte di fila
				bags[kind].push_front(bags[kind].pop_back())
		var id: String = bags[kind].pop_back()
		_next.append(id)
		ResourceLoader.load_threaded_request(DIR + kind + "_" + id + ".scn")

func _swap() -> void:
	if kart:
		rider.remove_child(kart)
		kart.queue_free()
	who = _next[0]
	what = _next[1]
	pilot = (ResourceLoader.load_threaded_get(DIR + "pilota_" + who + ".scn") as PackedScene).instantiate()
	kart = (ResourceLoader.load_threaded_get(DIR + "kart_" + what + ".scn") as PackedScene).instantiate()
	pilot.position = kart.get_meta("sede")
	kart.add_child(pilot)
	kart.scale = Vector3.ONE * SIZE
	kart.position = Vector3(0, R, 0)
	wheels.clear()
	for i in 4:
		wheels.append(kart.get_node("Ruota%d" % i))
	rider.add_child(kart)
	_pick()

func _process(dt: float) -> void:
	_t += dt
	at += PACE * dt
	if at >= gone:
		at = back
		_swap()
	rider.rotation.x = -at
	ground.rotation.x = fposmod(ground.rotation.x + SPIN * dt, TAU) # al contrario del kart, che cosi' sembra andare un po' di piu'
	clouds.rotation.x = -_t * 0.035
	var drift := sin(_t * 0.7) # passeggia da un lato all'altro della corsia
	kart.position = Vector3(drift * 0.22, R + absf(sin(_t * 9.0)) * 0.008, 0)
	kart.rotation = Vector3(0, -cos(_t * 0.7) * 0.09, sin(_t * 9.0) * 0.008)
	for i in 4:
		var w := wheels[i]
		var spin: Node3D = w.get_node("Gira")
		spin.rotation.x = wrapf(spin.rotation.x - (PACE + SPIN) * R * dt / (float(w.get_meta("r")) * SIZE), -PI, PI)
		if i < 2:
			w.rotation.y = -cos(_t * 0.7) * 0.22
	pilot.rotation.z = -cos(_t * 0.7) * 0.05
	var head: Node3D = pilot.get_node("Testa")
	head.rotation = Vector3(sin(_t * 2.1) * 0.04, sin(_t * 0.9) * 0.45, sin(_t * 1.4) * 0.04)
	if pilot.has_node("Coda"):
		(pilot.get_node("Coda") as Node3D).rotation = Vector3(sin(_t * 2.1) * 0.06, 0, sin(_t * 1.7) * 0.14)
	for i in puffs.size(): # il vulcano sbuffa: salgono, crescono e svaniscono
		var u := fposmod(_t * 0.22 + float(i) / puffs.size(), 1.0)
		puffs[i].transform = _puff_from * Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * maxf(sin(u * PI) * 1.25, 0.01)), Vector3(sin(u * 5.0) * 0.08, u * 1.15, 0))

## Centro e raggio del pianeta sullo schermo, per chi disegna il cielo dietro.
func disc() -> Vector3:
	var k := size.y / maxf(vp.size.y, 1.0)
	var c := cam.unproject_position(Vector3.ZERO) * k
	return Vector3(c.x, c.y, size.y * 0.5 * 3.0 / (14.5 * tan(deg_to_rad(16.5))))

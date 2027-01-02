class_name MenuShowroom
extends SubViewportContainer
## Il palco del menu. Passo 1: il pilota da solo, in piedi, che si muove. Passo 2: il kart scelto con dentro il pilota scelto.

var vp: SubViewport
var stage: Node3D
var cam: Camera3D
var model: KartModel
var podium: MeshInstance3D
var mode := 0 ## 1 pilota, 2 kart
var still := false ## niente movimento ne' pedana: per i ritratti (tools/render_ritratti.gd)
var angle := 0.4
var hop := 0.0 ## saltello di presentazione: da 1 a 0
var turn := 0.0 ## quanto l'ha girato chi sceglie: il dito, il mouse o la levetta destra del pad
var _push := 0.0 ## slancio quando si lascia
var _held := false
var _idle := 99.0 ## secondi da quando non lo si tocca
var _t := 0.0

const SWIPE := 2.3 * PI ## giro per chi attraversa tutto il palco
const WAIT := 3.0 ## poi il pilota torna di fronte e il kart riprende a girare

signal turned

func _ready() -> void:
	stretch = true
	mouse_filter = MOUSE_FILTER_IGNORE if still else MOUSE_FILTER_STOP
	gui_input.connect(_touch)
	vp = SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.msaa_3d = Viewport.MSAA_DISABLED if int(Settings.v.quality) == 0 else Viewport.MSAA_4X
	add_child(vp)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0, 0, 0, 0)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("e2dcff")
	e.ambient_light_energy = 0.8
	env.environment = e
	vp.add_child(env)
	_light(Vector3(-42, 150, 0), Color("fff1d8"), 1.4)
	_light(Vector3(-20, -70, 0), Color("ffc9b0"), 0.55)
	stage = Node3D.new()
	vp.add_child(stage)
	cam = Camera3D.new()
	cam.fov = 30.0
	cam.current = true
	vp.add_child(cam)
	podium = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.0; cyl.bottom_radius = 1.05; cyl.height = 0.1; cyl.radial_segments = 64
	podium.mesh = cyl
	podium.position.y = -0.05
	podium.visible = not still
	var mat := StandardMaterial3D.new()
	mat.roughness = 0.8
	podium.material_override = mat
	vp.add_child(podium)
	resized.connect(_frame)

func _light(rot: Vector3, color: Color, energy: float) -> void:
	var l := DirectionalLight3D.new()
	l.rotation_degrees = rot; l.light_color = color; l.light_energy = energy
	vp.add_child(l)

func _fresh() -> Dictionary:
	if is_instance_valid(model):
		stage.remove_child(model)
		model.queue_free()
	model = KartModel.new()
	stage.add_child(model)
	return Catalog.characters[clampi(int(Settings.v.character), 0, Catalog.characters.size() - 1)]

func _touch(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		_held = e.pressed
		if _held: _push = 0.0
		_idle = 0.0
	elif e is InputEventMouseMotion and _held:
		var by: float = e.relative.x / maxf(size.x, 1.0) * SWIPE
		turn += by
		_push = lerpf(_push, by / maxf(get_process_delta_time(), 0.004), 0.5)
		_idle = 0.0
		turned.emit()

## Angolo scelto a mano; vero finche' il modello resta a chi lo sta girando.
func _steered(dt: float) -> bool:
	var axis := 0.0
	for d: int in Pad.devices():
		var x := Input.get_joy_axis(d, JOY_AXIS_RIGHT_X)
		if absf(x) > absf(axis): axis = x
	if absf(axis) > 0.25:
		turn += axis * 3.2 * dt
		_push = 0.0; _idle = 0.0
		turned.emit()
	if not _held:
		turn += clampf(_push, -9.0, 9.0) * dt
		_push *= exp(-3.5 * dt)
		_idle += dt
	return _idle < WAIT

## La pedana ha il colore dello sfondo, piu' scuro.
func show_model(which: int, tint := Color("8a4a5a")) -> void:
	var ch := _fresh()
	mode = which
	(podium.material_override as StandardMaterial3D).albedo_color = tint.darkened(0.45)
	if mode == 1:
		model.stand(ch)
		podium.scale = Vector3(0.62, 1, 0.62)
	else:
		model.build(ch, Catalog.karts[clampi(int(Settings.v.kart), 0, Catalog.karts.size() - 1)])
		podium.scale = Vector3(1.85, 1, 1.85)
	turn = 0.0; _push = 0.0; _idle = 99.0
	hop = 1.0
	_frame()
	_pose(0.0)

## Il kart e' largo: se il palco e' stretto ci si allontana.
func _frame() -> void:
	if mode == 1:
		cam.position = Vector3(0, 1.1, -5.0)
		cam.look_at(Vector3(0, 0.88, 0))
	elif mode == 2:
		cam.position = Vector3(0, 2.35, -6.3) * maxf(1.5 * size.y / maxf(size.x, 1.0), 1.0)
		cam.look_at(Vector3(0, 0.78, 0))

## Uno solo, fermo e inquadrato da vicino.
func portrait(which: int, i: int) -> void:
	_fresh()
	mode = 0
	if which == 1:
		model.stand(Catalog.characters[i])
		model.pose(0.0)
		model.arms[0].rotation = Vector3.ZERO
		var big: float = model.head.scale.x
		cam.position = Vector3(-0.85, 1.05 * big + 0.25, -3.25 * big)
		cam.look_at(Vector3(0, 1.06 * big, 0))
	else:
		model.build(Catalog.characters[0], Catalog.karts[i])
		model.driver.hide()
		cam.position = Vector3(-3.3, 2.3, -4.2)
		cam.look_at(Vector3(0, 0.52, 0))

func _process(dt: float) -> void:
	if not still:
		_pose(dt)

func _pose(dt: float) -> void:
	if not is_instance_valid(model):
		return
	_t += dt
	hop = maxf(hop - dt * 1.9, 0.0)
	var mine := _steered(dt)
	if mode == 1:
		if not mine: turn = lerp_angle(wrapf(turn, -PI, PI), 0.0, 1.0 - exp(-2.5 * dt))
		stage.rotation.y = 0.16 + sin(_t * 0.7) * 0.28 * (1.0 - clampf(absf(turn) * 2.0, 0.0, 1.0)) + turn
		model.pose(dt, hop)
	elif mode == 2: # gira sulla pedana con il motore acceso; appena scelto cade dall'alto e molleggia
		if not mine: angle = fposmod(angle + dt * 0.45, TAU)
		stage.rotation.y = angle + turn
		var fall := clampf(1.0 - hop * 2.0, 0.0, 1.0)
		model.position.y = (1.0 - fall * fall) * 0.9
		var squash := sin(clampf((0.5 - hop) * 2.0, 0.0, 1.0) * TAU) * 0.07 * (hop * 2.0) if hop < 0.5 else 0.0
		model.scale = Vector3(1.0 + squash, 1.0 - squash, 1.0 + squash)
		model.animate(dt, 5.0, sin(_t * 0.9) * 0.5, 0.0, false, true)

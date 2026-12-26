class_name MenuShowroom
extends SubViewportContainer
## Piedistallo 3D che gira con kart e pilota scelti. show_model: 0 insieme, 1 solo pilota, 2 solo kart.

var vp: SubViewport
var stage: Node3D
var cam: Camera3D
var model: KartModel
var angle := 0.4
var timer := 0.0
var podium: MeshInstance3D
var ring: MeshInstance3D
var mode: int = 0

func _ready() -> void:
	stretch = true
	stretch_shrink = 1
	mouse_filter = MOUSE_FILTER_IGNORE
	vp = SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.msaa_3d = Viewport.MSAA_DISABLED
	add_child(vp)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0, 0, 0, 0)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("b1d6ed")
	e.ambient_light_energy = 0.82
	env.environment = e
	vp.add_child(env)
	light(Vector3(-48, 145, 0), Color("fff1d2"), 1.4)
	light(Vector3(-25, -75, 0), Color("72dbf7"), 0.7)
	light(Vector3(-20, 25, 0), Color("ffc86d"), 0.55)
	stage = Node3D.new()
	vp.add_child(stage)
	cam = Camera3D.new()
	cam.fov = 34.0
	cam.current = true
	vp.add_child(cam)
	podium = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.77; cyl.bottom_radius = 1.88; cyl.height = 0.14; cyl.radial_segments = 64
	podium.mesh = cyl
	podium.position.y = -0.08
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("234355"); mat.metallic = 0.25; mat.roughness = 0.55
	podium.material_override = mat
	vp.add_child(podium)
	ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 1.75; torus.outer_radius = 1.81; torus.rings = 64; torus.ring_segments = 12
	ring.mesh = torus; ring.position.y = -0.02
	var glow := StandardMaterial3D.new()
	glow.albedo_color = MenuStyle.MINT; glow.emission_enabled = true; glow.emission = MenuStyle.MINT; glow.emission_energy_multiplier = 0.6
	ring.material_override = glow
	vp.add_child(ring)
	show_model(0)

func light(rot: Vector3, color: Color, energy: float) -> void:
	var l := DirectionalLight3D.new()
	l.rotation_degrees = rot; l.light_color = color; l.light_energy = energy
	vp.add_child(l)

func show_model(which: int) -> void:
	mode = which
	if not is_instance_valid(stage): return
	if is_instance_valid(model):
		stage.remove_child(model)
		model.queue_free()
	model = KartModel.new()
	stage.add_child(model)
	var ch: Dictionary = Catalog.characters[clampi(int(Settings.v.character), 0, Catalog.characters.size() - 1)]
	var ka: Dictionary = Catalog.karts[clampi(int(Settings.v.kart), 0, Catalog.karts.size() - 1)]
	if mode == 1:
		model.add_child(model.body)
		model.body.add_child(model.driver)
		model._driver(ch)
		model.driver.position.y = 0.04
		model.position.y = 0.04
		podium.scale = Vector3(0.52, 1, 0.52); ring.scale = Vector3(0.52, 1, 0.52)
		cam.position = Vector3(0, 1.25, -3.45)
		cam.look_at(Vector3(0, 0.8, 0))
	else:
		model.build(ch, ka)
		if mode == 2: model.driver.hide()
		podium.scale = Vector3.ONE; ring.scale = Vector3.ONE
		cam.position = Vector3(0, 2.35, -5.2)
		cam.look_at(Vector3(0, 0.65 if mode == 2 else 1.0, 0))
	angle = 0.38
	timer = 0.0
	stage.rotation.y = angle

func _process(dt: float) -> void:
	if not is_instance_valid(stage): return
	timer += dt
	angle = fposmod(angle + dt * 0.4, TAU)
	stage.rotation.y = sin(timer * 0.75 + 0.38) * 0.63 if mode == 1 else angle
	if is_instance_valid(model):
		model.animate(dt, 0.0, 0.0, 0.0, false, false)

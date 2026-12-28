class_name MenuScenery
extends SubViewportContainer
## Anteprima 3D della pista nel menu: costruisce la pista vera in qualita bassa e fotografa uno di 4 scorci.

signal preview_ready
var vp: SubViewport
var cam: Camera3D
var view: TrackView
var world: RaceWorld
var serial := 0
var sector := 0
var course := -1

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	stretch = true
	stretch_shrink = 1
	vp = SubViewport.new()
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	vp.msaa_3d = Viewport.MSAA_DISABLED
	add_child(vp)
	cam = Camera3D.new()
	cam.fov = 67.0; cam.far = 1000.0; cam.current = true
	vp.add_child(cam)
	resized.connect(func() -> void:
		if world: vp.render_target_update_mode = SubViewport.UPDATE_ONCE)

func set_course(i: int, data: Dictionary) -> void:
	serial += 1
	course = i; sector = 0
	call_deferred("_build", serial, data)

func _release() -> void:
	if is_instance_valid(view):
		vp.remove_child(view)
		view.queue_free()
		view = null
	if world:
		world.free_refs()
		world = null

func _build(token: int, data: Dictionary) -> void:
	if not is_inside_tree() or token != serial: return
	_release()
	world = RaceWorld.new(data, 12345)
	view = TrackView.new()
	vp.add_child(view)
	var q: int = Settings.v.quality
	Settings.v.quality = 0
	view.build(world)
	Settings.v.quality = q
	look_sector(sector)
	preview_ready.emit()

func look_sector(i: int) -> void:
	sector = posmod(i, 4)
	if not world: return
	var st := world.track.main
	var a := int(MenuCircuit.SPOTS[sector] * st.n)
	var q := st.pts[a]; var f := st.tan[a]; var r := st.right[a]
	var side: float = 1.0 if sector % 2 == 0 else -1.0
	var start := q - f * 15.0 + r * side * 6.0 + Vector3.UP * 9.5
	var ahead := st.pts[st.wrap_i(a + 16)]
	cam.position = start
	cam.look_at(ahead + Vector3.UP * 2.5)
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE

func _exit_tree() -> void:
	if world: world.free_refs()

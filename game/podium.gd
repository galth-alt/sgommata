class_name Podium
extends Node3D
## Premiazione sulla pista della gara: i primi tre sul podio davanti al traguardo, con i coriandoli. In allenamento c'e' solo chi gioca.

const AT := 15.0 ## metri dopo il traguardo
const TALL: Array[float] = [1.4, 1.05, 0.75]
const SIDE: Array[float] = [0.0, 2.95, -2.95] ## visti dalla telecamera: secondo a sinistra, terzo a destra
const METAL: Array[Color] = [Color("ffcb3d"), Color("d5dfea"), Color("d98a4e")]
const FAR := 14.0

var race: Race
var models: Array[KartModel] = []
var fwd := Vector3.FORWARD
var right := Vector3.RIGHT
var _t := 0.0
var _next := 0.0

func setup(r: Race) -> void:
	race = r
	var loc := r.world.track.loc_at(AT, 0.0)
	fwd = (loc.tan * Vector3(1, 0, 1)).normalized()
	right = (loc.right * Vector3(1, 0, 1)).normalized()
	position = r.world.track.point(AT)
	rotation.y = atan2(-fwd.x, -fwd.z)
	for p in mini(r.world.order.size(), 3):
		var i := r.world.order[p]
		_block(p, r.world.karts.size() > 1)
		var m := KartModel.new()
		m.build(Catalog.characters[r.grid_info[i].character], Catalog.karts[r.grid_info[i].kart])
		add_child(m)
		m.position = Vector3(SIDE[p], TALL[p], 0)
		m.rotation.y = [0.35, -0.12, 0.5][p]
		models.append(m)

func _block(p: int, numbered: bool) -> void:
	var box := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(2.85, TALL[p] + 1.0, 3.7) # un metro sotto l'asfalto: nessuna fessura se la strada pende
	box.mesh = b
	box.position = Vector3(SIDE[p], (TALL[p] - 1.0) * 0.5 - 0.04, 0)
	box.material_override = _paint(Color("1b2a3f"), 0.6)
	add_child(box)
	var top := MeshInstance3D.new()
	var plate := BoxMesh.new()
	plate.size = Vector3(3.0, 0.1, 3.85)
	top.mesh = plate
	top.position = Vector3(SIDE[p], TALL[p] - 0.05, 0)
	top.material_override = _paint(METAL[p], 0.3)
	add_child(top)
	if numbered:
		var n := Label3D.new()
		n.text = str(p + 1)
		n.font = MenuStyle.HEAD
		n.font_size = 96
		n.pixel_size = 0.0056
		n.modulate = METAL[p]
		n.outline_size = 0
		n.position = Vector3(SIDE[p], TALL[p] * 0.5 - 0.04, -1.87)
		n.rotation.y = PI
		add_child(n)

static func _paint(c: Color, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = 0.15
	return m

## Anima i piloti e muove la telecamera: di fronte, con il podio spostato a sinistra per lasciare posto alla classifica.
func tick(cam: Camera3D, dt: float) -> void:
	_t += dt
	for m in models:
		m.animate(dt, 0.0, 0.0, 0.0, false, true)
	_next -= dt
	if _next <= 0.0:
		_next = 2.6
		Fx.burst(self, "coriandoli", global_position + Vector3(0, 6.5, 0) + fwd * 1.5 + right * randf_range(-2.0, 2.0))
	var view := get_viewport().get_visible_rect().size
	var aspect := view.x / maxf(view.y, 1.0)
	cam.fov = 38.0
	var d := FAR * maxf(1.0, 2.05 / aspect) + 5.0 * exp(-1.8 * _t) # si avvicina all'inizio
	var at := global_position + Vector3(0, 1.3, 0)
	cam.position = at + fwd * d + right * sin(_t * 0.35) * 1.1 + Vector3(0, 1.1, 0)
	cam.look_at(at)
	cam.h_offset = 0.255 * 2.0 * d * tan(deg_to_rad(cam.fov * 0.5)) * aspect

class_name StuntView
extends Node3D
## Salto acrobatico visto da fuori: ali che si aprono in volo e giravolte del kart. Legge KartSim e non cambia nulla della gara.
## La figura dipende dallo sterzo: dritti si fa una capriola, di lato un avvitamento, la terza e' una trottola.

const PIVOT := Vector3(0, 0.75, 0) ## il kart gira attorno alla sua pancia, non alle ruote

var view: KartView
var sim: KartSim
var wings := MeshInstance3D.new()
var turning := false
var _base := Basis.IDENTITY ## orientamento del modello senza la giravolta
var started := 0 ## acrobazie viste: per suoni e coriandoli
var _open := 0.0
var _t := 1.0
var _axis := Vector3.RIGHT
var _was := 0
static var _meshes := {}

func setup(v: KartView, colors: Array) -> void:
	view = v
	sim = v.sim
	wings.mesh = _wings(Color(colors[0]), Color(colors[1]))
	wings.material_override = Materia.scene()
	wings.visible = false
	wings.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(wings)

static func _wings(a: Color, b: Color) -> ArrayMesh:
	var key := [a, b]
	if not _meshes.has(key):
		var k := MeshKit.new()
		for s: float in [-1.0, 1.0]:
			for i in 4: # penne a ventaglio
				var turn := Basis(Vector3.UP, s * (0.12 + i * 0.3)) * Basis(Vector3.FORWARD, -s * (0.26 - i * 0.05))
				var l := 2.3 - i * 0.3
				k.blob(Vector3(s * 0.45, 0.95, 0.25 + i * 0.12) + turn * Vector3(s * l * 0.5, 0, 0), Vector3(l, 0.07, 0.62), a if i % 2 == 0 else b, 0.9, turn, 12, 4)
			k.tube(Vector3(s * 0.2, 0.8, 0.3), Vector3(s * 0.75, 1.0, 0.3), 0.12, 0.09, Color("3b4158"), 8)
		_meshes[key] = k.mesh()
	return _meshes[key]

## Dopo ogni passo di fisica: riconosce una nuova acrobazia, anche dei kart degli altri telefoni.
func push() -> void:
	if sim.stunts > _was:
		started += 1
		_t = 0.0
		var side := view.steer
		_axis = Vector3.UP if sim.stunts == 3 else (Vector3.FORWARD * signf(side) if absf(side) > 0.25 else Vector3.RIGHT)
	_was = sim.stunts

## Toglie la giravolta del fotogramma prima: KartView riparte dal modello dritto.
func undo() -> void:
	if turning:
		view.model.position = Vector3.ZERO
		view.model.basis = _base
		turning = false

## Va chiamata dopo che KartView ha orientato il modello.
func draw(dt: float) -> void:
	_open = move_toward(_open, 1.0 if sim.glide > 0.0 else 0.0, dt * (7.0 if sim.glide > 0.0 else 9.0))
	var m := view.model
	if _t < 1.0 and (sim.glide > 0.0 or sim.stunt_t > 0.0):
		_t = minf(_t + dt * maxf(sim.speed / float(Catalog.phys.stunt.velocita), 0.75) / float(Catalog.phys.stunt.durata), 1.0)
		var b := Basis(_axis, TAU * smoothstep(0.0, 1.0, _t))
		_base = m.basis
		m.position = PIVOT - b * PIVOT
		m.basis = b * _base
		turning = true
	else:
		_t = 1.0
	wings.visible = _open > 0.02
	if wings.visible:
		wings.transform = m.transform * Transform3D(Basis.from_scale(Vector3(_open, 1.0, lerpf(0.5, 1.0, _open))), Vector3(0, sin(Time.get_ticks_msec() * 0.012) * 0.03, 0))

class_name KartBadge
extends Node3D
## Segnaposto della squadra sopra un kart: un cono con la punta verso la testa del pilota.

const TALL := 0.62 ## altezza del cono, in metri
const WIDE := 0.32 ## raggio in cima
const GAP := 0.2 ## aria fra la punta e la cosa piu' alta del pilota: orecchie, cappelli, ciuffi
const LIFT := 1.15 ## quanto sale per fare posto a nuvola e discosfera, che stanno anche loro sopra la testa
static var _mesh := {}
static var _mat: StandardMaterial3D

var view: KartView
var tip := 0.0 ## altezza della punta da terra, a kart fermo
var _t := randf() * 5.0
var _up := 0.0

func setup(v: KartView, team: int) -> void:
	view = v
	tip = top(v.close) + GAP
	var m := MeshInstance3D.new()
	m.mesh = cone(team)
	if _mat == null: # colore pieno, senza ombre: si riconosce la squadra anche di notte
		_mat = StandardMaterial3D.new()
		_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat.vertex_color_use_as_albedo = true
		_mat.vertex_color_is_srgb = true
	m.material_override = _mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	if v.tag: # il nome di un amico sta sopra il cono, non dentro
		v.tag.position.y = maxf(v.tag.position.y, tip + TALL + 0.4)
	tick(0.0)

static func cone(team: int) -> ArrayMesh:
	if not _mesh.has(team):
		var c := Modes.TEAM_COLORS[team]
		var k := MeshKit.new()
		k.lathe([Vector2(0, 0), Vector2(WIDE * 0.5, TALL * 0.44)], c.darkened(0.22), Transform3D.IDENTITY, 20) # punta piu' scura: si capisce il verso anche senza luce
		k.lathe([Vector2(WIDE * 0.5, TALL * 0.44), Vector2(WIDE, TALL * 0.88)], c, Transform3D.IDENTITY, 20)
		k.lathe([Vector2(WIDE, TALL * 0.88), Vector2(WIDE, TALL)], Color.WHITE, Transform3D.IDENTITY, 20)
		k.lathe([Vector2(WIDE, TALL), Vector2(0, TALL)], c.lightened(0.3), Transform3D.IDENTITY, 20)
		_mesh[team] = k.mesh()
	return _mesh[team]

## Il punto piu' alto di kart e pilota, in metri da terra.
static func top(model: KartModel) -> float:
	var high := 0.0
	for m: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var t := m.transform
		var up := m.get_parent()
		while up != model:
			t = (up as Node3D).transform * t
			up = up.get_parent()
		var box := t * m.get_aabb()
		high = maxf(high, box.end.y)
	return high

func tick(dt: float) -> void:
	_t += dt
	_up = move_toward(_up, LIFT if view.sim.slow > 0.0 or view.sim.star > 0.0 else 0.0, dt * 5.0)
	position.y = tip + _up + 0.05 + sin(_t * 3.0) * 0.05

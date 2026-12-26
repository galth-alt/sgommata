class_name SkidMarks
extends MultiMeshInstance3D
## Segni delle gomme: gli ultimi 400 pezzetti, riusati in cerchio.

const N := 400
var _i := 0

func _ready() -> void:
	var q := PlaneMesh.new()
	q.size = Vector2(0.24, 0.62)
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = q
	multimesh.instance_count = N
	for i in N:
		multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3(0, -500, 0)))
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.03, 0.02, 0.03, 0.55)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 1.0
	material_override = m
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-3000, -300, -3000), Vector3(6000, 900, 6000))

func add(k: KartSim) -> void:
	var b := Basis.from_euler(Vector3(atan(k.ground_vy / maxf(k.speed, 5.0)), k.vyaw, 0))
	for x: float in [-0.66, 0.66]:
		var side := Basis(Vector3.UP, k.yaw) * Vector3(x, 0, 0.7)
		multimesh.set_instance_transform(_i, Transform3D(b, k.pos + side + Vector3(0, 0.035, 0)))
		_i = (_i + 1) % N

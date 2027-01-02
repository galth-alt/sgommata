class_name SkidMarks
extends MultiMeshInstance3D
## Tracce delle ruote che restano in pista: gomma sull'asfalto, solchi su terra, sabbia, neve ed erba. Una sola chiamata di disegno per tutti i kart.
## Ogni pezzo e' un tratto di strada con dentro le due strisce; l'ultimo di ogni kart si allunga sotto le ruote finche' non e' completo.

enum { GOMMA, SOLCO, NEVE, GRAFFIO }
const LONG := 2.4 ## metri di un pezzo in rettilineo; in curva si chiude prima
const AXLE := 0.7 ## dal centro del kart all'asse di dietro
const LIFE := 70.0 ## secondi prima di sparire
const COUNT: Array[int] = [700, 2200, 4200] ## pezzi ricordati, per qualita'

const CODE := """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform sampler2D tex : repeat_enable, filter_linear_mipmap;
uniform float ora = 0.0;
uniform float vita = 70.0;
uniform int testa = 0;
uniform int quanti = 1;
varying flat int k;
varying flat float forza;
varying vec2 q; // attraverso la striscia -1..1, metri lungo la striscia
varying vec3 w;
void vertex() {
	float lungo = length(MODEL_MATRIX[2].xyz);
	float a = mix(INSTANCE_CUSTOM.z, INSTANCE_CUSTOM.w, UV.y);
	k = int(INSTANCE_CUSTOM.y);
	q = vec2(UV.x * 2.0 - 1.0, fract(INSTANCE_CUSTOM.y) + UV.y * lungo);
	float x = VERTEX.x;
	VERTEX.x = x * cos(a);
	VERTEX.z += x * sin(a) / max(lungo, 0.01); // il bordo segue l'asse delle ruote: i pezzi combaciano anche in curva
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float d = distance(w, CAMERA_POSITION_WORLD);
	VERTEX.y += 0.03 + d * 0.0032; // da lontano serve piu' distacco, o la strada la copre a tratti
	int eta = (testa - INSTANCE_ID + quanti) % quanti;
	forza = COLOR.a * smoothstep(vita, vita * 0.6, ora - INSTANCE_CUSTOM.x) * (1.0 - smoothstep(0.85, 0.99, float(eta) / float(quanti)));
	forza *= smoothstep(130.0, 70.0, d);
	if (forza < 0.01) VERTEX = vec3(0.0); // finito: non costa piu' nulla
}
void fragment() {
	float g = texture(tex, w.xz * 0.9).r;
	float bordo = abs(q.x);
	float tacche = smoothstep(0.30, 0.42, abs(fract(q.y * 4.0 + bordo * 0.45) - 0.5)); // battistrada a spina di pesce
	vec3 c = COLOR.rgb;
	float a; float piega = 0.0;
	if (k == 0) { // gomma: due bande piu' scure ai lati, rotta dalla grana dell'asfalto
		c = vec3(0.012, 0.011, 0.014);
		a = smoothstep(1.0, 0.8, bordo) * (0.55 + 0.35 * smoothstep(0.2, 0.65, bordo)) * (0.78 + 0.4 * smoothstep(0.3, 0.7, g)) * (0.86 + 0.14 * tacche);
	} else if (k == 3) { // ghiaccio: graffi chiari e sottili
		c = vec3(0.92, 0.97, 1.0);
		a = smoothstep(1.0, 0.7, bordo) * smoothstep(0.55, 0.95, abs(sin(q.x * 9.0 + g * 3.0))) * 0.55;
	} else { // solco: fondo pressato e in ombra, sponde rialzate e chiare
		float fondo = smoothstep(0.72, 0.5, bordo + (g - 0.5) * 0.3);
		float sponda = smoothstep(0.55, 0.78, bordo) * smoothstep(1.0, 0.86, bordo);
		c = mix(c * 1.12, c * (k == 2 ? vec3(0.60, 0.72, 0.88) : vec3(0.26, 0.23, 0.22)) * (0.75 + 0.4 * tacche), fondo);
		a = max(fondo * (0.72 + 0.2 * tacche), sponda * 0.7);
		piega = sign(q.x) * (sponda * 0.8 - fondo * smoothstep(0.2, 0.6, bordo) * 0.7);
	}
	ALBEDO = c;
	ALPHA = clamp(a * forza, 0.0, 0.92);
	ROUGHNESS = k == 0 ? 0.6 : 0.95;
	SPECULAR = 0.2;
	NORMAL = normalize(NORMAL + normalize(cross(NORMAL, vec3(0.0, 0.0, 1.0)) + vec3(0.001)) * piega);
}
"""

var _n := 0
var _i := -1
var _mat: ShaderMaterial
var _open := {} ## kart -> tratto ancora in corso

func _ready() -> void:
	_n = COUNT[clampi(int(Settings.v.quality), 0, 2)]
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = _strips()
	multimesh.instance_count = _n
	multimesh.visible_instance_count = 0
	_mat = Shaders.make(CODE, Color(0, 0, 0, 0.3))
	_mat.set_shader_parameter("quanti", _n)
	_mat.set_shader_parameter("vita", LIFE)
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-3000, -300, -3000), Vector3(6000, 900, 6000))

## Le due strisce di un pezzo lungo un metro. UV.x attraversa la striscia, UV.y va dall'inizio alla fine.
static func _strips() -> ArrayMesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for x: float in [-0.66, 0.66]:
		for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			s.set_normal(Vector3.UP)
			s.set_uv(c)
			s.add_vertex(Vector3(x + (c.x - 0.5) * 0.34, 0, c.y))
	return s.commit()

## Che segno lascia adesso e quanto forte; vuoto = nessuno.
static func mark(v: KartView) -> Array:
	var k := v.sim
	if not v.near or v.hop > 0.0 or not k.grounded or k.lost() or k.rocket > 0.0 or k.speed < 2.0:
		return []
	var push := 1.0 if k.drift_dir != 0 or k.spin > 0.0 else maxf(v.brake, absf(k.drift_amt))
	match v.surface():
		"asfalto": return [GOMMA, push * 0.9] if push > 0.25 else []
		"ghiaccio": return [GRAFFIO, 0.35 + 0.65 * push]
		"neve": return [NEVE, 0.6 + 0.4 * push]
		"acqua", "spuntoni": return []
	return [NEVE if k.track.data.look.scenario == "pini" else SOLCO, 0.5 + 0.5 * push]

## Una volta per passo di gara.
func step(views: Array[KartView], now: float) -> void:
	for v in views:
		_follow(v, now)
	_mat.set_shader_parameter("ora", now)
	_mat.set_shader_parameter("testa", maxi(_i, 0))

func _follow(v: KartView, now: float) -> void:
	var k := v.sim
	var m := mark(v)
	if m.is_empty():
		_open.erase(k)
		return
	var at := k.pos - KartSim.dir(k.yaw) * AXLE
	var o: Dictionary = _open.get(k, {})
	if o.is_empty() or o.kind != m[0] or o.at.distance_to(at) > 6.0: # comincia, cambia fondo, oppure e' stato spostato
		o = _begin(v, at, k.yaw, m, 0.0, now)
	var d: Vector3 = at - o.at
	var far := d.length()
	if far < 0.15:
		return
	var z := d / far
	var x := Vector3.UP.cross(z).normalized()
	multimesh.set_instance_transform(o.i, Transform3D(Basis(x, z.cross(x), d), o.at))
	multimesh.set_instance_custom_data(o.i, Color(o.t, float(o.kind) + o.phase, _skew(x, o.yaw), _skew(x, k.yaw)))
	if far >= LONG or (far > 0.5 and absf(wrapf(k.yaw - o.yaw, -PI, PI)) > 0.07) or absf(o.force - m[1]) > 0.2:
		_begin(v, at, k.yaw, m, fposmod(o.phase + far, 0.99), now)

## Angolo fra il pezzo e l'asse delle ruote. L'asse non ha verso: conta solo la sua inclinazione.
static func _skew(x: Vector3, yaw: float) -> float:
	var axle := Vector3.UP.cross(KartSim.dir(yaw))
	var z := x.cross(Vector3.UP)
	var a := atan2(axle.dot(z), axle.dot(x))
	return clampf(wrapf(a, -PI / 2, PI / 2), -1.3, 1.3)

func _begin(v: KartView, at: Vector3, yaw: float, m: Array, phase: float, now: float) -> Dictionary:
	_i = (_i + 1) % _n
	multimesh.visible_instance_count = maxi(multimesh.visible_instance_count, _i + 1)
	multimesh.set_instance_transform(_i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), at))
	var c := v.dust().srgb_to_linear()
	multimesh.set_instance_color(_i, Color(c.r, c.g, c.b, m[1]))
	multimesh.set_instance_custom_data(_i, Color(now, float(m[0]) + phase, 0, 0))
	var o := {"i": _i, "at": at, "yaw": yaw, "kind": m[0], "force": m[1], "phase": phase, "t": now}
	_open[v.sim] = o
	return o

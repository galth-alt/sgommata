class_name Raggi
## Luce che si vede nell'aria. Due pezzi leggeri: lame di luce fra gli alberi (qualita' media e alta) e raggi che partono dal sole e si spezzano dietro le sagome (solo alta, solo quando il sole e' davanti).

## scenario -> [lame ogni 100 metri di pista, forza delle lame, forza dei raggi dal sole]
const LOOKS := {
	"palazzi": [2.6, 0.085, 0.50], "scogli": [1.6, 0.05, 0.36], "alberi": [5.0, 0.085, 0.30], "pini": [2.4, 0.05, 0.34], "rocce": [2.2, 0.09, 0.46], "porto": [1.2, 0.045, 0.32],
	"canyon": [1.8, 0.06, 0.42], "fabbrica": [3.4, 0.075, 0.24], "rovine": [5.0, 0.085, 0.42], "ardenne": [3.6, 0.06, 0.34], "shanghai": [2.2, 0.055, 0.38],
}

const LAME := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform vec3 sole;
uniform vec3 luce : source_color;
uniform float forza = 0.08;
varying vec2 q;
varying float vivo;
void vertex() {
	vec3 base = MODEL_MATRIX[3].xyz;
	float largo = length(MODEL_MATRIX[0].xyz); float lungo = length(MODEL_MATRIX[1].xyz);
	vec3 centro = base + sole * lungo * 0.5;
	vec3 vista = CAMERA_POSITION_WORLD - centro;
	vec3 lato = normalize(cross(sole, vista)); // la lama gira attorno al raggio per guardare sempre chi corre
	float d = length(vista);
	vivo = smoothstep(9.0, 26.0, d) * smoothstep(150.0, 90.0, d);
	vivo *= 0.72 + 0.28 * sin(TIME * 0.5 + base.x * 0.3 + base.z * 0.2);
	vivo *= 1.0 - 0.75 * abs(dot(normalize(vista), sole));
	q = vec2(VERTEX.x * 2.0, UV.y);
	float apre = mix(1.35, 0.7, VERTEX.y + 0.5); // piu' larga verso terra
	vec3 p = base + sole * lungo * (VERTEX.y + 0.5) + lato * VERTEX.x * largo * apre;
	if (vivo < 0.01) p = base;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(p, 1.0)).xyz;
}
void fragment() {
	float bordo = 1.0 - abs(q.x);
	float a = smoothstep(0.0, 0.8, bordo) * (0.75 + 0.25 * sin(q.x * 9.0)) * smoothstep(0.0, 0.35, q.y) * smoothstep(1.0, 0.72, q.y);
	ALBEDO = luce;
	ALPHA = a * vivo * forza;
}
"""

const DAL_SOLE := """
shader_type spatial;
render_mode unshaded, blend_add, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D profondita : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 sole;
uniform vec3 luce : source_color;
uniform float forza = 0.3;
varying flat vec3 s; // dove sta il sole sullo schermo e quanto e' di fronte
void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
	vec4 v = VIEW_MATRIX * vec4(sole, 0.0);
	vec4 c = PROJECTION_MATRIX * v;
	s = vec3(c.xy / max(c.w, 0.001) * 0.5 + 0.5, smoothstep(0.35, 0.75, -v.z));
}
void fragment() {
	vec2 via = s.xy - SCREEN_UV;
	vec2 largo = vec2(VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, 1.0);
	float d = length(via * largo);
	float vicino = exp(-d * 1.9);
	float a = 0.0;
	if (vicino * s.z > 0.03) {
		float grana = fract(52.9829 * fract(dot(FRAGCOORD.xy, vec2(0.06711, 0.00584))));
		for (int i = 0; i < 9; i++) { // nove letture verso il sole: dove si vede il cielo passa luce
			vec2 u = SCREEN_UV + via * (float(i) + grana) / 9.0;
			vec2 dentro = step(vec2(0.0), u) * step(u, vec2(1.0));
			a += dentro.x * dentro.y > 0.5 ? step(textureLod(profondita, u, 0.0).r, 0.000001) : 0.55;
		}
		a /= 9.0;
		a = a * a;
	}
	ALBEDO = luce;
	ALPHA = a * vicino * s.z * forza;
}
"""

static func build(land: Landscape, sun: Vector3, look: Dictionary, quality: int) -> Node3D:
	var root := Node3D.new()
	root.name = "Raggi"
	if quality == 0 or not LOOKS.has(look.scenario):
		return root
	var l: Array = LOOKS[look.scenario]
	var t := land.track
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(t.data.id)) + 77
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = QuadMesh.new()
	mm.instance_count = int(t.length / 100.0 * float(l[0]) * (1.0 if quality == 2 else 0.6))
	for i in mm.instance_count:
		var k := t.main.wrap_i(int((i + rng.randf()) / mm.instance_count * t.main.n))
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		var p := t.main.pts[k] + t.main.right[k] * side * (t.main.limit + rng.randf_range(4.0, 22.0))
		p.y = land.relief.height_at(Vector2(p.x, p.z)) - 0.5
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(rng.randf_range(1.8, 6.0), rng.randf_range(16.0, 30.0), 1.0)), p))
	var beams := MultiMeshInstance3D.new()
	beams.multimesh = mm
	beams.material_override = _mat(LAME, sun, look, float(l[1]) * 3.0)
	beams.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beams.custom_aabb = AABB(Vector3(-4000, -200, -4000), Vector3(8000, 800, 8000))
	root.add_child(beams)
	if quality == 2:
		var quad := QuadMesh.new()
		quad.size = Vector2(2, 2)
		var full := MeshInstance3D.new()
		full.mesh = quad
		full.material_override = _mat(DAL_SOLE, sun, look, float(l[2]))
		full.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		full.custom_aabb = AABB(Vector3(-4000, -200, -4000), Vector3(8000, 800, 8000))
		full.set_script(preload("res://art/raggi_sole.gd"))
		full.set_meta("sole", sun)
		root.add_child(full)
	return root

static func _mat(code: String, sun: Vector3, look: Dictionary, strength: float) -> ShaderMaterial:
	var m := Shaders.make(code, Color(1, 1, 1, 0.05), false)
	m.set_shader_parameter("sole", sun)
	m.set_shader_parameter("luce", Color(look.luce))
	m.set_shader_parameter("forza", strength)
	return m

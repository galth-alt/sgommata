class_name LandscapeGround
extends RefCounted
## Shader del mare. Il terreno sta in Materia.

const WATER := "shader_type spatial;\nrender_mode cull_disabled;\n" + Materia.SKY + """
uniform sampler2D tex : repeat_enable, filter_linear_mipmap;
varying vec3 w;
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
vec2 onda(vec2 p, vec2 d, float l, float v, float q) { return d * cos(dot(p, d) * l + TIME * v + q) ; }
void fragment() {
	vec2 p = w.xz;
	float far = distance(w, CAMERA_POSITION_WORLD);
	float a = texture(tex, p * 0.019 + vec2(TIME * 0.010, -TIME * 0.006)).r;
	float b = texture(tex, p * 0.061 - vec2(TIME * 0.013, TIME * 0.009)).r;
	vec2 g = onda(p, vec2(0.94, 0.34), 0.42, 0.9, a * 6.0) + onda(p, vec2(-0.38, 0.92), 0.65, 1.2, b * 5.0) * 0.8;
	g += (onda(p, vec2(0.6, -0.8), 1.7, 2.1, b * 7.0) + onda(p, vec2(0.98, 0.17), 2.6, 2.6, a * 8.0)) * 0.45 * smoothstep(90.0, 20.0, far);
	vec3 n = normalize(vec3(g.x * 0.075 + (b - 0.5) * 0.2, 1.0, g.y * 0.075 + (a - 0.5) * 0.2));
	n = normalize(mix(n, vec3(0.0, 1.0, 0.0), smoothstep(60.0, 500.0, far) * 0.75)); // lontano le onde sono piu' piccole di un pixel
	vec3 v = normalize(CAMERA_POSITION_WORLD - w);
	float f = 0.03 + 0.97 * pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 5.0);
	vec3 acqua = mix(vec3(0.010, 0.13, 0.22), vec3(0.03, 0.40, 0.46), smoothstep(0.3, 0.72, a * 0.6 + b * 0.4));
	acqua += vec3(0.02, 0.16, 0.15) * max(g.x + g.y, 0.0) * 0.25; // luce che passa nella cresta
	float schiuma = smoothstep(0.66, 0.74, b + (g.x + g.y) * 0.05) * smoothstep(0.42, 0.6, a) * smoothstep(260.0, 60.0, far);
	ALBEDO = mix(acqua * (1.0 - f), vec3(0.85, 0.93, 0.95), schiuma * 0.7);
	EMISSION = riflesso(reflect(-v, n)) * f * 0.75 * (1.0 - schiuma);
	ROUGHNESS = mix(0.16, 0.8, schiuma);
	SPECULAR = 0.6;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}
"""
static func water() -> ShaderMaterial:
	return Materia.make(WATER, Color("318eaf"))

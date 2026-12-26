class_name LandscapeGround
extends RefCounted
## Shader di terreno e mare per i paesaggi.

const TERRAIN := """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D tex : repeat_enable, filter_linear_mipmap;
uniform vec3 tint : source_color = vec3(0.5);
uniform bool vertex_tint = false;
varying vec3 world_pos;
void vertex() { world_pos = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz; }
void fragment() {
	vec3 base = vertex_tint ? pow(COLOR.rgb, vec3(2.2)) : tint;
	float large = texture(tex,world_pos.xz*0.012).r;
	float small = texture(tex,world_pos.xz*0.115).r;
	float f = smoothstep(0.32,0.68,large);
	ALBEDO = base * (0.76 + f*0.42 + small*0.14);
	ROUGHNESS = 0.96;
}
"""
const WATER := """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D tex : repeat_enable, filter_linear_mipmap;
varying vec3 world_pos;
void vertex() { world_pos = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz; }
void fragment() {
	vec2 p = world_pos.xz;
	float n = texture(tex,p*0.021+vec2(TIME*0.011,-TIME*0.006)).r;
	float a = sin(p.x*0.39+p.y*0.13+TIME*0.85+n*5.2);
	float b = sin(p.x*0.18-p.y*0.51-TIME*0.65+n*4.1);
	float shine = smoothstep(0.69,0.96,(a+b)*0.5);
	vec3 water = mix(vec3(0.028,0.24,0.35),vec3(0.09,0.46,0.55),n);
	ALBEDO = water + vec3(0.24,0.30,0.31)*shine;
	ROUGHNESS = 0.48;
}
"""
static func terrain(c: Color, vertex_tint := false) -> ShaderMaterial:
	var mat := Shaders.make(TERRAIN, c)
	mat.set_shader_parameter("tint", c)
	mat.set_shader_parameter("vertex_tint", vertex_tint)
	return mat
static func water() -> ShaderMaterial:
	return Shaders.make(WATER, Color("318eaf"))

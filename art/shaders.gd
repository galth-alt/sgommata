class_name Shaders
## Materiali con shader. La trama di rumore e una sola, generata all'avvio e condivisa.

static var _noise: ImageTexture
static var _cache := {}

const LAVA := """
shader_type spatial;
render_mode unshaded;
uniform sampler2D tex : repeat_enable, filter_linear_mipmap;
varying vec3 w;
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 u = w.xz * 0.012;
	float a = texture(tex, u + vec2(TIME * 0.006, TIME * 0.004)).r;
	float b = texture(tex, u * 2.3 - vec2(TIME * 0.009, -TIME * 0.005) + a * 0.25).r;
	float crust = smoothstep(0.42, 0.60, a * 0.6 + b * 0.5);
	float vein = 1.0 - smoothstep(0.0, 0.09, abs(a - b * 0.9 - 0.04));
	float pulse = 0.85 + 0.15 * sin(TIME * 1.3 + a * 12.0);
	vec3 hot = mix(vec3(1.0, 0.16, 0.01), vec3(1.0, 0.62, 0.08), smoothstep(0.35, 0.0, crust)) * 1.7 * pulse;
	ALBEDO = mix(hot, vec3(0.075, 0.018, 0.016), crust * (1.0 - vein * 0.9)) + vec3(0.9, 0.22, 0.02) * vein * 0.55 * pulse;
}
"""

const ROAD := """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float cracks = 0.0;
varying vec3 w;
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	float g = texture(tex, w.xz * 0.21).r;
	float l = texture(tex, w.xz * 0.027).r;
	c *= 0.72 + 0.3 * g + 0.3 * l;
	ALBEDO = c;
	ROUGHNESS = 0.92;
	float k = texture(tex, w.xz * 0.055 + 0.37).r;
	float line = 1.0 - smoothstep(0.004, 0.022, abs(k - 0.5));
	EMISSION = vec3(1.0, 0.23, 0.02) * line * cracks * smoothstep(0.52, 0.62, l) * (1.1 + 0.4 * sin(TIME * 2.0 + w.x * 0.1));
}
"""

static func noise() -> ImageTexture:
	if _noise == null:
		var f := FastNoiseLite.new()
		f.seed = 11
		f.frequency = 0.018
		f.fractal_octaves = 4
		var img := f.get_seamless_image(256, 256)
		img.generate_mipmaps()
		_noise = ImageTexture.create_from_image(img)
	return _noise

static func make(code: String, preview: Color, lit := true) -> ShaderMaterial:
	if not _cache.has(code):
		var s := Shader.new()
		s.code = code
		_cache[code] = s
	var m := ShaderMaterial.new()
	m.shader = _cache[code]
	m.set_shader_parameter("tex", noise())
	m.set_meta("preview", preview)
	m.set_meta("lit", lit)
	return m

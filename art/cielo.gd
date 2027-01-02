class_name Cielo
extends Node
## Cielo con sole, stelle e nuvole a volume. Il volume si attraversa a passi (raymarching) in un'immagine piccola, rifatta solo ogni tanto: il cielo poi la legge e basta.

const NUVOLE := """
shader_type canvas_item;
render_mode unshaded, blend_disabled;
uniform sampler2D tex : repeat_enable, filter_linear;
uniform vec3 sole;
uniform vec3 chiaro : source_color;
uniform vec3 scuro : source_color;
uniform float copertura = 0.5;
uniform float tempo = 0.0;
uniform int passi = 16;
const float BASSO = 1.0;
const float SPESSO = 0.62;
float densita(vec3 p) {
	float h = (p.y - BASSO) / SPESSO;
	vec2 q = p.xz + vec2(tempo * 0.010, tempo * 0.004);
	float a = texture(tex, q * 0.062).r; // dove stanno
	float b = texture(tex, q * 0.21 + vec2(p.y * 0.11, -tempo * 0.0011)).r; // batuffoli
	float c = texture(tex, q * 0.71 - vec2(0.0, p.y * 0.4)).r; // bordo sfrangiato
	float forma = a * 0.62 + b * 0.38 + (c - 0.5) * 0.11;
	float profilo = smoothstep(0.0, 0.10, h) * (1.0 - smoothstep(0.30, 1.0, h)); // base piatta, cima a cupola
	return clamp((forma - (1.0 - copertura) - (1.0 - profilo) * 0.24) * 9.0, 0.0, 1.0);
}
void fragment() {
	float az = UV.x * TAU; float y = (1.0 - UV.y) * (1.0 - UV.y);
	float r = sqrt(max(1.0 - y * y, 0.0));
	vec3 d = vec3(cos(az) * r, y + 0.045, sin(az) * r); // l'orizzonte e' un po' alzato: la terra e' tonda
	float t0 = BASSO / d.y; float t1 = (BASSO + SPESSO) / d.y;
	t1 = min(t1, t0 + 5.0);
	float dt = (t1 - t0) / float(passi);
	float grana = fract(sin(dot(floor(FRAGCOORD.xy), vec2(12.99, 78.23))) * 43758.5) * 0.6 + 0.2;
	float t = t0 + dt * grana; float passa = 1.0; float luce = 0.0; float somma = 0.0;
	for (int i = 0; i < passi; i++) {
		vec3 p = d * t;
		float q = densita(p);
		if (q > 0.01) {
			float ombra = densita(p + sole * 0.16) + densita(p + sole * 0.38) * 0.7; // quanta nuvola c'e' verso il sole
			float quota = clamp((p.y - BASSO) / SPESSO, 0.0, 1.0);
			float l = exp(-ombra * 1.25) * 0.72 + quota * 0.55;
			float a = 1.0 - exp(-q * min(dt, 0.4) * 9.0);
			luce += l * a * passa; somma += a * passa;
			passa *= 1.0 - a;
			if (passa < 0.03) break;
		}
		t += dt;
	}
	float l = clamp(luce / max(somma, 0.001), 0.0, 1.0);
	float argento = pow(max(dot(normalize(d), sole), 0.0), 9.0) * passa; // orlo acceso contro sole
	vec3 c = mix(scuro, chiaro, smoothstep(0.05, 0.95, l)) + chiaro * argento * 0.35;
	COLOR = vec4(clamp(c, 0.0, 1.0), (1.0 - passa) * smoothstep(0.004, 0.06, y));
}
"""

const SKY := """
shader_type sky;
uniform sampler2D nuvole : repeat_enable, filter_linear;
uniform vec3 cielo : source_color;
uniform vec3 orizzonte : source_color;
uniform vec3 terra : source_color;
uniform vec3 sole;
uniform vec3 luce : source_color;
uniform float notte = 0.0;
uniform float disco = 1.0;
uniform float grande = 0.0; // sole enorme e basso, da tramonto
uniform vec3 luna = vec3(0.0); // zero = niente luna
void sky() {
	float y = EYEDIR.y;
	vec3 c = mix(orizzonte, cielo, pow(smoothstep(0.0, 0.75, y), 0.62));
	c = mix(c, terra, smoothstep(0.0, -0.25, y));
	float s = max(dot(EYEDIR, sole), 0.0);
	c += luce * (pow(s, 7.0) * 0.16 + pow(s, 60.0) * 0.30) * disco;
	if (notte > 0.0 && y > 0.0) {
		vec3 g = floor(EYEDIR * 95.0);
		float h = fract(sin(dot(g, vec3(17.1, 43.7, 9.3))) * 9731.7);
		float p = smoothstep(0.42, 0.0, length(fract(EYEDIR * 95.0) - 0.5));
		c += vec3(0.9, 0.95, 1.0) * p * smoothstep(0.985, 1.0, h) * notte * smoothstep(0.05, 0.4, y) * 1.4;
	}
	if (dot(luna, luna) > 0.1) { // luna grande e bassa, con le sue macchie
		float m = dot(EYEDIR, luna);
		vec3 a = normalize(cross(luna, vec3(0.0, 1.0, 0.0))); vec3 b = cross(a, luna);
		vec2 q = vec2(dot(EYEDIR, a), dot(EYEDIR, b)) / 0.105;
		float macchie = smoothstep(0.34, 0.26, length(q - vec2(-0.3, 0.25))) + smoothstep(0.24, 0.17, length(q - vec2(0.35, -0.2))) + smoothstep(0.16, 0.1, length(q - vec2(0.15, 0.5)));
		c += vec3(0.45, 0.5, 0.9) * (pow(max(m, 0.0), 40.0) * 0.35 + pow(max(m, 0.0), 220.0) * 0.5);
		c = mix(c, vec3(1.0, 0.95, 0.78) * (1.12 - 0.2 * macchie) * (1.0 - 0.25 * smoothstep(0.5, 1.0, length(q - vec2(0.25, -0.1)))), m > 0.0 ? smoothstep(1.0, 0.97, length(q)) : 0.0);
	}
	float tondo = smoothstep(0.99935, 0.99965, s) * disco;
	c += luce * tondo * 3.0;
	if (grande > 0.0) {
		c += luce * pow(s, 24.0) * 0.35;
		c = mix(c, mix(vec3(1.0, 0.36, 0.22), vec3(1.0, 0.86, 0.42), smoothstep(sole.y - 0.1, sole.y + 0.1, y)) * 1.25, smoothstep(0.9946, 0.9950, s));
	}
	if (y > 0.0) {
		vec4 n = texture(nuvole, vec2(atan(EYEDIR.z, EYEDIR.x) / TAU, 1.0 - sqrt(y)));
		c = mix(c, n.rgb * n.rgb * 1.05, n.a * mix(0.45, 0.96, smoothstep(0.02, 0.3, y))); // lontano si perdono nella foschia
	}
	COLOR = c;
}
"""

## scenario -> [quanto e' coperto, colore in luce, colore in ombra, stelle]
const LOOKS := {
	"palazzi": [0.44, "ffc48a", "b0507e", 0.0], "scogli": [0.50, "ffffff", "9fc4e4", 0.0], "alberi": [0.36, "9a8fe0", "2b2468", 1.0], "pini": [0.30, "a8b4ff", "3a4690", 0.9],
	"rocce": [0.50, "ff6a2a", "2a1018", 0.0], "porto": [0.44, "ffffff", "a8cbe8", 0.0], "canyon": [0.38, "fff4da", "e09a86", 0.0], "fabbrica": [0.42, "8a4fc0", "241a52", 0.8],
	"rovine": [0.52, "fdfbe6", "93bcab", 0.0], "ardenne": [0.43, "ffffff", "8aa6d0", 0.0], "shanghai": [0.41, "fff6ea", "bfa9b4", 0.0],
}

var _view: SubViewport
var _mat: ShaderMaterial
var _every := 6 ## fotogrammi fra un aggiornamento e l'altro
var _n := 0
var _time := 0.0

func build(look: Dictionary, sun: Vector3, quality: int) -> Sky:
	var l: Array = LOOKS.get(look.scenario, LOOKS.scogli)
	_every = [0, 10, 6][quality]
	_view = SubViewport.new()
	_view.size = [Vector2i(384, 128), Vector2i(640, 192), Vector2i(896, 256)][quality]
	_view.disable_3d = true
	_view.transparent_bg = true
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	_mat = ShaderMaterial.new()
	_mat.shader = Shader.new()
	_mat.shader.code = NUVOLE
	_mat.set_shader_parameter("tex", Shaders.noise())
	_mat.set_shader_parameter("sole", sun)
	_mat.set_shader_parameter("copertura", l[0])
	_mat.set_shader_parameter("chiaro", Color(l[1]))
	_mat.set_shader_parameter("scuro", Color(l[2]))
	_mat.set_shader_parameter("passi", [10, 14, 20][quality])
	var r := ColorRect.new()
	r.size = _view.size
	r.material = _mat
	_view.add_child(r)
	add_child(_view)
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = SKY
	m.set_shader_parameter("nuvole", _view.get_texture())
	m.set_shader_parameter("cielo", Color(look.cielo))
	m.set_shader_parameter("orizzonte", Color(look.orizzonte))
	m.set_shader_parameter("terra", Color(look.orizzonte).lerp(Color(look.suolo), 0.35))
	m.set_shader_parameter("sole", sun)
	m.set_shader_parameter("luce", Color(look.luce))
	m.set_shader_parameter("notte", l[3])
	m.set_shader_parameter("disco", 0.35 if float(l[3]) > 0.0 else 1.0)
	m.set_shader_parameter("grande", 1.0 if look.scenario == "palazzi" else 0.0)
	if look.scenario == "alberi": # dalla parte della luce, ma bassa abbastanza da vederla correndo
		m.set_shader_parameter("luna", (Vector3(sun.x, 0, sun.z).normalized() + Vector3(0, 0.27, 0)).normalized())
		m.set_shader_parameter("disco", 0.0)
	var s := Sky.new()
	s.sky_material = m
	s.radiance_size = Sky.RADIANCE_SIZE_32 # nessuno lo riflette: i riflessi li fa Materia
	return s

func _process(dt: float) -> void:
	if _every == 0: # qualita' bassa: nuvole ferme, disegnate una volta sola
		return
	_time += dt
	_n += 1
	if _n % _every == 0:
		_mat.set_shader_parameter("tempo", _time)
		_view.render_target_update_mode = SubViewport.UPDATE_ONCE

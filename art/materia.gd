class_name Materia
## Di che cosa e' fatta una superficie. Ogni vertice porta un codice nell'alfa del colore: cosi' un solo shader (e una sola chiamata) veste roccia, foglie, legno e intonaco.
## Le trame (tools/make_trame.gd) si proiettano dalle coordinate del mondo sull'asse piu' adatto: niente UV da stendere e niente stiramenti.

enum { ASFALTO, TERRA, SABBIA, ERBA, ROCCIA, NEVE, FOGLIE, LEGNO }
const VERNICE := 20 ## carrozzeria: lucida, con lo smalto che riflette il cielo di taglio
const METALLO := 21
const GOMMA := 22
const VETRO := 23

## scenario -> [fondo, chiazze, colore delle chiazze]
const GROUND := {
	"palazzi": [TERRA, ERBA, "8f8248"], "scogli": [ERBA, SABBIA, "d9c58c"], "alberi": [ERBA, TERRA, "33291f"], "pini": [NEVE, NEVE, "cfe0ec"],
	"rocce": [ROCCIA, TERRA, "2b1c22"], "canyon": [SABBIA, TERRA, "a9532c"], "fabbrica": [ASFALTO, TERRA, "4b4654"], "rovine": [ERBA, TERRA, "85704a"],
	"porto": [ASFALTO, ASFALTO, "cfc8b8"], "ardenne": [ERBA, TERRA, "6f6242"], "shanghai": [ERBA, ERBA, "a7b16a"], "aurora": [ROCCIA, ROCCIA, "12304a"],
}
const ROADS := {"asfalto": ASFALTO, "terra": TERRA, "neve": NEVE, "taglio": TERRA}

## Cielo riflesso: tre colori della pista e una fascia chiara. Costa quasi nulla e non richiede immagini dell'ambiente.
const SKY := """
uniform vec3 cielo : source_color = vec3(0.45, 0.62, 0.85);
uniform vec3 orizzonte : source_color = vec3(0.86, 0.90, 0.95);
uniform vec3 suolo : source_color = vec3(0.30, 0.28, 0.30);
uniform vec3 sole = vec3(0.35, 0.80, 0.48); // verso da cui arriva la luce
uniform vec3 luce : source_color = vec3(1.0, 0.96, 0.88);
vec3 riflesso(vec3 r) {
	vec3 c = mix(suolo * 0.6, orizzonte, smoothstep(-0.22, 0.04, r.y));
	c = mix(c, cielo, smoothstep(0.06, 0.62, r.y));
	return c + (orizzonte * 0.6 + 0.12) * smoothstep(0.50, 0.60, r.y) * (1.0 - smoothstep(0.78, 0.90, r.y));
}
"""

const COMMON := """
uniform sampler2DArray trame : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D tex : repeat_enable, filter_linear_mipmap;
varying vec3 w;
varying vec3 wn;
""" + SKY + """
const float METRI[8] = {3.6, 5.0, 7.0, 3.2, 8.0, 9.0, 2.6, 2.2};
const float RILIEVO[8] = {0.55, 0.9, 0.8, 0.8, 1.0, 0.7, 0.9, 0.9};
// Una lettura sola, sull'asse che guarda la faccia. Le derivate si prendono prima di scegliere: niente righe dove l'asse cambia.
vec4 trama(int k, float scala, float forza, inout vec3 n) {
	vec3 dx = dFdx(w); vec3 dy = dFdy(w); vec3 a = abs(n);
	float f = scala / METRI[k];
	vec4 t; vec3 u; vec3 v;
	if (a.y > max(a.x, a.z) * 0.75) { t = textureGrad(trame, vec3(w.xz * f, float(k)), dx.xz * f, dy.xz * f); u = vec3(1.0, 0.0, 0.0); v = vec3(0.0, 0.0, 1.0); }
	else if (a.x > a.z) { t = textureGrad(trame, vec3(w.z * f, -w.y * f, float(k)), vec2(dx.z, -dx.y) * f, vec2(dy.z, -dy.y) * f); u = vec3(0.0, 0.0, 1.0); v = vec3(0.0, -1.0, 0.0); }
	else { t = textureGrad(trame, vec3(w.x * f, -w.y * f, float(k)), vec2(dx.x, -dx.y) * f, vec2(dy.x, -dy.y) * f); u = vec3(1.0, 0.0, 0.0); v = vec3(0.0, -1.0, 0.0); }
	vec2 r = (t.xy * 2.0 - 1.0) * RILIEVO[k] * forza;
	n = normalize(n + u * r.x + v * r.y);
	return t;
}
// Luci calde e ombre fredde: il chiaroscuro della trama non sporca il colore.
// Volume che non dipende dalle ombre, che si fermano a poche decine di metri: lato al sole caldo e chiaro, lato opposto e sotto freddi e scuri.
vec3 scolpito(vec3 c, vec3 n) {
	float s = smoothstep(-0.65, 0.85, dot(n, sole));
	return c * mix(vec3(0.50, 0.57, 0.80), vec3(1.26, 1.20, 1.08), s) * mix(0.74, 1.06, smoothstep(-0.8, 0.7, n.y));
}
vec3 tinta(vec3 c, float l) { return c * mix(vec3(0.42, 0.46, 0.56), vec3(1.62, 1.56, 1.40), l); }
"""

## Paesaggio: alberi, rocce, case, ponti.
const SCENE := "shader_type spatial;\n" + COMMON + """
varying flat int k;
void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	k = int(COLOR.a * 255.0 + 0.5);
}
void fragment() {
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	vec3 n = normalize(wn);
	vec3 e = vec3(0.0);
	float lucido = 0.95;
	if (k < 8) c = tinta(c, trama(k, 1.0, 1.0, n).b);
	else if (k < 24) {
		vec3 v = normalize(CAMERA_POSITION_WORLD - w);
		float f = pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 4.0);
		e = riflesso(reflect(-v, n)) * (k == 23 ? 0.16 + 0.62 * f : 0.10 + 0.45 * f);
		c *= k == 23 ? 0.55 : 0.85;
		lucido = 0.22;
	}
	else c *= 0.86 + 0.28 * trama(0, 0.6, 0.25, n).b; // intonaco, vernice, metallo: appena una grana
	vec3 guarda = normalize(CAMERA_POSITION_WORLD - w);
	vec3 g = normalize(wn);
	float filo = pow(1.0 - clamp(dot(g, guarda), 0.0, 1.0), 3.0) * smoothstep(-0.3, 0.7, dot(g, sole)); // orlo acceso dalla parte del sole: stacca la sagoma dallo sfondo
	ALBEDO = scolpito(c, g);
	EMISSION = e + luce * (c + 0.06) * filo * 0.75;
	ROUGHNESS = lucido;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}
"""

## Terreno: due materie a chiazze, roccia dove e' ripido.
const TERRAIN := "shader_type spatial;\nrender_mode cull_disabled;\n" + COMMON + """
uniform vec3 tint : source_color = vec3(0.5);
uniform vec3 tint_b : source_color = vec3(0.5);
uniform int fondo = 3;
uniform int chiazze = 1;
uniform bool vertex_tint = false;
varying flat int k;
void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = vec3(0.0, 1.0, 0.0);
	if (vertex_tint) wn = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	k = vertex_tint ? int(COLOR.a * 255.0 + 0.5) : 255;
}
void fragment() {
	vec3 base = vertex_tint ? pow(COLOR.rgb, vec3(2.2)) : tint;
	vec3 n = normalize(wn);
	float large = texture(tex, w.xz * 0.0045).r;
	float mid = texture(tex, w.xz * 0.031).r;
	float b = smoothstep(0.54, 0.60, large * 0.72 + mid * 0.28);
	bool own = k < 8;
	float ripido = own || fondo == 5 ? 0.0 : smoothstep(0.84, 0.74, n.y + (mid - 0.5) * 0.25);
	int layer = own ? k : (ripido > 0.5 ? 4 : (b > 0.5 ? chiazze : fondo));
	vec4 t = trama(layer, 1.0, 1.0, n);
	float wide = textureLod(trame, vec3(w.zx * 0.043, float(layer)), 2.0).b; // la stessa trama, larga: rompe la ripetizione
	vec3 c = own ? base : mix(base, tint_b, smoothstep(0.3, 0.7, b + (t.b - 0.5) * 0.5));
	c = mix(c, mix(vec3(dot(c, vec3(0.33))), c, 0.45) * vec3(1.05, 0.98, 0.9), ripido);
	ALBEDO = tinta(c, t.b) * (0.72 + 0.32 * wide + 0.26 * large);
	ROUGHNESS = mix(0.96, 0.3, t.a * (layer == 5 || layer == 2 ? 1.0 : 0.15)); // cristalli di neve e granelli che luccicano
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}
"""

## Strada, bordi, muretti e scarpate.
const ROAD := "shader_type spatial;\nrender_mode cull_disabled;\n" + COMMON + """
uniform float cracks = 0.0;
uniform vec3 vena : source_color = vec3(0.0); // colore delle correnti di luce nella strada
uniform float vivo = 0.0; // 0 = strada normale; oltre: riflessi del cielo e righe accese, e le correnti se vena non e' nera
uniform int fondo_strada = 0;
varying flat int k;
void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = NORMAL;
	k = int(COLOR.a * 255.0 + 0.5);
}
void fragment() {
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	vec3 n = normalize(wn);
	if (!FRONT_FACING) n = -n;
	float l = texture(tex, w.xz * 0.027).r;
	float lucido = 0.9;
	if (k < 8) {
		vec4 t = trama(k, 1.0, 1.0, n);
		c = tinta(c, t.b) * (0.8 + 0.4 * l);
		lucido = mix(0.96, k == 0 ? 0.55 : 0.32, t.a * (k == 1 ? 0.2 : 1.0));
	}
	else if (k != 24) c *= 0.72 + 0.5 * trama(0, 0.8, 0.35, n).b; // vernice e cemento, un po' consumati
	ALBEDO = c;
	ROUGHNESS = lucido;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	if (vivo > 0.0) {
		vec3 v = normalize(CAMERA_POSITION_WORLD - w);
		float f = pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 3.0);
		if (k == fondo_strada && n.y > 0.7) {
			float a = texture(tex, w.xz * 0.013 + vec2(TIME * 0.006, -TIME * 0.004)).r;
			float b = texture(tex, w.xz * 0.037 - vec2(TIME * 0.008, TIME * 0.005) + a * 0.25).r;
			float posto = smoothstep(0.43, 0.57, texture(tex, w.xz * 0.0061 + 0.3).r); // a tratti: fra uno e l'altro la strada riposa l'occhio
			float filo = smoothstep(0.014, 0.0, abs(a * 0.6 + b * 0.4 - 0.5)) * posto;
			float alone = smoothstep(0.10, 0.0, abs(a * 0.6 + b * 0.4 - 0.5)) * posto;
			EMISSION = (riflesso(reflect(-v, n)) * f * 0.42 + vena * (filo * 0.40 + alone * 0.10)) * vivo;
		}
		else if (k == 255) EMISSION = c * (n.y > 0.9 ? 0.55 : 0.12) * vivo; // righe e cima dei muretti
	}
	if (k == 24) { EMISSION = c * 1.5; ALBEDO = c * 0.2; }
	if (cracks > 0.0) {
		float q = texture(tex, w.xz * 0.055 + 0.37).r;
		float line = 1.0 - smoothstep(0.004, 0.022, abs(q - 0.5));
		EMISSION = vec3(1.0, 0.23, 0.02) * line * cracks * smoothstep(0.52, 0.62, l) * (1.1 + 0.4 * sin(TIME * 2.0 + w.x * 0.1));
	}
}
"""

## Kart, piloti, oggetti: luce a gradini morbidi da cartone, ma ogni parte risponde come la sua materia.
const KART := "shader_type spatial;\n" + SKY + """
varying flat int k;
void vertex() { k = int(COLOR.a * 255.0 + 0.5); }
void fragment() {
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	vec3 e = riflesso((INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz);
	if (k == 20) EMISSION = e * mix(c * 1.6, vec3(1.0), 0.25 + 0.5 * f) * (0.055 + 0.36 * f);
	else if (k == 21) { EMISSION = e * c * 0.75 + e * 0.3 * f; c *= 0.4; }
	else if (k == 22) EMISSION = e * (0.012 + 0.13 * f);
	else if (k == 23) { EMISSION = e * (0.2 + 0.7 * f); c *= 0.45; }
	else EMISSION = c * f * 0.35;
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
void light() {
	float nl = dot(NORMAL, LIGHT);
	DIFFUSE_LIGHT += (smoothstep(-0.06, 0.26, nl) * 0.72 + 0.28 * max(nl, 0.0)) * ATTENUATION * LIGHT_COLOR / PI;
	float h = max(dot(NORMAL, normalize(VIEW + LIGHT)), 0.0);
	float s = k == 20 ? pow(h, 190.0) * 1.5 + pow(h, 22.0) * 0.16 : (k == 21 ? pow(h, 60.0) * 1.2 : (k == 23 ? pow(h, 260.0) * 2.2 : (k == 22 ? pow(h, 14.0) * 0.07 : pow(h, 18.0) * 0.05)));
	SPECULAR_LIGHT += s * step(0.0, nl) * ATTENUATION * LIGHT_COLOR / PI;
}
"""

## Roccia fusa: crosta scura che si sposta e lascia vedere il fuoco. Il colore di partenza e' quello del modello.
const MAGMA := "shader_type spatial;\nrender_mode unshaded;\n" + """
uniform sampler2D tex : repeat_enable, filter_linear_mipmap;
varying vec3 w;
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	vec2 u = vec2(w.x + w.y * 0.35, w.z - w.y * 0.5) * 0.05;
	float a = texture(tex, u + vec2(TIME * 0.008, TIME * 0.018)).r;
	float b = texture(tex, u * 2.7 - vec2(TIME * 0.012, -TIME * 0.007) + a * 0.3).r;
	float crosta = smoothstep(0.50, 0.62, a * 0.6 + b * 0.45);
	float vena = 1.0 - smoothstep(0.0, 0.05, abs(a - b));
	float battito = 0.88 + 0.12 * sin(TIME * 1.4 + a * 14.0);
	vec3 fuoco = mix(c, vec3(1.0, 0.72, 0.18), smoothstep(0.5, 0.3, a * 0.6 + b * 0.45)) * 1.9 * battito;
	ALBEDO = mix(fuoco, vec3(0.07, 0.018, 0.014), crosta * 0.88 * (1.0 - vena * 0.8));
}
"""

static var env := {} ## colori riflessi della pista in corso; vuoto nel menu, che usa quelli dello shader
static var _mats: Array[ShaderMaterial] = [] ## i materiali condivisi, da aggiornare quando cambia la pista
static var _kart: ShaderMaterial
static var _tex: TextureLayered
static var _scene: ShaderMaterial

## Lo stesso colore, fatto di quella materia.
static func di(c: Color, m: int) -> Color:
	return Color(c.r, c.g, c.b, m / 255.0)

static func make(code: String, preview := Color.WHITE) -> ShaderMaterial:
	if _tex == null:
		_tex = load("res://art/trame/trame.png")
	var mat := Shaders.make(code, preview)
	mat.set_shader_parameter("trame", _tex)
	for id: String in env:
		mat.set_shader_parameter(id, env[id])
	return mat

static func scene() -> ShaderMaterial:
	if _scene == null:
		_scene = make(SCENE)
		_mats.append(_scene)
	return _scene

static func kart() -> ShaderMaterial:
	if _kart == null:
		_kart = make(KART)
		_mats.append(_kart)
	return _kart

static func sky(look: Dictionary) -> void:
	env = {"cielo": Color(look.cielo), "orizzonte": Color(look.orizzonte), "suolo": Color(look.suolo), "luce": Color(look.luce),
		"sole": Basis.from_euler(Vector3(deg_to_rad(look.sole[0]), deg_to_rad(look.sole[1]), 0)).z}
	for m in _mats:
		for id: String in env:
			m.set_shader_parameter(id, env[id])

static func terrain(c: Color, scenario: String, vertex_tint := false) -> ShaderMaterial:
	var g: Array = GROUND.get(scenario, GROUND.scogli)
	var mat := make(TERRAIN, c)
	mat.set_shader_parameter("tint", c)
	mat.set_shader_parameter("tint_b", Color(g[2]))
	mat.set_shader_parameter("fondo", g[0])
	mat.set_shader_parameter("chiazze", g[1])
	mat.set_shader_parameter("vertex_tint", vertex_tint)
	return mat

static func ground(scenario: String) -> int:
	return GROUND.get(scenario, GROUND.scogli)[0]

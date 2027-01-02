class_name Meraviglie
## Lo spettacolo di ogni mappa, uno per scenario, e le sagome all'orizzonte. Solo decorazione: si muove tutto nella scheda grafica, senza calcoli per fotogramma.
## Quello del Bosco sta in Lucciole, quello del Nastro in Aurora.

## Modelli che girano in tondo piegandosi lungo il percorso: z = avanti, x = verso fuori, y = su. Con "verticale" la ruota sta in piedi: un salto fuori dall'acqua.
## Con "lungo" seguono invece la strada, metro per metro (i punti stanno in una piccola immagine, "rotta"): cosi' si incontrano in gara.
## Nell'alfa del colore: 255 = superficie, 30 = si illumina da sola.
const GIRO := "shader_type spatial;\nrender_mode fog_disabled;\n" + """
uniform vec3 sole = vec3(0.35, 0.80, 0.48);
uniform vec3 luce : source_color = vec3(1.0);
uniform float raggio = 120.0;
uniform float passo = 0.05; // radianti al secondo
uniform float onda = 0.0;
uniform float fitta = 0.1;
uniform bool verticale = false;
uniform float lungo = 0.0; // metri di strada; passo diventa metri al secondo
uniform float avvio = 0.0;
uniform sampler2D rotta : filter_nearest, repeat_disable;
varying vec3 n;
varying flat int k;
vec3 dove(float m) {
	int tot = textureSize(rotta, 0).x;
	float u = fract(m / lungo) * float(tot);
	int i = int(u) % tot;
	return mix(texelFetch(rotta, ivec2(i, 0), 0).xyz, texelFetch(rotta, ivec2((i + 1) % tot, 0), 0).xyz, fract(u));
}
void vertex() {
	float s = VERTEX.z;
	float a = s / raggio + TIME * passo;
	float r = raggio + VERTEX.x + (verticale ? 0.0 : onda * 0.7 * sin(s * fitta * 0.7 - TIME * 1.7));
	float h = VERTEX.y + onda * sin(s * fitta - TIME * 2.2);
	k = int(COLOR.a * 255.0 + 0.5);
	vec3 via; vec3 fuori;
	if (lungo > 0.0) {
		float m = mod(avvio + TIME * passo, lungo) + s + lungo;
		via = normalize(dove(m + 7.0) - dove(m - 7.0));
		fuori = normalize(cross(vec3(0.0, 1.0, 0.0), via));
		vec3 su = cross(via, fuori);
		VERTEX = dove(m) + fuori * VERTEX.x + su * h;
		n = fuori * NORMAL.x + su * NORMAL.y + via * NORMAL.z;
	} else if (verticale) {
		fuori = vec3(0.0, cos(a), sin(a)); via = vec3(0.0, -sin(a), cos(a));
		VERTEX = vec3(VERTEX.x, 0.0, 0.0) + fuori * (raggio + h);
		n = vec3(NORMAL.x, 0.0, 0.0) + fuori * NORMAL.y + via * NORMAL.z;
	} else {
		fuori = vec3(cos(a), 0.0, sin(a)); via = vec3(-sin(a), 0.0, cos(a));
		VERTEX = fuori * r + vec3(0.0, h, 0.0);
		n = fuori * NORMAL.x + vec3(0.0, NORMAL.y, 0.0) + via * NORMAL.z;
	}
	NORMAL = n;
}
void fragment() {
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	float s = smoothstep(-0.65, 0.85, dot(normalize(n), sole));
	ALBEDO = k == 30 ? c * 0.2 : c * mix(vec3(0.62, 0.66, 0.84), vec3(1.26, 1.20, 1.08), s);
	EMISSION = k == 30 ? c * 1.7 : luce * c * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0) * 0.4;
	ROUGHNESS = 0.7;
}
"""

## Lanterne di carta che salgono piano e ricominciano da terra. INSTANCE_CUSTOM: fase, velocita', dondolio, tinta.
const LANTERNE := """
shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;
uniform float alte = 90.0;
varying float basso;
varying float tinta;
void vertex() {
	vec4 q = INSTANCE_CUSTOM;
	float u = fract(q.x + TIME * (0.006 + q.y * 0.006));
	float s = smoothstep(0.0, 0.04, u) * smoothstep(1.0, 0.9, u);
	basso = 1.0 - clamp(VERTEX.y / 2.2, 0.0, 1.0);
	tinta = q.w;
	VERTEX = VERTEX * s * (1.7 + 1.3 * q.w) + vec3(sin(TIME * 0.4 + q.z * 30.0) * 2.0, u * alte, cos(TIME * 0.3 + q.z * 50.0) * 2.0);
}
void fragment() {
	vec3 c = mix(vec3(1.0, 0.22, 0.03), vec3(1.0, 0.45, 0.07), tinta);
	ALBEDO = c * (0.75 + 1.5 * basso * basso);
}
"""

## Lapilli lanciati in alto che ricadono. INSTANCE_CUSTOM: direzione, apertura, fase, forza.
const BRACI := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform float forza = 34.0;
varying float vivo;
void vertex() {
	vec4 q = INSTANCE_CUSTOM;
	float durata = 5.5;
	float t = fract(q.z + TIME / durata) * durata;
	float v = forza * (0.6 + 0.5 * q.w);
	vec3 c = MODEL_MATRIX[3].xyz + vec3(cos(q.x * TAU), 0.0, sin(q.x * TAU)) * (q.y * 9.0 * t + 2.0) + vec3(0.0, v * t - 6.0 * t * t, 0.0);
	vivo = smoothstep(durata, durata * 0.5, t);
	vec3 p = c + (INV_VIEW_MATRIX[0].xyz * VERTEX.x + INV_VIEW_MATRIX[1].xyz * VERTEX.y) * (1.6 + 3.4 * q.w) * (0.5 + 0.5 * vivo);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(p, 1.0)).xyz;
}
void fragment() {
	float r = length(UV * 2.0 - 1.0);
	ALBEDO = mix(vec3(1.0, 0.22, 0.03), vec3(1.0, 0.85, 0.35), vivo * smoothstep(0.5, 0.0, r)) * 1.8;
	ALPHA = pow(clamp(1.0 - r, 0.0, 1.0), 1.4) * vivo;
}
"""

## Aurora boreale: gli stessi nastri del Nastro d'Arcobaleno, ma dal verde al viola.
const VELO := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
uniform sampler2D tex : repeat_enable, filter_linear_mipmap;
void fragment() {
	float x = UV.x * 5.0;
	float a = texture(tex, vec2(x * 0.17 + TIME * 0.006, 0.3 + TIME * 0.003)).r;
	float rays = texture(tex, vec2(x * 1.3 + a * 0.6, TIME * 0.012)).r;
	float h = UV.y;
	float body = smoothstep(0.0, 0.16, h) * pow(1.0 - h, 1.5);
	float ends = smoothstep(0.0, 0.15, UV.x) * smoothstep(1.0, 0.85, UV.x);
	ALBEDO = mix(vec3(0.10, 1.0, 0.52), vec3(0.62, 0.25, 1.0), smoothstep(0.15, 0.75, h + a * 0.3 - 0.15));
	ALPHA = 0.7 * body * ends * smoothstep(0.30, 0.70, rays * 0.7 + a * 0.4);
}
"""

## Fascio di luce verticale: pieno al centro, sfuma ai bordi e in alto.
const FASCIO := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
uniform vec3 tinta : source_color = vec3(1.0);
uniform float forza = 0.6;
void fragment() {
	float f = pow(abs(dot(NORMAL, VIEW)), 2.0);
	ALBEDO = tinta;
	ALPHA = f * pow(1.0 - COLOR.a, 0.8) * forza * (0.85 + 0.15 * sin(TIME * 1.3));
}
"""

## Ologramma: righe che scorrono su un modello che gira su se stesso.
const OLOGRAMMA := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
uniform float passo = 0.3;
varying float y;
void vertex() {
	float a = TIME * passo; y = VERTEX.y;
	VERTEX.xz = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * VERTEX.xz;
}
void fragment() {
	ALBEDO = pow(COLOR.rgb, vec3(2.2)) * 1.5;
	ALPHA = (0.55 + 0.45 * step(0.35, fract(y * 0.8 - TIME * 1.2))) * (0.9 + 0.1 * sin(TIME * 23.0));
}
"""
const ARCO := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
void fragment() { ALBEDO = pow(COLOR.rgb, vec3(2.2)); ALPHA = 0.42 * sin(UV.x * PI); }
"""
const WIDE := AABB(Vector3(-4000, -400, -4000), Vector3(8000, 1200, 8000))

static func build(land: Landscape) -> Node3D:
	var root := Node3D.new()
	root.name = "Meraviglia"
	var rng := RandomNumberGenerator.new()
	rng.seed = 707
	var mid := Lucciole._box(land.track).get_center()
	var at := Vector3(mid.x, land.floor_y, mid.y)
	match str(land.track.data.look.scenario):
		"palazzi":
			horizon(root, land, "tetti", [Color("c98a7a"), Color("9a6272")])
			_lanterns(root, land, rng, 120 if land.quality > 0 else 60, 80.0)
		"scogli": _whales(root, land)
		"pini":
			horizon(root, land, "cime", [Color("4a66b8"), Color("304a94")], Color("e8f2ff"))
			_northern(root, land, mid, rng)
		"rocce":
			horizon(root, land, "cime", [Color("6a2430"), Color("35141f")])
			_eruption(root, land, rng)
		"porto": _planes(root, land)
		"canyon":
			horizon(root, land, "mesa", [Color("d98a62"), Color("b5583c")])
			_balloons(root, at, rng)
		"fabbrica":
			horizon(root, land, "tetti", [Color("3a2a72"), Color("1d1640")])
			_holograms(root, land, at, rng)
		"rovine":
			horizon(root, land, "colli", [Color("7fb89a"), Color("3f7f62")])
			_beacon(root, land, rng)
		"ardenne":
			horizon(root, land, "bosco", [Color("7fa39a"), Color("426b58")])
			_airship(root, land, at)
		"shanghai":
			horizon(root, land, "tetti", [Color("b9b4c8"), Color("8e8fb0")])
			_dragon(root, land)
	for c: Node in root.get_children():
		if c is GeometryInstance3D and c.name != "Monumento": (c as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root

# ---------- orizzonte ----------

## Due file di sagome in fondo, al posto del vuoto. cols = lontana, vicina; cap = neve sulle cime.
static func horizon(root: Node3D, land: Landscape, shape: String, cols: Array, cap := Color.TRANSPARENT) -> void:
	var g := MeshKit.new()
	var box := Lucciole._box(land.track)
	var mid := box.get_center()
	var reach := box.size * 0.5 + Vector2.ONE * 230.0
	for row in 2:
		var far := 1.0 + 0.24 * (1 - row)
		var c: Color = cols[row]
		var n: int = {"cime": 60, "tetti": 130, "mesa": 46, "colli": 56, "bosco": 240}[shape]
		for i in n:
			var a := TAU * i / n; var b := TAU * (i + 1.0) / n
			var r := Forme.noise(Vector3(i * 0.73, row * 5.0, 1.0)) * 0.5 + 0.5
			var z := float(i * 7 % 5) / 4.0
			var p := Vector3(mid.x + cos(a) * reach.x * far, land.floor_y - 3.0, mid.y + sin(a) * reach.y * far)
			var q := Vector3(mid.x + cos(b) * reach.x * far, land.floor_y - 3.0, mid.y + sin(b) * reach.y * far)
			var d := q - p
			var up := Vector3.UP * (1.35 if row == 0 else 1.0)
			match shape:
				"cime":
					var top := (p + q) * 0.5 + up * (38.0 + 50.0 * r + 22.0 * z)
					_face(g, [p - d * 0.45, top, q + d * 0.45], c)
					if cap.a > 0.0: _face(g, [top.lerp(p - d * 0.45, 0.24), top, top.lerp(q + d * 0.45, 0.24), top.lerp((p + q) * 0.5, 0.15)], cap.lerp(c, 0.25 * (1 - row)))
				"bosco":
					var h := 20.0 + 12.0 * r + 8.0 * z
					_face(g, [p - d * 0.3, (p + q) * 0.5 + up * h, q + d * 0.3], c)
					_face(g, [p, p + up * h * 0.5, q + up * h * 0.5, q], c)
				"colli":
					var h := 16.0 + 26.0 * r
					var pts: Array = [p - d * 0.6]
					for s in 7: pts.append((p - d * 0.6).lerp(q + d * 0.6, (s + 0.5) / 7.0) + up * h * sin(PI * (s + 0.5) / 7.0))
					pts.append(q + d * 0.6)
					_face(g, pts, c)
				"mesa":
					var h := 24.0 + 36.0 * r
					_face(g, [p - d * 0.2, p + d * 0.05 + up * h * 0.6, p + d * 0.1 + up * h, q - d * 0.1 + up * h * 0.97, q - d * 0.05 + up * h * 0.6, q + d * 0.2], c)
					_face(g, [p + d * 0.1 + up * h, p + d * 0.08 + up * h * 0.86, q - d * 0.08 + up * h * 0.84, q - d * 0.1 + up * h * 0.97], c.lightened(0.12))
				"tetti":
					var h := 14.0 + 26.0 * r * r + 16.0 * z
					_face(g, [p + d * 0.04, p + d * 0.04 + up * h, q - d * 0.04 + up * h, q - d * 0.04], c)
					if i % 3 == 0: _face(g, [p + up * h, (p + q) * 0.5 + up * (h + 7.0 + 8.0 * z), q + up * h], c.darkened(0.06))
					for w in 3: # qualche finestra accesa
						if (i * 5 + w * 3) % 4 == 0 and h > 24.0:
							var o := p + d * (0.2 + 0.22 * w) + up * (h * (0.45 + 0.16 * w)) + (Vector3(mid.x, p.y, mid.y) - p).normalized() * 0.6
							_face(g, [o, o + up * 2.6, o + up * 2.6 + d * 0.1, o + d * 0.1], Color("ffe2a0"))
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.disable_fog = true
	var node := g.node(m)
	node.name = "Orizzonte"
	root.add_child(node)

## Poligono convesso a ventaglio.
static func _face(g: MeshKit, v: Array, c: Color) -> void:
	for i in range(1, v.size() - 1): g.tri(v[0], v[i], v[i + 1], c)

# ---------- cose che girano ----------

static func _spin(root: Node3D, k: MeshKit, at: Vector3, r: float, step: float, wave := 0.0, tight := 0.1, upright := false) -> MeshInstance3D:
	var m := Materia.make(GIRO, Color("d0d0d0"))
	for q: Array in [["raggio", r], ["passo", step], ["onda", wave], ["fitta", tight], ["verticale", upright]]: m.set_shader_parameter(q[0], q[1])
	var n := k.node(m)
	n.position = at
	n.custom_aabb = AABB(Vector3.ONE * -(r + 90.0), Vector3.ONE * 2.0 * (r + 90.0))
	root.add_child(n)
	return n

## Come _spin, ma sopra la strada. La rotta e' smussata: un corpo lungo non segue gli spigoli.
static func _rail(root: Node3D, k: MeshKit, land: Landscape, size: float, high: float, speed: float, wave: float, tight: float) -> void:
	for i in k.p.size(): k.p[i] *= size
	var n := _spin(root, k, Vector3.ZERO, 1.0, speed, wave, tight)
	var main := land.track.main
	var many := 256
	var img := Image.create(many, 1, false, Image.FORMAT_RGBAF)
	var around := int(30.0 / main.step)
	for i in many:
		var c := int(float(i) / many * main.n)
		var sum := Vector3.ZERO
		for q in range(-around, around + 1, 2): sum += main.pts[main.wrap_i(c + q)]
		sum /= float(range(-around, around + 1, 2).size())
		img.set_pixel(i, 0, Color(sum.x, sum.y + high, sum.z))
	var m := n.material_override as ShaderMaterial
	m.set_shader_parameter("lungo", land.track.length)
	m.set_shader_parameter("rotta", ImageTexture.create_from_image(img))
	n.custom_aabb = WIDE

## Tubo diviso in pezzi corti, perche' possa piegarsi. radii e colore dipendono da quanto si e' avanti (0..1).
static func _hose(k: MeshKit, x: float, y: float, from: float, to: float, parts: int, seg: int, radius: Callable, col: Callable) -> void:
	var base := k.p.size()
	for i in parts + 1:
		var u := float(i) / parts
		var r: Vector2 = radius.call(u)
		for s in seg + 1:
			var a := TAU * s / seg
			var d := Vector3(cos(a), sin(a), 0)
			k.p.append(Vector3(x + d.x * r.x, y + d.y * r.y, lerpf(from, to, u)))
			k.n.append(d)
			k.c.append(col.call(u, d))
	k._grid(base, parts, seg)

static func _whales(root: Node3D, land: Landscape) -> void:
	var box := Lucciole._box(land.track)
	var mid := box.get_center()
	var extent := box.size * 0.73 + Vector2.ONE * (land.track.main.limit + 64.0) # la riva dell'isola (Landscape._island)
	var k := MeshKit.new()
	var back := Color("1f4f8c"); var belly := Color("eaf4f8")
	_hose(k, 0, 0, -15.0, 13.0, 26, 18, func(u: float) -> Vector2:
		var f := pow(sin(PI * pow(u, 0.62) * 0.985 + 0.02), 0.72)
		return Vector2(5.0, 4.5) * maxf(f, 0.03), func(u: float, d: Vector3) -> Color: return belly if d.y < -0.25 and u > 0.25 else back.lightened(0.1 * d.y))
	for s: float in [-1.0, 1.0]:
		k.blob(Vector3(s * 4.0, 1.5, -15.0), Vector3(8.0, 0.8, 4.2), back, 0.9, Basis(Vector3.UP, s * 0.5), 12, 6) # coda
		k.blob(Vector3(s * 6.6, -2.0, 2.0), Vector3(7.5, 0.8, 3.0), back.darkened(0.1), 0.9, Basis(Vector3.BACK, s * -0.45) * Basis(Vector3.UP, s * 0.5), 12, 6)
		k.blob(Vector3(s * 4.3, 0.2, 8.0), Vector3(0.9, 1.0, 1.0), Color("14202c"), 1.0, Basis.IDENTITY, 8, 6)
	for i in 5:
		var a := TAU * i / 5.0 + 0.4
		var p := Vector3(mid.x + cos(a) * (extent.x + 75.0), land.floor_y - 3.0 - 17.0 * 3.0, mid.y + sin(a) * (extent.y + 75.0))
		var n := _spin(root, k, p, 30.0, 0.50 + i * 0.04, 0.0, 0.1, true)
		n.scale = Vector3.ONE * 3.0
		n.rotation.y = -a # salta lungo la riva, di profilo per chi corre

static func _planes(root: Node3D, land: Landscape) -> void:
	var k := MeshKit.new()
	var cols := [Color("e2333f"), Color("ffffff"), Color("e2333f")]
	for i in 3:
		var x := (i - 1) * 15.0; var y := -3.0 * absf(i - 1.0); var z := -9.0 * absf(i - 1.0)
		var c: Color = cols[i]
		_hose(k, x, y, z - 6.0, z + 7.0, 8, 12, func(u: float) -> Vector2: return Vector2.ONE * 1.5 * maxf(sin(PI * clampf(u * 0.86 + 0.12, 0.0, 1.0)), 0.05), func(_u: float, d: Vector3) -> Color: return Color("f4f6fa") if d.y > -0.2 else Color("e2333f"))
		k.blob(Vector3(x, y, z), Vector3(13.0, 0.45, 3.0), Color("e2333f"), 0.5, Basis.IDENTITY, 12, 6)
		k.blob(Vector3(x, y + 0.6, z - 5.2), Vector3(5.0, 0.35, 1.8), Color("e2333f"), 0.5, Basis.IDENTITY, 10, 5)
		k.blob(Vector3(x, y + 1.8, z - 5.2), Vector3(0.35, 3.4, 2.0), Color("f4f6fa"), 0.5, Basis.IDENTITY, 8, 6)
		k.blob(Vector3(x, y + 1.2, z + 2.0), Vector3(1.5, 1.4, 3.2), Color("2a4f78"), 1.0, Basis.IDENTITY, 10, 6)
		_hose(k, x, y, z - 190.0, z - 8.0, 60, 10, func(u: float) -> Vector2: return Vector2.ONE * (0.9 + 2.9 * sqrt(1.0 - u)) * (0.86 + 0.14 * sin(u * 90.0)) * smoothstep(0.0, 0.1, u), func(_u: float, _d: Vector3) -> Color: return Color(c.r, c.g, c.b, 1.0))
	_rail(root, k, land, 1.0, 40.0, 62.0, 4.0, 0.012)

static func _balloons(root: Node3D, at: Vector3, rng: RandomNumberGenerator) -> void:
	var k := MeshKit.new()
	var sets := [["e8483f", "ffe08a"], ["2f8fd0", "fbf6ea"], ["ffb02e", "d8433b"], ["7a4fc0", "ffc94f"], ["2fae8a", "fbf6ea"]]
	for i in 15:
		var x := rng.randf_range(-100.0, 170.0); var y := rng.randf_range(36.0, 84.0); var z := TAU * 210.0 * i / 15.0
		var g := rng.randf_range(0.85, 1.5)
		var flat := Vector3(1, 1, 210.0 / (210.0 + x)) # GIRO allunga cio' che sta piu' fuori e schiaccia cio' che sta dentro: si compensa qui
		var seg := 20; var rows := 12
		var base := k.p.size()
		for r in rows + 1:
			var v := float(r) / rows
			var la := lerpf(-1.25, PI * 0.5, v)
			var wide := cos(la) * 9.0 * (0.72 + 0.28 * smoothstep(-1.1, 0.1, la))
			for s in seg + 1:
				var a := TAU * s / seg
				var d := Vector3(cos(a), 0, sin(a))
				k.p.append(Vector3(x, y, z) + (d * wide + Vector3.UP * sin(la) * 10.5) * g * flat)
				k.n.append((d * cos(la) + Vector3.UP * sin(la)).normalized())
				k.c.append(Color(sets[i % 5][(s / 2 + (r / 4 if i % 2 else 0)) % 2]))
		k._grid(base, rows, seg)
		var low := Vector3(x, y - 14.0 * g, z)
		k.blob(low, Vector3(2.8, 2.2, 2.8) * g * flat, Color("8a5a34"), 0.3, Basis.IDENTITY, 10, 6)
		k.blob(low + Vector3.UP * 3.4 * g, Vector3(1.0, 1.8, 1.0) * g, Color(1.0, 0.7, 0.25, 30 / 255.0), 1.0, Basis.IDENTITY, 8, 6)
		for s in 4:
			var d := Vector3(cos(TAU * s / 4.0 + 0.78), 0, sin(TAU * s / 4.0 + 0.78))
			k.tube(low + (d * 1.4 + Vector3.UP) * g * flat, low + (d * 2.8 + Vector3.UP * 4.8) * g * flat, 0.1, 0.1, Color("5a3a28"), 4)
	_spin(root, k, at, 210.0, 0.008, 2.0, 0.004)

static func _airship(root: Node3D, land: Landscape, at: Vector3) -> void:
	var k := MeshKit.new()
	_hose(k, 0, 0, -26.0, 26.0, 22, 20, func(u: float) -> Vector2: return Vector2.ONE * 8.0 * pow(maxf(sin(PI * clampf(u, 0.004, 0.996)), 0.0), 0.55), func(u: float, d: Vector3) -> Color: return Color("f2c230") if absf(d.y) < 0.28 or u > 0.93 else Color("f6f3ec"))
	k.blob(Vector3(0, -9.0, 3.0), Vector3(3.6, 2.8, 11.0), Color("3a4052"), 0.5, Basis.IDENTITY, 12, 8)
	for i in 4:
		k.blob(Vector3(0, -8.6, -1.0 + i * 2.6), Vector3(3.8, 0.9, 1.3), Color(1.0, 0.85, 0.5, 30 / 255.0), 0.4, Basis.IDENTITY, 8, 5)
		var a := TAU * i / 4.0 + PI / 4
		k.blob(Vector3(cos(a), sin(a), 0) * 6.0 + Vector3(0, 0, -21.0), Vector3(0.7, 8.0, 6.0), Color("d8342f"), 0.6, Basis(Vector3.BACK, a - PI / 2), 10, 6)
	for i in k.p.size(): k.p[i] *= 1.8
	_spin(root, k, at + Vector3(0, 64, 0), 170.0, 0.03, 1.5, 0.01)
	# arcobaleno: appena spiovuto, come spesso nelle Ardenne
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var box := Lucciole._box(land.track)
	var far := Vector3(at.x - box.size.x * 0.5 - 260.0, at.y - 60.0, at.z)
	for i in 48:
		for b in 7:
			var c := Color.from_hsv(0.80 - b / 6.0 * 0.80, 0.75, 1.0)
			var v: Array = []
			for q: Vector2 in [Vector2(i, b), Vector2(i + 1, b), Vector2(i + 1, b + 1), Vector2(i, b + 1)]:
				var a := PI * q.x / 48.0
				v.append([far + Vector3(0, sin(a), cos(a)) * (230.0 + q.y * 5.0), q.y / 7.0])
			for w: int in [0, 1, 2, 0, 2, 3]:
				st.set_color(c)
				st.set_uv(Vector2(v[w][1], 0))
				st.add_vertex(v[w][0])
	var bow := MeshInstance3D.new()
	bow.name = "Arcobaleno"
	bow.mesh = st.commit()
	bow.material_override = Shaders.make(ARCO, Color(1, 1, 1, 0.3), false)
	root.add_child(bow)

static func _dragon(root: Node3D, land: Landscape) -> void:
	var k := MeshKit.new()
	var red := Color("d8342f"); var gold := Color("ffc93c")
	_hose(k, 0, 0, -75.0, 0.0, 90, 14, func(u: float) -> Vector2: return Vector2.ONE * 4.0 * (0.12 + 0.88 * smoothstep(0.0, 0.45, u)) * (1.0 + 0.07 * sin(u * 280.0)), func(u: float, d: Vector3) -> Color: return gold if d.y < -0.45 else (red if int(u * 45.0) % 2 else red.lightened(0.14)))
	for i in 30: # cresta
		var z := -72.0 + i * 2.35
		var g := smoothstep(-75.0, -40.0, z)
		k.blob(Vector3(0, 3.6 * g + 0.8, z), Vector3(0.7, 3.4 * g + 0.8, 1.9), gold, 1.0, Basis(Vector3.RIGHT, 0.5), 6, 5)
	for z: float in [-52.0, -18.0]: # zampe
		for s: float in [-1.0, 1.0]:
			k.tube(Vector3(s * 2.8, -1.5, z), Vector3(s * 6.0, -5.0, z + 2.0), 1.3, 0.8, red, 8)
			for c in 3: k.tube(Vector3(s * 6.0, -5.0, z + 2.0), Vector3(s * (5.0 + c), -6.6, z + 4.0), 0.5, 0.1, gold, 6)
	k.blob(Vector3(0, 1.0, 4.0), Vector3(8.6, 7.4, 9.0), red, 0.8, Basis.IDENTITY, 14, 10) # testa
	k.blob(Vector3(0, -0.2, 9.5), Vector3(6.0, 4.0, 8.0), red.lightened(0.08), 0.7, Basis.IDENTITY, 12, 8)
	k.blob(Vector3(0, -3.0, 8.0), Vector3(5.2, 1.8, 8.5), gold, 0.7, Basis(Vector3.RIGHT, 0.25), 12, 6)
	for s: float in [-1.0, 1.0]:
		k.blob(Vector3(s * 2.7, 3.4, 7.0), Vector3(2.4, 2.4, 2.0), Color(1.0, 0.95, 0.7, 30 / 255.0), 1.0, Basis.IDENTITY, 10, 7)
		k.blob(Vector3(s * 2.9, 3.5, 8.0), Vector3(1.0, 1.4, 0.8), Color("2a1018"), 1.0, Basis.IDENTITY, 8, 6)
		k.tube(Vector3(s * 2.0, 4.0, 2.0), Vector3(s * 4.0, 8.5, -3.0), 0.8, 0.45, gold, 8) # corna
		k.tube(Vector3(s * 4.0, 8.5, -3.0), Vector3(s * 3.4, 10.5, -7.5), 0.45, 0.1, gold, 8)
		k.tube(Vector3(s * 2.2, 0.4, 12.5), Vector3(s * 7.0, 1.5, 9.0), 0.35, 0.25, gold, 6) # baffi
		k.tube(Vector3(s * 7.0, 1.5, 9.0), Vector3(s * 9.5, -1.0, 1.0), 0.25, 0.05, gold, 6)
		for i in 5: k.blob(Vector3(s * (3.0 + i * 0.5), 2.5 - i * 1.6, -1.0 - i * 0.3), Vector3(3.0, 2.4, 5.0), gold.darkened(0.06 * i), 1.0, Basis(Vector3.UP, s * 0.6), 8, 6) # criniera
	k.blob(Vector3(0, -1.0, 23.0), Vector3.ONE * 4.6, Color(1.0, 0.86, 0.45, 30 / 255.0), 1.0, Basis.IDENTITY, 14, 10) # la perla che insegue
	_rail(root, k, land, 1.35, 31.0, 36.0, 6.0, 0.09)

# ---------- luci ----------

static func _points(root: Node3D, mesh: Mesh, mat: Material, list: Array, node_name: String) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = list.size()
	for i in list.size():
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, list[i][0]))
		mm.set_instance_custom_data(i, list[i][1])
	var node := MultiMeshInstance3D.new()
	node.name = node_name
	node.multimesh = mm
	node.material_override = mat
	node.custom_aabb = WIDE
	root.add_child(node)

static func _lanterns(root: Node3D, land: Landscape, rng: RandomNumberGenerator, count: int, high: float) -> void:
	var k := MeshKit.new()
	k.lathe([Vector2(0.75, 0.0), Vector2(1.05, 1.1), Vector2(1.0, 1.9), Vector2(0.55, 2.35), Vector2(0, 2.4)], Color.WHITE, Transform3D.IDENTITY, 10)
	var t := land.track
	var list: Array = []
	for i in count:
		var q := t.main.wrap_i(int((i + rng.randf()) / count * t.main.n))
		var side := 1.0 if i % 2 else -1.0
		var p := t.main.pts[q] + t.main.right[q] * side * (t.main.limit + rng.randf_range(14.0, 75.0))
		p.y = t.main.pts[q].y - 2.0
		if land.clear_of_path(p, 3.0): list.append([p, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf())])
	var m := Shaders.make(LANTERNE, Color("ff9a3a"), false)
	m.set_shader_parameter("alte", high)
	_points(root, k.mesh(), m, list, "Lanterne")

static func _northern(root: Node3D, land: Landscape, mid: Vector2, rng: RandomNumberGenerator) -> void:
	var mat := Shaders.make(VELO, Color(0.3, 1.0, 0.6, 0.35), false)
	var n := 4 if land.quality == 0 else 6
	for v in n: 
		var veil := Aurora._veil(mid, 640.0 + 40.0 * (v % 3), TAU * v / n, land.track, rng, mat)
		veil.scale.y = 1.7 # sta dietro i monti e li supera
		root.add_child(veil)
	var at := clearing(land, 13.0)
	if at == Vector3.INF: return
	var k := MeshKit.new(); var g := MeshKit.new() # la corona di ghiaccio, al centro del giro
	for i in 9:
		var a := TAU * i / 8.0
		var lean := Basis.IDENTITY if i == 8 else Basis(Vector3(-sin(a), 0, cos(a)), -0.28)
		var h := 46.0 if i == 8 else 20.0 + 5.0 * (i % 3)
		var r := 5.0 if i == 8 else 2.8
		var here := Transform3D(lean, at + (Vector3.ZERO if i == 8 else Vector3(cos(a), 0, sin(a)) * 7.5))
		k.lathe([Vector2(0, -2.0), Vector2(r * 0.7, -2.0), Vector2(r, h * 0.3), Vector2(r * 0.85, h * 0.72), Vector2(0, h)], Materia.di(Color("8fe0ff") if i % 2 else Color("6fb8ff"), Materia.VETRO), here, 6)
		g.lathe([Vector2(0, 0), Vector2(r * 1.12, h * 0.02), Vector2(r * 1.06, h * 0.05), Vector2(0, h * 0.06)], Color("7df0ff"), here, 6)
	_monument(root, land, k, g, at, 13.0)

## Metri da p al muretto piu' vicino, scorciatoie comprese.
static func _road(t: TrackPath, p: Vector3) -> float:
	var best := INF
	for st: TrackPath.Strip in [t.main] + t.branches:
		for q in st.pts: best = minf(best, Vector2(q.x - p.x, q.z - p.z).length() - st.limit - TrackView.WALL)
	return best

static func _eruption(root: Node3D, land: Landscape, rng: RandomNumberGenerator) -> void:
	var box := Lucciole._box(land.track)
	var mid := box.get_center()
	var k := MeshKit.new(); var g := MeshKit.new()
	var list: Array = []
	for i in 2:
		var a := [0.9, 3.9][i] as float
		var at := Vector3(mid.x + cos(a) * (box.size.x * 0.5 + 125.0), land.floor_y - 4.0, mid.y + sin(a) * (box.size.y * 0.5 + 125.0))
		while _road(land.track, at) < 82.0 * 1.16 + 14.0: # largo com'e' entrerebbe nella strada: si allontana finche' resta un po' di terra in mezzo
			at += Vector3(cos(a), 0, sin(a)) * 4.0
		var h := [98.0, 76.0][i] as float
		Forme.crag(k, at, h, 82.0, 17.0, ["3a1f2a", "4a2530", "5a2c34", "432430"], 22, 9, 0.16)
		g.blob(at + Vector3.UP * h * 1.01, Vector3(33, 5, 33), Color("ffb02e"), 1.0, Basis.IDENTITY, 16, 6)
		for s in 6: # colate che scendono allargandosi
			var b := TAU * s / 6.0 + i
			var last := at + Vector3(cos(b) * 15.0, h * 1.02, sin(b) * 15.0)
			for q in 9:
				var u := (q + 1) / 9.0 * (0.62 + 0.3 * (s % 2))
				var w := b + sin(q * 1.3 + s) * 0.09
				var r := lerpf(82.0, 17.0, 1.0 - u) * 1.07 + 1.5
				var p := at + Vector3(cos(w) * r, h * (1.0 - u), sin(w) * r)
				g.tube(last, p, 2.7, 2.5 - q * 0.12, Color("ff6a1a") if q % 2 else Color("ff8a24"), 7)
				last = p
		for q in 130 if land.quality > 0 else 60:
			list.append([at + Vector3.UP * h, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf())])
	var body := k.node(Materia.scene())
	body.name = "Vulcani"
	root.add_child(body)
	var lava := g.node(Materia.make(Materia.MAGMA))
	lava.name = "Colate"
	root.add_child(lava)
	_points(root, QuadMesh.new(), Shaders.make(BRACI, Color(1.0, 0.5, 0.1, 0.5), false), list, "Lapilli")

static func _cone(at: Vector3, r0: float, r1: float, h: float, tint: Color, strength: float, lean := Basis.IDENTITY) -> MeshInstance3D:
	var k := MeshKit.new()
	var seg := 24
	for i in 2:
		for s in seg + 1:
			var a := TAU * s / seg
			var d := Vector3(cos(a), 0, sin(a))
			k.p.append(at + lean * (d * (r0 if i == 0 else r1) + Vector3.UP * h * i))
			k.n.append(lean * d)
			k.c.append(Color(1, 1, 1, float(i))) # alfa = quanto si e' in alto
	k._grid(0, 1, seg)
	var m := Shaders.make(FASCIO, Color(tint, 0.3), false)
	m.set_shader_parameter("tinta", tint)
	m.set_shader_parameter("forza", strength)
	return k.node(m)

static func _holograms(root: Node3D, land: Landscape, at: Vector3, rng: RandomNumberGenerator) -> void:
	var globe := MeshKit.new()
	var cyan := Color("28e0d0"); var pink := Color("ff4fc0")
	for i in 7: # mondo a meridiani e paralleli
		globe.ring(Transform3D(Basis(Vector3.UP, PI * i / 7.0) * Basis(Vector3.RIGHT, PI / 2), Vector3.ZERO), 24.0, 0.28, cyan)
		var la := lerpf(-1.2, 1.2, i / 6.0)
		globe.ring(Transform3D(Basis.IDENTITY, Vector3(0, sin(la) * 24.0, 0)), cos(la) * 24.0, 0.28, cyan)
	var node := globe.node(Shaders.make(OLOGRAMMA, Color(cyan, 0.4), false))
	node.position = at + Vector3(0, 74, 0)
	node.custom_aabb = AABB(Vector3.ONE * -50, Vector3.ONE * 100)
	root.add_child(node)
	var belt := MeshKit.new()
	for q: Array in [[34.0, 0.9, pink], [38.0, 0.4, cyan]]: belt.ring(Transform3D(Basis(Vector3.BACK, 0.4), Vector3.ZERO), q[0], q[1], q[2])
	for i in 8: # kart stilizzati che corrono sull'anello
		var a := TAU * i / 8.0
		var p := Basis(Vector3.BACK, 0.4) * Vector3(cos(a) * 34.0, 1.8, sin(a) * 34.0)
		belt.blob(p, Vector3(4.6, 1.8, 4.6), Color("ffc93c"), 0.4, Basis(Vector3.UP, -a), 8, 5)
	var ring := belt.node(Shaders.make(OLOGRAMMA, Color(pink, 0.4), false))
	(ring.material_override as ShaderMaterial).set_shader_parameter("passo", -0.55)
	ring.position = node.position
	ring.custom_aabb = node.custom_aabb
	root.add_child(ring)
	var t := land.track
	for i in 8: # fari puntati al cielo
		var k := t.main.wrap_i(int((i + 0.5) / 8.0 * t.main.n))
		var side := 1.0 if i % 2 else -1.0
		var p := t.main.pts[k] + t.main.right[k] * side * (t.main.limit + rng.randf_range(26.0, 50.0))
		while _road(t, p) < 9.0: p += t.main.right[k] * side * 4.0 # di la' puo' passare un altro tratto di pista
		p.y = land.floor_y
		root.add_child(_cone(p, 1.6, 9.0, 130.0, cyan if i % 2 else pink, 0.5, Basis.from_euler(Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.3, 0.3)))))

static func _beacon(root: Node3D, land: Landscape, rng: RandomNumberGenerator) -> void:
	var at := Vector3.INF
	var room := 0.0
	for r: float in [30.0, 24.0, 18.0]: # la piu' grande che ci sta
		at = clearing(land, r)
		room = r
		if at != Vector3.INF: break
	if at == Vector3.INF: return
	var k := MeshKit.new(); var g := MeshKit.new()
	var half := room * 0.66
	var stone := Color("c9b98a")
	for i in 7:
		var w := half * 2.0 * (1.0 - i * 0.115)
		Forme.block(k, at + Vector3(0, 2.0 + i * 4.2, 0), Vector3(w, 4.2, w), Materia.di(stone.darkened(0.05 * (i % 2)), Materia.ROCCIA))
		for s in 4: # scalinate e bordi dorati
			var b := Basis(Vector3.UP, s * PI / 2)
			Forme.block(k, at + b * Vector3(0, 1.6 + i * 4.2, w * 0.5 + 0.9), Vector3(5.0, 3.6, 2.2), Materia.di(stone.lightened(0.15), Materia.ROCCIA), s * PI / 2)
			g.tube(at + b * Vector3(-w * 0.5, 4.2 + i * 4.2, w * 0.5), at + b * Vector3(w * 0.5, 4.2 + i * 4.2, w * 0.5), 0.14, 0.14, Color("ffd257"), 5)
	var top := at + Vector3(0, 31.0, 0)
	for s in 4:
		var b := Basis(Vector3.UP, s * PI / 2 + PI / 4)
		k.tube(top + b * Vector3(0, 0, 5.2), top + b * Vector3(0, 7.0, 5.2), 0.8, 0.7, Materia.di(stone, Materia.ROCCIA), 8)
	Forme.block(k, top + Vector3(0, 7.8, 0), Vector3(11, 1.6, 11), Materia.di(stone.lightened(0.1), Materia.ROCCIA))
	g.blob(top + Vector3(0, 3.5, 0), Vector3.ONE * 4.6, Color("ffe9a0"), 1.0, Basis.IDENTITY, 14, 10)
	_monument(root, land, k, g, at, room)
	root.add_child(_cone(top + Vector3(0, 8.0, 0), 3.4, 7.0, 190.0, Color("ffe08a"), 0.95))
	var ring := MeshKit.new() # pietre scolpite che fluttuano attorno alla cima
	for i in 12:
		var z := TAU * 20.0 * i / 12.0
		var y := 3.0 * sin(i * 2.1)
		Forme.block(ring, Vector3(0, y, z), Vector3(2.6, 5.6, 4.0), Materia.di(stone, 255))
		ring.blob(Vector3(1.35, y, z), Vector3(0.5, 2.8, 1.6), Color(0.45, 1.0, 0.8, 30 / 255.0), 0.4, Basis.IDENTITY, 8, 6)
	_spin(root, ring, top + Vector3(0, 6, 0), 20.0, 0.16, 1.2, 0.1)
	var list: Array = []
	for i in 260 if land.quality > 0 else 120:
		list.append([at + Vector3(0, 4.0 + rng.randf() * 34.0, 0), Color(rng.randf_range(half * 0.7, half * 1.7), rng.randf() * 4.0, rng.randf(), rng.randf_range(0.6, 1.0))])
	_points(root, QuadMesh.new(), Shaders.make(Lucciole.SCIAME, Color(1.0, 0.8, 0.3, 0.4), false), list, "Scintille")

static func clearing(land: Landscape, room: float) -> Vector3:
	return Lucciole._clearing(land, room)

static func _monument(root: Node3D, land: Landscape, k: MeshKit, g: MeshKit, at: Vector3, room: float) -> void:
	var body := k.node(Materia.scene())
	body.name = "Monumento"
	root.add_child(body)
	var light := g.node(MeshKit.glow())
	light.name = "Luci"
	root.add_child(light)
	land._place({"kind": "monumento", "zone": "", "layer": "far", "p": at, "radius": room})

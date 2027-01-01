class_name Aurora
## Scena di "Nastro d'Arcobaleno": cielo stellato, veli di luce, mare di nuvole, isole sospese e lanterne lungo i bordi. Tutto originale.

const TEAL := Color("4ff0d0")
const VIOLET := Color("8a6cff")
const MINT := Color("b6ffd8")

## Strada di vetro a fasce arcobaleno (il colore viene dal modello) con correnti di luce; le righe chiare dei bordi brillano di piu', perche' qui segnano il vuoto.
const ROAD := """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D tex : repeat_enable, filter_linear_mipmap;
varying vec3 w;
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	float a = texture(tex, w.xz * 0.016 + vec2(TIME * 0.012, -TIME * 0.008)).r;
	float b = texture(tex, w.xz * 0.045 - vec2(TIME * 0.02, TIME * 0.01) + a * 0.2).r;
	float flow = smoothstep(0.45, 0.75, a * 0.6 + b * 0.5);
	float line = smoothstep(0.06, 0.16, min(c.r, min(c.g, c.b))); // solo bordi e mezzeria hanno tutti e tre i colori
	ALBEDO = c * (0.5 + 0.35 * a);
	ROUGHNESS = 0.35;
	EMISSION = c * mix(0.16 + 0.5 * flow, 0.8, line);
}
"""
const VEIL := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
uniform sampler2D tex : repeat_enable, filter_linear_mipmap;
void fragment() {
	float x = UV.x * 5.0;
	float a = texture(tex, vec2(x * 0.17 + TIME * 0.006, 0.3 + TIME * 0.003)).r;
	float rays = texture(tex, vec2(x * 1.3 + a * 0.6, TIME * 0.012)).r;
	float h = UV.y;
	float body = smoothstep(0.0, 0.16, h) * pow(1.0 - h, 1.6);
	float ends = smoothstep(0.0, 0.15, UV.x) * smoothstep(1.0, 0.85, UV.x);
	float tinta = clamp(h * 1.05 + a * 0.3 - 0.12, 0.0, 1.0) * 0.82; // dal rosso in basso al viola in alto
	ALBEDO = clamp(abs(fract(tinta + vec3(0.0, 0.6667, 0.3333)) * 6.0 - 3.0) - 1.0, 0.0, 1.0) * 0.85 + 0.06;
	ALPHA = body * ends * smoothstep(0.32, 0.72, rays * 0.7 + a * 0.4) * 0.75;
}
"""
const BOW := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
void fragment() { ALBEDO = pow(COLOR.rgb, vec3(2.2)); ALPHA = 0.55; }
"""
const CLOUDS := """
shader_type spatial;
render_mode unshaded;
uniform sampler2D tex : repeat_enable, filter_linear_mipmap;
varying vec3 w;
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float a = texture(tex, w.xz * 0.0032 + vec2(TIME * 0.0012, 0.0)).r;
	float b = texture(tex, w.xz * 0.011 - vec2(0.0, TIME * 0.002)).r;
	float d = smoothstep(0.3, 0.72, a * 0.7 + b * 0.35);
	vec3 alba = 0.5 + 0.5 * cos(6.2832 * (w.x * 0.0011 + w.z * 0.0007 + vec3(0.0, 0.33, 0.67)));
	ALBEDO = mix(vec3(0.018, 0.02, 0.085), mix(vec3(0.16, 0.12, 0.34), alba * 0.4, 0.55), d);
}
"""
## Il cielo non usa il tempo: cosi' il telefono lo calcola una volta sola.
const SKY := """
shader_type sky;
uniform vec3 top : source_color;
uniform vec3 low : source_color;
float hash(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
void sky() {
	vec3 c = mix(low, top, smoothstep(-0.05, 0.32, EYEDIR.y));
	vec3 g = EYEDIR * 95.0;
	float s = hash(floor(g));
	float dot_ = 1.0 - smoothstep(0.0, 0.42, length(fract(g) - 0.5));
	c += vec3(0.85, 0.95, 1.0) * dot_ * step(0.985, s) * smoothstep(0.0, 0.25, EYEDIR.y);
	COLOR = c;
}
"""

static func sky(look: Dictionary) -> ShaderMaterial:
	var s := Shader.new()
	s.code = SKY
	var m := ShaderMaterial.new()
	m.shader = s
	m.set_shader_parameter("top", Color(look.cielo))
	m.set_shader_parameter("low", Color(look.orizzonte))
	return m

static func build(t: TrackPath, floor_y: float, quality: int) -> Node3D:
	var root := Node3D.new()
	root.name = "Aurora"
	var rng := RandomNumberGenerator.new()
	rng.seed = 91
	var box := Rect2(t.main.pts[0].x, t.main.pts[0].z, 0, 0)
	for p in t.main.pts:
		box = box.expand(Vector2(p.x, p.z))
	var mid := box.get_center()
	# veli: nastri verticali ondulati, lontani, tutt'intorno
	var veil := Shaders.make(VEIL, Color(0.3, 0.9, 0.75, 0.35), false)
	for v in 4 if quality == 0 else 7:
		root.add_child(_veil(mid, 330.0 + 60.0 * (v % 3), TAU * v / (4.0 if quality == 0 else 7.0), t, rng, veil))
	# isole: roccia a goccia rovesciata, prato e cristalli
	var body := MeshKit.new()
	var glow := MeshKit.new()
	var placed: Array[Vector3] = []
	var want := 14 if quality == 0 else 26
	for q in 400:
		if placed.size() >= want:
			break
		var r := rng.randf_range(5.0, 13.0)
		var at := Vector3(rng.randf_range(box.position.x - 110, box.end.x + 110), 0, rng.randf_range(box.position.y - 110, box.end.y + 110))
		at.y = rng.randf_range(floor_y + 22.0, floor_y + 62.0)
		var ok := true
		for p in t.main.pts: # mai sopra o contro la strada: solo ben di lato
			ok = ok and Vector2(p.x - at.x, p.z - at.z).length() > t.main.limit + r + 7.0
		for o in placed:
			ok = ok and o.distance_to(at) > r + 20.0
		if ok:
			placed.append(at)
			_island(body, glow, at, r, rng)
	root.add_child(body.node(MeshKit.matte()))
	_bows(root, t, mid)
	# file di lanterne sospese fuori dai due bordi: fanno leggere le curve
	var last := 0
	for i in t.main.n:
		if i - last < 4:
			continue
		last = i
		for s: float in [-1.0, 1.0]:
			var p := t.main.side(i, s * (t.main.limit + 0.9)) + Vector3(0, 0.55 + 0.12 * sin(i), 0)
			glow.blob(p, Vector3(0.34, 0.42, 0.34), hue(float(i) / t.main.n * 12.0), 0.9, Basis.IDENTITY, 8, 6)
	root.add_child(glow.node(MeshKit.glow()))
	for c: Node in root.get_children():
		(c as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root

static func hue(f: float, strong := 0.62, bright := 1.0) -> Color:
	return Color.from_hsv(fposmod(f, 1.0), strong, bright)

## Le sette fasce della strada, da sinistra a destra.
static func band(f: float) -> Color:
	return Color.from_hsv(clampf(f, 0.0, 1.0) * 0.80, 0.92, 0.80)

## Arcobaleni giganti nel cielo, fuori dal percorso.
static func _bows(root: Node3D, t: TrackPath, mid: Vector2) -> void:
	var g := MeshKit.new()
	for q: Array in [[0.4, 300.0, 210.0], [2.6, 360.0, 260.0], [4.4, 330.0, 180.0]]:
		var at := Vector3(mid.x + cos(q[0]) * q[1] * 1.25, t.main.pts[0].y - 70.0, mid.y + sin(q[0]) * q[1] * 1.25)
		var side := Vector3(-sin(q[0]), 0, cos(q[0]))
		for b in 7:
			var r0: float = q[2] - b * 5.0; var r1 := r0 - 5.0
			for i in 40:
				var a := PI * i / 40.0; var z := PI * (i + 1) / 40.0
				var c := band(b / 6.0).darkened(0.35)
				var p0 := at + (side * cos(a) + Vector3.UP * sin(a)) * r0; var p1 := at + (side * cos(z) + Vector3.UP * sin(z)) * r0
				var p2 := at + (side * cos(z) + Vector3.UP * sin(z)) * r1; var p3 := at + (side * cos(a) + Vector3.UP * sin(a)) * r1
				g.quad(p0, p1, p2, p3, c)
				g.quad(p1, p0, p3, p2, c)
	var m := g.node(Shaders.make(BOW, Color(1, 1, 1, 0.3), false))
	m.name = "Arcobaleni"
	root.add_child(m)

static func _veil(mid: Vector2, dist: float, at: float, t: TrackPath, rng: RandomNumberGenerator, mat: Material) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 40
	var base := t.main.pts[0].y + rng.randf_range(5.0, 35.0)
	var phase := rng.randf() * TAU
	var pts: Array[Vector3] = []
	for i in n + 1:
		var f := float(i) / n
		var a := at + (f - 0.5) * 1.15
		var d := dist + sin(f * 9.0 + phase) * 26.0 + sin(f * 21.0 + phase) * 9.0
		pts.append(Vector3(mid.x + cos(a) * d, base, mid.y + sin(a) * d))
	for i in n:
		for q: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2((i + q.x) / n, q.y))
			st.add_vertex(pts[i + int(q.x)] + Vector3(0, q.y * 125.0, 0))
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	m.material_override = mat
	return m

static func _island(k: MeshKit, g: MeshKit, at: Vector3, r: float, rng: RandomNumberGenerator) -> void:
	var here := Transform3D(Basis(Vector3.UP, rng.randf() * TAU), at)
	k.lathe([Vector2(0, -r * 1.5), Vector2(r * 0.18, -r * 1.25), Vector2(r * 0.42, -r * 0.8), Vector2(r * 0.6, -r * 0.45), Vector2(r * 0.92, -r * 0.2), Vector2(r, -0.3)], Color("4b4a78"), here, 14)
	k.lathe([Vector2(r, -0.35), Vector2(r * 1.02, 0.0), Vector2(r * 0.9, 0.5), Vector2(0, 0.8)], Color("3f8f86"), here, 16)
	for i in 3 + int(r / 4.0):
		var a := rng.randf() * TAU
		var d := rng.randf_range(0.15, 0.7) * r
		var p := here * Vector3(cos(a) * d, 0.5, sin(a) * d)
		if i % 2: # alberello tondo
			k.tube(p, p + Vector3(0, 1.8, 0), 0.22, 0.16, Color("5a4668"), 7)
			for y in 3:
				k.blob(p + Vector3(0, 2.0 + y * 0.9, 0), Vector3(2.4 - y * 0.6, 1.5, 2.4 - y * 0.6), hue(float(i) * 0.17 + at.x * 0.01, 0.42, 0.82).lightened(y * 0.08), 1.0, Basis.IDENTITY, 10, 7)
		else:
			var h := rng.randf_range(1.6, 3.8)
			g.lathe([Vector2(0, 0), Vector2(h * 0.2, h * 0.25), Vector2(h * 0.16, h * 0.7), Vector2(0, h)], hue(rng.randf()), Transform3D(Basis(Vector3.BACK, rng.randf_range(-0.3, 0.3)), p), 6)

## Grappolo di lanterne di carta che riporta in pista chi e' caduto.
static func lanterns() -> Node3D:
	var n := Node3D.new()
	var k := MeshKit.new()
	var g := MeshKit.new()
	var cols := [Color("ffb35c"), Color("ff7f9f"), TEAL, Color("ffe08a"), VIOLET]
	for i in 5:
		var a := TAU * i / 4.0
		var p := Vector3(0, 4.6, 0) if i == 4 else Vector3(cos(a) * 1.15, 3.7 + 0.25 * (i % 2), sin(a) * 1.15)
		g.blob(p, Vector3(1.0, 1.25, 1.0), cols[i], 0.85, Basis.IDENTITY, 16, 10)
		for y: float in [-0.6, 0.6]:
			k.lathe([Vector2(0, -0.06), Vector2(0.3, -0.06), Vector2(0.3, 0.06), Vector2(0, 0.06)], Color("6d4a3a"), Transform3D(Basis.IDENTITY, p + Vector3(0, y, 0)), 12)
		k.tube(p - Vector3(0, 0.6, 0), Vector3(cos(a) * 0.45, 0.75, sin(a) * 0.6), 0.025, 0.025, Color("f4e6cc"), 6)
	n.add_child(k.node(MeshKit.matte()))
	n.add_child(g.node(MeshKit.glow()))
	return n

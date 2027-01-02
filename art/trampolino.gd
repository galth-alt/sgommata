class_name Trampolino
## Rampe. Tutte hanno spessore: pedana a pannelli che prende luce e ombra, sponde, fianchi con i puntoni, labbro in cima. Quelle dei salti acrobatici anche piloni, bandiere e archi di luce lungo il volo.
## Altezza e lunghezza vengono da TrackPath.ramps; la traiettoria degli archi dai numeri "stunt" di data/physics.json.

## Le frecce sembrano in rilievo: il loro bordo piega la luce, come le fughe fra i pannelli.
const PEDANA := """
shader_type spatial;
render_mode cull_disabled;
uniform vec3 uno : source_color = vec3(1.0, 0.53, 0.44);
uniform vec3 due : source_color = vec3(1.0, 0.85, 0.38);
uniform vec3 tre : source_color = vec3(0.31, 0.91, 0.90);
uniform float lunga = 15.0;
varying vec3 su; varying vec3 lato; varying vec3 via;
float freccia(vec2 u, float x) {
	float f = fract((u.y + x * 3.4) * 0.2 - TIME * 1.1);
	return smoothstep(0.03, 0.10, f) * smoothstep(0.50, 0.43, f) * smoothstep(0.66, 0.62, x);
}
void vertex() { su = NORMAL; lato = TANGENT; via = BINORMAL; }
void fragment() { // UV: x di traverso 0..1, y in metri lungo la rampa
	float x = abs(UV.x - 0.5) * 2.0;
	float riga = freccia(UV, x);
	float dopo = freccia(UV + vec2(0.0, 0.16), x);
	float orlo = smoothstep(0.86, 0.88, x) * smoothstep(0.95, 0.93, x);
	vec2 q = vec2(UV.x * 8.0, UV.y / 1.5);
	vec2 m = abs(fract(q) - 0.5) * 2.0; // pannelli di lamiera con le fughe
	float fuga = max(smoothstep(0.93, 0.985, m.x), smoothstep(0.91, 0.98, m.y));
	float pannello = fract(sin(dot(floor(q), vec2(12.9, 78.2))) * 43758.5);
	float t = fract(UV.y * 0.06 - TIME * 0.2) * 3.0;
	vec3 c = t < 1.0 ? mix(uno, due, t) : (t < 2.0 ? mix(due, tre, t - 1.0) : mix(tre, uno, t - 2.0));
	float sale = UV.y / lunga;
	vec3 fondo = vec3(0.16, 0.18, 0.30) * (0.75 + 0.35 * pannello) * mix(0.7, 1.55, sale) * (1.0 - 0.75 * fuga);
	fondo *= mix(0.45, 1.0, smoothstep(0.99, 0.72, x)); // ombra ai piedi delle sponde
	float luce = max(riga, orlo);
	ALBEDO = mix(fondo, c * 0.5, luce);
	EMISSION = c * luce * 0.85 + vec3(0.5) * clamp(riga - dopo, 0.0, 1.0) * 0.5;
	ALBEDO *= 1.0 - 0.6 * clamp(dopo - riga, 0.0, 1.0);
	vec3 n = normalize(su + normalize(via) * (sign(fract(q.y) - 0.5) * smoothstep(0.80, 0.95, m.y) * 0.5 + (riga - dopo) * 0.5) + normalize(lato) * sign(fract(q.x) - 0.5) * smoothstep(0.86, 0.96, m.x) * 0.4);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ROUGHNESS = 0.42;
	METALLIC = 0.15;
}
"""

static func build(t: TrackPath, r: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "Trampolino"
	var half := t.main.limit + TrackView.WALL
	root.add_child(_deck(t, r, half))
	var body := MeshKit.new()
	var light := MeshKit.new()
	var tint := Color(t.data.look.bordo)
	if tint.s < 0.2: tint = Color("e8563f")
	var rows := 8
	for side: float in [-1.0, 1.0]:
		body.blob(_at(t, r, 0.0, side * (half - 0.28)) + Vector3.UP * 0.2, Vector3(0.95, 0.8, 0.95), tint, 0.5, Basis.IDENTITY, 10, 7) # testa della sponda
		for i in rows:
			var a := _at(t, r, float(i) / rows, side * half); var b := _at(t, r, float(i + 1) / rows, side * half)
			_wall(body, a, b, Color("3b4158") if i % 2 else Color("454c66")) # fianco
			_curb(body, t, r, i, rows, half, side, tint if i % 2 else Color("fbf6ea"))
			if r.stunt:
				body.tube(a + Vector3.UP * 1.25, b + Vector3.UP * 1.25, 0.16, 0.16, tint if i % 2 else Color("fbf6ea"), 8)
				body.tube(a, a + Vector3.UP * 1.25, 0.09, 0.09, Color("d8dce6"), 6)
			var out := (_at(t, r, float(i) / rows, side * (half + 1.3)) - a) # puntone che regge il fianco da fuori
			body.tube(a - Vector3.UP * 0.25, a + out - Vector3.UP * 2.6, 0.14, 0.2, Color("8d95ad"), 6)
			if i % 2 == 0: light.blob(_at(t, r, (i + 0.5) / rows, side * (half - 0.28)) + Vector3.UP * 0.62, Vector3.ONE * 0.3, tint.lightened(0.35), 1.0, Basis.IDENTITY, 8, 6)
		if r.stunt:
			var top := _at(t, r, 1.0, side * half)
			_pylon(body, light, top - Vector3.UP * float(r.h), side, t, r, tint)
	for i in 10: # fronte dello scalino, a spicchi, e il labbro tondo che lo chiude in alto
		var x0 := lerpf(-half, half, i / 10.0); var x1 := lerpf(-half, half, (i + 1) / 10.0)
		var p := _at(t, r, 1.0, x0); var q := _at(t, r, 1.0, x1)
		var c := tint if i % 2 else Color("fbf6ea")
		_wall(body, p, q, c, float(r.h))
		body.tube(p - Vector3.UP * 0.1, q - Vector3.UP * 0.1, 0.15, 0.15, c, 8)
	root.add_child(body.node(Materia.scene()))
	if r.stunt: _arches(light, t, r)
	var glow := light.node(MeshKit.glow())
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(glow)
	return root

## Punto della pedana: u = 0 all'imbocco, 1 in cima.
static func _at(t: TrackPath, r: Dictionary, u: float, lat: float) -> Vector3:
	return t.point(float(r.s) - float(r.len) * (1.0 - minf(u, 0.9999)), lat)

static func _deck(t: TrackPath, r: Dictionary, half: float) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := 8
	for y in rows + 1:
		var u := float(y) / rows
		var along := (_at(t, r, minf(u + 0.05, 1.0), 0.0) - _at(t, r, maxf(u - 0.05, 0.0), 0.0)).normalized()
		var wide := (_at(t, r, u, 1.0) - _at(t, r, u, -1.0)).normalized()
		for side: float in [0.0, 1.0]:
			st.set_uv(Vector2(side, float(r.len) * u))
			st.set_normal(wide.cross(along).normalized() if wide.cross(along).y > 0.0 else along.cross(wide).normalized())
			st.set_tangent(Plane(wide, 1.0 if wide.cross(along).y < 0.0 else -1.0))
			st.add_vertex(_at(t, r, u, lerpf(-half, half, side)) + Vector3.UP * 0.05)
	for y in rows:
		for q: int in [0, 2, 1, 1, 2, 3]: st.add_index(y * 2 + q)
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	var mat := Shaders.make(PEDANA, Color("e8a53a"), true)
	mat.set_shader_parameter("lunga", float(r.len))
	m.material_override = mat
	return m

## Sponda piena ai lati: faccia interna inclinata, cima e retro. Sta oltre il punto dove il kart si ferma.
static func _curb(k: MeshKit, t: TrackPath, r: Dictionary, i: int, rows: int, half: float, side: float, c: Color) -> void:
	var u0 := float(i) / rows; var u1 := float(i + 1) / rows
	var rail := [Vector2(-0.62, 0.0), Vector2(-0.42, 0.42), Vector2(0.04, 0.5), Vector2(0.04, 0.0)]
	for q in 3:
		var a: Vector2 = rail[q]; var b: Vector2 = rail[q + 1]
		var p0 := _at(t, r, u0, side * (half + a.x)) + Vector3.UP * a.y; var p1 := _at(t, r, u1, side * (half + a.x)) + Vector3.UP * a.y
		var p2 := _at(t, r, u1, side * (half + b.x)) + Vector3.UP * b.y; var p3 := _at(t, r, u0, side * (half + b.x)) + Vector3.UP * b.y
		if side > 0.0: k.quad(p0, p1, p2, p3, c.darkened([0.16, 0.0, 0.3][q]))
		else: k.quad(p1, p0, p3, p2, c.darkened([0.16, 0.0, 0.3][q]))

## Parete verticale sotto a-b, visibile dalle due parti.
static func _wall(k: MeshKit, a: Vector3, b: Vector3, c: Color, deep := 2.6) -> void:
	var d := Vector3.DOWN * deep
	k.quad(a, b, b + d, a + d, c)
	k.quad(b, a, a + d, b + d, c)

static func _pylon(k: MeshKit, g: MeshKit, foot: Vector3, side: float, t: TrackPath, r: Dictionary, tint: Color) -> void:
	var i := t.main.wrap_i(int(float(r.s) / t.main.step))
	var out := t.main.right[i] * side; var fwd := t.main.tan[i]
	foot += out * 0.7
	k.tube(foot, foot + Vector3.UP * 7.4, 0.3, 0.2, Color("e9ebf2"), 10)
	for y: float in [2.8, 4.8, 6.6]: k.ring(Transform3D(Basis.IDENTITY, foot + Vector3.UP * y), 0.27, 0.1, tint)
	g.blob(foot + Vector3.UP * 7.7, Vector3.ONE * 0.8, Color("ffd98a"), 1.0, Basis.IDENTITY, 10, 6)
	for n in 6: # bandiera a coda, mossa dal vento
		var a := foot + Vector3.UP * 6.9 - fwd * (0.2 + n * 0.45) + out * sin(n * 1.1) * 0.16
		var b := foot + Vector3.UP * 6.9 - fwd * (0.65 + n * 0.45) + out * sin((n + 1) * 1.1) * 0.16
		var c := tint if n % 2 == 0 else Color("fbf6ea")
		var ha := Vector3.UP * (1.5 - n * 0.2); var hb := Vector3.UP * (1.5 - (n + 1) * 0.2)
		k.quad(a, b, b - hb, a - ha, c); k.quad(b, a, a - ha, b - hb, c)

## Grande planata: una fila di cerchi arcobaleno lungo tutta la traiettoria. Si possono mancare, non toccano nessuno.
static func _rings(g: MeshKit, t: TrackPath, r: Dictionary) -> void:
	var n := 0
	for d in range(18, int(r.far) - 75, 24):
		var s := float(r.s) + d
		var i := t.main.wrap_i(int(fposmod(s, t.length) / t.main.step))
		var mid := t.main.pts[i]
		mid.y = t.flight_y(s) + 0.9
		for band in 2:
			var c := Color.from_hsv(fposmod(n * 0.11 + band * 0.07, 1.0), 0.72, 1.0)
			var last := Vector3.ZERO
			for q in 33:
				var w := TAU * q / 32.0
				var p := mid + (t.main.right[i] * cos(w) + Vector3.UP * sin(w)) * (8.2 + band * 0.45)
				if q > 0: g.tube(last, p, 0.17, 0.17, c, 6)
				last = p
		n += 1

## Archi di luce dove passa il kart che vola: indicano la traiettoria e non toccano nessuno.
static func _arches(g: MeshKit, t: TrackPath, r: Dictionary) -> void:
	if r.far > 0.0:
		_rings(g, t, r)
		return
	var a: Dictionary = Catalog.phys.stunt
	var n := 0
	for d: float in [12.0, 25.0, 37.0]:
		var time := d / float(a.velocita)
		var y := float(r.h) + float(a.lancio) * time - 0.5 * float(a.gravita) * time * time + 0.6
		var s := float(r.s) + d
		var i := t.main.wrap_i(int(fposmod(s, t.length) / t.main.step))
		var wide := t.main.half * 0.8
		var tall := minf(4.4, y + 0.6)
		var c: Color = [Color(1.0, 0.36, 0.26), Color(1.0, 0.76, 0.24), Color(0.2, 0.9, 0.85)][n]
		var last := Vector3.ZERO
		for q in 25: # semicerchio aperto sotto: chi passa a terra non lo incontra
			var w := PI * q / 24.0
			var p := t.main.pts[i] + t.main.right[i] * cos(w) * wide + Vector3.UP * (y - tall * 0.35 + sin(w) * tall)
			if q > 0: g.tube(last, p, 0.09, 0.09, c, 6)
			last = p
		n += 1

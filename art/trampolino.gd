class_name Trampolino
## Rampa dei salti acrobatici: pedana con frecce luminose, sponde, piloni con le bandiere e tre archi di luce lungo il volo.
## Altezza e lunghezza vengono da TrackPath.ramps; la traiettoria degli archi dai numeri "stunt" di data/physics.json.

const PEDANA := """
shader_type spatial;
render_mode unshaded, cull_disabled;
void fragment() { // UV: x di traverso 0..1, y in metri lungo la rampa
	float x = abs(UV.x - 0.5) * 2.0;
	float f = fract((UV.y + x * 3.4) * 0.2 - TIME * 1.5);
	float riga = smoothstep(0.03, 0.12, f) * smoothstep(0.50, 0.40, f);
	float nastro = smoothstep(0.62, 0.58, x);
	float orlo = smoothstep(0.90, 0.93, x);
	vec3 corallo = vec3(1.0, 0.24, 0.16); vec3 sole = vec3(1.0, 0.70, 0.12); vec3 acqua = vec3(0.08, 0.80, 0.78);
	float t = fract(UV.y * 0.06 - TIME * 0.25) * 3.0;
	vec3 c = t < 1.0 ? mix(corallo, sole, t) : (t < 2.0 ? mix(sole, acqua, t - 1.0) : mix(acqua, corallo, t - 2.0));
	vec3 fondo = vec3(0.045, 0.05, 0.085) * (0.85 + 0.15 * step(0.5, fract(UV.y * 0.5)));
	ALBEDO = mix(fondo, c * 1.9 + 0.08, max(riga * nastro, orlo));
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
		for i in rows:
			var a := _at(t, r, float(i) / rows, side * half); var b := _at(t, r, float(i + 1) / rows, side * half)
			_wall(body, a, b, Color("3b4158") if i % 2 else Color("454c66")) # fianco
			body.tube(a + Vector3.UP * 0.95, b + Vector3.UP * 0.95, 0.16, 0.16, tint if i % 2 else Color("fbf6ea"), 8)
			body.tube(a, a + Vector3.UP * 0.95, 0.09, 0.09, Color("d8dce6"), 6)
		var top := _at(t, r, 1.0, side * half)
		_pylon(body, light, top - Vector3.UP * float(r.h), side, t, r, tint)
	for i in 10: # fronte dello scalino, a spicchi
		var x0 := lerpf(-half, half, i / 10.0); var x1 := lerpf(-half, half, (i + 1) / 10.0)
		var p := _at(t, r, 1.0, x0); var q := _at(t, r, 1.0, x1)
		_wall(body, p, q, (tint if i % 2 else Color("fbf6ea")), float(r.h))
	root.add_child(body.node(Materia.scene()))
	_arches(light, t, r)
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
		for side: float in [0.0, 1.0]:
			st.set_uv(Vector2(side, float(r.len) * y / rows))
			st.set_normal(Vector3.UP)
			st.add_vertex(_at(t, r, float(y) / rows, lerpf(-half, half, side)) + Vector3.UP * 0.05)
	for y in rows:
		for q: int in [0, 2, 1, 1, 2, 3]: st.add_index(y * 2 + q)
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	m.material_override = Shaders.make(PEDANA, Color("e8a53a"), false)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m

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

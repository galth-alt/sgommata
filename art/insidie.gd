class_name Insidie
## Cio' che si scavalca in volo sotto una rampa da salto (campo `sotto` della rampa): ruscello, canale di mare, vasca della fabbrica, spuntoni. Chi non vola ci passa dentro.
## Dove comincia e quanto e' lunga lo decide TrackPath.trap, che serve anche alla guida: qui si disegna soltanto.

const COLORS := { ## acqua bassa, acqua alta, quanto splende da sola
	"ruscello": [Color("58d6d0"), Color("1c5f96"), 0.30],
	"mare": [Color("5cf0e0"), Color("0f86c8"), 0.10],
	"vasca": [Color("d8ff4a"), Color("35c81f"), 1.0],
}
const OUTSIDE := 34.0 ## quanti metri il corso d'acqua prosegue fuori dalla pista

## UV: x = metri lungo la strada, y = metri nel verso della corrente. COLOR.r = 1 dove l'acqua cade.
const ACQUA := """
shader_type spatial;
render_mode cull_disabled, shadows_disabled;
uniform sampler2D tex : repeat_enable, filter_linear_mipmap;
uniform vec3 bassa : source_color;
uniform vec3 alta : source_color;
uniform vec3 aria : source_color;
uniform float splende = 0.0;
uniform float lunga = 16.0;
void fragment() {
	vec2 u = UV * 0.085;
	float a = texture(tex, u * vec2(1.0, 0.45) + vec2(0.0, -TIME * 0.10)).r;
	float b = texture(tex, u * vec2(2.1, 0.9) + vec2(0.37, -TIME * 0.17)).r;
	float onde = a * 0.6 + b * 0.4;
	float riva = min(UV.x, lunga - UV.x) - 0.2 - 1.1 * texture(tex, vec2(step(lunga * 0.5, UV.x) * 0.5, UV.y * 0.045)).r;
	vec3 c = mix(bassa, alta, smoothstep(0.2, 3.6, riva));
	float creste = smoothstep(0.56, 0.66, onde);
	float schiuma = max(smoothstep(0.75, 0.15, riva + (b - 0.5) * 1.1), COLOR.r * smoothstep(0.35, 0.6, b));
	c = mix(c, aria, 0.35 * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0));
	c += bassa * creste * 0.35;
	ALBEDO = mix(c, vec3(0.95, 1.0, 1.0), schiuma * (1.0 - splende * 0.6));
	EMISSION = (c * (0.5 + creste * 0.9) + bassa * schiuma * 0.5) * splende;
	ALPHA = smoothstep(0.0, 0.22, riva) * mix(0.82, 0.97, smoothstep(0.2, 2.5, riva));
	ROUGHNESS = 0.12;
	SPECULAR = 0.7;
}
"""

## Prima del paesaggio: niente case o alberi nel letto del ruscello.
static func reserve(land: Landscape, t: TrackPath) -> void:
	for r: Dictionary in t.ramps:
		if not r.under in ["ruscello", "mare"]: continue
		for side: float in [-1.0, 1.0]:
			for p in _course(t, r, side): land.spots.append(Vector3(p.x, p.z, TrackPath.TRAP_LEN * 0.5))

static func build(t: TrackPath, r: Dictionary, land: Landscape) -> Node3D:
	var root := Node3D.new()
	root.name = "Insidia"
	var k := MeshKit.new(); var g := MeshKit.new()
	if r.under == "spuntoni": _spikes(k, g, t, r)
	else:
		root.add_child(_water(t, r, land))
		if r.under == "vasca": _tank(k, g, t, r)
		else: _stones(k, t, r)
	root.add_child(k.node(Materia.scene()))
	if not g.idx.is_empty():
		var glow := g.node(MeshKit.glow())
		glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(glow)
	return root

## Punto sulla strada: d = metri dentro l'insidia.
static func _at(t: TrackPath, r: Dictionary, d: float, lat: float, up := 0.0) -> Vector3:
	return t.point(float(r.s) + TrackPath.TRAP_AT + d, lat) + Vector3.UP * up

## Il letto fuori dalla pista, dal muretto in la'; si ferma se incontra un altro pezzo di strada.
static func _course(t: TrackPath, r: Dictionary, side: float) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var here := float(r.s) + TrackPath.TRAP_AT + TrackPath.TRAP_LEN * 0.5
	var lat := t.main.limit + TrackView.WALL + 0.5
	var reach := TrackPath.TRAP_LEN * 0.5 + 2.0
	while lat < t.main.limit + OUTSIDE:
		var p := t.point(here, side * lat)
		for q in range(0, t.main.n, 3):
			if absf(wrapf(q * t.main.step - here, -t.length * 0.5, t.length * 0.5)) > 45.0 and Vector2(t.main.pts[q].x - p.x, t.main.pts[q].z - p.z).length() < t.main.limit + reach: return out
		for b in t.branches:
			for q in range(0, b.n, 3):
				if Vector2(b.pts[q].x - p.x, b.pts[q].z - p.z).length() < b.limit + reach: return out
		out.append(p)
		lat += 2.5
	return out

static func _water(t: TrackPath, r: Dictionary, land: Landscape) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var long := TrackPath.TRAP_LEN
	var edge := t.main.limit + TrackView.WALL * 0.5
	var rows: Array = [] # ogni riga e' una fila di punti lungo la strada
	for i in 13:
		var lat := lerpf(-edge, edge, i / 12.0)
		rows.append([range(9).map(func(q: int) -> Vector3: return _at(t, r, long * q / 8.0, lat, 0.07)), lat, 0.0])
	_sheet(st, rows, long)
	if r.under != "vasca":
		for side: float in [-1.0, 1.0]:
			var i := t.main.wrap_i(int((float(r.s) + TrackPath.TRAP_AT + long * 0.5) / t.main.step))
			rows = [[range(9).map(func(q: int) -> Vector3: return _at(t, r, long * q / 8.0, side * (edge + 0.3), -0.2)), edge, 1.0]]
			var lat := edge + 1.5
			for p in _course(t, r, side): # segue il terreno; il primo tratto e' una cascatella
				rows.append([range(9).map(func(q: int) -> Vector3:
					var v := p + t.main.tan[i] * long * (q / 8.0 - 0.5)
					v.y = land.relief.height_at(Vector2(v.x, v.z)) + 0.16
					return v), lat, 1.0 if rows.size() < 3 else 0.0])
				lat += 2.5
			if rows.size() > 1: _sheet(st, rows, long)
	st.generate_normals()
	var m := MeshInstance3D.new()
	m.name = "Acqua"
	m.mesh = st.commit()
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var look: Array = COLORS[r.under]
	var mat := Shaders.make(ACQUA, look[0], false)
	for q: Array in [["tex", Shaders.noise()], ["bassa", look[0]], ["alta", look[1]], ["splende", look[2]], ["aria", Color(t.data.look.orizzonte)], ["lunga", long]]: mat.set_shader_parameter(q[0], q[1])
	m.material_override = mat
	return m

static func _sheet(st: SurfaceTool, rows: Array, long: float) -> void:
	for i in rows.size() - 1:
		for q in 8:
			var quad := [[i, q], [i, q + 1], [i + 1, q + 1], [i + 1, q]]
			var flip: bool = ((rows[i][0][q + 1] - rows[i][0][q]) as Vector3).cross(rows[i + 1][0][q] - rows[i][0][q]).y > 0.0
			for w: int in ([0, 2, 1, 0, 3, 2] if flip else [0, 1, 2, 0, 2, 3]): # la faccia dritta guarda in alto
				var c: Array = quad[w]
				st.set_color(Color(rows[c[0]][2], 0, 0))
				st.set_uv(Vector2(long * c[1] / 8.0, rows[c[0]][1]))
				st.add_vertex(rows[c[0]][0][c[1]])

## Sponde: sassi grossi fuori dalla strada, ciottoli bassi dove passano le ruote.
static func _stones(k: MeshKit, t: TrackPath, r: Dictionary) -> void:
	var tones := [Color("8f8a86"), Color("a39c92"), Color("77767c")] if r.under == "ruscello" else [Color("d9c9a2"), Color("c4b088"), Color("efe3c4")]
	var wide := t.main.limit - 0.3
	var n := int(wide * 2.0 / 0.85)
	for row in 2:
		for i in n + 1:
			var lat := lerpf(-wide, wide, float(i) / n)
			var big := absf(lat) > t.main.half - 0.4
			var w := Forme.noise(Vector3(i * 1.7, row * 9.0, r.s))
			var size := (Vector3(1.5, 0.95, 1.3) if big else Vector3(0.85, 0.16, 0.7)) * (1.0 + 0.35 * w)
			k.blob(_at(t, r, (0.3 if row == 0 else TrackPath.TRAP_LEN - 0.3) + w * 0.5, lat, 0.03), size, Materia.di(tones[i % 3], Materia.ROCCIA), 0.75, Basis(Vector3.UP, i * 1.9), 8, 5)

## Vasca della fabbrica: bordo a strisce, bolle e tubi che la riempiono.
static func _tank(k: MeshKit, g: MeshKit, t: TrackPath, r: Dictionary) -> void:
	var half := t.main.limit - 0.2
	for d: float in [0.25, TrackPath.TRAP_LEN - 0.25]:
		for i in 16:
			var a := _at(t, r, d, lerpf(-half, half, i / 16.0), 0.08); var b := _at(t, r, d, lerpf(-half, half, (i + 1) / 16.0), 0.08)
			k.tube(a, b, 0.17, 0.17, Color("ffc928") if i % 2 else Color("23232e"), 8)
	for i in 34:
		var w := Forme.noise(Vector3(i * 3.1, 2.0, 5.0)); var z := Forme.noise(Vector3(1.0, i * 2.7, 8.0))
		g.blob(_at(t, r, TrackPath.TRAP_LEN * (0.5 + 0.40 * z), half * w * 0.9, 0.06), Vector3(1, 0.6, 1) * (0.28 + 0.4 * absf(z)), Color("eaff8a"), 1.0, Basis.IDENTITY, 8, 5)
	for side: float in [-1.0, 1.0]:
		for d: float in [4.0, 12.0]:
			var top := _at(t, r, d, side * (t.main.limit + 1.6), 2.2)
			var mouth := _at(t, r, d, side * (t.main.limit - 0.5), 1.5)
			k.tube(top - Vector3.UP * 4.5, top, 0.5, 0.5, Color("6b7290"), 10)
			k.blob(top, Vector3.ONE * 1.1, Color("8b93b4"), 1.0, Basis.IDENTITY, 10, 8)
			k.tube(top, mouth, 0.5, 0.56, Color("6b7290"), 10)
			g.tube(mouth, _at(t, r, d, side * (t.main.limit - 0.9), 0.05), 0.34, 0.42, Color("a8f03a"), 8)

## Spuntoni: file sfalsate che escono da una griglia. Di legno nel canyon, di bronzo fra le rovine.
static func _spikes(k: MeshKit, g: MeshKit, t: TrackPath, r: Dictionary) -> void:
	var wood: bool = t.data.look.scenario == "canyon"
	var base := Color("5a3a28") if wood else Color("4a463c")
	var body := Color("b9793f") if wood else Materia.di(Color("c08a34"), Materia.METALLO)
	var tip := Color("fff0cf") if wood else Materia.di(Color("ffe08a"), Materia.METALLO)
	var half := t.main.limit - 0.25
	var long := TrackPath.TRAP_LEN
	for i in 8: # fossa scura sotto le punte
		for side in 6:
			var a := lerpf(-half, half, side / 6.0); var b := lerpf(-half, half, (side + 1) / 6.0)
			var p := [_at(t, r, long * i / 8.0, a, 0.05), _at(t, r, long * (i + 1) / 8.0, a, 0.05), _at(t, r, long * (i + 1) / 8.0, b, 0.05), _at(t, r, long * i / 8.0, b, 0.05)]
			if ((p[1] - p[0]) as Vector3).cross(p[3] - p[0]).y > 0.0: p.reverse()
			k.quad(p[0], p[1], p[2], p[3], base.darkened(0.35 + 0.1 * ((i + side) % 2)))
	for d: float in [0.0, long]:
		k.tube(_at(t, r, d, -half, 0.06), _at(t, r, d, 0.0, 0.06), 0.2, 0.2, base.lightened(0.2), 8)
		k.tube(_at(t, r, d, 0.0, 0.06), _at(t, r, d, half, 0.06), 0.2, 0.2, base.lightened(0.2), 8)
		for side: float in [-1.0, 1.0]: g.blob(_at(t, r, d, side * half, 0.55), Vector3.ONE * 0.45, Color("ff4a2e"), 1.0, Basis.IDENTITY, 10, 7)
	var across := int(half * 2.0 / 1.45)
	for row in 10:
		for i in across:
			var lat := lerpf(-half + 0.6, half - 0.6, (i + (0.5 if row % 2 else 0.0)) / across)
			var w := Forme.noise(Vector3(i * 2.3, row * 1.9, 3.0))
			var lean := Basis(Vector3.RIGHT, w * 0.16) * Basis(Vector3.BACK, w * 0.13)
			var tall := 0.95 + 0.25 * w
			var at := Transform3D(lean, _at(t, r, 1.0 + row * (long - 2.0) / 9.0, lat, 0.04))
			k.lathe([Vector2(0.27, 0), Vector2(0.17, tall * 0.6)], body, at, 7)
			k.lathe([Vector2(0.17, tall * 0.6), Vector2(0, tall)], tip, at, 7)

class_name Luci
## Cose che si illuminano da sole: fari e stop dei kart, aloni sull'asfalto, rampe, bordi al neon. Il bagliore (bloom) fa il resto, ma solo dove il colore supera il bianco.

const FARO := 30 ## codici nell'alfa del vertice, come in Materia
const STOP := 31
const BUIE := ["alberi", "fabbrica"] ## piste dove i fari si accendono davvero

const KART := """
shader_type spatial;
render_mode unshaded;
varying flat int k;
instance uniform float frena = 0.0;
void vertex() { k = int(COLOR.a * 255.0 + 0.5); }
void fragment() {
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	if (k == 30) ALBEDO = c * 1.9;
	else if (k == 31) ALBEDO = mix(c * 0.85, vec3(2.0, 0.16, 0.08), frena);
	else ALBEDO = c * 1.7;
}
"""

## Macchia di luce a terra: davanti (fari) o sotto il kart (derapata, scatto).
const ALONE := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
instance uniform vec4 tinta : source_color = vec4(1.0);
instance uniform float forza = 0.0;
instance uniform float fascio = 0.0;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float tondo = pow(clamp(1.0 - length(p), 0.0, 1.0), 1.6);
	float x = abs(p.x); float y = 1.0 - UV.y; // fascio: due coni che si allargano allontanandosi dal muso
	float cono = smoothstep(0.30 + y * 0.42, 0.0, abs(x - 0.16 - y * 0.1)) * smoothstep(1.0, 0.72, x) * smoothstep(0.0, 0.3, y) * pow(1.0 - y, 1.6);
	ALBEDO = tinta.rgb;
	ALPHA = mix(tondo, cono, fascio) * forza;
}
"""

## Striscia dello scatto: frecce che scorrono in avanti. UV: x di traverso in metri, y lungo la rampa in metri.
const RAMPA := """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec3 tinta : source_color = vec3(0.19, 0.82, 0.38);
void fragment() {
	float f = fract((UV.y - abs(fract(UV.x * 0.3125) - 0.5) * 2.2) * 0.42 - TIME * 1.35);
	float riga = smoothstep(0.02, 0.10, f) * smoothstep(0.52, 0.44, f);
	float bordo = smoothstep(0.35, 0.15, UV2.x);
	vec3 c = pow(tinta, vec3(1.15));
	ALBEDO = mix(c * 0.16 + vec3(0.02), c * 2.0 + vec3(0.12), max(riga, bordo));
}
"""
static var _kart: ShaderMaterial
static var _plane: PlaneMesh

static func kart() -> ShaderMaterial:
	if _kart == null:
		_kart = Shaders.make(KART, Color.WHITE, false)
	return _kart

static func halo(size: Vector2, at: Vector3, beam := false) -> MeshInstance3D:
	if _plane == null:
		_plane = PlaneMesh.new()
		_plane.size = Vector2.ONE
		_plane.material = Shaders.make(ALONE, Color(1, 1, 1, 0.1), false)
	var m := MeshInstance3D.new()
	m.mesh = _plane
	m.scale = Vector3(size.x, 1.0, size.y)
	m.position = at
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.set_instance_shader_parameter("fascio", 1.0 if beam else 0.0)
	m.visible = false
	return m

static func light(m: MeshInstance3D, c: Color, strength: float) -> void:
	m.visible = strength > 0.02
	if m.visible:
		m.set_instance_shader_parameter("tinta", c)
		m.set_instance_shader_parameter("forza", strength)

## Tappeto di frecce luminose per le strisce dello scatto (mid = quanto sono spostate di lato). Le rampe sono in Trampolino.
static func ramp(t: TrackPath, s: float, l: float, half: float, mid := 0.0, tint := Color("30d060")) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := maxi(4, int(l / 1.2))
	const COLS := 6
	for y in rows + 1:
		for x in COLS + 1:
			var lat := lerpf(-half, half, float(x) / COLS)
			st.set_uv(Vector2(lat, l * y / rows))
			st.set_uv2(Vector2(half - absf(lat), 0.0))
			st.set_normal(Vector3.UP)
			st.add_vertex(t.point(s + l * y * 0.999 / rows, mid + lat) + Vector3(0, 0.05, 0))
	for y in rows:
		for x in COLS:
			var i := y * (COLS + 1) + x
			for q: int in [i, i + COLS + 1, i + 1, i + 1, i + COLS + 1, i + COLS + 2]:
				st.add_index(q)
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	m.material_override = Shaders.make(RAMPA, tint, false)
	(m.material_override as ShaderMaterial).set_shader_parameter("tinta", tint)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m

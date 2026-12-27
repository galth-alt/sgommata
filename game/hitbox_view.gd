class_name HitboxView
extends MeshInstance3D
## Strumento per chi sviluppa: disegna le forme di collisione vere sopra la gara. F3 oppure -- --hitbox. Nelle versioni distribuite non esiste:
## Race la crea solo se OS.is_debug_build().
## Verde: corpi dei kart. Azzurro: ruote. Giallo: cubi. Rosso: oggetti in pista. Arancio: ostacoli. Bianco: dove si ferma il centro del kart.

const LOOK := 60.0 ## oltre questa distanza non si disegna

var race: Race
var lines := ImmediateMesh.new()

static func asked() -> bool:
	return "--hitbox" in OS.get_cmdline_user_args()

func _init(r: Race) -> void:
	race = r
	mesh = lines
	visible = asked()
	cast_shadow = SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 16384.0
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.no_depth_test = true
	material_override = m

func _unhandled_key_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_F3:
		visible = not visible

func _process(_dt: float) -> void:
	if visible:
		draw()

func draw() -> void:
	var w := race.world
	var p := Catalog.phys
	var me := race.me().pos
	lines.clear_surfaces()
	lines.surface_begin(Mesh.PRIMITIVE_LINES)
	for k in w.karts:
		if k.pos.distance_to(me) > LOOK:
			continue
		var f := KartSim.dir(k.yaw)
		var side := Vector3(-f.z, 0, f.x)
		for e: float in [-1.0, 1.0]:
			_drum(k.pos + f * e * float(p.body_offset), float(p.body_radius), ItemHit.TALL, Color.GREEN)
			for x: float in [-1.0, 1.0]:
				var wheel := k.pos + f * e * float(p.wheel_base) + side * x * float(p.wheel_track)
				_line(wheel, wheel + Vector3.UP * 0.4, Color.CYAN)
	for b: Dictionary in w.items.boxes:
		if b.wait <= 0.0 and b.pos.distance_to(me) < LOOK:
			_drum(b.pos, ItemSystem.BOX_R, ItemSystem.BOX_TALL, Color.YELLOW)
	for t: Dictionary in race.things():
		if t.pos.distance_to(me) < LOOK:
			var it: Dictionary = Catalog.items[t.kind]
			_drum(t.pos, float(it.raggio), float(it.alto), Color.RED)
	for o: Dictionary in w.track.data.obstacles:
		var at := w.track.obstacle_pos(o, w.time)
		if at.distance_to(me) < LOOK:
			_drum(at, float(o.r), float(o.h), Color.ORANGE)
	for strip: TrackPath.Strip in [w.track.main] + w.track.branches:
		for i in (strip.n if strip.closed else strip.n - 1):
			if strip.pts[i].distance_to(me) > LOOK:
				continue
			var j := strip.wrap_i(i + 1)
			for x: float in [-1.0, 1.0]:
				_line(strip.pts[i] + strip.right[i] * x * strip.limit + Vector3.UP * 0.1, strip.pts[j] + strip.right[j] * x * strip.limit + Vector3.UP * 0.1, Color.WHITE)
	lines.surface_end()

func _line(a: Vector3, b: Vector3, c: Color) -> void:
	lines.surface_set_color(c)
	lines.surface_add_vertex(a)
	lines.surface_set_color(c)
	lines.surface_add_vertex(b)

## Cilindro: due cerchi e quattro spigoli.
func _drum(at: Vector3, r: float, tall: float, c: Color) -> void:
	for q in 16:
		var a := Vector3(cos(TAU * q / 16.0), 0, sin(TAU * q / 16.0)) * r
		var b := Vector3(cos(TAU * (q + 1) / 16.0), 0, sin(TAU * (q + 1) / 16.0)) * r
		_line(at + a, at + b, c)
		_line(at + a + Vector3.UP * tall, at + b + Vector3.UP * tall, c)
		if q % 4 == 0:
			_line(at + a, at + a + Vector3.UP * tall, c)

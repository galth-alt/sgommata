class_name KartView
extends Node3D
## Un kart in gara: modello, interpolazione, particelle, segni delle gomme.

const LEVELS: Array[Color] = [Color("4cc3ff"), Color("ff9a2e"), Color("d45cff")]
const GROUND := {"terra": "8d6a58", "sabbia": "e0c088", "neve": "ffffff", "ghiaccio": "dff4ff", "fuori": "9a8570", "taglio": "c09a68", "taglio_duro": "a98a62", "taglio_fango": "8f7350", "asfalto": "d8d8de"}

var sim: KartSim
var model := KartModel.new()
var powers: KartPowers ## bolla, gazzosa, discosfera, nuvola, panna
var offset := Vector3.ZERO ## correzione di rete da nascondere
var close: KartModel ## da vicino: tondo e con il contorno
var far: KartModel ## da lontano: pochi lati, senza contorno
var shade: MeshInstance3D ## ombra di contatto: tiene il kart a terra anche dove il sole non fa ombra e a qualita' bassa
var beam: MeshInstance3D ## fari sull'asfalto, solo sulle piste buie
var under: MeshInstance3D ## luce sotto il kart: derapata e scatto
var brake := 0.0 ## stop accesi 0..1, dedotto dalla velocita': vale anche per i kart degli altri telefoni
var _speed := 0.0
var lamps: Node3D ## lanterne del ritorno in pista, solo sulle piste sospese
var _tumble := Vector3.ZERO
var _lean := Vector2.ZERO
var outline := true ## contorno nero: solo da vicino
var near := true ## vicino alla camera: solo allora si emettono particelle
var hits := 0 ## contatori letti dalla gara per suoni e vibrazioni
var boosts := 0
var exits := 0
var lands := 0
var a := Transform3D()
var b := Transform3D()
var fx := {}
var steer := 0.0
var _yaw := 0.0
var _spin := 0.0
var _boost := 0.0
var _mini := 0.0
var _air := false
var _slow := 0.0
var _squash := 0.0
var _glow := 0.0
var _on := ""
var _level := -1

func setup(k: KartSim, ch: Dictionary, kart: Dictionary) -> void:
	sim = k
	close = model
	add_child(close)
	close.build(ch, kart)
	far = KartModel.new()
	add_child(far)
	far.build(ch, kart, false)
	far.visible = false
	shade = contact()
	add_child(shade)
	under = Luci.halo(Vector2(4.2, 5.0), Vector3(0, 0.06, 0.2))
	add_child(under)
	if sim.track.data.look.scenario in Luci.BUIE:
		beam = Luci.halo(Vector2(6.5, 13.0), Vector3(0, 0.07, -7.4), true)
		add_child(beam)
	if sim.track.open:
		lamps = Aurora.lanterns()
		lamps.visible = false
		add_child(lamps)
	for id: String in ["fumo", "scintille", "scia", "polvere", "detriti", "schizzi"]:
		var p := Fx.own(id, Vector3(0.65, 0.02, 0.1) if id != "scia" else Vector3(0.3, 0.1, 0.1), Fx.SCRAPS.get(sim.track.data.look.scenario, []) if id == "detriti" else [])
		p.position = Vector3(0, 0.15, 0.85)
		if id == "scia":
			p.position = Vector3(0, 0.5, 1.4)
		add_child(p)
		fx[id] = p
	powers = KartPowers.new()
	add_child(powers)
	powers.setup(self)
	_yaw = sim.yaw
	push()
	a = b

## Sceglie il modello da vicino o da lontano; le due soglie evitano che lampeggi.
func set_distance(d: float) -> void:
	near = d < 45.0
	var want := d < (42.0 if outline else 36.0)
	if want == outline:
		return
	outline = want
	var old := model
	model = close if want else far
	model.transform = old.transform
	model._roll = old._roll
	model._t = old._t
	old.visible = false
	model.visible = true

## Valgono anche per i kart degli altri telefoni, di cui si conosce solo la posizione.
func falling() -> bool:
	return sim.track.open and (sim.fall > 0.0 or (not sim.grounded and sim.pos.y < sim.loc.h - 0.8))

func rescued() -> bool:
	return sim.track.open and (sim.back > 0.0 or (not sim.grounded and sim.pos.y > sim.loc.h + 1.2 and sim.speed < 1.0))

func label(text: String) -> void:
	var l := Label3D.new()
	l.text = text
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = 64
	l.outline_size = 16
	l.pixel_size = 0.008
	l.position.y = 2.9
	add_child(l)

## Dopo ogni passo di fisica: tiene gli ultimi due stati per interpolare a 90/120 Hz.
func push() -> void:
	a = b
	var pitch := atan(sim.ground_vy / maxf(sim.speed, 5.0)) if sim.grounded else clampf(sim.vy * 0.02, -0.15, 0.2)
	b = Transform3D(Basis.from_euler(Vector3(pitch, sim.yaw, 0)), sim.pos + offset)
	if a.origin.distance_to(b.origin) > 10.0:
		a = b
	var rate := -wrapf(sim.yaw - _yaw, -PI, PI) * 60.0
	_yaw = sim.yaw
	steer = lerpf(steer, clampf(rate / 1.3, -1, 1), 0.2)
	if sim.spin > _spin + 0.2 or (sim.slow > 0.0 and _slow <= 0.0):
		hits += 1
	if sim.boost > 0.0 and _boost <= 0.0:
		boosts += 1
	if sim.mini > 0.0 and _mini <= 0.0:
		exits += 1
	if _air and sim.grounded:
		lands += 1
		_squash = 1.0
	var slowing := (_speed - sim.speed) * 60.0
	_speed = sim.speed
	brake = move_toward(brake, 1.0 if slowing > 5.0 and sim.spin <= 0.0 else 0.0, 0.16 if slowing > 5.0 else 0.06)
	_spin = sim.spin; _boost = sim.boost; _mini = sim.mini; _air = not sim.grounded; _slow = sim.slow

func draw_at(f: float, dt := 0.016) -> void:
	transform = a.interpolate_with(b, f)
	var boost := sim.boost > 0.0 or sim.mini > 0.0
	model.animate(dt, sim.speed, steer, sim.drift_amt * (0.5 + 0.5 * absf(steer)), boost, sim.finish_time >= 0.0)
	var twist := -sim.drift_amt * (0.065 + 0.1 * absf(steer))
	model.rotation.y = lerp_angle(model.rotation.y, twist, 1.0 - exp(-7.0 * dt)) if sim.spin <= 0.0 else sim.spin / float(Catalog.phys.spin_time) * TAU * 2.0
	if sim.track.open:
		var down := falling()
		if down: # capriola, e il kart rimpicciolisce nel vuoto
			_tumble += Vector3(5.2, 2.0, 3.4) * dt
			model.rotation = _tumble
		elif sim.grounded and sim.wheels_on() < 4: # in bilico: le ruote nel vuoto scendono, cosi' si capisce che si sta per cadere
			var out := signf(sim.loc.lat)
			var side := KartSim.dir(sim.yaw - PI / 2).dot(sim.loc.right) * out
			var nose := KartSim.dir(sim.yaw).dot(sim.loc.right) * out
			_lean = _lean.lerp(Vector2(-nose, -side) * 0.2, 1.0 - exp(-10.0 * dt))
		else:
			_lean = _lean.lerp(Vector2.ZERO, 1.0 - exp(-10.0 * dt))
		model.rotation.x = _lean.x if not down else model.rotation.x
		model.rotation.z = _lean.y if not down else model.rotation.z
		if not down and _tumble != Vector3.ZERO:
			_tumble = Vector3.ZERO
			model.rotation = Vector3.ZERO
		lamps.visible = rescued()
		if lamps.visible:
			lamps.rotation = Vector3(sin(Time.get_ticks_msec() * 0.003) * 0.06, lamps.rotation.y + dt * 0.5, 0)
	_squash = maxf(_squash - dt * 5.0, 0.0)
	var size := 0.75 if sim.slow > 0.0 else 1.0
	if falling():
		size *= clampf(1.0 + (sim.pos.y - sim.loc.h) * 0.022, 0.4, 1.0)
	var sq := sin(_squash * PI) * 0.16
	model.scale = model.scale.lerp(Vector3(size + sq, size - sq, size + sq), minf(12.0 * dt, 1.0))
	powers.draw(dt)
	var gap := maxf(sim.pos.y - sim.loc.h, 0.0)
	shade.visible = near and gap < 5.0 and not falling()
	shade.position.y = 0.045 - gap
	shade.scale = Vector3.ONE * (size + gap * 0.12)
	shade.set_instance_shader_parameter("forza", 0.62 / (1.0 + gap * 1.6))
	var slide := near and sim.rocket <= 0.0 and absf(sim.drift_amt) > 0.15 and sim.grounded
	fx.fumo.emitting = slide
	fx.scintille.emitting = slide and sim.drift_dir != 0 and sim.drift_level > 0
	fx.scia.emitting = near and boost
	if near:
		if model.lights:
			model.lights.set_instance_shader_parameter("frena", brake)
		var tint := Color("ff9a3a") if boost else (LEVELS[sim.drift_level - 1] if sim.drift_level > 0 else Color.WHITE)
		_glow = move_toward(_glow, (0.75 if boost else (0.5 if slide and sim.drift_level > 0 else 0.0)) if gap < 1.0 else 0.0, dt * 4.0)
		Luci.light(under, tint, _glow)
		if beam:
			Luci.light(beam, Color("fff0c4"), 0.3 if gap < 1.0 and not falling() else 0.0)
	else:
		under.visible = false
		if beam: beam.visible = false
	var s := surface()
	fx.polvere.emitting = near and sim.grounded and sim.rocket <= 0.0 and sim.speed > 7.0 and s != "asfalto" and s != "ghiaccio"
	var scene: String = sim.track.data.look.scenario
	var loose: bool = near and sim.grounded and sim.rocket <= 0.0 and s != "ghiaccio" and (s != "asfalto" or sim.track.data.surface != "asfalto")
	fx.detriti.emitting = loose and not sim.track.open and sim.speed > (8.0 if slide else 14.0)
	fx.schizzi.emitting = near and sim.grounded and sim.speed > 9.0 and (s in ["neve", "ghiaccio"] or (s == "fuori" and scene in ["scogli", "porto"]))
	if s != _on: # il colore si cambia solo quando cambia il fondo
		_on = s
		Fx.tint(fx.polvere, dust())
	if sim.drift_level != _level:
		_level = sim.drift_level
		Fx.tint(fx.scintille, LEVELS[_level - 1] if _level > 0 else Color.WHITE)

## La polvere ha il colore del fondo di quella pista, non uno uguale per tutte.
func dust() -> Color:
	var look: Dictionary = sim.track.data.look
	var s := surface()
	var base := Color(GROUND.get(s, "ffffff"))
	if s == "fuori" or s.begins_with("taglio"):
		return base.lerp(Color(look.suolo).lightened(0.3), 0.65)
	return base.lerp(Color(look.strada).lightened(0.3), 0.6) if s == "terra" else base

static var _shade: PlaneMesh

static func contact() -> MeshInstance3D:
	if _shade == null:
		_shade = PlaneMesh.new()
		_shade.size = Vector2(2.7, 3.5)
		_shade.material = Shaders.make("""
shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;
instance uniform float forza = 0.6;
void fragment() {
	vec2 p = abs(UV * 2.0 - 1.0);
	float d = length(max(p - vec2(0.42, 0.52), 0.0)) / 0.52;
	ALBEDO = vec3(0.02, 0.015, 0.04);
	ALPHA = pow(1.0 - clamp(d, 0.0, 1.0), 1.7) * forza;
}
""", Color(0, 0, 0, 0.4), false)
	var m := MeshInstance3D.new()
	m.mesh = _shade
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m

func surface() -> String:
	return sim.loc.surface

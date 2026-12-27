class_name KartView
extends Node3D
## Un kart in gara: modello, interpolazione, particelle, segni delle gomme.

const LEVELS: Array[Color] = [Color("4cc3ff"), Color("ff9a2e"), Color("d45cff")]
const GROUND := {"terra": "8d6a58", "sabbia": "e0c088", "neve": "ffffff", "ghiaccio": "dff4ff", "fuori": "9a8570", "taglio": "c09a68", "taglio_duro": "a98a62", "taglio_fango": "8f7350", "asfalto": "d8d8de"}

var sim: KartSim
var model := KartModel.new()
var bubble: MeshInstance3D
var offset := Vector3.ZERO ## correzione di rete da nascondere
var close: KartModel ## da vicino: tondo e con il contorno
var far: KartModel ## da lontano: pochi lati, senza contorno
var lamps: Node3D ## lanterne del ritorno in pista, solo sulle piste sospese
var _tumble := Vector3.ZERO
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

func setup(k: KartSim, ch: Dictionary, kart: Dictionary) -> void:
	sim = k
	close = model
	add_child(close)
	close.build(ch, kart)
	far = KartModel.new()
	add_child(far)
	far.build(ch, kart, false)
	far.visible = false
	if sim.track.open:
		lamps = Aurora.lanterns()
		lamps.visible = false
		add_child(lamps)
	for id: String in ["fumo", "scintille", "scia", "polvere"]:
		var p := Fx.make(id)
		p.position = Vector3(0, 0.15, 0.85)
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		p.emission_box_extents = Vector3(0.65, 0.02, 0.1) if id != "scia" else Vector3(0.3, 0.1, 0.1)
		if id == "scia":
			p.position = Vector3(0, 0.5, 1.4)
		add_child(p)
		fx[id] = p
	var g := MeshKit.new().blob(Vector3.ZERO, Vector3(3.1, 2.7, 3.4), Color(0.55, 0.9, 1.0), 1.0, Basis.IDENTITY, 20, 12)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.5, 0.88, 1.0, 0.2)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.05
	m.rim_enabled = true
	m.rim = 1.0
	m.rim_tint = 0.1
	bubble = g.node(m)
	bubble.position.y = 0.95
	bubble.visible = false
	add_child(bubble)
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
		elif _tumble != Vector3.ZERO:
			_tumble = Vector3.ZERO
			model.rotation = Vector3.ZERO
		lamps.visible = rescued()
		if lamps.visible:
			lamps.rotation = Vector3(sin(Time.get_ticks_msec() * 0.003) * 0.06, lamps.rotation.y + dt * 0.5, 0)
	_squash = maxf(_squash - dt * 5.0, 0.0)
	var size := 0.6 if sim.slow > 0.0 else 1.0
	if falling():
		size *= clampf(1.0 + (sim.pos.y - sim.loc.h) * 0.022, 0.4, 1.0)
	var sq := sin(_squash * PI) * 0.16
	model.scale = model.scale.lerp(Vector3(size + sq, size - sq, size + sq), minf(12.0 * dt, 1.0))
	bubble.visible = sim.shield > 0.0
	bubble.rotation.y += dt
	bubble.scale = Vector3.ONE * (1.0 + sin(Time.get_ticks_msec() * 0.006) * 0.03)
	var slide := near and absf(sim.drift_amt) > 0.15 and sim.grounded
	fx.fumo.emitting = slide
	fx.scintille.emitting = slide and sim.drift_dir != 0 and sim.drift_level > 0
	fx.scia.emitting = near and boost
	var s := surface()
	fx.polvere.emitting = near and sim.grounded and sim.speed > 7.0 and s != "asfalto" and s != "ghiaccio"
	fx.polvere.color = Color(GROUND.get(s, "ffffff"))
	fx.scintille.color = LEVELS[sim.drift_level - 1] if sim.drift_level > 0 else Color.WHITE

func surface() -> String:
	return sim.loc.surface

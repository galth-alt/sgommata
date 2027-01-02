class_name KartView
extends Node3D
## Un kart in gara: modello, interpolazione, particelle, segni delle gomme.

const LEVELS: Array[Color] = [Color("4cc3ff"), Color("ff9a2e"), Color("d45cff")]
const HOP := 0.26 ## altezza del saltino quando si preme il drift, in metri
const HOP_TIME := 0.24 ## e quanto dura, in secondi. Salta solo il disegno: guida, carica e rete non cambiano
const GROUND := {"terra": "8d6a58", "sabbia": "e0c088", "neve": "ffffff", "ghiaccio": "dff4ff", "fuori": "9a8570", "taglio": "c09a68", "taglio_duro": "a98a62", "taglio_fango": "8f7350", "asfalto": "d8d8de"}

var sim: KartSim
var model: KartModel ## quello che si vede: close o far
var stunt: StuntView ## ali e giravolte dei salti acrobatici
var powers: KartPowers ## bolla, gazzosa, discosfera, nuvola, panna
var offset := Vector3.ZERO ## correzione di rete da nascondere
var close: KartModel ## da vicino: tondo e con il contorno
var far: KartModel ## da lontano: pochi lati, senza contorno
var bodywork: Array[MeshInstance3D] = [] ## carrozzeria, ruote e pilota del modello leggero
var shade: MeshInstance3D ## ombra di contatto: tiene il kart a terra anche dove il sole non fa ombra e a qualita' bassa
var beam: MeshInstance3D ## fari sull'asfalto, solo sulle piste buie
var under: MeshInstance3D ## luce sotto il kart: derapata e scatto
var brake := 0.0 ## stop accesi 0..1, dedotto dalla velocita': vale anche per i kart degli altri telefoni
var _speed := 0.0
var lamps: Node3D ## lanterne del ritorno in pista, solo sulle piste sospese
var _tumble := Vector3.ZERO
var _lean := Vector2.ZERO
var outline := true ## contorno nero: non da lontano, dove sarebbe piu' sottile di un pixel
var fine := true ## modello pieno di dettagli: solo a pochi metri. Pesa 20 mila triangoli, l'altro 6 mila
var near := true ## vicino alla camera: solo allora si emettono particelle
var hits := 0 ## contatori letti dalla gara per suoni e vibrazioni
var boosts := 0
var exits := 0
var lands := 0
var a := Transform3D()
var b := Transform3D()
var fx := {}
var steer := 0.0
var roll := 0.0 ## quanto il kart pende di lato con la strada, in radianti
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
var hop := 0.0 ## saltino in corso: da 1 (stacco) a 0 (a terra)
var tag: Label3D ## nome di un amico
var _held := false
var _drift := 0

## bare = senza modello: lo portera' wear().
func setup(k: KartSim, ch: Dictionary, kart: Dictionary, bare := false) -> void:
	sim = k
	if not bare:
		close = KartModel.new()
		model = close
		add_child(close)
		close.build(ch, kart)
		far = KartModel.new()
		add_child(far)
		far.build(ch, kart, false)
		_casters()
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
	_greens()
	powers = KartPowers.new()
	add_child(powers)
	powers.setup(self)
	if sim.track.ramps.any(func(r: Dictionary) -> bool: return r.stunt):
		stunt = StuntView.new()
		add_child(stunt)
		stunt.setup(self, kart.colori)
	_yaw = sim.yaw
	push()
	a = b

## Il kart e' passato in un'altra mappa: questa vista prende il modello di quella di prima e ne continua il movimento.
func wear(old: KartView, into: Transform3D) -> void:
	old.powers.shed()
	for m: KartModel in [old.close, old.far]:
		m.reparent(self, false)
		m.position = Vector3.ZERO
	close = old.close; far = old.far; model = old.model
	bodywork = old.bodywork
	outline = old.outline; fine = old.fine; near = old.near
	brake = old.brake; steer = old.steer
	_speed = old._speed; _spin = old._spin; _boost = old._boost; _mini = old._mini; _slow = old._slow; _air = old._air
	_yaw = sim.yaw
	a = into * old.a
	b = into * old.b
	offset = b.origin - sim.pos if b.origin.distance_to(sim.pos) < 9.0 else Vector3.ZERO # strada piu' stretta: ci si sposta in fretta ma non di colpo
	show()

## Sceglie il modello da vicino o da lontano; le due soglie evitano che lampeggi.
func set_distance(d: float) -> void:
	near = d < 45.0
	var line := d < (42.0 if outline else 36.0)
	if line != outline:
		outline = line
		for m in bodywork:
			m.material_override = MeshKit.toon() if line else MeshKit.toon_far()
	var want := d < (17.0 if fine else 14.0)
	if want == fine:
		return
	fine = want
	var old := model
	model = close if want else far
	model.transform = old.transform
	model._roll = old._roll
	model._t = old._t
	close.visible = want
	_dress_far()

## Il modello leggero resta sempre in scena: quando si vede quello bello, lui fa soltanto l'ombra, che cosi' costa un terzo.
func _casters() -> void:
	for m: MeshInstance3D in close.find_children("*", "MeshInstance3D", true, false):
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for m: MeshInstance3D in far.find_children("*", "MeshInstance3D", true, false):
		if m.material_override == MeshKit.toon_far():
			bodywork.append(m)
			m.material_override = MeshKit.toon()
	_dress_far()

func _dress_far() -> void:
	for m in bodywork:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if fine else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	if far.lights:
		far.lights.visible = not fine
	for f in far.flames:
		f.visible = false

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
	tag = l
	add_child(l)

## Dopo ogni passo di fisica: tiene gli ultimi due stati per interpolare a 90/120 Hz.
func push() -> void:
	a = b
	if stunt:
		stunt.push()
	var pitch := atan(sim.ground_vy / maxf(sim.speed, 5.0)) if sim.grounded else clampf(sim.vy * 0.02, -0.15, 0.2)
	var tilt := atan(sim.loc.bank * KartSim.dir(sim.yaw - PI / 2).dot(sim.loc.right)) if sim.grounded else 0.0
	roll = tilt if absf(tilt - roll) < 0.003 else lerpf(roll, tilt, 0.3)
	b = Transform3D(Basis.from_euler(Vector3(pitch, sim.yaw, roll)), sim.pos + offset)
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
	# di chi corre su un altro telefono non si conosce il tasto, ma si vede quando comincia la derapata
	var pressed := (sim.held_drift and not _held) or (sim.drift_dir != 0 and _drift == 0 and not sim.held_drift)
	if pressed and not _air and hop <= 0.0 and sim.glide <= 0.0 and sim.spin <= 0.0 and sim.rocket <= 0.0 and not falling():
		hop = 1.0
	_held = sim.held_drift
	_drift = sim.drift_dir
	if _air and sim.grounded and hop <= 0.0:
		lands += 1
		_squash = 1.0
	var slowing := (_speed - sim.speed) * 60.0
	_speed = sim.speed
	brake = move_toward(brake, 1.0 if slowing > 5.0 and sim.spin <= 0.0 else 0.0, 0.16 if slowing > 5.0 else 0.06)
	_spin = sim.spin; _boost = sim.boost; _mini = sim.mini; _air = not sim.grounded; _slow = sim.slow

func draw_at(f: float, dt := 0.016) -> void:
	transform = a.interpolate_with(b, f)
	if stunt:
		stunt.undo()
	var boost := sim.boost > 0.0 or sim.mini > 0.0 or sim.strip > 0.0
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
	if hop > 0.0:
		hop = maxf(hop - dt / HOP_TIME, 0.0)
		if hop <= 0.0:
			lands += 1
			_squash = 1.0
	model.position.y = HOP * 4.0 * hop * (1.0 - hop)
	_squash = maxf(_squash - dt * 5.0, 0.0)
	var size := 0.75 if sim.slow > 0.0 else 1.0
	if falling():
		size *= clampf(1.0 + (sim.pos.y - sim.loc.h) * 0.022, 0.4, 1.0)
	var sq := sin(_squash * PI) * 0.16
	model.scale = model.scale.lerp(Vector3(size + sq, size - sq, size + sq), minf(12.0 * dt, 1.0))
	if stunt:
		stunt.draw(dt)
	if fine:
		far.transform = model.transform
	powers.draw(dt)
	var over := maxf(sim.pos.y - sim.loc.h, 0.0)
	var gap := over + model.position.y if hop > 0.0 else over
	shade.visible = near and gap < 5.0 and not falling()
	shade.position.y = 0.045 - over # il saltino alza il modello, non il kart
	shade.scale = Vector3.ONE * (size + gap * 0.12)
	shade.set_instance_shader_parameter("forza", 0.62 / (1.0 + gap * 1.6))
	var slide := near and sim.rocket <= 0.0 and absf(sim.drift_amt) > 0.15 and sim.grounded and hop <= 0.0
	fx.fumo.emitting = slide
	fx.scintille.emitting = slide and sim.drift_dir != 0 and sim.drift_level > 0
	fx.scia.emitting = near and (boost or sim.stunt_t > 0.0)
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
	fx.polvere.emitting = near and sim.grounded and sim.rocket <= 0.0 and sim.speed > 7.0 and not s in ["asfalto", "ghiaccio", "acqua"]
	var scene: String = sim.track.data.look.scenario
	var loose: bool = near and sim.grounded and sim.rocket <= 0.0 and not s in ["ghiaccio", "acqua", "spuntoni"] and (s != "asfalto" or sim.track.data.surface != "asfalto")
	fx.detriti.emitting = loose and not sim.track.open and sim.speed > (8.0 if slide else 14.0)
	fx.schizzi.emitting = near and sim.grounded and sim.speed > 9.0 and (s in ["neve", "ghiaccio", "acqua"] or (s == "fuori" and scene in ["scogli", "porto"]))
	var off := s == "fuori" or s.begins_with("taglio")
	if fx.has("prato"):
		fx.prato.emitting = loose and off and sim.speed > 6.0
	if fx.has("foglie"):
		fx.foglie.emitting = near and sim.grounded and not off and sim.speed > 16.0
	if s != _on: # il colore si cambia solo quando cambia il fondo
		_on = s
		Fx.tint(fx.polvere, dust())
	if sim.drift_level != _level:
		_level = sim.drift_level
		Fx.tint(fx.scintille, LEVELS[_level - 1] if _level > 0 else Color.WHITE)

## Dove cresce l'erba le ruote alzano fili e petali; dove cadono le foglie, il kart le solleva passando. Stessi colori del prato.
func _greens() -> void:
	var look: Dictionary = Prato.LOOKS.get(sim.track.data.look.scenario, {})
	if look.is_empty() or int(Settings.v.quality) == 0:
		return
	for q: Array in [["prato", look.get("erba", [0, []])[1] + look.get("fiore", [0, []])[1]], ["foglie", look.get("foglia", [0, []])[1]]]:
		if q[1].is_empty() or q[0] == "prato" and int(look.erba[0]) < 80:
			continue
		var p := Fx.make(q[0], Vector3(0.8, 0.05, 0.4), q[1])
		p.position = Vector3(0, 0.15, 0.7)
		add_child(p)
		fx[q[0]] = p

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

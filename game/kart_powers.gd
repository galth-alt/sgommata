class_name KartPowers
extends Node3D
## Cio' che gli oggetti fanno vedere addosso a un kart: Bolla, Gazzosa, Discosfera, nuvola del Temporale, panna. Legge KartSim e non lo cambia.
## I modelli si costruiscono una volta sola e si condividono; i nodi nascono quando servono.

const BUBBLE := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;
varying vec3 o;
void vertex() { o = VERTEX; VERTEX += NORMAL * 0.05 * sin(TIME * 5.0 + VERTEX.y * 3.0 + VERTEX.x * 2.0); }
void fragment() {
	float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.4);
	vec3 rainbow = 0.55 + 0.45 * cos(6.283 * (vec3(0.0, 0.33, 0.67) + rim * 0.9 + o.y * 0.25 + TIME * 0.12));
	float shine = smoothstep(0.93, 0.98, dot(NORMAL, normalize(vec3(-0.45, 0.65, 0.6))));
	ALBEDO = mix(mix(vec3(0.62, 0.92, 1.0), rainbow, 0.55), vec3(1.0), shine);
	ALPHA = clamp(0.05 + rim * 0.8 + shine * 0.8, 0.0, 0.9);
}
"""
## Macchie di luce colorata che scorrono sul kart, come sotto una sfera a specchi.
const DISCO := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;
varying vec3 o;
void vertex() { o = VERTEX; }
void fragment() {
	vec2 u = vec2(atan(o.x, o.z) * 2.5 + TIME * 1.6, o.y * 5.0 - TIME * 0.8);
	float spot = smoothstep(0.42, 0.2, length(fract(u) - 0.5));
	float h = fract(sin(dot(floor(u), vec2(12.9, 78.2))) * 43758.5);
	vec3 c = 0.5 + 0.5 * cos(6.283 * (vec3(0.0, 0.33, 0.67) + h + TIME * 0.25));
	ALBEDO = c * (spot * 0.7 + pow(1.0 - abs(dot(NORMAL, VIEW)), 2.0) * 0.6);
}
"""
static var _made := {} ## nome -> [Mesh, Material]

var view: KartView
var sim: KartSim
var parts := {}
var sparks: GPUParticles3D
var fizz: GPUParticles3D
var riding := false
var glowing := false
var _t := 0.0

func setup(v: KartView) -> void:
	view = v
	sim = v.sim
	for id in ["bolla", "bottiglia", "sfera", "nuvola", "fulmine", "panna"]: # in anticipo: costruirli in gara darebbe uno scatto
		_model(id)

func draw(dt: float) -> void:
	_t += dt
	var warn: float = Catalog.phys.star_warn
	_show("bolla", self, sim.shield > 0.0)
	if sim.shield > 0.0:
		parts.bolla.position.y = 0.95
		parts.bolla.scale = Vector3.ONE * (1.0 + sin(_t * 6.0) * 0.03)
	var on := sim.star > warn or (sim.star > 0.0 and fmod(_t * 5.0, 1.0) > 0.45) # verso la fine lampeggia
	_light(on)
	_show("sfera", self, on)
	if on:
		parts.sfera.position.y = 2.75 + sin(_t * 4.0) * 0.08
		parts.sfera.rotation.y = _t * 3.0
	if sim.star > 0.0 and sparks == null:
		sparks = _emitter("stelline", Vector3(0, 0.9, 0))
	if sparks:
		sparks.emitting = sim.star > 0.0 and view.near
	_ride(sim.rocket > 0.0)
	if riding:
		parts.bottiglia.position = Vector3(0, 0.72 + sin(_t * 17.0) * 0.04, 0)
		parts.bottiglia.rotation.z = sin(_t * 9.0) * 0.12
	if fizz:
		fizz.emitting = riding and view.near
	var cloud := sim.slow > 0.0
	_show("nuvola", self, cloud)
	_show("fulmine", self, cloud and fmod(_t * 2.3, 1.0) < 0.16)
	if cloud:
		parts.nuvola.position = Vector3(sin(_t * 1.8) * 0.12, 2.5, 0)
		if parts.has("fulmine"):
			parts.fulmine.position = Vector3(0, 1.45, 0)
	_show("panna", view.model.head, sim.cream > 0.0)
	if sim.cream > 0.0:
		if parts.panna.get_parent() != view.model.head: # il kart ha cambiato modello con la distanza
			parts.panna.reparent(view.model.head, false)
		parts.panna.scale = Vector3.ONE * clampf(sim.cream, 0.35, 1.0)

func _show(id: String, to: Node3D, on: bool) -> void:
	if on and not parts.has(id):
		var m := MeshInstance3D.new()
		m.mesh = _model(id)[0]
		m.material_override = _model(id)[1]
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		to.add_child(m)
		parts[id] = m
	if parts.has(id):
		parts[id].visible = on

func _emitter(id: String, at: Vector3) -> GPUParticles3D:
	var p := Fx.make(id)
	p.position = at
	add_child(p)
	return p

## Toglie dal modello tutto cio' che gli ha messo addosso: sta per passare a un'altra vista.
func shed() -> void:
	_light(false)
	if riding:
		_ride(false)
	if parts.has("panna"):
		parts.panna.free()
		parts.erase("panna")

func _light(on: bool) -> void:
	if on == glowing:
		return
	glowing = on
	var m: Material = _disco() if on else null
	for g: KartModel in [view.close, view.far]:
		for x: MeshInstance3D in g.find_children("*", "MeshInstance3D", true, false):
			x.material_overlay = m

static func _disco() -> Material:
	if not _made.has("disco"):
		_made.disco = Shaders.make(DISCO, Color(1, 1, 1, 0.2), false)
	return _made.disco

## Il kart diventa una bottiglia di gazzosa con il pilota a cavalcioni.
func _ride(on: bool) -> void:
	_show("bottiglia", self, on)
	if on == riding:
		return
	riding = on
	if fizz == null:
		fizz = _emitter("spruzzo", Vector3(0, 0.75, 1.7))
		fizz.process_material.direction = Vector3(0, 0.15, 1)
	view.close.ride(on)
	view.far.ride(on)

static func _model(id: String) -> Array:
	if _made.has(id):
		return _made[id]
	var k := MeshKit.new()
	var mat: Material = MeshKit.toon()
	match id:
		"bolla":
			k.blob(Vector3.ZERO, Vector3(3.0, 2.7, 3.4), Color.WHITE, 1.0, Basis.IDENTITY, 28, 18)
			mat = Shaders.make(BUBBLE, Color(0.6, 0.9, 1.0, 0.25), false)
		"bottiglia": # collo in avanti, tappo a stella, etichetta e alette
			var t := Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3.ZERO)
			k.lathe([Vector2(0, -1.55), Vector2(0.5, -1.55), Vector2(0.58, -1.42), Vector2(0.58, 0.25), Vector2(0.52, 0.55), Vector2(0.27, 1.05), Vector2(0.23, 1.6), Vector2(0, 1.6)], Color("35c79a"), t, 24)
			k.lathe([Vector2(0.592, -0.95), Vector2(0.605, -0.9), Vector2(0.605, 0.0), Vector2(0.592, 0.05)], Color("fbf8f2"), t, 24)
			for z: float in [-1.0, 0.1]:
				k.ring(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0, -z)), 0.59, 0.035, Color("ff4d5e"))
			k.lathe([Vector2(0.27, 1.56), Vector2(0.31, 1.6), Vector2(0.27, 1.76), Vector2(0, 1.8)], Color("ffc93c"), t, 14)
			for i in 4:
				var u := Basis(Vector3.BACK, TAU * i / 4.0 + PI / 4.0)
				k.blob(u * Vector3(0, 0.78, 1.25), Vector3(0.12, 0.62, 0.7), Color("ff4d5e"), 0.6, u * Basis(Vector3.RIGHT, -0.5), 10, 7)
			for x: float in [-1.0, 1.0]: # stella dell'etichetta sui due fianchi
				for i in 5:
					var u := Basis(Vector3.RIGHT, TAU * i / 5.0)
					k.blob(Vector3(x * 0.6, 0, 0.45) + u * Vector3(0, 0.13, 0), Vector3(0.06, 0.26, 0.11), Color("ff4d5e"), 0.8, u, 8, 5)
		"sfera":
			k.blob(Vector3.ZERO, Vector3.ONE * 0.86, Color("6a5bd0"), 1.0, Basis.IDENTITY, 16, 10)
			var cols := [Color("ff6fc8"), Color("7be8ff"), Color("ffe27a"), Color("c7b0ff"), Color("8dffc4"), Color("ffffff")]
			for y in 6:
				var la := lerpf(-1.25, 1.25, (y + 0.5) / 6.0)
				var n := maxi(int(round(14 * cos(la))), 4)
				for x in n:
					var b := Basis(Vector3.UP, TAU * x / n) * Basis(Vector3.RIGHT, -la)
					var h := 0.075
					var c: Color = cols[(x * 5 + y * 7) % 6]
					var o := b * Vector3(0, 0, 0.445)
					k.quad(o + b * Vector3(-h, -h, 0), o + b * Vector3(-h, h, 0), o + b * Vector3(h, h, 0), o + b * Vector3(h, -h, 0), c)
			k.tube(Vector3(0, 0.42, 0), Vector3(0, 0.6, 0), 0.05, 0.05, Color("c9d0da"), 8)
			mat = MeshKit.glow()
		"nuvola":
			for q: Array in [[Vector3(-0.55, 0, 0), 0.75], [Vector3(0.55, 0, 0.05), 0.75], [Vector3(-0.15, 0.24, 0.05), 0.95], [Vector3(0.28, 0.2, -0.1), 0.85], [Vector3(0, -0.02, 0.2), 0.8]]:
				k.blob(q[0], Vector3(q[1], q[1] * 0.82, q[1]), Color("7484b4").lightened(0.12 * q[0].y * 4.0), 1.0, Basis.IDENTITY, 14, 10)
		"fulmine":
			var z := [Vector2(0.1, 0.8), Vector2(-0.2, 0.25), Vector2(0.06, 0.25), Vector2(-0.14, -0.35)]
			for i in 3:
				k.tube(Vector3(z[i].x, z[i].y, 0), Vector3(z[i + 1].x, z[i + 1].y, 0), 0.075, 0.05, Color("ffe44a"), 6)
			mat = MeshKit.glow()
		"panna":
			for q: Array in [[Vector3(0, 0.34, -0.36), 0.42], [Vector3(-0.22, 0.42, -0.26), 0.3], [Vector3(0.2, 0.24, -0.32), 0.3], [Vector3(0.05, 0.6, -0.12), 0.32], [Vector3(-0.12, 0.14, -0.36), 0.2]]:
				k.blob(q[0], Vector3(q[1] * 1.25, q[1], q[1] * 0.6), Color("fff6e6"), 1.0, Basis.IDENTITY, 12, 8)
			k.blob(Vector3(0.12, 0.72, -0.2), Vector3.ONE * 0.17, Color("e8243f"), 1.0, Basis.IDENTITY, 10, 7)
	_made[id] = [k.mesh(), mat]
	return _made[id]

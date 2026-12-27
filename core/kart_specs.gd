class_name KartSpecs
extends RefCounted
## Parametri fisici finali di una coppia pilota + kart.

var vmax: float
var accel: float
var turn: float
var mass: float
var turbo: float
var traction: float
var push := 1.0 ## 500 e 1000 cc: ripresa, freni e scatti crescono con la velocita', o servirebbe mezza pista per arrivarci e per fermarsi

static func make(character: Dictionary, kart: Dictionary, cc: String) -> KartSpecs:
	var p := Catalog.phys
	var s := KartSpecs.new()
	s.vmax = _mix(p.vmax, character, kart, "velocita") * float(p.cc[cc])
	s.accel = _mix(p.accel, character, kart, "accelerazione")
	s.turn = _mix(p.turn, character, kart, "maneggevolezza")
	s.mass = _mix(p.mass, character, kart, "peso")
	s.turbo = _mix(p.turbo_mult, character, kart, "miniturbo")
	s.traction = _mix(p.traction, character, kart, "trazione")
	s.push = float(p.cc_spinta.get(cc, 1.0))
	s.accel *= s.push
	s.turn *= float(p.cc_sterzo.get(cc, 1.0))
	return s

static func _mix(r: Array, a: Dictionary, b: Dictionary, k: String) -> float:
	return lerpf(r[0], r[1], ((float(a.stats[k]) + float(b.stats[k])) * 0.5 - 1.0) / 9.0)

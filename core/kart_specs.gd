class_name KartSpecs
extends RefCounted
## Parametri fisici finali di un kart. Il pilota e' solo aspetto: non conta.

var vmax: float
var accel: float
var turn: float
var mass: float
var turbo: float
var traction: float
var push := 1.0 ## 500 e 1000 cc: ripresa, freni e scatti crescono con la velocita', o servirebbe mezza pista per arrivarci e per fermarsi

static func make(kart: Dictionary, cc: String) -> KartSpecs:
	var p := Catalog.phys
	var s := KartSpecs.new()
	s.vmax = _stat(p.vmax, kart, "velocita") * float(p.cc[cc])
	s.accel = _stat(p.accel, kart, "accelerazione")
	s.turn = _stat(p.turn, kart, "maneggevolezza")
	s.mass = _stat(p.mass, kart, "peso")
	s.turbo = _stat(p.turbo_mult, kart, "miniturbo")
	s.traction = _stat(p.traction, kart, "trazione")
	s.push = float(p.cc_spinta.get(cc, 1.0))
	s.accel *= s.push
	s.turn *= float(p.cc_sterzo.get(cc, 1.0))
	return s

static func _stat(r: Array, kart: Dictionary, k: String) -> float:
	return lerpf(r[0], r[1], (float(kart.stats[k]) - 1.0) / 9.0)

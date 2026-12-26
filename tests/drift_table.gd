extends SceneTree
## Raggio di curva a 25 m/s al variare dello sterzo, normale e in drift.

static func rate(steer: float, drift: bool) -> float:
	var t := TrackPath.new(Catalog.tracks[0])
	var k := KartSim.new(KartSpecs.make(Catalog.characters[8], Catalog.karts[0], "150"), t)
	k.place(20.0, 0.0)
	var i := KartInput.new()
	i.gas = true
	i.drift = drift
	i.steer = 0.4 if drift else steer # si entra in drift con poco sterzo, poi si regola
	var tot := 0.0
	for q in 150:
		if q == 30:
			i.steer = steer
		k.speed = 25.0
		var y := k.yaw
		k.step(i, RaceWorld.DT)
		if q >= 90:
			tot += -wrapf(k.yaw - y, -PI, PI)
		k.pos = t.point(20.0); k.loc = t.loc_at(20.0); k.grounded = true if q > 40 else k.grounded
	return tot

func _init() -> void:
	Catalog.ensure()
	print("sterzo   normale       drift   (gradi/s, raggio)")
	for s in [-0.4, 0.0, 0.25, 0.5, 0.75, 1.0]:
		var a := rate(s, false)
		var b := rate(s, true)
		print("%5.2f   %4.0f %5s m   %4.0f %5s m" % [s, rad_to_deg(a), str(int(25.0 / absf(a))) if absf(a) > 0.02 else "-", rad_to_deg(b), str(int(25.0 / absf(b))) if absf(b) > 0.02 else "-"])
	quit()

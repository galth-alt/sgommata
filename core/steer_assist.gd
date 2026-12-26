class_name SteerAssist
## Aiuto leggero: vicino al bordo e puntando fuori, aggiunge un po' di sterzo verso la strada. Agisce sui comandi, quindi vale uguale in rete.

const POWER := 0.45

static func apply(k: KartSim, inp: KartInput) -> void:
	if k.loc.branch >= 0 or not k.grounded or k.speed < 8.0 or k.spin > 0.0:
		return
	for b in k.track.branches: # vicino a una scorciatoia non si intromette
		var into := fposmod(k.loc.s - b.from_s + 25.0, k.track.length)
		if into < 95.0:
			return
	var side := signf(k.loc.lat)
	var ahead := k.loc.lat + KartSim.dir(k.vyaw).dot(k.loc.right) * k.speed * 0.45
	var danger := clampf((absf(ahead) - k.loc.half * 0.72) / (k.loc.half * 0.5), 0, 1)
	if signf(ahead) != side or danger <= 0.0 or inp.steer * side > 0.8: # se insisti verso il bordo, comandi tu
		return
	inp.steer = clampf(inp.steer - side * danger * POWER, -1, 1)

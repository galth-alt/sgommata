class_name ItemHit
## Forme di collisione degli oggetti. Kart = due cerchi (muso e coda) alti TALL; oggetto = cilindro con raggio e altezza di data/items.json.
## Si confronta il percorso fatto nel passo, non solo il punto d'arrivo: cosi' nulla si attraversa, a nessuna velocita'.

const TALL := 1.4

## was = dove stava il kart al passo prima; p0 -> p1 = percorso della base dell'oggetto.
static func kart(k: KartSim, was: Vector3, p0: Vector3, p1: Vector3, r: float, tall: float) -> bool:
	var reach := r + float(Catalog.phys.body_radius)
	var f := KartSim.dir(k.yaw) * float(Catalog.phys.body_offset)
	return sweep(p0 - was - f, p1 - k.pos - f, reach, tall, TALL) or sweep(p0 - was + f, p1 - k.pos + f, reach, tall, TALL)

## a -> b = posizione della base del primo rispetto alla base del secondo. Vero se nel percorso i due cilindri si toccano, anche in altezza.
static func sweep(a: Vector3, b: Vector3, reach: float, tall_a: float, tall_b: float) -> bool:
	var d := b - a
	var qa := d.x * d.x + d.z * d.z
	var qb := a.x * d.x + a.z * d.z
	var qc := a.x * a.x + a.z * a.z - reach * reach
	var t0 := 0.0
	var t1 := 1.0
	if qa < 1e-9:
		if qc > 0.0:
			return false
	else:
		var disc := qb * qb - qa * qc
		if disc < 0.0:
			return false
		disc = sqrt(disc)
		t0 = maxf((-qb - disc) / qa, 0.0)
		t1 = minf((-qb + disc) / qa, 1.0)
		if t0 > t1:
			return false
	var y0 := a.y + d.y * t0
	var y1 := a.y + d.y * t1
	return minf(y0, y1) < tall_b and maxf(y0, y1) > -tall_a

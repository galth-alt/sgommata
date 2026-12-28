class_name ItemOdds
## Probabilita' degli oggetti. Quattro pesi per oggetto (dal primo all'ultimo) in data/items.json, corretti da distacchi, fase della gara e potenza.

## 0 = in testa, 1 = ultimo e staccato: decide quanto aiuto spetta.
static func need(w: RaceWorld, i: int) -> float:
	var o: Dictionary = Catalog.phys.odds
	var rank := w.order.find(i)
	if rank <= 0:
		return 0.0
	var k := w.karts[i]
	var place := float(rank) / maxf(w.karts.size() - 1, 4.0) # in pochi l'aiuto e' attenuato
	var gap := clampf((w.karts[w.order[0]].progress - k.progress) / float(o.distanza), 0.0, 1.0)
	var f := lerpf(place, gap, float(o.peso_distanza))
	if w.karts[w.order[rank - 1]].progress - k.progress > float(o.staccato):
		f += float(o.aiuto_staccato)
	return clampf(f, 0.0, minf(place + 0.35, 1.0)) # il secondo lontano non pesca come l'ultimo

static func weights(w: RaceWorld, i: int, sys: ItemSystem) -> PackedFloat32Array:
	if not w.only.is_empty(): # arene e gare a sorpresa: solo certi oggetti
		var few := PackedFloat32Array()
		for it: Dictionary in Catalog.items:
			few.append(float(w.only.get(it.id, 0.0)))
		return few
	if w.endless: # allenamento: nessun avversario, servono solo gli oggetti che fanno andare piu' forte
		var alone := PackedFloat32Array()
		for it: Dictionary in Catalog.items:
			alone.append(float(it.pesi[1]) + float(it.pesi[2]) if it.uso in ["turbo", "dorato", "lucente"] else 0.0)
		return alone
	var o: Dictionary = Catalog.phys.odds
	var k := w.karts[i]
	var f := need(w, i) * 3.0
	var a := mini(int(f), 2)
	var phase := clampf(k.progress / (w.track.length * w.laps()), 0.0, 1.0)
	var before: Dictionary = Catalog.items[sys.last[i]] if sys.last.get(i, -1) >= 0 else {}
	var out := PackedFloat32Array()
	for n in Catalog.items.size():
		var it: Dictionary = Catalog.items[n]
		var x := lerpf(it.pesi[a], it.pesi[a + 1], f - a)
		var strong := int(it.forza) >= 3
		if phase < float(it.get("dal", 0.0)) or w.time < float(sys.ready_at.get(n, -99.0)):
			x = 0.0
		if it.uso == "caccia" and (w.order[0] == i or sys.flying("caccia")):
			x = 0.0
		if it.uso in ["caccia", "rallenta"] and phase > float(o.finale):
			x *= float(o.meno_finale) # il traguardo non deve deciderlo un colpo all'ultimo istante
		if it.uso in ["caccia", "rallenta", "torta"] and w.karts.size() <= 3:
			x *= float(o.meno_pochi)
		if not before.is_empty():
			if before.id == it.id:
				x *= float(o.meno_ripetuto)
			elif strong and int(before.forza) >= 3:
				x *= float(o.meno_potenti)
		out.append(x)
	return out

static func pick(p: PackedFloat32Array, r: float) -> int:
	var tot := 0.0
	for x in p:
		tot += x
	r *= tot
	for n in p.size():
		r -= p[n]
		if r < 0.0:
			return n
	return 0

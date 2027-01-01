class_name Rilievi
## Dislivelli ("rilievi") e curve inclinate ("pieghe") di una pista: cambiano la quota della strada gia' campionata, mai il suo percorso in pianta.
## rilievi: {tipo, at, to, alto, n}: fra at e to (0..1 del giro) la quota si muove di `alto` metri, n volte; fuori resta com'era.
## "dirupo": si sale piano fino a `alto` metri sopra e negli ultimi `scarpata` metri si torna giu' di colpo: la cima va messa sotto una rampa.
## pieghe: {at, to, gradi, raccordo}: fra at e to la strada pende verso l'interno della curva; raccordo = metri per arrivarci e per tornare piatta.

const STEEPEST := 0.25 ## pendenza oltre la quale la discesa non spinge di piu': un dirupo non e' un turbo

static func apply(t: TrackPath) -> void:
	var m := t.main
	for r: Dictionary in t.data.get("rilievi", []):
		var from := float(r.at) * m.n
		var span := float(r.to) * m.n - from
		for i in range(ceili(from), floori(from + span) + 1):
			m.pts[m.wrap_i(i)].y += lift(r.tipo, (i - from) / span, float(r.alto), int(r.get("n", 1)), 1.0 - float(r.get("scarpata", 0.0)) / (span * m.step))
		if r.tipo == "gradoni":
			for q in int(r.n):
				t.lips.append((from + span * (q + (0.25 if float(r.alto) > 0.0 else 0.75)) / int(r.n)) * m.step)
	_slopes(t) # prima delle pieghe: l'ingresso in una curva inclinata non deve contare come salita
	for p: Dictionary in t.data.get("pieghe", []):
		_bank(m, float(p.at) * m.n, float(p.to) * m.n, tan(deg_to_rad(float(p.gradi))), float(p.raccordo) / m.step)

## Quota in piu' a x (0..1) dentro il tratto. Tutte partono e finiscono a zero.
static func lift(kind: String, x: float, a: float, n: int, top := 1.0) -> float:
	match kind:
		"dirupo": return a * (smoothstep(0.0, top, x) if x <= top else 1.0 - smoothstep(top, 1.0, x))
		"onde": return a * (1.0 - cos(x * TAU * n))
		"conca": return -a * 0.5 * (1.0 - cos(x * TAU * n))
		"gradoni": return a * asin(0.98 * sin(x * TAU * n)) / asin(0.98) # salite e discese dritte, creste nette
	return 0.0

static func _bank(m: TrackPath.Strip, from: float, to: float, amount: float, ease_: float) -> void:
	var turn := 0.0
	for i in range(int(from), int(to)):
		turn += m.curv[m.wrap_i(i)]
	for i in range(ceili(from - ease_), floori(to + ease_) + 1):
		var full := smoothstep(0.0, 1.0, clampf(minf(i - from, to - i) / ease_ + 1.0, 0.0, 1.0))
		var q := m.wrap_i(i)
		m.bank[q] = -signf(turn) * amount * full
		m.pts[q].y += amount * full * m.limit # il bordo interno resta alla quota del terreno, sale tutto il resto

static func _slopes(t: TrackPath) -> void:
	var m := t.main
	var back := int(float(Catalog.phys.pendenza.memoria) / m.step)
	t.slope.resize(m.n); t.fall.resize(m.n)
	for i in m.n:
		t.slope[i] = (m.pts[m.wrap_i(i + 2)].y - m.pts[m.wrap_i(i - 2)].y) / (4.0 * m.step)
		t.fall[i] = minf(maxf(maxf(-t.slope[i], (m.pts[m.wrap_i(i - back)].y - m.pts[i].y) / (back * m.step)), 0.0), STEEPEST)

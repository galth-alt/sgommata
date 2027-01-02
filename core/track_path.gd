class_name TrackPath
extends RefCounted
## Tracciato campionato a passo costante. Fonte unica di: altezza, bordi, superficie, avanzamento, linea IA.

const STEP := 2.0
const BRANCH_HALF := 3.2
const BRANCH_SHOULDER := 1.0

## Una striscia di strada: giro principale (chiuso) o scorciatoia (aperta).
class Strip:
	var pts := PackedVector3Array()
	var tan := PackedVector3Array()
	var right := PackedVector3Array()
	var curv := PackedFloat32Array() ## curvatura con segno, + = destra
	var bank := PackedFloat32Array() ## inclinazione di lato: metri di salita per ogni metro verso destra. pts sta al centro, gia' rialzato
	var n := 0
	var step := STEP
	var length := 0.0
	var closed := false
	var half := 8.0
	var limit := 10.0
	var from_s := 0.0 ## solo scorciatoie: tratto del giro che sostituiscono
	var span := 0.0
	var surface := ""

	func wrap_i(i: int) -> int:
		return posmod(i, n) if closed else clampi(i, 0, n - 1)

	func finish() -> void:
		n = pts.size()
		length = step * (n if closed else n - 1)
		tan.resize(n); right.resize(n); curv.resize(n); bank.resize(n)
		for i in n:
			var d := pts[wrap_i(i + 1)] - pts[wrap_i(i - 1)]
			d.y = 0.0
			tan[i] = d.normalized()
			right[i] = Vector3(-tan[i].z, 0, tan[i].x)
		for i in n:
			var a := tan[wrap_i(i - 2)]
			var b := tan[wrap_i(i + 2)]
			curv[i] = atan2(a.x * b.z - a.z * b.x, a.dot(b)) / (4.0 * step)

	## Quota del bordo basso: li' la strada sta dove starebbe senza inclinazione.
	func low(i: int) -> float:
		return pts[i].y - absf(bank[i]) * limit

	## La direzione verso destra seguendo l'asfalto inclinato: per ogni metro in piano sale di bank.
	func across(i: int) -> Vector3:
		return right[i] + Vector3.UP * bank[i]

	## Un punto a lat metri dal centro; oltre il muretto la quota resta quella del bordo.
	func side(i: int, lat: float) -> Vector3:
		return pts[i] + right[i] * lat + Vector3.UP * bank[i] * clampf(lat, -limit - 0.85, limit + 0.85)

## Risultato di una localizzazione; riusato per non allocare a ogni passo.
class Loc:
	var branch := -1 ## -1 = giro principale
	var i := 0 ## campione sulla striscia attuale
	var main_i := 0
	var s := 0.0 ## metri lungo il giro 0..length
	var lat := 0.0 ## + = destra
	var half := 0.0
	var limit := 0.0
	var h := 0.0
	var bank := 0.0
	var tan := Vector3.FORWARD
	var right := Vector3.RIGHT
	var surface := "asfalto"

var data: Dictionary
var main := Strip.new()
var branches: Array[Strip] = []
var length := 0.0
var open := false ## sospesa nel vuoto: niente bordi, si cade
var pads: Array = []
var ramps: Array = []
var hilly := false ## ha dislivelli o curve inclinate: solo qui le pendenze contano nella guida
var slope := PackedFloat32Array() ## pendenza del giro lungo il senso di marcia, + = salita
var fall := PackedFloat32Array() ## discesa che si sente: quella sotto le ruote o quella appena fatta
var lips := PackedFloat32Array() ## metri a cui stanno le creste dei gradoni: li' si stacca da terra

func _init(d: Dictionary) -> void:
	data = d
	main.closed = true
	open = d.get("sospesa", false)
	main.half = float(d.width) * 0.5
	main.limit = main.half + float(d.shoulder)
	var ctrl := PackedVector3Array()
	for p: Array in d.points:
		ctrl.append(Vector3(p[0], p[2], p[1]))
	_resample(main, _smooth_closed(ctrl))
	length = main.length
	hilly = d.has("rilievi") or d.has("pieghe")
	if hilly:
		Rilievi.apply(self)
	for r: Dictionary in d.ramps:
		ramps.append({"s": float(r.at) * length, "h": float(r.h), "len": float(r.len), "stunt": bool(r.get("salto", false)), "far": float(r.get("volo", 0.0)), "pull": float(r.get("gravita", 0.0)), "under": str(r.get("sotto", ""))})
	for sc: Dictionary in d.shortcuts:
		branches.append(make_branch(float(sc.from), float(sc.to), sc.get("surface", "taglio")))
	for p: Dictionary in d.pads:
		pads.append({"s": float(p.at) * length, "lat": float(p.lat), "w": float(p.w) * 0.5, "len": float(p.len)})

static func _smooth_closed(c: PackedVector3Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	var n := c.size()
	for i in n:
		for k in 24:
			out.append(c[i].cubic_interpolate(c[(i + 1) % n], c[posmod(i - 1, n)], c[(i + 2) % n], k / 24.0))
	return out

static func _resample(st: Strip, dense: PackedVector3Array) -> void:
	var src := dense.duplicate()
	if st.closed:
		src.append(src[0])
	var total := 0.0
	for i in src.size() - 1:
		total += _flat(src[i], src[i + 1])
	var cells := int(round(total / STEP))
	st.step = total / cells
	var want := 0.0
	var acc := 0.0
	var k := 0
	for c in (cells if st.closed else cells + 1):
		while k < src.size() - 2 and acc + _flat(src[k], src[k + 1]) < want:
			acc += _flat(src[k], src[k + 1])
			k += 1
		st.pts.append(src[k].lerp(src[k + 1], clampf((want - acc) / maxf(_flat(src[k], src[k + 1]), 1e-6), 0, 1)))
		want += st.step
	st.finish()

static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

## Scorciatoia = curva di Hermite fra due punti del giro, tangente all'ingresso e all'uscita.
func make_branch(from: float, to: float, surface: String, lay := true) -> Strip:
	var st := Strip.new()
	var a := main.wrap_i(int(from * main.n))
	var b := main.wrap_i(int(to * main.n))
	st.from_s = a * main.step
	st.span = fposmod((b - a) * main.step, main.length)
	st.half = BRANCH_HALF
	st.limit = BRANCH_HALF + BRANCH_SHOULDER
	st.surface = surface
	var pa := main.pts[a]
	var pb := main.pts[b]
	var m := _flat(pa, pb)
	var dense := PackedVector3Array()
	for k in 65:
		var t := k / 64.0
		var p := pa.bezier_interpolate(pa + main.tan[a] * m * 0.36, pb - main.tan[b] * m * 0.36, pb, t)
		p.y = lerpf(pa.y, pb.y, smoothstep(0, 1, t))
		dense.append(p)
	_resample(st, dense)
	if lay:
		_lay(st)
	return st

## Vicino al giro il taglio deve stare alla sua stessa quota, altrimenti i kart ci passano sotto: si raccorda solo quando e' ormai staccato.
func _lay(st: Strip) -> void:
	var a := int(st.from_s / main.step)
	var steps := int(st.span / main.step)
	var free := main.limit + st.half + 1.0
	for i in st.n:
		var p := st.pts[i]
		var near := _beside(p, a - 6, a + steps + 6)
		var best := _flat(p, main.pts[near])
		# la quota si prende a meta' fra il centro del taglio e il punto in cui tocca la strada: in discesa uno dei due farebbe uno scalino
		var q := main.pts[near]
		var gap := clampf((best - main.half + st.half) * 0.5, 0.0, st.limit) * 0.5
		near = _beside(p + st.right[i] * signf((q - p).dot(st.right[i])) * gap, a - 6, a + steps + 6)
		var h := main.side(near, (p - main.pts[near]).dot(main.right[near])).y + ramp_height(near * main.step)
		st.pts[i].y = lerpf(h, p.y, smoothstep(free, free + 14.0, best))
	for _pass in 3: # toglie gli scalini dove cambia il punto piu' vicino
		var y := PackedFloat32Array()
		for i in st.n:
			y.append((st.pts[st.wrap_i(i - 1)].y + st.pts[i].y * 2.0 + st.pts[st.wrap_i(i + 1)].y) / 4.0)
		for i in range(1, st.n - 1):
			st.pts[i].y = y[i]

## Il campione del giro piu' vicino in pianta, cercato fra due indici.
func _beside(p: Vector3, from: int, to: int) -> int:
	var best := INF
	var at := main.wrap_i(from)
	for k in range(from, to + 1):
		var i := main.wrap_i(k)
		var d := _flat(p, main.pts[i])
		if d < best:
			best = d
			at = i
	return at

func ramp_height(s: float) -> float:
	for r: Dictionary in ramps:
		var d := fposmod(s - (r.s - r.len), length)
		if d <= r.len:
			return r.h * d / r.len
	return 0.0

## Vero appena oltre la cima di una rampa da salto acrobatico.
func stunt_edge(s: float) -> bool:
	for r: Dictionary in ramps:
		if r.stunt and fposmod(s - r.s, length) < 5.0:
			return true
	return false

## Gravita' di chi plana partendo da una grande rampa, nei `volo` metri che la seguono; 0 = qui non ce n'e'.
func soar(s: float) -> float:
	for r: Dictionary in ramps:
		if r.far > 0.0 and fposmod(s - r.s, length) < r.far:
			return r.pull
	return 0.0

## Quota a cui si vola dopo la grande rampa, uguale a ogni cilindrata; -INF fuori da li'.
func flight_y(s: float) -> float:
	for r: Dictionary in ramps:
		var d := fposmod(s - r.s, length)
		if r.far > 0.0 and d < r.far:
			var t := d / float(Catalog.phys.stunt.velocita)
			return point(r.s).y - ramp_height(r.s) + r.h + float(Catalog.phys.stunt.lancio) * t - 0.5 * r.pull * t * t
	return -INF

## Vero se andando da a a b, in avanti, si passa sopra la cresta di un gradone.
func lip_between(a: float, b: float) -> bool:
	var go := wrapf(b - a, -length * 0.5, length * 0.5)
	for x in lips:
		if go > 0.0 and fposmod(x - a, length) < go:
			return true
	return false

func on_pad(s: float, lat: float) -> bool:
	for p: Dictionary in pads:
		if fposmod(s - p.s, length) <= p.len and absf(lat - p.lat) <= p.w:
			return true
	return false

const TRAP_AT := 8.0 ## l'insidia sotto un salto comincia a questi metri dalla cima della rampa: li' chi vola e' gia' alto
const TRAP_LEN := 16.0

## Cosa c'e' per terra sotto il volo (campo `sotto` della rampa); "" = niente.
func trap(s: float) -> String:
	for r: Dictionary in ramps:
		if r.under != "" and fposmod(s - r.s - TRAP_AT, length) <= TRAP_LEN:
			return r.under
	return ""

func surface_at(s: float) -> String:
	var under := trap(s)
	if under != "":
		return "spuntoni" if under == "spuntoni" else "acqua"
	for z: Dictionary in data.get("zones", []):
		if s >= float(z.at) * length and s <= float(z.to) * length:
			return z.surface
	return data.surface

func _nearest(st: Strip, p: Vector3, hint: int, win: int) -> int:
	var best := st.wrap_i(hint)
	var bd := INF
	var pts := st.pts
	var n := st.n
	var inside := hint - win >= 0 and hint + win < n # quasi sempre: niente giro da chiudere
	for k in range(hint - win, hint + win + 1):
		var i := k if inside else st.wrap_i(k)
		var q := pts[i]
		var d := Vector2(p.x - q.x, p.z - q.z).length_squared()
		if d < bd:
			bd = d
			best = i
	return best

func _fill(loc: Loc, st: Strip, i: int, p: Vector3) -> float:
	var d := p - st.pts[i]
	var along := clampf(d.dot(st.tan[i]) / st.step, -1.0, 1.0)
	var j := st.wrap_i(i + (1 if along >= 0.0 else -1))
	var w := absf(along) if j != i else 0.0
	loc.i = i
	loc.tan = st.tan[i].lerp(st.tan[j], w).normalized()
	loc.right = Vector3(-loc.tan.z, 0, loc.tan.x)
	loc.lat = (p - st.pts[i].lerp(st.pts[j], w)).dot(loc.right)
	loc.half = st.half
	loc.limit = st.limit
	loc.bank = lerpf(st.bank[i], st.bank[j], w)
	loc.h = lerpf(st.pts[i].y, st.pts[j].y, w) + loc.bank * clampf(loc.lat, -st.limit, st.limit)
	return i * st.step + along * st.step

## Aggiorna loc (usa il suo stato precedente come suggerimento: cosi i ponti non confondono i livelli).
func locate(loc: Loc, p: Vector3) -> void:
	var win := 4 if loc.branch < 0 else 14
	loc.main_i = _nearest(main, p, loc.main_i, win)
	var was := loc.branch
	var s := _fill(loc, main, loc.main_i, p)
	loc.branch = -1
	loc.s = fposmod(s, length)
	var ex_main := absf(loc.lat) - main.half
	for b in branches.size():
		var st := branches[b]
		var into := fposmod(loc.s - st.from_s + 10.0, length) - 10.0
		if was != b and (ex_main < 0.0 or into > st.span + 10.0):
			continue
		var g := int(clampf(into / st.span, 0, 1) * (st.n - 1))
		var bi := _nearest(st, p, g, 20)
		var ex := absf((p - st.pts[bi]).dot(st.right[bi])) - st.half
		var past := (p - st.pts[bi]).dot(st.tan[bi])
		if (bi == 0 and past < 0.0) or (bi == st.n - 1 and past > 0.0):
			continue
		# si passa da una striscia all'altra solo dove sull'altra ci si sta: altrimenti il suo bordo strapperebbe il kart di lato
		if was != b and ex > st.limit - st.half:
			continue
		if ex < ex_main + (0.5 if was == b else -0.5) or (was == b and ex_main > main.limit - main.half):
			var bs := _fill(loc, st, bi, p)
			loc.branch = b
			loc.s = fposmod(st.from_s + clampf(bs / st.length, 0, 1) * st.span, length)
			loc.main_i = main.wrap_i(int(loc.s / main.step))
			loc.surface = "fuori" if absf(loc.lat) > st.half else st.surface
			return
	loc.h += ramp_height(loc.s)
	loc.surface = "fuori" if ex_main > 0.0 else surface_at(loc.s)

## Localizza senza suggerimento, dato un punto noto del giro.
func loc_at(s: float, lat := 0.0) -> Loc:
	var loc := Loc.new()
	loc.main_i = main.wrap_i(int(fposmod(s, length) / main.step))
	locate(loc, point(s, lat))
	return loc

func point(s: float, lat := 0.0) -> Vector3:
	var f := fposmod(s, length) / main.step
	var i := main.wrap_i(int(f))
	var j := main.wrap_i(i + 1)
	var p := main.pts[i].lerp(main.pts[j], f - floorf(f)) + main.right[i].lerp(main.right[j], f - floorf(f)) * lat
	p.y += ramp_height(fposmod(s, length)) + lerpf(main.bank[i], main.bank[j], f - floorf(f)) * clampf(lat, -main.limit, main.limit)
	return p

## Un punto del giro, senza cercarlo: bastano i metri e la distanza dal centro.
static func spot(s: float, lat: float) -> Loc:
	var loc := Loc.new()
	loc.s = s
	loc.lat = lat
	return loc

## Metri percorsi sul taglio in cui si trova loc.
func along(loc: Loc) -> float:
	var st := branches[loc.branch]
	return fposmod(loc.s - st.from_s, length) / st.span * st.length

func branch_point(st: Strip, d: float, lat := 0.0) -> Vector3:
	var f := clampf(d / st.step, 0.0, st.n - 1.0)
	var i := int(f)
	var j := st.wrap_i(i + 1)
	return st.pts[i].lerp(st.pts[j], f - i) + st.right[i].lerp(st.right[j], f - i) * lat

## Vero se un kart che spinge verso l'esterno a meta' fra i campioni i e i+1 viene fermato dal bordo.
## E' la stessa regola della guida: chi disegna i muretti la usa per metterli dove ci si ferma davvero, e solo li'.
func walled(branch: int, i: int, side: float) -> bool:
	var st := main if branch < 0 else branches[branch]
	var j := st.wrap_i(i + 1)
	var loc := Loc.new()
	loc.branch = branch
	loc.main_i = i if branch < 0 else main.wrap_i(int((st.from_s + st.span * (i + 0.5) / (st.n - 1)) / main.step))
	locate(loc, st.pts[i].lerp(st.pts[j], 0.5) + st.right[i].lerp(st.right[j], 0.5) * side * (st.limit + 0.3))
	return absf(loc.lat) > loc.limit

## Posizione di un ostacolo: funzione pura del tempo di gara, quindi identica su tutti i telefoni senza sincronizzarla.
func obstacle_pos(o: Dictionary, time: float) -> Vector3:
	var p := point(float(o.at) * length, float(o.lat) + float(o.amp) * sin(TAU * time / float(o.period) + float(o.phase)))
	if o.get("aereo", false): # sta a cavallo della traiettoria di chi plana
		p.y = flight_y(float(o.at) * length) - float(o.h) * 0.5
	return p

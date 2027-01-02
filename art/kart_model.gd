class_name KartModel
extends Node3D
## Kart + pilota animabili: corpo, 4 ruote, testa, coda, fiamme. Il davanti e -Z.
## Modelli dedicati: Classico, Freccia, Teiera, Forgia; Rada, Magmo, Pinolo, Bruno. Gli altri usano la base comune con orecchie e colori propri.

# l'alfa e' la materia (Materia.GOMMA, METALLO, VERNICE)
const DARK := Color(0.137, 0.133, 0.169, Materia.GOMMA / 255.0)
const STEEL := Color(0.788, 0.816, 0.855, Materia.METALLO / 255.0)
const INK := Color("17131c")
const WHITE := Color("fbf8f2")

const EARS := {"scoiattolo": "punta", "lucciola": "antenne", "rondine": "ciuffo", "riccio": "aculei", "biscotto": "", "goccia": "ciuffo", "robottino": "antenne", "fauno": "corna", "lepre": "lunghe", "polpo": "tentacoli", "fantasma": "ciuffo", "fennec": "larghe", "astronauta": "", "pilota": "", "orso": "tonde", "golem": "", "talpa": "corona", "robot": "", "yeti": "corna", "granchio": "cappello"}

var body := Node3D.new() ## tutto cio che si inclina
var head := Node3D.new()
var driver := Node3D.new()
var tail: Node3D
var wheels: Array[Node3D] = [] ## AS AD PS PD: nodo che sterza, con dentro quello che gira
var flames: Array[Node3D] = []
var exhaust: Array[Vector3] = []
var lights: MeshInstance3D ## fari e stop
var lava: StandardMaterial3D ## solo Magmo: le crepe, piu' accese col turbo
var standing := false ## in piedi, senza kart: gambe, e braccia che si muovono (menu)
var arms: Array[Node3D] = [] ## sinistra e destra, solo in piedi: il perno e' la spalla
var legs: Array[Node3D] = []
var _cup := false ## kart senza schienale ma con un bordo tutto attorno (Teiera)
var _roll := 0.0
var _t := 0.0

## fine = la versione da vicino, con piu' lati; l'altra serve ai kart lontani.
func build(ch: Dictionary, ka: Dictionary, fine := true) -> KartModel:
	MeshKit.detail = [1.1, 1.35, 1.5][clampi(int(Settings.v.quality), 0, 2)] if fine else 0.7
	add_child(body)
	var k := MeshKit.new()
	var g := MeshKit.new()
	var a := Materia.di(Color(ka.colori[0]), Materia.VERNICE)
	var b := Materia.di(Color(ka.colori[1]), Materia.VERNICE)
	var seat := Vector3(0, 0.62, 0.22)
	var kind: String = {"teiera": "teiera", "locomotiva": "forgia", "monoposto": "freccia"}.get(ka.forma, "")
	if kind == "":
		kind = {"velocita": "freccia", "pesante": "largo", "fuoristrada": "alto"}.get(ka.categoria, "classico")
	_cup = kind == "teiera"
	match kind:
		"freccia": seat = _freccia(k, g, a, b)
		"teiera": seat = _teiera(k, g, a, b)
		"forgia": seat = _forgia(k, g, a, b)
		_: seat = _classico(k, g, a, b, kind)
	_put(body, k, MeshKit.toon())
	if not g.idx.is_empty():
		lights = g.node(Luci.kart())
		lights.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.add_child(lights)
	driver.position = seat
	body.add_child(driver)
	_driver(ch)
	for e in exhaust:
		var f := Node3D.new()
		f.position = e
		var out := MeshKit.new().lathe([Vector2(0.0, 0), Vector2(0.17, 0.1), Vector2(0.2, 0.28), Vector2(0.1, 0.75), Vector2(0, 1.15)], Color("ff7a1a"), Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3.ZERO), 10).node(MeshKit.flame())
		var inn := MeshKit.new().lathe([Vector2(0.0, 0), Vector2(0.1, 0.12), Vector2(0.1, 0.35), Vector2(0, 0.72)], Color("fff2a8"), Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0.02, 0.03)), 8).node(MeshKit.glow())
		f.add_child(out)
		f.add_child(inn)
		f.visible = false
		body.add_child(f)
		flames.append(f)
	MeshKit.detail = 1.0
	if not fine:
		for m: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
			if m.material_override == MeshKit.toon():
				m.material_override = MeshKit.toon_far()
	return self

static func _put(to: Node3D, k: MeshKit, m: Material) -> void:
	if not k.idx.is_empty():
		to.add_child(k.node(m))

func _wheel(at: Vector3, r: float, w: float, rim: Color, knob := false) -> void:
	var pivot := Node3D.new()
	pivot.position = at
	var spin := Node3D.new()
	pivot.add_child(spin)
	var side := Transform3D(Basis(Vector3.FORWARD, PI / 2), Vector3.ZERO)
	var k := MeshKit.new()
	k.lathe([Vector2(r * 0.55, -w / 2), Vector2(r * 0.86, -w / 2), Vector2(r, -w * 0.3), Vector2(r, w * 0.3), Vector2(r * 0.86, w / 2), Vector2(r * 0.55, w / 2)], DARK, side, 18)
	k.lathe([Vector2(0, -w * 0.42), Vector2(r * 0.56, -w * 0.42), Vector2(r * 0.6, -w * 0.5), Vector2(r * 0.6, w * 0.5), Vector2(r * 0.56, w * 0.42), Vector2(0, w * 0.42)], rim, side, 12)
	for i in 5: # razze: fanno vedere che la ruota gira
		var u := Basis(Vector3.RIGHT, TAU * i / 5)
		k.blob(u * Vector3(0, r * 0.32, 0), Vector3(w * 1.02, r * 0.42, r * 0.16), rim.darkened(0.45), 0.4, u, 8, 4)
	if knob:
		for i in 9:
			var u := Basis(Vector3.RIGHT, TAU * i / 9)
			k.blob(u * Vector3(0, r, 0), Vector3(w * 0.96, r * 0.2, r * 0.26), DARK.lightened(0.06), 0.3, u, 8, 4)
	if not knob and MeshKit.detail > 1.0: # tasselli del battistrada: solo nel modello da vicino
		for i in 12:
			var u := Basis(Vector3.RIGHT, TAU * i / 12)
			for x: float in [-1.0, 1.0]:
				k.blob(u * Vector3(x * w * 0.22, r * 0.985, x * r * 0.06), Vector3(w * 0.38, r * 0.1, r * 0.22), DARK.lightened(0.08), 0.3, u * Basis(Vector3.UP, x * 0.35), 6, 2)
	spin.add_child(k.node(MeshKit.toon()))
	pivot.set_meta("r", r)
	body.add_child(pivot)
	wheels.append(pivot)

func _volante(k: MeshKit, at: Vector3) -> void:
	k.ring(Transform3D(Basis(Vector3.RIGHT, 1.0), at), 0.2, 0.035, DARK)
	k.tube(at, at + Vector3(0, -0.2, -0.3), 0.03, 0.03, STEEL, 8)

func _classico(k: MeshKit, g: MeshKit, a: Color, b: Color, kind: String) -> Vector3:
	var up := 0.12 if kind == "alto" else 0.0
	var wd := 1.18 if kind == "largo" else 1.0
	k.blob(Vector3(0, 0.33 + up, 0.05), Vector3(1.0 * wd, 0.26, 1.9), a.darkened(0.25), 0.35)
	k.blob(Vector3(0, 0.46 + up, -0.62), Vector3(0.78 * wd, 0.42, 0.95), a, 0.6)
	k.blob(Vector3(0, 0.6 + up, -0.62), Vector3(0.24, 0.2, 0.9), b, 0.6)
	for x: float in [-1.0, 1.0]:
		k.blob(Vector3(x * 0.52 * wd, 0.44 + up, 0.12), Vector3(0.34, 0.34, 1.0), a, 0.5)
		k.blob(Vector3(x * 0.7 * wd, 0.45 + up, 0.12), Vector3(0.05, 0.14, 0.7), b, 0.4)
		k.blob(Vector3(x * 0.36, 0.52 + up, 0.86), Vector3(0.4, 0.3, 0.35), a.darkened(0.1), 0.5)
		k.tube(Vector3(x * 0.3, 0.42 + up, 0.85), Vector3(x * 0.3, 0.5 + up, 1.22), 0.1, 0.12, STEEL)
		k.blob(Vector3(x * 0.3, 0.5 + up, 1.215), Vector3(0.17, 0.17, 0.03), INK, 0.9)
		exhaust.append(Vector3(x * 0.3, 0.5 + up, 1.22))
		g.blob(Vector3(x * 0.26, 0.5 + up, -1.06), Vector3(0.17, 0.15, 0.08), Color(1.0, 0.953, 0.769, Luci.FARO / 255.0), 0.8, Basis.IDENTITY, 10, 6)
		g.blob(Vector3(x * 0.52 * wd, 0.55 + up, 1.0), Vector3(0.16, 0.1, 0.06), Color(1.0, 0.231, 0.188, Luci.STOP / 255.0), 0.6, Basis.IDENTITY, 8, 5)
	k.blob(Vector3(0, 0.32 + up, -1.12), Vector3(1.05 * wd, 0.16, 0.2), STEEL, 0.5)
	k.blob(Vector3(0, 0.8 + up, 0.62), Vector3(0.66, 0.7, 0.2), b.darkened(0.12), 0.5, Basis(Vector3.RIGHT, 0.18))
	k.blob(Vector3(0, 0.82 + up, 0.715), Vector3(0.4, 0.4, 0.1), a, 0.9, Basis(Vector3.RIGHT, 0.18))
	for x: float in [-1.0, 1.0]: # specchietti
		k.tube(Vector3(x * 0.44 * wd, 0.6 + up, -0.32), Vector3(x * 0.6 * wd, 0.82 + up, -0.3), 0.025, 0.02, STEEL, 6)
		k.blob(Vector3(x * 0.63 * wd, 0.86 + up, -0.3), Vector3(0.2, 0.13, 0.07), a, 0.6, Basis.IDENTITY, 10, 6)
		k.blob(Vector3(x * 0.63 * wd, 0.86 + up, -0.268), Vector3(0.15, 0.09, 0.03), STEEL.lightened(0.3), 0.6, Basis.IDENTITY, 8, 5)
	k.tube(Vector3(-0.56, 0.42 + up, -1.0), Vector3(0.56, 0.42 + up, -1.0), 0.045, 0.045, STEEL, 8) # tubo paracolpi
	if kind == "alto":
		for x: float in [-0.42, 0.42]:
			k.tube(Vector3(x, 0.55, 0.86), Vector3(x * 0.95, 1.75, 1.08), 0.05, 0.05, STEEL, 8) # indietro: teste grosse e code non lo toccano
		k.tube(Vector3(-0.4, 1.75, 1.08), Vector3(0.4, 1.75, 1.08), 0.05, 0.05, STEEL, 8)
	if kind == "largo":
		for x: float in [-0.62, 0.62]:
			k.tube(Vector3(x, 0.55, 0.7), Vector3(x, 1.15, 0.78), 0.09, 0.12, STEEL)
	_volante(k, Vector3(0, 0.92 + up, -0.22))
	var r := 0.4 if kind == "alto" else 0.33
	for z: float in [-0.68, 0.7]:
		for x: float in [-0.68, 0.68]:
			_wheel(Vector3(x * wd, r, z), r, 0.32 if z > 0.0 else 0.27, b, kind == "alto")
	return Vector3(0, 0.55 + up, 0.24)

func _freccia(k: MeshKit, g: MeshKit, a: Color, b: Color) -> Vector3:
	k.blob(Vector3(0, 0.3, 0.1), Vector3(0.8, 0.24, 2.0), b, 0.4)
	k.blob(Vector3(0, 0.44, -0.55), Vector3(0.5, 0.34, 1.7), a, 0.75)
	k.blob(Vector3(0, 0.42, 0.55), Vector3(0.95, 0.4, 1.0), a, 0.6)
	k.blob(Vector3(0, 0.56, -0.75), Vector3(0.14, 0.14, 1.1), b, 0.7)
	k.blob(Vector3(0, 0.22, -1.32), Vector3(1.5, 0.07, 0.36), a, 0.3)
	k.blob(Vector3(0, 0.27, -1.24), Vector3(1.2, 0.05, 0.2), b, 0.3)
	for x: float in [-1.0, 1.0]:
		k.blob(Vector3(x * 0.74, 0.32, -1.3), Vector3(0.06, 0.26, 0.42), b, 0.35)
		k.blob(Vector3(x * 0.44, 0.95, 1.02), Vector3(0.05, 0.42, 0.34), b, 0.35)
		k.tube(Vector3(x * 0.2, 0.48, 0.9), Vector3(x * 0.22, 0.54, 1.28), 0.09, 0.12, STEEL)
		k.blob(Vector3(x * 0.22, 0.54, 1.275), Vector3(0.17, 0.17, 0.03), INK, 0.9)
		exhaust.append(Vector3(x * 0.22, 0.54, 1.28))
		for z: float in [-0.8, 0.72]:
			k.tube(Vector3(x * 0.2, 0.36, z), Vector3(x * 0.6, 0.36, z), 0.035, 0.035, STEEL, 8)
		g.blob(Vector3(x * 0.36, 0.52, 1.03), Vector3(0.16, 0.08, 0.06), Color(1.0, 0.231, 0.188, Luci.STOP / 255.0), 0.5, Basis.IDENTITY, 8, 5)
	k.blob(Vector3(0, 1.17, 1.05), Vector3(1.0, 0.07, 0.42), a, 0.3, Basis(Vector3.RIGHT, -0.15))
	k.blob(Vector3(0, 1.03, 0.98), Vector3(0.9, 0.05, 0.24), b, 0.3, Basis(Vector3.RIGHT, -0.1))
	k.blob(Vector3(0, 0.78, 0.66), Vector3(0.4, 0.5, 0.5), a, 0.7)
	_volante(k, Vector3(0, 0.84, -0.18))
	for z: float in [-0.8, 0.72]:
		for x: float in [-0.74, 0.74]:
			_wheel(Vector3(x, 0.36, z), 0.36 if z > 0.0 else 0.32, 0.4 if z > 0.0 else 0.3, a)
	return Vector3(0, 0.46, 0.2)

func _teiera(k: MeshKit, g: MeshKit, a: Color, b: Color) -> Vector3:
	k.blob(Vector3(0, 0.26, 0), Vector3(0.95, 0.18, 1.6), b.darkened(0.2), 0.4)
	k.lathe([Vector2(0.45, 0.22), Vector2(0.68, 0.34), Vector2(0.8, 0.58), Vector2(0.74, 0.8), Vector2(0.58, 0.95), Vector2(0.55, 1.0), Vector2(0.5, 0.96), Vector2(0.46, 0.7)], a, Transform3D(Basis.from_scale(Vector3(0.92, 1, 1.1)), Vector3(0, 0, 0.08)), 22)
	k.ring(Transform3D(Basis.from_scale(Vector3(0.92, 1, 1.1)), Vector3(0, 0.6, 0.08)), 0.79, 0.045, b)
	k.ring(Transform3D(Basis.from_scale(Vector3(0.92, 1, 1.1)), Vector3(0, 0.98, 0.08)), 0.55, 0.04, b)
	for i in 7: # pallini decorativi
		var u := Basis(Vector3.UP, TAU * i / 7 + 0.2) * Vector3(0, 0, 0.76)
		k.blob(Vector3(u.x * 0.92, 0.44, 0.08 + u.z * 1.08), Vector3.ONE * 0.13, b, 1.0, Basis.IDENTITY, 8, 6)
	k.tube(Vector3(0, 0.5, -0.66), Vector3(0, 0.72, -1.05), 0.2, 0.13, a)
	k.tube(Vector3(0, 0.68, -1.0), Vector3(0, 1.02, -1.24), 0.13, 0.11, a)
	k.ring(Transform3D(Basis(Vector3.RIGHT, -0.6), Vector3(0, 1.02, -1.24)), 0.1, 0.035, b)
	k.ring(Transform3D(Basis(Vector3.FORWARD, PI / 2), Vector3(0, 0.66, 0.86)), 0.32, 0.075, b, -PI * 0.55, PI * 0.55)
	k.ring(Transform3D(Basis(Vector3.UP, -PI / 2) * Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0.66, 0.9)), 0.3, 0.075, b, -PI * 0.5, PI * 0.5)
	for x: float in [-0.42, 0.42]:
		k.tube(Vector3(x, 0.34, 0.7), Vector3(x, 0.42, 1.12), 0.08, 0.1, STEEL)
		exhaust.append(Vector3(x, 0.42, 1.12))
		g.blob(Vector3(x * 0.8, 0.62, -0.7), Vector3(0.17, 0.17, 0.09), Color(1.0, 0.953, 0.769, Luci.FARO / 255.0), 0.9, Basis.IDENTITY, 10, 6)
	_volante(k, Vector3(0, 1.0, -0.2))
	for z: float in [-0.55, 0.62]:
		for x: float in [-0.68, 0.68]:
			_wheel(Vector3(x, 0.27, z), 0.27, 0.24, b)
	return Vector3(0, 0.6, 0.16)

func _forgia(k: MeshKit, g: MeshKit, a: Color, b: Color) -> Vector3:
	var gold := Materia.di(Color("e8b43a"), Materia.METALLO)
	k.blob(Vector3(0, 0.36, 0), Vector3(1.05, 0.26, 2.2), a.lightened(0.08), 0.3)
	k.lathe([Vector2(0, 0), Vector2(0.36, 0), Vector2(0.43, 0.06), Vector2(0.43, 1.0), Vector2(0.38, 1.06), Vector2(0, 1.06)], a.lightened(0.14), Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(0, 0.82, -0.12)), 20)
	for z: float in [-0.35, -0.75, -1.1]:
		k.ring(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0.82, z)), 0.43, 0.035, gold)
	k.blob(Vector3(0, 0.82, -1.2), Vector3(0.3, 0.3, 0.1), gold, 0.9)
	k.tube(Vector3(0, 1.15, -0.9), Vector3(0, 1.62, -0.9), 0.11, 0.13, a)
	k.lathe([Vector2(0.12, 0), Vector2(0.25, 0.16), Vector2(0.25, 0.24), Vector2(0.17, 0.24)], gold, Transform3D(Basis.IDENTITY, Vector3(0, 1.58, -0.9)))
	k.blob(Vector3(0, 1.3, -0.5), Vector3(0.24, 0.24, 0.24), gold, 0.9)
	for i in 5: # paraurti a grata
		k.tube(Vector3((i - 2) * 0.12, 0.42, -1.18), Vector3((i - 2) * 0.24, 0.14, -1.45), 0.045, 0.045, b, 8)
	k.blob(Vector3(0, 0.15, -1.44), Vector3(1.12, 0.09, 0.1), b, 0.4)
	k.blob(Vector3(0, 0.72, 0.86), Vector3(1.0, 0.62, 0.32), a.lightened(0.06), 0.35)
	k.blob(Vector3(0, 0.74, 1.0), Vector3(0.56, 0.42, 0.08), INK, 0.4)
	for i in 4: # forno acceso, visibile da dietro
		g.blob(Vector3((i - 1.5) * 0.125, 0.74, 1.04), Vector3(0.07, 0.34, 0.04), b if i % 2 else Color("ffc04a"), 0.5, Basis.IDENTITY, 8, 6)
	for x: float in [-1.0, 1.0]:
		k.blob(Vector3(x * 0.56, 0.62, 0.35), Vector3(0.12, 0.36, 0.9), b.darkened(0.15), 0.4)
		k.tube(Vector3(x * 0.42, 0.95, 0.9), Vector3(x * 0.46, 1.28, 1.02), 0.09, 0.12, gold)
		exhaust.append(Vector3(x * 0.42, 0.5, 1.08))
		g.blob(Vector3(x * 0.3, 1.02, -1.16), Vector3(0.15, 0.15, 0.08), Color(1.0, 0.953, 0.769, Luci.FARO / 255.0), 0.9, Basis.IDENTITY, 10, 6)
	_volante(k, Vector3(0, 1.06, 0.02))
	for z: float in [-0.72, 0.7]:
		for x: float in [-0.7, 0.7]:
			_wheel(Vector3(x, 0.37, z), 0.37, 0.24, gold)
	return Vector3(0, 0.66, 0.36)

# ---------- piloti ----------
func _eyes(k: MeshKit, y: float, z: float, gap: float, r: float, iris := Color("2b1d14")) -> void:
	for x: float in [-1.0, 1.0]:
		k.blob(Vector3(x * gap, y, z), Vector3(r * 1.5, r * 2.0, r * 0.7), WHITE, 1.0, Basis.IDENTITY, 12, 8)
		k.blob(Vector3(x * gap * 0.94, y - r * 0.05, z - r * 0.24), Vector3(r * 0.95, r * 1.35, r * 0.5), iris, 1.0, Basis.IDENTITY, 10, 7)
		k.blob(Vector3(x * gap * 0.94 + r * 0.18, y + r * 0.35, z - r * 0.46), Vector3.ONE * r * 0.36, WHITE, 1.0, Basis.IDENTITY, 6, 5)

func _driver(ch: Dictionary) -> void:
	var c0 := Color(ch.colori[0])
	var c1 := Color(ch.colori[1])
	var c2 := Color(ch.colori[2])
	var big: float = {"leggero": 0.86, "medio": 1.0, "pesante": 1.2}[ch.classe]
	var k := MeshKit.new()
	var h := MeshKit.new()
	var g := MeshKit.new() # parti luminose del corpo
	var gh := MeshKit.new() # e della testa
	if ch.corpo in ["robottino", "robot", "pilota", "astronauta"]: # lamiera e caschi, non pelo
		c0 = Materia.di(c0, Materia.VERNICE)
	var suit := c2 if ch.corpo != "golem" else c0
	k.blob(Vector3(0, 0.26, 0.02), Vector3(0.56, 0.62, 0.44) * big, suit, 0.7)
	for x: float in [-1.0, 1.0]:
		if standing:
			_limbs(x, big, suit, c0 if ch.corpo != "pilota" else WHITE, ch.corpo == "granchio")
			continue
		var sh := Vector3(x * 0.27 * big, 0.4 * big, 0.0)
		var hand := Vector3(x * 0.17, 0.36, -0.4)
		k.tube(sh, sh.lerp(hand, 0.5) + Vector3(x * 0.1, -0.06, 0), 0.095 * big, 0.085 * big, suit, 10)
		k.tube(sh.lerp(hand, 0.5) + Vector3(x * 0.1, -0.06, 0), hand, 0.085 * big, 0.07 * big, suit, 10)
		k.blob(hand, Vector3.ONE * 0.19 * big, c0 if ch.corpo != "pilota" else WHITE, 0.9, Basis.IDENTITY, 10, 6)
		if MeshKit.detail > 1.0 and ch.corpo != "golem":
			PilotTrim.cuff(k, sh.lerp(hand, 0.5) + Vector3(x * 0.1, -0.06, 0), hand, 0.08 * big, suit)
	match ch.corpo:
		"pilota": # Rada
			k.blob(Vector3(0, 0.3, 0.02), Vector3(0.1, 0.64, 0.47), c0, 0.7)
			h.blob(Vector3(0, 0.3, 0), Vector3(0.72, 0.68, 0.76), c0, 0.85, Basis.IDENTITY, 20, 12)
			h.blob(Vector3(0, 0.33, 0.02), Vector3(0.2, 0.68, 0.79), WHITE, 0.85, Basis.IDENTITY, 14, 12)
			h.blob(Vector3(0, 0.3, -0.12), Vector3(0.66, 0.3, 0.58), Materia.di(Color("1f2a44"), Materia.VETRO), 0.75, Basis.IDENTITY, 18, 8)
			h.blob(Vector3(0.14, 0.37, -0.385), Vector3(0.2, 0.07, 0.05), Color("9fd4ff"), 0.9, Basis(Vector3.FORWARD, -0.25), 10, 6)
			h.blob(Vector3(0, 0.05, -0.2), Vector3(0.5, 0.16, 0.4), c0.darkened(0.25), 0.6)
			for x: float in [-0.36, 0.36]:
				h.blob(Vector3(x, 0.28, 0.02), Vector3(0.08, 0.2, 0.2), DARK, 0.8)
			h.tube(Vector3(0, 0.3, 0.32), Vector3(0.05, 0.13, 0.62), 0.09, 0.03, Color("5a3520")) # coda di cavallo, sopra lo schienale
		"golem": # Magmo
			_golem(k, h, g, gh, c0, c1, c2, big)
		"scoiattolo": # Pinolo
			h.blob(Vector3(0, 0.27, 0), Vector3(0.7, 0.62, 0.62), c0, 0.9, Basis.IDENTITY, 18, 12)
			h.blob(Vector3(0, 0.16, -0.22), Vector3(0.46, 0.32, 0.3), c1, 0.9)
			h.blob(Vector3(0, 0.23, -0.385), Vector3(0.1, 0.08, 0.08), INK, 0.9, Basis.IDENTITY, 8, 6)
			h.blob(Vector3(0, 0.08, -0.36), Vector3(0.1, 0.1, 0.04), WHITE, 0.4, Basis.IDENTITY, 8, 5)
			_eyes(h, 0.33, -0.27, 0.16, 0.095)
			for x: float in [-1.0, 1.0]:
				h.lathe([Vector2(0.13, 0), Vector2(0.12, 0.1), Vector2(0.05, 0.27), Vector2(0, 0.33)], c0, Transform3D(Basis(Vector3.FORWARD, x * 0.25), Vector3(x * 0.2, 0.5, 0.0)), 10)
				h.lathe([Vector2(0.07, 0), Vector2(0.06, 0.1), Vector2(0, 0.24)], c1, Transform3D(Basis(Vector3.FORWARD, x * 0.25), Vector3(x * 0.2, 0.52, -0.07)), 8)
			h.blob(Vector3(0, 0.56, 0.06), Vector3(0.13, 0.12, 0.5), c0.darkened(0.35), 0.9)
			_bushy(k, c0)
		"orso": # Bruno
			h.blob(Vector3(0, 0.28, 0), Vector3(0.8, 0.7, 0.7), c0, 0.85, Basis.IDENTITY, 18, 12)
			h.blob(Vector3(0, 0.17, -0.31), Vector3(0.4, 0.3, 0.3), c1, 0.85)
			h.blob(Vector3(0, 0.26, -0.45), Vector3(0.16, 0.11, 0.1), INK, 0.8, Basis.IDENTITY, 10, 6)
			_eyes(h, 0.38, -0.3, 0.17, 0.075)
			for x: float in [-1.0, 1.0]:
				h.blob(Vector3(x * 0.3, 0.6, 0.02), Vector3(0.27, 0.27, 0.16), c0, 1.0)
				h.blob(Vector3(x * 0.3, 0.6, -0.05), Vector3(0.15, 0.15, 0.08), c1, 1.0)
				h.blob(Vector3(x * 0.17, 0.5, -0.265), Vector3(0.18, 0.05, 0.08), c0.darkened(0.5), 0.6, Basis(Vector3.FORWARD, x * 0.35), 8, 5)
			k.blob(Vector3(0, 0.62, 0.0), Vector3(0.66, 0.2, 0.56), Color("f0c23c"), 0.7) # sciarpa
			k.blob(Vector3(0.16, 0.42, 0.29), Vector3(0.18, 0.46, 0.07), Color("f0c23c"), 0.45, Basis(Vector3.BACK, 0.12))
		_:
			_generic(k, h, gh, ch, c0, c1, c2)
	var near := MeshKit.detail > 1.0 # le rifiniture da lontano non si vedrebbero
	if near:
		PilotTrim.add(k, h, gh, ch, big)
	head.position = Vector3(0, 0.55 * big + 0.02, 0)
	head.scale = Vector3.ONE * big
	driver.add_child(head)
	_put(driver, k, MeshKit.toon())
	if ch.corpo == "golem":
		lava = MeshKit.glow().duplicate()
	_put(driver, g, lava if lava else MeshKit.glow())
	_put(head, h, MeshKit.toon())
	_put(head, gh, lava if lava else MeshKit.glow())

## Coda di Pinolo: nasce in fondo alla schiena. In piedi sale dritta dietro; seduto gira attorno al sedile, che altrimenti attraverserebbe, e si allarga sopra lo schienale.
## Si muove solo la parte che non e' stretta fra pilota e sedile.
func _bushy(k: MeshKit, c: Color) -> void:
	var path: Array = [[Vector3(0, 0.05, 0.16), 0.2], [Vector3(0, 0.05, 0.3), 0.26], [Vector3(0, 0.16, 0.43), 0.34], [Vector3(0, 0.38, 0.5), 0.42], [Vector3(0, 0.66, 0.52), 0.48], [Vector3(0, 0.94, 0.47), 0.46], [Vector3(0, 1.16, 0.33), 0.38], [Vector3(0, 1.27, 0.16), 0.25]]
	var still := 0 # fin qui resta fermo
	if _cup:
		path = [[Vector3(0, 0.08, 0.16), 0.19], [Vector3(0, 0.2, 0.26), 0.2], [Vector3(0, 0.4, 0.31), 0.24], [Vector3(0, 0.6, 0.42), 0.34], [Vector3(0, 0.84, 0.5), 0.44], [Vector3(0, 1.1, 0.49), 0.46], [Vector3(0, 1.32, 0.38), 0.4], [Vector3(0, 1.46, 0.22), 0.27]]
		still = 2
	elif not standing:
		path = [[Vector3(0.1, 0.06, 0.17), 0.19], [Vector3(0.27, 0.1, 0.2), 0.2], [Vector3(0.4, 0.24, 0.24), 0.22], [Vector3(0.45, 0.44, 0.32), 0.26], [Vector3(0.39, 0.64, 0.42), 0.32], [Vector3(0.26, 0.85, 0.5), 0.4], [Vector3(0.12, 1.08, 0.52), 0.47], [Vector3(0.03, 1.31, 0.42), 0.42], [Vector3(0, 1.46, 0.25), 0.27]]
		still = 3
	tail = Node3D.new()
	tail.position = path[still][0]
	driver.add_child(tail)
	var tk := MeshKit.new()
	for i in path.size():
		var to := k if i < still else tk
		var off := Vector3.ZERO if i < still else tail.position
		var at: Vector3 = path[i][0] - off; var d: float = path[i][1]
		to.blob(at, Vector3(d * 0.9, d, d), c, 1.0)
		if i < path.size() - 1: to.tube(at, path[i + 1][0] - off, d * 0.44, float(path[i + 1][1]) * 0.44, c, 10)
		if i > still: # riga scura sul dorso
			var back := (at - Vector3(0, 0.35, -0.1)).normalized() if i == path.size() - 1 else Vector3(0, 0.1, 1).normalized()
			tk.blob(at + back * d * 0.16, Vector3(d * 0.42, d * 0.92, d * 0.86), c.darkened(0.35), 1.0)
	_put(tail, tk, MeshKit.toon())

## Il pilota da solo, in piedi: niente kart.
func stand(ch: Dictionary) -> KartModel:
	MeshKit.detail = [1.1, 1.35, 1.5][clampi(int(Settings.v.quality), 0, 2)]
	standing = true
	add_child(body)
	body.add_child(driver)
	_driver(ch)
	driver.position.y = LEG * float({"leggero": 0.86, "medio": 1.0, "pesante": 1.2}[ch.classe])
	MeshKit.detail = 1.0
	return self

const LEG := 0.27 ## dalla vita alla suola

func _limbs(x: float, big: float, suit: Color, skin: Color, claws: bool) -> void:
	var arm := Node3D.new()
	arm.position = Vector3(x * 0.25, 0.43, 0.0) * big
	var k := MeshKit.new()
	var elbow := Vector3(x * 0.1, -0.17, 0.02) * big
	var hand := Vector3(x * 0.1, -0.35, -0.05) * big
	k.tube(Vector3.ZERO, elbow, 0.095 * big, 0.085 * big, suit, 10)
	k.blob(elbow, Vector3.ONE * 0.17 * big, suit, 1.0, Basis.IDENTITY, 10, 6)
	k.tube(elbow, hand, 0.085 * big, 0.075 * big, suit, 10)
	k.blob(hand, Vector3.ONE * (0.24 if claws else 0.2) * big, skin, 0.9, Basis.IDENTITY, 12, 8)
	if claws:
		for v: float in [-1.0, 1.0]:
			k.lathe([Vector2(0.07, 0), Vector2(0.065, 0.1), Vector2(0, 0.24)], skin.lightened(0.08), Transform3D(Basis(Vector3.RIGHT, PI) * Basis(Vector3.FORWARD, v * 0.45), hand + Vector3(v * 0.05, -0.06, 0)), 8)
	if not claws and suit != skin:
		PilotTrim.cuff(k, elbow, hand, 0.085 * big, suit)
	_put(arm, k, MeshKit.toon())
	driver.add_child(arm)
	arms.append(arm)
	var leg := Node3D.new()
	leg.position = Vector3(x * 0.14, 0.04, 0.02) * big
	k = MeshKit.new()
	k.tube(Vector3.ZERO, Vector3(x * 0.02, -0.24, 0) * big, 0.115 * big, 0.1 * big, suit, 10)
	k.blob(Vector3(x * 0.02, -0.25, -0.05) * big, Vector3(0.21, 0.13, 0.32) * big, DARK, 0.7)
	k.blob(Vector3(x * 0.02, -0.305, -0.05) * big, Vector3(0.225, 0.045, 0.335) * big, WHITE, 0.6)
	_put(leg, k, MeshKit.toon())
	driver.add_child(leg)
	legs.append(leg)

## Da fermo in piedi: respira, si guarda attorno, ogni tanto saluta; hop (1..0) e' il saltello di quando lo si sceglie.
func pose(dt: float, hop := 0.0) -> void:
	_t += dt
	var up := sin(hop * PI)
	body.position.y = up * 0.3
	body.scale = Vector3(1.0 - up * 0.06, 1.0 + sin(_t * 2.6) * 0.012 + up * 0.1, 1.0 - up * 0.06)
	var wave := smoothstep(0.0, 0.5, fmod(_t, 5.0) - 2.4) * (1.0 - smoothstep(0.0, 0.5, fmod(_t, 5.0) - 4.4))
	wave = maxf(wave, up)
	arms[0].rotation = Vector3(sin(_t * 1.3) * 0.12 * (1.0 - wave), 0, -0.1 - wave * (2.5 + sin(_t * 11.0) * 0.28))
	arms[1].rotation = Vector3(-sin(_t * 1.3) * 0.12, 0, 0.1 + up * 2.5)
	body.rotation.z = sin(_t * 1.3) * 0.025
	head.rotation = Vector3(sin(_t * 2.6) * 0.03, sin(_t * 0.8) * 0.3 * (1.0 - wave), -wave * 0.12)
	for i in 2:
		legs[i].rotation.x = (0.5 if i == 0 else -0.5) * up
	if tail:
		tail.rotation = Vector3(sin(_t * 2.1) * 0.06, 0, sin(_t * 1.7) * 0.16)
	if lava:
		lava.albedo_color = Color(1.5, 1.5, 1.5) * (1.0 + 0.2 * sin(_t * 2.6))

## Punto della superficie di un blob guardando verso dir: i dettagli ci poggiano sopra invece di restare sepolti o a mezz'aria.
static func _skin(at: Vector3, size: Vector3, e: float, dir: Vector3) -> Vector3:
	var h := size * 0.5
	var d := dir / h
	var w := 2.0 / lerpf(e, 1.0, 0.16) # la stessa morbidezza che usa MeshKit.blob
	return at + dir * pow(pow(absf(d.x), w) + pow(absf(d.y), w) + pow(absf(d.z), w), -1.0 / w)

## Crepa di lava: una linea spezzata stesa sulla pelle di un blob.
static func _crack(to: MeshKit, at: Vector3, size: Vector3, e: float, dirs: Array, r: float, col: Color) -> void:
	var last := Vector3.INF
	for d: Vector3 in dirs:
		var q := _skin(at, size, e, d.normalized()) + d.normalized() * r * 0.35
		if last != Vector3.INF:
			to.tube(last, q, r, r * 0.9, col, 6)
		to.blob(q, Vector3.ONE * r * 2.1, col, 1.0, Basis.IDENTITY, 6, 4)
		last = q

## Magmo: blocchi di roccia, bocca e crepe accese, fiamme in testa.
func _golem(k: MeshKit, h: MeshKit, g: MeshKit, gh: MeshKit, c0: Color, c1: Color, c2: Color, big: float) -> void:
	var skull := Vector3(0.7, 0.58, 0.64)
	var at := Vector3(0, 0.27, 0)
	h.blob(at, skull, c0, 0.42)
	h.blob(Vector3(0, 0.08, -0.14), Vector3(0.58, 0.24, 0.46), c0.lightened(0.12), 0.4)
	h.blob(Vector3(0, 0.43, -0.27), Vector3(0.58, 0.13, 0.18), c0.darkened(0.3), 0.4)
	gh.blob(Vector3(0, 0.09, -0.365), Vector3(0.28, 0.06, 0.06), c1, 0.6, Basis.IDENTITY, 10, 6)
	for x: float in [-1.0, 1.0]:
		gh.blob(Vector3(x * 0.15, 0.285, -0.315), Vector3(0.18, 0.12, 0.09), c2, 0.8, Basis(Vector3.FORWARD, x * 0.25), 10, 6)
		h.blob(Vector3(x * 0.14, 0.28, -0.355), Vector3(0.06, 0.09, 0.04), INK, 1.0, Basis.IDENTITY, 8, 6)
		h.blob(Vector3(x * 0.27, 0.57, 0.04), Vector3(0.19, 0.28, 0.22), c0.lightened(0.1), 0.4, Basis(Vector3.FORWARD, x * 0.35))
		gh.lathe([Vector2(0.07, -0.05), Vector2(0.06, 0.06), Vector2(0, 0.2)], c1, Transform3D(Basis(Vector3.FORWARD, x * 0.3), Vector3(x * 0.1, 0.54, 0.05)), 8)
		var rock := Vector3(0.3, 0.28, 0.33) * big
		var joint := Vector3(x * 0.31, 0.42, 0.01) * big
		k.blob(joint, rock, c0.lightened(0.1), 0.45)
		_crack(g, joint, rock, 0.45, [Vector3(x * 0.2, 1.0, 0.25), Vector3(x * 0.55, 0.7, 0.7), Vector3(x * 0.35, 0.25, 1.0)], 0.018, c1)
	gh.lathe([Vector2(0.12, -0.06), Vector2(0.1, 0.1), Vector2(0, 0.32)], c2, Transform3D(Basis.IDENTITY, Vector3(0, 0.55, 0.02)), 8)
	_crack(gh, at, skull, 0.42, [Vector3(0.1, 1.0, 0.75), Vector3(-0.12, 0.6, 1.0), Vector3(0.1, 0.25, 1.0), Vector3(-0.05, -0.1, 1.0)], 0.02, c1)
	_crack(gh, at, skull, 0.42, [Vector3(0.1, 0.25, 1.0), Vector3(0.45, 0.35, 1.0), Vector3(0.7, 0.1, 1.0)], 0.017, c1)
	_crack(gh, at, skull, 0.42, [Vector3(-0.12, 0.6, 1.0), Vector3(-0.5, 0.45, 1.0), Vector3(-0.75, 0.6, 0.9)], 0.017, c1)
	var chest := Vector3(0.56, 0.62, 0.44) * big
	for z: float in [-1.0, 1.0]:
		_crack(g, Vector3(0, 0.26, 0.02), chest, 0.7, [Vector3(-0.25, 0.75, z), Vector3(0.05, 0.45, z), Vector3(-0.12, 0.1, z), Vector3(0.1, -0.2, z)], 0.02, c1)

func _generic(k: MeshKit, h: MeshKit, gh: MeshKit, ch: Dictionary, c0: Color, c1: Color, c2: Color) -> void:
	var at := Vector3(0, 0.27, 0)
	var size := Vector3(0.7, 0.62, 0.64)
	var hard := 0.55 if ch.corpo in ["robottino", "robot", "biscotto"] else 0.9
	if ch.corpo != "astronauta":
		h.blob(at, size, c0, hard, Basis.IDENTITY, 18, 12)
	match ch.corpo:
		"robottino", "robot": # niente muso: uno schermo scuro con gli occhi accesi
			h.blob(Vector3(0, 0.28, -0.28), Vector3(0.56, 0.38, 0.12), Materia.di(Color("18202e"), Materia.VETRO), 0.35)
			for x: float in [-1.0, 1.0]:
				gh.blob(Vector3(x * 0.13, 0.32, -0.335), Vector3(0.11, 0.15, 0.05), c1, 0.5, Basis.IDENTITY, 10, 6)
				h.blob(Vector3(x * 0.35, 0.27, 0.0), Vector3(0.1, 0.2, 0.2), DARK, 0.7)
			gh.blob(Vector3(0, 0.17, -0.335), Vector3(0.2, 0.04, 0.05), c1, 0.5, Basis.IDENTITY, 8, 5)
			if ch.corpo == "robot": # Ferrone: la ciminiera
				h.tube(Vector3(0.2, 0.5, 0.1), Vector3(0.2, 0.88, 0.1), 0.085, 0.1, DARK, 12)
				h.ring(Transform3D(Basis.IDENTITY, Vector3(0.2, 0.86, 0.1)), 0.1, 0.025, c1)
		"biscotto": # glassa in cima, gocce di cioccolato, un sorriso
			h.blob(Vector3(0, 0.5, 0), Vector3(0.66, 0.2, 0.6), c1, 0.75)
			_eyes(h, 0.3, -0.31, 0.15, 0.085)
			h.blob(Vector3(0, 0.15, -0.31), Vector3(0.16, 0.05, 0.06), Color("6b3a1e"), 0.8, Basis.IDENTITY, 8, 5)
			for d: Vector3 in [Vector3(0.5, -0.1, 1), Vector3(-0.35, 0.15, 1), Vector3(0.1, -0.5, 1), Vector3(1, 0.1, 0.35), Vector3(-1, -0.25, 0.3), Vector3(1, -0.4, -0.5), Vector3(-1, 0.1, -0.5)]:
				h.blob(_skin(at, size, hard, d.normalized()), Vector3.ONE * 0.09, Color("6b3a1e"), 1.0, Basis.IDENTITY, 8, 6)
		"astronauta": # casco intero con visiera dorata e zaino
			h.blob(at, Vector3(0.76, 0.72, 0.76), c0, 0.9, Basis.IDENTITY, 20, 12)
			h.blob(Vector3(0, 0.28, -0.13), Vector3(0.62, 0.42, 0.58), Materia.di(Color("c8862e"), Materia.VETRO), 0.85, Basis.IDENTITY, 18, 10)
			h.blob(Vector3(0.13, 0.37, -0.385), Vector3(0.18, 0.07, 0.05), Color("ffe6b0"), 0.9, Basis(Vector3.FORWARD, -0.25), 10, 6)
			for x: float in [-1.0, 1.0]:
				k.blob(Vector3(x * 0.34, 0.45, 0.13), Vector3(0.17, 0.38, 0.2), c0, 0.5)
				k.blob(Vector3(x * 0.36, 0.64, 0.13), Vector3(0.12, 0.12, 0.13), c1, 0.9, Basis.IDENTITY, 10, 6)
		_:
			h.blob(Vector3(0, 0.14, -0.22), Vector3(0.44, 0.28, 0.3), c1, 0.85)
			_eyes(h, 0.32, -0.28, 0.16, 0.09)
			if ch.corpo == "granchio" and not standing: # chele al volante
				for x: float in [-1.0, 1.0]:
					var hand := Vector3(x * 0.19, 0.4, -0.42)
					k.blob(hand, Vector3(0.26, 0.26, 0.2), c0, 0.9)
					for v: float in [-1.0, 1.0]:
						k.lathe([Vector2(0.07, 0), Vector2(0.065, 0.1), Vector2(0, 0.24)], c0.lightened(0.08), Transform3D(Basis(Vector3.FORWARD, v * 0.45), hand + Vector3(v * 0.05, 0.06, 0)), 8)
	for x: float in [-1.0, 1.0]:
		var lean := Basis(Vector3.FORWARD, x * 0.25)
		match EARS.get(ch.corpo, ""):
			"lunghe":
				h.blob(Vector3(x * 0.17, 0.82, 0.06), Vector3(0.17, 0.66, 0.12), c0, 0.9, lean)
				h.blob(Vector3(x * 0.17, 0.82, 0.01), Vector3(0.09, 0.5, 0.06), c1, 0.9, lean)
			"larghe":
				h.lathe([Vector2(0.2, 0), Vector2(0.18, 0.18), Vector2(0, 0.52)], c0, Transform3D(Basis(Vector3.FORWARD, x * 0.6).scaled(Vector3(1, 1, 0.5)), Vector3(x * 0.24, 0.42, 0)), 10)
			"antenne":
				h.tube(Vector3(x * 0.14, 0.52, 0), Vector3(x * 0.26, 0.82, 0), 0.03, 0.03, DARK, 8)
				h.blob(Vector3(x * 0.26, 0.86, 0), Vector3.ONE * 0.14, c1, 1.0)
			"corna":
				h.tube(Vector3(x * 0.2, 0.48, 0), Vector3(x * 0.36, 0.68, 0), 0.08, 0.06, Color("f3e3c0"), 10)
				h.tube(Vector3(x * 0.36, 0.66, 0), Vector3(x * 0.33, 0.88, -0.02), 0.06, 0.015, Color("f3e3c0"), 10)
			"tentacoli":
				for z: float in [-0.12, 0.06, 0.22]:
					h.tube(Vector3(x * (0.26 - absf(z) * 0.5), 0.14, z), Vector3(x * 0.42, -0.1, z * 1.2), 0.09, 0.05, c0, 8)
	match EARS.get(ch.corpo, ""):
		"ciuffo":
			h.lathe([Vector2(0.16, 0), Vector2(0.12, 0.14), Vector2(0, 0.36)], c0, Transform3D(Basis(Vector3.RIGHT, 0.4), Vector3(0, 0.5, 0.02)), 10)
		"aculei":
			for i in 9:
				var u := Basis(Vector3.RIGHT, 0.25 + (i / 3) * 0.55) * Basis(Vector3.FORWARD, (i % 3 - 1) * 0.55)
				h.lathe([Vector2(0.09, 0), Vector2(0, 0.3)], c0.darkened(0.3), Transform3D(u, Vector3(0, 0.27, 0.02) + u.y * 0.27), 7)
		"corona":
			var crown := Transform3D(Basis(Vector3.FORWARD, 0.15), Vector3(0.05, 0.58, 0)) # storta, punte comprese
			h.ring(crown, 0.2, 0.05, c2)
			for i in 5:
				h.lathe([Vector2(0.06, 0), Vector2(0, 0.19)], c2, crown * Transform3D(Basis.IDENTITY, Basis(Vector3.UP, TAU * i / 5) * Vector3(0.2, 0, 0)), 6)
		"cappello":
			h.lathe([Vector2(0.38, 0), Vector2(0.34, 0.07), Vector2(0.36, 0.2), Vector2(0, 0.26)], WHITE, Transform3D(Basis.IDENTITY, Vector3(0, 0.5, 0)))
			h.ring(Transform3D(Basis.IDENTITY, Vector3(0, 0.55, 0)), 0.35, 0.045, c2)

## A cavallo della Gazzosa: resta solo il pilota, piu' in alto.
func ride(on: bool) -> void:
	for c: Node3D in body.get_children():
		if c != driver and not c in flames: # le fiamme le comanda animate
			c.visible = not on
	driver.position.y += 0.5 if on else -0.5

## steer -1..1, lean = inclinazione, tutto gia nel sistema del kart
func animate(dt: float, speed: float, steer: float, drift: float, boost: bool, cheer: bool) -> void:
	_t += dt
	for i in wheels.size():
		var w := wheels[i]
		var spin: Node3D = w.get_child(0)
		spin.rotation.x = wrapf(spin.rotation.x - speed * dt / float(w.get_meta("r")), -PI, PI)
		if i < 2:
			w.rotation.y = lerp_angle(w.rotation.y, -(steer - drift * 1.3) * 0.42, 1.0 - exp(-12.0 * dt))
	var lean := steer * 0.16 + drift * 0.2
	_roll = lerpf(_roll, lean, 1.0 - exp(-9.0 * dt))
	body.rotation.z = _roll * 0.4
	body.position.y = sin(_t * 31.0) * 0.008 + absf(_roll) * 0.05
	driver.rotation.z = -_roll * 0.9
	head.rotation.y = -steer * 0.5 - drift * 0.35
	head.rotation.x = 0.12 if boost else sin(_t * 3.0) * 0.03
	if tail:
		tail.rotation.z = _roll * 2.2 + sin(_t * 4.0) * 0.08
		tail.rotation.x = clampf(speed * 0.008, 0, 0.25) + sin(_t * 7.0) * 0.04
	if cheer:
		driver.position.y += sin(_t * 9.0) * 0.012
		head.rotation.y = sin(_t * 5.0) * 0.6
	if lava:
		lava.albedo_color = lava.albedo_color.lerp(Color(3.2, 2.9, 2.6) if boost else Color(1.5, 1.5, 1.5) * (1.0 + 0.12 * sin(_t * 2.6)), 1.0 - exp(-6.0 * dt))
	for f in flames:
		f.visible = boost
		f.scale = Vector3(1, 1, randf_range(0.75, 1.35)) * randf_range(0.9, 1.15)

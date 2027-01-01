class_name PilotTrim
## Rifiniture dei piloti viste da vicino: bocca, naso, sopracciglia, colletto, cintura, polsini e un particolare proprio di ognuno. La forma e i colori restano quelli di KartModel.

const GOLD := Color(0.95, 0.76, 0.26, Materia.METALLO / 255.0)
const PINK := Color("ff8fa0")
const NOSES := {"lepre": Color("ff7f96"), "fennec": KartModel.INK, "riccio": KartModel.INK, "talpa": Color("f08a94"), "fauno": Color("5a3520"), "yeti": Color("35506b")}
const SKULL := Vector3(0, 0.27, 0) ## la testa comune di KartModel._generic
const SKULL_SIZE := Vector3(0.7, 0.62, 0.64)

## k = corpo, h = testa, gh = parti accese della testa.
static func add(k: MeshKit, h: MeshKit, gh: MeshKit, ch: Dictionary, big: float) -> void:
	var c0 := Color(ch.colori[0])
	var c1 := Color(ch.colori[1])
	var suit := Color(ch.colori[2])
	if ch.corpo == "golem": # roccia: niente vestiti
		return
	_clothes(k, ch.corpo, suit, c1, big)
	match ch.corpo:
		"robottino", "robot": # bulloni, e una griglia sotto lo schermo
			for x: float in [-1.0, 1.0]:
				for y: float in [0.46, 0.09]:
					h.blob(KartModel._skin(SKULL, SKULL_SIZE, 0.55, Vector3(x * 0.85, (y - 0.27) * 2.2, -0.75).normalized()), Vector3.ONE * 0.055, KartModel.STEEL, 1.0, Basis.IDENTITY, 8, 6)
		"astronauta", "pilota":
			pass
		"biscotto": # colature di glassa e guance
			for q: Array in [[-0.2, 0.17], [0.03, 0.12], [0.24, 0.2]]:
				h.blob(Vector3(q[0], 0.45, -0.275), Vector3(0.09, q[1], 0.08), c1, 1.0, Basis.IDENTITY, 10, 7)
			_cheeks(h, 0.55, Color("e88a5a"))
		"scoiattolo":
			_brows(h, 0.9, c0.darkened(0.5), 0.5, 0.02)
			_mouth(h, Vector3(0, 0.16, -0.22), Vector3(0.46, 0.32, 0.3), 0.9, 0.11, 0.0165)
			_cheeks(h, 0.9, c0.lerp(PINK, 0.4))
		"orso":
			_mouth(h, Vector3(0, 0.17, -0.31), Vector3(0.4, 0.3, 0.3), 0.85, 0.09)
		_:
			_face(h, ch.corpo, c0, c1)

static func _face(h: MeshKit, id: String, c0: Color, c1: Color) -> void:
	var at := Vector3(0, 0.14, -0.22)
	var size := Vector3(0.44, 0.28, 0.3)
	_brows(h, 0.9, c0.darkened(0.55) if c0.v > 0.3 else c0.lightened(0.35), 0.52, 0.0 if id in ["fantasma", "goccia"] else 0.12)
	_cheeks(h, 0.9, c0.lerp(PINK, 0.45))
	_mouth(h, at, size, 0.85, 0.1)
	if NOSES.has(id):
		h.blob(Vector3(0, 0.235, -0.35), Vector3(0.1, 0.07, 0.08), NOSES[id], 0.9, Basis.IDENTITY, 10, 7)
	match id:
		"lepre": # dentoni
			for x: float in [-0.028, 0.028]:
				h.blob(Vector3(x, 0.065, -0.345), Vector3(0.05, 0.09, 0.04), KartModel.WHITE, 0.4, Basis.IDENTITY, 8, 5)
		"fennec": # dentro le orecchie, e gli occhialoni da deserto sulla fronte
			for x: float in [-1.0, 1.0]:
				h.lathe([Vector2(0.12, 0), Vector2(0.1, 0.14), Vector2(0, 0.36)], c1, Transform3D(Basis(Vector3.FORWARD, x * 0.6).scaled(Vector3(1, 1, 0.5)), Vector3(x * 0.255, 0.45, -0.07)), 10)
				var lens := KartModel._skin(SKULL, SKULL_SIZE, 0.9, Vector3(x * 0.42, 0.95, -0.8).normalized())
				var b := Basis(Vector3.RIGHT, 0.75)
				h.blob(lens, Vector3(0.2, 0.15, 0.09), KartModel.DARK, 0.7, b, 12, 7)
				h.blob(lens + b * Vector3(0, 0, -0.03), Vector3(0.14, 0.1, 0.06), Materia.di(Color("e8862e"), Materia.VETRO), 0.8, b, 10, 6)
		"granchio": # fregio d'oro sul cappello, macchie sul guscio
			h.blob(Vector3(0, 0.64, -0.345), Vector3(0.1, 0.11, 0.06), GOLD, 0.9, Basis.IDENTITY, 10, 7)
			for x: float in [-1.0, 1.0]:
				h.blob(KartModel._skin(SKULL, SKULL_SIZE, 0.9, Vector3(x, 0.25, -0.35).normalized()), Vector3.ONE * 0.07, c0.darkened(0.3), 1.0, Basis.IDENTITY, 8, 6)
		"fauno": # foglie fra le corna
			for x: float in [-1.0, 0.0, 1.0]:
				h.blob(Vector3(x * 0.09, 0.59, -0.1), Vector3(0.11, 0.17, 0.05), Color("6fae4e").darkened(0.12 * absf(x)), 1.0, Basis(Vector3.FORWARD, x * 0.6), 8, 6)
		"yeti": # ciuffo di pelo
			for x: float in [-1.0, 0.0, 1.0]:
				h.lathe([Vector2(0.075, -0.04), Vector2(0.06, 0.06), Vector2(0, 0.2)], c0, Transform3D(Basis(Vector3.FORWARD, x * 0.5) * Basis(Vector3.RIGHT, 0.35), Vector3(x * 0.07, 0.55, -0.02)), 8)
		"goccia": # riflesso dell'acqua
			h.blob(KartModel._skin(SKULL, SKULL_SIZE, 0.9, Vector3(-0.7, 0.75, -0.5).normalized()), Vector3(0.1, 0.16, 0.08), KartModel.WHITE, 1.0, Basis(Vector3.FORWARD, -0.6), 8, 6)

## Sopracciglia appoggiate sopra gli occhi; frown = quanto scendono verso il naso.
static func _brows(h: MeshKit, hard: float, c: Color, high: float, frown: float) -> void:
	for x: float in [-1.0, 1.0]:
		var at := KartModel._skin(SKULL, SKULL_SIZE, hard, Vector3(x * 0.17, high - 0.27, -0.29).normalized())
		h.blob(at, Vector3(0.16, 0.042, 0.06), c, 0.7, Basis(Vector3.FORWARD, -x * (0.14 - frown)), 8, 5)

static func _cheeks(h: MeshKit, hard: float, c: Color) -> void:
	for x: float in [-1.0, 1.0]:
		var d := Vector3(x * 0.72, -0.18, -0.7).normalized()
		h.blob(KartModel._skin(SKULL, SKULL_SIZE, hard, d), Vector3(0.11, 0.075, 0.035), c, 1.0, Basis.looking_at(d), 10, 6)

## Un sorriso steso sul muso.
static func _mouth(h: MeshKit, at: Vector3, size: Vector3, hard: float, wide: float, thick := 0.0125) -> void:
	var last := Vector3.INF
	for i in 7:
		var u := (i - 3) / 3.0
		var q := KartModel._skin(at, size, hard, Vector3(u * wide, -0.045 + u * u * 0.03, -0.15).normalized())
		if last != Vector3.INF:
			h.tube(last, q, thick, thick, KartModel.INK, 6)
		last = q

## Colletto, cintura con fibbia, cerniera e polsini (quelli da fermo in piedi li mette cuff).
static func _clothes(k: MeshKit, id: String, suit: Color, c1: Color, big: float) -> void:
	var trim := suit.lightened(0.28) if suit.v < 0.75 else suit.darkened(0.3)
	var at := Vector3(0, 0.26, 0.02) * big
	var chest := Vector3(0.56, 0.62, 0.44) * big
	k.blob(Vector3(0, 0.13, 0.02) * big, Vector3(0.6, 0.075, 0.48) * big, KartModel.DARK, 0.7, Basis.IDENTITY, 18, 5)
	k.blob(Vector3(0, 0.13, -0.225) * big, Vector3(0.11, 0.085, 0.05) * big, GOLD, 0.45, Basis.IDENTITY, 8, 5)
	if not id in ["orso", "astronauta"]: # uno ha la sciarpa, all'altro lo copre il casco
		k.blob(Vector3(0, 0.535, 0.0) * big, Vector3(0.36, 0.1, 0.32) * big, trim, 0.75, Basis.IDENTITY, 16, 6)
	if id == "astronauta": # pannello dei comandi sul petto
		k.blob(Vector3(0, 0.34, -0.215) * big, Vector3(0.22, 0.14, 0.07) * big, KartModel.STEEL, 0.4, Basis.IDENTITY, 10, 6)
		for x in 3:
			k.blob(Vector3((x - 1) * 0.06, 0.35, -0.25) * big, Vector3.ONE * 0.04 * big, [Color("ff5a4d"), Color("ffd23f"), Color("4fd0a0")][x], 1.0, Basis.IDENTITY, 6, 5)
	elif id != "pilota": # Rada ha gia' la sua striscia
		for y: float in [0.28, 0.4]:
			k.blob(KartModel._skin(at, chest, 0.7, Vector3(0, (y - 0.26) * 1.05, -0.22).normalized()), Vector3.ONE * 0.05 * big, c1 if c1.v > 0.5 else trim, 1.0, Basis.IDENTITY, 8, 6)

## Polsino: anello attorno al polso, lungo il braccio.
static func cuff(k: MeshKit, elbow: Vector3, hand: Vector3, r: float, suit: Color) -> void:
	var d := (hand - elbow).normalized()
	var q := hand - d * r * 1.15
	k.tube(q - d * r * 0.25, q + d * r * 0.25, r * 1.3, r * 1.35, suit.lightened(0.28) if suit.v < 0.75 else suit.darkened(0.3), 10)

class_name HudSkin
## Il disegno di ogni elemento dell'HUD nei tre stili. Ogni funzione disegna in un riquadro che parte da 0,0: posto, grandezza e trasparenza li mette HudPiece.
## In gara i dati arrivano da HudView e TouchControls; nelle anteprime e in Personalizza da sample().

const INK := Color("1b1126")
const WHITE := Color("fdf8ff")
const PEACH := Color("ffb391")
const GOLD := Color("ffc93c")
const SKY := Color("9fe6ff")
const ALARM := Color("ff6a5c")
const HEAD := MenuStyle.HEAD
const STEP := 58.0 ## altezza di una riga di Pulito
static var _slant: FontVariation ## lo stesso carattere inclinato, per Fumetto
static var _boxes := {}
static var _faces := {}

static func draw(c: CanvasItem, st: String, id: String, size: Vector2, d: Variant) -> void:
	match id:
		"fascia": _bar(c, d)
		"posizione": _place(c, st, d)
		"giro", "tempo": _line(c, st, id, size, d)
		"classifica": _rows(c, st, d)
		"mappa": _map(c, st, size)
		"centro": _centre(c, size, d)
		"avviso": _threat(c, size, d)
		"sterzo": _lever(c, size, d)
		"slider": _slider(c, size, d)
		"sx", "dx": _arrow(c, st, id, size, d)
		_: _button(c, st, id, size.x * 0.5, d)

# ---------- attrezzi ----------

static func slant() -> Font:
	if _slant == null:
		_slant = FontVariation.new()
		_slant.base_font = HEAD
		_slant.variation_transform = Transform2D(Vector2(1, 0.17), Vector2(0, 1), Vector2.ZERO)
	return _slant

static func wide(s: String, px: int) -> float:
	return HEAD.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x

## Scritta con la cima in y. edge = bordo scuro, per chi non ha un riquadro sotto.
static func text(c: CanvasItem, s: String, x: float, y: float, px: int, col: Color, edge := 0, f: Font = HEAD) -> void:
	var p := Vector2(x, y + px * 0.9)
	if edge > 0:
		c.draw_string_outline(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, edge, Color(INK, 0.85))
	c.draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)

static func middle(c: CanvasItem, s: String, x: float, y: float, px: int, col: Color, edge := 0, f: Font = HEAD) -> void:
	text(c, s, x - wide(s, px) * 0.5, y, px, col, edge, f)

## Le cifre di un tempo stanno ognuna in uno spazio uguale: altrimenti la scritta trema a ogni centesimo.
static func clock(c: CanvasItem, s: String, x: float, y: float, px: int, col: Color, edge := 0, f: Font = HEAD) -> void:
	var cell := wide("0", px)
	for ch in s:
		var w := wide(ch, px)
		var room := cell if ch.is_valid_int() else w
		text(c, ch, x + (room - w) * 0.5, y, px, col, edge, f)
		x += room

static func clock_wide(s: String, px: int) -> float:
	var out := 0.0
	for ch in s: out += wide("0" if ch.is_valid_int() else ch, px)
	return out

static func box(bg: Color, radius: int, edge := Color.TRANSPARENT, width := 0, skew := 0.0) -> StyleBoxFlat:
	var key := "%s %d %s %d %s" % [bg.to_html(), radius, edge.to_html(), width, skew]
	if not _boxes.has(key):
		var s := StyleBoxFlat.new()
		s.bg_color = bg
		s.border_color = edge
		s.set_border_width_all(width)
		s.set_corner_radius_all(radius)
		s.skew.x = skew
		_boxes[key] = s
	return _boxes[key]

## Targa di Fumetto: piena, storta, con il contorno e l'ombra netta.
static func plate(c: CanvasItem, r: Rect2, bg: Color) -> void:
	c.draw_style_box(box(Color(INK, 0.55), 12, Color.TRANSPARENT, 0, 0.17), Rect2(r.position + Vector2(6, 7), r.size))
	c.draw_style_box(box(bg, 12, INK, 5, 0.17), r)

static func _ring(at: Vector2, r: float, from := 0.0, to := TAU, n := 32) -> PackedVector2Array:
	var a := PackedVector2Array()
	for i in n + 1: a.append(at + Vector2.from_angle(lerpf(from, to, float(i) / n)) * r)
	return a

static func disc(c: CanvasItem, at: Vector2, r: float, bg: Color, edge: Color, width: float) -> void:
	c.draw_circle(at, r, bg, true, -1.0, true)
	if width > 0.0: c.draw_arc(at, r - width * 0.5, 0, TAU, 48, edge, width, true)

## Ritratto tondo di un pilota.
static func face(c: CanvasItem, who: int, at: Vector2, r: float, bg: Color, edge: Color, width: float) -> void:
	var id: String = Catalog.characters[who].id
	if not _faces.has(id):
		_faces[id] = load(MenuFlow.PORTRAIT % ["p", id])
	c.draw_circle(at, r, bg)
	var ring := _ring(Vector2.ZERO, r - width * 0.5)
	ring.remove_at(ring.size() - 1)
	var uv := PackedVector2Array()
	for p in ring: uv.append(p / (r * 2.0) * 0.78 + Vector2(0.5, 0.47)) # un po' piu' da vicino: conta la faccia
	c.draw_colored_polygon(Transform2D(0.0, at) * ring, Color.WHITE, uv, _faces[id])
	if width > 0.0: c.draw_arc(at, r - width * 0.5, 0, TAU, 40, edge, width, true)

static func _curve(a: Vector2, b: Vector2, d: Vector2, e: Vector2) -> PackedVector2Array:
	var o := PackedVector2Array()
	for i in 13: o.append(a.bezier_interpolate(b, d, e, i / 12.0))
	return o

static func _stroke(c: CanvasItem, pts: PackedVector2Array, col: Color, w: float) -> void:
	c.draw_polyline(pts, col, w, true)
	for p: Vector2 in [pts[0], pts[-1]]: c.draw_circle(p, w * 0.5, col, true, -1.0, true)

## Segni dei comandi, in un riquadro da 100 attorno a p.
static func icon(c: CanvasItem, id: String, p: Vector2, s: float, ink: Color) -> void:
	c.draw_set_transform(p, 0.0, Vector2.ONE * s / 100.0)
	match id:
		"sx", "dx":
			var d := 1.0 if id == "dx" else -1.0
			c.draw_colored_polygon(PackedVector2Array([Vector2(26 * d, 0), Vector2(-16 * d, -34), Vector2(-16 * d, 34)]), ink)
			c.draw_polyline(PackedVector2Array([Vector2(26 * d, 0), Vector2(-16 * d, -34), Vector2(-16 * d, 34), Vector2(26 * d, 0), Vector2(-16 * d, -34)]), ink, 8.0, true)
		"drift": # leva del freno a mano vista di lato: cuffia alla base, asta, impugnatura e pulsante in punta
			var boot := PackedVector2Array([Vector2(-46, 38), Vector2(12, 38)])
			boot.append_array(_curve(Vector2(-1, 13), Vector2(-4, 7), Vector2(-9, 5), Vector2(-15, 7)))
			boot.append_array(_curve(Vector2(-24, 9), Vector2(-31, 11), Vector2(-34, 14), Vector2(-36, 20)))
			c.draw_colored_polygon(boot, ink)
			boot.append(boot[0])
			c.draw_polyline(boot, ink, 2.5, true) # ammorbidisce il bordo
			_stroke(c, PackedVector2Array([Vector2(-16, 11), Vector2(-2, -4)]), ink, 9.0)
			_stroke(c, PackedVector2Array([Vector2(1, -8), Vector2(31, -32)]), ink, 19.0)
			_stroke(c, PackedVector2Array([Vector2(41, -40), Vector2(44, -42.5)]), ink, 7.5)
		"brake": # disco con la pinza: tondo, per non somigliare allo specchietto
			c.draw_arc(Vector2(-4, 0), 34, 0, TAU, 44, ink, 7.0, true)
			c.draw_arc(Vector2(-4, 0), 10, 0, TAU, 28, ink, 6.0, true)
			for q in 5: c.draw_circle(Vector2(-4, 0) + Vector2.from_angle(PI + (q - 2) * 0.75) * 21.0, 3.6, ink, true, -1.0, true)
			var grip := _ring(Vector2(-4, 0), 46, -0.72, 0.72, 14)
			var inner := _ring(Vector2(-4, 0), 19, -0.72, 0.72, 14)
			inner.reverse()
			grip.append_array(inner)
			c.draw_colored_polygon(grip, ink)
		"gas":
			for y: float in [-20.0, 8.0]: _stroke(c, PackedVector2Array([Vector2(-26, y + 20), Vector2(0, y - 6), Vector2(26, y + 20)]), ink, 11.0)
		"look":
			_stroke(c, PackedVector2Array([Vector2(0, -40), Vector2(0, -24)]), ink, 9.0) # il gambo che lo appende al parabrezza
			c.draw_style_box(box(Color.TRANSPARENT, 17, ink, 8), Rect2(-40, -24, 80, 44))
			_stroke(c, PackedVector2Array([Vector2(-16, 6), Vector2(-4, -6)]), ink, 6.0)
			_stroke(c, PackedVector2Array([Vector2(2, 6), Vector2(14, -6)]), ink, 6.0)
		"pause":
			for x: float in [-14.0, 14.0]: _stroke(c, PackedVector2Array([Vector2(x, -23), Vector2(x, 23)]), ink, 13.0)
		"item": # cubo ancora da prendere
			c.draw_style_box(box(Color.TRANSPARENT, 14, Color(ink, 0.5), 7), Rect2(-34, -34, 68, 68))
			middle(c, "?", 0, -27, 54, Color(ink, 0.6))
	c.draw_set_transform(Vector2.ZERO)

# ---------- informazioni ----------

static func _bar(c: CanvasItem, d: Dictionary) -> void:
	c.draw_style_box(box(Color(INK, 0.8), 38), Rect2(0, 0, 640, 76))
	var cuts := []
	if d.kind == "gara":
		cuts = [200.0, 434.0]
		var risky: bool = d.risk > 0
		var col := (ALARM if d.risk == 1 else ALARM.lightened(0.45)) if risky else GOLD
		var of: String = "a rischio" if risky else str(d.of)
		var w := wide(d.big, 62) + 10.0 + wide(of, 30)
		var x := 104.0 - w * 0.5
		text(c, d.big, x, 5, 62, col)
		text(c, of, x + w - wide(of, 30), 31, 30, col if risky else WHITE)
		if d.laps <= 6:
			var lap := "Giro %d" % d.lap
			var tick: float = (116.0 - 8.0 * (d.laps - 1)) / d.laps
			x = 317.0 - (wide(lap, 30) + 12.0 + 116.0) * 0.5
			text(c, lap, x, 23, 30, WHITE)
			for i: int in d.laps:
				c.draw_style_box(box(PEACH if i < d.lap else Color(WHITE, 0.28), 6), Rect2(x + wide(lap, 30) + 12.0 + i * (tick + 8.0), 32, tick, 12))
		else:
			middle(c, "Giro %d di %d" % [d.lap, d.laps], 317, 22, 32, WHITE)
		clock(c, d.time, 530.0 - clock_wide(d.time, 42) * 0.5, 17, 42, WHITE)
	else:
		if d.lap > 0:
			cuts = [140.0, 372.0]
			middle(c, "Giro %d" % d.lap, 78, 21, 34, PEACH)
			clock(c, d.time, 256.0 - clock_wide(d.time, 56) * 0.5, 9, 56, WHITE)
		else:
			cuts = [300.0]
			middle(c, d.time, 156, 9, 56, WHITE)
		var from: float = cuts[-1]
		var mid := (from + 628.0) * 0.5
		var some: bool = d.record != ""
		var w := wide("Record", 30) + (10.0 + clock_wide(d.record, 32) if some else wide(" ancora da fare", 30))
		text(c, "Record" if some else "Record ancora da fare", mid - w * 0.5, 23, 30, PEACH)
		if some: clock(c, d.record, mid - w * 0.5 + wide("Record", 30) + 10.0, 21, 32, WHITE)
	for x: float in cuts:
		c.draw_rect(Rect2(x, 20, 2, 36), Color(WHITE, 0.25))

## Il numero grande: la posizione, oppure il tempo (allenamento) o i metri (Contro il tempo).
static func _place(c: CanvasItem, st: String, d: Dictionary) -> void:
	var col: Color = (ALARM if d.risk == 1 else ALARM.lightened(0.45)) if d.risk > 0 else WHITE
	if st == "fumetto":
		if d.kind != "gara":
			plate(c, Rect2(0, 0, 300, 96), GOLD)
			clock(c, d.time, 150.0 - clock_wide(d.time, 76) * 0.5, 10, 76, INK, 0, slant())
			return
		plate(c, Rect2(0, 0, 190, 128), col if d.risk > 0 else GOLD)
		var px: int = 112 if str(d.big).length() < 3 else 86
		var w := wide(d.big, px)
		var x := 95.0 - (w + 4.0 + wide(d.short, 36)) * 0.5
		text(c, d.big, x, 118.0 - px, px, INK, 0, slant())
		text(c, d.short, x + w + 4.0, 76, 36, INK, 0, slant())
		if d.risk > 0:
			c.draw_style_box(box(INK, 8, Color.TRANSPARENT, 0, 0.17), Rect2(20, -14, 132, 34))
			middle(c, "A rischio", 86, -11, 27, ALARM, 0, slant())
		return
	if d.kind != "gara":
		clock(c, d.time, 4, 14, 92, WHITE, 14)
		return
	text(c, d.big, 2, -4, 124, col, 18)
	var x := wide(d.big, 124) + 14.0
	if d.risk > 0: text(c, "a rischio", x, 28, 34, col, 10)
	text(c, d.of, x, 66, 34, WHITE, 10)

static func _line(c: CanvasItem, st: String, id: String, size: Vector2, d: Dictionary) -> void:
	var comic := st == "fumetto"
	var f := slant() if comic else HEAD
	var edge := 0 if comic else 10
	if comic:
		plate(c, Rect2(Vector2.ZERO, size), INK if id == "giro" else WHITE)
	var ink := INK if comic else WHITE
	if id == "giro":
		var s: String = ("Giro %d/%d" if comic else "Giro %d di %d") % [d.lap, d.laps] if d.kind == "gara" else "Giro %d" % d.lap
		if comic: middle(c, s, size.x * 0.5, size.y * 0.5 - 18, 36, PEACH, 0, f)
		else: text(c, s, 0, 2, 32, PEACH, edge)
		return
	var px := 36 if comic else 32
	var y := size.y * 0.5 - px * 0.5
	if d.kind == "gara":
		clock(c, d.time, size.x * 0.5 - clock_wide(d.time, px) * 0.5 if comic else 0.0, y, px, ink, edge, f)
		return
	var x := 24.0 if comic else 0.0
	if d.record == "":
		text(c, "Record ancora da fare", x, y, 30, ink, edge, f)
		return
	text(c, "Record", x, y, 32, ink, edge, f)
	clock(c, d.record, x + wide("Record ", 32) + (20.0 if comic else 2.0), y, 32, ink, edge, f)

## Righe: {place, who, name, more, own, team, cut}. more = distacco o tempo, cut = da qui in giu' si e' eliminati.
static func _rows(c: CanvasItem, st: String, rows: Array) -> void:
	for i in rows.size():
		var r: Dictionary = rows[i]
		var team: Color = Modes.TEAM_COLORS[r.team] if r.team >= 0 else Color.TRANSPARENT
		match st:
			"pulito":
				var y := i * STEP
				if r.cut: c.draw_rect(Rect2(0, y - 6, 236, 3), ALARM)
				face(c, r.who, Vector2(26, y + 24), 24, Color(INK, 0.55), team if r.team >= 0 else GOLD, 4.0 if r.team >= 0 or r.own else 0.0)
				text(c, r.name, 62, y + 11, 27, GOLD if r.own else WHITE, 8)
				text(c, r.more, 172, y + 11, 27, PEACH if str(r.more).begins_with("-") else (SKY if str(r.more).begins_with("+") else WHITE), 8)
			"fumetto":
				var y := i * 56.0
				var w: float = 232.0 if str(r.more).length() < 6 else 310.0
				plate(c, Rect2(8 - i * 2, y, w - 18, 48), team.lightened(0.45) if r.team >= 0 and not r.own else (GOLD if r.own else WHITE))
				if r.cut: c.draw_rect(Rect2(0, y - 6, 226, 4), ALARM)
				text(c, str(r.place), 22 - i * 2, y + 8, 30, INK, 0, slant())
				face(c, r.who, Vector2(74 - i * 2, y + 24), 21, Color(INK, 0.15), INK, 0.0)
				text(c, r.name, 104 - i * 2, y + 9, 28, INK, 0, slant())
				if w > 300: text(c, r.more, 210, y + 9, 28, INK, 0, slant())
			_:
				var rad := 36.0 if r.own else 29.0
				var y := 38.0 + i * 70.0
				if r.cut: c.draw_rect(Rect2(8, y - 37, 100, 4), ALARM)
				face(c, r.who, Vector2(40, y), rad, Color(INK, 0.8), team if r.team >= 0 else (GOLD if r.own else Color(WHITE, 0.55)), 5.0 if r.own or r.team >= 0 else 3.0)
				text(c, str(r.place), 48 + rad, y - 17, 32, GOLD if r.own else WHITE, 9)
				text(c, r.more, 52 + rad + wide(str(r.place), 32), y - 12, 25, WHITE, 8)

static func _map(c: HudPiece, st: String, size: Vector2) -> void:
	if st == "fascia": c.draw_style_box(box(Color(INK, 0.55), 28), Rect2(Vector2.ZERO, size))
	elif st == "fumetto": plate(c, Rect2(Vector2.ZERO, size), Color("3b294d", 0.92))
	if c.track.size() < 2: return
	c.draw_set_transform((size - MAP) * 0.5)
	if st != "fascia": c.draw_polyline(c.track, Color(INK, 0.8), 12, true)
	c.draw_polyline(c.track, WHITE, 5.5, true)
	for b in c.bridges:
		c.draw_polyline(b, Color("263445"), 10, true)
		c.draw_polyline(b, Color("a8e8f7"), 5, true)
	c.draw_set_transform(Vector2.ZERO)

const MAP := Vector2(200, 140)
## I kart sulla minimappa: [posto, colore, chi gioca]. Chi gioca sta sopra a tutti.
static func dots(c: Control, st: String, map: HudPiece) -> void:
	if st == "" or map.data == null: return
	c.draw_set_transform((map.size - MAP) * 0.5)
	for d: Array in map.data:
		c.draw_circle(d[0], 12 if d[2] else 9, WHITE if d[2] else INK)
		c.draw_circle(d[0], 9 if d[2] else 6.5, d[1])

## Il posto in alto al centro: {conto, caldo, dono} oppure {scia, scatto} oppure {punti}.
static func _centre(c: CanvasItem, size: Vector2, d: Dictionary) -> void:
	var x := size.x * 0.5
	if d.has("conto"):
		if d.conto != "": middle(c, d.conto, x, 4, 78, [WHITE, GOLD, ALARM][d.caldo], 16)
		if d.dono != "": middle(c, d.dono, x + 130, 24, 40, Color("73ffb8"), 10)
	elif d.has("scia"):
		c.draw_style_box(box(Color(INK, 0.7), 18), Rect2(x - 98, 10, 196, 62))
		middle(c, "Scia!" if d.scatto else "Scia", x, 15, 30, SKY)
		c.draw_rect(Rect2(x - 82, 54, 164, 7), Color(SKY, 0.2))
		c.draw_rect(Rect2(x - 82, 54, 164.0 * d.scia, 7), SKY)
	else:
		for t in 2:
			var at := x - 122.0 + t * 126.0
			c.draw_style_box(box(Color(INK, 0.7), 18), Rect2(at, 10, 118, 62))
			c.draw_rect(Rect2(at + 12, 63, 94, 5), Modes.TEAM_COLORS[t])
			middle(c, str(d.punti[t]), at + 59, 16, 42, Modes.TEAM_COLORS[t].lightened(0.35))

## Avviso di pericolo: l'oggetto che arriva da dietro e un anello che pulsa piu' in fretta quando e' vicino. {id, near, beat}
static func _threat(c: CanvasItem, size: Vector2, d: Dictionary) -> void:
	var p := size * 0.5
	var r: float = 38.0 + d.beat * 6.0 * d.near
	c.draw_circle(p, r + 9.0, Color(0.95, 0.12, 0.2, 0.35 + 0.45 * d.beat))
	c.draw_circle(p, r, Color(0.08, 0.05, 0.14, 0.85))
	c.draw_arc(p, r + 9.0, -PI / 2, -PI / 2 + TAU * d.near, 40, Color("ffd23f"), 6.0, true)
	ItemIcons.draw(c, d.id, p, 27.0)

# ---------- comandi ----------

const WORDS := {"drift": "Drift", "brake": "Freno", "gas": "Gas"} ## nomi sotto l'icona; gli altri pulsanti si capiscono da soli

static func word_size(id: String) -> int:
	return 36 if id == "drift" else 26

static func _button(c: CanvasItem, st: String, id: String, r: float, d: Dictionary) -> void:
	var p := Vector2(r, r)
	var full: bool = id == "item" and d.get("item", "") != ""
	var ink := WHITE
	var s: float = r * {"look": 1.1, "pause": 1.0}.get(id, 1.0)
	match st:
		"fumetto":
			var tone: Color = {"drift": GOLD, "brake": Color("ff8a73"), "gas": Color("8fe08a"), "look": SKY}.get(id, WHITE)
			ink = INK
			c.draw_circle(p + Vector2(0, 2 if d.lit else 7), r, Color(INK, 0.6), true, -1.0, true)
			disc(c, p, r, tone.lightened(0.5) if d.lit else tone, INK, 5)
		"pulito":
			ink = INK if d.lit else WHITE
			disc(c, p, r, Color(WHITE, 0.92) if d.lit or full else Color(INK, 0.5), GOLD if full else Color(WHITE, 0.5), 5 if full else 2)
		_:
			ink = INK if d.lit or id == "drift" else WHITE
			disc(c, p, r, (WHITE if d.lit else PEACH) if id == "drift" else (WHITE if d.lit or full else Color(INK, 0.8)), GOLD, 5 if full else 0)
	var word: String = WORDS.get(id, "")
	if word != "":
		middle(c, word, r, r + r * 0.32, word_size(id), ink, 0, slant() if st == "fumetto" else HEAD)
		icon(c, id, p - Vector2(0, r * 0.24), r * 1.06, ink)
	elif not full:
		icon(c, id, p, s, ink)
	if id == "item":
		_item(c, p, r, d)
	elif id == "drift":
		_charge(c, p, r, d)

## Cosa si ha in mano, quanti ne restano e quanto dura ancora: {item, n, left, blink}
static func _item(c: CanvasItem, p: Vector2, r: float, d: Dictionary) -> void:
	if d.left > 0.0: # negli ultimi istanti l'anello lampeggia
		c.draw_arc(p, r + 9.0, -PI / 2, -PI / 2 + TAU * d.left, 44, Color("ff4d5e") if d.blink else Color("ffe27a"), 9.0, true)
	if d.item == "": return
	ItemIcons.draw(c, d.item, p, r * 0.72)
	if d.n > 1: text(c, "x%d" % d.n, p.x + 24, p.y + 18, 40, WHITE, 12)

## Attorno a DRIFT: carica dello scatto, oppure il lampeggio quando si puo' fare un'acrobazia. {charge, level, stunt, beat}
static func _charge(c: CanvasItem, p: Vector2, r: float, d: Dictionary) -> void:
	if d.stunt:
		c.draw_arc(p, r + 12 + d.beat * 10, 0, TAU, 48, Color(GOLD, 1.0 - d.beat * 0.5), 12, true)
		middle(c, "Acrobazia!", p.x, p.y - r - 52, 34, GOLD, 10)
	if d.charge > 0.0:
		c.draw_arc(p, r + 12, -PI / 2, -PI / 2 + TAU * d.charge, 48, KartView.LEVELS[d.level - 1] if d.level > 0 else Color.WHITE, 12, true)

static func _arrow(c: CanvasItem, st: String, id: String, size: Vector2, d: Dictionary) -> void:
	var r := size.x * 0.5
	var p := Vector2(r, r)
	if st == "fumetto":
		c.draw_circle(p + Vector2(0, 2 if d.lit else 7), r, Color(INK, 0.6), true, -1.0, true)
		disc(c, p, r, GOLD if d.lit else Color(WHITE, 0.82), INK, 5)
		icon(c, id, p, r * 1.1, INK)
	else:
		disc(c, p, r, Color(WHITE, 0.92) if d.lit else Color(INK, 0.5), Color(WHITE, 0.5), 2)
		icon(c, id, p, r * 1.05, INK if d.lit else WHITE)

## Sterzo di Fascia unica: un pezzo solo, il dito scivola da una meta' all'altra. {side}
static func _lever(c: CanvasItem, size: Vector2, d: Dictionary) -> void:
	c.draw_style_box(box(Color(INK, 0.5), 80, Color(WHITE, 0.45), 2), Rect2(Vector2.ZERO, size))
	if d.side != 0:
		var left: bool = d.side < 0
		var key := "leva %s" % left
		if not _boxes.has(key):
			var s := box(Color(PEACH, 0.8), 0).duplicate() as StyleBoxFlat
			for q: Corner in ([CORNER_TOP_LEFT, CORNER_BOTTOM_LEFT] if left else [CORNER_TOP_RIGHT, CORNER_BOTTOM_RIGHT]): s.set_corner_radius(q, 78)
			_boxes[key] = s
		c.draw_style_box(_boxes[key], Rect2(3 if left else size.x * 0.5, 3, size.x * 0.5 - 3, size.y - 6))
	c.draw_rect(Rect2(size.x * 0.5 - 1, 34, 2, size.y - 68), Color(WHITE, 0.3))
	for q: float in [-1.0, 1.0]:
		icon(c, "sx" if q < 0 else "dx", Vector2(size.x * 0.5 + q * 110.0, size.y * 0.5), 96, INK if d.side == q else WHITE)

## Slider: si puo' appoggiare il dito dove si vuole nella sua meta' di schermo. {knob}
static func _slider(c: CanvasItem, size: Vector2, d: Dictionary) -> void:
	var p := size * 0.5
	c.draw_line(p - Vector2(TouchControls.TRAVEL, 0), p + Vector2(TouchControls.TRAVEL, 0), Color(WHITE, 0.45), 10, true)
	for q: float in [-1.0, 1.0]:
		var tip := p + Vector2(q * (TouchControls.TRAVEL + 62), 0)
		c.draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-q * 34, -28), tip + Vector2(-q * 34, 28)]), Color(WHITE, 0.8))
	disc(c, p + Vector2(d.knob * TouchControls.TRAVEL, 0), 42, Color(WHITE, 0.88), INK, 3)

# ---------- esempi ----------

## Dati finti per le anteprime: una gara a meta'.
static func sample(st: String, id: String) -> Variant:
	match id:
		"fascia", "posizione", "giro", "tempo": return {"kind": "gara", "big": "3°", "of": "su 8", "short": "/8", "risk": 0, "lap": 2, "laps": 3, "time": "1:12.48", "record": ""}
		"classifica":
			var me: int = Settings.v.character
			var five := [1, 2, 3, 4, 5] if st == "fascia" else ([2, 4] if st == "pulito" else [2, 3, 4])
			return five.map(func(p: int) -> Dictionary: return {"place": p, "who": me if p == 3 else (me + p * 3) % 20, "name": "Tu" if p == 3 else short_name(Catalog.characters[(me + p * 3) % 20].nome), "more": "" if st != "pulito" else ("-0.8" if p < 3 else "+1.3"), "own": p == 3, "team": -1, "cut": false})
		"mappa": return []
		"centro": return {"scia": 0.7, "scatto": false}
		"avviso": return {"id": "girandola", "near": 0.6, "beat": 0.5}
		"sterzo": return {"side": 0}
		"slider": return {"knob": 0.0}
		"item": return {"lit": false, "item": "gazzosa", "n": 1, "left": 0.0, "blink": false}
		"drift": return {"lit": false, "charge": 0.0, "level": 0, "stunt": false, "beat": 0.0}
	return {"lit": false}

static func short_name(s: String) -> String:
	s = s.get_slice(" ", 0) if s.length() > 9 else s
	return s if s.length() <= 9 else s.left(8) + "…"

## Il tracciato ridotto alla misura della minimappa: [punti, come portarci un posto della pista].
static func shrink(pts: PackedVector2Array) -> Array:
	var b := Rect2(pts[0], Vector2.ZERO)
	for p in pts: b = b.expand(p)
	var k := minf((MAP.x - 20.0) / maxf(b.size.x, 1.0), (MAP.y - 20.0) / maxf(b.size.y, 1.0))
	var t := Transform2D(0.0, Vector2(k, k), 0.0, MAP * 0.5 - b.get_center() * k)
	return [t * pts, t]

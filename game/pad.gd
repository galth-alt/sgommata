class_name Pad
extends CanvasLayer
## Gamepad: legge qualsiasi pad (tasti, levette, grilletti, o pad che si presentano come tastiera) e muove la selezione nei menu.
## Un comando e' una lista di codici: "b0" = tasto, "a5+" = asse e verso, "k4194320" = tasto di tastiera. Ogni tipo di pad (TYPES) ha tasti di partenza, nomi dei tasti e modifiche sue: queste stanno in Settings.v.pads, il tipo scelto in Settings.v.pad_type.
## In gara i comandi li legge TouchControls; la schermata iniziale ha il suo, in boot/title.gd.

const ACTIONS := {"left": "STERZA A SINISTRA", "right": "STERZA A DESTRA", "gas": "GAS", "brake": "FRENO", "drift": "DRIFT", "item": "OGGETTO", "look": "GUARDA DIETRO", "pause": "PAUSA"}
const START := {"left": ["a0-", "b13"], "right": ["a0+", "b14"], "gas": ["b0", "a5+"], "brake": ["b1", "a4+"], "drift": ["b10"], "item": ["b9", "b2"], "look": ["b3"], "pause": ["b6", "b4"]}
const TYPES := {"auto": "AUTOMATICO", "play": "PLAYSTATION", "xbox": "XBOX", "esterno": "ESTERNO"}
## Cio' che cambia rispetto a START. Su Android 15 e 16 sono i grilletti che valgono solo premuto o no, comuni nei pad esterni.
const OWN := {"esterno": {"gas": ["b0", "a5+", "b16"], "brake": ["b1", "a4+", "b15"]}}
const DEAD := 0.18 ## gioco delle levette attorno al centro
const FIRM := 0.5 ## da qui in poi un asse vale come un tasto premuto
const NAMES := {
	"xbox": ["A", "B", "X", "Y", "Vista", "Guida", "Menu", "L3", "R3", "LB", "RB"],
	"play": ["Croce", "Cerchio", "Quadrato", "Triangolo", "Share", "PS", "Options", "L3", "R3", "L1", "R1"],
	"esterno": ["A", "B", "X", "Y", "Select", "Home", "Start", "L3", "R3", "L1", "R1"],
	"nintendo": ["B", "A", "Y", "X", "−", "Home", "+", "L3", "R3", "L", "R"],
}
const TRIGGERS := {"xbox": ["LT", "RT"], "play": ["L2", "R2"], "esterno": ["L2", "R2"], "nintendo": ["ZL", "ZR"]}
const AXES := ["Levetta sinistra", "Levetta sinistra", "Levetta destra", "Levetta destra"]

static var active := false ## l'ultimo comando e' arrivato da un pad: lo schermo si libera dei pulsanti inutili
static var seen := {} ## pad da cui e' arrivato qualcosa

var main: Node ## chi sa quale schermata e' davanti: pad_scope()
var at: Control ## elemento scelto
var frame := Control.new()
var catch_ := Callable() ## in attesa del tasto da assegnare
var _rest := {} ## valori degli assi quando si e' iniziato ad aspettare
var _wait := 0.0
var _held := Vector2i.ZERO
var _free := true ## falso finche' non si lascia la direzione
var _place := "" ## schermata e passo attuali
var _where := {} ## schermata -> posto dell'elemento scelto

func _init(m: Node = null) -> void:
	main = m
	name = "Pad"
	layer = 100

func _ready() -> void:
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.draw.connect(_outline)
	add_child(frame)
	Input.joy_connection_changed.connect(_plugged)

# ---------- lettura ----------

static func codes(action: String) -> Array:
	var t := type()
	var own: Variant = Settings.v.pads.get(t, Settings.v.pad) # "pad" sono le modifiche fatte prima che i tipi esistessero
	var mine: Variant = own.get(action) if own is Dictionary else null
	return mine if mine is Array else start(t, action)

## Tasti di partenza di un comando per quel tipo di pad.
static func start(t: String, action: String) -> Array:
	return OWN.get(t, {}).get(action, START[action])

## Il tipo che vale adesso: quello scelto o, in automatico, quello riconosciuto dal nome del pad.
static func type() -> String:
	var t: String = Settings.v.pad_type
	if t != "auto" and TYPES.has(t):
		return t
	var k := kind()
	return "esterno" if k == "nintendo" else k

static func devices() -> Array:
	var all: Array = Array(Input.get_connected_joypads())
	for d: int in seen:
		if not d in all:
			all.append(d)
	return all

static func _value(code: String) -> float:
	var n := int(code.substr(1))
	match code[0]:
		"k":
			return float(Input.is_physical_key_pressed(n as Key))
		"b":
			for d: int in devices():
				if Input.is_joy_button_pressed(d, n as JoyButton):
					return 1.0
		"a":
			var most := 0.0
			var way := -1.0 if code.ends_with("-") else 1.0
			for d: int in devices():
				most = maxf(most, Input.get_joy_axis(d, n as JoyAxis) * way)
			return clampf(inverse_lerp(DEAD, 0.95, most), 0.0, 1.0)
	return 0.0

static func held(action: String) -> bool:
	return codes(action).any(func(c: String) -> bool: return _value(c) > 0.3)

## Sterzo con la levetta: fine al centro, pieno in fondo.
static func stick() -> float:
	return _steer("a")

## Sterzo con croce o tasti: -1, 0, 1.
static func cross() -> float:
	return signf(_steer("bk"))

static func _steer(kinds: String) -> float:
	var out := 0.0
	for side: String in ["left", "right"]:
		var most := 0.0
		for c: String in codes(side):
			if c[0] in kinds:
				most = maxf(most, _value(c))
		out += pow(most, 1.35) * (1.0 if side == "right" else -1.0)
	return out

## Il codice di cio' che e' stato premuto; "" se non e' una pressione.
static func code_of(e: InputEvent) -> String:
	if e is InputEventJoypadButton and e.pressed:
		return "b%d" % e.button_index
	if e is InputEventJoypadMotion and absf(e.axis_value) > FIRM:
		return "a%d%s" % [e.axis, "+" if e.axis_value > 0.0 else "-"]
	if e is InputEventKey and e.pressed and not e.echo:
		return "k%d" % (e.physical_keycode if e.physical_keycode != 0 else e.keycode)
	return ""

## I nomi dei tasti di un comando. Un grilletto puo' avere due codici (con la corsa o senza): si nomina una volta.
static func labels(action: String) -> Array:
	var out := []
	for c: String in codes(action):
		if not label(c) in out: out.append(label(c))
	return out

## Come si chiama quel tasto sul pad collegato.
static func label(code: String) -> String:
	var n := int(code.substr(1))
	var brand := type()
	if brand == "esterno" and kind() == "nintendo":
		brand = "nintendo"
	match code[0]:
		"k":
			return "Tasto " + OS.get_keycode_string(n as Key)
		"a":
			if n in [4, 5]:
				return TRIGGERS[brand][n - 4]
			return AXES[n] + ([" ←", " →"] if n % 2 == 0 else [" ↑", " ↓"])[int(code.ends_with("+"))] if n < 4 else "Asse %d%s" % [n, code.right(1)]
	if n in [11, 12, 13, 14]:
		return "Croce direzionale " + ["↑", "↓", "←", "→"][n - 11]
	if n in [15, 16]:
		return TRIGGERS[brand][n - 15]
	return NAMES[brand][n] if n < 11 else "Tasto %d" % (n - 19 if n >= 20 else n) # da 20 in su Android numera i tasti senza nome

static func kind() -> String:
	return kind_of(title())

## La marca dal nome con cui il pad si presenta. Senza pad si mostrano i nomi Xbox, i piu' comuni.
static func kind_of(s: String) -> String:
	s = s.to_lower()
	for w: String in ["nintendo", "switch", "joy-con", "pro controller"]:
		if w in s: return "nintendo"
	for w: String in ["playstation", "ps3", "ps4", "ps5", "dualshock", "dualsense", "sony"]:
		if w in s: return "play"
	if s == "wireless controller": # cosi' si presentano i DualShock 4 e i DualSense via Bluetooth
		return "play"
	return "xbox" if s == "" or "xbox" in s or "x-box" in s or "microsoft" in s else "esterno"

static func title() -> String:
	for d in Input.get_connected_joypads():
		return Input.get_joy_name(d)
	return ""

## Assegna un solo tasto a un comando e lo toglie agli altri, che altrimenti scatterebbero insieme.
static func assign(action: String, code: String) -> void:
	var all := {}
	for a: String in ACTIONS:
		all[a] = codes(a).filter(func(c: String) -> bool: return c != code)
	all[action] = [code]
	_keep(type(), all)

## Tasti di partenza per il tipo che vale adesso; le modifiche agli altri tipi restano.
static func reset() -> void:
	_keep(type(), {})

static func _keep(t: String, all: Dictionary) -> void:
	var d: Dictionary = Settings.v.pads.duplicate()
	d[t] = all
	Settings.put("pads", d)

# ---------- eventi ----------

func _plugged(d: int, on: bool) -> void:
	if on:
		return
	seen.erase(d)
	if active and Input.get_connected_joypads().is_empty():
		_let_go()
		if main and main.race and main.race.results == null and main.race.pause_box == null: # senza pad il kart resterebbe senza guida
			main.race.toggle_pause()

func _let_go() -> void:
	active = false
	at = null
	frame.queue_redraw()

func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch or e is InputEventMouseButton:
		if e.pressed and active:
			_let_go()
		return
	var joy := e is InputEventJoypadButton or e is InputEventJoypadMotion
	if not joy and not e is InputEventKey:
		return
	if joy:
		seen[e.device] = true
	var code := code_of(e)
	if catch_.is_valid():
		get_viewport().set_input_as_handled()
		_caught(e, code)
		return
	if joy and code != "":
		active = true
	if not joy and (_typing() or not code in codes_all()): # la tastiera vera resta com'era, tranne i tasti assegnati e i menu
		if _typing() or not _menu_key(e):
			return
	if joy or code in codes_all():
		get_viewport().set_input_as_handled()
	if code == "":
		return
	if code in codes("pause") and not code[0] == "a" and main.race and main.race.results == null:
		main.race.toggle_pause()
		return
	var scope: Control = main.pad_scope()
	if scope == null or code[0] == "a":
		return
	var yes: bool = code in codes("gas") or (code == "b0" and not code in codes("brake")) or code == "k%d" % KEY_ENTER
	if yes:
		_press(scope)
	elif code in codes("brake") or (code == "b1" and not code in codes("gas")):
		_back()

static func codes_all() -> Array:
	var out := []
	for a: String in ACTIONS:
		out.append_array(codes(a))
	return out

func _typing() -> bool:
	var f := get_viewport().gui_get_focus_owner()
	return f is LineEdit and f.is_editing()

func _menu_key(e: InputEventKey) -> bool:
	if not e.keycode in [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_ENTER] or main.pad_scope() == null:
		return false
	if e.pressed and not e.echo:
		active = true
	get_viewport().set_input_as_handled()
	return true

## Aspetta un tasto qualsiasi e lo passa a done.
func listen(done: Callable) -> void:
	catch_ = done
	_rest.clear()
	for d: int in devices():
		for a in 10:
			_rest["%d:%d" % [d, a]] = Input.get_joy_axis(d, a as JoyAxis)

## Un asse vale solo se si e' mosso davvero: certi grilletti da fermi non stanno a zero.
func _caught(e: InputEvent, code: String) -> void:
	if e is InputEventJoypadMotion:
		var moved: float = e.axis_value - float(_rest.get("%d:%d" % [e.device, e.axis], 0.0))
		code = "a%d%s" % [e.axis, "+" if moved > 0.0 else "-"] if absf(moved) > 0.6 and absf(e.axis_value) > 0.35 and signf(moved) == signf(e.axis_value) else ""
	if code == "" or code == "k%d" % KEY_ESCAPE:
		return
	var f := catch_
	catch_ = Callable()
	_free = false
	f.call(code)

# ---------- selezione nei menu ----------

## Cio' che si puo' scegliere, nell'ordine della schermata.
static func choices(scope: Control) -> Array:
	return scope.find_children("*", "Control", true, false).filter(func(c: Control) -> bool:
		if not c.is_visible_in_tree() or c.is_queued_for_deletion(): return false
		return (c is BaseButton and not c.disabled) or c is LineEdit or (c is Slider and c.editable))

func _process(dt: float) -> void:
	if not active or main == null or catch_.is_valid():
		return
	var scope: Control = main.pad_scope()
	if scope == null:
		if at:
			at = null
			frame.queue_redraw()
		_place = ""
		_free = false
		return
	var now := "%d:%d" % [scope.get_instance_id(), scope.step if scope is MenuFlow else 0]
	if now != _place:
		if _place.get_slice(":", 0) == now.get_slice(":", 0): # un altro passo dello stesso menu: si riparte dal pulsante principale
			_where.erase(now)
		_place = now
		at = null
	if not _ok(scope):
		_first(scope, now)
	_move(scope, dt)
	if _ok(scope):
		_where[now] = choices(scope).find(at)
	frame.queue_redraw()

func _ok(scope: Control) -> bool:
	return is_instance_valid(at) and not at.is_queued_for_deletion() and at.is_visible_in_tree() and scope.is_ancestor_of(at) and not (at is BaseButton and at.disabled)

## Dove si era prima che la schermata si ridisegnasse; altrimenti il pulsante principale, altrimenti il primo.
func _first(scope: Control, key: String) -> void:
	var all := choices(scope)
	at = null
	if all.is_empty():
		return
	if _where.has(key):
		at = all[clampi(int(_where[key]), 0, all.size() - 1)]
		return
	at = all[0]
	for c: Control in all:
		if c.has_meta("principale"):
			at = c

func _direction() -> Vector2i:
	var x := int(held("right") or Input.is_physical_key_pressed(KEY_RIGHT)) - int(held("left") or Input.is_physical_key_pressed(KEY_LEFT))
	var y := int(Input.is_physical_key_pressed(KEY_DOWN)) - int(Input.is_physical_key_pressed(KEY_UP))
	for d: int in devices():
		y += int(Input.is_joy_button_pressed(d, JOY_BUTTON_DPAD_DOWN)) - int(Input.is_joy_button_pressed(d, JOY_BUTTON_DPAD_UP))
		x += int(Input.is_joy_button_pressed(d, JOY_BUTTON_DPAD_RIGHT)) - int(Input.is_joy_button_pressed(d, JOY_BUTTON_DPAD_LEFT))
		var v := Vector2(Input.get_joy_axis(d, JOY_AXIS_LEFT_X), Input.get_joy_axis(d, JOY_AXIS_LEFT_Y))
		if absf(v.y) > FIRM and absf(v.y) > absf(v.x):
			y += int(signf(v.y))
			x = 0
	return Vector2i(0, signi(y)) if y != 0 else Vector2i(signi(x), 0)

## Un passo subito, poi, tenendo premuto, uno dietro l'altro.
func _move(scope: Control, dt: float) -> void:
	var d := _direction()
	if d == Vector2i.ZERO:
		_free = true
	if d == Vector2i.ZERO or not _free or at == null:
		_held = Vector2i.ZERO
		return
	_wait -= dt
	if d == _held and _wait > 0.0:
		return
	_wait = 0.12 if d == _held else 0.38
	_held = d
	if at is LineEdit:
		at.release_focus()
	if at is Slider and d.x != 0:
		at.value += maxf(at.step, 0.05) * d.x
		return
	var to := neighbour(at, choices(scope), d)
	if to:
		at = to
		var up := at.get_parent()
		while up and up != scope.get_parent():
			if up is ScrollContainer:
				up.ensure_control_visible(at)
			up = up.get_parent()

## Il piu' vicino in quella direzione; chi sta di fronte vince su chi sta in diagonale.
static func neighbour(from: Control, all: Array, d: Vector2i) -> Control:
	var a := from.get_global_rect()
	var best: Control
	var least := INF
	for c: Control in all:
		if c == from:
			continue
		var b := c.get_global_rect()
		var ax := 0 if d.x != 0 else 1
		var way := d[ax]
		if (b.get_center()[ax] - a.get_center()[ax]) * way < 4.0:
			continue
		var gap := maxf((b.position[ax] - a.end[ax]) if way > 0 else (a.position[ax] - b.end[ax]), -8.0)
		if gap < -4.0: # si sovrappongono lungo la direzione: sta di lato, non davanti
			continue
		var o := 1 - ax
		var off := maxf(maxf(b.position[o] - a.end[o], a.position[o] - b.end[o]), 0.0)
		var score := gap + off * 3.0 + absf(b.get_center()[o] - a.get_center()[o]) * 0.1
		if score < least:
			least = score
			best = c
	return best

func _press(scope: Control) -> void:
	if not _ok(scope):
		_process(0.0)
		return
	_where[_place] = choices(scope).find(at) # premere puo' aprire un riquadro: chiudendolo si torna qui
	if at is OptionButton:
		PickList.open(main.page, at)
	elif at is BaseButton:
		at.pressed.emit()
	elif at is LineEdit:
		at.grab_focus()
		at.edit()

## Come il tasto indietro di Android.
func _back() -> void:
	var front: Control = main.pad_scope()
	if front is PadPanel or front is PickList:
		front.close()
	elif main.race and main.race.pause_box:
		main.race.toggle_pause()
	else:
		get_tree().root.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)

func _outline() -> void:
	if not active or not is_instance_valid(at) or not at.is_visible_in_tree():
		return
	var r := at.get_global_rect().grow(5.0)
	var s := StyleBoxFlat.new()
	s.draw_center = false
	s.border_color = Color.WHITE
	s.set_border_width_all(4)
	s.set_corner_radius_all(13)
	s.shadow_color = Color(0.03, 0.05, 0.1, 0.6)
	s.shadow_size = 5
	frame.draw_style_box(s, r)

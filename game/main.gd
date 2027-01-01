extends Node
## Menu: gara da soli, oppure stanza con gli amici vicini. Da ogni schermata si torna indietro di una, fino a quella iniziale.

const Updater := preload("res://boot/updater.gd")
const Musica := preload("res://boot/musica.gd")

var layer := CanvasLayer.new()
var music: AudioStreamPlayer ## quella dei menu: in gara tace
var net := Net.new()
var race: Race
var herald: Herald ## sipario e riprese della pista che sta per cominciare
var relay: Relay ## Eliminazione: tiene insieme le mappe; `race` e' quella in cui si sta
var page: Control ## contenuto della schermata attuale
var box: VBoxContainer
var note := ""
var training := false
var multi := false ## modalita' scelta: resta quella tornando al menu

func _ready() -> void:
	get_tree().root.set_meta("gioco_aperto", true) # boot/title.gd: da qui in poi le classi del gioco sono in memoria
	Settings.load_file()
	Catalog.ensure()
	if Settings.v.uid == "":
		Settings.put("uid", Crypto.new().generate_random_bytes(9).hex_encode())
	Engine.max_fps = Settings.v.fps
	RenderingServer.set_default_clear_color(MenuStyle.BG)
	music = Musica.of(get_tree())
	add_child(layer)
	add_child(Pad.new(self))
	net.name = "Net"
	add_child(net)
	net.joined.connect(room)
	net.lobby_changed.connect(func() -> void: if not _busy() and net.online: room())
	net.failed.connect(func(why: String) -> void:
		end_race()
		note = why
		friends())
	net.waiting.connect(func(why: String) -> void:
		screen("Attesa")
		text(why)
		button("Esci dalla stanza", leave_room))
	net.race_started.connect(func(info: Dictionary) -> void:
		clear()
		end_race()
		_run(info, net.seat(net.profile.uid), net))
	menu()
	Updater.passed("gioco") # il menu si apre: la versione scaricata funziona

func _process(_dt: float) -> void:
	music.want = 0.0 if _busy() else float(Settings.v.vol_music)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and not _busy():
		back()

func _unhandled_key_input(e: InputEvent) -> void:
	if e.is_pressed() and not e.is_echo() and e is InputEventKey and e.keycode == KEY_ESCAPE and not _busy() and not page is MenuFlow:
		get_viewport().set_input_as_handled()
		back()

## La schermata su cui agisce il gamepad: quella davanti a tutte. Nessuna mentre si guida.
func pad_scope() -> Control:
	if race:
		return race.pad_scope()
	if page is MenuFlow:
		return page.pad_scope()
	if not is_instance_valid(page):
		return null
	return page.get_node("Elenco") if page.has_node("Elenco") else page

## Cio' che si e' scelto nel menu diventa la proposta della stanza.
func _offer() -> void:
	for k: String in ["track", "cc", "bot_level", "laps", "mode", "cup", "picks"]:
		net.setup[k] = Settings.v[k]
	if not Modes.by_id(net.setup.mode).amici:
		net.setup.mode = "gara"

## Una schermata indietro: stanza -> amici -> circuito -> kart -> pilota -> configurazione -> schermata iniziale.
func back() -> void:
	if page is MenuFlow:
		page.previous() # chiude prima la classifica dei tempi, se e' aperta
	elif page and page.name == "Amici":
		net.close()
		menu(3)
	else:
		leave_room()

func leave_room() -> void:
	net.close()
	friends()

## Chiude la rete prima di cambiare scena: chi e' in stanza deve saperlo subito.
func home() -> void:
	net.close()
	get_tree().change_scene_to_file.call_deferred("res://boot/title.tscn") # il tasto indietro arriva mentre la scena e' bloccata: la si cambia a fine fotogramma

func profile() -> Dictionary:
	return {"uid": Settings.v.uid, "nome": Settings.v.nome, "character": Settings.v.character, "kart": Settings.v.kart, "team": Settings.v.team}

## Si corre, o sta per cominciare.
func _busy() -> bool:
	return race != null or is_instance_valid(herald)

func end_race() -> void:
	if is_instance_valid(herald):
		herald.queue_free()
	herald = null
	if relay:
		relay.queue_free()
		relay = null
		race = null
	if race:
		race.queue_free()
		race = null

## Mette in pista una gara gia' preparata da Modes.
func _run(info: Dictionary, seat: int, link: Net = null) -> void:
	_announce(info, func(h: Herald) -> void: _build(info, seat, link, h))

## Cala il sipario e solo quando si vede davvero si costruisce la pista: quel lavoro tiene fermo lo schermo.
func _announce(info: Dictionary, build: Callable) -> void:
	if not Herald.on:
		build.call(null)
		return
	var h := Herald.new(info)
	herald = h
	add_child(h)
	for q in 3:
		await get_tree().process_frame
	if is_instance_valid(h) and not h.is_queued_for_deletion():
		clear()
		build.call(h)

func _build(info: Dictionary, seat: int, link: Net, h: Herald) -> void:
	if Modes.nonstop(info):
		relay = Relay.new()
		relay.herald = h
		add_child(relay)
		relay.moved.connect(func(r: Race) -> void:
			race = r
			_listen())
		relay.begin(info, seat, link)
		race = relay.legs[0]
	else:
		race = Race.new()
		race.herald = h
		add_child(race)
		race.begin(info, seat, link)
	_listen()

func leave_race() -> void:
	var early := net.online and not net.info.is_empty()
	end_race()
	if not net.online:
		menu()
	elif early: # uscita a gara in corso: si lascia la stanza
		net.close()
		menu()
	else:
		room()

func clear() -> void:
	if is_instance_valid(page):
		layer.remove_child(page)
		page.queue_free()
		page = null

func screen(id: String) -> void:
	clear()
	page = Control.new()
	page.name = id
	layer.add_child(page)
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.theme = MenuStyle.theme()
	var bg := MenuBackdrop.new()
	page.add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var scroll := ScrollContainer.new()
	page.add_child(scroll)
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var c := CenterContainer.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(c)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", MenuStyle.flat(MenuStyle.PANEL, MenuStyle.LINE, 1, 16, 24))
	c.add_child(panel)
	box = VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	var title: String = { "Amici": "GIOCA CON GLI AMICI", "Stanza": "STANZA DI GARA", "Attesa": "CONNESSIONE" }.get(id, id.to_upper())
	box.add_child(MenuStyle.label(title, 44, MenuStyle.ACCENT, true))

func menu(step := 0) -> void:
	clear()
	var flow := MenuFlow.new()
	flow.name = "Menu"
	flow.start = step
	flow.local_multi = multi
	page = flow
	layer.add_child(flow)
	flow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	flow.home.connect(home)
	flow.solo.connect(func() -> void:
		multi = false
		training = flow.practice
		go())
	flow.multi_selected.connect(func() -> void:
		multi = true
		training = false
		friends())

func names_tracks() -> Array:
	return Catalog.tracks.map(func(e: Dictionary) -> String: return "%s - %s" % [e.nome, e.tema])

func driver_picks(done: Callable, teams := false) -> void:
	var row := pair()
	pick(row, "Pilota", Catalog.characters.map(func(e: Dictionary) -> String: return e.nome), Settings.v.character, func(i: int) -> void:
		Settings.put("character", i)
		done.call(), 270, 120)
	pick(row, "Kart", Catalog.karts.map(func(e: Dictionary) -> String: return e.nome), Settings.v.kart, func(i: int) -> void:
		Settings.put("kart", i)
		done.call(), 250, 70)
	if teams and not net.hosting: # a chi ospita sta sulla riga dei bot, per non allungare la stanza
		_team_pick(box, 200)

func _team_pick(where: Control, title_wide: int) -> void:
	pick(where, "Squadra", Modes.TEAMS, Settings.v.team, func(i: int) -> void:
		Settings.put("team", i)
		net.update_profile(profile()), 170, title_wide)

## Due scelte sulla stessa riga: la stanza deve stare in una schermata.
func pair() -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	box.add_child(h)
	return h

## Le scelte di chi ospita.
func _room_picks(id: String) -> void:
	var set_ := func(k: String) -> Callable: return func(i: int) -> void: net.update_setup(k, i)
	var modes := Modes.LIST.filter(func(m: Dictionary) -> bool: return m.amici)
	var row := pair()
	pick(row, "Modalità", modes.map(func(m: Dictionary) -> String: return str(m.nome).capitalize()), modes.find(Modes.by_id(id)), func(i: int) -> void: net.update_setup("mode", modes[i].id), 270, 120)
	var cc: Array = Catalog.phys.cc.keys()
	pick(row, "Motore", cc.map(func(k: String) -> String: return k + "cc"), maxi(cc.find(net.setup.cc), 0), func(i: int) -> void: net.update_setup("cc", cc[i]), 210, 110)
	row = pair()
	var laps := int(net.setup.get("laps", 0))
	if id == "torneo":
		pick(row, "Coppa", Modes.CUPS.map(func(c: Dictionary) -> String: return c.nome) + ["Le mie piste"], int(net.setup.get("cup", 0)), set_.call("cup"), 270, 120)
	else:
		pick(row, "Pista", Catalog.tracks.map(func(e: Dictionary) -> String: return e.nome), net.setup.track, set_.call("track"), 270, 120)
	var rounds := ["Consigliati" if id == "torneo" else "Consigliati (%d)" % Modes.laps_of(id, Catalog.tracks[net.setup.track], 0)]
	for i in RaceWorld.MAX_LAPS:
		rounds.append("1 giro" if i == 0 else "%d giri" % (i + 1))
	pick(row, "Giri", rounds, laps, set_.call("laps"), 250, 70)
	var levels: Array = ["No, solo amici"] + Catalog.phys.bot_levels.map(func(l: Dictionary) -> String: return "Fino a %d kart, livello %s" % [Modes.field(id), str(l.nome).to_lower()])
	row = pair()
	pick(row, "Bot", levels, int(net.setup.bot_level) + 1 if net.setup.bots else 0, func(i: int) -> void:
		net.setup.bot_level = maxi(i - 1, 0)
		net.update_setup("bots", i > 0), 370 if id == "squadre" else 540, 120)
	if id == "squadre":
		_team_pick(row, 100)

## Cosa si corre, per chi non ospita.
func _plan_text(id: String) -> String:
	var course: Dictionary = Catalog.tracks[clampi(int(net.setup.track), 0, Catalog.tracks.size() - 1)]
	var where: String = course.nome
	if id == "torneo":
		where = Modes.CUPS[int(net.setup.cup)].nome if int(net.setup.cup) < Modes.CUPS.size() else "piste scelte da chi ospita"
	var out := "%s: %s, %scc" % [str(Modes.by_id(id).nome).capitalize(), where, net.setup.cc]
	out += ", giri: %s" % ("consigliati" if id == "torneo" and int(net.setup.laps) == 0 else str(Modes.laps_of(id, course, int(net.setup.laps))))
	return out + ", bot: " + (str(Catalog.phys.bot_levels[clampi(int(net.setup.get("bot_level", 1)), 0, 3)].nome).to_lower() if net.setup.bots else "no")

# ---------- amici ----------
var list: VBoxContainer

func friends() -> void:
	screen("Amici")
	if note != "":
		text(note, Color("ff9a7a"))
		note = ""
	text("Vicini: tutti sullo stesso Wi-Fi, oppure collegati all'hotspot di uno di voi." + (" Lontani: create una stanza online e mandate il codice." if net.far_url != "" else ""))
	var n := LineEdit.new()
	n.placeholder_text = "Il tuo nome"
	n.text = Settings.v.nome
	n.max_length = 14
	n.custom_minimum_size = Vector2(720, 64)
	n.text_changed.connect(func(s: String) -> void: Settings.put("nome", s))
	box.add_child(n)
	button("CREA UNA STANZA", func() -> void:
		_offer()
		if net.host(profile()): room())
	if net.far_url != "":
		button("CREA UNA STANZA ONLINE", func() -> void:
			_offer()
			var prof := profile()
			screen("Attesa")
			text("Apro la stanza online...")
			button("Annulla", friends_again)
			net.host_far(prof))
	text("Stanze qui vicino:")
	list = VBoxContainer.new()
	box.add_child(list)
	var h := HBoxContainer.new()
	var code := LineEdit.new()
	code.placeholder_text = "Codice stanza"
	code.max_length = 7
	code.custom_minimum_size = Vector2(400, 64)
	h.add_child(code)
	var b := Button.new()
	b.text = "Entra col codice"
	b.custom_minimum_size = Vector2(310, 64)
	b.pressed.connect(func() -> void:
		var ip := RoomCode.decode(code.text)
		if net.far_url != "" and RoomCode.is_far(code.text):
			enter(code.text.strip_edges().to_upper(), true)
		elif ip == "":
			note = "Codice non valido."
			friends()
		else:
			enter(ip))
	h.add_child(b)
	box.add_child(h)
	button("Indietro", back)
	if not net.rooms_changed.is_connected(show_rooms):
		net.rooms_changed.connect(show_rooms)
	net.find()
	show_rooms()

func show_rooms() -> void:
	if page == null or page.name != "Amici" or not is_instance_valid(list):
		return
	for c in list.get_children():
		c.queue_free()
	if net.rooms.is_empty():
		var l := Label.new()
		l.text = "   ...sto cercando"
		list.add_child(l)
	for ip: String in net.rooms:
		var r: Dictionary = net.rooms[ip]
		var b := Button.new()
		b.text = "Stanza di %s   (%d/%d)%s" % [r.nome, r.giocatori, Net.MAX_PLAYERS, "  in gara" if r.in_gara else ""]
		b.custom_minimum_size = Vector2(720, 70)
		b.pressed.connect(enter.bind(ip))
		list.add_child(b)

func enter(ip: String, far := false) -> void:
	screen("Attesa")
	text("Entro nella stanza...")
	if far:
		button("Annulla", friends_again)
	net.join(ip, profile(), far)

func friends_again() -> void:
	net.close()
	friends()

var talk: LobbyChat

## La stanza si ridisegna a ogni novita', ma solo nella colonna di sinistra: la chat a destra resta viva con cio' che si sta scrivendo.
func _room_screen() -> void:
	if is_instance_valid(page) and page.name == "Stanza" and is_instance_valid(talk):
		for c in box.get_children():
			box.remove_child(c)
			c.queue_free()
		box.add_child(MenuStyle.label("STANZA DI GARA", 40, MenuStyle.ACCENT, true))
		return
	screen("Stanza")
	var panel: Control = box.get_parent()
	var holder: Control = panel.get_parent()
	holder.remove_child(panel)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 14)
	holder.add_child(columns)
	columns.add_child(panel)
	talk = LobbyChat.new()
	talk.custom_minimum_size = Vector2(400, 0)
	columns.add_child(talk)
	talk.setup(net)

func room() -> void:
	if _busy():
		return
	_room_screen()
	if net.hosting and net.far:
		text("Stanza online. Manda questo codice agli amici:  " + net.address, Color("ffc93c"))
	elif net.hosting:
		var ips := RoomCode.local_ips()
		text("Codice stanza:  " + (RoomCode.encode(ips[0]) if ips.size() > 0 else "nessun Wi-Fi o hotspot attivo"), Color("ffc93c"))
	else:
		text("Sei nella stanza. La gara la avvia chi ospita.", Color("ffc93c"))
	var who := []
	for id: int in net.players:
		var p: Dictionary = net.players[id]
		who.append("%s (%s)" % [p.nome, Catalog.characters[p.character].nome])
	text("Giocatori %d/%d:  %s" % [who.size(), Net.MAX_PLAYERS, ",  ".join(who)])
	if net.far:
		var state := text(net.far_state(), Color("8fd0ff"))
		var clock := Timer.new()
		clock.wait_time = 1.0
		clock.autostart = true
		clock.timeout.connect(func() -> void: state.text = net.far_state())
		state.add_child(clock)
	var id: String = Modes.by_id(str(net.setup.get("mode", "gara"))).id
	driver_picks(func() -> void: net.update_profile(profile()), id == "squadre")
	if net.hosting:
		_room_picks(id)
		button("VIA!", net.launch)
	else:
		text(_plan_text(id))
	var g := GridContainer.new()
	g.columns = 4
	for i in Net.PHRASES.size():
		var b := Button.new()
		b.text = Net.PHRASES[i]
		b.custom_minimum_size = Vector2(176, 56)
		b.add_theme_font_size_override("font_size", 22)
		b.pressed.connect(net.say.bind(i))
		g.add_child(b)
	box.add_child(g)
	button("Esci dalla stanza", leave_room)

# ---------- pezzi ----------
func text(s: String, c := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = s
	l.custom_minimum_size.x = 720
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_color_override("font_color", c)
	box.add_child(l)
	return l

func button(s: String, f: Callable) -> void:
	var b := MenuStyle.button(s, f, s == "VIA!" or s == "CREA UNA STANZA", 56)
	b.custom_minimum_size.x = 720
	box.add_child(b)

func pick(v: Control, title: String, names: Array, now: int, f: Callable, wide := 546, title_wide := 170) -> void:
	var h := HBoxContainer.new()
	var l := Label.new()
	l.text = title
	l.custom_minimum_size.x = title_wide
	var o := OptionButton.new()
	o.custom_minimum_size = Vector2(wide, 60)
	for n: String in names:
		o.add_item(n)
	o.get_popup().add_theme_font_size_override("font_size", 28)
	o.selected = clampi(now, 0, names.size() - 1)
	o.item_selected.connect(f)
	h.add_child(l)
	h.add_child(o)
	v.add_child(h)

## La tappa seguente di torneo o eliminazione, da soli.
func go_on() -> void:
	var more := Modes.next(race.info, race.world.order)
	end_race()
	if more.is_empty():
		menu()
		return
	_run(more, Modes.seat(more, "io"))

func go() -> void:
	clear()
	if training:
		_run(Race.training_info(Settings.v), 0)
	else:
		var info := Race.solo(Settings.v)
		_run(info, Modes.seat(info, "io"))

func _listen() -> void:
	if race.quit_race.is_connected(leave_race):
		return
	if race.net:
		race.onward.connect(net.launch_next)
		race.quit_race.connect(leave_race)
		race.home.connect(home)
		return
	race.onward.connect(go_on)
	race.home.connect(home)
	race.again.connect(func() -> void:
		end_race()
		go())
	race.quit_race.connect(leave_race)

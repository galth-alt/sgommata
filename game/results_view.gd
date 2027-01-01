class_name ResultsView
extends Control
## Risultati a fine gara: posizione e tempi di chi gioca a sinistra, sotto il podio (Podium), classifica completa a destra. In allenamento la classifica e' quella dei propri giri.

signal again
signal leave
signal onward ## prossima gara di torneo o eliminazione

var race: Race
var board: RecordsView

func setup(r: Race) -> void:
	race = r
	name = "Risultati"
	theme = MenuStyle.theme()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_title()
	_cards()
	_table()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_inside_tree():
		if is_instance_valid(board) and not board.is_queued_for_deletion():
			board.close()
		else:
			leave.emit()

## Velo scuro dietro al titolo e ai riquadri: si leggono anche su un cielo chiaro.
func _draw() -> void:
	var w := size.x
	var dark := Color(0.03, 0.06, 0.12, 0.82)
	var clear := Color(0.03, 0.06, 0.12, 0.0)
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(w, 0), Vector2(w, 190), Vector2(0, 190)]), PackedColorArray([dark, dark, clear, clear]))
	draw_polygon(PackedVector2Array([Vector2(0, size.y - 190), Vector2(w, size.y - 190), Vector2(w, size.y), Vector2(0, size.y)]), PackedColorArray([clear, clear, dark, dark]))

func _title() -> void:
	var w := race.world
	var place := w.order.find(race.own) + 1 # 0 = si guardava soltanto
	var done := race.own >= 0 and w.karts[race.own].finish_time >= 0.0
	var color := Podium.METAL[place - 1] if place in [1, 2, 3] else MenuStyle.WHITE
	var big := "VITTORIA!" if place == 1 else "%d° POSTO" % place
	var more := ""
	var s: Dictionary = race.info.get("serie", {})
	if race.training or race.mode == "tempo":
		big = "ALLENAMENTO" if race.training else "%d m" % int(w.rules.distance())
		color = MenuStyle.MINT
		more = ("con cubi" if race.cubes else "senza cubi") if race.training else "contro il tempo"
	elif race.mode == "torneo":
		more = "gara %d di %d" % [int(s.tappa) + 1, s.piste.size()]
		if Modes.last_leg(race.info):
			var t := Modes.table(race.info, w.order)
			for p in t.size():
				if _is_own(t[p].g):
					place = p + 1
			color = Podium.METAL[place - 1] if place in [1, 2, 3] else MenuStyle.WHITE
			big = "LA COPPA È TUA!" if place == 1 else "%d° NEL TORNEO" % place
			more = "classifica finale"
	elif Modes.qualifying(race.info):
		big = "POLE POSITION!" if place == 1 else ("PARTI %d°" % place if race.best_lap(race.own) > 0.0 else "SENZA TEMPO")
		more = "qualifica"
	elif race.mode == "eliminazione":
		more = "finale" if int(s.salvi) == 0 else "passano in %d" % int(s.salvi)
		if place == 0:
			big = "FINALE" if int(s.salvi) == 0 else "ELIMINAZIONE"
			color = MenuStyle.WHITE
		elif int(s.salvi) > 0:
			big = "SALVO!" if place <= int(s.salvi) else "ELIMINATO"
			color = MenuStyle.MINT if place <= int(s.salvi) else Color("ff6a5c")
	elif race.mode == "squadre":
		var won := Modes.team_winner(race.info, w.order)
		big = "VINCONO I %s" % Modes.TEAMS[won]
		color = Modes.TEAM_COLORS[won].lightened(0.2)
		more = "la tua squadra" if race.own >= 0 and int(race.grid_info[race.own].team) == won else "%d° posto" % place
	elif race.mode == "sorpresa":
		more = str(Twists.LIST[race.info.twist].nome).to_lower()
	if not done and place > 0 and (race.mode in ["gara", "sorpresa"] or race.mode == "granpremio" and not w.alone):
		big = "NON ARRIVATO"
		color = MenuStyle.WHITE
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", -8)
	v.position = Vector2(44, 18)
	add_child(v)
	var l := MenuStyle.label(big, 84 if big.length() < 13 else 66, color, true)
	v.add_child(l)
	v.add_child(MenuStyle.label("%s  ·  %s cc%s" % [w.track.data.nome, race.cc, "  ·  " + more if more != "" else ""], 24, MenuStyle.WHITE, false, true))
	l.pivot_offset = Vector2(0, 50)
	l.scale = Vector2.ONE * 1.5
	l.modulate.a = 0.0
	var tw := create_tween().set_parallel()
	tw.tween_property(l, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "modulate:a", 1.0, 0.2)

func _cards() -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	add_child(h)
	h.set_anchors_preset(PRESET_BOTTOM_LEFT)
	h.anchor_right = 0.45
	h.offset_left = 44; h.offset_right = 0; h.offset_top = -112; h.offset_bottom = -24
	var id: String = race.world.track.data.id
	if race.mode == "tempo":
		var far := Records.farthest(id, race.cc)
		_card(h, "TEMPO DI GARA", Race.clock(race.world.karts[0].finish_time), "")
		_card(h, "TRAGUARDI", str(race.world.rules.passed), "")
		_card(h, "NUOVO RECORD!" if race.record else "RECORD PISTA", "%d m" % int(far.tempo) if not far.is_empty() else "—", Records.kart_name(far.kart) if not far.is_empty() else "", race.record)
		return
	if race.own < 0:
		return
	var me := race.world.karts[race.own]
	if race.world.arena():
		_card(h, "POSIZIONE", "%d°" % (race.world.order.find(race.own) + 1), "su %d" % race.world.karts.size())
		if race.local and race.mode == "battaglia":
			_card(h, "PALLONCINI SCOPPIATI", str(race.world.rules.hits[race.own]), "")
		return
	var best := race.best_lap(race.own)
	if race.world.alone:
		_card(h, "MIGLIOR GIRO", Race.clock(best) if best > 0.0 else "—", "")
		var pole := race.best_lap(race.world.order[0])
		_card(h, "POLE", Race.clock(pole) if pole > 0.0 else "—", "")
		return
	if race.training:
		_card(h, "GIRI", str(race.laps_done().size()), "")
	else:
		_card(h, "TEMPO", Race.clock(me.finish_time) if me.finish_time >= 0.0 else "—", "")
	if race.local:
		_card(h, "MIGLIOR GIRO", Race.clock(best) if best > 0.0 else "—", "")
		if race.mode == "sorpresa": # le regole a sorpresa non fanno testo
			return
		var top := Records.best(id, race.cc, race.cubes)
		var mine := race.record
		_card(h, "NUOVO RECORD!" if mine else "RECORD PISTA", Race.clock(top.tempo) if not top.is_empty() else "—", Records.kart_name(top.kart) if not top.is_empty() else "", mine)

func _card(h: HBoxContainer, title: String, value: String, more: String, gold := false) -> void:
	var p := PanelContainer.new()
	p.size_flags_horizontal = SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", MenuStyle.flat(MenuStyle.ACCENT if gold else Color(MenuStyle.PANEL, 0.94), MenuStyle.ACCENT if gold else MenuStyle.LINE, 1, 12, 10))
	h.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", -4)
	p.add_child(v)
	var ink := MenuStyle.BG if gold else MenuStyle.WHITE
	v.add_child(MenuStyle.label(title, 17, MenuStyle.BG if gold else MenuStyle.MUTED, false, true))
	var row := HBoxContainer.new()
	v.add_child(row)
	row.add_child(MenuStyle.label(value, 36, ink, true))
	if more != "":
		MenuStyle.spacer(row)
		var l := MenuStyle.label(more, 17, ink)
		l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		row.add_child(l)

func _table() -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", MenuStyle.flat(Color(MenuStyle.BG, 0.93), MenuStyle.LINE, 1, 16, 14))
	add_child(p)
	p.set_anchors_preset(PRESET_FULL_RECT)
	p.anchor_left = 0.5
	p.offset_left = 0; p.offset_right = -36; p.offset_top = 20; p.offset_bottom = -20
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	p.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	head.add_child(MenuStyle.label("I TUOI GIRI" if race.training or race.mode == "tempo" else ("CLASSIFICA GENERALE" if race.mode == "torneo" else ("GRIGLIA DI PARTENZA" if race.world.alone else "CLASSIFICA")), 30, MenuStyle.MINT, true))
	MenuStyle.spacer(head)
	if race.local and race.mode in ["gara", "sorpresa", "granpremio"] and not race.training and not race.world.alone:
		var note := MenuStyle.label("miglior giro        tempo", 17, MenuStyle.MUTED)
		note.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		head.add_child(note)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 6)
	scroll.add_child(rows)
	_reveal.call_deferred(scroll, rows)
	if race.training or race.mode == "tempo":
		_laps(rows)
	elif race.mode == "torneo":
		_cup(rows)
	elif race.mode == "eliminazione":
		_knockout(rows)
	elif race.mode == "squadre":
		_teams(rows)
	elif race.world.arena():
		_arena(rows)
	elif race.world.alone:
		_grid(rows)
	else:
		_standings(rows)
	for i in rows.get_child_count(): # le righe compaiono una dopo l'altra
		var c: Control = rows.get_child(i)
		c.modulate.a = 0.0
		create_tween().tween_property(c, "modulate:a", 1.0, 0.25).set_delay(0.15 + mini(i, 10) * 0.07)
	var more := race.info.has("serie") and not Modes.last_leg(race.info) and race.relay == null # senza pause non c'e' una gara da avviare
	if more and race.world.alone:
		v.add_child(MenuStyle.label("Ora la gara: si parte in quest'ordine.", 22, MenuStyle.ACCENT, false, true))
	elif more:
		v.add_child(MenuStyle.label("Prossima pista:  %s" % Catalog.tracks[race.info.serie.piste[int(race.info.serie.tappa) + 1]].nome, 22, MenuStyle.ACCENT, false, true))
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 10)
	v.add_child(foot)
	if race.net:
		if more and race.net.hosting:
			_button(foot, "STANZA", leave.emit)
			_button(foot, "VIA ALLA GARA" if race.world.alone else "PROSSIMA GARA", onward.emit, true)
		else:
			_button(foot, "TORNA ALLA STANZA", leave.emit, not more)
			if more:
				foot.add_child(MenuStyle.label("La prossima gara la avvia chi ospita", 20, MenuStyle.MUTED))
		return
	if more:
		var out: bool = race.own < 0 or (int(race.info.serie.salvi) > 0 and race.world.order.find(race.own) >= int(race.info.serie.salvi))
		_button(foot, "MENU", leave.emit)
		if out:
			_button(foot, "RICOMINCIA", again.emit, true)
		_button(foot, "GUARDA IL RESTO" if out else ("VIA ALLA GARA" if race.world.alone else "PROSSIMA GARA"), onward.emit, not out)
		return
	_button(foot, "MENU", leave.emit)
	if race.training or race.mode == "gara":
		_button(foot, "TEMPI", _open_board)
	_button(foot, "RIPROVA" if race.training or race.mode == "tempo" else "GIOCA ANCORA", again.emit, true)

## In venti la propria riga puo' restare sotto: ci si scorre da soli.
func _reveal(scroll: ScrollContainer, rows: VBoxContainer) -> void:
	await get_tree().process_frame
	for c in rows.get_children():
		if c.has_meta("mia"):
			scroll.ensure_control_visible(c)

func _button(foot: HBoxContainer, s: String, f: Callable, primary := false) -> void:
	var b := MenuStyle.button(s, f, primary, 62)
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	b.size_flags_stretch_ratio = 1.6 if primary else 1.0
	foot.add_child(b)

func _open_board() -> void:
	board = RecordsView.open(self, Catalog.tracks.find(race.world.track.data), race.cc, race.cubes)

func _standings(rows: VBoxContainer) -> void:
	var w := race.world
	var first := w.karts[w.order[0]].finish_time
	for p in w.order.size():
		var i := w.order[p]
		var k := w.karts[i]
		var g: Dictionary = race.grid_info[i]
		var who: String = "TU" if i == race.mine and race.local else str(g.nome) + ("  (tu)" if i == race.mine else "")
		var time := "a %d m" % maxi(int(w.laps() * w.track.length - k.progress), 1) # la gara e' finita prima che arrivasse
		if k.finish_time >= 0.0:
			time = Race.clock(k.finish_time) if p == 0 else "+%.2f" % (k.finish_time - first)
		var lap := race.best_lap(i)
		rows.add_child(line(p + 1, who, Catalog.karts[g.kart].nome, Color(Catalog.characters[g.character].colori[0]), Race.clock(lap) if lap > 0.0 else "", time, i == race.mine, 57))

## Qualifica: il giro migliore di ognuno e il distacco dalla pole.
func _grid(rows: VBoxContainer) -> void:
	var pole := race.best_lap(race.world.order[0])
	for p in race.world.order.size():
		var i := race.world.order[p]
		var t := race.best_lap(i)
		_row(rows, p + 1, race.grid_info[i], "+%.2f" % (t - pole) if t > 0.0 and p > 0 else "", Race.clock(t) if t > 0.0 else "—")

func _laps(rows: VBoxContainer) -> void:
	var l := race.laps_done()
	var best := race.best_lap()
	if l.is_empty():
		rows.add_child(MenuStyle.label("Nessun giro completato.", 24, MenuStyle.MUTED))
	for i in l.size():
		var is_best := is_equal_approx(l[i], best)
		rows.add_child(line(i + 1, "Giro %d" % (i + 1), "il migliore" if is_best else "", Color.TRANSPARENT, "" if is_best else "+%.2f" % (l[i] - best), Race.clock(l[i]), is_best, 50, false))

func _who(g: Dictionary) -> String:
	var own := _is_own(g)
	return "TU" if own and race.local else str(g.nome) + ("  (tu)" if own else "")

func _is_own(g: Dictionary) -> bool:
	if race.relay:
		return g.uid == race.relay.uid
	return race.own >= 0 and g.uid != "" and g.uid == race.grid_info[race.own].uid

func _row(rows: VBoxContainer, place: int, g: Dictionary, small: String, value: String, color := Color.TRANSPARENT, height := 57) -> void:
	rows.add_child(line(place, _who(g), Catalog.karts[g.kart].nome, color if color.a > 0.0 else Color(Catalog.characters[g.character].colori[0]), small, value, _is_own(g), height))

## Torneo: classifica generale con i punti appena presi.
func _cup(rows: VBoxContainer) -> void:
	var t := Modes.table(race.info, race.world.order)
	for p in t.size():
		_row(rows, p + 1, t[p].g, "+%d" % t[p].preso, "%d pt" % t[p].punti)

func _knockout(rows: VBoxContainer) -> void:
	var w := race.world
	var safe := int(race.info.serie.salvi)
	for p in w.order.size():
		if safe > 0 and p == safe:
			rows.add_child(MenuStyle.label("ELIMINATI", 22, Color("ff6a5c"), true))
		var k := w.karts[w.order[p]]
		_row(rows, p + 1, race.grid_info[w.order[p]], "", "FUORI" if safe > 0 and p >= safe else (Race.clock(k.finish_time) if k.finish_time >= 0.0 else "—"), Color.TRANSPARENT, 48)
	var out: Array = race.info.serie.fuori
	if not out.is_empty():
		rows.add_child(MenuStyle.label("ELIMINATI", 22, Color("ff6a5c"), true))
	for i in out.size():
		_row(rows, race.expected() + i + 1, out[i], "", "", Color.TRANSPARENT, 48)

func _teams(rows: VBoxContainer) -> void:
	var s := Modes.team_score(race.info, race.world.order)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	rows.add_child(h)
	for t in 2:
		var p := PanelContainer.new()
		p.size_flags_horizontal = SIZE_EXPAND_FILL
		p.add_theme_stylebox_override("panel", MenuStyle.flat(Modes.TEAM_COLORS[t].darkened(0.25), Color.TRANSPARENT, 0, 10, 6))
		h.add_child(p)
		var l := MenuStyle.label("%s   %d" % [Modes.TEAMS[t], s[t]], 34, MenuStyle.WHITE, true)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		p.add_child(l)
	for p in race.world.order.size():
		var i := race.world.order[p]
		var k := race.world.karts[i]
		_row(rows, p + 1, race.grid_info[i], Race.clock(k.finish_time) if k.finish_time >= 0.0 else "", "+%d" % Modes.POINTS[p], Modes.TEAM_COLORS[race.world.teams[i]], 50)

func _arena(rows: VBoxContainer) -> void:
	for p in race.world.order.size():
		var i := race.world.order[p]
		var k := race.world.karts[i]
		var state := "FUORI" if k.out else ("%d palloncini" % k.lives if k.lives != 1 else "1 palloncino")
		_row(rows, p + 1, race.grid_info[i], "", state)

## Una riga di classifica. La usa anche RecordsView.
static func line(place: int, who: String, what: String, color: Color, small: String, time: String, own: bool, height: int, medals := true) -> PanelContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size.y = height
	p.mouse_filter = MOUSE_FILTER_IGNORE
	var bg := MenuStyle.flat(MenuStyle.ACCENT if own else MenuStyle.PANEL_LIGHT, Color.TRANSPARENT, 0, 9, 4)
	bg.content_margin_right = 14
	p.add_theme_stylebox_override("panel", bg)
	if own:
		p.set_meta("mia", true)
	var ink := MenuStyle.BG if own else MenuStyle.WHITE
	var soft := Color(MenuStyle.BG, 0.75) if own else MenuStyle.MUTED
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	p.add_child(h)
	var badge := MenuStyle.label(str(place), 26, ink, true)
	badge.custom_minimum_size = Vector2(44, 34)
	badge.size_flags_vertical = SIZE_SHRINK_CENTER
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if medals and place <= 3:
		badge.add_theme_stylebox_override("normal", MenuStyle.flat(Podium.METAL[place - 1], Color(MenuStyle.BG, 0.6), 2 if own else 0, 8, 0))
		badge.add_theme_color_override("font_color", MenuStyle.BG)
	h.add_child(badge)
	if color.a > 0.0:
		var chip := Panel.new()
		chip.custom_minimum_size = Vector2(8, 0)
		chip.add_theme_stylebox_override("panel", MenuStyle.flat(color, Color(MenuStyle.BG, 0.5), 1, 4, 0))
		chip.mouse_filter = MOUSE_FILTER_IGNORE
		h.add_child(chip)
	var name_ := MenuStyle.label(who, 23, ink, false, true)
	h.add_child(name_)
	var sub := MenuStyle.label(what, 18, soft)
	sub.size_flags_horizontal = SIZE_EXPAND_FILL
	sub.clip_text = true
	h.add_child(sub)
	if small != "":
		h.add_child(MenuStyle.label(small, 19, soft))
	var t := MenuStyle.label(time, 28, ink, true)
	t.custom_minimum_size.x = 104
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(t)
	for l: Label in [name_, sub, t]:
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return p

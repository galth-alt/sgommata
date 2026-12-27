class_name Race
extends Node3D
## Schermata di gara: fa avanzare RaceWorld a 60 Hz e ne disegna lo stato.

signal quit_race

var world: RaceWorld
var net: Net
var racer: NetRacer ## solo se la gara e ospitata da un altro telefono
var mine := 0
var grid_info: Array = []
var remote: Array[KartInput] = []
var heard: Array[int] = [] ## eventi da spedire a ogni giocatore
var waited := 0.0
var end_wait := -1.0
var results: Control
var last_lap := 0
var pilot := Callable() ## solo prove: guida al posto delle dita
var chat := Label.new()
var chat_t := 0.0
var drivers: Array[BotDriver] = []
var views: Array[KartView] = []
var track_view := TrackView.new()
var cam := Camera3D.new()
var hud := CanvasLayer.new()
var touch := TouchControls.new()
var gui := HudView.new()
var sound := Sound.new()
var skids := SkidMarks.new()
var shake := 0.0
var res := 1.0 ## risoluzione 3D attuale: scende da sola se il telefono fatica
var res_max := 1.0
var slow_t := 0.0
var fast_t := 0.0
var seen := {} ## contatori gia mostrati, per kart
var box_on: Array[bool] = []
var beep := 4
var was_item := -1
var was_n := 0
var was_roll := false
var big := Label.new()
var pause_box: Control
var cam_yaw := 0.0
var flash := 0.0
var edge := Vector3.ZERO ## ultimo posto della camera prima di una caduta

## Gara da soli contro i bot.
func start(opt: Dictionary, rivals := 7) -> void:
	Catalog.ensure()
	var grid := []
	for i in rivals:
		var c := (int(opt.character) + 1 + i * 3) % 20
		grid.append({"uid": "", "nome": Catalog.characters[c].nome, "character": c, "kart": (int(opt.kart) + 1 + i * 7) % 20})
	grid.append({"uid": "io", "nome": "", "character": opt.character, "kart": opt.kart}) # il giocatore parte ultimo in griglia
	begin({"track": opt.track, "cc": opt.cc, "bot_level": opt.get("bot_level", 1), "grid": grid, "seed": randi()}, rivals)

## setup e identico su tutti i telefoni; n = posto di questo giocatore; link = null se si gioca da soli.
func begin(setup: Dictionary, n: int, link: Net = null) -> void:
	Catalog.ensure()
	net = link
	mine = n
	world = RaceWorld.new(Catalog.tracks[clampi(setup.track, 0, Catalog.tracks.size() - 1)], setup.seed)
	grid_info = setup.grid
	add_child(track_view)
	var robots := grid_info.filter(func(g: Dictionary) -> bool: return g.uid == "").size()
	for i in grid_info.size():
		var ch: Dictionary = Catalog.characters[grid_info[i].character]
		var ka: Dictionary = Catalog.karts[grid_info[i].kart]
		world.add_kart(ch, ka, setup.cc)
		var d := BotDriver.new()
		if grid_info[i].uid == "":
			d.set_level(int(setup.get("bot_level", 1)), i, robots)
			world.karts[i].specs.vmax *= maxf(d.pace, 1.0)
		d.lane = [-2.5, 2.5, 0.0, -3.5, 3.5, 1.0, -1.0, 0.0][i % 8]
		drivers.append(d)
		var v := KartView.new()
		add_child(v)
		v.setup(world.karts[i], ch, ka)
		if net and i != mine and grid_info[i].uid != "":
			v.label(grid_info[i].nome)
		views.append(v)
		remote.append(KartInput.new())
		heard.append(0)
	if net:
		if not net.hosting:
			racer = NetRacer.new(world, mine)
		net.race_over.connect(show_results)
		net.said.connect(_said)
		net.loaded()
	track_view.build(world)
	res_max = [0.6, 0.8, 1.0][clampi(Settings.v.quality, 0, 2)]
	res = res_max
	get_viewport().scaling_3d_scale = res
	cam.fov = 68
	cam.far = 900
	add_child(cam)
	cam.current = true
	cam_yaw = me().yaw
	sound.song = Sound.song_of(world.track.data)
	add_child(sound)
	add_child(skids)
	if world.track.data.look.scenario == "rocce" and int(Settings.v.quality) > 0:
		var em := Fx.make("braci")
		cam.add_child(em)
		em.position = Vector3(0, 0, -16)
	add_child(hud)
	hud.add_child(gui)
	gui.setup(self)
	hud.add_child(touch)
	touch.pause_pressed.connect(toggle_pause)
	big.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	big.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	big.mouse_filter = Control.MOUSE_FILTER_IGNORE
	big.add_theme_font_size_override("font_size", 110)
	chat.position = Vector2(400, 30)
	chat.add_theme_font_size_override("font_size", 30)
	for l: Label in [big, chat]:
		l.add_theme_constant_override("outline_size", 12)
		l.add_theme_color_override("font_outline_color", Color("0b1430"))
		hud.add_child(l)

func me() -> KartSim:
	return world.karts[mine]

func _physics_process(dt: float) -> void:
	if world == null or results or (pause_box != null and net == null):
		return
	touch.countdown = world.time < -RaceWorld.DT * 1.5
	var human := me().finish_time < 0.0
	var inp := touch.sample(dt) if human else KartInput.new()
	if pause_box:
		inp.item = false
	if human and Settings.v.assist and world.time > 0.0:
		var raw := inp # la correzione non deve muovere i comandi disegnati
		inp = KartInput.new()
		inp.unpack(raw.pack())
		SteerAssist.apply(me(), inp)
	if human and pilot.is_valid():
		inp = pilot.call()
	if racer:
		net.send_inputs(racer.seq + 1, racer.own_input(inp))
		racer.step(inp, net.last_snap)
		net.last_snap = PackedByteArray()
		views[mine].offset = racer.shift
		_feedback(racer.events)
	else:
		if net and not net.all_ready() and waited < 10.0:
			waited += dt
			return
		var ins := []
		for i in world.karts.size():
			var id := 0
			if net and i != mine and world.karts[i].finish_time < 0.0:
				id = net.driver_of(i)
			if i == mine and human:
				ins.append(inp)
			elif id > 0 and net.ready_ids.has(id):
				net.take_input(id, remote[i])
				ins.append(remote[i])
			else:
				ins.append(drivers[i].think(world.karts[i], world))
		world.step(ins)
		if net:
			_broadcast()
		_feedback(me().events)
		_check_end(dt)
	for v in views:
		v.push()
	var k := me()
	touch.item = int(world.tick / 5) % Catalog.items.size() if k.roulette > 0.0 else k.item
	touch.charge = k.charge() if k.drift_dir != 0 else 0.0
	touch.level = k.drift_level
	touch.item_n = k.item_n if k.roulette <= 0.0 else 0

## Tiene fluido il gioco: abbassa la risoluzione del 3D se resta sotto 52 fotogrammi, la rialza con calma se c'e margine.
func _adapt(dt: float) -> void:
	if world.time < 1.0:
		return
	var fps := Engine.get_frames_per_second()
	slow_t = slow_t + dt if fps < 52.0 else 0.0
	fast_t = fast_t + dt if fps >= 58.0 else 0.0
	if slow_t > 1.5 and res > 0.5:
		res = maxf(res - 0.1, 0.5)
		slow_t = 0.0
		fast_t = -20.0
	elif fast_t > 8.0 and res < res_max:
		res = minf(res + 0.05, res_max)
		fast_t = 0.0
	if get_viewport().scaling_3d_scale != res:
		get_viewport().scaling_3d_scale = res

func _broadcast() -> void:
	for i in heard.size():
		heard[i] |= world.karts[i].events
	if world.tick % 2:
		return
	for i in heard.size():
		var id := net.driver_of(i) if i != mine else 0
		if id > 1:
			net.send_snap(id, Snap.write(world, i, net.ack_of(id), heard[i]))
		heard[i] = 0

## Fine gara: tutti i giocatori arrivati, oppure 30 s dopo il primo.
func _check_end(dt: float) -> void:
	var people := 0
	var left := 0
	for i in world.karts.size():
		if i == mine or (net and net.driver_of(i) > 0):
			people += 1
			left += int(world.karts[i].finish_time < 0.0)
	if left == people:
		return
	if end_wait < 0.0:
		end_wait = 30.0
	end_wait -= dt
	if left == 0:
		end_wait = minf(end_wait, 3.5)
	if end_wait <= 0.0:
		if net:
			net.finish_race()
		else:
			show_results()

func show_results() -> void:
	if results:
		return
	if pause_box:
		toggle_pause()
	touch.hide()
	big.text = ""
	results = CenterContainer.new()
	hud.add_child(results)
	results.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	results.add_child(panel)
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = 760
	panel.add_child(v)
	for p in world.order.size():
		var i := world.order[p]
		var l := Label.new()
		var t := world.karts[i].finish_time
		var who: String = grid_info[i].nome if i != mine or net else "TU"
		l.text = "%d°   %s   %s" % [p + 1, who + ("  (tu)" if i == mine and net else ""), clock(t) if t >= 0.0 else "non arrivato"]
		l.add_theme_font_size_override("font_size", 32)
		l.add_theme_color_override("font_color", Color("ffc93c") if i == mine else Color.WHITE)
		v.add_child(l)
	var b := Button.new()
	b.text = "Torna alla stanza" if net else "Menu"
	b.custom_minimum_size.y = 80
	b.add_theme_font_size_override("font_size", 32)
	b.pressed.connect(func() -> void: quit_race.emit())
	v.add_child(b)

func _said(who: String, text: String) -> void:
	chat.text = "%s: %s" % [who, text]
	chat_t = 3.5

func _exit_tree() -> void:
	get_viewport().scaling_3d_scale = 1.0
	if world:
		world.free_refs()

## Suoni ed esplosioni: si ricavano dai cambi di stato, quindi valgono uguali per host e ospiti.
func _effects(e: int) -> void:
	for i in views.size():
		var v := views[i]
		var old: Array = seen.get(i, [0, 0, 0, 0])
		var own := i == mine
		var loud := 1.0 if own else clampf(1.0 - v.sim.pos.distance_to(me().pos) / 40.0, 0, 1) * 0.6
		if v.hits != old[0]:
			Fx.burst(self, "urto", v.sim.pos + Vector3(0, 0.9, 0))
			sound.play("urto", loud)
			if own:
				shake = 1.0
		if v.boosts != old[1]:
			sound.play("turbo", loud)
			if own:
				shake = maxf(shake, 0.45)
		if v.lands != old[2] and own:
			sound.play("atterra", 0.5)
		if v.exits != old[3]:
			sound.play("turbo", loud * 0.55, 1.35)
			if own:
				shake = maxf(shake, 0.25)
		seen[i] = [v.hits, v.boosts, v.lands, v.exits]
		if v.near and v.sim.drift_dir != 0 and v.sim.grounded and world.tick % 2 == 0:
			skids.add(v.sim)
	for i in world.items.boxes.size():
		var on: bool = world.items.boxes[i].wait <= 0.0
		if i >= box_on.size():
			box_on.append(on)
		if box_on[i] and not on:
			var p: Vector3 = world.items.boxes[i].pos
			var d := p.distance_to(me().pos)
			if d < 60.0:
				Fx.burst(self, "cubo", p + Vector3(0, 1.0, 0))
				sound.play("cubo", clampf(1.0 - d / 40.0, 0, 1))
		box_on[i] = on
	var k := me()
	if e & KartSim.Ev.WALL:
		shake = maxf(shake, 0.6)
		sound.play("urto", 0.6, 0.8)
	if e & KartSim.Ev.FALL:
		sound.play("caduta", 0.9)
		Input.vibrate_handheld(180)
	if e & KartSim.Ev.RESPAWN and world.track.open:
		sound.play("lanterne", 0.8)
		gui.flash = Color(0.02, 0.05, 0.16, 1.0)
		cam_yaw = me().yaw
	if e & KartSim.Ev.HOP:
		sound.play("salto", 0.4)
	if e & KartSim.Ev.BLOCK:
		sound.play("scudo", 0.9, 1.4)
		gui.flash = Color(0.5, 0.9, 1.0, 0.35)
	# oggetto in mano: pronto, usato
	if was_roll and k.roulette <= 0.0 and k.item >= 0:
		sound.play("pronto", 0.6)
	if was_item >= 0 and not was_roll and (k.item != was_item or k.item_n < was_n) and k.finish_time < 0.0:
		match Catalog.items[was_item].uso:
			"scudo": sound.play("scudo")
			"rallenta":
				sound.play("tuono")
				gui.flash = Color(0.95, 0.95, 1.0, 0.8)
			"trappola", "colpo", "inseguitore": sound.play("lancio")
	was_roll = k.roulette > 0.0
	was_item = k.item
	was_n = k.item_n
	if k.slow > 3.4:
		gui.flash = Color(0.95, 0.95, 1.0, 0.8)
		sound.play("tuono", 0.3)
	var left := int(ceilf(-world.time))
	if world.time < 0.0 and left < beep and left > 0 and left <= 3:
		beep = left
		sound.play("conto", 0.7)
	elif world.time >= 0.0 and beep > 0:
		beep = 0
		sound.play("via", 0.8)
	if k.finish_time >= 0.0 and beep == 0:
		beep = -1
		sound.play("arrivo")
		Fx.burst(self, "coriandoli", k.pos + Vector3(0, 5, 0) + KartSim.dir(k.yaw) * 6.0)

func _feedback(e: int) -> void:
	_effects(e)
	if e & KartSim.Ev.SLIP and me().boost > 0.0:
		gui.slipstream_burst()
	if e & (KartSim.Ev.SPIN | KartSim.Ev.WALL):
		Input.vibrate_handheld(120)
	elif e & (KartSim.Ev.TURBO | KartSim.Ev.PAD | KartSim.Ev.TRICK | KartSim.Ev.BLOCK | KartSim.Ev.SLIP):
		Input.vibrate_handheld(35)
	if me().lap > last_lap and me().finish_time < 0.0:
		last_lap = me().lap
		big.text = "ULTIMO GIRO" if last_lap == world.laps() - 1 else "GIRO %d" % (last_lap + 1)
		flash = 1.4
		sound.play("giro")
		if last_lap == world.laps() - 1:
			sound.hurry()

func _process(dt: float) -> void:
	if world == null or results:
		return
	var f := Engine.get_physics_interpolation_fraction() if pause_box == null or net else 1.0
	for v in views:
		v.set_distance(v.position.distance_to(cam.position))
		v.draw_at(f, dt)
	track_view.update(world.time)
	track_view.update_items(racer.things if racer else world.items.traps + world.items.shots, world.time)
	_adapt(dt)
	chat_t -= dt
	if chat_t <= 0.0:
		chat.text = ""
	var k := me()
	var t := views[mine].transform
	# la camera segue il moto, non il muso: in drift si vede l'uscita di curva
	var ahead := wrapf(k.vyaw - cam_yaw, -PI, PI)
	cam_yaw += ahead * (1.0 - exp(-7.0 * dt))
	var back := -KartSim.dir(cam_yaw)
	if views[mine].falling(): # la camera si affaccia oltre il bordo e guarda giu'
		var over := (t.origin - edge) * Vector3(1, 0, 1)
		cam.position = edge + Vector3(0, 1.2 * dt, 0) + (over * (1.0 - exp(-3.5 * dt)) if over.length() > 3.0 else Vector3.ZERO)
		edge = cam.position
		cam.look_at(t.origin)
	else:
		cam.position = t.origin + back * 5.6 + Vector3(0, 2.9, 0)
		edge = cam.position
		cam.look_at(t.origin - back * 5.0 + Vector3(0, 0.9, 0))
	shake = maxf(shake - dt * 2.4, 0.0)
	var sh := shake * shake * 0.35
	cam.position += Vector3(randf_range(-sh, sh), randf_range(-sh, sh), randf_range(-sh, sh))
	cam.rotation.z = -views[mine].model._roll * 0.12 + randf_range(-sh, sh) * 0.1
	cam.fov = lerpf(cam.fov, 82.0 if k.boost > 0.0 else (75.0 if k.mini > 0.0 else 68.0 + k.slip_progress() * 3.0), 1.0 - exp(-6.0 * dt))
	flash = maxf(flash - dt, 0.0)
	var pos := world.order.find(mine) + 1
	gui.tick(dt, pos, k.boost > 0.0 or k.mini > 0.0, k.slip_progress())
	sound.drive(dt, k.speed, k.specs.vmax, k.drift_dir != 0 and k.grounded, k.finish_time < 0.0 and world.time > -3.5)
	if net and net.lost_time >= 0.0:
		big.text = "RICOLLEGAMENTO..."
	elif net and (not net.all_ready() and waited < 10.0 and world.tick == 0 if racer == null else racer.snaps.is_empty()):
		big.text = "ATTENDO GLI AMICI..."
	elif world.time < 0.0:
		big.text = "" # il conto lo fa il semaforo
	elif world.time < 0.9:
		big.text = "VIA!"
	elif k.finish_time >= 0.0:
		big.text = "ARRIVATO %d°" % pos
	elif k.speed > 3.0 and KartSim.dir(k.vyaw).dot(k.loc.tan) < -0.4:
		big.text = "CONTROMANO"
	elif flash <= 0.0:
		big.text = ""

static func clock(s: float) -> String:
	return "%d:%05.2f" % [int(s) / 60, fmod(s, 60.0)]

func _notification(what: int) -> void:
	if world and results == null and pause_box == null and what in [NOTIFICATION_WM_GO_BACK_REQUEST, NOTIFICATION_APPLICATION_PAUSED]:
		toggle_pause()

func toggle_pause() -> void:
	if pause_box:
		pause_box.queue_free()
		pause_box = null
		touch.show()
		return
	touch.clear()
	touch.hide()
	pause_box = OptionsPanel.new()
	hud.add_child(pause_box)
	pause_box.setup(touch, true)
	pause_box.closed.connect(toggle_pause)
	pause_box.leave.connect(func() -> void: quit_race.emit())

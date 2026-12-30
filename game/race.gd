class_name Race
extends Node3D
## Schermata di gara: fa avanzare RaceWorld a 60 Hz e ne disegna lo stato.

signal quit_race
signal again ## rifare la stessa gara
signal onward ## tappa seguente di torneo o eliminazione

const LOD := 2.5 ## errore ammesso, in pixel su uno schermo largo 1600, prima di passare a un modello del paesaggio piu' semplice
var world: RaceWorld
var net: Net
var racer: NetRacer ## solo se la gara e ospitata da un altro telefono
var mine := 0 ## il kart che si segue: il proprio, o un altro quando si guarda soltanto
var own := 0 ## il proprio posto in griglia; -1 = non si corre
var watch := false ## eliminato: si guarda
var info := {} ## la tappa in corso (core/modes.gd)
var mode := "gara"
var bar: WatchBar
var ghost: Ghost
var badges: Array[KartBadge] = []
var grid_info: Array = []
var remote: Array[KartInput] = []
var heard: Array[int] = [] ## eventi da spedire a ogni giocatore
var waited := 0.0
var end_wait := -1.0
var results: ResultsView
var podium: Podium
var banner: FinishBanner
var training := false ## da soli, senza traguardo finale
var cubes := true
var local := true ## calcolata solo da questo telefono: i tempi dei giri sono esatti e valgono per i record
var cc := "100"
var record := false ## in questa gara e' caduto il record della pista
var orbit := 0.0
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
var splat := SplatView.new()
var sound := Sound.new()
var skids := SkidMarks.new()
var effects := RaceEffects.new(self)
var shake := 0.0 ## scossone della camera, 0..1: lo accende RaceEffects
var res := 1.0 ## risoluzione 3D attuale: scende da sola se il telefono fatica
var res_max := 1.0
var slow_t := 0.0
var fast_t := 0.0
var big := Label.new()
var pause_box: OptionsPanel
var cam_yaw := 0.0
var flash := 0.0
var eye := TrackPath.Loc.new() ## strada sotto la telecamera quando si guarda dietro
var edge := Vector3.ZERO ## ultimo posto della camera prima di una caduta

## Allenamento: nessun rivale, giri liberi, cubi a scelta.
func practice(opt: Dictionary) -> void:
	begin({"mode": "allenamento", "ghost": opt.get("ghost", true), "track": opt.track, "cc": opt.cc, "grid": [{"uid": "io", "nome": "", "character": opt.character, "kart": opt.kart}], "seed": randi(), "training": true, "cubes": opt.train_cubes}, 0)

## Una partita di qualunque modalita', da soli contro i bot.
func play(opt: Dictionary, sd := randi()) -> void:
	Catalog.ensure()
	var setup := Modes.plan(opt, [{"uid": "io", "nome": "", "character": opt.character, "kart": opt.kart, "team": opt.get("team", 0)}], sd)
	if setup.mode == "tempo": # si corre da soli
		setup.grid = setup.grid.filter(func(g: Dictionary) -> bool: return g.uid == "io")
	begin(setup, Modes.seat(setup, "io"))

## Gara da soli contro i bot.
func start(opt: Dictionary, rivals := 7) -> void:
	Catalog.ensure()
	var grid := []
	for i in rivals:
		var c := (int(opt.character) + 1 + i * 3) % 20
		grid.append({"uid": "", "nome": Catalog.characters[c].nome, "character": c, "kart": (int(opt.kart) + 1 + i * 7) % 20})
	grid.append({"uid": "io", "nome": "", "character": opt.character, "kart": opt.kart}) # il giocatore parte ultimo in griglia
	begin({"track": opt.track, "cc": opt.cc, "bot_level": opt.get("bot_level", 1), "laps": opt.get("laps", 0), "grid": grid, "seed": randi()}, rivals)

## setup e identico su tutti i telefoni; n = posto di questo giocatore; link = null se si gioca da soli.
func begin(setup: Dictionary, n: int, link: Net = null) -> void:
	Catalog.ensure()
	net = link
	info = setup
	mode = setup.get("mode", "gara")
	own = n
	watch = n < 0
	mine = maxi(n, 0)
	world = RaceWorld.new(Modes.course(setup), setup.seed)
	grid_info = setup.grid
	cc = str(setup.cc)
	local = link == null
	training = setup.get("training", false)
	cubes = setup.get("cubes", true)
	world.endless = training
	world.race_laps = int(setup.get("laps", 0))
	if not cubes:
		world.items.on = false
		world.items.boxes.clear()
	add_child(track_view)
	var robots: int = setup.get("bots", grid_info.filter(func(g: Dictionary) -> bool: return g.uid == "").size())
	for i in grid_info.size():
		var ch: Dictionary = Catalog.characters[grid_info[i].character]
		var ka: Dictionary = Catalog.karts[grid_info[i].kart]
		world.add_kart(ch, ka, setup.cc)
		var d := BotDriver.new()
		if grid_info[i].uid == "":
			d.set_level(int(setup.get("bot_level", 1)), int(grid_info[i].get("forza", i)), robots)
			world.karts[i].specs.vmax *= maxf(d.pace, 1.0)
		d.lane = [-2.5, 2.5, 0.0, -3.5, 3.5, 1.0, -1.0, 0.0][i % 8]
		drivers.append(d)
		var v := KartView.new()
		add_child(v)
		v.setup(world.karts[i], ch, ka)
		if net and i != own and grid_info[i].uid != "":
			v.label(grid_info[i].nome)
		views.append(v)
		remote.append(KartInput.new())
		heard.append(0)
	Modes.rule(world, setup)
	cubes = cubes and world.items.on
	if world.rules or not world.teams.is_empty():
		for i in views.size():
			views[i].push() # le regole possono avere spostato i kart
			views[i].push()
			badges.append(KartBadge.new())
			views[i].add_child(badges[i])
			badges[i].setup(views[i], world.teams[i] if not world.teams.is_empty() else -1)
	if net:
		if not net.hosting:
			racer = NetRacer.new(world, mine)
			racer.watch = watch
		net.race_over.connect(show_results)
		net.said.connect(_said)
		net.loaded()
	track_view.build(world)
	if training and setup.get("ghost", false):
		ghost = Ghost.new()
		add_child(ghost)
		ghost.setup(world.track.data.id, cc, cubes)
	if mode == "tempo":
		add_child(Gates.build(world.track))
	res_max = [0.6, 0.8, 1.0][clampi(Settings.v.quality, 0, 2)]
	res = res_max
	get_viewport().scaling_3d_scale = res
	get_viewport().mesh_lod_threshold = LOD * maxf(get_viewport().get_visible_rect().size.x, 1.0) / 1600.0
	cam.fov = 68
	cam.far = 900
	add_child(cam)
	cam.current = true
	cam_yaw = me().yaw
	sound.kart = Catalog.karts[grid_info[mine].kart].id
	sound.song = Sound.song_of(world.track.data)
	add_child(sound)
	add_child(skids)
	Fx.warm(self, me().pos + KartSim.dir(cam_yaw) * 45.0 - Vector3(0, 12, 0))
	if OS.is_debug_build():
		add_child(HitboxView.new(self))
	var wind: GPUParticles3D = Fx.air(world.track.data.look.scenario) if int(Settings.v.quality) > 0 else null
	if wind:
		cam.add_child(wind)
		wind.position = Vector3(0, 1, -16)
	add_child(hud)
	hud.add_child(splat) # sotto a tutto: la panna non copre mai comandi e informazioni
	hud.add_child(gui)
	gui.setup(self)
	hud.add_child(touch)
	touch.no_items = not cubes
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
	if watch:
		_spectate()

func me() -> KartSim:
	return world.karts[mine]

## Corpi in pista: dal mondo se si ospita o si gioca da soli, dalle fotografie dell'host altrimenti.
func things() -> Array:
	return racer.things if racer else world.items.things

func _physics_process(dt: float) -> void:
	if world == null or results or (pause_box != null and net == null):
		return
	touch.countdown = world.time < -RaceWorld.DT * 1.5
	var human := not watch and me().finish_time < 0.0
	var inp := touch.sample(dt) if human else KartInput.new()
	if pause_box:
		inp.item = false
	if human and Settings.v.assist and world.time > 0.0 and not world.arena():
		var raw := inp # la correzione non deve muovere i comandi disegnati
		inp = KartInput.new()
		inp.unpack(raw.pack())
		SteerAssist.apply(me(), inp)
	if human and pilot.is_valid():
		inp = pilot.call()
	if racer:
		if not watch:
			net.send_inputs(racer.seq + 1, racer.own_input(inp))
		racer.step(inp, net.last_snap)
		net.last_snap = PackedByteArray()
		views[mine].offset = racer.shift
		effects.play(racer.events)
	else:
		if net and not net.all_ready() and waited < 10.0:
			waited += dt
			return
		var ins := []
		for i in world.karts.size():
			var id := 0
			if net and (i != mine or watch) and world.karts[i].finish_time < 0.0:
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
		effects.play(me().events if not watch else 0)
		if ghost and world.time >= 0.0:
			ghost.record(me())
		if local and not watch and me().events & KartSim.Ev.LAP:
			_lap_done()
		_check_end(dt)
	if not watch and me().out:
		_spectate()
	for v in views:
		v.push()
	_show_badges()
	var k := me()
	touch.item = int(world.tick / 5) % Catalog.items.size() if k.roulette > 0.0 else k.item
	touch.charge = k.charge() if k.drift_dir != 0 else 0.0
	touch.level = k.drift_level
	touch.stunt = k.glide > 0.0 and k.stunt_t <= 0.0 and k.stunts < int(Catalog.phys.stunt.massimo) and k.air_left() > k.stunt_time()
	touch.item_n = k.item_n if k.roulette <= 0.0 else 0
	touch.left = _left(k)

## Giri completati (di chi gioca, se non si dice altro).
func laps_done(i := mine) -> PackedFloat32Array:
	return world.lap_times(i)

## Il giro piu' veloce; -1 se non c'e'.
func best_lap(i := mine) -> float:
	var l := Array(laps_done(i))
	return l.min() if not l.is_empty() else -1.0

func _lap_done() -> void:
	var t := laps_done()[-1]
	if ghost:
		ghost.lap(t, Catalog.characters[grid_info[mine].character].id, Catalog.karts[grid_info[mine].kart].id)
	if info.get("twist", "") != "": # le regole a sorpresa non fanno testo
		return
	var place := Records.add(world.track.data.id, cc, cubes, Catalog.characters[grid_info[mine].character].id, Catalog.karts[grid_info[mine].kart].id, t, "allenamento" if training else "gara")
	record = record or place == 1
	if training:
		big.text = clock(t) + ("\nNUOVO RECORD!" if place == 1 else ("\nMIGLIOR GIRO" if laps_done().size() > 1 and is_equal_approx(t, best_lap()) else ""))
		flash = 2.2

## Parte di durata che resta al potenziamento in corso (0..1), per l'anello attorno a OGGETTO.
func _left(k: KartSim) -> float:
	for q: Array in [[k.rocket, "razzo"], [k.star, "lucente"], [k.golden, "dorato"], [k.shield, "scudo"]]:
		if q[0] > 0.0:
			for it: Dictionary in Catalog.items:
				if it.uso == q[1]:
					return clampf(q[0] / float(it.durata), 0.0, 1.0)
	return 0.0

## Tiene fluido il gioco: abbassa la risoluzione del 3D se resta sotto 52 fotogrammi, la rialza con calma se c'e margine.
func _adapt(dt: float) -> void:
	if world.time < 1.0:
		return
	var fps := Engine.get_frames_per_second()
	slow_t = slow_t + dt if fps < 52.0 else 0.0
	fast_t = fast_t + dt if fps >= 58.0 else 0.0
	if slow_t > 0.8 and res > 0.5:
		res = maxf(res - (0.1 if fps > 42.0 else 0.2), 0.5) # un calo forte si corregge in un colpo solo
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
		var id := net.driver_of(i) if i != mine or watch else 0
		if id > 1:
			net.send_snap(id, Snap.write(world, i, net.ack_of(id), heard[i]))
		heard[i] = 0
	for id: int in net.players: # chi e' stato eliminato in una tappa precedente guarda
		if id > 1 and net.watching(net.players[id].uid):
			net.send_snap(id, Snap.write(world, 0, 0, 0))

## Fra quanto finisce la gara, vista la situazione; -1 = non ancora.
func _ending() -> float:
	var people := 0
	var left := 0
	var home := 0
	for i in world.karts.size():
		home += int(world.karts[i].finish_time >= 0.0)
		if (i == mine and not watch) or (net and net.driver_of(i) > 0):
			people += 1
			left += int(world.karts[i].finish_time < 0.0)
	if world.arena():
		return 3.0 if world.rules.over else -1.0
	var safe := int(info.get("serie", {}).get("salvi", 0))
	if safe > 0: # eliminazione: appena il numero giusto e' salvo, gli altri sono fuori
		if home >= safe:
			return 2.5
		if people > 0 and left == 0: # i giocatori sono gia' arrivati: non aspettano tutti i bot
			return 6.0
		return 45.0 if home > 0 else -1.0
	if people == 0:
		return 8.0 if home > 0 else -1.0
	if left == people:
		return -1.0
	return 3.5 if left == 0 else 30.0

## Fine gara: tutti i giocatori arrivati, oppure 30 s dopo il primo. Le modalita' hanno le loro regole.
func _check_end(dt: float) -> void:
	var soon := _ending()
	if soon < 0.0:
		return
	end_wait = (minf(end_wait, soon) if end_wait >= 0.0 else soon) - dt
	if end_wait <= 0.0:
		close_race()

func close_race() -> void:
	if net:
		net.finish_race(world.order)
	else:
		show_results()

## Fuori: via i comandi, si seguono gli altri.
func _spectate() -> void:
	var first := not watch
	watch = true
	if racer:
		racer.watch = true
		views[mine].offset = Vector3.ZERO
	touch.clear()
	touch.hide()
	splat.hide()
	if first:
		big.text = "SEI FUORI!"
		flash = 2.0
		sound.play("tuono", 0.5)
	bar = WatchBar.new()
	hud.add_child(bar)
	bar.change.connect(follow)
	bar.leave.connect(func() -> void:
		if _alone():
			close_race()
		else:
			quit_race.emit())
	follow()

## Nessun giocatore vero in pista: chi decide la gara puo' chiuderla.
func _alone() -> bool:
	if racer:
		return false
	for i in world.karts.size():
		if net and net.driver_of(i) > 0 and not world.karts[i].out and world.karts[i].finish_time < 0.0:
			return false
	return true

## Segue il prossimo ancora in gara, secondo la classifica.
func follow() -> void:
	var at := world.order.find(mine)
	for q in range(1, world.order.size() + 1):
		var i := world.order[(at + q) % world.order.size()]
		if not world.karts[i].out and world.karts[i].finish_time < 0.0:
			mine = i
			break
	cam_yaw = me().yaw

func _show_badges() -> void:
	for i in badges.size():
		var k := world.karts[i]
		var popped := badges[i].tick(RaceWorld.DT, world.rules.left if world.rules else 0.0)
		if views[i].visible and (popped or k.out):
			Fx.burst(self, "fuochi" if k.out else "cubo", k.pos + Vector3(0, 1.8, 0))
			sound.play("fuochi" if k.out else "cubo", clampf(1.0 - k.pos.distance_to(me().pos) / 80.0, 0.15, 1.0))
		views[i].visible = not k.out

## Chi sale sul podio: i primi di questa gara o, alla fine di un torneo, della classifica generale.
func winners() -> Array:
	if mode == "torneo" and Modes.last_leg(info):
		return Modes.table(info, world.order).map(func(r: Dictionary) -> Dictionary: return r.g)
	return world.order.map(func(i: int) -> Dictionary: return grid_info[i])

func show_results() -> void:
	if results:
		return
	if net and net.result.size() == world.order.size(): # l'ordine ufficiale e' quello di chi ospita
		world.order.assign(net.result)
	if pause_box:
		toggle_pause()
	if bar:
		bar.queue_free()
		bar = null
	if ghost:
		ghost.hide()
	for c: CanvasItem in [touch, gui, splat, chat, big]:
		c.hide()
	if banner:
		banner.queue_free()
		banner = null
	for v in views:
		v.hide()
	sound.drive(0.0, 0.0, 1.0, false, false)
	sound.power("")
	get_viewport().scaling_3d_scale = res_max
	if mode == "tempo":
		record = Records.add_far(world.track.data.id, cc, world.rules.distance(), Catalog.characters[grid_info[0].character].id, Catalog.karts[grid_info[0].kart].id)
	podium = Podium.new()
	add_child(podium)
	podium.setup(self)
	results = ResultsView.new()
	hud.add_child(results)
	results.setup(self)
	results.leave.connect(func() -> void: quit_race.emit())
	results.again.connect(func() -> void: again.emit())
	results.onward.connect(func() -> void: onward.emit())

func _said(who: String, text: String) -> void:
	chat.text = "%s: %s" % [who, text]
	chat_t = 3.5

func _exit_tree() -> void:
	get_viewport().scaling_3d_scale = 1.0
	if world:
		world.free_refs()

func _process(dt: float) -> void:
	if world == null:
		return
	if results:
		podium.tick(cam, dt)
		return
	var f := Engine.get_physics_interpolation_fraction() if pause_box == null or net else 1.0
	for v in views:
		v.set_distance(v.position.distance_to(cam.position))
		v.draw_at(f, dt)
	track_view.update(world.time)
	track_view.update_items(things(), world.time, dt)
	if ghost:
		var turned: PackedFloat32Array = world.marks[mine]
		ghost.show_at(world.time - (turned[-1] if not turned.is_empty() else 0.0), views[mine].position)
	if watch and bar:
		if (me().out or me().finish_time >= 0.0) and flash <= 0.0:
			follow()
		bar.who.text = "Guardi  %s" % (str(grid_info[mine].nome) if str(grid_info[mine].nome) != "" else "Pilota")
		bar.out.text = "VAI AI RISULTATI" if _alone() else "ESCI"
	splat.tick(dt, me().cream)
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
		if k.finish_time >= 0.0 and banner and not watch:
			_parade(t.origin, dt)
		elif touch.looking():
			_look_back(t.origin, -back)
		else:
			cam.look_at(t.origin - back * 5.0 + Vector3(0, 0.9, 0))
	shake = maxf(shake - dt * 2.4, 0.0)
	var sh := shake * shake * 0.35
	cam.position += Vector3(randf_range(-sh, sh), randf_range(-sh, sh), randf_range(-sh, sh))
	cam.rotation.z = views[mine].model._roll * (0.12 if touch.looking() else -0.12) + randf_range(-sh, sh) * 0.1
	cam.fov = lerpf(cam.fov, 86.0 if k.rocket > 0.0 else 78.0 if k.glide > 0.0 and k.boost <= 0.0 else 82.0 if k.boost > 0.0 or k.star > 0.0 else (75.0 if k.mini > 0.0 or k.strip > 0.0 else 68.0 + k.slip_progress() * 3.0), 1.0 - exp(-6.0 * dt))
	flash = maxf(flash - dt, 0.0)
	var pos := world.order.find(mine) + 1
	gui.tick(dt, pos, k.boost > 0.0 or k.mini > 0.0 or k.strip > 0.0 or k.rocket > 0.0, k.slip_progress())
	sound.drive(dt, k.speed, k.specs.vmax, k.drift_dir != 0 and k.grounded, k.finish_time < 0.0 and not k.out and world.time > -3.5)
	if net and net.lost_time >= 0.0:
		big.text = "RICOLLEGAMENTO..."
	elif net and (not net.all_ready() and waited < 10.0 and world.tick == 0 if racer == null else racer.snaps.is_empty()):
		big.text = "ATTENDO GLI AMICI..."
	elif world.time < 0.0:
		big.text = "" # il conto lo fa il semaforo
	elif world.time < 0.9:
		big.text = "VIA!"
	elif k.finish_time >= 0.0 and not watch:
		big.text = ""
		_finish(pos)
	elif k.speed > 3.0 and not watch and not world.arena() and KartSim.dir(k.vyaw).dot(k.loc.tan) < -0.4:
		big.text = "CONTROMANO"
	elif flash <= 0.0:
		big.text = ""

## Appena arrivati: via i comandi, entra la fascia con posizione e tempo.
func _finish(pos: int) -> void:
	if banner == null:
		touch.clear()
		touch.hide()
		gui.hide()
		splat.hide()
		banner = FinishBanner.new()
		banner.wait = net != null
		hud.add_child(banner)
		hud.move_child(banner, 0)
	banner.place = pos
	banner.time = me().finish_time
	if mode == "tempo":
		banner.title = "TEMPO SCADUTO"
		banner.value = "%d m" % int(world.rules.distance())

## La telecamera gira attorno al kart arrivato, senza uscire dai bordi.
func _parade(at: Vector3, dt: float) -> void:
	orbit = move_toward(orbit, PI * 0.82, dt * 1.1)
	var p := at + KartSim.dir(cam_yaw + PI + orbit) * 5.8 + Vector3(0, 2.0, 0)
	cam.position = _inside(p)
	cam.look_at(at + Vector3(0, 0.7, 0))

## Vista all'indietro: la telecamera passa davanti al kart e guarda chi insegue. Resta fra i bordi e sopra la strada, cosi' non entra in muri e salite.
func _look_back(at: Vector3, fwd: Vector3) -> void:
	cam.position = _inside(at + fwd * 5.2 + Vector3(0, 2.7, 0))
	cam.look_at(at - fwd * 6.0 + Vector3(0, 1.0, 0))

func _inside(p: Vector3) -> Vector3:
	var t := world.track
	eye.branch = me().loc.branch
	eye.main_i = me().loc.main_i
	t.locate(eye, p)
	var over := absf(eye.lat) - eye.limit
	if over > 0.0 and not t.open:
		p -= eye.right * signf(eye.lat) * over
	p.y = maxf(p.y, eye.h + 1.6)
	return p

static func clock(s: float) -> String:
	return "%d:%05.2f" % [int(s) / 60, fmod(s, 60.0)]

func _notification(what: int) -> void:
	if world and results == null and pause_box == null and what in [NOTIFICATION_WM_GO_BACK_REQUEST, NOTIFICATION_APPLICATION_PAUSED]:
		toggle_pause()

## Cosa si comanda col gamepad quando non si guida.
func pad_scope() -> Control:
	if results:
		return results.board if is_instance_valid(results.board) and not results.board.is_queued_for_deletion() else results
	if pause_box:
		return pause_box.get_node_or_null("Gamepad") if pause_box.has_node("Gamepad") else pause_box
	return bar if is_instance_valid(bar) else null

func toggle_pause() -> void:
	if pause_box:
		pause_box.queue_free()
		pause_box = null
		sound.hush(false)
		touch.visible = banner == null and not watch
		return
	touch.clear()
	touch.hide()
	pause_box = OptionsPanel.new()
	hud.add_child(pause_box)
	var where := "" if world.arena() else ("GIRO %d/%d  ·  %d° POSTO" % [clampi(me().lap + 1, 1, world.laps()), world.laps(), world.order.find(mine) + 1])
	if training:
		where = "ALLENAMENTO"
	pause_box.setup(touch, str(world.track.data.nome), where, net != null)
	sound.hush(true)
	pause_box.closed.connect(toggle_pause)
	pause_box.leave.connect(func() -> void:
		if training and not laps_done().is_empty(): # prima di uscire si vedono i propri giri
			show_results()
		else:
			quit_race.emit())

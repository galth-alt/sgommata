class_name KartBadge
extends Node3D
## Cio' che la modalita' fa vedere sopra un kart: palloncini (Battaglia), bomba con la miccia (Bomba), segnaposto della squadra (Squadre).

const COLORS: Array[Color] = [Color("ff5d6c"), Color("ffd23f"), Color("4cc3ff")]
static var _mesh := {}

var sim: KartSim
var view: KartView
var balloons: Array[Node3D] = []
var bomb: Node3D
var spark: MeshInstance3D
var _t := randf() * 5.0
var _lives := 0

func setup(v: KartView, team: int) -> void:
	view = v
	sim = v.sim
	_lives = sim.lives
	if team >= 0:
		var m := _node("squadra%d" % team, func(k: MeshKit) -> void:
			k.lathe([Vector2(0, -0.42), Vector2(0.34, 0.12), Vector2(0.3, 0.22), Vector2(0, 0.26)], (Modes.TEAM_COLORS[team] * Modes.TEAM_COLORS[team]).darkened(0.1), Transform3D.IDENTITY, 4), MeshKit.glow())
		m.position.y = 2.55
		add_child(m)
		balloons.append(m) # ondeggia come i palloncini, ma non scoppia

func _node(id: String, make: Callable, mat: Material = null) -> MeshInstance3D:
	if not _mesh.has(id):
		var k := MeshKit.new()
		make.call(k)
		_mesh[id] = k.mesh()
	var m := MeshInstance3D.new()
	m.mesh = _mesh[id]
	m.material_override = mat if mat else MeshKit.toon()
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m

func _balloon(i: int) -> Node3D:
	var m := _node("palloncino%d" % i, func(k: MeshKit) -> void:
		k.blob(Vector3(0, 1.0, 0), Vector3(0.62, 0.76, 0.62), COLORS[i], 1.0, Basis.IDENTITY, 16, 10)
		k.lathe([Vector2(0, 0.55), Vector2(0.09, 0.55), Vector2(0.02, 0.65)], COLORS[i].darkened(0.2), Transform3D.IDENTITY, 8)
		k.tube(Vector3.ZERO, Vector3(0, 0.56, 0), 0.014, 0.014, Color("f4f4f4"), 5))
	m.position = Vector3((i - 1) * 0.55, 1.05, 0.75)
	return m

## Torna vero quando un palloncino e' appena scoppiato.
func tick(dt: float, fuse: float) -> bool:
	_t += dt
	var popped := false
	if sim.lives != _lives:
		popped = sim.lives < _lives
		_lives = sim.lives
	if sim.lives > 0 and balloons.is_empty():
		for i in ArenaRules.LIVES:
			balloons.append(_balloon(i))
			add_child(balloons[i])
	for i in balloons.size():
		balloons[i].rotation = Vector3(-clampf(sim.speed * 0.012, 0.0, 0.4) + sin(_t * 2.3 + i) * 0.08, _t * 1.6 if balloons.size() == 1 else 0.0, sin(_t * 1.9 + i * 2.0) * 0.1)
		if balloons.size() > 1:
			balloons[i].visible = i < sim.lives
	if sim.bomb and bomb == null:
		bomb = Node3D.new()
		bomb.add_child(_node("bomba", func(k: MeshKit) -> void:
			k.blob(Vector3.ZERO, Vector3(1.15, 1.15, 1.15), Color("23242e"), 1.0, Basis.IDENTITY, 20, 14)
			k.tube(Vector3(0, 0.5, 0), Vector3(0, 0.72, 0), 0.19, 0.17, Color("6c6f7d"), 12)
			k.tube(Vector3(0, 0.7, 0), Vector3(0.16, 0.98, 0), 0.05, 0.04, Color("e8d9b0"), 8)
			k.blob(Vector3(-0.28, 0.26, 0.34), Vector3(0.2, 0.2, 0.08), Color.WHITE, 1.0)))
		spark = _node("miccia", func(k: MeshKit) -> void: k.blob(Vector3.ZERO, Vector3.ONE * 0.3, Color(2.4, 1.5, 0.4), 1.0), MeshKit.glow())
		spark.position = Vector3(0.17, 1.02, 0)
		bomb.add_child(spark)
		add_child(bomb)
	if bomb:
		bomb.visible = sim.bomb
		if sim.bomb: # verso la fine pulsa sempre piu' in fretta
			var hurry := clampf(1.0 - fuse / 10.0, 0.0, 1.0)
			bomb.position = Vector3(0, 2.75 + sin(_t * 3.0) * 0.08, 0)
			bomb.scale = Vector3.ONE * (1.0 + 0.16 * hurry * (0.5 + 0.5 * sin(_t * lerpf(6.0, 26.0, hurry))))
			spark.scale = Vector3.ONE * (0.8 + 0.5 * absf(sin(_t * 31.0)))
	return popped

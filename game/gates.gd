class_name Gates
## Traguardi intermedi del Contro il tempo: un arco luminoso a ogni checkpoint, dove si guadagnano secondi.

static func build(t: TrackPath) -> Node3D:
	var root := Node3D.new()
	root.name = "Traguardi"
	var body := MeshKit.new()
	var light := MeshKit.new()
	for n in range(1, RaceWorld.CHECKPOINTS): # sulla linea di partenza c'e' gia' il portale
		var s := t.length * n / RaceWorld.CHECKPOINTS
		var o := t.point(s)
		var i := t.main.wrap_i(int(s / t.main.step))
		var r := t.main.across(i)
		var half := t.main.limit + 1.1
		for side: float in [-1.0, 1.0]:
			body.tube(o + r * side * half - Vector3(0, 1.0, 0), o + r * side * half + Vector3(0, 6.2, 0), 0.24, 0.2, Color("d8dce6"), 8)
		light.tube(o - r * half + Vector3(0, 6.2, 0), o + r * half + Vector3(0, 6.2, 0), 0.17, 0.17, Color(0.4, 1.9, 1.5), 8)
		light.tube(o - r * half + Vector3(0, 5.6, 0), o + r * half + Vector3(0, 5.6, 0), 0.08, 0.08, Color(1.9, 1.5, 0.4), 6)
	root.add_child(body.node(Materia.scene()))
	root.add_child(light.node(MeshKit.glow()))
	return root

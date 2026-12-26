class_name Fx
## Particelle: fumo, polvere, scintille, braci, esplosioni, coriandoli.

static var _soft: GradientTexture2D
static var _mats := {}

static func _tex() -> GradientTexture2D:
	if _soft == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.55, 0.8, 1.0])
		g.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.95), Color(1, 1, 1, 0.35), Color(1, 1, 1, 0)])
		_soft = GradientTexture2D.new()
		_soft.gradient = g
		_soft.width = 64
		_soft.height = 64
		_soft.fill = GradientTexture2D.FILL_RADIAL
		_soft.fill_from = Vector2(0.5, 0.5)
		_soft.fill_to = Vector2(1.0, 0.5)
	return _soft

static func _mat(add: bool, round_: bool) -> StandardMaterial3D:
	var key := [add, round_]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		if add:
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		if round_:
			m.albedo_texture = _tex()
			m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
			m.billboard_keep_scale = true
		_mats[key] = m
	return _mats[key]

static func _ramp(cols: Array) -> Gradient:
	var g := Gradient.new()
	var o := PackedFloat32Array()
	var c := PackedColorArray()
	for i in cols.size():
		o.append(float(i) / maxi(cols.size() - 1, 1))
		c.append(cols[i])
	g.offsets = o
	g.colors = c
	return g

static func _curve(a: float, b: float, z: float) -> Curve:
	var c := Curve.new()
	c.max_value = 3.0
	c.add_point(Vector2(0, a)); c.add_point(Vector2(0.4, b)); c.add_point(Vector2(1, z))
	return c

static func make(kind: String) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	p.mesh = q
	p.local_coords = false
	p.emitting = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.gravity = Vector3.ZERO
	p.direction = Vector3.UP
	var add := false
	var round_ := true
	match kind:
		"fumo":
			p.amount = 14; p.lifetime = 0.55; p.spread = 40; p.initial_velocity_min = 0.6; p.initial_velocity_max = 1.6
			p.scale_amount_min = 0.35; p.scale_amount_max = 0.7; p.scale_amount_curve = _curve(0.5, 1.4, 2.2)
			p.color_ramp = _ramp([Color(1, 1, 1, 0.75), Color(0.9, 0.9, 0.95, 0.45), Color(0.85, 0.85, 0.9, 0)])
		"polvere":
			p.amount = 14; p.lifetime = 0.7; p.spread = 50; p.initial_velocity_min = 1.0; p.initial_velocity_max = 2.6; p.gravity = Vector3(0, -1.5, 0)
			p.scale_amount_min = 0.4; p.scale_amount_max = 0.9; p.scale_amount_curve = _curve(0.5, 1.5, 2.3)
			p.color_ramp = _ramp([Color(1, 1, 1, 0.8), Color(1, 1, 1, 0.4), Color(1, 1, 1, 0)])
		"scintille":
			p.amount = 16; p.lifetime = 0.32; p.spread = 45; p.initial_velocity_min = 3.0; p.initial_velocity_max = 6.0; p.gravity = Vector3(0, -14, 0)
			p.scale_amount_min = 0.07; p.scale_amount_max = 0.16
			p.color_ramp = _ramp([Color("fff6c8"), Color("ffb020"), Color(1, 0.3, 0, 0)]); add = true
		"scia":
			p.amount = 18; p.lifetime = 0.4; p.spread = 12; p.initial_velocity_min = 1.0; p.initial_velocity_max = 3.0
			p.scale_amount_min = 0.3; p.scale_amount_max = 0.6; p.scale_amount_curve = _curve(1.2, 0.9, 0.1)
			p.color_ramp = _ramp([Color("fff2a8"), Color("ff8a1f"), Color(0.9, 0.15, 0, 0)]); add = true
		"urto":
			p.amount = 22; p.lifetime = 0.6; p.one_shot = true; p.explosiveness = 1.0; p.spread = 180; p.initial_velocity_min = 3; p.initial_velocity_max = 8; p.gravity = Vector3(0, -9, 0)
			p.scale_amount_min = 0.16; p.scale_amount_max = 0.42; p.scale_amount_curve = _curve(1.2, 1.0, 0.0)
			p.color_ramp = _ramp([Color("ffffff"), Color("ffe14d"), Color("ff7a1a")])
		"cubo":
			p.amount = 26; p.lifetime = 0.65; p.one_shot = true; p.explosiveness = 1.0; p.spread = 180; p.initial_velocity_min = 3; p.initial_velocity_max = 7; p.gravity = Vector3(0, -10, 0)
			p.scale_amount_min = 0.14; p.scale_amount_max = 0.4; p.angle_max = 360; p.scale_amount_curve = _curve(1.0, 1.0, 0.0)
			p.angular_velocity_min = -400; p.angular_velocity_max = 400; p.particle_flag_rotate_y = true; round_ = false
			p.color_initial_ramp = _ramp([Color("59d0ff"), Color("ffc93c"), Color("ff5fa2"), Color("ffffff")])
		"coriandoli":
			p.amount = 120; p.lifetime = 3.5; p.explosiveness = 0.5; p.one_shot = true; p.spread = 60; p.initial_velocity_min = 5; p.initial_velocity_max = 12; p.gravity = Vector3(0, -6, 0); p.damping_min = 1; p.damping_max = 3
			p.scale_amount_min = 0.12; p.scale_amount_max = 0.26; p.angle_max = 360; p.angular_velocity_min = -500; p.angular_velocity_max = 500; p.particle_flag_rotate_y = true; round_ = false
			p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; p.emission_box_extents = Vector3(5, 0.5, 5)
			p.color_initial_ramp = _ramp([Color("ff4d5e"), Color("ffc93c"), Color("3ddc84"), Color("38b6ff"), Color("c77dff")])
		"braci":
			p.amount = 90; p.lifetime = 4.0; p.preprocess = 4.0; p.ready.connect(func() -> void: p.emitting = true); p.spread = 30; p.initial_velocity_min = 0.6; p.initial_velocity_max = 2.4; p.gravity = Vector3(0.7, 0.5, 0)
			p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; p.emission_box_extents = Vector3(26, 5, 26)
			p.scale_amount_min = 0.05; p.scale_amount_max = 0.15
			p.color_ramp = _ramp([Color(1, 0.6, 0.1, 0), Color(1, 0.65, 0.15, 1), Color(1, 0.25, 0.02, 0)]); add = true
		"pennacchio":
			p.amount = 26; p.lifetime = 14.0; p.preprocess = 14.0; p.ready.connect(func() -> void: p.emitting = true); p.spread = 14; p.initial_velocity_min = 7; p.initial_velocity_max = 11; p.gravity = Vector3(1.6, 0.2, 0)
			p.scale_amount_min = 26; p.scale_amount_max = 44; p.scale_amount_curve = _curve(0.5, 1.2, 2.0)
			p.color_ramp = _ramp([Color(1, 0.42, 0.12, 0.75), Color(0.28, 0.14, 0.15, 0.6), Color(0.14, 0.09, 0.12, 0)])
		"fontana":
			p.amount = 34; p.lifetime = 1.5; p.preprocess = 1.5; p.ready.connect(func() -> void: p.emitting = true); p.spread = 14; p.initial_velocity_min = 9; p.initial_velocity_max = 14; p.gravity = Vector3(0, -15, 0)
			p.scale_amount_min = 0.5; p.scale_amount_max = 1.2; p.scale_amount_curve = _curve(1.0, 0.9, 0.4)
			p.color_ramp = _ramp([Color("fff0a0"), Color("ff9a1f"), Color(0.8, 0.1, 0, 0.6)]); add = true
		"fuoco":
			p.amount = 16; p.lifetime = 0.5; p.preprocess = 0.5; p.ready.connect(func() -> void: p.emitting = true); p.spread = 25; p.initial_velocity_min = 1.5; p.initial_velocity_max = 3.5; p.gravity = Vector3(0, 3, 0)
			p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE; p.emission_sphere_radius = 0.9
			p.scale_amount_min = 0.6; p.scale_amount_max = 1.2; p.scale_amount_curve = _curve(1.0, 0.8, 0.1)
			p.color_ramp = _ramp([Color("ffd24a"), Color("ff6a1f"), Color(0.6, 0.05, 0, 0)]); add = true
	p.mesh.material = _mat(add, round_)
	return p

static func burst(parent: Node, kind: String, at: Vector3) -> void:
	var p := make(kind)
	parent.add_child(p)
	p.global_position = at
	p.emitting = true
	p.finished.connect(p.queue_free)

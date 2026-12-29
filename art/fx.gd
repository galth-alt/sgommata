class_name Fx
## Particelle: fumo, polvere, scintille, detriti, schizzi, braci, foglie al vento. Le muove tutte la scheda grafica (GPUParticles3D).
## Ogni tipo si descrive una volta in _recipe; poi si riusano le stesse risorse.

static var _made := {} ## tipo -> scena pronta da copiare

static var _soft: GradientTexture2D
static var _cloud: ImageTexture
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

## Sbuffo: bordo irregolare e buchi, cosi' polvere e fumo non sembrano palline.
static func _puff() -> ImageTexture:
	if _cloud == null:
		const N := 64
		var f := FastNoiseLite.new()
		f.seed = 4
		f.frequency = 0.045
		f.fractal_octaves = 3
		var img := Image.create_empty(N, N, false, Image.FORMAT_RGBA8)
		for y in N:
			for x in N:
				var d := Vector2(x - N * 0.5 + 0.5, y - N * 0.5 + 0.5).length() / (N * 0.5)
				var n := f.get_noise_2d(x, y)
				var a := smoothstep(1.0, 0.25, d + n * 0.55 + 0.08) * smoothstep(1.0, 0.86, d)
				var l := clampf(0.86 + n * 0.3 - (y / float(N) - 0.5) * 0.24, 0.0, 1.0) # piu' chiaro in alto
				img.set_pixel(x, y, Color(l, l, l, a))
		img.generate_mipmaps()
		_cloud = ImageTexture.create_from_image(img)
	return _cloud

static func _mat(add: bool, round_: bool, look := "") -> StandardMaterial3D:
	var key := [add, round_, look]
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
			if look == "sbuffo":
				m.albedo_texture = _puff()
			elif look == "striscia": # allungata lungo il moto: l'orienta la particella
				m.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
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

## Un emettitore pronto. box = mezza misura della zona da cui escono; cols = colori a caso (detriti, foglie).
static func make(kind: String, box := Vector3.ZERO, cols: Array = []) -> GPUParticles3D:
	var key := [kind, box, cols, Settings.v.quality]
	if not _made.has(key):
		var c := _recipe(kind)
		if box != Vector3.ZERO:
			c.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
			c.emission_box_extents = box
		if not cols.is_empty():
			c.color_initial_ramp = _ramp(cols.map(func(x: String) -> Color: return Color(x)))
		c.amount = maxi(4, int(c.amount * [0.5, 1.0, 1.5][clampi(int(Settings.v.quality), 0, 2)]))
		var g := GPUParticles3D.new()
		g.convert_from_particles(c)
		g.draw_pass_1 = c.mesh
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if kind in STREAKS:
			g.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
		var reach := 320.0 if kind == "pennacchio" else (45.0 if c.preprocess > 0.0 or kind == "coriandoli" else 26.0)
		g.visibility_aabb = AABB(-Vector3.ONE * reach, Vector3.ONE * reach * 2.0)
		c.free()
		var scene := PackedScene.new()
		scene.pack(g)
		g.free()
		_made[key] = scene
	var p: GPUParticles3D = _made[key].instantiate()
	if p.preprocess > 0.0 or kind == "miccia": # ambienti: sempre accesi
		p.ready.connect(func() -> void: p.emitting = true)
	return p

## Come make, ma con impostazioni proprie: serve a chi cambia colore mentre corre.
static func own(kind: String, box := Vector3.ZERO, cols: Array = []) -> GPUParticles3D:
	var p := make(kind, box, cols)
	p.process_material = p.process_material.duplicate()
	return p

static func tint(p: GPUParticles3D, c: Color) -> void:
	(p.process_material as ParticleProcessMaterial).color = c

const STREAKS := ["scintille", "striscio", "miccia"]
const PUFFS := ["fumo", "polvere", "tonfo", "pennacchio", "sabbia_aria"]

static func _recipe(kind: String) -> CPUParticles3D:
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
			p.amount = 16; p.angle_max = 360; p.angular_velocity_min = -60; p.angular_velocity_max = 60; p.lifetime = 0.55; p.spread = 40; p.initial_velocity_min = 0.6; p.initial_velocity_max = 1.6
			p.scale_amount_min = 0.35; p.scale_amount_max = 0.7; p.scale_amount_curve = _curve(0.5, 1.4, 2.2)
			p.color_ramp = _ramp([Color(1, 1, 1, 0.75), Color(0.9, 0.9, 0.95, 0.45), Color(0.85, 0.85, 0.9, 0)])
		"polvere":
			p.amount = 18; p.angle_max = 360; p.angular_velocity_min = -50; p.angular_velocity_max = 50; p.lifetime = 0.7; p.spread = 50; p.initial_velocity_min = 1.0; p.initial_velocity_max = 2.6; p.gravity = Vector3(0, -1.5, 0)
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
		"striscio": # fiancata contro il muretto
			p.amount = 26; p.lifetime = 0.45; p.one_shot = true; p.explosiveness = 0.8; p.spread = 60; p.initial_velocity_min = 4.0; p.initial_velocity_max = 10.0; p.gravity = Vector3(0, -16, 0)
			p.scale_amount_min = 0.06; p.scale_amount_max = 0.13
			p.color_ramp = _ramp([Color("ffffff"), Color("ffc04a"), Color(1, 0.25, 0, 0)]); add = true
		"tonfo": # atterraggio: anello di polvere
			p.amount = 22; p.lifetime = 0.6; p.one_shot = true; p.explosiveness = 1.0; p.spread = 85; p.initial_velocity_min = 2.0; p.initial_velocity_max = 5.0; p.gravity = Vector3(0, -2, 0); p.damping_min = 4; p.damping_max = 7
			p.scale_amount_min = 0.5; p.scale_amount_max = 1.0; p.scale_amount_curve = _curve(0.5, 1.4, 2.2); p.angle_max = 360
			p.color_ramp = _ramp([Color(1, 1, 1, 0.6), Color(1, 1, 1, 0.3), Color(1, 1, 1, 0)])
		"detriti": # zolle, sabbia, foglie, alghe lanciate dalle ruote
			p.amount = 16; p.lifetime = 0.75; p.direction = Vector3(0, 0.8, 1); p.spread = 32; p.initial_velocity_min = 3.0; p.initial_velocity_max = 8.5; p.gravity = Vector3(0, -15, 0)
			p.scale_amount_min = 0.05; p.scale_amount_max = 0.14; p.angle_max = 360; p.angular_velocity_min = -600; p.angular_velocity_max = 600; p.particle_flag_rotate_y = true; round_ = false
		"schizzi": # acqua e neve sciolta
			p.amount = 20; p.lifetime = 0.55; p.direction = Vector3(0, 1.0, 0.7); p.spread = 38; p.initial_velocity_min = 3.0; p.initial_velocity_max = 7.0; p.gravity = Vector3(0, -16, 0)
			p.scale_amount_min = 0.08; p.scale_amount_max = 0.24; p.scale_amount_curve = _curve(1.0, 1.0, 0.4)
			p.color_ramp = _ramp([Color(1, 1, 1, 0.95), Color(0.85, 0.95, 1, 0.8), Color(0.75, 0.92, 1, 0)])
		"foglie_aria": # portate dal vento attorno a chi corre
			p.amount = 34; p.lifetime = 5.0; p.preprocess = 5.0; p.direction = Vector3(1, -0.2, 0.4); p.spread = 40; p.initial_velocity_min = 1.0; p.initial_velocity_max = 3.2; p.gravity = Vector3(0.5, -0.5, 0.2)
			p.scale_amount_min = 0.12; p.scale_amount_max = 0.26; p.angle_max = 360; p.angular_velocity_min = -220; p.angular_velocity_max = 220; p.particle_flag_rotate_y = true; round_ = false
		"neve_aria":
			p.amount = 150; p.lifetime = 5.0; p.preprocess = 5.0; p.direction = Vector3(0.4, -1, 0.1); p.spread = 18; p.initial_velocity_min = 1.4; p.initial_velocity_max = 2.8
			p.scale_amount_min = 0.05; p.scale_amount_max = 0.13
			p.color_ramp = _ramp([Color(1, 1, 1, 0), Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.9), Color(1, 1, 1, 0)])
		"sabbia_aria":
			p.amount = 16; p.lifetime = 4.0; p.preprocess = 4.0; p.direction = Vector3(1, 0.05, 0.3); p.spread = 10; p.initial_velocity_min = 4.0; p.initial_velocity_max = 8.0
			p.scale_amount_min = 3.0; p.scale_amount_max = 7.0; p.angle_max = 360; p.scale_amount_curve = _curve(0.6, 1.0, 1.4)
			p.color_ramp = _ramp([Color(0.93, 0.72, 0.48, 0), Color(0.93, 0.72, 0.48, 0.14), Color(0.93, 0.72, 0.48, 0)])
		"lucciole":
			p.amount = 46; p.lifetime = 5.0; p.preprocess = 5.0; p.spread = 180; p.initial_velocity_min = 0.2; p.initial_velocity_max = 0.9
			p.scale_amount_min = 0.06; p.scale_amount_max = 0.14
			p.color_ramp = _ramp([Color(0.7, 1, 0.4, 0), Color(0.75, 1, 0.45, 1), Color(0.6, 1, 0.4, 0.15), Color(0.8, 1, 0.5, 1), Color(0.6, 1, 0.3, 0)]); add = true
		"urto":
			p.amount = 22; p.lifetime = 0.6; p.one_shot = true; p.explosiveness = 1.0; p.spread = 180; p.initial_velocity_min = 3; p.initial_velocity_max = 8; p.gravity = Vector3(0, -9, 0)
			p.scale_amount_min = 0.16; p.scale_amount_max = 0.42; p.scale_amount_curve = _curve(1.2, 1.0, 0.0)
			p.color_ramp = _ramp([Color("ffffff"), Color("ffe14d"), Color("ff7a1a")])
		"cubo":
			p.amount = 26; p.lifetime = 0.65; p.one_shot = true; p.explosiveness = 1.0; p.spread = 180; p.initial_velocity_min = 3; p.initial_velocity_max = 7; p.gravity = Vector3(0, -10, 0)
			p.scale_amount_min = 0.14; p.scale_amount_max = 0.4; p.angle_max = 360; p.scale_amount_curve = _curve(1.0, 1.0, 0.0)
			p.angular_velocity_min = -400; p.angular_velocity_max = 400; p.particle_flag_rotate_y = true; round_ = false
			p.color_initial_ramp = _ramp([Color("59d0ff"), Color("ffc93c"), Color("ff5fa2"), Color("ffffff")])
		"stelline": # Discosfera
			p.amount = 16; p.lifetime = 0.7; p.spread = 180; p.initial_velocity_min = 0.6; p.initial_velocity_max = 2.0; p.gravity = Vector3(0, 1.5, 0)
			p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE; p.emission_sphere_radius = 1.1
			p.scale_amount_min = 0.12; p.scale_amount_max = 0.32; p.scale_amount_curve = _curve(0.2, 1.4, 0.0)
			p.color_initial_ramp = _ramp([Color("ff6fc8"), Color("7be8ff"), Color("ffe27a"), Color("8dffc4"), Color("ffffff")]); add = true
		"spruzzo": # Gazzosa
			p.amount = 34; p.lifetime = 0.6; p.spread = 16; p.initial_velocity_min = 2; p.initial_velocity_max = 6; p.gravity = Vector3(0, -5, 0)
			p.scale_amount_min = 0.25; p.scale_amount_max = 0.7; p.scale_amount_curve = _curve(0.6, 1.3, 0.5)
			p.color_ramp = _ramp([Color(1, 1, 1, 0.95), Color("c9fff0"), Color(0.75, 1, 0.92, 0)])
		"miccia":
			p.amount = 20; p.lifetime = 0.5; p.spread = 180; p.initial_velocity_min = 1.5; p.initial_velocity_max = 4.0; p.gravity = Vector3(0, -5, 0)
			p.scale_amount_min = 0.1; p.scale_amount_max = 0.28
			p.color_ramp = _ramp([Color("ffffff"), Color("ffd24a"), Color(1, 0.3, 0.1, 0)]); add = true
		"fuochi": # scoppio della Girandola: colorato e breve, non copre la strada
			p.amount = 90; p.lifetime = 0.95; p.one_shot = true; p.explosiveness = 0.95; p.spread = 180; p.initial_velocity_min = 5; p.initial_velocity_max = 13; p.gravity = Vector3(0, -8, 0); p.damping_min = 4; p.damping_max = 9
			p.scale_amount_min = 0.2; p.scale_amount_max = 0.55; p.scale_amount_curve = _curve(1.4, 1.0, 0.0)
			p.color_initial_ramp = _ramp([Color("ff3f5f"), Color("ffc93c"), Color("2f9bff"), Color("8dffc4"), Color("ffffff")]); add = true
		"bolle":
			p.amount = 20; p.lifetime = 0.8; p.one_shot = true; p.explosiveness = 1.0; p.spread = 90; p.initial_velocity_min = 2; p.initial_velocity_max = 5; p.gravity = Vector3(0, 1.5, 0); p.damping_min = 3; p.damping_max = 5
			p.scale_amount_min = 0.15; p.scale_amount_max = 0.45
			p.color_ramp = _ramp([Color(1, 1, 1, 0.95), Color("ffc4e2"), Color(0.75, 0.93, 1, 0)])
		"gomma":
			p.amount = 16; p.lifetime = 0.6; p.one_shot = true; p.explosiveness = 1.0; p.spread = 180; p.initial_velocity_min = 3; p.initial_velocity_max = 7; p.gravity = Vector3(0, -12, 0)
			p.scale_amount_min = 0.14; p.scale_amount_max = 0.36; p.angle_max = 360; p.particle_flag_rotate_y = true; round_ = false
			p.color_initial_ramp = _ramp([Color("35333f"), Color("5b5869"), Color("ffc93c")])
		"panna":
			p.amount = 24; p.lifetime = 0.7; p.one_shot = true; p.explosiveness = 1.0; p.spread = 120; p.initial_velocity_min = 2; p.initial_velocity_max = 6; p.gravity = Vector3(0, -11, 0)
			p.scale_amount_min = 0.18; p.scale_amount_max = 0.5; p.scale_amount_curve = _curve(1.0, 1.0, 0.2)
			p.color_ramp = _ramp([Color("fffaf0"), Color("fff0dc")])
		"coriandoli":
			p.amount = 120; p.lifetime = 3.5; p.explosiveness = 0.5; p.one_shot = true; p.spread = 60; p.initial_velocity_min = 5; p.initial_velocity_max = 12; p.gravity = Vector3(0, -6, 0); p.damping_min = 1; p.damping_max = 3
			p.scale_amount_min = 0.12; p.scale_amount_max = 0.26; p.angle_max = 360; p.angular_velocity_min = -500; p.angular_velocity_max = 500; p.particle_flag_rotate_y = true; round_ = false
			p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; p.emission_box_extents = Vector3(5, 0.5, 5)
			p.color_initial_ramp = _ramp([Color("ff4d5e"), Color("ffc93c"), Color("3ddc84"), Color("38b6ff"), Color("c77dff")])
		"prato": # fili d'erba e petali strappati dalle ruote
			p.amount = 34; p.lifetime = 0.75; p.spread = 42; p.initial_velocity_min = 2.5; p.initial_velocity_max = 6.5; p.gravity = Vector3(0, -11, 0); p.damping_min = 1; p.damping_max = 3
			p.scale_amount_min = 0.12; p.scale_amount_max = 0.34; p.angle_max = 360; p.angular_velocity_min = -500; p.angular_velocity_max = 500; p.particle_flag_rotate_y = true; round_ = false
			q.size = Vector2(0.4, 1.0)
		"foglie": # foglie a terra risucchiate dal passaggio
			p.amount = 7; p.lifetime = 1.1; p.spread = 50; p.initial_velocity_min = 1.2; p.initial_velocity_max = 3.4; p.gravity = Vector3(0.6, -3.6, 0); p.damping_min = 1; p.damping_max = 2
			p.scale_amount_min = 0.12; p.scale_amount_max = 0.24; p.angle_max = 360; p.angular_velocity_min = -300; p.angular_velocity_max = 300; p.particle_flag_rotate_y = true; round_ = false
			q.size = Vector2(0.75, 1.0)
		"acrobazia": # coriandoli della giravolta
			p.amount = 30; p.lifetime = 0.8; p.one_shot = true; p.explosiveness = 0.9; p.spread = 180; p.initial_velocity_min = 3; p.initial_velocity_max = 8; p.gravity = Vector3(0, -5, 0); p.damping_min = 3; p.damping_max = 6
			p.scale_amount_min = 0.14; p.scale_amount_max = 0.38; p.scale_amount_curve = _curve(1.2, 1.0, 0.0)
			p.color_initial_ramp = _ramp([Color("ff5c4a"), Color("ffc23d"), Color("33e6d8"), Color("ffffff")]); add = true
		"braci":
			p.amount = 90; p.lifetime = 4.0; p.preprocess = 4.0; p.spread = 30; p.initial_velocity_min = 0.6; p.initial_velocity_max = 2.4; p.gravity = Vector3(0.7, 0.5, 0)
			p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; p.emission_box_extents = Vector3(26, 5, 26)
			p.scale_amount_min = 0.05; p.scale_amount_max = 0.15
			p.color_ramp = _ramp([Color(1, 0.6, 0.1, 0), Color(1, 0.65, 0.15, 1), Color(1, 0.25, 0.02, 0)]); add = true
		"pennacchio":
			p.amount = 26; p.lifetime = 14.0; p.preprocess = 14.0; p.spread = 14; p.initial_velocity_min = 7; p.initial_velocity_max = 11; p.gravity = Vector3(1.6, 0.2, 0)
			p.scale_amount_min = 26; p.scale_amount_max = 44; p.scale_amount_curve = _curve(0.5, 1.2, 2.0)
			p.color_ramp = _ramp([Color(1, 0.42, 0.12, 0.75), Color(0.28, 0.14, 0.15, 0.6), Color(0.14, 0.09, 0.12, 0)])
		"fontana":
			p.amount = 34; p.lifetime = 1.5; p.preprocess = 1.5; p.spread = 14; p.initial_velocity_min = 9; p.initial_velocity_max = 14; p.gravity = Vector3(0, -15, 0)
			p.scale_amount_min = 0.5; p.scale_amount_max = 1.2; p.scale_amount_curve = _curve(1.0, 0.9, 0.4)
			p.color_ramp = _ramp([Color("fff0a0"), Color("ff9a1f"), Color(0.8, 0.1, 0, 0.6)]); add = true
		"geyser": # la fontana di lava, piu' piccola: e' un ostacolo in pista
			p.amount = 34; p.lifetime = 1.5; p.preprocess = 1.5; p.spread = 14; p.initial_velocity_min = 4; p.initial_velocity_max = 7; p.gravity = Vector3(0, -15, 0)
			p.scale_amount_min = 0.3; p.scale_amount_max = 0.7; p.scale_amount_curve = _curve(1.0, 0.9, 0.4)
			p.color_ramp = _ramp([Color("fff0a0"), Color("ff9a1f"), Color(0.8, 0.1, 0, 0.6)]); add = true
		"fuoco":
			p.amount = 16; p.lifetime = 0.5; p.preprocess = 0.5; p.spread = 25; p.initial_velocity_min = 1.5; p.initial_velocity_max = 3.5; p.gravity = Vector3(0, 3, 0)
			p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE; p.emission_sphere_radius = 0.9
			p.scale_amount_min = 0.6; p.scale_amount_max = 1.2; p.scale_amount_curve = _curve(1.0, 0.8, 0.1)
			p.color_ramp = _ramp([Color("ffd24a"), Color("ff6a1f"), Color(0.6, 0.05, 0, 0)]); add = true
	if kind in STREAKS:
		q.size = Vector2(0.5, 3.2)
	p.mesh.material = _mat(add, round_, "striscia" if kind in STREAKS else ("sbuffo" if kind in PUFFS else ""))
	return p

## Mostra una volta, sotto la strada, gli effetti che scoppiano in gara: cosi' la scheda grafica li prepara durante il conto alla rovescia e non al primo urto.
static func warm(parent: Node, at: Vector3) -> void:
	for kind: String in ["urto", "tonfo", "cubo", "bolle", "fuochi", "panna", "gomma", "acrobazia"]:
		burst(parent, kind, at)

static func burst(parent: Node, kind: String, at: Vector3, color := Color.WHITE) -> void:
	var p := make(kind) if color == Color.WHITE else own(kind)
	if color != Color.WHITE:
		tint(p, color)
	parent.add_child(p)
	p.global_position = at
	p.emitting = true
	p.finished.connect(p.queue_free)

## scenario -> pezzetti lanciati dalle ruote
const SCRAPS := {
	"palazzi": ["b79f58", "8a6f63", "6d5648"], "scogli": ["ecd9a6", "d9c58c", "4f9a5a", "2f6f4a"], "alberi": ["4b3f36", "3f8354", "7d4a2a"], "pini": ["ffffff", "dff0fa", "b9d3e3"], "rocce": ["2f2028", "5a4a50", "ff8a3a"],
	"canyon": ["dd8d56", "c4683a", "f0c890"], "fabbrica": ["5b5869", "8a8a96", "35333f"], "rovine": ["8b7d62", "6aa94e", "5b4a34"], "porto": ["bdb8ab", "8f8a80", "2f7a6a"], "ardenne": ["5f9a4c", "6f6242", "4a3f2c"], "shanghai": ["8fae58", "ffb3c7", "6f6242"],
}
## scenario -> [cosa porta il vento, colori]
const AIR := {
	"palazzi": ["foglie_aria", ["d9772f", "e8a540", "c2552b"]], "alberi": ["lucciole", []], "pini": ["neve_aria", []], "canyon": ["sabbia_aria", []], "rocce": ["braci", []],
	"rovine": ["foglie_aria", ["7a9a3c", "a8c65a", "d9c04a"]], "ardenne": ["foglie_aria", ["c98a34", "6fab52", "9a5a2c"]], "shanghai": ["foglie_aria", ["ffb3c7", "ff8fae", "ffe0e8"]], "scogli": ["foglie_aria", ["ffffff", "7cc468", "ffd1dc"]],
}

static func air(scenario: String) -> GPUParticles3D:
	if not AIR.has(scenario):
		return null
	return make(AIR[scenario][0], Vector3(26, 6, 26) if AIR[scenario][0] != "sabbia_aria" else Vector3(30, 2, 30), AIR[scenario][1])

class_name Shaders
## Materiali con shader. La trama di rumore e una sola, generata all'avvio e condivisa.

static var _noise: ImageTexture
static var _cache := {}

static func noise() -> ImageTexture:
	if _noise == null:
		var f := FastNoiseLite.new()
		f.seed = 11
		f.frequency = 0.018
		f.fractal_octaves = 4
		var img := f.get_seamless_image(256, 256)
		img.generate_mipmaps()
		_noise = ImageTexture.create_from_image(img)
	return _noise

static func make(code: String, preview: Color, lit := true) -> ShaderMaterial:
	if not _cache.has(code):
		var s := Shader.new()
		s.code = code
		_cache[code] = s
	var m := ShaderMaterial.new()
	m.shader = _cache[code]
	m.set_shader_parameter("tex", noise())
	m.set_meta("preview", preview)
	m.set_meta("lit", lit)
	return m

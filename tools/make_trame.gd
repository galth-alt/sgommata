extends SceneTree
## Disegna le trame originali di terreno, strada, rocce e foglie in un'unica tavola: art/trame/trame.png (8 riquadri da 512). Uso: godot --headless --path . -s tools/make_trame.gd
## Ogni riquadro si ripete senza giunture. Rosso e verde = rilievo (normali), blu = chiaro/scuro, alfa = umido/ruvido. Il colore lo mettono le piste.

const S := 512
var rng := RandomNumberGenerator.new()
var h := PackedFloat32Array() ## altezze
var l := PackedFloat32Array() ## chiaro/scuro
var m := PackedFloat32Array() ## lucido (1) o ruvido (0)

func _initialize() -> void:
	var out := Image.create_empty(S * 4, S * 2, false, Image.FORMAT_RGBA8)
	var names: Array[Callable] = [asfalto, terra, sabbia, erba, roccia, neve, foglie, legno]
	for i in names.size():
		rng.seed = 100 + i
		for a: PackedFloat32Array in [h, l, m]: a.clear()
		h.resize(S * S); l.resize(S * S); m.resize(S * S)
		h.fill(0.0); l.fill(0.5); m.fill(0.0)
		var depth: float = names[i].call()
		out.blit_rect(_pack(depth), Rect2i(0, 0, S, S), Vector2i(i % 4, i / 4) * S)
		print("trama ", names[i].get_method())
	DirAccess.make_dir_recursive_absolute("res://art/trame")
	out.save_png("res://art/trame/trame.png")
	quit()

func _pack(depth: float) -> Image:
	var sum := 0.0
	for v in l: sum += v
	var shift := 0.5 - sum / l.size() # media sempre a meta': la trama non cambia il colore della pista
	var d := PackedByteArray()
	d.resize(S * S * 4)
	for y in S:
		for x in S:
			var i := y * S + x
			var dx := h[y * S + (x + 1) % S] - h[y * S + (x + S - 1) % S]
			var dy := h[((y + 1) % S) * S + x] - h[((y + S - 1) % S) * S + x]
			var n := Vector3(-dx * depth, -dy * depth, 1.0).normalized()
			d[i * 4] = int(clampf(n.x * 0.5 + 0.5, 0.0, 1.0) * 255.0)
			d[i * 4 + 1] = int(clampf(n.y * 0.5 + 0.5, 0.0, 1.0) * 255.0)
			d[i * 4 + 2] = int(clampf(l[i] + shift, 0.0, 1.0) * 255.0)
			d[i * 4 + 3] = int(clampf(m[i], 0.02, 1.0) * 255.0)
	return Image.create_from_data(S, S, false, Image.FORMAT_RGBA8, d)

## Rumore senza giunture, 0..1.
func noise(freq: float, octaves := 4, kind := FastNoiseLite.TYPE_SIMPLEX_SMOOTH, cell := FastNoiseLite.RETURN_DISTANCE) -> PackedFloat32Array:
	var f := FastNoiseLite.new()
	f.seed = rng.randi() % 9999
	f.noise_type = kind
	f.frequency = freq
	f.fractal_type = FastNoiseLite.FRACTAL_FBM if octaves > 1 else FastNoiseLite.FRACTAL_NONE
	f.fractal_octaves = octaves
	f.cellular_return_type = cell
	var img := f.get_seamless_image(S, S, false, false, 0.2)
	img.convert(Image.FORMAT_L8)
	var b := img.get_data()
	var r := PackedFloat32Array()
	r.resize(S * S)
	for i in r.size(): r[i] = b[i] / 255.0
	return r

func asfalto() -> float:
	var big := noise(0.006); var grit := noise(0.16, 1, FastNoiseLite.TYPE_CELLULAR); var fine := noise(0.35, 2); var crack := noise(0.007, 3)
	for i in S * S:
		var g := 1.0 - grit[i]
		var line := 1.0 - smoothstep(0.0, 0.006, absf(crack[i] - 0.5))
		line *= smoothstep(0.55, 0.65, big[i])
		h[i] = g * 0.5 + fine[i] * 0.4 - line * 0.7
		l[i] = 0.5 + (g - 0.5) * 0.24 + (fine[i] - 0.5) * 0.55 + (big[i] - 0.5) * 0.3 - line * 0.32
		m[i] = clampf(big[i] * 0.7 - fine[i] * 0.2, 0.0, 1.0)
	return 1.5

func terra() -> float:
	var big := noise(0.008); var mid := noise(0.035); var fine := noise(0.2, 3)
	for i in S * S:
		h[i] = big[i] * 0.8 + mid[i] * 0.9 + fine[i] * 0.3
		l[i] = 0.5 + (big[i] - 0.5) * 0.35 + (mid[i] - 0.5) * 0.5 + (fine[i] - 0.5) * 0.4
	for q in 420: # sassolini
		_dot(Vector2(rng.randf(), rng.randf()) * S, rng.randf_range(1.5, 5.5), rng.randf_range(-0.05, 0.28), 0.55)
	return 2.6

func sabbia() -> float:
	var warp := noise(0.007, 3); var fine := noise(0.4, 2); var big := noise(0.009)
	for y in S:
		for x in S:
			var i := y * S + x
			var p := fposmod(float(y) / S * 14.0 + float(x) / S * 3.0 + warp[i] * 4.5, 1.0)
			var ripple := smoothstep(0.0, 0.68, p) * (1.0 - smoothstep(0.68, 1.0, p)) # dorso dolce, scarpata ripida: come le fa il vento
			var k := 0.45 + 0.55 * smoothstep(0.35, 0.6, big[i])
			h[i] = ripple * k * 0.9 + fine[i] * 0.12
			l[i] = 0.5 + (ripple - 0.5) * 0.1 * k + (fine[i] - 0.5) * 0.3 + (big[i] - 0.5) * 0.16
			m[i] = maxf(0.0, fine[i] * 2.4 - 1.5)
	return 2.2

func erba() -> float:
	var big := noise(0.01); var fine := noise(0.12, 3)
	for i in S * S:
		h[i] = fine[i] * 0.2
		l[i] = 0.24 + fine[i] * 0.12
	for q in 15000: # fili d'erba, i piu' chiari sopra
		var up := q / 15000.0
		var at := Vector2(rng.randf(), rng.randf()) * S
		var dir := Vector2.from_angle(-PI / 2 + rng.randfn(0.0, 0.65))
		var tone := lerpf(0.26, 0.66, up) + rng.randf_range(-0.09, 0.09) + (big[(int(at.y) % S) * S + int(at.x) % S] - 0.5) * 0.3
		var bend := rng.randf_range(-0.05, 0.05)
		var length := rng.randi_range(9, 21)
		for s in length:
			dir = dir.rotated(bend)
			at += dir
			for w in (2 if s < length * 0.6 else 1):
				var i := posmod(int(at.y), S) * S + posmod(int(at.x) + w, S)
				h[i] = up * 0.6 + 0.5 * s / length
				l[i] = tone + 0.16 * s / length
	return 1.7

func roccia() -> float:
	var big := noise(0.008, 5); var cells := noise(0.02, 1, FastNoiseLite.TYPE_CELLULAR, FastNoiseLite.RETURN_CELL_VALUE); var edge := noise(0.013, 3); var fine := noise(0.11, 4); var strata := noise(0.006, 3)
	for y in S:
		for x in S:
			var i := y * S + x
			var crack := 1.0 - smoothstep(0.0, 0.035, absf(edge[i] - 0.5))
			var band := 0.5 + 0.5 * sin(TAU * (float(y) / S * 7.0 + strata[i] * 2.2))
			h[i] = big[i] * 1.5 + cells[i] * 0.35 + fine[i] * 0.45 + band * 0.4 - crack * 0.8
			l[i] = 0.5 + (big[i] - 0.5) * 0.55 + (cells[i] - 0.5) * 0.12 + (fine[i] - 0.5) * 0.42 + (band - 0.5) * 0.13 - crack * 0.24
			m[i] = fine[i] * 0.4
	return 3.2

func neve() -> float:
	var big := noise(0.006, 3); var mid := noise(0.028, 2); var fine := noise(0.45, 1)
	for i in S * S:
		h[i] = big[i] * 1.8 + mid[i] * 0.6 + fine[i] * 0.05
		l[i] = 0.5 + (big[i] - 0.5) * 0.24 + (mid[i] - 0.5) * 0.14 + (fine[i] - 0.5) * 0.08
		m[i] = smoothstep(0.8, 0.93, fine[i]) # cristalli che luccicano
	return 1.8

func foglie() -> float:
	l.fill(0.14)
	for q in 2600:
		var up := q / 2600.0
		var at := Vector2(rng.randf(), rng.randf()) * S
		var dir := Vector2.from_angle(rng.randf() * TAU)
		var ln := rng.randf_range(12.0, 19.0); var wd := ln * 0.42
		var tone := lerpf(0.28, 0.68, up) + rng.randf_range(-0.08, 0.08)
		for y in range(-20, 21):
			for x in range(-20, 21):
				var v := Vector2(x, y); var a := v.dot(dir) / ln; var b := v.dot(dir.orthogonal()) / wd
				var edge := (1.0 - a * a) - absf(b)
				if edge <= 0.0: continue
				var i := posmod(int(at.y) + y, S) * S + posmod(int(at.x) + x, S)
				h[i] = up * 1.5 + minf(edge, 0.5) * 0.9 - (0.22 if absf(b) < 0.1 else 0.0)
				l[i] = tone + minf(edge, 0.4) * 0.26 + (0.07 if absf(b) < 0.1 else 0.0)
				m[i] = 0.35
	return 2.0

func legno() -> float:
	var big := noise(0.01, 3); var fine := noise(0.05, 4)
	for y in S:
		for x in S:
			var i := y * S + x
			var fibre := fine[(y / 6) * S + (x * 2 + int(big[i] * 60.0)) % S]
			var groove := absf(sin(TAU * (float(x) / S * 11.0 + big[i] * 1.6)))
			h[i] = fibre * 0.9 + groove * 0.9
			l[i] = 0.5 + (fibre - 0.5) * 0.6 + (groove - 0.6) * 0.34
	return 2.4

func _dot(at: Vector2, r: float, tone: float, up: float) -> void:
	for y in range(-7, 8):
		for x in range(-7, 8):
			var d := Vector2(x, y * 1.25).length() / r
			if d < 1.0:
				var i := posmod(int(at.y) + y, S) * S + posmod(int(at.x) + x, S)
				h[i] += up * sqrt(1.0 - d * d)
				l[i] = lerpf(l[i], 0.5 + tone, 0.8) - (0.12 if y > r * 0.4 else 0.0)

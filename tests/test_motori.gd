extends SceneTree
## Voci dei motori: una per kart, cicli chiusi, marce che non balbettano, giri che seguono la velocita'. Uso: -s tests/test_motori.gd

var bad := 0

func check(ok: bool, what: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FALLITA", what])
	bad += int(not ok)

func _init() -> void:
	Catalog.ensure()
	print("== motori")
	var seen := {}
	var loops := true
	for k: Dictionary in Catalog.karts:
		for part in ["basso", "alto"]:
			var s: AudioStreamWAV = load("res://audio/motori/%s_%s.wav" % [k.id, part])
			loops = loops and s != null and s.loop_mode == AudioStreamWAV.LOOP_FORWARD and s.loop_begin == 0 and s.loop_end in [s.mix_rate, s.mix_rate - 1]
			if s:
				seen[s.data.hex_encode().md5_text()] = true
				if k.id == "classico": print("      ", part, " ciclo ", s.loop_begin, "-", s.loop_end, " a ", s.mix_rate, " Hz, formato ", s.format)
	check(loops, "ogni kart ha bassi e alti giri, in ciclo di un secondo esatto")
	check(seen.size() == Catalog.karts.size() * 2, "%d registrazioni, tutte diverse" % seen.size())
	for k: Dictionary in Catalog.karts:
		var e := EngineSound.new()
		e.setup(k.id)
		var shifts := 0
		var g := e.gear
		var lo := INF
		var hi := 0.0
		for q in 60 * 8: # accelera fino a fondo in quattro secondi, poi resta li' con un filo di tremolio
			var f := minf(q / 240.0, 1.0) + sin(q * 0.9) * 0.01
			e.drive(1.0 / 60.0, maxf(f, 0.0), false, 0.5)
			shifts += int(e.gear != g)
			g = e.gear
			lo = minf(lo, e.low.pitch_scale)
			hi = maxf(hi, e.high.pitch_scale)
		check(shifts == maxi(e.gears - 1, 0) and lo > 0.7 and lo < 1.0 and hi > 1.0 and hi < 1.6, "%-12s %d cambi di marcia, registrazioni usate da %.2f a %.2f della loro velocita'" % [k.id, shifts, lo, hi])
		e.low.free(); e.high.free(); e.free()
	print("PROVE FALLITE: %d" % bad)
	quit(bad)

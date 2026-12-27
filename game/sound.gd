class_name Sound
extends Node
## Motore, effetti e musica. I volumi stanno nelle impostazioni.

var engine := AudioStreamPlayer.new()
var skid := AudioStreamPlayer.new()
var music := AudioStreamPlayer.new()
var pool: Array[AudioStreamPlayer] = []
var _n := 0
var song := "musica_lava"
static var _cache := {}

static func wav(id: String, loop := false) -> AudioStreamWAV:
	if not _cache.has(id):
		var s: AudioStreamWAV = load("res://audio/%s.wav" % id)
		if loop and s:
			s = s.duplicate()
			s.loop_mode = AudioStreamWAV.LOOP_FORWARD
			s.loop_begin = 0
			s.loop_end = int(s.get_length() * s.mix_rate)
		_cache[id] = s
	return _cache[id]

## Brano della pista: campo "brano" di data/tracks.json.
static func song_of(track: Dictionary) -> String:
	var id := "musica_" + str(track.get("brano", "lava"))
	return id if ResourceLoader.exists("res://audio/%s.wav" % id) else "musica_lava"

## Ultimo giro: la musica accelera un poco.
func hurry() -> void:
	music.pitch_scale = 1.08

func _ready() -> void:
	for p: AudioStreamPlayer in [engine, skid, music]:
		add_child(p)
	engine.stream = wav("motore", true)
	skid.stream = wav("derapata", true)
	music.stream = wav(song, true)
	for i in 8:
		var p := AudioStreamPlayer.new()
		add_child(p)
		pool.append(p)
	engine.volume_db = -60
	skid.volume_db = -60
	engine.play()
	skid.play()
	music.play()

func play(id: String, vol := 1.0, pitch := 1.0) -> void:
	var v: float = vol * Settings.v.vol_fx
	if v <= 0.01:
		return
	var p := pool[_n]
	_n = (_n + 1) % pool.size()
	p.stream = wav(id)
	p.volume_db = linear_to_db(v)
	p.pitch_scale = pitch
	p.play()

func drive(dt: float, speed: float, vmax: float, slide: bool, on: bool) -> void:
	var f := clampf(absf(speed) / vmax, 0, 1.4)
	engine.pitch_scale = lerpf(engine.pitch_scale, 0.7 + f * 1.25 + (0.12 if slide else 0.0), 1.0 - exp(-8.0 * dt))
	engine.volume_db = linear_to_db(maxf((0.16 + 0.1 * f) * Settings.v.vol_fx * float(on), 0.0001))
	skid.volume_db = lerpf(skid.volume_db, linear_to_db(maxf(0.2 * Settings.v.vol_fx * float(slide and on), 0.0001)), 1.0 - exp(-14.0 * dt))
	music.volume_db = linear_to_db(maxf(0.42 * Settings.v.vol_music, 0.0001))

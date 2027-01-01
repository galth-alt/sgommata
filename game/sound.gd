class_name Sound
extends Node
## Motore, effetti e musica. I volumi stanno nelle impostazioni.

var engine := EngineSound.new()
var kart := "" ## di chi e' la voce del motore
var skid := AudioStreamPlayer.new()
var music := AudioStreamPlayer.new()
var pool: Array[AudioStreamPlayer] = []
var aura := AudioStreamPlayer.new() ## suono continuo di un potenziamento (Discosfera, Gazzosa)
var _aura := ""
var _hushed := false ## in pausa: resta solo la musica
const BUS := &"Effetti" ## tutto tranne la musica passa di qui, cosi' si zittisce in un colpo solo
var _n := 0
var song := "musica_lava"
static var _cache := {}
static var _last := "" ## ultimo brano suonato
const TWIN := {"sole": "riviera", "riviera": "sole", "mare": "deserto", "deserto": "mare", "giungla": "tempio", "tempio": "giungla", "neve": "aurora", "aurora": "neve", "lava": "gran_premio", "gran_premio": "lava", "neon": "metropoli", "metropoli": "neon"}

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

## Brano della pista: campo "brano" di data/tracks.json. Se e' quello appena sentito si passa al compagno di stile, cosi' chi rigioca non riascolta lo stesso.
static func song_of(track: Dictionary) -> String:
	var id := str(track.get("brano", "lava"))
	if id == _last:
		id = TWIN.get(id, id)
	_last = id
	id = "musica_" + id
	return id if ResourceLoader.exists("res://audio/%s.ogg" % id) else "musica_lava"

static func tune(id: String) -> AudioStream:
	var s: AudioStreamOggVorbis = load("res://audio/%s.ogg" % id)
	s.loop = true
	return s

func change(id: String) -> void:
	song = id
	music.stream = tune(id)
	music.pitch_scale = 1.0
	music.play()

## Ultimo giro: la musica accelera un poco.
func hurry() -> void:
	music.pitch_scale = 1.08

## Pausa: tacciono motore, gomme, oggetti e potenziamenti.
func hush(on: bool) -> void:
	_hushed = on
	AudioServer.set_bus_mute(AudioServer.get_bus_index(BUS), on)

func _exit_tree() -> void:
	hush(false) # la gara puo' finire dalla pausa

func _ready() -> void:
	if AudioServer.get_bus_index(BUS) < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, BUS)
	hush(false)
	for p: AudioStreamPlayer in [skid, music, aura]:
		add_child(p)
	for p: AudioStreamPlayer in [skid, aura, engine.low, engine.high]:
		p.bus = BUS
	engine.setup(kart)
	add_child(engine)
	skid.stream = wav("derapata", true)
	music.stream = tune(song)
	for i in 8:
		var p := AudioStreamPlayer.new()
		p.bus = BUS
		add_child(p)
		pool.append(p)
	skid.volume_db = -60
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

## Accende o cambia il suono continuo; "" lo spegne. ending = sta per finire: sale di tono.
func power(id: String, ending := false) -> void:
	if id != _aura:
		_aura = id
		if id == "":
			aura.stop()
		else:
			aura.stream = wav(id, true)
			aura.play()
	if id != "":
		aura.pitch_scale = 1.22 if ending else 1.0
		aura.volume_db = linear_to_db(maxf(0.55 * Settings.v.vol_fx, 0.0001))

func drive(dt: float, speed: float, vmax: float, slide: bool, on: bool) -> void:
	engine.drive(dt, clampf(absf(speed) / vmax, 0.0, 1.4), slide, 0.3 * Settings.v.vol_fx * float(on))
	skid.volume_db = lerpf(skid.volume_db, linear_to_db(maxf(0.2 * Settings.v.vol_fx * float(slide and on), 0.0001)), 1.0 - exp(-14.0 * dt))
	music.volume_db = linear_to_db(maxf(0.42 * Settings.v.vol_music * (0.3 if _aura == "disco" and not _hushed else 1.0), 0.0001)) # la Discosfera ha la sua musica

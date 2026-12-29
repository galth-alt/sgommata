class_name EngineSound
extends Node
## La voce del motore di un kart: due registrazioni, bassi e alti giri, che si danno il cambio. Le marce fanno salire e scendere i giri come in una macchina vera.
## Le voci si descrivono in data/motori.json e si sintetizzano con tools/make_motori.py.

const LOW := 0.8 ## al minimo la registrazione bassa rallenta fin qui
const HIGH := 1.22 ## a fondo quella alta accelera fin qui
const UNDER := 0.9 ## si scala solo un po' sotto la velocita' a cui si era saliti: altrimenti il cambio balbetta

var low := AudioStreamPlayer.new()
var high := AudioStreamPlayer.new()
var gears := 0
var gear := 1
var revs := 0.0 ## 0 = minimo, 1 = fondo scala
var _span := 2.0 ## quante volte i giri alti stanno nei bassi
var _load := 0.0
var _slow := 0.0
var _cut := 0.0 ## attimo di silenzio fra una marcia e l'altra

func setup(kart: String) -> void:
	var all: Dictionary = Catalog.engines
	var id := kart if all.has(kart) else "classico"
	var m: Dictionary = all[id]
	gears = int(m.marce)
	_span = float(m.giri[1]) / float(m.giri[0])
	for p: Array in [[low, "basso"], [high, "alto"]]:
		(p[0] as AudioStreamPlayer).stream = load("res://audio/motori/%s_%s.wav" % [id, p[1]])
		(p[0] as AudioStreamPlayer).volume_db = -60

func _ready() -> void:
	for p: AudioStreamPlayer in [low, high]:
		add_child(p)
		p.play()

## Velocita' massima della marcia g, come parte di quella del kart: le prime sono corte.
func top(g: int) -> float:
	return pow(float(g) / gears, 0.8)

func drive(dt: float, f: float, slide: bool, vol: float) -> void:
	_load = lerpf(_load, clampf((f - _slow) * 14.0, 0.0, 1.0), 1.0 - exp(-9.0 * dt)) # sotto sforzo quando sta accelerando
	_slow = lerpf(_slow, f, 1.0 - exp(-5.0 * dt))
	_cut = maxf(_cut - dt, 0.0)
	var want := f
	if gears > 0:
		if gear < gears and f > top(gear):
			gear += 1
			_cut = 0.09
		elif gear > 1 and f < top(gear - 1) * UNDER:
			gear -= 1
		want = f / top(gear)
	want = clampf(want + (0.07 if slide else 0.0), 0.0, 1.25)
	revs = lerpf(revs, want, 1.0 - exp(-(16.0 if gears > 0 else 7.0) * dt))
	var pitch := LOW * pow(_span * HIGH / LOW, revs) # in cicli dei bassi giri: sale a orecchio in modo uniforme
	low.pitch_scale = maxf(pitch, 0.05)
	high.pitch_scale = maxf(pitch / _span, 0.05)
	var mix := smoothstep(0.25, 0.75, revs + _load * 0.12)
	var loud := vol * (0.6 + 0.22 * revs + 0.33 * _load) * (0.45 if _cut > 0.0 else 1.0)
	low.volume_db = linear_to_db(maxf(loud * cos(mix * PI * 0.5), 0.0001))
	high.volume_db = linear_to_db(maxf(loud * sin(mix * PI * 0.5), 0.0001))

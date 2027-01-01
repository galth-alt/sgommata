extends AudioStreamPlayer
## La musica dei menu: comincia nella schermata iniziale e continua nel menu senza interrompersi, poi sfuma quando entra quella della pista.
## Sta in boot/: nessuna classe del gioco. Chi la usa dice soltanto quanto deve essere forte (want).

const SONG := "res://audio/musica_menu.ogg"
const LOUD := 0.34 ## piu' piano che in gara: qui si legge e si sceglie
const FADE := 0.6 ## secondi per sparire o tornare

var want := 0.0 ## 0..1, il volume della musica scelto nelle impostazioni; 0 = tace
var level := 0.0

## Quella gia' in ascolto, oppure una nuova: sopravvive al cambio di scena perche' sta sotto la radice.
static func of(tree: SceneTree) -> AudioStreamPlayer:
	var m: AudioStreamPlayer = tree.root.get_node_or_null("MusicaMenu")
	if m == null:
		m = new()
		m.name = "MusicaMenu"
		tree.root.add_child.call_deferred(m) # la radice puo' essere a meta' di un cambio di scena
	return m

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	volume_db = -80.0
	if ResourceLoader.exists(SONG):
		stream = load(SONG)
		stream.loop = true
		play()

func _process(dt: float) -> void:
	level = move_toward(level, want, dt / FADE)
	volume_db = linear_to_db(maxf(LOUD * level, 0.0001))
	stream_paused = level <= 0.0 and want <= 0.0 # in gara non deve costare nulla; al ritorno riprende da dove era

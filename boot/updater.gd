extends Node
## Aggiornamenti da GitHub Releases, senza reinstallare l'APK.
##
## Ogni release pubblica tre file (li crea .github/workflows/pubblica.yml):
##   update.json  {versione, guscio, pck, sha256, byte, titolo, novita}
##   gioco.pck    tutto il contenuto del gioco (codice, piste, suoni), circa 2 MB
##   Sgommata.apk per chi installa la prima volta
## Il pck scaricato finisce in user://update/ e viene caricato sopra i file dell'APK.
##
## "Guscio" = cio' che un pck non puo' cambiare: motore Godot, permessi Android, icona, project.godot.
## Se una di queste cose cambia, aumentare SHELL: chi ha l'APK vecchio verra' mandato a scaricare quello nuovo.
##
## Sicurezza: se una versione scaricata si blocca due volte in avvio, viene tolta e si torna a quella dell'APK.

signal checked(state: String) ## "nuova", "ok" (gia' aggiornato), "apk" (serve l'APK nuovo), "errore"
signal finished(error: String) ## "" = installato e gia' attivo

const SHELL := 1
const DIR := "user://update/"
const STATE := DIR + "stato.cfg"
const MAX_TRIES := 2

static var rolled_back := "" ## versione appena scartata, da dire a chi gioca

var manifest := {}
var _http: HTTPRequest

# ---------- avvio (chiamate da boot.gd e dal gioco) ----------

static func apply_installed() -> void:
	var c := _state()
	var file: String = c.get_value("pck", "file", "")
	if file == "":
		return
	var version: String = c.get_value("pck", "versione", "0")
	if not newer(version, current_version()): # l'APK installato e' uguale o piu' recente
		_forget()
		return
	if int(c.get_value("prove", "avvio", 0)) >= MAX_TRIES or int(c.get_value("prove", "gioco", 0)) >= MAX_TRIES:
		rolled_back = version
		_forget()
		return
	if FileAccess.get_sha256(DIR + file) != c.get_value("pck", "sha256", "") or int(c.get_value("pck", "guscio", 0)) > SHELL:
		_forget()
		return
	c.set_value("prove", "avvio", int(c.get_value("prove", "avvio", 0)) + 1)
	c.save(STATE)
	ProjectSettings.load_resource_pack(DIR + file)
	for old in DirAccess.get_files_at(DIR):
		if old.ends_with(".pck") and old != file:
			DirAccess.remove_absolute(DIR + old)

## fase = "avvio" (schermata iniziale) o "gioco" (menu). begin conta un tentativo, passed lo azzera.
static func begin(phase: String) -> void:
	_count(phase, 1)

static func passed(phase: String) -> void:
	_count(phase, 0)

static func _count(phase: String, add: int) -> void:
	var c := _state()
	if c.get_value("pck", "file", "") == "":
		return
	c.set_value("prove", phase, int(c.get_value("prove", phase, 0)) + 1 if add else 0)
	c.save(STATE)

static func _state() -> ConfigFile:
	var c := ConfigFile.new()
	c.load(STATE)
	return c

static func _forget() -> void:
	for f in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR + f)

# ---------- versioni ----------

## Note di tutte le versioni, dalla piu' recente. La prima voce E' la versione del gioco.
static func notes() -> Array:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/patch_notes.json"))

static func current_version() -> String:
	return notes()[0].versione

static func newer(a: String, b: String) -> bool:
	var x := a.split("."); var y := b.split(".")
	for i in 3:
		var p := int(x[i]) if i < x.size() else 0
		var q := int(y[i]) if i < y.size() else 0
		if p != q:
			return p > q
	return false

static func repo_url() -> String:
	return "https://github.com/" + str(JSON.parse_string(FileAccess.get_file_as_string("res://data/progetto.json")).repo)

## Da dove si scarica. Nelle prove (solo build di debug) si puo' indicare un server locale con -- --fonte=URL
static func source() -> String:
	if OS.is_debug_build():
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--fonte="):
				return a.trim_prefix("--fonte=")
	return repo_url() + "/releases/latest/download/"

# ---------- controllo e scaricamento ----------

func _ready() -> void:
	_http = HTTPRequest.new()
	_http.use_threads = true
	add_child(_http)

func check() -> void:
	_http.timeout = 12.0
	_http.download_file = ""
	if _http.request(source() + "update.json") != OK:
		checked.emit("errore")
		return
	var r: Array = await _http.request_completed
	var d: Variant = JSON.parse_string((r[3] as PackedByteArray).get_string_from_utf8()) if r[0] == OK and r[1] == 200 else null
	if not (d is Dictionary and d.has_all(["versione", "guscio", "pck", "sha256", "byte"])):
		checked.emit("errore")
		return
	manifest = d
	if not newer(str(d.versione), current_version()):
		checked.emit("ok")
	else:
		checked.emit("apk" if int(d.guscio) > SHELL else "nuova")

## Scarica, controlla e attiva subito la versione trovata da check().
func download() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	var part := DIR + "scaricamento.tmp"
	_http.timeout = 0.0
	_http.download_file = part
	if _http.request(source() + str(manifest.pck).get_file()) != OK:
		finished.emit("Connessione non riuscita.")
		return
	var r: Array = await _http.request_completed
	_http.download_file = ""
	if r[0] != OK or r[1] != 200:
		DirAccess.remove_absolute(part)
		finished.emit("Download interrotto. Riprova.")
		return
	if FileAccess.get_sha256(part) != str(manifest.sha256):
		DirAccess.remove_absolute(part)
		finished.emit("File arrivato rovinato. Riprova.")
		return
	var file := "gioco-%s.pck" % str(manifest.versione).validate_filename()
	DirAccess.rename_absolute(part, DIR + file)
	if not ProjectSettings.load_resource_pack(DIR + file):
		DirAccess.remove_absolute(DIR + file)
		finished.emit("Aggiornamento non leggibile.")
		return
	var c := ConfigFile.new()
	c.set_value("pck", "file", file)
	c.set_value("pck", "versione", str(manifest.versione))
	c.set_value("pck", "sha256", str(manifest.sha256))
	c.set_value("pck", "guscio", int(manifest.guscio))
	c.save(STATE)
	finished.emit("")

func progress() -> float:
	return clampf(float(_http.get_downloaded_bytes()) / maxf(float(manifest.get("byte", 1)), 1.0), 0.0, 1.0)

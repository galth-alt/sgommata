class_name Ghost
extends Node3D
## Il fantasma dell'allenamento: registra il giro in corso e fa correre la sagoma del giro migliore. Un file per pista, cilindrata e scelta dei cubi, in user://fantasmi.

const DIR := "user://fantasmi"
const EVERY := 6 ## passi di fisica fra un punto e l'altro (dieci al secondo)
const JUMP := 15.0 ## metri fra due punti oltre i quali il kart e' stato spostato, non ha corso
const LONGEST := 600.0 ## secondi: oltre, il giro non si registra

var path := ""
var best := {} ## {tempo, pilota, kart, punti}: punti = x, y, z, direzione
var _now := PackedFloat32Array()
var _model: KartModel
var _steps := 0

static func file(track: String, cc: String, cubes: bool) -> String:
	return "%s/%s_%s_%s.dat" % [DIR, track, cc, "cubi" if cubes else "puliti"]

func setup(track: String, cc: String, cubes: bool) -> void:
	path = file(track, cc, cubes)
	var f := FileAccess.open(path, FileAccess.READ) if FileAccess.file_exists(path) else null
	var d: Variant = f.get_var() if f else null
	if d is Dictionary and d.get("punti") is PackedFloat32Array and d.punti.size() >= 8 and d.punti.size() % 4 == 0 and d.get("tempo") is float:
		best = d
		_dress()

## Sagoma chiara e trasparente, senza ombra: non si confonde con un kart vero.
func _dress() -> void:
	if _model:
		_model.queue_free()
	var ch := Catalog.by_id(Catalog.characters, str(best.pilota))
	var ka := Catalog.by_id(Catalog.karts, str(best.kart))
	_model = KartModel.new()
	_model.build(ch if not ch.is_empty() else Catalog.characters[0], ka if not ka.is_empty() else Catalog.karts[0], false)
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.72, 0.92, 1.0, 0.34)
	m.rim_enabled = true
	for x: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		x.material_override = m
		x.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_model.visible = false
	add_child(_model)

## Un passo di fisica del kart vero.
func record(k: KartSim) -> void:
	if _steps % EVERY == 0 and _now.size() < int(LONGEST * 60.0 / EVERY) * 4:
		_now.append_array([k.pos.x, k.pos.y, k.pos.z, k.yaw])
	_steps += 1

## Giro chiuso: se e' il migliore diventa lui il fantasma. Torna vero se lo e' diventato.
func lap(time: float, driver: String, kart: String) -> bool:
	var better := time < LONGEST and _now.size() >= 8 and (best.is_empty() or time < float(best.tempo))
	if better:
		var same: bool = _model != null and best.pilota == driver and best.kart == kart # rifare la stessa sagoma farebbe perdere un colpo al gioco
		best = {"tempo": time, "pilota": driver, "kart": kart, "punti": _now.duplicate()}
		DirAccess.make_dir_recursive_absolute(DIR)
		var f := FileAccess.open(path, FileAccess.WRITE)
		if f:
			f.store_var(best)
			f.close()
		if not same:
			_dress()
	_now.clear()
	_steps = 0
	return better

## t = secondi dall'inizio del giro; me = dove sta chi gioca: quando si e' uno sull'altro la sagoma sparisce per non coprire la vista.
func show_at(t: float, me: Vector3) -> void:
	if _model == null:
		return
	var p: PackedFloat32Array = best.punti
	var f := maxf(t, 0.0) * 60.0 / EVERY
	var i := int(f)
	if i + 1 >= p.size() / 4:
		_model.visible = false
		return
	_model.transform = at(p, f)
	_model.visible = _model.position.distance_to(me) > 2.6

## Dove sta la sagoma fra il punto int(f) e quello dopo: una curva che passa per tutti i punti, non tratti dritti, cosi' in curva non fa angoli.
static func at(p: PackedFloat32Array, f: float) -> Transform3D:
	var i := int(f)
	var last := p.size() / 4 - 1
	var a := _point(p, i)
	var b := _point(p, i + 1)
	var yaw := p[i * 4 + 3]
	var next := p[i * 4 + 7]
	if a.distance_to(b) > JUMP:
		return Transform3D(Basis(Vector3.UP, next), b)
	var before := _point(p, maxi(i - 1, 0))
	var after := _point(p, mini(i + 2, last))
	if before.distance_to(a) > JUMP: # rimesso in pista: il salto non deve piegare la curva
		before = a
	if after.distance_to(b) > JUMP:
		after = b
	var turn := cubic_interpolate_angle(yaw, next, p[maxi(i - 1, 0) * 4 + 3], p[mini(i + 2, last) * 4 + 3], f - i)
	return Transform3D(Basis(Vector3.UP, turn), a.cubic_interpolate(b, before, after, f - i))

static func _point(p: PackedFloat32Array, i: int) -> Vector3:
	return Vector3(p[i * 4], p[i * 4 + 1], p[i * 4 + 2])

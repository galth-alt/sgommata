class_name GyroSteer
extends RefCounted
## Telefono come volante. La gravita da l'angolo assoluto, il giroscopio la prontezza (filtro complementare).

const FULL := deg_to_rad(32.0) ## inclinazione per sterzo pieno a sensibilita 1
const TRUST := 6.0 ## quanto in fretta la gravita corregge la deriva

var available := false
var angle := 0.0
var center := 0.0
var _silent := 0.0
var _init_done := false

func update(gravity: Vector3, gyro: Vector3, dt: float, deadzone: float, sens: float, invert: bool) -> float:
	if gravity.length() < 1.0:
		_silent += dt
		if _silent > 0.5:
			available = false
			_init_done = false
		return 0.0
	_silent = 0.0
	available = true
	var tilt := asin(clampf(gravity.x / gravity.length(), -1, 1))
	if not _init_done:
		angle = tilt
		_init_done = true
	angle -= gyro.z * dt
	angle = lerpf(angle, tilt, 1.0 - exp(-TRUST * dt))
	var v := (angle - center) / FULL * sens * (-1.0 if invert else 1.0)
	var m := clampf((absf(v) - deadzone) / (1.0 - deadzone), 0, 1)
	return signf(v) * pow(m, 1.15)

func calibrate() -> void:
	center = angle

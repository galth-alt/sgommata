class_name Settings
## Preferenze del telefono, salvate in user://settings.cfg.

const PATH := "user://settings.cfg"
static var v := {
	"gyro": false, "gyro_center": 0.0, "gyro_deadzone": 0.08, "gyro_sens": 1.0, "gyro_invert": false,
	"uid": "", "nome": "",
	"steer_mode": 1, "touch_sens": 1.0, "assist": true, "standings": true, "hud": "fascia", "hud_custom": {}, "train_cubes": false, "auto_gas": true, "vol_fx": 0.8, "vol_music": 0.6, "quality": 1, "fps": 60,
	"track": 4, "track_catalog": 2, "character": 8, "kart": 0, "cc": "100", "bot_level": 1, "laps": 0,
	"mode": "gara", "cup": 0, "picks": [], "team": 0, "ghost": true, "pad": {}, "pad_type": "auto", "pads": {}, ## gamepad (game/pad.gd): modifiche di prima della 0.19.0, tipo scelto, modifiche per tipo
}

static func load_file() -> void:
	var c := ConfigFile.new()
	if c.load(PATH) == OK:
		for k: String in v:
			var x: Variant = c.get_value("s", k, v[k])
			if typeof(x) == typeof(v[k]):
				v[k] = x
		if int(c.get_value("s", "track_catalog", 1)) < 2:
			var old: int = int(v.track)
			var mapping := [0, 1, 4, 2, 4, 3, 0, 2, 1, 0]
			v.track = mapping[old] if old >= 0 and old < mapping.size() else 4
			put("track_catalog", 2)
		v.track = maxi(int(v.track), 0) # il limite superiore lo mette il menu, che conosce il catalogo

static func put(k: String, x: Variant) -> void:
	v[k] = x
	var c := ConfigFile.new()
	for q: String in v:
		c.set_value("s", q, v[q])
	c.save(PATH)

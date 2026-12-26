class_name KartInput
extends RefCounted
## Comandi di un singolo passo. In rete viaggia impacchettato in 2 byte.

var steer := 0.0 ## -1 sinistra, +1 destra
var gas := false
var brake := false
var drift := false
var item := false

func pack() -> int:
	return int(round(clampf(steer, -1, 1) * 127.0)) + 128 | int(gas) << 8 | int(brake) << 9 | int(drift) << 10 | int(item) << 11

func unpack(v: int) -> void:
	steer = ((v & 255) - 128) / 127.0
	gas = v & 256 != 0
	brake = v & 512 != 0
	drift = v & 1024 != 0
	item = v & 2048 != 0

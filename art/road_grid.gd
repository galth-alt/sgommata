class_name RoadGrid
extends RefCounted
## Risponde in fretta a "c'e' strada entro r metri da qui?": i punti della pista stanno in caselle, cosi' si guardano solo quelli vicini.

const CELL := 16.0
var strips: Array[TrackPath.Strip] = []
var cells: Array[Dictionary] = [] ## una per striscia: casella -> PackedVector3Array

func _init(t: TrackPath) -> void:
	strips.append(t.main)
	strips.append_array(t.branches)
	for st in strips:
		var d := {}
		for p in st.pts:
			var key := Vector2i(floori(p.x / CELL), floori(p.z / CELL))
			if not d.has(key): d[key] = PackedVector3Array()
			d[key].append(p)
		cells.append(d)

## Vero se un punto della striscia sta a meno di r in pianta e la quota p.y - punto.y e' fra lo e hi (esclusi).
func near(strip: int, p: Vector3, r: float, lo := -INF, hi := INF) -> bool:
	var d := cells[strip]
	var r2 := r * r
	for z in range(floori((p.z - r) / CELL), floori((p.z + r) / CELL) + 1):
		for x in range(floori((p.x - r) / CELL), floori((p.x + r) / CELL) + 1):
			var pts: PackedVector3Array = d.get(Vector2i(x, z), PackedVector3Array())
			for q in pts:
				var dy := p.y - q.y
				if dy > lo and dy < hi and Vector2(p.x - q.x, p.z - q.z).length_squared() < r2:
					return true
	return false

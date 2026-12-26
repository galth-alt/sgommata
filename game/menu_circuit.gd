class_name MenuCircuit
extends Control
## Mappa del tracciato nel menu: disegna pista, scorciatoie, partenza e il punto dello scorcio scelto.

var path: TrackPath
var sector := 0
var accent := MenuStyle.MINT
var bounds := Rect2()
const SPOTS: Array[float] = [0.12, 0.37, 0.62, 0.87]

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)

func set_course(t: TrackPath, c: Color) -> void:
	path = t; accent = c
	var a := Vector2(INF, INF); var b := Vector2(-INF, -INF)
	for p in path.main.pts:
		a = a.min(Vector2(p.x, p.z)); b = b.max(Vector2(p.x, p.z))
	bounds = Rect2(a, b - a)
	queue_redraw()

func select_sector(i: int) -> void:
	sector = i; queue_redraw()

func _draw() -> void:
	if not path or size.x <= 0 or size.y <= 0: return
	var margin := 24.0
	var scale_fit := minf((size.x - margin * 2) / maxf(bounds.size.x, 1.0), (size.y - margin * 2) / maxf(bounds.size.y, 1.0))
	if scale_fit <= 0: return
	var offset := size * 0.5 - bounds.get_center() * scale_fit
	for y in range(12, int(size.y), 26):
		draw_line(Vector2(0, y), Vector2(size.x, y), Color(0.55, 0.71, 0.8, 0.07), 1)
	for x in range(12, int(size.x), 26):
		draw_line(Vector2(x, 0), Vector2(x, size.y), Color(0.55, 0.71, 0.8, 0.07), 1)
	var pts := PackedVector2Array()
	for p in path.main.pts:
		pts.append(Vector2(p.x, p.z) * scale_fit + offset)
	pts.append(pts[0])
	draw_polyline(pts, Color("07101b"), 13.0, true)
	draw_polyline(pts, Color("334f63"), 9.0, true)
	var lo := INF; var hi := -INF
	for p in path.main.pts:
		lo = minf(lo, p.y); hi = maxf(hi, p.y)
	for i in range(0, path.main.n, 3):
		var j := mini(i + 3, path.main.n)
		var y := path.main.pts[i].y
		var c := accent.lightened(clampf((y - lo) / maxf(hi - lo, 0.1), 0, 1) * 0.54)
		draw_line(pts[i], pts[j], c, 5.0, true)
	for branch in path.branches:
		for i in range(0, branch.pts.size() - 1, 6):
			var a := branch.pts[i]; var b := branch.pts[mini(i + 3, branch.pts.size() - 1)]
			draw_line(Vector2(a.x, a.z) * scale_fit + offset, Vector2(b.x, b.z) * scale_fit + offset, MenuStyle.ACCENT, 3.0, true)
	var start := pts[0]
	draw_circle(start, 8, Color("0c1928"))
	draw_rect(Rect2(start - Vector2(5, 5), Vector2(10, 10)), Color.WHITE)
	draw_rect(Rect2(start - Vector2(5, 5), Vector2(5, 5)), Color("0c1928"))
	draw_rect(Rect2(start, Vector2(5, 5)), Color("0c1928"))
	for i in SPOTS.size():
		var p := path.main.pts[int(SPOTS[i] * path.main.n) % path.main.n]
		var at := Vector2(p.x, p.z) * scale_fit + offset
		draw_circle(at, 10 if i == sector else 5, Color("112234"))
		draw_circle(at, 7 if i == sector else 3, MenuStyle.ACCENT if i == sector else Color.WHITE)

extends Control
## Marker in der Spielwelt: Stecknadel mit Name und Entfernung. Der verfolgte Marker bekommt
## zusätzlich einen Pfeil am Bildrand, wenn er nicht im Bild ist.

const Markers := preload("res://scripts/markers.gd")
const T := 32.0
const EDGE := Color(0, 0.02, 0.04, 0.85)

var main: Node
var _t := 0.0
var _font: Font


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_font = get_theme_default_font()


func _process(delta: float) -> void:
	if main == null or main.world == null:
		return
	_t += delta
	visible = not (main.ui.blocks_input() or main.paused or main.outro) and not (main.world.markers.is_empty() and main.world.my_markers.is_empty() and main.spot.is_empty())
	if visible:
		queue_redraw()


func _draw() -> void:
	var fs := clampf(size.y / 1080.0, 0.85, 1.6)
	var cam: Camera3D = main.view.cam
	var me: Vector2 = main.player_vis() / T
	var list := []
	for e in main.all_markers():
		var m: Dictionary = e[0]
		var p := Vector2(m["x"] + 0.5, m["y"] + 0.5)
		list.append([p.distance_to(me), p, m, e[1]])
	list.sort_custom(func(a, b): return a[0] > b[0])          # Nahe zuletzt, also obenauf
	var full := list.size() <= 14
	for q in list:
		var d: float = q[0]
		var p: Vector2 = q[1]
		var m: Dictionary = q[2]
		var goal: bool = main.track == [q[3], int(m["id"])]
		var wp := Vector3(p.x, main.view.gy(p.x, p.y) + 2.35, p.y)
		var s := cam.unproject_position(wp)
		var on := not cam.is_position_behind(wp) and Rect2(Vector2.ZERO, size).grow(-30.0 * fs).has_point(s)
		if on:
			var near := smoothstep(260.0, 25.0, d)
			var k := lerpf(0.62, 1.0, near) * fs
			Markers.draw_pin(self, s, m, k, q[3])
			var tx := str(m["name"])
			if full or d < 60.0 or goal:
				_text(s - Vector2(0, 40 * k), tx, 15 * fs, Markers.color(m).lightened(0.25))
			_text(s + Vector2(0, 15 * fs), _dist(d), 12 * fs, Color(0.86, 0.92, 0.95))
			if d < 5.0 and str(m["note"]) != "":
				var y := 32.0 * fs
				for l in str(m["note"]).split("\n"):
					_text(s + Vector2(0, y), l, 13 * fs, Color(0.92, 0.95, 0.96))
					y += 17.0 * fs
		elif goal:
			_arrow(s, cam.is_position_behind(wp), m, d, fs)
	if not main.spot.is_empty():
		# Maschine aus der Störungsliste
		var b = main.spot["b"]
		var p: Vector2 = b.center_px() / T
		var wp := Vector3(p.x, main.view.status_y(b) + 0.9, p.y)
		var s := cam.unproject_position(wp)
		var m := {"name": main.spot["name"], "col": 1}
		var hinten := cam.is_position_behind(wp)
		if hinten or not Rect2(Vector2.ZERO, size).grow(-30.0 * fs).has_point(s):
			_arrow(s, hinten, m, p.distance_to(me), fs)
		else:
			_text(s - Vector2(0, 14 * fs), "%s  %s" % [m["name"], _dist(p.distance_to(me))], 15 * fs, Markers.color(m).lightened(0.25))


static func _dist(d: float) -> String:
	var mt := d * 2.0
	return "%d m" % int(round(mt)) if mt < 1000.0 else ("%.1f km" % (mt / 1000.0)).replace(".", ",")



func _arrow(s: Vector2, behind: bool, m: Dictionary, d: float, fs: float) -> void:
	var mg := Vector2(90, 120) * fs
	# rechts liegt die Leiste mit Minikarte und Zielen, dort wäre der Pfeil verdeckt
	var safe := Rect2(mg, size - mg * 2.0 - Vector2(size.x * 0.175 - 60.0 * fs, 70.0 * fs))
	var mid := safe.get_center()
	var dir := s - mid
	if behind:
		dir = -dir
		dir.y = absf(dir.y) + safe.size.y * 0.4
	if dir.length() < 1.0:
		dir = Vector2.DOWN
	var k := minf(safe.size.x * 0.5 / maxf(absf(dir.x), 0.01), safe.size.y * 0.5 / maxf(absf(dir.y), 0.01))
	var e := mid + dir * k
	var u := dir.normalized()
	var n := u.orthogonal()
	var c := Color(Markers.color(m), clampf(0.70 + 0.30 * sin(_t * 4.0), 0.0, 1.0))
	draw_colored_polygon(PackedVector2Array([e + u * 19 * fs, e - u * 9 * fs + n * 13 * fs, e - u * 3 * fs, e - u * 9 * fs - n * 13 * fs]), EDGE)
	draw_colored_polygon(PackedVector2Array([e + u * 16 * fs, e - u * 7 * fs + n * 10 * fs, e - u * 2 * fs, e - u * 7 * fs - n * 10 * fs]), c)
	_text(e + Vector2(0, -26 * fs if e.y > mid.y else 36 * fs), "%s  %s" % [m["name"], _dist(d)], 15 * fs, Markers.color(m).lightened(0.25))


func _text(p: Vector2, s: String, sz: float, col: Color) -> void:
	var w := _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, int(sz)).x
	var q := Vector2(clampf(p.x - w * 0.5, 8.0, size.x - w - 8.0), p.y)
	draw_string_outline(_font, q, s, HORIZONTAL_ALIGNMENT_LEFT, -1, int(sz), 5, EDGE)
	draw_string(_font, q, s, HORIZONTAL_ALIGNMENT_LEFT, -1, int(sz), col)

extends Control
## Störungszeichen über den Maschinen: Symbol des fehlenden oder gestauten Teils mit farbigem Rahmen,
## aus der Nähe oder unter der Maus mit Text.

const Diag := preload("res://scripts/diagnose.gd")
const T := 32.0
const DARK := Color(0.035, 0.045, 0.060, 0.90)
const EDGE := Color(0, 0.01, 0.02, 0.85)
const WEIT := 46.0           # Kacheln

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
	visible = Settings.show_problems and not (main.ui.blocks_input() or main.paused or main.outro) and not main.diag.shown.is_empty()
	if visible:
		queue_redraw()


func _draw() -> void:
	var fs := clampf(size.y / 1080.0, 0.85, 1.6)
	var cam: Camera3D = main.view.cam
	var me: Vector2 = main.player_vis() / T
	var reach := maxf(WEIT, main.view.dist * 1.6)
	var hov = main.world.building_at(main.hover_tile)
	var list := []
	for e in main.diag.shown:
		var b = e[0]
		var p: Vector2 = b.center_px() / T
		var d := p.distance_to(me)
		if d > reach or not main.world.is_charted(b.pos) or (b.oben() and main.view.verdeckt(b)):
			continue
		var wp := Vector3(p.x, main.view.status_y(b), p.y)
		if main.view.behind(wp):
			continue
		var s: Vector2 = main.view.unproject(wp)
		if not Rect2(Vector2.ZERO, size).grow(30.0).has_point(s):
			continue
		list.append([cam.position.distance_to(wp), s, b, e[1], b == hov])
	list.sort_custom(func(a, b): return a[0] > b[0])
	if list.size() > 70:
		list = list.slice(list.size() - 70)          # nur die nächsten, sonst wird es unübersichtlich
	var pulse := 0.5 + 0.5 * sin(_t * 3.4)
	for q in list:
		var r: Dictionary = q[3]
		# Größe folgt der Entfernung, bleibt aber lesbar
		var k := clampf(23.0 / maxf(float(q[0]), 1.0), 0.50, 1.05) * fs
		var big: bool = q[4]
		if big:
			k = maxf(k, 0.95 * fs)
		badge(q[1], r, k, pulse)
		if not big and k > 0.98 * fs and list.size() <= 6:      # unter der Maus steht der Text schon im Hinweis
			_text(q[1] + Vector2(0, 40.0 * k), str(r["text"]), 14 * fs, Diag.color(r["kind"]).lightened(0.35))


## Plakette: dunkles Feld, farbiger Rand, Symbol, kleines Zeichen rechts unten. Mitte bei p
func badge(p: Vector2, r: Dictionary, k: float, pulse: float) -> void:
	var kind: String = r["kind"]
	var col := Diag.color(kind)
	var urgent: bool = int(Diag.KINDS[kind][1]) <= 4
	var a := lerpf(0.72, 1.0, pulse) if urgent else 0.92
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(DARK, DARK.a * (a if urgent else 0.85))
	sb.border_color = Color(col, a)
	sb.set_border_width_all(maxi(2, int(2.6 * k)))
	sb.set_corner_radius_all(int(9 * k))
	sb.anti_aliasing = true
	var h := 23.0 * k
	# Spitze nach unten zur Maschine
	draw_colored_polygon(PackedVector2Array([p + Vector2(-7, 22) * k, p + Vector2(7, 22) * k, p + Vector2(0, 31) * k]), Color(col, a))
	draw_style_box(sb, Rect2(p - Vector2(h, h), Vector2(h, h) * 2.0))
	var item: String = r["item"]
	if kind in ["power", "weak"]:
		_blitz(p, k, col)
	elif kind in ["damage", "worn"]:
		_schluessel(p, k, col)
	elif item != "" and Gfx.icon(item) != null:
		draw_texture_rect(Gfx.icon(item), Rect2(p - Vector2(17, 17) * k, Vector2(34, 34) * k), false, Color(1, 1, 1, 0.55 if kind == "missing" else 1.0))
	elif item != "" and Data.FLUIDS.has(item):
		_tropfen(p, k, Data.FLUIDS[item]["color"])
	else:
		draw_string(_font, p + Vector2(-4.5, 10) * k, "!", HORIZONTAL_ALIGNMENT_LEFT, -1, int(28 * k), col)
	# Zeichen in der Ecke: Fragezeichen = fehlt, Balken = Stau, Kreuz = passt nicht
	if item != "":
		var c := p + Vector2(17, 17) * k
		draw_circle(c, 9.5 * k, EDGE, true, -1.0, true)
		draw_circle(c, 8.0 * k, col, true, -1.0, true)
		var ink := Color(0.05, 0.05, 0.06)
		match kind:
			"full":
				draw_rect(Rect2(c + Vector2(-3.6, -4) * k, Vector2(2.6, 8) * k), ink)
				draw_rect(Rect2(c + Vector2(1.0, -4) * k, Vector2(2.6, 8) * k), ink)
			"wrong":
				draw_line(c + Vector2(-3.5, -3.5) * k, c + Vector2(3.5, 3.5) * k, ink, 2.4 * k, true)
				draw_line(c + Vector2(3.5, -3.5) * k, c + Vector2(-3.5, 3.5) * k, ink, 2.4 * k, true)
			_:
				draw_rect(Rect2(c + Vector2(-1.3, -5) * k, Vector2(2.6, 6) * k), ink)
				draw_rect(Rect2(c + Vector2(-1.3, 2.4) * k, Vector2(2.6, 2.6) * k), ink)


func _blitz(p: Vector2, k: float, col: Color) -> void:
	var l := PackedVector2Array()
	for q in [Vector2(3, -15), Vector2(-9, 3), Vector2(-1.5, 3), Vector2(-4, 15), Vector2(9, -4), Vector2(1.5, -4)]:
		l.append(p + q * k)
	draw_colored_polygon(l, col)


func _tropfen(p: Vector2, k: float, col: Color) -> void:
	var l := PackedVector2Array([p + Vector2(0, -15) * k])
	for i in 13:
		var a := lerpf(-0.55, PI + 0.55, i / 12.0)
		l.append(p + (Vector2(0, 4) + Vector2.from_angle(a) * 10.5) * k)
	draw_colored_polygon(l, col.lightened(0.15))
	draw_circle(p + Vector2(-3.5, 6) * k, 2.4 * k, Color(1, 1, 1, 0.5), true, -1.0, true)


func _schluessel(p: Vector2, k: float, col: Color) -> void:
	draw_line(p + Vector2(-9, 10) * k, p + Vector2(4, -4) * k, col, 5.5 * k, true)
	draw_arc(p + Vector2(6.5, -7) * k, 6.0 * k, -PI * 0.05, PI * 1.55, 20, col, 4.2 * k, true)


func _text(p: Vector2, s: String, sz: float, col: Color) -> void:
	var w := _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, int(sz)).x
	var q := Vector2(clampf(p.x - w * 0.5, 8.0, maxf(8.0, size.x - w - 8.0)), p.y + sz)
	draw_string_outline(_font, q, s, HORIZONTAL_ALIGNMENT_LEFT, -1, int(sz), 6, EDGE)
	draw_string(_font, q, s, HORIZONTAL_ALIGNMENT_LEFT, -1, int(sz), col)

extends Control
## Anzeigen über den Tieren: Name, Zutrauen als Ring, Lieblingsfutter und was gerade möglich ist.

const Tiere := preload("res://scripts/tiere/tiere.gd")
const T := 32.0
const DUNKEL := Color(0.035, 0.045, 0.060, 0.86)
const GOLD := Color(1.0, 0.76, 0.34)
const GRUEN := Color(0.52, 0.95, 0.62)

var main: Node
var _t := 0.0
var _font: Font
var _fett: Font
var _herz := []              # aufsteigende Herzen: [Ort, Alter]


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_font = preload("res://assets/fonts/ChakraPetch-Regular.ttf")
	_fett = preload("res://assets/fonts/ChakraPetch-SemiBold.ttf")


func herzen(p: Vector2, n := 5) -> void:
	for i in n:
		_herz.append([Vector3(p.x + randf_range(-0.3, 0.3), main.view.gy(p.x, p.y) + randf_range(0.5, 0.9), p.y + randf_range(-0.3, 0.3)), -i * 0.09])


func _process(delta: float) -> void:
	if main == null or main.world == null:
		return
	_t += delta
	visible = not (main.ui.blocks_input() or main.paused or main.outro)
	for h in _herz.duplicate():
		h[1] += delta
		if h[1] > 1.3:
			_herz.erase(h)
	if visible:
		queue_redraw()


func _ort(p: Vector3) -> Variant:
	if main.view.behind(p):
		return null
	var s: Vector2 = main.view.unproject(p)
	return s if Rect2(Vector2.ZERO, size).grow(60.0).has_point(s) else null


func _draw() -> void:
	var fs := clampf(size.y / 860.0, 0.95, 1.9)
	var me: Vector2 = main.player_vis() / T
	var wer: String = Net.wer()
	var ziel: Variant = main.tier_nah()
	for a in main.world.tiere.liste:
		var kn: Dictionary = main.view.tt.knoten.get(int(a["id"]), {})
		if kn.is_empty():
			continue
		var d: Dictionary = Tiere.ARTEN[a["art"]]
		var nd := me.distance_to(a["pos"])
		if nd > (26.0 if a.has("p") else 9.0) or d.get("segelt", false) or d.get("schwarm", false):
			continue
		var s: Variant = _ort(kn["vis"] + Vector3(0, float(d["h"]) + 0.28, 0))
		if s == null:
			continue
		if a.has("p"):
			_partner(s, a, wer, fs, a == ziel, nd)
		else:
			_wild(s, a, d, wer, fs, a == ziel, nd)
	for h in _herz:
		if h[1] < 0.0:
			continue
		var s: Variant = _ort(h[0] + Vector3(sin(h[1] * 5.0 + h[0].x) * 0.06, h[1] * 0.75, 0))
		if s != null:
			_herzchen(s, 7.0 * fs * (1.0 + h[1] * 0.3), Color(1.0, 0.36, 0.45, clampf(1.6 - h[1] * 1.3, 0.0, 1.0)))


func _herzchen(p: Vector2, r: float, c: Color) -> void:
	draw_circle(p + Vector2(-r * 0.5, -r * 0.3), r * 0.56, c)
	draw_circle(p + Vector2(r * 0.5, -r * 0.3), r * 0.56, c)
	draw_colored_polygon(PackedVector2Array([p + Vector2(-r * 0.98, -0.02 * r), p + Vector2(r * 0.98, -0.02 * r), p + Vector2(0, r * 1.05)]), c)


func _schrift(p: Vector2, t: String, gr: float, c: Color, f: Font) -> void:
	var n := int(gr)
	var b := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, n).x
	var o := p - Vector2(b * 0.5, 0)
	draw_string_outline(f, o, t, HORIZONTAL_ALIGNMENT_LEFT, -1, n, 5, Color(0, 0.01, 0.02, 0.85 * c.a))
	draw_string(f, o, t, HORIZONTAL_ALIGNMENT_LEFT, -1, n, c)


func _partner(s: Vector2, a: Dictionary, wer: String, fs: float, nah: bool, nd: float) -> void:
	var p: Dictionary = a["p"]
	var mein: bool = a["wer"] == wer
	var blass := 1.0 if mein else 0.75
	_schrift(s, str(p["name"]), 15.0 * fs, Color(GRUEN if mein else Color(0.8, 0.88, 1.0), blass), _fett)
	var k := clampf(float(a["hp"]) / float(a["max"]), 0.0, 1.0)
	if k < 0.99 or a["tun"] == "aus":
		var b := 52.0 * fs
		draw_rect(Rect2(s + Vector2(-b * 0.5 - 1, 5 * fs - 1), Vector2(b + 2, 5 * fs + 2)), Color(0, 0, 0, 0.7))
		draw_rect(Rect2(s + Vector2(-b * 0.5, 5 * fs), Vector2(b * k, 5 * fs)), Color(1.0, 0.35, 0.25).lerp(Color(0.45, 0.9, 0.45), k))
	if mein and nah and nd < Tiere.reichweite(a["art"]):
		var f := Tiere.futter(a["art"], a["bio"])
		var n: int = main.world.inv_count(f)
		if a["tun"] == "aus" or k < 0.6:
			_schrift(s + Vector2(0, -20 * fs), "[H] %s geben" % Data.item_name(f) if n > 0 else "braucht Ruhe oder %s" % Data.item_name(f), 14.0 * fs, GOLD, _font)


func _wild(s: Vector2, a: Dictionary, d: Dictionary, wer: String, fs: float, nah: bool, nd: float) -> void:
	var zu := float(a["zu"].get(wer, 0.0))
	if not nah and zu < 5.0:
		return
	var blass := clampf((9.0 - nd) / 2.5, 0.0, 1.0)
	var r := 15.0 * fs
	var c := s + Vector2(0, -r)
	draw_circle(c, r + 3.0 * fs, Color(DUNKEL, DUNKEL.a * blass))
	draw_arc(c, r, 0, TAU, 40, Color(1, 1, 1, 0.16 * blass), 3.0 * fs, true)
	if zu > 0.5:
		draw_arc(c, r, -PI * 0.5, -PI * 0.5 + TAU * zu / Tiere.VOLL, 40, Color(GRUEN if zu >= Tiere.VOLL else GOLD, blass), 3.4 * fs, true)
	var f := Tiere.futter(a["art"], a["bio"])
	if zu >= Tiere.VOLL or f == "":
		_herzchen(c, 8.0 * fs, Color(1.0, 0.40, 0.48, blass))
	else:
		var ic: Texture2D = Gfx.icon(f)
		if ic != null:
			draw_texture_rect(ic, Rect2(c - Vector2.ONE * r * 0.74, Vector2.ONE * r * 1.48), false, Color(1, 1, 1, blass))
	if not nah:
		return
	var y := c + Vector2(0, -r - 9.0 * fs)
	var n: int = main.world.inv_count(f) if f != "" else 0
	var txt := ""
	if zu >= Tiere.VOLL:
		txt = "[H] zum Partner machen" if d.get("partner", false) else "vertraut dir"
	elif nd > Tiere.reichweite(a["art"]) + 0.1:
		txt = "[Strg] halten und langsam näher gehen" if (main.player_speed() > 2.8 and zu < 45.0) or (zu < 15.0 and nd > 6.0) else "bleib kurz stehen, es kommt zu dir"
	elif n > 0:
		txt = "[H] %s geben (%d)" % [Data.item_name(f), n]
	else:
		txt = "[H] streicheln  ·  mag %s" % Data.item_name(f)
	_schrift(y, Eingabe.text(txt), 14.0 * fs, Color(0.93, 0.95, 0.98, blass), _font)
	_schrift(y + Vector2(0, -18.0 * fs), str(d["name"]), 17.0 * fs, Color(GOLD, blass), _fett)

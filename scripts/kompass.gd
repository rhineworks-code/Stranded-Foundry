extends Control
## Kompassband oben in der Mitte: Himmelsrichtungen, Gradzahlen in Zehnerschritten und die Richtung zur AURORA,
## zu den eigenen und gemeinsamen Markern und zu den Mitspielern, jeweils mit Entfernung.
## Vorne ist, wohin die Kamera schaut (in der Ansicht von oben: der obere Bildrand). 0° = Norden, im Uhrzeigersinn.

const Markers := preload("res://scripts/markers.gd")
const MarkerHud := preload("res://scripts/marker_hud.gd")
const T := 32.0
const SICHT := 65.0                 # so viele Grad liegen links und rechts der Mitte
const HELL := Color(0.90, 0.95, 0.97)
const GOLD := Color(1.0, 0.76, 0.30)
const AURORA := Color(1.0, 0.86, 0.56)
const RAND := Color(0.0, 0.02, 0.04, 0.80)
const RICHTUNG := {0: "N", 45: "NO", 90: "O", 135: "SO", 180: "S", 225: "SW", 270: "W", 315: "NW"}

var main: Node
var _zahl: Font
var _gross: Font
var _grad := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_zahl = load("res://assets/fonts/ChakraPetch-SemiBold.ttf")
	_gross = load("res://assets/fonts/Michroma-Regular.ttf")


## Blickrichtung in Grad (0 = Norden, 90 = Osten)
static func grad_von(yaw: float) -> float:
	return fposmod(-rad_to_deg(yaw), 360.0)


## Richtung von a nach b in Grad
static func peilung(a: Vector2, b: Vector2) -> float:
	var d := b - a
	return fposmod(rad_to_deg(atan2(d.x, -d.y)), 360.0)


func _process(_delta: float) -> void:
	if main == null or main.world == null:
		return
	visible = Settings.show_compass and not (main.ui.blocks_input() or main.paused or main.outro)
	if visible:
		_grad = grad_von(main.view.yaw)
		queue_redraw()


## Ziele: [Richtung, Entfernung, Art, Farbe, Name, Daten, wichtig]
func ziele() -> Array:
	var me: Vector2 = main.player_vis() / T
	var out := []
	if main.ship != null:
		var s: Vector2 = main.ship.center_px() / T
		out.append([peilung(me, s), me.distance_to(s), "aurora", AURORA, Data.schiff, null, true])
	for e in main.all_markers():
		var m: Dictionary = e[0]
		var p := Vector2(m["x"] + 0.5, m["y"] + 0.5)
		out.append([peilung(me, p), me.distance_to(p), "marker", Markers.color(m), str(m["name"]), m, main.track == [e[1], int(m["id"])]])
	if Net.is_multi():
		for id in Net.players:
			if id != Net.my_id():
				var pl: Dictionary = Net.players[id]
				var p: Vector2 = pl["pos"] / T
				out.append([peilung(me, p), me.distance_to(p), "spieler", (pl["color"] as Color).lightened(0.15), str(pl["name"]), null, false])
	return out


## halbe Breite: so breit wie möglich, ohne die Tafeln links und rechts zu berühren
func _halb(fs: float) -> float:
	var links := 0.0
	for t in [main.ui.strom_tafel, main.ui.tier_win.tafel if main.ui.tier_win != null else null]:
		if t != null and t.visible:
			links = maxf(links, t.position.x + t.size.x)
	var rechts: float = main.ui.minimap_panel.position.x if main.ui.minimap_panel != null and main.ui.minimap_panel.visible else size.x
	return clampf(minf(size.x * 0.5 - links, rechts - size.x * 0.5) - 34.0 * fs, 170.0 * fs, 400.0 * fs)


func _draw() -> void:
	var fs := clampf(size.y / 900.0, 0.8, 1.5)
	var hb := _halb(fs)
	var mx := size.x * 0.5
	var y := 47.0 * fs                     # Grundlinie
	var px := hb / SICHT                   # Pixel je Grad
	# weicher dunkler Grund, damit alles auch vor hellem Himmel lesbar bleibt
	for s: float in [-1.0, 1.0]:
		var d := Color(0, 0.02, 0.04, 0.46)
		var n := Color(d, 0.0)
		draw_polygon(PackedVector2Array([Vector2(mx, 0), Vector2(mx + s * hb * 1.12, 0), Vector2(mx + s * hb * 1.12, y + 44 * fs), Vector2(mx, y + 44 * fs)]), PackedColorArray([d, n, n, n]))
	# Rahmenlinien: laufen an den Enden schräg nach oben aus
	for s: float in [-1.0, 1.0]:
		var e: float = mx + s * hb
		var l := PackedVector2Array([Vector2(e, y), Vector2(e + s * 13 * fs, y - 3 * fs), Vector2(e + s * 34 * fs, y - 21 * fs), Vector2(e + s * 72 * fs, y - 24 * fs)])
		draw_polyline_colors(l, PackedColorArray([Color(HELL, 0.75), Color(HELL, 0.55), Color(HELL, 0.35), Color(HELL, 0.0)]), 1.4 * fs, true)
		draw_circle(Vector2(e, y), 2.6 * fs, HELL, true, -1.0, true)
	# Punkte je 2 Grad, Striche und Zahlen je 10 Grad
	var a0 := int(ceil((_grad - SICHT) / 2.0)) * 2
	var g := a0
	while g <= _grad + SICHT:
		var d := g - _grad
		var x := mx + d * px
		var blass := 1.0 - smoothstep(0.80, 1.0, absf(d) / SICHT)
		var w := posmod(g, 360)
		if g % 10 == 0:
			draw_line(Vector2(x, y - 7 * fs), Vector2(x, y + 1 * fs), Color(HELL, 0.85 * blass), 1.6 * fs, true)
			if not RICHTUNG.has(w):
				_text(Vector2(x, y - 12 * fs), "%d°" % w, _zahl, 13.0 * fs, Color(HELL, 0.80 * blass))
		else:
			draw_circle(Vector2(x, y), 1.1 * fs, Color(HELL, 0.55 * blass), true, -1.0, true)
		g += 2
	for w in RICHTUNG:
		var d := wrapf(float(w) - _grad, -180.0, 180.0)
		if absf(d) > SICHT:
			continue
		var x := mx + d * px
		var blass := 1.0 - smoothstep(0.80, 1.0, absf(d) / SICHT)
		var haupt: bool = w % 90 == 0
		draw_line(Vector2(x, y - (9.0 if haupt else 6.0) * fs), Vector2(x, y + 2 * fs), Color(GOLD if w == 0 else HELL, blass), (2.4 if haupt else 1.6) * fs, true)
		if haupt:
			_text(Vector2(x, y - 13 * fs), RICHTUNG[w], _gross, 19.0 * fs, Color(GOLD if w == 0 else HELL, blass))
		else:
			_text(Vector2(x, y - 26 * fs), RICHTUNG[w], _gross, 11.0 * fs, Color(HELL, 0.95 * blass))
	_mitte(mx, y, fs)
	_ziele_zeichnen(mx, y, hb, px, fs)


## Zeiger und genaue Gradzahl in der Mitte
func _mitte(mx: float, y: float, fs: float) -> void:
	draw_colored_polygon(PackedVector2Array([Vector2(mx - 6 * fs, y + 9 * fs), Vector2(mx + 6 * fs, y + 9 * fs), Vector2(mx, y + 1.5 * fs)]), GOLD)
	draw_line(Vector2(mx, y + 2 * fs), Vector2(mx, y - 9 * fs), GOLD, 2.0 * fs, true)
	var s := "%d°" % (int(roundf(_grad)) % 360)
	var b := 46.0 * fs
	var r := Rect2(mx - b * 0.5, 1.0 * fs, b, 15.0 * fs)
	draw_rect(r, Color(0, 0.02, 0.04, 0.62))
	draw_line(r.position + Vector2(0, r.size.y), r.end, Color(GOLD, 0.8), 1.2 * fs)
	_text(Vector2(mx, 13.0 * fs), s, _zahl, 13.0 * fs, GOLD)


func _ziele_zeichnen(mx: float, y: float, hb: float, px: float, fs: float) -> void:
	var l := ziele()
	for z in l:
		z.append(wrapf(z[0] - _grad, -180.0, 180.0))
	# Fernes zuerst, Wichtiges zuletzt: es liegt obenauf und bekommt zuerst seinen Text
	l.sort_custom(func(a, b): return a[1] > b[1] if a[6] == b[6] else (not a[6] and b[6]))
	var belegt := []
	var yi := y + 21.0 * fs
	for i in range(l.size() - 1, -1, -1):
		var z: Array = l[i]
		var d: float = z[7]
		var am_rand := absf(d) > SICHT - 1.0
		if am_rand and not z[6]:
			z.append(false)
			continue
		var x := mx + clampf(d, -SICHT, SICHT) * px
		z.append(true)
		z.append(x)
		# Entfernung nur, wenn sie keinem anderen Ziel in den Weg kommt; der Name erscheint nahe der Mitte
		var t := MarkerHud._dist(z[1])
		if absf(d) < 9.0 and z[2] != "aurora" or z[6] and absf(d) < 14.0:
			t = "%s  %s" % [z[4].left(18), t]
		var b := _zahl.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, int(12 * fs)).x * 0.5 + 4.0 * fs
		var frei := true
		for q in belegt:
			if absf(q[0] - x) < q[1] + b:
				frei = false
		if frei:
			belegt.append([x, b])
			_text(Vector2(x, yi + 21.0 * fs), t, _zahl, 12.0 * fs, Color(z[3].lightened(0.2), 0.95))
	for z in l:
		if not z[8]:
			continue
		var d: float = z[7]
		var am_rand := absf(d) > SICHT - 1.0
		var p := Vector2(z[9], yi)
		var c: Color = z[3]
		var r := (8.5 if z[6] else 7.5) * fs
		if am_rand:
			# außerhalb des Bands: Pfeil in die kürzere Richtung
			var s := signf(d)
			draw_colored_polygon(PackedVector2Array([p + Vector2(s * (r + 9 * fs), 0), p + Vector2(s * (r + 3 * fs), -5 * fs), p + Vector2(s * (r + 3 * fs), 5 * fs)]), c)
		draw_circle(p, r + 1.6 * fs, RAND, true, -1.0, true)
		draw_arc(p, r + 0.4 * fs, 0, TAU, 28, c, 1.5 * fs, true)
		match z[2]:
			"aurora": _faehre(p, r * 0.80, c)
			"marker": Markers.draw_icon(self, p, int(z[5]["icon"]), r * 0.62, c)
			_:
				draw_circle(p + Vector2(0, -r * 0.24), r * 0.30, c, true, -1.0, true)
				draw_arc(p + Vector2(0, r * 0.58), r * 0.42, PI, TAU, 12, c, r * 0.30, true)


## die AURORA von oben
func _faehre(p: Vector2, r: float, c: Color) -> void:
	draw_colored_polygon(PackedVector2Array([p + Vector2(0, -1.0) * r, p + Vector2(0.24, -0.45) * r, p + Vector2(0.28, 0.10) * r, p + Vector2(0.95, 0.72) * r, p + Vector2(0.30, 0.74) * r,
		p + Vector2(0.22, 0.95) * r, p + Vector2(-0.22, 0.95) * r, p + Vector2(-0.30, 0.74) * r, p + Vector2(-0.95, 0.72) * r, p + Vector2(-0.28, 0.10) * r, p + Vector2(-0.24, -0.45) * r]), c)


func _text(p: Vector2, s: String, f: Font, gr: float, c: Color) -> void:
	var n := int(roundf(gr))
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, n).x
	var q := p - Vector2(w * 0.5, 0)
	draw_string_outline(f, q, s, HORIZONTAL_ALIGNMENT_LEFT, -1, n, 4, Color(RAND, RAND.a * c.a))
	draw_string(f, q, s, HORIZONTAL_ALIGNMENT_LEFT, -1, n, c)

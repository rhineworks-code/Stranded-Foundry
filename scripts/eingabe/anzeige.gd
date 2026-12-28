extends CanvasLayer
## Alles, was nur mit dem Controller zu sehen ist: Rahmen um das gewählte Element, Zielpunkt, Ringmenü und Knopfhilfen.

const GOLD := Color(1.0, 0.70, 0.24)
const FARBE := {0xF0000: Color(0.45, 0.85, 0.36), 0xF0001: Color(0.95, 0.36, 0.30), 0xF0002: Color(0.36, 0.62, 1.0), 0xF0003: Color(1.0, 0.80, 0.22),
	0xF0015: Color(0.55, 0.70, 1.0), 0xF0016: Color(1.0, 0.45, 0.42), 0xF0017: Color(1.0, 0.60, 0.88), 0xF0018: Color(0.40, 0.90, 0.72)}

var e
var schrift: Font
var fett: Font
var pad: Font
var aus := false                   # Fotomodus: nichts einblenden
var _m: Control
var _r := Rect2()                  # sanft nachgeführter Rahmen
var _t := 0.0
var _hin := 0.0                    # Einblendung der Knopfhilfen
var _zeilen := []


func _ready() -> void:
	layer = 118
	pad = load("res://assets/fonts/pad.ttf")
	schrift = _mit(load("res://assets/fonts/ChakraPetch-Regular.ttf"))
	fett = _mit(load("res://assets/fonts/ChakraPetch-SemiBold.ttf"))
	_m = Control.new()
	_m.set_anchors_preset(Control.PRESET_FULL_RECT)
	_m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_m.draw.connect(_male)
	add_child(_m)
	visible = false


func _mit(f: Font) -> Font:
	var v := FontVariation.new()
	v.base_font = f
	v.fallbacks = [pad]
	return v


func _process(dt: float) -> void:
	visible = e.pad and not aus
	if not visible:
		return
	_t += dt
	var f = e.fokus
	if f.ziel != null and is_instance_valid(f.ziel) and not e.in_welt():
		_r = f.rahmen if _r.size.x < 1.0 or f.rahmen.get_center().distance_to(_r.get_center()) > 900.0 else Rect2(_r.position.lerp(f.rahmen.position, 1.0 - exp(-dt * 30.0)), _r.size.lerp(f.rahmen.size, 1.0 - exp(-dt * 30.0)))
	else:
		_r = Rect2()
	_m.queue_redraw()


func kasten(bg: Color, rand: Color, rund: int, dick := 1) -> StyleBoxFlat:
	var k := [bg, rand, rund, dick]
	if _kaesten.has(k):
		return _kaesten[k]
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = rand
	s.set_border_width_all(dick)
	s.set_corner_radius_all(rund)
	s.anti_aliasing = true
	_kaesten[k] = s
	return s

var _kaesten := {}


func _male() -> void:
	if e.tastatur.offen or Lade.aktiv:
		return
	var vs := _m.size
	if e.in_welt():
		_welt(vs)
	else:
		if _r.size.x > 1.0:
			var p := 0.5 + 0.5 * sin(_t * 5.0)
			var q := _r.grow(4.0)
			for i in 3:
				_m.draw_style_box(kasten(Color(0, 0, 0, 0), Color(1.0, 0.62, 0.16, 0.16 - i * 0.045), 8 + i * 2, 3), q.grow(2.0 + i * 2.5))
			_m.draw_style_box(kasten(Color(1.0, 0.75, 0.3, 0.05), Color(1.0, 0.76 + 0.02 * roundf(p * 5.0), 0.34 + 0.05 * roundf(p * 5.0)), 6, 2), q)
		if e.fokus.karte and e.fokus.zeiger.x >= 0.0:
			_kreuz(e.fokus.zeiger, Color(1, 0.95, 0.85))
	if e.hinweise:
		_hilfen(vs)


func _kreuz(p: Vector2, c: Color) -> void:
	for s in [[Color(0, 0, 0, 0.6), 4.0], [c, 2.0]]:
		_m.draw_arc(p, 13.0, 0, TAU, 40, s[0], s[1], true)
		for w in 4:
			var d := Vector2.from_angle(w * PI * 0.5)
			_m.draw_line(p + d * 9.0, p + d * 19.0, s[0], s[1], true)
	_m.draw_circle(p, 2.2, c, true, -1.0, true)


func _welt(_vs: Vector2) -> void:
	var s = e.spiel
	if s.ring != "":
		_ring(s)
		return
	var m = s.main
	if m.view.fp or e.ziel.x < 0.0:
		return
	var p: Vector2 = e.ziel
	var baut: bool = m.selected != "" or m.bau.an()
	var waffe: bool = m.weapon != "" and not baut
	# sichtbar, solange gezielt wird; danach nur noch zart
	var a := 1.0 if s.frisch < 1.2 or baut or waffe else clampf(1.0 - (s.frisch - 1.2) * 2.0, 0.35, 1.0)
	var c := Color(1.0, 0.45, 0.32, a) if waffe else Color(1.0, 0.86, 0.55, a)
	for q in [[Color(0, 0, 0, 0.5 * a), 3.5], [c, 1.8]]:
		if waffe:
			_m.draw_arc(p, 15.0, 0, TAU, 40, q[0], q[1], true)
		for w in 4:
			var d := Vector2.from_angle(w * PI * 0.5 + (0.0 if waffe else PI * 0.25))
			if waffe:
				_m.draw_line(p + d * 11.0, p + d * 21.0, q[0], q[1], true)
			else:
				var o := p + d * 17.0
				_m.draw_line(o, o - Vector2(signf(d.x), 0) * 7.0, q[0], q[1], true)
				_m.draw_line(o, o - Vector2(0, signf(d.y)) * 7.0, q[0], q[1], true)
	_m.draw_circle(p, 2.0, c, true, -1.0, true)


# ---------------------------------------------------------------- Ringmenü
func _ring(s) -> void:
	var c := _m.size * 0.5
	var n: int = s.ring_liste.size()
	if n == 0:
		return
	var auf := 1.0 - pow(1.0 - clampf(s.ring_t / 0.14, 0.0, 1.0), 3.0)
	var ra := lerpf(190.0, 250.0, auf)
	var ri := ra - 118.0
	_m.draw_rect(Rect2(Vector2.ZERO, _m.size), Color(0.02, 0.02, 0.03, 0.42 * auf))
	for i in n:
		var w0 := (i - 0.5) / n * TAU - PI * 0.5 + 0.014
		var w1 := (i + 0.5) / n * TAU - PI * 0.5 - 0.014
		var an: bool = i == s.ring_n
		var r1 := ra + (12.0 if an else 0.0)
		var pts := PackedVector2Array()
		for k in 11:
			pts.append(c + Vector2.from_angle(lerpf(w0, w1, k / 10.0)) * r1)
		for k in 11:
			pts.append(c + Vector2.from_angle(lerpf(w1, w0, k / 10.0)) * ri)
		_m.draw_colored_polygon(pts, Color(1.0, 0.70, 0.24, 0.94 * auf) if an else Color(0.13, 0.127, 0.12, 0.90 * auf))
		pts.append(pts[0])
		_m.draw_polyline(pts, Color(1.0, 0.88, 0.62, auf) if an else Color(0.42, 0.40, 0.36, 0.9 * auf), 1.5, true)
		var z: Dictionary = s.ring_liste[i]
		var p := c + Vector2.from_angle((w0 + w1) * 0.5) * (ri + r1) * 0.5
		var f := Color(0.12, 0.08, 0.02, auf) if an else Color(1.0, 0.92, 0.78, auf)
		if z.has("zeichen"):
			_bildchen(z["zeichen"], p, f)
		elif z["bild"] != null:
			var g := 56.0
			_m.draw_texture_rect(z["bild"], Rect2(p - Vector2(g, g) * 0.5, Vector2(g, g)), false, Color(1, 1, 1, auf if int(z["zahl"]) != 0 else 0.4 * auf))
			if int(z["zahl"]) >= 0:
				_text(p + Vector2(0, 38), str(z["zahl"]), 14, f, fett)
		else:
			_m.draw_arc(p, 13, 0, TAU, 32, f * Color(1, 1, 1, 0.6), 2.0, true)
	_m.draw_circle(c, ri - 10.0, Color(0.08, 0.078, 0.075, 0.92 * auf), true, -1.0, true)
	_m.draw_arc(c, ri - 10.0, 0, TAU, 64, Color(1.0, 0.70, 0.24, 0.5 * auf), 2.0, true)
	if s.ring_n >= 0:
		var d := Vector2.from_angle(float(s.ring_n) / n * TAU - PI * 0.5)
		_m.draw_colored_polygon(PackedVector2Array([c + d * (ri - 13.0), c + d.rotated(0.11) * (ri - 28.0), c + d.rotated(-0.11) * (ri - 28.0)]), GOLD)
		var t: String = s.ring_liste[s.ring_n]["text"]
		var zl := _umbruch(t, 170.0, 21)
		for i in zl.size():
			_text(c + Vector2(0, 7 + (i - (zl.size() - 1) * 0.5) * 25.0), zl[i], 21, Color(1, 0.95, 0.86, auf), fett)
	else:
		_text(c + Vector2(0, 6), "Stick zur Seite", 16, Color(0.8, 0.77, 0.7, auf), schrift)


func _umbruch(t: String, breit: float, gr: int) -> Array:
	var o := [""]
	for w in t.split(" "):
		var v: String = (o[-1] + " " + w).strip_edges()
		if fett.get_string_size(v, HORIZONTAL_ALIGNMENT_LEFT, -1, gr).x > breit and o[-1] != "":
			o.append(w)
		else:
			o[-1] = v
	return o


func _text(p: Vector2, t: String, gr: int, c: Color, f: Font) -> void:
	var s := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, gr)
	_m.draw_string(f, p - Vector2(s.x * 0.5, 0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, gr, c)


## Sinnbilder im Ringmenü, einheitlich als Linienzeichnung
func _bildchen(was: String, p: Vector2, c: Color) -> void:
	var L := func(a: Array, zu := false):
		var q := PackedVector2Array()
		for v in a:
			q.append(p + v)
		if zu:
			q.append(q[0])
		_m.draw_polyline(q, c, 3.0, true)
	match was:
		"lab":
			L.call([Vector2(-6, -20), Vector2(-6, -6), Vector2(-18, 17), Vector2(-14, 21), Vector2(14, 21), Vector2(18, 17), Vector2(6, -6), Vector2(6, -20)])
			L.call([Vector2(-10, -20), Vector2(10, -20)])
			_m.draw_colored_polygon(PackedVector2Array([p + Vector2(-10, 7), p + Vector2(10, 7), p + Vector2(14, 17), p + Vector2(-14, 17)]), c)
		"bau":
			L.call([Vector2(-21, 20), Vector2(-21, -4), Vector2(0, -20), Vector2(21, -4), Vector2(21, 20)], true)
			L.call([Vector2(-9, 20), Vector2(-9, 3), Vector2(9, 3), Vector2(9, 20)])
		"plan":
			L.call([Vector2(-20, -18), Vector2(20, -18), Vector2(20, 18), Vector2(-20, 18)], true)
			L.call([Vector2(-20, -4), Vector2(2, -4), Vector2(2, 18)])
			L.call([Vector2(2, -4), Vector2(2, -9)])
			L.call([Vector2(10, 4), Vector2(20, 4)])
		"fern":
			L.call([Vector2(-20, 6), Vector2(-20, -10), Vector2(6, -10), Vector2(19, 2), Vector2(19, 6)], true)
			L.call([Vector2(-22, 13), Vector2(22, 13)])
			L.call([Vector2(-4, -10), Vector2(-4, 6)])
			L.call([Vector2(-14, 13), Vector2(-14, 20)])
			L.call([Vector2(14, 13), Vector2(14, 20)])
		"pokal":
			L.call([Vector2(-12, -18), Vector2(12, -18), Vector2(10, 0), Vector2(0, 8), Vector2(-10, 0)], true)
			L.call([Vector2(-12, -14), Vector2(-20, -12), Vector2(-17, -2), Vector2(-9, 0)])
			L.call([Vector2(12, -14), Vector2(20, -12), Vector2(17, -2), Vector2(9, 0)])
			L.call([Vector2(0, 8), Vector2(0, 16)])
			L.call([Vector2(-9, 18), Vector2(9, 18)])
		"log":
			L.call([Vector2(-15, -20), Vector2(9, -20), Vector2(16, -13), Vector2(16, 20), Vector2(-15, 20)], true)
			for y in [-8.0, 1.0, 10.0]:
				L.call([Vector2(-8, y), Vector2(9 if y < 9.0 else 2, y)])
		"foto":
			L.call([Vector2(-21, -10), Vector2(-9, -10), Vector2(-5, -17), Vector2(7, -17), Vector2(11, -10), Vector2(21, -10), Vector2(21, 15), Vector2(-21, 15)], true)
			L.call([Vector2(-7, 2), Vector2(-4, -5), Vector2(4, -5), Vector2(8, 2), Vector2(4, 9), Vector2(-4, 9)], true)
		"buch":
			L.call([Vector2(0, -13), Vector2(-20, -18), Vector2(-20, 13), Vector2(0, 18), Vector2(20, 13), Vector2(20, -18)], true)
			L.call([Vector2(0, -13), Vector2(0, 18)])
			L.call([Vector2(-14, -7), Vector2(-6, -5)])
			L.call([Vector2(6, -5), Vector2(14, -7)])
		"pistol":
			L.call([Vector2(-20, -12), Vector2(20, -12), Vector2(20, -2), Vector2(-2, -2), Vector2(-8, 18), Vector2(-19, 18), Vector2(-14, -2), Vector2(-20, -2)], true)
			L.call([Vector2(-4, 6), Vector2(5, 6), Vector2(6, -2)])
		"rover":
			L.call([Vector2(-22, 6), Vector2(-22, -4), Vector2(-8, -6), Vector2(-1, -16), Vector2(14, -16), Vector2(18, -5), Vector2(22, -2), Vector2(22, 6)], true)
			for x in [-12.0, 12.0]:
				_m.draw_circle(p + Vector2(x, 10), 7.5, c, true, -1.0, true)
		"tier":
			_m.draw_circle(p + Vector2(0, 9), 10.5, c, true, -1.0, true)
			for v in [Vector2(-15, -2), Vector2(-6, -13), Vector2(6, -13), Vector2(15, -2)]:
				_m.draw_circle(p + v, 5.2, c, true, -1.0, true)
		"sonar":
			for r in [8.0, 15.0, 22.0]:
				_m.draw_arc(p + Vector2(-10, 12), r + 6.0, -PI * 0.5, 0, 20, c, 3.0, true)
			_m.draw_circle(p + Vector2(-10, 12), 5.0, c, true, -1.0, true)
		"marker":
			_m.draw_arc(p + Vector2(0, -6), 13.0, PI * 0.85, PI * 2.15, 24, c, 3.0, true)
			L.call([Vector2(-11.6, 0), Vector2(0, 21), Vector2(11.6, 0)])
			_m.draw_circle(p + Vector2(0, -6), 4.5, c, true, -1.0, true)
		"ping":
			_m.draw_arc(p, 9.0, 0, TAU, 28, c, 3.0, true)
			_m.draw_arc(p, 19.0, 0, TAU, 40, c * Color(1, 1, 1, 0.6), 2.5, true)
			_m.draw_circle(p, 3.5, c, true, -1.0, true)
		"chat":
			L.call([Vector2(-20, -15), Vector2(20, -15), Vector2(20, 9), Vector2(-2, 9), Vector2(-11, 19), Vector2(-11, 9), Vector2(-20, 9)], true)
			for x in [-9.0, 0.0, 9.0]:
				_m.draw_circle(p + Vector2(x, -3), 2.6, c, true, -1.0, true)
		"dach":
			L.call([Vector2(-23, -1), Vector2(0, -19), Vector2(23, -1)])
			for x in [-15.0, -3.0, 9.0]:
				L.call([Vector2(x, 14), Vector2(x + 6, 14)])
			L.call([Vector2(-16, 1), Vector2(-16, 7)])
			L.call([Vector2(16, 1), Vector2(16, 7)])
		"statistik":
			for b in [[-15.0, 14.0], [-4.0, 26.0], [7.0, 20.0], [18.0, 36.0]]:
				_m.draw_rect(Rect2(p + Vector2(b[0] - 5.0, 19.0 - b[1]), Vector2(8, b[1])), c)
		"stoerung":
			L.call([Vector2(0, -20), Vector2(22, 18), Vector2(-22, 18)], true)
			L.call([Vector2(0, -7), Vector2(0, 5)])
			_m.draw_circle(p + Vector2(0, 11.5), 2.4, c, true, -1.0, true)
		"aufgaben":
			for i in 3:
				var y := -13.0 + i * 13.0
				L.call([Vector2(-20, y), Vector2(-16, y + 4), Vector2(-9, y - 5)])
				L.call([Vector2(-2, y), Vector2(20, y)])
		"hilfe":
			_m.draw_arc(p + Vector2(0, -8), 10.0, PI, PI * 2.4, 22, c, 3.6, true)
			L.call([Vector2(3.4, 1.4), Vector2(0, 5), Vector2(0, 10)])
			_m.draw_circle(p + Vector2(0, 18), 2.8, c, true, -1.0, true)


# ---------------------------------------------------------------- Knopfhilfen
func _hilfen(vs: Vector2) -> void:
	var l: Array = []
	var im: bool = e.in_welt()
	if im:
		l = e.spiel.hilfen()
	elif e.spiel == null or not e.spiel.main.outro:
		l = e.fokus.hilfen()
	if l.is_empty():
		return
	var y := vs.y - 106.0                # über der Schnellleiste
	if not im:
		# in Fenstern: unter das Fenster, reicht es bis unten, an den Bildrand
		var u: float = e.fokus.unterkante()
		y = vs.y - 9.0 if e.spiel == null or e.spiel.main.paused or e.fokus.karte or u > vs.y - 140.0 else vs.y - 106.0
	zeile(_m, Vector2(vs.x * 0.5, y), l, 15, true)


## eine Reihe Knopfhilfen, mittig um p
func zeile(ziel: Control, p: Vector2, l: Array, gr: int, grund := false) -> void:
	var breit := 0.0
	var teile := []
	for h in l:
		var a := fett.get_string_size(h[0], HORIZONTAL_ALIGNMENT_LEFT, -1, gr + 5).x
		var b := schrift.get_string_size(h[1], HORIZONTAL_ALIGNMENT_LEFT, -1, gr).x
		teile.append([a, b])
		breit += a + b + 7.0
	breit += 20.0 * (l.size() - 1)
	var x := p.x - breit * 0.5
	if grund:
		ziel.draw_style_box(kasten(Color(0.06, 0.058, 0.055, 0.80), Color(0, 0, 0, 0), 13), Rect2(x - 15, p.y - gr - 6, breit + 30, gr + 15))
	for i in l.size():
		var z: String = l[i][0]
		var c: Color = FARBE.get(z.unicode_at(0), Color(0.93, 0.91, 0.87))
		ziel.draw_string(fett, Vector2(x, p.y + 1.5), z, HORIZONTAL_ALIGNMENT_LEFT, -1, gr + 5, c)
		x += teile[i][0] + 7.0
		ziel.draw_string(schrift, Vector2(x + 1, p.y + 1), l[i][1], HORIZONTAL_ALIGNMENT_LEFT, -1, gr, Color(0, 0, 0, 0.7))
		ziel.draw_string(schrift, Vector2(x, p.y), l[i][1], HORIZONTAL_ALIGNMENT_LEFT, -1, gr, Color(0.95, 0.93, 0.88))
		x += teile[i][1] + 20.0

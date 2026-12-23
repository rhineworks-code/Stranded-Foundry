extends Control
## Helm-Display im Intro: Hochfahren, Umgebungsscan, Zielmarkierungen auf Metall und Fels.

const Crash := preload("res://scripts/intro/crash.gd")
const CY := Color(0.45, 0.90, 1.0)
const RED := Color(1.0, 0.36, 0.26)
const AMB := Color(1.0, 0.72, 0.30)

var t := 0.0
var cam: Camera3D
var font: Font
var fs := 1.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	font = get_theme_default_font()


func step(time: float, c: Camera3D) -> void:
	t = time
	cam = c
	fs = clampf(minf(size.y / 860.0, size.x / 1500.0), 0.6, 2.6)
	visible = t > Crash.T_HUD - 0.2
	queue_redraw()


func _txt(p: Vector2, s: String, sz: float, col: Color, w := -1.0, al := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	sz *= 1.12
	draw_string_outline(font, p, s, al, w, int(sz * fs), int(4 * fs), Color(0, 0, 0, 0.45 * col.a))
	draw_string(font, p, s, al, w, int(sz * fs), col)


func _bar(p: Vector2, w: float, v: float, col: Color) -> void:
	draw_rect(Rect2(p, Vector2(w, 7 * fs)), Color(col.r, col.g, col.b, 0.18 * col.a))
	draw_rect(Rect2(p, Vector2(w * v, 7 * fs)), col)


func _draw() -> void:
	var u := t - Crash.T_HUD
	if u < 0.0:
		return
	var on := clampf(u * 2.2, 0.0, 1.0)
	if u < 0.9 and fmod(u * 17.0, 2.0) > 1.2:
		on *= 0.35                                  # Flackern beim Hochfahren
	var W := size.x
	var H := size.y
	var bar := maxf(0.0, (H - W / 2.2) * 0.5)
	var top := bar + 34 * fs
	var bot := H - bar - 34 * fs
	var c := Color(CY.r, CY.g, CY.b, 0.75 * on)
	# gewölbter Visierrahmen
	for s in [-1.0, 1.0]:
		var pts := PackedVector2Array()
		for i in 25:
			var k := i / 24.0
			pts.append(Vector2(W * 0.5 + s * W * (0.462 - 0.030 * pow(k * 2.0 - 1.0, 2.0)), lerpf(top + 40 * fs, bot - 40 * fs, k)))
		draw_polyline(pts, Color(c.r, c.g, c.b, 0.30 * on), 1.6 * fs, true)
		for i in range(0, 25, 3):
			draw_line(pts[i], pts[i] + Vector2(-s * (14 if i % 6 == 0 else 7) * fs, 0), c, 1.4 * fs, true)
	# Kompass
	var yaw := cam.global_rotation.y
	for i in range(-9, 10):
		var deg := roundf(-rad_to_deg(yaw) / 10.0) * 10.0 + i * 10.0
		var x := W * 0.5 + (deg + rad_to_deg(yaw)) * 7.0 * fs
		var a := 1.0 - absf(x - W * 0.5) / (W * 0.24)
		if a <= 0.0:
			continue
		var dm := posmod(int(deg), 360)
		draw_line(Vector2(x, top), Vector2(x, top + (10 if dm % 30 == 0 else 5) * fs), Color(c.r, c.g, c.b, c.a * a), 1.4 * fs)
		if dm % 30 == 0:
			var nm: String = {0: "N", 90: "O", 180: "S", 270: "W"}.get(dm, "%03d" % dm)
			_txt(Vector2(x - 20 * fs, top + 27 * fs), nm, 13, Color(c.r, c.g, c.b, c.a * a), 40 * fs, HORIZONTAL_ALIGNMENT_CENTER)
	for r in [Rect2(W * 0.066, top + 18 * fs, 262 * fs, 146 * fs), Rect2(W * 0.645, top + 18 * fs, W * 0.29, 140 * fs)]:
		draw_rect(r, Color(0.02, 0.05, 0.08, 0.38 * on))
		draw_line(r.position, r.position + Vector2(r.size.x, 0), Color(c.r, c.g, c.b, 0.5 * on), 1.4 * fs)
	# linke Spalte
	var lx := W * 0.075
	var ly := top + 40 * fs
	_txt(Vector2(lx, ly), "AURA  ·  HELMMODUS", 17, c)
	_txt(Vector2(lx, ly + 20 * fs), "NOTSTROM  ·  ANZUG VERSIEGELT", 12, Color(AMB.r, AMB.g, AMB.b, 0.8 * on))
	var rows := [["O₂", 0.21, RED], ["ENERGIE", 0.34 - u * 0.004, AMB], ["ANZUG", 0.72, CY]]
	for i in rows.size():
		var y := ly + (50 + i * 27) * fs
		var k := clampf(u * 1.5 - 0.5 - i * 0.25, 0.0, 1.0)
		var rc: Color = rows[i][2]
		rc.a = 0.85 * on
		if rc.r == RED.r and fmod(t, 1.0) > 0.55:
			rc.a *= 0.45
		_txt(Vector2(lx, y), rows[i][0], 13, rc)
		_bar(Vector2(lx + 80 * fs, y - 9 * fs), 130 * fs, float(rows[i][1]) * k, rc)
	# rechte Spalte: Meldungen passend zu AURAs Ansage
	var rx := W * 0.655
	var msgs := [[1.0, "ATMOSPHÄRE      ATEMBAR", CY], [3.2, "STAUB                    ERHÖHT", AMB], [4.6, "FILTER                    AKTIV", CY], [7.0, "TREIBSTOFFZELLEN   ZERSTÖRT", RED], [9.0, "ANTRIEBSKERN       OFFLINE", RED]]
	var i := 0
	for m in msgs:
		if u > m[0]:
			var k := clampf((u - m[0]) * 3.0, 0.0, 1.0)
			var mc: Color = m[2]
			var parts: PackedStringArray = m[1].split("  ", false, 1)
			var y := ly + i * 26 * fs
			_txt(Vector2(rx, y), parts[0].strip_edges(), 14, Color(CY.r, CY.g, CY.b, 0.7 * k * on))
			_txt(Vector2(rx, y), parts[1].strip_edges(), 14, Color(mc.r, mc.g, mc.b, 0.95 * k * on), W * 0.27, HORIZONTAL_ALIGNMENT_RIGHT)
			i += 1
	# Scanlinie über das Bild
	if u > 1.0 and u < 11.0:
		var k := fmod(u - 1.0, 3.2) / 3.2
		var x := lerpf(W * 0.08, W * 0.92, k)
		for q in 26:
			draw_line(Vector2(x - q * 3 * fs, top + 30 * fs), Vector2(x - q * 3 * fs, bot), Color(CY.r, CY.g, CY.b, 0.10 * (1.0 - q / 26.0) * on), 3 * fs)
		draw_line(Vector2(x, top + 30 * fs), Vector2(x, bot), Color(CY.r, CY.g, CY.b, 0.55 * on), 1.5 * fs)
	# Ziele
	if t > Crash.T_ORE - 0.2:
		_target(Crash.ORE + Vector3(-0.3, 0.30, -0.1), 1.05, "EISENERZ", "METALLISCHE SIGNATUR", t - Crash.T_ORE, CY)
	if t > Crash.T_ARM + 1.2:
		_target(Crash.SCRAP + Vector3(0.05, 0.22, 0.1), 0.65, "WRACKTEIL", "VERWERTBAR", t - Crash.T_ARM - 1.2, AMB)


func _target(p: Vector3, r: float, name: String, info: String, age: float, col: Color) -> void:
	if cam.is_position_behind(p):
		return
	var s := cam.unproject_position(p)
	var rr := (cam.unproject_position(p + cam.global_basis.x * r) - s).length()
	var k := clampf(age * 2.5, 0.0, 1.0)
	rr *= lerpf(2.2, 1.0, k)
	var a := k * (1.0 if t < Crash.T_ARM + 1.2 else 0.45 + 0.55 * float(fmod(t, 0.8) < 0.5))
	var c := Color(col.r, col.g, col.b, a)
	for q in 4:
		var d := Vector2(1 if q % 2 == 0 else -1, 1 if q < 2 else -1)
		var e := s + d * rr
		draw_line(e, e - Vector2(d.x * rr * 0.42, 0), c, 2.6 * fs, true)
		draw_line(e, e - Vector2(0, d.y * rr * 0.42), c, 2.6 * fs, true)
	# Raute über dem Ziel
	var h := s - Vector2(0, rr + (22 + 5 * sin(t * 5.0)) * fs)
	var dz := 9 * fs
	draw_colored_polygon(PackedVector2Array([h - Vector2(0, dz), h + Vector2(dz, 0), h + Vector2(0, dz), h - Vector2(dz, 0)]), c)
	var lp := s + Vector2(-rr + 12 * fs, -rr + 24 * fs)
	_txt(lp, name.substr(0, int(age * 22.0)), 18, Color(c.r, c.g, c.b, k))
	_txt(lp + Vector2(0, 20 * fs), info.substr(0, int(age * 26.0)), 12, Color(1, 1, 1, 0.75 * k))
	_txt(lp + Vector2(0, 37 * fs), "%.1f m" % (cam.global_position.distance_to(p) * 1.2), 12, Color(1, 1, 1, 0.6 * k))

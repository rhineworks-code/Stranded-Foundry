extends RefCounted
## 3D-Nachbauten der Vorlagen „Factory 2100“ (Alexanders Konzeptbilder).
## Bildraum: Betrachter schaut von (+X, +Z). Linke Ecke = (−X,+Z), rechte = (+X,−Z),
## hintere = (−X,−Z), vordere = (+X,+Z). 1 Einheit = 1 Kachel.

const M := preload("res://scripts/view3d/mat.gd")
const SF := preload("res://scripts/view3d/scifi.gd")

const CYAN := Color(0.32, 0.86, 1.0)
const ORANGE := Color(1.0, 0.55, 0.15)
const PURPLE := Color(0.62, 0.45, 1.0)
const GREEN := Color(0.4, 1.0, 0.35)
const HULL := Color(0.5, 0.52, 0.57)
const HULL_D := Color(0.29, 0.3, 0.34)
const YEL := Color(0.9, 0.66, 0.18)

static var _c := {}


# ------------------------------------------------------------------ Materialien
static func hull() -> StandardMaterial3D:
	return SF.hull(HULL)


static func dk() -> StandardMaterial3D:
	return SF.hull(HULL_D)


static func steel() -> StandardMaterial3D:
	return M.metal(Color(0.62, 0.64, 0.68), 0.8, 0.32)


static func glow(c: Color, e := 3.0) -> StandardMaterial3D:
	return M.emissive(c, e * 0.3)


static func fluid(c: Color) -> StandardMaterial3D:
	var k := "fl" + c.to_html()
	if not _c.has(k):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(c.r * 0.6, c.g * 0.6, c.b * 0.6, 0.85)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = 0.55
		m.roughness = 0.1
		_c[k] = m
	return _c[k]


static func glass(c := CYAN, a := 0.25) -> StandardMaterial3D:
	var k := "gl" + c.to_html() + str(a)
	if not _c.has(k):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(c.r, c.g, c.b, a)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.05
		m.metallic = 0.3
		m.emission_enabled = true
		m.emission = c * 0.35
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_c[k] = m
	return _c[k]


## halbtransparentes Hologramm mit Display-Grafik
static func holo_mat(c := CYAN) -> StandardMaterial3D:
	var k := "ho" + c.to_html()
	if not _c.has(k):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(c.r, c.g, c.b, 0.32)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.albedo_texture = M.tex("res://assets/tex3d/holo_screen.png")
		_c[k] = m
	return _c[k]


# ------------------------------------------------------------------ Bausteine
static func cb(p: Node3D, s: Vector3, m: Material, pos: Vector3, r := 0.04, rot := Vector3.ZERO) -> MeshInstance3D:
	return SF.cbox(p, s, m, pos, r, rot)


static func cy(p: Node3D, r1: float, r2: float, h: float, m: Material, pos: Vector3, rot := Vector3.ZERO, seg := 16) -> MeshInstance3D:
	return M.cyl(p, r1, r2, h, m, pos, rot, seg)


static func tor(p: Node3D, ri: float, ro: float, m: Material, pos: Vector3, rot := Vector3.ZERO, rings := 32) -> MeshInstance3D:
	var t := TorusMesh.new()
	t.inner_radius = ri
	t.outer_radius = ro
	t.rings = rings
	t.ring_segments = 10
	return M.add(p, t, m, pos, rot)


static func beam(p: Node3D, a: Vector3, b: Vector3, th: float, m: Material) -> MeshInstance3D:
	var mi := M.box(p, Vector3(th, a.distance_to(b), th), m, (a + b) * 0.5)
	var y := (b - a).normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	mi.basis = Basis(x, y, x.cross(y).normalized())
	return mi


static func pipe(p: Node3D, pts: Array, r: float, m: Material, flange := true) -> void:
	for i in pts.size() - 1:
		SF.pipe(p, pts[i], pts[i + 1], r, m, false)
	for i in pts.size():
		M.sphere(p, r * 1.02, m, pts[i])
	if flange:
		for i in [0, pts.size() - 1]:
			M.sphere(p, r * 1.3, dk(), pts[i], Vector3(1, 0.6, 1))


## Glasrohrstück mit leuchtender Flüssigkeit zwischen a und b
static func glass_pipe(p: Node3D, a: Vector3, b: Vector3, r: float, c := CYAN) -> void:
	SF.pipe(p, a, b, r * 0.8, fluid(c), false)
	SF.pipe(p, a, b, r, glass(c, 0.2), false)
	for e in [a, b]:
		var f := SF.pipe(p, e - (b - a).normalized() * 0.05, e + (b - a).normalized() * 0.05, r * 1.25, dk(), false)


static func plate(p: Node3D, sx: float, sz: float, h := 0.16, teeth := true) -> void:
	cb(p, Vector3(sx, h, sz), dk(), Vector3(0, h * 0.5, 0), 0.06)
	cb(p, Vector3(sx - 0.12, 0.03, sz - 0.12), hull(), Vector3(0, h + 0.005, 0), 0.02)
	# kurze Warnstreifen an den Kanten
	M.box(p, Vector3(sx * 0.22, 0.012, 0.05), SF.hazard(), Vector3(-sx * 0.22, h + 0.025, sz * 0.5 - 0.1))
	M.box(p, Vector3(0.05, 0.012, sz * 0.22), SF.hazard(), Vector3(sx * 0.5 - 0.1, h + 0.025, sz * 0.22))
	# Bodenplatten-Fugen
	for k in range(1, 4):
		M.box(p, Vector3(sx - 0.2, 0.004, 0.012), M.paint(Color(0.2, 0.2, 0.22)), Vector3(0, h + 0.022, -sz * 0.5 + sz * k / 4.0))
		M.box(p, Vector3(0.012, 0.004, sz - 0.2), M.paint(Color(0.2, 0.2, 0.22)), Vector3(-sx * 0.5 + sx * k / 4.0, h + 0.022, 0))
	if teeth:
		var n := int(sx * 2.2)
		for i in n:
			var t := -sx * 0.5 + (i + 0.5) * sx / n
			for side in [-1, 1]:
				cb(p, Vector3(0.1, h * 0.7, 0.05), dk(), Vector3(t, h * 0.35, side * (sz * 0.5 + 0.02)), 0.01)
				cb(p, Vector3(0.05, h * 0.7, 0.1), dk(), Vector3(side * (sx * 0.5 + 0.02), h * 0.35, t * sz / sx), 0.01)


## Fachwerk-Turm (4 Pfosten, Kreuzstreben)
static func lattice(p: Node3D, pos: Vector3, w: float, d: float, h: float, m: Material = null) -> void:
	if m == null:
		m = dk()
	for x in [-1, 1]:
		for z in [-1, 1]:
			M.box(p, Vector3(0.07, h, 0.07), m, pos + Vector3(x * w * 0.5, h * 0.5, z * d * 0.5))
	var segs := maxi(2, int(h / 0.45))
	for i in segs:
		var y0 := h * i / segs
		var y1 := h * (i + 1) / segs
		for z in [-1, 1]:
			beam(p, pos + Vector3(-w * 0.5, y0, z * d * 0.5), pos + Vector3(w * 0.5, y1, z * d * 0.5), 0.03, m)
			beam(p, pos + Vector3(w * 0.5, y0, z * d * 0.5), pos + Vector3(-w * 0.5, y1, z * d * 0.5), 0.03, m)
		for x in [-1, 1]:
			beam(p, pos + Vector3(x * w * 0.5, y0, -d * 0.5), pos + Vector3(x * w * 0.5, y1, d * 0.5), 0.03, m)
		M.box(p, Vector3(w, 0.035, 0.035), m, pos + Vector3(0, y1, d * 0.5))
		M.box(p, Vector3(w, 0.035, 0.035), m, pos + Vector3(0, y1, -d * 0.5))


## Schrank mit Lüfter oben, Bildschirm, Lüftungsgitter (Turmmodul)
static func cabinet(p: Node3D, pos: Vector3, s: Vector3, steam := true, screen_face := Vector3(1, 0, 0)) -> void:
	cb(p, s, dk(), pos + Vector3(0, s.y * 0.5, 0), 0.06)
	cb(p, Vector3(s.x + 0.04, 0.06, s.z + 0.04), hull(), pos + Vector3(0, s.y - 0.03, 0), 0.02)
	SF.fan(p, pos + Vector3(0, s.y + 0.02, 0), minf(s.x, s.z) * 0.32)
	# Bildschirm + LEDs auf der Front
	var f := screen_face
	var off := Vector3(f.x * (s.x * 0.5 + 0.005), s.y * 0.68, f.z * (s.z * 0.5 + 0.005))
	SF.display(p, pos + off, atan2(f.x, f.z), minf(s.x, s.z) * 0.5, 0.14)
	for k in 3:
		M.box(p, Vector3(0.04, 0.04, 0.04), glow(ORANGE, 4.0), pos + Vector3(f.x * (s.x * 0.5 + 0.01), 0.2 + k * 0.07, f.z * (s.z * 0.5 + 0.01)) + Vector3(-f.z, 0, f.x) * (minf(s.x, s.z) * 0.3))
	# Lüftungsschlitze an der Seite
	var sd := Vector3(-f.z, 0, f.x)
	for k in 4:
		M.box(p, Vector3(0.02 + absf(sd.z) * s.x * 0.5, 0.025, 0.02 + absf(sd.x) * s.z * 0.5), M.paint(Color(0.05, 0.05, 0.06)), pos + Vector3(sd.x * (s.x * 0.5 + 0.005), 0.3 + k * 0.06, sd.z * (s.z * 0.5 + 0.005)))
	if steam:
		M.particles(p, pos + Vector3(0, s.y + 0.15, 0), "smoke")


## Förderband-Stück von a nach b (mit Rollen, Seitenwangen) und Fracht
static func conveyor(p: Node3D, a: Vector3, b: Vector3, w := 0.42, cargo: Color = Color(0, 0, 0, 0)) -> void:
	var d := b - a
	var L := d.length()
	var n := Node3D.new()
	n.position = (a + b) * 0.5
	n.rotation.y = atan2(-d.z, d.x)
	p.add_child(n)
	cb(n, Vector3(L, 0.08, w), M.paint(Color(0.08, 0.08, 0.09)), Vector3(0, a.y, 0), 0.02)
	for s in [-1, 1]:
		cb(n, Vector3(L, 0.12, 0.05), dk(), Vector3(0, a.y + 0.02, s * (w * 0.5 + 0.02)), 0.015)
	for k in int(L / 0.12):
		M.box(n, Vector3(0.02, 0.01, w * 0.9), M.paint(Color(0.18, 0.18, 0.2)), Vector3(-L * 0.5 + k * 0.12 + 0.06, a.y + 0.045, 0))
	cy(n, 0.06, 0.06, w + 0.06, dk(), Vector3(-L * 0.5, a.y, 0), Vector3(PI * 0.5, 0, 0), 10)
	cy(n, 0.06, 0.06, w + 0.06, dk(), Vector3(L * 0.5, a.y, 0), Vector3(PI * 0.5, 0, 0), 10)
	if cargo.a > 0.0:
		for k in int(L / 0.28):
			var cm := glow(cargo, 1.8)
			M.box(n, Vector3(0.13, 0.08, 0.13), cm, Vector3(-L * 0.5 + 0.18 + k * 0.28, a.y + 0.09, 0), Vector3(0.3, k * 0.7, 0.2))


## Tor/Tunnel über einem Förderband (Öffnung zeigt in Richtung dir)
static func gate(p: Node3D, pos: Vector3, rot_y: float, w := 0.55, h := 0.5, inner := ORANGE) -> void:
	var n := Node3D.new()
	n.position = pos
	n.rotation.y = rot_y
	p.add_child(n)
	for s in [-1, 1]:
		cb(n, Vector3(0.36, h, 0.1), dk(), Vector3(0, h * 0.5, s * (w * 0.5 + 0.05)), 0.03)
	cb(n, Vector3(0.4, 0.14, w + 0.3), hull(), Vector3(0, h + 0.05, 0), 0.04)
	M.box(n, Vector3(0.36, 0.05, w), glow(inner, 1.5), Vector3(0, h - 0.04, 0))
	M.box(n, Vector3(0.02, 0.06, w + 0.1), SF.hazard(), Vector3(0.2, h + 0.05, 0))


static func holo(p: Node3D, pos: Vector3, rot_y: float, w := 0.32, h := 0.2, c := CYAN) -> void:
	var q := QuadMesh.new()
	q.size = Vector2(w, h)
	var mi := M.add(p, q, holo_mat(c), pos, Vector3(-0.15, rot_y, 0), false)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	SF.led_strip(p, pos + Vector3(0, -h * 0.5 - 0.02, 0), pos + Vector3(0, -h * 0.5 - 0.12, 0), c, 0.006)


static func coil(p: Node3D, pos: Vector3, n := 5, r := 0.09) -> void:
	cy(p, r * 0.6, r * 0.6, n * 0.06 + 0.06, dk(), pos + Vector3(0, (n * 0.06 + 0.06) * 0.5, 0), Vector3.ZERO, 10)
	for i in n:
		tor(p, r * 0.55, r, glow(CYAN, 2.2), pos + Vector3(0, 0.06 + i * 0.06, 0), Vector3.ZERO, 16)
	cy(p, r * 0.7, r * 0.7, 0.04, dk(), pos + Vector3(0, n * 0.06 + 0.09, 0), Vector3.ZERO, 10)


static func stairs(p: Node3D, pos: Vector3, rot_y: float, n := 4, w := 0.3) -> void:
	var s := Node3D.new()
	s.position = pos
	s.rotation.y = rot_y
	p.add_child(s)
	for i in n:
		M.box(s, Vector3(0.09, 0.025, w), dk(), Vector3(i * 0.08, 0.06 + i * 0.07, 0))
	for z in [-1, 1]:
		beam(s, Vector3(0, 0.03, z * w * 0.55), Vector3(n * 0.08, 0.06 + n * 0.07, z * w * 0.55), 0.02, M.metal(YEL, 0.5, 0.4))
		beam(s, Vector3(0, 0.3, z * w * 0.55), Vector3(n * 0.08, 0.33 + n * 0.07, z * w * 0.55), 0.015, M.metal(YEL, 0.5, 0.4))


## Glastank mit Flüssigkeit (Kappen, Bänder, Leitungsstutzen)
static func tank(p: Node3D, pos: Vector3, r: float, h: float, c: Color, base := true) -> void:
	if base:
		cb(p, Vector3(r * 2.4, 0.22, r * 2.4), dk(), pos + Vector3(0, 0.11, 0), 0.05)
		for a in 4:
			var ang := a * TAU / 4 + PI * 0.25
			cb(p, Vector3(0.12, 0.3, 0.12), dk(), pos + Vector3(cos(ang) * r * 1.05, 0.15, sin(ang) * r * 1.05), 0.02)
	var y0 := pos.y + (0.22 if base else 0.0)
	cy(p, r * 1.08, r * 1.1, 0.16, hull(), Vector3(pos.x, y0 + 0.08, pos.z), Vector3.ZERO, 20)
	cy(p, r * 0.88, r * 0.88, h - 0.32, fluid(c), Vector3(pos.x, y0 + h * 0.5, pos.z), Vector3.ZERO, 20)
	cy(p, r, r, h - 0.3, glass(c, 0.18), Vector3(pos.x, y0 + h * 0.5, pos.z), Vector3.ZERO, 20)
	cy(p, r * 1.08, r * 1.08, 0.16, hull(), Vector3(pos.x, y0 + h - 0.08, pos.z), Vector3.ZERO, 20)
	cy(p, r * 0.5, r * 1.06, 0.2, hull(), Vector3(pos.x, y0 + h + 0.1, pos.z), Vector3.ZERO, 20)
	cy(p, 0.04, 0.05, 0.14, dk(), Vector3(pos.x, y0 + h + 0.27, pos.z), Vector3.ZERO, 8)
	for k in 3:
		M.box(p, Vector3(0.05, 0.04, 0.02), glow(c, 3.0), Vector3(pos.x + cos(k * 1.1) * r * 1.09, y0 + h - 0.08, pos.z + sin(k * 1.1) * r * 1.09))


## grauer Druckbehälter (Säule)
static func column(p: Node3D, pos: Vector3, r: float, h: float, accent := CYAN) -> void:
	cb(p, Vector3(r * 2.4, 0.22, r * 2.4), dk(), pos + Vector3(0, 0.11, 0), 0.05)
	cy(p, r, r, h, hull(), pos + Vector3(0, 0.22 + h * 0.5, 0), Vector3.ZERO, 20)
	M.sphere(p, r, hull(), pos + Vector3(0, 0.22 + h, 0), Vector3(1, 0.6, 1))
	for y in [0.35, h - 0.1]:
		cy(p, r * 1.05, r * 1.05, 0.06, dk(), pos + Vector3(0, 0.22 + y, 0), Vector3.ZERO, 20)
	M.box(p, Vector3(0.04, 0.16, 0.02), glow(accent, 3.0), pos + Vector3(r * 0.72, 0.22 + h * 0.6, r * 0.72))
	cy(p, 0.012, 0.012, 0.3, dk(), pos + Vector3(0.05, 0.22 + h + r * 0.6 + 0.12, 0), Vector3.ZERO, 6)


# ================================================================== Modelle
## Laser-Minenbohrer (3×3)
static func laser_rig(r: Node3D, p: Dictionary) -> void:
	plate(r, 2.95, 2.95, 0.18)
	# Bohrloch mit Glut und radialen Schlitzen
	var pit := Vector3(0.15, 0.2, 0.0)
	cy(r, 0.62, 0.66, 0.1, dk(), pit + Vector3(0, 0.03, 0), Vector3.ZERO, 24)
	tor(r, 0.42, 0.56, hull(), pit + Vector3(0, 0.1, 0), Vector3.ZERO, 24)
	cy(r, 0.42, 0.42, 0.02, glow(ORANGE, 2.0), pit + Vector3(0, 0.06, 0), Vector3.ZERO, 24)
	for k in 6:
		var a := k * TAU / 6 + 0.2
		var d := Vector3(cos(a), 0, sin(a))
		M.box(r, Vector3(0.5, 0.03, 0.1), hull(), pit + d * 0.92 + Vector3(0, 0.03, 0), Vector3(0, -a, 0))
		M.box(r, Vector3(0.3, 0.032, 0.03), glow(ORANGE, 2.5), pit + d * 0.92 + Vector3(0, 0.045, 0), Vector3(0, -a, 0))
	tor(r, 1.15, 1.2, SF.hazard(), pit + Vector3(0, 0.02, 0))
	# Portal: zwei Fachwerktürme + Querträger
	for z in [-1.05, 1.05]:
		lattice(r, Vector3(-0.35, 0.18, z), 0.42, 0.34, 1.55)
		cb(r, Vector3(0.62, 0.55, 0.5), hull(), Vector3(-0.35, 1.95, z), 0.06)
		cy(r, 0.18, 0.18, 0.06, dk(), Vector3(-0.35, 1.95, z + sign(z) * 0.27), Vector3(PI * 0.5, 0, 0), 16)
		cy(r, 0.09, 0.09, 0.08, hull(), Vector3(-0.35, 1.95, z + sign(z) * 0.3), Vector3(PI * 0.5, 0, 0), 12)
		# Fuß des Turms
		cb(r, Vector3(0.6, 0.35, 0.5), dk(), Vector3(-0.35, 0.36, z), 0.05)
	cb(r, Vector3(0.42, 0.38, 1.7), hull(), Vector3(-0.35, 1.92, 0), 0.04)
	for x in [-1, 1]:
		M.box(r, Vector3(0.02, 0.12, 1.4), SF.hazard(), Vector3(-0.35 + x * 0.22, 1.92, 0))
		for k in 6:
			beam(r, Vector3(-0.35 + x * 0.215, 1.76, -0.7 + k * 0.24), Vector3(-0.35 + x * 0.215, 2.08, -0.58 + k * 0.24), 0.03, dk())
	# Bohrkopf-Kapsel
	var head := Vector3(-0.2, 1.35, 0.0)
	cb(r, Vector3(0.6, 0.55, 0.6), hull(), head + Vector3(0, 0.25, 0), 0.1)
	cy(r, 0.3, 0.3, 0.5, hull(), head + Vector3(0, 0.75, 0), Vector3.ZERO, 20)
	M.sphere(r, 0.3, hull(), head + Vector3(0, 1.0, 0), Vector3(1, 0.7, 1))
	cy(r, 0.16, 0.16, 0.06, glow(ORANGE, 2.5), head + Vector3(0, 1.2, 0), Vector3.ZERO, 16)
	M.box(r, Vector3(0.03, 0.22, 0.14), glow(ORANGE, 3.0), head + Vector3(0.31, 0.3, 0))
	for k in [-1, 1]:
		var t := TorusMesh.new()
		t.inner_radius = 0.2
		t.outer_radius = 0.24
		M.add(r, t, M.metal(Color(0.55, 0.45, 0.3), 0.6, 0.4), head + Vector3(k * 0.08, 1.2, 0), Vector3(0, 0, PI * 0.5))
	# Bohrspitze (dreht sich) + Strahl
	var spin := Node3D.new()
	spin.position = head
	r.add_child(spin)
	cy(spin, 0.22, 0.12, 0.35, steel(), Vector3(0, -0.15, 0), Vector3.ZERO, 8)
	for k in 3:
		M.box(spin, Vector3(0.24, 0.04, 0.02), M.metal(YEL, 0.5, 0.4), Vector3(0, -0.05 - k * 0.09, 0), Vector3(0, k * 1.0, 0))
	cy(spin, 0.1, 0.03, 0.3, dk(), Vector3(0, -0.47, 0), Vector3.ZERO, 8)
	var lz := cy(spin, 0.015, 0.03, 0.75, glow(ORANGE, 3.0), Vector3(0, -0.9, 0), Vector3.ZERO, 8)
	lz.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p["spin"] = spin
	# Hydraulikarme zum Bohrkopf
	for z in [-1, 1]:
		for side in [-1, 1]:
			var a := Vector3(-0.35 + side * 0.3, 0.8, z * 0.9)
			var b := head + Vector3(side * 0.18, -0.25, z * 0.2)
			beam(r, a, a.lerp(b, 0.55), 0.07, dk())
			beam(r, a.lerp(b, 0.5), b, 0.045, M.metal(YEL, 0.5, 0.4))
	# Schornstein-Einheit links
	var ch := Vector3(-1.0, 0.18, 0.95)
	cb(r, Vector3(0.75, 0.55, 0.6), dk(), ch + Vector3(0, 0.27, 0), 0.05)
	for k in 5:
		M.box(r, Vector3(0.02, 0.3, 0.02), M.paint(Color(0.06, 0.06, 0.07)), ch + Vector3(0.38, 0.3, -0.2 + k * 0.1))
	for x in [-0.17, 0.17]:
		cy(r, 0.13, 0.16, 0.55, hull(), ch + Vector3(x, 0.82, -0.05), Vector3.ZERO, 14)
		cy(r, 0.165, 0.165, 0.06, M.metal(YEL, 0.5, 0.4), ch + Vector3(x, 0.92, -0.05), Vector3.ZERO, 14)
		cy(r, 0.1, 0.1, 0.02, M.paint(Color(0.05, 0.05, 0.05)), ch + Vector3(x, 1.1, -0.05), Vector3.ZERO, 12)
	pipe(r, [ch + Vector3(0.38, 0.15, 0.15), ch + Vector3(0.55, 0.15, 0.15), ch + Vector3(0.55, 0.05, 0.15)], 0.03, M.metal(Color(0.6, 0.45, 0.2), 0.6, 0.4), false)
	# Transformator rechts mit Isolatoren
	var tr := Vector3(1.0, 0.18, -0.95)
	cb(r, Vector3(0.6, 0.6, 0.6), hull(), tr + Vector3(0, 0.3, 0), 0.05)
	for k in 6:
		M.box(r, Vector3(0.025, 0.42, 0.5), dk(), tr + Vector3(0.31, 0.3, 0), Vector3.ZERO).position.z = tr.z - 0.22 + k * 0.088
	for k in 3:
		cy(r, 0.035, 0.05, 0.2, M.paint(Color(0.15, 0.15, 0.16)), tr + Vector3(-0.15 + k * 0.15, 0.7, 0), Vector3.ZERO, 8)
	M.box(r, Vector3(0.02, 0.1, 0.1), M.paint(YEL), tr + Vector3(0.31, 0.5, -0.2))
	holo(r, tr + Vector3(-0.25, 1.15, -0.2), PI * 0.25, 0.4, 0.25)
	# Ausgang: Tor + Förderband mit glühendem Erz (links vorne, +Z)
	gate(r, Vector3(-0.55, 0.18, 1.45), PI * 0.5, 0.45, 0.5)
	conveyor(r, Vector3(-0.55, 0.28, 1.2), Vector3(-0.55, 0.28, 2.1), 0.42, Color(1.0, 0.6, 0.25))
	# Konsole + Holo vorne rechts, kleine Box mit Holo-Würfel vorne
	cb(r, Vector3(0.5, 0.4, 0.35), dk(), Vector3(0.95, 0.38, 0.75), 0.05)
	SF.display(r, Vector3(0.95, 0.55, 0.94), 0.0, 0.32, 0.18, -0.4)
	holo(r, Vector3(0.95, 0.95, 0.6), PI * 0.25, 0.36, 0.22)
	cb(r, Vector3(0.3, 0.26, 0.3), dk(), Vector3(0.55, 0.31, 1.0), 0.04)
	M.box(r, Vector3(0.14, 0.14, 0.14), glass(CYAN, 0.5), Vector3(0.55, 0.53, 1.0))
	# Kabel am Boden
	pipe(r, [Vector3(0.4, 0.22, 1.05), Vector3(0.7, 0.22, 1.05), Vector3(0.7, 0.22, 0.75)], 0.025, M.metal(Color(0.6, 0.45, 0.2)), false)
	pipe(r, [Vector3(1.0, 0.22, -0.4), Vector3(1.0, 0.22, 0.4)], 0.025, M.metal(Color(0.6, 0.45, 0.2)), false)
	var lamp := M.emissive_unique(Color(0.3, 1.0, 0.4), 3.0)
	M.box(r, Vector3(0.08, 0.08, 0.08), lamp, Vector3(-0.35, 2.25, -1.05))
	p["lamp"] = lamp


## Plasma-Lichtbogenofen (3×3 Vorlage)
static func arc_furnace(r: Node3D, p: Dictionary) -> void:
	plate(r, 2.95, 2.95, 0.18)
	var fire := M.emissive_unique(Color(1.0, 0.3, 0.05), 0.55)
	fire.albedo_color = Color(0.45, 0.1, 0.02)
	# zentrale Schmelzkammer
	var c := Vector3(-0.1, 0.18, -0.05)
	cy(r, 0.78, 0.85, 0.28, dk(), c + Vector3(0, 0.14, 0), Vector3.ZERO, 12)
	cy(r, 0.72, 0.72, 0.6, hull(), c + Vector3(0, 0.58, 0), Vector3.ZERO, 12)
	# Fensterring
	for k in 8:
		var a := k * TAU / 8
		var d := Vector3(cos(a), 0, sin(a))
		cb(r, Vector3(0.06, 0.42, 0.4), dk(), c + d * 0.71 + Vector3(0, 0.58, 0), 0.03, Vector3(0, -a, 0))
		var w := M.box(r, Vector3(0.05, 0.3, 0.28), fire, c + d * 0.735 + Vector3(0, 0.58, 0), Vector3(0, -a, 0))
		var fr := cb(r, Vector3(0.08, 0.5, 0.1), dk(), c + Vector3(cos(a + PI / 8), 0, sin(a + PI / 8)) * 0.74 + Vector3(0, 0.58, 0), 0.02, Vector3(0, -(a + PI / 8), 0))
	cy(r, 0.76, 0.76, 0.08, dk(), c + Vector3(0, 0.9, 0), Vector3.ZERO, 12)
	# Spulenring oben mit Glutstreifen
	tor(r, 0.5, 0.82, hull(), c + Vector3(0, 1.02, 0), Vector3.ZERO, 12)
	for y in [0.98, 1.06]:
		tor(r, 0.8, 0.84, glow(ORANGE, 2.5), c + Vector3(0, y, 0), Vector3.ZERO, 32)
	for k in 8:
		var a := k * TAU / 8 + PI / 8
		cb(r, Vector3(0.12, 0.26, 0.16), dk(), c + Vector3(cos(a), 0, sin(a)) * 0.82 + Vector3(0, 1.02, 0), 0.02, Vector3(0, -a, 0))
	cy(r, 0.48, 0.48, 0.04, fire, c + Vector3(0, 0.98, 0), Vector3.ZERO, 24)
	p["glow_mat"] = fire
	p["fire"] = M.particles(r, c + Vector3(0, 1.15, 0), "smoke")
	# Turmmodule hinten/links
	cabinet(r, Vector3(-1.05, 0.18, 0.55), Vector3(0.7, 1.05, 0.75), true, Vector3(0, 0, 1))
	cabinet(r, Vector3(-0.95, 0.18, -0.6), Vector3(0.65, 1.25, 0.65), false, Vector3(1, 0, 0))
	cabinet(r, Vector3(-0.25, 0.18, -1.15), Vector3(0.75, 1.3, 0.55), true, Vector3(1, 0, 0))
	# Roboterarme
	SF.robot_arm(r, Vector3(-0.55, 0.22, 0.9), PI * 0.3, 0.6)
	SF.robot_arm(r, Vector3(0.85, 0.5, -0.95), PI * 1.25, 0.7)
	cb(r, Vector3(0.6, 0.3, 0.5), dk(), Vector3(0.85, 0.33, -0.95), 0.04)
	# Kühlspulen rechts
	coil(r, Vector3(1.1, 0.6, -0.2), 5)
	coil(r, Vector3(1.3, 0.6, -0.45), 5)
	cb(r, Vector3(0.6, 0.42, 0.55), dk(), Vector3(1.15, 0.39, -0.3), 0.05)
	# Ausgabestation mit glühender Wanne + Förderband (+X)
	cb(r, Vector3(0.6, 0.4, 0.6), hull(), Vector3(0.75, 0.38, 0.55), 0.06)
	M.box(r, Vector3(0.42, 0.03, 0.42), fire, Vector3(0.75, 0.6, 0.55))
	gate(r, Vector3(1.2, 0.18, 0.55), 0.0, 0.4, 0.42)
	conveyor(r, Vector3(1.05, 0.26, 0.55), Vector3(1.85, 0.26, 0.55), 0.4, Color(1.0, 0.55, 0.15))
	# Eingang links: Tor + Band mit Erz
	gate(r, Vector3(-0.2, 0.18, 1.25), PI * 0.5, 0.4, 0.42, CYAN)
	conveyor(r, Vector3(-0.2, 0.26, 1.1), Vector3(-0.2, 0.26, 1.95), 0.4, Color(0.55, 0.45, 0.4, 1.0))
	# Kühlleitungen
	glass_pipe(r, Vector3(0.2, 0.42, 0.95), Vector3(0.2, 0.42, 0.25), 0.11)
	pipe(r, [Vector3(-0.68, 1.0, -0.2), Vector3(-0.68, 1.0, 0.1), Vector3(-0.55, 1.0, 0.1)], 0.07, SF.coolant())
	pipe(r, [Vector3(0.6, 0.3, -0.6), Vector3(0.6, 0.85, -0.6)], 0.06, SF.coolant())
	stairs(r, Vector3(0.25, 0.18, 0.4), 0.0, 4)
	stairs(r, Vector3(0.55, 0.18, 1.2), PI * 0.5, 4)
	SF.display(r, Vector3(0.45, 0.42, 1.48), 0.0, 0.24, 0.16)
	p["light"] = M.light(r, c + Vector3(0.9, 0.7, 0.9), Color(1.0, 0.5, 0.15), 3.0)
	p["light"].light_energy = 0.4


## Quanten-Montagemaschine (3×3)
static func quantum_assembler(r: Node3D, p: Dictionary) -> void:
	plate(r, 2.95, 2.95, 0.18)
	cabinet(r, Vector3(-1.15, 0.18, 0.65), Vector3(0.6, 1.1, 0.75), true, Vector3(0, 0, 1))
	cabinet(r, Vector3(-0.4, 0.18, -1.15), Vector3(0.7, 1.35, 0.55), true, Vector3(1, 0, 0))
	# Holo-Baukammer hinten links
	var hc := Vector3(-0.75, 0.18, -0.45)
	cb(r, Vector3(1.0, 0.2, 1.0), dk(), hc + Vector3(0, 0.1, 0), 0.05)
	for x in [-1, 1]:
		for z in [-1, 1]:
			cb(r, Vector3(0.1, 0.95, 0.1), dk(), hc + Vector3(x * 0.46, 0.67, z * 0.46), 0.02)
	cb(r, Vector3(1.04, 0.22, 1.04), dk(), hc + Vector3(0, 1.22, 0), 0.05)
	M.box(r, Vector3(0.86, 0.86, 0.86), SF.holo(CYAN, 0.08), hc + Vector3(0, 0.65, 0))
	M.box(r, Vector3(0.6, 0.03, 0.6), glow(CYAN, 1.5), hc + Vector3(0, 0.23, 0))
	M.box(r, Vector3(0.24, 0.24, 0.24), SF.holo(CYAN, 0.45), hc + Vector3(0, 0.45, 0))
	var spin := Node3D.new()
	spin.position = hc + Vector3(0, 1.08, 0)
	r.add_child(spin)
	cy(spin, 0.12, 0.16, 0.16, dk(), Vector3.ZERO, Vector3.ZERO, 10)
	var lz := cy(spin, 0.01, 0.06, 0.6, glow(CYAN, 2.5), Vector3(0, -0.38, 0), Vector3.ZERO, 8)
	lz.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p["spin"] = spin
	# Laufsteg quer über die Maschine (Gitter + gelbes Geländer)
	var a := Vector3(-0.4, 0.75, 1.2)
	var b := Vector3(1.2, 0.75, -0.4)
	var dir := (b - a).normalized()
	var mid := (a + b) * 0.5
	var walk := cb(r, Vector3(a.distance_to(b), 0.06, 0.42), dk(), mid, 0.02, Vector3(0, atan2(-dir.z, dir.x), 0))
	for s in [-1, 1]:
		var off: Vector3 = Vector3(-dir.z, 0, dir.x) * 0.22 * s
		SF.railing(r, a + off, b + off, 0.25)
	for t in [0.25, 0.75]:
		var q := a.lerp(b, t)
		M.box(r, Vector3(0.08, 0.6, 0.08), dk(), Vector3(q.x, 0.45, q.z))
	# Roboterarme
	SF.robot_arm(r, Vector3(-0.6, 0.22, 0.5), PI * 0.4, 0.65)
	SF.robot_arm(r, Vector3(0.75, 0.5, -0.95), PI * 1.3, 0.7)
	cb(r, Vector3(0.6, 0.32, 0.5), dk(), Vector3(0.75, 0.34, -0.95), 0.04)
	# Holo-Sockel vorne und rechts
	for hp in [Vector3(0.1, 0.18, 0.95), Vector3(0.85, 0.18, 0.15)]:
		cb(r, Vector3(0.6, 0.35, 0.6), dk(), hp + Vector3(0, 0.17, 0), 0.06)
		M.box(r, Vector3(0.42, 0.03, 0.42), glow(CYAN, 2.0), hp + Vector3(0, 0.36, 0))
		M.box(r, Vector3(0.4, 0.45, 0.4), SF.holo(CYAN, 0.12), hp + Vector3(0, 0.6, 0))
	# Kühlspulen + Rohre
	coil(r, Vector3(1.15, 0.55, -0.45), 5)
	coil(r, Vector3(1.35, 0.55, -0.2), 5)
	cb(r, Vector3(0.55, 0.38, 0.6), dk(), Vector3(1.22, 0.37, -0.32), 0.05)
	glass_pipe(r, Vector3(0.4, 0.38, 0.55), Vector3(0.85, 0.38, 0.55), 0.12)
	glass_pipe(r, Vector3(-0.35, 0.38, 1.05), Vector3(-0.1, 0.38, 1.05), 0.1)
	pipe(r, [Vector3(-0.6, 0.85, -0.3), Vector3(-0.6, 0.85, 0.05), Vector3(-0.85, 0.85, 0.05)], 0.07, SF.coolant())
	pipe(r, [Vector3(0.3, 0.2, 0.2), Vector3(0.3, 0.45, 0.2), Vector3(0.55, 0.45, 0.2)], 0.06, SF.coolant())
	# Förderbänder rein/raus mit Toren
	for e in [[Vector3(-0.6, 0.26, 1.05), Vector3(-0.6, 0.26, 1.9), PI * 0.5], [Vector3(0.55, 0.26, 1.05), Vector3(0.55, 0.26, 1.9), PI * 0.5], [Vector3(1.05, 0.26, 0.6), Vector3(1.9, 0.26, 0.6), 0.0]]:
		conveyor(r, e[0], e[1], 0.38)
		gate(r, e[0] + Vector3(0, -0.08, 0), e[2], 0.38, 0.42)
	SF.display(r, Vector3(0.1, 0.4, 1.47), 0.0, 0.22, 0.14)
	SF.display(r, Vector3(1.47, 0.42, 0.95), PI * 0.5, 0.2, 0.14)
	var icon := Sprite3D.new()
	icon.pixel_size = 0.012
	icon.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	icon.position = Vector3(0, 2.0, 0)
	r.add_child(icon)
	p["icon"] = icon
	var lamp := M.emissive_unique(Color(0.3, 1.0, 0.4), 3.0)
	M.box(r, Vector3(0.08, 0.08, 0.08), lamp, Vector3(-0.4, 1.6, -0.86))
	p["lamp"] = lamp


## Molekularer Chemie-Prozessor (3×3)
static func chem_processor(r: Node3D, p: Dictionary) -> void:
	plate(r, 2.95, 2.95, 0.18)
	tank(r, Vector3(-0.85, 0.18, 0.65), 0.32, 1.1, Color(0.3, 0.9, 1.0))
	tank(r, Vector3(-0.85, 0.18, -0.35), 0.3, 1.3, GREEN)
	tank(r, Vector3(0.2, 0.18, 1.05), 0.28, 0.95, GREEN)
	tank(r, Vector3(0.6, 0.18, 0.05), 0.28, 0.85, PURPLE)
	# Plasmasäule hinten (Glas mit Blitzen)
	var ps := Vector3(-0.35, 0.18, -1.0)
	cb(r, Vector3(0.6, 0.35, 0.6), dk(), ps + Vector3(0, 0.17, 0), 0.06)
	cy(r, 0.18, 0.18, 1.3, fluid(PURPLE), ps + Vector3(0, 1.0, 0), Vector3.ZERO, 16)
	cy(r, 0.22, 0.22, 1.3, glass(PURPLE, 0.2), ps + Vector3(0, 1.0, 0), Vector3.ZERO, 16)
	cy(r, 0.25, 0.25, 0.22, hull(), ps + Vector3(0, 1.75, 0), Vector3.ZERO, 16)
	M.sphere(r, 0.25, hull(), ps + Vector3(0, 1.86, 0), Vector3(1, 0.6, 1))
	pipe(r, [ps + Vector3(0.0, 1.95, 0), ps + Vector3(0, 2.1, 0), ps + Vector3(0.45, 2.1, 0), ps + Vector3(0.45, 1.4, 0)], 0.04, glow(PURPLE, 2.0), false)
	column(r, Vector3(0.35, 0.18, -0.95), 0.24, 1.1)
	column(r, Vector3(1.0, 0.18, -0.55), 0.28, 1.3)
	# schmale Glassäule rechts
	cy(r, 0.12, 0.12, 0.7, fluid(Color(0.3, 0.7, 1.0)), Vector3(1.25, 0.9, 0.05), Vector3.ZERO, 12)
	cy(r, 0.15, 0.15, 0.7, glass(CYAN, 0.2), Vector3(1.25, 0.9, 0.05), Vector3.ZERO, 12)
	# Rohrnetz (dunkel, gewellt)
	var pm := M.metal(Color(0.2, 0.21, 0.23), 0.6, 0.4)
	pipe(r, [Vector3(-0.85, 1.5, 0.65), Vector3(-0.85, 1.75, 0.65), Vector3(-0.85, 1.75, 0.2), Vector3(-0.85, 1.65, 0.2)], 0.07, pm)
	pipe(r, [Vector3(-0.85, 1.7, -0.35), Vector3(-0.85, 1.85, -0.35), Vector3(-0.5, 1.85, -0.35), Vector3(-0.5, 0.6, -0.35)], 0.07, pm)
	pipe(r, [Vector3(-0.5, 0.6, -0.35), Vector3(-0.5, 0.6, 0.2), Vector3(0.3, 0.6, 0.2), Vector3(0.3, 0.6, 0.5)], 0.07, pm)
	pipe(r, [Vector3(-1.3, 0.35, 1.0), Vector3(-1.3, 0.35, -1.2), Vector3(1.2, 0.35, -1.2)], 0.07, pm)
	pipe(r, [Vector3(-0.2, 0.35, 1.35), Vector3(1.3, 0.35, 1.35), Vector3(1.3, 0.35, -0.3)], 0.07, pm)
	pipe(r, [Vector3(0.35, 1.35, -0.95), Vector3(0.35, 1.5, -0.95), Vector3(0.35, 1.5, -0.4), Vector3(0.6, 1.5, -0.4), Vector3(0.6, 1.2, -0.4)], 0.05, SF.coolant())
	pipe(r, [Vector3(1.0, 1.4, -0.55), Vector3(1.25, 1.4, -0.55), Vector3(1.25, 1.3, -0.2)], 0.05, pm)
	# Laufsteg Mitte
	var walk := cb(r, Vector3(1.6, 0.05, 0.4), dk(), Vector3(-0.05, 0.55, 0.15), 0.02, Vector3(0, PI * 0.25, 0))
	SF.railing(r, Vector3(-0.7, 0.55, 0.65), Vector3(0.5, 0.55, -0.55), 0.22)
	# Konsolen vorne
	cb(r, Vector3(0.5, 0.4, 0.4), dk(), Vector3(-0.45, 0.38, 1.25), 0.05)
	M.box(r, Vector3(0.3, 0.06, 0.02), glow(ORANGE, 2.5), Vector3(-0.45, 0.45, 1.46))
	holo(r, Vector3(-0.45, 0.85, 1.25), PI * 0.25, 0.3, 0.2)
	cb(r, Vector3(0.55, 0.4, 0.45), dk(), Vector3(1.05, 0.38, 0.85), 0.05)
	SF.display(r, Vector3(1.05, 0.5, 1.09), 0.0, 0.3, 0.14)
	holo(r, Vector3(1.05, 0.88, 0.8), PI * 0.25, 0.32, 0.2, Color(1.0, 0.75, 0.25))
	var glow_m := M.emissive_unique(PURPLE, 1.6)
	M.sphere(r, 0.05, glow_m, Vector3(0.6, 1.2, 0.05))
	p["glow_mat"] = glow_m
	p["smoke"] = M.particles(r, Vector3(1.0, 1.9, -0.55), "smoke")
	var icon := Sprite3D.new()
	icon.pixel_size = 0.012
	icon.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	icon.position = Vector3(0, 2.4, 0)
	r.add_child(icon)
	p["icon"] = icon
	var lamp := M.emissive_unique(Color(0.3, 1.0, 0.4), 3.0)
	M.box(r, Vector3(0.06, 0.06, 0.06), lamp, Vector3(1.3, 0.6, 0.85))
	p["lamp"] = lamp


## Fusionsreaktor (Tokamak, 3×3)
static func fusion(r: Node3D, p: Dictionary) -> void:
	plate(r, 2.95, 2.95, 0.16, false)
	for k in 6:
		M.box(r, Vector3(0.3, 0.01, 0.06), M.paint(Color(0.12, 0.12, 0.13)), Vector3(-1.0 + k * 0.4, 0.17, 1.4))
	var c := Vector3(0.0, 0.16, -0.05)
	var core := M.emissive_unique(Color(0.45, 0.35, 1.0), 0.45)
	core.albedo_color = Color(0.18, 0.15, 0.4)
	core.albedo_color = Color(0.3, 0.25, 0.6)
	# Sockel
	for k in 6:
		var a := k * TAU / 6
		cb(r, Vector3(0.3, 0.45, 0.25), dk(), c + Vector3(cos(a), 0, sin(a)) * 0.75 + Vector3(0, 0.22, 0), 0.04, Vector3(0, -a, 0))
	cy(r, 0.7, 0.8, 0.3, dk(), c + Vector3(0, 0.2, 0), Vector3.ZERO, 16)
	# Torus aus Segmenten mit Fenstern
	var ring_y := 0.95
	var segs := 12
	for k in segs:
		var a := k * TAU / segs
		var d := Vector3(cos(a), 0, sin(a))
		var seg := Node3D.new()
		seg.position = c + Vector3(0, ring_y, 0)
		seg.rotation.y = -a
		r.add_child(seg)
		# Außenfenster (gewölbt angenähert)
		cb(seg, Vector3(0.12, 0.62, 0.42), hull(), Vector3(1.02, 0, 0), 0.05)
		M.box(seg, Vector3(0.03, 0.42, 0.3), core, Vector3(1.09, 0, 0))
		# Oberseite
		cb(seg, Vector3(0.46, 0.12, 0.44), hull(), Vector3(0.78, 0.33, 0), 0.04, Vector3(0, 0, -0.35))
		M.box(seg, Vector3(0.28, 0.02, 0.22), core, Vector3(0.8, 0.4, 0), Vector3(0, 0, -0.35))
		# Rippen zwischen den Segmenten
		var rib := Node3D.new()
		rib.rotation.y = -PI / segs
		seg.add_child(rib)
		cb(rib, Vector3(0.2, 0.78, 0.1), hull(), Vector3(1.0, 0, 0), 0.03)
		cb(rib, Vector3(0.5, 0.12, 0.1), hull(), Vector3(0.75, 0.38, 0), 0.03, Vector3(0, 0, -0.35))
		M.box(rib, Vector3(0.03, 0.12, 0.05), glow(ORANGE, 3.0), Vector3(1.1, 0.15, 0))
	tor(r, 0.75, 1.02, dk(), c + Vector3(0, ring_y - 0.32, 0), Vector3.ZERO, 24)
	# zentrale Öffnung oben
	cy(r, 0.45, 0.5, 0.25, hull(), c + Vector3(0, ring_y + 0.4, 0), Vector3.ZERO, 16)
	cy(r, 0.36, 0.36, 0.27, dk(), c + Vector3(0, ring_y + 0.4, 0), Vector3.ZERO, 16)
	cy(r, 0.32, 0.32, 0.04, core, c + Vector3(0, ring_y + 0.3, 0), Vector3.ZERO, 16)
	for k in 8:
		var a := k * TAU / 8
		cb(r, Vector3(0.06, 0.18, 0.08), hull(), c + Vector3(cos(a) * 0.36, ring_y + 0.42, sin(a) * 0.36), 0.01, Vector3(0, -a, 0))
	p["glow_mat"] = core
	# Turbinen-/Drehteil (für die Animation): drehender Ring in der Mitte
	var wheel := Node3D.new()
	wheel.position = c + Vector3(0, ring_y + 0.45, 0)
	wheel.rotation.x = PI * 0.5
	r.add_child(wheel)
	tor(wheel, 0.2, 0.25, glow(Color(0.75, 0.6, 1.0), 3.0), Vector3.ZERO, Vector3(PI * 0.5, 0, 0), 24)
	p["wheel"] = wheel
	# Portalkran hinten
	lattice(r, Vector3(-1.25, 0.16, 0.4), 0.22, 0.22, 2.0)
	lattice(r, Vector3(-1.25, 0.16, -1.25), 0.22, 0.22, 2.0)
	var top := Vector3(-1.25, 2.16, 0)
	for z in [-1, 1]:
		M.box(r, Vector3(0.035, 0.035, 1.65), dk(), Vector3(-1.25 + z * 0.11, 2.2, -0.42))
		M.box(r, Vector3(0.035, 0.035, 1.65), dk(), Vector3(-1.25 + z * 0.11, 2.05, -0.42))
	for k in 8:
		beam(r, Vector3(-1.25, 2.05, -1.25 + k * 0.21), Vector3(-1.25, 2.2, -1.25 + (k + 1) * 0.21), 0.025, dk())
	cb(r, Vector3(0.28, 0.12, 0.28), hull(), Vector3(-1.25, 2.24, 0.4), 0.02)
	cb(r, Vector3(0.28, 0.12, 0.28), hull(), Vector3(-1.25, 2.24, -1.25), 0.02)
	# Rohrring um den Reaktor + Pumpen
	var pm := M.metal(Color(0.5, 0.52, 0.56), 0.7, 0.35)
	pipe(r, [Vector3(-1.25, 0.4, 1.05), Vector3(1.05, 0.4, 1.05), Vector3(1.05, 0.4, -1.1)], 0.08, pm)
	pipe(r, [Vector3(-1.05, 0.4, 0.95), Vector3(-1.05, 0.8, 0.95), Vector3(-0.8, 0.8, 0.95), Vector3(-0.8, 0.95, 0.6)], 0.07, pm, false)
	pipe(r, [Vector3(0.95, 0.9, -1.0), Vector3(0.6, 0.9, -1.0), Vector3(0.6, 0.9, -0.85)], 0.07, M.metal(Color(0.55, 0.45, 0.75), 0.6, 0.35))
	pipe(r, [Vector3(1.15, 0.45, -0.3), Vector3(1.15, 0.45, 0.2), Vector3(0.95, 0.45, 0.2)], 0.06, M.metal(Color(0.55, 0.45, 0.75), 0.6, 0.35))
	# Druckbehälter rechts
	cy(r, 0.22, 0.22, 0.6, hull(), Vector3(1.05, 0.5, -0.6), Vector3.ZERO, 16)
	M.sphere(r, 0.22, hull(), Vector3(1.05, 0.8, -0.6), Vector3(1, 0.6, 1))
	cy(r, 0.23, 0.23, 0.05, M.metal(Color(0.8, 0.55, 0.2), 0.5, 0.4), Vector3(1.05, 0.55, -0.6), Vector3.ZERO, 16)
	# Pumpe links mit Gehäuse
	cb(r, Vector3(0.55, 0.45, 0.5), hull(), Vector3(-1.15, 0.38, 0.85), 0.05)
	# vordere Pumpe mit violettem Deckel
	cy(r, 0.26, 0.28, 0.3, hull(), Vector3(1.0, 0.31, 1.0), Vector3.ZERO, 16)
	cy(r, 0.18, 0.18, 0.02, core, Vector3(1.0, 0.47, 1.0), Vector3.ZERO, 16)
	tor(r, 0.18, 0.24, hull(), Vector3(1.0, 0.47, 1.0), Vector3.ZERO, 16)
	# Konsolen mit Holos
	for cp in [[Vector3(-0.15, 0.16, 1.1), 0.0], [Vector3(1.1, 0.16, -0.15), PI * 0.5]]:
		cb(r, Vector3(0.55, 0.45, 0.35), hull(), cp[0] + Vector3(0, 0.22, 0), 0.05, Vector3(0, cp[1], 0))
		var f := Vector3(sin(cp[1]), 0, cos(cp[1]))
		SF.display(r, cp[0] + Vector3(0, 0.35, 0) + f * 0.18, cp[1], 0.3, 0.16, -0.3)
		holo(r, cp[0] + Vector3(0, 0.75, 0) + f * 0.12, cp[1] + PI * 0.25, 0.32, 0.2)
	p["smoke"] = M.particles(r, Vector3(1.05, 1.0, -0.6), "smoke")
	p["light"] = M.light(r, c + Vector3(0, 1.2, 0), PURPLE, 3.0)
	p["light"].light_energy = 0.4


## Plasma-Laser-Geschützturm (2×2)
static func laser_turret(r: Node3D, p: Dictionary, laser := true) -> void:
	# achteckiger Sockel mit Stützen
	cy(r, 0.9, 0.98, 0.42, dk(), Vector3(0, 0.21, 0), Vector3(0, PI / 8, 0), 8)
	cy(r, 0.78, 0.9, 0.12, hull(), Vector3(0, 0.48, 0), Vector3(0, PI / 8, 0), 8)
	for k in 8:
		var a := k * TAU / 8
		var d := Vector3(cos(a), 0, sin(a))
		cb(r, Vector3(0.36, 0.35, 0.18), hull(), d * 0.95 + Vector3(0, 0.18, 0), 0.04, Vector3(0, -a + PI * 0.5, 0))
		M.box(r, Vector3(0.38, 0.06, 0.02), SF.hazard(), d * 0.9 + Vector3(0, 0.46, 0), Vector3(0, -a + PI * 0.5, 0))
		M.box(r, Vector3(0.03, 0.06, 0.06), glow(CYAN, 3.0), d * 0.86 + Vector3(0, 0.3, 0), Vector3(0, -a, 0))
	cb(r, Vector3(0.3, 0.3, 0.06), dk(), Vector3(0.0, 0.2, 0.92), 0.02)
	for k in 5:
		M.box(r, Vector3(0.22, 0.02, 0.02), M.paint(Color(0.06, 0.06, 0.07)), Vector3(0, 0.1 + k * 0.045, 0.955))
	cy(r, 0.55, 0.6, 0.16, dk(), Vector3(0, 0.62, 0), Vector3.ZERO, 24)
	tor(r, 0.5, 0.58, hull(), Vector3(0, 0.71, 0), Vector3.ZERO, 24)
	# Drehteil
	var head := Node3D.new()
	head.position = Vector3(0, 0.72, 0)
	r.add_child(head)
	cb(head, Vector3(0.55, 0.45, 0.55), hull(), Vector3(-0.05, 0.25, 0), 0.06)
	for z in [-1, 1]:
		cb(head, Vector3(0.18, 0.7, 0.14), dk(), Vector3(0.0, 0.45, z * 0.3), 0.03, Vector3(0, 0, -0.35))
		cy(head, 0.14, 0.14, 0.1, hull(), Vector3(0.12, 0.75, z * 0.36), Vector3(PI * 0.5, 0, 0), 16)
	var gun := Node3D.new()
	gun.position = Vector3(0.1, 0.85, 0)
	gun.rotation.z = 0.12
	gun.scale = Vector3.ONE * 1.35
	head.add_child(gun)
	cb(gun, Vector3(0.75, 0.45, 0.6), hull(), Vector3(-0.15, 0.05, 0), 0.07)
	cb(gun, Vector3(0.3, 0.3, 0.68), dk(), Vector3(-0.5, 0.05, 0), 0.05)
	M.box(gun, Vector3(0.02, 0.14, 0.25), glow(CYAN, 3.0), Vector3(-0.66, 0.08, 0))
	M.box(gun, Vector3(0.45, 0.04, 0.04), SF.hazard(), Vector3(-0.15, 0.29, 0.2))
	M.sphere(gun, 0.1, dk(), Vector3(0.05, 0.3, 0))
	M.sphere(gun, 0.05, glow(CYAN, 3.0), Vector3(0.12, 0.33, 0))
	var flash := M.emissive_unique(CYAN if laser else ORANGE, 1.5)
	for z in [-0.17, 0.17]:
		cy(gun, 0.08, 0.1, 0.85, hull(), Vector3(0.6, 0.0, z), Vector3(0, 0, PI * 0.5), 14)
		for k in 4:
			tor(gun, 0.08, 0.11, glow(CYAN, 2.5), Vector3(0.35 + k * 0.08, 0.0, z), Vector3(0, 0, PI * 0.5), 16)
		cy(gun, 0.06, 0.08, 0.3, dk(), Vector3(1.15, 0.0, z), Vector3(0, 0, PI * 0.5), 12)
		cy(gun, 0.045, 0.045, 0.02, flash, Vector3(1.31, 0.0, z), Vector3(0, 0, PI * 0.5), 12)
	p["turret_head"] = head
	p["flash"] = flash


## Quanten-Solaranlage (3×3)
static func solar_array(r: Node3D, p: Dictionary) -> void:
	# Rahmen mit Leuchtsockeln an den Ecken
	for z in [-1, 1]:
		cb(r, Vector3(2.9, 0.14, 0.22), dk(), Vector3(0, 0.07, z * 1.35), 0.04)
		cb(r, Vector3(0.22, 0.14, 2.9), dk(), Vector3(z * 1.35, 0.07, 0), 0.04)
		M.box(r, Vector3(2.4, 0.02, 0.06), glow(CYAN, 1.8), Vector3(0, 0.12, z * 1.25))
		M.box(r, Vector3(0.06, 0.02, 2.4), glow(CYAN, 1.8), Vector3(z * 1.25, 0.12, 0))
	for x in [-1, 1]:
		for z in [-1, 1]:
			cb(r, Vector3(0.3, 0.22, 0.3), hull(), Vector3(x * 1.35, 0.11, z * 1.35), 0.04)
			cy(r, 0.08, 0.08, 0.2, glow(CYAN, 2.0), Vector3(x * 1.35, 0.32, z * 1.35), Vector3.ZERO, 10)
			M.box(r, Vector3(0.2, 0.2, 0.2), SF.holo(CYAN, 0.25), Vector3(x * 1.35, 0.5, z * 1.35))
	M.box(r, Vector3(0.5, 0.04, 0.06), SF.hazard(), Vector3(0.6, 0.15, 1.35))
	M.box(r, Vector3(0.06, 0.04, 0.5), SF.hazard(), Vector3(1.35, 0.15, -0.6))
	# Stützen und Drehlager
	var pivot := Vector3(-0.35, 0.95, 0)
	for z in [-0.9, 0.9]:
		beam(r, Vector3(-0.9, 0.12, z), pivot + Vector3(0, 0, z), 0.09, dk())
		beam(r, Vector3(0.3, 0.12, z), pivot + Vector3(0, 0, z), 0.09, dk())
		cy(r, 0.14, 0.14, 0.12, hull(), pivot + Vector3(0, 0, z), Vector3(PI * 0.5, 0, 0), 16)
	beam(r, pivot + Vector3(0, 0, -1.2), pivot + Vector3(0, 0, 1.2), 0.08, hull())
	# drei Module, zur Seite geneigt
	var panel := Node3D.new()
	panel.position = pivot
	panel.rotation.z = -0.62
	r.add_child(panel)
	var cell := StandardMaterial3D.new()
	cell.albedo_color = Color(0.07, 0.15, 0.36)
	cell.metallic = 0.5
	cell.roughness = 0.15
	cell.emission_enabled = true
	cell.emission = Color(0.04, 0.12, 0.3)
	var white := M.paint(Color(0.8, 0.85, 0.9), 0.4)
	for m in 3:
		var mz := -0.9 + m * 0.9
		cb(panel, Vector3(2.2, 0.06, 0.86), hull(), Vector3(0, 0.05, mz), 0.02)
		M.box(panel, Vector3(2.1, 0.01, 0.78), white, Vector3(0, 0.085, mz))
		for i in 6:
			for j in 3:
				var hx := cy(panel, 0.15, 0.15, 0.012, cell, Vector3(-0.88 + i * 0.35, 0.095, mz - 0.25 + j * 0.25), Vector3(0, PI / 8, 0), 8)
				hx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Laufsteg mit Geländer und Leiter vorne
	cb(r, Vector3(0.5, 0.05, 0.75), dk(), Vector3(0.75, 0.42, 0.75), 0.02)
	for x in [-1, 1]:
		SF.railing(r, Vector3(0.75 + x * 0.24, 0.42, 0.4), Vector3(0.75 + x * 0.24, 0.42, 1.1), 0.22)
	for x in [0.5, 1.0]:
		for z in [0.42, 1.08]:
			M.box(r, Vector3(0.04, 0.3, 0.04), dk(), Vector3(x, 0.27, z))
	# Wechselrichter + Kondensator
	cb(r, Vector3(0.45, 0.4, 0.35), dk(), Vector3(-1.1, 0.34, 0.75), 0.05)
	coil(r, Vector3(-1.1, 0.14, -0.75), 4)
	SF.display(r, Vector3(0.9, 0.3, 1.35), 0.0, 0.26, 0.12)
	SF.led_strip(r, Vector3(-0.2, 0.18, 1.3), Vector3(0.3, 0.18, 1.3), CYAN, 0.02)


## Festkörper-Akkumulator (Batteriewürfel, 2×2)
static func accumulator(r: Node3D, p: Dictionary) -> void:
	plate(r, 1.95, 1.95, 0.16)
	var c := Vector3(-0.05, 0.16, -0.05)
	var s := 1.15
	# Zellen im Inneren
	var cellg := M.emissive_unique(CYAN, 0.6)
	cellg.albedo_color = Color(0.1, 0.4, 0.5)
	for i in 3:
		for j in 3:
			var q := c + Vector3(-0.38 + i * 0.38, 0, -0.38 + j * 0.38)
			cy(r, 0.15, 0.15, 0.9, hull(), q + Vector3(0, 0.55, 0), Vector3.ZERO, 16)
			cy(r, 0.155, 0.155, 0.3, cellg, q + Vector3(0, 0.55, 0), Vector3.ZERO, 16)
			cy(r, 0.1, 0.12, 0.08, dk(), q + Vector3(0, 1.04, 0), Vector3.ZERO, 12)
			M.sphere(r, 0.05, glow(CYAN, 2.5), q + Vector3(0, 1.09, 0))
	# Käfig
	for x in [-1, 1]:
		for z in [-1, 1]:
			cb(r, Vector3(0.1, s + 0.1, 0.1), dk(), c + Vector3(x * s * 0.5, (s + 0.1) * 0.5, z * s * 0.5), 0.02)
	for y in [0.06, s + 0.06]:
		for z in [-1, 1]:
			cb(r, Vector3(s, 0.08, 0.08), dk(), c + Vector3(0, y, z * s * 0.5), 0.02)
			cb(r, Vector3(0.08, 0.08, s), dk(), c + Vector3(z * s * 0.5, y, 0), 0.02)
	for f in [Vector3(1, 0, 0), Vector3(0, 0, 1)]:
		var sd := Vector3(-f.z, 0, f.x)
		beam(r, c + f * s * 0.5 + sd * s * 0.5 + Vector3(0, 0.1, 0), c + f * s * 0.5 - sd * s * 0.5 + Vector3(0, s, 0), 0.06, dk())
		beam(r, c + f * s * 0.5 - sd * s * 0.5 + Vector3(0, 0.1, 0), c + f * s * 0.5 + sd * s * 0.5 + Vector3(0, s, 0), 0.06, dk())
		cb(r, Vector3(0.12, 0.25, 0.12), hull(), c + f * s * 0.52 + Vector3(0, s * 0.55, 0), 0.03)
		# Anzeigestreifen
		for k in 4:
			M.box(r, Vector3(0.02 + absf(sd.x) * 0.08, 0.1, 0.02 + absf(sd.z) * 0.08), glow(CYAN, 2.0), c + f * (s * 0.5 + 0.02) + sd * (-0.3 + k * 0.2) + Vector3(0, 0.45, 0))
	# Nebenaggregate
	for q in [Vector3(-0.85, 0.16, 0.55), Vector3(0.55, 0.16, 0.85)]:
		cb(r, Vector3(0.35, 0.35, 0.3), dk(), q + Vector3(0, 0.17, 0), 0.04)
		SF.display(r, q + Vector3(0.18, 0.22, 0.0), PI * 0.5, 0.16, 0.12)
	for q in [Vector3(-0.85, 0.16, -0.75), Vector3(0.75, 0.16, -0.85)]:
		cb(r, Vector3(0.28, 0.28, 0.28), hull(), q + Vector3(0, 0.14, 0), 0.04)
		for k in 3:
			cy(r, 0.03, 0.045, 0.16, M.paint(Color(0.2, 0.2, 0.22)), q + Vector3(-0.08 + k * 0.08, 0.36, 0), Vector3.ZERO, 8)
	pipe(r, [Vector3(-0.5, 0.2, 0.75), Vector3(0.0, 0.2, 0.75), Vector3(0.3, 0.2, 0.9)], 0.03, glow(CYAN, 1.5), false)
	pipe(r, [Vector3(0.75, 0.2, 0.2), Vector3(0.75, 0.2, 0.6)], 0.03, glow(CYAN, 1.5), false)
	p["glow_mat"] = cellg


## Hochdruck-Pumpe & Rohrknoten (3×3)
static func fluid_pump(r: Node3D, p: Dictionary) -> void:
	plate(r, 2.95, 2.95, 0.14, false)
	for i in 10:
		M.box(r, Vector3(2.7, 0.005, 0.02), M.paint(Color(0.15, 0.15, 0.17)), Vector3(0, 0.15, -1.3 + i * 0.29))
	var pm := hull()
	# äußerer Rohrring mit Glasabschnitten
	var y := 0.42
	pipe(r, [Vector3(-1.2, y, 1.2), Vector3(-1.2, y, -1.2), Vector3(1.2, y, -1.2), Vector3(1.2, y, 1.2)], 0.14, pm)
	glass_pipe(r, Vector3(-0.6, y, 1.2), Vector3(0.6, y, 1.2), 0.15)
	pipe(r, [Vector3(-1.2, y, 1.2), Vector3(-0.6, y, 1.2)], 0.14, pm)
	pipe(r, [Vector3(0.6, y, 1.2), Vector3(1.2, y, 1.2)], 0.14, pm)
	glass_pipe(r, Vector3(1.2, y, -0.3), Vector3(1.2, y, 0.6), 0.15)
	# oberer Bogen hinten
	pipe(r, [Vector3(-1.2, y, -1.2), Vector3(-1.2, 1.15, -1.2), Vector3(0.4, 1.15, -1.2), Vector3(0.4, y, -1.2)], 0.13, pm)
	glass_pipe(r, Vector3(-0.8, 1.15, -1.2), Vector3(-0.1, 1.15, -1.2), 0.14)
	pipe(r, [Vector3(-1.2, 1.15, 0.2), Vector3(-1.2, 1.15, -0.6)], 0.12, pm)
	glass_pipe(r, Vector3(-1.2, 1.15, -0.6), Vector3(-1.2, 1.15, -1.1), 0.13)
	# Flansche als Ein-/Ausgänge
	for q in [[Vector3(-1.45, y, 0.55), Vector3(0, 0, PI * 0.5)], [Vector3(1.45, y, -0.65), Vector3(0, 0, PI * 0.5)]]:
		cy(r, 0.2, 0.2, 0.1, dk(), q[0], q[1], 16)
		cy(r, 0.1, 0.1, 0.12, M.paint(Color(0.03, 0.03, 0.03)), q[0], q[1], 12)
	# Pumpenmotor in der Mitte
	var mot := Vector3(0.1, 0.55, 0.05)
	cb(r, Vector3(1.2, 0.18, 0.6), dk(), Vector3(mot.x, 0.24, mot.z), 0.04, Vector3(0, PI * 0.25, 0))
	var motor := Node3D.new()
	motor.position = mot
	motor.rotation.y = PI * 0.25
	r.add_child(motor)
	cy(motor, 0.3, 0.3, 0.75, hull(), Vector3.ZERO, Vector3(0, 0, PI * 0.5), 20)
	for k in 5:
		tor(motor, 0.22, 0.31, glow(CYAN, 2.2), Vector3(-0.2 + k * 0.1, 0, 0), Vector3(0, 0, PI * 0.5), 20)
	for x in [-1, 1]:
		cy(motor, 0.34, 0.34, 0.1, dk(), Vector3(x * 0.4, 0, 0), Vector3(0, 0, PI * 0.5), 20)
		cy(motor, 0.12, 0.12, 0.3, dk(), Vector3(x * 0.58, 0, 0), Vector3(0, 0, PI * 0.5), 12)
	p["spin"] = motor
	# Glasbehälter und Ventile
	for q in [Vector3(-0.55, 0.14, -0.35), Vector3(1.2, 0.14, 0.95), Vector3(-1.2, 0.14, 0.25)]:
		cy(r, 0.1, 0.1, 0.4, fluid(CYAN), q + Vector3(0, 0.45, 0), Vector3.ZERO, 12)
		cy(r, 0.13, 0.13, 0.42, glass(CYAN, 0.2), q + Vector3(0, 0.45, 0), Vector3.ZERO, 12)
		cy(r, 0.14, 0.14, 0.08, dk(), q + Vector3(0, 0.22, 0), Vector3.ZERO, 12)
		cy(r, 0.14, 0.14, 0.08, dk(), q + Vector3(0, 0.68, 0), Vector3.ZERO, 12)
	for q in [Vector3(-0.6, 1.15, -1.2), Vector3(0.4, 1.15, -1.2), Vector3(-1.2, y, -0.2), Vector3(1.2, y, 0.95)]:
		cb(r, Vector3(0.22, 0.2, 0.22), hull(), q + Vector3(0, 0.18, 0), 0.03)
		M.box(r, Vector3(0.1, 0.04, 0.02), glow(CYAN, 3.0), q + Vector3(0.12, 0.2, 0))
	for x in [-1.2, 1.2]:
		for z in [-1.2, 1.2]:
			beam(r, Vector3(x, 0.14, z), Vector3(x, y - 0.12, z), 0.08, dk())
	pipe(r, [Vector3(-0.3, 0.3, 0.6), Vector3(-0.3, 0.75, 0.6), Vector3(-0.3, 0.75, 0.3)], 0.05, SF.coolant(), false)
	M.box(r, Vector3(0.5, 0.02, 0.06), SF.hazard(), Vector3(0.9, 0.16, 1.4))


## Roboter-Greifarm (1×1)
static func robot_inserter(r: Node3D, p: Dictionary) -> void:
	cy(r, 0.45, 0.5, 0.14, dk(), Vector3(0, 0.07, 0), Vector3(0, PI / 8, 0), 8)
	for k in 8:
		var a := k * TAU / 8
		var d := Vector3(cos(a), 0, sin(a))
		cb(r, Vector3(0.12, 0.12, 0.1), hull(), d * 0.47 + Vector3(0, 0.06, 0), 0.02, Vector3(0, -a, 0))
		M.box(r, Vector3(0.02, 0.03, 0.06), glow(CYAN, 3.0), d * 0.43 + Vector3(0, 0.12, 0), Vector3(0, -a, 0))
	cy(r, 0.32, 0.36, 0.1, hull(), Vector3(0, 0.18, 0), Vector3.ZERO, 20)
	M.box(r, Vector3(0.2, 0.04, 0.03), SF.hazard(), Vector3(0.28, 0.16, 0.2), Vector3(0, -0.6, 0))
	SF.display(r, Vector3(-0.3, 0.2, 0.3), -PI * 0.25, 0.14, 0.08)
	# Arm: Drehturm, Schulter, Oberarm, Ellbogen, Unterarm, Greifer
	var turn := Node3D.new()
	turn.position = Vector3(0, 0.23, 0)
	turn.scale = Vector3(1.5, 1.35, 1.5)
	r.add_child(turn)
	cy(turn, 0.22, 0.26, 0.16, dk(), Vector3(0, 0.08, 0), Vector3.ZERO, 16)
	for z in [-1, 1]:
		cb(turn, Vector3(0.24, 0.42, 0.06), hull(), Vector3(-0.05, 0.3, z * 0.13), 0.03)
	cy(turn, 0.15, 0.15, 0.32, hull(), Vector3(-0.05, 0.42, 0), Vector3(PI * 0.5, 0, 0), 18)
	cy(turn, 0.09, 0.09, 0.34, dk(), Vector3(-0.05, 0.42, 0), Vector3(PI * 0.5, 0, 0), 12)
	var up := Node3D.new()
	up.position = Vector3(-0.05, 0.42, 0)
	up.rotation.z = 0.35
	turn.add_child(up)
	cb(up, Vector3(0.16, 0.75, 0.16), hull(), Vector3(0, 0.36, 0), 0.04)
	cb(up, Vector3(0.05, 0.6, 0.17), dk(), Vector3(0.06, 0.36, 0), 0.02)
	pipe(up, [Vector3(-0.1, 0.05, 0.1), Vector3(-0.12, 0.4, 0.1), Vector3(-0.08, 0.72, 0.1)], 0.018, M.paint(Color(0.1, 0.1, 0.11)), false)
	var el := Node3D.new()
	el.position = Vector3(0, 0.72, 0)
	el.rotation.z = -1.85
	up.add_child(el)
	cy(el, 0.11, 0.11, 0.22, hull(), Vector3.ZERO, Vector3(PI * 0.5, 0, 0), 16)
	cb(el, Vector3(0.12, 0.62, 0.12), hull(), Vector3(0, 0.3, 0), 0.03)
	M.box(el, Vector3(0.02, 0.08, 0.04), M.metal(YEL, 0.5, 0.4), Vector3(0.065, 0.1, 0))
	var wr := Node3D.new()
	wr.position = Vector3(0, 0.62, 0)
	wr.rotation.z = 0.7
	el.add_child(wr)
	cy(wr, 0.08, 0.08, 0.14, dk(), Vector3.ZERO, Vector3(PI * 0.5, 0, 0), 12)
	cb(wr, Vector3(0.14, 0.12, 0.16), hull(), Vector3(0, 0.1, 0), 0.03)
	M.sphere(wr, 0.04, glow(CYAN, 3.0), Vector3(0.07, 0.1, 0))
	for k in 3:
		var fa := k * TAU / 3
		var fn := Node3D.new()
		fn.position = Vector3(cos(fa) * 0.05, 0.16, sin(fa) * 0.05)
		fn.rotation = Vector3(sin(fa) * 0.4, 0, -cos(fa) * 0.4)
		wr.add_child(fn)
		cb(fn, Vector3(0.04, 0.16, 0.04), hull(), Vector3(0, 0.08, 0), 0.01)
		cb(fn, Vector3(0.035, 0.12, 0.035), dk(), Vector3(0, 0.2, 0), 0.01, Vector3(0, 0, -0.5 * cos(fa)))
	p["arm_turn"] = turn


## Magnetschwebe-Förderband (gerade, 1 Kachel)
static func maglev(r: Node3D, p: Dictionary) -> void:
	cb(r, Vector3(1.0, 0.1, 0.82), dk(), Vector3(0, 0.05, 0), 0.02)
	cb(r, Vector3(1.0, 0.02, 0.6), M.paint(Color(0.06, 0.07, 0.09), 0.3), Vector3(0, 0.105, 0), 0.0)
	for s in [-1, 1]:
		cb(r, Vector3(1.0, 0.07, 0.1), hull(), Vector3(0, 0.12, s * 0.38), 0.02)
		M.box(r, Vector3(1.0, 0.012, 0.025), glow(CYAN, 3.0), Vector3(0, 0.12, s * 0.43))
	for k in 3:
		var x := -0.33 + k * 0.33
		for s in [-1, 1]:
			beam(r, Vector3(x - 0.06, 0.115, s * 0.2), Vector3(x + 0.06, 0.115, 0), 0.04, glow(CYAN, 2.5))


# ------------------------------------------------------------------ Vorschau-Liste
const ALL := [
	["laser_rig", "Laser-Minenbohrer", "laser_mining_rig"],
	["arc_furnace", "Plasma-Lichtbogenofen", "plasma_arc_furnace"],
	["quantum_assembler", "Quanten-Montagemaschine", "quantum_assembly_machine"],
	["chem_processor", "Molekular-Chemieprozessor", "molecular_chemical_processor"],
	["fusion", "Fusionsreaktor", "fusion_reactor"],
	["laser_turret", "Plasma-Laser-Geschütz", "plasma_laser_turret"],
	["solar_array", "Quanten-Solaranlage", "quantum_solar_array"],
	["accumulator", "Festkörper-Akkumulator", "solid_state_accumulator"],
	["fluid_pump", "Hochdruck-Pumpe", "fluid_pump_pipe_junction"],
	["robot_inserter", "Roboter-Greifarm", "robotic_inserter_arm"],
	["maglev", "Maglev-Förderband", "maglev_straight"],
]

extends RefCounted
## 3D-Nachbauten der Vorlagen „Factory 2100“ (Alexanders Konzeptbilder).
## Bildraum: Betrachter schaut von (+X, +Z). Linke Ecke = (−X,+Z), rechte = (+X,−Z),
## hintere = (−X,−Z), vordere = (+X,+Z). 1 Einheit = 1 Kachel.

const M := preload("res://scripts/view3d/mat.gd")
const SF := preload("res://scripts/view3d/scifi.gd")

const CYAN := Color(0.32, 0.86, 1.0)
const ORANGE := Color(1.0, 0.55, 0.15)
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
	return M.emissive(c, clampf(e, 1.6, 3.0))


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


static func tor(p: Node3D, ri: float, ro: float, m: Material, pos: Vector3, rot := Vector3.ZERO, _rings := 32) -> MeshInstance3D:
	return M.ring(p, (ri + ro) * 0.5, (ro - ri) * 0.5, m, pos, rot)


static func beam(p: Node3D, a: Vector3, b: Vector3, th: float, m: Material) -> MeshInstance3D:
	# Streben sind runde Stahlrohre
	return SF.pipe(p, a, b, th * 0.5, m, false)


static func pipe(p: Node3D, pts: Array, r: float, m: Material, flange := true) -> void:
	M.tube(p, pts, r, m)
	if flange and r > 0.03:
		for e in [[pts[0], pts[1]], [pts[-1], pts[-2]]]:
			var d: Vector3 = (e[1] - e[0]).normalized()
			SF.pipe(p, e[0], e[0] + d * r * 0.55, r * 1.5, dk(), false)
			SF.pipe(p, e[0] + d * r * 0.7, e[0] + d * r * 1.0, r * 1.25, steel(), false)


## Glasrohrstück mit leuchtender Flüssigkeit zwischen a und b
static func glass_pipe(p: Node3D, a: Vector3, b: Vector3, r: float, c := CYAN) -> void:
	SF.pipe(p, a, b, r * 0.8, fluid(c), false)
	SF.pipe(p, a, b, r, glass(c, 0.2), false)
	for e in [a, b]:
		SF.pipe(p, e - (b - a).normalized() * 0.05, e + (b - a).normalized() * 0.05, r * 1.25, dk(), false)


static func plate(p: Node3D, sx: float, sz: float, h := 0.16, _teeth := true) -> void:
	M.slab(p, Vector3(sx, h, sz), dk(), Vector3(0, h * 0.5, 0), 0.18, 0.035)
	M.slab(p, Vector3(sx - 0.16, 0.03, sz - 0.16), M.deck(), Vector3(0, h + 0.004, 0), 0.13, 0.01)
	for x in [-1, 1]:
		for z in [-1, 1]:
			var c := Vector3(x * (sx * 0.5 - 0.14), h + 0.022, z * (sz * 0.5 - 0.14))
			M.cyl(p, 0.05, 0.05, 0.012, dk(), c)
			M.cyl(p, 0.024, 0.028, 0.036, M.chrome(), c + Vector3(0, 0.015, 0))
	for z in [-1, 1]:
		M.slab(p, Vector3(sx * 0.26, 0.008, 0.055), SF.hazard(), Vector3(0, h + 0.022, z * (sz * 0.5 - 0.12)), 0.02, 0.003)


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
	gate(r, Vector3(0.0, 0.18, 1.12), PI * 0.5, 0.45, 0.5)
	conveyor(r, Vector3(0.0, 0.28, 0.95), Vector3(0.0, 0.28, 1.46), 0.42, Color(1.0, 0.6, 0.25))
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
	cb(r, Vector3(a.distance_to(b), 0.06, 0.42), dk(), mid, 0.02, Vector3(0, atan2(-dir.z, dir.x), 0))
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
	for hp in [Vector3(0.1, 0.18, 0.95), Vector3(0.85, 0.18, 0.62)]:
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
	for e in [[Vector3(-0.6, 0.26, 1.0), Vector3(-0.6, 0.26, 1.46), PI * 0.5], [Vector3(0.55, 0.26, 1.0), Vector3(0.55, 0.26, 1.46), PI * 0.5], [Vector3(1.0, 0.26, 0.0), Vector3(1.46, 0.26, 0.0), 0.0]]:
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


# ------------------------------------------------------------------ Vorschau-Liste

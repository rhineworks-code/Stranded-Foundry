extends RefCounted
## 3D-Modelle nach Alexanders „Factorio 2100“-Pack (v3).
## Kanonische Ausrichtung wie im Spiel: Ausgang/Vorderseite = +X. 1 Einheit = 1 Kachel ≈ 2 m.

const M := preload("res://scripts/view3d/mat.gd")
const SF := preload("res://scripts/view3d/scifi.gd")
const F := preload("res://scripts/view3d/f2100.gd")

const CYAN := Color(0.32, 0.86, 1.0)
const ORANGE := Color(1.0, 0.5, 0.12)
const GREEN := Color(0.45, 1.0, 0.35)
const PURPLE := Color(0.62, 0.45, 1.0)
const YEL := Color(0.9, 0.66, 0.18)
const COPPER := Color(0.72, 0.45, 0.25)

static var _c := {}


# ------------------------------------------------------------------ Materialien
static func hull() -> Material:
	return F.hull()


static func dk() -> Material:
	return F.dk()


static func steel() -> Material:
	return F.steel()


static func glow(c: Color, e := 3.0) -> Material:
	return F.glow(c, e)


static func copper() -> Material:
	return M.metal(COPPER, 0.75, 0.35)


static func yellow() -> Material:
	return M.metal(YEL, 0.45, 0.45)


static func dirt() -> StandardMaterial3D:
	if not _c.has("dirt"):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.36, 0.27, 0.19)
		m.albedo_texture = M.tex("res://assets/tex3d/concrete.png")
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE * 0.8
		m.roughness = 1.0
		_c["dirt"] = m
	return _c["dirt"]


static func fire_mat() -> StandardMaterial3D:
	var m := M.emissive_unique(Color(1.0, 0.42, 0.08), 0.0)
	m.albedo_color = Color(0.35, 0.1, 0.03)
	return m


# ------------------------------------------------------------------ kleine Bausteine
static func cb(p: Node3D, s: Vector3, m: Material, pos: Vector3, r := 0.04, rot := Vector3.ZERO) -> MeshInstance3D:
	return SF.cbox(p, s, m, pos, r, rot)


static func cy(p: Node3D, r1: float, r2: float, h: float, m: Material, pos: Vector3, rot := Vector3.ZERO, seg := 16) -> MeshInstance3D:
	return M.cyl(p, r1, r2, h, m, pos, rot, seg)


## Rohranschluss mit Flansch an der Gebäudekante (für Flüssigkeiten)
static func flange(p: Node3D, pos: Vector3, along_x: bool, col := Color(0.55, 0.57, 0.6)) -> void:
	var rot := Vector3(0, 0, PI * 0.5) if along_x else Vector3(PI * 0.5, 0, 0)
	cy(p, 0.09, 0.09, 0.24, M.metal(col, 0.7, 0.35), pos, rot, 12)
	cy(p, 0.15, 0.15, 0.05, dk(), pos + (Vector3(0.1 * signf(pos.x), 0, 0) if along_x else Vector3(0, 0, 0.1 * signf(pos.z))), rot, 14)


static func out_z(size: int) -> float:
	return float((size - 1) / 2) + 0.5 - size * 0.5


## achteckiger Geschütz-/Sockelfuß mit Flossen, Warnband und Leuchten
static func oct_base(p: Node3D, r: float, h: float) -> void:
	cy(p, r * 0.92, r, h, dk(), Vector3(0, h * 0.5, 0), Vector3(0, PI / 8, 0), 8)
	cy(p, r * 0.8, r * 0.92, 0.08, hull(), Vector3(0, h + 0.04, 0), Vector3(0, PI / 8, 0), 8)
	for k in 8:
		var a := k * TAU / 8
		var d := Vector3(cos(a), 0, sin(a))
		cb(p, Vector3(0.3 * r, h * 0.9, 0.12), hull(), d * r * 0.98 + Vector3(0, h * 0.45, 0), 0.03, Vector3(0, -a + PI * 0.5, 0))
		M.box(p, Vector3(0.035, 0.05, 0.08), glow(CYAN, 3.0), d * r * 0.9 + Vector3(0, h * 0.55, 0), Vector3(0, -a, 0))
	F.tor(p, r * 0.84, r * 0.9, SF.hazard(), Vector3(0, h + 0.02, 0), Vector3.ZERO, 32)


# ================================================================== Gebäude
## Stahlkiste
static func chest(r: Node3D, p: Dictionary) -> void:
	cb(r, Vector3(0.86, 0.58, 0.74), hull(), Vector3(0, 0.31, 0), 0.06)
	cb(r, Vector3(0.9, 0.1, 0.78), dk(), Vector3(0, 0.6, 0), 0.03)
	for x in [-1, 1]:
		for z in [-1, 1]:
			cb(r, Vector3(0.12, 0.64, 0.12), dk(), Vector3(x * 0.4, 0.32, z * 0.33), 0.02)
	for x in [-0.22, 0.22]:
		cb(r, Vector3(0.05, 0.4, 0.8), dk(), Vector3(x, 0.32, 0), 0.015)
	M.box(r, Vector3(0.18, 0.08, 0.02), SF.hazard(), Vector3(0.3, 0.5, 0.375))
	M.box(r, Vector3(0.14, 0.04, 0.02), glow(CYAN, 3.0), Vector3(0, 0.45, 0.38))
	M.box(r, Vector3(0.02, 0.04, 0.14), glow(CYAN, 3.0), Vector3(0.435, 0.45, 0))
	for z in [-1, 1]:
		F.pipe(r, [Vector3(-0.12, 0.3, z * 0.39), Vector3(-0.12, 0.25, z * 0.42), Vector3(0.12, 0.25, z * 0.42), Vector3(0.12, 0.3, z * 0.39)], 0.015, steel(), false)


## Brenner-Bohrer: Bohrturm mit Schnecke auf Erdhügel
static func burner_drill(r: Node3D, p: Dictionary) -> void:
	cb(r, Vector3(1.9, 0.1, 1.9), dirt(), Vector3(0, 0.05, 0), 0.05)
	cb(r, Vector3(1.4, 0.14, 1.3), hull(), Vector3(-0.15, 0.17, -0.1), 0.04)
	M.box(r, Vector3(1.2, 0.02, 0.06), SF.hazard(), Vector3(-0.15, 0.25, 0.5))
	# Bohrturm (Fachwerk) mit Seilrolle
	F.lattice(r, Vector3(-0.15, 0.24, -0.25), 0.5, 0.42, 1.65)
	cb(r, Vector3(0.6, 0.12, 0.5), dk(), Vector3(-0.15, 1.94, -0.25), 0.02)
	cy(r, 0.16, 0.16, 0.08, steel(), Vector3(-0.15, 2.08, -0.25), Vector3(PI * 0.5, 0, 0), 16)
	F.pipe(r, [Vector3(-0.15, 2.22, -0.25), Vector3(0.15, 2.0, -0.1), Vector3(0.15, 1.0, -0.1)], 0.012, M.paint(Color(0.1, 0.1, 0.1)), false)
	# Schnecke (dreht sich)
	var spin := Node3D.new()
	spin.position = Vector3(0.15, 0, -0.1)
	r.add_child(spin)
	cy(spin, 0.05, 0.05, 1.1, steel(), Vector3(0, 0.6, 0), Vector3.ZERO, 8)
	cy(spin, 0.13, 0.13, 0.18, dk(), Vector3(0, 1.08, 0), Vector3.ZERO, 12)
	for k in 14:
		var y := 0.05 + k * 0.065
		var w := lerpf(0.12, 0.3, clampf(y / 0.8, 0.0, 1.0))
		M.box(spin, Vector3(w * 2.0, 0.025, 0.09), steel(), Vector3(0, y, 0), Vector3(0.25, k * 0.5, 0))
	cy(spin, 0.0, 0.08, 0.16, steel(), Vector3(0, -0.02, 0), Vector3(PI, 0, 0), 8)
	p["spin"] = spin
	# Bohrloch-Erde
	for k in 6:
		var a := k * 1.1
		M.sphere(r, 0.09 + 0.03 * (k % 3), dirt(), Vector3(0.15 + cos(a) * 0.32, 0.1, -0.1 + sin(a) * 0.32), Vector3(1, 0.5, 1))
	# Brennstoffkasten mit Glut, Warnschild und Schornstein
	cb(r, Vector3(0.5, 0.5, 0.45), hull(), Vector3(-0.6, 0.49, 0.5), 0.04)
	var fire := fire_mat()
	M.box(r, Vector3(0.02, 0.12, 0.26), fire, Vector3(-0.345, 0.45, 0.5))
	M.box(r, Vector3(0.12, 0.12, 0.02), M.paint(YEL), Vector3(-0.6, 0.6, 0.73))
	M.box(r, Vector3(0.04, 0.06, 0.01), M.paint(Color(0.05, 0.05, 0.05)), Vector3(-0.6, 0.6, 0.745))
	cy(r, 0.05, 0.06, 0.6, dk(), Vector3(-0.75, 1.0, 0.4), Vector3.ZERO, 10)
	p["glow_mat"] = fire
	p["smoke"] = M.particles(r, Vector3(-0.75, 1.35, 0.4), "smoke")
	p["light"] = M.light(r, Vector3(-0.2, 0.5, 0.6), ORANGE, 3.0)
	# Trichter + Rutsche nach vorne (+X)
	cb(r, Vector3(0.36, 0.3, 0.36), hull(), Vector3(0.62, 0.5, -0.55), 0.03)
	cy(r, 0.22, 0.12, 0.2, dk(), Vector3(0.62, 0.75, -0.55), Vector3(0, PI / 4, 0), 4)
	for k in 5:
		M.sphere(r, 0.05, M.paint(Color(0.08, 0.08, 0.08)), Vector3(0.58 + (k % 2) * 0.07, 0.83, -0.6 + k * 0.03))
	SF.out_port(r, 2, 0.85, 0.34)


## Elektrischer Bohrer: Portal mit leuchtendem Bohrkern
static func electric_drill(r: Node3D, p: Dictionary) -> void:
	F.plate(r, 2.92, 2.92, 0.16)
	cb(r, Vector3(1.4, 0.12, 1.4), dk(), Vector3(0, 0.22, 0), 0.04)
	M.box(r, Vector3(0.9, 0.02, 0.9), M.emissive(Color(0.15, 0.5, 0.65), 0.25), Vector3(0, 0.29, 0))
	# zwei Portalrahmen mit Querträger
	for z in [-1, 1]:
		for x in [-1, 1]:
			cb(r, Vector3(0.22, 1.9, 0.22), hull(), Vector3(x * 0.95, 1.1, z * 0.85), 0.04)
			M.box(r, Vector3(0.24, 0.3, 0.24), SF.hazard(), Vector3(x * 0.95, 0.32, z * 0.85))
		cb(r, Vector3(2.2, 0.26, 0.26), hull(), Vector3(0, 2.1, z * 0.85), 0.05)
		for k in 5:
			F.beam(r, Vector3(-0.85 + k * 0.4, 1.98, z * 0.85 + z * 0.14), Vector3(-0.65 + k * 0.4, 2.22, z * 0.85 + z * 0.14), 0.03, dk())
	cb(r, Vector3(0.6, 0.3, 2.0), dk(), Vector3(0, 2.1, 0), 0.05)
	cb(r, Vector3(0.55, 0.45, 0.55), hull(), Vector3(0, 1.85, 0), 0.06)
	# Leiter an einer Stütze
	for k in 8:
		M.box(r, Vector3(0.02, 0.02, 0.18), yellow(), Vector3(-1.08, 0.4 + k * 0.18, 0.85))
	for z in [-0.09, 0.09]:
		M.box(r, Vector3(0.02, 1.5, 0.02), yellow(), Vector3(-1.08, 1.05, 0.85 + z))
	# Bohrkern (dreht sich): Spirale mit Cyan-Glühen
	var spin := Node3D.new()
	r.add_child(spin)
	cy(spin, 0.18, 0.22, 0.4, dk(), Vector3(0, 1.5, 0), Vector3.ZERO, 12)
	for k in 9:
		F.tor(spin, 0.12, 0.2, glow(CYAN, 2.4), Vector3(0, 1.25 - k * 0.09, 0), Vector3(0.15, k * 0.6, 0.1), 16)
	cy(spin, 0.06, 0.06, 1.0, steel(), Vector3(0, 0.85, 0), Vector3.ZERO, 8)
	cy(spin, 0.0, 0.14, 0.3, M.emissive(CYAN, 1.2), Vector3(0, 0.38, 0), Vector3(PI, 0, 0), 10)
	p["spin"] = spin
	# Steuerkästen
	for q in [Vector3(-1.15, 0.16, -0.25), Vector3(0.6, 0.16, -1.2)]:
		cb(r, Vector3(0.45, 0.45, 0.4), hull(), q + Vector3(0, 0.22, 0), 0.04)
		SF.display(r, q + Vector3(0.24, 0.3, 0), PI * 0.5, 0.24, 0.16)
	var lamp := M.emissive_unique(Color(0.3, 1.0, 0.4), 3.0)
	M.box(r, Vector3(0.1, 0.1, 0.1), lamp, Vector3(0.95, 2.3, -0.85))
	p["lamp"] = lamp
	SF.out_port(r, 3, 1.38, 0.4)


## Steinofen: gemauerter Kuppelofen mit Glut, Schornstein, Rutsche
static func furnace(r: Node3D, p: Dictionary) -> void:
	var stone := M.masonry()
	cb(r, Vector3(1.85, 0.12, 1.85), M.concrete(), Vector3(0, 0.06, 0), 0.04)
	cb(r, Vector3(1.4, 0.85, 1.4), stone, Vector3(-0.05, 0.54, 0), 0.08)
	# gewölbte Haube (Halbzylinder)
	var vault := cy(r, 0.7, 0.7, 1.4, stone, Vector3(-0.05, 0.96, 0), Vector3(PI * 0.5, 0, 0), 20)
	vault.scale = Vector3(1.0, 1.0, 0.75)
	cb(r, Vector3(0.6, 0.9, 1.0), stone, Vector3(-0.05, 1.2, 0), 0.1)
	# Metall-Abdeckung mit Glutschlitz
	cb(r, Vector3(0.55, 0.14, 0.7), dk(), Vector3(-0.05, 1.68, 0), 0.03)
	var fire := fire_mat()
	M.box(r, Vector3(0.02, 0.06, 0.3), fire, Vector3(0.23, 1.6, 0.2))
	# Schornstein
	cy(r, 0.16, 0.19, 0.55, dk(), Vector3(-0.1, 2.0, 0), Vector3.ZERO, 14)
	cy(r, 0.2, 0.2, 0.06, dk(), Vector3(-0.1, 2.28, 0), Vector3.ZERO, 14)
	cy(r, 0.12, 0.12, 0.02, M.paint(Color(0.03, 0.03, 0.03)), Vector3(-0.1, 2.31, 0), Vector3.ZERO, 12)
	# Feuerbogen vorne (+Z, zum Betrachter)
	cb(r, Vector3(0.62, 0.62, 0.1), stone, Vector3(-0.15, 0.48, 0.72), 0.04)
	cy(r, 0.24, 0.24, 0.12, fire, Vector3(-0.15, 0.6, 0.72), Vector3(PI * 0.5, 0, 0), 16)
	M.box(r, Vector3(0.48, 0.28, 0.12), fire, Vector3(-0.15, 0.4, 0.72))
	cb(r, Vector3(0.5, 0.06, 0.3), dk(), Vector3(-0.15, 0.16, 0.88), 0.02)
	for k in 6:
		M.sphere(r, 0.05, M.paint(Color(0.1, 0.1, 0.1)), Vector3(-0.32 + k * 0.07, 0.22, 0.84 + (k % 2) * 0.06))
	p["glow_mat"] = fire
	p["fire"] = M.particles(r, Vector3(-0.1, 2.35, 0), "fire")
	p["smoke"] = M.particles(r, Vector3(-0.1, 2.45, 0), "smoke")
	p["light"] = M.light(r, Vector3(-0.15, 0.5, 1.2), ORANGE, 4.0)
	# Rutsche nach +X
	cb(r, Vector3(0.36, 0.5, 0.56), stone, Vector3(0.75, 0.31, out_z(2)), 0.03)
	M.box(r, Vector3(0.5, 0.04, 0.4), dk(), Vector3(0.88, 0.16, out_z(2)), Vector3(0, 0, -0.35))


## Montagemaschine (Assembling Machine 1)
static func assembler(r: Node3D, p: Dictionary) -> void:
	F.plate(r, 2.92, 2.92, 0.14, false)
	# Hauptblock mit Eckpfeilern und Tunnelbögen an allen Seiten
	cb(r, Vector3(2.0, 1.2, 2.0), hull(), Vector3(0, 0.74, 0), 0.08)
	for x in [-1, 1]:
		for z in [-1, 1]:
			cb(r, Vector3(0.6, 1.45, 0.6), hull(), Vector3(x * 1.1, 0.86, z * 1.1), 0.08)
			cb(r, Vector3(0.64, 0.1, 0.64), dk(), Vector3(x * 1.1, 1.6, z * 1.1), 0.03)
			for f in [Vector3(x, 0, 0), Vector3(0, 0, z)]:
				M.box(r, Vector3(0.02 + absf(f.z) * 0.36, 0.06, 0.02 + absf(f.x) * 0.36), glow(CYAN, 2.5), Vector3(x * 1.1, 1.05, z * 1.1) + f * 0.31)
	for f in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
		var side := Vector3(-f.z, 0, f.x)
		var c: Vector3 = f * 1.02
		cb(r, Vector3(0.12 + absf(f.z) * 0.85, 0.75, 0.12 + absf(f.x) * 0.85), dk(), c + Vector3(0, 0.52, 0), 0.04)
		M.box(r, Vector3(0.14 + absf(f.z) * 0.62, 0.42, 0.14 + absf(f.x) * 0.62), M.paint(Color(0.03, 0.03, 0.04)), c + f * 0.01 + Vector3(0, 0.4, 0))
		M.box(r, Vector3(0.15 + absf(f.z) * 0.62, 0.035, 0.15 + absf(f.x) * 0.62), glow(CYAN, 2.0), c + f * 0.02 + Vector3(0, 0.66, 0))
		M.box(r, Vector3(0.15 + absf(f.z) * 0.7, 0.05, 0.15 + absf(f.x) * 0.7), SF.hazard(), c + f * 0.02 + Vector3(0, 0.8, 0))
		F.conveyor(r, c + Vector3(0, 0.22, 0), c + f * 0.42 + Vector3(0, 0.22, 0), 0.5)
	# Dach mit Roboterarmen (Drehgestell)
	cb(r, Vector3(1.4, 0.18, 1.4), dk(), Vector3(0, 1.42, 0), 0.04)
	var spin := Node3D.new()
	spin.position = Vector3(0, 1.5, 0)
	r.add_child(spin)
	for k in 2:
		SF.robot_arm(spin, Vector3(cos(k * PI) * 0.45, 0, sin(k * PI) * 0.45), -k * PI + PI, 0.6)
	cb(spin, Vector3(0.36, 0.2, 0.36), hull(), Vector3(0, 0.1, 0), 0.04)
	M.box(spin, Vector3(0.24, 0.03, 0.24), glow(CYAN, 2.5), Vector3(0, 0.21, 0))
	p["spin"] = spin
	var icon := Sprite3D.new()
	icon.pixel_size = 0.012
	icon.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	icon.position = Vector3(0, 2.4, 0)
	r.add_child(icon)
	p["icon"] = icon
	var lamp := M.emissive_unique(Color(0.3, 1.0, 0.4), 3.0)
	M.box(r, Vector3(0.1, 0.1, 0.1), lamp, Vector3(1.1, 1.7, -1.1))
	p["lamp"] = lamp


## Forschungslabor: geodätische Glaskuppel auf achteckigem Sockel
static func lab(r: Node3D, p: Dictionary) -> void:
	cy(r, 1.42, 1.48, 0.42, dk(), Vector3(0, 0.21, 0), Vector3(0, PI / 8, 0), 8)
	cy(r, 1.3, 1.42, 0.1, hull(), Vector3(0, 0.47, 0), Vector3(0, PI / 8, 0), 8)
	for k in 8:
		var a := k * TAU / 8 + PI / 8
		var d := Vector3(cos(a), 0, sin(a))
		cb(r, Vector3(0.18, 0.4, 0.5), hull(), d * 1.38 + Vector3(0, 0.22, 0), 0.03, Vector3(0, -a, 0))
		M.box(r, Vector3(0.03, 0.06, 0.2), glow(CYAN, 2.5), d * 1.45 + Vector3(0, 0.3, 0), Vector3(0, -a, 0))
		M.box(r, Vector3(0.03, 0.05, 0.35), SF.hazard(), d * 1.37 + Vector3(0, 0.45, 0), Vector3(0, -a + PI / 8, 0))
	# Kuppel mit Rippen
	var dome := M.sphere(r, 1.15, F.glass(Color(0.55, 0.8, 1.0), 0.22), Vector3(0, 0.5, 0), Vector3.ONE, true)
	for k in 10:
		var a := k * TAU / 10
		var rib := Node3D.new()
		rib.position = Vector3(0, 0.5, 0)
		rib.rotation.y = a
		r.add_child(rib)
		var t := TorusMesh.new()
		t.inner_radius = 1.13
		t.outer_radius = 1.17
		t.rings = 24
		t.ring_segments = 4
		var mi := M.add(rib, t, dk(), Vector3.ZERO, Vector3(PI * 0.5, 0, 0))
	for y in [0.35, 0.7, 0.98]:
		var rr := sqrt(maxf(1.15 * 1.15 - y * y, 0.01))
		F.tor(r, rr - 0.02, rr + 0.02, dk(), Vector3(0, 0.5 + y, 0), Vector3.ZERO, 32)
	# Kern mit Hologramm-Ringen (dreht sich)
	var glow_m := M.emissive_unique(PURPLE, 1.0)
	var core := Node3D.new()
	core.position = Vector3(0, 1.0, 0)
	r.add_child(core)
	M.sphere(core, 0.14, glow_m)
	for k in 3:
		F.tor(core, 0.3 + k * 0.12, 0.33 + k * 0.12, glow(PURPLE if k != 1 else CYAN, 2.0), Vector3.ZERO, Vector3(0.6 * (k - 1), k * 0.7, 0.35), 32)
	cy(r, 0.3, 0.4, 0.35, dk(), Vector3(0, 0.7, 0), Vector3.ZERO, 12)
	p["spin"] = core
	p["glow_mat"] = glow_m
	# Treppe vorne und Schornsteine
	F.stairs(r, Vector3(1.05, 0.0, 0.9), PI * 0.25, 5, 0.35)
	for q in [Vector3(-0.95, 0.5, -0.95), Vector3(0.95, 0.5, -0.95)]:
		cy(r, 0.08, 0.09, 0.35, dk(), q + Vector3(0, 0.17, 0), Vector3.ZERO, 10)
	M.particles(r, Vector3(-0.95, 0.9, -0.95), "smoke")
	p["light"] = M.light(r, Vector3(0, 1.2, 0), PURPLE, 4.0)


## Kohlegenerator (Boiler-Optik): liegender Kessel mit Feuerfenster, Rohren und Schwungrad (2 × 3)
static func generator(r: Node3D, p: Dictionary) -> void:
	cb(r, Vector3(1.9, 0.16, 2.9), dk(), Vector3(0, 0.08, 0), 0.05)
	for z in [-1.35, 1.35]:
		M.box(r, Vector3(1.8, 0.02, 0.08), SF.hazard(), Vector3(0, 0.17, z))
	# Kessel
	var tank := M.metal(Color(0.5, 0.52, 0.55), 0.8, 0.35)
	cy(r, 0.6, 0.6, 2.0, tank, Vector3(0, 0.85, -0.1), Vector3(PI * 0.5, 0, 0), 24)
	for z in [-0.9, -0.3, 0.3, 0.85]:
		cy(r, 0.62, 0.62, 0.08, copper(), Vector3(0, 0.85, z - 0.1), Vector3(PI * 0.5, 0, 0), 24)
	M.sphere(r, 0.6, tank, Vector3(0, 0.85, 0.9), Vector3(1, 1, 0.45))
	M.sphere(r, 0.6, tank, Vector3(0, 0.85, -1.1), Vector3(1, 1, 0.45))
	for k in 4:
		cb(r, Vector3(1.0, 0.3, 0.18), dk(), Vector3(0, 0.25, -0.95 + k * 0.6), 0.03)
	# Feuerfenster (orange) auf der Seite
	var fire := fire_mat()
	cb(r, Vector3(0.1, 0.42, 0.55), dk(), Vector3(0.6, 0.9, 0.0), 0.04)
	M.box(r, Vector3(0.03, 0.3, 0.42), fire, Vector3(0.65, 0.9, 0.0))
	SF.display(r, Vector3(0.62, 1.1, -0.6), PI * 0.5, 0.2, 0.12)
	p["glow_mat"] = fire
	# Schornstein oben
	cy(r, 0.12, 0.14, 0.7, steel(), Vector3(-0.1, 1.75, -0.4), Vector3.ZERO, 12)
	cy(r, 0.15, 0.15, 0.08, copper(), Vector3(-0.1, 1.95, -0.4), Vector3.ZERO, 12)
	p["smoke"] = M.particles(r, Vector3(-0.1, 2.15, -0.4), "smoke")
	# Rohrbögen
	var pm := M.metal(Color(0.58, 0.6, 0.64), 0.8, 0.3)
	F.pipe(r, [Vector3(-0.55, 0.3, -1.3), Vector3(-0.55, 1.25, -1.3), Vector3(-0.55, 1.25, -0.6), Vector3(-0.3, 1.35, -0.6)], 0.08, pm)
	F.pipe(r, [Vector3(0.55, 0.3, 1.25), Vector3(0.55, 0.65, 1.25), Vector3(0.45, 0.65, 0.95)], 0.08, pm)
	F.pipe(r, [Vector3(-0.6, 0.3, 0.6), Vector3(-0.6, 0.6, 0.6)], 0.07, copper())
	# Schwungrad (dreht sich um Z)
	var wheel := Node3D.new()
	wheel.position = Vector3(-0.72, 0.8, 0.9)
	wheel.rotation.y = PI * 0.5
	r.add_child(wheel)
	cy(wheel, 0.36, 0.36, 0.07, dk(), Vector3.ZERO, Vector3(PI * 0.5, 0, 0), 20)
	for k in 3:
		M.box(wheel, Vector3(0.62, 0.05, 0.04), copper(), Vector3(0, 0, 0.05), Vector3(0, 0, k * PI / 3))
	p["wheel"] = wheel
	p["light"] = M.light(r, Vector3(1.0, 0.9, 0), ORANGE, 3.0)


## Dampfkessel (Wärmetauscher-Optik, 2 × 2)
static func boiler(r: Node3D, p: Dictionary) -> void:
	cb(r, Vector3(1.9, 0.18, 1.9), dk(), Vector3(0, 0.09, 0), 0.05)
	cb(r, Vector3(1.3, 0.95, 1.1), hull(), Vector3(-0.1, 0.65, -0.15), 0.06)
	# Lamellenpaket
	for k in 9:
		cb(r, Vector3(0.05, 0.85, 0.95), steel(), Vector3(-0.6 + k * 0.125, 1.05, -0.15), 0.015)
	cb(r, Vector3(1.4, 0.1, 1.15), dk(), Vector3(-0.1, 1.5, -0.15), 0.03)
	# Kupferrohre über die Oberseite
	for z in [-0.6, 0.3]:
		F.pipe(r, [Vector3(-0.85, 0.5, z), Vector3(-0.85, 1.6, z), Vector3(0.65, 1.6, z), Vector3(0.65, 0.5, z)], 0.07, M.metal(Color(0.58, 0.6, 0.64), 0.8, 0.3))
		cy(r, 0.08, 0.08, 0.3, copper(), Vector3(-0.1, 1.6, z), Vector3(0, 0, PI * 0.5), 12)
	# Feuerraum vorne mit Glut
	var fire := fire_mat()
	cb(r, Vector3(0.9, 0.4, 0.3), dk(), Vector3(-0.15, 0.38, 0.6), 0.03)
	M.box(r, Vector3(0.6, 0.14, 0.02), fire, Vector3(-0.15, 0.38, 0.76))
	cy(r, 0.08, 0.1, 1.2, dk(), Vector3(-0.75, 1.0, 0.65), Vector3.ZERO, 10)
	p["glow_mat"] = fire
	p["smoke"] = M.particles(r, Vector3(-0.75, 1.65, 0.65), "smoke")
	p["light"] = M.light(r, Vector3(-0.15, 0.5, 1.2), ORANGE, 3.0)
	cy(r, 0.14, 0.16, 0.25, steel(), Vector3(0.4, 1.7, -0.15), Vector3.ZERO, 12)
	p["steam"] = M.particles(r, Vector3(0.4, 1.9, -0.15), "smoke")
	flange(r, Vector3(0.88, 0.4, out_z(2)), true, Color(0.85, 0.85, 0.88))
	flange(r, Vector3(-0.88, 0.3, out_z(2)), true, Color(0.3, 0.5, 0.85))
	for side in [-1.0, 1.0]:
		flange(r, Vector3(-0.5, 0.3, 0.88 * side), false, Color(0.3, 0.5, 0.85))


## Dampfturbine (3 × 2)
static func steam_engine(r: Node3D, p: Dictionary) -> void:
	cb(r, Vector3(2.9, 0.16, 1.9), dk(), Vector3(0, 0.08, 0), 0.05)
	M.box(r, Vector3(2.7, 0.02, 0.08), SF.hazard(), Vector3(0, 0.17, 0.86))
	for x in [-0.9, 0.0, 0.9]:
		cb(r, Vector3(0.3, 0.35, 1.0), dk(), Vector3(x, 0.33, -0.1), 0.03)
	# Turbinengehäuse liegend entlang X
	cy(r, 0.5, 0.5, 1.4, hull(), Vector3(0.1, 0.85, -0.1), Vector3(0, 0, PI * 0.5), 24)
	cy(r, 0.52, 0.42, 0.4, hull(), Vector3(-0.8, 0.85, -0.1), Vector3(0, 0, PI * 0.5), 24)
	for k in 6:
		F.tor(r, 0.43, 0.53, glow(CYAN, 1.1), Vector3(0.25 + k * 0.1, 0.85, -0.1), Vector3(0, 0, PI * 0.5), 24)
	cy(r, 0.54, 0.54, 0.08, dk(), Vector3(-0.15, 0.85, -0.1), Vector3(0, 0, PI * 0.5), 24)
	cy(r, 0.54, 0.54, 0.08, dk(), Vector3(0.85, 0.85, -0.1), Vector3(0, 0, PI * 0.5), 24)
	# Ansaug-Lüfter vorne (dreht sich)
	cy(r, 0.4, 0.42, 0.12, dk(), Vector3(-1.05, 0.85, -0.1), Vector3(0, 0, PI * 0.5), 20)
	var wheel := Node3D.new()
	wheel.position = Vector3(-1.12, 0.85, -0.1)
	wheel.rotation.y = PI * 0.5
	r.add_child(wheel)
	for k in 8:
		M.box(wheel, Vector3(0.06, 0.34, 0.02), steel(), Vector3(0, 0.17, 0), Vector3(0, 0, k * TAU / 8)).position = Vector3(cos(k * TAU / 8 + PI * 0.5) * 0.17, sin(k * TAU / 8 + PI * 0.5) * 0.17, 0)
	cy(wheel, 0.08, 0.08, 0.06, dk(), Vector3.ZERO, Vector3(PI * 0.5, 0, 0), 12)
	p["wheel"] = wheel
	# Kolbenstange (bewegt sich mit)
	var rod := Node3D.new()
	rod.position = Vector3(0.6, 0.38, 0.55)
	r.add_child(rod)
	cy(rod, 0.05, 0.05, 0.6, steel(), Vector3.ZERO, Vector3(0, 0, PI * 0.5), 8)
	p["rod"] = rod
	# Dampfleitung oben + Bedienpult
	F.pipe(r, [Vector3(-0.7, 1.3, -0.1), Vector3(-0.7, 1.55, -0.1), Vector3(0.7, 1.55, -0.1), Vector3(0.7, 1.3, -0.1)], 0.08, M.metal(Color(0.58, 0.6, 0.64), 0.8, 0.3))
	cb(r, Vector3(0.4, 0.45, 0.3), hull(), Vector3(1.05, 0.38, 0.55), 0.04)
	SF.display(r, Vector3(1.05, 0.5, 0.71), 0.0, 0.26, 0.16, -0.3)
	p["steam"] = M.particles(r, Vector3(-0.3, 1.2, -0.35), "smoke")
	p["light"] = M.light(r, Vector3(0, 1.4, 0), Color(0.6, 0.8, 1.0), 3.0)
	flange(r, Vector3(1.38, 0.5, out_z(2)), true, Color(0.85, 0.85, 0.88))
	flange(r, Vector3(-1.38, 0.5, out_z(2)), true, Color(0.85, 0.85, 0.88))


## Solarpanel: großes Modulfeld auf A-Gestell
static func solar(r: Node3D, p: Dictionary) -> void:
	cb(r, Vector3(2.4, 0.12, 2.0), dk(), Vector3(0, 0.06, 0), 0.04)
	for z in [-0.8, 0.8]:
		F.beam(r, Vector3(-0.8, 0.12, z), Vector3(-0.1, 1.3, z), 0.12, hull())
		F.beam(r, Vector3(0.5, 0.12, z), Vector3(-0.1, 1.3, z), 0.12, hull())
		cy(r, 0.12, 0.12, 0.14, dk(), Vector3(-0.1, 1.3, z), Vector3(PI * 0.5, 0, 0), 14)
	var panel := Node3D.new()
	panel.position = Vector3(-0.1, 1.32, 0)
	panel.rotation.z = -0.55
	r.add_child(panel)
	cb(panel, Vector3(2.0, 0.08, 2.85), hull(), Vector3.ZERO, 0.03)
	var cell := StandardMaterial3D.new()
	cell.albedo_color = Color(0.06, 0.12, 0.3)
	cell.metallic = 0.6
	cell.roughness = 0.12
	cell.emission_enabled = true
	cell.emission = Color(0.04, 0.1, 0.25)
	for i in 3:
		for j in 4:
			cb(panel, Vector3(0.6, 0.02, 0.66), cell, Vector3(-0.64 + i * 0.64, 0.05, -1.03 + j * 0.69), 0.01)
			for g in 2:
				M.box(panel, Vector3(0.6, 0.025, 0.01), M.paint(Color(0.4, 0.45, 0.55)), Vector3(-0.64 + i * 0.64, 0.055, -1.03 + j * 0.69 - 0.11 + g * 0.22))
	# Wechselrichter mit Display und Kabeln
	cb(r, Vector3(0.45, 0.4, 0.35), hull(), Vector3(0.85, 0.32, 0.55), 0.04)
	SF.display(r, Vector3(1.08, 0.35, 0.55), PI * 0.5, 0.22, 0.14)
	F.pipe(r, [Vector3(0.65, 0.2, 0.55), Vector3(0.3, 0.2, 0.55), Vector3(0.1, 0.9, 0.55)], 0.025, glow(CYAN, 1.5), false)


## Strommast (mittel): Stahlmast mit Querträger und leuchtenden Isolatoren
static func pole(r: Node3D, p: Dictionary) -> void:
	cb(r, Vector3(0.36, 0.14, 0.36), dk(), Vector3(0, 0.07, 0), 0.03)
	M.box(r, Vector3(0.3, 0.3, 0.3), SF.hazard(), Vector3(0, 0.3, 0))
	cb(r, Vector3(0.16, 1.9, 0.16), hull(), Vector3(0, 1.3, 0), 0.03)
	cb(r, Vector3(0.22, 0.3, 0.14), dk(), Vector3(0, 1.4, 0.1), 0.02)
	M.box(r, Vector3(0.1, 0.06, 0.01), glow(CYAN, 2.0), Vector3(0, 1.45, 0.175))
	cb(r, Vector3(0.9, 0.08, 0.1), dk(), Vector3(0, 2.2, 0), 0.02)
	for x in [-0.36, 0.36]:
		for k in 3:
			F.tor(r, 0.02, 0.055, glow(CYAN, 2.0), Vector3(x, 2.25 + k * 0.035, 0), Vector3.ZERO, 12)
		cy(r, 0.02, 0.02, 0.14, dk(), Vector3(x, 2.28, 0), Vector3.ZERO, 6)
	cy(r, 0.012, 0.012, 0.35, dk(), Vector3(0, 2.4, 0), Vector3.ZERO, 6)


## Radarstation: Schüssel mit Cyan-Ringen auf achteckigem Sockel (2 × 2)
static func radar(r: Node3D, p: Dictionary) -> void:
	oct_base(r, 0.92, 0.32)
	cy(r, 0.4, 0.5, 0.2, hull(), Vector3(0, 0.5, 0), Vector3.ZERO, 16)
	var head := Node3D.new()
	head.position = Vector3(0, 0.6, 0)
	r.add_child(head)
	cb(head, Vector3(0.4, 0.5, 0.35), dk(), Vector3(0, 0.25, 0), 0.04)
	for z in [-1, 1]:
		cb(head, Vector3(0.12, 0.6, 0.1), hull(), Vector3(0.0, 0.45, z * 0.2), 0.03, Vector3(0, 0, -0.3))
	var dish := Node3D.new()
	dish.position = Vector3(0.15, 0.95, 0)
	dish.rotation.z = -0.55
	head.add_child(dish)
	var s := SphereMesh.new()
	s.radius = 0.6
	s.height = 0.35
	s.is_hemisphere = true
	s.radial_segments = 24
	var d := M.add(dish, s, hull(), Vector3.ZERO, Vector3(0, 0, PI * 0.5))
	d.scale = Vector3(0.45, 1, 1)
	for k in 3:
		F.tor(dish, 0.18 + k * 0.14, 0.21 + k * 0.14, glow(CYAN, 2.5), Vector3(0.06, 0, 0), Vector3(0, 0, PI * 0.5), 24)
	cy(dish, 0.03, 0.03, 0.4, dk(), Vector3(0.25, 0, 0), Vector3(0, 0, PI * 0.5), 8)
	M.sphere(dish, 0.05, glow(CYAN, 3.0), Vector3(0.45, 0, 0))
	# Hologramm-Fächer
	var q := QuadMesh.new()
	q.size = Vector2(0.8, 0.6)
	var fan := M.add(dish, q, F.holo_mat(CYAN), Vector3(0.6, 0.25, 0.3), Vector3(0, -0.6, 0), false)
	fan.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p["head"] = head


## Offshore-Pumpe
static func offshore_pump(r: Node3D, p: Dictionary) -> void:
	cb(r, Vector3(0.9, 0.16, 0.9), dk(), Vector3(-0.05, 0.08, 0), 0.03)
	cy(r, 0.24, 0.24, 0.55, hull(), Vector3(-0.15, 0.45, 0), Vector3(0, 0, PI * 0.5), 18)
	for k in 4:
		F.tor(r, 0.2, 0.25, glow(CYAN, 2.0), Vector3(-0.3 + k * 0.07, 0.45, 0), Vector3(0, 0, PI * 0.5), 18)
	cb(r, Vector3(0.25, 0.25, 0.3), dk(), Vector3(-0.15, 0.78, 0), 0.03)
	SF.display(r, Vector3(-0.15, 0.82, 0.16), 0.0, 0.14, 0.1)
	# Lüftergitter am Ende (dreht sich)
	var rotor := Node3D.new()
	rotor.position = Vector3(-0.45, 0.45, 0)
	rotor.rotation.z = PI * 0.5
	r.add_child(rotor)
	cy(rotor, 0.22, 0.22, 0.05, dk(), Vector3.ZERO, Vector3.ZERO, 18)
	for k in 6:
		M.box(rotor, Vector3(0.38, 0.06, 0.03), steel(), Vector3(0, -0.03, 0), Vector3(0, k * PI / 6, 0))
	p["spin"] = rotor
	# Ausleger mit Ansaugrohr übers Wasser
	cb(r, Vector3(0.8, 0.1, 0.18), hull(), Vector3(0.42, 0.6, 0), 0.02)
	cy(r, 0.1, 0.1, 0.9, M.metal(Color(0.58, 0.6, 0.64), 0.8, 0.3), Vector3(0.82, 0.12, 0), Vector3.ZERO, 12)
	cy(r, 0.15, 0.15, 0.08, dk(), Vector3(0.82, -0.3, 0), Vector3.ZERO, 12)
	p["water_fx"] = M.particles(r, Vector3(0.82, 0.05, 0), "smoke")
	for side in [-1.0, 1.0]:
		flange(r, Vector3(-0.15, 0.3, 0.42 * side), false)
	flange(r, Vector3(-0.5, 0.25, 0), true)


## Pumpjack (3 × 3)
static func pumpjack(r: Node3D, p: Dictionary) -> void:
	cb(r, Vector3(2.4, 0.14, 1.4), dk(), Vector3(0, 0.07, 0), 0.04)
	M.box(r, Vector3(2.2, 0.02, 0.07), SF.hazard(), Vector3(0, 0.15, 0.62))
	# A-Gerüst (Fachwerk)
	for z in [-0.25, 0.25]:
		F.beam(r, Vector3(-0.35, 0.14, z), Vector3(0.0, 1.75, z * 0.4), 0.08, dk())
		F.beam(r, Vector3(0.35, 0.14, z), Vector3(0.0, 1.75, z * 0.4), 0.08, dk())
		for k in 4:
			var y := 0.35 + k * 0.35
			var w := 0.35 * (1.0 - (y - 0.14) / 1.61)
			F.beam(r, Vector3(-w, y, z * (1.0 - (y / 1.75) * 0.6)), Vector3(w, y + 0.3, z * (1.0 - ((y + 0.3) / 1.75) * 0.6)), 0.03, dk())
	cb(r, Vector3(0.4, 0.06, 0.6), yellow(), Vector3(0, 0.8, 0), 0.02)
	# Balancier mit Pferdekopf
	var beam := Node3D.new()
	beam.position = Vector3(0, 1.8, 0)
	r.add_child(beam)
	cb(beam, Vector3(2.2, 0.18, 0.18), hull(), Vector3.ZERO, 0.04)
	var head := cy(beam, 0.42, 0.42, 0.2, dk(), Vector3(1.05, -0.12, 0), Vector3(PI * 0.5, 0, 0), 16)
	head.scale = Vector3(0.55, 1, 1)
	cb(beam, Vector3(0.34, 0.34, 0.26), dk(), Vector3(-1.0, -0.1, 0), 0.04)
	cy(beam, 0.12, 0.12, 0.3, steel(), Vector3.ZERO, Vector3(PI * 0.5, 0, 0), 12)
	F.pipe(beam, [Vector3(1.28, -0.1, 0), Vector3(1.3, -1.55, 0)], 0.015, M.paint(Color(0.1, 0.1, 0.1)), false)
	p["beam"] = beam
	# Getriebe/Motor mit Kurbel
	cb(r, Vector3(0.6, 0.55, 0.5), hull(), Vector3(-0.85, 0.42, 0.25), 0.05)
	SF.display(r, Vector3(-0.85, 0.5, 0.51), 0.0, 0.24, 0.14)
	var crank := Node3D.new()
	crank.position = Vector3(-0.9, 0.6, 0.55)
	r.add_child(crank)
	cb(crank, Vector3(0.55, 0.12, 0.08), yellow(), Vector3(0.15, 0, 0), 0.02)
	p["crank"] = crank
	# Bohrlochkopf mit Rohren
	cy(r, 0.1, 0.12, 0.35, dk(), Vector3(1.3, 0.3, 0), Vector3.ZERO, 12)
	F.pipe(r, [Vector3(1.3, 0.3, 0), Vector3(1.3, 0.3, 0.5), Vector3(1.38, 0.3, 0.5)], 0.06, M.metal(Color(0.3, 0.3, 0.32), 0.6, 0.4))


## Ölraffinerie (5 × 5): Destillationskolonnen, Laufstege, bunte Rohre
static func refinery(r: Node3D, p: Dictionary) -> void:
	F.plate(r, 4.9, 4.9, 0.2)
	for x in [-1, 1]:
		for z in [-1, 1]:
			cb(r, Vector3(0.5, 0.3, 0.5), dk(), Vector3(x * 2.2, 0.35, z * 2.2), 0.04)
	# zwei große Kolonnen mit Laufstegringen
	for q in [Vector3(-0.8, 0.2, -0.6), Vector3(0.5, 0.2, -1.2)]:
		cy(r, 0.48, 0.5, 3.0, hull(), q + Vector3(0, 1.5, 0), Vector3.ZERO, 20)
		M.sphere(r, 0.48, hull(), q + Vector3(0, 3.0, 0), Vector3(1, 0.5, 1))
		for y in [0.9, 1.8, 2.6]:
			cy(r, 0.75, 0.75, 0.05, dk(), q + Vector3(0, y, 0), Vector3.ZERO, 20)
			F.tor(r, 0.73, 0.77, M.metal(YEL, 0.5, 0.4), q + Vector3(0, y + 0.22, 0), Vector3.ZERO, 24)
			for k in 8:
				M.box(r, Vector3(0.02, 0.22, 0.02), M.metal(YEL, 0.5, 0.4), q + Vector3(cos(k * TAU / 8) * 0.75, y + 0.11, sin(k * TAU / 8) * 0.75))
		for y in [0.5, 1.4, 2.2]:
			cy(r, 0.51, 0.51, 0.06, M.metal(ORANGE, 0.5, 0.4), q + Vector3(0, y, 0), Vector3.ZERO, 20)
		M.box(r, Vector3(0.04, 0.3, 0.02), glow(CYAN, 3.0), q + Vector3(0.35, 1.2, 0.35))
	# kleinere Behälter
	for q in [Vector3(1.4, 0.2, 0.6), Vector3(-1.6, 0.2, 1.2), Vector3(0.3, 0.2, 1.4)]:
		F.column(r, q, 0.3, 1.0)
	# Rohrnetz in Orange und Blau
	var om := M.metal(Color(0.85, 0.5, 0.18), 0.6, 0.35)
	var bm := SF.coolant()
	F.pipe(r, [Vector3(-0.8, 2.9, -0.6), Vector3(-0.8, 3.3, -0.6), Vector3(0.5, 3.3, -0.6), Vector3(0.5, 3.1, -1.2)], 0.08, om)
	F.pipe(r, [Vector3(-2.2, 0.45, 0.2), Vector3(-0.8, 0.45, 0.2), Vector3(-0.8, 0.45, -0.1)], 0.1, om)
	F.pipe(r, [Vector3(2.2, 0.45, -1.0), Vector3(0.5, 0.45, -1.0)], 0.1, bm)
	F.pipe(r, [Vector3(1.4, 1.35, 0.6), Vector3(1.4, 1.6, 0.6), Vector3(0.9, 1.6, -1.0)], 0.07, bm)
	F.pipe(r, [Vector3(-1.6, 1.35, 1.2), Vector3(-1.6, 1.7, 1.2), Vector3(-1.0, 1.7, -0.2)], 0.07, om)
	F.pipe(r, [Vector3(0.3, 0.45, 1.4), Vector3(0.3, 0.45, 2.2)], 0.09, M.metal(Color(0.58, 0.6, 0.64), 0.8, 0.3))
	# Fackel/Feuer oben, Kontrollraum
	var fire := fire_mat()
	cy(r, 0.12, 0.14, 0.12, fire, Vector3(0.5, 3.25, -1.2), Vector3.ZERO, 12)
	p["glow_mat"] = fire
	p["fire"] = M.particles(r, Vector3(0.5, 3.35, -1.2), "fire")
	M.particles(r, Vector3(-0.8, 3.4, -0.6), "smoke")
	F.cabinet(r, Vector3(1.6, 0.2, -1.6), Vector3(0.8, 0.9, 0.7), false, Vector3(1, 0, 0))
	F.stairs(r, Vector3(-0.2, 0.2, 1.8), PI * 0.5, 5, 0.35)
	p["light"] = M.light(r, Vector3(0.5, 3.0, -0.6), ORANGE, 5.0)
	var icon := Sprite3D.new()
	icon.pixel_size = 0.014
	icon.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	icon.position = Vector3(0, 3.8, 0)
	r.add_child(icon)
	p["icon"] = icon
	var lamp := M.emissive_unique(Color(0.3, 1.0, 0.4), 3.0)
	M.box(r, Vector3(0.1, 0.1, 0.1), lamp, Vector3(1.6, 1.2, -1.6))
	p["lamp"] = lamp
	for k in [-1.0, 1.0]:
		flange(r, Vector3(2.38, 0.4, k * 2.0), true)
		flange(r, Vector3(-2.38, 0.4, k * 1.0), true)


## Chemiewerk (3 × 3): zwei Glastanks + grauer Behälter, violette Rohre
static func chem_plant(r: Node3D, p: Dictionary) -> void:
	F.plate(r, 2.92, 2.92, 0.16)
	for q in [Vector3(-0.8, 0.16, 0.8), Vector3(0.8, 0.16, 0.8)]:
		cb(r, Vector3(0.8, 0.35, 0.6), hull(), q + Vector3(0, 0.17, 0), 0.05)
	F.tank(r, Vector3(-0.6, 0.16, -0.2), 0.36, 1.3, PURPLE)
	F.tank(r, Vector3(0.3, 0.16, -0.5), 0.34, 1.6, CYAN)
	F.column(r, Vector3(0.9, 0.16, 0.35), 0.3, 1.0)
	var pm := M.metal(Color(0.6, 0.45, 0.85), 0.6, 0.35)
	F.pipe(r, [Vector3(-0.6, 1.75, -0.2), Vector3(-0.6, 2.05, -0.2), Vector3(0.3, 2.05, -0.2), Vector3(0.3, 2.05, -0.5)], 0.07, pm)
	F.pipe(r, [Vector3(0.3, 2.2, -0.5), Vector3(0.3, 2.35, -0.5), Vector3(0.9, 2.35, -0.5), Vector3(0.9, 1.4, 0.35)], 0.06, SF.coolant())
	F.pipe(r, [Vector3(-1.2, 0.35, -1.3), Vector3(-1.2, 0.35, 1.3)], 0.08, M.metal(Color(0.58, 0.6, 0.64), 0.8, 0.3))
	F.pipe(r, [Vector3(1.3, 0.35, -1.3), Vector3(1.3, 0.35, 1.3)], 0.08, M.metal(Color(0.58, 0.6, 0.64), 0.8, 0.3))
	for x in [-1.2, 1.3]:
		for z in [-1.3, 1.3]:
			cy(r, 0.12, 0.12, 0.2, dk(), Vector3(x, 0.35, z), Vector3(PI * 0.5, 0, 0), 12)
	var glow_m := M.emissive_unique(PURPLE, 1.6)
	M.sphere(r, 0.07, glow_m, Vector3(-0.8, 0.55, 1.1))
	p["glow_mat"] = glow_m
	p["smoke"] = M.particles(r, Vector3(0.9, 1.6, 0.35), "smoke")
	SF.display(r, Vector3(0.8, 0.4, 1.11), 0.0, 0.3, 0.16)
	var icon := Sprite3D.new()
	icon.pixel_size = 0.012
	icon.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	icon.position = Vector3(0, 2.7, 0)
	r.add_child(icon)
	p["icon"] = icon
	var lamp := M.emissive_unique(Color(0.3, 1.0, 0.4), 3.0)
	M.box(r, Vector3(0.08, 0.08, 0.08), lamp, Vector3(-0.8, 0.56, 1.11))
	p["lamp"] = lamp


## Zentrifuge (3 × 3): Käfig mit grün leuchtendem Kern
static func centrifuge(r: Node3D, p: Dictionary) -> void:
	F.plate(r, 2.92, 2.92, 0.16)
	cy(r, 1.0, 1.1, 0.3, dk(), Vector3(0, 0.31, 0), Vector3(0, PI / 8, 0), 8)
	# Käfig
	for x in [-1, 1]:
		for z in [-1, 1]:
			cb(r, Vector3(0.12, 2.2, 0.12), dk(), Vector3(x * 1.2, 1.26, z * 1.2), 0.02)
	for y in [0.36, 2.3]:
		for z in [-1, 1]:
			cb(r, Vector3(2.4, 0.1, 0.1), dk(), Vector3(0, y, z * 1.2), 0.02)
			cb(r, Vector3(0.1, 0.1, 2.4), dk(), Vector3(z * 1.2, y, 0), 0.02)
			for k in 6:
				F.beam(r, Vector3(-1.2 + k * 0.4, y, z * 1.2), Vector3(-1.0 + k * 0.4, y + (0.25 if y < 1 else -0.25), z * 1.2), 0.025, dk())
	# Kern (dreht sich)
	var glow_m := M.emissive_unique(GREEN, 2.0)
	glow_m.albedo_color = Color(0.15, 0.4, 0.1)
	var spin := Node3D.new()
	r.add_child(spin)
	cy(spin, 0.62, 0.62, 1.6, hull(), Vector3(0, 1.25, 0), Vector3.ZERO, 16)
	for k in 8:
		var a := k * TAU / 8
		M.box(spin, Vector3(0.05, 1.0, 0.16), glow_m, Vector3(cos(a) * 0.62, 1.25, sin(a) * 0.62), Vector3(0, -a, 0))
	for y in [0.6, 1.25, 1.9]:
		F.tor(spin, 0.6, 0.68, dk(), Vector3(0, y, 0), Vector3.ZERO, 24)
	cy(spin, 0.4, 0.62, 0.2, hull(), Vector3(0, 2.15, 0), Vector3.ZERO, 16)
	F.tor(spin, 0.25, 0.3, glow(GREEN, 2.5), Vector3(0, 2.26, 0), Vector3.ZERO, 24)
	p["spin"] = spin
	p["glow_mat"] = glow_m
	for q in [Vector3(-1.0, 0.16, 0.95), Vector3(0.95, 0.16, -1.0)]:
		F.tank(r, q, 0.14, 0.55, GREEN, false)
	SF.display(r, Vector3(1.0, 0.45, 0.95), PI * 0.5, 0.26, 0.16)
	p["light"] = M.light(r, Vector3(0, 1.3, 0), GREEN, 4.0)
	var icon := Sprite3D.new()
	icon.pixel_size = 0.012
	icon.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	icon.position = Vector3(0, 2.8, 0)
	r.add_child(icon)
	p["icon"] = icon
	var lamp := M.emissive_unique(Color(0.3, 1.0, 0.4), 3.0)
	M.box(r, Vector3(0.08, 0.08, 0.08), lamp, Vector3(1.2, 2.42, -1.2))
	p["lamp"] = lamp


## Steinmauer mit Stahlpfeilern und Cyan-Streifen
static func wall(r: Node3D, p: Dictionary) -> void:
	var stone := M.masonry()
	cb(r, Vector3(1.0, 0.85, 0.6), stone, Vector3(0, 0.43, 0), 0.04)
	cb(r, Vector3(1.02, 0.1, 0.64), hull(), Vector3(0, 0.88, 0), 0.03)
	for x in [-0.42, 0.42]:
		cb(r, Vector3(0.2, 1.0, 0.68), hull(), Vector3(x, 0.5, 0), 0.04)
	M.box(r, Vector3(0.62, 0.04, 0.02), glow(CYAN, 2.5), Vector3(0, 0.6, 0.31))
	M.box(r, Vector3(0.62, 0.04, 0.02), glow(CYAN, 2.5), Vector3(0, 0.6, -0.31))
	M.box(r, Vector3(0.3, 0.06, 0.02), SF.hazard(), Vector3(0, 0.78, 0.31))


## Geschütztürme (2 × 2)
static func turret(r: Node3D, p: Dictionary, laser: bool) -> void:
	oct_base(r, 0.9, 0.36)
	cy(r, 0.42, 0.5, 0.18, dk(), Vector3(0, 0.53, 0), Vector3.ZERO, 16)
	var head := Node3D.new()
	head.position = Vector3(0, 0.62, 0)
	r.add_child(head)
	cy(head, 0.32, 0.36, 0.14, hull(), Vector3(0, 0.07, 0), Vector3.ZERO, 16)
	for z in [-1, 1]:
		cb(head, Vector3(0.22, 0.55, 0.1), hull(), Vector3(-0.05, 0.38, z * 0.24), 0.03)
	cy(head, 0.08, 0.08, 0.58, steel(), Vector3(0, 0.55, 0), Vector3(PI * 0.5, 0, 0), 12)
	var gun := Node3D.new()
	gun.position = Vector3(0, 0.55, 0)
	gun.rotation.z = 0.08
	head.add_child(gun)
	var flash := M.emissive_unique(CYAN if laser else ORANGE, 1.5)
	if laser:
		cb(gun, Vector3(0.55, 0.36, 0.42), hull(), Vector3(-0.05, 0.02, 0), 0.05)
		cb(gun, Vector3(0.2, 0.3, 0.46), dk(), Vector3(-0.35, 0.02, 0), 0.04)
		for y in [-0.08, 0.1]:
			for z in [-0.12, 0.12]:
				cy(gun, 0.05, 0.055, 0.6, hull(), Vector3(0.5, y, z), Vector3(0, 0, PI * 0.5), 12)
				for k in 3:
					F.tor(gun, 0.05, 0.075, glow(CYAN, 2.5), Vector3(0.35 + k * 0.08, y, z), Vector3(0, 0, PI * 0.5), 14)
				cy(gun, 0.035, 0.035, 0.02, flash, Vector3(0.81, y, z), Vector3(0, 0, PI * 0.5), 10)
	else:
		cb(gun, Vector3(0.6, 0.32, 0.4), hull(), Vector3(-0.05, 0.0, 0), 0.05)
		# Munitionstrommel mit Zahnkranz
		cy(gun, 0.17, 0.17, 0.12, yellow(), Vector3(-0.2, -0.05, 0.27), Vector3(PI * 0.5, 0, 0), 16)
		cy(gun, 0.13, 0.13, 0.14, dk(), Vector3(-0.2, -0.05, 0.27), Vector3(PI * 0.5, 0, 0), 12)
		for z in [-0.09, 0.09]:
			cy(gun, 0.04, 0.045, 0.75, dk(), Vector3(0.6, 0.04, z), Vector3(0, 0, PI * 0.5), 10)
			for k in 4:
				cy(gun, 0.05, 0.05, 0.03, steel(), Vector3(0.4 + k * 0.08, 0.04, z), Vector3(0, 0, PI * 0.5), 10)
			cy(gun, 0.035, 0.035, 0.02, flash, Vector3(0.98, 0.04, z), Vector3(0, 0, PI * 0.5), 10)
	p["turret_head"] = head
	p["flash"] = flash


## Blitzableiter: schlanker Mast mit Leuchtringen
static func rod(r: Node3D, p: Dictionary) -> void:
	cb(r, Vector3(0.6, 0.16, 0.6), dk(), Vector3(0, 0.08, 0), 0.03)
	M.box(r, Vector3(0.5, 0.02, 0.5), SF.hazard(), Vector3(0, 0.17, 0))
	for x in [-1, 1]:
		for z in [-1, 1]:
			F.beam(r, Vector3(x * 0.22, 0.16, z * 0.22), Vector3(x * 0.04, 2.3, z * 0.04), 0.035, dk())
	for k in 6:
		var y := 0.45 + k * 0.32
		var w := lerpf(0.2, 0.05, y / 2.3)
		F.beam(r, Vector3(-w, y, w), Vector3(w, y + 0.3, w), 0.02, dk())
		F.beam(r, Vector3(-w, y, -w), Vector3(w, y + 0.3, -w), 0.02, dk())
	var g := M.emissive_unique(CYAN, 1.0)
	for y in [0.9, 1.5, 2.05]:
		F.tor(r, 0.16, 0.2, g, Vector3(0, y, 0), Vector3.ZERO, 20)
	cy(r, 0.015, 0.03, 0.5, steel(), Vector3(0, 2.55, 0), Vector3.ZERO, 6)
	M.sphere(r, 0.05, g, Vector3(0, 2.8, 0))
	p["glow_mat"] = g


# ------------------------------------------------------------------ Zuordnung Spiel-Typ -> Funktion
const TYPES := {
	"chest": "chest", "burner_drill": "burner_drill", "electric_drill": "electric_drill", "furnace": "furnace",
	"assembler": "assembler", "lab": "lab", "generator": "generator", "boiler": "boiler", "steam_engine": "steam_engine",
	"solar_panel": "solar", "pole": "pole", "radar": "radar", "offshore_pump": "offshore_pump", "pumpjack": "pumpjack",
	"oil_refinery": "refinery", "chemical_plant": "chem_plant", "centrifuge": "centrifuge", "wall": "wall",
	"gun_turret": "turret", "laser_turret": "turret", "lightning_rod": "rod",
}


static func build(type: String, r: Node3D, p: Dictionary) -> void:
	match type:
		"chest": chest(r, p)
		"burner_drill": burner_drill(r, p)
		"electric_drill": electric_drill(r, p)
		"furnace": furnace(r, p)
		"assembler": assembler(r, p)
		"lab": lab(r, p)
		"generator": generator(r, p)
		"boiler": boiler(r, p)
		"steam_engine": steam_engine(r, p)
		"solar_panel": solar(r, p)
		"pole": pole(r, p)
		"radar": radar(r, p)
		"offshore_pump": offshore_pump(r, p)
		"pumpjack": pumpjack(r, p)
		"oil_refinery": refinery(r, p)
		"chemical_plant": chem_plant(r, p)
		"centrifuge": centrifuge(r, p)
		"wall": wall(r, p)
		"gun_turret": turret(r, p, false)
		"laser_turret": turret(r, p, true)
		"lightning_rod": rod(r, p)

extends RefCounted
## Gebäude im Stil „Fabrik 2100“: dunkles Gussmetall mit Panzerplatten, Cyan-Hologramme,
## orange Status-LEDs, Warnstreifen, blaue Kühlleitungen, Roboterarme.
## Maßstab: 1 Einheit = 1 Kachel ≈ 2 m. Vorderseite/Ausgang = +X.

const M := preload("res://scripts/view3d/mat.gd")

const CYAN := Color(0.3, 0.88, 1.0)
const ORANGE := Color(1.0, 0.55, 0.15)
const GUN := Color(0.46, 0.48, 0.52)
const GUN_DARK := Color(0.2, 0.21, 0.23)
const RAIL := Color(0.85, 0.62, 0.16)

static var _c := {}


# ------------------------------------------------------------------ Materialien
static func hull(col := GUN) -> StandardMaterial3D:
	var k := "hull" + col.to_html()
	if not _c.has(k):
		_c[k] = M.steel_base(Color(col.r * 1.05, col.g * 1.05, col.b * 1.05), 0.35, 0.42)
	return _c[k]


static func dark() -> StandardMaterial3D:
	return hull(GUN_DARK)


static func steel() -> StandardMaterial3D:
	return M.metal(Color(0.55, 0.57, 0.6), 0.85, 0.3)


static func hazard() -> StandardMaterial3D:
	if not _c.has("hz"):
		var m := StandardMaterial3D.new()
		m.albedo_texture = M.tex("res://assets/tex3d/hazard.png")
		m.albedo_color = Color(0.75, 0.72, 0.68)
		m.uv1_triplanar = true
		m.uv1_scale = Vector3(2.2, 2.2, 2.2)         # am Teil fest: auf Fahrzeugen und Greifern wandern die Streifen sonst
		m.roughness = 0.6
		m.metallic = 0.2
		_c["hz"] = m
	return _c["hz"]


static func rail() -> StandardMaterial3D:
	return M.metal(RAIL, 0.5, 0.45)


static func glow(col := CYAN, e := 3.0) -> StandardMaterial3D:
	return M.emissive(col, e)


static func coolant() -> StandardMaterial3D:
	if not _c.has("cool"):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.18, 0.45, 0.85)
		m.metallic = 0.4
		m.roughness = 0.2
		m.emission_enabled = true
		m.emission = Color(0.1, 0.45, 0.9)
		m.emission_energy_multiplier = 0.35
		_c["cool"] = m
	return _c["cool"]


static func screen() -> StandardMaterial3D:
	if not _c.has("scr"):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0, 0, 0)
		m.emission_enabled = true
		m.emission_texture = M.tex("res://assets/tex3d/holo_screen.png")
		m.emission = Color(0, 0, 0)
		m.emission_energy_multiplier = 1.3
		m.roughness = 0.15
		_c["scr"] = m
	return _c["scr"]


static func holo(col := CYAN, a := 0.32) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(col.r, col.g, col.b, a)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = 1.2
	return m


# ------------------------------------------------------------------ Grundformen
## Box mit abgeschrägten Kanten (Mesh wird pro Größe zwischengespeichert)
static func cbox(p: Node3D, size: Vector3, mat: Material, pos := Vector3.ZERO, r := 0.05, rot := Vector3.ZERO) -> MeshInstance3D:
	return M.rbox(p, size, mat, pos, minf(r * 1.15, minf(size.x, minf(size.y, size.z)) * 0.42), rot)


static func pipe(p: Node3D, a: Vector3, b: Vector3, r: float, mat: Material, flanges := true) -> MeshInstance3D:
	var y := (b - a).normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	var bs := Basis(x, y, x.cross(y).normalized())
	var mi := M.cyl(p, r, r, a.distance_to(b), mat, (a + b) * 0.5)
	mi.basis = bs
	if flanges:
		for e in [a, b]:
			M.cyl(p, r * 1.45, r * 1.45, r * 0.8, dark(), e).basis = bs
	return mi


## Bildschirm mit Rahmen (Normale = +Z des Knotens)
static func display(p: Node3D, pos: Vector3, rot_y: float, w := 0.4, h := 0.26, tilt := 0.0) -> void:
	var n := Node3D.new()
	n.position = pos
	n.rotation = Vector3(tilt, rot_y, 0)
	p.add_child(n)
	cbox(n, Vector3(w + 0.06, h + 0.06, 0.05), dark(), Vector3.ZERO, 0.015)
	M.box(n, Vector3(w, h, 0.01), screen(), Vector3(0, 0, 0.027))


static func led_strip(p: Node3D, a: Vector3, b: Vector3, col := CYAN, th := 0.025) -> void:
	var mi := pipe(p, a, b, th, glow(col, 1.4), false)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Lüfter von oben (dreht sich nicht – reicht optisch)
static func fan(p: Node3D, pos: Vector3, r := 0.22) -> void:
	M.cyl(p, r + 0.04, r + 0.05, 0.08, dark(), pos, Vector3.ZERO, 16)
	M.ring(p, r + 0.02, 0.018, steel(), pos + Vector3(0, 0.05, 0))
	M.cyl(p, r, r, 0.02, M.paint(Color(0.03, 0.03, 0.035)), pos + Vector3(0, 0.035, 0), Vector3.ZERO, 16)
	for k in 6:
		var bl := M.box(p, Vector3(r * 0.9, 0.012, 0.07), steel(), pos + Vector3(0, 0.05, 0), Vector3(0.35, k * TAU / 6, 0))
		bl.position += Vector3(cos(-k * TAU / 6), 0, sin(-k * TAU / 6)) * r * 0.45
	M.cyl(p, 0.05, 0.05, 0.03, steel(), pos + Vector3(0, 0.06, 0), Vector3.ZERO, 10)


static func railing(p: Node3D, a: Vector3, b: Vector3, h := 0.32) -> void:
	var n := int(ceil(a.distance_to(b) / 0.45)) + 1
	for i in n:
		var q := a.lerp(b, float(i) / (n - 1))
		M.box(p, Vector3(0.025, h, 0.025), rail(), q + Vector3(0, h * 0.5, 0))
	pipe(p, a + Vector3(0, h, 0), b + Vector3(0, h, 0), 0.014, rail(), false)
	pipe(p, a + Vector3(0, h * 0.5, 0), b + Vector3(0, h * 0.5, 0), 0.01, rail(), false)


## Robotergelenkarm (3 Segmente) mit Laserkopf
static func robot_arm(p: Node3D, pos: Vector3, rot_y: float, reach := 0.7, laser := true) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = rot_y
	p.add_child(root)
	M.cyl(root, 0.11, 0.13, 0.12, dark(), Vector3(0, 0.06, 0), Vector3.ZERO, 14)
	var j1 := Node3D.new()
	j1.position = Vector3(0, 0.14, 0)
	j1.rotation.z = -0.35
	root.add_child(j1)
	M.sphere(j1, 0.075, steel())
	cbox(j1, Vector3(0.09, reach * 0.55, 0.09), hull(Color(0.75, 0.77, 0.8)), Vector3(0, reach * 0.27, 0), 0.02)
	var j2 := Node3D.new()
	j2.position = Vector3(0, reach * 0.55, 0)
	j2.rotation.z = 1.5
	j1.add_child(j2)
	M.sphere(j2, 0.06, steel())
	cbox(j2, Vector3(0.07, reach * 0.45, 0.07), hull(Color(0.75, 0.77, 0.8)), Vector3(0, reach * 0.22, 0), 0.02)
	var head := Node3D.new()
	head.position = Vector3(0, reach * 0.45, 0)
	head.rotation.z = 0.5
	j2.add_child(head)
	M.cyl(head, 0.03, 0.05, 0.12, dark(), Vector3(0, 0.05, 0), Vector3.ZERO, 8)
	if laser:
		var lz := M.cyl(head, 0.006, 0.006, 0.4, glow(Color(1.0, 0.25, 0.15), 6.0), Vector3(0, 0.3, 0), Vector3.ZERO, 6)
		lz.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root


# ------------------------------------------------------------------ Gebäude

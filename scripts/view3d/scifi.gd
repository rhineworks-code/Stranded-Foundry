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
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.albedo_texture = M.tex("res://assets/tex3d/scifi_panel.png")
		m.normal_enabled = true
		m.normal_texture = M.tex("res://assets/tex3d/scifi_panel_n.png")
		m.normal_scale = 0.9
		m.roughness_texture = M.tex("res://assets/tex3d/scifi_panel_r.png")
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		m.metallic = 0.3
		m.roughness = 1.0
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_triplanar_sharpness = 6.0
		m.uv1_scale = Vector3(0.7, 0.7, 0.7)
		_c[k] = m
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
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3(1.6, 1.6, 1.6)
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
		m.emission = Color(1, 1, 1)
		m.emission_energy_multiplier = 0.8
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


static func _off(m: StandardMaterial3D) -> StandardMaterial3D:
	m.albedo_color = Color(0.1, 0.09, 0.09)
	return m


# ------------------------------------------------------------------ Grundformen
## Box mit abgeschrägten Kanten (Mesh wird pro Größe zwischengespeichert)
static func cbox(p: Node3D, size: Vector3, mat: Material, pos := Vector3.ZERO, r := 0.05, rot := Vector3.ZERO) -> MeshInstance3D:
	r = minf(r, minf(size.x, minf(size.y, size.z)) * 0.45)
	var key := "cb%.3f_%.3f_%.3f_%.3f" % [size.x, size.y, size.z, r]
	if not _c.has(key):
		var b := BoxMesh.new()
		b.size = size
		b.subdivide_width = 6
		b.subdivide_height = 6
		b.subdivide_depth = 6
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b.get_mesh_arrays())
		var mdt := MeshDataTool.new()
		mdt.create_from_surface(am, 0)
		var inner := size * 0.5 - Vector3(r, r, r)
		for i in mdt.get_vertex_count():
			var v := mdt.get_vertex(i)
			var c := v.clamp(-inner, inner)
			var d := v - c
			# Fase statt Rundung: auf die Ebene |x|+|y|+|z| projizieren
			if d.length() > 1e-5:
				var n := d.normalized()
				var l1 := absf(n.x) + absf(n.y) + absf(n.z)
				mdt.set_vertex(i, c + n * (r / l1) * 1.25)
				mdt.set_vertex_normal(i, n)
		var out := ArrayMesh.new()
		mdt.commit_to_surface(out)
		_c[key] = out
	return M.add(p, _c[key], mat, pos, rot)


static func pipe(p: Node3D, a: Vector3, b: Vector3, r: float, mat: Material, flanges := true) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = a.distance_to(b)
	c.radial_segments = 10
	c.rings = 1
	var mi := M.add(p, c, mat, (a + b) * 0.5)
	var y := (b - a).normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	mi.basis = Basis(x, y, x.cross(y).normalized())
	if flanges:
		for e in [a, b]:
			var f := M.cyl(p, r * 1.45, r * 1.45, r * 0.8, dark(), e, Vector3.ZERO, 10)
			f.basis = mi.basis
			f.position = e
	return mi


## Bildschirm mit Rahmen (Normale = +Z des Knotens)
static func display(p: Node3D, pos: Vector3, rot_y: float, w := 0.4, h := 0.26, tilt := 0.0) -> void:
	var n := Node3D.new()
	n.position = pos
	n.rotation = Vector3(tilt, rot_y, 0)
	p.add_child(n)
	cbox(n, Vector3(w + 0.06, h + 0.06, 0.05), dark(), Vector3.ZERO, 0.015)
	M.box(n, Vector3(w, h, 0.01), screen(), Vector3(0, 0, 0.027))


static func led(p: Node3D, pos: Vector3, col := ORANGE, s := 0.035) -> void:
	M.box(p, Vector3(s, s, s), glow(col, 2.0), pos)


static func led_strip(p: Node3D, a: Vector3, b: Vector3, col := CYAN, th := 0.025) -> void:
	var mi := pipe(p, a, b, th, glow(col, 1.4), false)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Lüfter von oben (dreht sich nicht – reicht optisch)
static func fan(p: Node3D, pos: Vector3, r := 0.22) -> void:
	M.cyl(p, r + 0.04, r + 0.05, 0.08, dark(), pos, Vector3.ZERO, 16)
	M.cyl(p, r, r, 0.02, M.paint(Color(0.03, 0.03, 0.035)), pos + Vector3(0, 0.035, 0), Vector3.ZERO, 16)
	for k in 6:
		var bl := M.box(p, Vector3(r * 0.9, 0.012, 0.07), steel(), pos + Vector3(0, 0.05, 0), Vector3(0.35, k * TAU / 6, 0))
		bl.position += Vector3(cos(-k * TAU / 6), 0, sin(-k * TAU / 6)) * r * 0.45
	M.cyl(p, 0.05, 0.05, 0.03, steel(), pos + Vector3(0, 0.06, 0), Vector3.ZERO, 10)


## Plattform mit Warnstreifen-Kante, Gitterboden und Eck-LEDs
static func platform(p: Node3D, sx: float, sz: float, h := 0.14) -> void:
	cbox(p, Vector3(sx, h, sz), dark(), Vector3(0, h * 0.5, 0), 0.04)
	for z in [-1, 1]:
		M.box(p, Vector3(sx - 0.1, 0.02, 0.07), hazard(), Vector3(0, h + 0.005, z * (sz * 0.5 - 0.06)))
	for x in [-1, 1]:
		M.box(p, Vector3(0.07, 0.02, sz - 0.24), hazard(), Vector3(x * (sx * 0.5 - 0.06), h + 0.005, 0))
	for x in [-1, 1]:
		for z in [-1, 1]:
			led(p, Vector3(x * (sx * 0.5 - 0.05), h * 0.5, z * (sz * 0.5 + 0.005)), ORANGE, 0.03)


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


## Ausgaberutsche an der Vorderseite (+X)
static func out_port(p: Node3D, size: int, edge: float, h := 0.3) -> void:
	var z := float((size - 1) / 2) + 0.5 - size * 0.5
	var port := Node3D.new()
	port.position = Vector3(edge, 0, z)
	p.add_child(port)
	cbox(port, Vector3(0.32, h + 0.12, 0.6), dark(), Vector3(0.03, (h + 0.12) * 0.5, 0), 0.03)
	M.box(port, Vector3(0.02, h - 0.04, 0.42), M.paint(Color(0.02, 0.02, 0.025)), Vector3(0.19, h * 0.5 + 0.03, 0))
	led_strip(port, Vector3(0.2, h + 0.06, -0.24), Vector3(0.2, h + 0.06, 0.24), CYAN, 0.012)
	M.box(port, Vector3(0.36, 0.03, 0.44), steel(), Vector3(0.34, 0.1, 0), Vector3(0, 0, -0.3))
	for zz in [-0.23, 0.23]:
		M.box(port, Vector3(0.36, 0.08, 0.025), hazard(), Vector3(0.34, 0.14, zz), Vector3(0, 0, -0.3))


# ------------------------------------------------------------------ Gebäude
static func chest(r: Node3D, p: Dictionary) -> void:
	cbox(r, Vector3(0.84, 0.12, 0.84), dark(), Vector3(0, 0.06, 0), 0.03)
	cbox(r, Vector3(0.78, 0.6, 0.78), hull(), Vector3(0, 0.42, 0), 0.05)
	cbox(r, Vector3(0.82, 0.08, 0.82), dark(), Vector3(0, 0.75, 0), 0.03)
	M.box(r, Vector3(0.8, 0.06, 0.8), hazard(), Vector3(0, 0.17, 0))
	for x in [-1, 1]:
		cbox(r, Vector3(0.06, 0.62, 0.84), dark(), Vector3(x * 0.33, 0.42, 0), 0.015)
	led_strip(r, Vector3(-0.28, 0.79, 0.41), Vector3(0.28, 0.79, 0.41), CYAN, 0.012)
	display(r, Vector3(0, 0.5, 0.395), 0.0, 0.26, 0.14)
	led(r, Vector3(0.27, 0.62, 0.4), Color(0.3, 1.0, 0.4), 0.025)


static func burner_drill(r: Node3D, p: Dictionary) -> void:
	platform(r, 1.92, 1.92)
	# Portalrahmen
	for x in [-1, 1]:
		for z in [-1, 1]:
			cbox(r, Vector3(0.14, 1.5, 0.14), dark(), Vector3(x * 0.72, 0.89, z * 0.72), 0.03)
	for z in [-1, 1]:
		cbox(r, Vector3(1.6, 0.16, 0.18), hull(), Vector3(0, 1.66, z * 0.72), 0.03)
	cbox(r, Vector3(0.5, 0.22, 1.62), hull(), Vector3(0, 1.66, 0), 0.04)
	M.box(r, Vector3(0.52, 0.05, 1.5), hazard(), Vector3(0, 1.79, 0))
	# Bohrkopf (dreht sich) mit Plasma-Ring
	var spin := Node3D.new()
	spin.position = Vector3(0, 0, 0)
	r.add_child(spin)
	M.cyl(spin, 0.12, 0.12, 1.3, steel(), Vector3(0, 0.9, 0), Vector3.ZERO, 10)
	M.cyl(spin, 0.3, 0.34, 0.2, dark(), Vector3(0, 0.36, 0), Vector3.ZERO, 8)
	M.cyl(spin, 0.0, 0.2, 0.25, steel(), Vector3(0, 0.16, 0), Vector3(PI, 0, 0), 8)
	var ring := _off(M.emissive_unique(ORANGE, 0.0))
	var tr := TorusMesh.new()
	tr.inner_radius = 0.3
	tr.outer_radius = 0.36
	M.add(spin, tr, ring, Vector3(0, 0.36, 0))
	p["spin"] = spin
	p["glow_mat"] = ring
	# Brennkammer hinten mit Sichtfenster und Abgasrohr
	cbox(r, Vector3(0.55, 0.75, 0.7), hull(), Vector3(-0.62, 0.52, 0.0), 0.05)
	M.box(r, Vector3(0.02, 0.16, 0.36), ring, Vector3(-0.34, 0.55, 0.0))
	fan(r, Vector3(-0.62, 0.92, 0.0), 0.16)
	pipe(r, Vector3(-0.85, 0.6, 0.3), Vector3(-0.85, 1.9, 0.3), 0.06, dark())
	p["smoke"] = M.particles(r, Vector3(-0.85, 1.95, 0.3), "smoke")
	pipe(r, Vector3(-0.4, 0.3, 0.38), Vector3(-0.1, 0.3, 0.6), 0.04, coolant())
	display(r, Vector3(0.55, 0.45, -0.85), PI, 0.3, 0.18)
	p["light"] = M.light(r, Vector3(0, 0.5, 0.0), ORANGE, 3.0)
	out_port(r, 2, 0.85, 0.36)


static func electric_drill(r: Node3D, p: Dictionary) -> void:
	platform(r, 2.92, 2.92)
	# schwerer Portalrahmen
	for x in [-1, 1]:
		for z in [-1, 1]:
			cbox(r, Vector3(0.22, 2.1, 0.22), hull(), Vector3(x * 1.15, 1.19, z * 1.15), 0.04)
			M.box(r, Vector3(0.24, 0.3, 0.24), hazard(), Vector3(x * 1.15, 0.32, z * 1.15))
	for z in [-1, 1]:
		cbox(r, Vector3(2.55, 0.24, 0.26), dark(), Vector3(0, 2.3, z * 1.15), 0.04)
	for x in [-1, 1]:
		cbox(r, Vector3(0.26, 0.24, 2.55), dark(), Vector3(x * 1.15, 2.3, 0), 0.04)
	# Emitter-Gehäuse oben
	cbox(r, Vector3(1.0, 0.5, 1.0), hull(), Vector3(0, 2.25, 0), 0.08)
	fan(r, Vector3(0.25, 2.52, 0.25), 0.18)
	fan(r, Vector3(-0.25, 2.52, -0.25), 0.18)
	# Plasma-Emitter (dreht sich) mit Strahl
	var spin := Node3D.new()
	r.add_child(spin)
	M.cyl(spin, 0.28, 0.4, 0.5, dark(), Vector3(0, 1.75, 0), Vector3.ZERO, 8)
	for k in 4:
		var a := k * TAU / 4
		cbox(spin, Vector3(0.1, 0.5, 0.1), steel(), Vector3(cos(a) * 0.36, 1.3, sin(a) * 0.36), 0.02)
	var beam := M.cyl(spin, 0.04, 0.1, 1.1, glow(CYAN, 2.2), Vector3(0, 0.95, 0), Vector3.ZERO, 10)
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tr := TorusMesh.new()
	tr.inner_radius = 0.42
	tr.outer_radius = 0.5
	M.add(spin, tr, glow(CYAN, 3.0), Vector3(0, 1.52, 0))
	M.cyl(spin, 0.45, 0.5, 0.08, dark(), Vector3(0, 0.17, 0), Vector3.ZERO, 16)
	var rt := TorusMesh.new()
	rt.inner_radius = 0.44
	rt.outer_radius = 0.48
	M.add(spin, rt, glow(ORANGE, 2.0), Vector3(0, 0.2, 0))
	p["spin"] = spin
	# Seitliche Energiewandler mit Kühlspulen
	for z in [-1, 1]:
		var t := Vector3(-0.85, 0, z * 0.55)
		cbox(r, Vector3(0.6, 0.9, 0.5), hull(), t + Vector3(0, 0.59, 0), 0.06)
		for k in 3:
			M.cyl(r, 0.08, 0.08, 0.5, coolant(), t + Vector3(0.36, 0.4 + k * 0.2, 0), Vector3(PI * 0.5, 0, 0), 10)
		led_strip(r, t + Vector3(0.31, 1.0, -0.22), t + Vector3(0.31, 1.0, 0.22), CYAN, 0.015)
	display(r, Vector3(0.75, 0.75, -1.25), PI, 0.5, 0.3, -0.2)
	railing(r, Vector3(-1.4, 0.14, 1.4), Vector3(0.4, 0.14, 1.4))
	var lamp := M.emissive_unique(Color(0.3, 1.0, 0.4), 3.0)
	M.box(r, Vector3(0.1, 0.1, 0.1), lamp, Vector3(1.15, 2.47, -1.15))
	p["lamp"] = lamp
	out_port(r, 3, 1.38, 0.4)


static func furnace(r: Node3D, p: Dictionary) -> void:
	platform(r, 1.92, 1.92)
	# Plasma-Schmelzkammer
	cbox(r, Vector3(1.3, 1.25, 1.3), hull(), Vector3(0, 0.77, 0), 0.1)
	var fire := _off(M.emissive_unique(Color(1.0, 0.5, 0.12), 0.0))
	# Sichtfenster vorne und seitlich
	cbox(r, Vector3(0.06, 0.5, 0.7), dark(), Vector3(0.66, 0.8, 0), 0.02)
	M.box(r, Vector3(0.02, 0.34, 0.54), fire, Vector3(0.7, 0.8, 0))
	# Magnetspulen-Ringe
	for y in [0.35, 1.25]:
		cbox(r, Vector3(1.42, 0.12, 1.42), dark(), Vector3(0, y, 0), 0.05)
		led_strip(r, Vector3(0.715, y, -0.5), Vector3(0.715, y, 0.5), CYAN, 0.014)
	# Tiegel oben
	M.cyl(r, 0.42, 0.5, 0.25, dark(), Vector3(0, 1.52, 0), Vector3.ZERO, 16)
	M.cyl(r, 0.34, 0.34, 0.02, fire, Vector3(0, 1.65, 0), Vector3.ZERO, 16)
	# Kühlgebläse seitlich, Kühlleitungen
	for z in [-1, 1]:
		var n := Node3D.new()
		n.position = Vector3(-0.1, 0.8, z * 0.66)
		n.rotation.x = z * PI * 0.5
		r.add_child(n)
		fan(n, Vector3.ZERO, 0.22)
	pipe(r, Vector3(-0.66, 0.4, -0.4), Vector3(-0.66, 1.3, -0.4), 0.05, coolant())
	pipe(r, Vector3(-0.66, 1.3, -0.4), Vector3(-0.3, 1.45, -0.4), 0.05, coolant())
	# Abgas
	pipe(r, Vector3(-0.5, 1.3, 0.45), Vector3(-0.5, 2.25, 0.45), 0.09, dark())
	M.cyl(r, 0.13, 0.11, 0.1, dark(), Vector3(-0.5, 2.3, 0.45), Vector3.ZERO, 10)
	display(r, Vector3(0.68, 0.38, 0.62), PI * 0.5, 0.26, 0.16)
	p["glow_mat"] = fire
	p["fire"] = M.particles(r, Vector3(-0.5, 2.35, 0.45), "fire")
	p["smoke"] = M.particles(r, Vector3(-0.5, 2.45, 0.45), "smoke")
	p["light"] = M.light(r, Vector3(1.1, 0.8, 0), Color(1.0, 0.5, 0.15), 4.0)
	out_port(r, 2, 0.85, 0.34)


static func assembler(r: Node3D, p: Dictionary) -> void:
	platform(r, 2.92, 2.92)
	# Grundmaschine
	cbox(r, Vector3(2.3, 0.5, 2.3), hull(), Vector3(0, 0.39, 0), 0.06)
	# holografische Baukammer
	M.box(r, Vector3(1.1, 0.04, 1.1), glow(Color(0.1, 0.6, 0.95), 0.9), Vector3(0.1, 0.66, 0.1))
	var cage := hull(Color(0.3, 0.32, 0.36))
	for x in [-1, 1]:
		for z in [-1, 1]:
			cbox(r, Vector3(0.1, 1.0, 0.1), cage, Vector3(0.1 + x * 0.58, 1.14, 0.1 + z * 0.58), 0.02)
	cbox(r, Vector3(1.3, 0.12, 1.3), dark(), Vector3(0.1, 1.68, 0.1), 0.03)
	M.box(r, Vector3(1.08, 0.96, 1.08), holo(CYAN, 0.16), Vector3(0.1, 1.15, 0.1))
	# Laserkopf am Portal (dreht sich)
	var spin := Node3D.new()
	spin.position = Vector3(0.1, 1.58, 0.1)
	r.add_child(spin)
	cbox(spin, Vector3(1.0, 0.08, 0.12), steel(), Vector3.ZERO, 0.02)
	M.cyl(spin, 0.05, 0.08, 0.14, dark(), Vector3(0.35, -0.1, 0), Vector3.ZERO, 8)
	var lz := M.cyl(spin, 0.008, 0.008, 0.72, glow(Color(1.0, 0.3, 0.15), 6.0), Vector3(0.35, -0.5, 0), Vector3.ZERO, 6)
	lz.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p["spin"] = spin
	# Roboterarme an zwei Ecken
	robot_arm(r, Vector3(1.0, 0.64, -0.95), PI * 0.75, 0.75)
	robot_arm(r, Vector3(-0.85, 0.64, 1.0), -PI * 0.25, 0.75)
	# Turm hinten links mit Lüfter und Bildschirm
	cbox(r, Vector3(0.75, 1.9, 0.75), hull(), Vector3(-0.95, 1.09, -0.95), 0.07)
	fan(r, Vector3(-0.95, 2.08, -0.95), 0.24)
	display(r, Vector3(-0.56, 1.35, -0.8), PI * 0.5, 0.36, 0.24)
	display(r, Vector3(-0.8, 1.35, -0.56), 0.0, 0.36, 0.24)
	for k in 3:
		led(r, Vector3(-0.56, 0.75 + k * 0.09, -1.15), ORANGE, 0.03)
	# Kühlleitungen
	pipe(r, Vector3(-1.32, 0.3, -0.3), Vector3(-1.32, 0.3, 1.1), 0.06, coolant())
	pipe(r, Vector3(-1.32, 0.3, -0.3), Vector3(-1.32, 1.1, -0.3), 0.06, coolant())
	pipe(r, Vector3(0.4, 0.3, -1.32), Vector3(1.1, 0.3, -1.32), 0.05, coolant())
	railing(r, Vector3(-1.35, 0.14, 1.4), Vector3(0.9, 0.14, 1.4))
	led_strip(r, Vector3(1.16, 0.62, -0.9), Vector3(1.16, 0.62, 0.9), CYAN, 0.015)
	var icon := Sprite3D.new()
	icon.pixel_size = 0.012
	icon.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	icon.position = Vector3(0.1, 2.35, 0.1)
	r.add_child(icon)
	p["icon"] = icon
	var lamp := M.emissive_unique(Color(0.3, 1.0, 0.4), 3.0)
	M.box(r, Vector3(0.12, 0.12, 0.12), lamp, Vector3(-0.95, 2.2, -0.95))
	p["lamp"] = lamp
	out_port(r, 3, 1.38, 0.42)


static func lab(r: Node3D, p: Dictionary) -> void:
	platform(r, 2.92, 2.92)
	cbox(r, Vector3(2.4, 0.55, 2.4), hull(), Vector3(0, 0.41, 0), 0.1)
	M.cyl(r, 1.05, 1.1, 0.12, dark(), Vector3(0, 0.74, 0), Vector3.ZERO, 8)
	var glow_m := M.emissive_unique(CYAN, 0.5)
	var tr := TorusMesh.new()
	tr.inner_radius = 1.0
	tr.outer_radius = 1.06
	M.add(r, tr, glow_m, Vector3(0, 0.8, 0))
	# Glaskuppel mit rotierendem Kern und Hologramm-Ringen
	M.sphere(r, 0.95, M.glass(Color(0.45, 0.8, 1.0), 0.22), Vector3(0, 0.8, 0), Vector3.ONE, true)
	var core := Node3D.new()
	core.position = Vector3(0, 1.25, 0)
	r.add_child(core)
	M.sphere(core, 0.16, glow_m)
	for k in 3:
		var t2 := TorusMesh.new()
		t2.inner_radius = 0.34 + k * 0.1
		t2.outer_radius = 0.36 + k * 0.1
		var ring := M.add(core, t2, glow(CYAN if k != 1 else ORANGE, 2.5), Vector3.ZERO, Vector3(0.6 * (k - 1), k * 0.8, 0.4))
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p["spin"] = core
	p["glow_mat"] = glow_m
	# vier Mess-Säulen mit Bildschirmen
	for k in 4:
		var a := k * TAU / 4 + PI * 0.25
		var pos := Vector3(cos(a) * 1.22, 0, sin(a) * 1.22)
		cbox(r, Vector3(0.3, 1.0, 0.3), hull(), pos + Vector3(0, 0.95, 0), 0.05)
		led(r, pos + Vector3(0, 1.5, 0), ORANGE, 0.05)
	display(r, Vector3(1.22, 0.7, 0), PI * 0.5, 0.5, 0.26, -0.3)
	pipe(r, Vector3(-1.25, 0.3, -0.6), Vector3(-1.25, 0.3, 0.6), 0.05, coolant())
	p["light"] = M.light(r, Vector3(0, 1.4, 0), Color(0.4, 0.8, 1.0), 4.0)


static func generator(r: Node3D, p: Dictionary) -> void:
	# kanonisch 2 (x) × 3 (z): kompakter Fusionsgenerator
	platform(r, 1.92, 2.92)
	cbox(r, Vector3(1.6, 0.4, 2.5), hull(), Vector3(0, 0.34, 0), 0.06)
	# Tokamak-Ring
	var core_m := _off(M.emissive_unique(CYAN, 0.0))
	var t := TorusMesh.new()
	t.inner_radius = 0.38
	t.outer_radius = 0.78
	t.rings = 32
	t.ring_segments = 14
	M.add(r, t, dark(), Vector3(0, 0.95, -0.2), Vector3(PI * 0.5, 0, 0))
	var t2 := TorusMesh.new()
	t2.inner_radius = 0.56
	t2.outer_radius = 0.62
	M.add(r, t2, core_m, Vector3(0, 0.95, -0.2), Vector3(PI * 0.5, 0, 0)).position.z = -0.02
	for k in 8:
		var a := k * TAU / 8
		cbox(r, Vector3(0.14, 0.14, 0.42), hull(), Vector3(cos(a) * 0.58, 0.95 + sin(a) * 0.58, -0.2), 0.03)
	M.sphere(r, 0.16, core_m, Vector3(0, 0.95, -0.2))
	p["glow_mat"] = core_m
	# Turbinenrad (dreht sich) vorne
	var wheel := Node3D.new()
	wheel.position = Vector3(0, 0.95, 0.75)
	r.add_child(wheel)
	M.cyl(wheel, 0.42, 0.42, 0.08, dark(), Vector3.ZERO, Vector3(PI * 0.5, 0, 0), 20)
	for k in 6:
		M.box(wheel, Vector3(0.7, 0.07, 0.04), steel(), Vector3(0, 0, 0.05), Vector3(0, 0, k * PI / 6))
	M.cyl(wheel, 0.1, 0.1, 0.14, glow(ORANGE, 2.5), Vector3.ZERO, Vector3(PI * 0.5, 0, 0), 12)
	p["wheel"] = wheel
	cbox(r, Vector3(1.0, 0.95, 0.2), hull(), Vector3(0, 0.95, 0.62), 0.04)
	# Kühlleitungen + Abdampf
	for x in [-1, 1]:
		pipe(r, Vector3(x * 0.7, 0.5, -1.0), Vector3(x * 0.7, 1.4, -1.0), 0.07, coolant())
		pipe(r, Vector3(x * 0.7, 1.4, -1.0), Vector3(x * 0.4, 1.4, -0.6), 0.06, coolant())
	cbox(r, Vector3(0.7, 0.5, 0.45), hull(), Vector3(0, 0.79, -1.1), 0.05)
	fan(r, Vector3(0, 1.05, -1.1), 0.18)
	p["smoke"] = M.particles(r, Vector3(0, 1.2, -1.1), "smoke")
	display(r, Vector3(0.81, 0.7, 0.9), PI * 0.5, 0.3, 0.2)
	railing(r, Vector3(-0.9, 0.14, 1.4), Vector3(0.9, 0.14, 1.4))
	p["light"] = M.light(r, Vector3(0, 1.0, 0.4), CYAN, 4.0)


static func solar(r: Node3D, p: Dictionary) -> void:
	cbox(r, Vector3(0.6, 0.35, 0.6), hull(), Vector3(0, 0.18, 0), 0.05)
	cbox(r, Vector3(0.2, 0.6, 0.2), dark(), Vector3(0, 0.6, 0), 0.03)
	var panel := Node3D.new()
	panel.position = Vector3(0, 0.95, 0)
	panel.rotation = Vector3(-0.3, 0, 0)
	r.add_child(panel)
	cbox(panel, Vector3(2.85, 0.08, 2.85), dark(), Vector3.ZERO, 0.03)
	var cell := StandardMaterial3D.new()
	cell.albedo_color = Color(0.05, 0.09, 0.2)
	cell.metallic = 0.6
	cell.roughness = 0.12
	cell.emission_enabled = true
	cell.emission = Color(0.05, 0.25, 0.5)
	cell.emission_energy_multiplier = 0.25
	for i in 6:
		for j in 6:
			var hx := M.cyl(panel, 0.22, 0.22, 0.02, cell, Vector3(-1.15 + i * 0.46 + (j % 2) * 0.0, 0.05, -1.15 + j * 0.46), Vector3(0, PI / 6.0, 0), 6)
			hx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for k in 2:
		led_strip(panel, Vector3(-1.42, 0.05, -1.42 + k * 2.84), Vector3(1.42, 0.05, -1.42 + k * 2.84), CYAN, 0.012)
	pipe(r, Vector3(0, 0.3, 0), Vector3(0.9, 0.12, 0.9), 0.04, dark(), false)
	led(r, Vector3(0.31, 0.25, 0), Color(0.3, 1.0, 0.4), 0.04)

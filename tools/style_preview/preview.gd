extends SceneTree
## Vorschau: 5 Stilrichtungen „Fabrik 2100“ für die gängigsten Gebäude.
## Aufruf: godot --path . -s tools/style_preview/preview.gd

const STYLES := [
	{"id": "1_klar", "name": "1 · KLAR & HELL", "sub": "Weiße Verbundpaneele, runde Kanten, cyanfarbene Lichtbänder",
		"hull": Color(0.74, 0.76, 0.78), "hull_r": 0.35, "hull_m": 0.0, "panel": Color(0.7, 0.73, 0.76), "trim": Color(0.16, 0.17, 0.19),
		"accent": Color(0.25, 0.85, 1.0), "glass": Color(0.5, 0.75, 0.95), "round": 0.12, "sig": "clean"},
	{"id": "2_schwer", "name": "2 · SCHWERINDUSTRIE", "sub": "Gussstahl, Warnstreifen, orange Glut, massive Bolzen",
		"hull": Color(0.24, 0.25, 0.27), "hull_r": 0.55, "hull_m": 0.7, "panel": Color(0.92, 0.66, 0.08), "trim": Color(0.08, 0.08, 0.09),
		"accent": Color(1.0, 0.45, 0.08), "glass": Color(0.9, 0.5, 0.2), "round": 0.02, "sig": "heavy"},
	{"id": "3_solar", "name": "3 · SOLARPUNK", "sub": "Sandfarbene Keramik, Kupfer, Holz, Dachbegrünung, Solarfolie",
		"hull": Color(0.86, 0.8, 0.68), "hull_r": 0.7, "hull_m": 0.0, "panel": Color(0.5, 0.34, 0.2), "trim": Color(0.72, 0.42, 0.24),
		"accent": Color(0.45, 1.0, 0.45), "glass": Color(0.55, 0.85, 0.65), "round": 0.15, "sig": "solar"},
	{"id": "4_neon", "name": "4 · NEON / CYBER", "sub": "Schwarzer Karbon, Neonkanten in Magenta und Cyan",
		"hull": Color(0.2, 0.2, 0.25), "hull_r": 0.35, "hull_m": 0.1, "panel": Color(0.3, 0.3, 0.36), "trim": Color(0.06, 0.06, 0.08),
		"accent": Color(1.0, 0.15, 0.75), "accent2": Color(0.1, 0.9, 1.0), "glass": Color(0.6, 0.3, 0.9), "round": 0.04, "sig": "neon"},
	{"id": "5_mars", "name": "5 · MARS-KOLONIE", "sub": "Terrakotta-Druckbauweise, Kuppeln, Creme-Paneele, Bernstein-Licht",
		"hull": Color(0.72, 0.38, 0.22), "hull_r": 0.8, "hull_m": 0.0, "panel": Color(0.9, 0.86, 0.76), "trim": Color(0.32, 0.2, 0.14),
		"accent": Color(1.0, 0.72, 0.3), "glass": Color(0.95, 0.75, 0.45), "round": 0.22, "sig": "mars"},
]

var S: Dictionary
var t_anim := 0.0


func _init() -> void:
	await process_frame
	var only := OS.get_environment("STYLE")
	for st in STYLES:
		if only != "" and st["id"] != only:
			continue
		S = st
		var scene := _scene()
		get_root().add_child(scene)
		for i in 8:
			await process_frame
		var img := get_root().get_viewport().get_texture().get_image()
		img.save_png("/tmp/style_%s.png" % st["id"])
		scene.queue_free()
		await process_frame
	quit()


# ------------------------------------------------------------------ Materialien
var _mc := {}


func mat(col: Color, rough := 0.5, metal := 0.0, tex := "") -> StandardMaterial3D:
	var k := "%s%.2f%.2f%s" % [col.to_html(), rough, metal, tex]
	if _mc.has(k):
		return _mc[k]
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if tex != "":
		m.albedo_texture = load(tex)
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3.ONE * 0.9
	_mc[k] = m
	return m


func hull() -> StandardMaterial3D:
	var tex := "res://assets/tex3d/paint_metal.png" if S["sig"] in ["heavy", "clean"] else ""
	if S["sig"] == "mars":
		tex = "res://assets/tex3d/concrete.png"
	var m := mat(S["hull"], S["hull_r"], S["hull_m"], tex)
	return m


func panel() -> StandardMaterial3D:
	if S["sig"] == "heavy":
		return hazard()
	if S["sig"] == "solar":
		return mat(S["panel"], 0.8, 0.0, "res://assets/tex3d/bark.png")
	return mat(S["panel"], 0.45, 0.2)


func trim() -> StandardMaterial3D:
	return mat(S["trim"], 0.35 if S["sig"] != "solar" else 0.3, 0.8)


func glow(col: Color = Color(-1, 0, 0), e := 3.0) -> StandardMaterial3D:
	if col.r < 0:
		col = S["accent"]
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = e
	return m


func glass() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	var g: Color = S["glass"]
	m.albedo_color = Color(g.r, g.g, g.b, 0.35)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.05
	m.metallic = 0.2
	m.emission_enabled = true
	m.emission = g * 0.25
	return m


var _hz: StandardMaterial3D


func hazard() -> StandardMaterial3D:
	if _hz == null:
		var img := Image.create(64, 64, false, Image.FORMAT_RGB8)
		for y in 64:
			for x in 64:
				img.set_pixel(x, y, Color(0.92, 0.66, 0.08) if ((x + y) / 16) % 2 == 0 else Color(0.06, 0.06, 0.06))
		_hz = StandardMaterial3D.new()
		_hz.albedo_texture = ImageTexture.create_from_image(img)
		_hz.uv1_triplanar = true
		_hz.uv1_world_triplanar = true
		_hz.uv1_scale = Vector3.ONE * 2.0
		_hz.roughness = 0.6
	return _hz


# ------------------------------------------------------------------ Grundformen
func add(p: Node3D, mesh: Mesh, m: Material, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos
	mi.rotation = rot
	p.add_child(mi)
	return mi


## Box mit abgerundeten Kanten (Radius r)
func rbox(p: Node3D, size: Vector3, pos: Vector3, m: Material, r := -1.0) -> MeshInstance3D:
	if r < 0:
		r = S["round"]
	r = minf(r, minf(size.x, minf(size.y, size.z)) * 0.45)
	if r < 0.01:
		var bm := BoxMesh.new()
		bm.size = size
		return add(p, bm, m, pos)
	var b := BoxMesh.new()
	b.size = size
	b.subdivide_width = 12
	b.subdivide_height = 12
	b.subdivide_depth = 12
	var mdt := MeshDataTool.new()
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b.get_mesh_arrays())
	mdt.create_from_surface(am, 0)
	var h := size * 0.5
	var inner := h - Vector3(r, r, r)
	for i in mdt.get_vertex_count():
		var v := mdt.get_vertex(i)
		var c := v.clamp(-inner, inner)
		var d := v - c
		if d.length() > 1e-5:
			var n := d.normalized()
			mdt.set_vertex(i, c + n * r)
			mdt.set_vertex_normal(i, n)
	var out := ArrayMesh.new()
	mdt.commit_to_surface(out)
	return add(p, out, m, pos)


func cyl(p: Node3D, r1: float, r2: float, h: float, pos: Vector3, m: Material, rot := Vector3.ZERO, seg := 24) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = r1
	c.bottom_radius = r2
	c.height = h
	c.radial_segments = seg
	return add(p, c, m, pos, rot)


func sph(p: Node3D, r: float, pos: Vector3, m: Material, hemi := false) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r if hemi else r * 2.0
	s.is_hemisphere = hemi
	s.radial_segments = 32
	s.rings = 16
	return add(p, s, m, pos)


func torus(p: Node3D, ri: float, ro: float, pos: Vector3, m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var t := TorusMesh.new()
	t.inner_radius = ri
	t.outer_radius = ro
	t.rings = 48
	t.ring_segments = 16
	return add(p, t, m, pos, rot)


## Lichtband rund um eine Box auf Höhe y
func band(p: Node3D, w: float, d: float, y: float, th := 0.035) -> void:
	var g := glow()
	for sz in [-1, 1]:
		rbox(p, Vector3(w + 0.03, th, 0.03), Vector3(0, y, sz * (d * 0.5 + 0.005)), g, 0.0)
	for sx in [-1, 1]:
		rbox(p, Vector3(0.03, th, d + 0.03), Vector3(sx * (w * 0.5 + 0.005), y, 0), g, 0.0)
	if S["sig"] == "neon":
		var g2 := glow(S["accent2"], 4.0)
		for sx in [-1, 1]:
			for sz in [-1, 1]:
				rbox(p, Vector3(0.025, y, 0.025), Vector3(sx * w * 0.5, y * 0.5, sz * d * 0.5), g2, 0.0)


## Fugen/Paneelteilung auf einer Box (vorn/hinten/seitlich)
func seams(p: Node3D, size: Vector3, center: Vector3, n := 3) -> void:
	var m := mat(S["trim"].lerp(S["hull"], 0.35), 0.5, 0.3)
	for i in range(1, n):
		var x := -size.x * 0.5 + size.x * i / n
		for sz in [-1, 1]:
			rbox(p, Vector3(0.018, size.y * 0.9, 0.012), center + Vector3(x, 0, sz * (size.z * 0.5 + 0.004)), m, 0.0)
		var z := -size.z * 0.5 + size.z * i / n
		for sx in [-1, 1]:
			rbox(p, Vector3(0.012, size.y * 0.9, 0.018), center + Vector3(sx * (size.x * 0.5 + 0.004), 0, z), m, 0.0)


## Rohr von a nach b
func pipe(p: Node3D, a: Vector3, b: Vector3, r: float, m: Material) -> void:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = a.distance_to(b)
	c.radial_segments = 12
	var mi := add(p, c, m, (a + b) * 0.5)
	var y := (b - a).normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	mi.basis = Basis(x, y, x.cross(y).normalized())
	sph(p, r * 1.25, a, m)
	sph(p, r * 1.25, b, m)


func vents(p: Node3D, w: float, d: float, center: Vector3, n := 5) -> void:
	rbox(p, Vector3(w, 0.04, d), center, trim(), 0.01)
	for i in n:
		rbox(p, Vector3(w * 0.9, 0.03, d / n * 0.45), center + Vector3(0, 0.03, -d * 0.5 + d * (i + 0.5) / n), mat(S["panel"], 0.5, 0.3) if S["sig"] != "heavy" else trim(), 0.0)


func lamp(p: Node3D, pos: Vector3, col: Color) -> void:
	cyl(p, 0.035, 0.045, 0.05, pos, trim(), Vector3.ZERO, 8)
	sph(p, 0.035, pos + Vector3(0, 0.05, 0), glow(col, 5.0))


func bolts(p: Node3D, w: float, d: float, y: float) -> void:
	if S["sig"] != "heavy":
		return
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			cyl(p, 0.05, 0.06, 0.08, Vector3(sx * (w * 0.5 - 0.1), y, sz * (d * 0.5 - 0.1)), trim(), Vector3.ZERO, 6)


## Stil-Extras auf dem Dach (Begrünung, Solarfolie, Antenne …)
func roof(p: Node3D, w: float, d: float, y: float) -> void:
	match S["sig"]:
		"solar":
			rbox(p, Vector3(w * 0.42, 0.04, d * 0.8), Vector3(-w * 0.22, y + 0.02, 0), mat(Color(0.08, 0.12, 0.2), 0.15, 0.6), 0.0)
			for i in 9:
				var pp := Vector3(w * 0.12 + randf_range(0, w * 0.28), y + 0.05, randf_range(-d * 0.38, d * 0.38))
				sph(p, randf_range(0.07, 0.13), pp, mat(Color(0.25, 0.5, 0.18).lightened(randf() * 0.2), 0.9))
		"mars":
			sph(p, minf(w, d) * 0.22, Vector3(w * 0.15, y, 0), glass(), true)
		"heavy":
			for i in 2:
				cyl(p, 0.09, 0.11, 0.5, Vector3(-w * 0.3 + i * 0.3, y + 0.25, -d * 0.3), trim(), Vector3.ZERO, 10)
		"clean":
			rbox(p, Vector3(w * 0.5, 0.06, d * 0.5), Vector3(0, y + 0.03, 0), mat(S["panel"], 0.4), 0.03)
		"neon":
			cyl(p, 0.015, 0.015, 0.6, Vector3(w * 0.3, y + 0.3, d * 0.3), trim(), Vector3.ZERO, 6)
			sph(p, 0.04, Vector3(w * 0.3, y + 0.62, d * 0.3), glow(S["accent2"], 5.0))


func base(p: Node3D, w: float, d: float) -> void:
	# Fundament
	var m := mat(Color(0.45, 0.45, 0.46), 0.9, 0.0, "res://assets/tex3d/concrete.png")
	if S["sig"] == "neon":
		m = mat(Color(0.12, 0.12, 0.14), 0.4, 0.3)
	rbox(p, Vector3(w, 0.1, d), Vector3(0, 0.05, 0), m, 0.03)
	if S["sig"] == "heavy":
		rbox(p, Vector3(w + 0.02, 0.06, 0.1), Vector3(0, 0.11, d * 0.5 - 0.05), hazard(), 0.0)
		rbox(p, Vector3(w + 0.02, 0.06, 0.1), Vector3(0, 0.11, -d * 0.5 + 0.05), hazard(), 0.0)


# ------------------------------------------------------------------ Gebäude
func b_drill(p: Node3D) -> void:
	base(p, 2.9, 2.9)
	rbox(p, Vector3(2.6, 0.5, 2.6), Vector3(0, 0.35, 0), hull())
	band(p, 2.6, 2.6, 0.6)
	# Bohrturm
	rbox(p, Vector3(0.9, 1.8, 0.9), Vector3(0, 1.5, 0), hull())
	rbox(p, Vector3(0.94, 0.25, 0.94), Vector3(0, 1.8, 0), panel())
	cyl(p, 0.55, 0.6, 0.16, Vector3(0, 0.7, 0), trim())
	torus(p, 0.62, 0.72, Vector3(0, 0.78, 0), glow())
	# Seitengondeln
	for sx in [-1, 1]:
		rbox(p, Vector3(0.6, 0.8, 1.6), Vector3(sx * 0.95, 1.0, 0), hull())
		rbox(p, Vector3(0.05, 0.5, 1.2), Vector3(sx * 1.26, 1.0, 0), panel(), 0.01)
	seams(p, Vector3(0.9, 1.8, 0.9), Vector3(0, 1.5, 0), 2)
	# Hydraulikzylinder zwischen Gondeln und Sockel
	for sx in [-1, 1]:
		for sz in [-0.5, 0.5]:
			pipe(p, Vector3(sx * 1.2, 0.62, sz), Vector3(sx * 0.72, 1.35, sz * 0.6), 0.045, trim())
		pipe(p, Vector3(sx * 0.65, 1.6, 0.42), Vector3(sx * 0.95, 1.4, 0.82), 0.03, mat(S["panel"], 0.6, 0.2) if S["sig"] != "heavy" else trim())
	vents(p, 0.5, 0.5, Vector3(-0.95, 1.42, 0), 4)
	lamp(p, Vector3(1.2, 0.62, 1.2), S["accent"])
	cyl(p, 0.12, 0.12, 0.5, Vector3(0, 2.65, 0), trim(), Vector3.ZERO, 12)
	sph(p, 0.08, Vector3(0, 2.95, 0), glow(Color(1, 0.2, 0.15), 5.0))
	bolts(p, 2.6, 2.6, 0.62)
	roof(p, 0.9, 0.9, 2.4)


func b_furnace(p: Node3D) -> void:
	base(p, 1.9, 1.9)
	rbox(p, Vector3(1.6, 1.3, 1.6), Vector3(0, 0.75, 0), hull())
	# glühendes Sichtfenster vorne
	rbox(p, Vector3(0.9, 0.22, 0.06), Vector3(0, 0.75, 0.8), glow(S["accent"].lerp(Color(1, 0.5, 0.1), 0.6), 6.0), 0.03)
	rbox(p, Vector3(1.05, 0.36, 0.04), Vector3(0, 0.75, 0.79), trim(), 0.03)
	# Kühlrippen
	for i in 6:
		rbox(p, Vector3(0.04, 0.9, 1.3), Vector3(-0.82, 0.75, 0) + Vector3(0, 0, 0), panel(), 0.01).position.z = 0
	for i in 5:
		rbox(p, Vector3(0.06, 1.0, 0.06), Vector3(0.82, 0.75, -0.5 + i * 0.25), trim(), 0.01)
	# Tiegel oben
	cyl(p, 0.5, 0.58, 0.3, Vector3(0, 1.55, 0), trim())
	cyl(p, 0.4, 0.4, 0.02, Vector3(0, 1.71, 0), glow(Color(1.0, 0.45, 0.1), 3.5))
	band(p, 1.6, 1.6, 1.32)
	bolts(p, 1.6, 1.6, 1.42)
	seams(p, Vector3(1.6, 1.3, 1.6), Vector3(0, 0.75, 0), 2)
	cyl(p, 0.14, 0.16, 1.3, Vector3(-0.55, 2.0, -0.55), hull(), Vector3.ZERO, 14)
	cyl(p, 0.17, 0.17, 0.08, Vector3(-0.55, 2.65, -0.55), trim(), Vector3.ZERO, 14)
	pipe(p, Vector3(0.82, 0.4, 0.55), Vector3(1.0, 0.4, 0.55), 0.06, trim())
	pipe(p, Vector3(0.6, 1.45, 0.6), Vector3(0.6, 1.45, 0.85), 0.04, trim())
	lamp(p, Vector3(0.62, 1.42, -0.62), S["accent"])


func b_assembler(p: Node3D) -> void:
	base(p, 2.9, 2.9)
	rbox(p, Vector3(2.7, 1.9, 2.7), Vector3(0, 1.05, 0), hull())
	# großes Fenster mit Roboterarm
	rbox(p, Vector3(1.8, 1.0, 0.04), Vector3(0, 1.15, 1.36), glass(), 0.05)
	rbox(p, Vector3(1.95, 1.15, 0.03), Vector3(0, 1.15, 1.345), trim(), 0.05)
	var arm := Node3D.new()
	arm.position = Vector3(0, 0.7, 0.9)
	p.add_child(arm)
	cyl(arm, 0.12, 0.15, 0.2, Vector3(0, 0, 0), trim())
	rbox(arm, Vector3(0.1, 0.55, 0.1), Vector3(0.12, 0.3, 0), panel(), 0.03).rotation.z = -0.5
	rbox(arm, Vector3(0.08, 0.45, 0.08), Vector3(0.4, 0.55, 0), panel(), 0.03).rotation.z = 1.0
	sph(arm, 0.05, Vector3(0.58, 0.45, 0), glow())
	# Seitenpaneele + Lüftung
	for sx in [-1, 1]:
		rbox(p, Vector3(0.05, 1.4, 2.0), Vector3(sx * 1.36, 1.05, 0), panel(), 0.02)
	for i in 4:
		rbox(p, Vector3(1.6, 0.03, 0.12), Vector3(0, 2.02, -1.0 + i * 0.18), trim(), 0.0)
	band(p, 2.7, 2.7, 0.3)
	bolts(p, 2.7, 2.7, 2.03)
	roof(p, 2.7, 2.7, 2.0)
	seams(p, Vector3(2.7, 1.9, 2.7), Vector3(0, 1.05, 0), 3)
	# Anschlussstutzen und Kabelführung
	for z in [-0.6, 0.6]:
		cyl(p, 0.14, 0.14, 0.2, Vector3(1.45, 0.55, z), trim(), Vector3(0, 0, PI * 0.5), 14)
		torus(p, 0.12, 0.17, Vector3(1.55, 0.55, z), mat(S["panel"], 0.5, 0.4), Vector3(0, 0, PI * 0.5))
	pipe(p, Vector3(-1.4, 1.8, -1.0), Vector3(-1.4, 1.8, 1.0), 0.05, trim())
	pipe(p, Vector3(-1.4, 1.65, -1.0), Vector3(-1.4, 1.65, 1.0), 0.035, mat(S["accent"].darkened(0.3), 0.4, 0.2))
	lamp(p, Vector3(1.2, 2.02, 1.2), Color(0.3, 1.0, 0.4))
	lamp(p, Vector3(-1.2, 2.02, 1.2), S["accent"])


func b_lab(p: Node3D) -> void:
	base(p, 2.9, 2.9)
	rbox(p, Vector3(2.6, 0.7, 2.6), Vector3(0, 0.45, 0), hull())
	band(p, 2.6, 2.6, 0.75)
	sph(p, 1.05, Vector3(0, 0.8, 0), glass(), true)
	# Hologramm-Ringe + Probe
	torus(p, 0.5, 0.55, Vector3(0, 1.35, 0), glow(), Vector3(0.4, 0, 0.2))
	torus(p, 0.38, 0.42, Vector3(0, 1.35, 0), glow(S.get("accent2", S["accent"]), 3.0), Vector3(-0.3, 0, 0.5))
	sph(p, 0.14, Vector3(0, 1.35, 0), glow(Color(1, 1, 1), 2.0))
	cyl(p, 0.18, 0.25, 0.5, Vector3(0, 1.0, 0), trim())
	for a in 4:
		var ang := a * TAU / 4 + PI * 0.25
		rbox(p, Vector3(0.28, 0.5, 0.28), Vector3(cos(ang) * 1.1, 1.05, sin(ang) * 1.1), panel(), 0.05)
	bolts(p, 2.6, 2.6, 0.82)
	seams(p, Vector3(2.6, 0.7, 2.6), Vector3(0, 0.45, 0), 4)
	for sx in [-1, 1]:
		var tn := Node3D.new()
		tn.position = Vector3(sx * 0.95, 0.8, 1.15)
		tn.rotation.x = -0.5
		p.add_child(tn)
		rbox(tn, Vector3(0.45, 0.05, 0.3), Vector3.ZERO, trim(), 0.02)
		rbox(tn, Vector3(0.38, 0.01, 0.22), Vector3(0, 0.03, 0), glow(S.get("accent2", S["accent"]), 1.5), 0.0)


func b_chest(p: Node3D) -> void:
	base(p, 0.95, 0.95)
	rbox(p, Vector3(0.85, 0.7, 0.85), Vector3(0, 0.45, 0), hull())
	rbox(p, Vector3(0.9, 0.08, 0.9), Vector3(0, 0.82, 0), panel(), 0.03)
	rbox(p, Vector3(0.5, 0.04, 0.02), Vector3(0, 0.55, 0.43), glow(), 0.0)
	rbox(p, Vector3(0.88, 0.05, 0.88), Vector3(0, 0.13, 0), trim(), 0.02)
	seams(p, Vector3(0.85, 0.7, 0.85), Vector3(0, 0.45, 0), 2)
	for sx in [-1, 1]:
		rbox(p, Vector3(0.04, 0.06, 0.3), Vector3(sx * 0.45, 0.62, 0), trim(), 0.01)


func b_generator(p: Node3D) -> void:
	base(p, 2.9, 2.9)
	rbox(p, Vector3(2.4, 0.6, 2.4), Vector3(0, 0.4, 0), hull())
	cyl(p, 0.55, 0.65, 1.4, Vector3(0, 1.3, 0), hull())
	cyl(p, 0.32, 0.32, 1.5, Vector3(0, 1.3, 0), glow(S["accent"], 2.5))
	torus(p, 0.85, 1.1, Vector3(0, 1.3, 0), trim())
	torus(p, 1.1, 1.16, Vector3(0, 1.3, 0), glow())
	for a in 3:
		var ang := a * TAU / 3
		rbox(p, Vector3(0.18, 1.0, 0.18), Vector3(cos(ang) * 1.0, 1.0, sin(ang) * 1.0), panel(), 0.04)
	cyl(p, 0.6, 0.5, 0.2, Vector3(0, 2.05, 0), trim())
	seams(p, Vector3(2.4, 0.6, 2.4), Vector3(0, 0.4, 0), 4)
	for a in 4:
		var ang := a * TAU / 4 + PI * 0.25
		var o := Vector3(cos(ang), 0, sin(ang))
		pipe(p, o * 0.62 + Vector3(0, 1.9, 0), o * 1.35 + Vector3(0, 0.72, 0), 0.05, trim())
	lamp(p, Vector3(1.1, 0.72, 1.1), S["accent"])
	band(p, 2.4, 2.4, 0.7)
	bolts(p, 2.4, 2.4, 0.72)


# ------------------------------------------------------------------ Szene
func _scene() -> Node3D:
	seed(5)
	var r := Node3D.new()
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.3, 0.46, 0.68)
	sm.sky_horizon_color = Color(0.7, 0.74, 0.78)
	sm.ground_horizon_color = Color(0.6, 0.62, 0.64)
	sm.ground_bottom_color = Color(0.2, 0.19, 0.17)
	if S["sig"] == "mars":
		sm.sky_top_color = Color(0.55, 0.42, 0.35)
		sm.sky_horizon_color = Color(0.85, 0.66, 0.5)
		sm.ground_horizon_color = Color(0.75, 0.55, 0.4)
	elif S["sig"] == "neon":
		sm.sky_top_color = Color(0.15, 0.13, 0.35)
		sm.sky_horizon_color = Color(0.55, 0.3, 0.6)
		sm.ground_horizon_color = Color(0.2, 0.12, 0.28)
	sky.sky_material = sm
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY if S["sig"] != "neon" else Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.5, 0.45, 0.75)
	env.ambient_light_energy = 0.7 if S["sig"] != "neon" else 0.9
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.85
	env.ssao_enabled = true
	env.glow_enabled = true
	env.glow_intensity = 0.9 if S["sig"] == "neon" else 0.5
	env.glow_hdr_threshold = 1.0
	var we := WorldEnvironment.new()
	we.environment = env
	r.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-42), deg_to_rad(-35), 0)
	sun.shadow_enabled = true
	sun.light_energy = 1.05 if S["sig"] != "neon" else 0.55
	sun.light_color = Color(1.0, 0.95, 0.88) if S["sig"] != "mars" else Color(1.0, 0.82, 0.65)
	sun.directional_shadow_max_distance = 40.0
	r.add_child(sun)
	# Boden
	var gm := StandardMaterial3D.new()
	gm.albedo_texture = load("res://assets/tex3d/concrete.png")
	gm.uv1_triplanar = true
	gm.uv1_world_triplanar = true
	gm.uv1_scale = Vector3.ONE * 0.25
	gm.albedo_color = Color(0.32, 0.33, 0.34)
	if S["sig"] == "mars":
		gm.albedo_color = Color(0.72, 0.45, 0.3)
	elif S["sig"] == "neon":
		gm.albedo_color = Color(0.3, 0.3, 0.36)
		gm.roughness = 0.3
	elif S["sig"] == "solar":
		gm.albedo_texture = load("res://assets/tex3d/grass.png") if ResourceLoader.exists("res://assets/tex3d/grass.png") else gm.albedo_texture
		gm.albedo_color = Color(0.55, 0.65, 0.4)
	var pm := PlaneMesh.new()
	pm.size = Vector2(80, 80)
	add(r, pm, gm, Vector3.ZERO)
	# Gebäude in einer Reihe
	var items := [["Bohrer", "b_drill", Vector3(-4.1, 0, -2.1)], ["Montage", "b_assembler", Vector3(0.0, 0, -2.1)],
		["Labor", "b_lab", Vector3(4.1, 0, -2.1)], ["Schmelzofen", "b_furnace", Vector3(-3.8, 0, 2.0)],
		["Kiste", "b_chest", Vector3(-0.4, 0, 2.0)], ["Generator", "b_generator", Vector3(3.4, 0, 2.2)]]
	for it in items:
		var n := Node3D.new()
		r.add_child(n)
		n.position = it[2]
		call(it[1], n)
	var cam := Camera3D.new()
	cam.fov = 36
	cam.look_at_from_position(Vector3(0.0, 7.6, 11.0), Vector3(0.0, 0.5, 0.2))
	r.add_child(cam)
	cam.current = true
	# Titel
	var cl := CanvasLayer.new()
	r.add_child(cl)
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.55)
	bg.position = Vector2(0, 0)
	bg.size = Vector2(1600, 92)
	cl.add_child(bg)
	var t := Label.new()
	t.text = S["name"]
	t.add_theme_font_size_override("font_size", 38)
	t.position = Vector2(30, 6)
	cl.add_child(t)
	var st := Label.new()
	st.text = S["sub"]
	st.add_theme_font_size_override("font_size", 20)
	st.modulate = Color(0.85, 0.88, 0.92)
	st.position = Vector2(32, 54)
	cl.add_child(st)
	var lg := Label.new()
	lg.text = "hinten: Bohrer · Montagemaschine · Labor      vorne: Schmelzofen · Kiste · Generator"
	lg.add_theme_font_size_override("font_size", 18)
	lg.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	lg.add_theme_constant_override("outline_size", 6)
	lg.position = Vector2(32, 860)
	cl.add_child(lg)
	return r

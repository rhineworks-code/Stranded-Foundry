extends RefCounted
## Raumfähre AURORA – Rumpf, Flügel, Winglets und Leitwerk aus einem Guss
## (aurora_hull.res aus tools/gen_aurora_mesh.py), Verglasung und Fugen in der Außenhaut (aurora.gdshader).
## Nase zeigt nach +X, Rumpfmitte liegt auf body (y = 0.85 über dem Boden).

const G := preload("res://scripts/view3d/meshgen.gd")
const M := preload("res://scripts/view3d/mat.gd")
const HullShader := preload("res://scripts/view3d/aurora.gdshader")
const HullMesh := preload("res://assets/models/aurora_hull.res")

static var _mats := {}


static func add(parent: Node3D, m: Mesh, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	parent.add_child(mi)
	return mi


static func mesh(key: String, maker: Callable) -> Mesh:
	return G.cached("aurora_" + key, maker)


static func hull_mat() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = HullShader
	m.set_shader_parameter("tiles", M.tex("res://assets/tex3d/shuttle_tiles.png"))
	m.set_shader_parameter("tiles_n", M.tex("res://assets/tex3d/shuttle_tiles_n.png"))
	m.set_shader_parameter("lettering", M.tex("res://assets/tex3d/aurora_side.png"))
	m.set_shader_parameter("badge", M.tex("res://assets/tex3d/aurora_logo.png"))
	return m


static func mat(key: String, col: Color, metal := 0.0, rough := 0.5, cull_off := false) -> StandardMaterial3D:
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.metallic = metal
		m.roughness = rough
		if cull_off:
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mats[key] = m
	return _mats[key]


static func gold() -> StandardMaterial3D:
	if not _mats.has("gold"):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(1.0, 0.74, 0.3)
		m.metallic = 1.0
		m.roughness = 0.22
		m.metallic_specular = 0.8
		_mats["gold"] = m
	return _mats["gold"]


static func engine_bell() -> ArrayMesh:
	# Glocke entlang -X, beidseitig sichtbar
	var prof := []
	for i in 9:
		var t := float(i) / 8.0
		prof.append([-t * 0.4, 0.075 + 0.085 * pow(t, 1.6), 0.075 + 0.085 * pow(t, 1.6)])
	return G.tube_x(prof, 36, false, false)


# ---------------------------------------------------------------- Aufbau
static func build(r: Node3D, p: Dictionary) -> void:
	var hull := hull_mat()
	p["hull_mat"] = hull
	var steel := mat("steel", Color(0.6, 0.61, 0.64), 0.85, 0.3)
	var body := Node3D.new()
	body.position = Vector3(0, 0.85, 0)
	r.add_child(body)
	p["body"] = body
	add(body, HullMesh, hull)

	# ---------- Düsen der Gondeln ----------
	for side in [-1, 1]:
		add(body, mesh("oms_bell", func(): return G.tube_x([[0.03, 0.05, 0.05], [-0.06, 0.06, 0.06], [-0.14, 0.085, 0.085]], 24, false, false)), mat("bell2", Color(0.3, 0.29, 0.28), 0.8, 0.35, true), Vector3(-2.56, 0.335, side * 0.265))

	# ---------- Haupttriebwerke ----------
	var bell := mat("bell", Color(0.34, 0.32, 0.3), 0.85, 0.32, true)
	var exh := []
	for e in [Vector3(-2.6, 0.16, 0), Vector3(-2.6, -0.1, -0.19), Vector3(-2.6, -0.1, 0.19)]:
		add(body, mesh("bell", func(): return engine_bell()), bell, e)
		add(body, mesh("bell_rib", func(): return G.tube_x([[0.0, 0.08, 0.08], [-0.02, 0.08, 0.08]], 32, false, false)), steel, e + Vector3(-0.02, 0, 0))
		add(body, mesh("bell_glow", func(): return G.tube_x([[0.0, 0.13, 0.13], [-0.005, 0.13, 0.13]], 32, true, true)), M.emissive(Color(0.5, 0.35, 1.0), 0.7), e + Vector3(-0.32, 0, 0)).name = "glut%d" % exh.size()
		var er := TorusMesh.new()
		er.inner_radius = 0.145
		er.outer_radius = 0.165
		er.rings = 40
		add(body, er, M.emissive(Color(0.55, 0.4, 1.0), 1.2), e + Vector3(-0.4, 0, 0), Vector3(0, 0, PI * 0.5)).name = "glutring%d" % exh.size()
		add(body, er, gold(), e + Vector3(0.01, 0, 0), Vector3(0, 0, PI * 0.5), Vector3(0.55, 0.6, 0.55))
		exh.append(M.particles(body, e + Vector3(-0.45, 0, 0), "exhaust"))
	p["exhaust"] = exh
	# Rumpfklappe
	add(body, mesh("bodyflap", func(): return G.rounded_box(Vector3(0.36, 0.06, 0.7), 0.025, 3.0)), mat("flap", Color(0.1, 0.1, 0.11), 0.2, 0.7), Vector3(-2.72, -0.3, 0))

	# ---------- Fahrwerk ----------
	var tire := mat("tire", Color(0.05, 0.05, 0.05), 0.0, 0.85)
	for g in [Vector2(1.7, 0.0), Vector2(-0.7, -0.62), Vector2(-0.7, 0.62)]:
		var top_y := 0.85 - 0.33 if absf(g.y) < 0.1 else 0.85 - 0.28
		add(r, mesh("strut", func(): return G.tube_y([[0.0, 0.03, 0.03], [1.0, 0.03, 0.03]], 12)), steel, Vector3(g.x, 0.11, g.y), Vector3.ZERO, Vector3(1, top_y - 0.11, 1))
		add(r, mesh("strut_sleeve", func(): return G.tube_y([[0.0, 0.042, 0.042], [0.16, 0.042, 0.042]], 12)), mat("sleeve", Color(0.2, 0.2, 0.22), 0.6, 0.4), Vector3(g.x, top_y - 0.18, g.y))
		for dz in [-0.065, 0.065]:
			var t := TorusMesh.new()
			t.inner_radius = 0.05
			t.outer_radius = 0.11
			t.rings = 24
			t.ring_segments = 10
			add(r, t, tire, Vector3(g.x, 0.11, g.y + dz), Vector3(PI * 0.5, 0, 0), Vector3(1, 0.65, 1))
			add(r, mesh("hub", func(): return G.tube_y([[-0.03, 0.06, 0.06], [0.03, 0.06, 0.06]], 16)), steel, Vector3(g.x, 0.11, g.y + dz), Vector3(PI * 0.5, 0, 0))

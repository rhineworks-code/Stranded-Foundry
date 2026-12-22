extends RefCounted
## Raumfähre AURORA – glatte Lofts statt Kästen (meshgen.gd).
## Nase zeigt nach +X, Rumpfmitte liegt auf body (y = 0.85 über dem Boden).

const G := preload("res://scripts/view3d/meshgen.gd")
const M := preload("res://scripts/view3d/mat.gd")

const WHITE := Color(0.93, 0.93, 0.92)
const BLACK := Color(0.07, 0.07, 0.08)
const GREY := Color(0.55, 0.55, 0.56)
const LEDGE := Color(0.2, 0.2, 0.22)       # Flügelvorderkante (Kohlefaser)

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


static func hull_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = M.tex("res://assets/tex3d/shuttle_tiles.png")
	m.normal_enabled = true
	m.normal_texture = M.tex("res://assets/tex3d/shuttle_tiles_n.png")
	m.normal_scale = 0.6
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(1.6, 1.6, 1.6)
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.62
	m.metallic = 0.0
	m.clearcoat_enabled = true
	m.clearcoat = 0.25
	m.clearcoat_roughness = 0.4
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


# ---------------------------------------------------------------- Rumpf
## Querschnitt der Fähre: gewölbte Oberseite, flacher Bauch. s = [x, halbe Breite, oben, unten, Mitte y]
static func _section(s: Array, segs: int) -> Array[Vector3]:
	var row: Array[Vector3] = []
	for k in segs + 1:
		var a := TAU * float(k % segs) / segs
		var ca := cos(a)
		var sa := sin(a)
		var z: float = s[1] * signf(ca) * pow(absf(ca), 0.6)
		var y: float
		if sa >= 0.0:
			y = s[4] + s[2] * pow(sa, 0.8)
		else:
			y = s[4] - s[3] * pow(-sa, 0.35)
		row.append(Vector3(s[0], y, z))
	return row


## Catmull-Rom-Interpolation der Stützquerschnitte -> viele weiche Ringe
static func _smooth_secs(secs: Array, sub: int) -> Array:
	var out := []
	var n := secs.size()
	for i in n - 1:
		var p0: Array = secs[maxi(i - 1, 0)]
		var p1: Array = secs[i]
		var p2: Array = secs[i + 1]
		var p3: Array = secs[mini(i + 2, n - 1)]
		for k in sub:
			var t := float(k) / sub
			var r := []
			for c in p1.size():
				var a: float = p0[c]
				var b: float = p1[c]
				var cc: float = p2[c]
				var d: float = p3[c]
				r.append(0.5 * ((2.0 * b) + (-a + cc) * t + (2.0 * a - 5.0 * b + 4.0 * cc - d) * t * t + (-a + 3.0 * b - 3.0 * cc + d) * t * t * t))
			out.append(r)
	out.append(secs[n - 1])
	return out


static func fuselage() -> ArrayMesh:
	var secs := [
		[-2.55, 0.40, 0.40, 0.30, 0.0], [-2.3, 0.43, 0.44, 0.32, 0.0], [-1.0, 0.45, 0.46, 0.33, 0.0],
		[0.9, 0.45, 0.46, 0.33, 0.0], [1.3, 0.445, 0.53, 0.33, 0.0], [1.65, 0.415, 0.52, 0.31, -0.01],
		[1.95, 0.36, 0.40, 0.29, -0.03], [2.2, 0.29, 0.28, 0.25, -0.06], [2.4, 0.20, 0.17, 0.19, -0.09],
		[2.53, 0.11, 0.09, 0.11, -0.11], [2.6, 0.035, 0.03, 0.035, -0.12], [2.62, 0.0, 0.0, 0.0, -0.12]]
	var sm := _smooth_secs(secs, 6)
	var segs := 56
	var grid := []
	var cent: Array[Vector3] = []
	for s in sm:
		grid.append(_section(s, segs))
		cent.append(Vector3(s[0], s[4], 0))
	var colf := func(p: Vector3, n: Vector3) -> Color:
		# schwarze Hitzeschutzkacheln unten und an der Nasenspitze, weiche Kante
		var belly := smoothstep(-0.25, -0.42, n.y)
		var nose := smoothstep(2.2, 2.24, p.x)
		return WHITE.lerp(BLACK, maxf(belly, nose))
	return G.loft_grid(grid, cent, segs, true, false, 1.0, colf)


## Flügel als Loft entlang der Spannweite (Querschnitt: Profil in XY)
static func wing_mesh(side: int) -> ArrayMesh:
	# [z, x_vorne, x_hinten, dicke, y]
	var st := [[0.0, 1.2, -1.95, 0.13, 0.0], [0.2, 0.25, -1.95, 0.12, 0.0], [0.6, -0.33, -1.95, 0.1, 0.005],
		[1.0, -0.78, -1.93, 0.075, 0.01], [1.3, -1.17, -1.9, 0.055, 0.015], [1.4, -1.5, -1.84, 0.04, 0.018], [1.43, -1.66, -1.76, 0.02, 0.018]]
	var rings := []
	for s in st:
		var xf: float = s[1]
		var xb: float = s[2]
		var th: float = s[3]
		# Profil: vorne rund, hinten spitz -> Mittelpunkt nach vorn, Superellipse
		var c := Vector3(xf * 0.62 + xb * 0.38, s[4], side * s[0])
		rings.append([c, Vector3((xf - xb) * 0.5, 0, 0), Vector3(0, th * 0.5, 0), 2.0])
	# Profil verzerren: hinteres Drittel dünn
	var segs := 40
	var grid := []
	var cent: Array[Vector3] = []
	for rg in rings:
		var c: Vector3 = rg[0]
		var u: Vector3 = rg[1]
		var v: Vector3 = rg[2]
		var row: Array[Vector3] = []
		for j in segs + 1:
			var a := TAU * float(j % segs) / segs
			var ca := cos(a)
			var sa := sin(a)
			var x := c.x + u.x * ca
			if ca < 0.0:
				x = c.x + u.x * ca * 1.6        # Hinterkante länger
			var thin := 1.0 if ca > 0.0 else (1.0 - absf(ca) * 0.75)
			row.append(Vector3(x, c.y + v.y * sa * thin * (sqrt(absf(ca)) * 0.3 + 0.7 if ca > 0.0 else 1.0), c.z))
		grid.append(row)
		cent.append(c)
	var colf := func(p: Vector3, n: Vector3) -> Color:
		if n.y < -0.2:
			return BLACK
		if n.x > 0.55 and n.y < 0.75:
			return LEDGE
		return WHITE
	return G.loft_grid(grid, cent, segs, false, true, 1.0, colf)


static func fin_mesh() -> ArrayMesh:
	# Leitwerk als Loft nach oben: [y, x_vorne, x_hinten, dicke]
	var st := [[0.3, -1.38, -2.55, 0.08], [0.6, -1.62, -2.55, 0.07], [1.0, -1.95, -2.58, 0.055], [1.35, -2.22, -2.6, 0.045], [1.52, -2.33, -2.62, 0.035], [1.56, -2.4, -2.6, 0.02]]
	var rings := []
	for s in st:
		var xf: float = s[1]
		var xb: float = s[2]
		rings.append([Vector3(xf * 0.55 + xb * 0.45, s[0], 0), Vector3((xf - xb) * 0.5, 0, 0), Vector3(0, 0, s[3] * 0.5), 2.2])
	var colf := func(p: Vector3, n: Vector3) -> Color:
		return LEDGE if n.x > 0.75 else WHITE
	return G.loft(rings, 32, false, true, 1.0, colf)


static func oms_pod() -> ArrayMesh:
	var prof := [[-2.6, 0.12, 0.13, 0.0], [-2.52, 0.145, 0.16, 0.0], [-2.3, 0.16, 0.175, 0.005], [-1.9, 0.16, 0.17, 0.0],
		[-1.55, 0.12, 0.12, -0.02], [-1.3, 0.06, 0.06, -0.04], [-1.15, 0.0, 0.0, -0.05]]
	var colf := func(_p: Vector3, _n: Vector3) -> Color:
		return WHITE
	var rings := []
	for pr in prof:
		rings.append([Vector3(pr[0], pr[3], 0), Vector3(0, pr[1], 0), Vector3(0, 0, pr[2]), 2.3])
	return G.loft(rings, 32, true, false, 1.0, colf)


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
	var dark := mat("dark", Color(0.12, 0.12, 0.13), 0.4, 0.45)
	var steel := mat("steel", Color(0.6, 0.61, 0.64), 0.85, 0.3)
	var body := Node3D.new()
	body.position = Vector3(0, 0.85, 0)
	r.add_child(body)
	p["body"] = body
	add(body, mesh("fus", func(): return fuselage()), hull)
	# Heck-Abschluss (Triebwerkswand)
	add(body, mesh("aft", func(): return G.tube_x([[-2.62, 0.36, 0.38, 0.03, 2.6], [-2.56, 0.38, 0.4, 0.03, 2.6]], 40, true, false)), mat("aftwall", Color(0.3, 0.3, 0.31), 0.6, 0.5))

	# Cockpit: Scheiben bündig auf der Rumpfoberseite mit Goldrahmen
	var win := StandardMaterial3D.new()
	win.albedo_color = Color(0.03, 0.04, 0.06)
	win.metallic = 0.9
	win.roughness = 0.03
	win.clearcoat_enabled = true
	win.clearcoat = 1.0
	win.emission_enabled = true
	win.emission = Color(0.9, 0.6, 0.3)
	win.emission_energy_multiplier = 0.1
	for k in 4:
		var z: float = [-0.24, -0.08, 0.08, 0.24][k]
		var w := Node3D.new()
		w.position = Vector3(1.8, 0.47 - absf(z) * 0.13, z)
		w.rotation = Vector3(absf(z) * 0.45 * signf(z), 0, -0.45)
		body.add_child(w)
		add(w, mesh("win_frame", func(): return G.rounded_box(Vector3(0.23, 0.024, 0.15), 0.012, 3.0)), gold())
		add(w, mesh("win_glass", func(): return G.rounded_box(Vector3(0.2, 0.03, 0.125), 0.01, 3.0)), win)
	for side in [-1, 1]:
		var sw := Node3D.new()
		sw.position = Vector3(1.6, 0.35, side * 0.405)
		sw.rotation = Vector3(0, side * 0.12, 0)
		body.add_child(sw)
		add(sw, mesh("side_win", func(): return G.rounded_box(Vector3(0.2, 0.11, 0.025), 0.03, 3.0)), gold())
		add(sw, mesh("side_glass", func(): return G.rounded_box(Vector3(0.17, 0.085, 0.03), 0.025, 3.0)), win)
	# Ladebuchttore: Mittelfuge und Seitenfugen als feine Linien
	add(body, mesh("door_seam", func(): return G.tube_x([[-2.35, 0.006, 0.006], [0.95, 0.006, 0.006]], 6)), dark, Vector3(0, 0.462, 0))
	for z in [-0.335, 0.335]:
		add(body, mesh("door_seam_side", func(): return G.tube_x([[-2.35, 0.005, 0.005], [0.95, 0.005, 0.005]], 6)), dark, Vector3(0, 0.372, z))
	for x in [-1.65, -1.0, -0.35, 0.3]:
		add(body, mesh("door_rib", func(): return G.tube_path(_arc_over(0.465, 0.452, 12), 0.005, 6)), dark, Vector3(x, 0, 0))
	# goldene Scharniere entlang der Ladebucht
	for side in [-1, 1]:
		for k in 11:
			add(body, mesh("hinge", func(): return G.rounded_box(Vector3(0.05, 0.022, 0.014), 0.005)), gold(), Vector3(-1.75 + k * 0.27, 0.33 - k * 0.006, side * 0.452))
	# goldener Ring hinter dem Cockpit
	var ring := TorusMesh.new()
	ring.inner_radius = 0.965
	ring.outer_radius = 1.0
	ring.rings = 64
	ring.ring_segments = 10
	add(body, ring, gold(), Vector3(1.32, 0.04, 0), Vector3(0, 0, PI * 0.5), Vector3(0.462, 1.0, 0.538))
	# RCS-Düsen an der Nase
	for side in [-1, 1]:
		for k in 3:
			add(body, mesh("rcs", func(): return G.tube_y([[0.0, 0.018, 0.018], [0.012, 0.018, 0.018]], 12)), dark, Vector3(2.2 + k * 0.06, 0.12, side * 0.27), Vector3(PI * 0.5 * side, 0, 0))
	# Schriftzug an den Rumpfseiten
	var dm := StandardMaterial3D.new()
	dm.albedo_texture = M.tex("res://assets/tex3d/aurora_side.png")
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.metallic = 0.8
	dm.roughness = 0.3
	for side in [-1, 1]:
		var q := QuadMesh.new()
		q.size = Vector2(1.5, 0.375)
		var dq := add(body, q, dm, Vector3(0.45, 0.1, side * 0.465), Vector3(0, 0.0 if side > 0 else PI, 0))
		dq.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# ---------- Flügel ----------
	for side in [-1, 1]:
		var wing := Node3D.new()
		wing.position = Vector3(0, -0.24, side * 0.34)
		body.add_child(wing)
		add(wing, mesh("wing_%d" % side, func(): return wing_mesh(side)), hull)
		# Höhenruder (Elevons) mit Spalt
		var elev := add(wing, mesh("elevon", func(): return G.rounded_box(Vector3(0.24, 0.045, 1.12), 0.018, 3.0)), mat("elevon", GREY, 0.2, 0.55), Vector3(-2.06, 0.0, side * 0.72))
		elev.rotation = Vector3(0, 0, 0.05)
		add(wing, mesh("wingtip_light", func(): return G.tube_y([[0.0, 0.0, 0.0], [0.015, 0.03, 0.03], [0.04, 0.03, 0.03], [0.055, 0.0, 0.0]], 12)),
			M.emissive(Color(0.3, 1.0, 0.4) if side < 0 else Color(1.0, 0.25, 0.2), 4.0), Vector3(-1.68, 0.0, side * 1.425))
		# goldene Zierleiste an der Vorderkante
		var le := [Vector3(1.05, 0.0, side * 0.02), Vector3(0.24, 0.0, side * 0.2), Vector3(-0.35, 0.004, side * 0.6), Vector3(-0.8, 0.008, side * 1.0), Vector3(-1.19, 0.012, side * 1.3)]
		add(wing, mesh("wing_gold_%d" % side, func(): return G.tube_path(le, 0.007, 8)), gold(), Vector3(-0.06, 0.03, 0))
		p["wing_%d" % side] = wing
		p["wing_y"] = wing.position.y
		if side < 0:
			var q := QuadMesh.new()
			q.size = Vector2(0.6, 0.6)
			var lm := StandardMaterial3D.new()
			lm.albedo_texture = M.tex("res://assets/tex3d/aurora_logo.png")
			lm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			lm.alpha_scissor_threshold = 0.5
			lm.roughness = 0.6
			var lq := add(wing, q, lm, Vector3(-1.05, 0.05, -0.8), Vector3(-PI * 0.5, PI * 0.5, 0))
			lq.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else:
			var lb := Label3D.new()
			lb.text = "AURORA"
			lb.font_size = 72
			lb.outline_size = 0
			lb.pixel_size = 0.0032
			lb.modulate = Color(0.06, 0.06, 0.08)
			lb.shaded = true
			lb.double_sided = false
			lb.position = Vector3(-1.1, 0.05, 0.7)
			lb.rotation = Vector3(-PI * 0.5, PI * 0.5, 0)
			wing.add_child(lb)

	# ---------- Seitenleitwerk ----------
	add(body, mesh("fin", func(): return fin_mesh()), hull)
	add(body, mesh("rudder_line", func(): return G.tube_path([Vector3(-2.42, 0.4, 0), Vector3(-2.47, 0.9, 0), Vector3(-2.52, 1.45, 0)], 0.04, 6)), mat("rudder", GREY, 0.2, 0.5), Vector3.ZERO, Vector3.ZERO, Vector3(1, 1, 0.5))
	add(body, mesh("fin_cap", func(): return G.rounded_box(Vector3(0.3, 0.035, 0.05), 0.015)), gold(), Vector3(-2.47, 1.56, 0))

	# ---------- OMS-Gondeln ----------
	for side in [-1, 1]:
		add(body, mesh("oms", func(): return oms_pod()), hull, Vector3(0, 0.33, side * 0.26))
		add(body, mesh("oms_bell", func(): return G.tube_x([[0.0, 0.05, 0.05], [-0.06, 0.06, 0.06], [-0.14, 0.085, 0.085]], 24, false, false)), mat("bell2", Color(0.3, 0.29, 0.28), 0.8, 0.35, true), Vector3(-2.6, 0.34, side * 0.26))
		add(body, mesh("oms_band", func(): return G.tube_x([[0.0, 0.168, 0.178, 0.0], [0.035, 0.168, 0.178, 0.0]], 32, false, false)), gold(), Vector3(-1.85, 0.335, side * 0.26))

	# ---------- Haupttriebwerke ----------
	var bell := mat("bell", Color(0.34, 0.32, 0.3), 0.85, 0.32, true)
	var exh := []
	for e in [Vector3(-2.6, 0.16, 0), Vector3(-2.6, -0.1, -0.19), Vector3(-2.6, -0.1, 0.19)]:
		add(body, mesh("bell", func(): return engine_bell()), bell, e)
		add(body, mesh("bell_rib", func(): return G.tube_x([[0.0, 0.08, 0.08], [-0.02, 0.08, 0.08]], 32, false, false)), steel, e + Vector3(-0.02, 0, 0))
		add(body, mesh("bell_glow", func(): return G.tube_x([[0.0, 0.13, 0.13], [-0.005, 0.13, 0.13]], 32, true, true)), M.emissive(Color(0.5, 0.35, 1.0), 0.7), e + Vector3(-0.32, 0, 0))
		var er := TorusMesh.new()
		er.inner_radius = 0.145
		er.outer_radius = 0.165
		er.rings = 40
		add(body, er, M.emissive(Color(0.55, 0.4, 1.0), 1.2), e + Vector3(-0.4, 0, 0), Vector3(0, 0, PI * 0.5))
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


## Bogen quer über die Rumpfoberseite (Spanten der Ladebuchttore)
static func _arc_over(top: float, half_w: float, n: int) -> Array:
	var out := []
	for i in n + 1:
		var a := PI * float(i) / n
		var ca := cos(a)
		var z := half_w * signf(ca) * pow(absf(ca), 0.6)
		var y := 0.0 + top * pow(sin(a), 0.8)
		out.append(Vector3(0, y + 0.004, z * 1.005))
	return out

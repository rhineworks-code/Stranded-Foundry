extends RefCounted
## Raumfähre AURORA. Modelle und Karten entstehen außerhalb (tools/aurora): weiße Paneele, schwarzer Hitzeschutz, Goldlinie,
## Panoramavisier mit Kabine dahinter, Triebwerke mit Kühlrohren, Fahrwerk – dazu das zerbrochene Wrack und Trümmer.
## Nase zeigt nach +X, Rumpfmitte liegt auf body (y = 0.85 über dem Boden).

const M := preload("res://scripts/view3d/mat.gd")
const DIR := "res://assets/aurora/"
const HullShader := preload("res://scripts/view3d/aurora.gdshader")
const PartShader := preload("res://scripts/view3d/aurora_teile.gdshader")
const DUST := Color(0.42, 0.26, 0.18)

static var _res := {}


static func _mesh(file: String, node: String) -> Mesh:
	var key := file + "/" + node
	if not _res.has(key):
		var s: Node = (load(DIR + file) as PackedScene).instantiate()
		for mi: MeshInstance3D in s.find_children("*", "MeshInstance3D", true, false):
			_res[file + "/" + String(mi.name)] = mi.mesh
		s.free()
	return _res.get(key)


static func hull_mesh() -> Mesh:
	return _mesh("aurora.glb", "Rumpf")


static func hull_mat(wreck := false, art := "schiff") -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = HullShader
	var n := "wrack" if wreck else art
	m.set_shader_parameter("farbe", load(DIR + n + "_farbe.png"))
	m.set_shader_parameter("normale", load(DIR + n + "_normal.png"))
	m.set_shader_parameter("orm", load(DIR + n + "_orm.png"))
	if not wreck:
		m.set_shader_parameter("schaden", load(DIR + "schiff_schaden.png"))
	return m


static func part_mat(dust := 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = PartShader
	m.set_shader_parameter("staub", dust)
	return m


static func glass() -> StandardMaterial3D:
	if not _res.has("glas"):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.012, 0.018, 0.028, 0.86)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.metallic = 0.25
		m.metallic_specular = 0.9
		m.roughness = 0.04
		m.clearcoat_enabled = true
		m.clearcoat = 1.0
		m.clearcoat_roughness = 0.02
		_res["glas"] = m
	return _res["glas"]


static func _add(parent: Node3D, m: Mesh, mat: Material, nm := "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	if nm != "":
		mi.name = nm
	parent.add_child(mi)
	return mi


# ---------------------------------------------------------------- heiles Schiff
static func build(r: Node3D, p: Dictionary, art := "schiff") -> void:
	var hull := hull_mat(false, art)
	p["hull_mat"] = hull
	var body := Node3D.new()
	body.position = Vector3(0, 0.85, 0)
	r.add_child(body)
	p["body"] = body
	_add(body, hull_mesh(), hull, "Rumpf")
	var tech := part_mat()
	p["tech_mat"] = tech
	_add(body, _mesh("aurora.glb", "Technik"), tech, "Technik")
	_add(body, _mesh("aurora.glb", "Scheiben"), glass(), "Scheiben").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Bildschirme auf dem Pult hinter dem Visier
	for i in 3:
		var q := QuadMesh.new()
		q.size = Vector2(0.092, 0.052)
		var g := _add(body, q, M.emissive([Color(1.0, 0.50, 0.20), Color(0.30, 0.62, 1.0), Color(1.0, 0.62, 0.28)][i], 1.1), "pult")
		g.position = Vector3(1.598, 0.137, (i - 1) * 0.108)
		g.rotation = Vector3(0, -PI * 0.5, 0)
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Positionslichter in den Flügelspitzen
	for s in [-1.0, 1.0]:
		var c := Color(0.15, 1.0, 0.35) if s > 0 else Color(1.0, 0.12, 0.08)
		var l := M.sphere(body, 0.016, M.emissive(c, 3.0), Vector3(-2.02, 0.198, s * 1.783), Vector3(2.4, 1.0, 0.7))
		l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Triebwerke: violette Glut in den Glocken, leuchtender Rand, Abgasstrahlen
	var exh := []
	for e in [Vector3(-2.985, 0.183, 0), Vector3(-2.985, -0.109, -0.204), Vector3(-2.985, -0.109, 0.204)]:
		var d := M.sphere(body, 0.112, M.emissive(Color(0.42, 0.30, 1.0), 0.75), e + Vector3(0.20, -0.01, 0), Vector3(0.10, 1, 1))
		d.name = "glut%d" % exh.size()
		d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var tm := TorusMesh.new()
		tm.inner_radius = 0.150
		tm.outer_radius = 0.158
		tm.rings = 56
		tm.ring_segments = 8
		var ring := _add(body, tm, M.emissive(Color(0.50, 0.36, 1.0), 1.5), "glutring%d" % exh.size())
		ring.position = e + Vector3(0.006, 0, 0)
		ring.rotation = Vector3(0, 0, PI * 0.5)
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		exh.append(M.particles(body, e + Vector3(-0.05, 0, 0), "exhaust"))
	p["exhaust"] = exh
	# Fahrwerk hängt am Rumpf und kippt beim Start mit; jedes Bein klappt um seinen Drehpunkt ein (gear_fold)
	var gear := Node3D.new()
	gear.name = "Fahrwerk"
	body.add_child(gear)
	var gm := part_mat()
	for i in 3:
		var bein := _add(gear, _gear_leg(i), gm, "Bein%d" % i)
		bein.position = GEAR_PIVOT[i]
	p["gear"] = gear


# ---------------------------------------------------------------- Fahrwerk
const GEAR_PIVOT := [Vector3(1.70, -0.27, 0.0), Vector3(-0.70, -0.25, 0.62), Vector3(-0.70, -0.25, -0.62)]      # Bug, rechts, links
static var _legs := []

## Ein Bein des Fahrwerks, Ursprung am Drehpunkt. Oberhalb der Räder etwas gestreckt, damit es fest im Rumpf sitzt.
static func _gear_leg(i: int) -> Mesh:
	if _legs.is_empty():
		var a: Array = _mesh("aurora.glb", "Fahrwerk").surface_get_arrays(0)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var ind: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var teil := PackedByteArray()
		teil.resize(v.size())
		for k in v.size():
			var q := v[k]
			teil[k] = 0 if q.x > 0.5 else (1 if q.z > 0.0 else 2)
			q.y += 0.045 * smoothstep(-0.62, -0.32, q.y)
			v[k] = q - GEAR_PIVOT[teil[k]]
		var listen := [PackedInt32Array(), PackedInt32Array(), PackedInt32Array()]
		for k in range(0, ind.size(), 3):
			var l: PackedInt32Array = listen[teil[ind[k]]]
			l.append(ind[k])
			l.append(ind[k + 1])
			l.append(ind[k + 2])
			listen[teil[ind[k]]] = l
		for t in 3:
			# nur die Punkte dieses Beins übernehmen, damit die Hüllbox stimmt
			var st := SurfaceTool.new()
			var b := a.duplicate()
			b[Mesh.ARRAY_VERTEX] = v
			b[Mesh.ARRAY_INDEX] = listen[t]
			var roh := ArrayMesh.new()
			roh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b)
			st.create_from(roh, 0)
			st.deindex()
			st.index()
			_legs.append(st.commit())
	return _legs[i]


## Fahrwerk einziehen: 0 = ausgefahren, 1 = im Rumpf verschwunden. Das Bugrad klappt nach vorn, die Haupträder zur Mitte.
static func gear_fold(gear: Node3D, f: float) -> void:
	gear.visible = f < 1.0
	for i in 3:
		var k := smoothstep(0.0 if i == 0 else 0.12, 0.88 if i == 0 else 1.0, f)
		var bein: Node3D = gear.get_child(i)
		bein.rotation = Vector3(0, 0, k * 1.60) if i == 0 else Vector3(k * PI * 0.5 * (1.0 if i == 1 else -1.0), 0, 0)
		bein.position = GEAR_PIVOT[i] + Vector3(0, smoothstep(0.35, 1.0, k) * 0.13, 0)


# ---------------------------------------------------------------- Pilot auf dem Sitz im Cockpit
## Knoten im Raum des Rumpfs (body); die Haltung wird einmal gesetzt
static func crew(body: Node3D) -> Dictionary:
	var pil := load("res://scripts/view3d/pilot.gd")
	var p: Dictionary = pil.body(func(_k):
		var g := Node3D.new()
		var f := Node3D.new()
		g.add_child(f)
		return {"root": g, "flash": f})
	var r: Node3D = p["root"]
	r.name = "Pilot"
	r.scale = Vector3.ONE * 0.26
	r.position = Vector3(1.290, -0.110, -0.065)          # Becken auf der Sitzfläche
	body.add_child(r)
	crew_pose(p, 0.1)
	# schwacher Schein der Anzeigen, damit man den Piloten durch das getönte Glas sieht
	var l := M.light(body, Vector3(1.52, 0.30, 0.0), Color(1.0, 0.86, 0.72), 0.75)
	l.light_energy = 0.55
	l.light_specular = 0.2
	p["schein"] = l
	return p


static func crew_pose(p: Dictionary, dt: float) -> void:
	load("res://scripts/view3d/pilot.gd").update(p, {"moving": false, "mining": false, "mine": 0.0, "night": 0.0, "wpn": "", "kick": 0.0, "sit": true, "phase": -1.0}, dt)


# ---------------------------------------------------------------- Wrack: zerbrochen, liegt auf dem Boden (y = 0)
## Lage des Notausstiegs im Wrack: rechnet Punkte in den Raum der Luke um (Werte aus tools/aurora/luke.py)
const LUKE := Transform3D(Vector3(0.998021, 0.039280, 0.049099), Vector3(-0.034899, 0.995588, -0.087103), Vector3(-0.052304, 0.085217, 0.994989), Vector3(-1.294681, -0.340418, -0.453441))
const LUKE_ORT := Vector3(1.40, 0.0, 1.42)          # hier liegt die abgesprengte Luke


static func wreck(r: Node3D, dust := DUST) -> Dictionary:
	var h := hull_mat(true)
	var t := part_mat(1.0)
	for m in [h, t]:
		m.set_shader_parameter("staub", 1.0)
		m.set_shader_parameter("staub_farbe", dust)
	var root := Node3D.new()
	r.add_child(root)
	_add(root, _mesh("aurora_wrack.glb", "Haut"), h)
	_add(root, _mesh("aurora_wrack.glb", "Innen"), t)
	_add(root, _mesh("aurora_wrack.glb", "Technik"), t)
	_add(root, _mesh("aurora_wrack.glb", "Scheiben"), glass()).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Notausstieg: Öffnung mit Rahmen und kurzem Schacht, die Luke liegt davor im Sand
	h.set_shader_parameter("luke", Projection(LUKE))
	h.set_shader_parameter("luke_art", 1)
	t.set_shader_parameter("luke", Projection(LUKE))
	t.set_shader_parameter("luke_art", 1)
	t.set_shader_parameter("luke_rand", 0.004)
	var t2 := part_mat(1.0)
	var h2: ShaderMaterial = h.duplicate()
	h2.set_shader_parameter("luke", Projection.IDENTITY)
	h2.set_shader_parameter("luke_art", 2)
	for m in [t2]:
		m.set_shader_parameter("staub", 0.7)
		m.set_shader_parameter("staub_farbe", dust)
	_add(root, _mesh("aurora_luke.glb", "Rahmen"), t2, "Rahmen")
	var lu := Node3D.new()
	lu.name = "Luke"
	lu.position = LUKE_ORT
	lu.basis = Basis(Vector3.UP, 0.55) * Basis(Vector3.RIGHT, -PI * 0.5 + 0.30) * Basis(Vector3.BACK, 0.25)
	_add(lu, _mesh("aurora_luke.glb", "Luke"), h2)
	_add(lu, _mesh("aurora_luke.glb", "Luke_i"), t2)
	root.add_child(lu)
	_schott(root)
	return {"root": root, "hull_mat": h, "part_mat": t, "luke": lu}


## Hinter dem abgerissenen rechten Triebwerk schließt ein Schott den Rumpf ab: Druckplatte, Bolzen und die Stümpfe
## der Treibstoffleitungen. Ohne sieht man durch die Öffnung in den leeren Rumpf.
static func _schott(root: Node3D) -> void:
	var n := Node3D.new()
	n.name = "Schott"
	n.position = Vector3(-2.795, 0.183, -0.165)
	n.basis = Basis(Vector3.UP, -0.20) * Basis(Vector3.BACK, PI * 0.5)      # Y zeigt nach hinten aus dem Rumpf heraus
	root.add_child(n)
	var platte := M.paint(Color(0.075, 0.072, 0.070), 0.72)
	var stahl := M.chrome(Color(0.26, 0.25, 0.25), 0.50)
	var messing := M.chrome(Color(0.42, 0.30, 0.16), 0.48)
	M.turned(n, "schott_p", [[0.128, 0.0], [0.128, 0.006], [0.098, 0.006], [0.094, 0.001], [0.058, 0.001], [0.054, 0.012], [0.0, 0.012]], platte, Vector3.ZERO)
	for i in 10:
		var a := i * TAU / 10.0
		M.sphere(n, 0.0055, stahl, Vector3(cos(a) * 0.084, 0.003, sin(a) * 0.084), Vector3(1, 0.7, 1))
	# Hauptleitung, abgerissen, und drei kleinere daneben
	M.turned(n, "schott_r", [[0.030, 0.0], [0.030, 0.034], [0.034, 0.036], [0.033, 0.041], [0.024, 0.040], [0.022, 0.014], [0.0, 0.014]], stahl, Vector3(0, 0.010, 0))
	for i in 3:
		var a := 0.6 + i * TAU / 3.0
		M.turned(n, "schott_k", [[0.0095, 0.0], [0.0095, 0.024], [0.0065, 0.025], [0.006, 0.008], [0.0, 0.008]], messing, Vector3(cos(a) * 0.064, 0.0, sin(a) * 0.064))
	# Einspritzplatten im Hals der beiden Düsen, in die man von hinten hineinsieht
	for e in [[Vector3(-2.768, 0.430, -0.366), 1.0], [Vector3(-2.714, 0.170, -0.534), 0.86]]:
		var d := Node3D.new()
		d.position = e[0]
		d.basis = n.basis.scaled_local(Vector3.ONE * float(e[1]))
		root.add_child(d)
		M.turned(d, "schott_e", [[0.098, 0.0], [0.060, 0.0], [0.056, 0.005], [0.044, 0.005], [0.041, 0.001], [0.030, 0.001], [0.027, 0.006], [0.013, 0.006], [0.011, 0.014], [0.0, 0.015]], stahl, Vector3.ZERO)
		for i in 12:
			var a := i * TAU / 12.0
			M.sphere(d, 0.0032, platte, Vector3(cos(a) * 0.050, 0.005, sin(a) * 0.050))


## Einzelnes Trümmerstück der Außenhaut (0..9)
static func debris(i: int, dust := DUST) -> Node3D:
	if not _res.has("deb_h" + dust.to_html()):
		var h := hull_mat()
		h.set_shader_parameter("damage", 0.85)
		var t := part_mat(1.0)
		for m in [h, t]:
			m.set_shader_parameter("staub", 0.8)
			m.set_shader_parameter("staub_farbe", dust)
		_res["deb_h" + dust.to_html()] = h
		_res["deb_t" + dust.to_html()] = t
	var n := Node3D.new()
	i = posmod(i, 10)
	_add(n, _mesh("aurora_truemmer.glb", "T%d" % i), _res["deb_h" + dust.to_html()])
	_add(n, _mesh("aurora_truemmer.glb", "T%d_i" % i), _res["deb_t" + dust.to_html()])
	return n


## Boden der Absturzstelle: 0 Ebene, 1 aufgeworfene Erde am Wrack, 2 Bergkranz
static func ground_mat(teil: int) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://scripts/intro/site_ground.gdshader")
	m.set_shader_parameter("ground_a", load("res://assets/terrain/ground_a.res"))
	m.set_shader_parameter("ground_n", load("res://assets/terrain/ground_n.res"))
	m.set_shader_parameter("macro", Gfx.terrain("macro"))
	if teil != 1:
		m.set_shader_parameter("rock_a", load("res://assets/echt/wand_a.webp"))
		m.set_shader_parameter("berge_n", load("res://assets/terrain/berge_normal.png"))
		m.set_shader_parameter("berge_m", load("res://assets/terrain/berge_maske.png"))
		m.set_shader_parameter("mitte", load("res://assets/terrain/berge_mitte.res"))
	m.set_shader_parameter("teil", teil)
	return m


## aufgeschobene Erde rund um das Wrack: feines Bodenstück mit demselben Werkstoff wie die Umgebung
static var _mound := {}            # Raster der Erdhöhen: {h, nx, step}

## boden: Höhe des Geländes an einer Stelle (im Maß des Wracks). Die Aufschüttung läuft außen auf diese Höhe aus
static func mound(parent: Node3D, mat: Material, low := false, boden := Callable()) -> MeshInstance3D:
	var fn := FastNoiseLite.new()
	fn.seed = 5
	fn.frequency = 0.9
	fn.fractal_octaves = 4
	var seg := [[Vector2(-0.7, 0.05), Vector2(2.1, -0.10), 0.44], [Vector2(2.1, -0.10), Vector2(3.15, -0.18), 0.22], [Vector2(-3.0, -0.42), Vector2(-1.2, -0.10), 0.46],
		[Vector2(-0.6, 0.4), Vector2(-1.0, 0.95), 0.35], [Vector2(-2.6, -1.2), Vector2(-1.4, -0.9), 0.30], [Vector2(-1.4, 2.15), Vector2(-0.6, 2.45), 0.20]]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var x0 := -8.0
	var z0 := -4.4
	var step := 0.11 if not low else 0.22
	var nx := int(13.2 / step)
	var nz := int(9.0 / step)
	var hs := PackedFloat32Array()
	for j in nz + 1:
		for i in nx + 1:
			var p := Vector2(x0 + i * step, z0 + j * step)
			var d := 9.0
			for q in seg:
				var c := Geometry2D.get_closest_point_to_segment(p, q[0], q[1])
				d = minf(d, p.distance_to(c) - q[2])
			var n := fn.get_noise_2d(p.x, p.y)
			var n2 := fn.get_noise_2d(p.x * 4.0 + 40.0, p.y * 4.0)
			var h := 0.0
			if d < 0.0:
				h = 0.13 + 0.05 * n
			else:
				h = 0.24 * exp(-pow((d - 0.05) / 0.34, 2.0)) * (0.62 + 0.9 * maxf(n + 0.25, 0.0)) + 0.030 * n2 * exp(-d * 1.4)
			h += 0.26 * exp(-pow(p.distance_to(Vector2(3.35, -0.2)) / 0.62, 2.0)) * (0.8 + n)      # Bug schiebt Erde vor sich her
			h -= smoothstep(0.9, 2.2, d) * 0.10
			# vor dem Notausstieg ist die Erde niedergetreten
			var gang := p.distance_to(Geometry2D.get_closest_point_to_segment(p, Vector2(1.34, 0.44), Vector2(1.62, 1.75)))
			h = lerpf(minf(h, 0.045 + 0.03 * n2), h, smoothstep(0.13, 0.42, gang + 0.05 * n))
			st.set_uv2(Vector2(h, 0.0))
			if boden.is_valid():
				h += float(boden.call(p.x, p.y)) * smoothstep(0.0, 0.75, d) - 0.02 * smoothstep(0.55, 0.9, d)
			st.set_uv(p * 0.1)
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(p.x, h, p.y))
			hs.append(h)
	_mound = {"h": hs, "nx": nx, "nz": nz, "step": step}
	for j in nz:
		for i in nx:
			var a := j * (nx + 1) + i
			for q in [a, a + 1, a + nx + 2, a, a + nx + 2, a + nx + 1]:
				st.add_index(q)
	st.generate_normals()
	st.generate_tangents()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	parent.add_child(mi)
	var lu := parent.find_child("Luke", true, false) as Node3D
	if lu != null:
		lu.position.y = mound_height(lu.position.x, lu.position.z) + 0.045
	return mi


## Höhe der aufgeworfenen Erde im Raum des Wracks (0 außerhalb)
static func mound_height(x: float, z: float) -> float:
	if _mound.is_empty():
		return 0.0
	var fx: float = (x + 8.0) / _mound["step"]
	var fz: float = (z + 4.4) / _mound["step"]
	var i := floori(fx)
	var j := floori(fz)
	if i < 0 or j < 0 or i >= int(_mound["nx"]) or j >= int(_mound["nz"]):
		return 0.0
	fx -= i
	fz -= j
	var h: PackedFloat32Array = _mound["h"]
	var a := j * (int(_mound["nx"]) + 1) + i
	var b := a + int(_mound["nx"]) + 1
	# gleiche Diagonale wie im Netz
	if fx >= fz:
		return h[a] + (h[a + 1] - h[a]) * fx + (h[b + 1] - h[a + 1]) * fz
	return h[a] + (h[b + 1] - h[b]) * fx + (h[b] - h[a]) * fz


static var _wreck_h := PackedByteArray()

## Oberkante des Wracks im Raum des Wracks (Höhenkarte aus tools/aurora/hoehe.py)
static func wreck_height(x: float, z: float) -> float:
	if _wreck_h.is_empty():
		_wreck_h = FileAccess.get_file_as_bytes(DIR + "wrack_hoehe.bin")
		if _wreck_h.size() != 384 * 264:
			_wreck_h.resize(384 * 264)
	var i := roundi((x + 4.6) / 0.02)
	var j := roundi((z + 2.6) / 0.02)
	return 0.0 if i < 0 or j < 0 or i >= 384 or j >= 264 else _wreck_h[j * 384 + i] / 127.5


## Offenes Feuer aus Flammenflächen
static func flames(parent: Node3D, at: Vector3, s: float, n := 3) -> Array:
	var out := []
	for i in n:
		var mi := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(0.95, 1.5) * s * [1.0, 0.72, 0.6][i]
		q.center_offset = Vector3(0, q.size.y * 0.42, 0)
		mi.mesh = q
		var fm := ShaderMaterial.new()
		fm.shader = load("res://scripts/intro/flame.gdshader")
		fm.set_shader_parameter("noise_tex", Gfx.terrain("macro"))
		fm.set_shader_parameter("seed", at.x * 3.7 + i * 1.31)
		mi.material_override = fm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = at + [Vector3.ZERO, Vector3(0.36, -0.03, 0.10), Vector3(-0.34, -0.02, -0.12)][i] * s
		mi.extra_cull_margin = 1.0
		parent.add_child(mi)
		out.append(mi)
	return out


## dunkle Rauchsäule über einem Brandherd
static func smoke(parent: Node3D, at: Vector3, s: float) -> CPUParticles3D:
	var p := M.particles(parent, at, "smoke")
	p.amount = 44
	p.lifetime = 7.5
	p.preprocess = 7.5
	p.scale_amount_min = 1.2 * s
	p.scale_amount_max = 2.0 * s
	p.color_ramp.offsets = PackedFloat32Array([0.0, 0.05, 0.35, 1.0])
	p.color_ramp.colors = PackedColorArray([Color(0.20, 0.15, 0.12, 0.0), Color(0.13, 0.12, 0.115, 0.62), Color(0.20, 0.19, 0.185, 0.42), Color(0.42, 0.41, 0.40, 0.0)])
	return p

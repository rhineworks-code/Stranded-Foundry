extends RefCounted
## Erzvorkommen: Brocken aus gescannten Steinen, Kristalle und Ölquellen.

const M := preload("res://scripts/view3d/mat.gd")
const G := preload("res://scripts/view3d/meshgen.gd")
const Flora := preload("res://scripts/view3d/flora.gd")


## Gröbere Stufen für die Ferne erzeugen (Godot wählt sie je nach Bildgröße selbst)
static func with_lods(src: ArrayMesh) -> ArrayMesh:
	var im := ImporterMesh.new()
	for s in src.get_surface_count():
		var st := SurfaceTool.new()
		st.create_from(src, s)
		st.index()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays(), [], {}, src.surface_get_material(s))
	im.generate_lods(40.0, 60.0, [])
	return im.get_mesh()


const OreRockShader := preload("res://scripts/view3d/orerock.gdshader")
## host/vein wie im Geländeshader (ore_look), damit Brocken und Boden dasselbe Gestein sind
const ORE_STYLE := {
	1: {"host": Vector3(0.70, 0.84, 1.06), "vein": Vector3(0.27, 0.34, 0.46), "metal": 0.40, "rough": 0.36, "rich": 0.95},
	2: {"host": Vector3(1.90, 0.82, 0.40), "vein": Vector3(0.95, 0.34, 0.09), "metal": 0.2, "rough": 0.38, "rich": 0.95, "patina": Vector3(0.12, 0.40, 0.31)},
	3: {"host": Vector3(0.15, 0.15, 0.16), "vein": Vector3(0.010, 0.010, 0.012), "metal": 0.0, "rough": 0.16, "rich": 0.8, "hrough": 0.32},
	4: {"host": Vector3(2.20, 2.00, 1.64), "vein": Vector3(0.78, 0.72, 0.58), "metal": 0.0, "rough": 0.75, "rich": 0.45},
	6: {"host": Vector3(0.72, 1.25, 0.46), "vein": Vector3(0.24, 0.74, 0.08), "metal": 0.0, "rough": 0.35, "rich": 0.55, "glow": 0.5, "crystal": [Color(0.4, 0.95, 0.3), 0.1, 0.3, 1.6]},
	8: {"host": Vector3(1.05, 0.92, 1.05), "vein": Vector3(0.80, 0.78, 0.92), "metal": 0.55, "rough": 0.24, "rich": 0.8, "crystal": [Color(0.84, 0.86, 0.95), 0.85, 0.2, 0.0]},
	9: {"host": Vector3(0.75, 1.25, 1.55), "vein": Vector3(0.30, 0.80, 0.95), "metal": 0.0, "rough": 0.12, "rich": 0.6, "glow": 0.10, "crystal": [Color(0.42, 0.82, 0.98), 0.0, 0.06, 0.35]},
	10: {"host": Vector3(1.75, 1.45, 0.50), "vein": Vector3(0.90, 0.72, 0.06), "metal": 0.0, "rough": 0.55, "rich": 0.95, "crystal": [Color(0.95, 0.80, 0.10), 0.0, 0.30, 0.0]},
	11: {"host": Vector3(0.45, 0.60, 0.70), "vein": Vector3(0.06, 0.75, 0.52), "metal": 0.0, "rough": 0.40, "rich": 0.6, "glow": 0.55, "crystal": [Color(0.10, 0.90, 0.65), 0.0, 0.35, 1.3]},
	7: {"host": Vector3(0.95, 0.64, 1.35), "vein": Vector3(0.48, 0.19, 0.86), "metal": 0.0, "rough": 0.16, "rich": 0.5, "glow": 0.35, "crystal": [Color(0.72, 0.38, 1.0), 0.1, 0.1, 2.2]},
}


## Ölquelle: glänzende schwarze Lache mit Quellrand
static func oil_seep(variant: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 555 + variant
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 36
	var rad := []
	for i in n:
		rad.append(0.39 + sin(i * TAU / n * 3.0 + variant) * 0.05 + sin(i * TAU / n * 5.0 + variant * 2.0) * 0.03)
	for i in n:
		var a0 := i * TAU / n
		var a1 := (i + 1) * TAU / n
		st.add_vertex(Vector3(0, 0.025, 0))
		st.add_vertex(Vector3(cos(a1) * rad[(i + 1) % n], 0.02, sin(a1) * rad[(i + 1) % n]))
		st.add_vertex(Vector3(cos(a0) * rad[i], 0.02, sin(a0) * rad[i]))
	st.generate_normals()
	var mesh := st.commit()
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.02, 0.02, 0.03)
	m.metallic = 0.2
	m.roughness = 0.05
	m.clearcoat_enabled = true
	m.clearcoat_roughness = 0.02
	m.metallic_specular = 1.0
	mesh.surface_set_material(0, m)
	# Rand aus dunklen Steinen
	var rim := SurfaceTool.new()
	rim.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 7:
		var a := rng.randf() * TAU
		var d: float = 0.42
		rim.append_from(G.boulder(Vector3(1, 0.65, 0.9) * rng.randf_range(0.06, 0.1), 4, 12, 0.05, 0.06, 70 + i), 0,
			Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(cos(a) * d, 0.02, sin(a) * d)))
	rim.commit(mesh)
	var rm := M.stone(Color(0.3, 0.27, 0.25), 3.0)
	mesh.surface_set_material(1, rm)
	return mesh


static func _ore_mat(c: Color, metal: float, rough: float, glow := 0.0) -> StandardMaterial3D:
	var m: StandardMaterial3D = M.stone(c, 2.6).duplicate()
	m.metallic = metal
	m.roughness = rough
	m.normal_scale = 0.8
	if metal > 0.5:
		m.metallic_specular = 0.8
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = M.vivid(c)
		m.emission_energy_multiplier = glow * 0.35
		m.normal_enabled = rough >= 0.2
	if rough < 0.2:
		# Kristall: klar, glänzend, von innen leuchtend
		m.albedo_texture = null
		m.albedo_color = c
		m.clearcoat_enabled = true
		m.clearcoat_roughness = 0.05
		m.metallic_specular = 0.9
		m.rim_enabled = true
		m.rim = 0.8
	return m


## Edelkristall: klar, mit Rissen und Schlieren im Inneren, leuchtet schwach von innen
static func _kristall_mat(c: Color, glow: float) -> ShaderMaterial:
	var l := c.srgb_to_linear()
	var f := Vector3(l.r, l.g, l.b)
	var m := ShaderMaterial.new()
	m.shader = preload("res://scripts/view3d/eis.gdshader")
	m.set_shader_parameter("risse", load("res://assets/echt/eis.webp"))
	m.set_shader_parameter("macro", Gfx.terrain("macro"))
	m.set_shader_parameter("tief", f * 0.07)
	m.set_shader_parameter("flach", f * 0.42)
	m.set_shader_parameter("streu", f * 0.35)
	m.set_shader_parameter("leuchten", f * f * glow * 0.55)
	m.set_shader_parameter("riss_k", 0.45)
	m.set_shader_parameter("reif_k", 0.0)
	m.set_shader_parameter("kachel", 4.5)
	m.set_shader_parameter("night", 0.6)
	return m


## small = sparsames Mesh für die vielen Nebenbrocken
static func ore_rock_mat(kind: int) -> ShaderMaterial:
	var sty: Dictionary = ORE_STYLE[kind]
	var m := ShaderMaterial.new()
	m.shader = OreRockShader
	m.set_shader_parameter("ground_a", load("res://assets/terrain/ground_a.res"))
	m.set_shader_parameter("ground_n", load("res://assets/terrain/ground_n.res"))
	m.set_shader_parameter("host", sty["host"])
	m.set_shader_parameter("vein", sty["vein"])
	m.set_shader_parameter("metal", sty["metal"])
	m.set_shader_parameter("vein_rough", sty["rough"])
	m.set_shader_parameter("richness", sty["rich"])
	m.set_shader_parameter("host_rough", sty.get("hrough", 0.0))
	m.set_shader_parameter("glow", sty.get("glow", 0.0))
	m.set_shader_parameter("patina", sty.get("patina", Vector3.ZERO))
	m.set_shader_parameter("patina_amount", 0.55 if sty.has("patina") else 0.0)
	return m


static func ore_deposit(kind: int, variant: int, small := false) -> ArrayMesh:
	var sty: Dictionary = ORE_STYLE[kind]
	var rng := RandomNumberGenerator.new()
	rng.seed = kind * 31 + variant * 7 + (500 if small else 0)
	var rock := SurfaceTool.new()
	rock.begin(Mesh.PRIMITIVE_TRIANGLES)
	var host: Array = []            # [Mitte, Radius] der Felsen für die Kristalle
	# Hauptblock, angelehnte Bruchstücke, Splitter am Fuß
	var parts := [[0.30, Vector3.ZERO, 3 if small else 7, 14]]
	if not small:
		for i in 3 + variant:
			var a := i * 2.4 + rng.randf()
			var r := rng.randf_range(0.10, 0.19)
			parts.append([r, Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.24, 0.36), 4, 12])
		for i in 3:
			var a := rng.randf() * TAU
			parts.append([rng.randf_range(0.035, 0.07), Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.34, 0.50), 2, 10])
	for i in parts.size():
		var r: float = parts[i][0]
		var rv := Vector3(r * rng.randf_range(0.9, 1.15), r * rng.randf_range(0.70, 1.0), r * rng.randf_range(0.8, 1.05))
		if kind == 3:
			rv.y *= 0.8
		var p: Vector3 = parts[i][1]
		p.y = rv.y * 0.36
		var tilt := Basis(Vector3(rng.randf() - 0.5, 0, rng.randf() - 0.5).normalized(), rng.randf_range(0.0, 0.45))
		# gescannte Bruchsteine, auf die gewünschte Größe gezogen
		var form: Mesh = load("res://assets/echt/block%d_%d.res" % [1 + (kind * 5 + variant * 3 + i * 17) % 7, 1 if small else (0 if i == 0 else (1 if r > 0.09 else 2))])
		rock.append_from(form, 0, Transform3D(tilt * Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(rv * 1.12), p))
		if r > 0.09:
			host.append([p, rv])
	var mesh := rock.commit()
	mesh.surface_set_material(0, ore_rock_mat(kind))
	if sty.has("crystal"):
		# Kristalle wachsen aus dem Gestein
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var slim := kind == 7
		for i in (4 if small else 9):
			var h: Array = host[rng.randi() % host.size()]
			var hr: Vector3 = h[1]
			var a := rng.randf() * TAU
			var el := rng.randf_range(0.35, 1.3)
			var dirv := Vector3(cos(a) * cos(el), sin(el), sin(a) * cos(el))
			var pos: Vector3 = h[0] + dirv * hr * 0.72
			var yv := (dirv + Vector3.UP * (1.3 if slim else 0.4)).normalized()
			var xv := yv.cross(Vector3(0.3, 0.1, 0.9).normalized()).normalized()
			var sz := rng.randf_range(0.030, 0.055) * (1.0 if slim else 0.85)
			if kind == 8:
				st.append_from(G.crystal(sz, sz * rng.randf_range(3.4, 6.5) * 0.6, i * 7 + kind + variant), 0, Transform3D(Basis(xv, yv, xv.cross(yv)), pos))
			else:
				# Kristallstufe: ein großer, daneben zwei kleine
				for j in (1 if small else 3):
					var kl := 1.0 if j == 0 else rng.randf_range(0.35, 0.6)
					var weg := (xv * cos(j * 2.4 + i) + xv.cross(yv) * sin(j * 2.4 + i)) * sz * (0.0 if j == 0 else 1.1)
					Flora._prism(st, rng, pos + weg, yv + weg * 9.0, sz * kl, sz * rng.randf_range(2.6, 5.0) * kl * (1.0 if slim else 0.6), rng.randf_range(0.9, 1.7), rng.randf() * 6.0, 0.10, rng.randf_range(0.80, 0.98))
		st.commit(mesh)
		var c: Array = sty["crystal"]
		mesh.surface_set_material(mesh.get_surface_count() - 1, _ore_mat(c[0], c[1], c[2], c[3]) if kind == 8 else _kristall_mat(c[0], c[3]))
	return with_lods(mesh)

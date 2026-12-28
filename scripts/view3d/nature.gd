extends RefCounted
## Prozedurale 3D-Meshes für Bäume, Felsen und Erzbrocken.

const M := preload("res://scripts/view3d/mat.gd")
const G := preload("res://scripts/view3d/meshgen.gd")
const FoliageShader := preload("res://scripts/view3d/foliage.gdshader")


static func _noise() -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = 3
	n.frequency = 1.6
	return n


## Kugel mit Rauschen verbeulen
static func _blob(radius: float, seg: int, rings: int, bump: float, seed_off: float, squash := 1.0) -> ArrayMesh:
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	sm.radial_segments = seg
	sm.rings = rings
	var arr := sm.get_mesh_arrays()
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var n := _noise()
	for i in verts.size():
		var v := verts[i]
		var d := n.get_noise_3d(v.x * 2.0 + seed_off, v.y * 2.0, v.z * 2.0)
		v += norms[i] * d * bump * radius
		v.y *= squash
		verts[i] = v
	arr[Mesh.ARRAY_VERTEX] = verts
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	# Normalen neu berechnen
	var st := SurfaceTool.new()
	st.create_from(am, 0)
	st.generate_normals()
	return st.commit()


static func foliage_mat(path: String, tint: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = FoliageShader
	m.set_shader_parameter("leaf_tex", M.tex(path))
	m.set_shader_parameter("tint", tint)
	return m


const CardShader := preload("res://scripts/view3d/foliage_card.gdshader")
static var card_mats: Array = []


static func card_mat(path: String, tint: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = CardShader
	m.set_shader_parameter("leaf_tex", M.tex(path))
	m.set_shader_parameter("tint", tint)
	card_mats.append(m)
	return m


## Eine Laub-Karte (Quad) mit nach außen zeigender Normale und Verschattung
static func _card(st: SurfaceTool, c: Vector3, basis: Basis, w: float, h: float, nrm: Vector3, ao: float, x0 := -0.5) -> void:
	var cs := [Vector3(x0 * w, -h * 0.5, 0), Vector3((x0 + 1.0) * w, -h * 0.5, 0), Vector3((x0 + 1.0) * w, h * 0.5, 0), Vector3(x0 * w, h * 0.5, 0)]
	var uv := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
	for i in [0, 1, 2, 0, 2, 3]:
		st.set_color(Color(ao, ao, ao))
		st.set_normal(nrm)
		st.set_uv(uv[i])
		st.add_vertex(c + basis * cs[i])


## Ast/Stammstück von a nach b (verjüngt)
static func _limb_mesh(st: SurfaceTool, a: Vector3, b: Vector3, r0: float, r1: float, seg := 7) -> void:
	var cm := CylinderMesh.new()
	cm.top_radius = r1
	cm.bottom_radius = r0
	cm.height = a.distance_to(b)
	cm.radial_segments = seg
	cm.rings = 1
	cm.cap_top = false
	cm.cap_bottom = false
	var y := (b - a).normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	var z := x.cross(y).normalized()
	st.append_from(cm, 0, Transform3D(Basis(x, y, z), (a + b) * 0.5))


static func _rand_basis(rng: RandomNumberGenerator) -> Basis:
	return Basis(Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized(), rng.randf() * TAU)


## Laubbaum (realistisch): Stamm mit Ästen, Krone aus vielen Laub-Karten.
## Maßstab: 1 Einheit ≈ 2 m → 3,6–4,8 Einheiten ≈ 7–10 m
static func tree(variant: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 100 + variant
	var H: float = [4.2, 3.6, 4.8][variant % 3]
	var th := H * 0.5
	var cy := H * 0.66
	var rx := H * (0.27 if variant != 2 else 0.22)
	var ry := H * 0.3
	var trunk := SurfaceTool.new()
	trunk.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Stamm leicht gebogen, Wurzelanlauf
	var lean := Vector3(rng.randf_range(-0.12, 0.12), 0, rng.randf_range(-0.12, 0.12))
	var p0 := Vector3.ZERO
	var r := 0.12 + variant * 0.01
	for i in 4:
		var p1 := Vector3(0, th * (i + 1) / 4.0 + (0.4 if i == 3 else 0.0), 0) + lean * (i + 1) * 0.25
		p0 = p1
		r *= 0.82
	var tq: Array = G.smooth([Vector3.ZERO, Vector3(0, 0.22, 0) + lean * 0.1, Vector3(0, th * 0.4, 0) + lean * 0.7, Vector3(0, th * 0.8, 0) + lean * 0.6, p0], [2.0, 1.25, 1.0, 0.82, 0.45], 3)
	trunk.append_from(G.sweep(tq[0], 0.125 + variant * 0.01, 12, tq[1]), 0, Transform3D())
	for i in 5:
		# Wurzelanläufe
		var ra := i * TAU / 5 + rng.randf() * 0.6
		var rd := Vector3(cos(ra), 0, sin(ra))
		var rq: Array = G.smooth([rd * 0.05 + Vector3(0, 0.3, 0), rd * 0.17 + Vector3(0, 0.1, 0), rd * 0.42 + Vector3(0, -0.03, 0)], [1.0, 0.9, 0.3], 3)
		trunk.append_from(G.sweep(rq[0], 0.07, 7, rq[1]), 0, Transform3D())
	var leaves := SurfaceTool.new()
	leaves.begin(Mesh.PRIMITIVE_TRIANGLES)
	var center := Vector3(lean.x, cy, lean.z)
	var spots: Array = []
	var nb := 6 + variant
	for i in nb:
		var a := i * TAU / nb + rng.randf_range(-0.3, 0.3)
		var y0 := th * rng.randf_range(0.65, 1.05)
		var base := Vector3(0, y0, 0) + lean * (y0 / th)
		var dir := Vector3(cos(a), rng.randf_range(0.55, 1.0), sin(a)).normalized()
		var L := rng.randf_range(0.9, 1.4) * H / 4.2
		var tip := base + dir * L
		var lq: Array = G.smooth([base, base.lerp(tip, 0.5) + Vector3(0, -0.09, 0), tip], [1.0, 0.65, 0.25], 3)
		trunk.append_from(G.sweep(lq[0], 0.055, 7, lq[1]), 0, Transform3D())
		for k in 4:
			spots.append(base.lerp(tip, 0.45 + k * 0.2) + Vector3(rng.randf_range(-0.2, 0.2), rng.randf_range(-0.1, 0.25), rng.randf_range(-0.2, 0.2)))
	for i in 34 + variant * 5:
		var v := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1))
		if v.length() > 1.0:
			v = v.normalized() * rng.randf_range(0.4, 1.0)
		spots.append(center + Vector3(v.x * rx, v.y * ry, v.z * rx))
	for sp in spots:
		var rel: Vector3 = sp - center
		var outw := clampf(Vector3(rel.x / rx, rel.y / ry, rel.z / rx).length(), 0.0, 1.0)
		var nrm := (rel.normalized() + Vector3(0, 0.35, 0)).normalized()
		var ao := clampf(0.42 + outw * 0.4 + (rel.y / ry) * 0.18, 0.3, 1.05)
		for k in 3:
			var sz := rng.randf_range(0.85, 1.25) * H / 4.2
			_card(leaves, sp, _rand_basis(rng), sz, sz, nrm, ao)
	var mesh := leaves.commit()
	var tints := [Color(1.2, 1.2, 1.15), Color(1.3, 1.2, 1.0), Color(1.12, 1.2, 1.1)]
	mesh.surface_set_material(0, card_mat("res://assets/tex3d/leafcard_b.png" if variant == 1 else "res://assets/tex3d/leafcard_a.png", tints[variant % 3]))
	trunk.commit(mesh)
	mesh.surface_set_material(1, M.textured("res://assets/tex3d/bark.png", Color(1.0, 0.97, 0.94), 2.0))
	return mesh


## Nadelbaum (Fichte): Stamm und Astquirle aus Nadel-Karten, ≈ 11 m
static func pine() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var H := 5.6
	var trunk := SurfaceTool.new()
	trunk.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tq: Array = G.smooth([Vector3.ZERO, Vector3(0, 0.25, 0), Vector3(0, H * 0.5, 0), Vector3(0, H, 0)], [1.7, 1.1, 0.7, 0.1], 3)
	trunk.append_from(G.sweep(tq[0], 0.125, 10, tq[1]), 0, Transform3D())
	var leaves := SurfaceTool.new()
	leaves.begin(Mesh.PRIMITIVE_TRIANGLES)
	var levels := 17
	for l in levels:
		var f := float(l) / (levels - 1)
		var y := lerpf(0.9, H - 0.25, f)
		var R := lerpf(1.55, 0.22, f)
		var n := 9 if f < 0.6 else 6
		var off := rng.randf() * TAU
		for i in n:
			var a := off + i * TAU / n + rng.randf_range(-0.2, 0.2)
			var dir := Vector3(cos(a), -0.18 - f * 0.1, sin(a)).normalized()
			var side := Vector3.UP.cross(dir).normalized()
			var up := dir.cross(side).normalized()
			var ao := clampf(0.62 + f * 0.38 + rng.randf_range(-0.05, 0.05), 0.3, 1.0)
			var nrm := (dir + Vector3(0, 0.6, 0)).normalized()
			var L := R * rng.randf_range(0.8, 1.15) * (1.0 if l % 2 == 0 else 0.86)
			# zwei gekreuzte Karten pro Ast
			_card(leaves, Vector3(0, y, 0), Basis(dir, up, side), L, 0.6 * (0.7 + R * 0.25), nrm, ao, 0.0)
			_card(leaves, Vector3(0, y, 0), Basis(dir, side, -up), L, 0.45 * (0.7 + R * 0.25), nrm, ao * 0.95, 0.0)
	var mesh := leaves.commit()
	mesh.surface_set_material(0, card_mat("res://assets/tex3d/needlecard.png", Color(1.7, 1.75, 1.6)))
	trunk.commit(mesh)
	mesh.surface_set_material(1, M.textured("res://assets/tex3d/bark.png", Color(0.92, 0.84, 0.78), 2.0))
	return mesh


static func rock(variant: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.append_from(G.boulder(Vector3(0.50, 0.40, 0.44), 14, 15 + variant * 3, 0.07, 0.10, 20 + variant * 7), 0, Transform3D(Basis(Vector3.FORWARD, 0.15), Vector3(-0.04, 0.13, 0)))
	st.append_from(G.boulder(Vector3(0.25, 0.20, 0.23), 8, 13, 0.07, 0.10, 31 + variant), 0, Transform3D(Basis(Vector3.RIGHT, 0.3), Vector3(0.36, 0.05, 0.2)))
	st.append_from(G.boulder(Vector3(0.13, 0.10, 0.14), 5, 12, 0.08, 0.08, 47 + variant), 0, Transform3D(Basis(), Vector3(-0.30, 0.03, 0.36)))
	st.append_from(G.boulder(Vector3(0.08, 0.06, 0.09), 4, 11, 0.08, 0.08, 53 + variant), 0, Transform3D(Basis(), Vector3(0.10, 0.015, 0.47)))
	var mesh := st.commit()
	mesh.surface_set_material(0, M.stone(Color(0.9, 0.88, 0.85) if variant == 0 else Color(0.78, 0.76, 0.76), 1.1))
	return mesh


## Felsblock für Klippen: hoch und kantig, mit Bruchflächen; Farbe je Instanz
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


static func cliff(variant: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 90 + variant * 11
	st.append_from(G.boulder(Vector3(0.62, 0.78, 0.40), 11, 17 + variant * 2, 0.05, 0.12, 200 + variant * 7), 0, Transform3D(Basis(Vector3.BACK, rng.randf_range(-0.12, 0.12)), Vector3(0, 0.0, 0)))
	st.append_from(G.boulder(Vector3(0.40, 0.52, 0.34), 7, 15, 0.05, 0.12, 231 + variant * 5), 0, Transform3D(Basis(Vector3.BACK, rng.randf_range(-0.3, 0.3)), Vector3(0.48, -0.22, 0.14)))
	st.append_from(G.boulder(Vector3(0.30, 0.30, 0.28), 5, 13, 0.06, 0.10, 260 + variant * 3), 0, Transform3D(Basis(Vector3.UP, rng.randf() * 3.0), Vector3(-0.46, -0.42, 0.20)))
	var mesh := st.commit()
	var m := ShaderMaterial.new()
	m.shader = preload("res://scripts/view3d/cliffrock.gdshader")
	m.set_shader_parameter("rock_a", M.tex("res://assets/echt/wand_a.webp"))
	m.set_shader_parameter("rock_n", M.tex("res://assets/echt/wand_n.webp"))
	m.set_shader_parameter("ground_a", load("res://assets/terrain/ground_a.res"))
	m.set_shader_parameter("macro", Gfx.terrain("macro"))
	mesh.surface_set_material(0, m)
	return with_lods(mesh)


## Kleiner Erzbrocken; Farbe kommt pro Instanz (MultiMesh-Farbe)
static func ore_chunk() -> ArrayMesh:
	var mesh := _blob(0.16, 8, 5, 0.5, 7.0, 0.65)
	var m := StandardMaterial3D.new()
	m.albedo_texture = M.tex("res://assets/tex3d/rock.png")
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(3, 3, 3)
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.6
	m.metallic = 0.25
	mesh.surface_set_material(0, m)
	return mesh


# ======================================================================
# Erzvorkommen in 3D: Wirtsgestein + eingewachsene Erzbrocken/Kristalle
# ======================================================================
const Flora := preload("res://scripts/view3d/flora.gd")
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


## Facettierter (flach schattierter) Brocken
static func _shard(radius: float, seed_off: float, stretch: Vector3) -> ArrayMesh:
	return G.blob(stretch * radius, 2, 0.35, 1.0, int(seed_off * 10.0), 0.3)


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


# ======================================================================
# Bodenbewuchs: Grasbüschel, Blumen, Kiesel
# ======================================================================
const GrassShader := preload("res://scripts/view3d/grass.gdshader")


static func _grass_mat(params: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = GrassShader
	m.set_shader_parameter("macro", Gfx.terrain("macro"))
	for k in params:
		m.set_shader_parameter(k, params[k])
	return m


## ein Halm als schmales Band, das sich nach außen neigt (segs Abschnitte + Spitze)
static func _blade(st: SurfaceTool, base: Vector3, dir: float, h: float, w: float, lean: float, segs: int, uv2: Vector2) -> void:
	var out := Vector3(cos(dir), 0, sin(dir))
	var side := Vector3(-out.z, 0, out.x) * w
	var pts: Array[Vector3] = []
	for i in segs + 1:
		var t := float(i) / segs
		pts.append(base + out * (lean * h * t * t) + Vector3.UP * (h * (t - 0.28 * lean * t * t)))
	for i in segs:
		var t0 := float(i) / segs
		var t1 := float(i + 1) / segs
		var a := pts[i]
		var b := pts[i + 1]
		var n := side.cross(b - a).normalized()
		if n.y < 0.0:
			n = -n
		var w0 := side * (1.0 - pow(t0, 1.8))
		var w1 := side * (1.0 - pow(t1, 1.8))
		var q := [[a - w0, 0.0, t0], [a + w0, 1.0, t0], [b + w1, 1.0, t1], [b - w1, 0.0, t1]]
		if i == segs - 1:
			q = [[a - w0, 0.0, t0], [a + w0, 1.0, t0], [b, 0.5, 1.0]]
		for idx in ([0, 1, 2, 0, 2, 3] if q.size() == 4 else [0, 1, 2]):
			st.set_normal(n)
			st.set_uv(Vector2(q[idx][1], q[idx][2]))
			st.set_uv2(uv2)
			st.add_vertex(q[idx][0])


## Rasenstück (1 x 1 Kachel) aus einzelnen Halmen in Horsten; far = wenige breite Halme für die Ferne
static func turf(variant: int, far: bool) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 700 + variant
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var clumps := 10 if far else 20
	var per := 4 if far else 8
	var total := clumps * per
	var ids := range(total)
	for i in range(total - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: int = ids[i]
		ids[i] = ids[j]
		ids[j] = tmp
	var k := 0
	for c in clumps:
		var cp := Vector3(rng.randf() - 0.5, 0, rng.randf() - 0.5)
		var ch := rng.randf_range(0.6, 1.25)
		for b in per:
			var a := rng.randf() * TAU
			var p := cp + Vector3(cos(a), 0, sin(a)) * absf(rng.randfn()) * 0.055
			var h := rng.randf_range(0.13, 0.30) * ch
			var w := rng.randf_range(0.0060, 0.0110) * (2.6 if far else 1.0)
			# Reihenfolge nach Zufall: bei halber Dichte bleibt eine gleichmäßig lichte Wiese
			_blade(st, p, a + rng.randfn() * 0.5, h, w, rng.randf_range(0.25, 1.15), 1 if far and b % 2 == 0 else 2 if far or b % 3 != 0 else 3, Vector2((ids[k] + 0.5) / total, rng.randf()))
			k += 1
	st.index()
	var mesh := st.commit()
	mesh.surface_set_material(0, _grass_mat({"near_fade": 17.0, "far_fade": 78.0} if far else {"far_fade": 24.0}))
	return mesh


static func _leafq(st: SurfaceTool, base: Vector3, dir: float, len: float, w: float, rise: float, droop: float, col: Color, petal: float) -> void:
	# Blatt als gefalteter Streifen: 3 Abschnitte, Mittelrippe tiefer als die Ränder
	var out := Vector3(cos(dir), 0, sin(dir))
	var side := Vector3(-out.z, 0, out.x)
	var prof := [0.12, 0.85, 0.8, 0.0]
	var rows := []
	for i in 4:
		var t := i / 3.0
		var c := base + out * (len * t) + Vector3.UP * (rise * t - droop * t * t)
		var ww: float = w * prof[i]
		rows.append([c - side * ww + Vector3.UP * ww * 0.35, c, c + side * ww + Vector3.UP * ww * 0.35, t])
	for i in 3:
		for s in 2:
			var q := [rows[i][s], rows[i][s + 1], rows[i + 1][s + 1], rows[i + 1][s]]
			var n: Vector3 = (q[1] - q[0]).cross(q[2] - q[0]).normalized()
			if n.y < 0.0:
				n = -n
			for idx in [0, 1, 2, 0, 2, 3]:
				var t: float = rows[i][3] if idx < 2 else rows[i + 1][3]
				st.set_color(col * (0.62 + 0.45 * t + (0.0 if (idx == 0 or idx == 3) == (s == 0) else -0.12)))
				st.set_normal(n)
				st.set_uv(Vector2(0.5, 0.35 + 0.65 * t))
				st.set_uv2(Vector2(0.0, petal))
				st.add_vertex(q[idx])


## Kräuter: 0 Blattrosette, 1 Margerite, 2 Glockenblume, 3 Ährengras, 4 Farnwedel
static func herb(kind: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 900 + kind
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var g := Color(0.10, 0.17, 0.04)
	match kind:
		0:
			for k in 9:
				_leafq(st, Vector3.ZERO, k * 2.4 + rng.randf() * 0.4, rng.randf_range(0.10, 0.17), rng.randf_range(0.022, 0.034), rng.randf_range(0.05, 0.12), 0.05, g * rng.randf_range(0.9, 1.25), 0.0)
		1, 2:
			for f in 4:
				var a := rng.randf() * TAU
				var b := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.02, 0.09)
				var h := rng.randf_range(0.17, 0.30)
				var top := b + Vector3(cos(a) * 0.04, h, sin(a) * 0.04)
				for q in 3:
					_leafq(st, b + Vector3(0, h * 0.12 * q, 0), rng.randf() * TAU, 0.07, 0.011, 0.05, 0.03, g, 0.0)
				_stem(st, b, top, 0.0035, g * 0.9)
				if kind == 1:
					for q in 11:
						_leafq(st, top, q * TAU / 11.0, 0.036, 0.0085, 0.006, 0.010, Color(0.82, 0.81, 0.76), 1.0)
					for q in 5:
						_leafq(st, top + Vector3(0, 0.003, 0), q * TAU / 5.0 + 0.3, 0.013, 0.008, 0.004, 0.006, Color(0.75, 0.45, 0.04), 1.0)
				else:
					for z in 5:
						var bp := b.lerp(top, 0.55 + z * 0.11)
						for q in 5:
							_leafq(st, bp + Vector3(cos(z * 2.2), 0, sin(z * 2.2)) * 0.014, q * TAU / 5.0, 0.020, 0.008, 0.016, 0.004, Color(0.24, 0.12, 0.52), 1.0)
		3:
			for f in 7:
				var a := rng.randf() * TAU
				var b := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.0, 0.06)
				var top := b + Vector3(cos(a) * rng.randf_range(0.03, 0.12), rng.randf_range(0.28, 0.46), sin(a) * rng.randf_range(0.03, 0.12))
				var sc := Color(0.40, 0.32, 0.15) * rng.randf_range(0.85, 1.15)
				_stem(st, b, top, 0.0028, sc)
				for z in 9:
					_leafq(st, b.lerp(top, 0.72 + z * 0.034), z * 2.4, 0.022, 0.0055, 0.022, 0.004, sc * 1.15, 0.0)
				_leafq(st, b, rng.randf() * TAU, 0.16, 0.007, 0.16, 0.09, sc * 0.9, 0.0)
		4:
			for f in 7:
				var a := f * TAU / 7.0 + rng.randf() * 0.4
				var l := rng.randf_range(0.24, 0.36)
				for z in range(2, 12):
					var t := z / 12.0
					var c := Vector3(cos(a), 0, sin(a)) * (l * t) + Vector3.UP * (l * (1.15 * t - 0.95 * t * t))
					for sd in [-1, 1]:
						_leafq(st, c, a + sd * 1.25, l * 0.34 * sin(PI * (0.12 + 0.86 * t)), 0.012, 0.012, 0.02, Color(0.085, 0.16, 0.035) * rng.randf_range(0.9, 1.2), 0.0)
	st.index()
	var mesh := st.commit()
	mesh.surface_set_material(0, _grass_mat({"plant": true, "far_fade": 48.0}))
	return mesh


static func _stem(st: SurfaceTool, a: Vector3, b: Vector3, r: float, col: Color) -> void:
	for k in 2:
		var s := Vector3(r, 0, 0) if k == 0 else Vector3(0, 0, r)
		var q := [a - s, a + s, b + s * 0.6, b - s * 0.6]
		for idx in [0, 1, 2, 0, 2, 3]:
			st.set_color(col)
			st.set_normal(Vector3(0, 0.3, 1) if k == 0 else Vector3(1, 0.3, 0))
			st.set_uv(Vector2(0.5, 0.2 if idx < 2 else 1.0))
			st.set_uv2(Vector2.ZERO)
			st.add_vertex(q[idx])


## Kiesel: 0 klein rund, 1 mittel, 2 kantiger Bruch, 3 flacher Stein
static func pebble(variant: int) -> ArrayMesh:
	var r: float = [0.045, 0.075, 0.07, 0.10][variant]
	var sq: float = [0.62, 0.58, 0.72, 0.36][variant]
	var rv := Vector3(r, r * sq, r * [0.8, 0.85, 0.75, 0.7][variant])
	var mesh := G.boulder(rv, 2, 11, 0.06, 0.06, 74) if variant == 2 else G.blob(rv, 2 if variant == 0 else 3, 0.30, 0.9, 60 + variant * 7, 0.16)
	mesh.surface_set_material(0, M.stone(Color(0.80, 0.77, 0.72), 5.0))
	return mesh

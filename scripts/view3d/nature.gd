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
	mesh.surface_set_material(1, M.textured("res://assets/tex3d/bark.png", Color(0.75, 0.7, 0.66), 2.0))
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
	mesh.surface_set_material(1, M.textured("res://assets/tex3d/bark.png", Color(0.62, 0.55, 0.5), 2.0))
	return mesh


static func rock(variant: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.append_from(G.blob(Vector3(0.47, 0.32, 0.42), 9, 0.42, 0.75, 20 + variant * 7, 0.42), 0, Transform3D(Basis(), Vector3(-0.03, 0.12, 0)))
	st.append_from(G.blob(Vector3(0.24, 0.18, 0.22), 5, 0.42, 0.8, 31 + variant, 0.4), 0, Transform3D(Basis(), Vector3(0.36, 0.05, 0.2)))
	st.append_from(G.blob(Vector3(0.12, 0.09, 0.13), 3, 0.42, 0.8, 47 + variant, 0.4), 0, Transform3D(Basis(), Vector3(-0.3, 0.03, 0.36)))
	var mesh := st.commit()
	mesh.surface_set_material(0, M.stone(Color(0.9, 0.88, 0.85) if variant == 0 else Color(0.78, 0.76, 0.76), 1.1))
	return mesh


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
const ORE_STYLE := {
	1: {"rock": Color(0.40, 0.37, 0.34), "a": [Color(0.62, 0.7, 0.82), 0.45, 0.5], "b": [Color(0.42, 0.22, 0.13), 0.0, 0.85], "na": 8, "nb": 4},
	2: {"rock": Color(0.42, 0.37, 0.33), "a": [Color(0.98, 0.52, 0.26), 0.45, 0.42], "b": [Color(0.2, 0.42, 0.35), 0.0, 0.7], "na": 8, "nb": 3},
	3: {"rock": Color(0.30, 0.28, 0.26), "a": [Color(0.08, 0.08, 0.085), 0.1, 0.55], "b": [Color(0.2, 0.19, 0.18), 0.0, 0.8], "na": 11, "nb": 4},
	4: {"rock": Color(0.70, 0.64, 0.54), "a": [Color(0.66, 0.63, 0.58), 0.0, 0.85], "b": [Color(0.52, 0.47, 0.40), 0.0, 0.9], "na": 4, "nb": 4},
	6: {"rock": Color(0.36, 0.38, 0.33), "a": [Color(0.4, 0.95, 0.3), 0.1, 0.3, 1.6], "b": [Color(0.25, 0.32, 0.2), 0.0, 0.7], "na": 9, "nb": 4},
	7: {"rock": Color(0.32, 0.29, 0.36), "a": [Color(0.72, 0.38, 1.0), 0.1, 0.1, 2.2], "b": [Color(0.45, 0.75, 1.0), 0.1, 0.1, 1.4], "na": 7, "nb": 3, "crystal": true},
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
		rim.append_from(G.blob(Vector3(1, 0.65, 0.9) * rng.randf_range(0.06, 0.1), 4, 0.4, 0.9, 70 + i, 0.35), 0,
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


## small = sparsames Mesh für die vielen Nebenbrocken
static func ore_deposit(kind: int, variant: int, small := false) -> ArrayMesh:
	var sty: Dictionary = ORE_STYLE[kind]
	var rng := RandomNumberGenerator.new()
	rng.seed = kind * 31 + variant * 7
	var rock := SurfaceTool.new()
	rock.begin(Mesh.PRIMITIVE_TRIANGLES)
	var big := 0.30 if kind != 3 else 0.2
	var host: Array = []    # Positionen/Radien der Felsen für die Erzbrocken
	var nr := 1 if small else 1 + variant
	if kind == 4:
		nr = 1 if small else 2 + variant
	for i in nr:
		var r := big * (1.0 if i == 0 else rng.randf_range(0.45, 0.7))
		var p := Vector3.ZERO if i == 0 else Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.3, 0.3))
		var sq := 0.62 if kind != 4 else 0.75
		p.y = r * sq * 0.45
		rock.append_from(G.blob(Vector3(r, r * sq, r * 0.95) * 1.05, (4 if small else 6) if i == 0 else 4, 0.4, 0.85, kind * 5 + variant * 3 + i * 17, 0.38), 0, Transform3D(Basis(Vector3.UP, rng.randf() * TAU), p))
		host.append([p, r, sq])
	var mesh := rock.commit()
	var rm := M.stone((sty["rock"] as Color) * 1.35, 1.8)
	mesh.surface_set_material(0, rm)
	for part in ["a", "b"]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var n: int = sty["n" + part]
		if small:
			n = 4 if part == "a" else 1
		for i in n:
			var h: Array = host[rng.randi() % host.size()]
			var hp: Vector3 = h[0]
			var hr: float = h[1]
			var sq: float = h[2]
			# Punkt auf der oberen Halbkugel des Felsens
			var a := rng.randf() * TAU
			var el := rng.randf_range(0.15, 1.2)
			var dirv := Vector3(cos(a) * cos(el), sin(el), sin(a) * cos(el))
			var pos := hp + Vector3(dirv.x * hr, dirv.y * hr * sq, dirv.z * hr) * 0.92
			var sz := rng.randf_range(0.045, 0.085) * (1.4 if kind == 3 else 1.0)
			var stretch := Vector3(1.0, rng.randf_range(1.0, 1.9), 1.0)
			if sty.get("crystal", false):
				sz *= 1.5
				stretch = Vector3(0.55, rng.randf_range(2.8, 4.5), 0.55)
				dirv = (dirv + Vector3.UP * 1.5).normalized()
			if kind == 3 and part == "a":
				stretch = Vector3(rng.randf_range(1.0, 1.6), rng.randf_range(0.7, 1.3), rng.randf_range(1.0, 1.6))
			var yv := dirv.normalized()
			var xv := yv.cross(Vector3(0.3, 0.1, 0.9).normalized()).normalized()
			var basis := Basis(xv, yv, xv.cross(yv))
			if sty.get("crystal", false):
				st.append_from(G.crystal(sz * 0.62, sz * stretch.y * 1.35, i * 7 + kind + variant), 0, Transform3D(basis, pos - yv * 0.03))
			else:
				st.append_from(_shard(sz, i * 2.3 + kind, stretch), 0, Transform3D(basis, pos))
		if kind == 3 and part == "a" and not small:
			# lose Kohlestücke am Boden
			for i in 6:
				var a2 := rng.randf() * TAU
				var d2 := rng.randf_range(0.25, 0.42)
				st.append_from(_shard(rng.randf_range(0.05, 0.09), 40.0 + i, Vector3(1.2, 0.7, 1.1)), 0,
					Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(cos(a2) * d2, 0.03, sin(a2) * d2)))
		st.commit(mesh)
		var c: Array = sty[part]
		mesh.surface_set_material(mesh.get_surface_count() - 1, _ore_mat(c[0], c[1], c[2], c[3] if c.size() > 3 else 0.0))
	return mesh


# ======================================================================
# Bodenbewuchs: Grasbüschel, Blumen, Kiesel
# ======================================================================
const GrassShader := preload("res://scripts/view3d/grass.gdshader")


static func tuft(flowers: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var u0 := 0.5 if flowers else 0.0
	var w := 0.26
	var h := 0.34
	for k in 3:
		var a := k * PI / 3.0 + 0.3
		var dx := Vector3(cos(a), 0, sin(a)) * w
		var p := [-dx, dx, dx + Vector3(0, h, 0), -dx + Vector3(0, h, 0)]
		var uv := [Vector2(u0, 1), Vector2(u0 + 0.5, 1), Vector2(u0 + 0.5, 0), Vector2(u0, 0)]
		for idx in [0, 1, 2, 0, 2, 3]:
			st.set_normal(Vector3.UP)
			st.set_uv(uv[idx])
			st.add_vertex(p[idx])
	var mesh := st.commit()
	var m := ShaderMaterial.new()
	m.shader = GrassShader
	m.set_shader_parameter("tex", M.tex("res://assets/tex3d/grass_blades.png"))
	mesh.surface_set_material(0, m)
	return mesh


static func pebble(variant: int) -> ArrayMesh:
	var r := 0.07 + variant * 0.035
	var mesh := G.blob(Vector3(r, r * 0.55, r * 0.85), 3, 0.35, 0.9, 60 + variant * 4, 0.2)
	mesh.surface_set_material(0, M.stone(Color(0.85, 0.82, 0.78), 3.0))
	return mesh
extends RefCounted
## Prozedurale 3D-Meshes für Bäume, Felsen und Erzbrocken.

const M := preload("res://scripts/view3d/mat.gd")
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
		_limb_mesh(trunk, p0, p1, r, r * 0.82, 9)
		p0 = p1
		r *= 0.82
	var flare := CylinderMesh.new()
	flare.top_radius = 0.12
	flare.bottom_radius = 0.24
	flare.height = 0.3
	flare.radial_segments = 9
	flare.rings = 1
	trunk.append_from(flare, 0, Transform3D(Basis(), Vector3(0, 0.15, 0)))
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
		_limb_mesh(trunk, base, tip, 0.055, 0.015, 6)
		for k in 4:
			spots.append(base.lerp(tip, 0.45 + k * 0.2) + Vector3(rng.randf_range(-0.2, 0.2), rng.randf_range(-0.1, 0.25), rng.randf_range(-0.2, 0.2)))
	for i in 22 + variant * 4:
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
	trunk.generate_normals()
	var mesh := leaves.commit()
	var tints := [Color(1.0, 1.0, 1.0), Color(1.08, 1.0, 0.85), Color(0.95, 1.0, 0.95)]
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
	_limb_mesh(trunk, Vector3.ZERO, Vector3(0, H * 0.5, 0), 0.13, 0.08, 8)
	_limb_mesh(trunk, Vector3(0, H * 0.5, 0), Vector3(0, H, 0), 0.08, 0.015, 8)
	var leaves := SurfaceTool.new()
	leaves.begin(Mesh.PRIMITIVE_TRIANGLES)
	var levels := 11
	for l in levels:
		var f := float(l) / (levels - 1)
		var y := lerpf(0.9, H - 0.25, f)
		var R := lerpf(1.55, 0.22, f)
		var n := 7 if f < 0.7 else 5
		var off := rng.randf() * TAU
		for i in n:
			var a := off + i * TAU / n + rng.randf_range(-0.2, 0.2)
			var dir := Vector3(cos(a), -0.18 - f * 0.1, sin(a)).normalized()
			var side := Vector3.UP.cross(dir).normalized()
			var up := dir.cross(side).normalized()
			var ao := clampf(0.45 + f * 0.45 + rng.randf_range(-0.05, 0.05), 0.3, 1.0)
			var nrm := (dir + Vector3(0, 0.6, 0)).normalized()
			var L := R * rng.randf_range(0.85, 1.1)
			# zwei gekreuzte Karten pro Ast
			_card(leaves, Vector3(0, y, 0), Basis(dir, up, side), L, 0.6 * (0.7 + R * 0.25), nrm, ao, 0.0)
			_card(leaves, Vector3(0, y, 0), Basis(dir, side, -up), L, 0.45 * (0.7 + R * 0.25), nrm, ao * 0.95, 0.0)
	trunk.generate_normals()
	var mesh := leaves.commit()
	mesh.surface_set_material(0, card_mat("res://assets/tex3d/needlecard.png", Color(1.0, 1.05, 1.0)))
	trunk.commit(mesh)
	mesh.surface_set_material(1, M.textured("res://assets/tex3d/bark.png", Color(0.62, 0.55, 0.5), 2.0))
	return mesh


static func rock(variant: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.append_from(_blob(0.45, 10, 6, 0.45, 20.0 + variant * 7.0, 0.55), 0, Transform3D(Basis(), Vector3(0, 0.12, 0)))
	st.append_from(_blob(0.25, 8, 5, 0.4, 31.0 + variant, 0.6), 0, Transform3D(Basis(), Vector3(0.35, 0.05, 0.2)))
	st.generate_normals()
	var mesh := st.commit()
	mesh.surface_set_material(0, M.textured("res://assets/tex3d/rock.png", Color(0.85, 0.83, 0.8), 1.5))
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
	1: {"rock": Color(0.40, 0.37, 0.34), "a": [Color(0.36, 0.39, 0.44), 0.55, 0.55], "b": [Color(0.42, 0.22, 0.13), 0.0, 0.85], "na": 8, "nb": 4},
	2: {"rock": Color(0.42, 0.37, 0.33), "a": [Color(0.66, 0.38, 0.22), 0.55, 0.45], "b": [Color(0.2, 0.42, 0.35), 0.0, 0.7], "na": 8, "nb": 3},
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
	var n := 20
	var rad := []
	for i in n:
		rad.append(0.38 + rng.randf_range(-0.08, 0.1))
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
		rim.append_from(_blob(rng.randf_range(0.05, 0.09), 6, 4, 0.5, 70.0 + i, 0.6), 0,
			Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(cos(a) * d, 0.02, sin(a) * d)))
	rim.generate_normals()
	rim.commit(mesh)
	var rm := StandardMaterial3D.new()
	rm.albedo_color = Color(0.16, 0.14, 0.13)
	rm.roughness = 0.9
	mesh.surface_set_material(1, rm)
	return mesh


## Facettierter (flach schattierter) Brocken
static func _shard(radius: float, seed_off: float, stretch: Vector3) -> ArrayMesh:
	var b := _blob(radius, 6, 4, 0.55, seed_off, 1.0)
	var st := SurfaceTool.new()
	st.create_from(b, 0)
	st.deindex()
	var arr := st.commit_to_arrays()
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	for i in verts.size():
		verts[i] *= stretch
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = null
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var st2 := SurfaceTool.new()
	st2.create_from(am, 0)
	st2.generate_normals()
	return st2.commit()


static func _ore_mat(c: Color, metal: float, rough: float, glow := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = glow
	m.albedo_color = c
	m.metallic = metal
	m.roughness = rough
	m.vertex_color_use_as_albedo = true
	if metal > 0.5:
		m.metallic_specular = 0.8
	if rough < 0.2:
		m.clearcoat_enabled = true
		m.clearcoat_roughness = 0.1
		m.metallic_specular = 0.9
	return m


static func ore_deposit(kind: int, variant: int) -> ArrayMesh:
	var sty: Dictionary = ORE_STYLE[kind]
	var rng := RandomNumberGenerator.new()
	rng.seed = kind * 31 + variant * 7
	var rock := SurfaceTool.new()
	rock.begin(Mesh.PRIMITIVE_TRIANGLES)
	var big := 0.30 if kind != 3 else 0.2
	var host: Array = []    # Positionen/Radien der Felsen für die Erzbrocken
	var nr := 1 + variant
	if kind == 4:
		nr = 2 + variant
	for i in nr:
		var r := big * (1.0 if i == 0 else rng.randf_range(0.45, 0.7))
		var p := Vector3.ZERO if i == 0 else Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.3, 0.3))
		var sq := 0.62 if kind != 4 else 0.75
		p.y = r * sq * 0.45
		rock.append_from(_blob(r, 11, 7, 0.42, kind * 5.0 + variant * 3.0 + i * 1.7, sq), 0, Transform3D(Basis(Vector3.UP, rng.randf() * TAU), p))
		host.append([p, r, sq])
	rock.generate_normals()
	var mesh := rock.commit()
	var rm := StandardMaterial3D.new()
	rm.albedo_texture = M.tex("res://assets/tex3d/rock.png")
	rm.uv1_triplanar = true
	rm.uv1_scale = Vector3(2.5, 2.5, 2.5)
	rm.albedo_color = sty["rock"]
	rm.vertex_color_use_as_albedo = true
	rm.roughness = 0.85
	mesh.surface_set_material(0, rm)
	for part in ["a", "b"]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var n: int = sty["n" + part]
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
			st.append_from(_shard(sz, i * 2.3 + kind, stretch), 0, Transform3D(basis, pos))
		if kind == 3 and part == "a":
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
	var mesh := _blob(0.07 + variant * 0.035, 7, 4, 0.5, 60.0 + variant * 4.0, 0.55)
	var m := StandardMaterial3D.new()
	m.albedo_texture = M.tex("res://assets/tex3d/rock.png")
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(4, 4, 4)
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.9
	mesh.surface_set_material(0, m)
	return mesh

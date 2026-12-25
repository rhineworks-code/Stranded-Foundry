extends RefCounted
## Pflanzen des Planeten: Bäume mit echter Verzweigung, Riesenpilze, Eis- und Basaltformen.
## Maßstab: 1 Einheit ≈ 2 m. Farben je Exemplar kommen über die Instanzfarbe (nur Blau-Kanal).

const M := preload("res://scripts/view3d/mat.gd")
const G := preload("res://scripts/view3d/meshgen.gd")
const LeafShader := preload("res://scripts/view3d/leaf.gdshader")
const BarkShader := preload("res://scripts/view3d/bark.gdshader")
const DIR := "res://assets/flora/"

static var mats: Array = []        # alle Laub- und Rindenmaterialien (Wind, Ausblenden)


static func leaf_mat(tex: String, tint := Vector3.ONE, alt := Vector3.ONE, through := Vector3(0.45, 0.6, 0.22), glow := 0.0, stiff := 1.0, flutter := 1.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = LeafShader
	m.set_shader_parameter("leaf_tex", load(DIR + tex + ".png"))
	if glow > 0.0:
		m.set_shader_parameter("glow_tex", load(DIR + tex + "_glow.png"))
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("alt", alt)
	m.set_shader_parameter("through", through)
	m.set_shader_parameter("glow", glow)
	m.set_shader_parameter("stiff", stiff)
	m.set_shader_parameter("flutter", flutter)
	mats.append(m)
	return m


static func bark_mat(tex: String, tint := Vector3.ONE, foot := Vector3(0.05, 0.09, 0.04), snow := 0.0, ember := 0.0, scale := 0.75, stiff := 1.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = BarkShader
	m.set_shader_parameter("bark_a", load(DIR + tex + ".png"))
	m.set_shader_parameter("bark_n", load(DIR + tex + "_n.png"))
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("foot", foot)
	m.set_shader_parameter("snow", snow)
	m.set_shader_parameter("ember", ember)
	m.set_shader_parameter("scale", scale)
	m.set_shader_parameter("stiff", stiff)
	mats.append(m)
	return m


# ---------------------------------------------------------------- Baukasten
class Plant:
	var wood := SurfaceTool.new()
	var leaf := SurfaceTool.new()
	var rng := RandomNumberGenerator.new()
	var tips: Array = []           # [Ort, Richtung, Radius]
	var center := Vector3(0, 3, 0)
	var ext := Vector3(2, 1.5, 2)

	func _init(sd: int) -> void:
		rng.seed = sd
		wood.begin(Mesh.PRIMITIVE_TRIANGLES)
		leaf.begin(Mesh.PRIMITIVE_TRIANGLES)

	func rv(a: float) -> Vector3:
		return Vector3(rng.randf_range(-a, a), rng.randf_range(-a, a), rng.randf_range(-a, a))

	## Ast mit Krümmung: tropism > 0 wächst zum Licht, < 0 hängt. Gibt die Punkte zurück.
	func limb(p: Vector3, d: Vector3, L: float, r0: float, r1: float, n: int, wob: float, tropism: float, seg: int) -> Array:
		var pts := [p]
		var rr := [1.0]
		for i in n:
			d = (d + rv(wob) + Vector3(0, tropism, 0)).normalized()
			p += d * L / n
			pts.append(p)
			rr.append(lerpf(1.0, r1 / r0, pow(float(i + 1) / n, 0.8)))
		wood.append_from(G.sweep(pts, r0, seg, rr), 0, Transform3D())
		return pts

	func roots(r: float, n: int, reach: float) -> void:
		for i in n:
			var a := i * TAU / n + rng.randf_range(-0.35, 0.35)
			var d := Vector3(cos(a), 0, sin(a))
			var L := reach * rng.randf_range(0.75, 1.25)
			var q: Array = G.smooth([d * r * 0.4 + Vector3(0, r * 3.2, 0), d * r * 1.3 + Vector3(0, r * 1.1, 0), d * (r + L * 0.55) + Vector3(0, 0.03, 0) + rv(0.05), d * (r + L) + Vector3(0, -0.10, 0)], [1.0, 0.95, 0.6, 0.2], 3)
			wood.append_from(G.sweep(q[0], r * 0.62, 6, q[1]), 0, Transform3D())

	## Blattkarte: sitzt am Punkt p, wächst in Richtung d, Fläche zeigt nach nrm
	func card(p: Vector3, d: Vector3, face: Vector3, w: float, h: float, ao: float, nrm: Vector3, bend := 0.0) -> void:
		d = d.normalized()
		var side := d.cross(face)
		if side.length() < 0.05:
			side = d.cross(Vector3(0.3, 0.2, 1.0))
		side = side.normalized()
		var f := side.cross(d).normalized()
		var g := rng.randf()
		var m := 2 if absf(bend) > 0.01 else 1
		for k in m:
			var t0 := float(k) / m
			var t1 := float(k + 1) / m
			var a0 := p + d * h * t0 - f * bend * h * t0 * t0
			var a1 := p + d * h * t1 - f * bend * h * t1 * t1
			var q := [a0 - side * w * 0.5, a0 + side * w * 0.5, a1 + side * w * 0.5, a1 - side * w * 0.5]
			var uv := [Vector2(0, 1.0 - t0), Vector2(1, 1.0 - t0), Vector2(1, 1.0 - t1), Vector2(0, 1.0 - t1)]
			for i in [0, 1, 2, 0, 2, 3]:
				leaf.set_color(Color(ao, g, 1.0))
				leaf.set_normal((nrm + (q[i] - p) * 0.25).normalized())
				leaf.set_uv(uv[i])
				leaf.add_vertex(q[i])

	## Lage in der Krone: außen und oben hell, innen dunkel
	func shade(p: Vector3) -> float:
		var q := (p - center) / ext
		return clampf(0.28 + q.length() * 0.52 + q.y * 0.22, 0.15, 1.0)

	func out_n(p: Vector3, up := 0.45) -> Vector3:
		return ((p - center) / ext + Vector3(0, up, 0)).normalized()

	func done(lm: Material, bm: Material) -> ArrayMesh:
		var mesh := leaf.commit()
		if lm != null:
			mesh.surface_set_material(0, lm)
		wood.commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, bm)
		return mesh


# ---------------------------------------------------------------- Grasland
## Schirmbaum: gedrehter Stamm teilt sich, flache Schirme aus gefiederten Wedeln
static func umbrella(v: int) -> ArrayMesh:
	var t := Plant.new(410 + v)
	var H := 4.9 + v * 0.5
	t.center = Vector3(0, H * 0.86, 0)
	t.ext = Vector3(2.4, 0.9, 2.4)
	t.roots(0.17, 6, 0.75)
	var tr: Array = t.limb(Vector3(0, -0.1, 0), Vector3(0.10, 1, 0.05), H * 0.48, 0.21, 0.145, 7, 0.10, 0.05, 11)
	var top: Vector3 = tr[-1]
	var a0 := t.rng.randf() * TAU
	for i in 5:
		var a := a0 + i * TAU / 5 + t.rng.randf_range(-0.22, 0.22)
		var d := Vector3(cos(a), t.rng.randf_range(0.75, 1.25), sin(a))
		var q: Array = t.limb(top - Vector3(0, i * 0.12, 0), d, H * t.rng.randf_range(0.36, 0.46), 0.115, 0.05, 6, 0.10, -0.02, 8)
		for k in 3:
			var b := a + (k - 1) * 0.75 + t.rng.randf_range(-0.2, 0.2)
			var w: Array = t.limb(q[4 + (k % 2)], Vector3(cos(b), 0.55, sin(b)), t.rng.randf_range(0.75, 1.15), 0.05, 0.018, 4, 0.12, 0.05, 5)
			t.tips.append([w[-1], (w[-1] - w[-2]).normalized()])
			t.tips.append([w[2], (w[2] - w[1]).normalized()])
	for e in t.tips:
		var p: Vector3 = e[0]
		var ao := t.shade(p)
		var n := 5
		var o := t.rng.randf() * TAU
		for i in n:
			var a := o + i * TAU / n
			var d := Vector3(cos(a), t.rng.randf_range(0.10, 0.45), sin(a))
			var s := t.rng.randf_range(1.05, 1.45)
			t.card(p + Vector3(0, t.rng.randf_range(-0.05, 0.12), 0), d, Vector3.UP + t.rv(0.25), s, s * 0.95, clampf(ao + t.rng.randf_range(-0.1, 0.12), 0.15, 1.0), t.out_n(p, 0.9), 0.32)
	return t.done(leaf_mat("feder", Vector3(1.15, 1.2, 1.15), Vector3(1.35, 1.05, 0.62)), bark_mat("rinde_a"))


## Breitblattbaum mit voller, unregelmäßiger Krone; purpurrot oder dunkelgrün
static func broad(red: bool, sd: int) -> ArrayMesh:
	var t := Plant.new(sd)
	var H := 5.0 if red else 5.6
	t.center = Vector3(0, H * 0.66, 0)
	t.ext = Vector3(H * 0.31, H * 0.34, H * 0.31)
	t.roots(0.15, 5, 0.6)
	var tr: Array = t.limb(Vector3(0, -0.1, 0), Vector3(-0.06, 1, 0.08), H * 0.80, 0.19, 0.045, 10, 0.075, 0.06, 11)
	var a := t.rng.randf() * TAU
	for i in 11:
		a += 2.4 + t.rng.randf_range(-0.3, 0.3)
		var f := i / 10.0
		var k := int(lerpf(3.2, 9.0, f))
		var L := H * lerpf(0.33, 0.15, f) * t.rng.randf_range(0.85, 1.15)
		var q: Array = t.limb(tr[k], Vector3(cos(a), lerpf(0.42, 1.1, f), sin(a)), L, lerpf(0.085, 0.04, f), 0.015, 5, 0.14, 0.05, 6)
		t.tips.append([q[-1], (q[-1] - q[-2]).normalized()])
		t.tips.append([q[3], (q[3] - q[2]).normalized()])
		for j in 2:
			var b := a + (j * 2 - 1) * t.rng.randf_range(0.6, 1.0)
			var w: Array = t.limb(q[2 + j], Vector3(cos(b), 0.45, sin(b)), L * 0.55, 0.032, 0.012, 3, 0.16, 0.05, 5)
			t.tips.append([w[-1], (w[-1] - w[-2]).normalized()])
	t.tips.append([tr[-1], Vector3.UP])
	for e in t.tips:
		for i in 4:
			var p: Vector3 = e[0] + t.rv(0.14)
			var d: Vector3 = (e[1] as Vector3) * 0.7 + t.out_n(p, 0.2) * 0.6 + t.rv(0.75)
			var s := t.rng.randf_range(0.95, 1.35)
			t.card(p - d.normalized() * 0.28, d, t.out_n(p, 0.5) + t.rv(0.5), s, s, clampf(t.shade(p + d * 0.3) + t.rng.randf_range(-0.12, 0.1), 0.12, 1.0), t.out_n(p + d * 0.4), 0.18)
	if red:
		return t.done(leaf_mat("breit", Vector3(1.05, 1.0, 1.0), Vector3(0.62, 0.55, 1.15), Vector3(0.9, 0.30, 0.22)), bark_mat("rinde_b"))
	return t.done(leaf_mat("breit2", Vector3(0.95, 1.05, 0.95), Vector3(0.70, 1.0, 1.25)), bark_mat("rinde_a", Vector3(0.9, 0.95, 1.0)))


## Rankenbaum: weit überhängende Äste mit langen Vorhängen, deren Spitzen nachts leuchten
static func weeper() -> ArrayMesh:
	var t := Plant.new(455)
	t.center = Vector3(0, 3.6, 0)
	t.ext = Vector3(2.0, 2.0, 2.0)
	t.roots(0.20, 7, 0.9)
	var tr: Array = t.limb(Vector3(0, -0.1, 0), Vector3(0.18, 1, -0.10), 3.7, 0.25, 0.10, 9, 0.16, 0.07, 12)
	for i in 10:
		var a := i * 2.4 + t.rng.randf_range(-0.3, 0.3)
		var q: Array = t.limb(tr[5 + i % 5], Vector3(cos(a), 1.15, sin(a)), t.rng.randf_range(1.9, 2.6), 0.085, 0.018, 8, 0.08, -0.20, 6)
		for k in range(3, 9):
			var p: Vector3 = q[k]
			var tang: Vector3 = (q[k] - q[k - 1]).normalized()
			var h := minf(t.rng.randf_range(1.3, 2.3), p.y - 0.5)
			for c in 2:
				var fdir := Vector3(tang.z, 0, -tang.x) if c == 0 else Vector3(tang.x, 0, tang.z)
				_vine(t, p + t.rv(0.08), fdir + t.rv(0.35), 0.62, h, t.shade(p))
	return t.done(leaf_mat("ranke", Vector3(1.0, 1.05, 1.05), Vector3(0.75, 1.0, 1.15), Vector3(0.2, 0.55, 0.45), 1.6, 1.0, 1.6), bark_mat("rinde_b", Vector3(0.85, 0.92, 1.0)))


static func _vine(t: Plant, p: Vector3, face: Vector3, w: float, h: float, ao: float) -> void:
	var f := Vector3(face.x, 0, face.z).normalized()
	var side := f.cross(Vector3.UP)
	var g := t.rng.randf()
	var n := 3
	for k in n:
		var y0 := p.y - h * k / n
		var y1 := p.y - h * (k + 1) / n
		var q := [Vector3(p.x, y1, p.z) - side * w * 0.5, Vector3(p.x, y1, p.z) + side * w * 0.5, Vector3(p.x, y0, p.z) + side * w * 0.5, Vector3(p.x, y0, p.z) - side * w * 0.5]
		var v0 := float(k) / n
		var v1 := float(k + 1) / n
		var uv := [Vector2(0, v1), Vector2(1, v1), Vector2(1, v0), Vector2(0, v0)]
		for i in [0, 1, 2, 0, 2, 3]:
			t.leaf.set_color(Color(ao, g, 1.0))
			t.leaf.set_normal((f + Vector3(p.x, 0.6, p.z).normalized() * 1.4).normalized())
			t.leaf.set_uv(uv[i])
			t.leaf.add_vertex(q[i])


## Fächerturm: geringelter Stamm, Kränze aus großen, durchhängenden Wedeln
static func tower() -> ArrayMesh:
	var t := Plant.new(477)
	var H := 6.6
	t.center = Vector3(0, H * 0.6, 0)
	t.ext = Vector3(1.9, H * 0.45, 1.9)
	t.roots(0.15, 8, 0.45)
	var tr: Array = t.limb(Vector3(0, -0.1, 0), Vector3(0.05, 1, -0.04), H, 0.18, 0.05, 16, 0.045, 0.06, 11)
	var rows := [[6, 1.7, 0.02], [7, 1.9, 0.14], [8, 1.95, 0.20], [9, 1.9, 0.30], [10, 1.8, 0.38], [11, 1.65, 0.48], [12, 1.5, 0.6], [13, 1.35, 0.75], [14, 1.2, 0.95], [15, 1.05, 1.3], [16, 0.9, 2.2]]
	for r in rows:
		var p: Vector3 = tr[r[0]]
		var n := 7
		var o := t.rng.randf() * TAU
		for i in n:
			var a := o + i * TAU / n + t.rng.randf_range(-0.12, 0.12)
			var d := Vector3(cos(a), float(r[2]) + t.rng.randf_range(-0.08, 0.08), sin(a)).normalized()
			_frond(t, p, d, float(r[1]) * t.rng.randf_range(0.9, 1.1), 0.72, clampf(0.40 + float(r[0]) / 28.0 + t.rng.randf_range(-0.06, 0.06), 0.2, 1.0))
	return t.done(leaf_mat("wedel", Vector3(1.0, 1.08, 1.05), Vector3(0.72, 1.05, 0.85), Vector3(0.3, 0.6, 0.35), 0.0, 1.2, 1.3), bark_mat("rinde_b", Vector3(0.95, 0.9, 0.85)))


## Wedel, der nach außen durchhängt (Textur: Stiel links, Spitze rechts), leicht V-förmig
static func _frond(t: Plant, p: Vector3, d: Vector3, L: float, w: float, ao: float) -> void:
	var side := d.cross(Vector3.UP).normalized()
	var g := t.rng.randf()
	var n := 5
	var pts := [p]
	var q := p
	var dd := d
	for i in n:
		dd = (dd + Vector3(0, -0.17 - i * 0.05, 0)).normalized()
		q += dd * L / n
		pts.append(q)
	for s in [-1.0, 1.0]:
		for i in n:
			var up0 := Vector3(0, 0.22 * w, 0)
			var a: Vector3 = pts[i]
			var b: Vector3 = pts[i + 1]
			var c: Vector3 = b + side * s * w * 0.5 + up0
			var e: Vector3 = a + side * s * w * 0.5 + up0
			var u0 := float(i) / n
			var u1 := float(i + 1) / n
			var ve := 0.0 if s < 0 else 1.0
			var vs := [a, b, c, a, c, e]
			var uv := [Vector2(u0, 0.5), Vector2(u1, 0.5), Vector2(u1, ve), Vector2(u0, 0.5), Vector2(u1, ve), Vector2(u0, ve)]
			for k in 6:
				t.leaf.set_color(Color(ao * lerpf(0.7, 1.0, uv[k].x), g, 1.0))
				t.leaf.set_normal((Vector3.UP + d * 0.35 + side * s * -0.35).normalized())
				t.leaf.set_uv(uv[k])
				t.leaf.add_vertex(vs[k])


# ---------------------------------------------------------------- Rostwüste
static func thorn(big: bool) -> ArrayMesh:
	var t := Plant.new(520 + int(big))
	t.center = Vector3(0, 2.6, 0)
	t.ext = Vector3(1.7, 1.2, 1.7)
	t.roots(0.14, 5, 0.8)
	var heads := [[t.limb(Vector3(0, -0.1, 0), Vector3(0.32, 1, 0.1), 1.7, 0.19, 0.12, 6, 0.20, 0.03, 9), 0.12, 0]]
	var idx := 0
	while idx < heads.size():
		var h: Array = heads[idx]
		idx += 1
		var pts: Array = h[0]
		if h[2] >= (4 if big else 3):
			t.tips.append([pts[-1], (pts[-1] - pts[-2]).normalized()])
			continue
		for k in 2 if h[2] > 0 else 3:
			var dir: Vector3 = (pts[-1] - pts[-2]).normalized()
			var d := (dir * 0.7 + t.rv(0.85) + Vector3(0, 0.25, 0)).normalized()
			heads.append([t.limb(pts[-1], d, 0.95 * pow(0.80, h[2]), h[1], h[1] * 0.62, 4, 0.22, -0.02, 7 if h[2] < 2 else 5), h[1] * 0.62, h[2] + 1])
	for i in t.tips.size():
		var e: Array = t.tips[i]
		if i % 5 == 4:
			continue
		for k in 2:
			var s := t.rng.randf_range(0.8, 1.1)
			t.card(e[0] - (e[1] as Vector3) * 0.1, (e[1] as Vector3) + t.rv(0.5) + Vector3(0, 0.3, 0), t.rv(1.0), s, s, clampf(t.shade(e[0]) + 0.1, 0.2, 1.0), t.out_n(e[0]))
	return t.done(leaf_mat("dorn", Vector3(0.95, 0.9, 0.9), Vector3(0.75, 0.55, 0.6), Vector3(0.8, 0.35, 0.12), 0.0, 2.2, 0.7), bark_mat("rinde_rost", Vector3(0.9, 0.85, 0.85), Vector3(0.20, 0.08, 0.04), 0.0, 0.0, 0.8, 2.2))


# ---------------------------------------------------------------- Eis
static func frost_tree() -> ArrayMesh:
	var t := Plant.new(560)
	var H := 5.4
	t.center = Vector3(0, H * 0.6, 0)
	t.ext = Vector3(1.6, H * 0.42, 1.6)
	t.roots(0.14, 5, 0.5)
	var tr: Array = t.limb(Vector3(0, -0.1, 0), Vector3(0.05, 1, 0.03), H, 0.18, 0.03, 12, 0.06, 0.06, 10)
	for i in 17:
		var a := i * 2.4
		var f := i / 16.0
		var L := lerpf(1.7, 0.45, f)
		var q: Array = t.limb(tr[2 + int(f * 9.4)], Vector3(cos(a), 0.30 + f * 0.5, sin(a)), L, lerpf(0.07, 0.03, f), 0.01, 5, 0.09, -0.03, 5)
		for k in range(2, 6):
			var tang: Vector3 = (q[k] - q[k - 1]).normalized()
			for c in 2:
				var s := t.rng.randf_range(0.75, 1.0) * lerpf(1.0, 0.7, f)
				t.card(q[k] - tang * 0.25, tang + t.rv(0.45) + Vector3(0, -0.12, 0), Vector3.UP + t.rv(0.6), s, s, clampf(t.shade(q[k]) + 0.25, 0.4, 1.0), t.out_n(q[k], 0.7), 0.15)
	return t.done(leaf_mat("reif", Vector3(1.0, 1.02, 1.05), Vector3(0.72, 0.9, 1.1), Vector3(0.35, 0.55, 0.75), 0.0, 2.0, 0.25), bark_mat("rinde_eis", Vector3(0.9, 0.95, 1.0), Vector3(0.75, 0.82, 0.9), 0.9, 0.0, 0.8, 2.0))


static func ice_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.34, 0.62, 0.74)
	m.vertex_color_use_as_albedo = false
	m.roughness = 0.07
	m.metallic_specular = 0.8
	m.rim_enabled = true
	m.rim = 0.9
	m.rim_tint = 0.3
	m.emission_enabled = true
	m.emission = Color(0.05, 0.30, 0.42)
	m.emission_energy_multiplier = 0.16
	m.normal_enabled = true
	m.normal_texture = M.tex("res://assets/tex3d/rock2_n.png")
	m.normal_scale = 0.35
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * 0.6
	return m


## Sechskantprisma mit schräger Spitze
static func _prism(st: SurfaceTool, base: Vector3, d: Vector3, r: float, L: float, tip: float, rot: float, sides := 6) -> void:
	d = d.normalized()
	var u := d.cross(Vector3(0.31, 0.2, 0.93)).normalized()
	var w := d.cross(u)
	var lo := []
	var hi := []
	for i in sides:
		var a := rot + i * TAU / sides
		var o := u * cos(a) + w * sin(a)
		lo.append(base + o * r)
		hi.append(base + o * r * 0.93 + d * (L + sin(a * 1.0 + rot) * r * 0.25 * minf(tip, 1.0)))
	var top := base + d * (L + tip * r)
	for i in sides:
		var j := (i + 1) % sides
		for tri in [[lo[i], hi[i], hi[j]], [lo[i], hi[j], lo[j]], [hi[i], top, hi[j]]]:
			var n: Vector3 = (tri[1] - tri[0]).cross(tri[2] - tri[0]).normalized()
			if n.dot((tri[0] + tri[1] + tri[2]) / 3.0 - base - d * L * 0.4) < 0.0:
				n = -n
			for p in (tri if n.dot((tri[2] - tri[0]).cross(tri[1] - tri[0])) > 0.0 else [tri[0], tri[2], tri[1]]):
				st.set_normal(n)
				st.set_uv(Vector2(p.x + p.z, p.y))
				st.set_color(Color.WHITE)
				st.add_vertex(p)


static func ice(cluster: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 580 + int(cluster)
	var n := 11 if cluster else 9
	for i in n:
		var a := i * 2.4
		var k := sqrt(float(i) / n)
		var R := 0.52 if cluster else 0.34
		var d := Vector3(cos(a) * k * (0.95 if cluster else 0.42), 1.0, sin(a) * k * (0.95 if cluster else 0.42))
		var L := lerpf(1.15, 0.35, k) if cluster else lerpf(3.9, 1.1, k)
		_prism(st, Vector3(cos(a) * k * R, -0.12, sin(a) * k * R), d, rng.randf_range(0.12, 0.20) * (1.0 if cluster else 1.15), L * rng.randf_range(0.8, 1.1), 1.7, rng.randf() * 6.0)
	var mesh := st.commit()
	mesh.surface_set_material(0, ice_mat())
	return mesh


# ---------------------------------------------------------------- Vulkan
static func charred() -> ArrayMesh:
	var t := Plant.new(611)
	t.roots(0.16, 5, 0.6)
	var tr: Array = t.limb(Vector3(0, -0.1, 0), Vector3(0.12, 1, 0.08), 4.0, 0.21, 0.012, 10, 0.12, 0.03, 9)
	for i in 8:
		var a := i * 2.4
		var q: Array = t.limb(tr[3 + i % 6], Vector3(cos(a), 0.7, sin(a)), t.rng.randf_range(0.7, 1.5), 0.07, 0.015, 5, 0.25, 0.02, 6)
		for j in 2:
			var b := a + t.rng.randf_range(-1.2, 1.2)
			t.limb(q[2 + j], Vector3(cos(b), 0.5, sin(b)), t.rng.randf_range(0.35, 0.7), 0.03, 0.007, 3, 0.3, 0.0, 5)
	var mesh := t.wood.commit()
	mesh.surface_set_material(0, bark_mat("rinde_kohle", Vector3.ONE, Vector3(0.03, 0.025, 0.02), 0.0, 1.0, 0.8, 4.0))
	return mesh


static func basalt() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 640
	var R := 0.17
	for q in range(-3, 4):
		for r in range(-3, 4):
			var p := Vector3(R * 1.74 * (q + r * 0.5), 0, R * 1.51 * r)
			var k := p.length() / 0.72
			if k > 1.0 + rng.randf_range(-0.15, 0.1):
				continue
			_prism(st, p + Vector3(0, -0.2, 0), Vector3(rng.randf_range(-0.02, 0.02), 1, rng.randf_range(-0.02, 0.02)), R * 0.98, 0.2 + lerpf(1.7, 0.25, pow(clampf(k, 0, 1), 1.4)) * rng.randf_range(0.7, 1.12), 0.12, PI / 6.0)
	var mesh := st.commit()
	mesh.surface_set_material(0, M.stone(Color(0.26, 0.26, 0.29), 1.3))
	return mesh


# ---------------------------------------------------------------- Pilzwald
static func shroom_mat(cap: Vector3, cap2: Vector3, glow: Vector3, dots: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://scripts/view3d/shroom.gdshader")
	m.set_shader_parameter("macro", Gfx.terrain("macro"))
	m.set_shader_parameter("cap", cap)
	m.set_shader_parameter("cap2", cap2)
	m.set_shader_parameter("glow", glow)
	m.set_shader_parameter("dots", dots)
	mats.append(m)
	return m


## Pilz: gebogener Stiel, gewölbter Hut mit Lamellen. COLOR.r = Teil (0 Stiel, 0.5 Lamellen, 1 Hut), UV.y = Radius
static func _mushroom(st: SurfaceTool, rng: RandomNumberGenerator, at: Vector3, lean: Vector3, H: float, r: float, R: float, dome: float, segs := 26) -> void:
	var pts := []
	var top := at + Vector3(0, H, 0) + lean
	for i in 9:
		var f := i / 8.0
		pts.append(at + Vector3(0, H * f, 0) + lean * f * f)
	var ax: Vector3 = ((pts[8] as Vector3) - (pts[7] as Vector3)).normalized()
	var u := ax.cross(Vector3(0.2, 0.1, 1.0)).normalized()
	var w := ax.cross(u)
	var rows := []       # [Mitte, Radius, Teil, Radiusanteil]
	for i in 9:
		var f := i / 8.0
		rows.append([pts[i], r * (1.35 - 0.75 * smoothstep(0.0, 0.35, f) + 0.45 * smoothstep(0.8, 1.0, f)), 0.0, f])
	var wob := rng.randf() * 6.0
	for e in [[0.25, 0.02, 0.5], [0.55, -0.02, 0.5], [0.82, -0.06, 0.5], [0.97, -0.13, 0.5], [1.0, -0.12, 1.0], [0.985, -0.02, 1.0], [0.92, 0.10, 1.0], [0.78, 0.22, 1.0], [0.58, 0.32, 1.0], [0.34, 0.39, 1.0], [0.12, 0.43, 1.0], [0.002, 0.435, 1.0]]:
		rows.append([top + ax * (e[1] * R * dome), R * e[0], e[2], e[0]])
	var base := []
	for k in rows.size():
		var row: Array = rows[k]
		var ring := []
		for j in segs + 1:
			var a := TAU * j / segs
			var rr: float = row[1]
			if row[2] > 0.1:
				rr *= 1.0 + 0.035 * sin(a * 3.0 + wob) + 0.02 * sin(a * 7.0 + wob * 2.0)
			var o := u * cos(a) + w * sin(a)
			var droop := -0.05 * R * sin(a * 2.0 + wob) * (float(row[3]) if row[2] > 0.1 else 0.0)
			ring.append((row[0] as Vector3) + o * rr + ax * droop)
		base.append(ring)
	for k in rows.size() - 1:
		if absf(float(rows[k][2]) - float(rows[k + 1][2])) > 0.4 and rows[k][2] > 0.1:
			pass
		for j in segs:
			var q := [base[k][j], base[k][j + 1], base[k + 1][j + 1], base[k + 1][j]]
			var uv := [Vector2(float(j) / segs, rows[k][3]), Vector2(float(j + 1) / segs, rows[k][3]), Vector2(float(j + 1) / segs, rows[k + 1][3]), Vector2(float(j) / segs, rows[k + 1][3])]
			var part: float = rows[k + 1][2]
			st.set_smooth_group(int(part * 2.0) + 1)
			for i in [0, 2, 1, 0, 3, 2]:
				st.set_color(Color(part, 1.0, 1.0))
				st.set_uv(uv[i])
				st.add_vertex(q[i])


static func shroom(kind: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 700 + kind
	match kind:
		0:      # Riesenschirm mit jungen Pilzen am Fuß
			_mushroom(st, rng, Vector3(0, -0.1, 0), Vector3(0.35, 0, 0.15), 4.3, 0.24, 1.75, 1.15, 40)
			for i in 4:
				var a := i * 1.7
				_mushroom(st, rng, Vector3(cos(a) * 0.55, -0.05, sin(a) * 0.55), Vector3(cos(a), 0, sin(a)) * 0.18, rng.randf_range(0.5, 1.2), 0.06, rng.randf_range(0.2, 0.38), 1.4, 18)
		1:      # Gruppe schlanker Glockenpilze
			for i in 6:
				var a := i * 2.4
				var k := sqrt(i / 6.0)
				_mushroom(st, rng, Vector3(cos(a) * k * 0.5, -0.05, sin(a) * k * 0.5), Vector3(cos(a), 0, sin(a)) * k * 0.7, lerpf(3.2, 1.2, k) * rng.randf_range(0.85, 1.1), 0.095, rng.randf_range(0.42, 0.68), 2.4, 24)
		_:      # Etagenpilz: Teller übereinander
			_mushroom(st, rng, Vector3(0, -0.1, 0), Vector3(-0.2, 0, 0.1), 3.4, 0.20, 1.0, 0.8, 34)
			_mushroom(st, rng, Vector3(-0.05, 0.9, 0.02), Vector3(-0.1, 0, 0.05), 1.55, 0.15, 1.25, 0.6, 36)
			_mushroom(st, rng, Vector3(-0.02, 0.4, 0.0), Vector3(0, 0, 0), 0.95, 0.15, 1.45, 0.5, 38)
	st.index()
	st.generate_normals()
	var mesh := st.commit()
	mesh.surface_set_material(0, [
		shroom_mat(Vector3(0.045, 0.20, 0.25), Vector3(0.20, 0.045, 0.25), Vector3(0.05, 0.95, 0.75), 1.0),
		shroom_mat(Vector3(0.30, 0.05, 0.19), Vector3(0.11, 0.04, 0.24), Vector3(0.95, 0.25, 0.75), 0.4),
		shroom_mat(Vector3(0.30, 0.15, 0.045), Vector3(0.14, 0.06, 0.12), Vector3(0.95, 0.60, 0.15), 0.7)][clampi(kind, 0, 2)])
	return preload("res://scripts/view3d/nature.gd").with_lods(mesh)


## Büschel kleiner Leuchtpilze (Höhlenboden und Pilzwald)
static func shroom_small() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 6:
		var a := i * 2.4
		var k := sqrt(i / 6.0)
		var h := lerpf(0.36, 0.12, k) * rng.randf_range(0.85, 1.15)
		_mushroom(st, rng, Vector3(cos(a) * k * 0.20, -0.02, sin(a) * k * 0.20), Vector3(cos(a), 0, sin(a)) * k * 0.05, h, h * 0.055, h * rng.randf_range(0.30, 0.42), 1.9, 8)
	st.index()
	st.generate_normals()
	var mesh := st.commit()
	var m := shroom_mat(Vector3(0.05, 0.24, 0.24), Vector3(0.06, 0.13, 0.26), Vector3(0.05, 0.95, 0.72), 0.8)
	mats.erase(m)                # Leuchten regelt view3d selbst: auch tagsüber in der Höhle
	m.set_shader_parameter("night", 0.7)
	mesh.surface_set_material(0, m)
	return preload("res://scripts/view3d/nature.gd").with_lods(mesh)


## Reihenfolge = Deko-Nummern der Welt
const ZAHL := 17

static func all() -> Array:
	return range(ZAHL).map(func(i): return eins(i))


## ein Baum, Fels oder Gewächs nach Nummer (einzeln, damit der Ladebildschirm zwischendurch atmen kann)
static func eins(i: int) -> Mesh:
	const N := preload("res://scripts/view3d/nature.gd")
	match i:
		0: return umbrella(0)
		1: return broad(true, 431)
		2: return weeper()
		3: return tower()
		4: return N.rock(0)
		5: return N.rock(1)
		6: return thorn(false)
		7: return thorn(true)
		8: return N.rock(0)
		9: return frost_tree()
		10: return ice(false)
		11: return ice(true)
		12: return charred()
		13: return basalt()
	return shroom(i - 14)

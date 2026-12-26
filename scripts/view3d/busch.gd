extends RefCounted
## Unterholz: Farne, Riesenblätter, Sträucher, Gräser, Schilf und die Gewächse der anderen Landschaften.
## Je Art zwei Modelle: nah (volle Form) und fern (wenige große Blattkarten). Maßstab: 1 Einheit ≈ 2 m.

const Flora := preload("res://scripts/view3d/flora.gd")
const ANFANG := 17                # erste Deko-Nummer
const ZAHL := 17
static var _mat := {}


static func mat(i: int) -> Material:
	if _mat.has(i):
		return _mat[i]
	var m: ShaderMaterial
	match i:
		17: m = Flora.leaf_mat("farn", Vector3(1.0, 1.08, 0.95), Vector3(0.72, 1.02, 1.0), Vector3(0.45, 0.75, 0.2), 0.0, 0.9, 1.0)
		18: m = Flora.leaf_mat("gross", Vector3(0.92, 1.0, 0.95), Vector3(0.62, 0.95, 1.10), Vector3(0.45, 0.75, 0.2), 0.0, 1.0, 0.7)
		19: m = Flora.leaf_mat("strauch", Vector3(0.95, 1.05, 0.95), Vector3(0.70, 0.98, 1.2))
		20: m = Flora.leaf_mat("bluete", Vector3(1.05, 1.02, 1.05), Vector3(1.0, 0.85, 1.1))
		21: m = Flora.leaf_mat("beerig", Vector3(1.5, 1.55, 1.4), Vector3(0.8, 1.0, 1.1))
		22: m = Flora.leaf_mat("halm", Vector3(1.0, 1.0, 0.95), Vector3(1.25, 1.05, 0.8), Vector3(0.55, 0.65, 0.2), 0.0, 0.5, 1.4)
		23: m = Flora.leaf_mat("schilf", Vector3(1.0, 1.0, 1.0), Vector3(1.15, 1.05, 0.8), Vector3(0.5, 0.6, 0.2), 0.0, 0.6, 1.2)
		24: m = Flora.leaf_mat("steppe", Vector3(1.0, 0.95, 0.9), Vector3(1.0, 0.72, 0.6), Vector3(0.8, 0.5, 0.2), 0.0, 0.5, 1.4)
		25: m = Flora.leaf_mat("dorn", Vector3(0.85, 0.72, 0.68), Vector3(0.75, 0.6, 0.6), Vector3(0.8, 0.35, 0.12), 0.0, 2.2, 0.6)
		26: m = Flora.leaf_mat("agave", Vector3(1.0, 0.95, 0.9), Vector3(0.7, 0.95, 1.0), Vector3(0.5, 0.25, 0.1), 0.0, 6.0, 0.05)
		27: m = Flora.leaf_mat("reifgras", Vector3(1.0, 1.0, 1.0), Vector3(0.8, 0.95, 1.1), Vector3(0.3, 0.45, 0.6), 0.0, 0.8, 0.8)
		28: m = Flora.leaf_mat("reif", Vector3(0.95, 1.0, 1.0), Vector3(0.80, 0.95, 0.95), Vector3(0.35, 0.55, 0.75), 0.0, 2.0, 0.3)
		29: m = Flora.leaf_mat("glutzweig", Vector3(1.0, 0.95, 0.95), Vector3(0.7, 0.7, 0.7), Vector3(0.7, 0.2, 0.05), 2.6, 2.4, 0.4)
		30: m = Flora.leaf_mat("farn_glut", Vector3(1.9, 1.7, 1.7), Vector3(0.75, 0.7, 0.8), Vector3(0.7, 0.2, 0.05), 2.4, 1.2, 0.8)
		31: m = Flora.leaf_mat("farn_licht", Vector3(1.5, 1.5, 1.5), Vector3(0.8, 0.85, 1.3), Vector3(0.1, 0.5, 0.5), 1.9, 0.9, 1.0)
		32: m = Flora.leaf_mat("ader", Vector3(1.3, 1.3, 1.3), Vector3(1.35, 0.8, 0.9), Vector3(0.6, 0.2, 0.7), 0.9, 1.0, 0.7)
	m.set_shader_parameter("druck", 0.05 if i in [25, 26, 28, 29] else 0.24)
	_mat[i] = m
	return m


## Wedel oder Blatt, das nach außen überhängt (Textur: Stiel links, Spitze rechts), leicht V-förmig gefaltet
static func _wedel(t, p: Vector3, d: Vector3, L: float, w: float, ao: float, n: int, hang: float, falte := 0.22) -> void:
	var side := d.cross(Vector3.UP).normalized()
	var g: float = t.rng.randf()
	var pts := [p]
	var q := p
	var dd := d
	for i in n:
		dd = (dd + Vector3(0, -hang * (0.6 + 1.2 * float(i) / n) * 5.0 / n, 0)).normalized()
		q += dd * L / n
		pts.append(q)
	for s in [-1.0, 1.0]:
		for i in n:
			var up0 := Vector3(0, falte * w, 0)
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
				t.leaf.set_color(Color(ao * lerpf(0.42, 1.0, uv[k].x), g, 1.0))
				t.leaf.set_normal((Vector3.UP + d * 0.35 + side * s * -0.35).normalized())
				t.leaf.set_uv(uv[k])
				t.leaf.add_vertex(vs[k])


static func _stauden(t, zahl: int, L: float, w: float, steil: float, hang: float, n: int, falte := 0.22) -> void:
	for i in zahl:
		var a: float = i * 2.4 + t.rng.randf_range(-0.3, 0.3)
		var f := float(i) / maxi(1, zahl - 1)                 # erst die unteren, dann die inneren steilen Blätter
		var d := Vector3(cos(a), lerpf(steil * 0.55, steil * 1.9, f) + t.rng.randf_range(-0.1, 0.1), sin(a)).normalized()
		_wedel(t, Vector3(cos(a), 0, sin(a)) * 0.03, d, L * t.rng.randf_range(0.82, 1.12) * lerpf(1.0, 0.86, f), w * t.rng.randf_range(0.9, 1.1), lerpf(0.72, 1.0, f), n, hang, falte)


## Busch aus Zweigkarten: rundum, unten dunkel, oben hell
static func _busch(t, zahl: int, H: float, R: float, s0: float, s1: float) -> void:
	t.center = Vector3(0, H * 0.35, 0)
	t.ext = Vector3(R, H * 0.75, R)
	for i in zahl:
		var a: float = i * 2.4 + t.rng.randf_range(-0.35, 0.35)
		var f := float(i) / maxi(1, zahl - 1)
		var d := Vector3(cos(a) * lerpf(1.0, 0.22, f), lerpf(0.42, 1.25, f), sin(a) * lerpf(1.0, 0.22, f)).normalized()
		var s: float = t.rng.randf_range(s0, s1)
		var p := Vector3(cos(a), 0, sin(a)) * R * 0.16 * (1.0 - f) + Vector3(0, -0.03 + H * 0.18 * f, 0)
		t.card(p, d, t.rv(0.6) + d.cross(Vector3.UP).cross(d), s, s, clampf(lerpf(0.62, 1.0, f) + t.rng.randf_range(-0.08, 0.06), 0.3, 1.0), (d + Vector3(0, 0.55, 0)).normalized(), 0.22)


## Büschel aus stehenden Halmkarten
static func _bueschel(t, zahl: int, h: float, w: float, streu: float) -> void:
	for i in zahl:
		var a: float = i * PI / zahl + t.rng.randf_range(-0.25, 0.25)
		var o: Vector3 = Vector3(cos(a * 2.7 + 1.0), 0, sin(a * 2.7 + 1.0)) * streu * t.rng.randf_range(0.2, 1.0)
		var f := Vector3(-sin(a), 0, cos(a))
		var hh: float = h * t.rng.randf_range(0.82, 1.12)
		t.card(o + Vector3(0, -0.02, 0), Vector3(t.rng.randf_range(-0.12, 0.12), 1, t.rng.randf_range(-0.12, 0.12)), f, w * t.rng.randf_range(0.9, 1.15), hh, t.rng.randf_range(0.82, 1.0), (Vector3.UP + f * 0.25).normalized(), 0.10)


## Modell nach Deko-Nummer
static func eins(i: int, fern: bool) -> Mesh:
	if i == 33:
		return Flora.shroom_small()
	var t := Flora.Plant.new(900 + i * 7 + int(fern))
	match i:
		17: _stauden(t, 4 if fern else 10, 0.92, 0.46 if not fern else 0.72, 0.85, 0.24, 2 if fern else 4)
		18: _stauden(t, 4 if fern else 8, 0.98, 0.62 if not fern else 0.78, 1.05, 0.20, 2 if fern else 4, 0.16)
		19: _busch(t, 5 if fern else 17, 0.85, 0.75, 0.62 if not fern else 0.95, 0.90 if not fern else 1.10)
		20: _busch(t, 5 if fern else 15, 0.75, 0.70, 0.60 if not fern else 0.90, 0.82 if not fern else 1.05)
		21: _busch(t, 5 if fern else 14, 0.95, 0.65, 0.65 if not fern else 0.95, 0.95 if not fern else 1.15)
		22: _bueschel(t, 2 if fern else 6, 0.62, 0.80, 0.0 if fern else 0.24)
		23: _bueschel(t, 2 if fern else 6, 1.02, 0.80, 0.0 if fern else 0.26)
		24: _bueschel(t, 2 if fern else 5, 0.50, 0.68, 0.0 if fern else 0.20)
		25: _busch(t, 4 if fern else 10, 0.70, 0.70, 0.70 if not fern else 0.9, 0.95)
		26: _stauden(t, 7 if fern else 17, 0.58, 0.26, 0.80, -0.03, 1 if fern else 2, 0.34)
		27: _bueschel(t, 2 if fern else 5, 0.40, 0.62, 0.0 if fern else 0.20)
		28: _busch(t, 4 if fern else 11, 0.70, 0.60, 0.60 if not fern else 0.8, 0.85)
		29: _busch(t, 4 if fern else 9, 0.65, 0.70, 0.70 if not fern else 0.9, 0.95)
		30: _stauden(t, 4 if fern else 9, 0.68, 0.38 if not fern else 0.55, 0.80, 0.24, 2 if fern else 4)
		31: _stauden(t, 4 if fern else 10, 0.92, 0.46 if not fern else 0.70, 0.95, 0.26, 2 if fern else 4)
		32: _stauden(t, 4 if fern else 8, 0.80, 0.56 if not fern else 0.70, 0.95, 0.22, 2 if fern else 4, 0.16)
	t.leaf.generate_tangents()
	var mesh: ArrayMesh = t.leaf.commit()
	mesh.surface_set_material(0, mat(i))
	return mesh

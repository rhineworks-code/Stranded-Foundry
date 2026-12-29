extends RefCounted
## Die Arche: das letzte und größte Schiff von der Erde. Sie landet einmal und bleibt als Wahrzeichen stehen, mit Wohnungen
## für sechzig Menschen und einem Garten unter Glas auf dem Rücken. 1 Einheit = 1 Kachel, Bug nach +X, Boden bei y = 0.

const M := preload("res://scripts/view3d/mat.gd")
const G := preload("res://scripts/view3d/meshgen.gd")
const SF := preload("res://scripts/view3d/scifi.gd")
const P4 := preload("res://scripts/view3d/pack4.gd")
const P8 := preload("res://scripts/view3d/pack8.gd")
const P11 := preload("res://scripts/view3d/pack11.gd")
const SCHIFF := preload("res://scripts/view3d/schiff3d.gd")
const X90 := P4.X90
const Z90 := P4.Z90
const KUPFER := Color(0.80, 0.42, 0.20)
const TEXT := Color(0.10, 0.24, 0.28)

## Rumpf und Oberdeck: x, Mitte y, halbe Höhe, halbe Breite, Kantigkeit
const SPANT := [[-13.5, 3.75, 2.05, 3.90, 4.6], [-12.2, 3.72, 2.38, 4.55, 5.0], [-7.5, 3.70, 2.46, 4.85, 5.4], [3.0, 3.70, 2.46, 4.85, 5.4], [8.0, 3.62, 2.20, 4.45, 4.8], [11.0, 3.42, 1.62, 3.50, 4.0], [13.1, 3.16, 0.95, 2.20, 3.2], [14.1, 3.00, 0.42, 1.10, 2.6], [14.42, 2.96, 0.05, 0.16, 2.2]]
const DECK := [[-11.2, 6.10, 1.10, 2.75, 4.0], [-10.2, 6.22, 1.50, 3.30, 4.8], [-4.0, 6.25, 1.60, 3.50, 5.0], [3.6, 6.22, 1.54, 3.36, 4.8], [6.4, 6.05, 1.22, 2.95, 4.0], [8.3, 5.78, 0.72, 2.20, 3.2], [9.2, 5.58, 0.32, 1.45, 2.6], [9.5, 5.50, 0.05, 0.4, 2.2]]
const GONDELN := [Vector3(6.6, 3.6, 5.70), Vector3(6.6, 3.6, -5.70), Vector3(-8.4, 3.6, 5.80), Vector3(-8.4, 3.6, -5.80)]
const RAMPE := Vector3(9.75, 0.98, 0)      # Scharnier
const RAMPE_LANG := 4.05
const TUER := Vector3(9.2, 1.02, 0)        # hier treten die Leute heraus
const KLAPPE := [13.63, 14.58, 0.10, -0.46]      # Klappe am Ende der Rampe: von, bis, Höhe oben und unten


static func _spant(x: float, sp := SPANT) -> Array:
	var i := 0
	while i < sp.size() - 2 and x > sp[i + 1][0]:
		i += 1
	var a: Array = sp[i]
	var b: Array = sp[i + 1]
	var t: float = clampf((x - a[0]) / (b[0] - a[0]), 0.0, 1.0)
	var v: Array = sp[maxi(i - 1, 0)]
	var n: Array = sp[mini(i + 2, sp.size() - 1)]
	var out := [x]
	for k in range(1, 5):
		var h: float = b[0] - a[0]
		var ma: float = (b[k] - v[k]) / maxf(0.01, b[0] - v[0]) * h if i > 0 else (b[k] - a[k]) * 1.5
		var mb: float = (n[k] - a[k]) / maxf(0.01, n[0] - a[0]) * h if i < sp.size() - 2 else (b[k] - a[k]) * 1.5
		out.append((2.0 * t * t * t - 3.0 * t * t + 1.0) * a[k] + (t * t * t - 2.0 * t * t + t) * ma + (-2.0 * t * t * t + 3.0 * t * t) * b[k] + (t * t * t - t * t) * mb)
	return out


## Punkt auf der Außenhaut; w = 0 rechts (+Z), PI/2 oben
static func punkt(x: float, w: float, ab := 0.0, sp := SPANT) -> Vector3:
	var s := _spant(x, sp)
	var e: float = 2.0 / maxf(s[4], 1.5)
	var c := cos(w)
	var n := sin(w)
	return Vector3(x, s[1] + signf(n) * pow(absf(n), e) * (s[2] + ab), signf(c) * pow(absf(c), e) * (s[3] + ab))


static func haut(x0: float, x1: float, w0: float, w1: float, ab := 0.0, nx := 40, nw := 96, sp := SPANT) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in nx + 1:
		for j in nw + 1:
			var x := lerpf(x0, x1, float(i) / nx)
			var w := lerpf(w0, w1, float(j) / nw)
			var du := punkt(x + 0.02, w, ab, sp) - punkt(x - 0.02, w, ab, sp)
			var dv := punkt(x, w + 0.01, ab, sp) - punkt(x, w - 0.01, ab, sp)
			var nn := du.cross(dv)
			st.set_normal(nn.normalized() if nn.length() > 1e-9 else Vector3.RIGHT)
			st.set_uv(Vector2(x, float(j) / nw))
			st.add_vertex(punkt(x, w, ab, sp))
	for i in nx:
		for j in nw:
			var a := i * (nw + 1) + j
			for k in [a, a + 1, a + nw + 1, a + 1, a + nw + 2, a + nw + 1]:
				st.add_index(k)
	st.generate_tangents()
	return st.commit()


static func _haut(r: Node3D, key: String, m: Material, x0: float, x1: float, w0: float, w1: float, ab := 0.0, nx := 40, nw := 96, schatten := false, sp := SPANT) -> MeshInstance3D:
	return M.add(r, G.cached("ar_" + key, func(): return haut(x0, x1, w0, w1, ab, nx, nw, sp)), m, Vector3.ZERO, Vector3.ZERO, schatten)


## Alles, was am Rumpf hängt. Bewegliche Teile stehen in p
static func rumpf(ru: Node3D, p: Dictionary) -> void:
	var wei := SF.hull(Color(0.88, 0.885, 0.88))
	var gr := P4.hull()
	var dk := P4.dk()
	var ku := M.chrome(KUPFER, 0.34)
	_haut(ru, "rumpf", wei, -13.5, 14.42, 0.0, TAU, 0.0, 110, 120, true)
	_haut(ru, "bauch", dk, -13.2, 13.4, PI + 0.56, TAU - 0.56, 0.02, 70, 40)
	_haut(ru, "deck", wei, -11.2, 9.5, -0.4, PI + 0.4, 0.0, 80, 100, true, DECK)
	for s in 2:
		var w0 := -0.10 if s == 0 else PI + 0.02
		_haut(ru, "band%d" % s, ku, -13.3, 13.6, w0, w0 + 0.08, 0.018, 80, 6)
		_haut(ru, "band2%d" % s, ku, -11.0, 6.0, (0.62 if s == 0 else PI - 0.70), (0.70 if s == 0 else PI - 0.62), 0.016, 60, 3, false, DECK)
	# Fugen
	for i in 11:
		var x := -12.0 + i * 2.25
		_haut(ru, "fuge%d" % i, P4.black(), x - 0.014, x + 0.014, -0.52, PI + 0.52, 0.008, 1, 120)
	for i in 7:
		var x := -9.0 + i * 2.25
		_haut(ru, "dfuge%d" % i, P4.black(), x - 0.012, x + 0.012, 0.0, PI, 0.008, 1, 100, false, DECK)
	# Heckspiegel
	for e in [["heckwand", SPANT, dk, 0.0], ["deckwand", DECK, wei, 0.0]]:
		var q: Array = e[1][0]
		M.add(ru, G.cached("ar_" + e[0], func(): return G.loft([[Vector3(q[0] - 0.22, q[1], 0), Vector3(0, q[2] * 0.90, 0), Vector3(0, 0, q[3] * 0.93), q[4]], [Vector3(q[0] - 0.12, q[1], 0), Vector3(0, q[2] * 0.985, 0), Vector3(0, 0, q[3] * 0.99), q[4]],
			[Vector3(q[0] + 0.05, q[1], 0), Vector3(0, q[2], 0), Vector3(0, 0, q[3]), q[4]]], 96)), e[2])
	# fünf Reihen Fenster
	var fe := []
	for d in 5:
		var oben: bool = d >= 3
		for s in 2:
			var a: float = [0.0025, 0.045, 0.185, 0.0025, 0.12][d]
			var b: float = [0.022, 0.110, 0.360, 0.030, 0.34][d]
			var w0 := a if s == 0 else PI - b
			var m := ShaderMaterial.new()
			m.shader = preload("res://scripts/view3d/arche.gdshader")
			m.set_shader_parameter("saat", float(d * 2 + s))
			m.set_shader_parameter("breite", [0.42, 0.42, 0.52, 0.40, 0.62][d])
			_haut(ru, "reihe%d%d" % [d, s], m, [-12.0, -12.0, -11.6, -10.2, -9.8][d], [8.6, 9.6, 8.0, 5.6, 4.8][d], w0, w0 + b - a, 0.022, 60, 8, false, DECK if oben else SPANT)
			fe.append(m)
	p["fenster"] = fe
	# Brücke: dunkles Glas über den ganzen Bug des Oberdecks
	var gl := StandardMaterial3D.new()
	gl.albedo_color = Color(0.015, 0.022, 0.032)
	gl.metallic = 0.75
	gl.roughness = 0.06
	gl.clearcoat_enabled = true
	gl.clearcoat = 1.0
	gl.clearcoat_roughness = 0.03
	_haut(ru, "brueckerand", dk, 6.15, 8.80, 0.10, PI - 0.10, 0.012, 24, 80, false, DECK)
	_haut(ru, "bruecke", gl, 6.30, 8.66, 0.16, PI - 0.16, 0.028, 24, 80, false, DECK)
	for w in [0.45, 0.80, 1.18, PI * 0.5, PI - 1.18, PI - 0.80, PI - 0.45]:
		_haut(ru, "strebe%.2f" % w, dk, 6.25, 8.72, w - 0.014, w + 0.014, 0.05, 20, 2, false, DECK)
	# Garten auf dem Oberdeck
	_haut(ru, "gartenrand", gr, -9.9, 4.9, PI * 0.5 - 0.86, PI * 0.5 + 0.86, 0.05, 40, 24, false, DECK)
	_haut(ru, "garten", P11.rasen(), -9.6, 4.6, PI * 0.5 - 0.80, PI * 0.5 + 0.80, 0.09, 40, 24, false, DECK)
	var gk := []
	for i in 13:
		var f := i / 12.0
		var k := pow(sin(clampf(f * 1.04 - 0.02, 0.0, 1.0) * PI), 0.30)
		gk.append([Vector3(lerpf(-9.7, 4.7, f), 7.80, 0), Vector3(0, maxf(0.05, 1.45 * k), 0), Vector3(0, 0, maxf(0.3, 2.95 * k)), 2.5])
	var sg := M.glass(Color(0.70, 0.90, 0.96), 0.13)
	P4.off(M.add(ru, G.cached("ar_kuppel", func(): return G.loft(gk, 40)), sg, Vector3.ZERO, Vector3.ZERO, false))
	for i in range(1, 12):                        # Rippen der Kuppel
		var e: Array = gk[i]
		var pts := []
		for j in 13:
			var w := j * PI / 12.0
			pts.append(e[0] + Vector3(0, pow(sin(w), 0.80) * (e[1].y + 0.02), signf(cos(w)) * pow(absf(cos(w)), 0.80) * (e[2].z + 0.02)))
		M.tube(ru, pts, 0.034, wei)
	for q in [[PI * 0.5, 0.045], [PI * 0.25, 0.024], [PI * 0.75, 0.024]]:
		var pts := []
		for i in range(1, 12):
			pts.append(gk[i][0] + Vector3(0, pow(sin(q[0]), 0.80) * (gk[i][1].y + 0.03), signf(cos(q[0])) * pow(absf(cos(q[0])), 0.80) * (gk[i][2].z + 0.03)))
		M.tube(ru, pts, q[1], wei)
	for e in [["oliv", -8.4, 0.8, 1.05], ["schirm", -7.0, -1.0, 1.20], ["weide", -5.6, 0.9, 1.25], ["oliv", -4.3, -0.9, 1.20], ["schirm", -3.0, 0.8, 1.28], ["oliv", -1.6, -0.9, 1.22], ["weide", -0.2, 0.9, 1.25], ["schirm", 1.1, -0.8, 1.20], ["oliv", 2.4, 0.8, 1.10], ["oliv", 3.5, -0.6, 0.95]]:
		_baum(ru, e[0], Vector3(e[1], punkt(e[1], PI * 0.5, 0.07, DECK).y, e[2]), e[3])
	for s in [-1, 1]:
		P11.gruen_reihe(ru, "bluete", 14, Vector3(-8.6, 7.84, s * 1.9), Vector3(3.6, 7.84, s * 1.9), 0.42)
	# Aufbauten am Heck: Leitwerk, Antennen, Radiatoren
	for s in [-1, 1]:
		var fl := Node3D.new()
		fl.position = Vector3(-11.3, 6.1, s * 3.6)
		fl.rotation.x = s * 0.30
		ru.add_child(fl)
		M.add(fl, G.cached("ar_flosse", func(): return G.loft([[Vector3(0, -0.4, 0), Vector3(1.75, 0, 0), Vector3(0, 0, 0.17), 2.4], [Vector3(-0.45, 1.3, 0), Vector3(1.30, 0, 0), Vector3(0, 0, 0.12), 2.4], [Vector3(-0.95, 2.9, 0), Vector3(0.80, 0, 0), Vector3(0, 0, 0.06), 2.4]], 32)), wei)
		M.add(fl, G.cached("ar_flosse2", func(): return G.loft([[Vector3(-0.66, 1.95, 0), Vector3(1.115, 0, 0), Vector3(0, 0, 0.122), 2.4], [Vector3(-0.86, 2.60, 0), Vector3(0.90, 0, 0), Vector3(0, 0, 0.090), 2.4]], 32)), ku)
	M.taper(ru, [Vector3(5.6, 7.1, 0.9), Vector3(5.3, 9.9, 0.9)], 0.05, [1.6, 0.5], P4.steel())
	M.taper(ru, [Vector3(5.6, 7.1, -0.9), Vector3(5.4, 9.0, -0.9)], 0.04, [1.6, 0.5], P4.steel())
	P4.sl(ru, 1.0, 0.24, 2.2, gr, Vector3(5.55, 7.32, 0), 0.14, 0.07, Vector3(0, 0, -0.10))
	# Triebwerke am Heck
	for e: Vector2 in [Vector2(3.75, 0.0), Vector2(3.75, 2.15), Vector2(3.75, -2.15)]:
		var rad := 1.05 if e.y == 0.0 else 0.82
		M.turned(ru, "ar_heck%.2f" % rad, [[0.0, 0.0], [rad * 0.72, 0.0], [rad * 0.80, 0.42], [rad, 1.30], [rad * 0.95, 1.32], [rad * 0.68, 0.40], [0.0, 0.30]], dk, Vector3(-13.35, e.x, e.y), Vector3(0, 0, PI * 0.5))
		M.ring(ru, rad * 0.90, 0.035, ku, Vector3(-14.40, e.x, e.y), Z90)
	# Hubtriebwerke
	var st := []
	for i in GONDELN.size():
		var c: Vector3 = GONDELN[i]
		var s := signf(c.z)
		M.add(ru, G.cached("ar_arm%d" % i, func(): return G.loft([[Vector3(c.x, c.y + 0.35, s * 4.4), Vector3(1.55, 0, 0), Vector3(0, 0.62, 0), 3.2], [Vector3(c.x, c.y + 0.35, c.z - s * 0.3), Vector3(1.05, 0, 0), Vector3(0, 0.44, 0), 3.2]], 32)), gr)
		M.turned(ru, "ar_gondel", [[0.0, -1.55], [0.74, -1.55], [0.86, -1.30], [0.97, -0.5], [1.00, 0.6], [0.96, 1.45], [0.88, 1.86], [0.80, 1.90], [0.70, 1.72], [0.66, 1.0], [0.0, 0.9]], wei, c)
		M.turned(ru, "ar_gband", [[0.985, 0.10], [1.012, 0.14], [1.016, 0.62], [1.00, 0.66]], ku, c)
		M.turned(ru, "ar_duese", [[0.0, -1.50], [0.56, -1.52], [0.60, -1.95], [0.74, -2.30], [0.78, -2.30], [0.70, -1.90], [0.72, -1.50], [0.0, -1.42]], dk, c)
		M.ring(ru, 0.82, 0.05, dk, c + Vector3(0, 1.87, 0))
		for k in 9:
			M.rbox(ru, Vector3(0.60, 0.05, 0.14), P4.steel(), c + Vector3(cos(k * TAU / 9.0) * 0.40, 1.30, sin(k * TAU / 9.0) * 0.40), 0.015, Vector3(0.5, -k * TAU / 9.0, 0))
		var heiss := M.emissive_unique(Color(0.55, 0.75, 1.0), 0.0)
		P4.off(P4.cy(ru, 0.54, 0.54, 0.04, heiss, c + Vector3(0, -1.60, 0)))
		st.append(heiss)
	p["heiss"] = st
	# Schleuse unter dem Bug, offen nach vorn
	P4.sl(ru, 2.60, 0.24, 4.10, wei, Vector3(8.45, 2.86, 0), 0.16, 0.08)
	P4.sl(ru, 2.50, 0.16, 4.00, dk, Vector3(8.45, 0.86, 0), 0.14, 0.05)
	for s in [-1, 1]:
		P4.sl(ru, 2.56, 2.00, 0.24, wei, Vector3(8.45, 1.86, s * 1.92), 0.10, 0.06)
		P4.off(M.rbox(ru, Vector3(0.04, 1.60, 0.07), M.emissive(Color(0.95, 0.97, 1.0), 2.2), Vector3(9.74, 1.80, s * 1.72), 0.015))
	var inn := M.emissive_unique(Color(1.0, 0.88, 0.70), 0.9)
	p["innen"] = inn
	P4.off(P4.sl(ru, 0.05, 1.70, 3.40, inn, Vector3(7.60, 1.84, 0), 0.10, 0.02))
	for z in [-0.9, 0.0, 0.9]:
		P4.sl(ru, 0.04, 1.72, 0.06, dk, Vector3(7.64, 1.84, z), 0.012, 0.008)
	M.rbox(ru, Vector3(1.9, 0.02, 3.2), SF.hazard(), Vector3(8.75, 0.955, 0), 0.005)
	# Lichter
	var nav := M.emissive_unique(Color(1.0, 0.16, 0.12), 0.0)
	var nav2 := M.emissive_unique(Color(0.20, 1.0, 0.42), 0.0)
	p["nav"] = [nav, nav2]
	for x in [-9.0, 9.2]:
		P4.off(M.sphere(ru, 0.09, nav, punkt(x, PI + 0.05, 0.06)))
		P4.off(M.sphere(ru, 0.09, nav2, punkt(x, -0.05, 0.06)))
	P4.off(M.sphere(ru, 0.07, nav, Vector3(5.3, 9.95, 0.9)))
	for s in [-1, 1]:
		var lb := Label3D.new()
		lb.text = "ARCHE"
		lb.font = preload("res://assets/fonts/Michroma-Regular.ttf")
		lb.font_size = 160
		lb.outline_size = 0
		lb.pixel_size = 0.0058
		lb.modulate = TEXT
		lb.shaded = true
		lb.double_sided = false
		lb.position = Vector3(-0.9, 3.66, s * punkt(-0.9, 0.0, 0.07).z)
		lb.rotation = Vector3(0, 0.0 if s > 0 else PI, 0)
		ru.add_child(lb)


static func _baum(r: Node3D, art: String, pos: Vector3, h: float) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = P11.Echt.stufen(art)[1]
	mm.instance_count = 1
	var hoch: float = maxf(0.5, mm.mesh.get_aabb().size.y)
	mm.set_instance_transform(0, Transform3D(Basis(Vector3.UP, pos.x * 1.7).scaled(Vector3.ONE * h / hoch), pos))
	mm.set_instance_color(0, Color.WHITE)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.custom_aabb = AABB(pos - Vector3(h, 0, h), Vector3(h * 2.0, h * 1.2, h * 2.0))
	r.add_child(mi)


static func _beine(r: Node3D, flug := false) -> Array:
	var l := []
	for x in [-8.6, 0.0, 6.2]:
		for s in [-1, 1]:
			var b := Node3D.new()
			b.position = Vector3(x, 0, s * 3.0)
			r.add_child(b)
			# am Boden reicht die Stütze tiefer, damit sie auch am Hang im Boden steckt
			P4.cy(b, 0.26, 0.26, 1.7 if flug else 4.4, P4.steel(), Vector3(0, 0.95 if flug else -0.55, 0))
			P4.cy(b, 0.42, 0.48, 1.20, P4.dk(), Vector3(0, 1.45, 0))
			P4.cy(b, 0.62, 0.92, 0.22, P4.dk(), Vector3(0, 0.16, 0))
			P4.cy(b, 0.94, 0.94, 0.07, P4.hose(), Vector3(0, 0.035, 0))
			for k in 4:
				var w := k * PI * 0.5 + 0.4
				M.tube(b, [Vector3(cos(w) * 0.70, 0.24, sin(w) * 0.70), Vector3(cos(w) * 0.34, 1.10, sin(w) * 0.34)], 0.05, P4.steel())
			l.append(b)
	return l


static func _rampe(r: Node3D) -> Node3D:
	var ra := Node3D.new()
	ra.position = RAMPE
	r.add_child(ra)
	P4.sl(ra, RAMPE_LANG, 0.12, 3.30, P4.hull(), Vector3(RAMPE_LANG * 0.5, -0.03, 0), 0.08, 0.03)
	for i in 14:
		M.rbox(ra, Vector3(0.05, 0.025, 2.70), P4.dk(), Vector3(0.30 + i * 0.27, 0.036, 0), 0.006)
	for s in [-1, 1]:
		M.rbox(ra, Vector3(RAMPE_LANG - 0.10, 0.03, 0.16), P4.yel(), Vector3(RAMPE_LANG * 0.5, 0.034, s * 1.50), 0.006)
	# Klappe am Ende, reicht auch auf unebenem Boden bis hinunter
	P4.sl(ra, 1.10, 0.09, 3.20, P4.dk(), Vector3(RAMPE_LANG + 0.44, -0.165, 0), 0.05, 0.02, Vector3(0, 0, -0.30))
	return ra


## Höhe der Rampe über dem Aufsetzpunkt, x in Richtung Nase
static func rampe_y(x: float) -> float:
	if x > KLAPPE[0]:
		return lerpf(KLAPPE[2], KLAPPE[3], clampf((x - KLAPPE[0]) / (KLAPPE[1] - KLAPPE[0]), 0.0, 1.0))
	return lerpf(TUER.y, KLAPPE[2], clampf((x - RAMPE.x) / (KLAPPE[0] - RAMPE.x), 0.0, 1.0))


## Gebäude „ark“: steht fest, Rampe unten
static func gelandet(r: Node3D, p: Dictionary) -> void:
	rumpf(r, p)
	p["beine"] = _beine(r)
	var ra := _rampe(r)
	ra.rotation.z = -asin(clampf((RAMPE.y - 0.04) / RAMPE_LANG, 0.0, 1.0))
	p["rampe"] = ra
	p["light"] = M.light(r, Vector3(11.6, 2.6, 0), Color(1.0, 0.88, 0.70), 9.0)
	p["garten"] = M.light(r, Vector3(-6.0, 8.8, 0), Color(1.0, 0.90, 0.66), 9.0)
	p["garten2"] = M.light(r, Vector3(0.8, 8.8, 0), Color(1.0, 0.90, 0.66), 9.0)


static func leben(p: Dictionary, b, _dt: float, night: float) -> void:
	for m in p["fenster"]:
		m.set_shader_parameter("an", 0.10 + 0.95 * night)
	p["innen"].emission_energy_multiplier = 0.7 + 0.9 * night
	p["light"].light_energy = 2.2 * night
	p["garten"].light_energy = 2.0 * night
	p["garten2"].light_energy = 2.0 * night
	var an: bool = fposmod(b.anim, 2.6) < 1.2
	p["nav"][0].emission_energy_multiplier = 4.0 * night * float(an)
	p["nav"][1].emission_energy_multiplier = 4.0 * night * float(an)


## Im Flug: eigenes Modell mit Strahlen, Beinen und Rampe
static func fliegend() -> Dictionary:
	var r := Node3D.new()
	var p := {"root": r}
	var ru := Node3D.new()
	r.add_child(ru)
	p["rumpf"] = ru
	rumpf(ru, p)
	p["beine"] = _beine(ru, true)
	# im Flug ist die Schleuse zu, die Rampe liegt innen
	P4.sl(ru, 0.10, 1.76, 3.60, P4.hull(), Vector3(9.70, 1.84, 0), 0.06, 0.03)
	M.rbox(ru, Vector3(0.03, 1.60, 0.05), P4.dk(), Vector3(9.755, 1.84, 0), 0.006)
	var st := []
	for i in GONDELN.size():
		var mi := MeshInstance3D.new()
		mi.mesh = SCHIFF._netz()
		var m := ShaderMaterial.new()
		m.shader = preload("res://scripts/intro/plume.gdshader")
		m.set_shader_parameter("tone", Vector3(0.45, 0.68, 1.0) * 1.7)
		m.set_shader_parameter("seed", i * 1.7)
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = GONDELN[i] + Vector3(0, -2.05, 0)
		mi.rotation.z = -PI * 0.5
		ru.add_child(mi)
		st.append([mi, m])
	p["strahlen"] = st
	var li := M.light(ru, Vector3(0, 0.6, 0), Color(0.62, 0.78, 1.0), 26.0)
	p["licht"] = li
	return p


## schub 0 … 1, bein 0 = draußen, boden = Höhe über dem Boden
static func stellen(p: Dictionary, schub: float, bein: float, boden: float, night: float) -> void:
	var t := Time.get_ticks_msec() * 0.001
	for i in p["strahlen"].size():
		var e: Array = p["strahlen"][i]
		e[0].visible = schub > 0.03
		if schub > 0.03:
			var l := 7.5 * (0.35 + 0.65 * schub) * (0.93 + 0.07 * sin(t * 41.0 + i * 2.1) + 0.04 * sin(t * 23.0 + i))
			e[0].scale = Vector3(minf(l, maxf(1.2, boden + 1.6)), 0.52, 0.52)
			(e[1] as ShaderMaterial).set_shader_parameter("power", schub)
		p["heiss"][i].emission_energy_multiplier = 3.0 * schub
	for b in p["beine"]:
		b.position.y = 1.9 * bein
	p["licht"].light_energy = schub * 4.0 * clampf(1.0 - boden / 30.0, 0.0, 1.0)
	for m in p["fenster"]:
		m.set_shader_parameter("an", 0.12 + 0.95 * night)
	p["innen"].emission_energy_multiplier = 0.2
	var an: bool = fposmod(t, 1.6) < 0.7
	p["nav"][0].emission_energy_multiplier = 5.0 * float(an)
	p["nav"][1].emission_energy_multiplier = 5.0 * float(an)


## k: 0 = am Himmel … 1 = steht. [seitlicher Abstand, Höhe, Nase hoch, Schub, Beine]
static func anflug(k: float) -> Array:
	var f := clampf(k / 0.60, 0.0, 1.0)
	var s := clampf((k - 0.46) / 0.54, 0.0, 1.0)
	var weg := 210.0 * pow(1.0 - f, 1.9)
	var h := 20.0 * (1.0 - smoothstep(0.0, 1.0, s)) + 78.0 * pow(1.0 - f, 1.5)
	return [weg, h, 0.08 * smoothstep(0.30, 0.55, f) * (1.0 - smoothstep(0.75, 1.0, f)), clampf(0.5 + 0.5 * f, 0.0, 1.0) * (1.0 - smoothstep(0.965, 1.0, k)), 1.0 - smoothstep(0.35, 0.60, s)]

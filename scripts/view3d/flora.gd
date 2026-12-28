extends RefCounted
## Gebaute Formen des Planeten: Riesenpilze, Eiskristalle und Basaltsäulen (alles andere kommt aus Scans, echt.gd).
## Maßstab: 1 Einheit ≈ 2 m.


static var mats: Array = []        # Materialien, die Tageszeit, Wind und Ausblenden brauchen (auch die aus echt.gd)


# ---------------------------------------------------------------- Eis
static func ice_mat() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://scripts/view3d/eis.gdshader")
	m.set_shader_parameter("risse", load("res://assets/echt/eis.webp"))
	m.set_shader_parameter("macro", Gfx.terrain("macro"))
	mats.append(m)
	return m


## Kantige Säule (Eis oder Basalt): unregelmäßiger Querschnitt, gebrochene Kanten, schräge Spitze oder flacher Kopf.
## UV = Lage auf der Fläche in Kacheln, UV2 = (quer 0..1, Höhe 0..1), COLOR.r = Zufall
static func _prism(st: SurfaceTool, rng: RandomNumberGenerator, base: Vector3, d: Vector3, r: float, L: float, tip: float, rot: float, fase := 0.10, enger := 0.90) -> void:
	d = d.normalized()
	var u := d.cross(Vector3(0.31, 0.2, 0.93)).normalized()
	var w := d.cross(u)
	var ecken := []
	for i in 6:
		var a := rot + (i + rng.randf_range(-0.17, 0.17)) * TAU / 6.0
		ecken.append((u * cos(a) + w * sin(a)) * r * rng.randf_range(0.88, 1.12))
	var ring := []                          # je Ecke zwei Punkte: die Kante ist gebrochen
	for i in 6:
		var vor: Vector3 = ecken[(i + 5) % 6]
		var nach: Vector3 = ecken[(i + 1) % 6]
		ring.append((ecken[i] as Vector3).lerp(vor, fase))
		ring.append((ecken[i] as Vector3).lerp(nach, fase))
	var schief := u * rng.randf_range(-0.4, 0.4) + w * rng.randf_range(-0.4, 0.4)
	var spitze := base + d * (L + tip * r) + schief * r * minf(tip, 0.8)
	var stufen := [0.0, 0.55, 1.0] if tip > 0.5 else [0.0, 0.5, 0.965, 1.0]
	var zufall := Color(rng.randf(), rng.randf(), rng.randf())
	var pkt := func(i: int, k: int) -> Vector3:
		var f: float = stufen[k]
		var o: Vector3 = ring[i % 12]
		var eng := lerpf(1.0, enger, f) * (1.0 if tip > 0.5 or k < stufen.size() - 1 else 0.90)
		return base + o * eng + d * (L * f + (o.dot(schief) * 0.7 if k == stufen.size() - 1 or tip <= 0.5 and k == 2 else 0.0))
	for i in 12:
		var schmal: bool = i % 2 == 0          # gebrochene Kante
		for k in stufen.size():
			var q: Array
			var hv := []
			if k < stufen.size() - 1:
				q = [pkt.call(i, k), pkt.call(i + 1, k), pkt.call(i + 1, k + 1), pkt.call(i, k + 1)]
				hv = [stufen[k], stufen[k], stufen[k + 1], stufen[k + 1]]
			elif tip > 0.5:
				q = [pkt.call(i, k), pkt.call(i + 1, k), spitze]
				hv = [1.0, 1.0, 1.0]
			else:
				q = [pkt.call(i, k), pkt.call(i + 1, k), base + d * L]
				hv = [1.0, 1.0, 1.0]
			var n: Vector3 = ((q[1] - q[0]) as Vector3).cross(q[2] - q[0]).normalized()
			var mitte: Vector3 = (q[0] + q[1] + q[2]) / 3.0
			var um: bool = n.dot(mitte - base - d * L * 0.4) < 0.0
			if um:
				n = -n
			var ax: Vector3 = ((q[1] - q[0]) as Vector3).normalized()
			var ay := n.cross(ax)
			var folge: Array = [0, 1, 2, 0, 2, 3] if q.size() == 4 else [0, 1, 2]
			for z in folge.size() / 3:
				var dr := [folge[z * 3], folge[z * 3 + 1], folge[z * 3 + 2]]
				if not um:
					dr = [dr[0], dr[2], dr[1]]
				for e in dr:
					st.set_normal(n)
					st.set_tangent(Plane(ax, 1.0))
					st.set_color(zufall)
					st.set_uv(Vector2((q[e] - q[0]).dot(ax) + i * 0.37, absf((q[e] - base).dot(ay)) + (0.0 if k < stufen.size() - 1 else 0.4)))
					st.set_uv2(Vector2(0.0 if schmal else (0.5 if q.size() == 3 and e == 2 else (0.0 if e in [0, 3] else 1.0)), hv[e]))
					st.add_vertex(q[e])


static func ice(cluster: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 580 + int(cluster)
	var n := 17 if cluster else 14
	for i in n:
		var a := i * 2.4 + rng.randf_range(-0.3, 0.3)
		var k := sqrt(float(i) / n)
		var R := 0.56 if cluster else 0.40
		var d := Vector3(cos(a) * k * (0.95 if cluster else 0.45), 1.0, sin(a) * k * (0.95 if cluster else 0.45))
		var L := lerpf(1.15, 0.30, k) if cluster else lerpf(3.9, 0.6, pow(k, 0.8))
		var r := rng.randf_range(0.10, 0.20) * lerpf(1.25, 0.6, k) * (0.95 if cluster else 1.2)
		_prism(st, rng, Vector3(cos(a) * k * R, -0.12, sin(a) * k * R), d, r, L * rng.randf_range(0.75, 1.1), rng.randf_range(1.2, 2.3), rng.randf() * 6.0, 0.09, rng.randf_range(0.72, 0.92))
	var mesh := st.commit()
	mesh.surface_set_material(0, ice_mat())
	return mesh


# ---------------------------------------------------------------- Vulkan
static func basalt() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 640
	var R := 0.165
	for q in range(-3, 4):
		for r in range(-3, 4):
			var p := Vector3(R * 1.74 * (q + r * 0.5), 0, R * 1.51 * r)
			var k := p.length() / 0.72
			if k > 1.0 + rng.randf_range(-0.2, 0.12):
				continue
			var hoch := 0.2 + lerpf(1.7, 0.20, pow(clampf(k, 0, 1), 1.4)) * rng.randf_range(0.62, 1.12)
			_prism(st, rng, p + Vector3(0, -0.2, 0), Vector3(p.x * 0.10 + rng.randf_range(-0.03, 0.03), 1, p.z * 0.10 + rng.randf_range(-0.03, 0.03)), R * 1.02, hoch, 0.0, PI / 6.0, 0.07, 0.97)
	for i in 7:                             # abgebrochene Stücke am Fuß
		var a := i * 0.9 + rng.randf_range(-0.3, 0.3)
		var wo := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.74, 1.0)
		_prism(st, rng, wo + Vector3(0, rng.randf_range(0.0, 0.05), 0), Vector3(-sin(a) + rng.randf_range(-0.6, 0.6), rng.randf_range(-0.15, 0.25), cos(a)), R * rng.randf_range(0.45, 0.8), rng.randf_range(0.12, 0.34), 0.0, rng.randf() * 6.0, 0.09, 0.96)
	var mesh := st.commit()
	mesh.surface_set_material(0, preload("res://scripts/view3d/echt.gd").flaeche("basalt", Vector3(1.45, 1.62, 2.00), 0.0))
	return mesh


# ---------------------------------------------------------------- Pilzwald
static func shroom_mat(cap: Vector3, cap2: Vector3, glow: Vector3, dots: float, lamellen := 90.0, korn := 1.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://scripts/view3d/shroom.gdshader")
	m.set_shader_parameter("macro", Gfx.terrain("macro"))
	for t in ["hut", "stiel"]:
		m.set_shader_parameter(t + "_a", load("res://assets/echt/pilz%s_a.webp" % t))
		m.set_shader_parameter(t + "_n", load("res://assets/echt/pilz%s_n.webp" % t))
	m.set_shader_parameter("cap", cap)
	m.set_shader_parameter("cap2", cap2)
	m.set_shader_parameter("glow", glow)
	m.set_shader_parameter("dots", dots)
	m.set_shader_parameter("lamellen", lamellen)
	m.set_shader_parameter("korn", korn)
	mats.append(m)
	return m


## Pilz: krummer Stiel mit Knolle und Ring, unregelmäßiger Hut mit eingerolltem Rand und Lamellen.
## COLOR = (Teil 0 Stiel / 0.5 Lamellen / 1 Hut, Verschattung, Zufall), UV = (Winkel, Radiusanteil bzw. Höhe), UV2 = Lage in Kacheln
static func _mushroom(st: SurfaceTool, rng: RandomNumberGenerator, at: Vector3, lean: Vector3, H: float, r: float, R: float, dome: float, segs := 26, fein := true) -> void:
	var nz := FastNoiseLite.new()
	nz.seed = rng.randi() % 10000
	nz.frequency = 1.0
	var pts := []
	var top := at + Vector3(0, H, 0) + lean
	var knick := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)) * minf(r * 1.6, H * 0.06)
	var ns := 14 if fein else 6
	for i in ns:
		var f := i / float(ns - 1)
		pts.append(at + Vector3(0, H * f, 0) + lean * f * f + knick * sin(f * PI) + knick.cross(Vector3.UP) * 0.5 * sin(f * TAU))
	var ax: Vector3 = ((pts[ns - 1] as Vector3) - (pts[ns - 2] as Vector3)).normalized()
	var u := ax.cross(Vector3(0.2, 0.1, 1.0)).normalized()
	var w := ax.cross(u)
	var zufall := rng.randf()
	var wob := rng.randf() * 6.0
	# Reihen: [Mitte, Radius, Teil, Radiusanteil/Höhe, Verschattung, Weg auf der Oberfläche]
	var rows := []
	var ringhoehe := rng.randf_range(0.66, 0.78)
	for i in ns:
		var f := i / float(ns - 1)
		var rr := r * (1.0 + 0.75 * exp(-f * f * 60.0) + 0.55 * smoothstep(0.86, 1.0, f) - 0.18 * sin(f * PI))
		rows.append([pts[i], rr, 0.0, f, lerpf(0.55, 1.0, smoothstep(0.0, 0.12, f)) * lerpf(1.0, 0.62, smoothstep(0.75, 1.0, f)), H * f])
		if fein and i > 0 and f < ringhoehe and (i + 1) / float(ns - 1) >= ringhoehe:      # Ring: Rest der Hülle am Stiel
			for e in [[1.05, 0.0, 0.8], [1.75, -0.45, 0.95], [1.80, -0.52, 0.6], [1.10, -0.10, 0.5]]:
				rows.append([(pts[i] as Vector3) + ax * float(e[1]) * r, r * float(e[0]), 0.0, f, e[2], H * f + r * float(e[0])])
	var unten := [[0.22, 0.03, 0.5], [0.45, 0.02, 0.55], [0.70, -0.01, 0.65], [0.88, -0.06, 0.75], [0.955, -0.115, 0.8]]
	var oben := [[0.985, -0.135, 0.9], [1.0, -0.11, 1.0], [0.992, -0.055, 1.0], [0.962, 0.015, 1.0], [0.90, 0.10, 1.0], [0.81, 0.185, 1.0], [0.69, 0.265, 1.0], [0.55, 0.33, 1.0], [0.40, 0.38, 1.0], [0.25, 0.415, 1.0], [0.11, 0.44, 1.0], [0.002, 0.448, 1.0]]
	if not fein:
		unten = [unten[0], unten[2], unten[4]]
		oben = [oben[1], oben[3], oben[5], oben[7], oben[9], oben[11]]
	for e in unten:
		rows.append([top + ax * (e[1] * R * dome), R * e[0], 0.5, e[0], e[2], R * e[0]])
	var weg := 0.0
	var letzt := Vector2(oben[-1][0], oben[-1][1] * dome)
	var wege := []
	for i in range(oben.size() - 1, -1, -1):
		var p2 := Vector2(oben[i][0], oben[i][1] * dome)
		weg += p2.distance_to(letzt) * R
		letzt = p2
		wege.push_front(weg)
	for i in oben.size():
		rows.append([top + ax * (oben[i][1] * R * dome), R * oben[i][0], 1.0, oben[i][0], oben[i][2], wege[i]])
	var rep := maxf(1.0, roundf(TAU * r * 1.1))
	var base := []
	for k in rows.size():
		var row: Array = rows[k]
		var ring := []
		for j in segs + 1:
			var a := TAU * (j % segs) / segs
			var o := u * cos(a) + w * sin(a)
			var rr: float = row[1]
			var heb := 0.0
			if row[2] > 0.1:
				var f: float = row[3]
				var grob := nz.get_noise_3d(o.x * 1.3 * f, o.y * 1.3 * f, o.z * 1.3 * f)
				var klein := nz.get_noise_3d(o.x * 4.2 * f + 9.0, o.y * 4.2 * f, o.z * 4.2 * f)
				var rand := nz.get_noise_2d(cos(a) * 2.6 + 31.0, sin(a) * 2.6)
				rr *= 1.0 + f * f * (0.12 * nz.get_noise_2d(cos(a) * 0.9, sin(a) * 0.9) + 0.045 * rand + 0.02 * sin(a * 3.0 + wob))
				heb = R * (grob * 0.075 + (klein * 0.022 if row[2] > 0.75 else 0.0) + f * f * f * (0.16 * nz.get_noise_2d(cos(a) * 1.4 + 5.0, sin(a) * 1.4) + 0.035 * rand))
			else:
				rr *= 1.0 + 0.16 * nz.get_noise_3d(o.x * 1.8, float(row[3]) * 3.0, o.z * 1.8) + 0.05 * sin(a * 5.0 + float(row[3]) * 4.0 + wob) * (1.0 - float(row[3]) * 0.6)
			ring.append((row[0] as Vector3) + o * rr + ax * heb)
		base.append(ring)
	for k in rows.size() - 1:
		var part: float = rows[k + 1][2]
		if rows[k][2] != part and part > 0.75:
			part = 1.0
		for j in segs:
			var q := [base[k][j], base[k][j + 1], base[k + 1][j + 1], base[k + 1][j]]
			st.set_smooth_group(int(part * 2.0) + 1)
			for i in [0, 2, 1, 0, 3, 2]:
				var kk: int = k if i < 2 else k + 1
				var jj: int = j if i == 0 or i == 3 else j + 1
				var row: Array = rows[kk]
				st.set_color(Color(part, row[4], zufall))
				st.set_uv(Vector2(float(jj) / segs, row[3] if row[2] == part or part < 0.25 else (0.0 if part < 0.75 else 1.0)))
				var a := TAU * jj / segs
				st.set_uv2(Vector2(jj * rep / segs, row[5]) if part < 0.25 else Vector2(cos(a), sin(a)) * float(row[5]))
				st.add_vertex(q[i])


static func shroom(kind: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 700 + kind
	match kind:
		0:      # Riesenschirm mit jungen Pilzen am Fuß
			_mushroom(st, rng, Vector3(0, -0.1, 0), Vector3(0.35, 0, 0.15), 4.3, 0.22, 1.75, 0.95, 52)
			for i in 4:
				var a := i * 1.7
				_mushroom(st, rng, Vector3(cos(a) * 0.55, -0.05, sin(a) * 0.55), Vector3(cos(a), 0, sin(a)) * 0.18, rng.randf_range(0.5, 1.2), 0.06, rng.randf_range(0.2, 0.38), 1.4, 22, false)
		1:      # Gruppe schlanker Glockenpilze
			for i in 6:
				var a := i * 2.4
				var k := sqrt(i / 6.0)
				_mushroom(st, rng, Vector3(cos(a) * k * 0.5, -0.05, sin(a) * k * 0.5), Vector3(cos(a), 0, sin(a)) * k * 0.7, lerpf(3.2, 1.2, k) * rng.randf_range(0.85, 1.1), 0.085, rng.randf_range(0.42, 0.68), 1.9, 30)
		_:      # Etagenpilz: Teller übereinander
			_mushroom(st, rng, Vector3(0, -0.1, 0), Vector3(-0.2, 0, 0.1), 3.4, 0.20, 1.0, 0.8, 40)
			_mushroom(st, rng, Vector3(-0.05, 0.9, 0.02), Vector3(-0.1, 0, 0.05), 1.55, 0.15, 1.25, 0.6, 42)
			_mushroom(st, rng, Vector3(-0.02, 0.4, 0.0), Vector3(0, 0, 0), 0.95, 0.15, 1.45, 0.5, 44)
	st.index()
	st.generate_normals()
	st.generate_tangents()
	var mesh := st.commit()
	mesh.surface_set_material(0, [
		shroom_mat(Vector3(0.115, 0.205, 0.200), Vector3(0.155, 0.075, 0.120), Vector3(0.05, 0.95, 0.75), 1.0, 120.0, 0.9),
		shroom_mat(Vector3(0.300, 0.085, 0.120), Vector3(0.140, 0.060, 0.130), Vector3(0.95, 0.25, 0.75), 0.4, 64.0, 1.6),
		shroom_mat(Vector3(0.360, 0.205, 0.085), Vector3(0.190, 0.090, 0.055), Vector3(0.95, 0.60, 0.15), 0.7, 110.0, 1.1)][clampi(kind, 0, 2)])
	return preload("res://scripts/view3d/nature.gd").with_lods(mesh)


## Büschel kleiner Leuchtpilze (Höhlenboden und Pilzwald)
static func shroom_small() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 7:
		var a := i * 2.4
		var k := sqrt(i / 7.0)
		var h := lerpf(0.36, 0.09, k) * rng.randf_range(0.8, 1.15)
		_mushroom(st, rng, Vector3(cos(a) * k * 0.21, -0.02, sin(a) * k * 0.21), Vector3(cos(a), 0, sin(a)) * k * 0.07, h, h * 0.055, h * rng.randf_range(0.26, 0.42), rng.randf_range(1.0, 1.8), 14, false)
	st.index()
	st.generate_normals()
	st.generate_tangents()
	var mesh := st.commit()
	var m := shroom_mat(Vector3(0.10, 0.23, 0.215), Vector3(0.09, 0.12, 0.17), Vector3(0.05, 0.95, 0.72), 0.6, 34.0, 5.0)
	mats.erase(m)                # Leuchten regelt view3d selbst: auch tagsüber in der Höhle
	m.set_shader_parameter("night", 0.45)
	mesh.surface_set_material(0, m)
	return preload("res://scripts/view3d/nature.gd").with_lods(mesh)


## Reihenfolge = Deko-Nummern der Welt
const ZAHL := 17


## Kristall, Basalt oder Riesenpilz nach Nummer (einzeln, damit der Ladebildschirm zwischendurch atmen kann)
static func eins(i: int) -> Mesh:
	match i:
		10: return ice(false)
		11: return ice(true)
		13: return basalt()
	return shroom(i - 14)

extends RefCounted
## Jetpack auf dem Rücken der Spielfigur, drei Stufen. Modellraum der Figur: Blick +Z, oben +Y, Maße in Metern.

const M := preload("res://scripts/view3d/mat.gd")
const G := preload("res://scripts/view3d/meshgen.gd")
const P4 := preload("res://scripts/view3d/pack4.gd")

const FARBE := [Color(1.0, 0.50, 0.14), Color(1.0, 0.42, 0.20), Color(0.35, 0.72, 1.0)]      # Strahl je Stufe


## Kegelförmiger Strahl entlang +X, UV.y = 0 an der Düse
static func _strahl() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 14
	var s := 18
	for i in n + 1:
		var t := float(i) / n
		var r := (1.0 + 0.45 * sin(minf(t * 3.4, 1.0) * PI)) * pow(1.0 - t, 0.75)
		for j in s + 1:
			var a := j * TAU / s
			st.set_normal(Vector3(0.12, cos(a), sin(a)).normalized())
			st.set_uv(Vector2(float(j) / s, t))
			st.add_vertex(Vector3(t, cos(a) * r, sin(a) * r))
	for i in n:
		for j in s:
			var a := i * (s + 1) + j
			for k in [a, a + 1, a + s + 1, a + 1, a + s + 2, a + s + 1]:
				st.add_index(k)
	return st.commit()


## Umriss eines Tanks: unten flach gerundet, oben eine Halbkugelkappe
static func _tank(r: float, h: float) -> Array:
	var p := [[0.0, 0.0]]
	for i in 7:
		var a := i / 6.0 * PI * 0.5
		p.append([r * (0.55 + 0.45 * sin(a)), h * 0.13 * (1.0 - cos(a))])
	for i in 11:
		var a := i / 10.0 * PI * 0.5
		p.append([r * cos(a), h - r * 0.95 + r * 0.95 * sin(a)])
	return p


## Triebwerk: Tank mit gewölbter Kappe, Spannbändern und Düse. x, z = Lage, y0..y1 = Tank, r = Halbmesser
static func _pod(n: Node3D, out: Array, x: float, z: float, y0: float, y1: float, r: float, lack: Material, band: Material, tier: int) -> void:
	var h := y1 - y0
	M.add(n, G.cached("jp_tank_%.3f_%.3f" % [r, h], func(): return G.turned(_tank(r, h), 32)), lack, Vector3(x, y0, z))
	for v in [0.20, 0.74]:
		M.ring(n, r + 0.002, 0.007, band, Vector3(x, y0 + h * v, z))
	M.rbox(n, Vector3(0.022, h * 0.44, 0.012), P4.black(), Vector3(x, y0 + h * 0.47, z - r + 0.001), 0.004)
	P4.off(M.rbox(n, Vector3(0.010, h * 0.38, 0.010), M.emissive(FARBE[tier - 1].lightened(0.15), 2.0), Vector3(x, y0 + h * 0.47, z - r - 0.004), 0.003))
	# Kappe mit Ventil
	P4.cy(n, r * 0.30, r * 0.38, 0.022, P4.dk(), Vector3(x, y1 + 0.004, z))
	P4.cy(n, r * 0.16, r * 0.16, 0.030, P4.steel(), Vector3(x, y1 + 0.022, z))
	# Düse: Hals und Glocke
	P4.cy(n, r * 0.62, r * 0.50, 0.035, P4.dk(), Vector3(x, y0 - 0.014, z))
	M.add(n, G.cached("jp_duese_%.3f" % r, func(): return G.turned([[r * 0.88, -r * 1.15], [r * 0.92, -r * 1.15], [r * 0.83, -r * 0.86], [r * 0.74, -r * 0.55], [r * 0.65, -r * 0.25], [r * 0.58, -0.006], [r * 0.50, 0.0], [0.0, 0.0]], 32)), P4.steel(), Vector3(x, y0 - 0.028, z))
	M.add(n, G.cached("jp_innen_%.3f" % r, func(): return G.turned([[0.0, -0.012], [r * 0.40, -0.012], [r * 0.62, -r * 0.30], [r * 0.72, -r * 0.60], [r * 0.81, -r * 0.88], [r * 0.89, -r * 1.15]], 32)), M.chrome(Color(0.16, 0.13, 0.12), 0.5), Vector3(x, y0 - 0.028, z))
	P4.off(P4.cy(n, r * 0.44, r * 0.44, 0.006, M.emissive(FARBE[tier - 1], 1.2), Vector3(x, y0 - 0.052, z)))
	out.append([Vector3(x, y0 - 0.028 - r * 1.0, z), r])


## Gurt vom Triebwerk über die Schulter nach vorn
static func _gurte(n: Node3D) -> void:
	var g := M.rubber(Color(0.075, 0.075, 0.08))
	for s in [-1.0, 1.0]:
		M.tube(n, [Vector3(s * 0.115, 1.42, -0.225), Vector3(s * 0.125, 1.545, -0.13), Vector3(s * 0.130, 1.56, -0.02), Vector3(s * 0.125, 1.47, 0.115), Vector3(s * 0.115, 1.30, 0.165)], 0.012, g, 0.05)


static func build(tier: int) -> Dictionary:
	var n := Node3D.new()
	var out := []
	var dunkel := P4.dk()
	_gurte(n)
	match tier:
		1:
			# schlichter Rahmen, zwei schlanke Flaschen
			var gelb := P4.yel()
			P4.sl(n, 0.40, 0.15, 0.055, dunkel, Vector3(0, 1.30, -0.262), 0.03, 0.014)
			P4.sl(n, 0.17, 0.20, 0.065, gelb, Vector3(0, 1.31, -0.285), 0.03, 0.018)
			M.rbox(n, Vector3(0.10, 0.075, 0.012), P4.black(), Vector3(0, 1.335, -0.319), 0.01)
			P4.off(M.rbox(n, Vector3(0.075, 0.012, 0.008), M.emissive(FARBE[0], 1.8), Vector3(0, 1.335, -0.326), 0.003))
			for s in [-1.0, 1.0]:
				_pod(n, out, s * 0.205, -0.235, 1.135, 1.465, 0.062, gelb, dunkel, 1)
				M.tube(n, [Vector3(s * 0.205, 1.49, -0.235), Vector3(s * 0.16, 1.52, -0.26), Vector3(s * 0.07, 1.46, -0.285), Vector3(s * 0.05, 1.40, -0.29)], 0.010, P4.hose(), 0.03)
		2:
			var weiss := P4.light_hull()
			var rot := M.paint(Color(0.80, 0.09, 0.06), 0.36)
			P4.sl(n, 0.44, 0.17, 0.065, dunkel, Vector3(0, 1.30, -0.268), 0.03, 0.016)
			P4.sl(n, 0.19, 0.30, 0.085, weiss, Vector3(0, 1.31, -0.292), 0.04, 0.024)
			P4.sl(n, 0.145, 0.07, 0.02, rot, Vector3(0, 1.41, -0.336), 0.02, 0.008)
			for k in 4:
				M.rbox(n, Vector3(0.12, 0.012, 0.014), P4.black(), Vector3(0, 1.225 + k * 0.030, -0.336), 0.004)
			for s in [-1.0, 1.0]:
				_pod(n, out, s * 0.225, -0.245, 1.075, 1.515, 0.080, weiss, rot, 2)
				# Leitfinne außen und Schlauch zum Kern
				M.rbox(n, Vector3(0.012, 0.22, 0.10), rot, Vector3(s * 0.312, 1.21, -0.262), 0.005, Vector3(0.22, 0, 0))
				M.tube(n, [Vector3(s * 0.225, 1.545, -0.245), Vector3(s * 0.17, 1.575, -0.275), Vector3(s * 0.08, 1.52, -0.30), Vector3(s * 0.06, 1.45, -0.315)], 0.012, P4.hose(), 0.03)
		_:
			var hell := P4.light_hull()
			var blau := M.paint(Color(0.05, 0.12, 0.26), 0.30)
			var licht := M.emissive(FARBE[2], 2.4)
			P4.sl(n, 0.46, 0.18, 0.07, dunkel, Vector3(0, 1.30, -0.270), 0.03, 0.016)
			P4.sl(n, 0.20, 0.36, 0.095, blau, Vector3(0, 1.31, -0.298), 0.05, 0.030)
			P4.off(M.ring(n, 0.052, 0.008, licht, Vector3(0, 1.36, -0.348), P4.X90))
			P4.off(P4.cy(n, 0.030, 0.030, 0.012, licht, Vector3(0, 1.36, -0.346), P4.X90))
			P4.off(M.rbox(n, Vector3(0.012, 0.10, 0.010), licht, Vector3(0, 1.20, -0.346), 0.003))
			for s in [-1.0, 1.0]:
				_pod(n, out, s * 0.215, -0.250, 1.075, 1.535, 0.080, hell, blau, 3)
				# Flügelstummel mit kleiner Zusatzdüse
				M.rbox(n, Vector3(0.17, 0.10, 0.030), blau, Vector3(s * 0.335, 1.33, -0.255), 0.012, Vector3(0, 0, s * -0.18))
				_pod(n, out, s * 0.405, -0.255, 1.215, 1.435, 0.046, hell, blau, 3)
				P4.off(M.tube(n, [Vector3(s * 0.30, 1.375, -0.273), Vector3(s * 0.38, 1.360, -0.273)], 0.005, licht))
				M.tube(n, [Vector3(s * 0.215, 1.565, -0.250), Vector3(s * 0.165, 1.595, -0.285), Vector3(s * 0.08, 1.55, -0.310), Vector3(s * 0.065, 1.48, -0.325)], 0.012, P4.hose(), 0.03)
	var strahlen := []
	var mesh: Mesh = G.cached("jp_strahl", _strahl)
	for i in out.size():
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		var m := ShaderMaterial.new()
		m.shader = preload("res://scripts/intro/plume.gdshader")
		var c: Color = FARBE[clampi(tier, 1, 3) - 1]
		m.set_shader_parameter("tone", Vector3(c.r, c.g, c.b) * 1.5)
		m.set_shader_parameter("seed", i * 1.7)
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = out[i][0]
		mi.rotation.z = -PI * 0.5
		var r: float = float(out[i][1]) * 0.86
		mi.scale = Vector3(1.0, r, r)
		mi.visible = false
		n.add_child(mi)
		strahlen.append([mi, m, r / 0.08])
	var l := OmniLight3D.new()
	l.light_color = FARBE[clampi(tier, 1, 3) - 1]
	l.omni_range = 3.2
	l.light_energy = 0.0
	l.position = Vector3(0, 0.75, -0.30)
	n.add_child(l)
	return {"root": n, "strahlen": strahlen, "licht": l, "stufe": tier}


## Schub 0..1 zeigen
static func update(j: Dictionary, schub: float) -> void:
	var t := Time.get_ticks_msec() * 0.001
	for i in j["strahlen"].size():
		var e: Array = j["strahlen"][i]
		var mi: MeshInstance3D = e[0]
		mi.visible = schub > 0.03
		if mi.visible:
			var fl := 0.92 + 0.08 * sin(t * 53.0 + i * 2.1) + 0.05 * sin(t * 31.0 + i)
			mi.scale.x = (0.34 + 0.14 * int(j["stufe"])) * float(e[2]) * fl * (0.35 + 0.65 * schub)
			(e[1] as ShaderMaterial).set_shader_parameter("power", schub)
	(j["licht"] as OmniLight3D).light_energy = schub * (0.55 + 0.1 * sin(t * 41.0))
	(j["licht"] as OmniLight3D).visible = schub > 0.03

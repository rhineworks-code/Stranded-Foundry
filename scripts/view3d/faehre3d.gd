extends RefCounted
## Fähre von der Erde (Modus „Neue Heimat“): kurzer, kräftiger Senkrechtstarter mit vier schwenkbaren Triebwerken und
## Heckrampe. 1 Einheit = 1 Kachel, Nase nach +X, Boden bei y = 0, Rampe nach −X.

const M := preload("res://scripts/view3d/mat.gd")
const G := preload("res://scripts/view3d/meshgen.gd")
const SF := preload("res://scripts/view3d/scifi.gd")
const F := preload("res://scripts/view3d/f2100.gd")
const P4 := preload("res://scripts/view3d/pack4.gd")
const SCHIFF := preload("res://scripts/view3d/schiff3d.gd")
const Z90 := P4.Z90
const X90 := P4.X90

## Rumpf: x, Mitte y, halbe Höhe, halbe Breite, Kantigkeit
const SPANT := [[-1.70, 1.44, 0.92, 1.10, 5.0], [0.60, 1.44, 0.92, 1.10, 5.0], [1.45, 1.40, 0.86, 1.04, 4.4], [2.10, 1.29, 0.72, 0.88, 3.6], [2.65, 1.15, 0.52, 0.64, 3.0], [3.00, 1.03, 0.31, 0.40, 2.6], [3.17, 0.99, 0.15, 0.20, 2.2], [3.23, 0.975, 0.03, 0.04, 2.0]]
const RAMPE := Vector3(-2.38, 0.56, 0)     # Scharnier
const RAMPE_LANG := 1.24
const INNEN := Vector3(-1.84, 0.60, 0)     # hier treten die Leute aus der Schleuse
const GONDELN := [Vector3(1.35, 1.78, 1.46), Vector3(1.35, 1.78, -1.46), Vector3(-1.35, 1.86, 1.52), Vector3(-1.35, 1.86, -1.52)]


static func _spant(x: float) -> Array:
	var i := 0
	while i < SPANT.size() - 2 and x > SPANT[i + 1][0]:
		i += 1
	var a: Array = SPANT[i]
	var b: Array = SPANT[i + 1]
	var t: float = clampf((x - a[0]) / (b[0] - a[0]), 0.0, 1.0)
	var v: Array = SPANT[maxi(i - 1, 0)]
	var n: Array = SPANT[mini(i + 2, SPANT.size() - 1)]
	var out := [x]
	for k in range(1, 5):
		var ma: float = 0.5 * (b[k] - v[k]) if i > 0 else 0.0
		var mb: float = 0.5 * (n[k] - a[k]) if i < SPANT.size() - 2 else (b[k] - a[k]) * 1.6
		out.append((2.0 * t * t * t - 3.0 * t * t + 1.0) * a[k] + (t * t * t - 2.0 * t * t + t) * ma + (-2.0 * t * t * t + 3.0 * t * t) * b[k] + (t * t * t - t * t) * mb)
	return out


## Punkt auf der Außenhaut; w = 0 rechts (+Z), PI/2 oben
static func _haut_punkt(x: float, w: float, ab := 0.0) -> Vector3:
	var s := _spant(x)
	var e: float = 2.0 / maxf(s[4], 1.5)
	var c := cos(w)
	var n := sin(w)
	var z: float = signf(c) * pow(absf(c), e) * (s[3] + ab)
	var y: float = signf(n) * pow(absf(n), e) * (s[2] + ab)
	return Vector3(x, s[1] + y, z)


## Stück Haut zwischen x0 … x1 und den Winkeln w0 … w1, um ab nach außen versetzt
static func haut(x0: float, x1: float, w0: float, w1: float, ab := 0.0, nx := 40, nw := 96, schraeg := 0.0) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in nx + 1:
		for j in nw + 1:
			var fw := float(j) / nw
			var x := lerpf(x0, x1, float(i) / nx) + schraeg * (absf(fw - 0.5) * 2.0)
			var w := lerpf(w0, w1, fw)
			var p := _haut_punkt(x, w, ab)
			var du := _haut_punkt(x + 0.01, w, ab) - _haut_punkt(x - 0.01, w, ab)
			var dw := _haut_punkt(x, w + 0.01, ab) - _haut_punkt(x, w - 0.01, ab)
			var nn := dw.cross(du)
			st.set_normal(-nn.normalized() if nn.length() > 1e-9 else Vector3.RIGHT)
			st.set_uv(Vector2(x, w))
			st.add_vertex(p)
	for i in nx:
		for j in nw:
			var a := i * (nw + 1) + j
			for k in [a, a + 1, a + nw + 1, a + 1, a + nw + 2, a + nw + 1]:
				st.add_index(k)
	st.generate_tangents()
	return st.commit()


static func _farbe(art: String) -> Color:
	return {"blau": Color(0.06, 0.28, 0.66), "gruen": Color(0.04, 0.36, 0.30)}.get(art, Color(0.06, 0.28, 0.66))


## gross: die Großraumfähre, mit zweitem Deck, sechs Triebwerken und Frachtgondeln unter dem Bauch
static func bauen(name := "PIONIER", farbe := "blau", gross := false) -> Dictionary:
	var r := Node3D.new()
	var p := {"root": r}
	var rumpf := Node3D.new()
	r.add_child(rumpf)
	p["rumpf"] = rumpf
	var wei := SF.hull(Color(0.87, 0.88, 0.89))
	var gr := P4.hull()
	var dk := P4.dk()
	var ton := M.paint(_farbe(farbe), 0.36)
	M.add(rumpf, G.cached("fa_rumpf", func(): return haut(-1.70, 3.225, 0.0, TAU, 0.0, 64)), wei)
	# Bauch dunkel, blaues Band, Fugen
	M.add(rumpf, G.cached("fa_bauch", func(): return haut(-1.69, 3.0, PI + 0.42, TAU - 0.42, 0.012, 40, 40)), dk)
	for s in [0, 1]:
		var w0 := -0.36 if s == 0 else PI + 0.20
		M.add(rumpf, G.cached("fa_band%d" % s, func(): return haut(-1.69, 2.92, w0, w0 + 0.16, 0.010, 40, 6)), ton, Vector3.ZERO, Vector3.ZERO, false)
	for x in [-0.86, 0.10, 1.06]:
		M.add(rumpf, G.cached("fa_fuge%.2f" % x, func(): return haut(x - 0.012, x + 0.012, -0.42, PI + 0.42, 0.006, 1, 64)), P4.black(), Vector3.ZERO, Vector3.ZERO, false)
	# Kanzel: dunkles Glas über die ganze Nase, mit Streben
	var glas := StandardMaterial3D.new()
	glas.albedo_color = Color(0.015, 0.022, 0.032)
	glas.metallic = 0.75
	glas.roughness = 0.06
	glas.clearcoat_enabled = true
	glas.clearcoat = 1.0
	glas.clearcoat_roughness = 0.03
	M.add(rumpf, G.cached("fa_glas", func(): return haut(1.70, 2.62, 0.40, PI - 0.40, 0.010, 24, 40, -0.16)), glas)
	M.add(rumpf, G.cached("fa_glasrand", func(): return haut(1.62, 2.70, 0.33, PI - 0.33, 0.004, 24, 40, -0.16)), dk)
	for w in [0.98, PI * 0.5, PI - 0.98]:
		M.add(rumpf, G.cached("fa_strebe%.2f" % w, func(): return haut(1.66, 2.64, w - 0.022, w + 0.022, 0.020, 24, 2)), dk)
	# Seitenfenster
	var licht := M.emissive_unique(Color(1.0, 0.80, 0.52), 1.4)
	p["fenster"] = licht
	for s in [0, 1]:
		for x in [-1.28, -0.38, 0.58]:
			var w0 := 0.17 if s == 0 else PI - 0.44
			M.add(rumpf, G.cached("fa_fr%d%.2f" % [s, x], func(): return haut(x - 0.22, x + 0.22, w0 - 0.05, w0 + 0.32, 0.008, 6, 10)), dk, Vector3.ZERO, Vector3.ZERO, false)
			M.add(rumpf, G.cached("fa_fe%d%.2f" % [s, x], func(): return haut(x - 0.17, x + 0.17, w0, w0 + 0.27, 0.014, 6, 10)), licht, Vector3.ZERO, Vector3.ZERO, false)
	# Heck: Rahmen um die Schleuse
	for s in [-1, 1]:
		P4.sl(rumpf, 0.76, 1.72, 0.22, wei, Vector3(-2.02, 1.42, s * 0.97), 0.07, 0.05)
		P4.sl(rumpf, 0.70, 0.12, 0.24, ton, Vector3(-2.02, 1.14, s * 0.975), 0.05, 0.02)
		P4.off(M.rbox(rumpf, Vector3(0.03, 1.10, 0.05), M.emissive(Color(0.95, 0.97, 1.0), 2.2), Vector3(-2.36, 1.20, s * 0.84), 0.01))
	P4.sl(rumpf, 0.86, 0.26, 2.14, wei, Vector3(-2.02, 2.24, 0), 0.10, 0.06)
	P4.sl(rumpf, 0.80, 0.14, 2.06, dk, Vector3(-2.02, 0.50, 0), 0.08, 0.03)
	M.rbox(rumpf, Vector3(0.05, 1.64, 1.80), dk, Vector3(-1.70, 1.38, 0), 0.01)
	var inn := M.emissive_unique(Color(0.80, 0.88, 1.0), 0.55)
	p["innen"] = inn
	P4.off(P4.sl(rumpf, 0.03, 1.36, 0.92, inn, Vector3(-1.735, 1.26, 0), 0.10, 0.01))
	P4.sl(rumpf, 0.02, 1.38, 0.035, dk, Vector3(-1.752, 1.26, 0), 0.008, 0.004)
	M.rbox(rumpf, Vector3(0.62, 0.02, 1.60), SF.hazard(), Vector3(-2.02, 0.575, 0), 0.004)
	# Rampe
	var ra := Node3D.new()
	ra.position = RAMPE
	rumpf.add_child(ra)
	P4.sl(ra, RAMPE_LANG, 0.07, 1.62, gr, Vector3(-RAMPE_LANG * 0.5, -0.02, 0), 0.05, 0.02)
	for i in 6:
		M.rbox(ra, Vector3(0.03, 0.02, 1.30), dk, Vector3(-0.16 - i * 0.19, 0.022, 0), 0.004)
	for s in [-1, 1]:
		M.rbox(ra, Vector3(RAMPE_LANG - 0.06, 0.02, 0.10), P4.yel(), Vector3(-RAMPE_LANG * 0.5, 0.02, s * 0.72), 0.004)
	p["rampe"] = ra
	var kl := Node3D.new()                        # obere Klappe
	kl.position = Vector3(-2.40, 2.12, 0)
	rumpf.add_child(kl)
	P4.sl(kl, 0.05, 0.46, 1.70, wei, Vector3(0, -0.22, 0), 0.03, 0.02)
	P4.sl(kl, 0.056, 0.08, 1.66, ton, Vector3(-0.002, -0.32, 0), 0.02, 0.01)
	p["klappe"] = kl
	# Leitwerk
	for s in [-1, 1]:
		var fl := Node3D.new()
		fl.position = Vector3(-1.95, 2.28, s * 0.80)
		fl.rotation.x = s * 0.34
		rumpf.add_child(fl)
		M.add(fl, G.cached("fa_flosse", func(): return G.loft([[Vector3(0, 0, 0), Vector3(0.48, 0, 0), Vector3(0, 0, 0.055), 2.4], [Vector3(-0.16, 0.42, 0), Vector3(0.36, 0, 0), Vector3(0, 0, 0.042), 2.4], [Vector3(-0.32, 0.86, 0), Vector3(0.22, 0, 0), Vector3(0, 0, 0.028), 2.4]], 28)), wei)
		M.add(fl, G.cached("fa_flosse2", func(): return G.loft([[Vector3(-0.215, 0.58, 0), Vector3(0.32, 0, 0), Vector3(0, 0, 0.044), 2.4], [Vector3(-0.30, 0.80, 0), Vector3(0.250, 0, 0), Vector3(0, 0, 0.036), 2.4]], 28)), ton)
	if gross:
		_oberdeck(rumpf, wei, ton, licht)
	# Dachaufbau
	if not gross:
		P4.sl(rumpf, 1.70, 0.16, 0.86, gr, Vector3(-0.30, 2.38, 0), 0.10, 0.05)
		P4.vent(rumpf, Vector3(0.56, 2.40, 0), 0.0, 0.50, 0.09, 6)
		SF.fan(rumpf, Vector3(-0.72, 2.47, 0), 0.24)
		SF.fan(rumpf, Vector3(-0.12, 2.47, 0), 0.24)
	M.taper(rumpf, [Vector3(0.80, 2.30, 0.34), Vector3(0.70, 2.92, 0.34)], 0.014, [1.8, 0.6], P4.steel())
	# Triebwerke
	var strahlen := []
	var gond := []
	var orte: Array = GONDELN + ([Vector3(0.0, 1.82, 1.50), Vector3(0.0, 1.82, -1.50)] if gross else [])
	for i in orte.size():
		var c: Vector3 = orte[i]
		var s := signf(c.z)
		M.add(rumpf, G.cached("fa_arm%d" % i, func(): return G.loft([[Vector3(c.x, c.y - 0.06, s * 0.92), Vector3(0.34, 0, 0), Vector3(0, 0.13, 0), 3.0], [Vector3(c.x, c.y, s * (absf(c.z) - 0.10)), Vector3(0.20, 0, 0), Vector3(0, 0.09, 0), 3.0]], 24)), gr)
		var g := Node3D.new()
		g.position = c
		rumpf.add_child(g)
		M.turned(g, "fa_gondel", [[0.0, -0.20], [0.27, -0.20], [0.305, -0.14], [0.325, 0.06], [0.33, 0.30], [0.315, 0.48], [0.29, 0.555], [0.27, 0.56], [0.25, 0.52], [0.235, 0.34], [0.0, 0.30]], wei)
		M.turned(g, "fa_duese", [[0.0, -0.34], [0.17, -0.34], [0.185, -0.58], [0.20, -0.60], [0.215, -0.58], [0.262, -0.34], [0.268, -0.22], [0.0, -0.20]], dk)
		for k in 3:
			M.ring(g, 0.262 - k * 0.020, 0.010, P4.steel(), Vector3(0, -0.30 - k * 0.09, 0))
		M.turned(g, "fa_gband", [[0.329, 0.14], [0.334, 0.15], [0.337, 0.27], [0.333, 0.28]], ton)
		M.ring(g, 0.284, 0.020, dk, Vector3(0, 0.556, 0))
		P4.sl(g, 0.16, 0.44, 0.05, P4.hull(), Vector3(0, 0.12, s * 0.325), 0.03, 0.015)
		P4.cy(g, 0.07, 0.10, 0.16, dk, Vector3(0, 0.34, 0))
		for k in 7:
			M.rbox(g, Vector3(0.20, 0.02, 0.05), P4.steel(), Vector3(cos(k * TAU / 7.0) * 0.15, 0.33, sin(k * TAU / 7.0) * 0.15), 0.006, Vector3(0.5, -k * TAU / 7.0, 0))
		var heiss := M.emissive_unique(Color(0.55, 0.75, 1.0), 0.0)
		P4.off(P4.cy(g, 0.165, 0.165, 0.02, heiss, Vector3(0, -0.36, 0)))
		var mi := MeshInstance3D.new()
		mi.mesh = SCHIFF._netz()
		var m := ShaderMaterial.new()
		m.shader = preload("res://scripts/intro/plume.gdshader")
		m.set_shader_parameter("tone", Vector3(0.45, 0.68, 1.0) * 1.6)
		m.set_shader_parameter("seed", i * 1.7)
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(0, -0.46, 0)
		mi.rotation.z = -PI * 0.5
		mi.visible = false
		g.add_child(mi)
		strahlen.append([mi, m, heiss])
		gond.append(g)
	p["strahlen"] = strahlen
	p["gondeln"] = gond
	# Fahrwerk
	var be := []
	for x in [-1.35, 1.35]:
		for s in [-1, 1]:
			var b := Node3D.new()
			b.position = Vector3(x, 0, s * 0.78)
			rumpf.add_child(b)
			P4.cy(b, 0.055, 0.055, 0.50, P4.steel(), Vector3(0, 0.34, 0))
			P4.cy(b, 0.085, 0.095, 0.26, dk, Vector3(0, 0.54, 0))
			P4.cy(b, 0.15, 0.20, 0.07, dk, Vector3(0, 0.055, 0))
			P4.cy(b, 0.20, 0.20, 0.03, P4.hose(), Vector3(0, 0.015, 0))
			be.append(b)
	p["beine"] = be
	# Lichter
	var gl := M.emissive_unique(Color(0.95, 0.97, 1.0), 0.0)
	p["schein_mat"] = gl
	for s in [-1, 1]:
		P4.off(P4.cy(rumpf, 0.075, 0.075, 0.04, gl, Vector3(2.62, 0.76, s * 0.26), Vector3(0, 0, -0.9)))
		P4.off(M.sphere(rumpf, 0.045, M.emissive(Color(0.15, 1.0, 0.35) if s > 0 else Color(1.0, 0.12, 0.10), 3.0), Vector3(1.35, 1.78, s * 1.84)))
	var sp := SpotLight3D.new()
	sp.position = Vector3(2.5, 0.8, 0)
	sp.rotation = Vector3(-0.75, -PI * 0.5, 0)
	sp.spot_range = 22.0
	sp.spot_angle = 34.0
	sp.light_color = Color(0.95, 0.97, 1.0)
	sp.light_energy = 0.0
	sp.shadow_enabled = false
	rumpf.add_child(sp)
	p["schein"] = sp
	p["licht"] = M.light(rumpf, Vector3(0, 0.2, 0), Color(0.62, 0.78, 1.0), 9.0)
	p["licht"].light_energy = 0.0
	p["heck"] = M.light(rumpf, Vector3(-2.6, 1.6, 0), Color(0.92, 0.95, 1.0), 4.0)
	p["heck"].light_energy = 0.0
	# Name an den Seiten
	for s in [-1, 1]:
		var lb := Label3D.new()
		lb.text = name
		lb.font_size = 96
		lb.outline_size = 0
		lb.pixel_size = 0.0040
		lb.modulate = _farbe(farbe)
		lb.shaded = true
		lb.double_sided = false
		lb.position = Vector3(-0.36, 1.24, s * 1.112)
		lb.rotation = Vector3(0, 0.0 if s > 0 else PI, 0)
		if gross:                                 # an den Flanken sitzen Triebwerke: Name vorn unter der Kanzel
			lb.pixel_size = 0.0023
			lb.position = Vector3(2.08, 1.10, s * 0.885)
			lb.rotation.y = 0.30 if s > 0 else PI - 0.30
		rumpf.add_child(lb)
	return p


static func _oberdeck(r: Node3D, wei: Material, ton: Material, licht: Material) -> void:
	# zweites Deck: flacher Rücken mit Fensterreihe
	M.add(r, G.cached("fa_deck2", func(): return G.loft([[Vector3(-1.95, 2.42, 0), Vector3(0, 0.30, 0), Vector3(0, 0, 0.70), 3.6], [Vector3(-1.70, 2.46, 0), Vector3(0, 0.42, 0), Vector3(0, 0, 0.84), 4.0],
		[Vector3(0.60, 2.44, 0), Vector3(0, 0.42, 0), Vector3(0, 0, 0.84), 4.0], [Vector3(1.35, 2.28, 0), Vector3(0, 0.28, 0), Vector3(0, 0, 0.66), 3.0], [Vector3(1.72, 2.10, 0), Vector3(0, 0.10, 0), Vector3(0, 0, 0.42), 2.6]], 40)), wei)
	for s in [-1, 1]:
		for i in 6:
			var x := -1.52 + i * 0.41
			M.rbox(r, Vector3(0.32, 0.26, 0.03), P4.dk(), Vector3(x, 2.54, s * 0.826), 0.012)
			P4.off(M.rbox(r, Vector3(0.25, 0.19, 0.03), licht, Vector3(x, 2.54, s * 0.836), 0.012))
		P4.sl(r, 2.50, 0.05, 0.03, ton, Vector3(-0.50, 2.74, s * 0.80), 0.01, 0.006)
	P4.sl(r, 1.30, 0.07, 0.70, P4.hull(), Vector3(-0.70, 2.90, 0), 0.08, 0.02)
	SF.fan(r, Vector3(-0.95, 2.94, 0), 0.20)
	SF.fan(r, Vector3(-0.42, 2.94, 0), 0.20)
	# Frachtgondeln an den Flanken
	for s in [-1, 1]:
		for x in [-0.70, 0.70]:
			M.add(r, G.cached("fa_fracht", func(): return G.loft([[Vector3(-0.50, 0, 0), Vector3(0, 0.12, 0), Vector3(0, 0, 0.10), 2.6], [Vector3(-0.38, 0, 0), Vector3(0, 0.23, 0), Vector3(0, 0, 0.19), 3.2], [Vector3(0.38, 0, 0), Vector3(0, 0.23, 0), Vector3(0, 0, 0.19), 3.2], [Vector3(0.50, 0, 0), Vector3(0, 0.12, 0), Vector3(0, 0, 0.10), 2.6]], 24)), P4.hull(), Vector3(x, 0.86, s * 1.18))
			P4.sl(r, 0.10, 0.48, 0.40, ton, Vector3(x, 0.86, s * 1.18), 0.03, 0.01)


## schub 0 … 1, schwenk 0 = Strahl nach unten, 1 = nach hinten; bein 0 = draußen, 1 = eingezogen; rampe 0 = zu, 1 = unten
static func stellen(p: Dictionary, schub: float, schwenk: float, bein: float, rampe: float, boden: float, night: float) -> void:
	var t := Time.get_ticks_msec() * 0.001
	for i in p["gondeln"].size():
		var g: Node3D = p["gondeln"][i]
		g.rotation.z = -schwenk * PI * 0.5 + sin(t * 2.3 + i * 1.9) * 0.03 * schub
		var e: Array = p["strahlen"][i]
		var mi: MeshInstance3D = e[0]
		mi.visible = schub > 0.03
		if mi.visible:
			var fl := 0.92 + 0.08 * sin(t * 47.0 + i * 2.1) + 0.05 * sin(t * 29.0 + i)
			var l := 2.4 * fl * (0.35 + 0.65 * schub)
			if schwenk < 0.4:
				l = minf(l, maxf(0.4, boden + 1.35))
			mi.scale = Vector3(l, 0.175, 0.175)
			(e[1] as ShaderMaterial).set_shader_parameter("power", schub)
		(e[2] as StandardMaterial3D).emission_energy_multiplier = 3.0 * schub
	for b in p["beine"]:
		b.position.y = 0.46 * bein
	p["rampe"].rotation.z = lerpf(-PI * 0.5 - 0.02, asin(clampf((RAMPE.y - 0.03) / RAMPE_LANG, 0.0, 1.0)), rampe)
	p["klappe"].rotation.z = -1.75 * smoothstep(0.0, 0.6, rampe)
	p["licht"].light_energy = schub * (2.6 + 0.3 * sin(t * 41.0))
	p["heck"].light_energy = rampe * (0.5 + 1.4 * night)
	p["innen"].emission_energy_multiplier = 0.35 + 0.45 * rampe
	var an := clampf(1.0 - boden / 60.0, 0.0, 1.0) * clampf(schub * 3.0, 0.0, 1.0)
	p["schein"].light_energy = an * (1.0 + 5.0 * night)
	p["schein_mat"].emission_energy_multiplier = 1.0 + 5.0 * an


## Lage beim Anflug. k: 0 = weit weg … 1 = steht. Rückgabe: [Strecke hinter dem Platz, Höhe, Nase hoch, Schub, Schwenk, Fahrwerk]
static func anflug(k: float) -> Array:
	var f := clampf(k / 0.62, 0.0, 1.0)          # Heranfliegen
	var s := clampf((k - 0.56) / 0.44, 0.0, 1.0)  # Absinken
	var weg := 95.0 * pow(1.0 - f, 2.0)
	var h := 11.0 * (1.0 - smoothstep(0.0, 1.0, s)) + 26.0 * pow(1.0 - f, 1.6)
	var nick := 0.20 * smoothstep(0.45, 0.8, f) * (1.0 - smoothstep(0.85, 1.0, f)) - 0.05 * (1.0 - f)
	var schub := clampf(0.55 + 0.3 * f, 0.0, 0.85) * (1.0 - smoothstep(0.93, 1.0, k))
	return [weg, h, nick, schub, 1.0 - smoothstep(0.55, 0.98, f), 1.0 - smoothstep(0.10, 0.42, s)]


static func abflug(k: float) -> Array:
	var s := clampf(k / 0.42, 0.0, 1.0)
	var f := clampf((k - 0.34) / 0.66, 0.0, 1.0)
	var h := 9.0 * smoothstep(0.0, 1.0, s) * s + 46.0 * f * f
	return [110.0 * f * f * f, h, 0.05 * s + 0.30 * smoothstep(0.0, 0.5, f), clampf(k * 14.0, 0.0, 1.0), smoothstep(0.05, 0.6, f), smoothstep(0.3, 0.7, s)]

extends RefCounted
## „Neue Heimat“, zweiter Satz: Gewächshaus, Wohnhaus und Einrichtung. Vorderseite nach +X.

const M := preload("res://scripts/view3d/mat.gd")
const G := preload("res://scripts/view3d/meshgen.gd")
const SF := preload("res://scripts/view3d/scifi.gd")
const F := preload("res://scripts/view3d/f2100.gd")
const P4 := preload("res://scripts/view3d/pack4.gd")
const P8 := preload("res://scripts/view3d/pack8.gd")
const X90 := P4.X90
const Z90 := P4.Z90

const TYPES := ["greenhouse", "house", "bed", "table", "kitchen", "house_plant"]
const HOCH := {"greenhouse": 2.2, "house": 3.3, "bed": 1.0, "table": 1.0, "kitchen": 1.6, "house_plant": 1.3}
## Sorten im Gewächshaus: Laub, Frucht
const SORTEN := {
	"vegetable": [Color(0.16, 0.42, 0.10), Color(0.90, 0.26, 0.06)],
	"fiber": [Color(0.34, 0.48, 0.16), Color(0.94, 0.92, 0.84)],
	"herb": [Color(0.20, 0.44, 0.26), Color(0.52, 0.34, 0.80)],
	"timber": [Color(0.12, 0.34, 0.12), Color(0.36, 0.22, 0.12)],
}


static func build(type: String, r: Node3D, p: Dictionary) -> void:
	match type:
		"greenhouse": gewaechshaus(r, p)
		"house": wohnhaus(r, p)
		"bed": bett(r, p)
		"table": tisch(r)
		"kitchen": kueche(r)
		"house_plant": pflanze(r)
	p["status"] = M.at(r, HOCH[type])


static func putz() -> Material: return M.paint(Color(0.84, 0.82, 0.77), 0.85)
static func bretter() -> Material: return M.paint(Color(0.36, 0.21, 0.11), 0.7)
static func hell() -> Material: return M.paint(Color(0.62, 0.43, 0.25), 0.65)


static func scheibe() -> Material:
	if _glas == null:
		_glas = M.glass(Color(0.66, 0.86, 0.90), 0.16).duplicate()
		_glas.cull_mode = BaseMaterial3D.CULL_DISABLED
		_glas.roughness = 0.05
		_glas.metallic_specular = 0.8
	return _glas

static var _glas: StandardMaterial3D


## Kiste mit weichen Kanten, y = Unterkante
static func kl(r: Node3D, s: Vector3, m: Material, pos: Vector3, e := 0.015) -> MeshInstance3D:
	return M.rbox(r, s, m, pos + Vector3(0, s.y * 0.5, 0), e)


# ---------------------------------------------------------------- Gewächshaus
## Tonnendach aus Glas über drei Beeten, an der Rückseite Wassertank und Technik, vorn die Ausgabe mit Band
static func gewaechshaus(r: Node3D, p: Dictionary) -> void:
	P4.base(r, 2.94, 2.94, 0.12)
	var ra := P8.weiss()
	var rad := 1.02
	var y0 := 0.62
	# Sockelwände
	for s in [-1, 1]:
		P4.sl(r, 2.36, 0.52, 0.10, ra, Vector3(-0.06, 0.37, s * rad), 0.04, 0.02)
	for x in [-1.24, 1.12]:
		P4.sl(r, 0.10, 0.52, 2.10, ra, Vector3(x, 0.37, 0), 0.04, 0.02)
	# Bögen und Pfetten
	for i in 5:
		var x := -1.24 + i * 0.59
		var pts := []
		for k in 15:
			var a := k * PI / 14.0
			pts.append(Vector3(x, y0 + sin(a) * rad * 1.08, cos(a) * rad))
		M.tube(r, pts, 0.026 if i in [0, 4] else 0.020, ra)
	for k in [0, 3, 5, 7, 9, 11, 14]:
		var a: float = k * PI / 14.0
		M.tube(r, [Vector3(-1.24, y0 + sin(a) * rad * 1.08, cos(a) * rad), Vector3(1.12, y0 + sin(a) * rad * 1.08, cos(a) * rad)], 0.016, ra)
	# Glas: Tonne und Giebel
	P4.off(M.add(r, G.cached("p9_tonne", func(): return _tonne(-1.24, 1.12, y0, rad * 0.995)), scheibe(), Vector3.ZERO, Vector3.ZERO, false))
	for x in [-1.24, 1.12]:
		P4.off(M.add(r, G.cached("p9_giebel", func(): return _giebel(y0, rad * 0.99)), scheibe(), Vector3(x, 0, 0), Vector3.ZERO, false))
		M.tube(r, [Vector3(x, y0, -0.36), Vector3(x, y0 + sqrt(1.0 - 0.125) * rad * 1.08, -0.36)], 0.018, ra)
		M.tube(r, [Vector3(x, y0, 0.36), Vector3(x, y0 + sqrt(1.0 - 0.125) * rad * 1.08, 0.36)], 0.018, ra)
	# Beete
	var erde := M.paint(Color(0.075, 0.048, 0.030), 0.95)
	p["reihen"] = []
	for s in [-1, 0, 1]:
		P4.sl(r, 2.14, 0.20, 0.50, P4.hull(), Vector3(-0.06, 0.24, s * 0.66), 0.04, 0.02)
		M.rbox(r, Vector3(2.06, 0.03, 0.42), erde, Vector3(-0.06, 0.345, s * 0.66), 0.01)
		M.tube(r, [Vector3(-1.10, 0.39, s * 0.66), Vector3(0.98, 0.39, s * 0.66)], 0.012, P4.hose())
	for t in SORTEN:
		var n := Node3D.new()
		n.name = t
		r.add_child(n)
		var l := M.paint(SORTEN[t][0], 0.7)
		var fr := M.paint(SORTEN[t][1], 0.45 if t != "timber" else 0.85)
		_reihen(n, t, l, fr)
		n.visible = t == "vegetable"             # so sieht auch das Symbol aus
		p["reihen"].append(n)
	# Pflanzenlampen
	var la := M.emissive_unique(Color(1.0, 0.56, 0.86), 0.0)
	p["lampen"] = la
	for z in [-0.42, 0.42]:
		P4.sl(r, 1.90, 0.04, 0.10, P4.dk(), Vector3(-0.06, 1.44, z), 0.02, 0.01)
		P4.off(M.rbox(r, Vector3(1.80, 0.012, 0.06), la, Vector3(-0.06, 1.414, z), 0.004))
		for x in [-0.86, 0.74]:
			M.tube(r, [Vector3(x, 1.46, z), Vector3(x, 1.62, z)], 0.006, P4.steel())
	p["light"] = M.light(r, Vector3(0, 1.2, 0), Color(1.0, 0.62, 0.86), 4.0)
	# Steuerung neben dem Auslauf
	P4.sl(r, 0.16, 0.46, 0.34, P4.dk(), Vector3(1.30, 0.35, 1.05), 0.04, 0.02)
	SF.display(r, Vector3(1.32, 0.70, 1.05), PI * 0.5, 0.30, 0.20)
	# Wassertank und Rohre hinten
	M.turned(r, "p9_tank", [[0.0, 0.0], [0.17, 0.0], [0.19, 0.03], [0.19, 0.86], [0.15, 0.93], [0.0, 0.96]], ra, Vector3(-1.22, 0.12, -1.18))
	M.ring(r, 0.193, 0.014, P8.blau(), Vector3(-1.22, 0.70, -1.18))
	M.tube(r, [Vector3(-1.22, 1.06, -1.18), Vector3(-1.22, 1.20, -1.18), Vector3(-1.22, 1.20, -0.66), Vector3(-1.10, 0.42, -0.66)], 0.022, P4.steel(), 0.08)
	P4.sl(r, 0.30, 0.50, 0.30, P4.yel(), Vector3(-1.22, 0.38, 1.20), 0.05, 0.03)
	P4.gauge(r, Vector3(-1.06, 0.48, 1.20), 0.0, 0.05)
	# Lüfterklappe am First
	P4.sl(r, 0.62, 0.05, 0.34, ra, Vector3(-0.35, y0 + rad * 1.08 + 0.03, 0), 0.04, 0.015)


static func _tonne(x0: float, x1: float, y0: float, rad: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 29:
		var a := k * PI / 28.0
		for x in [x0, x1]:
			st.set_normal(Vector3(0, sin(a), cos(a)))
			st.set_uv(Vector2(x, a))
			st.add_vertex(Vector3(x, y0 + sin(a) * rad * 1.08, cos(a) * rad))
	for k in 28:
		for i in [0, 1, 2, 1, 3, 2]:
			st.add_index(k * 2 + i)
	return st.commit()


static func _giebel(y0: float, rad: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.RIGHT)
	st.set_uv(Vector2.ZERO)
	st.add_vertex(Vector3(0, y0, 0))
	for k in 25:
		var a := k * PI / 24.0
		st.set_normal(Vector3.RIGHT)
		st.set_uv(Vector2(cos(a), sin(a)))
		st.add_vertex(Vector3(0, y0 + sin(a) * rad * 1.08, cos(a) * rad))
	for k in 24:
		for i in [0, k + 1, k + 2]:
			st.add_index(i)
	return st.commit()


## Pflanzen einer Sorte in drei Beeten; der Knoten wird beim Wachsen in der Höhe gestreckt (Ursprung auf der Erde)
static func _reihen(n: Node3D, t: String, laub: Material, frucht: Material) -> void:
	n.position.y = 0.35
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(t)
	for s in [-1, 0, 1]:
		var zahl: int = {"vegetable": 9, "fiber": 11, "herb": 12, "timber": 7}[t]
		for i in zahl:
			var c := Vector3(lerpf(-1.02, 0.90, (i + 0.5) / zahl), 0, s * 0.66 + rng.randf_range(-0.05, 0.05))
			match t:
				"vegetable":
					# Tomatenstock: Stab, Blattbüschel, Früchte
					var h := rng.randf_range(0.52, 0.66)
					M.taper(n, [c, c + Vector3(0, h, 0)], 0.010, [1.2, 0.7], laub)
					for k in 5:
						var a := k * 2.4 + i
						var y := h * (0.28 + 0.17 * k)
						M.add(n, G.cached("p9_blatt", func(): return G.blob(Vector3(0.10, 0.045, 0.075), 6, 0.35, 1.0, 5)), laub, c + Vector3(cos(a) * 0.075, y, sin(a) * 0.075), Vector3(0, -a, 0.35))
						if k > 0:
							M.sphere(n, 0.030, frucht, c + Vector3(cos(a + 1.1) * 0.095, y - 0.05, sin(a + 1.1) * 0.095))
				"fiber":
					# Faserlein: schlanke Halme mit hellen Bäuschen
					for k in 3:
						var a := k * 2.1 + i
						var h := rng.randf_range(0.42, 0.60)
						var o := c + Vector3(cos(a), 0, sin(a)) * 0.05
						var e := o + Vector3(cos(a) * 0.05, h, sin(a) * 0.05)
						M.taper(n, [o, e], 0.007, [1.2, 0.7], laub)
						M.add(n, G.cached("p9_bausch", func(): return G.blob(Vector3(0.042, 0.046, 0.042), 6, 0.25, 1.4, 9)), frucht, e)
				"herb":
					M.add(n, G.cached("p9_busch%d" % (i % 3), func(): return G.blob(Vector3(0.11, 0.10, 0.12), 8, 0.5, 1.6, 20 + i % 3)), laub, c + Vector3(0, 0.08, 0))
					for k in 5:
						var a := k * 1.26 + i
						var o := c + Vector3(cos(a) * 0.07, 0.12, sin(a) * 0.07)
						M.taper(n, [o, o + Vector3(cos(a) * 0.03, 0.15, sin(a) * 0.03)], 0.012, [0.6, 1.4, 0.4], frucht)
				"timber":
					var h := rng.randf_range(0.78, 0.94)
					M.taper(n, [c, c + Vector3(0, h * 0.8, 0)], 0.022, [1.2, 0.6], frucht)
					for k in 3:
						M.add(n, G.cached("p9_krone", func(): return G.lathe([[0.17, 0.0, 0, 1], [0.0, 0.34, 0, 1]], 9)), laub, c + Vector3(0, h * (0.30 + 0.19 * k), 0), Vector3(0, k * 1.1, 0)).scale = Vector3.ONE * (1.0 - 0.22 * k)


# ---------------------------------------------------------------- Wohnhaus
## Zwei Geschosse: unten Holz und große Fenster, oben ein weißer Riegel mit Balkon, darauf Dachgarten und Solarfeld
static func wohnhaus(r: Node3D, p: Dictionary) -> void:
	var licht := M.emissive_unique(P8.WARM, 0.0)
	licht.albedo_color = Color(0.13, 0.18, 0.22)
	licht.metallic = 0.35
	licht.roughness = 0.08
	p["fenster"] = licht
	P4.sl(r, 3.94, 0.12, 3.94, M.concrete(), Vector3(0, 0.06, 0), 0.10, 0.03)
	var weg_ := M.paint(Color(0.50, 0.49, 0.46), 0.9)
	for i in 3:
		P4.sl(r, 0.30, 0.03, 0.62, weg_, Vector3(1.76 - i * 0.36, 0.135, 0.50), 0.03, 0.01)
	# Erdgeschoss
	kl(r, Vector3(2.60, 0.98, 2.96), bretter(), Vector3(-0.42, 0.12, 0), 0.02)
	for i in 24:                                   # Holzleisten
		var z := -1.44 + i * 0.125
		if absf(z - 0.50) > 0.30 and absf(z + 0.72) > 0.56:
			kl(r, Vector3(0.02, 0.96, 0.07), hell(), Vector3(0.885, 0.13, z), 0.004)
	for i in 21:
		var x := -1.67 + i * 0.125
		for s in [-1, 1]:
			if absf(x + 0.42) > 0.62:
				kl(r, Vector3(0.07, 0.96, 0.02), hell(), Vector3(x, 0.13, s * 1.485), 0.004)
	# Haustür mit Vordach
	kl(r, Vector3(0.04, 0.82, 0.50), P4.dk(), Vector3(0.885, 0.13, 0.50), 0.01)
	kl(r, Vector3(0.03, 0.77, 0.42), M.paint(Color(0.08, 0.30, 0.42), 0.4), Vector3(0.905, 0.14, 0.50), 0.01)
	P4.off(kl(r, Vector3(0.012, 0.50, 0.07), licht, Vector3(0.923, 0.28, 0.40), 0.004))
	P4.cy(r, 0.012, 0.012, 0.16, P4.steel(), Vector3(0.94, 0.52, 0.64))
	# große Fenster
	_fenster(r, Vector3(0.89, 0.20, -0.72), 1.04, 0.78, 0.0, licht, 3)
	for s in [-1, 1]:
		_fenster(r, Vector3(-0.42, 0.40, s * 1.49), 1.14, 0.52, -s * PI * 0.5, licht, 2)
	_fenster(r, Vector3(-1.73, 0.42, -0.70), 0.80, 0.50, PI, licht, 2)
	_fenster(r, Vector3(-1.73, 0.42, 0.70), 0.80, 0.50, PI, licht, 2)
	# Obergeschoss, kragt nach vorn aus
	P4.sl(r, 3.10, 0.14, 3.24, P4.dk(), Vector3(-0.20, 1.17, 0), 0.05, 0.02)
	kl(r, Vector3(2.46, 0.98, 3.12), putz(), Vector3(-0.46, 1.24, 0), 0.03)
	kl(r, Vector3(2.60, 0.06, 3.26), P4.dk(), Vector3(-0.44, 2.21, 0), 0.02)
	_fenster(r, Vector3(0.775, 1.32, -0.80), 0.94, 0.76, 0.0, licht, 2)
	_fenster(r, Vector3(0.775, 1.32, 0.62), 1.30, 0.76, 0.0, licht, 3)
	for s in [-1, 1]:
		_fenster(r, Vector3(-0.95, 1.46, s * 1.565), 0.62, 0.52, -s * PI * 0.5, licht, 1)
		_fenster(r, Vector3(0.15, 1.46, s * 1.565), 0.62, 0.52, -s * PI * 0.5, licht, 1)
	_fenster(r, Vector3(-1.695, 1.46, 0.0), 1.50, 0.52, PI, licht, 3)
	# Balkon
	for s in [-1, 1]:
		M.tube(r, [Vector3(0.80, 1.24, s * 1.56), Vector3(0.80, 1.62, s * 1.56), Vector3(1.30, 1.62, s * 1.56), Vector3(1.30, 1.24, s * 1.56)], 0.014, P4.steel())
	M.tube(r, [Vector3(1.30, 1.62, -1.56), Vector3(1.30, 1.62, 1.56)], 0.016, P4.steel())
	P4.off(M.add(r, G.cached("p9_gel", func(): return G.rounded_box(Vector3(0.012, 0.30, 3.04), 0.003)), scheibe(), Vector3(1.30, 1.42, 0), Vector3.ZERO, false))
	for z in [-1.0, 0.0, 1.0]:
		M.tube(r, [Vector3(1.30, 1.24, z), Vector3(1.30, 1.62, z)], 0.010, P4.steel())
	for z in [-1.30, 1.30]:
		M.tube(r, [Vector3(1.22, 0.12, z), Vector3(1.22, 1.12, z)], 0.035, P4.dk())
	P8.kasten(r, Vector3(1.16, 1.24, -1.02), 0.90, true)
	# Dach: Garten, Solar, Kamin
	for i in 2:
		P8.kasten(r, Vector3(-0.72 + i * 1.0, 2.27, 1.30), 0.90)
	for i in 3:
		var so := Node3D.new()
		so.position = Vector3(-1.20 + i * 0.72, 2.40, -0.62)
		so.rotation.x = 0.34
		r.add_child(so)
		P4.sl(so, 0.68, 0.03, 1.30, P4.dk(), Vector3.ZERO, 0.02, 0.008)
		M.rbox(so, Vector3(0.63, 0.012, 1.25), M.paint(Color(0.02, 0.05, 0.16), 0.15), Vector3(0, 0.018, 0), 0.003)
		kl(so, Vector3(0.05, 0.24, 0.05), P4.steel(), Vector3(0, -0.24, -0.45), 0.01)
	P4.sl(r, 0.44, 0.24, 0.50, P4.hull(), Vector3(-1.38, 2.38, 0.62), 0.05, 0.03)
	SF.fan(r, Vector3(-1.38, 2.51, 0.62), 0.16)
	# Garten vorn: Hecke, Bank, Briefkasten, Gehwegleuchte
	var hecke := M.rubber(Color(0.13, 0.27, 0.08))
	for i in 5:
		M.add(r, G.cached("p9_hecke%d" % (i % 3), func(): return G.blob(Vector3(0.15, 0.17, 0.19), 8, 0.35, 2.2, 60 + i % 3)), hecke, Vector3(1.72, 0.24, -1.62 + i * 0.32))
	P8.kasten(r, Vector3(1.10, 0.12, 1.62), 1.10)
	kl(r, Vector3(0.20, 0.04, 0.62), hell(), Vector3(1.16, 0.30, -0.72), 0.01)
	for z in [-0.94, -0.50]:
		kl(r, Vector3(0.16, 0.18, 0.04), P4.dk(), Vector3(1.16, 0.12, z), 0.008)
	var gl := M.emissive_unique(P8.WARM, 0.0)
	p["lampen"] = gl
	kl(r, Vector3(0.05, 0.44, 0.05), P4.dk(), Vector3(1.78, 0.12, 0.98), 0.01)
	P4.off(kl(r, Vector3(0.07, 0.10, 0.07), gl, Vector3(1.78, 0.54, 0.98), 0.02))
	p["light"] = M.light(r, Vector3(1.35, 0.95, 0.35), P8.WARM, 5.5)


## Fenster mit dunklem Rahmen; dreh 0 = Blick nach +X. pos: Mitte unten auf der Wandfläche
static func _fenster(r: Node3D, pos: Vector3, b: float, h: float, dreh: float, licht: Material, teile: int) -> void:
	var q := Node3D.new()
	q.position = pos
	q.rotation.y = dreh
	r.add_child(q)
	kl(q, Vector3(0.05, h, b), P4.dk(), Vector3(0.005, 0, 0), 0.01)
	var w := (b - 0.05) / teile
	for i in teile:
		P4.off(kl(q, Vector3(0.02, h - 0.08, w - 0.04), licht, Vector3(0.028, 0.04, -b * 0.5 + 0.025 + w * (i + 0.5)), 0.006))
	kl(q, Vector3(0.10, 0.025, b + 0.06), P4.steel(), Vector3(0.03, -0.03, 0), 0.006)


# ---------------------------------------------------------------- Einrichtung (Grundmaß 1 Kachel = 2 m)
## Bett mit Nachttisch: Kopfende hinten (−X)
static func bett(r: Node3D, p: Dictionary) -> void:
	var weiss := M.paint(Color(0.88, 0.88, 0.86), 0.9)
	var stoff := M.paint(Color(0.16, 0.30, 0.52), 0.95)
	kl(r, Vector3(0.94, 0.09, 0.50), hell(), Vector3(0.0, 0.05, -0.17), 0.015)
	for x in [-0.42, 0.42]:
		for z in [-0.38, 0.04]:
			kl(r, Vector3(0.05, 0.08, 0.05), bretter(), Vector3(x, 0, z), 0.01)
	kl(r, Vector3(0.05, 0.42, 0.54), hell(), Vector3(-0.465, 0.04, -0.17), 0.02)
	M.add(r, G.cached("p9_matr", func(): return G.rounded_box(Vector3(0.90, 0.11, 0.47), 0.035)), weiss, Vector3(0.01, 0.19, -0.17))
	M.add(r, G.cached("p9_kissen", func(): return G.rounded_box(Vector3(0.20, 0.075, 0.36), 0.035)), weiss, Vector3(-0.33, 0.27, -0.17))
	# gemachtes Bett und Bett mit jemandem darin
	var leer := Node3D.new()
	r.add_child(leer)
	M.add(leer, G.cached("p9_decke", func(): return G.rounded_box(Vector3(0.62, 0.05, 0.51), 0.022)), stoff, Vector3(0.15, 0.245, -0.17))
	M.add(leer, G.cached("p9_saum", func(): return G.rounded_box(Vector3(0.10, 0.056, 0.512), 0.022)), weiss, Vector3(-0.17, 0.246, -0.17))
	var voll := Node3D.new()
	r.add_child(voll)
	M.add(voll, G.cached("p9_schlaf", func(): return G.loft([
		[Vector3(-0.20, 0.235, 0), Vector3(0, 0, 0.245), Vector3(0, 0.075, 0), 3.0], [Vector3(-0.08, 0.255, 0), Vector3(0, 0, 0.250), Vector3(0, 0.105, 0), 2.6],
		[Vector3(0.08, 0.250, 0), Vector3(0, 0, 0.250), Vector3(0, 0.085, 0), 2.6], [Vector3(0.26, 0.245, 0), Vector3(0, 0, 0.250), Vector3(0, 0.070, 0), 2.8],
		[Vector3(0.40, 0.250, 0), Vector3(0, 0, 0.245), Vector3(0, 0.080, 0), 2.6], [Vector3(0.465, 0.235, 0), Vector3(0, 0, 0.235), Vector3(0, 0.050, 0), 3.0]], 36)), stoff, Vector3(0, 0, -0.17))
	M.sphere(voll, 0.062, M.paint(Color(0.72, 0.50, 0.38), 0.7), Vector3(-0.31, 0.335, -0.17), Vector3(1.15, 0.95, 0.92))
	M.add(voll, G.cached("p9_haar", func(): return G.blob(Vector3(0.070, 0.056, 0.066), 10, 0.10, 2.0, 7)), M.paint(Color(0.10, 0.06, 0.035), 0.75), Vector3(-0.345, 0.335, -0.17))
	voll.visible = false
	p["leer"] = leer
	p["voll"] = voll
	# Nachttisch mit Lampe und Buch
	kl(r, Vector3(0.26, 0.24, 0.26), hell(), Vector3(-0.33, 0.02, 0.32), 0.015)
	kl(r, Vector3(0.012, 0.08, 0.20), bretter(), Vector3(-0.198, 0.14, 0.32), 0.004)
	var la := M.emissive_unique(P8.WARM, 0.0)
	la.albedo_color = Color(0.88, 0.82, 0.70)
	p["lampen"] = la
	P4.cy(r, 0.035, 0.045, 0.02, P4.steel(), Vector3(-0.36, 0.27, 0.30))
	P4.cy(r, 0.008, 0.008, 0.12, P4.steel(), Vector3(-0.36, 0.33, 0.30))
	P4.off(P4.cy(r, 0.050, 0.075, 0.09, la, Vector3(-0.36, 0.42, 0.30)))
	kl(r, Vector3(0.10, 0.02, 0.07), M.paint(Color(0.56, 0.12, 0.10), 0.7), Vector3(-0.27, 0.26, 0.37), 0.004)
	# Teppich
	kl(r, Vector3(0.56, 0.012, 0.36), M.paint(Color(0.62, 0.56, 0.46), 0.98), Vector3(0.18, 0.0, 0.28), 0.005)
	p["light"] = M.light(r, Vector3(-0.30, 0.55, 0.28), P8.WARM, 2.4)


static func tisch(r: Node3D) -> void:
	P4.cy(r, 0.27, 0.27, 0.03, hell(), Vector3(0, 0.375, 0))
	P4.cy(r, 0.03, 0.045, 0.34, P4.dk(), Vector3(0, 0.19, 0))
	P4.cy(r, 0.15, 0.17, 0.02, P4.dk(), Vector3(0, 0.02, 0))
	for k in 4:
		var q := Node3D.new()
		q.rotation.y = k * PI * 0.5 + 0.12
		r.add_child(q)
		var x := 0.36
		kl(q, Vector3(0.20, 0.022, 0.20), hell(), Vector3(x, 0.215, 0), 0.01)
		kl(q, Vector3(0.18, 0.02, 0.18), M.paint(Color(0.16, 0.34, 0.40), 0.95), Vector3(x, 0.235, 0), 0.008)
		kl(q, Vector3(0.02, 0.20, 0.19), hell(), Vector3(x + 0.095, 0.27, 0), 0.01)
		for s in [-1, 1]:
			kl(q, Vector3(0.018, 0.22, 0.018), P4.dk(), Vector3(x - 0.08, 0, s * 0.08), 0.004)
			kl(q, Vector3(0.018, 0.36, 0.018), P4.dk(), Vector3(x + 0.09, 0, s * 0.08), 0.004)
	# gedeckt: Teller, Becher, Obstschale
	for k in 4:
		var a := k * PI * 0.5 + 0.12
		P4.cy(r, 0.045, 0.035, 0.010, M.paint(Color(0.90, 0.90, 0.88), 0.3), Vector3(cos(a) * 0.18, 0.396, -sin(a) * 0.18))
	M.turned(r, "p9_schale", [[0.0, 0.0], [0.03, 0.0], [0.075, 0.035], [0.070, 0.036], [0.0, 0.010]], M.paint(Color(0.20, 0.46, 0.52), 0.3), Vector3(0, 0.39, 0))
	for k in 4:
		M.sphere(r, 0.022, M.paint([Color(0.86, 0.20, 0.08), Color(0.92, 0.62, 0.10)][k % 2], 0.4), Vector3(cos(k * 1.6) * 0.03, 0.425, sin(k * 1.6) * 0.03))


## Küchenzeile an der Rückwand (−X), Blick nach +X
static func kueche(r: Node3D) -> void:
	var fr := M.paint(Color(0.86, 0.87, 0.86), 0.35)
	kl(r, Vector3(0.32, 0.05, 0.94), P4.dk(), Vector3(-0.31, 0, 0), 0.008)
	kl(r, Vector3(0.34, 0.37, 0.96), fr, Vector3(-0.31, 0.05, 0), 0.012)
	kl(r, Vector3(0.37, 0.03, 0.98), hell(), Vector3(-0.30, 0.42, 0), 0.008)
	for i in 4:
		kl(r, Vector3(0.012, 0.33, 0.215), fr, Vector3(-0.137, 0.07, -0.36 + i * 0.24), 0.005)
		kl(r, Vector3(0.012, 0.012, 0.12), P4.steel(), Vector3(-0.122, 0.36, -0.36 + i * 0.24), 0.004)
	# Backofen, Kochfeld, Spüle
	kl(r, Vector3(0.014, 0.22, 0.20), P4.black(), Vector3(-0.128, 0.10, 0.12), 0.004)
	kl(r, Vector3(0.24, 0.006, 0.24), P4.black(), Vector3(-0.29, 0.45, 0.12), 0.002)
	for e in [[-0.05, -0.05], [0.05, -0.05], [-0.05, 0.05], [0.05, 0.05]]:
		M.ring(r, 0.034, 0.003, P4.steel(), Vector3(-0.29 + e[0], 0.458, 0.12 + e[1]))
	kl(r, Vector3(0.20, 0.008, 0.26), P4.steel(), Vector3(-0.29, 0.446, -0.26), 0.003)
	kl(r, Vector3(0.15, 0.004, 0.20), P4.dk(), Vector3(-0.29, 0.454, -0.26), 0.002)
	M.tube(r, [Vector3(-0.41, 0.45, -0.26), Vector3(-0.41, 0.60, -0.26), Vector3(-0.31, 0.60, -0.26), Vector3(-0.31, 0.56, -0.26)], 0.010, P4.steel(), 0.04)
	# Hängeschränke und Haube
	kl(r, Vector3(0.18, 0.26, 0.46), fr, Vector3(-0.39, 0.78, -0.25), 0.010)
	kl(r, Vector3(0.18, 0.26, 0.20), fr, Vector3(-0.39, 0.78, 0.38), 0.010)
	P4.sl(r, 0.24, 0.05, 0.26, P4.steel(), Vector3(-0.36, 0.80, 0.12), 0.02, 0.01)
	kl(r, Vector3(0.10, 0.24, 0.12), P4.steel(), Vector3(-0.42, 0.82, 0.12), 0.01)
	kl(r, Vector3(0.01, 0.30, 0.96), M.paint(Color(0.30, 0.52, 0.56), 0.3), Vector3(-0.475, 0.46, 0), 0.003)
	# Topf, Gläser, Kräutertopf
	M.turned(r, "p9_topf", [[0.0, 0.0], [0.045, 0.0], [0.050, 0.008], [0.050, 0.055], [0.044, 0.060], [0.0, 0.066]], M.paint(Color(0.70, 0.14, 0.10), 0.3), Vector3(-0.24, 0.458, 0.07))
	P4.cy(r, 0.030, 0.024, 0.05, M.paint(Color(0.62, 0.32, 0.18), 0.8), Vector3(-0.38, 0.475, 0.38))
	M.add(r, G.cached("p9_topfkraut", func(): return G.blob(Vector3(0.05, 0.05, 0.05), 7, 0.4, 2.2, 31)), M.paint(Color(0.18, 0.42, 0.12), 0.8), Vector3(-0.38, 0.535, 0.38))


static func pflanze(r: Node3D) -> void:
	var topf := M.paint(Color(0.80, 0.78, 0.73), 0.7)
	M.turned(r, "p9_kuebel", [[0.0, 0.0], [0.13, 0.0], [0.145, 0.012], [0.185, 0.29], [0.18, 0.305], [0.165, 0.30], [0.155, 0.27], [0.0, 0.27]], topf)
	P4.cy(r, 0.155, 0.155, 0.01, M.paint(Color(0.08, 0.05, 0.03), 0.95), Vector3(0, 0.272, 0))
	var gr := M.paint(Color(0.09, 0.30, 0.09), 0.55)
	var gr2 := M.paint(Color(0.14, 0.40, 0.11), 0.55)
	for i in 13:
		var a := i * 2.4
		var h := 0.26 + 0.052 * i
		var weit := 0.34 - 0.016 * i
		var e := Vector3(cos(a) * weit, 0.30 + h, sin(a) * weit)
		M.taper(r, [Vector3(cos(a) * 0.03, 0.27, sin(a) * 0.03), Vector3(cos(a) * 0.09, 0.30 + h * 0.75, sin(a) * 0.09), e], 0.008, [1.2, 0.8, 0.6], gr)
		var bl := M.add(r, G.cached("p9_monst", func(): return G.loft([[Vector3(-0.10, 0, 0), Vector3(0, 0, 0.012), Vector3(0, 0.003, 0), 2.0], [Vector3(-0.05, 0.012, 0), Vector3(0, 0, 0.075), Vector3(0, 0.004, 0), 2.0], [Vector3(0.03, 0.014, 0), Vector3(0, 0, 0.070), Vector3(0, 0.004, 0), 2.0], [Vector3(0.11, -0.008, 0), Vector3(0, 0, 0.030), Vector3(0, 0.003, 0), 2.0], [Vector3(0.15, -0.03, 0), Vector3(0, 0, 0.003), Vector3(0, 0.002, 0), 2.0]], 18)), gr2 if i % 3 != 0 else gr, e)
		bl.rotation = Vector3(0, -a, -0.35 - 0.02 * (13 - i))


## je Bild für Gebäude in der Nähe
static func update(p: Dictionary, b, dt: float, night: float) -> void:
	match b.type:
		"greenhouse":
			var an: float = 1.0 if b.power_sat > 0.3 and b.recipe != "" else 0.0
			var k: float = b.progress if b.recipe != "" else 0.0
			for n in p["reihen"]:
				n.visible = String(n.name) == b.recipe
				if n.visible:
					# gerade geerntet: klein, kurz vor der Ernte: volle Höhe
					var g := 0.35 + 0.65 * smoothstep(0.0, 0.9, k)
					n.scale = Vector3(1.0, lerpf(n.scale.y, g, minf(1.0, dt * 3.0)), 1.0)
			p["hell"] = move_toward(float(p.get("hell", 0.0)), an, dt)
			p["lampen"].emission_energy_multiplier = p["hell"] * (1.2 + 1.6 * night)
			p["light"].light_energy = p["hell"] * (0.25 + 1.5 * night)
		"house":
			p["n_t"] = int(p.get("n_t", 0)) - 1
			if p["n_t"] <= 0:
				p["n_t"] = 30
				p["da"] = b.world.heimat != null and not b.world.heimat.bewohner(b).is_empty()
			var strom: float = 1.0 if b.power_sat > 0.3 else 0.0
			p["hell"] = move_toward(float(p.get("hell", 0.0)), strom * (2.2 * night if p["da"] else 0.35 * night), dt * 1.2)
			p["fenster"].emission_energy_multiplier = p["hell"]
			p["lampen"].emission_energy_multiplier = strom * night * 3.0
			p["light"].light_energy = strom * night * 1.8
		"bed":
			p["n_t"] = int(p.get("n_t", 0)) - 1
			if p["n_t"] <= 0:
				p["n_t"] = 20
				p["da"] = p["wer"].call(b) if p.has("wer") else false
			p["voll"].visible = p["da"]
			p["leer"].visible = not p["da"]
			var l: float = night * (0.25 if p["da"] else 1.0)
			p["lampen"].emission_energy_multiplier = l * 2.4
			p["light"].light_energy = l * 1.1


# ---------------------------------------------------------------- Lastkarren der Fahrer
## Elektrokarren zum Mitfahren: hinten steht jemand, vorn liegt die Ladung. 1 Einheit = 1 Kachel, Fahrtrichtung +X
static func karre() -> Dictionary:
	var r := Node3D.new()
	var p := {"root": r}
	var wei := P8.weiss()
	P4.sl(r, 1.20, 0.07, 0.50, P4.dk(), Vector3(0.05, 0.135, 0), 0.08, 0.02)
	P4.sl(r, 0.70, 0.04, 0.46, P4.yel(), Vector3(0.28, 0.19, 0), 0.05, 0.015)
	P4.sl(r, 0.32, 0.03, 0.42, P4.hose(), Vector3(-0.38, 0.185, 0), 0.05, 0.01)
	# Technikkasten mit Lenksäule
	P4.sl(r, 0.14, 0.26, 0.42, wei, Vector3(-0.145, 0.29, 0), 0.05, 0.03)
	P4.sl(r, 0.145, 0.04, 0.425, P8.blau(), Vector3(-0.145, 0.35, 0), 0.05, 0.01)
	M.tube(r, [Vector3(-0.15, 0.40, 0), Vector3(-0.185, 0.60, 0)], 0.016, P4.steel())
	M.tube(r, [Vector3(-0.215, 0.60, -0.16), Vector3(-0.185, 0.61, -0.10), Vector3(-0.185, 0.61, 0.10), Vector3(-0.215, 0.60, 0.16)], 0.013, P4.hose(), 0.04)
	P4.off(P4.sl(r, 0.012, 0.05, 0.09, M.emissive(P4.CYAN, 1.6), Vector3(-0.198, 0.55, 0), 0.01, 0.003, Vector3(0, 0, 0.2)))
	# Bordkante vorn und Lichter
	M.tube(r, [Vector3(0.62, 0.19, -0.23), Vector3(0.62, 0.33, -0.23), Vector3(0.62, 0.33, 0.23), Vector3(0.62, 0.19, 0.23)], 0.012, P4.steel(), 0.04)
	for s in [-1, 1]:
		P4.off(P4.cy(r, 0.028, 0.028, 0.02, M.emissive(Color(0.95, 0.97, 1.0), 2.4), Vector3(0.655, 0.145, s * 0.17), Z90))
		P4.off(M.rbox(r, Vector3(0.012, 0.03, 0.05), M.emissive(Color(1.0, 0.12, 0.08), 2.0), Vector3(-0.552, 0.145, s * 0.18), 0.004))
	var raeder := []
	for x in [-0.36, 0.44]:
		for s in [-1, 1]:
			var n := Node3D.new()
			n.position = Vector3(x, 0.095, s * 0.245)
			r.add_child(n)
			P4.cy(n, 0.095, 0.095, 0.07, P4.hose(), Vector3.ZERO, X90)
			P4.cy(n, 0.055, 0.055, 0.075, P4.steel(), Vector3.ZERO, X90)
			for k in 3:
				M.rbox(n, Vector3(0.09, 0.014, 0.078), P4.dk(), Vector3.ZERO, 0.003, Vector3(0, 0, k * PI / 3.0))
			raeder.append(n)
	p["raeder"] = raeder
	var l := Node3D.new()
	l.position = Vector3(0.28, 0.21, 0)
	r.add_child(l)
	p["last"] = l
	p["ware"] = ""
	return p

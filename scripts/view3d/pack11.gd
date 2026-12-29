extends RefCounted
## „Neue Heimat“, vierter Satz: Straßenstück, Auto, Bus, Parkplatz, Haltestelle, Busdepot, Stadtpark, Café, Marktplatz.
## Vorderseite nach +X, 1 Einheit = 1 Kachel. Sitzplätze stehen in heimat/stadtort.gd.

const M := preload("res://scripts/view3d/mat.gd")
const G := preload("res://scripts/view3d/meshgen.gd")
const SF := preload("res://scripts/view3d/scifi.gd")
const F := preload("res://scripts/view3d/f2100.gd")
const P4 := preload("res://scripts/view3d/pack4.gd")
const P8 := preload("res://scripts/view3d/pack8.gd")
const P9 := preload("res://scripts/view3d/pack9.gd")
const S3D := preload("res://scripts/view3d/strasse3d.gd")
const Echt := preload("res://scripts/view3d/echt.gd")
const ORT := preload("res://scripts/heimat/stadtort.gd")
const X90 := P4.X90
const Z90 := P4.Z90

const TYPES := ["road", "car", "bus", "car_park", "bus_stop", "bus_depot", "park", "cafe", "market"]
const HOCH := {"road": 0.6, "car": 1.3, "bus": 1.9, "car_park": 2.0, "bus_stop": 1.7, "bus_depot": 2.6, "park": 3.2, "cafe": 2.7, "market": 2.4}
const LACK := [Color(0.80, 0.82, 0.84), Color(0.62, 0.10, 0.08), Color(0.06, 0.22, 0.46), Color(0.90, 0.58, 0.08), Color(0.10, 0.34, 0.26), Color(0.16, 0.17, 0.19), Color(0.42, 0.62, 0.70), Color(0.74, 0.70, 0.60)]
const BUS_GELB := Color(0.93, 0.68, 0.10)


static func build(type: String, r: Node3D, p: Dictionary) -> void:
	match type:
		"road":
			var mi := M.add(r, G.cached("p11_road", func(): return S3D.muster()), S3D.stoff(), Vector3.ZERO, Vector3.ZERO, false)
			mi.set_meta("nowear", true)
		"car": auto(r, p)
		"bus": bus(r, p)
		"car_park": parkplatz(r, p)
		"bus_stop": haltestelle(r, p)
		"bus_depot": busdepot(r, p)
		"park": stadtpark(r, p)
		"cafe": cafe(r, p)
		"market": markt(r, p)
	p["status"] = M.at(r, HOCH[type])


static func scheibe() -> Material:
	if _dunkel == null:
		_dunkel = StandardMaterial3D.new()
		_dunkel.albedo_color = Color(0.018, 0.024, 0.030)
		_dunkel.metallic = 0.35
		_dunkel.metallic_specular = 0.9
		_dunkel.roughness = 0.04
	return _dunkel

static var _dunkel: StandardMaterial3D


static func lack(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = 0.25
	m.roughness = 0.24
	m.clearcoat_enabled = true
	m.clearcoat = 0.8
	m.clearcoat_roughness = 0.08
	return m


## Ringe entlang X: [x, Mitte y, halbe Höhe, halbe Breite, Exponent]
static func _huelle(key: String, l: Array, seg := 36) -> Mesh:
	return G.cached(key, func(): return G.loft(l.map(func(e): return [Vector3(e[0], e[1], 0), Vector3(0, e[2], 0), Vector3(0, 0, e[3]), e[4]]), seg))


static func _rad(r: Node3D, pos: Vector3, rad: float, b: float) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	r.add_child(n)
	M.turned(n, "p11_reifen%.3f" % rad, [[rad * 0.62, -b * 0.5], [rad * 0.92, -b * 0.5], [rad, -b * 0.36], [rad, b * 0.36], [rad * 0.92, b * 0.5], [rad * 0.62, b * 0.5]], P4.hose(), Vector3.ZERO, X90)
	var s := signf(pos.z)
	P4.cy(n, rad * 0.64, rad * 0.64, b * 0.70, P4.dk(), Vector3.ZERO, X90)
	for k in 5:
		M.rbox(n, Vector3(rad * 1.14, rad * 0.20, 0.014), P4.light_hull(), Vector3(0, 0, s * b * 0.40), 0.004, Vector3(0, 0, k * PI / 5.0))
	P4.cy(n, rad * 0.20, rad * 0.20, 0.03, P4.steel(), Vector3(0, 0, s * b * 0.40), X90)
	return n


# ---------------------------------------------------------------- Auto
static func auto(r: Node3D, p: Dictionary) -> void:
	var m := lack(LACK[0])
	p["lack"] = m
	var k := M.add(r, _huelle("p11_auto_k", [[-1.03, 0.30, 0.070, 0.30, 3.0], [-1.00, 0.30, 0.125, 0.375, 3.6], [-0.88, 0.295, 0.160, 0.425, 4.4], [-0.60, 0.29, 0.178, 0.447, 5.0], [0.0, 0.285, 0.178, 0.450, 5.0], [0.55, 0.285, 0.172, 0.446, 5.0], [0.84, 0.275, 0.150, 0.422, 4.4], [0.98, 0.265, 0.118, 0.375, 3.6], [1.03, 0.262, 0.070, 0.30, 3.0]], 44), m)
	k.set_meta("nowear", true)
	# Kabine aus dunklem Glas, darauf das Dach in Wagenfarbe
	M.add(r, _huelle("p11_auto_g", [[-0.95, 0.42, 0.030, 0.33, 3.0], [-0.84, 0.50, 0.115, 0.372, 3.2], [-0.60, 0.545, 0.160, 0.388, 3.4], [-0.15, 0.560, 0.180, 0.392, 3.6], [0.20, 0.545, 0.166, 0.390, 3.4], [0.50, 0.495, 0.122, 0.380, 3.2], [0.72, 0.440, 0.062, 0.362, 3.0], [0.86, 0.405, 0.022, 0.330, 3.0]], 40), scheibe())
	M.add(r, _huelle("p11_auto_d", [[-0.80, 0.624, 0.010, 0.24, 3.0], [-0.62, 0.698, 0.016, 0.330, 3.6], [-0.15, 0.739, 0.016, 0.345, 4.0], [0.10, 0.727, 0.015, 0.335, 3.6], [0.27, 0.700, 0.008, 0.27, 3.0]], 28), m)
	# Schweller, Radhäuser, Räder
	P4.sl(r, 1.72, 0.07, 0.80, P4.dk(), Vector3(0, 0.125, 0), 0.10, 0.02)
	p["raeder"] = []
	for x in [-0.62, 0.62]:
		for s in [-1, 1]:
			P4.cy(r, 0.200, 0.200, 0.10, P4.black(), Vector3(x, 0.175, s * 0.405), X90)
			p["raeder"].append(_rad(r, Vector3(x, 0.165, s * 0.395), 0.165, 0.125))
	# Lichtband vorn und hinten
	var vo := M.emissive_unique(Color(0.94, 0.97, 1.0), 1.4)
	var hi := M.emissive_unique(Color(1.0, 0.07, 0.04), 1.2)
	p["licht_v"] = vo
	p["licht_h"] = hi
	P4.off(P4.sl(r, 0.03, 0.022, 0.62, vo, Vector3(1.018, 0.315, 0), 0.01, 0.005))
	for s in [-1, 1]:
		P4.off(P4.sl(r, 0.05, 0.050, 0.10, vo, Vector3(0.985, 0.312, s * 0.315), 0.02, 0.01, Vector3(0, -s * 0.45, 0)))
		P4.off(P4.sl(r, 0.03, 0.045, 0.13, hi, Vector3(-1.012, 0.345, s * 0.255), 0.01, 0.008, Vector3(0, s * 0.32, 0)))
		# Spiegelkameras und Türgriffe
		P4.sl(r, 0.10, 0.03, 0.05, P4.dk(), Vector3(0.44, 0.475, s * 0.435), 0.02, 0.01)
		M.rbox(r, Vector3(0.11, 0.014, 0.012), P4.steel(), Vector3(-0.10, 0.385, s * 0.452), 0.004)
		M.rbox(r, Vector3(0.006, 0.20, 0.006), P4.black(), Vector3(0.10, 0.30, s * 0.4495), 0.002)
		M.rbox(r, Vector3(0.006, 0.20, 0.006), P4.black(), Vector3(-0.42, 0.30, s * 0.4490), 0.002)
	P4.off(P4.sl(r, 0.02, 0.014, 0.40, hi, Vector3(-1.026, 0.345, 0), 0.006, 0.003))


# ---------------------------------------------------------------- Bus
static func bus(r: Node3D, p: Dictionary) -> void:
	var m := lack(BUS_GELB)
	p["lack"] = m
	var weiss := lack(Color(0.86, 0.87, 0.88))
	# Scheiben mit Licht im Innenraum
	var innen := scheibe().duplicate() as StandardMaterial3D
	innen.emission_enabled = true
	innen.emission = Color(1.0, 0.84, 0.60)
	innen.emission_energy_multiplier = 0.0
	p["innen"] = innen
	var f := func(b: float, e: float) -> Array:
		return [[-1.74, 0.74, 0.50, b - 0.10, e], [-1.70, 0.74, 0.56, b - 0.045, e], [-1.60, 0.74, 0.585, b - 0.01, e], [-1.0, 0.74, 0.595, b, e], [1.0, 0.74, 0.595, b, e], [1.52, 0.735, 0.585, b - 0.01, e], [1.68, 0.715, 0.550, b - 0.05, e], [1.74, 0.69, 0.48, b - 0.12, e]]
	M.add(r, _huelle("p11_bus_k", f.call(0.505, 9.0), 56), m).set_meta("nowear", true)
	# Dach weiß, darauf Batterien und Klimagerät
	M.add(r, _huelle("p11_bus_d", [[-1.66, 1.300, 0.030, 0.36, 3.0], [-1.55, 1.325, 0.036, 0.445, 5.0], [1.40, 1.325, 0.036, 0.445, 5.0], [1.58, 1.290, 0.030, 0.36, 3.0]], 30), weiss)
	P4.sl(r, 0.90, 0.10, 0.56, weiss, Vector3(-0.85, 1.39, 0), 0.08, 0.03)
	P4.vent(r, Vector3(-0.85, 1.445, 0), 0.0, 0.5, 0.02, 4)
	P4.sl(r, 0.70, 0.07, 0.60, P4.dk(), Vector3(0.45, 1.375, 0), 0.06, 0.02)
	# Fensterband ringsum
	M.add(r, _huelle("p11_bus_g", [[-1.722, 0.92, 0.17, 0.41, 7.0], [-1.68, 0.92, 0.235, 0.470, 9.0], [-1.58, 0.92, 0.245, 0.500, 10.0], [-1.0, 0.92, 0.250, 0.5105, 10.0], [1.0, 0.92, 0.250, 0.5105, 10.0], [1.52, 0.92, 0.250, 0.500, 10.0], [1.66, 0.90, 0.270, 0.468, 9.0], [1.742, 0.86, 0.270, 0.405, 7.0]], 56), innen)
	for x in [-1.28, -0.52, 0.24]:
		for s in [-1, 1]:
			M.rbox(r, Vector3(0.022, 0.46, 0.008), m, Vector3(x, 0.92, s * 0.511), 0.003)
	# Türen auf der rechten Seite (Rechtsverkehr)
	p["tueren"] = []
	for x in [1.12, -0.14]:
		for q in [-1, 1]:
			var t := Node3D.new()
			t.position = Vector3(x + q * 0.135, 0, 0.514)
			r.add_child(t)
			t.set_meta("x", x + q * 0.135)
			t.set_meta("q", q)
			P4.sl(t, 0.255, 0.90, 0.022, P4.dk(), Vector3(0, 0.72, 0), 0.02, 0.008)
			M.rbox(t, Vector3(0.200, 0.78, 0.012), innen, Vector3(0, 0.74, 0.010), 0.01)
			M.rbox(t, Vector3(0.012, 0.30, 0.016), P4.yel(), Vector3(-q * 0.085, 0.72, 0.022), 0.004)
			p["tueren"].append(t)
	P4.sl(r, 3.10, 0.08, 0.92, P4.dk(), Vector3(0, 0.145, 0), 0.10, 0.02)
	p["raeder"] = []
	for x in [-1.05, 0.62]:
		for s in [-1, 1]:
			P4.cy(r, 0.235, 0.235, 0.10, P4.black(), Vector3(x, 0.205, s * 0.462), X90)
			p["raeder"].append(_rad(r, Vector3(x, 0.195, s * 0.445), 0.195, 0.14))
	var vo := M.emissive_unique(Color(0.94, 0.97, 1.0), 1.4)
	var hi := M.emissive_unique(Color(1.0, 0.07, 0.04), 1.2)
	p["licht_v"] = vo
	p["licht_h"] = hi
	for s in [-1, 1]:
		P4.off(P4.sl(r, 0.04, 0.06, 0.16, vo, Vector3(1.735, 0.42, s * 0.29), 0.02, 0.01, Vector3(0, -s * 0.25, 0)))
		P4.off(P4.sl(r, 0.03, 0.20, 0.05, hi, Vector3(-1.735, 0.58, s * 0.36), 0.02, 0.008, Vector3(0, s * 0.25, 0)))
	# Zielanzeige
	var an := M.emissive(Color(1.0, 0.62, 0.12), 1.8)
	P4.sl(r, 0.03, 0.12, 0.62, P4.black(), Vector3(1.708, 1.185, 0), 0.02, 0.008)
	for z in [-0.20, -0.08, -0.02, 0.04, 0.10, 0.16, 0.22]:
		P4.off(M.rbox(r, Vector3(0.008, 0.055 if z != -0.08 else 0.012, 0.030), an, Vector3(1.726, 1.185, -z), 0.002))


## Lichter und Räder; tempo in Kacheln je Sekunde
static func fahren(p: Dictionary, tempo: float, dt: float, night: float, bremst: bool, rad := 0.165) -> void:
	for n: Node3D in p["raeder"]:
		n.rotation.z -= tempo * dt / rad
	p["licht_v"].emission_energy_multiplier = 0.7 + 3.0 * night
	if p.has("innen"):
		p["innen"].emission_energy_multiplier = 0.55 * night
	p["licht_h"].emission_energy_multiplier = (3.4 if bremst else 0.8) + 0.8 * night


# ---------------------------------------------------------------- Parkplatz
static func asphalt() -> Material:
	return M.paint(Color(0.105, 0.108, 0.114), 0.88)


## Schild am Mast: farbige Tafel mit Buchstabe aus einfachen Balken
static func _schild(r: Node3D, pos: Vector3, c: Color, zeichen: String) -> void:
	P4.cy(r, 0.018, 0.020, 1.25, P4.steel(), pos + Vector3(0, 0.625, 0))
	P4.sl(r, 0.022, 0.30, 0.30, M.paint(c, 0.4), pos + Vector3(0.012, 1.26, 0), 0.03, 0.008)
	var w := M.emissive(Color(1, 1, 1), 0.7)
	var q := pos + Vector3(0.026, 1.26, 0)
	match zeichen:
		"P":
			P4.off(M.rbox(r, Vector3(0.006, 0.20, 0.034), w, q + Vector3(0, 0, 0.050), 0.002))
			P4.off(M.rbox(r, Vector3(0.006, 0.030, 0.11), w, q + Vector3(0, 0.085, 0.0), 0.002))
			P4.off(M.rbox(r, Vector3(0.006, 0.030, 0.11), w, q + Vector3(0, -0.005, 0.0), 0.002))
			P4.off(M.rbox(r, Vector3(0.006, 0.105, 0.034), w, q + Vector3(0, 0.040, -0.050), 0.002))
		"H":
			for z in [-0.055, 0.055]:
				P4.off(M.rbox(r, Vector3(0.006, 0.20, 0.034), w, q + Vector3(0, 0, z), 0.002))
			P4.off(M.rbox(r, Vector3(0.006, 0.034, 0.12), w, q, 0.002))


static func parkplatz(r: Node3D, p: Dictionary) -> void:
	P4.sl(r, 4.94, 0.10, 4.94, M.concrete(), Vector3(0, 0.05, 0), 0.20, 0.03)
	P4.sl(r, 4.70, 0.02, 4.60, asphalt(), Vector3(0.08, 0.105, 0), 0.10, 0.006)
	var wei := M.paint(Color(0.80, 0.81, 0.80), 0.6)
	p["autos"] = []
	for s in [-1, 1]:
		# zwei Buchten je Seite, quer zur Zufahrt
		for i in 3:
			M.rbox(r, Vector3(0.05, 0.006, 1.70), wei, Vector3(-1.95 + i * 1.45, 0.118, s * 1.42), 0.001)
		for i in 2:
			var x := -1.225 + i * 1.45
			M.rbox(r, Vector3(0.70, 0.07, 0.10), M.concrete(), Vector3(x, 0.15, s * 2.18), 0.02)
			# Ladesäule
			P4.sl(r, 0.14, 0.62, 0.12, P8.weiss(), Vector3(x + 0.48, 0.42, s * 2.30), 0.03, 0.02)
			P4.off(M.rbox(r, Vector3(0.08, 0.05, 0.01), M.emissive(Color(0.35, 1.0, 0.55), 2.0), Vector3(x + 0.48, 0.62, s * 2.235), 0.003))
			M.tube(r, [Vector3(x + 0.48, 0.55, s * 2.23), Vector3(x + 0.42, 0.30, s * 2.16), Vector3(x + 0.46, 0.40, s * 2.22)], 0.012, P4.hose(), 0.05)
			var n := Node3D.new()
			n.position = Vector3(x, 0.115, s * 1.12)
			n.rotation.y = -s * PI * 0.5
			r.add_child(n)
			var a := {}
			auto(n, a)
			a["lack"].albedo_color = LACK[(i * 2 + (1 if s > 0 else 0) + 1) % LACK.size()]
			p["autos"].append(n)
		# Hecke
		P4.sl(r, 1.10, 0.08, 0.52, M.stone(Color(0.62, 0.60, 0.56)), Vector3(1.52, 0.13, s * 2.10), 0.10, 0.02)
		gruen_reihe(r, "strauch", 5, Vector3(1.10, 0.15, s * 2.10), Vector3(1.94, 0.15, s * 2.10), 0.46)
	# Pfeile auf der Fahrgasse
	for x in [0.9, -0.9]:
		for q in [-1, 1]:
			M.rbox(r, Vector3(0.26, 0.006, 0.05), wei, Vector3(x + 0.08, 0.118, q * 0.075), 0.001, Vector3(0, q * 0.65, 0))
	_schild(r, Vector3(2.20, 0.10, -1.55), Color(0.05, 0.22, 0.62), "P")
	p["glow_mat"] = M.emissive_unique(Color(1.0, 0.86, 0.64), 0.0)
	M.taper(r, [Vector3(-2.30, 0.10, 0), Vector3(-2.30, 1.7, 0), Vector3(-2.0, 1.95, 0)], 0.034, [1.1, 0.9, 0.7], P4.light_hull())
	P4.off(M.rbox(r, Vector3(0.30, 0.02, 0.10), p["glow_mat"], Vector3(-1.90, 1.94, 0), 0.005))
	p["light"] = M.light(r, Vector3(-1.4, 1.7, 0), Color(1.0, 0.86, 0.64), 5.0)


# ---------------------------------------------------------------- Haltestelle
static func haltestelle(r: Node3D, p: Dictionary) -> void:
	P4.sl(r, 0.94, 0.10, 2.94, M.concrete(), Vector3(0, 0.05, 0), 0.08, 0.02)
	M.rbox(r, Vector3(0.08, 0.012, 2.80), P4.yel(), Vector3(0.40, 0.104, 0), 0.003)
	var ra := P8.weiss()
	for z in [-1.02, 0.0, 1.02]:
		M.tube(r, [Vector3(-0.36, 0.10, z), Vector3(-0.36, 1.18, z), Vector3(-0.28, 1.27, z), Vector3(0.34, 1.31, z)], 0.022, ra, 0.08)
	P4.sl(r, 0.80, 0.04, 2.26, ra, Vector3(0.0, 1.33, 0), 0.08, 0.015, Vector3(0, 0, 0.065))
	P4.sl(r, 0.81, 0.012, 2.28, P4.yel(), Vector3(0.0, 1.312, 0), 0.08, 0.004, Vector3(0, 0, 0.065))
	for z in [-0.51, 0.51]:
		P4.off(M.rbox(r, Vector3(0.012, 0.86, 0.94), P9.scheibe(), Vector3(-0.365, 0.72, z), 0.004))
	P4.off(M.rbox(r, Vector3(0.60, 0.86, 0.012), P9.scheibe(), Vector3(-0.06, 0.72, 1.03), 0.004))
	# Bank und Fahrplan
	for i in 3:
		M.rbox(r, Vector3(0.07, 0.022, 1.30), P9.hell(), Vector3(-0.30 + i * 0.085, 0.36, -0.18), 0.006)
	for z in [-0.70, 0.34]:
		P4.sl(r, 0.24, 0.24, 0.04, P4.dk(), Vector3(-0.22, 0.22, z), 0.02, 0.01)
	SF.display(r, Vector3(-0.345, 0.82, 0.74), PI * 0.5, 0.30, 0.40)
	_schild(r, Vector3(0.28, 0.10, -1.30), Color(0.08, 0.42, 0.20), "H")
	var gm := M.emissive_unique(Color(1.0, 0.92, 0.78), 0.0)
	p["glow_mat"] = gm
	P4.off(M.rbox(r, Vector3(0.05, 0.012, 1.90), gm, Vector3(0.0, 1.300, 0), 0.003, Vector3(0, 0, 0.065)))
	p["light"] = M.light(r, Vector3(0.05, 1.1, 0), Color(1.0, 0.90, 0.74), 3.0)


# ---------------------------------------------------------------- Busdepot
static func busdepot(r: Node3D, p: Dictionary) -> void:
	P4.sl(r, 4.94, 0.10, 4.94, M.concrete(), Vector3(0, 0.05, 0), 0.16, 0.03)
	P4.sl(r, 4.80, 0.02, 3.30, asphalt(), Vector3(0.04, 0.105, 0.70), 0.06, 0.006)
	p["busse"] = []
	for i in 2:
		var z := 0.0 + i * 1.45
		for s in [-1, 1]:
			M.rbox(r, Vector3(3.9, 0.006, 0.05), M.paint(Color(0.80, 0.81, 0.80), 0.6), Vector3(-0.2, 0.118, z + s * 0.68), 0.001)
		var n := Node3D.new()
		n.position = Vector3(-0.35, 0.115, z)
		r.add_child(n)
		var a := {}
		bus(n, a)
		p["busse"].append(n)
	# Dach mit Solarmodulen auf Stützen
	for x in [-2.2, 0.0, 2.0]:
		for z in [-0.78, 2.26]:
			M.tube(r, [Vector3(x, 0.10, z), Vector3(x, 1.95, z), Vector3(x, 2.08, z + (0.14 if z < 0.0 else -0.14))], 0.040, P8.weiss(), 0.08)
	P4.sl(r, 4.70, 0.09, 3.34, P8.weiss(), Vector3(-0.08, 2.13, 0.74), 0.12, 0.03)
	P4.sl(r, 4.74, 0.04, 3.38, P4.yel(), Vector3(-0.08, 2.08, 0.74), 0.12, 0.015)
	for i in 4:
		for k in 2:
			P4.sl(r, 1.04, 0.03, 1.44, M.paint(Color(0.020, 0.035, 0.080), 0.16), Vector3(-1.76 + i * 1.12, 2.19, 0.00 + k * 1.52), 0.02, 0.006)
	# Büro mit Fenstern
	P4.sl(r, 3.60, 1.20, 1.20, P9.putz(), Vector3(-0.55, 0.70, -1.68), 0.06, 0.03)
	P4.sl(r, 3.72, 0.08, 1.32, P4.dk(), Vector3(-0.55, 1.34, -1.68), 0.07, 0.02)
	var fe := M.emissive_unique(Color(1.0, 0.82, 0.55), 0.0)
	fe.albedo_color = Color(0.03, 0.04, 0.05)
	fe.roughness = 0.06
	p["fenster"] = fe
	for i in 3:
		P4.off(M.rbox(r, Vector3(0.78, 0.44, 0.02), fe, Vector3(-1.75 + i * 1.02, 0.84, -1.075), 0.01))
	P4.sl(r, 0.02, 0.86, 0.46, P4.dk(), Vector3(1.255, 0.55, -1.68), 0.02, 0.01)
	_schild(r, Vector3(2.25, 0.10, -1.20), Color(0.86, 0.60, 0.06), "H")
	# Ladearme
	for i in 2:
		P4.sl(r, 0.22, 0.90, 0.22, P8.weiss(), Vector3(-2.22, 0.55, 0.0 + i * 1.45 + 0.72 * (0 if i == 0 else 1)), 0.05, 0.03)
	var gm := M.emissive_unique(Color(1.0, 0.90, 0.72), 0.0)
	p["glow_mat"] = gm
	for z in [0.0, 1.45]:
		P4.off(M.rbox(r, Vector3(3.4, 0.015, 0.06), gm, Vector3(-0.1, 2.05, z), 0.004))
	p["light"] = M.light(r, Vector3(0.3, 1.7, 0.7), Color(1.0, 0.88, 0.70), 5.0)


# ---------------------------------------------------------------- Stadtpark
## Reihe echter Pflanzen von a nach b, h = Höhe in Kacheln
static func gruen_reihe(r: Node3D, art: String, n: int, a: Vector3, b: Vector3, h: float) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = Echt.klein(art)
	mm.instance_count = n
	var hoch: float = maxf(0.2, mm.mesh.get_aabb().size.y)
	for i in n:
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, i * 2.1).scaled(Vector3.ONE * h * (0.9 + 0.1 * (i % 3)) / hoch), a.lerp(b, (i + 0.5) / n)))
		mm.set_instance_color(i, Color.WHITE)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.custom_aabb = AABB(a.min(b) - Vector3.ONE, (a - b).abs() + Vector3.ONE * 2.0)
	r.add_child(mi)


static func pflaster() -> Material:
	if _pfl == null:
		_pfl = StandardMaterial3D.new()
		_pfl.albedo_texture = load("res://assets/echt/pflaster_a.webp")
		_pfl.normal_enabled = true
		_pfl.normal_texture = load("res://assets/echt/pflaster_n.webp")
		_pfl.roughness = 0.88
		_pfl.uv1_triplanar = true
		_pfl.uv1_world_triplanar = true
		_pfl.uv1_scale = Vector3.ONE * 0.7
	return _pfl

static var _pfl: StandardMaterial3D


static func rasen() -> Material: return M.paint(Color(0.200, 0.340, 0.090), 0.97)


## Bank mit Lehne, Sitzfläche zeigt nach -X (zum Brunnen)
static func _bank(r: Node3D, pos: Vector3, w: float) -> void:
	var n := Node3D.new()
	n.position = pos
	n.rotation.y = w
	r.add_child(n)
	for i in 3:
		M.rbox(n, Vector3(0.075, 0.024, 0.98), P9.hell(), Vector3(-0.09 + i * 0.088, 0.235, 0), 0.007)
	for i in 2:
		M.rbox(n, Vector3(0.022, 0.085, 0.98), P9.hell(), Vector3(0.155 + i * 0.020, 0.335 + i * 0.105, 0), 0.007, Vector3(0, 0, -0.18))
	for s in [-1, 1]:
		M.tube(n, [Vector3(-0.10, 0.0, s * 0.40), Vector3(-0.10, 0.215, s * 0.40), Vector3(0.12, 0.215, s * 0.40), Vector3(0.185, 0.50, s * 0.40)], 0.014, P4.dk(), 0.04)
		M.tube(n, [Vector3(0.12, 0.215, s * 0.40), Vector3(0.12, 0.0, s * 0.40)], 0.014, P4.dk())


static func stadtpark(r: Node3D, p: Dictionary) -> void:
	P4.sl(r, 4.96, 0.08, 4.96, M.concrete(), Vector3(0, 0.04, 0), 0.30, 0.02)
	P4.sl(r, 4.76, 0.03, 4.76, pflaster(), Vector3(0, 0.085, 0), 0.24, 0.006).set_meta("nowear", true)
	# vier Rasenstücke mit Einfassung, je ein Baum und Blumen
	for e in ORT.PARK:
		var c := Vector3(e[0] * 1.62, 0, e[1] * 1.62)
		P4.sl(r, 1.44, 0.12, 1.44, M.stone(Color(0.62, 0.60, 0.56)), c + Vector3(0, 0.10, 0), 0.36, 0.02)
		P4.sl(r, 1.32, 0.05, 1.32, rasen(), c + Vector3(0, 0.155, 0), 0.32, 0.02)
	for a in [["schirm", 0], ["oliv", 1], ["weide", 2], ["oliv", 3]]:
		var e: Array = ORT.PARK[a[1]]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = Echt.stufen(a[0])[1]
		mm.instance_count = 1
		var hoch: float = maxf(0.5, mm.mesh.get_aabb().size.y)
		mm.set_instance_transform(0, Transform3D(Basis(Vector3.UP, float(a[1]) * 1.7).scaled(Vector3.ONE * (2.3 + 0.3 * (int(a[1]) % 2)) / hoch), Vector3(e[0] * 1.92, 0.15, e[1] * 1.92)))
		mm.set_instance_color(0, Color.WHITE)
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.custom_aabb = AABB(Vector3(-3.4, 0, -3.4), Vector3(6.8, 3.4, 6.8))
		r.add_child(mi)
	for b in [["bluete", 0.30, [Vector2(1.15, 1.95), Vector2(-1.15, 1.95), Vector2(-1.95, -1.15), Vector2(1.95, -1.15), Vector2(2.05, 1.25), Vector2(-2.05, 1.25)]], ["kraut", 0.0, []]]:
		if b[2].is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = Echt.klein(b[0])
		mm.instance_count = b[2].size()
		var hoch: float = maxf(0.2, mm.mesh.get_aabb().size.y)
		for i in b[2].size():
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, i * 2.1).scaled(Vector3.ONE * (0.42 + 0.06 * (i % 3)) / hoch), Vector3(b[2][i].x, 0.15, b[2][i].y)))
			mm.set_instance_color(i, Color.WHITE)
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.custom_aabb = AABB(Vector3(-3, 0, -3), Vector3(6, 1.5, 6))
		r.add_child(mi)
	# Bänke auf den Diagonalen
	for e in ORT.PARK:
		var d := Vector2(e[0], e[1]).normalized()
		_bank(r, Vector3(d.x * 1.78, 0.10, d.y * 1.78), -d.angle())
	# Brunnen
	var st := M.stone(Color(0.72, 0.70, 0.66))
	M.turned(r, "p11_brunnen", [[0.0, 0.0], [0.74, 0.0], [0.78, 0.04], [0.78, 0.26], [0.74, 0.30], [0.66, 0.30], [0.64, 0.26], [0.64, 0.10], [0.0, 0.08]], st, Vector3(0, 0.09, 0))
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.02, 0.17, 0.22)
	wm.roughness = 0.05
	wm.metallic_specular = 0.8
	P4.off(P4.cy(r, 0.645, 0.645, 0.01, wm, Vector3(0, 0.325, 0)))
	M.turned(r, "p11_saeule", [[0.0, 0.0], [0.13, 0.0], [0.10, 0.10], [0.07, 0.30], [0.09, 0.42], [0.30, 0.50], [0.33, 0.54], [0.30, 0.55], [0.06, 0.50], [0.05, 0.62], [0.09, 0.68], [0.0, 0.72]], st, Vector3(0, 0.20, 0))
	P4.off(P4.cy(r, 0.29, 0.29, 0.008, wm, Vector3(0, 0.738, 0)))
	var wa := CPUParticles3D.new()
	wa.amount = 60
	wa.lifetime = 0.72
	wa.position = Vector3(0, 0.92, 0)
	wa.direction = Vector3.UP
	wa.spread = 26.0
	wa.initial_velocity_min = 1.0
	wa.initial_velocity_max = 1.35
	wa.gravity = Vector3(0, -4.6, 0)
	var q := QuadMesh.new()
	q.size = Vector2(0.020, 0.055)
	wa.mesh = q
	var tm := StandardMaterial3D.new()
	tm.albedo_color = Color(0.82, 0.92, 0.97, 0.55)
	tm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	tm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wa.material_override = tm
	wa.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	r.add_child(wa)
	p["wasser_t"] = wa
	# niedrige Laternen an den vier Zugängen
	var gm := M.emissive_unique(Color(1.0, 0.82, 0.54), 0.0)
	p["glow_mat"] = gm
	for d in 4:
		var v := Vector2(Data.DIRS[d]) * 2.25 + Vector2(Data.DIRS[d]).orthogonal() * 0.62
		P4.cy(r, 0.022, 0.030, 0.95, P4.dk(), Vector3(v.x, 0.56, v.y))
		P4.off(M.sphere(r, 0.075, gm, Vector3(v.x, 1.08, v.y)))
		P4.cy(r, 0.05, 0.085, 0.03, P4.dk(), Vector3(v.x, 1.155, v.y))
	p["light"] = M.light(r, Vector3(0, 1.5, 0), Color(1.0, 0.84, 0.60), 6.0)


# ---------------------------------------------------------------- Café
static func _stuhl(r: Node3D, pos: Vector3, w: float, c: Color) -> void:
	var n := Node3D.new()
	n.position = pos
	n.rotation.y = w
	r.add_child(n)
	M.rbox(n, Vector3(0.20, 0.022, 0.20), M.paint(c, 0.5), Vector3(0, 0.235, 0), 0.02)
	P4.sl(n, 0.022, 0.18, 0.20, M.paint(c, 0.5), Vector3(-0.105, 0.36, 0), 0.03, 0.008, Vector3(0, 0, 0.14))
	for x in [-0.08, 0.08]:
		for z in [-0.08, 0.08]:
			M.tube(n, [Vector3(x, 0.23, z), Vector3(x * 1.2, 0, z * 1.2)], 0.008, P4.steel())


static func _schirm(r: Node3D, pos: Vector3, c: Color) -> void:
	P4.cy(r, 0.012, 0.012, 1.18, P4.steel(), pos + Vector3(0, 0.59, 0))
	for k in 8:
		var m := M.paint(c if k % 2 == 0 else Color(0.90, 0.88, 0.82), 0.8)
		var a := k * TAU / 8.0
		var st := G.cached("p11_segment", func(): return _segment())
		M.add(r, st, m, pos + Vector3(0, 1.02, 0), Vector3(0, a, 0))


static func _segment() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := PI / 8.0
	var a := Vector3(cos(w) * 0.56, 0.0, sin(w) * 0.56)
	var b := Vector3(cos(w) * 0.56, 0.0, -sin(w) * 0.56)
	var s := Vector3(0, 0.19, 0)
	for t in [[s, b, a], [s, a, b]]:
		var nn := Vector3(0.32, 0.95, 0).normalized()
		for e in t:
			st.set_normal(nn)
			st.set_uv(Vector2(e.x, e.z))
			st.add_vertex(e)
	# Volant
	for t in [[a, b, b + Vector3(0, -0.055, 0)], [a, b + Vector3(0, -0.055, 0), a + Vector3(0, -0.055, 0)], [a, b + Vector3(0, -0.055, 0), b], [a, a + Vector3(0, -0.055, 0), b + Vector3(0, -0.055, 0)]]:
		for e in t:
			st.set_normal(Vector3(1, 0.1, 0).normalized())
			st.set_uv(Vector2(e.x, e.y))
			st.add_vertex(e)
	return st.commit()


## gestreifte Markise: Streifen entlang Z, Neigung nach +X
static func _markise(r: Node3D, pos: Vector3, lang: float, tief: float, c: Color, n := 8) -> void:
	for i in n:
		var m := M.paint(c if i % 2 == 0 else Color(0.90, 0.89, 0.85), 0.8)
		var z := (i + 0.5) / n * lang - lang * 0.5
		M.rbox(r, Vector3(tief, 0.016, lang / n), m, pos + Vector3(tief * 0.47, -tief * 0.17, z), 0.002, Vector3(0, 0, -0.35))
		M.rbox(r, Vector3(0.012, 0.075, lang / n), m, pos + Vector3(tief * 0.945, -tief * 0.345 - 0.03, z), 0.002)


static func cafe(r: Node3D, p: Dictionary) -> void:
	P4.sl(r, 3.94, 0.10, 3.94, M.concrete(), Vector3(0, 0.05, 0), 0.08, 0.02)
	P4.sl(r, 2.02, 0.03, 3.84, pflaster(), Vector3(0.93, 0.108, 0), 0.05, 0.005).set_meta("nowear", true)
	# Haus: hinten Putz, vorn große Scheiben in Holzrahmen
	P4.sl(r, 1.70, 1.62, 3.74, P9.putz(), Vector3(-1.05, 0.91, 0), 0.06, 0.03)
	P4.sl(r, 1.92, 0.10, 3.92, P4.dk(), Vector3(-1.02, 1.77, 0), 0.08, 0.025)
	P4.sl(r, 0.10, 1.50, 3.66, P9.bretter(), Vector3(-0.20, 0.86, 0), 0.02, 0.01)
	for i in 14:
		M.rbox(r, Vector3(0.03, 1.48, 0.05), P9.hell(), Vector3(-0.145, 0.86, -1.72 + i * 0.265), 0.008) if i < 2 or i > 11 else null
	var fe := M.emissive_unique(Color(1.0, 0.76, 0.44), 0.0)
	fe.albedo_color = Color(0.035, 0.045, 0.05)
	fe.roughness = 0.05
	p["fenster"] = fe
	for z in [-0.95, 0.95]:
		P4.off(M.rbox(r, Vector3(0.03, 0.92, 1.02), fe, Vector3(-0.150, 0.86, z), 0.01))
		for q in [-0.52, 0.0, 0.52]:
			M.rbox(r, Vector3(0.05, 0.98, 0.035), P4.dk(), Vector3(-0.140, 0.86, z + q), 0.006)
		for y in [0.37, 1.34]:
			M.rbox(r, Vector3(0.05, 0.035, 1.08), P4.dk(), Vector3(-0.140, y, z), 0.006)
		# Blumenkästen
		P4.sl(r, 0.16, 0.13, 0.96, P9.bretter(), Vector3(-0.04, 0.24, z), 0.03, 0.015)
		for k in 7:
			M.sphere(r, 0.065, M.paint([Color(0.74, 0.12, 0.16), Color(0.16, 0.36, 0.12), Color(0.90, 0.60, 0.14)][k % 3], 0.8), Vector3(-0.04, 0.33 + 0.02 * (k % 2), z - 0.40 + k * 0.133))
	# Tür
	P4.sl(r, 0.05, 1.16, 0.56, P4.dk(), Vector3(-0.140, 0.69, 0), 0.02, 0.01)
	P4.off(M.rbox(r, Vector3(0.02, 1.02, 0.42), fe, Vector3(-0.112, 0.70, 0), 0.01))
	M.rbox(r, Vector3(0.03, 0.22, 0.02), P4.brass(), Vector3(-0.095, 0.66, 0.16), 0.005)
	_markise(r, Vector3(-0.13, 1.55, 0), 3.66, 0.86, Color(0.62, 0.16, 0.12), 13)
	# Leuchtschrift mit Tasse auf dem Dach
	var sm := M.emissive_unique(Color(1.0, 0.62, 0.26), 1.6)
	p["schrift"] = sm
	var tx := TextMesh.new()
	tx.text = "Café"
	tx.font_size = 32
	tx.pixel_size = 0.0128
	tx.depth = 0.05
	tx.curve_step = 1.0
	var tn := M.add(r, tx, sm, Vector3(-0.16, 2.08, 0.10), Vector3(0, PI * 0.5, 0), false)
	tn.set_meta("nowear", true)
	for z in [-0.45, 0.65]:
		M.rbox(r, Vector3(0.03, 0.26, 0.03), P4.dk(), Vector3(-0.20, 1.90, z), 0.006)
	# Tasse
	var tp := Vector3(-0.16, 1.98, 0.86)
	M.turned(r, "p11_tasse", [[0.0, 0.0], [0.09, 0.0], [0.13, 0.05], [0.155, 0.17], [0.150, 0.20], [0.135, 0.17], [0.0, 0.04]], M.paint(Color(0.90, 0.89, 0.86), 0.3), tp)
	M.ring(r, 0.055, 0.014, M.paint(Color(0.90, 0.89, 0.86), 0.3), tp + Vector3(0, 0.10, 0.17), Vector3(0, 0, PI * 0.5))
	p["steam"] = M.particles(r, tp + Vector3(0, 0.20, 0), "steam")
	p["steam"].amount = 5
	p["steam"].scale_amount_min = 0.12
	p["steam"].scale_amount_max = 0.22
	p["steam"].initial_velocity_min = 0.18
	p["steam"].initial_velocity_max = 0.3
	# Schornstein
	P4.sl(r, 0.22, 0.42, 0.22, M.masonry(), Vector3(-1.55, 2.00, -1.40), 0.02, 0.01)
	# drei Tische
	var rot := [Color(0.62, 0.16, 0.12), Color(0.12, 0.36, 0.42), Color(0.62, 0.16, 0.12)]
	for i in 3:
		var t: Vector2 = ORT.TISCHE[i]
		var o := Vector3(t.x, 0.12, t.y)
		P4.cy(r, 0.23, 0.23, 0.022, P9.hell(), o + Vector3(0, 0.375, 0))
		P4.cy(r, 0.014, 0.014, 0.36, P4.steel(), o + Vector3(0, 0.18, 0))
		P4.cy(r, 0.11, 0.13, 0.02, P4.dk(), o + Vector3(0, 0.01, 0))
		_schirm(r, o, rot[i])
		for s in [-1.0, 1.0]:
			_stuhl(r, o + Vector3(0, 0, 0.40 * s), s * PI * 0.5, Color(0.80, 0.78, 0.72))
			P4.cy(r, 0.026, 0.022, 0.04, M.paint(Color(0.92, 0.91, 0.88), 0.3), o + Vector3(0.03, 0.405, 0.12 * s))
		_stuhl(r, o + Vector3(0.42, 0, 0), PI, Color(0.80, 0.78, 0.72))
	p["light"] = M.light(r, Vector3(0.7, 1.3, 0), Color(1.0, 0.76, 0.46), 4.5)


# ---------------------------------------------------------------- Marktplatz
static func markt(r: Node3D, p: Dictionary) -> void:
	P4.sl(r, 4.96, 0.08, 4.96, M.concrete(), Vector3(0, 0.04, 0), 0.12, 0.02)
	P4.sl(r, 4.84, 0.03, 4.84, pflaster(), Vector3(0, 0.085, 0), 0.10, 0.006).set_meta("nowear", true)
	var farben := [Color(0.62, 0.14, 0.11), Color(0.10, 0.36, 0.22), Color(0.12, 0.26, 0.52), Color(0.80, 0.50, 0.10)]
	var ware := [[Color(0.86, 0.30, 0.06), Color(0.72, 0.10, 0.08), Color(0.20, 0.44, 0.12)], [Color(0.90, 0.72, 0.24), Color(0.70, 0.46, 0.20), Color(0.84, 0.60, 0.30)], [Color(0.24, 0.40, 0.70), Color(0.74, 0.70, 0.60), Color(0.60, 0.20, 0.32)], [Color(0.62, 0.24, 0.62), Color(0.92, 0.88, 0.80), Color(0.92, 0.52, 0.20)]]
	var i := 0
	for s in [-1.0, 1.0]:
		for x in [-1.25, 1.25]:
			var n := Node3D.new()
			n.position = Vector3(x, 0.10, s * 1.98)
			n.rotation.y = s * PI * 0.5          # +X des Stands zeigt zur Gasse
			r.add_child(n)
			_stand(n, farben[i], ware[i], i)
			i += 1
	# Lichterketten zwischen vier Masten
	var gm := M.emissive_unique(Color(1.0, 0.78, 0.42), 0.6)
	p["glow_mat"] = gm
	var eck := [Vector3(-2.3, 2.05, -1.15), Vector3(2.3, 2.05, -1.15), Vector3(2.3, 2.05, 1.15), Vector3(-2.3, 2.05, 1.15)]
	for e: Vector3 in eck:
		P4.cy(r, 0.026, 0.034, 2.0, P9.bretter(), Vector3(e.x, 1.08, e.z))
	for k in [[0, 2], [1, 3], [0, 1], [2, 3]]:
		var a: Vector3 = eck[k[0]]
		var b: Vector3 = eck[k[1]]
		var pts := []
		for q in 11:
			var t := q / 10.0
			var o := a.lerp(b, t) + Vector3(0, -0.34 * 4.0 * t * (1.0 - t), 0)
			pts.append(o)
			if q > 0 and q < 10:
				P4.off(M.sphere(r, 0.032, gm, o + Vector3(0, -0.035, 0)))
		M.tube(r, pts, 0.005, P4.hose())
	p["light"] = M.light(r, Vector3(0, 1.6, 0), Color(1.0, 0.80, 0.50), 5.5)


static func _stand(n: Node3D, c: Color, w: Array, nr: int) -> void:
	for x in [-0.36, 0.36]:
		for z in [-0.84, 0.84]:
			M.rbox(n, Vector3(0.045, 1.40 if x < 0.0 else 1.18, 0.045), P9.bretter(), Vector3(x, 0.70 if x < 0.0 else 0.59, z), 0.008)
	_markise(n, Vector3(-0.44, 1.46, 0), 1.86, 1.02, c, 8)
	# Tresen mit schräger Auslage und Kisten
	P4.sl(n, 0.50, 0.40, 1.62, P9.hell(), Vector3(0.10, 0.22, 0), 0.02, 0.012)
	for k in 3:
		var z := -0.52 + k * 0.52
		var q := Node3D.new()
		q.position = Vector3(0.12, 0.47, z)
		q.rotation.z = -0.22
		n.add_child(q)
		P4.sl(q, 0.46, 0.03, 0.46, P9.bretter(), Vector3.ZERO, 0.01, 0.006)
		for s in [-1, 1]:
			M.rbox(q, Vector3(0.46, 0.09, 0.022), P9.bretter(), Vector3(0, 0.04, s * 0.22), 0.004)
			M.rbox(q, Vector3(0.022, 0.09, 0.44), P9.bretter(), Vector3(s * 0.22, 0.04, 0), 0.004)
		var fa := M.paint(w[k], 0.55)
		for u in 16:
			M.sphere(q, 0.052, fa, Vector3(-0.150 + (u % 4) * 0.100, 0.055 + 0.012 * ((u * 7 + nr) % 3), -0.150 + (u / 4) * 0.100), Vector3(1, 0.9, 1))
	# Kisten dahinter
	for k in 2:
		P4.sl(n, 0.30, 0.24, 0.40, P9.bretter(), Vector3(-0.30, 0.12 + 0.0 * k, -0.45 + k * 0.86), 0.02, 0.01)


# ---------------------------------------------------------------- Bewegung
static func update(p: Dictionary, b, dt: float, night: float) -> void:
	var strom: float = 1.0 if b.power_sat > 0.3 else 0.0
	match b.type:
		"car_park":
			var da: int = b.n - int(p.get("weg", 0))
			for i in p["autos"].size():
				p["autos"][i].visible = i < da
			p["glow_mat"].emission_energy_multiplier = 3.0 * night * strom
			p["light"].light_energy = 1.6 * night * strom
		"bus_depot":
			var da: int = b.n - int(p.get("weg", 0))
			for i in p["busse"].size():
				p["busse"][i].visible = i < da
			p["glow_mat"].emission_energy_multiplier = (0.4 + 2.6 * night) * strom
			p["fenster"].emission_energy_multiplier = 1.8 * night * strom
			p["light"].light_energy = 1.6 * night * strom
		"bus_stop":
			p["glow_mat"].emission_energy_multiplier = 3.0 * night * strom
			p["light"].light_energy = 1.3 * night * strom
		"park":
			p["glow_mat"].emission_energy_multiplier = 3.2 * night
			p["light"].light_energy = 1.5 * night
		"cafe":
			p["fenster"].emission_energy_multiplier = strom * 2.4 * night
			p["schrift"].emission_energy_multiplier = strom * (0.9 + 2.0 * night)
			p["steam"].emitting = strom > 0.0
			p["light"].light_energy = 1.7 * night * strom
		"market":
			p["glow_mat"].emission_energy_multiplier = 0.4 + 3.2 * night
			p["light"].light_energy = 1.7 * night
		"car":
			fahren(p, 0.0, dt, 0.0, false)

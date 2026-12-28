extends RefCounted
## Modelle für den Fernverkehr: Magnetbahn (Stütze, Güterbahnhof, Lok, Wagen), LKW mit Station, Drohne mit Hafen.
## Vorderseite zeigt nach +X. Fahrzeuge stehen mit y = 0 auf Fahrbalken, Boden bzw. Landeplatz.

const M := preload("res://scripts/view3d/mat.gd")
const G := preload("res://scripts/view3d/meshgen.gd")
const SF := preload("res://scripts/view3d/scifi.gd")
const F := preload("res://scripts/view3d/f2100.gd")
const P4 := preload("res://scripts/view3d/pack4.gd")
const LAGER := preload("res://scripts/view3d/lager3d.gd")
const Gleis := preload("res://scripts/fern/gleis.gd")
const BK := preload("res://scripts/view3d/bake.gd")
const CYAN := P4.CYAN
const ORANGE := P4.ORANGE
const X90 := P4.X90
const Z90 := P4.Z90

const TYPES := ["rail_pylon", "rail_station", "truck_station", "drone_port"]
const BALKEN_H := 0.34
const BALKEN_B := 0.56
const HAFEN_H := 0.62            # Höhe des Landeplatzes im Modellmaß


static func build(type: String, r: Node3D, p: Dictionary) -> void:
	match type:
		"rail_pylon": pylon(r, p)
		"rail_station": bahnhof(r, p)
		"truck_station": lkw_station(r, p)
		"drone_port": hafen(r, p)
	p["status"] = M.at(r, {"rail_pylon": Gleis.hoehe() + 0.6, "rail_station": 4.0, "truck_station": 2.9, "drone_port": 2.0}[type])


static func _weiss() -> Material: return P4.light_hull()


## Fahrzeugmodell als Kopie einer Vorlage
static func fahrzeug(art: String) -> Dictionary:
	var key := "FERN_" + art
	if not BK.has(key):
		var r := Node3D.new()
		var p := {"root": r}
		match art:
			"lok": lok(r, p)
			"wagen": wagen(r, p)
			"lkw": lkw(r, p)
			"drohne": drohne(r, p)
		BK.store(key, p)
	return BK.instance(key)


# ---------------------------------------------------------------- Magnetbahn
static func pylon(r: Node3D, p: Dictionary) -> void:
	var h := Gleis.hoehe()
	var sp := Gleis.SPUR
	M.turned(r, "p6_fuss", [[0.0, 0.0], [0.46, 0.0], [0.48, 0.03], [0.48, 0.16], [0.40, 0.22], [0.30, 0.26], [0.0, 0.26]], M.concrete())
	P4.bolts(r, 0.40, 10, Vector3(0, 0.20, 0), Vector3.ZERO, 0.026)
	var k := Node3D.new()
	r.add_child(k)
	p["mast"] = k
	# schlanker Schaft, oben zu zwei Armen geschwungen (Arme liegen quer = lokale X-Achse)
	M.add(k, G.cached("p6_schaft%.1f" % h, func(): return G.with_tangents(G.loft([
		[Vector3(0, 0.20, 0), Vector3(0.27, 0, 0), Vector3(0, 0, 0.25), 4.0],
		[Vector3(0, h * 0.35, 0), Vector3(0.21, 0, 0), Vector3(0, 0, 0.21), 4.0],
		[Vector3(0, h * 0.72, 0), Vector3(0.20, 0, 0), Vector3(0, 0, 0.19), 4.0],
		[Vector3(0, h - 0.62, 0), Vector3(0.30, 0, 0), Vector3(0, 0, 0.19), 4.0],
		[Vector3(0, h - 0.46, 0), Vector3(0.48, 0, 0), Vector3(0, 0, 0.19), 4.0]], 32, true, true))), _weiss())
	for s in [-1, 1]:
		M.taper(k, [Vector3(s * 0.18, h - 0.98, 0), Vector3(s * 0.52, h - 0.62, 0), Vector3(s * sp, h - 0.47, 0), Vector3(s * (sp + 0.22), h - 0.46, 0)], 0.15, [1.1, 1.05, 0.85, 0.35], _weiss())
		P4.sl(k, 0.66, 0.12, 0.46, P4.dk(), Vector3(s * sp, h - BALKEN_H - 0.05, 0), 0.08, 0.03)
		P4.off(M.rbox(k, Vector3(0.34, 0.02, 0.012), M.emissive(CYAN, 2.0), Vector3(s * 0.62, h - 0.70, 0.150), 0.004, Vector3(0, 0, s * 0.42)))
	P4.sl(k, 2.0 * sp + 0.2, 0.10, 0.30, P4.hull(), Vector3(0, h - 0.42, 0), 0.06, 0.03)
	for y in [0.55, 0.72, 0.89]:
		P4.sl(k, 0.52, 0.07, 0.50, P4.yel(), Vector3(0, y, 0), 0.20, 0.01)
	P4.sl(k, 0.26, 0.40, 0.10, P4.hull(), Vector3(0, 1.35, 0.23), 0.04, 0.02)
	P4.off(M.sphere(k, 0.022, M.emissive(Color(0.3, 1.0, 0.4), 2.2), Vector3(0.07, 1.47, 0.285)))


## Bodenplatte in der Größe der Stellfläche, damit Förderbänder ohne Lücke heranreichen
static func _platte(r: Node3D, felder: Vector2i, h: float) -> void:
	var g := Vector2(Data.BIG[felder.x], Data.BIG[felder.y]) / 1.5 if Data.big else Vector2(felder)
	F.plate(r, g.x - 0.05, g.y - 0.05, h)


## Güterbahnhof: unten Lager und Bandanschlüsse, oben Bahnsteig mit Portalkran über beiden Gleisen
static func bahnhof(r: Node3D, p: Dictionary) -> void:
	var k := 1.5 if Data.big else 1.0
	var h := Gleis.hoehe() / k
	var sp := Gleis.SPUR / k
	_platte(r, Vector2i(4, 3), 0.14)
	# Lagerhalle im Erdgeschoss
	P4.sl(r, 3.1, h - 1.05, 2.1, P4.hull(), Vector3(0, 0.14 + (h - 1.05) * 0.5, 0), 0.16, 0.05)
	for s in [-1, 1]:
		LAGER.blech(r, 2.7, h - 1.50, M.paint(Color(0.07, 0.24, 0.42), 0.42), Vector3(0, 0.36, s * 1.06), 0.0 if s > 0 else PI)
		for x in [-1.2, 0.0, 1.2]:
			# Bandöffnungen mit Gummilamellen
			P4.sl(r, 0.74, 0.52, 0.12, P4.dk(), Vector3(x, 0.40, s * 1.10), 0.05, 0.02)
			for i in 6:
				M.rbox(r, Vector3(0.085, 0.36, 0.015), P4.hose(), Vector3(x - 0.24 + i * 0.096, 0.36, s * 1.170), 0.004)
			P4.sl(r, 0.80, 0.06, 0.10, P4.yel(), Vector3(x, 0.69, s * 1.13), 0.02, 0.012)
	for s in [-1, 1]:
		P4.sl(r, 0.12, 0.60, 1.0, P4.dk(), Vector3(s * 1.60, 0.44, 0), 0.05, 0.02)
		for i in 8:
			M.rbox(r, Vector3(0.015, 0.42, 0.105), P4.hose(), Vector3(s * 1.668, 0.38, -0.40 + i * 0.114), 0.004)
	# Bahnsteigdecke auf Stützen
	var y := h - 0.62
	P4.sl(r, 3.96, 0.16, 2.90, _weiss(), Vector3(0, y, 0), 0.14, 0.04)
	P4.sl(r, 3.98, 0.05, 2.92, P4.yel(), Vector3(0, y - 0.09, 0), 0.14, 0.015)
	for x in [-1.72, 1.72]:
		for z in [-1.22, 1.22]:
			M.taper(r, [Vector3(x, 0.14, z), Vector3(x, y - 0.06, z)], 0.095, [1.35, 0.95], _weiss())
	for s in [-1, 1]:
		SF.railing(r, Vector3(-1.9, y + 0.08, s * 1.40), Vector3(1.9, y + 0.08, s * 1.40), 0.24)
		for q in [-1, 1]:
			P4.sl(r, 0.30, 0.22, 0.42, P4.dk(), Vector3(q * 1.3, h - BALKEN_H / k - 0.11, s * sp), 0.05, 0.02)
	# Portalkran fährt längs über beide Gleise
	var kr := Node3D.new()
	r.add_child(kr)
	p["kran"] = kr
	var kh := h + 1.02
	for s in [-1, 1]:
		F.beam(r, Vector3(-1.85, y + 0.12, s * 1.27), Vector3(1.85, y + 0.12, s * 1.27), 0.05, P4.steel())
		M.taper(kr, [Vector3(-0.24, y + 0.14, s * 1.27), Vector3(-0.10, kh, s * 1.24)], 0.06, [1.2, 0.9], P4.yel())
		M.taper(kr, [Vector3(0.24, y + 0.14, s * 1.27), Vector3(0.10, kh, s * 1.24)], 0.06, [1.2, 0.9], P4.yel())
		P4.sl(kr, 0.66, 0.12, 0.16, P4.dk(), Vector3(0, y + 0.17, s * 1.27), 0.04, 0.02)
	P4.sl(kr, 0.30, 0.20, 2.68, P4.yel(), Vector3(0, kh + 0.04, 0), 0.05, 0.03)
	var ka := Node3D.new()
	ka.position = Vector3(0, kh, sp)
	kr.add_child(ka)
	p["katze"] = ka
	P4.sl(ka, 0.44, 0.18, 0.40, _weiss(), Vector3(0, 0.20, 0), 0.05, 0.03)
	for x in [-0.12, 0.12]:
		P4.cy(ka, 0.012, 0.012, 0.34, P4.black(), Vector3(x, -0.18, 0))
	P4.sl(ka, 0.52, 0.07, 0.34, P4.dk(), Vector3(0, -0.36, 0), 0.04, 0.02)
	# Leitstand und Signal
	P4.sl(r, 0.62, 0.62, 0.50, _weiss(), Vector3(-1.52, y + 0.39, 0.0), 0.08, 0.04)
	P4.off(M.rbox(r, Vector3(0.02, 0.26, 0.40), F.glass(Color(0.4, 0.8, 1.0), 0.35), Vector3(-1.205, y + 0.46, 0), 0.01))
	M.tube(r, [Vector3(-1.62, y + 0.7, 0.12), Vector3(-1.62, y + 1.35, 0.12)], 0.02, P4.steel())
	P4.off(M.sphere(r, 0.04, M.emissive(Color(1.0, 0.2, 0.1), 2.6), Vector3(-1.62, y + 1.38, 0.12)))
	var l := M.emissive_unique(Color(0.3, 1.0, 0.4), 2.2)
	for s in [-1, 1]:
		P4.off(M.rbox(r, Vector3(3.2, 0.035, 0.014), l, Vector3(0, y, s * 1.457), 0.004))
	p["lamp"] = l
	F.stairs(r, Vector3(1.55, 0.14, 1.30), 0.0, 3, 0.4)
	SF.display(r, Vector3(-1.45, 1.0, 1.10), 0.0, 0.42, 0.26)


static func lok(r: Node3D, p: Dictionary) -> void:
	# stromlinienförmiger Rumpf, flache Nase nach vorn
	M.add(r, G.cached("p6_lok", func(): return G.with_tangents(G.tube_x([
		[-1.52, 0.30, 0.52, 0.66, 4.0], [-1.48, 0.50, 0.62, 0.66, 4.0], [-1.30, 0.55, 0.67, 0.66, 4.2], [0.10, 0.55, 0.67, 0.66, 4.2],
		[0.62, 0.50, 0.66, 0.61, 3.6], [1.05, 0.36, 0.60, 0.47, 3.0], [1.38, 0.21, 0.48, 0.32, 2.6], [1.56, 0.09, 0.32, 0.22, 2.4], [1.62, 0.02, 0.18, 0.19, 2.2]], 44))), _weiss())
	# dunkle Frontscheibe, umlaufend
	M.add(r, G.cached("p6_loks", func(): return G.with_tangents(G.tube_x([
		[0.42, 0.02, 0.56, 0.98, 3.6], [0.46, 0.18, 0.685, 0.98, 3.6], [0.80, 0.19, 0.655, 0.835, 3.4], [1.05, 0.155, 0.605, 0.705, 3.0], [1.25, 0.10, 0.505, 0.595, 2.8], [1.36, 0.02, 0.34, 0.545, 2.6]], 40))), P4.black())
	# goldener Zierstreifen und Schürzen, die den Balken umgreifen
	for s in [-1, 1]:
		P4.sl(r, 2.3, 0.07, 0.03, M.paint(Color(0.95, 0.62, 0.12), 0.3), Vector3(-0.28, 0.44, s * 0.668), 0.012, 0.008)
		P4.sl(r, 2.5, 0.42, 0.15, P4.dk(), Vector3(-0.15, -0.02, s * 0.42), 0.05, 0.04)
		P4.off(M.rbox(r, Vector3(2.2, 0.03, 0.012), M.emissive(CYAN, 2.4), Vector3(-0.15, -0.15, s * 0.498), 0.004))
		for x in [-1.05, -0.72, -0.39]:
			P4.vent(r, Vector3(x, 0.84, s * 0.665), 0.0 if s > 0 else PI, 0.24, 0.20, 5)
	P4.sl(r, 2.4, 0.10, 0.90, P4.dk(), Vector3(-0.2, 0.10, 0), 0.05, 0.03)
	P4.sl(r, 0.90, 0.08, 0.52, P4.hull(), Vector3(-0.72, 1.23, 0), 0.08, 0.03)
	for x in [-1.0, -0.72, -0.44]:
		P4.cy(r, 0.12, 0.12, 0.05, P4.dk(), Vector3(x, 1.28, 0))
	var lm := M.emissive_unique(Color(1.0, 0.95, 0.82), 1.5)
	for s in [-1, 1]:
		P4.off(P4.sl(r, 0.10, 0.045, 0.20, lm, Vector3(1.40, 0.36, s * 0.30), 0.02, 0.012, Vector3(0, -s * 0.55, -0.35)))
		P4.off(M.rbox(r, Vector3(0.02, 0.07, 0.16), M.emissive(Color(1.0, 0.08, 0.05), 2.0), Vector3(-1.53, 0.70, s * 0.34), 0.006))
	p["lamp"] = lm
	p["light"] = M.light(r, Vector3(2.4, 0.5, 0), Color(1.0, 0.95, 0.85), 5.0)
	P4.sl(r, 0.20, 0.14, 0.34, P4.steel(), Vector3(-1.60, 0.16, 0), 0.03, 0.02)


static func wagen(r: Node3D, p: Dictionary) -> void:
	P4.sl(r, 2.78, 0.13, 1.16, P4.hull(), Vector3(0, 0.12, 0), 0.07, 0.04)
	for s in [-1, 1]:
		P4.sl(r, 2.3, 0.40, 0.14, P4.dk(), Vector3(0, -0.04, s * 0.42), 0.05, 0.04)
		P4.off(M.rbox(r, Vector3(1.9, 0.026, 0.012), M.emissive(CYAN, 2.2), Vector3(0, -0.16, s * 0.493), 0.004))
		P4.sl(r, 2.7, 0.05, 0.05, P4.yel(), Vector3(0, 0.17, s * 0.575), 0.015, 0.012)
	# Container in der Farbe der Ladung
	var lack := M.paint(Color(0.45, 0.47, 0.50), 0.42).duplicate()
	p["lack"] = lack
	var y := 0.20
	var h := 1.02
	for x in [-1.24, 1.24]:
		for z in [-0.50, 0.50]:
			M.rbox(r, Vector3(0.09, h, 0.09), P4.dk(), Vector3(x, y + h * 0.5, z), 0.015)
	for z in [-0.50, 0.50]:
		for yy in [y + 0.04, y + h - 0.04]:
			M.rbox(r, Vector3(2.5, 0.08, 0.08), P4.dk(), Vector3(0, yy, z), 0.015)
		LAGER.blech(r, 2.38, h - 0.14, lack, Vector3(0, y + 0.07, z * 0.96), 0.0 if z > 0 else PI)
	for x in [-1.24, 1.24]:
		for yy in [y + 0.04, y + h - 0.04]:
			M.rbox(r, Vector3(0.08, 0.08, 1.0), P4.dk(), Vector3(x, yy, 0), 0.015)
		LAGER.blech(r, 0.92, h - 0.14, lack, Vector3(x * 0.98, y + 0.07, 0), PI * 0.5 if x > 0 else -PI * 0.5)
	P4.sl(r, 2.42, 0.05, 0.96, lack, Vector3(0, y + h - 0.03, 0), 0.03, 0.015)
	for k in 9:
		M.rbox(r, Vector3(0.05, 0.03, 0.86), lack, Vector3(-1.04 + k * 0.26, y + h + 0.005, 0), 0.01)
	P4.sl(r, 0.24, 0.12, 0.28, P4.steel(), Vector3(-1.46, 0.10, 0), 0.03, 0.02)
	P4.sl(r, 0.24, 0.12, 0.28, P4.steel(), Vector3(1.46, 0.10, 0), 0.03, 0.02)
	var bild := []
	for s in [-1, 1]:
		var sp := Sprite3D.new()
		sp.position = Vector3(0, y + h * 0.52, s * 0.555)
		sp.rotation.y = 0.0 if s > 0 else PI
		sp.pixel_size = 0.0042
		sp.shaded = true
		sp.double_sided = false
		r.add_child(sp)
		bild.append(sp)
	p["bild"] = bild


# ---------------------------------------------------------------- LKW
static func _rad(p: Node3D, pos: Vector3, rad := 0.33, b := 0.26) -> Node3D:
	var w := Node3D.new()
	w.position = pos
	p.add_child(w)
	M.turned(w, "p6_reif%.2f" % rad, [[rad * 0.55, -b * 0.5], [rad * 0.86, -b * 0.5], [rad * 0.98, -b * 0.36], [rad, -b * 0.2], [rad, b * 0.2], [rad * 0.98, b * 0.36], [rad * 0.86, b * 0.5], [rad * 0.55, b * 0.5]], M.rubber(), Vector3.ZERO, X90)
	for i in 14:
		var a := i * TAU / 14.0
		M.rbox(w, Vector3(0.05, 0.045, b * 0.94), M.rubber(), Vector3(cos(a), sin(a), 0) * rad, 0.01, Vector3(0, 0, a))
	P4.cy(w, rad * 0.56, rad * 0.56, b * 0.9, P4.steel(), Vector3.ZERO, X90)
	for s in [-1, 1]:
		P4.cy(w, rad * 0.24, rad * 0.24, 0.05, P4.yel(), Vector3(0, 0, s * b * 0.46), X90)
		for i in 5:
			var a := i * TAU / 5.0
			P4.cy(w, 0.02, 0.02, 0.03, P4.dk(), Vector3(cos(a) * rad * 0.40, sin(a) * rad * 0.40, s * b * 0.47), X90)
	return w


static func lkw(r: Node3D, p: Dictionary) -> void:
	var gelb := M.paint(Color(0.92, 0.52, 0.04), 0.34)
	# Rahmen
	P4.sl(r, 3.0, 0.16, 0.74, P4.dk(), Vector3(-0.05, 0.52, 0), 0.06, 0.04)
	var rad := []
	for x in [-1.16, -0.42, 1.06]:
		for s in [-1, 1]:
			rad.append(_rad(r, Vector3(x, 0.34, s * 0.58)))
			M.tube(r, [Vector3(x, 0.44, s * 0.20), Vector3(x, 0.35, s * 0.48)], 0.05, P4.steel())
			P4.sl(r, 0.78, 0.05, 0.32, gelb, Vector3(x, 0.735, s * 0.58), 0.03, 0.02)
	p["rad"] = rad
	# Kopf ohne Fahrerhaus: Sensorkanzel
	M.add(r, G.cached("p6_lkwk", func(): return G.with_tangents(G.tube_x([
		[0.62, 0.30, 0.52, 0.94, 4.0], [0.66, 0.38, 0.60, 0.94, 4.0], [1.10, 0.38, 0.62, 0.94, 4.0], [1.40, 0.31, 0.60, 0.88, 3.6], [1.60, 0.20, 0.54, 0.80, 3.2], [1.66, 0.10, 0.46, 0.76, 3.0]], 40))), gelb)
	M.add(r, G.cached("p6_lkws", func(): return G.with_tangents(G.tube_x([
		[1.05, 0.02, 0.56, 1.14, 3.6], [1.08, 0.19, 0.640, 1.14, 3.6], [1.40, 0.18, 0.620, 1.03, 3.4], [1.60, 0.12, 0.560, 0.92, 3.2], [1.675, 0.03, 0.46, 0.88, 3.0]], 36))), P4.black())
	P4.off(M.rbox(r, Vector3(0.02, 0.025, 0.62), M.emissive(CYAN, 2.6), Vector3(1.690, 0.80, 0), 0.005))
	var lm := M.emissive_unique(Color(1.0, 0.94, 0.8), 1.4)
	for s in [-1, 1]:
		P4.off(P4.sl(r, 0.05, 0.10, 0.15, lm, Vector3(1.63, 0.70, s * 0.36), 0.02, 0.015))
		P4.off(M.rbox(r, Vector3(0.02, 0.07, 0.16), M.emissive(Color(1.0, 0.08, 0.05), 1.8), Vector3(-1.60, 0.62, s * 0.36), 0.006))
	p["lamp"] = lm
	p["light"] = M.light(r, Vector3(2.5, 0.6, 0), Color(1.0, 0.93, 0.8), 4.5)
	P4.sl(r, 0.16, 0.16, 1.10, P4.dk(), Vector3(1.60, 0.46, 0), 0.05, 0.04)
	M.tube(r, [Vector3(0.86, 1.30, -0.30), Vector3(0.86, 1.62, -0.30)], 0.014, P4.steel())
	P4.cy(r, 0.10, 0.12, 0.09, P4.dk(), Vector3(0.94, 1.36, 0.12))
	var rl := M.emissive_unique(Color(1.0, 0.55, 0.08), 0.0)
	P4.off(P4.cy(r, 0.055, 0.055, 0.10, rl, Vector3(0.86, 1.66, -0.30)))
	p["rund"] = rl
	# Ladung: Container mit Farbe
	var lack := M.paint(Color(0.45, 0.47, 0.50), 0.42).duplicate()
	p["lack"] = lack
	var y := 0.72
	var h := 0.92
	for x in [-1.52, 0.50]:
		for z in [-0.54, 0.54]:
			M.rbox(r, Vector3(0.085, h, 0.085), P4.dk(), Vector3(x, y + h * 0.5, z), 0.014)
		for yy in [y + 0.04, y + h - 0.04]:
			M.rbox(r, Vector3(0.075, 0.075, 1.08), P4.dk(), Vector3(x, yy, 0), 0.014)
		LAGER.blech(r, 1.0, h - 0.14, lack, Vector3(x + (0.02 if x < 0 else -0.02), y + 0.07, 0), PI * 0.5 if x > 0 else -PI * 0.5)
	for z in [-0.54, 0.54]:
		for yy in [y + 0.04, y + h - 0.04]:
			M.rbox(r, Vector3(2.04, 0.075, 0.075), P4.dk(), Vector3(-0.51, yy, z), 0.014)
		LAGER.blech(r, 1.94, h - 0.14, lack, Vector3(-0.51, y + 0.07, z * 0.965), 0.0 if z > 0 else PI)
	P4.sl(r, 1.96, 0.05, 1.04, lack, Vector3(-0.51, y + h - 0.03, 0), 0.03, 0.015)
	var bild := []
	for s in [-1, 1]:
		var sp := Sprite3D.new()
		sp.position = Vector3(-0.51, y + h * 0.52, s * 0.60)
		sp.rotation.y = 0.0 if s > 0 else PI
		sp.pixel_size = 0.0038
		sp.shaded = true
		sp.double_sided = false
		r.add_child(sp)
		bild.append(sp)
	p["bild"] = bild


## LKW-Station: Laderampe unter einem Dach, Lager dahinter
static func lkw_station(r: Node3D, p: Dictionary) -> void:
	_platte(r, Vector2i(3, 3), 0.12)
	P4.sl(r, 1.62, 1.34, 2.66, P4.hull(), Vector3(-0.56, 0.78, 0), 0.12, 0.05)
	for s in [-1, 1]:
		LAGER.blech(r, 1.30, 0.70, M.paint(Color(0.86, 0.46, 0.04), 0.42), Vector3(-0.56, 0.70, s * 1.335), 0.0 if s > 0 else PI)
		P4.sl(r, 0.66, 0.50, 0.10, P4.dk(), Vector3(-0.56, 0.37, s * 1.36), 0.04, 0.02)
		for i in 5:
			M.rbox(r, Vector3(0.09, 0.34, 0.014), P4.hose(), Vector3(-0.76 + i * 0.10, 0.33, s * 1.418), 0.004)
	P4.sl(r, 0.10, 0.50, 1.7, P4.dk(), Vector3(-1.38, 0.37, 0), 0.04, 0.02)
	for i in 14:
		M.rbox(r, Vector3(0.014, 0.34, 0.10), P4.hose(), Vector3(-1.437, 0.33, -0.72 + i * 0.111), 0.004)
	P4.sl(r, 1.70, 0.08, 2.74, P4.yel(), Vector3(-0.56, 1.47, 0), 0.13, 0.02)
	# Rampe und Tor
	P4.sl(r, 0.98, 0.42, 2.10, M.concrete(), Vector3(0.70, 0.33, 0), 0.05, 0.03)
	for z in [-0.52, 0.52]:
		P4.sl(r, 0.08, 0.86, 0.86, P4.black(), Vector3(0.262, 0.98, z), 0.05, 0.02)
		for i in 5:
			M.rbox(r, Vector3(0.02, 0.13, 0.78), P4.steel(), Vector3(0.305, 0.66 + i * 0.155, z), 0.012)
		P4.off(M.rbox(r, Vector3(0.014, 0.03, 0.80), M.emissive(CYAN, 2.0), Vector3(0.312, 1.44, z), 0.004))
		P4.cy(r, 0.07, 0.07, 0.34, M.rubber(), Vector3(1.22, 0.36, z * 1.7), X90)
	for i in 9:
		M.rbox(r, Vector3(0.012, 0.09, 0.12), P4.yel() if i % 2 == 0 else P4.black(), Vector3(1.194, 0.48, -0.96 + i * 0.24), 0.003)
	# Dach
	for z in [-1.18, 1.18]:
		M.taper(r, [Vector3(1.30, 0.12, z), Vector3(1.24, 1.96, z)], 0.055, [1.3, 0.9], _weiss())
		M.taper(r, [Vector3(1.24, 1.96, z), Vector3(-0.30, 2.18, z)], 0.05, [0.9, 1.1], _weiss())
	P4.sl(r, 1.96, 0.06, 2.72, _weiss(), Vector3(0.44, 2.12, 0), 0.10, 0.02, Vector3(0, 0, -0.142))
	for z in [-0.6, 0.0, 0.6]:
		P4.off(M.rbox(r, Vector3(0.90, 0.02, 0.06), M.emissive(Color(1.0, 0.93, 0.78), 1.6), Vector3(0.60, 2.06, z), 0.006, Vector3(0, 0, -0.142)))
	# Verladearm an der Decke
	var ka := Node3D.new()
	ka.position = Vector3(0.75, 1.94, 0)
	r.add_child(ka)
	p["katze"] = ka
	P4.sl(ka, 0.30, 0.12, 0.34, P4.yel(), Vector3.ZERO, 0.04, 0.02)
	P4.cy(ka, 0.03, 0.03, 0.40, P4.steel(), Vector3(0, -0.22, 0))
	P4.sl(ka, 0.40, 0.06, 0.40, P4.dk(), Vector3(0, -0.44, 0), 0.04, 0.02)
	P4.column(r, Vector3(-1.05, 1.50, -0.78), 0.26, 0.62, P4.light_hull())
	P4.column(r, Vector3(-1.05, 1.50, -0.14), 0.26, 0.62, P4.light_hull())
	SF.display(r, Vector3(0.285, 1.02, 1.16), PI * 0.5, 0.26, 0.20)
	P4.lampe(r, Vector3(1.26, 2.02, 1.18), p)


# ---------------------------------------------------------------- Drohnen
static func hafen(r: Node3D, p: Dictionary) -> void:
	_platte(r, Vector2i(3, 3), 0.12)
	M.turned(r, "p6_hafen", [[0.0, 0.0], [1.36, 0.0], [1.40, 0.04], [1.40, 0.34], [1.30, 0.44], [1.22, 0.50], [0.0, 0.50]], P4.hull(), Vector3(0, 0.12, 0))
	P4.cy(r, 1.20, 1.20, 0.02, M.paint(Color(0.10, 0.115, 0.13), 0.55), Vector3(0, 0.625, 0))
	for q in [1.12, 0.62]:
		M.ring(r, q, 0.016, M.paint(Color(0.92, 0.94, 0.95), 0.4), Vector3(0, 0.632, 0))
	for z in [-0.17, 0.17]:
		M.rbox(r, Vector3(0.50, 0.012, 0.09), M.paint(Color(0.95, 0.60, 0.08), 0.4), Vector3(0, 0.638, z), 0.003)
	M.rbox(r, Vector3(0.09, 0.012, 0.30), M.paint(Color(0.95, 0.60, 0.08), 0.4), Vector3(0, 0.638, 0), 0.003)
	var l := M.emissive_unique(CYAN, 1.8)
	for i in 12:
		var a := i * TAU / 12.0
		P4.off(P4.cy(r, 0.045, 0.055, 0.03, l, Vector3(cos(a) * 1.22, 0.64, sin(a) * 1.22)))
	p["lamp"] = l
	for k in 4:
		var q := Node3D.new()
		q.rotation.y = k * PI * 0.5
		r.add_child(q)
		P4.sl(q, 0.18, 0.40, 0.92, P4.dk(), Vector3(1.38, 0.33, 0), 0.05, 0.02)
		for i in 7:
			M.rbox(q, Vector3(0.014, 0.28, 0.11), P4.hose(), Vector3(1.476, 0.30, -0.36 + i * 0.12), 0.004)
		P4.sl(q, 0.08, 0.05, 0.96, P4.yel(), Vector3(1.43, 0.55, 0), 0.02, 0.012)
	# Windsack, Antenne und Ladesäulen in den Ecken
	for e in [[-1.22, -1.22], [1.22, 1.22]]:
		P4.sl(r, 0.34, 0.86, 0.34, _weiss(), Vector3(e[0], 0.55, e[1]), 0.06, 0.03)
		P4.off(M.rbox(r, Vector3(0.20, 0.05, 0.012), M.emissive(Color(0.3, 1.0, 0.4), 2.0), Vector3(e[0], 0.84, e[1] + 0.176), 0.004))
	M.taper(r, [Vector3(1.24, 0.12, -1.24), Vector3(1.24, 1.9, -1.24)], 0.035, [1.3, 0.8], P4.steel())
	M.taper(r, [Vector3(1.24, 1.82, -1.24), Vector3(1.02, 1.80, -1.42), Vector3(0.80, 1.74, -1.60)], 0.09, [1.0, 0.8, 0.55], M.paint(Color(1.0, 0.42, 0.10), 0.7))
	P4.console(r, Vector3(-1.20, 0.12, 1.16), 0.5)


static func drohne(r: Node3D, p: Dictionary) -> void:
	var rumpf := Node3D.new()
	rumpf.position.y = 0.62
	r.add_child(rumpf)
	p["rumpf"] = rumpf
	M.add(rumpf, G.cached("p6_dr", func(): return G.with_tangents(G.tube_x([
		[-0.62, 0.02, 0.16, 0.12, 3.0], [-0.56, 0.11, 0.26, 0.12, 3.2], [-0.20, 0.16, 0.32, 0.12, 3.4], [0.30, 0.15, 0.31, 0.11, 3.2], [0.58, 0.09, 0.22, 0.08, 2.8], [0.68, 0.02, 0.12, 0.06, 2.4]], 36))), _weiss())
	P4.off(P4.sl(rumpf, 0.20, 0.05, 0.26, P4.black(), Vector3(0.50, 0.15, 0), 0.05, 0.02, Vector3(0, 0, -0.35)))
	P4.sl(rumpf, 0.62, 0.03, 0.18, M.paint(Color(0.95, 0.62, 0.12), 0.3), Vector3(-0.12, 0.275, 0), 0.04, 0.01)
	var ro := []
	for x in [-1, 1]:
		for z in [-1, 1]:
			var e := Vector3(x * 0.80, 0.24, z * 0.78)
			M.taper(rumpf, [Vector3(x * 0.26, 0.13, z * 0.20), Vector3(x * 0.55, 0.20, z * 0.52), e], 0.045, [1.3, 1.0, 0.85], P4.dk())
			P4.cy(rumpf, 0.075, 0.085, 0.16, P4.dk(), e)
			M.ring(rumpf, 0.46, 0.028, _weiss(), e + Vector3(0, 0.06, 0))
			for k in 3:
				var a := k * TAU / 3.0
				F.beam(rumpf, e + Vector3(cos(a) * 0.07, 0.04, sin(a) * 0.07), e + Vector3(cos(a) * 0.45, 0.06, sin(a) * 0.45), 0.02, P4.dk())
			var n := Node3D.new()
			n.position = e + Vector3(0, 0.10, 0)
			rumpf.add_child(n)
			for k in 3:
				M.rbox(n, Vector3(0.42, 0.010, 0.055), P4.black(), Vector3(cos(k * TAU / 3.0), 0, sin(k * TAU / 3.0)) * 0.21, 0.004, Vector3(0.22, -k * TAU / 3.0, 0))
			P4.cy(n, 0.035, 0.035, 0.05, P4.steel(), Vector3.ZERO)
			ro.append(n)
	p["rotor"] = ro
	var bl := M.emissive_unique(Color(1.0, 0.15, 0.08), 2.0)
	P4.off(M.sphere(rumpf, 0.03, bl, Vector3(-0.60, 0.20, 0)))
	p["blink"] = bl
	P4.off(M.sphere(rumpf, 0.03, M.emissive(Color(0.2, 1.0, 0.3), 2.0), Vector3(0.80, 0.17, 0.78)))
	P4.off(M.sphere(rumpf, 0.03, M.emissive(Color(1.0, 0.2, 0.1), 2.0), Vector3(0.80, 0.17, -0.78)))
	# Kufen und Frachtkiste
	for z in [-0.42, 0.42]:
		M.tube(rumpf, [Vector3(-0.46, -0.60, z), Vector3(0.46, -0.60, z)], 0.022, P4.steel())
		for x in [-0.30, 0.30]:
			M.tube(rumpf, [Vector3(x, -0.60, z), Vector3(x * 0.8, 0.02, z * 0.55)], 0.018, P4.steel())
	var ki := Node3D.new()
	ki.position = Vector3(0, -0.28, 0)
	rumpf.add_child(ki)
	p["kiste"] = ki
	var lack := M.paint(Color(0.45, 0.47, 0.50), 0.42).duplicate()
	p["lack"] = lack
	P4.sl(ki, 0.86, 0.46, 0.60, lack, Vector3.ZERO, 0.05, 0.03)
	for x in [-0.30, 0.30]:
		P4.sl(ki, 0.07, 0.49, 0.63, P4.dk(), Vector3(x, 0, 0), 0.03, 0.015)
	var bild := []
	for s in [-1, 1]:
		var sp := Sprite3D.new()
		sp.position = Vector3(0, 0, s * 0.322)
		sp.rotation.y = 0.0 if s > 0 else PI
		sp.pixel_size = 0.0022
		sp.double_sided = false
		sp.shaded = true
		ki.add_child(sp)
		bild.append(sp)
	p["bild"] = bild


# ---------------------------------------------------------------- je Bild
static func update(p: Dictionary, b, dt: float, night: float) -> void:
	match b.type:
		"rail_pylon":
			if p.get("gl_rev", -1) != b.world.rail_rev:
				p["gl_rev"] = b.world.rail_rev
				var l: Array = b.mates()
				if not l.is_empty():
					var t: Vector3 = b.world.fern.gleis.tangente(b, l[0])
					p["mast"].rotation.y = atan2(-t.x, -t.z) + b.dir * PI * 0.5
		"rail_station", "truck_station", "drone_port":
			var an: bool = b.working
			p["an"] = move_toward(float(p.get("an", 0.0)), float(an), dt)
			var a: float = p["an"]
			if p.has("lamp"):
				p["lamp"].emission = (Color(0.3, 1.0, 0.4) if b.beladen else Color(0.25, 0.65, 1.0)) if b.network >= 0 else Color(1.0, 0.3, 0.15)
				p["lamp"].emission_energy_multiplier = 1.4 + 1.2 * night + a * 0.8 * absf(sin(b.anim * 3.0))
			if p.has("kran"):
				p["kran"].position.x = sin(b.anim * 0.7) * 1.15
				p["katze"].position.z = cos(b.anim * 0.45) * 0.72
			elif p.has("katze"):
				p["katze"].position.z = sin(b.anim * 0.9) * 0.85
				p["katze"].position.x = 0.75 + cos(b.anim * 0.7) * 0.25

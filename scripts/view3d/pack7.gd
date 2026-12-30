extends RefCounted
## Modelle fürs Endspiel: Montagemaschine Stufe 2 und 3, Laserbohrer, Startrampe mit Trägerrakete, Drohnenzentrale mit
## Baudrohne, Signaltechnik, Raketenturm, Raumstation. Vorderseite zeigt nach +X, Ursprung = Mitte der Grundfläche.

const M := preload("res://scripts/view3d/mat.gd")
const S3 := preload("res://scripts/view3d/strom3d.gd")
const SF := preload("res://scripts/view3d/scifi.gd")
const F := preload("res://scripts/view3d/f2100.gd")
const P4 := preload("res://scripts/view3d/pack4.gd")
const CYAN := P4.CYAN
const ORANGE := P4.ORANGE
const X90 := P4.X90
const Z90 := P4.Z90
const BLAU := Color(0.25, 0.55, 1.0)

const TYPES := ["assembler_2", "assembler_3", "electric_drill_2", "launch_pad", "drone_hub", "service_station", "sensor", "logic_unit", "signal_lamp", "missile_turret"]
const HOCH := {"assembler_2": 3.3, "assembler_3": 3.0, "electric_drill_2": 2.9, "launch_pad": 5.6, "drone_hub": 3.3, "service_station": 2.5, "sensor": 1.7, "logic_unit": 1.3, "signal_lamp": 2.0, "missile_turret": 2.6}
const RAMPE_Y := 0.62            # Höhe des Starttischs


static func build(type: String, r: Node3D, p: Dictionary) -> void:
	match type:
		"assembler_2": montage2(r, p)
		"assembler_3": montage3(r, p)
		"electric_drill_2": laserbohrer(r, p)
		"launch_pad": rampe(r, p)
		"drone_hub": zentrale(r, p)
		"service_station": wartung(r, p)
		"sensor": fuehler(r, p)
		"logic_unit": logik(r, p)
		"signal_lamp": leuchte(r, p)
		"missile_turret": raketenturm(r, p)
	p["status"] = M.at(r, HOCH[type])


# ---------------------------------------------------------------- Maschinen
## Stufe 2: wie die erste, aber vier Arme, blauer Lack, Kühlkreislauf und ein Brückenkran über dem Drehtisch
static func montage2(r: Node3D, p: Dictionary) -> void:
	P4.assembler(r, p)
	var lack := M.paint(Color(0.07, 0.22, 0.55), 0.34)
	var spin: Node3D = p["spin"]
	for k in [0.5, 1.5]:
		P4.arm(spin, Vector3(cos(k * PI) * 0.46, 0, sin(k * PI) * 0.46), -k * PI + PI, 0.5)
	P4.off(M.ring(r, 0.62, 0.016, M.emissive(BLAU, 2.4), Vector3(0, 1.50, 0)))
	P4.sl(r, 2.12, 0.05, 2.12, lack, Vector3(0, 1.40, 0), 0.45, 0.015)
	for z in [-1, 1]:
		P4.sl(r, 0.22, 0.34, 0.16, lack, Vector3(-0.62, 1.54, z * 1.06), 0.05, 0.03)
		P4.sl(r, 0.22, 0.34, 0.16, lack, Vector3(0.62, 1.54, z * 1.06), 0.05, 0.03)
		for x in [-1, 1]:
			M.taper(r, [Vector3(x * 0.62, 1.60, z * 1.06), Vector3(x * 0.56, 2.20, z * 1.02), Vector3(x * 0.34, 2.62, z * 0.92)], 0.055, [1.2, 1.0, 0.9], P4.light_hull())
		P4.sl(r, 0.86, 0.12, 0.14, lack, Vector3(0, 2.64, z * 0.92), 0.05, 0.03)
	for x in [-0.26, 0.26]:
		P4.sl(r, 0.08, 0.12, 1.84, P4.steel(), Vector3(x, 2.64, 0), 0.02, 0.015)
	var ka := Node3D.new()
	ka.position = Vector3(0, 2.62, 0)
	r.add_child(ka)
	P4.sl(ka, 0.66, 0.16, 0.34, P4.dk(), Vector3(0, 0.05, 0), 0.05, 0.03)
	P4.cy(ka, 0.09, 0.09, 0.30, P4.yel(), Vector3(0, 0.18, 0), X90)
	P4.cy(ka, 0.012, 0.012, 0.44, P4.black(), Vector3(0, -0.24, 0))
	M.turned(ka, "p7_mag", [[0.0, 0.0], [0.13, 0.0], [0.13, 0.05], [0.08, 0.09], [0.0, 0.12]], P4.steel(), Vector3(0, -0.54, 0))
	P4.off(M.ring(ka, 0.10, 0.012, M.emissive(BLAU, 2.6), Vector3(0, -0.535, 0)))
	p["katze"] = ka
	# Kühlkreislauf an zwei Ecken
	for s in [-1, 1]:
		var c := Vector3(s * 1.16, 0.14, -s * 1.16)
		M.turned(r, "p7_kt", [[0.0, 0.0], [0.17, 0.0], [0.19, 0.04], [0.19, 0.66], [0.15, 0.76], [0.0, 0.80]], M.paint(Color(0.80, 0.84, 0.88), 0.25), c)
		P4.off(P4.cy(r, 0.193, 0.193, 0.10, M.emissive(BLAU, 1.6), c + Vector3(0, 0.40, 0)))
		M.tube(r, [c + Vector3(0, 0.78, 0), c + Vector3(0, 1.02, 0), Vector3(s * 0.92, 1.36, -s * 0.92)], 0.040, P4.copper(), 0.12)
	(p["icon"] as Node3D).position.y = 3.0


static func montage3(r: Node3D, p: Dictionary) -> void:
	F.quantum_assembler(r, p)


static func laserbohrer(r: Node3D, p: Dictionary) -> void:
	var n := Node3D.new()
	n.rotation.y = PI * 0.5
	r.add_child(n)
	F.laser_rig(n, p)
	var g := M.emissive_unique(Color(1.0, 0.45, 0.12), 1.5)
	P4.off(P4.cy(n, 0.46, 0.46, 0.02, g, Vector3(0.15, 0.275, 0)))
	p["glut"] = g


# ---------------------------------------------------------------- Startrampe
static func rampe(r: Node3D, p: Dictionary) -> void:
	var beton := M.concrete()
	P4.platte(r, 4.94, 0.16, 4.94, beton, 0.08, 0.25, 0.04)
	P4.platte(r, 4.60, 0.10, 4.60, M.paint(Color(0.16, 0.17, 0.19), 0.8), 0.19, 0.2, 0.03)
	for k in 4:
		var q := Node3D.new()
		q.rotation.y = k * PI * 0.5
		r.add_child(q)
		if k > 0:
			P4.sl(q, 0.16, 0.012, 3.4, SF.hazard(), Vector3(2.14, 0.246, 0), 0.02, 0.004)
		else:                                   # vorne unterbrochen: dort läuft das Band hinaus
			for z in [-1.09, 1.09]:
				P4.sl(q, 0.16, 0.012, 1.2, SF.hazard(), Vector3(2.14, 0.246, z), 0.02, 0.004)
		for z in [-1.9, 1.9]:
			P4.off(P4.cy(q, 0.05, 0.06, 0.05, M.emissive(Color(1.0, 0.75, 0.35), 2.2), Vector3(2.16, 0.26, z)))
	# Starttisch mit Flammschacht
	M.turned(r, "p7_tisch", [[0.62, 0.0], [1.24, 0.0], [1.28, 0.05], [1.20, 0.30], [1.02, 0.40], [0.72, 0.42], [0.62, 0.36]], P4.hull(), Vector3(0, 0.22, 0))
	P4.cy(r, 0.62, 0.62, 0.02, P4.black(), Vector3(0, 0.25, 0))
	M.ring(r, 1.22, 0.026, P4.yel(), Vector3(0, 0.30, 0))
	P4.bolts(r, 0.88, 24, Vector3(0, 0.645, 0), Vector3.ZERO, 0.024)
	var klammern := []
	for k in 4:
		var a := k * PI * 0.5 + PI * 0.25
		var n := Node3D.new()
		n.position = Vector3(cos(a) * 0.92, 0.62, sin(a) * 0.92)
		n.rotation.y = -a
		r.add_child(n)
		P4.sl(n, 0.26, 0.16, 0.22, P4.dk(), Vector3(0, 0.06, 0), 0.04, 0.03)
		M.taper(n, [Vector3(0, 0.10, 0), Vector3(-0.10, 0.34, 0), Vector3(-0.34, 0.46, 0)], 0.055, [1.2, 1.0, 0.7], P4.yel())
		klammern.append(n)
	p["klammern"] = klammern
	for k in 2:
		P4.sl(r, 1.05, 0.10, 0.72, P4.dk(), Vector3(0, 0.28, (1.62 if k == 0 else -1.62)), 0.05, 0.02)
		for i in 6:
			M.rbox(r, Vector3(0.05, 0.03, 0.62), P4.steel(), Vector3(-0.42 + i * 0.168, 0.345, (1.62 if k == 0 else -1.62)), 0.01)
	# Versorgungsturm
	var tx := -1.72
	for s in 5:
		F.lattice(r, Vector3(tx, 0.24 + s * 1.05, 0), 0.62, 0.62, 1.05, P4.light_hull())
		P4.sl(r, 0.84, 0.05, 0.84, P4.dk(), Vector3(tx, 0.26 + (s + 1) * 1.05, 0), 0.04, 0.015)
	for s in [1, 3]:
		P4.sl(r, 0.70, 0.18, 0.70, M.paint(Color(0.85, 0.30, 0.06), 0.4), Vector3(tx, 0.36 + (s + 1) * 1.05, 0), 0.05, 0.03)
	var arme := []
	for e in [[1.95, 0.9], [3.35, 0.95], [4.60, 0.98]]:
		var n := Node3D.new()
		n.position = Vector3(tx + 0.36, e[0], 0.0)
		r.add_child(n)
		P4.sl(n, 0.22, 0.24, 0.30, P4.dk(), Vector3(0.05, 0, 0), 0.04, 0.03)
		for z in [-0.09, 0.09]:
			F.beam(n, Vector3(0.1, 0.07, z), Vector3(e[1], 0.07, z), 0.045, P4.light_hull())
			F.beam(n, Vector3(0.1, -0.07, z), Vector3(e[1], 0.0, z), 0.035, P4.light_hull())
			for i in 4:
				F.beam(n, Vector3(0.16 + i * 0.18, -0.07, z), Vector3(0.28 + i * 0.18, 0.07, z), 0.022, P4.steel())
		M.tube(n, [Vector3(0.1, 0.13, 0), Vector3(0.45, 0.16, 0.02), Vector3(e[1], 0.10, 0)], 0.028, P4.hose(), 0.1)
		P4.cy(n, 0.09, 0.09, 0.07, P4.yel(), Vector3(e[1], 0.04, 0), Z90)
		arme.append(n)
	p["arme"] = arme
	M.taper(r, [Vector3(tx, 5.5, 0), Vector3(tx, 6.6, 0)], 0.03, [1.4, 0.5], P4.steel())
	var bl := M.emissive_unique(Color(1.0, 0.12, 0.06), 2.0)
	P4.off(M.sphere(r, 0.06, bl, Vector3(tx, 6.62, 0)))
	p["blink"] = bl
	# Tanks, Pumpen, Leitungen
	for z in [-1.62, 1.62]:
		M.sphere(r, 0.52, P4.light_hull(), Vector3(1.72, 0.92, z))
		M.ring(r, 0.525, 0.02, M.paint(Color(0.85, 0.30, 0.06), 0.4) if z > 0 else M.paint(Color(0.10, 0.40, 0.75), 0.4), Vector3(1.72, 0.92, z))
		for k in 5:
			var a := k * TAU / 5.0
			M.taper(r, [Vector3(1.72 + cos(a) * 0.46, 0.24, z + sin(a) * 0.46), Vector3(1.72 + cos(a) * 0.40, 0.66, z + sin(a) * 0.40)], 0.035, [1.2, 0.9], P4.dk())
		M.tube(r, [Vector3(1.72, 0.42, z), Vector3(1.72, 0.32, z * 0.55), Vector3(1.05, 0.34, z * 0.35)], 0.05, P4.copper(), 0.2)
		P4.gauge(r, Vector3(2.16, 0.60, z * 0.72), 0.0, 0.07)
	# Leitstand vorne, dort kommt die Kapselfracht heraus
	P4.sl(r, 0.52, 0.62, 1.30, P4.light_hull(), Vector3(1.96, 0.54, 0), 0.10, 0.05)
	P4.off(P4.sl(r, 0.02, 0.16, 0.92, M.emissive(CYAN, 1.4), Vector3(2.222, 0.68, 0), 0.02, 0.006))
	P4.sl(r, 0.56, 0.05, 1.34, P4.yel(), Vector3(1.96, 0.87, 0), 0.10, 0.015)
	var an := Node3D.new()
	an.position = Vector3(2.02, 0.92, 0.38)
	r.add_child(an)
	P4.cy(an, 0.03, 0.04, 0.26, P4.dk(), Vector3(0, 0.12, 0))
	var sch := M.turned(an, "p7_sch", [[0.0, 0.0], [0.10, 0.012], [0.20, 0.05], [0.27, 0.11], [0.25, 0.12], [0.18, 0.07], [0.0, 0.03]], P4.light_hull(), Vector3(0.02, 0.26, 0), Vector3(0, 0, -0.7))
	sch.scale = Vector3.ONE * 1.1
	p["schuessel"] = an
	# Flutlichter
	for e in [[2.1, -2.12], [-2.1, 2.12], [-2.1, -2.12], [2.1, 2.12]]:
		M.taper(r, [Vector3(e[0], 0.2, e[1]), Vector3(e[0], 2.3, e[1])], 0.035, [1.3, 0.8], P4.dk())
		P4.sl(r, 0.10, 0.16, 0.34, P4.dk(), Vector3(e[0] * 0.98, 2.34, e[1] * 0.98), 0.03, 0.02, Vector3(0, atan2(e[1], -e[0]), 0))
		P4.off(P4.sl(r, 0.02, 0.11, 0.28, M.emissive(Color(1.0, 0.95, 0.85), 2.2), Vector3(e[0] * 0.955, 2.32, e[1] * 0.955), 0.01, 0.005, Vector3(0, atan2(e[1], -e[0]), 0)))
	# Rakete, Kapsel und Rauch
	var ra := Node3D.new()
	ra.position.y = RAMPE_Y
	r.add_child(ra)
	rakete(ra, p)
	p["rakete"] = ra
	var ka := Node3D.new()
	ka.visible = false
	r.add_child(ka)
	kapsel(ka)
	p["kapsel"] = ka
	p["smoke"] = M.particles(r, Vector3(0, 0.5, 1.7), "smoke")
	p["rauch2"] = M.particles(r, Vector3(0, 0.5, -1.7), "smoke")
	p["light"] = M.light(r, Vector3(0, 1.2, 0), Color(1.0, 0.65, 0.3), 9.0)


## Trägerrakete, knapp 5 Einheiten hoch
static func rakete(r: Node3D, p: Dictionary) -> void:
	var weiss := P4.light_hull()
	var rot := M.paint(Color(0.88, 0.30, 0.05), 0.32)
	M.turned(r, "p7_ra", [[0.0, 0.16], [0.36, 0.16], [0.41, 0.22], [0.42, 0.60], [0.42, 2.55], [0.38, 2.66], [0.34, 2.72], [0.34, 3.40], [0.36, 3.46], [0.42, 3.56], [0.43, 3.86], [0.39, 4.20], [0.29, 4.52], [0.14, 4.78], [0.0, 4.86]], weiss)
	for e in [[0.62, 0.427, 0.16], [2.36, 0.427, 0.10], [3.62, 0.437, 0.10]]:
		P4.cy(r, e[1], e[1], e[2], rot, Vector3(0, e[0], 0))
	for y in [1.05, 1.70]:
		M.ring(r, 0.421, 0.010, P4.dk(), Vector3(0, y, 0))
	P4.cy(r, 0.352, 0.352, 0.14, P4.dk(), Vector3(0, 2.86, 0))
	for k in 8:
		var a := k * TAU / 8.0
		P4.off(M.rbox(r, Vector3(0.02, 0.05, 0.05), M.emissive(CYAN, 2.0), Vector3(cos(a) * 0.345, 3.16, sin(a) * 0.345), 0.008, Vector3(0, -a, 0)))
	# Seitliche Booster und Leitwerke
	for k in 4:
		var n := Node3D.new()
		n.rotation.y = k * PI * 0.5 + PI * 0.25
		r.add_child(n)
		M.turned(n, "p7_bo", [[0.0, 0.10], [0.13, 0.10], [0.16, 0.16], [0.16, 1.50], [0.13, 1.72], [0.06, 1.90], [0.0, 1.94]], weiss, Vector3(0.56, 0, 0))
		P4.cy(n, 0.165, 0.165, 0.08, rot, Vector3(0.56, 1.36, 0))
		M.turned(n, "p7_dus", [[0.05, 0.0], [0.13, -0.16], [0.145, -0.17], [0.07, 0.02]], P4.dk(), Vector3(0.56, 0.14, 0))
		P4.sl(n, 0.12, 0.10, 0.06, P4.dk(), Vector3(0.44, 0.50, 0), 0.02, 0.012)
		P4.sl(n, 0.12, 0.10, 0.06, P4.dk(), Vector3(0.44, 1.30, 0), 0.02, 0.012)
	for k in 4:
		var n := Node3D.new()
		n.rotation.y = k * PI * 0.5
		r.add_child(n)
		M.taper(n, [Vector3(0.40, 0.90, 0), Vector3(0.56, 0.46, 0), Vector3(0.66, 0.10, 0)], 0.05, [0.7, 1.4, 1.0], P4.dk())
		P4.sl(n, 0.20, 0.03, 0.18, P4.steel(), Vector3(0.50, 2.58, 0), 0.02, 0.008)
	for k in 5:
		var a := k * TAU / 5.0
		M.turned(r, "p7_dus", [[0.05, 0.0], [0.13, -0.16], [0.145, -0.17], [0.07, 0.02]], P4.dk(), Vector3(cos(a) * 0.22, 0.18, sin(a) * 0.22))
	for e in [[1.40, 0.0], [1.40, PI]]:
		var l := Label3D.new()
		l.text = "MORGENROT"
		l.font_size = 40
		l.pixel_size = 0.0042
		l.modulate = Color(0.12, 0.13, 0.16)
		l.outline_size = 0
		l.shaded = true
		l.double_sided = false
		l.position = Vector3(cos(e[1]) * 0.428, e[0], sin(e[1]) * 0.428)
		l.rotation = Vector3(0, PI * 0.5 - e[1], PI * 0.5)
		r.add_child(l)
	var fl := M.emissive_unique(Color(1.0, 0.62, 0.22), 7.0)
	var feuer := Node3D.new()
	r.add_child(feuer)
	for k in 5:
		var a := k * PI * 0.5 + PI * 0.25
		var d := 0.0 if k == 4 else 0.56
		P4.off(M.turned(feuer, "p7_fl%d" % (1 if k == 4 else 0), [[0.0, 0.0], [0.10 if k < 4 else 0.26, 0.0], [0.13 if k < 4 else 0.30, -0.5], [0.07 if k < 4 else 0.18, -1.5], [0.0, -2.4 if k < 4 else -3.4]], fl, Vector3(cos(a) * d, 0.02, sin(a) * d)))
	feuer.visible = false
	p["feuer"] = feuer


static func kapsel(r: Node3D) -> void:
	M.turned(r, "p7_ka", [[0.0, 0.0], [0.34, 0.0], [0.40, 0.06], [0.40, 0.14], [0.30, 0.46], [0.18, 0.62], [0.0, 0.66]], P4.light_hull())
	P4.cy(r, 0.405, 0.405, 0.05, P4.dk(), Vector3(0, 0.10, 0))
	for k in 6:
		var a := k * TAU / 6.0
		M.tube(r, [Vector3(cos(a) * 0.10, 0.62, sin(a) * 0.10), Vector3(cos(a) * 0.95, 2.05, sin(a) * 0.95)], 0.008, P4.steel())
	for k in 3:
		M.turned(r, "p7_schirm%d" % k, [[1.06 - k * 0.32, 1.98 + k * 0.33], [0.99 - k * 0.33, 2.16 + k * 0.32], [0.74 - k * 0.32, 2.32 + k * 0.30]] if k < 2 else [[0.42, 2.63], [0.24, 2.72], [0.0, 2.75]], M.paint(Color(0.95, 0.42, 0.08) if k % 2 == 0 else Color(0.94, 0.94, 0.92), 0.8))


# ---------------------------------------------------------------- Drohnen
static func zentrale(r: Node3D, p: Dictionary) -> void:
	F.plate(r, 2.94, 2.94, 0.12)
	M.turned(r, "p7_ze", [[0.0, 0.0], [1.02, 0.0], [1.06, 0.05], [1.02, 0.62], [0.88, 0.80], [0.62, 0.92], [0.0, 0.94]], P4.light_hull(), Vector3(0, 0.12, 0))
	P4.off(M.ring(r, 1.035, 0.014, M.emissive(ORANGE, 2.0), Vector3(0, 0.62, 0)))
	M.turned(r, "p7_zt", [[0.0, 0.0], [0.40, 0.0], [0.42, 0.06], [0.34, 0.20], [0.30, 0.86], [0.40, 0.98], [0.46, 1.10], [0.40, 1.24], [0.0, 1.30]], P4.hull(), Vector3(0, 1.04, 0))
	P4.off(P4.cy(r, 0.47, 0.47, 0.06, M.emissive(CYAN, 1.6), Vector3(0, 2.14, 0)))
	var ra := Node3D.new()
	ra.position = Vector3(0, 2.36, 0)
	r.add_child(ra)
	P4.cy(ra, 0.05, 0.06, 0.20, P4.dk(), Vector3(0, 0.08, 0))
	P4.sl(ra, 0.08, 0.16, 0.72, P4.light_hull(), Vector3(0.04, 0.26, 0), 0.03, 0.02)
	P4.off(P4.sl(ra, 0.01, 0.05, 0.60, M.emissive(CYAN, 1.8), Vector3(0.085, 0.26, 0), 0.004, 0.003))
	p["spin"] = ra
	# acht Landeplätze ringsum, auf den sichtbaren sitzen Drohnen
	var plaetze := []
	for k in 8:
		var a := k * TAU / 8.0 + PI / 8.0
		var n := Node3D.new()
		n.rotation.y = -a
		r.add_child(n)
		P4.sl(n, 0.44, 0.06, 0.40, P4.dk(), Vector3(1.20, 0.52, 0), 0.05, 0.02)
		M.taper(n, [Vector3(1.02, 0.30, 0), Vector3(1.18, 0.48, 0)], 0.05, [1.2, 0.8], P4.steel())
		P4.off(P4.sl(n, 0.30, 0.012, 0.03, M.emissive(ORANGE, 2.0), Vector3(1.20, 0.555, 0), 0.01, 0.003))
		var d := Node3D.new()
		d.position = Vector3(1.20, 0.56, 0)
		d.scale = Vector3.ONE * 0.62
		n.add_child(d)
		baudrohne(d, {})
		plaetze.append(d)
	p["plaetze"] = plaetze
	for k in 4:
		var q := Node3D.new()
		q.rotation.y = k * PI * 0.5
		r.add_child(q)
		P4.sl(q, 0.10, 0.36, 0.52, P4.dk(), Vector3(1.05, 0.36, 0), 0.04, 0.02)
		P4.vent(q, Vector3(1.105, 0.36, 0), PI * 0.5, 0.40, 0.24, 6)
	P4.console(r, Vector3(1.22, 0.12, 1.22), PI * 0.25, 0.6)
	var l := M.emissive_unique(Color(0.3, 1.0, 0.4), 2.5)
	P4.off(M.sphere(r, 0.05, l, Vector3(0, 2.70, 0)))
	p["lamp"] = l


const WART_Y := 1.34            # Höhe der Landeplätze auf dem Dach der Wartungsstation

## Wartungsstation: flache Werkhalle mit zwei Landeplätzen auf dem Dach, davor Tanks mit Reiniger und Schmierstoff
## und ein Werkzeugarm; das Zahnrad an der Stirnseite dreht sich im Betrieb
static func wartung(r: Node3D, p: Dictionary) -> void:
	var tuerkis := Color(0.20, 0.85, 0.90)
	var lack := M.paint(Color(0.05, 0.30, 0.34), 0.36)
	F.plate(r, 2.94, 2.94, 0.12)
	P4.sl(r, 1.56, 0.92, 2.56, P4.light_hull(), Vector3(-0.56, 0.62, 0), 0.24, 0.06, Vector3.ZERO, 0.03)
	P4.sl(r, 1.60, 0.10, 2.60, lack, Vector3(-0.56, 0.30, 0), 0.25, 0.02)
	P4.off(P4.sl(r, 1.575, 0.022, 2.575, M.emissive(tuerkis, 2.0), Vector3(-0.56, 0.90, 0), 0.245, 0.004))
	P4.sl(r, 1.40, 0.14, 2.40, P4.dk(), Vector3(-0.56, 1.13, 0), 0.20, 0.04)
	# Landeplätze mit Drohnen
	var plaetze := []
	for z in [-0.62, 0.62]:
		M.turned(r, "p7_wl", [[0.0, 0.0], [0.44, 0.0], [0.46, 0.03], [0.42, 0.09], [0.0, 0.09]], P4.hull(), Vector3(-0.55, 1.19, z))
		P4.off(M.ring(r, 0.36, 0.012, M.emissive(tuerkis, 2.4), Vector3(-0.55, 1.283, z)))
		for k in 4:
			var a := k * PI * 0.5 + PI * 0.25
			P4.off(P4.sl(r, 0.10, 0.012, 0.03, M.emissive(ORANGE, 2.0), Vector3(-0.55 + cos(a) * 0.24, 1.282, z + sin(a) * 0.24), 0.01, 0.003, Vector3(0, -a, 0)))
		var d := Node3D.new()
		d.position = Vector3(-0.55, WART_Y - 0.02, z)
		r.add_child(d)
		pflegedrohne(d, {})
		plaetze.append(d)
	p["plaetze"] = plaetze
	# Rolltor und Zahnrad an der Stirnseite
	P4.sl(r, 0.05, 0.56, 0.86, P4.dk(), Vector3(0.23, 0.44, -0.66), 0.03, 0.015)
	for i in 6:
		P4.sl(r, 0.03, 0.065, 0.78, P4.steel(), Vector3(0.258, 0.22 + i * 0.085, -0.66), 0.01, 0.008)
	P4.off(P4.sl(r, 0.02, 0.025, 0.80, M.emissive(ORANGE, 2.2), Vector3(0.262, 0.745, -0.66), 0.006, 0.004))
	var rad := Node3D.new()
	rad.position = Vector3(0.27, 0.60, 0.42)
	r.add_child(rad)
	M.ring(rad, 0.205, 0.040, P4.steel(), Vector3.ZERO, Z90)
	P4.cy(rad, 0.075, 0.075, 0.07, P4.dk(), Vector3.ZERO, Z90)
	for k in 8:
		var a := k * TAU / 8.0
		M.rbox(rad, Vector3(0.055, 0.075, 0.080), P4.steel(), Vector3(0, cos(a) * 0.262, sin(a) * 0.262), 0.012, Vector3(a, 0, 0))
	for k in 4:
		var a := k * TAU / 4.0
		M.rbox(rad, Vector3(0.030, 0.16, 0.040), P4.steel(), Vector3(0, cos(a) * 0.13, sin(a) * 0.13), 0.008, Vector3(a, 0, 0))
	P4.off(M.ring(r, 0.325, 0.010, M.emissive(tuerkis, 2.4), Vector3(0.246, 0.60, 0.42), Z90))
	p["spin"] = rad
	# Tanks: Reiniger und Schmierstoff
	for e in [[-1.06, Color(0.10, 0.62, 0.78)], [-0.50, Color(0.92, 0.58, 0.08)]]:
		M.turned(r, "p7_wt", [[0.0, 0.0], [0.20, 0.0], [0.23, 0.04], [0.23, 0.74], [0.19, 0.84], [0.08, 0.89], [0.0, 0.89]], P4.light_hull(), Vector3(1.02, 0.12, e[0]))
		M.ring(r, 0.234, 0.022, M.paint(e[1], 0.32), Vector3(1.02, 0.34, e[0]))
		M.ring(r, 0.234, 0.022, M.paint(e[1], 0.32), Vector3(1.02, 0.78, e[0]))
		P4.off(P4.sl(r, 0.02, 0.32, 0.05, M.emissive(e[1], 1.7), Vector3(1.248, 0.56, e[0]), 0.008, 0.006))
		P4.cy(r, 0.05, 0.06, 0.07, P4.dk(), Vector3(1.02, 1.03, e[0]))
		M.tube(r, [Vector3(1.02, 1.05, e[0]), Vector3(1.02, 1.17, e[0]), Vector3(0.34, 1.17, e[0] * 0.8), Vector3(0.16, 1.02, e[0] * 0.8)], 0.028, P4.steel(), 0.08)
	# Werkzeugarm
	var ar := Node3D.new()
	ar.position = Vector3(0.88, 0.12, 0.62)
	r.add_child(ar)
	P4.arm(ar, Vector3.ZERO, -0.5, 0.72)
	p["arm"] = ar
	P4.sl(r, 0.40, 0.06, 0.40, P4.dk(), Vector3(1.12, 0.15, 1.14), 0.05, 0.02)
	P4.cy(r, 0.10, 0.10, 0.16, P4.yel(), Vector3(1.12, 0.26, 1.14))
	P4.console(r, Vector3(0.52, 0.12, 1.20), PI * 0.12, 0.62)
	for s in [-1, 1]:
		P4.vent(r, Vector3(-0.56, 0.62, s * 1.285), 0.0 if s > 0 else PI, 0.70, 0.26, 7)
	var l := M.emissive_unique(Color(0.3, 1.0, 0.4), 2.5)
	P4.cy(r, 0.018, 0.022, 0.46, P4.dk(), Vector3(-1.10, 1.42, 0))
	P4.off(M.sphere(r, 0.045, l, Vector3(-1.10, 1.68, 0)))
	p["lamp"] = l


## Pflegedrohne: Bauform der Baudrohne in Weiß und Petrol, mit Tank auf dem Rücken und Sprühkopf vorn
static func pflegedrohne(r: Node3D, p: Dictionary) -> void:
	baudrohne(r, p, Color(0.05, 0.42, 0.47))
	P4.cy(r, 0.055, 0.055, 0.17, P4.light_hull(), Vector3(-0.03, 0.315, 0), X90)
	P4.off(M.ring(r, 0.057, 0.008, M.emissive(Color(0.20, 0.85, 0.90), 2.2), Vector3(-0.03, 0.315, 0), X90))
	M.taper(r, [Vector3(0.12, 0.13, 0), Vector3(0.20, 0.07, 0), Vector3(0.23, 0.01, 0)], 0.018, [1.2, 1.0, 1.3], P4.steel())
	P4.cy(r, 0.040, 0.022, 0.035, P4.dk(), Vector3(0.235, -0.005, 0), Vector3(0, 0, 0.5))


## Kleine Baudrohne, etwa 0,6 Kacheln breit; p bekommt Rotoren und Greifer
static func baudrohne(r: Node3D, p: Dictionary, lack := Color(0.95, 0.60, 0.06)) -> void:
	P4.sl(r, 0.30, 0.13, 0.24, M.paint(lack, 0.35), Vector3(0, 0.17, 0), 0.07, 0.04)
	P4.sl(r, 0.18, 0.05, 0.18, P4.dk(), Vector3(-0.02, 0.255, 0), 0.05, 0.02)
	P4.off(M.sphere(r, 0.035, M.emissive(CYAN, 2.6), Vector3(0.155, 0.18, 0)))
	var ro := []
	for x in [-1, 1]:
		for z in [-1, 1]:
			var e := Vector3(x * 0.25, 0.24, z * 0.24)
			M.taper(r, [Vector3(x * 0.10, 0.19, z * 0.08), e], 0.022, [1.3, 0.9], P4.dk())
			P4.cy(r, 0.03, 0.035, 0.05, P4.dk(), e)
			M.ring(r, 0.125, 0.010, P4.dk(), e + Vector3(0, 0.03, 0))
			var n := Node3D.new()
			n.position = e + Vector3(0, 0.045, 0)
			r.add_child(n)
			for k in 2:
				M.rbox(n, Vector3(0.22, 0.006, 0.024), P4.black(), Vector3.ZERO, 0.002, Vector3(0.2, k * PI * 0.5, 0))
			ro.append(n)
	p["rotor"] = ro
	for s in [-1, 1]:
		M.taper(r, [Vector3(0.04, 0.11, s * 0.07), Vector3(0.06, 0.04, s * 0.11), Vector3(0.04, -0.02, s * 0.06)], 0.014, [1.1, 1.0, 0.7], P4.steel())


# ---------------------------------------------------------------- Signaltechnik
static func fuehler(r: Node3D, p: Dictionary) -> void:
	P4.sl(r, 0.62, 0.06, 0.62, P4.dk(), Vector3(0, 0.03, 0), 0.08, 0.02)
	M.turned(r, "p7_fu", [[0.0, 0.0], [0.17, 0.0], [0.18, 0.04], [0.13, 0.10], [0.10, 0.42], [0.13, 0.48], [0.0, 0.50]], P4.light_hull(), Vector3(-0.08, 0.05, 0))
	var kopf := Node3D.new()
	kopf.position = Vector3(-0.08, 0.66, 0)
	r.add_child(kopf)
	P4.sl(kopf, 0.34, 0.24, 0.28, M.paint(Color(0.08, 0.42, 0.26), 0.36), Vector3.ZERO, 0.07, 0.04)
	P4.cy(kopf, 0.085, 0.10, 0.10, P4.dk(), Vector3(0.20, 0, 0), Z90)
	var au := M.emissive_unique(Color(0.35, 1.0, 0.6), 2.4)
	P4.off(M.sphere(kopf, 0.066, au, Vector3(0.245, 0, 0), Vector3(0.6, 1, 1)))
	M.ring(kopf, 0.092, 0.012, P4.steel(), Vector3(0.25, 0, 0), Z90)
	_antenne(kopf, Vector3(-0.10, 0.12, 0.07))
	p["signal"] = au


static func logik(r: Node3D, p: Dictionary) -> void:
	P4.sl(r, 0.84, 0.07, 0.84, P4.dk(), Vector3(0, 0.035, 0), 0.10, 0.02)
	P4.sl(r, 0.70, 0.34, 0.62, M.paint(Color(0.10, 0.20, 0.42), 0.36), Vector3(0, 0.24, 0), 0.08, 0.05)
	P4.sl(r, 0.52, 0.02, 0.44, P4.black(), Vector3(0.02, 0.418, 0), 0.04, 0.008)
	# Leiterbahnen unter Glas
	for k in 5:
		var z := -0.16 + k * 0.08
		P4.off(M.rbox(r, Vector3(0.30 + 0.04 * (k % 2), 0.006, 0.010), M.emissive(CYAN, 1.8), Vector3(0.0, 0.432, z), 0.002))
	P4.sl(r, 0.14, 0.03, 0.14, P4.steel(), Vector3(0.02, 0.44, 0), 0.02, 0.008)
	var au := M.emissive_unique(Color(0.35, 0.75, 1.0), 2.4)
	for s in [-1, 1]:
		P4.off(M.rbox(r, Vector3(0.012, 0.10, 0.12), au, Vector3(0.352, 0.24, s * 0.14), 0.004))
	for z in [-0.22, 0.0, 0.22]:
		P4.cy(r, 0.026, 0.026, 0.05, P4.brass(), Vector3(-0.37, 0.22, z), Z90)
	_antenne(r, Vector3(-0.24, 0.40, 0.22))
	p["signal"] = au


static func leuchte(r: Node3D, p: Dictionary) -> void:
	P4.sl(r, 0.46, 0.06, 0.46, P4.dk(), Vector3(0, 0.03, 0), 0.08, 0.02)
	M.taper(r, [Vector3(0, 0.05, 0), Vector3(0, 0.98, 0)], 0.045, [1.5, 0.9], P4.light_hull())
	M.turned(r, "p7_le", [[0.0, 0.0], [0.13, 0.0], [0.17, 0.05], [0.17, 0.08], [0.0, 0.08]], P4.dk(), Vector3(0, 0.95, 0))
	var au := M.emissive_unique(Color(1.0, 0.8, 0.3), 0.3)
	P4.off(M.turned(r, "p7_lg", [[0.0, 0.0], [0.135, 0.0], [0.14, 0.16], [0.10, 0.25], [0.0, 0.28]], au, Vector3(0, 1.03, 0)))
	for k in 4:
		var a := k * PI * 0.5
		M.tube(r, [Vector3(cos(a) * 0.155, 1.03, sin(a) * 0.155), Vector3(cos(a) * 0.155, 1.24, sin(a) * 0.155), Vector3(cos(a) * 0.05, 1.35, sin(a) * 0.05)], 0.010, P4.steel(), 0.06)
	p["signal"] = au
	p["light"] = M.light(r, Vector3(0, 1.3, 0), Color(1.0, 0.8, 0.3), 5.0)


static func _antenne(r: Node3D, q: Vector3) -> void:
	M.taper(r, [q, q + Vector3(0, 0.26, 0)], 0.012, [1.3, 0.7], P4.steel())
	P4.off(M.sphere(r, 0.020, M.emissive(ORANGE, 2.2), q + Vector3(0, 0.27, 0)))


# ---------------------------------------------------------------- Raketenturm
static func raketenturm(r: Node3D, p: Dictionary) -> void:
	M.turned(r, "tu_b", [[0.0, 0.0], [0.86, 0.0], [0.88, 0.05], [0.82, 0.14], [0.62, 0.22], [0.52, 0.34], [0.5, 0.48], [0.44, 0.54], [0.0, 0.55]], P4.hull(), Vector3.ZERO)
	M.ring(r, 0.85, 0.02, P4.yel(), Vector3(0, 0.09, 0))
	P4.bolts(r, 0.72, 16, Vector3(0, 0.175, 0), Vector3.ZERO, 0.022)
	for a in 4:
		var d := Vector3(cos(a * PI * 0.5 + PI * 0.25), 0, sin(a * PI * 0.5 + PI * 0.25))
		M.taper(r, [d * 0.5 + Vector3(0, 0.26, 0), d * 0.78 + Vector3(0, 0.2, 0), d * 0.97 + Vector3(0, 0.04, 0)], 0.085, [1.0, 1.1, 0.9], P4.light_hull())
		P4.cy(r, 0.14, 0.16, 0.05, P4.dk(), d * 0.98 + Vector3(0, 0.025, 0))
	var head := Node3D.new()
	head.position = Vector3(0, 0.55, 0)
	r.add_child(head)
	var tarn := M.paint(Color(0.20, 0.27, 0.15), 0.45)
	M.turned(head, "p7_rk", [[0.0, 0.0], [0.44, 0.0], [0.46, 0.05], [0.40, 0.16], [0.26, 0.24], [0.24, 0.40], [0.0, 0.42]], P4.dk(), Vector3.ZERO)
	P4.sl(head, 0.34, 0.34, 0.40, P4.light_hull(), Vector3(-0.04, 0.50, 0), 0.08, 0.05)
	P4.cy(head, 0.15, 0.15, 0.72, P4.steel(), Vector3(0, 0.56, 0), X90)
	var flash := M.emissive_unique(ORANGE, 1.0)
	for s in [-1, 1]:
		var k := Node3D.new()
		k.position = Vector3(0, 0.58, s * 0.48)
		k.rotation.z = 0.20
		head.add_child(k)
		P4.sl(k, 0.96, 0.46, 0.44, tarn, Vector3(0.02, 0.0, 0), 0.05, 0.03)
		P4.sl(k, 0.05, 0.50, 0.48, P4.dk(), Vector3(0.50, 0.0, 0), 0.05, 0.02)
		P4.sl(k, 0.05, 0.50, 0.48, P4.dk(), Vector3(-0.44, 0.0, 0), 0.05, 0.02)
		for y in [-0.11, 0.11]:
			for z in [-0.105, 0.105]:
				P4.cy(k, 0.083, 0.083, 0.03, P4.black(), Vector3(0.522, y, z), Z90)
				M.turned(k, "p7_sp", [[0.0, 0.0], [0.062, 0.0], [0.058, 0.05], [0.03, 0.12], [0.0, 0.14]], M.paint(Color(0.85, 0.16, 0.06), 0.4), Vector3(0.50, y, z), Vector3(0, 0, -PI * 0.5))
				P4.off(P4.cy(k, 0.05, 0.05, 0.02, flash, Vector3(-0.475, y, z), Z90))
		M.rbox(k, Vector3(0.40, 0.03, 0.10), P4.yel(), Vector3(0.0, 0.235, 0), 0.008)
	# Suchkopf
	P4.cy(head, 0.05, 0.06, 0.16, P4.dk(), Vector3(-0.06, 0.76, 0))
	P4.sl(head, 0.20, 0.16, 0.22, P4.dk(), Vector3(-0.02, 0.90, 0), 0.05, 0.03)
	P4.off(P4.cy(head, 0.055, 0.055, 0.02, M.emissive(Color(1.0, 0.25, 0.12), 2.4), Vector3(0.09, 0.90, 0), Z90))
	p["turret_head"] = head
	p["flash"] = flash


# ---------------------------------------------------------------- Raumstation
## stufe Module sind fertig (0 … 5); Blick von unten, die Station liegt in der x-z-Ebene
static func station(r: Node3D, stufe: int) -> void:
	if stufe <= 0:
		return
	var weiss := P4.light_hull()
	M.turned(r, "p7_st1", [[0.0, -1.3], [0.35, -1.25], [0.55, -1.0], [0.60, -0.4], [0.60, 0.4], [0.55, 1.0], [0.35, 1.25], [0.0, 1.3]], weiss)
	for k in 4:
		var a := k * PI * 0.5
		P4.cy(r, 0.26, 0.26, 0.9, P4.hull(), Vector3(cos(a) * 0.8, 0, sin(a) * 0.8), Vector3(0, -a, PI * 0.5))
		M.ring(r, 0.28, 0.05, P4.yel(), Vector3(cos(a) * 1.2, 0, sin(a) * 1.2), Vector3(0, -a, PI * 0.5))
	P4.off(M.ring(r, 0.61, 0.03, M.emissive(CYAN, 3.0), Vector3(0, 0.5, 0)))
	if stufe >= 2:
		for s in [-1, 1]:
			P4.cy(r, 0.07, 0.07, 5.0, P4.steel(), Vector3(s * 3.6, 0, 0), Z90)
			for k in 3:
				for z in [-1, 1]:
					M.rbox(r, Vector3(1.25, 0.03, 2.2), M.paint(Color(0.05, 0.09, 0.28), 0.2), Vector3(s * (2.3 + k * 1.4), 0, z * 1.25), 0.01)
					M.rbox(r, Vector3(1.29, 0.02, 0.05), P4.brass(), Vector3(s * (2.3 + k * 1.4), 0.02, z * 1.25), 0.005)
	if stufe >= 3:
		M.turned(r, "p7_st3", [[0.0, 0.0], [0.45, 0.05], [0.62, 0.3], [0.62, 1.9], [0.45, 2.15], [0.0, 2.2]], weiss, Vector3(0, 0, 1.2), Vector3(PI * 0.5, 0, 0))
		for k in 5:
			P4.off(M.rbox(r, Vector3(0.9, 0.10, 0.12), M.emissive(Color(1.0, 0.85, 0.55), 2.5), Vector3(0, 0.45, 1.6 + k * 0.32), 0.02))
	if stufe >= 4:
		M.ring(r, 3.0, 0.24, weiss)
		M.ring(r, 3.0, 0.10, P4.dk(), Vector3(0, 0.2, 0))
		for k in 24:
			var a := k * TAU / 24.0
			P4.off(M.rbox(r, Vector3(0.10, 0.10, 0.28), M.emissive(Color(1.0, 0.85, 0.55), 2.8), Vector3(cos(a) * 3.0, -0.22, sin(a) * 3.0), 0.02, Vector3(0, -a, 0)))
		for k in 4:
			var a := k * PI * 0.5 + PI * 0.25
			P4.cy(r, 0.14, 0.14, 2.4, P4.hull(), Vector3(cos(a) * 1.8, 0, sin(a) * 1.8), Vector3(0, -a, PI * 0.5))
	if stufe >= 5:
		M.taper(r, [Vector3(0, -1.2, 0), Vector3(0, -3.6, 0)], 0.16, [1.2, 0.5], P4.steel())
		P4.off(M.sphere(r, 0.42, M.emissive(Color(1.0, 0.70, 0.25), 9.0), Vector3(0, -3.8, 0)))
		for k in 3:
			P4.off(M.ring(r, 0.7 + k * 0.35, 0.03, M.emissive(Color(1.0, 0.70, 0.25), 5.0), Vector3(0, -3.8, 0), Vector3(k * 1.05, 0, k * 0.7)))


# ---------------------------------------------------------------- je Bild
static func update(p: Dictionary, b, dt: float, night: float) -> void:
	match b.type:
		"assembler_2", "assembler_3":
			if b.working:
				p["spin"].rotation.y += dt * (3.0 if b.type == "assembler_2" else 7.0)
				if p.has("katze"):
					p["katze"].position.z = sin(b.anim * 1.3) * 0.55
			var lamp: StandardMaterial3D = p["lamp"]
			lamp.emission = S3.farbe(b)
			var ic: Sprite3D = p["icon"]
			ic.visible = b.recipe != ""
			if b.recipe != "":
				ic.texture = Gfx.icon(Data.recipe_icon(b.recipe))
		"electric_drill_2":
			if b.working:
				p["spin"].rotation.y += dt * 9.0
			p["lamp"].emission = S3.farbe(b)
			p["glut"].emission_energy_multiplier = (4.0 + 1.5 * sin(b.anim * 17.0)) if b.working else 0.5
		"launch_pad":
			_rampe(p, b, dt, night)
		"drone_hub":
			if b.working:
				p["spin"].rotation.y += dt * 1.6
			p["lamp"].emission = S3.farbe(b)
			for k in p["plaetze"].size():
				p["plaetze"][k].visible = k < b.daheim()
		"service_station":
			if b.working:
				p["spin"].rotation.x += dt * 1.5
				p["arm"].rotation.y = sin(p["spin"].rotation.x * 0.7) * 0.55
			p["lamp"].emission = S3.farbe(b)
			for k in p["plaetze"].size():
				p["plaetze"][k].visible = not b.unterwegs(k)
		"sensor", "logic_unit", "signal_lamp":
			var an: bool = b.an()
			var m: StandardMaterial3D = p["signal"]
			if b.type == "signal_lamp":
				m.emission = b.farbe()
				m.albedo_color = b.farbe().darkened(0.6)
				p["light"].light_color = b.farbe()
				p["light"].light_energy = (0.6 + 1.6 * night) if an else 0.0
			m.emission_energy_multiplier = 3.2 if an else 0.25
		"missile_turret":
			p["turret_head"].rotation.y = -b.aim + b.dir * PI * 0.5
			p["flash"].emission_energy_multiplier = 10.0 if b.shot_t > 0.0 else 0.0


static func _rampe(p: Dictionary, b, dt: float, night: float) -> void:
	var ra: Node3D = p["rakete"]
	var ka: Node3D = p["kapsel"]
	var y := 0.0
	var schub := 0.0
	var weg := 0.0                   # Klammern und Arme zurück
	match b.z:
		"zaehlt":
			schub = smoothstep(6.6, 8.0, b.t) * 0.7
			weg = smoothstep(5.0, 7.5, b.t)
		"steigt":
			var q := maxf(0.0, b.t - 0.8)
			y = q * q * 0.55 + q * q * q * 0.05
			schub = 1.0
			weg = 1.0
		"orbit":
			weg = 1.0 - smoothstep(0.0, 6.0, b.t)
		"landet":
			weg = 0.0
	ra.visible = b.z != "orbit" and b.z != "landet" and (b.auftrag == 1 or b.sonden > 0 or b.z != "bereit")
	ra.position.y = RAMPE_Y + y
	p["feuer"].visible = schub > 0.02
	if schub > 0.02:
		p["feuer"].scale = Vector3(1, schub * (0.9 + 0.15 * sin(Time.get_ticks_msec() * 0.05) + 0.06 * sin(Time.get_ticks_msec() * 0.131)), 1)
	var rauch: bool = b.z == "steigt" and b.t < 5.5 or b.z == "zaehlt" and b.t > 6.4
	p["smoke"].emitting = rauch
	p["rauch2"].emitting = rauch
	p["light"].light_energy = schub * 9.0 * clampf(1.0 - y / 24.0, 0.0, 1.0)
	p["light"].position.y = 1.2 + y
	for n in p["klammern"]:
		n.rotation.z = -weg * 0.7
	for i in p["arme"].size():
		p["arme"][i].rotation.y = weg * (1.15 + i * 0.12)
	p["blink"].emission_energy_multiplier = 4.0 if fmod(b.world.time, 1.6) < 0.8 else 0.1
	p["schuessel"].rotation.y += dt * (0.5 if b.z == "orbit" else 0.08)
	ka.visible = b.z == "landet"
	if ka.visible:
		var q: float = 1.0 - b.t / b.LANDET
		ka.position = Vector3(sin(q * 5.0) * q * 2.0, RAMPE_Y + q * 26.0, cos(q * 4.0) * q * 1.4)

extends RefCounted
## Modelle der neueren Gebäude (Strom, Flüssigkeit, Kernkraft …) im selben Stil wie pack4.gd.
## Vorderseite zeigt nach +X, Ursprung = Mitte der Grundfläche.

const M := preload("res://scripts/view3d/mat.gd")
const S3 := preload("res://scripts/view3d/strom3d.gd")
const G := preload("res://scripts/view3d/meshgen.gd")
const SF := preload("res://scripts/view3d/scifi.gd")
const F := preload("res://scripts/view3d/f2100.gd")
const P4 := preload("res://scripts/view3d/pack4.gd")
const CYAN := P4.CYAN
const ORANGE := P4.ORANGE
const X90 := P4.X90
const Z90 := P4.Z90

const TYPES := ["medium_pole", "big_pole", "substation", "power_switch", "accumulator", "fluid_tank", "pipe_tunnel", "nuclear_reactor", "steam_turbine", "recycler"]
## Aufhängepunkte der Leitungen: [seitlicher Abstand, Höhe] im Modellmaß
## Höhe der Störungsanzeige über dem Boden
const HOCH := {"medium_pole": 3.2, "big_pole": 5.6, "substation": 2.4, "power_switch": 1.5, "accumulator": 1.7, "fluid_tank": 2.6, "pipe_tunnel": 0.9, "nuclear_reactor": 4.4, "steam_turbine": 2.2, "recycler": 3.0}


static func build(type: String, r: Node3D, p: Dictionary) -> void:
	match type:
		"medium_pole": medium_pole(r, p)
		"big_pole": big_pole(r, p)
		"substation": substation(r, p)
		"power_switch": power_switch(r, p)
		"accumulator": F.accumulator(r, p)
		"fluid_tank": fluid_tank(r, p)
		"pipe_tunnel": pipe_tunnel(r, p)
		"nuclear_reactor": reactor(r, p)
		"steam_turbine": turbine(r, p)
		"recycler": recycler(r, p)
	p["status"] = M.at(r, HOCH.get(type, 2.9))


static func _iso(r: Node3D, pos: Vector3, n := 4, s := 1.0, hang := false) -> void:
	var m := M.paint(Color(0.36, 0.16, 0.09), 0.2)
	for k in n:
		M.turned(r, "p5_i%.2f" % s, [[0.0, 0.0], [0.03 * s, 0.0], [0.062 * s, 0.012 * s], [0.054 * s, 0.03 * s], [0.026 * s, 0.04 * s], [0.0, 0.04 * s]], m, pos + Vector3(0, (-k if hang else k) * 0.05 * s, 0))


## Stahlmast: höher und schlanker als der einfache Mast, zwei Ausleger mit je vier Isolatoren
static func medium_pole(w: Node3D, p: Dictionary) -> void:
	var r := Node3D.new()
	w.add_child(r)
	p["mast"] = r
	M.turned(r, "p5_mm", [[0.0, 0.0], [0.27, 0.0], [0.27, 0.05], [0.19, 0.10], [0.13, 0.16], [0.105, 0.5], [0.085, 1.6], [0.06, 2.7], [0.05, 2.95], [0.065, 3.0], [0.045, 3.1], [0.0, 3.12]], P4.light_hull())
	P4.bolts(r, 0.225, 8, Vector3(0, 0.06, 0), Vector3.ZERO, 0.022)
	for y in [0.62, 0.78, 0.94]:
		P4.cy(r, 0.104, 0.107, 0.07, P4.yel(), Vector3(0, y, 0))
	for e in [[2.42, 0.56], [2.86, 0.62]]:
		M.taper(r, [Vector3(-e[1], e[0] + 0.03, 0), Vector3(0, e[0] - 0.04, 0), Vector3(e[1], e[0] + 0.03, 0)], 0.034, [0.7, 1.35, 0.7], P4.dk())
		for s in [-1, 1]:
			for x in [0.24, e[1] - 0.06]:
				_iso(r, Vector3(s * x, e[0] + 0.05, 0), 3)
				P4.cy(r, 0.017, 0.017, 0.05, P4.steel(), Vector3(s * x, e[0] + 0.22, 0))
			M.tube(r, [Vector3(0, e[0] - 0.36, 0), Vector3(s * (e[1] - 0.14), e[0] - 0.01, 0)], 0.014, P4.steel())
	P4.sl(r, 0.20, 0.42, 0.16, P4.light_hull(), Vector3(0, 1.62, 0.17), 0.04, 0.02)
	P4.vent(r, Vector3(0, 1.62, 0.252), 0.0, 0.13, 0.22, 5)
	P4.off(M.sphere(r, 0.02, M.emissive(CYAN, 2.4), Vector3(0, 1.89, 0.2)))
	M.tube(r, [Vector3(0, 1.84, 0.17), Vector3(0, 2.1, 0.17), Vector3(0, 2.34, 0.07)], 0.013, P4.hose(), 0.08)


## Überlandmast: Gittermast auf vier Füßen, Traversen für weite Leitungen
static func big_pole(w: Node3D, p: Dictionary) -> void:
	var r := Node3D.new()
	w.add_child(r)
	p["mast"] = r
	var g := P4.hull()
	for x in [-1, 1]:
		for z in [-1, 1]:
			P4.cy(r, 0.12, 0.15, 0.14, M.concrete(), Vector3(x * 0.78, 0.07, z * 0.78))
			P4.bolts(r, 0.09, 4, Vector3(x * 0.78, 0.15, z * 0.78), Vector3.ZERO, 0.018)
	var stufen := [[0.12, 0.78], [1.0, 0.60], [1.8, 0.44], [2.5, 0.31], [3.15, 0.21], [4.9, 0.12]]
	for i in stufen.size() - 1:
		var a: Array = stufen[i]
		var b: Array = stufen[i + 1]
		for k in 4:
			var u := Vector2.from_angle(PI * 0.25 + k * PI * 0.5) * sqrt(2.0)
			var v := Vector2.from_angle(PI * 0.25 + (k + 1) * PI * 0.5) * sqrt(2.0)
			F.beam(r, Vector3(u.x * a[1], a[0], u.y * a[1]), Vector3(u.x * b[1], b[0], u.y * b[1]), 0.062, g)
			F.beam(r, Vector3(u.x * a[1], a[0], u.y * a[1]), Vector3(v.x * b[1], b[0], v.y * b[1]), 0.028, g)
			F.beam(r, Vector3(v.x * a[1], a[0], v.y * a[1]), Vector3(u.x * b[1], b[0], u.y * b[1]), 0.028, g)
			F.beam(r, Vector3(u.x * b[1], b[0], u.y * b[1]), Vector3(v.x * b[1], b[0], v.y * b[1]), 0.034, g)
	for e in [[3.35, 1.10], [4.05, 0.86], [4.7, 0.62]]:
		for s in [-1, 1]:
			var t := Vector3(s * e[1], e[0] + 0.10, 0)
			for z in [-0.13, 0.13]:
				F.beam(r, Vector3(s * 0.13, e[0], z), t, 0.036, g)
				F.beam(r, Vector3(s * 0.12, e[0] + 0.26, z), t, 0.028, g)
			F.beam(r, Vector3(s * e[1] * 0.55, e[0] + 0.05, -0.08), Vector3(s * e[1] * 0.55, e[0] + 0.05, 0.08), 0.024, g)
			# unten und in der Mitte hängen je Seite zwei Isolatoren, oben einer: zusammen zehn
			for q in ([t] if e[0] > 4.5 else [t, Vector3(s * e[1] * 0.55, e[0] + 0.05, 0)]):
				_iso(r, q - Vector3(0, 0.07, 0), 4, 1.2, true)
				P4.cy(r, 0.02, 0.02, 0.07, P4.steel(), q - Vector3(0, 0.34, 0))
	P4.cy(r, 0.02, 0.05, 0.22, P4.steel(), Vector3(0, 5.0, 0))
	P4.off(M.sphere(r, 0.05, M.emissive(Color(1.0, 0.16, 0.08), 3.0), Vector3(0, 5.14, 0)))
	for k in 5:
		F.beam(r, Vector3(-0.72 + k * 0.05, 0.5 + k * 0.32, 0.72 - k * 0.055), Vector3(-0.46 + k * 0.05, 0.5 + k * 0.32, 0.72 - k * 0.055), 0.02, P4.steel())
	P4.sl(r, 0.34, 0.24, 0.02, P4.yel(), Vector3(0, 1.32, 0.56), 0.02, 0.005)


## Umspannwerk: zwei Trafos mit Kühlrippen, Sammelschienen auf Isolatoren
static func substation(r: Node3D, p: Dictionary) -> void:
	F.plate(r, 1.94, 1.94, 0.14)
	for s in [-1, 1]:
		var c := Vector3(-0.34, 0.16, s * 0.42)
		P4.sl(r, 0.78, 0.66, 0.50, P4.light_hull(), c + Vector3(0, 0.36, 0), 0.07, 0.03, Vector3.ZERO, 0.02)
		for k in 7:
			M.rbox(r, Vector3(0.03, 0.46, 0.09), P4.dk(), c + Vector3(-0.30 + k * 0.10, 0.35, s * 0.28), 0.01)
		P4.cy(r, 0.10, 0.10, 0.62, P4.hull(), c + Vector3(0, 0.80, 0), Z90)
		for k in 3:
			_iso(r, c + Vector3(-0.24 + k * 0.24, 0.70, 0), 4, 1.15)
			P4.cy(r, 0.022, 0.022, 0.08, P4.copper(), c + Vector3(-0.24 + k * 0.24, 0.97, 0))
		P4.gauge(r, c + Vector3(0.392, 0.42, 0), PI * 0.5, 0.06)
	# Portal mit Sammelschienen
	for z in [-0.78, 0.78]:
		M.taper(r, [Vector3(0.52, 0.14, z), Vector3(0.52, 2.12, z)], 0.055, [1.4, 0.85], P4.hull())
	F.beam(r, Vector3(0.52, 2.08, -0.84), Vector3(0.52, 2.08, 0.84), 0.09, P4.hull())
	for k in 3:
		var z := -0.5 + k * 0.5
		_iso(r, Vector3(0.52, 2.0, z), 4, 1.1, true)
		M.tube(r, [Vector3(0.52, 1.78, z), Vector3(0.2, 1.42, z * 0.9), Vector3(-0.34 - 0.24 + k * 0.24, 1.14, (-0.42 if k < 2 else 0.42))], 0.016, P4.copper(), 0.2)
	# zwei Schienen auf dem Portal mit je sechs Isolatoren
	for x in [0.34, 0.70]:
		F.beam(r, Vector3(x, 2.17, -0.84), Vector3(x, 2.17, 0.84), 0.05, P4.dk())
		for k in 6:
			_iso(r, Vector3(x, 2.20, -0.75 + k * 0.30), 3, 0.9)
			P4.cy(r, 0.016, 0.016, 0.05, P4.steel(), Vector3(x, 2.35, -0.75 + k * 0.30))
	for z in [-0.70, 0.0, 0.70]:
		F.beam(r, Vector3(0.30, 2.13, z), Vector3(0.74, 2.13, z), 0.05, P4.hull())
	P4.sl(r, 0.30, 0.62, 0.46, P4.hull(), Vector3(0.66, 0.47, 0.0), 0.05, 0.03)
	SF.display(r, Vector3(0.82, 0.60, 0.0), PI * 0.5, 0.24, 0.16)
	var l := M.emissive_unique(CYAN, 1.6)
	for s in [-1, 1]:
		P4.off(M.rbox(r, Vector3(0.70, 0.03, 0.012), l, Vector3(-0.34, 0.80, s * 0.675), 0.004))
	p["glow_mat"] = l


## Stromschalter: Sockel mit zwei Kontakten, der Hebel schließt oder öffnet sich
static func power_switch(r: Node3D, p: Dictionary) -> void:
	M.slab(r, Vector3(0.86, 0.10, 0.62), P4.dk(), Vector3(0, 0.05, 0), 0.08, 0.025)
	for s in [-1, 1]:
		P4.cy(r, 0.075, 0.095, 0.34, P4.hull(), Vector3(s * 0.28, 0.27, 0))
		_iso(r, Vector3(s * 0.28, 0.44, 0), 5, 1.2)
		P4.sl(r, 0.13, 0.10, 0.13, P4.copper(), Vector3(s * 0.28, 0.78, 0), 0.02, 0.01)
		P4.cy(r, 0.018, 0.018, 0.16, P4.steel(), Vector3(s * 0.28, 0.90, 0))
	var h := Node3D.new()
	h.position = Vector3(-0.28, 0.80, 0)
	r.add_child(h)
	M.rbox(h, Vector3(0.64, 0.05, 0.05), P4.copper(), Vector3(0.28, 0, 0), 0.012)
	P4.cy(h, 0.045, 0.045, 0.17, P4.steel(), Vector3.ZERO, X90)
	M.sphere(h, 0.05, M.paint(Color(0.80, 0.07, 0.04), 0.35), Vector3(0.64, 0.02, 0))
	p["hebel"] = h
	P4.sl(r, 0.24, 0.24, 0.10, P4.light_hull(), Vector3(0, 0.22, 0.26), 0.03, 0.015)
	var l := M.emissive_unique(Color(0.3, 1.0, 0.4), 2.4)
	P4.off(M.rbox(r, Vector3(0.14, 0.07, 0.012), l, Vector3(0, 0.25, 0.316), 0.004))
	p["lamp"] = l


## Flüssigkeitstank: liegende Stutzen an allen Seiten, Sichtfenster zeigt den Füllstand
static func fluid_tank(r: Node3D, p: Dictionary) -> void:
	P4.base(r, 2.94, 2.94, 0.14)
	M.turned(r, "p5_ft", [[0.0, 0.0], [1.22, 0.0], [1.26, 0.05], [1.26, 0.14], [1.20, 0.18], [1.20, 1.62], [1.26, 1.66], [1.26, 1.74], [1.14, 1.90], [0.80, 2.06], [0.34, 2.14], [0.30, 2.24], [0.0, 2.25]], P4.light_hull(), Vector3(0, 0.14, 0))
	for y in [0.72, 1.26]:
		M.ring(r, 1.205, 0.028, P4.dk(), Vector3(0, y, 0))
	P4.bolts(r, 1.23, 24, Vector3(0, 1.88, 0), Vector3.ZERO, 0.022)
	# Schauglas vorne: Säule wächst mit dem Inhalt
	var fm := M.emissive_unique(Color(0.3, 0.3, 0.3), 0.0)
	for a in [0.0, PI]:
		var q := Node3D.new()
		q.rotation.y = a + 0.45
		r.add_child(q)
		P4.sl(q, 0.06, 1.42, 0.34, P4.dk(), Vector3(1.205, 1.0, 0), 0.03, 0.02)
		P4.off(M.rbox(q, Vector3(0.02, 1.26, 0.20), F.glass(Color(0.75, 0.9, 1.0), 0.18), Vector3(1.245, 1.0, 0), 0.006))
		for k in 5:
			M.rbox(q, Vector3(0.015, 0.012, 0.09), P4.steel(), Vector3(1.25, 0.46 + k * 0.27, 0.13), 0.003)
	var sa := []
	for a in [0.0, PI]:
		var q := Node3D.new()
		q.rotation.y = a + 0.45
		q.position.y = 0.40
		r.add_child(q)
		P4.off(M.rbox(q, Vector3(0.02, 1.2, 0.16), fm, Vector3(1.238, 0.6, 0), 0.004))
		sa.append(q)
	p["saeulen"] = sa
	p["fluid_mat"] = fm
	# Leiter, Mannloch, Entlüftung
	for s in [-1, 1]:
		F.beam(r, Vector3(s * 0.13, 0.2, 1.29), Vector3(s * 0.13, 1.98, 1.29), 0.03, P4.steel())
	for k in 9:
		F.beam(r, Vector3(-0.13, 0.38 + k * 0.18, 1.29), Vector3(0.13, 0.38 + k * 0.18, 1.29), 0.02, P4.steel())
	P4.cy(r, 0.24, 0.24, 0.07, P4.hull(), Vector3(0.0, 2.42, 0.0))
	M.ring(r, 0.13, 0.016, M.paint(Color(0.75, 0.08, 0.06), 0.4), Vector3(0, 2.52, 0))
	P4.cy(r, 0.05, 0.05, 0.34, P4.hull(), Vector3(-0.62, 2.22, 0.3))
	SF.railing(r, Vector3(-0.72, 2.02, 0.72), Vector3(0.72, 2.02, 0.72), 0.26)
	for k in 4:
		var d := Vector3(cos(k * PI * 0.5), 0, sin(k * PI * 0.5))
		P4.flange(r, d * 1.40 + Vector3(0, 0.32, 0), k % 2 == 0)


## Tunnelrohr: das Rohr taucht in eine Betonmuffe ab. Der Pfeil (+X) zeigt in Tunnelrichtung
static func pipe_tunnel(r: Node3D, p: Dictionary) -> void:
	var pm := M.paint(Color(0.5, 0.53, 0.57), 0.32)
	P4.cy(r, 0.14, 0.14, 0.36, pm, Vector3(-0.32, 0.3, 0), Z90)
	P4.cy(r, 0.19, 0.19, 0.05, P4.steel(), Vector3(-0.475, 0.3, 0), Z90)
	P4.bolts(r, 0.165, 6, Vector3(-0.452, 0.3, 0), Z90, 0.014)
	M.tube(r, [Vector3(-0.16, 0.3, 0), Vector3(0.10, 0.3, 0), Vector3(0.30, 0.02, 0)], 0.14, pm, 0.16)
	P4.sl(r, 0.52, 0.16, 0.62, M.concrete(), Vector3(0.20, 0.08, 0), 0.07, 0.03)
	P4.sl(r, 0.30, 0.20, 0.50, P4.hull(), Vector3(0.10, 0.20, 0), 0.06, 0.03)
	M.ring(r, 0.155, 0.022, P4.yel(), Vector3(-0.05, 0.3, 0), Z90)
	for s in [-1, 1]:
		M.rbox(r, Vector3(0.18, 0.012, 0.045), P4.yel(), Vector3(0.33, 0.165, s * 0.10), 0.004, Vector3(0, s * 0.62, 0))
	var fm := M.emissive_unique(Color(0.3, 0.3, 0.3), 0.0)
	P4.off(M.sphere(r, 0.05, fm, Vector3(0.10, 0.31, 0.0), Vector3(1.3, 0.6, 1.3)))
	p["fluid_mat"] = fm


## Steigrohr: Rohrkreuz unten, Steigleitung mit Schellen und Leuchtring durch die Decke, Rohrkreuz oben
static func pipe_riser(r: Node3D, p: Dictionary, h: float) -> void:
	var pm := M.paint(Color(0.5, 0.53, 0.57), 0.32)
	var fm := M.emissive_unique(Color(0.3, 0.3, 0.3), 0.0)
	for e in [[0.0, "arms"], [h, "arms_o"]]:
		var y: float = e[0]
		M.sphere(r, 0.20, pm, Vector3(0, y + 0.3, 0))
		var arms := []
		for k in 4:
			var arm := Node3D.new()
			arm.rotation.y = -k * PI * 0.5
			r.add_child(arm)
			P4.cy(arm, 0.14, 0.14, 0.5, pm, Vector3(0.25, y + 0.3, 0), Z90)
			P4.cy(arm, 0.19, 0.19, 0.05, P4.steel(), Vector3(0.475, y + 0.3, 0), Z90)
			P4.bolts(arm, 0.165, 6, Vector3(0.452, y + 0.3, 0), Z90, 0.014)
			arms.append(arm)
		p[e[1]] = arms
		# Fußplatte mit gelbem Rand
		P4.sl(r, 0.78, 0.05, 0.78, P4.dk(), Vector3(0, y + 0.025, 0), 0.10, 0.015)
		M.turned(r, "p5_ri", [[0.0, 0.0], [0.30, 0.0], [0.30, 0.03], [0.235, 0.09], [0.20, 0.16], [0.0, 0.16]], P4.hull(), Vector3(0, y + 0.04, 0))
		P4.bolts(r, 0.265, 8, Vector3(0, y + 0.075, 0), Vector3.ZERO, 0.018)
		for s in [-1, 1]:
			for z in [-1, 1]:
				M.rbox(r, Vector3(0.16, 0.012, 0.045), P4.yel(), Vector3(s * 0.31, y + 0.053, z * 0.31), 0.004, Vector3(0, s * z * PI * 0.25, 0))
	# Steigleitung mit Schauglas
	P4.cy(r, 0.155, 0.155, h, pm, Vector3(0, 0.3 + h * 0.5, 0))
	var n := maxi(2, int(round(h / 0.6)))
	for i in n:
		var y := 0.3 + h * (i + 0.5) / n
		M.ring(r, 0.165, 0.024, P4.steel() if i % 2 == 0 else P4.yel(), Vector3(0, y, 0))
	P4.off(P4.cy(r, 0.162, 0.162, 0.30, fm, Vector3(0, minf(1.05, h * 0.5 + 0.15), 0)))
	for k in 4:
		var a := k * PI * 0.5 + PI * 0.25
		M.rbox(r, Vector3(0.03, 0.36, 0.03), P4.dk(), Vector3(cos(a) * 0.165, minf(1.05, h * 0.5 + 0.15), sin(a) * 0.165), 0.008)
	# Handrad oben
	P4.cy(r, 0.05, 0.05, 0.16, P4.steel(), Vector3(0, h + 0.54, 0))
	M.ring(r, 0.13, 0.018, M.paint(Color(0.75, 0.10, 0.06), 0.35), Vector3(0, h + 0.62, 0))
	for k in 2:
		M.rbox(r, Vector3(0.25, 0.018, 0.022), M.paint(Color(0.75, 0.10, 0.06), 0.35), Vector3(0, h + 0.62, 0), 0.006, Vector3(0, k * PI * 0.5, 0))
	p["fluid_mat"] = fm


## Kernreaktor: Druckbehälter mit blau leuchtendem Becken, Steuerstäbe im Kranz, vier Kühlkreisläufe
static func reactor(r: Node3D, p: Dictionary) -> void:
	F.plate(r, 3.94, 3.94, 0.18)
	M.turned(r, "p5_re_s", [[0.0, 0.0], [1.52, 0.0], [1.56, 0.06], [1.56, 0.50], [1.46, 0.58], [1.36, 0.60], [1.36, 1.10], [1.44, 1.14], [1.44, 1.24], [1.30, 1.28], [1.20, 1.28], [1.20, 0.92], [0.0, 0.92]], M.concrete(), Vector3(0, 0.18, 0))
	for k in 12:
		var a := k * TAU / 12
		var d := Vector3(cos(a), 0, sin(a))
		M.taper(r, [d * 1.62 + Vector3(0, 0.18, 0), d * 1.52 + Vector3(0, 0.80, 0), d * 1.46 + Vector3(0, 1.40, 0)], 0.075, [1.35, 1.0, 0.8], P4.hull())
	# Becken: Wasser leuchtet blau (Tscherenkow-Licht)
	var wm := M.emissive_unique(Color(0.10, 0.45, 1.0), 0.4)
	wm.albedo_color = Color(0.03, 0.12, 0.30)
	P4.off(P4.cy(r, 1.19, 1.19, 0.05, wm, Vector3(0, 1.30, 0)))
	p["glow_mat"] = wm
	M.ring(r, 1.20, 0.05, P4.steel(), Vector3(0, 1.45, 0))
	# Kern: Brennelemente und Steuerstäbe
	var stab := []
	for i in 5:
		for j in 5:
			if absi(i - 2) + absi(j - 2) > 3:
				continue
			var q := Vector3((i - 2) * 0.30, 1.32, (j - 2) * 0.30)
			M.rbox(r, Vector3(0.22, 0.10, 0.22), P4.steel(), q, 0.02)
			if (i + j) % 2 == 0:
				var n := Node3D.new()
				n.position = q + Vector3(0, 0.02, 0)
				r.add_child(n)
				P4.cy(n, 0.035, 0.035, 0.95, P4.steel(), Vector3(0, 0.45, 0))
				P4.cy(n, 0.055, 0.055, 0.10, P4.yel(), Vector3(0, 0.92, 0))
				stab.append(n)
	p["staebe"] = stab
	# Kranbrücke über dem Kern
	for s in [-1, 1]:
		M.taper(r, [Vector3(s * 1.66, 0.18, -0.55), Vector3(s * 1.62, 2.75, -0.30)], 0.09, [1.3, 0.9], P4.hull())
		M.taper(r, [Vector3(s * 1.66, 0.18, 0.55), Vector3(s * 1.62, 2.75, 0.30)], 0.09, [1.3, 0.9], P4.hull())
		P4.sl(r, 0.30, 0.20, 0.86, P4.light_hull(), Vector3(s * 1.62, 2.82, 0), 0.06, 0.03)
	for z in [-0.24, 0.24]:
		P4.sl(r, 3.3, 0.20, 0.13, P4.yel(), Vector3(0, 2.98, z), 0.03, 0.02)
	var kr := Node3D.new()
	kr.position = Vector3(0, 3.02, 0)
	r.add_child(kr)
	P4.sl(kr, 0.52, 0.30, 0.70, P4.light_hull(), Vector3(0, 0.22, 0), 0.07, 0.03)
	P4.cy(kr, 0.10, 0.10, 0.40, P4.dk(), Vector3(0, 0.10, 0), X90)
	P4.cy(kr, 0.014, 0.014, 0.75, P4.black(), Vector3(0, -0.42, 0))
	P4.cy(kr, 0.07, 0.04, 0.12, P4.yel(), Vector3(0, -0.82, 0))
	p["kran"] = kr
	# Kühltürme/Druckspeicher in den Ecken, Leitungen zum Behälter
	for k in 4:
		var a := PI * 0.25 + k * PI * 0.5
		var c := Vector3(cos(a), 0, sin(a)) * 2.18 + Vector3(0, 0.18, 0)
		P4.column(r, c, 0.27, 1.72, P4.light_hull())
		M.tube(r, [c + Vector3(0, 1.3, 0), c * Vector3(0.86, 1, 0.86) + Vector3(0, 1.3, 0), c * Vector3(0.70, 1, 0.70) + Vector3(0, 0.75, 0), c * Vector3(0.60, 1, 0.60) + Vector3(0, 0.75, 0)], 0.075, P4.copper() if k % 2 == 0 else M.paint(Color(0.10, 0.28, 0.62), 0.35), 0.14)
	var l := M.emissive_unique(Color(0.3, 1.0, 0.4), 2.0)
	for s in [-1, 1]:
		P4.off(M.rbox(r, Vector3(0.012, 0.05, 0.62), l, Vector3(1.735 * s, 0.62, 0), 0.004))
	p["lamp"] = l
	P4.console(r, Vector3(0.95, 0.20, 1.72), 0.35)
	SF.display(r, Vector3(-0.8, 0.62, 1.60), 0.0, 0.5, 0.3)
	for z in [-0.9, 0.9]:
		P4.flange(r, Vector3(1.90, 0.4, z), true, Color(0.95, 0.35, 0.10))
		P4.flange(r, Vector3(-1.90, 0.4, z), true, Color(0.16, 0.34, 0.7))
	for x in [-0.9, 0.9]:
		for z in [-1.90, 1.90]:
			P4.flange(r, Vector3(x, 0.4, z), false, Color(0.16, 0.34, 0.7))
	p["steam"] = M.particles(r, Vector3(-1.54, 2.1, -1.54), "steam")
	p["light"] = M.light(r, Vector3(0, 2.0, 0), Color(0.25, 0.55, 1.0), 6.0)


## Dampfturbine: Hoch- und Niederdruckteil, dahinter der Generator
static func turbine(r: Node3D, p: Dictionary) -> void:
	P4.base(r, 3.92, 1.92, 0.14)
	var c := Vector3(0, 0.82, 0)
	M.turned(r, "p5_tu", [[0.0, -1.55], [0.24, -1.55], [0.34, -1.48], [0.34, -1.20], [0.46, -1.06], [0.52, -0.86], [0.44, -0.62], [0.50, -0.50], [0.70, -0.20], [0.74, 0.08], [0.62, 0.36], [0.40, 0.44], [0.36, 0.52], [0.0, 0.54]], P4.light_hull(), c, Vector3(0, 0, -PI * 0.5))
	for e in [[-0.86, 0.53], [-0.44, 0.545], [0.02, 0.745]]:
		M.ring(r, e[1], 0.034, P4.dk(), c + Vector3(e[0], 0, 0), Z90)
	P4.bolts(r, 0.62, 18, c + Vector3(0.38, 0, 0), Z90, 0.024)
	var gm := M.emissive_unique(Color(1.0, 0.42, 0.10), 0.3)
	for x in [-0.72, -0.20]:
		P4.off(M.ring(r, 0.50 if x < -0.5 else 0.70, 0.016, gm, c + Vector3(x, 0, 0), Z90))
	p["glow_mat"] = gm
	# Generator mit Rippen
	P4.cy(r, 0.52, 0.52, 1.05, P4.hull(), c + Vector3(1.10, 0, 0), Z90)
	for k in 9:
		M.ring(r, 0.53, 0.018, P4.dk(), c + Vector3(0.66 + k * 0.11, 0, 0), Z90)
	P4.sl(r, 0.52, 0.22, 0.56, P4.light_hull(), c + Vector3(1.10, 0.58, 0), 0.06, 0.03)
	for k in 3:
		_iso(r, c + Vector3(1.10, 0.70, -0.18 + k * 0.18), 3, 0.9)
	# Welle mit sichtbarem Laufrad zwischen Turbine und Generator
	var w := Node3D.new()
	w.position = c + Vector3(-1.62, 0, 0)
	w.rotation.y = PI * 0.5
	r.add_child(w)
	for k in 14:
		var a := k * TAU / 14
		M.rbox(w, Vector3(0.18, 0.06, 0.014), P4.steel(), Vector3(cos(a), sin(a), 0) * 0.17, 0.005, Vector3(0.55, 0, a))
	M.turned(w, "se_n", [[0.0, 0.0], [0.09, 0.0], [0.09, 0.03], [0.06, 0.09], [0.0, 0.12]], P4.brass(), Vector3.ZERO, Vector3(-PI * 0.5, 0, 0))
	M.ring(r, 0.27, 0.035, P4.steel(), c + Vector3(-1.60, 0, 0), Z90)
	p["wheel"] = w
	for x in [-1.25, -0.2, 0.70, 1.45]:
		P4.sl(r, 0.20, 0.46, 0.86, P4.dk(), Vector3(x, 0.33, 0), 0.07, 0.04, Vector3.ZERO, 0.03)
	# Heißdampf hinein, Überströmrohr
	M.tube(r, [c + Vector3(-0.90, 0.40, 0), c + Vector3(-0.90, 0.92, 0), c + Vector3(-0.05, 0.92, 0), c + Vector3(-0.05, 0.62, 0)], 0.11, P4.copper(), 0.22)
	for x in [-0.90, -0.05]:
		P4.cy(r, 0.16, 0.16, 0.05, P4.steel(), c + Vector3(x, 0.72, 0))
	P4.console(r, Vector3(0.30, 0.15, 0.74), 0.0)
	P4.gauge(r, c + Vector3(-0.72, 0.10, 0.50), 0.0, 0.07, ORANGE)
	p["steam"] = M.particles(r, Vector3(0.0, 1.75, -0.55), "steam")
	for s in [-1, 1]:
		P4.flange(r, Vector3(1.88 * s, 0.42, -0.5), true, Color(0.95, 0.35, 0.10))


## Verwerter: von allen Seiten laufen Bänder in die Brechwalzen, vorne steht der Materialdrucker
const EINLAUF := 0.5             # Länge der Bänder in den vier Einwürfen (Kacheln)


## Stück Förderband in einem Einwurf, q zeigt mit +X nach außen (Verwerter, Versorgungsdepot)
static func band_ein(q: Node3D, p: Dictionary) -> void:
	var kn: Dictionary = P4.kerbe
	var o := Node3D.new()
	o.position.x = kn["kante"] - EINLAUF / kn["k"]
	o.rotation.y = PI
	o.scale = Vector3.ONE / float(kn["k"])
	q.add_child(o)
	var mi := M.add(o, P4.auslauf_mesh(0, EINLAUF, true), null, Vector3(0, 0.004, 0), Vector3.ZERO, false)
	mi.set_meta("nowear", true)
	mi.set_meta("lang", EINLAUF)
	M.rbox(mi, Vector3(EINLAUF - 0.02, 0.02, 0.98), P4.black(), Vector3(-EINLAUF * 0.5, 0.002, 0), 0.004)
	p["einwurf"].append(mi)



static func recycler(r: Node3D, p: Dictionary) -> void:
	P4.base(r, 2.94, 2.94, 0.14)
	P4.sl(r, 2.26, 0.86, 2.26, P4.hull(), Vector3(0, 0.62, 0), 0.30, 0.06)
	P4.sl(r, 2.32, 0.12, 2.32, P4.yel(), Vector3(0, 1.04, 0), 0.31, 0.04)
	# Einwürfe an allen vier Seiten mit Gummilamellen und einem Stück Förderband, das an das Band davor anschließt
	p["einwurf"] = []
	for k in 4:
		var q := Node3D.new()
		q.rotation.y = k * PI * 0.5
		r.add_child(q)
		P4.sl(q, 0.44, 0.56, 1.06, P4.dk(), Vector3(1.20, 0.44, 0), 0.06, 0.03)
		P4.off(M.rbox(q, Vector3(0.02, 0.57, 0.80), P4.black(), Vector3(1.415, 0.295, 0), 0.004))
		for i in 7:
			M.rbox(q, Vector3(0.018, 0.30, 0.095), P4.hose(), Vector3(1.432, 0.42, -0.33 + i * 0.11), 0.004, Vector3(0, 0, 0.10))
		P4.sl(q, 0.10, 0.06, 1.10, P4.yel(), Vector3(1.40, 0.72, 0), 0.02, 0.015)
		band_ein(q, p)
	# Trichter mit zwei Brechwalzen
	var tr := Vector3(0, 1.08, 0)
	M.add(r, G.cached("p5_vt", func(): return G.with_tangents(G.loft([
		[Vector3(0, 0.0, 0), Vector3(0.80, 0, 0), Vector3(0, 0, 0.80), 6.0],
		[Vector3(0, 0.50, 0), Vector3(1.06, 0, 0), Vector3(0, 0, 1.06), 6.0],
		[Vector3(0, 0.58, 0), Vector3(1.10, 0, 0), Vector3(0, 0, 1.10), 6.0]], 40, true, false))), P4.light_hull(), tr)
	var innen: StandardMaterial3D = M.paint(Color(0.16, 0.15, 0.15), 0.6).duplicate()
	innen.cull_mode = BaseMaterial3D.CULL_DISABLED
	M.add(r, G.cached("p5_vi", func(): return G.with_tangents(G.loft([
		[Vector3(0, 0.06, 0), Vector3(0.74, 0, 0), Vector3(0, 0, 0.74), 6.0],
		[Vector3(0, 0.52, 0), Vector3(1.02, 0, 0), Vector3(0, 0, 1.02), 6.0],
		[Vector3(0, 0.585, 0), Vector3(1.09, 0, 0), Vector3(0, 0, 1.09), 6.0]], 40, true, false))), innen, tr)
	var gm := M.emissive_unique(Color(1.0, 0.38, 0.06), 0.4)
	gm.albedo_color = Color(0.20, 0.06, 0.02)
	P4.off(P4.sl(r, 1.40, 0.02, 1.40, gm, tr + Vector3(0, 0.07, 0), 0.2, 0.005))
	p["glow_mat"] = gm
	var wz := []
	for s in [-1, 1]:
		var w := Node3D.new()
		w.position = tr + Vector3(s * 0.36, 0.26, 0)
		r.add_child(w)
		P4.cy(w, 0.17, 0.17, 1.62, P4.dk(), Vector3.ZERO, X90)
		for j in 8:
			for i in 6:
				var a := i * TAU / 6.0 + j * 0.42 + (0.26 if s > 0 else 0.0)
				M.taper(w, [Vector3(cos(a) * 0.15, sin(a) * 0.15, -0.70 + j * 0.2), Vector3(cos(a + 0.12) * 0.30, sin(a + 0.12) * 0.30, -0.70 + j * 0.2)], 0.055, [1.3, 0.45], P4.steel())
		wz.append(w)
	p["walzen"] = wz
	# Bügel mit Lampe und Schornstein
	for z in [-0.95, 0.95]:
		M.tube(r, [Vector3(-0.98, 1.5, z), Vector3(-0.90, 2.05, z), Vector3(0.90, 2.05, z), Vector3(0.98, 1.5, z)], 0.045, P4.yel(), 0.16)
	P4.cy(r, 0.13, 0.15, 1.5, P4.hull(), Vector3(-1.24, 0.9, -1.24))
	M.ring(r, 0.14, 0.03, P4.dk(), Vector3(-1.24, 1.66, -1.24))
	p["smoke"] = M.particles(r, Vector3(-1.24, 1.78, -1.24), "steam")
	P4.column(r, Vector3(-1.22, 0.14, 1.22), 0.17, 0.95, P4.copper())
	# Materialdrucker an der Ecke: Schacht, Anzeige, Marke
	P4.sl(r, 0.62, 1.12, 0.62, P4.light_hull(), Vector3(1.14, 0.70, 1.14), 0.10, 0.04)
	SF.display(r, Vector3(1.14, 1.02, 1.46), 0.0, 0.42, 0.26)
	P4.sl(r, 0.44, 0.20, 0.05, P4.black(), Vector3(1.14, 0.60, 1.45), 0.04, 0.015)
	P4.off(M.rbox(r, Vector3(0.36, 0.02, 0.02), M.emissive(CYAN, 2.2), Vector3(1.14, 0.70, 1.475), 0.004))
	var mk := Node3D.new()
	mk.position = Vector3(1.14, 1.44, 1.14)
	r.add_child(mk)
	P4.cy(mk, 0.19, 0.19, 0.045, P4.brass(), Vector3.ZERO, X90)
	M.ring(mk, 0.17, 0.018, M.chrome(Color(1.0, 0.80, 0.35), 0.2), Vector3(0, 0, 0.024), X90)
	P4.cy(mk, 0.075, 0.075, 0.06, M.chrome(Color(1.0, 0.80, 0.35), 0.2), Vector3.ZERO, X90)
	p["marke"] = mk
	P4.lampe(r, Vector3(0.98, 1.12, -0.98), p)


## Bewegung und Licht je Bild
static func update(p: Dictionary, b, dt: float, night: float) -> void:
	match b.type:
		"medium_pole", "big_pole":
			p["mast"].rotation.y = b.blick + b.dir * PI * 0.5
		"power_switch":
			p["hebel"].rotation.z = lerp_angle(p["hebel"].rotation.z, 0.0 if b.an else 1.05, minf(1.0, dt * 9.0))
			p["lamp"].emission = Color(0.3, 1.0, 0.4) if b.an else Color(1.0, 0.25, 0.12)
		"accumulator":
			var f: float = b.stand()
			p["glow_mat"].emission_energy_multiplier = 0.08 + f * (1.5 + 0.5 * night) + (0.5 * absf(sin(b.anim * 4.0)) if b.fluss > 1.0 else 0.0)
		"substation":
			p["glow_mat"].emission_energy_multiplier = (0.8 + 1.6 * night) if b.versorgt() else 0.05
		"fluid_tank", "pipe_tunnel":
			var fl: String = b.current_fluid()
			var fm: StandardMaterial3D = p["fluid_mat"]
			var voll: float = b.fill() if fl != "" else 0.0
			var col: Color = Data.FLUIDS[fl]["color"] if fl != "" else Color(0.2, 0.2, 0.2)
			fm.albedo_color = col
			fm.emission = col
			fm.emission_energy_multiplier = 0.35 + 0.4 * night if voll > 0.0 else 0.0
			for q in p.get("saeulen", []):
				q.scale.y = maxf(0.004, voll)
		"nuclear_reactor":
			var k: float = b.last_k
			p["glut"] = lerpf(float(p.get("glut", 0.0)), k, minf(1.0, dt * 0.8))
			var gl: float = p["glut"]
			p["glow_mat"].emission_energy_multiplier = 0.25 + gl * (3.2 + 0.25 * sin(Time.get_ticks_msec() * 0.002)) + night * 0.4
			p["light"].light_energy = gl * (0.9 + 1.8 * night)
			for i in p["staebe"].size():
				p["staebe"][i].position.y = 1.34 - 0.42 * (1.0 - gl) + 0.01 * sin(b.anim * 2.0 + i)
			p["kran"].position.x = sin(b.anim * 0.12) * 0.9 if b.fuel > 0 else 0.0
			p["steam"].emitting = gl > 0.3
			p["lamp"].emission = Color(0.3, 1.0, 0.4) if b.working else Color(1.0, 0.55, 0.12)
		"recycler":
			p["an"] = move_toward(float(p.get("an", 0.0)), float(b.working), dt * 1.5)
			var an: float = p["an"]
			for k in 2:
				p["walzen"][k].rotation.z += dt * an * 3.4 * (-1.0 if k == 0 else 1.0)
			p["glow_mat"].emission_energy_multiplier = 0.15 + an * (2.2 + 0.5 * sin(b.anim * 9.0))
			p["marke"].rotation.y += dt * (0.5 + an)
			p["marke"].visible = b.fach > 0
			p["smoke"].emitting = b.working
			p["lamp"].emission = S3.farbe(b)
			p["lamp"].emission_energy_multiplier = 3.0
		"steam_turbine":
			var la := clampf(b.last_kj * 60.0 / b.supply_kw, 0.0, 1.0) if b.working else 0.0
			p["wheel"].rotation.z -= dt * (1.0 * float(la > 0.0) + 14.0 * la)
			p["glow_mat"].emission_energy_multiplier = 0.15 + la * (1.8 + 0.8 * night)
			p["steam"].emitting = la > 0.05

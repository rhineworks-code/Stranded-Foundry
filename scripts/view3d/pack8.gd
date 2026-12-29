extends RefCounted
## Gebäude für den Modus „Neue Heimat“: Wohnmodul, Versorgungsdepot, Landeplatz. Vorderseite nach +X, 1 Einheit = 1 Kachel
## im Grundmaß (models.gd vergrößert auf die Stellfläche).

const M := preload("res://scripts/view3d/mat.gd")
const G := preload("res://scripts/view3d/meshgen.gd")
const SF := preload("res://scripts/view3d/scifi.gd")
const F := preload("res://scripts/view3d/f2100.gd")
const P4 := preload("res://scripts/view3d/pack4.gd")
const P5 := preload("res://scripts/view3d/pack5.gd")
const X90 := P4.X90
const Z90 := P4.Z90
const WARM := Color(1.0, 0.74, 0.42)
const BLAU := Color(0.30, 0.62, 1.0)

const TYPES := ["habitat", "supply_depot", "landing_site"]
const HOCH := {"habitat": 2.3, "supply_depot": 2.6, "landing_site": 1.2}


static func build(type: String, r: Node3D, p: Dictionary) -> void:
	match type:
		"habitat": wohnmodul(r, p)
		"supply_depot": depot(r, p)
		"landing_site": landeplatz(r, p)
	p["status"] = M.at(r, HOCH[type])


static func weiss() -> Material: return SF.hull(Color(0.86, 0.87, 0.88))
static func blau() -> Material: return M.paint(Color(0.06, 0.26, 0.62), 0.38)
static func holz() -> Material: return M.paint(Color(0.42, 0.27, 0.15), 0.75)


## Fenster mit Rahmen, Glas und warmem Licht dahinter; Blick nach +X des Knotens q
static func fenster(q: Node3D, pos: Vector3, b: float, h: float, licht: Material) -> void:
	P4.sl(q, 0.05, h + 0.10, b + 0.10, P4.dk(), pos, 0.06, 0.02)
	P4.off(P4.sl(q, 0.03, h, b, licht, pos + Vector3(0.018, 0, 0), 0.05, 0.01))
	M.rbox(q, Vector3(0.02, h, 0.022), P4.dk(), pos + Vector3(0.036, 0, 0), 0.004)


## Pflanzkasten mit Grün
static func kasten(r: Node3D, pos: Vector3, lang: float, quer := false) -> void:
	var n := Node3D.new()
	n.position = pos
	n.rotation.y = PI * 0.5 if quer else 0.0
	r.add_child(n)
	P4.sl(n, lang, 0.16, 0.22, weiss(), Vector3(0, 0.08, 0), 0.04, 0.02)
	M.rbox(n, Vector3(lang - 0.05, 0.02, 0.16), M.paint(Color(0.12, 0.08, 0.05), 0.95), Vector3(0, 0.155, 0), 0.005)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(pos.x * 100.0 + pos.z * 37.0 + 900.0)
	var gruen := [M.paint(Color(0.10, 0.34, 0.08), 0.7), M.paint(Color(0.20, 0.44, 0.10), 0.7), M.paint(Color(0.55, 0.14, 0.20), 0.7)]
	for i in int(lang * 26.0):
		var x := rng.randf_range(-lang * 0.46, lang * 0.46)
		var z := rng.randf_range(-0.07, 0.07)
		var h := rng.randf_range(0.10, 0.24)
		M.taper(n, [Vector3(x, 0.15, z), Vector3(x + rng.randf_range(-0.05, 0.05), 0.15 + h, z + rng.randf_range(-0.05, 0.05))], 0.018, [1.0, 1.7, 0.2], gruen[0 if rng.randf() < 0.55 else (1 if rng.randf() < 0.85 else 2)])


## Wohnmodul: liegende Kapsel auf Stützen, Türvorbau mit Treppe, große Fenster, Sonnendach und Pflanzkästen
static func wohnmodul(r: Node3D, p: Dictionary) -> void:
	P4.base(r, 2.94, 2.94, 0.10)
	var licht := M.emissive_unique(WARM, 0.5)
	licht.albedo_color = Color(0.13, 0.18, 0.22)          # bei Tag dunkles Glas, nachts warmes Licht
	licht.metallic = 0.35
	licht.roughness = 0.08
	p["fenster"] = licht
	# Kapsel entlang Z
	var k := Node3D.new()
	k.position = Vector3(-0.28, 0.98, 0)
	k.rotation = X90
	r.add_child(k)
	M.turned(k, "p8_kapsel", [[0.0, -1.34], [0.36, -1.33], [0.60, -1.25], [0.72, -1.10], [0.76, -0.94], [0.76, 0.94], [0.72, 1.10], [0.60, 1.25], [0.36, 1.33], [0.0, 1.34]], weiss())
	for y in [-0.96, -0.32, 0.32, 0.96]:
		M.ring(k, 0.765, 0.026, P4.hull(), Vector3(0, y, 0))
	for y in [-1.06, 1.06]:
		M.ring(k, 0.735, 0.030, blau(), Vector3(0, y, 0))
	# Stützen
	for z in [-0.80, 0.0, 0.80]:
		P4.sl(r, 1.10, 0.26, 0.16, P4.dk(), Vector3(-0.28, 0.24, z), 0.05, 0.03)
		for x in [-0.72, 0.16]:
			M.taper(r, [Vector3(x, 0.14, z), Vector3(x * 0.7 - 0.08, 0.46, z)], 0.05, [1.3, 1.0], P4.steel())
	# Stirnfenster rund
	for s in [-1, 1]:
		var q := Node3D.new()
		q.position = Vector3(-0.28, 1.02, s * 1.32)
		q.rotation.y = -s * PI * 0.5
		r.add_child(q)
		P4.cy(q, 0.34, 0.36, 0.10, P4.dk(), Vector3(-0.02, 0, 0), Z90)
		P4.off(P4.cy(q, 0.28, 0.28, 0.03, licht, Vector3(0.035, 0, 0), Z90))
		M.ring(q, 0.30, 0.022, P4.steel(), Vector3(0.04, 0, 0), Z90)
	# Fensterband hinten
	var hin := Node3D.new()
	hin.rotation.y = PI
	r.add_child(hin)
	for z in [-0.62, 0.0, 0.62]:
		fenster(hin, Vector3(1.035, 1.08, z), 0.44, 0.34, licht)
	# Türvorbau
	P4.sl(r, 0.66, 1.16, 0.96, weiss(), Vector3(0.66, 0.80, 0), 0.14, 0.05)
	P4.sl(r, 0.70, 0.07, 1.02, blau(), Vector3(0.68, 1.41, 0), 0.14, 0.02)
	P4.sl(r, 0.04, 0.86, 0.46, P4.dk(), Vector3(0.985, 0.74, 0), 0.06, 0.015)
	P4.sl(r, 0.03, 0.78, 0.38, P4.light_hull(), Vector3(1.002, 0.74, 0), 0.05, 0.012)
	P4.off(P4.sl(r, 0.02, 0.26, 0.20, licht, Vector3(1.018, 0.94, 0), 0.03, 0.006))
	P4.off(M.rbox(r, Vector3(0.02, 0.02, 0.44), M.emissive(BLAU, 2.0), Vector3(1.01, 1.20, 0), 0.005))
	for s in [-1, 1]:
		fenster(r, Vector3(0.44, 1.05, s * 0.80), 0.34, 0.34, licht)
	# Treppe und Geländer
	for i in 3:
		M.rbox(r, Vector3(0.16, 0.035, 0.56), P4.steel(), Vector3(1.08 + i * 0.13, 0.29 - i * 0.08, 0), 0.008)
	for s in [-1, 1]:
		M.tube(r, [Vector3(1.02, 0.34, s * 0.30), Vector3(1.02, 0.74, s * 0.30), Vector3(1.40, 0.52, s * 0.30), Vector3(1.40, 0.13, s * 0.30)], 0.014, P4.yel(), 0.05)
	# Dach: Solarfeld, Klimagerät, Antenne
	for i in 3:
		var so := Node3D.new()
		so.position = Vector3(-0.42, 1.80, -0.74 + i * 0.52)
		so.rotation.z = 0.20
		r.add_child(so)
		P4.sl(so, 0.78, 0.03, 0.46, P4.dk(), Vector3.ZERO, 0.02, 0.008)
		M.rbox(so, Vector3(0.73, 0.012, 0.41), M.paint(Color(0.02, 0.05, 0.16), 0.15), Vector3(0, 0.018, 0), 0.003)
		M.rbox(so, Vector3(0.05, 0.12, 0.05), P4.steel(), Vector3(0, -0.06, 0), 0.01)
	P4.sl(r, 0.34, 0.20, 0.30, P4.hull(), Vector3(-0.30, 1.80, 0.98), 0.05, 0.03)
	P4.vent(r, Vector3(-0.125, 1.81, 0.98), PI * 0.5, 0.22, 0.12, 4)
	M.taper(r, [Vector3(0.10, 1.66, -1.02), Vector3(0.10, 2.36, -1.02)], 0.016, [1.6, 0.6], P4.steel())
	P4.off(M.sphere(r, 0.022, M.emissive(Color(1.0, 0.2, 0.12), 2.4), Vector3(0.10, 2.38, -1.02)))
	# Vorgarten
	kasten(r, Vector3(0.98, 0.11, 0.98), 0.86)
	kasten(r, Vector3(0.98, 0.11, -0.98), 0.86)
	P4.sl(r, 0.56, 0.05, 0.20, holz(), Vector3(1.02, 0.34, 0.66), 0.03, 0.015)
	for x in [-0.2, 0.2]:
		M.rbox(r, Vector3(0.04, 0.20, 0.16), P4.dk(), Vector3(1.02 + x, 0.22, 0.66), 0.01)
	p["light"] = M.light(r, Vector3(1.25, 1.1, 0), WARM, 4.5)


## Versorgungsdepot: Halle mit Wassertank, Regalen voller Kisten und einem Einwurf an jeder Seite
static func depot(r: Node3D, p: Dictionary) -> void:
	P4.base(r, 2.94, 2.94, 0.14)
	P4.sl(r, 2.20, 0.92, 2.20, weiss(), Vector3(0, 0.66, 0), 0.22, 0.05)
	P4.sl(r, 2.26, 0.09, 2.26, blau(), Vector3(0, 0.98, 0), 0.23, 0.03)
	P4.sl(r, 2.34, 0.10, 2.34, P4.hull(), Vector3(0, 1.15, 0), 0.24, 0.04)
	p["einwurf"] = []
	for k in 4:
		var q := Node3D.new()
		q.rotation.y = k * PI * 0.5
		r.add_child(q)
		P4.sl(q, 0.40, 0.60, 1.00, P4.dk(), Vector3(1.20, 0.46, 0), 0.06, 0.03)
		P4.off(M.rbox(q, Vector3(0.02, 0.56, 0.74), P4.black(), Vector3(1.396, 0.30, 0), 0.004))
		for i in 6:
			M.rbox(q, Vector3(0.016, 0.28, 0.100), P4.hose(), Vector3(1.412, 0.44, -0.30 + i * 0.12), 0.004)
		P4.sl(q, 0.10, 0.05, 1.04, blau(), Vector3(1.38, 0.77, 0), 0.02, 0.012)
		P5.band_ein(q, p)
	# Wassertank mit Schauglas
	var c := Vector3(-0.56, 1.20, -0.56)
	M.turned(r, "p8_tank", [[0.0, 0.0], [0.42, 0.0], [0.46, 0.05], [0.46, 0.92], [0.40, 1.04], [0.24, 1.10], [0.0, 1.12]], weiss(), c)
	for y in [0.16, 0.80]:
		M.ring(r, 0.465, 0.022, blau(), c + Vector3(0, y, 0))
	var fuell := Node3D.new()
	fuell.position = c + Vector3(0.40, 0.14, 0.24)
	r.add_child(fuell)
	P4.sl(r, 0.09, 0.72, 0.13, P4.dk(), c + Vector3(0.40, 0.48, 0.24), 0.02, 0.012, Vector3(0, -0.54, 0))
	var s := P4.off(M.rbox(fuell, Vector3(0.05, 0.64, 0.07), M.emissive(Color(0.25, 0.72, 1.0), 1.5), Vector3(0.03, 0.32, -0.015), 0.01, Vector3(0, -0.54, 0)))
	s.name = "saeule"
	p["wasser"] = fuell
	M.tube(r, [c + Vector3(0, 1.10, 0), c + Vector3(0, 1.28, 0), c + Vector3(0.56, 1.28, 0), c + Vector3(0.56, 0.02, 0)], 0.045, P4.steel(), 0.12)
	# Kistenstapel unter dem Vordach
	var kis := [Color(0.72, 0.44, 0.14), Color(0.16, 0.42, 0.30), Color(0.60, 0.62, 0.60)]
	var stapel := []
	for i in 8:
		var x := 0.24 + (i % 2) * 0.36
		var z := 0.70 - (i / 2 % 2) * 0.36
		var y := 1.20 + (i / 4) * 0.26
		var n := Node3D.new()
		n.position = Vector3(x, y, z)
		n.rotation.y = (i * 7 % 5 - 2) * 0.05
		r.add_child(n)
		P4.sl(n, 0.31, 0.24, 0.31, M.paint(kis[i % 3], 0.6), Vector3(0, 0.125, 0), 0.03, 0.02)
		M.rbox(n, Vector3(0.32, 0.03, 0.06), P4.dk(), Vector3(0, 0.20, 0), 0.006)
		stapel.append(n)
	p["kisten"] = stapel
	for z in [0.16, 0.92]:
		for x in [0.04, 0.82]:
			M.taper(r, [Vector3(x, 1.20, z), Vector3(x, 1.98, z)], 0.022, [1.2, 1.0], P4.steel())
	P4.sl(r, 0.98, 0.05, 0.98, blau(), Vector3(0.43, 2.00, 0.54), 0.08, 0.02)
	# Ausgabe mit Schirm und Schild
	SF.display(r, Vector3(1.105, 1.36, -0.50), PI * 0.5, 0.46, 0.26)
	P4.gauge(r, c + Vector3(0.20, 0.60, 0.43), PI * 0.5, 0.07)
	var gm := M.emissive_unique(Color(0.35, 1.0, 0.70), 1.0)
	P4.off(P4.cy(r, 0.05, 0.05, 0.10, gm, Vector3(0.92, 1.26, -0.92)))
	p["glow_mat"] = gm
	p["light"] = M.light(r, Vector3(0.45, 1.8, 0.55), Color(0.85, 0.95, 1.0), 3.5)


## Landeplatz: Betonplatte mit Zielkreis, Randfeuern und Leitmast
static func landeplatz(r: Node3D, p: Dictionary) -> void:
	P4.sl(r, 4.96, 0.12, 4.96, M.concrete(), Vector3(0, 0.06, 0), 0.40, 0.04)
	P4.sl(r, 4.62, 0.05, 4.62, M.paint(Color(0.13, 0.14, 0.155), 0.85), Vector3(0, 0.13, 0), 0.32, 0.015)
	var gelb := M.paint(Color(0.92, 0.66, 0.08), 0.55)
	var wei := M.paint(Color(0.86, 0.87, 0.86), 0.55)
	# Zielkreise aus flachen Bögen
	for e in [[1.95, 0.10, gelb], [1.18, 0.07, wei]]:
		M.add(r, G.cached("p8_ring%.2f" % e[0], func(): return G.lathe([[e[0], 0.0, 0, 1], [e[0], 0.014, 0, 1], [e[0] - e[1], 0.014, 0, 1], [e[0] - e[1], 0.0, 0, 1]], 72)), e[2], Vector3(0, 0.153, 0), Vector3.ZERO, false)
	for z in [-0.34, 0.34]:
		M.rbox(r, Vector3(1.00, 0.008, 0.14), wei, Vector3(0, 0.159, z), 0.002)
	M.rbox(r, Vector3(0.14, 0.008, 0.68), wei, Vector3(0, 0.159, 0), 0.002)
	for k in 4:
		var q := Node3D.new()
		q.rotation.y = k * PI * 0.5
		r.add_child(q)
		P4.sl(q, 0.14, 0.010, 3.3, SF.hazard(), Vector3(2.20, 0.158, 0), 0.02, 0.004)
	# Rand- und Eckfeuer
	var feuer := M.emissive_unique(BLAU, 1.0)
	p["feuer"] = feuer
	for i in 16:
		var a := i * TAU / 16.0
		var c := Vector3(cos(a) * 2.12, 0.155, sin(a) * 2.12)
		P4.cy(r, 0.055, 0.065, 0.03, P4.dk(), c + Vector3(0, 0.012, 0))
		P4.off(M.sphere(r, 0.036, feuer, c + Vector3(0, 0.034, 0), Vector3(1, 0.6, 1)))
	# Leitmast mit Schüssel und Windsack
	var mx := Vector3(-2.12, 0.14, -2.12)
	F.lattice(r, mx, 0.26, 0.26, 1.5, P4.light_hull())
	P4.sl(r, 0.36, 0.26, 0.36, weiss(), mx + Vector3(0, 1.62, 0), 0.06, 0.03)
	P4.off(P4.sl(r, 0.37, 0.07, 0.30, M.emissive(P4.CYAN, 1.5), mx + Vector3(0.005, 1.64, 0), 0.04, 0.01))
	var an := Node3D.new()
	an.position = mx + Vector3(0, 1.80, 0)
	r.add_child(an)
	var sch := M.turned(an, "p8_sch", [[0.0, 0.0], [0.09, 0.012], [0.18, 0.045], [0.25, 0.10], [0.23, 0.11], [0.16, 0.06], [0.0, 0.025]], P4.light_hull(), Vector3(0.02, 0.16, 0), Vector3(0, 0, -0.7))
	sch.scale = Vector3.ONE * 1.1
	P4.cy(an, 0.025, 0.035, 0.18, P4.dk(), Vector3(0, 0.07, 0))
	p["schuessel"] = an
	var bl := M.emissive_unique(Color(1.0, 0.14, 0.08), 2.0)
	P4.off(M.sphere(r, 0.04, bl, mx + Vector3(0.14, 1.79, 0.14)))
	p["blink"] = bl
	# Tankanschluss und Schlauchtrommel
	P4.sl(r, 0.44, 0.40, 0.62, P4.yel(), Vector3(-2.06, 0.34, 1.96), 0.06, 0.04)
	P4.cy(r, 0.17, 0.17, 0.12, P4.hose(), Vector3(-1.82, 0.36, 1.96), Z90)
	P4.gauge(r, Vector3(-1.84, 0.48, 2.16), 0.0, 0.05)


## je Bild für Gebäude in der Nähe
static func update(p: Dictionary, b, dt: float, night: float) -> void:
	var an: float = 1.0 if b.power_sat > 0.3 else 0.0
	match b.type:
		"habitat":
			var da: bool = b.world.heimat != null and not b.world.heimat.bewohner(b).is_empty() if int(p.get("n_t", 0)) <= 0 else p["da"]
			p["n_t"] = 30 if int(p.get("n_t", 0)) <= 0 else int(p["n_t"]) - 1
			p["da"] = da
			var ziel := an * night * (2.6 if da else 0.6)
			p["hell"] = move_toward(float(p.get("hell", 0.0)), ziel, dt * 1.5)
			p["fenster"].emission_energy_multiplier = p["hell"]
			p["light"].light_energy = an * night * (1.6 if da else 0.6)
		"supply_depot":
			p["wasser"].scale.y = maxf(0.02, b.liter() / b.WASSER_MAX)
			var n := ceili((b.rationen + 3 * (b.waren["clothes"] + b.waren["medicine"] + b.waren["furniture"])) / 50.0)
			for i in p["kisten"].size():
				p["kisten"][i].visible = i < n
			p["glow_mat"].emission_energy_multiplier = 2.2 * an
			p["light"].light_energy = an * night * 1.4
		"landing_site":
			var kommt: bool = b.working
			var t := Time.get_ticks_msec() * 0.001
			p["feuer"].emission_energy_multiplier = an * ((1.6 + 1.6 * sin(t * 6.0)) if kommt else 0.7 + 1.6 * night)
			p["blink"].emission_energy_multiplier = an * (4.0 if fmod(t, 1.4) < 0.2 else 0.15)
			p["schuessel"].rotation.y += dt * 0.5 * an

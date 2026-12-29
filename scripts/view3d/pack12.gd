extends RefCounted
## „Neue Heimat“, fünfter Satz: Frachthof mit Kapsel, Wohnturm, Denkmal der Pioniere, Riesenrad und die gelandete Arche.
## Vorderseite nach +X, 1 Einheit = 1 Kachel.

const M := preload("res://scripts/view3d/mat.gd")
const G := preload("res://scripts/view3d/meshgen.gd")
const SF := preload("res://scripts/view3d/scifi.gd")
const P4 := preload("res://scripts/view3d/pack4.gd")
const P5 := preload("res://scripts/view3d/pack5.gd")
const P8 := preload("res://scripts/view3d/pack8.gd")
const P9 := preload("res://scripts/view3d/pack9.gd")
const P11 := preload("res://scripts/view3d/pack11.gd")
const SCHIFF := preload("res://scripts/view3d/schiff3d.gd")
const MENSCH := preload("res://scripts/view3d/mensch3d.gd")
const ARCHE := preload("res://scripts/view3d/arche3d.gd")
const X90 := P4.X90
const Z90 := P4.Z90

const TYPES := ["freight_yard", "apartment", "monument", "ferris_wheel", "ark"]
const HOCH := {"freight_yard": 4.4, "apartment": 13.6, "monument": 3.0, "ferris_wheel": 10.4, "ark": 13.0}


static func build(type: String, r: Node3D, p: Dictionary) -> void:
	match type:
		"freight_yard": frachthof(r, p)
		"apartment": wohnturm(r, p)
		"monument": denkmal(r, p)
		"ferris_wheel": riesenrad(r, p)
		"ark": ARCHE.gelandet(r, p)
	p["status"] = M.at(r, HOCH[type])


# ---------------------------------------------------------------- Frachthof
const PAD := Vector3(0.95, 0, 0.75)
const ORANGE := Color(0.92, 0.42, 0.08)

static func frachthof(r: Node3D, p: Dictionary) -> void:
	P4.platte(r, 6.94, 0.14, 6.94, M.concrete(), 0.07, 0.16, 0.03)
	# Einwürfe an allen vier Seiten
	p["einwurf"] = []
	for k in 4:
		var q := Node3D.new()
		q.rotation.y = k * PI * 0.5
		r.add_child(q)
		P4.sl(q, 0.46, 0.62, 1.10, P8.weiss(), Vector3(3.17, 0.45, 0), 0.07, 0.03)
		P4.off(M.rbox(q, Vector3(0.02, 0.58, 0.82), P4.black(), Vector3(3.396, 0.31, 0), 0.004))
		for i in 7:
			M.rbox(q, Vector3(0.016, 0.30, 0.100), P4.hose(), Vector3(3.412, 0.45, -0.33 + i * 0.11), 0.004)
		P4.sl(q, 0.12, 0.06, 1.14, M.paint(ORANGE, 0.45), Vector3(3.38, 0.79, 0), 0.02, 0.012)
		P5.band_ein(q, p)
	# Landefläche mit Ring, Kreuz und Fugen
	var pad := Node3D.new()
	pad.position = PAD
	r.add_child(pad)
	P4.cy(pad, 2.10, 2.16, 0.10, P4.hull(), Vector3(0, 0.17, 0))
	P4.cy(pad, 1.86, 1.86, 0.012, M.rubber(Color(0.075, 0.075, 0.08)), Vector3(0, 0.222, 0))
	M.ring(pad, 1.62, 0.035, M.paint(Color(0.94, 0.94, 0.92), 0.5), Vector3(0, 0.200, 0))
	for i in 4:
		var w := i * PI * 0.5 + PI * 0.25
		M.rbox(pad, Vector3(0.62, 0.010, 0.10), P4.yel(), Vector3(cos(w) * 1.05, 0.232, sin(w) * 1.05), 0.003, Vector3(0, -w, 0))
	var pl := M.emissive_unique(Color(0.45, 0.80, 1.0), 0.3)
	p["pad_licht"] = pl
	for i in 12:
		var w := i * TAU / 12.0
		P4.off(P4.cy(pad, 0.045, 0.05, 0.05, pl, Vector3(cos(w) * 1.98, 0.235, sin(w) * 1.98)))
	# Halle: Tor zum Platz, Leitstand mit Glas, Funkschüssel
	P4.sl(r, 1.90, 1.90, 5.70, P8.weiss(), Vector3(-2.30, 1.09, 0.20), 0.14, 0.06)
	P4.sl(r, 2.04, 0.16, 5.84, P4.dk(), Vector3(-2.30, 2.10, 0.20), 0.14, 0.04)
	for z in [-1.50, 0.10, 1.70]:
		P4.sl(r, 0.06, 1.42, 1.26, P4.dk(), Vector3(-1.34, 0.86, z), 0.06, 0.02)
		for k in 6:
			M.rbox(r, Vector3(0.03, 0.18, 1.10), P4.hull(), Vector3(-1.305, 0.28 + k * 0.215, z), 0.012)
		M.rbox(r, Vector3(0.05, 0.05, 1.30), M.paint(ORANGE, 0.45), Vector3(-1.32, 1.62, z), 0.012)
	var fe := M.emissive_unique(P8.WARM, 0.0)
	fe.albedo_color = Color(0.10, 0.15, 0.19)
	fe.metallic = 0.4
	fe.roughness = 0.07
	p["fenster"] = fe
	P4.sl(r, 1.56, 0.92, 1.70, P8.weiss(), Vector3(-2.34, 2.62, -1.60), 0.12, 0.05)
	P9._fenster(r, Vector3(-1.56, 2.30, -1.60), 1.50, 0.62, 0.0, fe, 3)
	P9._fenster(r, Vector3(-2.34, 2.34, -0.75), 1.20, 0.54, -PI * 0.5, fe, 2)
	P4.sl(r, 1.72, 0.10, 1.86, P4.dk(), Vector3(-2.34, 3.12, -1.60), 0.12, 0.03)
	var sch := Node3D.new()
	sch.position = Vector3(-2.35, 2.18, 1.90)
	r.add_child(sch)
	P4.cy(sch, 0.07, 0.10, 0.62, P4.dk(), Vector3(0, 0.31, 0))
	var kopf := Node3D.new()
	kopf.position = Vector3(0, 0.70, 0)
	sch.add_child(kopf)
	p["schuessel"] = kopf
	var ko := Node3D.new()
	ko.rotation.z = -0.62
	kopf.add_child(ko)
	M.turned(ko, "p12_schuessel", [[0.0, 0.02], [0.24, 0.05], [0.46, 0.15], [0.60, 0.29], [0.612, 0.285], [0.47, 0.13], [0.25, 0.02], [0.0, -0.01]], P8.weiss())
	for i in 3:
		var w := i * TAU / 3.0
		M.tube(ko, [Vector3(cos(w) * 0.42, 0.14, sin(w) * 0.42), Vector3(0, 0.56, 0)], 0.010, P4.steel())
	P4.cy(ko, 0.035, 0.05, 0.10, P4.dk(), Vector3(0, 0.56, 0))
	# Ladearm auf Schienen neben dem Platz
	P4.sl(r, 4.40, 0.06, 0.34, P4.dk(), Vector3(0.95, 0.17, -2.05), 0.04, 0.015)
	var kran := Node3D.new()
	kran.position = Vector3(0.95, 0.20, -2.05)
	r.add_child(kran)
	p["kran"] = kran
	P4.sl(kran, 0.70, 0.22, 0.52, M.paint(ORANGE, 0.42), Vector3(0, 0.11, 0), 0.08, 0.04)
	P4.cy(kran, 0.17, 0.21, 0.24, P4.dk(), Vector3(0, 0.34, 0))
	var arm := Node3D.new()
	arm.position = Vector3(0, 0.46, 0)
	kran.add_child(arm)
	p["arm"] = arm
	M.taper(arm, [Vector3(0, 0, 0), Vector3(0, 1.28, 0.16)], 0.11, [1.0, 0.72], M.paint(ORANGE, 0.42))
	P4.cy(arm, 0.12, 0.12, 0.26, P4.dk(), Vector3(0, 1.28, 0.16), Z90)
	M.taper(arm, [Vector3(0, 1.28, 0.16), Vector3(0, 0.98, 1.22)], 0.085, [1.0, 0.70], P8.weiss())
	P4.sl(arm, 0.30, 0.06, 0.30, P4.dk(), Vector3(0, 0.90, 1.24), 0.04, 0.015)
	# Kisten für die Erde (links) und von der Erde (rechts); so viele, wie im Hof liegen
	p["raus"] = _kisten(r, Vector3(-2.60, 0.14, 3.02), [Color(0.72, 0.74, 0.76), ORANGE, Color(0.20, 0.42, 0.58)])
	p["rein"] = _kisten(r, Vector3(2.30, 0.14, -2.85), [Color(0.24, 0.44, 0.30), Color(0.78, 0.62, 0.30), Color(0.62, 0.20, 0.16)])
	# Kapsel
	var kp := kapsel()
	kp["root"].position = PAD + Vector3(0, 0.22, 0)
	r.add_child(kp["root"])
	for k in kp:                                  # einzeln, damit bake.gd die beweglichen Teile findet
		p["k_" + k] = kp[k]
	var gm := M.emissive_unique(Color(0.95, 0.97, 1.0), 0.0)
	p["glow_mat"] = gm
	for e: Vector3 in [Vector3(3.10, 0, 3.05), Vector3(3.10, 0, -1.40), Vector3(-1.05, 0, 3.25)]:
		P4.cy(r, 0.035, 0.05, 2.5, P4.steel(), e + Vector3(0, 1.38, 0))
		var d := (PAD - e).normalized()
		P4.off(P4.sl(r, 0.30, 0.05, 0.16, gm, e + Vector3(d.x * 0.14, 2.62, d.z * 0.14), 0.03, 0.01, Vector3(0, -atan2(d.z, d.x), 0)))
	p["light"] = M.light(r, Vector3(1.1, 2.3, 0.7), Color(0.92, 0.95, 1.0), 6.0)


static func _kisten(r: Node3D, o: Vector3, farben: Array) -> Array:
	var l := []
	for i in 9:
		var n := Node3D.new()
		var lage := i / 6
		var sp: int = (i % 6) if lage == 0 else (i - 6) * 2
		n.position = o + Vector3((sp % 3) * 0.52 + (0.24 if lage == 1 else 0.0) - 0.4, lage * 0.36, (sp / 3) * 0.44 - 0.2 if lage == 0 else 0.0)
		n.rotation.y = 0.05 * ((i * 5) % 7 - 3)
		r.add_child(n)
		P4.sl(n, 0.46, 0.34, 0.38, M.paint(farben[i % farben.size()], 0.5), Vector3(0, 0.17, 0), 0.04, 0.02)
		for x in [-0.15, 0.15]:
			M.rbox(n, Vector3(0.03, 0.35, 0.39), P4.dk(), Vector3(x, 0.172, 0), 0.006)
		n.visible = false
		l.append(n)
	return l


## Frachtkapsel: stumpfer Kegel mit Hitzeschild, vier Beinen und Triebwerken an den Seiten
static func kapsel() -> Dictionary:
	var r := Node3D.new()
	var p := {"root": r}
	var ru := Node3D.new()
	r.add_child(ru)
	p["rumpf"] = ru
	var wei := SF.hull(Color(0.88, 0.88, 0.86))
	M.turned(ru, "p12_kapsel", [[0.0, 0.42], [0.98, 0.42], [1.06, 0.50], [1.07, 0.62], [0.99, 1.20], [0.80, 1.86], [0.56, 2.22], [0.50, 2.27], [0.0, 2.29]], wei)
	M.turned(ru, "p12_schild", [[0.0, 0.26], [0.55, 0.28], [0.92, 0.36], [1.04, 0.46], [1.075, 0.55], [0.98, 0.50], [0.0, 0.44]], M.paint(Color(0.10, 0.07, 0.055), 0.9))
	M.turned(ru, "p12_band", [[1.058, 0.74], [1.066, 0.75], [1.036, 0.97], [1.028, 0.98]], M.paint(ORANGE, 0.4))
	M.turned(ru, "p12_nase", [[0.0, 2.29], [0.30, 2.28], [0.33, 2.32], [0.28, 2.44], [0.0, 2.48]], P4.dk())
	for k in 8:                                   # Rippen
		var w := k * TAU / 8.0 + PI / 8.0
		M.tube(ru, [Vector3(cos(w) * 1.035, 1.02, sin(w) * 1.035), Vector3(cos(w) * 0.985, 1.24, sin(w) * 0.985), Vector3(cos(w) * 0.80, 1.88, sin(w) * 0.80)], 0.012, P4.hull())
	# Ladeluke zur Halle
	var lu := Node3D.new()
	lu.rotation.y = PI
	ru.add_child(lu)
	P4.sl(lu, 0.05, 0.74, 0.74, P4.dk(), Vector3(0.985, 1.12, 0), 0.10, 0.02, Vector3(0, 0, 0.16))
	P4.sl(lu, 0.05, 0.66, 0.66, P4.hull(), Vector3(1.000, 1.12, 0), 0.08, 0.02, Vector3(0, 0, 0.16))
	# Bullaugen mit Licht
	var li := M.emissive_unique(Color(1.0, 0.82, 0.52), 0.8)
	p["licht"] = li
	for w in [0.0, PI * 0.5, -PI * 0.5]:
		var q := Vector3(cos(w), 0, sin(w))
		M.ring(ru, 0.105, 0.022, P4.steel(), q * 0.862 + Vector3(0, 1.66, 0), Vector3(0, -w, PI * 0.5 + 0.28))
		P4.off(_scheibe(ru, li, 0.10, q * 0.866 + Vector3(0, 1.662, 0), q))
	# vier Triebwerke und Beine
	var st := []
	var be := []
	for i in 4:
		var w := i * PI * 0.5 + PI * 0.25
		var d := Vector3(cos(w), 0, sin(w))
		var g := Node3D.new()
		g.position = d * 1.07 + Vector3(0, 0.92, 0)
		g.rotation.y = -w
		ru.add_child(g)
		P4.sl(g, 0.24, 0.62, 0.34, wei, Vector3(0, 0, 0), 0.09, 0.05)
		M.turned(g, "p12_duese", [[0.0, -0.26], [0.07, -0.27], [0.12, -0.44], [0.13, -0.44], [0.10, -0.26], [0.0, -0.24]], P4.dk(), Vector3(0.03, -0.06, 0))
		var mi := MeshInstance3D.new()
		mi.mesh = SCHIFF._netz()
		var m := ShaderMaterial.new()
		m.shader = preload("res://scripts/intro/plume.gdshader")
		m.set_shader_parameter("tone", Vector3(1.0, 0.62, 0.30) * 1.7)
		m.set_shader_parameter("seed", i * 2.3)
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(0.03, -0.44, 0)
		mi.rotation.z = -PI * 0.5
		mi.visible = false
		g.add_child(mi)
		st.append([mi, m])
		var b := Node3D.new()
		var w2 := i * PI * 0.5
		b.position = Vector3(cos(w2), 0, sin(w2)) * 0.92 + Vector3(0, 0.56, 0)
		b.rotation.y = -w2
		ru.add_child(b)
		M.tube(b, [Vector3(0, 0, 0), Vector3(0.30, -0.50, 0)], 0.034, P4.steel())
		M.tube(b, [Vector3(-0.10, -0.10, 0.16), Vector3(0.24, -0.42, 0)], 0.016, P4.dk())
		M.tube(b, [Vector3(-0.10, -0.10, -0.16), Vector3(0.24, -0.42, 0)], 0.016, P4.dk())
		P4.cy(b, 0.11, 0.15, 0.05, P4.dk(), Vector3(0.31, -0.535, 0))
		be.append(b)
	p["strahlen"] = st
	p["beine"] = be
	p["schein"] = M.light(ru, Vector3(0, 0.1, 0), Color(1.0, 0.66, 0.36), 6.0)
	p["schein"].light_energy = 0.0
	return p


static func _scheibe(r: Node3D, m: Material, rad: float, pos: Vector3, n: Vector3) -> MeshInstance3D:
	var mi := P4.cy(r, rad, rad, 0.02, m, pos)
	mi.basis = Basis(Quaternion(Vector3.UP, (n + Vector3(0, 0.30, 0)).normalized()))
	return mi


## z und t aus handel.gd: Höhe der Kapsel, Schub, Beine
static func kapsel_stellen(p: Dictionary, z: String, t: float, HD) -> float:
	var h := 0.0
	var schub := 0.0
	var bein := 0.0
	match z:
		"hoch":
			var k: float = clampf(t / HD.HOCH, 0.0, 1.0)
			h = 90.0 * pow(maxf(0.0, k - 0.10) / 0.90, 2.4)
			schub = clampf(t * 1.4, 0.0, 1.0)
			bein = smoothstep(0.22, 0.45, k)
		"runter":
			var k: float = clampf(t / HD.RUNTER, 0.0, 1.0)
			h = 90.0 * pow(1.0 - minf(1.0, k / 0.97), 2.1)
			schub = smoothstep(0.30, 0.50, k) * (1.0 - smoothstep(0.96, 1.0, k))
			bein = 1.0 - smoothstep(0.55, 0.80, k)
		"oben":
			p["k_root"].visible = false
			return -1.0
	p["k_root"].visible = true
	p["k_rumpf"].position.y = h
	var tt := Time.get_ticks_msec() * 0.001
	for i in 4:
		var e: Array = p["k_strahlen"][i]
		e[0].visible = schub > 0.03
		if schub > 0.03:
			var l := (1.7 + 0.15 * sin(tt * 43.0 + i * 2.0)) * (0.3 + 0.7 * schub)
			l = minf(l, maxf(0.30, h + 0.46))
			e[0].scale = Vector3(l, 0.11, 0.11)
			(e[1] as ShaderMaterial).set_shader_parameter("power", schub)
		p["k_beine"][i].rotation.z = 2.35 * bein
	p["k_schein"].light_energy = schub * (3.0 + 0.3 * sin(tt * 37.0))
	return h if schub > 0.03 else -1.0


# ---------------------------------------------------------------- Wohnturm
const STOCK := 1.52
const STOCKE := 7

static func wohnturm(r: Node3D, p: Dictionary) -> void:
	# drei Lichtkreise, damit abends nicht alle Fenster gleichzeitig an sind
	var li := []
	for i in 3:
		var m := M.emissive_unique([P8.WARM, Color(1.0, 0.90, 0.74), Color(1.0, 0.74, 0.44)][i], 0.0)
		m.albedo_color = Color(0.11, 0.15, 0.19)
		m.metallic = 0.4
		m.roughness = 0.07
		li.append(m)
	p["lichter"] = li
	P4.platte(r, 6.94, 0.12, 6.94, M.concrete(), 0.06, 0.16, 0.03)
	P4.sl(r, 1.20, 0.03, 2.10, P11.pflaster(), Vector3(2.80, 0.13, 0), 0.05, 0.008).set_meta("nowear", true)
	for s in [-1, 1]:
		P4.sl(r, 1.30, 0.06, 1.90, P11.rasen(), Vector3(2.66, 0.14, s * 2.28), 0.16, 0.02)
		P11.gruen_reihe(r, "bluete", 4, Vector3(2.5, 0.16, s * 1.75), Vector3(2.5, 0.16, s * 2.9), 0.42)
	# Eingangsgeschoss: Holz, Glas, Säulen
	P4.sl(r, 4.30, 1.72, 4.60, P9.bretter(), Vector3(-0.55, 0.98, 0), 0.10, 0.03)
	for i in 34:
		var z := -2.22 + i * 0.1345
		if absf(z) > 1.30:
			P9.kl(r, Vector3(0.03, 1.66, 0.075), P9.hell(), Vector3(1.61, 0.14, z), 0.005)
	P9._fenster(r, Vector3(1.60, 0.14, 0.0), 2.44, 1.52, 0.0, li[1], 4)
	for s in [-1, 1]:
		P9._fenster(r, Vector3(-0.60, 0.62, s * 2.30), 3.20, 0.90, -s * PI * 0.5, li[1], 4)
		P4.cy(r, 0.11, 0.11, 1.80, P8.weiss(), Vector3(2.12, 1.00, s * 2.36))
		P4.cy(r, 0.11, 0.11, 1.80, P8.weiss(), Vector3(2.12, 1.00, s * 0.98))
	P8.kasten(r, Vector3(1.90, 0.12, -1.68), 1.0, true)
	P8.kasten(r, Vector3(1.90, 0.12, 1.68), 1.0, true)
	P9._fenster(r, Vector3(-2.71, 0.62, 0.0), 3.0, 0.90, PI, li[1], 4)
	# Stockwerke, jedes ein wenig versetzt
	for f in STOCKE:
		var y := 1.90 + f * STOCK
		var v := 0.20 * (1 if f % 2 == 0 else -1)
		var tief := 5.10
		P4.sl(r, tief, 0.15, 6.10, P8.weiss(), Vector3(-0.10, y, v), 0.62, 0.04)
		P4.sl(r, 3.98, STOCK - 0.12, 5.04, P4.dk() if f % 3 == 2 else P9.putz(), Vector3(-0.36, y + 0.07 + (STOCK - 0.15) * 0.5, v * 0.5), 0.24, 0.02)
		var yy := y + 0.12
		for k in 3:
			var z := (k - 1) * 1.62 + v * 0.5
			P9._fenster(r, Vector3(1.635, yy, z), 1.34, 1.18, 0.0, li[(f * 2 + k) % 3], 3)
			P9._fenster(r, Vector3(-2.355, yy + 0.32, z), 1.10, 0.78, PI, li[(f + k * 2) % 3], 2)
		for s in [-1, 1]:
			for k in 2:
				P9._fenster(r, Vector3(-1.36 + k * 1.90, yy + 0.24, v * 0.5 + s * 2.525), 1.20, 0.90, -s * PI * 0.5, li[(f + k + (1 if s > 0 else 0)) % 3], 2)
		# Balkon mit Glasbrüstung und Trennwänden
		P4.off(M.add(r, G.cached("p12_gel", func(): return G.rounded_box(Vector3(0.014, 0.40, 4.90), 0.004)), P9.scheibe(), Vector3(2.36, y + 0.29, v), Vector3.ZERO, false))
		M.tube(r, [Vector3(2.36, y + 0.50, v - 2.45), Vector3(2.36, y + 0.50, v + 2.45)], 0.017, P4.steel())
		for s in [-1, 1]:
			P4.off(M.add(r, G.cached("p12_gel2", func(): return G.rounded_box(Vector3(0.70, 0.40, 0.014), 0.004)), P9.scheibe(), Vector3(1.98, y + 0.29, v + s * 2.93), Vector3.ZERO, false))
			M.tube(r, [Vector3(1.62, y + 0.50, v + s * 2.93), Vector3(2.32, y + 0.50, v + s * 2.93)], 0.014, P4.steel())
			P4.sl(r, 0.62, STOCK - 0.22, 0.05, P9.hell(), Vector3(1.96, y + 0.72, 0.81 * s + v * 0.5), 0.02, 0.008)
		P8.kasten(r, Vector3(2.20, y + 0.07, v + (1.7 if f % 2 == 0 else -1.7)), 1.10, true)
		if f % 2 == 1:
			P8.kasten(r, Vector3(2.20, y + 0.07, v + 0.1), 0.90, true)
	# Dach: Garten, Solarmodule, Aufzugshaus, Warnlicht
	var yd := 1.90 + STOCKE * STOCK
	P4.sl(r, 5.10, 0.16, 6.10, P8.weiss(), Vector3(-0.10, yd, 0), 0.62, 0.04)
	P4.sl(r, 1.90, 0.05, 5.10, P11.rasen(), Vector3(1.20, yd + 0.09, 0), 0.40, 0.02)
	P11.gruen_reihe(r, "bluete", 5, Vector3(1.75, yd + 0.10, -2.2), Vector3(1.75, yd + 0.10, 2.2), 0.55)
	for e in [["oliv", Vector3(1.0, yd + 0.10, -1.55), 1.35], ["schirm", Vector3(0.95, yd + 0.10, 1.45), 1.5]]:
		_baum(r, e[0], e[1], e[2])
	M.tube(r, [Vector3(2.30, yd + 0.46, -2.45), Vector3(2.30, yd + 0.46, 2.45)], 0.016, P4.steel())
	for i in 9:
		M.tube(r, [Vector3(2.30, yd + 0.06, -2.4 + i * 0.6), Vector3(2.30, yd + 0.46, -2.4 + i * 0.6)], 0.010, P4.steel())
	P4.sl(r, 1.30, 0.90, 1.50, P9.putz(), Vector3(-1.30, yd + 0.52, 1.60), 0.10, 0.03)
	P4.sl(r, 1.42, 0.08, 1.62, P4.dk(), Vector3(-1.30, yd + 1.00, 1.60), 0.10, 0.02)
	SF.fan(r, Vector3(-1.30, yd + 1.06, 1.60), 0.30)
	for i in 4:
		var so := Node3D.new()
		so.position = Vector3(-1.30, yd + 0.30, -2.20 + i * 0.80)
		so.rotation.x = 0.30
		r.add_child(so)
		P4.sl(so, 1.60, 0.03, 0.70, P4.dk(), Vector3.ZERO, 0.02, 0.008)
		M.rbox(so, Vector3(1.54, 0.012, 0.65), M.paint(Color(0.02, 0.05, 0.16), 0.15), Vector3(0, 0.018, 0), 0.003)
	M.taper(r, [Vector3(-1.80, yd + 1.0, 2.0), Vector3(-1.80, yd + 2.05, 2.0)], 0.022, [1.4, 0.5], P4.steel())
	var warn := M.emissive_unique(Color(1.0, 0.10, 0.06), 0.0)
	p["warn"] = warn
	P4.off(M.sphere(r, 0.045, warn, Vector3(-1.80, yd + 2.08, 2.0)))
	p["light"] = M.light(r, Vector3(2.4, 1.3, 0), P8.WARM, 6.0)


static func _baum(r: Node3D, art: String, pos: Vector3, h: float) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = P11.Echt.stufen(art)[1]
	mm.instance_count = 1
	var hoch: float = maxf(0.5, mm.mesh.get_aabb().size.y)
	mm.set_instance_transform(0, Transform3D(Basis(Vector3.UP, pos.z * 1.7).scaled(Vector3.ONE * h / hoch), pos))
	mm.set_instance_color(0, Color.WHITE)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.custom_aabb = AABB(pos - Vector3(h, 0, h), Vector3(h * 2.0, h * 1.2, h * 2.0))
	r.add_child(mi)


# ---------------------------------------------------------------- Denkmal der Pioniere
static func bronze() -> StandardMaterial3D:
	if _br == null:
		_br = StandardMaterial3D.new()
		_br.albedo_color = Color(0.62, 0.40, 0.20)
		_br.metallic = 0.62
		_br.roughness = 0.42
		_br.rim_enabled = true
		_br.rim = 0.25
	return _br

static var _br: StandardMaterial3D

static func denkmal(r: Node3D, p: Dictionary) -> void:
	var st := M.stone(Color(0.70, 0.68, 0.64))
	P4.sl(r, 2.94, 0.10, 2.94, P11.pflaster(), Vector3(0, 0.05, 0), 0.16, 0.02).set_meta("nowear", true)
	for i in 2:
		P4.cy(r, 1.18 - i * 0.12, 1.20 - i * 0.12, 0.13, st, Vector3(0, 0.165 + i * 0.13, 0))
	P4.cy(r, 0.92, 0.95, 0.30, M.stone(Color(0.30, 0.31, 0.33)), Vector3(0, 0.48, 0))
	M.ring(r, 0.935, 0.018, P4.brass(), Vector3(0, 0.59, 0))
	# sechs Gestalten, Blick nach außen
	for i in 6:
		var w := i * TAU / 6.0 + 0.26
		var fr := i % 2 == 0
		var e: Array = MENSCH.bauen(i, fr, "", ["f1", "m1", "f3", "m3", "f4", "m2"][i])
		var n: Node3D = e[0]
		for mi: MeshInstance3D in e[1]:
			for s in mi.mesh.get_surface_count():
				mi.set_surface_override_material(s, bronze())
			mi.set_meta("nowear", true)
			mi.visibility_range_end = 70.0
		var halt := Node3D.new()
		halt.position = Vector3(cos(w) * 0.56, 0.63, sin(w) * 0.56)
		halt.rotation.y = -w + PI * 0.5
		halt.scale = Vector3.ONE * 0.86 * MENSCH.mass(["f1", "m1", "f3", "m3", "f4", "m2"][i])
		halt.add_child(n)
		r.add_child(halt)
		var ap: AnimationPlayer = load("res://scripts/heimat/heimat_view.gd").bewegungen(n)
		ap.play("s/idle")
		ap.seek(i * 0.7, true)
		ap.pause()
		_pose(n.find_children("*", "Skeleton3D", true, false)[0], i)
	# Kugel des Planeten über den Köpfen
	var ku := M.stone(Color(0.24, 0.40, 0.44))
	P4.cy(r, 0.05, 0.07, 1.70, bronze(), Vector3(0, 1.52, 0))
	M.sphere(r, 0.34, ku, Vector3(0, 2.45, 0))
	M.ring(r, 0.46, 0.014, P4.brass(), Vector3(0, 2.45, 0), Vector3(0.45, 0, 0.2))
	M.ring(r, 0.53, 0.010, P4.brass(), Vector3(0, 2.45, 0), Vector3(-0.5, 0.4, 0.5))
	for s in [0.0, PI * 0.5, PI, -PI * 0.5]:
		var lb := Label3D.new()
		lb.text = "DIE ERSTEN SECHS"
		lb.font_size = 48
		lb.pixel_size = 0.0026
		lb.outline_size = 0
		lb.modulate = Color(0.86, 0.68, 0.36)
		lb.shaded = true
		lb.double_sided = false
		lb.position = Vector3(sin(s) * 0.962, 0.47, cos(s) * 0.962)
		lb.rotation = Vector3(0, s, 0)
		r.add_child(lb)
	var gm := M.emissive_unique(Color(1.0, 0.86, 0.62), 0.0)
	p["glow_mat"] = gm
	for i in 4:
		var w := i * PI * 0.5 + PI * 0.25
		P4.off(P4.cy(r, 0.06, 0.07, 0.05, gm, Vector3(cos(w) * 1.52, 0.12, sin(w) * 1.52)))
	p["light"] = M.light(r, Vector3(0, 1.9, 0), Color(1.0, 0.84, 0.60), 4.0)


## ruhige, verschiedene Haltungen: Arm heben, in die Ferne zeigen, Hände in den Hüften …
static func _pose(sk: Skeleton3D, i: int) -> void:
	var l: Array = [[["upperarm_r", Vector3(1, 0, 0), -1.35], ["lowerarm_r", Vector3(1, 0, 0), -0.25]], [["upperarm_l", Vector3(0, 0, 1), 0.35], ["lowerarm_l", Vector3(1, 0, 0), -1.5]], [["upperarm_r", Vector3(1, 0, 0), -2.3], ["lowerarm_r", Vector3(1, 0, 0), -0.5]],
		[["upperarm_l", Vector3(1, 0, 0), -0.7], ["lowerarm_l", Vector3(1, 0, 0), -0.9], ["upperarm_r", Vector3(1, 0, 0), -0.7], ["lowerarm_r", Vector3(1, 0, 0), -0.9]], [["head", Vector3(1, 0, 0), -0.3]], [["upperarm_l", Vector3(1, 0, 0), -1.5], ["lowerarm_l", Vector3(1, 0, 0), -0.1]]][i]
	for e in l:
		var b := sk.find_bone(e[0])
		if b < 0:
			continue
		var g := sk.get_bone_global_pose(sk.get_bone_parent(b)).basis.get_rotation_quaternion()
		sk.set_bone_pose_rotation(b, g.inverse() * Quaternion(e[1], e[2]) * g * sk.get_bone_pose_rotation(b))


# ---------------------------------------------------------------- Riesenrad
const RAD := 3.95
const NABE := 4.85
const GONDELN := 12

static func riesenrad(r: Node3D, p: Dictionary) -> void:
	P4.sl(r, 4.94, 0.12, 8.94, M.concrete(), Vector3(0, 0.06, 0), 0.20, 0.03)
	P4.sl(r, 2.30, 0.03, 8.60, P11.pflaster(), Vector3(1.24, 0.13, 0), 0.10, 0.008).set_meta("nowear", true)
	var wei := M.paint(Color(0.90, 0.91, 0.92), 0.4)
	var rot := M.paint(Color(0.70, 0.12, 0.14), 0.4)
	# zwei A-Böcke
	for x in [-0.86, 0.86]:
		for s in [-1, 1]:
			M.taper(r, [Vector3(x * 1.35, 0.10, s * 2.55), Vector3(x, NABE, s * 0.10)], 0.13, [1.15, 0.80], wei)
			P4.sl(r, 0.46, 0.16, 0.56, P4.dk(), Vector3(x * 1.36, 0.18, s * 2.58), 0.06, 0.03)
		M.tube(r, [Vector3(x * 1.17, 2.35, -1.38), Vector3(x * 1.17, 2.35, 1.38)], 0.055, wei)
		P4.cy(r, 0.30, 0.30, 0.20, rot, Vector3(x * 1.02, NABE, 0), Z90)
	P4.cy(r, 0.12, 0.12, 1.95, P4.steel(), Vector3(0, NABE, 0), Z90)
	# Rad: zwei Kränze, Speichen, Querstreben
	var rad := Node3D.new()
	rad.position = Vector3(0, NABE, 0)
	r.add_child(rad)
	p["rad"] = rad
	P4.cy(rad, 0.34, 0.34, 1.10, rot, Vector3.ZERO, Z90)
	var lm := []
	for i in 3:
		lm.append(M.emissive_unique([Color(1.0, 0.62, 0.16), Color(1.0, 0.12, 0.16), Color(0.14, 0.52, 1.0)][i], 0.4))
	p["birnen"] = lm
	for x in [-0.46, 0.46]:
		M.ring(rad, RAD, 0.045, wei, Vector3(x, 0, 0), Vector3(0, 0, PI * 0.5))
		M.ring(rad, RAD * 0.62, 0.026, wei, Vector3(x, 0, 0), Vector3(0, 0, PI * 0.5))
	for i in GONDELN:
		var w := i * TAU / GONDELN
		var d := Vector3(0, cos(w), sin(w))
		var w2 := w + TAU / GONDELN * 0.5
		var d2 := Vector3(0, cos(w2), sin(w2))
		for x in [-0.46, 0.46]:
			M.tube(rad, [Vector3(x * 0.8, 0, 0) + d * 0.30, Vector3(x, 0, 0) + d * RAD], 0.024, wei)
			M.tube(rad, [Vector3(x, 0, 0) + d * RAD * 0.62, Vector3(x, 0, 0) + d2 * RAD], 0.014, wei)
			M.tube(rad, [Vector3(x, 0, 0) + d2 * RAD, Vector3(x, 0, 0) + Vector3(0, cos(w + TAU / GONDELN), sin(w + TAU / GONDELN)) * RAD * 0.62], 0.014, wei)
			for k in 3:
				var w3 := w + TAU / GONDELN * (k + 0.5) / 3.0
				P4.off(M.sphere(rad, 0.085, lm[k], Vector3(x * 1.13, cos(w3) * RAD, sin(w3) * RAD)))
				P4.off(M.sphere(rad, 0.060, lm[(k + 1) % 3], Vector3(x * 1.06, 0, 0) + d * RAD * (0.30 + 0.21 * k)))
		M.tube(rad, [Vector3(-0.50, 0, 0) + d * RAD, Vector3(0.50, 0, 0) + d * RAD], 0.030, P4.steel())
		M.tube(rad, [Vector3(-0.46, 0, 0) + d2 * RAD, Vector3(0.46, 0, 0) + d2 * RAD], 0.018, wei)
	# Gondeln hängen immer senkrecht
	var go := []
	var fa := [Color(0.72, 0.13, 0.14), Color(0.92, 0.62, 0.12), Color(0.10, 0.42, 0.52), Color(0.86, 0.87, 0.86)]
	var gl := M.emissive_unique(P8.WARM, 0.0)
	gl.albedo_color = Color(0.06, 0.09, 0.12)
	gl.roughness = 0.06
	gl.metallic = 0.4
	p["fenster"] = gl
	for i in GONDELN:
		var g := Node3D.new()
		g.position = Vector3(0, NABE + cos(i * TAU / GONDELN) * RAD, sin(i * TAU / GONDELN) * RAD)
		r.add_child(g)
		var lk := P11.lack(fa[i % 4])
		M.tube(g, [Vector3(0, 0, 0), Vector3(0, -0.20, 0)], 0.022, P4.steel())
		M.turned(g, "p12_gdach", [[0.0, -0.13], [0.40, -0.15], [0.43, -0.14], [0.40, -0.10], [0.10, -0.01], [0.0, 0.0]], lk, Vector3(0, -0.16, 0))
		M.turned(g, "p12_gkorb", [[0.0, -0.34], [0.26, -0.33], [0.36, -0.25], [0.385, -0.02], [0.375, 0.0], [0.355, -0.01], [0.0, -0.02]], lk, Vector3(0, -0.62, 0))
		M.turned(g, "p12_gglas", [[0.352, 0.0], [0.358, 0.01], [0.372, 0.33], [0.365, 0.34], [0.34, 0.33], [0.33, 0.01]], gl, Vector3(0, -0.63, 0))
		for k in 5:
			var w := k * TAU / 5.0 + 0.3
			M.tube(g, [Vector3(cos(w) * 0.366, -0.64, sin(w) * 0.366), Vector3(cos(w) * 0.382, -0.29, sin(w) * 0.382)], 0.012, lk)
		go.append(g)
	p["gondeln"] = go
	# Podest mit Stufen, Kassenhäuschen, Zaun
	P4.sl(r, 1.10, 0.26, 2.40, P9.bretter(), Vector3(0.15, 0.25, 0), 0.05, 0.02)
	P4.sl(r, 0.40, 0.13, 1.40, P9.bretter(), Vector3(0.88, 0.18, 0), 0.03, 0.012)
	P4.sl(r, 0.76, 1.10, 0.76, rot, Vector3(1.75, 0.68, 2.90), 0.08, 0.03)
	P9._fenster(r, Vector3(2.13, 0.72, 2.90), 0.52, 0.36, 0.0, gl, 1)
	M.turned(r, "p12_kasse", [[0.0, 0.0], [0.60, -0.02], [0.64, 0.0], [0.62, 0.03], [0.04, 0.44], [0.0, 0.46]], wei, Vector3(1.75, 1.24, 2.90))
	for z in [-3.9, -2.6, -1.3, 1.3]:
		for x in [2.30]:
			M.tube(r, [Vector3(x, 0.12, z), Vector3(x, 0.52, z), Vector3(x, 0.52, z + 1.1), Vector3(x, 0.12, z + 1.1)], 0.018, P4.steel())
	var gm := M.emissive_unique(Color(1.0, 0.80, 0.50), 0.0)
	p["glow_mat"] = gm
	for z in [-4.1, 4.1]:
		P4.cy(r, 0.03, 0.04, 1.5, P4.dk(), Vector3(2.10, 0.87, z))
		P4.off(M.sphere(r, 0.10, gm, Vector3(2.10, 1.66, z)))
	p["light"] = M.light(r, Vector3(1.7, 1.8, 0), Color(1.0, 0.78, 0.50), 7.0)


# ---------------------------------------------------------------- Bewegung
static func update(p: Dictionary, b, dt: float, night: float) -> void:
	var strom: float = 1.0 if b.power_sat > 0.3 else 0.0
	match b.type:
		"freight_yard":
			p["glow_mat"].emission_energy_multiplier = 3.4 * night * strom
			p["fenster"].emission_energy_multiplier = 2.2 * night * strom
			p["light"].light_energy = 1.8 * night * strom
			p["schuessel"].rotation.y = b.anim * 0.05
			var hd = b.world.heimat.handel if b.world != null and b.world.heimat != null else null
			var eigen: bool = hd != null and hd.hof() == b
			var h := -1.0
			if eigen:
				var kz: Dictionary = hd.kapsel
				h = kapsel_stellen(p, kz["z"], float(kz["t"]), hd)
				p["k_licht"].emission_energy_multiplier = 0.5 + 1.6 * night
				var fl: bool = kz["z"] in ["hoch", "runter"]
				p["pad_licht"].emission_energy_multiplier = (0.4 + 1.8 * night + (2.6 if fl and fposmod(b.anim, 0.8) < 0.4 else 0.0)) * strom
				_hof_ton(p, b, kz)
			else:
				p["k_root"].visible = hd == null
			p["schub"] = h
			var da := 0
			for w in b.waren:
				da += ceili(b.waren[w] / 25.0)
			var neu := 0
			for w in b.eingang:
				neu += ceili(b.eingang[w] / 12.0)
			for i in 9:
				p["raus"][i].visible = i < da
				p["rein"][i].visible = i < neu
			# der Ladearm arbeitet, solange die Kapsel steht und etwas zu laden ist
			var laedt: bool = eigen and hd.kapsel["z"] == "da" and strom > 0.0 and da + neu > 0
			p["arm"].rotation.y = lerp_angle(p["arm"].rotation.y, sin(b.anim * 0.55) * 0.9 if laedt else PI * 0.86, minf(1.0, dt * 1.2))
			p["kran"].position.x = lerpf(p["kran"].position.x, 0.95 + sin(b.anim * 0.21) * 0.8 if laedt else -0.6, minf(1.0, dt * 0.8))
		"apartment":
			var uhr: float = fposmod(b.world.time, b.world.DAY_LENGTH) if b.world != null else 0.0
			for i in 3:
				# nach Mitternacht gehen die Lichter nach und nach aus
				var aus: float = smoothstep(236.0 + i * 24.0, 246.0 + i * 24.0, uhr) * (1.0 - smoothstep(322.0 - i * 6.0, 330.0 - i * 6.0, uhr))
				p["lichter"][i].emission_energy_multiplier = strom * 2.0 * night * (1.0 - 0.94 * aus)
			p["warn"].emission_energy_multiplier = 5.0 * night * float(fposmod(b.anim, 2.4) < 1.1)
			p["light"].light_energy = 1.7 * night * strom
		"monument":
			p["glow_mat"].emission_energy_multiplier = 3.0 * night
			p["light"].light_energy = 1.5 * night
		"ferris_wheel":
			p["w"] = fposmod(float(p.get("w", 0.0)) + dt * 0.11 * strom, TAU)
			p["rad"].rotation.x = p["w"]
			for i in GONDELN:
				var w: float = i * TAU / GONDELN + p["w"]
				p["gondeln"][i].position = Vector3(0, NABE + cos(w) * RAD, sin(w) * RAD)
				p["gondeln"][i].rotation.x = 0.03 * sin(b.anim * 1.3 + i * 1.7) * strom
			p["glow_mat"].emission_energy_multiplier = 3.2 * night
			p["fenster"].emission_energy_multiplier = 1.6 * night * strom
			for i in 3:
				p["birnen"][i].emission_energy_multiplier = strom * (0.25 + night * (2.2 + 5.0 * maxf(0.0, sin(b.anim * 1.9 + i * TAU / 3.0))))
			p["light"].light_energy = 1.9 * night * strom
		"ark":
			ARCHE.leben(p, b, dt, night)


static func _hof_ton(p: Dictionary, b, kz: Dictionary) -> void:
	var alt: String = p.get("kz", kz["z"])
	if alt != kz["z"]:
		if kz["z"] == "hoch":
			Sfx.play_at("launch", b.center_px(), 0.55, 0.12)
		elif kz["z"] == "da":
			Sfx.play_at("sonde_landet", b.center_px(), 0.7, 0.05)
	p["kz"] = kz["z"]

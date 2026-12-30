extends RefCounted
## 3D-Modelle der Gebäude, der Spielfigur und des Raumschiffs.
## Kanonische Ausrichtung: Vorderseite zeigt nach +X. Ursprung = Mitte der Grundfläche.

const M := preload("res://scripts/view3d/mat.gd")
const PIL := preload("res://scripts/view3d/pilot.gd")
const AUR := preload("res://scripts/view3d/aurora.gd")
const BK := preload("res://scripts/view3d/bake.gd")
const P4 := preload("res://scripts/view3d/pack4.gd")
const P5 := preload("res://scripts/view3d/pack5.gd")
const P6 := preload("res://scripts/view3d/pack6.gd")
const P7 := preload("res://scripts/view3d/pack7.gd")
const P8 := preload("res://scripts/view3d/pack8.gd")
const P9 := preload("res://scripts/view3d/pack9.gd")
const P10 := preload("res://scripts/view3d/pack10.gd")
const P11 := preload("res://scripts/view3d/pack11.gd")
const P12 := preload("res://scripts/view3d/pack12.gd")
const SCHIFF := preload("res://scripts/view3d/schiff3d.gd")
const IT := preload("res://scripts/view3d/items3d.gd")
const LAGER := preload("res://scripts/view3d/lager3d.gd")
const S3 := preload("res://scripts/view3d/strom3d.gd")
const GEN := preload("res://scripts/view3d/meshgen.gd")
## Gebäude, die im Stil „Fabrik 2100“ neu gebaut sind
const ORANGE := Color(0.95, 0.5, 0.12)
const WHITE := Color(0.88, 0.89, 0.9)


## Fertiges Modell: beim ersten Mal bauen und zusammenfassen, danach nur noch kopieren
## Größere Gebäude (Weltgenerator 3): Modelle werden mitskaliert
const POLE_K := 1.35

## Rover passend zur Figur (gut 3,5 m lang), abgestellt genauso groß wie beim Fahren
const ROVER_K := 0.86

static func vis_scale(type: String, b = null) -> Vector3:
	if type == "rover":
		return Vector3.ONE * ROVER_K
	if type == "container" or Data.is_vertical(type) or type == "pipe_riser" or type in Data.WIE_GEBAUT:
		return Vector3.ONE
	if type == "ship":
		return Vector3.ONE * Data.schiff_k()
	if not Data.big:
		return Vector3.ONE
	if Data.is_drill(type):
		# Bohrer aus früheren Spielständen haben noch ihre alte Größe
		return Vector3.ONE * (float(b.size.x if b != null else Data.buildings[type]["size"].x) / Data.orig_size(type).x)
	if type == "chest":
		return Vector3(1.08, 1.04, 1.18)         # füllt die Kachel, damit Bänder ohne Lücke heranreichen
	if type in ["pole", "medium_pole", "lightning_rod"]:
		return Vector3(1.15, POLE_K, 1.15)
	if type == "wall":
		return Vector3(1.0, 1.35, 1.0)
	if Data.orig_size(type) == Vector2i.ONE or Data.is_splitter(type):
		return Vector3.ONE
	var og: Vector2i = Data.orig_size(type)
	if og.x == og.y:                         # genau so groß wie die Stellfläche: kein Spalt zu Bändern und Rohren
		return Vector3.ONE * (float(Data.BIG[og.x]) / og.x if not type in ["truck_station", "drone_port"] else 1.5)
	return Vector3.ONE * 1.5


## form: Bauform für Containerstapel und Vertikalbänder ohne Gebäude (Vorschau beim Bauen)
static func build(type: String, b = null, form := "") -> Dictionary:
	if type == "container" or Data.is_vertical(type) or type == "pipe_riser":
		var f: String = b.form() if b != null else form
		var k := type + ":" + f
		if not BK.has(k):
			var v := {"root": Node3D.new()}
			if type == "container":
				LAGER.container(v["root"], v, f)
				v["status"] = M.at(v["root"], maxi(1, f.trim_prefix("s").length()) * Data.CONT_H + 0.25)
			elif type == "pipe_riser":
				P5.pipe_riser(v["root"], v, maxf(float(f), 1.0))
				v["status"] = M.at(v["root"], maxf(float(f), 1.0) + 1.1)
			else:
				LAGER.vertikal(v["root"], v, f if f != "" else "u;2,0.00,e,0;0,2.00,a,0" if type == "belt_lift" else f, 1 if type == "belt_lift" else Data.tier(type), type == "belt_lift")
				v["status"] = M.at(v["root"], v["top"] + 0.45)
				v.erase("top")
			BK.store(k, v)
		return BK.instance(k)
	if type == "ship":
		var sp := _build(type, b)
		sp["root"].scale = vis_scale(type)
		return sp
	var key := ("B_" if Data.big else "") + type + (str(b.mode) if Data.is_tunnel(type) and b != null else "")
	if Data.is_drill(type) and b != null:
		key += "_%d" % b.size.x
	if not BK.has(key):
		if type in Data.AUSLAUF:
			var gr: Vector2i = b.size if b != null else Data.buildings[type]["size"]
			P4.kerbe_an(gr.x * 0.5, vis_scale(type, b).x, 0.0 if gr.x % 2 == 1 else -0.5)
		elif type in Data.EINWURF:
			P4.kerbe_an(Data.building_size(type, 0).x * 0.5, vis_scale(type).x, 0.0, P5.EINLAUF, 15)
		var neu := _build(type, b)
		if type in Data.AUSLAUF:
			P4.freischneiden(neu)
			P4.auslauf(neu["root"], neu, 0.22 if Data.is_assembler(type) and not type in ["chemical_plant", "centrifuge"] else P4.AUS_VOR)
		P4.kerbe = {}
		if S3.hat(type) and not OHNE_LAMPE:
			S3.dran(neu, type, vis_scale(type, b), not type in S3.OHNE, (b.size.x if b.dir % 2 == 0 else b.size.y) if b != null else Data.buildings[type]["size"].x)
		BK.store(key, neu)
	var p := BK.instance(key)
	p["root"].scale = vis_scale(type, b)
	return p


static var OHNE_LAMPE := false              # nur für tools/anschluesse.gd


static func _build(type: String, b = null) -> Dictionary:
	var root := Node3D.new()
	var p := {"root": root}
	if type in P5.TYPES:
		P5.build(type, root, p)
		return p
	if type in P6.TYPES:
		P6.build(type, root, p)
		return p
	if type in P7.TYPES:
		P7.build(type, root, p)
		return p
	if type in P8.TYPES:
		P8.build(type, root, p)
		return p
	if type in P9.TYPES:
		P9.build(type, root, p)
		return p
	if type in P10.TYPES:
		P10.build(type, root, p)
		return p
	if type in P11.TYPES:
		P11.build(type, root, p)
		return p
	if type in P12.TYPES:
		P12.build(type, root, p)
		return p
	if type in P4.TYPES:
		var al := ARM_L1 * (2.05 if type == "long_inserter" else 1.0)
		P4.build(type, root, p, str(b.mode) if b != null and Data.is_tunnel(type) else "in", al, al)
		if not (type in ["pole", "wall", "pipe", "lightning_rod"] or Data.is_tunnel(type) or Data.is_splitter(type)):
			var hy := {"chest": 1.1, "offshore_pump": 1.3, "radar": 2.4, "rover": 1.8, "oil_refinery": 4.8, "electric_furnace": 2.1, "hypertube": 1.5, "wind_turbine": 2.6, "hypertube_pylon": 4.9, "electric_furnace_2": 2.5, "shredder": 2.2, "bale_press": 2.9, "fermenter": 3.1, "bio_plant": 2.9}
			p["status"] = M.at(root, 1.6 if Data.is_inserter(type) or type == "teleport_belt" else hy.get(type, 2.9))
		return p
	if type == "ship":
		_ship(root, p)
	else:
		M.box(root, Vector3(0.9, 0.3, 0.9), M.paint(Color.MAGENTA))
	return p


# ======================================================================
# Gebäude
# ======================================================================
## Ausgang zum Förderband: Rutsche an der Vorderseite (+X), Reihe des Ausgabefelds.
## size = Größe in Kacheln; bei gerader Größe liegt das Ausgabefeld eine halbe Kachel "links" (−Z).
const ARM_L1 := 0.46
const ARM_SH := 0.44      # Schulterhöhe über dem Boden


static func _ampel(p: Dictionary, b) -> void:
	var l: StandardMaterial3D = p["lamp"]
	# Maschinen mit Strom zeigen ihre Versorgung, alle anderen, ob sie arbeiten
	l.emission = S3.farbe(b) if b.is_consumer() else (Color(0.3, 1.0, 0.4) if b.working else Color(1.0, 0.55, 0.12))
	l.emission_energy_multiplier = 3.0


## Greifarm bewegen: Drehen (Phase), Absenken an den Enden, Greifer auf/zu
static func update_inserter(p: Dictionary, b, dt: float) -> void:
	if p.has("glow_mat") and b.burner:
		p["glow_mat"].emission_energy_multiplier = (2.0 + sin(Time.get_ticks_msec() * 0.01)) if b.has_fuel() else 0.0
	var ph: float = b.phase
	var target_open: float = b.claw_open()
	if p.get("ph", -1.0) == ph and p["claw"] == target_open and p["hand"] == b.hand and p["hand_n"] == b.hand_n:
		return                 # wartet: nichts hat sich bewegt
	p["ph"] = ph
	p["hand"] = b.hand
	p["hand_n"] = b.hand_n
	# zuerst anheben, dann drehen, dann absenken
	var rot := smoothstep(0.12, 0.88, ph)
	p["turret"].rotation.y = PI - PI * rot
	var up := sin(ph * PI)
	up = clampf(up * 1.6, 0.0, 1.0)
	var l1: float = p["l1"]
	var l2: float = p["l2"]
	var far: float = float(b.reach) - 0.02
	var reach := lerpf(far, 0.58 if b.reach == 1 else 1.25, up)
	var height := lerpf(0.32, 0.72 if b.reach == 1 else 1.0, up)      # Handgelenk über dem Boden
	# 2-Gelenk-IK in der Armebene
	var dx := reach
	var dy := height - ARM_SH
	var d := clampf(sqrt(dx * dx + dy * dy), absf(l1 - l2) + 0.02, l1 + l2 - 0.002)
	var c2 := clampf((d * d - l1 * l1 - l2 * l2) / (2.0 * l1 * l2), -1.0, 1.0)
	var a2 := acos(c2)
	var a1 := atan2(dy, dx) + atan2(l2 * sin(a2), l1 + l2 * cos(a2))
	p["shoulder"].rotation.z = a1
	p["elbow"].rotation.z = -a2
	p["wrist"].rotation.z = -(a1 - a2)
	# Greifer
	p["claw"] = move_toward(p["claw"], target_open, dt * 10.0)
	var o: float = p["claw"]
	var fs: Array = p["fingers"]
	fs[0].position.z = -0.035 - o * 0.04
	fs[1].position.z = 0.035 + o * 0.04
	fs[0].rotation.x = -o * 0.25
	fs[1].rotation.x = o * 0.25
	var its: Array = p["items"]
	for k in its.size():
		var it: MeshInstance3D = its[k]
		it.visible = b.hand != "" and k < b.hand_n
		if it.visible:
			it.mesh = IT.mesh(b.hand)


# ======================================================================
# Spielfigur: Astronaut im Raumanzug (Blickrichtung +X, Höhe ca. 1,5)
# ======================================================================
## Raumfahrer „Pilot“ (Skelett, echte Bewegungsaufnahmen); tint färbt die orangen Akzente um (Mitspieler)
static func player(tint := Color(0, 0, 0, 0)) -> Dictionary:
	return PIL.body(gun, tint)


## st: moving, mining, mine, night, wpn, kick, sit, phase, climb – siehe pilot.gd
static func update_player(p: Dictionary, st: Dictionary, dt: float) -> void:
	PIL.update(p, st, dt)


# ======================================================================
# Raumfähre „AURORA" (6 × 4) – im Stil eines Space-Shuttle-Orbiters
# ======================================================================


## Handwaffe: Griff im Ursprung, Lauf nach -Z, Oberseite +Y; {"root", "flash"}
static func gun(kind: String) -> Dictionary:
	var r := Node3D.new()
	var body := M.metal(Color(0.16, 0.17, 0.19), 0.75, 0.38)
	var dark := M.metal(Color(0.07, 0.07, 0.08), 0.5, 0.55)
	var grip := M.paint(Color(0.12, 0.12, 0.13), 0.85)
	var gold := _gold()
	var glow := M.emissive(Color(0.35, 0.85, 1.0), 0.9)
	var muzzle_z := -0.17
	var muzzle_y := 0.075
	if kind == "pistol":
		_rb(r, Vector3(0.032, 0.042, 0.21), body, Vector3(0, 0.075, -0.06))
		_rb(r, Vector3(0.028, 0.03, 0.17), dark, Vector3(0, 0.04, -0.045))
		_rb(r, Vector3(0.028, 0.11, 0.046), grip, Vector3(0, -0.005, 0.02), Vector3(-0.25, 0, 0))
		_rb(r, Vector3(0.012, 0.03, 0.04), dark, Vector3(0, 0.012, -0.03))
		_rb(r, Vector3(0.034, 0.008, 0.13), gold, Vector3(0, 0.098, -0.05))
		for z in [0.0, 0.015, 0.03]:
			_rb(r, Vector3(0.034, 0.03, 0.005), dark, Vector3(0, 0.075, z))
		M.cyl(r, 0.011, 0.011, 0.02, dark, Vector3(0, 0.075, -0.17), Vector3(PI * 0.5, 0, 0), 10)
		_rb(r, Vector3(0.01, 0.01, 0.012), glow, Vector3(0, 0.1, 0.035))
		_rb(r, Vector3(0.034, 0.006, 0.02), glow, Vector3(0, 0.06, -0.13))
	elif kind == "shotgun":
		muzzle_z = -0.72
		muzzle_y = 0.095
		var holz := M.paint(Color(0.34, 0.17, 0.07), 0.45)
		_rb(r, Vector3(0.05, 0.075, 0.24), body, Vector3(0, 0.075, -0.05))
		_rb(r, Vector3(0.044, 0.012, 0.20), gold, Vector3(0, 0.108, -0.05))
		for x in [-0.018, 0.018]:
			M.cyl(r, 0.019, 0.019, 0.54, body, Vector3(x, 0.095, -0.43), Vector3(PI * 0.5, 0, 0), 14)
			M.cyl(r, 0.022, 0.022, 0.03, dark, Vector3(x, 0.095, -0.69), Vector3(PI * 0.5, 0, 0), 14)
		_rb(r, Vector3(0.012, 0.012, 0.44), dark, Vector3(0, 0.112, -0.40))
		_rb(r, Vector3(0.058, 0.052, 0.20), holz, Vector3(0, 0.055, -0.33))
		for k in 4:
			_rb(r, Vector3(0.060, 0.010, 0.012), dark, Vector3(0, 0.055, -0.26 - k * 0.045))
		_rb(r, Vector3(0.042, 0.085, 0.20), holz, Vector3(0, 0.035, 0.18), Vector3(0.12, 0, 0))
		_rb(r, Vector3(0.046, 0.11, 0.022), grip, Vector3(0, 0.02, 0.285), Vector3(0.12, 0, 0))
		_rb(r, Vector3(0.032, 0.105, 0.048), holz, Vector3(0, -0.005, 0.03), Vector3(-0.35, 0, 0))
		for k in 5:
			M.cyl(r, 0.011, 0.011, 0.045, M.paint(Color(0.75, 0.08, 0.05), 0.4), Vector3(0.033, 0.075, -0.13 + k * 0.026), Vector3.ZERO, 10)
	elif kind == "laser_rifle":
		muzzle_z = -0.70
		muzzle_y = 0.08
		var weiss := M.paint(Color(0.78, 0.80, 0.83), 0.3)
		_rb(r, Vector3(0.056, 0.10, 0.40), weiss, Vector3(0, 0.07, -0.10))
		_rb(r, Vector3(0.060, 0.030, 0.36), dark, Vector3(0, 0.066, -0.10))
		_rb(r, Vector3(0.062, 0.010, 0.30), glow, Vector3(0, 0.066, -0.10))
		_rb(r, Vector3(0.030, 0.036, 0.16), dark, Vector3(0, 0.145, -0.06))
		M.cyl(r, 0.017, 0.017, 0.17, body, Vector3(0, 0.165, -0.06), Vector3(PI * 0.5, 0, 0), 14)
		M.cyl(r, 0.012, 0.012, 0.004, glow, Vector3(0, 0.165, -0.147), Vector3(PI * 0.5, 0, 0), 12)
		M.cyl(r, 0.022, 0.026, 0.34, dark, Vector3(0, 0.08, -0.46), Vector3(PI * 0.5, 0, 0), 14)
		for i in 5:
			M.cyl(r, 0.036, 0.036, 0.016, weiss if i % 2 == 0 else gold, Vector3(0, 0.08, -0.34 - i * 0.055), Vector3(PI * 0.5, 0, 0), 16)
		M.cyl(r, 0.030, 0.024, 0.06, weiss, Vector3(0, 0.08, -0.65), Vector3(PI * 0.5, 0, 0), 14)
		M.cyl(r, 0.014, 0.014, 0.010, glow, Vector3(0, 0.08, -0.682), Vector3(PI * 0.5, 0, 0), 12)
		_rb(r, Vector3(0.046, 0.085, 0.20), weiss, Vector3(0, 0.05, 0.19))
		_rb(r, Vector3(0.050, 0.105, 0.022), grip, Vector3(0, 0.045, 0.295))
		_rb(r, Vector3(0.032, 0.105, 0.046), grip, Vector3(0, -0.005, 0.02), Vector3(-0.25, 0, 0))
		_rb(r, Vector3(0.040, 0.10, 0.075), dark, Vector3(0, -0.01, -0.14))
		_rb(r, Vector3(0.042, 0.055, 0.020), glow, Vector3(0, -0.01, -0.14))
		_rb(r, Vector3(0.030, 0.075, 0.036), grip, Vector3(0, 0.0, -0.33))
	elif kind == "rocket_launcher":
		muzzle_z = -0.74
		muzzle_y = 0.10
		var oliv := M.paint(Color(0.30, 0.36, 0.22), 0.5)
		M.cyl(r, 0.050, 0.050, 0.74, oliv, Vector3(0, 0.10, -0.33), Vector3(PI * 0.5, 0, 0), 24)
		for z in [-0.69, -0.44, -0.16, 0.03]:
			M.cyl(r, 0.056, 0.056, 0.030, dark, Vector3(0, 0.10, z), Vector3(PI * 0.5, 0, 0), 24)
		M.cyl(r, 0.058, 0.050, 0.05, body, Vector3(0, 0.10, 0.055), Vector3(PI * 0.5, 0, 0), 32)
		M.cyl(r, 0.060, 0.060, 0.008, gold, Vector3(0, 0.10, 0.082), Vector3(PI * 0.5, 0, 0), 32)
		M.cyl(r, 0.049, 0.049, 0.010, M.paint(Color(0.02, 0.02, 0.02), 0.9), Vector3(0, 0.10, 0.083), Vector3(PI * 0.5, 0, 0), 32)
		M.cyl(r, 0.036, 0.010, 0.10, M.paint(Color(0.80, 0.15, 0.06), 0.4), Vector3(0, 0.10, -0.745), Vector3(-PI * 0.5, 0, 0), 18)
		M.cyl(r, 0.040, 0.040, 0.04, gold, Vector3(0, 0.10, -0.69), Vector3(PI * 0.5, 0, 0), 18)
		_rb(r, Vector3(0.040, 0.042, 0.12), dark, Vector3(-0.058, 0.152, -0.22))
		_rb(r, Vector3(0.028, 0.028, 0.006), glow, Vector3(-0.058, 0.152, -0.158))
		_rb(r, Vector3(0.045, 0.045, 0.22), body, Vector3(0, 0.038, -0.10))
		_rb(r, Vector3(0.032, 0.105, 0.046), grip, Vector3(0, -0.01, 0.02), Vector3(-0.25, 0, 0))
		_rb(r, Vector3(0.030, 0.085, 0.036), grip, Vector3(0, 0.01, -0.33))
		_rb(r, Vector3(0.010, 0.026, 0.24), M.paint(Color(0.92, 0.70, 0.10), 0.45), Vector3(0.050, 0.10, -0.30))
		_rb(r, Vector3(0.010, 0.026, 0.24), M.paint(Color(0.92, 0.70, 0.10), 0.45), Vector3(-0.050, 0.10, -0.38))
	else:
		muzzle_z = -0.66
		muzzle_y = 0.08
		_rb(r, Vector3(0.05, 0.085, 0.36), body, Vector3(0, 0.07, -0.1))
		_rb(r, Vector3(0.052, 0.012, 0.3), gold, Vector3(0, 0.1, -0.1))
		_rb(r, Vector3(0.03, 0.02, 0.3), dark, Vector3(0, 0.122, -0.1))
		_rb(r, Vector3(0.026, 0.04, 0.05), dark, Vector3(0, 0.15, -0.02))
		_rb(r, Vector3(0.02, 0.022, 0.006), glow, Vector3(0, 0.155, 0.006))
		M.cyl(r, 0.03, 0.03, 0.26, body, Vector3(0, 0.08, -0.41), Vector3(PI * 0.5, 0, 0), 14)
		for i in 4:
			M.cyl(r, 0.033, 0.033, 0.018, dark, Vector3(0, 0.08, -0.32 - i * 0.06), Vector3(PI * 0.5, 0, 0), 14)
		M.cyl(r, 0.013, 0.013, 0.1, dark, Vector3(0, 0.08, -0.59), Vector3(PI * 0.5, 0, 0), 10)
		_rb(r, Vector3(0.036, 0.036, 0.05), dark, Vector3(0, 0.08, -0.64))
		_rb(r, Vector3(0.042, 0.075, 0.22), body, Vector3(0, 0.045, 0.17))
		_rb(r, Vector3(0.046, 0.1, 0.025), grip, Vector3(0, 0.04, 0.29))
		_rb(r, Vector3(0.03, 0.105, 0.046), grip, Vector3(0, -0.005, 0.02), Vector3(-0.25, 0, 0))
		_rb(r, Vector3(0.032, 0.14, 0.06), dark, Vector3(0, -0.02, -0.15), Vector3(0.22, 0, 0))
		_rb(r, Vector3(0.034, 0.03, 0.03), M.emissive(Color(1.0, 0.6, 0.15), 1.6), Vector3(0, 0.03, -0.235))
		_rb(r, Vector3(0.028, 0.08, 0.035), grip, Vector3(0, 0.0, -0.33))
		_rb(r, Vector3(0.052, 0.008, 0.08), glow, Vector3(0, 0.05, -0.06))
	# Mündungsfeuer
	var fl := Node3D.new()
	fl.position = Vector3(0, muzzle_y, muzzle_z - 0.03)
	r.add_child(fl)
	var fm := M.emissive(Color(1.0, 0.75, 0.3), 6.0)
	M.sphere(fl, 0.035 if kind == "pistol" else 0.05, fm, Vector3.ZERO, Vector3(1, 1, 2.2))
	M.box(fl, Vector3(0.12, 0.012, 0.012), fm, Vector3.ZERO, Vector3(0, 0, 0.5))
	M.box(fl, Vector3(0.12, 0.012, 0.012), fm, Vector3.ZERO, Vector3(0, 0, -0.5))
	var ol := OmniLight3D.new()
	ol.light_color = Color(1.0, 0.7, 0.35)
	ol.light_energy = 2.0
	ol.omni_range = 2.0
	ol.shadow_enabled = false
	fl.add_child(ol)
	fl.visible = false
	for c in r.find_children("*", "GeometryInstance3D", true, false):
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return {"root": r, "flash": fl}


static func _rb(parent: Node3D, size: Vector3, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO) -> MeshInstance3D:
	var rad := minf(size.x, minf(size.y, size.z)) * 0.3
	var m: Mesh = GEN.cached("rb_%s" % str(size), func(): return GEN.rounded_box(Vector3(size.x, size.y, size.z), rad, 4.0, 20))
	return M.add(parent, m, mat, pos, rot)


static func _gold() -> StandardMaterial3D:
	if not _gold_mat:
		_gold_mat = StandardMaterial3D.new()
		_gold_mat.albedo_color = Color(0.8, 0.6, 0.32)
		_gold_mat.metallic = 0.9
		_gold_mat.roughness = 0.28
	return _gold_mat


static var _gold_mat: StandardMaterial3D = null


static func _ship(r: Node3D, p: Dictionary) -> void:
	if Data.heimat:                          # die HELIOS steht heil auf dem Fahrwerk
		SCHIFF.bauen(r, p)
		var leer := Node3D.new()
		leer.visible = false
		r.add_child(leer)
		p["wreck"] = {"root": leer}
		return
	AUR.build(r, p)
	# Verbrannter Boden
	var sc := PlaneMesh.new()
	sc.size = Vector2(8.5, 6.5)
	var scm := StandardMaterial3D.new()
	scm.albedo_texture = Gfx.story["scorch"]
	scm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	scm.roughness = 1.0
	p["scorch"] = M.add(r, sc, scm, Vector3(0, 0.015, 0), Vector3.ZERO, false)
	p["scorch_mat"] = scm
	# Trümmerteile der Außenhaut
	var deb := []
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 9:
		var a := rng.randf() * TAU
		var d := rng.randf_range(3.2, 4.4)
		var b := AUR.debris(i)
		b.position = Vector3(cos(a) * d, 0.03, sin(a) * d * 0.75)
		b.rotation = Vector3(rng.randf_range(-0.25, 0.25), rng.randf() * TAU, rng.randf_range(-0.25, 0.25))
		b.scale = Vector3.ONE * rng.randf_range(0.7, 1.0)
		r.add_child(b)
		deb.append(b)
	p["debris"] = deb
	# zerbrochenes Wrack: solange noch wenig repariert ist
	p["wreck"] = AUR.wreck(r)
	# Feuer & Rauch (Schaden)
	var low := Settings.stufe() <= 0
	p["mound_mat"] = AUR.ground_mat(1)
	AUR.mound(p["wreck"]["root"], p["mound_mat"], low)
	var gr: float = Data.schiff_k() / 1.75      # Flammen und Rauch wachsen nicht von selbst mit dem Modell
	p["fires"] = AUR.flames(r, Vector3(-0.62, 0.40, 0.06), 0.62 * gr, 1 if low else 3) + AUR.flames(r, Vector3(-1.95, 0.44, -0.42), 0.42 * gr, 1 if low else 2)
	p["smokes"] = [AUR.smoke(r, Vector3(-0.60, 1.0, 0.05), 0.9 * gr), AUR.smoke(r, Vector3(-1.95, 0.85, -0.42), 0.65 * gr)]
	p["light"] = M.light(r, Vector3(-0.2, 2.0, 0), Color(1.0, 0.45, 0.12), 4.0 * Data.schiff_k())


static func update_ship(p: Dictionary, s, dt: float, night: float) -> void:
	if p.has("strahlen"):
		if s.landet >= 0.0:
			p["hoch"] = SCHIFF.anflug(p, clampf(s.landet / SCHIFF.DAUER, 0.0, 1.0))
		elif not p.get("steht", false):
			p["steht"] = true
			p["hoch"] = 0.0
			SCHIFF.flug(p, 0.0, 0.0)
		return
	var f: float = s.progress_frac()
	var dmg := 1.0 - f
	var body: Node3D = p["body"]
	# Schräglage des Wracks, wird mit Reparatur gerader
	var broken: bool = f < 0.3 and not s.launching
	p["wreck"]["root"].visible = broken
	body.visible = not broken
	p["gear"].visible = not broken
	if not s.launching and p["gear"].get_child(0).rotation.z != 0.0:      # nach dem Abspann steht das Schiff wieder auf den Rädern
		AUR.gear_fold(p["gear"], 0.0)
		p["gear"].visible = not broken
	body.rotation = Vector3(-0.03 * dmg, 0, 0.0)
	var wd := clampf((dmg - 0.2) * 1.2, 0, 1)
	p["hull_mat"].set_shader_parameter("damage", dmg)
	p["hull_mat"].set_shader_parameter("wing_bend", wd)
	p["scorch_mat"].albedo_color = Color(1, 1, 1, 0.4 + 0.6 * dmg)
	var debs: Array = p["debris"]
	for i in debs.size():
		debs[i].visible = float(i) / debs.size() >= f
	for fl in p["fires"]:
		fl.visible = broken
	if broken and p.get("ort") != p["root"].global_position:      # auch, wenn die Ansicht ihren Ursprung verschoben hat
		p["ort"] = p["root"].global_position
		p["mound_mat"].set_shader_parameter("ort", Vector2(p["ort"].x, p["ort"].z))
		p["mound_mat"].set_shader_parameter("ton", Vector3(1.60, 1.14, 0.90))
	for sp in p["smokes"]:
		sp.emitting = dmg > 0.35 and not s.launching
	var l: OmniLight3D = p["light"]
	l.light_energy = (0.6 + 0.4 * sin(s.anim * 9.0)) * dmg * (0.6 + 2.0 * night)
	# Glut in den Düsen erst, wenn das Schiff wieder flugfähig ist
	if not p.has("glut"):
		p["glut"] = p["root"].find_children("glut*", "", true, false)
	for gl in p["glut"]:
		gl.visible = s.launching or f >= 1.0
	# Start: der Pilot sitzt am Steuer
	if s.launching and not p.has("crew"):
		p["crew"] = AUR.crew(body)
	if p.has("crew"):
		p["crew"]["root"].visible = s.launching
		p["crew"]["schein"].visible = s.launching
		if s.launching:
			AUR.crew_pose(p["crew"], maxf(dt, 0.0001))
	for e in p["exhaust"]:
		e.emitting = s.launching and s.launch_t > 0.5
	if s.launching:
		var t := maxf(0.0, s.launch_t - 1.5)
		body.rotation.z = minf(t * 0.25, 0.5)
		# Haupträder rollen beim Aufrichten auf dem Boden, dann hebt das Schiff ab
		p["root"].position.y = maxf(t * t * 2.0, sin(body.rotation.z) * 0.70 * p["root"].scale.y)
		p["root"].position.x += t * dt * 3.0
		AUR.gear_fold(p["gear"], clampf((t - 0.95) / 1.25, 0.0, 1.0))


# ======================================================================
# Laufende Animation der Gebäude
# ======================================================================
# ======================================================================
# Flüssigkeiten: Rohre, Pumpen, Dampf, Öl & Chemie
# ======================================================================


# ======================================================================
# Verteidigung
# ======================================================================
static func update_rover(p: Dictionary, speed: float, dt: float, night: float, t: float) -> void:
	for w in p["wheels"]:
		w.rotation.z -= speed * dt / 0.32
	p["rover_body"].position.y = 0.55 + (sin(t * 23.0) * 0.015 if speed > 0.1 else 0.0)
	p["lamp"].emission_energy_multiplier = 3.0 * night


static var _familie := {}                  # Gebäudeart -> 1 Greifarm, 5/6/7 Modellpaket, 0 übrige


static func _fam(type: String) -> int:
	if Data.is_inserter(type):
		return 1
	if type in P5.TYPES:
		return 5
	if type in P6.TYPES:
		return 6
	if type in P8.TYPES:
		return 8
	if type in P9.TYPES:
		return 9
	if type in P10.TYPES:
		return 10
	if type in P11.TYPES:
		return 11
	if type in P12.TYPES:
		return 12
	return 7 if type in P7.TYPES else 0


static func update(p: Dictionary, b, dt: float, night: float) -> void:
	var fam: int = _familie.get(b.type, -1)
	if fam < 0:
		fam = _fam(b.type)
		_familie[b.type] = fam
	if fam == 1:
		update_inserter(p, b, dt)
		return
	if fam == 6:
		P6.update(p, b, dt, night)
		return
	if fam == 7:
		P7.update(p, b, dt, night)
	elif fam == 5:
		P5.update(p, b, dt, night)
		return
	if fam == 8:
		P8.update(p, b, dt, night)
		return
	if fam == 9:
		P9.update(p, b, dt, night)
		return
	if fam == 10:
		P10.update(p, b, dt, night)
		return
	if fam == 11:
		P11.update(p, b, dt, night)
		return
	if fam == 12:
		P12.update(p, b, dt, night)
		return
	if b.type == "pole":
		p["mast"].rotation.y = b.blick + b.dir * PI * 0.5
		return
	if p.has("head"):
		p["head"].rotation.y = b.spin
	if p.has("flap"):
		p["flap"].rotation.y = lerp_angle(p["flap"].rotation.y, 0.5 if b.next_lane == 1 else -0.5 + PI, dt * 8.0)
	if p.has("screens"):
		for scr in p["screens"]:
			scr.emission_energy_multiplier = 1.8 if b.working else 0.5
	match b.type:
		"container":
			LAGER.update_container(p, b, dt)
		"burner_drill", "electric_drill":
			if b.working:
				p["spin"].rotation.y += dt * 6.0
				p["spin"].position.y = sin(b.anim * 8.0) * 0.03
			if p.has("glow_mat"):
				p["glow_mat"].emission_energy_multiplier = (2.5 + sin(b.anim * 13.0)) if b.working else 0.0
				p["smoke"].emitting = b.working
				p["light"].light_energy = (0.8 + 1.5 * night) if b.working else 0.0
			if p.has("lamp"):
				p["lamp"].emission_energy_multiplier = 3.0 if b.working else 0.4
				p["lamp"].emission = S3.farbe(b) if b.is_consumer() else (Color(0.3, 1.0, 0.4) if b.working else Color(1.0, 0.5, 0.1))
		"furnace":
			var h: float = b.heat
			var fl := 0.8 + 0.2 * sin(Time.get_ticks_msec() * 0.011 + b.pos.x)
			p["glow_mat"].emission_energy_multiplier = h * 3.0 * fl
			p["fire"].emitting = h > 0.3
			p["smoke"].emitting = h > 0.3
			p["light"].light_energy = h * fl * (0.8 + 2.2 * night)
		"assembler":
			if b.working:
				p["spin"].rotation.y += dt * 2.0
			var lamp: StandardMaterial3D = p["lamp"]
			lamp.emission = S3.farbe(b)
			lamp.emission_energy_multiplier = 3.0
			var ic: Sprite3D = p["icon"]
			if b.recipe != "":
				ic.texture = Gfx.icon(Data.recipe_icon(b.recipe))
				ic.visible = true
			else:
				ic.visible = false
		"lab":
			if b.working:
				p["spin"].rotation.y += dt * 2.5
			p["glow_mat"].emission_energy_multiplier = 3.0 if b.working else 0.4
			p["light"].light_energy = (0.6 + 1.2 * night) if b.working else 0.0
		"generator":
			if b.working:
				p["wheel"].rotation.z -= dt * (2.0 + 6.0 * clampf(b.last_kj * 60.0 / b.supply_kw, 0, 1))
			p["glow_mat"].emission_energy_multiplier = (2.5 + sin(b.anim * 12.0)) if b.working else 0.0
			p["smoke"].emitting = b.working
			p["light"].light_energy = (0.8 + 1.6 * night) if b.working else 0.0
		"shredder":
			var wz: Array = p["walzen"]
			for k in 2:
				wz[k].rotation.z += dt * b.heat * 9.0 * (1.0 if k == 0 else -1.0)
			_ampel(p, b)
		"bale_press":
			# Stempel fährt langsam zu, presst und schnellt wieder hoch
			var f: float = fmod(b.progress, 1.0) if b.working or b.progress > 0.0 else 0.0
			var tief := smoothstep(0.05, 0.62, f) * (1.0 - smoothstep(0.86, 1.0, f))
			p["stempel"].position.y = lerpf(p["stempel"].position.y, 1.40 - 0.50 * tief, minf(1.0, dt * 14.0))
			p["glow_mat"].emission_energy_multiplier = tief * 2.2 * b.heat
			p["light"].light_energy = tief * b.heat * (0.4 + 1.0 * night)
			_ampel(p, b)
		"bio_plant":
			var last := clampf(b.last_kj * 60.0 / b.supply_kw, 0.0, 1.0)
			if b.working:
				p["wheel"].rotation.z -= dt * (2.0 + 8.0 * last)
			var gf: StandardMaterial3D = p["glow_mat"]
			gf.emission = Color(0.55, 1.0, 0.12) if b.fluessig else Color(1.0, 0.45, 0.05)
			gf.emission_energy_multiplier = (2.6 + 0.6 * sin(b.anim * 11.0)) if b.working else 0.0
			p["light"].light_color = gf.emission
			p["light"].light_energy = (0.7 + 1.5 * night) if b.working else 0.0
			p["smoke"].emitting = b.working
		"electric_furnace", "electric_furnace_2":
			var hz: float = b.heat
			var tm := Time.get_ticks_msec()
			p["glow_mat"].emission_energy_multiplier = hz * (2.6 + 0.3 * sin(tm * 0.004 + b.pos.x))
			var lampe: StandardMaterial3D = p["lamp"]
			lampe.emission = S3.farbe(b)
			lampe.emission_energy_multiplier = 3.0
			if p.has("rods"):
				# Lichtbogen flackert, Elektroden regeln nach
				var fl := hz * (0.55 + 0.45 * absf(sin(tm * 0.031 + b.pos.x) * sin(tm * 0.047 + b.pos.y)))
				p["arc_mat"].emission_energy_multiplier = fl * 9.0
				p["light"].light_energy = fl * (1.4 + 2.4 * night)
				var rods: Array = p["rods"]
				for k in rods.size():
					rods[k].position.y = 0.12 + (1.0 - hz) * 0.30 + hz * 0.02 * sin(tm * 0.003 + k * 2.1)
			else:
				p["light"].light_energy = hz * (0.7 + 1.9 * night)
		"wind_turbine":
			var wk: float = b.wind_k()
			if not p.has("tempo"):
				p["blatt"].rotation.y = fposmod(b.pos.x * 1.7 + b.pos.y * 2.3, TAU)        # nicht alle im Gleichtakt
			p["tempo"] = lerpf(float(p.get("tempo", wk)), wk, minf(1.0, dt * 0.6))
			p["blatt"].rotation.y = fposmod(p["blatt"].rotation.y + dt * (0.40 + 2.6 * float(p["tempo"])), TAU)      # klein halten, große Winkel werden ungenau
			p["glow_mat"].emission_energy_multiplier = (0.3 + 2.6 * night) * (1.0 if fmod(b.world.time + b.pos.x * 0.13, 2.0) < 1.1 else 0.06)
		"hypertube":
			p["glow_mat"].emission_energy_multiplier = 1.1 + (1.8 + sin(b.anim * 16.0) if b.working else 0.0)
			p["light"].light_energy = 1.6 if b.working else 0.35 + night * 0.4
		"teleport_belt":
			var on: float = 1.0 if b.mate() != null and b._on() else 0.0
			p["an"] = lerpf(float(p.get("an", 0.0)), on, minf(1.0, dt * 5.0))
			var ton := Color(0.15, 0.75, 1.0) if b.mode == "in" else Color(1.0, 0.50, 0.12)
			var dm: ShaderMaterial = p["disc_mat"]
			dm.set_shader_parameter("an", p["an"])
			dm.set_shader_parameter("blitz", b.flash)
			dm.set_shader_parameter("ton", ton)
			p["glow_mat"].emission = ton
			p["glow_mat"].emission_energy_multiplier = 0.25 + 2.2 * float(p["an"]) + b.flash * 2.0
			p["light"].light_color = ton
			p["light"].light_energy = float(p["an"]) * (0.35 + 0.8 * night + b.flash * 0.6)
		"gun_turret", "laser_turret":
			p["turret_head"].rotation.y = -b.aim + b.dir * PI * 0.5
			var fm: StandardMaterial3D = p["flash"]
			if b.laser:
				fm.emission_energy_multiplier = 8.0 if b.shot_t > 0.0 else (1.5 if b.power_sat > 0.5 else 0.2)
			else:
				fm.emission_energy_multiplier = 9.0 if b.shot_t > 0.0 else 0.0
		"lightning_rod":
			p["glow_mat"].emission_energy_multiplier = 0.5 + (3.0 if b.world.hz.weather == "storm" and int(Time.get_ticks_msec() / 700) % 3 == 0 else 0.0)
		"pipe", "pipe_riser":
			var arms: Array = p["arms"]
			for k in 4:
				var wd: int = (k + b.dir) % 4
				arms[k].visible = b.world.fluids.dicht(b.pos, b.pos + Data.DIRS[wd])
				if p.has("arms_o"):
					p["arms_o"][k].visible = b.fertig() and b.world.fluids.dicht(b.kopf(), b.kopf() + Data.DIRS[wd])
			var f: String = b.current_fluid()
			var fm: StandardMaterial3D = p["fluid_mat"]
			if f != "":
				fm.emission = Data.FLUIDS[f]["color"]
				fm.albedo_color = Data.FLUIDS[f]["color"]
				fm.emission_energy_multiplier = 0.3 + b.fill() * 1.2
			else:
				fm.albedo_color = Color(0.2, 0.2, 0.2)
				fm.emission_energy_multiplier = 0.0
		"offshore_pump":
			if b.working:
				p["spin"].rotation.y += dt * 8.0
			p["water_fx"].emitting = false
		"boiler":
			var fl := 0.8 + 0.2 * sin(Time.get_ticks_msec() * 0.011 + b.pos.x)
			p["glow_mat"].emission_energy_multiplier = 3.0 * fl if b.working else 0.0
			p["smoke"].emitting = b.working
			p["steam"].emitting = b.working
			p["light"].light_energy = (0.8 + 1.6 * night) * fl if b.working else 0.0
		"steam_engine":
			if b.working:
				p["wheel"].rotation.z -= dt * (1.5 + 6.0 * clampf(b.last_kj * 60.0 / b.supply_kw, 0, 1))
			p["rod"].position.x = 0.15 * sin(-p["wheel"].rotation.z)
			p["steam"].emitting = b.working
			p["light"].light_energy = 0.0
		"pumpjack":
			if b.working:
				p["crank"].rotation.z += dt * 2.5
			p["beam"].rotation.z = sin(p["crank"].rotation.z) * 0.22
		"oil_refinery", "chemical_plant", "centrifuge", "fermenter":
			if b.working and p.has("spin"):
				p["spin"].rotation.y += dt * (9.0 if b.type == "centrifuge" else 3.0)
			if b.type == "oil_refinery":
				var ff := 0.8 + 0.2 * sin(Time.get_ticks_msec() * 0.013 + b.pos.x)
				p["glow_mat"].emission_energy_multiplier = 3.5 * ff if b.working else 0.0
				p["fire"].emitting = b.working
				p["light"].light_energy = (0.8 + 2.0 * night) * ff if b.working else 0.0
			elif b.type == "fermenter":
				p["glow_mat"].emission_energy_multiplier = 1.8 if b.working else 0.25
				p["light"].light_energy = (0.35 + 1.1 * night) if b.working else 0.0
				p["blasen"].emitting = b.working
			elif b.type == "chemical_plant":
				var lc: Color = Color(0.7, 0.35, 0.75)
				if b.recipe == "sulfur":
					lc = Color(0.95, 0.85, 0.2)
				elif b.recipe == "solid_fuel":
					lc = Color(0.5, 0.4, 0.3)
				p["glow_mat"].emission = lc
				p["glow_mat"].emission_energy_multiplier = 1.6 if b.working else 0.2
				p["smoke"].emitting = b.working
			else:
				p["glow_mat"].emission_energy_multiplier = 2.5 if b.working else 0.3
				p["light"].light_energy = (0.5 + 1.2 * night) if b.working else 0.0
			var lamp2: StandardMaterial3D = p["lamp"]
			lamp2.emission = S3.farbe(b)
			lamp2.emission_energy_multiplier = 3.0
			var ic2: Sprite3D = p["icon"]
			ic2.visible = b.recipe != ""
			if b.recipe != "":
				ic2.texture = Gfx.icon(Data.recipe_icon(b.recipe))
		"ship":
			update_ship(p, b, dt, night)

extends RefCounted
## 3D-Modelle der Gebäude, der Spielfigur und des Raumschiffs.
## Kanonische Ausrichtung: Vorderseite zeigt nach +X. Ursprung = Mitte der Grundfläche.

const M := preload("res://scripts/view3d/mat.gd")
const SF := preload("res://scripts/view3d/scifi.gd")
const AST := preload("res://scripts/view3d/astronaut.gd")
const AUR := preload("res://scripts/view3d/aurora.gd")
const BK := preload("res://scripts/view3d/bake.gd")
const P4 := preload("res://scripts/view3d/pack4.gd")
const IT := preload("res://scripts/view3d/items3d.gd")
const GEN := preload("res://scripts/view3d/meshgen.gd")
## Gebäude, die im Stil „Fabrik 2100“ neu gebaut sind
const DARK := Color(0.18, 0.18, 0.19)
const STEEL := Color(0.55, 0.56, 0.58)
const RUST := Color(0.48, 0.33, 0.22)
const BLUEGREY := Color(0.35, 0.41, 0.48)
const YELLOW := Color(0.9, 0.66, 0.12)
const ORANGE := Color(0.95, 0.5, 0.12)
const WHITE := Color(0.88, 0.89, 0.9)


## Fertiges Modell: beim ersten Mal bauen und zusammenfassen, danach nur noch kopieren
## Größere Gebäude (Weltgenerator 3): Modelle werden mitskaliert
const POLE_K := 1.35

static func vis_scale(type: String) -> Vector3:
	if not Data.big:
		return Vector3.ONE
	if type == "ship":
		return Vector3.ONE * 1.75
	if type in ["pole", "lightning_rod"]:
		return Vector3(1.15, POLE_K, 1.15)
	if type == "wall":
		return Vector3(1.0, 1.35, 1.0)
	if Data.orig_size(type) == Vector2i.ONE or type == "splitter":
		return Vector3.ONE
	return Vector3.ONE * (1.4 if type == "oil_refinery" else 1.5)


static func build(type: String, b = null) -> Dictionary:
	if type == "ship":
		var sp := _build(type, b)
		sp["root"].scale = vis_scale(type)
		return sp
	var key := ("B_" if Data.big else "") + type + (str(b.mode) if type == "underground_belt" and b != null else "")
	if not BK.has(key):
		BK.store(key, _build(type, b))
	var p := BK.instance(key)
	p["root"].scale = vis_scale(type)
	return p


static func _build(type: String, b = null) -> Dictionary:
	var root := Node3D.new()
	var p := {"root": root}
	if type in P4.TYPES:
		P4.build(type, root, p, str(b.mode) if b != null and type == "underground_belt" else "in", ARM_L1, ARM_L2)
		if not type in ["pole", "wall", "underground_belt", "splitter", "pipe", "lightning_rod"]:
			var hy := {"chest": 1.1, "offshore_pump": 1.3, "radar": 2.4, "inserter": 1.6, "burner_inserter": 1.6, "rover": 1.8, "oil_refinery": 4.8}
			p["status"] = M.status_sprite(root, hy.get(type, 2.9))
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
const ARM_L2 := 0.46
const ARM_SH := 0.44      # Schulterhöhe über dem Boden


## Greifarm bewegen: Drehen (Phase), Absenken an den Enden, Greifer auf/zu
static func update_inserter(p: Dictionary, b, dt: float) -> void:
	var ph: float = b.phase
	# zuerst anheben, dann drehen, dann absenken
	var rot := smoothstep(0.12, 0.88, ph)
	p["turret"].rotation.y = PI - PI * rot
	var up := sin(ph * PI)
	up = clampf(up * 1.6, 0.0, 1.0)
	var reach := lerpf(0.98, 0.58, up)
	var height := lerpf(0.32, 0.72, up)      # Handgelenk über dem Boden
	# 2-Gelenk-IK in der Armebene
	var dx := reach
	var dy := height - ARM_SH
	var d := clampf(sqrt(dx * dx + dy * dy), 0.05, ARM_L1 + ARM_L2 - 0.002)
	var c2 := clampf((d * d - ARM_L1 * ARM_L1 - ARM_L2 * ARM_L2) / (2.0 * ARM_L1 * ARM_L2), -1.0, 1.0)
	var a2 := acos(c2)
	var a1 := atan2(dy, dx) + atan2(ARM_L2 * sin(a2), ARM_L1 + ARM_L2 * cos(a2))
	p["shoulder"].rotation.z = a1
	p["elbow"].rotation.z = -a2
	p["wrist"].rotation.z = -(a1 - a2)
	# Greifer
	var target_open: float = b.claw_open()
	p["claw"] = move_toward(p["claw"], target_open, dt * 10.0)
	var o: float = p["claw"]
	var fs: Array = p["fingers"]
	fs[0].position.z = -0.035 - o * 0.04
	fs[1].position.z = 0.035 + o * 0.04
	fs[0].rotation.x = -o * 0.25
	fs[1].rotation.x = o * 0.25
	var it: MeshInstance3D = p["item"]
	if b.hand != "":
		it.mesh = IT.mesh(b.hand)
		it.visible = true
	else:
		it.visible = false
	if p.has("glow_mat"):
		p["glow_mat"].emission_energy_multiplier = (2.0 + sin(Time.get_ticks_msec() * 0.01)) if b.has_fuel() else 0.0


# ======================================================================
# Spielfigur: Astronaut im Raumanzug (Blickrichtung +X, Höhe ca. 1,5)
# ======================================================================
static func _suit_mat(col := Color(0.78, 0.78, 0.76)) -> StandardMaterial3D:
	var key := "suit_%s" % col.to_html()
	if not M._cache.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.albedo_texture = M.tex("res://assets/tex3d/fabric.png")
		m.normal_enabled = true
		m.normal_texture = M.tex("res://assets/tex3d/fabric_n.png")
		m.normal_scale = 0.8
		m.uv1_triplanar = true
		m.uv1_scale = Vector3(3.5, 3.5, 3.5)
		m.roughness = 0.82
		m.metallic = 0.0
		M._cache[key] = m
	return M._cache[key]


static func _hard_mat(col: Color, rough := 0.3, metal := 0.1) -> StandardMaterial3D:
	var key := "hard_%s_%f" % [col.to_html(), rough]
	if not M._cache.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.roughness = rough
		m.metallic = metal
		m.clearcoat_enabled = true
		m.clearcoat = 0.4
		M._cache[key] = m
	return M._cache[key]


static func player() -> Dictionary:
	var p: Dictionary = AST.build()
	# Spitzhacke in der rechten Hand
	var pick := Node3D.new()
	pick.position = Vector3(0.0, -0.06, 0)
	p["hand_1"].add_child(pick)
	M.add(pick, GEN.cached("pick_handle", func(): return GEN.tube_x([[0.0, 0.017, 0.017], [0.02, 0.021, 0.021], [0.5, 0.019, 0.019], [0.6, 0.02, 0.02], [0.62, 0.016, 0.016]], 12)), M.textured("res://assets/tex3d/bark.png", Color(0.95, 0.85, 0.7), 4.0), Vector3(-0.05, 0, 0))
	M.add(pick, GEN.cached("pick_grip", func(): return GEN.tube_x([[0.0, 0.023, 0.023], [0.14, 0.023, 0.023]], 12)), AST.rubber(Color(0.15, 0.15, 0.16)), Vector3(-0.03, 0, 0))
	var arc := []
	var rad := []
	for i in 13:
		var a := lerpf(-1.0, 1.0, i / 12.0)
		arc.append(Vector3(0.5 - absf(a) * absf(a) * 0.06, a * 0.2, 0))
		rad.append(1.0 - pow(absf(a), 3.0) * 0.85)
	M.add(pick, GEN.cached("pick_head", func(): return GEN.tube_path(arc, 0.024, 10, rad)), AST.metal(Color(0.6, 0.62, 0.66), 0.28), Vector3(0.06, 0, 0))
	M.add(pick, GEN.cached("pick_collar", func(): return GEN.rounded_box(Vector3(0.06, 0.07, 0.05), 0.012)), AST.metal(Color(0.3, 0.31, 0.34), 0.35), Vector3(0.56, 0, 0))
	pick.visible = false
	p["pick"] = pick
	# Handwaffen in der rechten Hand (Lauf entlang -Y der Hand, Oberseite +X)
	for gk in ["pistol", "machine_gun"]:
		var g := gun(gk)
		g["root"].transform = Transform3D(Basis(Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0)), Vector3(0.0, -0.05, 0.0))
		g["root"].visible = false
		p["hand_1"].add_child(g["root"])
		p["gun_" + gk] = g

	return p


static func update_player(p: Dictionary, moving: bool, walk: float, mining: bool, mine: float, night := 0.0, wpn := "", kick := 0.0) -> void:
	var t := Time.get_ticks_msec() * 0.001
	var w := walk * 0.85
	var pel: Node3D = p["pelvis"]
	var torso: Node3D = p["torso"]
	p["pick"].visible = mining
	for gk in ["pistol", "machine_gun"]:
		if p.has("gun_" + gk):
			var g: Dictionary = p["gun_" + gk]
			g["root"].visible = wpn == gk and not mining
			g["flash"].visible = g["root"].visible and kick > 0.55
	p["lamp"].light_energy = night * 4.0
	if moving:
		for side in [-1, 1]:
			var ph: float = w + (0.0 if side < 0 else PI)
			var thigh := sin(ph) * 0.55
			var knee := 0.1 + maxf(0.0, cos(ph)) * 0.95
			p["hip_%d" % side].rotation = Vector3(0, 0, thigh)
			p["knee_%d" % side].rotation = Vector3(0, 0, -knee)
			p["ankle_%d" % side].rotation = Vector3(0, 0, -(thigh - knee) * 0.7)
			# Arme gegengleich
			p["sh_%d" % side].rotation = Vector3(side * 0.08, 0, -sin(ph) * 0.45)
			p["el_%d" % side].rotation = Vector3(0, 0, 0.35 + maxf(0.0, -sin(ph)) * 0.35)
		pel.position.y = 0.74 + absf(cos(w)) * 0.035 - 0.02
		torso.rotation = Vector3(0, sin(w) * 0.1, -0.08)
		p["helmet"].rotation = Vector3(0, -sin(w) * 0.06, 0.05)
	else:
		var br := sin(t * 1.6)
		for side in [-1, 1]:
			p["hip_%d" % side].rotation = Vector3(side * -0.04, 0, 0.02)
			p["knee_%d" % side].rotation = Vector3(0, 0, -0.06)
			p["ankle_%d" % side].rotation = Vector3(0, 0, 0.03)
			p["sh_%d" % side].rotation = Vector3(side * 0.16, 0, 0.08 + br * 0.02)
			p["el_%d" % side].rotation = Vector3(0, 0, 0.25)
		pel.position.y = 0.74
		torso.rotation = Vector3(0, 0, 0.0)
		p["chest"].scale = Vector3(1.0 + br * 0.01, 1.0, 1.0 + br * 0.012)
		p["helmet"].rotation = Vector3(0, sin(t * 0.4) * 0.25, sin(t * 0.3) * 0.05)
	if mining:
		# Ausholen und zuschlagen mit beiden Händen
		var s := sin(mine * 1.6)
		var lift := (s + 1.0) * 0.5
		torso.rotation = Vector3(0, 0, -0.15 + lift * 0.3)
		for side in [-1, 1]:
			p["sh_%d" % side].rotation = Vector3(side * -0.35, 0, 0.6 + lift * 1.9)
			p["el_%d" % side].rotation = Vector3(0, 0, 0.9 - lift * 0.5)
			p["hip_%d" % side].rotation = Vector3(side * -0.08, 0, 0.12 * (1.0 if side < 0 else -1.0))
			p["knee_%d" % side].rotation = Vector3(0, 0, -0.25)
		p["pick"].rotation = Vector3(0, 0, -0.3 - lift * 0.6)
	elif wpn != "":
		# Anschlag: beide Arme nach vorn, Waffe auf Schulterhöhe; Rückstoß
		var mg := wpn == "machine_gun"
		torso.rotation = Vector3(0, -0.12 if mg else 0.0, -0.04)
		var conv := 0.0
		for side in [-1, 1]:
			var fwd: float = 1.44 - kick * 0.14
			var elb := 0.1
			var yaw_a: float = side * 0.36
			if mg and side > 0:
				fwd = 1.2 - kick * 0.1
				elb = 0.52
				yaw_a = 0.14
			elif mg:
				fwd = 1.22 - kick * 0.1
				elb = 0.3
				yaw_a = -0.55
			if side > 0:
				conv = yaw_a
			p["sh_%d" % side].rotation = Vector3(0, yaw_a, fwd)
			p["el_%d" % side].rotation = Vector3(0, 0, elb)
		var g2: Dictionary = p["gun_" + wpn]
		# Waffe wieder geradeaus richten (Arm ist nach innen gedreht)
		g2["root"].basis = Basis(Vector3(1, 0, 0), -conv) * Basis(Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0))
		g2["root"].position = Vector3(0.0, -0.05 + kick * 0.03, 0.0)


# ======================================================================
# Raumfähre „AURORA" (6 × 4) – im Stil eines Space-Shuttle-Orbiters
# ======================================================================
const SH_WHITE := Color(0.93, 0.93, 0.92)
const SH_BLACK := Color(0.07, 0.07, 0.08)
const SH_GREY := Color(0.55, 0.55, 0.56)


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
	AUR.build(r, p)
	var body: Node3D = p["body"]
	# Verbrannter Boden
	var sc := PlaneMesh.new()
	sc.size = Vector2(8.5, 6.5)
	var scm := StandardMaterial3D.new()
	scm.albedo_texture = Gfx.story["scorch"]
	scm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	scm.roughness = 1.0
	p["scorch"] = M.add(r, sc, scm, Vector3(0, 0.015, 0), Vector3.ZERO, false)
	p["scorch_mat"] = scm
	# Trümmerteile: weiße Paneele und schwarze Hitzeschutzkacheln
	var deb := []
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var white := M.paint(SH_WHITE, 0.8)
	var tiles := M.paint(SH_BLACK, 0.85)
	for i in 9:
		var a := rng.randf() * TAU
		var d := rng.randf_range(3.2, 4.4)
		var b := _rb(r, Vector3(rng.randf_range(0.15, 0.45), 0.05, rng.randf_range(0.15, 0.35)), white if i % 3 == 0 else tiles,
			Vector3(cos(a) * d, 0.04, sin(a) * d * 0.75), Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * TAU, rng.randf_range(-0.3, 0.3)))
		deb.append(b)
	p["debris"] = deb
	# Feuer & Rauch (Schaden)
	p["fires"] = [M.particles(body, Vector3(-0.8, 0.45, -0.25), "fire"), M.particles(body, Vector3(0.3, 0.2, 0.55), "fire")]
	p["smokes"] = [M.particles(body, Vector3(-0.8, 0.8, -0.25), "smoke"), M.particles(body, Vector3(0.3, 0.6, 0.55), "smoke"), M.particles(body, Vector3(-2.6, 0.4, 0.3), "smoke")]
	p["light"] = M.light(r, Vector3(-0.2, 2.0, 0), Color(1.0, 0.45, 0.12), 7.0)


static func update_ship(p: Dictionary, s, dt: float, night: float) -> void:
	var f: float = s.progress_frac()
	var dmg := 1.0 - f
	var body: Node3D = p["body"]
	# Schräglage des Wracks, wird mit Reparatur gerader
	body.rotation = Vector3(-0.08 * dmg, 0, 0.06 * dmg)
	body.position.y = 0.85 - 0.22 * dmg
	var wd := clampf(dmg * 2.0, 0, 1)
	p["hull_mat"].set_shader_parameter("damage", dmg)
	p["hull_mat"].set_shader_parameter("wing_bend", wd)
	p["scorch_mat"].albedo_color = Color(1, 1, 1, 0.4 + 0.6 * dmg)
	var debs: Array = p["debris"]
	for i in debs.size():
		debs[i].visible = float(i) / debs.size() >= f
	for fp in p["fires"]:
		fp.emitting = dmg > 0.15 and not s.launching
	for sp in p["smokes"]:
		sp.emitting = dmg > 0.05 and not s.launching
	var l: OmniLight3D = p["light"]
	l.light_energy = (0.6 + 0.4 * sin(s.anim * 9.0)) * dmg * (0.6 + 2.0 * night)
	# Glut in den Düsen erst, wenn das Schiff wieder flugfähig ist
	if not p.has("glut"):
		p["glut"] = p["root"].find_children("glut*", "", true, false)
	for gl in p["glut"]:
		gl.visible = s.launching or f >= 1.0
	# Start
	for e in p["exhaust"]:
		e.emitting = s.launching and s.launch_t > 0.5
	if s.launching:
		var t := maxf(0.0, s.launch_t - 1.5)
		p["root"].position.y = t * t * 2.0
		p["root"].position.x += t * dt * 3.0
		body.rotation.z = minf(t * 0.25, 0.5)


# ======================================================================
# Laufende Animation der Gebäude
# ======================================================================
# ======================================================================
# Flüssigkeiten: Rohre, Pumpen, Dampf, Öl & Chemie
# ======================================================================
const PIPE_COL := Color(0.5, 0.52, 0.55)


# ======================================================================
# Verteidigung
# ======================================================================
static func update_rover(p: Dictionary, speed: float, dt: float, night: float, t: float) -> void:
	for w in p["wheels"]:
		w.rotation.z -= speed * dt / 0.32
	p["rover_body"].position.y = 0.55 + (sin(t * 23.0) * 0.015 if speed > 0.1 else 0.0)
	p["lamp"].emission_energy_multiplier = 3.0 * night


static func update(p: Dictionary, b, dt: float, night: float) -> void:
	var blink := int(Time.get_ticks_msec() / 450) % 2 == 0
	if p.has("head"):
		p["head"].rotation.y = b.spin
	if p.has("flap"):
		p["flap"].rotation.y = lerp_angle(p["flap"].rotation.y, 0.5 if b.next_lane == 1 else -0.5 + PI, dt * 8.0)
	if p.has("status"):
		var st: Sprite3D = p["status"]
		var show := false
		st.pixel_size = 0.009
		if b.stun > 0.0 or (b.max_hp() > 0.0 and b.hp < b.max_hp() * 0.5):
			st.texture = M.tex("res://assets/fx/warn_damage.png")
			show = true
		elif b.type == "gun_turret" and b.ammo <= 0:
			st.texture = M.tex("res://assets/icons/ammo.png")
			st.pixel_size = 0.0045     # Symbole sind 128 px groß, Warnzeichen 64 px
			show = true
		elif b.is_consumer() and b.wants_power() and b.power_sat < 0.05:
			st.texture = M.tex("res://assets/fx/warn_power.png")
			show = true
		elif b.type in ["burner_drill", "furnace", "generator", "burner_inserter", "boiler"] and not b.has_fuel():
			var needs: bool = b.type != "furnace" or b.src_count > 0
			if b.type == "burner_drill":
				needs = not b.exhausted
			if needs:
				st.texture = M.tex("res://assets/fx/warn_fuel.png")
				show = true
		st.visible = show and blink
	if p.has("screens"):
		for scr in p["screens"]:
			scr.emission_energy_multiplier = 1.8 if b.working else 0.5
	match b.type:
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
				p["lamp"].emission = Color(0.3, 1.0, 0.4) if b.working else Color(1.0, 0.5, 0.1)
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
			lamp.emission = Color(0.3, 1.0, 0.4) if b.working else (Color(1.0, 0.6, 0.15) if b.recipe != "" else Color(0.5, 0.5, 0.5))
			lamp.emission_energy_multiplier = 3.0
			var ic: Sprite3D = p["icon"]
			if b.recipe != "":
				ic.texture = Gfx.icon(b.recipe)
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
		"inserter", "burner_inserter":
			update_inserter(p, b, dt)
		"gun_turret", "laser_turret":
			p["turret_head"].rotation.y = -b.aim + b.dir * PI * 0.5
			var fm: StandardMaterial3D = p["flash"]
			if b.laser:
				fm.emission_energy_multiplier = 8.0 if b.shot_t > 0.0 else (1.5 if b.power_sat > 0.5 else 0.2)
			else:
				fm.emission_energy_multiplier = 9.0 if b.shot_t > 0.0 else 0.0
		"lightning_rod":
			p["glow_mat"].emission_energy_multiplier = 0.5 + (3.0 if b.world.hz.weather == "storm" and int(Time.get_ticks_msec() / 700) % 3 == 0 else 0.0)
		"pipe":
			var arms: Array = p["arms"]
			for k in 4:
				var wd: int = (k + b.dir) % 4
				var o = b.world.building_at(b.pos + Data.DIRS[wd])
				arms[k].visible = o != null and (o.type == "pipe" or o.has_fluids())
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
		"oil_refinery", "chemical_plant", "centrifuge":
			if b.working and p.has("spin"):
				p["spin"].rotation.y += dt * (9.0 if b.type == "centrifuge" else 3.0)
			if b.type == "oil_refinery":
				var ff := 0.8 + 0.2 * sin(Time.get_ticks_msec() * 0.013 + b.pos.x)
				p["glow_mat"].emission_energy_multiplier = 3.5 * ff if b.working else 0.0
				p["fire"].emitting = b.working
				p["light"].light_energy = (0.8 + 2.0 * night) * ff if b.working else 0.0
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
			lamp2.emission = Color(0.3, 1.0, 0.4) if b.working else (Color(1.0, 0.6, 0.15) if b.recipe != "" else Color(0.5, 0.5, 0.5))
			lamp2.emission_energy_multiplier = 3.0
			var ic2: Sprite3D = p["icon"]
			ic2.visible = b.recipe != ""
			if b.recipe != "":
				ic2.texture = Gfx.icon(Data.recipe_icon(b.recipe))
		"ship":
			update_ship(p, b, dt, night)

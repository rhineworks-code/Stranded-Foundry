extends RefCounted
## Astronaut der AURORA – glattes, detailliertes Modell aus Lofts (meshgen.gd).
## Blickrichtung +X, oben +Y. Knoten-Namen wie bisher (pelvis, hip/knee/ankle, torso, chest,
## sh/el/hand, helmet, lamp), damit die Animationen in models.gd unverändert funktionieren.

const G := preload("res://scripts/view3d/meshgen.gd")
const M := preload("res://scripts/view3d/mat.gd")

static var _mats := {}


static func mesh(key: String, maker: Callable) -> Mesh:
	return G.cached("astro_" + key, maker)


static func add(parent: Node3D, m: Mesh, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	parent.add_child(mi)
	return mi


# ---------------------------------------------------------------- Materialien
static func fabric(col := Color(0.86, 0.86, 0.84)) -> StandardMaterial3D:
	var key := "fab_" + col.to_html()
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.albedo_texture = M.tex("res://assets/tex3d/fabric.png")
		m.normal_enabled = true
		m.normal_texture = M.tex("res://assets/tex3d/fabric_n.png")
		m.normal_scale = 0.9
		m.uv1_triplanar = true
		m.uv1_scale = Vector3(6, 6, 6)
		m.roughness = 0.86
		m.rim_enabled = true
		m.rim = 0.25
		m.rim_tint = 0.6
		_mats[key] = m
	return _mats[key]


static func shell(col := Color(0.93, 0.93, 0.92), rough := 0.28) -> StandardMaterial3D:
	var key := "sh_%s_%f" % [col.to_html(), rough]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.roughness = rough
		m.metallic = 0.05
		m.clearcoat_enabled = true
		m.clearcoat = 0.7
		m.clearcoat_roughness = 0.15
		_mats[key] = m
	return _mats[key]


static func metal(col := Color(0.62, 0.64, 0.68), rough := 0.22) -> StandardMaterial3D:
	var key := "me_%s_%f" % [col.to_html(), rough]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.metallic = 0.9
		m.roughness = rough
		m.metallic_specular = 0.6
		_mats[key] = m
	return _mats[key]


static func rubber(col := Color(0.09, 0.09, 0.1)) -> StandardMaterial3D:
	var key := "ru_" + col.to_html()
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.roughness = 0.75
		_mats[key] = m
	return _mats[key]


static func visor_mat() -> StandardMaterial3D:
	if not _mats.has("visor"):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.95, 0.72, 0.36)
		m.metallic = 1.0
		m.roughness = 0.05
		m.metallic_specular = 1.0
		m.clearcoat_enabled = true
		m.clearcoat = 1.0
		m.clearcoat_roughness = 0.02
		m.rim_enabled = true
		m.rim = 0.4
		m.rim_tint = 1.0
		m.emission_enabled = true
		m.emission = Color(0.16, 0.1, 0.03)
		_mats["visor"] = m
	return _mats["visor"]


static func glow(col: Color, e := 3.0) -> StandardMaterial3D:
	return M.emissive(col, e)


static func decal(path: String) -> StandardMaterial3D:
	var key := "dec_" + path
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_texture = M.tex(path)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.4
		m.roughness = 0.6
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mats[key] = m
	return _mats[key]


static func torus(r: float, t: float, rings := 32, segs := 12) -> TorusMesh:
	var tm := TorusMesh.new()
	tm.inner_radius = r - t
	tm.outer_radius = r + t
	tm.rings = rings
	tm.ring_segments = segs
	return tm


static func capsule(r: float, h: float) -> CapsuleMesh:
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = maxf(h, r * 2.0)
	c.radial_segments = 12
	c.rings = 4
	return c


# ---------------------------------------------------------------- Aufbau
static func build() -> Dictionary:
	var r := Node3D.new()
	var p := {"root": r}
	var suit := fabric()
	var suit_dk := fabric(Color(0.62, 0.63, 0.64))
	var white := shell()
	var grey := metal()
	var dkmet := metal(Color(0.25, 0.26, 0.29), 0.35)
	var orange := shell(Color(0.98, 0.42, 0.05), 0.35)
	var blue := shell(Color(0.12, 0.3, 0.7), 0.35)
	var rub := rubber()

	var pelvis := Node3D.new()
	pelvis.position = Vector3(0, 0.74, 0)
	r.add_child(pelvis)
	p["pelvis"] = pelvis
	# Hose / Becken
	add(pelvis, mesh("pelvis", func(): return G.tube_y([
		[-0.13, 0.11, 0.13], [-0.09, 0.128, 0.158], [-0.02, 0.135, 0.166], [0.06, 0.13, 0.16], [0.12, 0.126, 0.155]], 32, true, false)), suit)
	# Gürtel mit Hüftlager
	add(pelvis, mesh("belt", func(): return G.tube_y([[0.03, 0.14, 0.17, 0, 2.4], [0.045, 0.143, 0.173, 0, 2.4], [0.075, 0.143, 0.173, 0, 2.4], [0.09, 0.14, 0.17, 0, 2.4]], 36, false, false)), dkmet)
	add(pelvis, mesh("belt_strap", func(): return G.tube_y([[0.05, 0.146, 0.176, 0, 2.4], [0.07, 0.146, 0.176, 0, 2.4]], 36, false, false)), orange)
	add(pelvis, mesh("buckle", func(): return G.rounded_box(Vector3(0.03, 0.05, 0.08), 0.01)), grey, Vector3(0.145, 0.06, 0))
	for side in [-1, 1]:
		add(pelvis, mesh("pouch", func(): return G.rounded_box(Vector3(0.06, 0.07, 0.07), 0.015)), suit_dk, Vector3(0.02, 0.0, side * 0.17))

	# ---------- Beine ----------
	for side in [-1, 1]:
		var hip := Node3D.new()
		hip.position = Vector3(0, -0.03, side * 0.11)
		pelvis.add_child(hip)
		add(hip, mesh("thigh", func(): return G.tube_y([
			[0.07, 0.095, 0.1], [0.03, 0.115, 0.118], [-0.06, 0.12, 0.12, 0.006], [-0.16, 0.112, 0.11, 0.008],
			[-0.27, 0.096, 0.094, 0.004], [-0.35, 0.086, 0.085], [-0.38, 0.08, 0.08]], 28)), suit)
		add(hip, torus(0.118, 0.012), grey, Vector3(0, 0.0, 0))
		# Beintasche außen
		add(hip, mesh("thigh_pocket", func(): return G.rounded_box(Vector3(0.11, 0.12, 0.035), 0.012)), suit_dk, Vector3(0.0, -0.16, side * 0.105))
		add(hip, mesh("thigh_flap", func(): return G.rounded_box(Vector3(0.115, 0.03, 0.04), 0.01)), orange, Vector3(0.0, -0.105, side * 0.107))
		var knee := Node3D.new()
		knee.position = Vector3(0, -0.36, 0)
		hip.add_child(knee)
		# Faltenbalg + Knieschoner
		for i in 3:
			add(knee, torus(0.082, 0.014, 28, 10), suit_dk, Vector3(0, 0.03 - i * 0.03, 0))
		add(knee, mesh("kneepad", func(): return G.tube_x([[0.035, 0.08, 0.075, 0, 2.6], [0.075, 0.075, 0.07, 0, 2.6], [0.1, 0.055, 0.055, 0, 2.6], [0.112, 0.0, 0.0, 0, 2.6]], 24, true, false)), white, Vector3(0, -0.005, 0))
		add(knee, mesh("kneepad_line", func(): return G.rounded_box(Vector3(0.015, 0.09, 0.02), 0.006)), orange, Vector3(0.1, -0.005, 0))
		add(knee, mesh("shin", func(): return G.tube_y([
			[0.02, 0.082, 0.082], [-0.05, 0.088, 0.086, -0.012], [-0.15, 0.08, 0.078, -0.006], [-0.24, 0.07, 0.069], [-0.31, 0.068, 0.066]], 28)), suit)
		var ankle := Node3D.new()
		ankle.position = Vector3(0, -0.33, 0)
		knee.add_child(ankle)
		# Stiefel
		var bootc := shell(Color(0.78, 0.79, 0.8), 0.45)
		add(ankle, mesh("boot_shaft", func(): return G.tube_y([[0.11, 0.076, 0.074], [0.09, 0.084, 0.082], [0.0, 0.088, 0.086], [-0.06, 0.086, 0.084]], 28, false, true)), bootc)
		add(ankle, torus(0.084, 0.01), orange, Vector3(0, 0.085, 0))
		add(ankle, mesh("foot", func(): return G.tube_x([
			[-0.085, 0.05, 0.06, -0.06, 3.0], [-0.05, 0.062, 0.07, -0.055, 3.0], [0.03, 0.058, 0.074, -0.062, 3.0],
			[0.11, 0.045, 0.07, -0.075, 3.0], [0.17, 0.032, 0.06, -0.083, 3.0], [0.2, 0.012, 0.042, -0.09, 3.0]], 28)), bootc)
		add(ankle, mesh("sole", func(): return G.rounded_box(Vector3(0.31, 0.04, 0.155), 0.016, 4.0)), rub, Vector3(0.055, -0.118, 0))
		add(ankle, mesh("boot_strap", func(): return G.rounded_box(Vector3(0.02, 0.07, 0.16), 0.008)), dkmet, Vector3(0.055, -0.05, 0), Vector3(0, 0, -0.35))
		p["hip_%d" % side] = hip
		p["knee_%d" % side] = knee
		p["ankle_%d" % side] = ankle

	# ---------- Oberkörper ----------
	var torso := Node3D.new()
	torso.position = Vector3(0, 0.08, 0)
	pelvis.add_child(torso)
	p["torso"] = torso
	var chest := Node3D.new()
	torso.add_child(chest)
	p["chest"] = chest
	add(chest, mesh("torso", func(): return G.tube_y([
		[-0.06, 0.126, 0.155, 0.0, 2.3], [0.04, 0.128, 0.156, 0.004, 2.3], [0.14, 0.138, 0.174, 0.008, 2.3],
		[0.22, 0.148, 0.195, 0.01, 2.3], [0.3, 0.152, 0.2, 0.01, 2.3]], 32, false, false)), suit)
	# harter Oberkörperpanzer (HUT)
	add(chest, mesh("hut", func(): return G.tube_y([
		[0.17, 0.155, 0.2, 0.012, 2.5], [0.2, 0.166, 0.214, 0.013, 2.5], [0.29, 0.174, 0.228, 0.013, 2.5],
		[0.37, 0.174, 0.234, 0.01, 2.5], [0.44, 0.16, 0.226, 0.0, 2.5], [0.5, 0.13, 0.185, -0.006, 2.4],
		[0.535, 0.1, 0.13, -0.006, 2.2], [0.55, 0.085, 0.1, -0.005, 2.0]], 40, true, false)), white)
	add(chest, mesh("hut_rim", func(): return G.tube_y([[0.165, 0.158, 0.204, 0.012, 2.5], [0.185, 0.17, 0.217, 0.013, 2.5]], 40, false, false)), grey)
	# Brust-Kontrollmodul (DCM) mit Display
	var dcm := Node3D.new()
	dcm.position = Vector3(0.205, 0.31, 0)
	chest.add_child(dcm)
	add(dcm, mesh("dcm", func(): return G.rounded_box(Vector3(0.07, 0.115, 0.2), 0.02)), dkmet)
	add(dcm, mesh("dcm_face", func(): return G.rounded_box(Vector3(0.012, 0.09, 0.17), 0.006)), metal(Color(0.4, 0.42, 0.46), 0.3), Vector3(0.035, 0, 0))
	add(dcm, mesh("dcm_screen", func(): return G.rounded_box(Vector3(0.004, 0.035, 0.07), 0.003)), glow(Color(0.3, 0.85, 1.0), 2.2), Vector3(0.042, 0.018, -0.035))
	for i in 3:
		add(dcm, mesh("dcm_led", func(): return G.rounded_box(Vector3(0.006, 0.012, 0.012), 0.003)), glow([Color(0.3, 1, 0.45), Color(1, 0.7, 0.1), Color(1, 0.25, 0.2)][i], 3.0), Vector3(0.042, 0.022, 0.025 + i * 0.022))
	for z in [-0.05, 0.0, 0.05]:
		add(dcm, mesh("dcm_knob", func(): return G.tube_x([[0.0, 0.011, 0.011], [0.02, 0.011, 0.011], [0.024, 0.008, 0.008]], 16)), orange if z == 0.0 else grey, Vector3(0.04, -0.03, z))
	# Missions-Abzeichen links auf der Brust
	var patch := QuadMesh.new()
	patch.size = Vector2(0.11, 0.055)
	add(chest, patch, decal("res://assets/tex3d/aurora_logo.png"), Vector3(0.18, 0.39, -0.13), Vector3(0, PI * 0.5 + 0.55, 0))
	# Schläuche vom Modul zum Rucksack
	for side in [-1, 1]:
		var pts := G.bezier(Vector3(0.21, 0.28, side * 0.09), Vector3(0.27, 0.16, side * 0.2), Vector3(0.05, 0.08, side * 0.27), Vector3(-0.2, 0.2, side * 0.2), 14)
		add(chest, mesh("hose_%d" % side, func(): return G.tube_path(pts, 0.016, 10)), blue if side > 0 else white)
		for k in [3, 6, 9]:
			var tg: Vector3 = ((pts[k + 1] as Vector3) - (pts[k] as Vector3)).normalized()
			var ring := add(chest, torus(0.019, 0.005, 16, 6), grey, pts[k])
			ring.basis = Basis(Quaternion(Vector3.UP, tg))
	# Lebenserhaltungs-Rucksack (PLSS)
	var pack := Node3D.new()
	pack.position = Vector3(-0.27, 0.32, 0)
	chest.add_child(pack)
	add(pack, mesh("pack", func(): return G.rounded_box(Vector3(0.2, 0.52, 0.44), 0.05)), white)
	add(pack, mesh("pack_top", func(): return G.rounded_box(Vector3(0.22, 0.08, 0.46), 0.03)), shell(Color(0.55, 0.57, 0.6), 0.4), Vector3(0.0, 0.24, 0))
	add(pack, mesh("pack_bottom", func(): return G.rounded_box(Vector3(0.21, 0.06, 0.45), 0.025)), dkmet, Vector3(0.0, -0.25, 0))
	add(pack, mesh("pack_panel", func(): return G.rounded_box(Vector3(0.02, 0.32, 0.3), 0.02)), shell(Color(0.82, 0.83, 0.85), 0.35), Vector3(-0.1, 0.0, 0))
	for z in [-0.155, 0.155]:
		add(pack, mesh("tank", func(): return G.tube_y([[0.19, 0.0, 0.0], [0.18, 0.025, 0.025], [0.16, 0.038, 0.038], [-0.16, 0.038, 0.038], [-0.18, 0.025, 0.025], [-0.19, 0.0, 0.0]], 20)), grey, Vector3(-0.115, 0.0, z))
		add(pack, torus(0.04, 0.006, 20, 6), orange, Vector3(-0.115, 0.1, z))
	for i in 5:
		add(pack, mesh("vent", func(): return G.rounded_box(Vector3(0.012, 0.014, 0.2), 0.006)), dkmet, Vector3(-0.112, -0.17 + i * 0.024, 0))
	add(pack, mesh("pack_led", func(): return G.rounded_box(Vector3(0.006, 0.02, 0.05), 0.004)), glow(Color(0.3, 1.0, 0.5), 3.0), Vector3(-0.113, 0.12, 0.0))
	add(pack, mesh("antenna", func(): return G.tube_y([[0.0, 0.006, 0.006], [0.24, 0.004, 0.004], [0.25, 0.009, 0.009], [0.262, 0.0, 0.0]], 8)), grey, Vector3(-0.04, 0.28, 0.17))
	add(pack, mesh("pack_handle", func(): return G.tube_path(G.bezier(Vector3(0, 0, -0.1), Vector3(0, 0.05, -0.1), Vector3(0, 0.05, 0.1), Vector3(0, 0, 0.1), 8), 0.01, 8)), dkmet, Vector3(-0.03, 0.28, 0))

	# ---------- Arme ----------
	for side in [-1, 1]:
		# Schulterlager am Panzer
		add(chest, mesh("sh_bearing", func(): return G.tube_y([[-0.018, 0.092, 0.092], [-0.01, 0.097, 0.097], [0.01, 0.097, 0.097], [0.018, 0.092, 0.092]], 32, false, false)), grey, Vector3(0, 0.415, side * 0.252), Vector3(PI * 0.5, 0, 0))
		var sh := Node3D.new()
		sh.position = Vector3(0, 0.41, side * 0.29)
		chest.add_child(sh)
		add(sh, mesh("shoulder_cap", func(): return G.tube_y([[-0.02, 0.1, 0.1], [0.03, 0.098, 0.098], [0.07, 0.078, 0.08], [0.095, 0.04, 0.045], [0.102, 0.0, 0.0]], 28, true, false)), white, Vector3(0, 0.0, side * -0.012))
		add(sh, mesh("upper_arm", func(): return G.tube_y([
			[0.02, 0.08, 0.08], [-0.05, 0.085, 0.084], [-0.14, 0.079, 0.077], [-0.23, 0.07, 0.068], [-0.28, 0.066, 0.064]], 24)), suit)
		add(sh, torus(0.083, 0.01), orange if side > 0 else blue, Vector3(0, -0.1, 0))
		var el := Node3D.new()
		el.position = Vector3(0, -0.27, 0)
		sh.add_child(el)
		for i in 3:
			add(el, torus(0.066, 0.012, 24, 8), suit_dk, Vector3(0, 0.015 - i * 0.026, 0))
		add(el, mesh("forearm", func(): return G.tube_y([
			[0.0, 0.068, 0.066], [-0.07, 0.071, 0.069], [-0.15, 0.063, 0.06], [-0.22, 0.056, 0.054], [-0.25, 0.055, 0.053]], 24)), suit)
		add(el, torus(0.06, 0.013), grey, Vector3(0, -0.235, 0))
		add(el, torus(0.061, 0.005), orange, Vector3(0, -0.25, 0))
		# Arm-Display (Checkliste) am linken Unterarm
		if side < 0:
			add(el, mesh("wrist_pad", func(): return G.rounded_box(Vector3(0.05, 0.085, 0.03), 0.01)), dkmet, Vector3(0.0, -0.14, -0.065))
			add(el, mesh("wrist_screen", func(): return G.rounded_box(Vector3(0.04, 0.065, 0.004), 0.003)), glow(Color(0.35, 0.9, 1.0), 1.6), Vector3(0.0, -0.14, -0.081))
		var hand := Node3D.new()
		hand.position = Vector3(0, -0.27, 0)
		el.add_child(hand)
		_glove(hand, side)
		p["sh_%d" % side] = sh
		p["el_%d" % side] = el
		p["hand_%d" % side] = hand

	# ---------- Hals & Helm ----------
	add(chest, torus(0.128, 0.022, 40, 14), grey, Vector3(0.0, 0.535, 0))
	add(chest, torus(0.134, 0.007, 40, 8), orange, Vector3(0.0, 0.552, 0))
	var helmet := Node3D.new()
	helmet.position = Vector3(0.02, 0.68, 0)
	chest.add_child(helmet)
	p["helmet"] = helmet
	var hs := Node3D.new()
	hs.rotation = Vector3(0, 0, -0.2)     # Visier leicht nach unten geneigt
	helmet.add_child(hs)
	add(hs, mesh("helm_shell", func(): return G.sphere_x(0.186, 1.0, PI, 18, 48)), white)
	add(hs, mesh("helm_visor", func(): return G.sphere_x(0.181, 0.0, 1.05, 14, 48)), visor_mat())
	add(hs, torus(0.155, 0.011, 48, 10), grey, Vector3(0.186 * cos(1.0) - 0.004, 0, 0), Vector3(0, 0, PI * 0.5))
	# Sonnenblende-Kante oben
	add(hs, mesh("helm_brow", func(): return G.tube_path(_arc(0.19, 1.04, -1.25, 1.25, 16), 0.014, 8)), white)
	# Seitenmodule: Lampen + Kamera
	for side in [-1, 1]:
		var mod := Node3D.new()
		mod.position = Vector3(0.02, 0.07, side * 0.178)
		hs.add_child(mod)
		add(mod, mesh("helm_mod", func(): return G.rounded_box(Vector3(0.1, 0.05, 0.035), 0.014)), shell(Color(0.6, 0.62, 0.65), 0.35))
		add(mod, mesh("helm_lens", func(): return G.tube_x([[0.0, 0.015, 0.012], [0.012, 0.015, 0.012]], 16)), glow(Color(1.0, 0.96, 0.85), 2.6), Vector3(0.05, 0.0, 0))
		add(mod, mesh("helm_lens2", func(): return G.tube_x([[0.0, 0.009, 0.008], [0.008, 0.009, 0.008]], 12)), dkmet, Vector3(0.05, 0.0, side * 0.0))
		add(hs, mesh("helm_ear", func(): return G.tube_y([[0.0, 0.05, 0.05], [0.018, 0.045, 0.045]], 24)), shell(Color(0.55, 0.57, 0.6), 0.4), Vector3(-0.04, -0.02, side * 0.183), Vector3(PI * 0.5 * side, 0, 0))
	add(hs, mesh("helm_antenna", func(): return G.tube_path(G.bezier(Vector3(-0.1, 0.13, -0.08), Vector3(-0.14, 0.22, -0.09), Vector3(-0.17, 0.3, -0.1), Vector3(-0.2, 0.36, -0.1), 8), 0.004, 6)), grey)
	var lamp_light := SpotLight3D.new()
	lamp_light.position = Vector3(0.12, 0.08, 0)
	lamp_light.rotation = Vector3(0, -PI * 0.5, -0.35)
	lamp_light.spot_range = 12.0
	lamp_light.spot_angle = 42.0
	lamp_light.light_energy = 0.0
	lamp_light.light_color = Color(1.0, 0.95, 0.85)
	helmet.add_child(lamp_light)
	p["lamp"] = lamp_light
	r.scale = Vector3(1.05, 1.05, 1.05)
	return p


## Bogen über den Helm (Krempe der Sonnenblende)
static func _arc(rad: float, th: float, a0: float, a1: float, n: int) -> Array:
	var out := []
	for i in n + 1:
		var a := lerpf(a0, a1, float(i) / n)
		out.append(Vector3(cos(th) * rad, sin(th) * rad * cos(a), sin(th) * rad * sin(a)))
	return out


## Handschuh: hängt nach -Y, Daumen nach vorn (+X), Handfläche zur Körpermitte
static func _glove(hand: Node3D, side: int) -> void:
	var glove := fabric(Color(0.5, 0.51, 0.53))
	var grip := rubber(Color(0.16, 0.16, 0.17))
	add(hand, mesh("cuff", func(): return G.tube_y([[0.035, 0.06, 0.058], [-0.0, 0.062, 0.06], [-0.025, 0.054, 0.048]], 20)), glove)
	add(hand, mesh("palm", func(): return G.rounded_box(Vector3(0.085, 0.085, 0.042), 0.018, 3.0)), glove, Vector3(0.005, -0.065, 0))
	add(hand, mesh("glove_back", func(): return G.rounded_box(Vector3(0.07, 0.06, 0.01), 0.005)), shell(Color(0.85, 0.86, 0.87), 0.4), Vector3(0.005, -0.06, side * 0.022))
	add(hand, mesh("palm_grip", func(): return G.rounded_box(Vector3(0.07, 0.06, 0.008), 0.004)), grip, Vector3(0.005, -0.065, -side * 0.021))
	for i in 4:
		var f := Node3D.new()
		f.position = Vector3(-0.03 + i * 0.02, -0.1, 0.0)
		f.rotation = Vector3(side * 0.35, 0, 0)
		hand.add_child(f)
		var ln: float = [0.05, 0.062, 0.058, 0.046][i]
		add(f, capsule(0.0115, ln), glove, Vector3(0, -ln * 0.4, 0))
		var tip := Node3D.new()
		tip.position = Vector3(0, -ln * 0.78, 0)
		tip.rotation = Vector3(side * 0.55, 0, 0)
		f.add_child(tip)
		add(tip, capsule(0.011, ln * 0.7), glove, Vector3(0, -ln * 0.28, 0))
	var th := Node3D.new()
	th.position = Vector3(0.042, -0.05, -side * 0.01)
	th.rotation = Vector3(side * 0.4, 0, 0.55)
	hand.add_child(th)
	add(th, capsule(0.013, 0.06), glove, Vector3(0, -0.026, 0))

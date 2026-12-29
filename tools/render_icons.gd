extends SceneTree
## Rendert ALLE Inventar-Symbole aus den echten 3D-Modellen des Spiels.
## Aufruf (Vulkan nötig, auch Software-Vulkan):
##   godot --rendering-driver vulkan --path . -s tools/render_icons.gd -- <Ausgabeordner> [id,id,…]
##   python3 tools/crop_icons.py <Ausgabeordner>
## Nach Änderungen an Modellen einfach erneut ausführen.

const SIZE := 640
var cam: Camera3D


func _init() -> void:
	await process_frame
	var a := OS.get_cmdline_user_args()
	var out: String = a[0]
	DirAccess.make_dir_recursive_absolute(out)
	var data = get_root().get_node("Data")
	data.set_scale(4)                   # heutige Gebäudemaße
	var ids: Array = Array(a[1].split(",")) if a.size() > 1 else data.items.keys()
	var vp := SubViewport.new()
	vp.size = Vector2i(SIZE, SIZE)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(vp)
	var world := Node3D.new()
	vp.add_child(world)
	_light(world)
	cam = Camera3D.new()
	cam.fov = 18.0
	world.add_child(cam)
	cam.current = true
	for id in ids:
		var n := _model(id)
		world.add_child(n)
		for c in n.find_children("*", "", true, false):
			if c is CPUParticles3D or c is GPUParticles3D or c is Sprite3D or c is Label3D or c is Light3D:
				c.visible = false
		_frame(n, _dir(id), {"machine_gun": -0.62, "pistol": -0.2, "shotgun": -0.62, "laser_rifle": -0.62, "rocket_launcher": -0.62}.get(id, 0.0))
		for i in 4:
			await process_frame
		var img := vp.get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		img.save_png("%s/%s.png" % [out, id])
		print("ICON ", id)
		world.remove_child(n)
		n.free()
	load("res://scripts/view3d/bake.gd").clear()
	quit()


func _light(world: Node3D) -> void:
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.62, 0.72, 0.86)
	sm.sky_horizon_color = Color(0.92, 0.94, 0.96)
	sm.ground_bottom_color = Color(0.34, 0.35, 0.38)
	sm.ground_horizon_color = Color(0.8, 0.82, 0.84)
	var sky := Sky.new()
	sky.sky_material = sm
	var env := Environment.new()
	env.sky = sky
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 1.0
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 4.0
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)
	# Hauptlicht von links oben, kühles Gegenlicht für klare Umrisse auf dunklem Grund
	for q in [[Vector3(0.4, 1.6, 1.7), 1.5, Color(1.0, 0.97, 0.92), true], [Vector3(1.0, 0.5, -1.6), 1.2, Color(0.75, 0.87, 1.0), false], [Vector3(-1.8, 0.7, -0.4), 1.0, Color(0.8, 0.9, 1.0), false]]:
		var l := DirectionalLight3D.new()
		l.look_at_from_position(q[0], Vector3.ZERO)
		l.light_energy = q[1]
		l.light_color = q[2]
		l.shadow_enabled = q[3]
		l.light_specular = 0.6
		l.directional_shadow_max_distance = 60.0
		world.add_child(l)


## Blickrichtung (vom Modell zur Kamera)
func _dir(id: String) -> Vector3:
	match id:
		"pistol", "machine_gun": return Vector3(1.0, 0.22, 0.22)
		"night_vision", "nav_computer": return Vector3(0.55, 0.55, 1.25)
		"exoskeleton": return Vector3(0.7, 0.35, 1.2)
		"jetpack", "jetpack_2", "jetpack_3": return Vector3(-0.62, 0.42, -1.2)
		"ship": return Vector3(0.75, 0.62, 1.2)
		"solar_panel": return Vector3(1.25, 0.75, 0.85)
		"water", "crude_oil", "petroleum", "steam", "bio_spirit": return Vector3(0.3, 0.25, 1.0)
		"belt", "fast_belt", "express_belt", "hyper_belt", "splitter", "fast_splitter", "express_splitter", "hyper_splitter": return Vector3(0.8, 1.15, 1.2)
		"underground_belt", "fast_underground_belt", "express_underground_belt", "hyper_underground_belt": return Vector3(-0.85, 0.75, 1.1)
		"teleport_belt": return Vector3(1.25, 0.62, 0.9)
		"pumpjack", "wall": return Vector3(0.6, 0.55, 1.3)
		"speed_module", "speed_module_2", "speed_module_3", "efficiency_module", "efficiency_module_2", "efficiency_module_3", "productivity_module", "productivity_module_2", "productivity_module_3": return Vector3(0.25, 1.5, 0.95)
		"brush_cutter": return Vector3(0.25, 0.55, 1.3)
	return Vector3(1.0, 0.8, 1.2)


func _model(id: String) -> Node3D:
	var mo = load("res://scripts/view3d/models.gd")
	var data = get_root().get_node("Data")
	if id in ["pistol", "machine_gun", "shotgun", "laser_rifle", "rocket_launcher"]:
		return mo.gun(id)["root"]
	if id.begins_with("jetpack"):
		return load("res://scripts/view3d/jetpack3d.gd").build(3 if id.ends_with("3") else 2 if id.ends_with("2") else 1)["root"]
	if id in ["rail_train", "rail_wagon", "truck", "cargo_drone"]:
		var fz: Dictionary = load("res://scripts/view3d/pack6.gd").fahrzeug({"rail_train": "lok", "rail_wagon": "wagen", "truck": "lkw", "cargo_drone": "drohne"}[id])
		if id != "rail_train":
			fz["lack"].albedo_color = Color(0.80, 0.30, 0.05) if id == "rail_wagon" else Color(0.07, 0.28, 0.48)
		return fz["root"]
	if id == "build_drone":
		var bn := Node3D.new()
		load("res://scripts/view3d/pack7.gd").baudrohne(bn, {})
		return bn
	if id in ["survey_bot", "survey_bot_mk2"]:
		return load("res://scripts/view3d/hazard_models.gd").bot(id == "survey_bot_mk2")["root"]
	if id == "bus":
		var bs := Node3D.new()
		load("res://scripts/view3d/pack11.gd").bus(bs, {})
		return bs
	if data.is_flat_belt(id):
		var n := Node3D.new()
		var mi := MeshInstance3D.new()
		mi.mesh = load("res://scripts/view3d/pack4.gd").belt_mesh(data.tier(id), false, false)
		n.add_child(mi)
		return n
	if data.buildings.has(id):
		var p: Dictionary = mo.build(id)
		if p.has("glow_mat"):
			p["glow_mat"].emission_energy_multiplier = 1.6
		if p.has("arc_mat"):
			p["arc_mat"].emission_energy_multiplier = 5.0
		if p.has("disc_mat"):
			p["disc_mat"].set_shader_parameter("an", 1.0)
			p["disc_mat"].set_shader_parameter("blitz", 0.4)
		if p.has("l1"):
			# Greifarm in Arbeitshaltung: leicht angehoben, Greifer offen
			var al: float = p["l1"]
			p["turret"].rotation.y = 0.35
			p["shoulder"].rotation.z = 1.05
			p["elbow"].rotation.z = -1.45 if al < 0.6 else -1.25
			p["wrist"].rotation.z = 0.40 if al < 0.6 else 0.20
		if p.has("lamp") and id == "rover":
			p["lamp"].emission_energy_multiplier = 0.6
		if p.has("arms"):
			p["arms"][1].visible = false
			p["arms"][3].visible = false
		if p.has("fluid_mat"):
			p["fluid_mat"].albedo_color = Color(0.2, 0.55, 0.95)
		if id == "ship":
			for k in ["fires", "smokes", "exhaust", "debris"]:
				for x in p.get(k, []):
					x.visible = false
			for k in ["scorch", "light"]:
				if p.has(k):
					p[k].visible = false
		return p["root"]
	var h := Node3D.new()
	var m := MeshInstance3D.new()
	m.mesh = load("res://scripts/view3d/items3d.gd").mesh(id)
	h.add_child(m)
	return h


## Kamera so setzen, dass alle Eckpunkte knapp ins Bild passen
func _frame(n: Node3D, dir: Vector3, roll := 0.0) -> void:
	var pts := PackedVector3Array()
	for v in n.find_children("*", "MeshInstance3D", true, false):
		if v.mesh == null or not v.is_visible_in_tree():
			continue
		for s in v.mesh.get_surface_count():
			var a: PackedVector3Array = v.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
			for i in range(0, a.size(), 3):
				pts.append(v.global_transform * a[i])
	# schmale Waffen diagonal stellen, damit sie das Feld ausfüllen
	var b := Basis.looking_at(-dir.normalized()) * Basis(Vector3.BACK, roll)
	var lo := Vector3.INF
	var hi := -Vector3.INF
	for p in pts:
		var q := p * b
		lo = lo.min(q)
		hi = hi.max(q)
	var c := b * ((lo + hi) * 0.5)
	var half := maxf(hi.x - lo.x, hi.y - lo.y) * 0.5
	var dist := half / tan(deg_to_rad(cam.fov * 0.5)) * 1.06 + (hi.z - lo.z) * 0.5
	cam.basis = b
	cam.position = c + dir.normalized() * dist
	cam.near = maxf(0.01, dist * 0.2)
	cam.far = dist * 3.0

extends SceneTree
## Rendert die AURORA von oben für Menü und Intro (assets/story/ship.png, ship_wreck.png):
## godot --path . --rendering-driver vulkan --rendering-method forward_plus -s tools/render_story_ship.gd -- <ordner>

func _init() -> void:
	await process_frame
	var out: String = OS.get_cmdline_user_args()[0]
	var vp := SubViewport.new()
	vp.size = Vector2i(1536, 1024)
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(vp)
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.45, 0.5, 0.6)
	sm.sky_horizon_color = Color(0.7, 0.7, 0.72)
	sky.sky_material = sm
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 6.0
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.look_at_from_position(Vector3(1.0, 2.0, -1.6), Vector3.ZERO)
	sun.shadow_enabled = true
	sun.light_energy = 0.95
	sun.light_specular = 0.4
	vp.add_child(sun)
	var p := {}
	var r := Node3D.new()
	vp.add_child(r)
	load("res://scripts/view3d/aurora.gd").build(r, p)
	for e in p["exhaust"]:
		e.visible = false
	for n in r.get_children():
		n.visible = n == p["body"]        # ohne Fahrwerk
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 3.95
	cam.position = Vector3(-0.15, 8, 0)
	cam.rotation = Vector3(-PI * 0.5, 0, 0)
	vp.add_child(cam)
	cam.current = true
	for w in [["ship", 0.0], ["ship_wreck", 0.8]]:
		p["hull_mat"].set_shader_parameter("damage", w[1])
		for i in 8:
			await process_frame
		var im := vp.get_texture().get_image()
		im.convert(Image.FORMAT_RGBA8)
		im.fix_alpha_edges()
		im.resize(768, 512, Image.INTERPOLATE_LANCZOS)
		im.save_png("%s/%s.png" % [out, w[0]])
	quit()

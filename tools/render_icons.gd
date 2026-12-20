extends SceneTree
## Rendert Gegenstands-Icons aus den 3D-Modellen.
## godot --path . -s tools/render_icons.gd -- splitter radar ...
func _initialize():
	await process_frame
	var Models = load("res://scripts/view3d/models.gd")
	var types: Array = OS.get_cmdline_user_args()
	var vp := SubViewport.new()
	vp.size = Vector2i(192, 192)
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.msaa_3d = Viewport.MSAA_4X
	root.add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.78, 0.85)
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.95, 0.7, 0)
	sun.light_energy = 1.4
	vp.add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	vp.add_child(cam)
	for t in types:
		var p = Models.build(t)
		var r: Node3D = p["root"]
		if p.has("status"):
			p["status"].visible = false
		vp.add_child(r)
		var s: Vector2i = root.get_node("Data").building_size(t, 0)
		var ext := maxf(s.x, s.y)
		cam.size = ext * 1.1 + 0.3
		cam.position = Vector3(ext * 1.2, ext * 1.25 + 0.6, ext * 1.2)
		cam.look_at(Vector3(0, 0.35 * ext, 0))
		for i in 4:
			await process_frame
		var img := vp.get_texture().get_image()
		img.resize(64, 64, Image.INTERPOLATE_LANCZOS)
		img.save_png("res://assets/icons/%s.png" % t)
		print("icon ", t)
		r.queue_free()
		await process_frame
	quit()

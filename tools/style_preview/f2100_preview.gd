extends SceneTree
## Rendert alle F2100-Modelle isometrisch (wie die Vorlagen) nach /tmp/f2100_<id>.png



func _init() -> void:
	await process_frame
	var F = load("res://scripts/view3d/f2100.gd")
	var only := OS.get_environment("ONLY")
	for e in F.ALL:
		if only != "" and e[0] != only:
			continue
		var root := _scene()
		get_root().add_child(root)
		var model := Node3D.new()
		root.add_child(model)
		var p := {"root": model}
		F.new().call(e[0], model, p)
		# Kamera einpassen
		var aabb := _aabb(model)
		var cam: Camera3D = root.get_node("cam")
		var c := aabb.get_center()
		var dir := Vector3(1, 0.0, 1).normalized()
		var pitch := deg_to_rad(30.0)
		var off := Vector3(dir.x * cos(pitch), sin(pitch), dir.z * cos(pitch)) * 30.0
		cam.look_at_from_position(c + off, c)
		cam.size = maxf(aabb.size.length() * 0.92, 1.2)
		for i in 10:
			await process_frame
		get_root().get_viewport().get_texture().get_image().save_png("/tmp/f2100_%s.png" % e[0])
		root.queue_free()
		await process_frame
	quit()


func _aabb(n: Node) -> AABB:
	var out := AABB()
	var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var a: AABB = mi.global_transform * mi.get_aabb()
		if first:
			out = a
			first = false
		else:
			out = out.merge(a)
	return out


func _scene() -> Node3D:
	var r := Node3D.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.157, 0.172, 0.196)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.66, 0.74)
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05
	env.ssao_enabled = true
	env.ssao_intensity = 1.6
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_hdr_threshold = 1.0
	var we := WorldEnvironment.new()
	we.environment = env
	r.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.look_at_from_position(Vector3(-0.4, 1.4, 1.0), Vector3.ZERO)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 30.0
	r.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.look_at_from_position(Vector3(1.0, 0.6, -0.3), Vector3.ZERO)
	fill.light_energy = 0.35
	fill.light_color = Color(0.7, 0.8, 1.0)
	r.add_child(fill)
	var cam := Camera3D.new()
	cam.name = "cam"
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	r.add_child(cam)
	cam.current = true
	return r

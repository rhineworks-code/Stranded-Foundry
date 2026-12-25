extends Node3D
## Himmel, Wetter-Nässe, Nebel und die Luft der Landschaften (Schneetreiben, Asche, Sporen, Staub).

const M := preload("res://scripts/view3d/mat.gd")

var view = null
var world = null
var sky_mat: ShaderMaterial
var bio := Vector4.ZERO          # weiche Anteile an der Figur: Rost, Eis, Vulkan, Pilze
var wet := 0.0                   # 0 trocken … 1 nass
var _wet_set := -1.0
var _t := 0.0
var parts := {}
var splash: CPUParticles3D
var aurora := 0.0


func setup(v, w) -> void:
	view = v
	world = w
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = preload("res://scripts/view3d/planet_sky.gdshader")
	sky_mat.set_shader_parameter("noise_tex", Gfx.terrain("macro"))
	parts["snow"] = _drift(Color(0.95, 0.97, 1.0, 0.85), 0.055, 520, Vector3(0.8, -1.0, 0.35), 1.6, 0.5)
	parts["ash"] = _drift(Color(0.16, 0.15, 0.15, 0.8), 0.07, 320, Vector3(0.5, -0.6, 0.2), 0.8, 0.6)
	parts["ember"] = _drift(Color(3.2, 0.9, 0.12, 1.0), 0.035, 110, Vector3(0.3, 1.0, 0.1), 1.1, 0.9)
	parts["spore"] = _drift(Color(0.25, 1.9, 1.4, 0.9), 0.045, 200, Vector3(0.3, 0.25, 0.2), 0.35, 1.2)
	parts["grit"] = _drift(Color(0.80, 0.42, 0.20, 0.55), 0.045, 260, Vector3(1.0, 0.02, 0.3), 5.0, 0.4)
	splash = CPUParticles3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.10, 0.10)
	q.orientation = PlaneMesh.FACE_Y
	splash.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = M.tex("res://assets/fx/ring.png")
	m.albedo_color = Color(0.75, 0.82, 0.92, 0.45)
	m.vertex_color_use_as_albedo = true
	splash.material_override = m
	splash.amount = 380
	splash.lifetime = 0.45
	splash.local_coords = false
	splash.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	splash.emission_box_extents = Vector3(13, 0, 13)
	splash.gravity = Vector3.ZERO
	var c := Curve.new()
	c.add_point(Vector2(0, 0.2))
	c.add_point(Vector2(1, 1.6))
	splash.scale_amount_curve = c
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	splash.color_ramp = g
	splash.emitting = false
	splash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(splash)


func _drift(col: Color, sz: float, n: int, dir: Vector3, speed: float, turb: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(sz, sz)
	p.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = Gfx.soft
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	p.material_override = m
	p.amount = n
	p.lifetime = 5.0
	p.preprocess = 4.0
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.direction = dir.normalized()
	p.spread = 25.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = speed * 0.5
	p.initial_velocity_max = speed * 1.3
	p.tangential_accel_min = -turb
	p.tangential_accel_max = turb
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.5
	p.color = col
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0))
	g.add_point(0.2, Color(1, 1, 1, 1))
	g.add_point(0.8, Color(1, 1, 1, 1))
	g.set_color(g.get_point_count() - 1, Color(1, 1, 1, 0))
	p.color_ramp = g
	p.emitting = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	return p


var drin := false            # Ich-Ansicht unter einem Hallendach


func on_new_world() -> void:
	wet = 0.0
	bio = Vector4.ZERO
	if world.gen >= 3:
		bio = _bio_at(view.main.player_pos / 32.0)


func _bio_at(p: Vector2) -> Vector4:
	var v := Vector4.ZERO
	for o in [Vector2.ZERO, Vector2(7, 0), Vector2(-7, 0), Vector2(0, 7), Vector2(0, -7)]:
		var k: int = world.biome_at(Vector2i((p + o).floor()))
		if k > 0:
			v[k - 1] += 0.2
	return v


## nach Tageslicht und Wetter aufrufen
func update(dt: float, day: float, fp: bool, center: Vector3) -> void:
	_t += dt
	var hz = world.hz
	var env: Environment = view.env
	var sun: DirectionalLight3D = view.sun
	var cave: float = view.mv.cave_k
	var wk: float = hz.weather_k
	if world.gen >= 3:
		bio = bio.lerp(_bio_at(view.main.player_pos / 32.0), minf(1.0, dt * 0.7))
	var raining: bool = hz.weather in ["rain", "storm"] and wk > 0.25
	var cold := bio.y > 0.5
	wet = move_toward(wet, 1.0 if raining and not cold else 0.0, dt * (0.10 if raining else 0.022))
	if absf(wet - _wet_set) > 0.03 or (wet == 0.0 and _wet_set != 0.0):
		_apply_wet()
	# ---- Dämmerung: warmes, flaches Licht
	var dusk := clampf(1.0 - absf(day - 0.45) * 2.4, 0.0, 1.0) if Settings.day_night else 0.0
	sun.light_color = sun.light_color.lerp(Color(1.0, 0.58, 0.32), dusk * 0.75)
	var ph: float = fmod(world.time, world.DAY_LENGTH) / world.DAY_LENGTH
	# ---- Bodennebel am Morgen
	var mist := smoothstep(0.62, 0.70, ph) * smoothstep(0.90, 0.78, ph) * (1.0 - bio.x) * (1.0 - bio.z) * (1.0 - cave)
	mist = maxf(mist, wet * 0.25 * (1.0 - cave))
	mist = maxf(mist, bio.w * 0.55 * (1.0 - cave))
	env.fog_height = view.gy(center.x, center.z) + 1.1
	env.fog_height_density = mist * (0.34 if fp else 0.12)
	if mist > 0.01:
		env.fog_light_color = env.fog_light_color.lerp(Color(0.74, 0.78, 0.84) * lerpf(0.25, 1.0, day), mist * 0.5)
	# ---- Luft der Landschaften
	var out := 1.0 - cave
	if bio.x > 0.02:
		env.fog_light_color = env.fog_light_color.lerp(Color(0.86, 0.50, 0.28) * lerpf(0.15, 1.0, day), bio.x * 0.7 * out)
		env.fog_density += bio.x * 0.0045 * out
		sun.light_color = sun.light_color.lerp(Color(1.0, 0.84, 0.64), bio.x * 0.5)
	if bio.y > 0.02:
		env.fog_light_color = env.fog_light_color.lerp(Color(0.72, 0.82, 0.94) * lerpf(0.22, 1.0, day), bio.y * 0.7 * out)
		env.fog_density += bio.y * 0.0035 * out
		sun.light_energy *= lerpf(1.0, 0.86, bio.y)
	if bio.z > 0.02:
		env.fog_light_color = env.fog_light_color.lerp(Color(0.34, 0.16, 0.11) * lerpf(0.45, 1.0, day), bio.z * 0.8 * out)
		env.fog_density += bio.z * 0.0065 * out
		sun.light_energy *= lerpf(1.0, 0.72, bio.z)
		sun.light_color = sun.light_color.lerp(Color(1.0, 0.70, 0.50), bio.z * 0.5)
		env.ambient_light_color = env.ambient_light_color.lerp(Color(0.72, 0.46, 0.38), bio.z * 0.45)
	if bio.w > 0.02:
		env.fog_light_color = env.fog_light_color.lerp(Color(0.34, 0.46, 0.66) * lerpf(0.22, 1.0, day), bio.w * 0.75 * out)
		env.fog_density += bio.w * 0.0045 * out
		sun.light_energy *= lerpf(1.0, 0.78, bio.w)
		env.ambient_light_color = env.ambient_light_color.lerp(Color(0.46, 0.56, 0.86), bio.w * 0.5)
	# ---- Teilchen; unter einem Hallendach bleibt es trocken
	drin = fp and not world.bau.list.is_empty() and world.bau.roof_over(Vector2i(floori(center.x), floori(center.z)), view.main.foot_y) < INF
	var gh: float = view.gy(center.x, center.z)
	var span := Vector3(16, 3.5, 16) if fp else Vector3(30, 5, 26)
	for k in parts:
		var p: CPUParticles3D = parts[k]
		var a: float = {"snow": bio.y, "ash": bio.z, "ember": bio.z, "spore": bio.w, "grit": bio.x}[k]
		if k == "snow" and hz.weather in ["rain", "storm"]:
			a *= 1.0 + wk
		p.emitting = a > 0.35 and cave < 0.4
		p.visible = cave < 0.6 and not drin
		if p.emitting:
			p.emission_box_extents = span
			p.position = Vector3(center.x, gh + (4.5 if k in ["snow", "ash"] else 1.8), center.z)
	splash.emitting = raining and not cold and cave < 0.3 and bio.z < 0.5 and not drin
	splash.position = Vector3(center.x, gh + 0.03, center.z)
	view.hv.rain.visible = not cold and cave < 0.5 and not drin
	# ---- Polarlicht: in manchen Nächten, im Eis immer
	var night_no := int(world.time / world.DAY_LENGTH + 0.5)
	var want := 1.0 if world._hash(night_no, 5, 77 + world.seed_value % 97) % 100 < 45 else 0.0
	want = maxf(want, bio.y) * (1.0 - wk)
	aurora = move_toward(aurora, want, dt * 0.05)
	var night := 1.0 - day
	if aurora * night > 0.05:
		# auch von oben sichtbar: grünlicher Schimmer wandert über das Land
		var s := 0.5 + 0.5 * sin(_t * 0.31) * sin(_t * 0.13 + 1.0)
		sun.light_color = sun.light_color.lerp(Color(0.42, 1.0, 0.66).lerp(Color(0.74, 0.5, 1.0), s * 0.5), aurora * night * (0.22 + 0.25 * s))
	# ---- Himmel
	var top := Vector3(0.012, 0.018, 0.050).lerp(Vector3(0.085, 0.195, 0.44), day)
	var hor := Vector3(0.040, 0.055, 0.105).lerp(Vector3(0.42, 0.52, 0.62), day)
	var tint := [Vector3(0.62, 0.32, 0.15), Vector3(0.50, 0.62, 0.74), Vector3(0.26, 0.12, 0.08), Vector3(0.24, 0.32, 0.50)]
	for i in 4:
		if bio[i] > 0.01:
			hor = hor.lerp(tint[i] * lerpf(0.10, 1.0, day), bio[i] * 0.65)
			top = top.lerp(tint[i] * lerpf(0.06, 0.45, day), bio[i] * 0.35)
	var cover: float = {"storm": 0.95, "rain": 0.80, "sandstorm": 0.75, "meteors": 0.25}.get(hz.weather, 0.0) * wk
	var grey := Vector3(0.16, 0.18, 0.21) * lerpf(0.12, 1.0, day)
	if hz.weather == "sandstorm":
		grey = Vector3(0.46, 0.32, 0.18) * lerpf(0.12, 1.0, day)
	hor = hor.lerp(grey * 1.5, cover * 0.8)
	top = top.lerp(grey, cover * 0.85)
	sky_mat.set_shader_parameter("top", top)
	sky_mat.set_shader_parameter("horizon", hor)
	sky_mat.set_shader_parameter("ground", hor * 0.25)
	sky_mat.set_shader_parameter("sun_dir", sun.global_transform.basis.z)
	sky_mat.set_shader_parameter("sun_col", Vector3(sun.light_color.r, sun.light_color.g, sun.light_color.b))
	sky_mat.set_shader_parameter("day", day)
	sky_mat.set_shader_parameter("dusk", dusk * (1.0 - cover))
	sky_mat.set_shader_parameter("cover", cover)
	sky_mat.set_shader_parameter("aurora", aurora)
	sky_mat.set_shader_parameter("t", fmod(_t, 3600.0))


## Nässe: Boden (Pfützen) und alle Metall- und Lackflächen glänzen
func _apply_wet() -> void:
	_wet_set = wet
	view.terrain_mat.set_shader_parameter("rain_wet", wet)
	for k in M._cache:
		var m = M._cache[k]
		if m is StandardMaterial3D and m.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED:
			if not m.has_meta("dry"):
				if wet <= 0.0:
					continue
				m.set_meta("dry", m.roughness)
			var r: float = m.get_meta("dry")
			m.roughness = lerpf(r, minf(r, 0.10 + r * 0.32), wet)

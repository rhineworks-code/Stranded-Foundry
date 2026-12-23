extends Node3D
## 3D-Bühne des Intros: AURORA im All, Asteroidenfeld, Planet, Wiedereintritt und Absturzort.
## Wird von intro.gd mit update(t, dt) gesteuert (Zeitachse in Sekunden).

const G := preload("res://scripts/view3d/meshgen.gd")
const M := preload("res://scripts/view3d/mat.gd")
const Nature := preload("res://scripts/view3d/nature.gd")
const Flora := preload("res://scripts/view3d/flora.gd")
const Aurora := preload("res://scripts/view3d/aurora.gd")
const HullMesh := preload("res://assets/models/aurora_hull.res")

const PLANET_R := 900.0
const HITS := [[9.2, Vector3(-0.9, 0.42, 0.35)], [10.6, Vector3(-2.35, 0.3, 0.42)], [12.0, Vector3(0.6, 0.25, 0.42)]]

var cam: Camera3D
var env: Environment
var space_env: Environment
var site_env: Environment
var sky_mat: ShaderMaterial
var site_sky: ShaderMaterial
var sun: DirectionalLight3D
var rim: DirectionalLight3D
var space: Node3D
var site: Node3D
var ship: Node3D                 # Lage der Fähre
var parts := {}
var plumes: Array = []
var engine_light: OmniLight3D
var planet: MeshInstance3D
var planet_mat: ShaderMaterial
var atmo: MeshInstance3D
var atmo_mat: ShaderMaterial
var plasma: Array = []
var heat_light: OmniLight3D
var wake: CPUParticles3D
var rocks: Array = []            # {mm, pos[], rot[], ax[], spd[], scl[]}
var strikers: Array = []
var blasts: Array = []
var trails: Array = []
var dust: CPUParticles3D
var site_parts := {}
var site_cam_t := 0.0
var fire_lights: Array = []
var wreck: Node3D
var crash = null                 # crash.gd: Erwachen, Ausstieg, Scan
var _fire_fx: Array = []
var shake := 0.0
var flash := 0.0
var sun_dir := Vector3(0.78, 0.42, 0.46).normalized()
var rng := RandomNumberGenerator.new()
var low := false
var mode := ""
var site_only := false            # Hauptmenü: nur die Absturzstelle, ohne Weltraum und Cockpit


func _ready() -> void:
	rng.seed = 77
	low = Settings.quality <= 0
	cam = Camera3D.new()
	cam.far = 6000.0
	cam.near = 0.05
	add_child(cam)
	cam.current = true
	_build_env()
	space = Node3D.new()
	add_child(space)
	if site_only:
		site = Node3D.new()
		add_child(site)
		_build_site()
		_set_mode("site")
		return
	_build_ship()
	_build_planet()
	_build_rocks()
	_build_dust()
	for h in HITS:
		blasts.append(_build_blast(h[1]))
	site = Node3D.new()
	site.visible = false
	add_child(site)
	_build_site()
	_set_mode("space")


# ---------------------------------------------------------------- Licht und Himmel
func _base_env() -> Environment:
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.tonemap_white = 7.0
	e.glow_enabled = true
	e.glow_intensity = 0.75
	e.glow_bloom = 0.06
	e.glow_hdr_threshold = 1.05
	e.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT if false else Environment.GLOW_BLEND_MODE_ADDITIVE
	e.ssao_enabled = Settings.quality >= 2
	e.ssao_radius = 0.6
	return e


func _sky(site_mode: float, dir: Vector3) -> Array:
	var m := ShaderMaterial.new()
	m.shader = preload("res://scripts/intro/space_sky.gdshader")
	m.set_shader_parameter("nebula", load("res://assets/intro/nebula.jpg"))
	m.set_shader_parameter("sun_dir", dir)
	m.set_shader_parameter("site", site_mode)
	var s := Sky.new()
	s.sky_material = m
	s.radiance_size = Sky.RADIANCE_SIZE_128
	s.process_mode = Sky.PROCESS_MODE_QUALITY
	return [s, m]


func _build_env() -> void:
	space_env = _base_env()
	var a := _sky(0.0, sun_dir)
	space_env.sky = a[0]
	sky_mat = a[1]
	space_env.ambient_light_energy = 0.6
	site_env = _base_env()
	a = _sky(1.0, SITE_SUN)
	site_env.sky = a[0]
	site_sky = a[1]
	site_env.ambient_light_energy = 1.6 if Settings.is_compat() else 2.3
	site_env.tonemap_exposure = 1.0 if Settings.is_compat() else 1.25
	site_env.fog_enabled = true
	site_env.fog_light_color = Color(0.40, 0.29, 0.36)
	site_env.fog_density = 0.0055
	site_env.fog_sky_affect = 0.12
	site_env.fog_sun_scatter = 0.25
	if Settings.quality >= 3 and not Settings.is_compat():
		site_env.volumetric_fog_enabled = true
		site_env.volumetric_fog_density = 0.010
		site_env.volumetric_fog_albedo = Color(0.85, 0.75, 0.7)
		site_env.volumetric_fog_length = 60.0
	var we := WorldEnvironment.new()
	we.environment = space_env
	add_child(we)
	set_meta("we", we)
	sun = DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.94, 0.86)
	sun.light_specular = 0.6
	sun.shadow_enabled = Settings.shadows > 0
	sun.directional_shadow_max_distance = 32.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.shadow_blur = 1.2
	add_child(sun)
	rim = DirectionalLight3D.new()
	rim.light_color = Color(0.55, 0.68, 1.0)
	rim.light_specular = 0.3
	add_child(rim)


const SITE_SUN := Vector3(0.93, 0.115, -0.36)

func _set_mode(m: String) -> void:
	if mode == m:
		return
	mode = m
	var we: WorldEnvironment = get_meta("we")
	space.visible = m == "space"
	site.visible = m == "site"
	env = space_env if m == "space" else site_env
	we.environment = env
	if m == "space":
		sun.look_at_from_position(sun_dir, Vector3.ZERO)
		sun.light_energy = 1.25
		rim.look_at_from_position(Vector3(-0.8, 0.1, -0.5), Vector3.ZERO)
		rim.light_energy = 0.16
	else:
		sun.look_at_from_position(SITE_SUN, Vector3.ZERO)
		sun.light_color = Color(1.0, 0.56, 0.30)
		sun.light_energy = 2.3 if Settings.is_compat() else 3.4
		sun.directional_shadow_max_distance = 60.0
		rim.look_at_from_position(Vector3(-0.5, 0.7, 0.5), Vector3.ZERO)
		rim.light_color = Color(0.45, 0.58, 0.95)
		rim.light_energy = 0.22


# ---------------------------------------------------------------- AURORA
func _build_ship() -> void:
	ship = Node3D.new()
	space.add_child(ship)
	var r := Node3D.new()
	r.position.y = -0.85
	ship.add_child(r)
	Aurora.build(r, parts)
	for n in r.get_children():
		n.visible = n == parts["body"]            # Fahrwerk eingefahren
	for e in parts["exhaust"]:
		e.emitting = false
		e.visible = false
	# Triebwerksstrahlen
	var i := 0
	for e in [Vector3(-3.0, 0.16, 0), Vector3(-3.0, -0.1, -0.19), Vector3(-3.0, -0.1, 0.19)]:
		var mi := MeshInstance3D.new()
		mi.mesh = _plume_mesh()
		var m := ShaderMaterial.new()
		m.shader = preload("res://scripts/intro/plume.gdshader")
		m.set_shader_parameter("seed", float(i) * 2.1)
		mi.material_override = m
		mi.position = e
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.custom_aabb = AABB(Vector3(-4, -0.5, -0.5), Vector3(4.2, 1, 1))
		ship.add_child(mi)
		plumes.append(m)
		i += 1
	engine_light = M.light(ship, Vector3(-3.5, 0.1, 0), Color(0.45, 0.6, 1.0), 4.0)
	# Stoßfront beim Wiedereintritt
	for k in 2:
		var mi := MeshInstance3D.new()
		mi.mesh = HullMesh
		var m := ShaderMaterial.new()
		m.shader = preload("res://scripts/intro/plasma.gdshader")
		m.set_shader_parameter("noise_tex", load("res://assets/intro/nebula.jpg"))
		m.set_shader_parameter("grow", [0.03, 0.11][k])
		m.set_shader_parameter("drag", [0.35, 1.9][k])
		m.set_shader_parameter("soft", float(k))
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		mi.extra_cull_margin = 4.0
		ship.add_child(mi)
		plasma.append([mi, m, [1.0, 0.8][k]])
	heat_light = M.light(ship, Vector3(2.6, -0.9, 0), Color(1.0, 0.45, 0.14), 6.0)
	wake = _puffs(ship, Vector3(-1.0, 0, 0), 70 if not low else 30, 0.55, Vector2(0.5, 1.1), Vector2(0.7, 2.4), 9.0, Vector3(-1, 0.25, 0), 8.0,
		[[0.0, Color(1.0, 0.75, 0.4, 0.0)], [0.15, Color(1.0, 0.5, 0.16, 0.55)], [0.6, Color(0.9, 0.2, 0.05, 0.25)], [1.0, Color(0.4, 0.05, 0.02, 0.0)]], true)
	wake.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	wake.emission_box_extents = Vector3(1.6, 0.25, 1.1)


func _plume_mesh() -> ArrayMesh:
	var prof := []
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := 14
	var seg := 28
	for j in rows + 1:
		var t := float(j) / rows
		prof.append(Vector2(-t * 3.4, 0.135 * (1.0 + 0.75 * sin(minf(t * 2.2, 1.0) * PI * 0.5)) * (1.0 - pow(t, 2.4) * 0.8)))
	for j in rows + 1:
		for i in seg + 1:
			var a := i * TAU / seg
			var p: Vector2 = prof[j]
			st.set_uv(Vector2(float(i) / seg, float(j) / rows))
			st.set_normal(Vector3(0, cos(a), sin(a)))
			st.add_vertex(Vector3(p.x, cos(a) * p.y, sin(a) * p.y))
	for j in rows:
		for i in seg:
			var a := j * (seg + 1) + i
			for q in [a, a + 1, a + seg + 2, a, a + seg + 2, a + seg + 1]:
				st.add_index(q)
	return st.commit()


# ---------------------------------------------------------------- Partikel
func _puff_mat(add: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/intro/puff.png")
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.particles_anim_h_frames = 4
	m.particles_anim_v_frames = 4
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.disable_receive_shadows = true
	m.proximity_fade_enabled = not Settings.is_compat()
	m.proximity_fade_distance = 0.25
	if add:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.albedo_color = Color(1.35, 1.35, 1.35)
	return m


## Rauch- oder Feuerballen. ramp = [[Zeit, Farbe], ...], grow = Größe am Anfang/Ende
func _puffs(parent: Node3D, pos: Vector3, amount: int, life: float, size: Vector2, grow: Vector2, speed: float, dir: Vector3, spread: float, ramp: Array, add := false) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.position = pos
	var q := QuadMesh.new()
	p.mesh = q
	p.material_override = _puff_mat(add)
	p.amount = amount
	p.lifetime = life
	p.lifetime_randomness = 0.3
	p.local_coords = false
	p.direction = dir
	p.spread = spread
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = speed * 0.6
	p.initial_velocity_max = speed
	p.angle_min = -180.0 if add else -40.0
	p.angle_max = 180.0 if add else 40.0
	p.angular_velocity_min = -30.0
	p.angular_velocity_max = 30.0
	p.anim_offset_min = 0.0
	p.anim_offset_max = 1.0
	p.scale_amount_min = size.x
	p.scale_amount_max = size.y
	var c := Curve.new()
	c.max_value = maxf(grow.x, grow.y)
	c.add_point(Vector2(0, grow.x))
	c.add_point(Vector2(1, grow.y))
	p.scale_amount_curve = c
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(ramp.map(func(e): return e[0]))
	g.colors = PackedColorArray(ramp.map(func(e): return e[1]))
	p.color_ramp = g
	p.emitting = false
	p.draw_order = CPUParticles3D.DRAW_ORDER_VIEW_DEPTH if not add else CPUParticles3D.DRAW_ORDER_INDEX
	parent.add_child(p)
	return p


func _streaks(parent: Node3D, pos: Vector3, amount: int, life: float, speed: Vector2, col: Color, size: Vector2) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.position = pos
	var b := BoxMesh.new()
	b.size = Vector3(size.x, size.y, size.x)
	p.mesh = b
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(4.0, 4.0, 4.0)
	p.material_override = m
	p.particle_flag_align_y = true
	p.amount = amount
	p.lifetime = life
	p.lifetime_randomness = 0.5
	p.local_coords = false
	p.spread = 180.0
	p.gravity = Vector3(-9, 0, 0)
	p.initial_velocity_min = speed.x
	p.initial_velocity_max = speed.y
	var g := Gradient.new()
	g.set_color(0, Color(1, 0.95, 0.8, 1))
	g.set_color(1, Color(col.r, col.g * 0.4, col.b * 0.2, 0))
	g.add_point(0.4, col)
	p.color_ramp = g
	p.emitting = false
	parent.add_child(p)
	return p


func _build_blast(pos: Vector3) -> Dictionary:
	var k := 0.5 if low else 1.0
	var b := {}
	b["core"] = _puffs(ship, pos, int(17 * k), 0.7, Vector2(0.5, 1.15), Vector2(0.5, 2.0), 3.6, Vector3(0, 0.6, 0.8), 80.0,
		[[0.0, Color(1.0, 0.95, 0.8, 1.0)], [0.22, Color(1.0, 0.62, 0.2, 0.9)], [0.6, Color(0.85, 0.2, 0.04, 0.4)], [1.0, Color(0.2, 0.03, 0.01, 0.0)]], true)
	b["smoke"] = _puffs(ship, pos, int(30 * k), 2.3, Vector2(0.6, 1.3), Vector2(0.6, 3.0), 2.6, Vector3(-0.6, 0.5, 0.6), 75.0,
		[[0.0, Color(0.9, 0.5, 0.25, 0.0)], [0.12, Color(0.55, 0.32, 0.2, 0.75)], [0.35, Color(0.16, 0.15, 0.15, 0.7)], [1.0, Color(0.10, 0.10, 0.11, 0.0)]])
	b["smoke"].gravity = Vector3(-4.5, 0, 0)
	b["sparks"] = _streaks(ship, pos, int(130 * k), 1.1, Vector2(3, 13), Color(1.0, 0.55, 0.18), Vector2(0.012, 0.22))
	# Splitter des Asteroiden und Kacheln des Rumpfs
	var d := CPUParticles3D.new()
	d.position = pos
	d.mesh = G.boulder(Vector3(0.09, 0.07, 0.08), 3, 11, 0.05, 0.08, 5)
	d.material_override = M.stone(Color(0.55, 0.5, 0.46), 2.0)
	d.amount = int(34 * k)
	d.lifetime = 2.6
	d.local_coords = false
	d.spread = 180.0
	d.gravity = Vector3(-3, 0, 0)
	d.initial_velocity_min = 1.5
	d.initial_velocity_max = 6.5
	d.angular_velocity_min = -400.0
	d.angular_velocity_max = 400.0
	d.scale_amount_min = 0.3
	d.scale_amount_max = 1.7
	d.emitting = false
	ship.add_child(d)
	b["chunks"] = d
	for key in b:
		b[key].one_shot = true
		b[key].explosiveness = 0.92
	b["light"] = M.light(ship, pos + Vector3(0, 0.5, 0.7), Color(1.0, 0.6, 0.25), 9.0)
	b["t"] = -1.0
	# danach brennt die Stelle weiter
	var fire := _puffs(ship, pos, int(34 * k), 0.55, Vector2(0.24, 0.5), Vector2(1.0, 1.7), 5.0, Vector3(-1, 0.12, 0.06), 7.0,
		[[0.0, Color(1.0, 0.85, 0.5, 0.8)], [0.4, Color(1.0, 0.42, 0.1, 0.6)], [1.0, Color(0.5, 0.06, 0.0, 0.0)]], true)
	var tr := _puffs(ship, pos + Vector3(-0.4, 0, 0), int(80 * k), 2.2, Vector2(0.40, 0.7), Vector2(0.6, 3.4), 7.5, Vector3(-1, 0.05, 0.03), 4.0,
		[[0.0, Color(0.5, 0.3, 0.2, 0.0)], [0.08, Color(0.28, 0.23, 0.21, 0.5)], [0.35, Color(0.16, 0.15, 0.16, 0.22)], [1.0, Color(0.12, 0.12, 0.13, 0.0)]])
	b["trail"] = [fire, tr]
	return b


# ---------------------------------------------------------------- Planet, Asteroiden, Staub
func _build_planet() -> void:
	var s := SphereMesh.new()
	s.radius = PLANET_R
	s.height = PLANET_R * 2.0
	s.radial_segments = 256
	s.rings = 128
	planet = MeshInstance3D.new()
	planet.mesh = s
	planet_mat = ShaderMaterial.new()
	planet_mat.shader = preload("res://scripts/intro/planet.gdshader")
	planet_mat.set_shader_parameter("albedo_map", load("res://assets/intro/planet_albedo.jpg"))
	planet_mat.set_shader_parameter("data_map", load("res://assets/intro/planet_data.jpg"))
	planet_mat.set_shader_parameter("sun_dir", sun_dir)
	planet.material_override = planet_mat
	planet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	planet.visible = false
	space.add_child(planet)
	var a := SphereMesh.new()
	a.radius = PLANET_R * 1.09
	a.height = PLANET_R * 2.18
	a.radial_segments = 128
	a.rings = 64
	atmo = MeshInstance3D.new()
	atmo.mesh = a
	atmo_mat = ShaderMaterial.new()
	atmo_mat.shader = preload("res://scripts/intro/atmosphere.gdshader")
	atmo_mat.set_shader_parameter("radius", PLANET_R)
	atmo_mat.set_shader_parameter("sun_dir", sun_dir)
	atmo.material_override = atmo_mat
	atmo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	planet.add_child(atmo)


func _rock_mesh(sd: int, sub: int) -> ArrayMesh:
	# unregelmäßiger Brocken mit Kratern
	var rv := Vector3(1.0, 0.78, 0.88)
	var src := G.boulder(rv, sub, 22, 0.16, 0.22, sd)
	var mdt := MeshDataTool.new()
	mdt.create_from_surface(src, 0)
	var r := RandomNumberGenerator.new()
	r.seed = sd * 13
	var cr := []
	for i in 26:
		var d := Vector3(r.randfn(), r.randfn(), r.randfn()).normalized()
		cr.append([d, r.randf_range(0.07, 0.15) if i > 5 else r.randf_range(0.22, 0.42)])
	for i in mdt.get_vertex_count():
		var v := mdt.get_vertex(i)
		var d := v.normalized()
		var off := 0.0
		for c in cr:
			var q: float = d.distance_to(c[0]) / c[1]
			if q < 1.5:
				off += c[1] * (lerpf(-0.34, 0.0, smoothstep(0.35, 0.95, q)) + 0.10 * exp(-pow((q - 1.02) * 6.0, 2.0)))
		mdt.set_vertex(i, v * (1.0 + off))
	var out := ArrayMesh.new()
	mdt.commit_to_surface(out)
	var st := SurfaceTool.new()
	st.create_from(out, 0)
	st.generate_normals()
	return st.commit()


func _build_rocks() -> void:
	var mat := M.stone(Color(0.50, 0.46, 0.43), 0.9)
	for v in 3:
		var n := 34 if low else 80
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _rock_mesh(31 + v * 9, 10 if low else 17)
		mm.instance_count = n
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		mi.custom_aabb = AABB(Vector3(-220, -120, -160), Vector3(520, 240, 320))
		space.add_child(mi)
		var e := {"node": mi, "mm": mm, "pos": [], "ax": [], "spd": [], "scl": [], "vel": []}
		for i in n:
			var rad := 5.0 + pow(rng.randf(), 0.8) * 95.0
			var a := rng.randf() * TAU
			e["pos"].append(Vector3(rng.randf_range(-90, 260), sin(a) * rad * 0.65, cos(a) * rad))
			e["ax"].append(Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized())
			e["spd"].append(rng.randf_range(-0.9, 0.9))
			e["scl"].append((0.35 + pow(rng.randf(), 3.0) * 3.2) * clampf(rad / 16.0, 0.35, 2.6))
			e["vel"].append(rng.randf_range(0.8, 1.2))
		rocks.append(e)
	# Treffer: drei Brocken, die pünktlich einschlagen
	for i in HITS.size():
		var mi := MeshInstance3D.new()
		mi.mesh = _rock_mesh(80 + i * 3, 14 if low else 26)
		mi.material_override = mat
		mi.visible = false
		mi.scale = Vector3.ONE * [0.5, 0.42, 0.62][i]
		space.add_child(mi)
		strikers.append({"n": mi, "from": [Vector3(26, 9, 16), Vector3(22, 12, 12), Vector3(34, 5, 9)][i]})


func _build_dust() -> void:
	# feiner Staub, der an der Kamera vorbeizieht und Tempo zeigt
	dust = CPUParticles3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(0.42, 0.006, 0.006)
	dust.mesh = b
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.75, 0.82, 1.0, 0.35)
	dust.material_override = m
	dust.amount = 60 if low else 160
	dust.lifetime = 1.6
	dust.preprocess = 1.6
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(22, 7, 9)
	dust.position = Vector3(14, 0, 0)
	dust.direction = Vector3(-1, 0, 0)
	dust.spread = 0.0
	dust.gravity = Vector3.ZERO
	dust.initial_velocity_min = 22.0
	dust.initial_velocity_max = 34.0
	space.add_child(dust)


func _move_rocks(dt: float, speed: float) -> void:
	for e in rocks:
		var mm: MultiMesh = e["mm"]
		var pos: Array = e["pos"]
		for i in pos.size():
			var p: Vector3 = pos[i]
			p.x -= speed * dt * e["vel"][i]
			if p.x < -90.0:
				p.x += 350.0
			pos[i] = p
			var s: float = e["scl"][i]
			mm.set_instance_transform(i, Transform3D(Basis(e["ax"][i], e["spd"][i] * _time + i).scaled(Vector3(s, s, s)), p))


# ---------------------------------------------------------------- Absturzort
func _build_site() -> void:
	var gm := PlaneMesh.new()
	gm.size = Vector2(520, 520)
	gm.subdivide_width = 260
	gm.subdivide_depth = 260
	var g := MeshInstance3D.new()
	g.mesh = gm
	var m := ShaderMaterial.new()
	m.shader = preload("res://scripts/intro/site_ground.gdshader")
	m.set_shader_parameter("ground_a", load("res://assets/terrain/ground_a.res"))
	m.set_shader_parameter("ground_n", load("res://assets/terrain/ground_n.res"))
	m.set_shader_parameter("macro", Gfx.terrain("macro"))
	g.material_override = m
	g.extra_cull_margin = 60.0
	site.add_child(g)
	# Wrack
	var r := Node3D.new()
	site.add_child(r)
	wreck = r
	Aurora.build(r, site_parts)
	var body: Node3D = site_parts["body"]
	for n in r.get_children():
		n.visible = n == body
	for e in site_parts["exhaust"]:
		e.visible = false
	body.rotation = Vector3(-0.13, 0.0, -0.07)
	body.position = Vector3(0, 0.33, 0)
	for g2 in body.find_children("glut*", "", true, false):
		g2.visible = false                      # die Triebwerke sind aus
	site_parts["hull_mat"].set_shader_parameter("damage", 1.0)
	site_parts["hull_mat"].set_shader_parameter("wing_bend", 0.7)
	site_parts["hull_mat"].set_shader_parameter("gutted", 1.0)
	_skeleton(body)
	# Trümmer und Felsen entlang der Schneise
	var white := M.paint(Color(0.72, 0.72, 0.7), 0.7)
	var dark := M.paint(Color(0.05, 0.05, 0.055), 0.85)
	for i in 34:
		var x := rng.randf_range(-24, 5)
		var z := rng.randfn() * 2.2
		if absf(z) < 0.9 and x > -4:
			z = signf(z + 0.01) * rng.randf_range(1.6, 3.2)
		var b := M.add(site, G.rounded_box(Vector3(rng.randf_range(0.12, 0.5), 0.035, rng.randf_range(0.1, 0.34)), 0.012, 2.0), white if i % 3 == 0 else dark, Vector3(x, 0.03, z),
			Vector3(rng.randf_range(-0.5, 0.5), rng.randf() * TAU, rng.randf_range(-0.6, 0.6)))
		b.visible = true
	for i in 16:
		var s := rng.randf_range(0.25, 1.1)
		var a := rng.randf() * TAU
		var d := rng.randf_range(6, 22)
		var mi := MeshInstance3D.new()
		mi.mesh = Nature.rock(i % 2)
		mi.position = Vector3(cos(a) * d, -0.03, sin(a) * d)
		mi.rotation.y = rng.randf() * TAU
		mi.scale = Vector3.ONE * s
		if absf(mi.position.z) > 3.4 or mi.position.x > 5:
			site.add_child(mi)
	# Bäume rundum, Schneise frei
	var spots := [[], [], []]
	for i in 420 if not low else 160:
		var a := rng.randf() * TAU
		var d := 13.0 + pow(rng.randf(), 0.7) * 75.0
		var p := Vector3(cos(a) * d, 0, sin(a) * d)
		if (p.x < 0 and absf(p.z) < 5.0 + absf(p.x) * 0.03) or (p.x > 6 and absf(p.z + p.x * 0.39) < 4.0 + p.x * 0.16) or (p.z > 0 and p.x > -16 and p.x < 20 and d < 34):
			continue
		p.y = smoothstep(26.0, 150.0, d) * 8.0 - 0.1
		var s := rng.randf_range(0.8, 1.5)
		spots[i % 3].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.9, 1.25), s)), p))
	for k in 3:
		var tc := []
		for q in spots[k]:
			tc.append(Color(1.0, 1.0, rng.randf()))
		_mm([Flora.umbrella(0), Flora.tower(), Flora.broad(true, 431)][k], spots[k], true, tc)
	# Gras rund ums Wrack
	for v in 2:
		var tf := []
		var cols := []
		for z in range(-15, 16):
			for x in range(-17, 18):
				if (x + z) % 2 != v % 2 and (x + z) % 2 != -v:
					continue
				var p := Vector3(x, 0, z)
				var burn := Vector2(p.x * 0.72, p.z).length()
				var dens := clampf((burn - 4.2) / 3.0, 0.0, 1.0) * rng.randf_range(0.0, 1.0) * 0.30
				if absf(p.z) < 2.4 and p.x < 3.0:
					dens = 0.0
				if dens < 0.05:
					continue
				tf.append(Transform3D(Basis(Vector3.UP, rng.randi() % 4 * PI * 0.5), p))
				cols.append(Color(rng.randf_range(0.15, 0.6), rng.randf_range(0.85, 1.1), rng.randf_range(0.9, 1.35), dens))
		var mi := _mm(Nature.turf(v, false), tf, false, cols)
		var gm2: ShaderMaterial = mi.multimesh.mesh.surface_get_material(0)
		gm2.set_shader_parameter("far_fade", 60.0)
	# Feuer, Rauchsäule, Glut
	for f in [[Vector3(-0.8, 0.75, 0.1), 1.0], [Vector3(-2.5, 0.45, 0.35), 0.75], [Vector3(0.7, 0.55, 0.45), 0.6], [Vector3(-5.2, 0.05, -1.5), 0.45]]:
		var s: float = f[1]
		var p := _puffs(site, f[0], 26 if not low else 14, 0.95, Vector2(0.35, 0.75) * s, Vector2(1.0, 0.25), 1.7 * s, Vector3(0.12, 1, 0), 14.0,
			[[0.0, Color(1.0, 0.8, 0.42, 0.0)], [0.12, Color(1.0, 0.62, 0.22, 0.75)], [0.55, Color(0.95, 0.26, 0.05, 0.5)], [1.0, Color(0.4, 0.04, 0.0, 0.0)]], true)
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		p.emission_sphere_radius = 0.22 * s
		p.preprocess = 1.0
		p.emitting = true
		_fire_fx.append(p)
		var l := M.light(site, f[0] + Vector3(0, 0.6, 0.3), Color(1.0, 0.48, 0.16), 6.5 * s + 2.0)
		fire_lights.append([l, s])
		if s > 0.55:
			var sm := _puffs(site, f[0] + Vector3(0.1, 0.6, 0), 60 if not low else 26, 9.0, Vector2(0.7, 1.3) * s, Vector2(0.7, 6.0), 1.5, Vector3(0.30, 1, 0.05), 6.0,
				[[0.0, Color(0.5, 0.22, 0.1, 0.0)], [0.05, Color(0.20, 0.14, 0.12, 0.65)], [0.3, Color(0.11, 0.10, 0.11, 0.5)], [1.0, Color(0.20, 0.15, 0.15, 0.0)]])
			sm.gravity = Vector3(0.10, 0.02, 0.02)
			sm.preprocess = 9.0
			sm.emitting = true
			_fire_fx.append(sm)
	var em := _streaks(site, Vector3(-0.9, 0.9, 0.1), 60 if not low else 24, 3.4, Vector2(0.5, 1.7), Color(1.0, 0.5, 0.14), Vector2(0.010, 0.022))
	em.direction = Vector3(0.2, 1, 0.05)
	em.spread = 30.0
	em.gravity = Vector3(0.2, 0.12, 0.05)
	em.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	em.emission_box_extents = Vector3(1.8, 0.2, 0.6)
	em.preprocess = 3.0
	em.emitting = true
	if site_only:
		return
	crash = preload("res://scripts/intro/crash.gd").new()
	site.add_child(crash)
	crash.setup(self)


## Spanten und dunkles Innenleben: dort, wo die Außenhaut aufgerissen ist, sieht man das Gerippe
func _skeleton(body: Node3D) -> void:
	var inner := StandardMaterial3D.new()
	inner.albedo_color = Color(0.030, 0.027, 0.026)
	inner.roughness = 0.95
	inner.cull_mode = BaseMaterial3D.CULL_FRONT
	M.add(body, HullMesh, inner)
	var steel := M.metal(Color(0.20, 0.17, 0.15), 0.7, 0.6)
	for i in 13:
		var x := -2.3 + i * 0.29
		var pts := []
		for k in 25:
			var a := k * TAU / 24.0
			var c := cos(a)
			var sn := sin(a)
			pts.append(Vector3(x + rng.randf_range(-0.012, 0.012), signf(sn) * pow(absf(sn), 0.88) * (0.40 if sn > 0.0 else 0.285), signf(c) * pow(absf(c), 0.88) * 0.415))
		M.add(body, G.sweep(pts, 0.017, 8), steel)
	for a in [0.35, 0.9, 1.57, 2.24, 2.8]:
		M.add(body, G.sweep([Vector3(-2.4, sin(a) * 0.40, cos(a) * 0.41), Vector3(-0.8, sin(a) * 0.405, cos(a) * 0.42), Vector3(1.1, sin(a) * 0.41, cos(a) * 0.41)], 0.013, 7), steel)


func fires_on(on: bool) -> void:
	for p in _fire_fx:
		p.visible = on
	for e in fire_lights:
		e[0].visible = on


func _mm(mesh: Mesh, tf: Array, shadow: bool, cols: Array = []) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = tf.size()
	for i in tf.size():
		mm.set_instance_transform(i, tf[i])
		mm.set_instance_color(i, cols[i] if cols.size() > i else Color(1, 1, 1))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	site.add_child(mi)
	return mi


# ---------------------------------------------------------------- Ablauf
var _time := 0.0

static func ease_io(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)


func _look(from: Vector3, to: Vector3, fov: float, roll := 0.0) -> void:
	cam.fov = fov
	cam.look_at_from_position(from, to, Vector3.UP.rotated((to - from).normalized(), roll))


## Kamera, Schiff und Effekte für den Zeitpunkt t. Gibt die Stärke des Treffers zurück (für Ton und Bildfehler)
func update(t: float, dt: float) -> float:
	_time = t
	var hit := 0.0
	if t >= 23.5:
		_set_mode("site")
		_update_site(dt)
		return 0.0
	_set_mode("space")
	# --- Treffer ---
	var dmg := 0.0
	for i in HITS.size():
		var h: float = HITS[i][0]
		var s: Dictionary = strikers[i]
		var n: MeshInstance3D = s["n"]
		n.visible = t > h - 1.5 and t < h
		if n.visible:
			var k := (h - t) / 1.5
			n.position = ship.to_global(HITS[i][1]) + s["from"] * k
			n.rotation = Vector3(t * 2.1, t * 1.3, i)
		var b: Dictionary = blasts[i]
		if t >= h:
			dmg += 0.3
			if b["t"] < 0.0:
				b["t"] = t
				hit = 1.0
				shake = 1.0
				flash = 1.0
				for key in ["core", "smoke", "sparks", "chunks"]:
					b[key].restart()
				for p in b["trail"]:
					p.emitting = true
			b["light"].light_energy = 7.0 * exp(-(t - h) * 6.0) + 0.6 + 0.3 * sin(t * 31.0 + i * 2.0)
	shake = maxf(0.0, shake - dt * 1.6)
	flash = maxf(0.0, flash - dt * 4.0)
	parts["hull_mat"].set_shader_parameter("damage", dmg)
	parts["hull_mat"].set_shader_parameter("wing_bend", dmg * 0.35)
	# --- Schub ---
	for i in 3:
		var pw := 1.0 + 0.04 * sin(t * 23.0 + i)
		if t > 10.6 and i == 2:
			pw = 0.0 if t > 11.4 else 0.25 + 0.5 * absf(sin(t * 40.0))      # Triebwerk 2 fällt aus
		if t > 14.8:
			pw *= maxf(0.0, 1.0 - (t - 14.8) / 1.2) if i == 1 else (0.5 + 0.35 * sin(t * 9.0) * sin(t * 23.0))
		if t > 19.0:
			pw *= maxf(0.0, 1.0 - (t - 19.0))
		plumes[i].set_shader_parameter("power", maxf(pw, 0.0))
	engine_light.light_energy = 1.0 if t < 10.6 else (0.6 if t < 19.0 else 0.0)
	# --- Asteroiden ---
	var field := t > 3.6 and t < 14.5
	for e in rocks:
		e["node"].visible = field
	if field:
		_move_rocks(dt, 16.0 if t < 6.8 else 46.0)
	dust.emitting = t < 19.0
	planet.visible = t > 14.5
	planet.rotation = Vector3(0.55, 1.1 + t * 0.002, 0.25) if t < 17.2 else Vector3(1.15, 2.6 + t * 0.003, 0.5)
	# --- Einstellungen ---
	var wob := Vector3(sin(t * 1.3) * 0.04, sin(t * 0.9) * 0.05, 0)
	if t < 3.6:
		# Nahaufnahme: an Cockpit und Schriftzug entlang bis zum Triebwerk
		var k := ease_io(t / 3.6)
		ship.transform = Transform3D(Basis.from_euler(Vector3(0.10, 0, 0.02)), wob)
		var p := Vector3(4.7, 0.95, 2.2).lerp(Vector3(-1.2, 0.75, 4.0), k)
		_look(p, Vector3(1.9, 0.28, 0).lerp(Vector3(-1.0, 0.1, 0), k), lerpf(34.0, 42.0, k), -0.05)
	elif t < 6.8:
		# Totale: Schiff vor dem Nebel, Asteroiden kommen in Sicht
		var k := (t - 3.6) / 3.2
		ship.transform = Transform3D(Basis.from_euler(Vector3(-0.12 + k * 0.1, 0, 0.0)), wob)
		_look(Vector3(-10.5 + k * 1.6, 2.7 - k * 0.5, 6.4 - k * 1.2), Vector3(3.5, 0.4, -0.6), 44.0, 0.04)
	elif t < 9.0:
		# Verfolger: Slalom durch das Feld
		var k := (t - 6.8) / 2.2
		var y := sin(k * 5.2) * 1.0
		var roll := cos(k * 5.2) * 0.55
		ship.transform = Transform3D(Basis.from_euler(Vector3(roll, -y * 0.10, sin(k * 4.0) * 0.08)), Vector3(0, sin(k * 4.0) * 0.5, y))
		_look(Vector3(-8.2, 1.9 + sin(k * 4.0) * 0.25, y * 0.4 + 0.9), Vector3(6, 0.2, y * 0.8), 58.0, roll * 0.25)
	elif t < 11.4:
		# Seite: die ersten beiden Einschläge
		var k := (t - 9.0) / 2.4
		var kick := exp(-maxf(t - 9.2, 0.0) * 3.0) * float(t > 9.2) + exp(-maxf(t - 10.6, 0.0) * 3.0) * float(t > 10.6)
		ship.transform = Transform3D(Basis.from_euler(Vector3(0.18 - kick * 0.35 + sin(t * 3.1) * 0.10, sin(t * 2.0) * 0.06, sin(t * 2.6) * 0.06 - kick * 0.08)), Vector3(-kick * 0.3, sin(t * 2.2) * 0.2 - kick * 0.25, -kick * 0.4))
		_look(Vector3(1.6 - k * 3.4, 1.5 + k * 0.3, 6.6 - k * 0.7), Vector3(-0.4 - k * 0.5, 0.15, 0), 46.0, -0.06)
	elif t < 14.5:
		# von vorn: dritter Treffer, Rauchfahne zieht nach hinten
		var k := (t - 11.4) / 3.1
		var kick := exp(-maxf(t - 12.0, 0.0) * 2.4) * float(t > 12.0)
		ship.transform = Transform3D(Basis.from_euler(Vector3(sin(t * 2.7) * 0.22 - kick * 0.5 + 0.1, sin(t * 1.7) * 0.10, -0.05 + sin(t * 2.1) * 0.09)), Vector3(-kick * 0.5, sin(t * 2.4) * 0.25, 0))
		_look(Vector3(7.0 - k * 1.3, 1.25 - k * 0.5, 4.4 - k * 1.6), Vector3(-0.3, 0.05, 0), 42.0, 0.08)
	elif t < 17.2:
		# Der Planet füllt das Bild
		var k := (t - 14.5) / 2.7
		planet.position = Vector3(700, -905, -560)
		ship.transform = Transform3D(Basis.from_euler(Vector3(0.25 + k * 0.5, 0.0, -0.18 - k * 0.12)), Vector3(k * 2.5, -k * 0.6, 0))
		_look(Vector3(-6.2 + k * 1.2, 3.5, 8.8 - k * 1.2), Vector3(4.6, -1.6, -3.4), 50.0, -0.10 - k * 0.05)
	elif t < 19.5:
		# Sturz auf die Tagseite zu
		var k := (t - 17.2) / 2.3
		planet.position = Vector3(330 - k * 90.0, -955 + k * 14.0, -110)
		ship.transform = Transform3D(Basis.from_euler(Vector3(0.75 + sin(t * 1.9) * 0.35, sin(t * 1.2) * 0.12, -0.32 - k * 0.12)), Vector3(sin(t) * 0.2, 0, 0))
		_look(Vector3(-6.8, 3.3 - k * 0.4, 1.6), Vector3(5, -1.9, -0.7), 54.0, 0.12 + k * 0.10)
	else:
		# Wiedereintritt
		var k := (t - 19.5) / 4.0
		planet.position = Vector3(30 - k * 20.0, -948 + k * 12.0, 0)
		var j := Vector3(sin(t * 47.0), sin(t * 53.0 + 1.0), sin(t * 41.0 + 2.0)) * 0.016 * (0.4 + k)
		ship.transform = Transform3D(Basis.from_euler(Vector3(sin(t * 2.2) * 0.10, sin(t * 1.4) * 0.05, 0.16 - k * 0.1)), j)
		if t < 21.4:
			_look(Vector3(5.7 - k, 0.3, 4.9), Vector3(0.1, -0.05, 0), 44.0, 0.13)
		else:
			_look(Vector3(7.4 - k * 1.2, -1.15, 1.9), Vector3(-0.4, 0.15, 0), 40.0 - k * 4.0, -0.10)
	# --- Hitze ---
	var heat := ease_io((t - 19.3) / 1.6) * (0.82 + 0.18 * sin(t * 33.0) * sin(t * 21.0))
	for e in plasma:
		e[0].visible = heat > 0.01
		e[1].set_shader_parameter("heat", heat * e[2] * (1.0 + 0.8 * ease_io((t - 21.0) / 2.0)))
	heat_light.light_energy = heat * 5.0
	wake.emitting = t > 19.7
	sky_mat.set_shader_parameter("glow", 1.0)
	_shake_cam(shake * shake * 0.16 + heat * 0.010)
	return hit


func _shake_cam(a: float) -> void:
	if a > 0.0002:
		var q := _time * 38.0
		cam.position += (cam.basis.x * (sin(q) + sin(q * 1.7) * 0.5) + cam.basis.y * (sin(q * 1.3 + 2.0) + sin(q * 2.1) * 0.5)) * a
		cam.rotate_object_local(Vector3.FORWARD, sin(q * 0.9) * a * 0.12)


## Hauptmenü: ruhige Kamerafahrt rund um das Wrack. Das Schiff steht rechts im Bild, links ist Platz für das Menü.
func menu_update(t: float) -> void:
	_time = t
	var a := 1.05 + t * TAU / 170.0
	var r := 8.6 + 1.7 * sin(t * TAU / 97.0)
	var h := 1.75 + 1.05 * sin(t * TAU / 61.0 + 0.6)
	var from := Vector3(cos(a) * r - 0.4, h, sin(a) * r)
	var to := Vector3(-0.4, 0.75, 0.0)
	var side := (to - from).cross(Vector3.UP).normalized()
	_look(from, to - side * r * 0.20, 40.0)
	_fires()


func _fires() -> void:
	for i in fire_lights.size():
		var e: Array = fire_lights[i]
		e[0].light_energy = (1.15 + 0.35 * sin(_time * 13.0 + i * 3.0) + 0.25 * sin(_time * 29.0 + i)) * e[1]


func _update_site(dt: float) -> void:
	_fires()
	crash.update(_time, dt)


## Sonnenposition auf dem Schirm für das Linsenlicht: [uv, Sichtbarkeit]
func sun_screen() -> Array:
	var d := sun_dir if mode == "space" else SITE_SUN.normalized()
	if (-cam.global_basis.z).dot(d) < 0.15:
		return [Vector2(-1, -1), 0.0]
	var vs := get_viewport().get_visible_rect().size
	var uv := cam.unproject_position(cam.global_position + d * 1000.0) / vs
	var vis := smoothstep(0.85, 0.4, absf(uv.x - 0.5)) * smoothstep(0.85, 0.4, absf(uv.y - 0.5))
	if planet.visible and mode == "space":
		var rel := planet.global_position - cam.global_position
		var tca := rel.dot(d)
		if tca > 0.0:
			vis *= smoothstep(PLANET_R * 0.998, PLANET_R * 1.01, (rel - d * tca).length())
	return [uv, vis * (1.0 if mode == "space" else 0.45)]

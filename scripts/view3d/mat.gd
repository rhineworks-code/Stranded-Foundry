extends RefCounted
## Materialien und Bausteine für die 3D-Modelle (1 Einheit = 1 Kachel).

static var _cache := {}


static func tex(path: String) -> Texture2D:
	if not _cache.has(path):
		_cache[path] = load(path)
	return _cache[path]


static func metal(col: Color, metallic := 0.55, rough := 0.45) -> StandardMaterial3D:
	var key := "metal_%s_%f_%f" % [col.to_html(), metallic, rough]
	if not _cache.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = gunmetal(col)
		m.albedo_texture = tex("res://assets/tex3d/scifi_panel.png")
		m.normal_enabled = true
		m.normal_texture = tex("res://assets/tex3d/scifi_panel_n.png")
		m.normal_scale = 0.7
		m.roughness_texture = tex("res://assets/tex3d/scifi_panel_r.png")
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_triplanar_sharpness = 4.0
		m.uv1_scale = Vector3(0.9, 0.9, 0.9)
		m.metallic = metallic
		m.roughness = clampf(rough + 0.45, 0.0, 1.0)
		_cache[key] = m
	return _cache[key]


## Stil „Fabrik 2100“: Metallfarben Richtung Gussmetall; kräftiges Gelb/Orange bleibt als Akzent
static func gunmetal(col: Color) -> Color:
	var l := col.r * 0.3 + col.g * 0.59 + col.b * 0.11
	var warm := col.r > 0.6 and col.g > 0.35 and col.b < 0.3
	if warm:
		return Color(0.85, 0.62, 0.16, col.a)
	var g := lerpf(0.22, 0.6, clampf(l * 1.1, 0.0, 1.0))
	return Color(g * 0.95, g, g * 1.08, col.a)


## Farben etwas entsättigen und abdunkeln: Industrie-Lack statt Spielzeugfarben
static func realistic(col: Color) -> Color:
	var l := col.r * 0.3 + col.g * 0.59 + col.b * 0.11
	var c := col.lerp(Color(l, l, l, col.a), 0.28)
	return Color(c.r * 0.92, c.g * 0.92, c.b * 0.92, col.a)


## Warnstreifen, eingefärbt (Gelb bzw. Rot für schnelle Bänder)
static func hazard_tint(t: Color) -> StandardMaterial3D:
	var key := "hz_" + t.to_html()
	if not _cache.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_texture = tex("res://assets/tex3d/hazard.png")
		m.albedo_color = Color(0.8 * t.r, 0.75 * t.g, 0.7 * t.b)
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3(1.8, 1.8, 1.8)
		m.roughness = 0.55
		m.metallic = 0.25
		_cache[key] = m
	return _cache[key]


static func concrete() -> StandardMaterial3D:
	if not _cache.has("concrete"):
		var m := StandardMaterial3D.new()
		m.albedo_texture = tex("res://assets/tex3d/concrete.png")
		m.albedo_color = Color(0.78, 0.77, 0.75)
		m.normal_enabled = true
		m.normal_texture = tex("res://assets/tex3d/concrete_n.png")
		m.normal_scale = 0.8
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3(0.35, 0.35, 0.35)
		m.roughness = 0.92
		_cache["concrete"] = m
	return _cache["concrete"]


## Lackierte Fläche in genau dieser Farbe (keine Gussmetall-Umfärbung)
static func paint(col: Color, rough := 0.6) -> StandardMaterial3D:
	var key := "paint_%s_%.2f" % [col.to_html(), rough]
	if not _cache.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.albedo_texture = tex("res://assets/tex3d/scifi_panel.png")
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3(0.9, 0.9, 0.9)
		m.metallic = 0.15
		m.roughness = rough
		_cache[key] = m
	return _cache[key]


static func textured(path: String, col := Color.WHITE, scale := 1.0, rough := 0.9) -> StandardMaterial3D:
	var key := "tx_%s_%s_%f" % [path, col.to_html(), scale]
	if not _cache.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_texture = tex(path)
		m.albedo_color = col
		m.uv1_triplanar = true
		m.uv1_world_triplanar = false
		m.uv1_scale = Vector3(scale, scale, scale)
		m.roughness = rough
		_cache[key] = m
	return _cache[key]


static func emissive(col: Color, energy := 2.0) -> StandardMaterial3D:
	var key := "em_%s_%f" % [col.to_html(), energy]
	if not _cache.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = energy
		_cache[key] = m
	return _cache[key]


## Eigene Instanz (Energie wird zur Laufzeit verändert)
static func emissive_unique(col: Color, energy := 2.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col.darkened(0.5)
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = energy
	return m


static func glass(col: Color, alpha := 0.45) -> StandardMaterial3D:
	var key := "glass_%s_%f" % [col.to_html(), alpha]
	if not _cache.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(col, alpha)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.metallic = 0.3
		m.roughness = 0.05
		m.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
		_cache[key] = m
	return _cache[key]


static func sprite_top(path_tex: Texture2D) -> StandardMaterial3D:
	var key := "top_%d" % path_tex.get_instance_id()
	if not _cache.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_texture = path_tex
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.4
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		m.metallic = 0.35
		m.roughness = 0.55
		_cache[key] = m
	return _cache[key]


static func billboard(t: Texture2D, additive := false) -> StandardMaterial3D:
	var key := "bb_%d_%s" % [t.get_instance_id(), str(additive)]
	if not _cache.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_texture = t
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.vertex_color_use_as_albedo = true
		if additive:
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_cache[key] = m
	return _cache[key]


# ---------------------------------------------------------------- Bausteine
static func add(parent: Node3D, mesh: Mesh, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO, shadow := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func box(parent: Node3D, size: Vector3, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = size
	return add(parent, m, mat, pos, rot)


static func cyl(parent: Node3D, r_top: float, r_bot: float, h: float, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO, seg := 20) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.top_radius = r_top
	m.bottom_radius = r_bot
	m.height = h
	m.radial_segments = seg
	m.rings = 1
	return add(parent, m, mat, pos, rot)


static func sphere(parent: Node3D, r: float, mat: Material, pos := Vector3.ZERO, scale := Vector3.ONE, hemi := false) -> MeshInstance3D:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * (1.0 if hemi else 2.0)
	m.is_hemisphere = hemi
	m.radial_segments = 24
	m.rings = 12
	var mi := add(parent, m, mat, pos)
	mi.scale = scale
	return mi


static func capsule(parent: Node3D, r: float, h: float, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO) -> MeshInstance3D:
	var m := CapsuleMesh.new()
	m.radius = r
	m.height = h
	m.radial_segments = 12
	m.rings = 4
	return add(parent, m, mat, pos, rot)


## Deckplatte (früher Sprite): Riffelblech
static func top(parent: Node3D, _t: Texture2D, size: Vector2, y: float, pos := Vector2.ZERO) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = Vector3(size.x * 0.9, 0.02, size.y * 0.9)
	return add(parent, m, metal(Color(0.42, 0.43, 0.45), 0.7, 0.35), Vector3(pos.x, y, pos.y), Vector3.ZERO, false)


static func masonry() -> StandardMaterial3D:
	if not _cache.has("masonry"):
		var m := StandardMaterial3D.new()
		m.albedo_texture = tex("res://assets/tex3d/masonry.png")
		m.albedo_color = Color(0.72, 0.68, 0.64)
		m.normal_enabled = true
		m.normal_texture = tex("res://assets/tex3d/masonry_n.png")
		m.normal_scale = 1.2
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3(0.55, 0.55, 0.55)
		m.roughness = 0.95
		_cache["masonry"] = m
	return _cache["masonry"]


static func particles(parent: Node3D, pos: Vector3, kind: String) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.position = pos
	var q := QuadMesh.new()
	p.mesh = q
	p.local_coords = false
	var g := Gradient.new()
	var sc := Curve.new()
	match kind:
		"smoke":
			q.size = Vector2(0.5, 0.5)
			p.material_override = billboard(Gfx.soft)
			p.amount = 14
			p.lifetime = 3.2
			p.direction = Vector3(0.25, 1, 0.1)
			p.spread = 14.0
			p.initial_velocity_min = 0.5
			p.initial_velocity_max = 0.9
			p.gravity = Vector3(0.25, 0.08, 0.05)
			p.scale_amount_min = 0.8
			p.scale_amount_max = 1.4
			sc.add_point(Vector2(0, 0.4))
			sc.add_point(Vector2(1, 2.6))
			g.set_color(0, Color(0.7, 0.68, 0.66, 0.0))
			g.set_color(1, Color(0.8, 0.8, 0.8, 0.0))
			g.add_point(0.12, Color(0.62, 0.6, 0.58, 0.4))
			g.add_point(0.6, Color(0.75, 0.75, 0.75, 0.22))
		"fire":
			q.size = Vector2(0.35, 0.35)
			p.material_override = billboard(Gfx.glow, true)
			p.amount = 18
			p.lifetime = 0.7
			p.direction = Vector3(0, 1, 0)
			p.spread = 20.0
			p.initial_velocity_min = 0.4
			p.initial_velocity_max = 1.0
			p.gravity = Vector3(0, 0.6, 0)
			p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
			p.emission_sphere_radius = 0.15
			sc.add_point(Vector2(0, 1.0))
			sc.add_point(Vector2(1, 0.2))
			g.set_color(0, Color(1.0, 0.85, 0.4, 1))
			g.set_color(1, Color(0.8, 0.15, 0.0, 0))
			g.add_point(0.4, Color(1.0, 0.45, 0.1, 0.8))
		"exhaust":
			q.size = Vector2(0.7, 0.7)
			p.material_override = billboard(Gfx.glow, true)
			p.amount = 40
			p.lifetime = 0.5
			p.direction = Vector3(-1, 0, 0)
			p.spread = 8.0
			p.initial_velocity_min = 4.0
			p.initial_velocity_max = 6.0
			p.gravity = Vector3.ZERO
			sc.add_point(Vector2(0, 1.0))
			sc.add_point(Vector2(1, 0.3))
			g.set_color(0, Color(1.0, 0.95, 0.8, 1))
			g.set_color(1, Color(1.0, 0.3, 0.05, 0))
			g.add_point(0.3, Color(1.0, 0.6, 0.2, 0.9))
	p.scale_amount_curve = sc
	p.color_ramp = g
	p.emitting = false
	parent.add_child(p)
	return p


static func light(parent: Node3D, pos: Vector3, col: Color, rng := 4.0) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = col
	l.light_energy = 0.0
	l.omni_range = rng
	l.shadow_enabled = false
	parent.add_child(l)
	return l


static func status_sprite(parent: Node3D, y: float) -> Sprite3D:
	var s := Sprite3D.new()
	s.texture = tex("res://assets/fx/warn_power.png")
	s.pixel_size = 0.009
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.no_depth_test = true
	s.position = Vector3(0, y, 0)
	s.visible = false
	s.render_priority = 10
	parent.add_child(s)
	return s

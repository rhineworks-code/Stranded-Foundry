extends RefCounted
## Materialien und Bausteine für die 3D-Modelle (1 Einheit = 1 Kachel).

const G := preload("res://scripts/view3d/meshgen.gd")

static var _cache := {}


static func tex(path: String) -> Texture2D:
	if not _cache.has(path):
		_cache[path] = load(path)
	return _cache[path]


static func metal(col: Color, metallic := 0.55, rough := 0.45) -> StandardMaterial3D:
	var key := "metal_%s_%f_%f" % [col.to_html(), metallic, rough]
	if not _cache.has(key):
		_cache[key] = steel_base(gunmetal(col), clampf(metallic * 0.75, 0.0, 0.7), clampf(rough * 1.15 + 0.15, 0.2, 1.0))
	return _cache[key]


## Lackiertes/gebürstetes Blech 2.0: hauchfeine Fugen, Nieten, Wischspuren (Textur steel2)
static func steel_base(col: Color, metallic: float, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.albedo_texture = tex("res://assets/tex3d/steel2.png")
	m.vertex_color_use_as_albedo = true
	m.normal_enabled = true
	m.normal_texture = tex("res://assets/tex3d/steel2_n.png")
	m.normal_scale = 0.7
	m.roughness_texture = tex("res://assets/tex3d/steel2_r.png")
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	m.uv1_triplanar = true
	m.uv1_triplanar_sharpness = 6.0
	m.uv1_scale = Vector3(0.55, 0.55, 0.55)
	m.uv1_offset = Vector3(0.21, 0.13, 0.17)
	m.metallic = metallic
	m.metallic_specular = 0.6
	m.roughness = clampf(rough * 1.7, 0.0, 1.0)
	return m


## Stil „Fabrik 2100“: Metallfarben Richtung Gussmetall; kräftiges Gelb/Orange bleibt als Akzent
static func gunmetal(col: Color) -> Color:
	var l := col.r * 0.3 + col.g * 0.59 + col.b * 0.11
	var warm := col.r > 0.6 and col.g > 0.35 and col.b < 0.3
	if warm:
		return Color(0.86, 0.55, 0.1, col.a)
	# Buntmetalle (Kupfer, Orange, Violett) behalten ihren Farbton
	var sat := maxf(col.r, maxf(col.g, col.b)) - minf(col.r, minf(col.g, col.b))
	if sat > 0.2:
		return Color(col.r * 0.9, col.g * 0.85, col.b * 0.85, col.a)
	var g := lerpf(0.13, 0.66, clampf(l * 1.1, 0.0, 1.0))
	return Color(g * 0.97, g, g * 1.04, col.a)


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
		var m := steel_base(col, 0.05, rough)
		m.normal_scale = 0.45
		if rough < 0.65:
			m.clearcoat_enabled = true
			m.clearcoat = 0.35
			m.clearcoat_roughness = 0.25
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
		var m := emissive_unique(col, minf(energy, 3.0) * 0.55)
		_cache[key] = m
	return _cache[key]


## Leuchtfarbe kräftig halten: Weißanteil heraus, sonst brennt die Fläche zu Weiß aus
static func vivid(col: Color) -> Color:
	var mn := minf(col.r, minf(col.g, col.b)) * 0.85
	var mx := maxf(col.r, maxf(col.g, col.b))
	if mx - mn < 0.25:
		return col
	return Color((col.r - mn) / (mx - mn) * mx, (col.g - mn) / (mx - mn) * mx, (col.b - mn) / (mx - mn) * mx)


## Eigene Instanz (Energie wird zur Laufzeit verändert)
static func emissive_unique(col: Color, energy := 2.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col.darkened(0.55)
	m.roughness = 0.25
	m.emission_enabled = true
	m.emission = vivid(col)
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


## Rauch- und Feuerballen aus 16 gemalten Schwaden (wie im Intro), Tönung nachts über puff_night()
static func puff(additive := false) -> StandardMaterial3D:
	var key := "puff_%s" % str(additive)
	if not _cache.has(key):
		var m := billboard(Gfx.soft, additive).duplicate() as StandardMaterial3D
		m.albedo_texture = load("res://assets/intro/puff.png")
		m.billboard_keep_scale = true
		m.particles_anim_h_frames = 4
		m.particles_anim_v_frames = 4
		m.disable_receive_shadows = true
		if additive:
			m.albedo_color = Color(1.5, 1.5, 1.5)
		else:
			m.proximity_fade_enabled = Settings.quality >= 1 and not Settings.is_compat()
			m.proximity_fade_distance = 0.3
		_cache[key] = m
	return _cache[key]


## Rauch leuchtet nicht: nachts dunkler
static func puff_night(n: float) -> void:
	puff().albedo_color = Color(1, 1, 1).lerp(Color(0.32, 0.34, 0.41), n)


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
	return rbox(parent, size, mat, pos, minf(0.03, minf(size.x, minf(size.y, size.z)) * 0.3), rot)


## Kasten mit frei wählbarem Rundungsradius (Mesh je Größe zwischengespeichert)
static func rbox(parent: Node3D, size: Vector3, mat: Material, pos: Vector3, r: float, rot := Vector3.ZERO) -> MeshInstance3D:
	size = size.abs()
	var key := "rb%.3f_%.3f_%.3f_%.4f" % [size.x, size.y, size.z, r]
	return add(parent, G.cached(key, func(): return G.rbox(size, r)), mat, pos, rot)


static func cyl(parent: Node3D, r_top: float, r_bot: float, h: float, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO, _seg := 20) -> MeshInstance3D:
	var key := "cy%.3f_%.3f_%.3f" % [r_top, r_bot, h]
	return add(parent, G.cached(key, func(): return G.rcyl(r_top, r_bot, h)), mat, pos, rot)


## Rohr/Kabel entlang eines Linienzugs mit weichen Bögen
static func tube(parent: Node3D, pts: Array, r: float, mat: Material, bend := -1.0) -> MeshInstance3D:
	var b := r * 2.6 if bend < 0.0 else bend
	return add(parent, G.cached("tb%s_%.3f_%.3f" % [str(pts), r, b], func(): return G.sweep(G.fillet(pts, b), r)), mat)


## Ring (Torus) um Y; big = Ringradius, t = Rohrradius
static func ring(parent: Node3D, big: float, t: float, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO) -> MeshInstance3D:
	return add(parent, G.cached("to%.3f_%.3f" % [big, t], func():
		var m := TorusMesh.new()
		m.inner_radius = big - t
		m.outer_radius = big + t
		m.rings = maxi(16, G.segs_for(big))
		m.ring_segments = 12 if t > 0.012 else 8
		return m), mat, pos, rot)


## Drehkörper aus Profil [[Radius, Höhe], …]
static func turned(parent: Node3D, key: String, prof: Array, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO) -> MeshInstance3D:
	return add(parent, G.cached("tn_" + key, func(): return G.turned(prof)), mat, pos, rot)


static func sphere(parent: Node3D, r: float, mat: Material, pos := Vector3.ZERO, scale := Vector3.ONE, hemi := false) -> MeshInstance3D:
	var mi := add(parent, G.cached("sp%.3f_%s" % [r, str(hemi)], func():
		var m := SphereMesh.new()
		m.radius = r
		m.height = r * (1.0 if hemi else 2.0)
		m.is_hemisphere = hemi
		m.radial_segments = maxi(10, G.segs_for(r))
		m.rings = maxi(5, G.segs_for(r) / 2)
		return m), mat, pos)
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
	return box(parent, Vector3(size.x * 0.9, 0.02, size.y * 0.9), metal(Color(0.42, 0.43, 0.45), 0.7, 0.35), Vector3(pos.x, y, pos.y))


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


static func _puff_turn(p: CPUParticles3D) -> void:
	p.lifetime_randomness = 0.25
	p.angle_min = -40.0
	p.angle_max = 40.0
	p.angular_velocity_min = -26.0
	p.angular_velocity_max = 26.0
	p.anim_offset_min = 0.0
	p.anim_offset_max = 1.0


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
			p.material_override = puff()
			p.amount = 24
			p.lifetime = 4.4
			p.direction = Vector3(0.25, 1, 0.1)
			p.spread = 9.0
			p.initial_velocity_min = 0.55
			p.initial_velocity_max = 0.95
			p.gravity = Vector3(0.22, 0.04, 0.05)
			p.scale_amount_min = 0.7
			p.scale_amount_max = 1.2
			_puff_turn(p)
			sc.max_value = 3.0
			sc.add_point(Vector2(0, 0.34))
			sc.add_point(Vector2(1, 2.3))
			g.offsets = PackedFloat32Array([0.0, 0.07, 0.4, 1.0])
			g.colors = PackedColorArray([Color(0.40, 0.38, 0.36, 0.0), Color(0.42, 0.40, 0.385, 0.62), Color(0.56, 0.55, 0.545, 0.34), Color(0.70, 0.70, 0.70, 0.0)])
		"steam":
			p.material_override = puff()
			p.amount = 14
			p.lifetime = 1.8
			p.direction = Vector3(0.1, 1, 0.05)
			p.spread = 9.0
			p.initial_velocity_min = 1.3
			p.initial_velocity_max = 2.0
			p.gravity = Vector3(0.35, -0.25, 0.1)
			p.scale_amount_min = 0.6
			p.scale_amount_max = 1.0
			_puff_turn(p)
			sc.max_value = 3.0
			sc.add_point(Vector2(0, 0.20))
			sc.add_point(Vector2(1, 1.9))
			g.offsets = PackedFloat32Array([0.0, 0.06, 0.45, 1.0])
			g.colors = PackedColorArray([Color(0.92, 0.94, 0.96, 0.0), Color(0.93, 0.95, 0.97, 0.60), Color(0.95, 0.96, 0.98, 0.26), Color(1, 1, 1, 0.0)])
		"fire":
			p.material_override = puff(true)
			p.amount = 18
			p.lifetime = 0.8
			p.direction = Vector3(0, 1, 0)
			p.spread = 12.0
			p.initial_velocity_min = 0.7
			p.initial_velocity_max = 1.4
			p.gravity = Vector3(0, 0.6, 0)
			p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
			p.emission_sphere_radius = 0.10
			p.scale_amount_min = 0.42
			p.scale_amount_max = 0.70
			_puff_turn(p)
			p.angle_min = -180.0
			p.angle_max = 180.0
			sc.add_point(Vector2(0, 0.9))
			sc.add_point(Vector2(1, 0.22))
			g.offsets = PackedFloat32Array([0.0, 0.12, 0.55, 1.0])
			g.colors = PackedColorArray([Color(1.0, 0.80, 0.42, 0.0), Color(1.0, 0.62, 0.22, 0.75), Color(0.95, 0.26, 0.05, 0.5), Color(0.4, 0.04, 0.0, 0.0)])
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


## Gehäuse mit rundem Grundriss (rp = Eckradius, re = Kantenradius, top_in = Verjüngung nach oben)
static func slab(parent: Node3D, size: Vector3, mat: Material, pos: Vector3, rp := 0.1, re := 0.03, rot := Vector3.ZERO, top_in := 0.0) -> MeshInstance3D:
	var key := "sl%s_%.3f_%.3f_%.3f" % [str(size), rp, re, top_in]
	return add(parent, G.cached(key, func(): return G.slab(size, rp, re, top_in)), mat, pos, rot)


## Rohr mit veränderlichem Radius (Beine, Arme, Hörner); radii = Faktoren je Punkt
static func taper(parent: Node3D, pts: Array, r: float, radii: Array, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO) -> MeshInstance3D:
	return add(parent, G.cached("tp%s_%.3f_%s" % [str(pts), r, str(radii)], func():
		var q: Array = G.smooth(pts, radii) if pts.size() > 2 else [pts, radii]
		return G.sweep(q[0], r, 0, q[1])), mat, pos, rot)


## Reines Metall ohne Fugen (Kolbenstangen, Wellen, Rohre)
static func chrome(col := Color(0.72, 0.74, 0.77), rough := 0.22) -> StandardMaterial3D:
	var key := "chr_%s_%.2f" % [col.to_html(), rough]
	if not _cache.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.vertex_color_use_as_albedo = true
		m.metallic = 0.85
		m.roughness = rough
		m.metallic_specular = 0.7
		_cache[key] = m
	return _cache[key]


static func rubber(col := Color(0.045, 0.046, 0.05)) -> StandardMaterial3D:
	var key := "rub_" + col.to_html()
	if not _cache.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.vertex_color_use_as_albedo = true
		m.roughness = 0.72
		_cache[key] = m
	return _cache[key]


## Naturfels 2.0 (Textur rock2 mit Normal-Map); Eckpunktfarbe = Verschattung
static func stone(col := Color(0.8, 0.78, 0.75), scale := 1.2) -> StandardMaterial3D:
	var key := "stone_%s_%.2f" % [col.to_html(), scale]
	if not _cache.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.vertex_color_use_as_albedo = true
		m.albedo_texture = tex("res://assets/tex3d/rock2.png")
		m.normal_enabled = true
		m.normal_texture = tex("res://assets/tex3d/rock2_n.png")
		m.normal_scale = 1.1
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE * scale
		m.roughness = 0.88
		_cache[key] = m
	return _cache[key]


## Chitin/Haut der Kreaturen
static func chitin(col: Color, rough := 0.35, scale := 1.6) -> StandardMaterial3D:
	var key := "chi_%s_%.2f_%.2f" % [col.to_html(), rough, scale]
	if not _cache.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.vertex_color_use_as_albedo = true
		m.albedo_texture = tex("res://assets/tex3d/chitin.png")
		m.normal_enabled = true
		m.normal_texture = tex("res://assets/tex3d/chitin_n.png")
		m.normal_scale = 0.8
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE * scale
		m.roughness = rough
		m.metallic_specular = 0.6
		m.clearcoat_enabled = true
		m.clearcoat = 0.5
		m.clearcoat_roughness = 0.25
		m.rim_enabled = true
		m.rim = 0.35
		m.rim_tint = 0.7
		_cache[key] = m
	return _cache[key]


## Mauerwerk auf runden Körpern: normale UV statt Triplanar, sonst verschwimmen die Steine
static func masonry_uv(scale: Vector2) -> StandardMaterial3D:
	var key := "masonry_uv%s" % str(scale)
	if not _cache.has(key):
		var m: StandardMaterial3D = masonry().duplicate()
		m.uv1_triplanar = false
		m.uv1_world_triplanar = false
		m.uv1_scale = Vector3(scale.x, scale.y, 1.0)
		m.normal_scale = 1.4
		m.albedo_color = Color(0.95, 0.9, 0.84)
		_cache[key] = m
	return _cache[key]


## Bodenplatten der Maschinen: matt und dunkler, damit sie in der Sonne nicht überstrahlen
static func deck() -> StandardMaterial3D:
	if not _cache.has("deck"):
		var m := steel_base(Color(0.3, 0.31, 0.33), 0.0, 0.6)
		m.metallic_specular = 0.25
		_cache["deck"] = m
	return _cache["deck"]

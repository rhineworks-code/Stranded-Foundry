extends Control
## Studio-Logo „Rhineworks GMNG · Game Development“ als echtes 3D-Modell (assets/branding/studio/logo3d.scn).
## Teile: S* Schild, C Controller, L* leuchtende Tasten, R* RHINEWORKS, G* GMNG, D* GAME DEVELOPMENT.

const LOGO := "res://assets/branding/studio/logo3d.scn"

var back: ShaderMaterial
var vp: SubViewport
var root: Node3D
var cam: Camera3D
var sweep: SpotLight3D
var pulse: OmniLight3D
var parts := {}            # Name -> [Knoten, Ruhelage, Verzögerung]
var mats := {}
var keys: StandardMaterial3D
var dust: CPUParticles3D
var mirror := {}           # Spiegelbild im glänzenden Boden
const FLOOR := -3.75
var _hit := false


static func ease_out(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return 1.0 - pow(1.0 - x, 3.0)


static func back_out(x: float, k := 1.4) -> float:
	x = clampf(x, 0.0, 1.0) - 1.0
	return 1.0 + (k + 1.0) * x * x * x + k * x * x


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var b := ColorRect.new()
	b.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back = ShaderMaterial.new()
	back.shader = preload("res://scripts/splash/logo_back.gdshader")
	b.material = back
	add_child(b)
	var sc := SubViewportContainer.new()
	sc.stretch = true
	sc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(sc)
	vp = SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.handle_input_locally = false
	sc.add_child(vp)
	_light()
	_materials()
	root = Node3D.new()
	vp.add_child(root)
	var src: Node3D = (load(LOGO) as PackedScene).instantiate()
	for c in src.get_children():
		var n: String = c.name
		src.remove_child(c)
		c.owner = null
		root.add_child(c)
		c.material_override = mats[n[0]]
		if n[0] in ["R", "G"]:
			c.scale.z = 1.35            # Buchstaben kräftig hervorheben
		parts[n] = [c, c.position]
		var r := MeshInstance3D.new()
		r.mesh = c.mesh
		r.material_override = c.material_override
		r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(r)
		mirror[n] = r
	src.free()
	var fl := MeshInstance3D.new()
	var pl := PlaneMesh.new()
	pl.size = Vector2(120, 60)
	fl.mesh = pl
	fl.position.y = FLOOR
	var fm := ShaderMaterial.new()
	fm.shader = preload("res://scripts/splash/logo_floor.gdshader")
	fl.material_override = fm
	fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	vp.add_child(fl)
	dust = CPUParticles3D.new()
	dust.amount = 70
	dust.lifetime = 1.6
	dust.one_shot = true
	dust.explosiveness = 0.96
	dust.emitting = false
	dust.position = Vector3(-7.3, 0.0, 0.5)
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	dust.emission_sphere_radius = 1.6
	dust.spread = 180.0
	dust.gravity = Vector3(0, -1.5, 0)
	dust.initial_velocity_min = 2.0
	dust.initial_velocity_max = 8.0
	dust.damping_min = 3.0
	dust.damping_max = 5.0
	dust.scale_amount_min = 0.3
	dust.scale_amount_max = 1.0
	var q := QuadMesh.new()
	q.size = Vector2(0.16, 0.16)
	dust.mesh = q
	var pm := StandardMaterial3D.new()
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	pm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	pm.vertex_color_use_as_albedo = true
	pm.albedo_texture = Gfx.glow
	dust.material_override = pm
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	g.colors = PackedColorArray([Color(0.9, 0.98, 1.0), Color(0.15, 0.65, 1.0, 0.9), Color(0.0, 0.15, 0.7, 0.0)])
	dust.color_ramp = g
	root.add_child(dust)
	update(0.0)


func _light() -> void:
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	var sky := Sky.new()
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://scripts/splash/logo_studio.gdshader")          # Lichtflächen wie im Fotostudio, nur für Spiegelungen
	sky.sky_material = sm
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 0.9
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.tonemap_white = 6.0
	e.glow_enabled = true
	e.glow_intensity = 0.55
	e.glow_bloom = 0.03
	e.glow_hdr_threshold = 1.15
	e.ssao_enabled = Settings.quality >= 1
	e.ssao_radius = 0.5
	var we := WorldEnvironment.new()
	we.environment = e
	vp.add_child(we)
	cam = Camera3D.new()
	cam.fov = 26.0
	vp.add_child(cam)
	cam.current = true
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-42, -32, 0)
	key.light_color = Color(1.0, 0.98, 0.95)
	key.light_energy = 1.25
	key.shadow_enabled = true
	key.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	key.directional_shadow_max_distance = 70.0
	key.shadow_blur = 1.5
	vp.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(28, 150, 0)
	rim.light_color = Color(0.15, 0.55, 1.0)
	rim.light_energy = 2.2
	vp.add_child(rim)
	sweep = SpotLight3D.new()
	sweep.spot_angle = 16.0
	sweep.spot_range = 24.0
	sweep.light_color = Color(0.85, 0.94, 1.0)
	sweep.light_energy = 0.0
	vp.add_child(sweep)
	pulse = OmniLight3D.new()
	pulse.position = Vector3(-7.3, 0.2, 2.6)
	pulse.omni_range = 9.0
	pulse.light_color = Color(0.25, 0.65, 1.0)
	pulse.light_energy = 0.0
	vp.add_child(pulse)


func _metal(col: Color, metal: float, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.metallic = metal
	m.roughness = rough
	m.clearcoat_enabled = true
	m.clearcoat = 0.6
	m.clearcoat_roughness = 0.12
	return m


## Metall mit senkrechtem Verlauf (v0 oben, v1 unten in Bildkoordinaten der Vorlage): gibt den Buchstaben Tiefe
func _graded(top: Color, low: Color, v0: float, v1: float, metal: float, rough: float) -> StandardMaterial3D:
	var m := _metal(Color.WHITE, metal, rough)
	var g := GradientTexture2D.new()
	g.gradient = Gradient.new()
	g.gradient.offsets = PackedFloat32Array([v0, v1])
	g.gradient.colors = PackedColorArray([top, low])
	g.fill_from = Vector2(0, 0)
	g.fill_to = Vector2(0, 1)
	g.height = 256
	m.albedo_texture = g
	m.texture_repeat = false
	return m


func _materials() -> void:
	var shield := _metal(Color(0.70, 1.04, 1.14), 0.30, 0.24)
	shield.albedo_texture = load("res://assets/branding/studio/schild_farbe.png")
	mats["S"] = shield
	var pad := shield.duplicate() as StandardMaterial3D
	pad.albedo_color = Color(0.82, 1.18, 1.32)
	pad.roughness = 0.20
	mats["C"] = pad
	keys = _metal(Color(0.92, 0.96, 1.0), 0.0, 0.3)
	keys.emission_enabled = true
	keys.emission = Color(0.55, 0.85, 1.0)
	mats["L"] = keys
	mats["R"] = _graded(Color(1.0, 1.0, 1.0), Color(0.46, 0.55, 0.68), 0.22, 0.56, 0.80, 0.22)            # gebürstetes helles Metall
	mats["G"] = _graded(Color(0.04, 0.52, 1.0), Color(0.0, 0.13, 0.62), 0.64, 0.86, 0.60, 0.20)             # Blau aus dem Schild
	mats["D"] = _metal(Color(0.70, 0.78, 0.88), 0.6, 0.35)


## ein Teil einfliegen lassen: t0 Start, dur Dauer, from Versatz, rot Drehung am Anfang
func _fly(n: String, t: float, t0: float, dur: float, from: Vector3, rot: Vector3, over := 1.2) -> void:
	var p: Array = parts[n]
	var k := (t - t0) / dur
	var c: MeshInstance3D = p[0]
	c.visible = k > 0.0
	var e := back_out(k, over)
	c.position = p[1] + from * (1.0 - e)
	c.rotation = rot * (1.0 - ease_out(k))


func update(t: float) -> void:
	var vs := size if size.x > 1.0 else get_viewport_rect().size
	var asp := vs.x / maxf(vs.y, 1.0)
	back.set_shader_parameter("aspect", asp)
	back.set_shader_parameter("k", ease_out(t / 1.2))
	# Kamera: langsame Fahrt von der Seite nach vorn; Abstand so, dass das Logo in jedes Format passt
	var yaw := deg_to_rad(lerpf(-34.0, 15.0, ease_out(t / 4.8)))
	var need := 11.6 / (tan(deg_to_rad(13.0)) * minf(asp, 1.9))
	var dist := need * lerpf(0.86, 1.0, ease_out(t / 3.2))
	cam.position = Vector3(sin(yaw) * dist, 1.5 - 0.6 * ease_out(t / 4.0), cos(yaw) * dist)
	cam.look_at(Vector3(lerpf(-2.6, 0.0, ease_out(t / 2.2)), 0.0, 0.2))
	# Schild setzt sich zusammen, Controller rastet davor ein
	for i in 8:
		var a := i * 2.4
		_fly("S%d" % i, t, 0.12 + i * 0.045, 0.75, Vector3(cos(a) * 5.0, sin(a) * 4.0, 7.0 - i), Vector3(sin(a) * 1.6, cos(a) * 1.8, a * 0.25), 0.5)
	_fly("C", t, 0.75, 0.50, Vector3(0, 0.6, 11.0), Vector3(0.5, -0.9, 0.35), 0.4)
	for i in 7:
		_fly("L%d" % i, t, 0.75, 0.50, Vector3(0, 0.6, 11.0), Vector3.ZERO, 0.4)
		parts["L%d" % i][0].visible = t > 1.18
	var hit := exp(-(t - 1.2) * 3.2) if t > 1.2 else 0.0
	keys.emission_energy_multiplier = 0.55 + 4.5 * hit if t > 1.2 else 0.0
	pulse.light_energy = 14.0 * hit
	back.set_shader_parameter("pulse", hit * 0.6)
	if t > 1.2 and not _hit:
		_hit = true
		dust.emitting = true
		if t < 2.0:
			Sfx.play("impact", 0.35)
	# Buchstaben klappen nacheinander auf
	for i in 10:
		_fly("R%d" % i, t, 1.25 + i * 0.065, 0.55, Vector3(0, -0.4, -2.2), Vector3(-PI * 0.55, 0, 0), 1.6)
	for i in 4:
		_fly("G%d" % i, t, 2.0 + i * 0.09, 0.50, Vector3(0, 0, 4.5), Vector3(0, PI * 0.5, 0), 0.9)
	for i in 15:
		_fly("D%02d" % i, t, 2.35 + i * 0.03, 0.40, Vector3(0.8, 0, 0), Vector3(0, 1.2, 0), 0.4)
	for n in mirror:
		var c: MeshInstance3D = parts[n][0]
		var r: MeshInstance3D = mirror[n]
		r.visible = c.visible
		r.transform = Transform3D(Basis.from_scale(Vector3(1, -1, 1)), Vector3(0, 2.0 * FLOOR, 0)) * c.transform
	# Lichtstreif
	var s := clampf((t - 2.7) / 1.3, 0.0, 1.0)
	sweep.light_energy = 34.0 * sin(s * PI)
	sweep.position = Vector3(lerpf(-12.0, 13.0, s), 3.5, 9.0)
	sweep.look_at(Vector3(lerpf(-11.0, 11.0, s), 0.0, 0.0))

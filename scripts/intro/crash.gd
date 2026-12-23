extends Node3D
## Zweiter Teil des Intros aus der Sicht des Überlebenden:
## Erwachen im Cockpit, Ausstieg, Blick auf das Wrack, Scan der Umgebung, Übergabe an den Spieler.

const G := preload("res://scripts/view3d/meshgen.gd")
const M := preload("res://scripts/view3d/mat.gd")
const Nature := preload("res://scripts/view3d/nature.gd")

const T_WAKE := 27.0
const T_FALL := 46.8
const T_LEVER := 48.6
const T_BLOW := 50.8
const T_OUT := 51.6
const T_STAND := 56.2
const T_HUD := 63.0
const T_ORE := 74.6
const PILOT := preload("res://scripts/view3d/pilot.gd")
const T_ARM := 78.8
const HATCH := Vector3(-0.42, 0.92, 1.035)
const ORE := Vector3(9.4, 0.0, 10.2)
const SCRAP := Vector3(7.7, 0.0, 7.75)

var stage = null
var pit: Node3D                 # Cockpit
var screens: Array = []
var pit_mat: ShaderMaterial
var spark_l: OmniLight3D
var sparks: Array = []
var lever: Node3D
var hatch: Node3D
var arm: Node3D
var arms: Dictionary
var holo: MeshInstance3D
var burst: CPUParticles3D
var wind_dust: CPUParticles3D
var _next_spark := 28.0
var _blown := false
var _sun_set := false
var rng := RandomNumberGenerator.new()


func setup(s) -> void:
	stage = s
	rng.seed = 12
	_build_pit()
	_build_outside()
	_build_arm()


func _rb(p: Node3D, size: Vector3, mat: Material, pos: Vector3, rot := Vector3.ZERO, r := 0.03) -> MeshInstance3D:
	return M.add(p, G.rbox(size, minf(r, minf(size.x, minf(size.y, size.z)) * 0.45)), mat, pos, rot)


# ---------------------------------------------------------------- Cockpit
## Netze, Bedientafeln und gebackenes Licht stammen aus tools/cockpit
func _teil(p: Node3D, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	mi.layers = stage.PIT_LAYER
	p.add_child(mi)
	return mi


func _build_pit() -> void:
	pit = Node3D.new()
	pit.position = Vector3(0.6, 0.62, 0)
	pit.rotation = Vector3(0.24, 0.10, -0.10)          # das Wrack liegt schief
	add_child(pit)
	var res: Resource = load("res://assets/cockpit/cockpit.res")
	pit_mat = ShaderMaterial.new()
	pit_mat.shader = preload("res://scripts/intro/cockpit.gdshader")
	pit_mat.set_shader_parameter("tafeln", load("res://assets/cockpit/tafeln.png"))
	pit_mat.set_shader_parameter("tafeln_h", load("res://assets/cockpit/tafeln_hoehe.png"))
	pit_mat.set_shader_parameter("noise_tex", Gfx.terrain("macro"))
	_teil(pit, res.get_meta("cockpit"), pit_mat)
	# Notausstieg rechts mit Hebel
	hatch = Node3D.new()
	hatch.position = HATCH
	pit.add_child(hatch)
	_teil(hatch, res.get_meta("luke"), pit_mat)
	lever = Node3D.new()
	lever.position = Vector3(0.0, 0.04, -0.06)
	hatch.add_child(lever)
	_teil(lever, res.get_meta("hebel"), pit_mat)
	# Beschriftung der Lampen und Tasten
	var tm := StandardMaterial3D.new()
	tm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tm.albedo_texture = load("res://assets/cockpit/schrift.png")
	tm.vertex_color_use_as_albedo = true
	tm.vertex_color_is_srgb = true
	tm.disable_fog = true
	_teil(pit, res.get_meta("schrift"), tm).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Bildschirme
	var i := 0
	for e in res.get_meta("schirme"):
		var q := QuadMesh.new()
		q.size = e[1]
		var m := ShaderMaterial.new()
		m.shader = preload("res://scripts/intro/schirm.gdshader")
		m.set_shader_parameter("bild", load("res://assets/cockpit/schirme.png"))
		m.set_shader_parameter("scheibe", load("res://assets/cockpit/scheibe.png"))
		m.set_shader_parameter("noise_tex", Gfx.terrain("macro"))
		m.set_shader_parameter("nr", i)
		var mi := _teil(pit, q, m)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.transform = e[0]
		screens.append(m)
		i += 1
	# geborstene Scheibe als gebogene Fläche, Seitenscheiben nur staubig
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var prof := [Vector2(1.42, 0.82), Vector2(1.34, 0.96), Vector2(1.22, 1.13), Vector2(1.07, 1.31), Vector2(0.90, 1.47), Vector2(0.68, 1.60), Vector2(0.44, 1.69)]
	for j in prof.size():
		for k in 13:
			var u := k / 12.0
			st.set_uv(Vector2(u, 1.0 - float(j) / (prof.size() - 1)))
			st.set_normal(Vector3(-0.7, -0.7, 0))
			st.add_vertex(Vector3(prof[j].x, prof[j].y, lerpf(-1.0, 1.0, u) * lerpf(1.0, 0.86, float(j) / 6.0)))
	for j in prof.size() - 1:
		for k in 12:
			var a := j * 13 + k
			for q in [a, a + 1, a + 14, a, a + 14, a + 13]:
				st.add_index(q)
	var side := SurfaceTool.new()
	side.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rim: PackedVector3Array = res.get_meta("seitenfenster")
	for s in [-1.0, 1.0]:
		for k in range(1, rim.size() - 1):
			for q in [rim[0], rim[k], rim[k + 1]]:
				side.set_uv(Vector2(q.x * 0.8 + s, q.y * 0.8))
				side.set_normal(Vector3(0, 0, -s))
				side.add_vertex(Vector3(q.x, q.y, q.z * s))
	for e in [[st, 0.0], [side, 1.0]]:
		var gm := ShaderMaterial.new()
		gm.shader = preload("res://scripts/intro/scheibe.gdshader")
		gm.set_shader_parameter("scheibe", load("res://assets/cockpit/scheibe.png"))
		gm.set_shader_parameter("sonne", stage.site_sun.normalized())
		gm.set_shader_parameter("klar", e[1])
		_teil(pit, e[0].commit(), gm).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Funken aus Pult und Decke
	spark_l = M.light(pit, Vector3(0.7, 0.9, 0.6), Color(0.75, 0.85, 1.0), 3.0)
	spark_l.light_energy = 0.0
	spark_l.light_specular = 0.5
	for e in [Vector3(0.62, 0.50, 0.72), Vector3(0.02, 1.58, -0.42), Vector3(0.66, 0.48, -0.42)]:
		var p: CPUParticles3D = stage._streaks(pit, e, 26, 0.7, Vector2(0.7, 2.6), Color(1.0, 0.75, 0.4), Vector2(0.0022, 0.018))
		p.gravity = Vector3(0, -5, 0)
		p.one_shot = true
		p.explosiveness = 0.9
		p.material_override.albedo_color = Color(1.0, 0.8, 0.6)
		sparks.append(p)
	# Rauch aus den Konsolen
	for e in [Vector3(0.70, 0.58, 0.62), Vector3(0.72, 0.60, -0.80)]:
		var sm: CPUParticles3D = stage._puffs(pit, e, 26, 4.0, Vector2(0.14, 0.26), Vector2(0.4, 2.6), 0.30, Vector3(-0.15, 1, 0), 16.0,
			[[0.0, Color(0.42, 0.40, 0.40, 0.0)], [0.15, Color(0.36, 0.34, 0.34, 0.16)], [1.0, Color(0.30, 0.28, 0.28, 0.0)]])
		sm.preprocess = 4.0
		sm.emitting = true


# ---------------------------------------------------------------- draußen
func _build_outside() -> void:
	# Eisenfels
	for i in 9:
		var mi := MeshInstance3D.new()
		mi.mesh = Nature.ore_deposit(1, i % 2)
		var a := i * 2.4
		var d := 0.25 + sqrt(float(i)) * 0.62
		mi.position = ORE + Vector3(cos(a) * d, -0.05, sin(a) * d)
		mi.rotation.y = a * 1.7
		mi.scale = Vector3.ONE * lerpf(2.3, 0.75, i / 8.0) * Vector3(1, 1.15, 1)
		var om: ShaderMaterial = mi.mesh.surface_get_material(0).duplicate()
		om.set_shader_parameter("richness", 0.62)
		mi.material_override = om
		add_child(mi)
	# abgerissene Stücke der Außenhaut
	const Aurora := preload("res://scripts/view3d/aurora.gd")
	for e in [[1, Vector3(0, 0.30, 0), Vector3(0.95, 0.5, 0.35), 1.7], [4, Vector3(0.62, 0.05, 0.42), Vector3(-0.12, 1.2, 0.10), 1.5], [7, Vector3(-0.55, 0.05, 0.34), Vector3(0.10, 2.0, -0.08), 1.3]]:
		var d := Aurora.debris(e[0], stage.SITE_DUST)
		d.position = SCRAP + e[1]
		d.rotation = e[2]
		d.scale = Vector3.ONE * e[3]
		add_child(d)
	burst = stage._puffs(self, Vector3(0.6, 1.0, 1.9), 60, 2.4, Vector2(0.7, 1.4), Vector2(0.6, 3.0), 4.0, Vector3(0.2, 0.15, 1), 38.0,
		[[0.0, Color(0.60, 0.50, 0.41, 0.0)], [0.06, Color(0.58, 0.48, 0.39, 0.85)], [0.5, Color(0.50, 0.42, 0.35, 0.45)], [1.0, Color(0.45, 0.38, 0.32, 0.0)]])
	burst.one_shot = true
	burst.explosiveness = 0.85
	# treibender Staub
	wind_dust = stage._puffs(self, Vector3(6, 0.5, 3), 46, 7.0, Vector2(1.4, 3.2), Vector2(0.6, 1.8), 1.6, Vector3(-1, 0.04, 0.35), 10.0,
		[[0.0, Color(0.58, 0.50, 0.42, 0.0)], [0.3, Color(0.58, 0.50, 0.42, 0.085)], [0.7, Color(0.58, 0.50, 0.42, 0.07)], [1.0, Color(0.55, 0.48, 0.40, 0.0)]])
	wind_dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	wind_dust.emission_box_extents = Vector3(12, 0.4, 9)
	wind_dust.preprocess = 7.0
	wind_dust.emitting = true


func _build_arm() -> void:
	# linker Arm des Piloten mit Handgelenk-Scanner, hängt an der Kamera
	arm = Node3D.new()
	stage.cam.add_child(arm)
	arms = PILOT.arms(preload("res://scripts/view3d/models.gd").gun)
	arm.add_child(arms["root"])
	PILOT.arms_pose(arms, "fp_scan", 0.0)
	holo = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.17, 0.12)
	holo.mesh = q
	var hm := StandardMaterial3D.new()
	hm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	hm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hm.albedo_texture = load("res://assets/tex3d/holo_screen.png")
	hm.albedo_color = Color(0.4, 1.2, 1.5, 0.9)
	hm.cull_mode = BaseMaterial3D.CULL_DISABLED
	hm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	holo.material_override = hm
	holo.position = Vector3(-0.105, -0.015, -0.395)
	arm.add_child(holo)
	arm.visible = false


# ---------------------------------------------------------------- Ablauf
static func ez(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return x * x * x * (x * (x * 6.0 - 15.0) + 10.0)


func update(t: float, dt: float) -> void:
	var cam: Camera3D = stage.cam
	var inside := t < T_OUT
	if pit.visible != inside or not _sun_set:
		_sun_set = true
		stage.near_sun(inside)
	pit.visible = inside
	stage.wreck.visible = not inside
	stage.fires_on(not inside)
	burst.visible = not inside
	wind_dust.visible = not inside
	if inside:
		_cockpit(t, dt, cam)
	else:
		_outside(t, dt, cam)
	arm.visible = t > T_ARM - 0.2
	if arm.visible:
		var k := ez((t - T_ARM) / 1.1)
		PILOT.arms_pose(arms, "fp_scan", fposmod(t * 0.4, 1.0))
		arm.position = Vector3(-0.10 * (1.0 - k), lerpf(-0.48, 0.0, k), 0.0)
		arm.rotation = Vector3(-0.35 * (1.0 - k) + 0.012 * sin(t * 1.9), 0.015 * sin(t * 1.3), 0.25 * (1.0 - k))
		holo.visible = t > T_ARM + 0.8 and fmod(t * 9.0, 7.0) > 0.4
		holo.scale = Vector3.ONE * ez((t - T_ARM - 0.8) * 3.0)


func _look(cam: Camera3D, p: Vector3, to: Vector3, fov: float, roll: float) -> void:
	cam.fov = fov
	cam.look_at_from_position(p, to, Vector3.UP.rotated((to - p).normalized(), roll))


func _cockpit(t: float, dt: float, cam: Camera3D) -> void:
	# Warnlicht im Takt des Pieptons
	var ph := fmod(t - T_WAKE, 1.3)
	pit_mat.set_shader_parameter("rot", 0.10 + 0.95 * exp(-ph * 3.2) * smoothstep(0.0, 0.08, ph))
	pit_mat.set_shader_parameter("puls", 1.0 if fmod(t, 0.65) < 0.36 else 0.08)
	for i in screens.size():
		screens[i].set_shader_parameter("life", clampf((t - 27.6 - i * 0.35) * 0.6, 0.0, 1.0))
	var an := clampf((t - 27.4) / 1.6, 0.0, 1.0)
	pit_mat.set_shader_parameter("strom", an if an >= 1.0 or fmod(t * 11.0, 1.7) > 0.6 else an * 0.25)
	spark_l.light_energy = maxf(0.0, spark_l.light_energy - dt * 3.5)
	if t > _next_spark:
		_next_spark = t + rng.randf_range(0.9, 2.6)
		var s: CPUParticles3D = sparks[rng.randi() % sparks.size()]
		s.restart()
		spark_l.position = s.position + Vector3(-0.1, 0.1, 0)
		spark_l.light_energy = 0.7
		Sfx.play("laser", 0.12, 0.5)
	# Kopf: benommen, sieht erst zur Scheibe, dann auf die Anzeigen
	var br := Vector3(0, sin(t * 1.7) * 0.007, 0)
	var eye := Vector3(-0.02, 1.02, 0.02) + br
	var look := Vector3(1.2, 1.22, 0.10)
	var roll := 0.16
	var fov := 66.0
	var a := ez((t - 30.5) / 2.6)
	look = look.lerp(Vector3(0.95, 0.62, -0.28), a)                         # Bildschirme
	look = look.lerp(Vector3(0.95, 0.66, 0.36), ez((t - 35.6) / 2.2))
	look = look.lerp(Vector3(1.10, 1.24, 0.05), ez((t - 41.2) / 1.8))      # Himmel
	look += Vector3(0, sin(t * 0.9) * 0.02, sin(t * 0.63) * 0.03)
	if t > T_FALL:
		# Gurt auf, Sturz auf den schrägen Boden, Blick zum Notausstieg
		var f := clampf((t - T_FALL) / 0.55, 0.0, 1.0)
		var hitk := exp(-maxf(t - T_FALL - 0.55, 0.0) * 5.0) * float(f >= 1.0)
		eye = eye.lerp(Vector3(-0.30, 0.42, 0.50), f * f)
		roll = lerpf(0.16, 0.42, f) * lerpf(1.0, 0.35, ez((t - T_LEVER + 0.6) / 1.4))
		look = look.lerp(Vector3(-0.30, 0.55, 1.0), ez((t - T_FALL) / 0.8))
		eye = eye.lerp(Vector3(-0.40, 0.84, 0.32), ez((t - T_FALL - 0.9) / 1.4))
		look = look.lerp(Vector3(-0.42, 0.98, 1.03), ez((t - T_FALL - 0.9) / 1.0))
		eye += Vector3(sin(t * 60.0), sin(t * 71.0), 0) * 0.02 * hitk
		fov = 62.0
	lever.rotation.z = -1.9 * ez((t - T_LEVER - 0.6) / 0.9)
	if t > T_LEVER + 0.4:
		eye += Vector3(sin(t * 53.0), sin(t * 47.0), 0) * 0.004
	if t >= T_BLOW:
		var b := (t - T_BLOW) / 0.8
		hatch.position = HATCH + Vector3(0.1, 0.2, 3.4) * b
		hatch.rotation = Vector3(b * 1.8, 0, b * 0.8)
		pit_mat.set_shader_parameter("raus", clampf(b * 3.0, 0.0, 1.0))
	_look(cam, pit.to_global(eye), pit.to_global(look), fov, roll)


func _outside(t: float, _dt: float, cam: Camera3D) -> void:
	if not _blown:
		_blown = true
		burst.restart()
	# Kriechen durch den Staub, Aufstehen, Umdrehen
	var k := ez((t - T_OUT) / (T_STAND - T_OUT))
	var crawl := sin(t * 3.4) * 0.05 * (1.0 - ez((t - T_STAND + 1.0) / 1.0))
	var eye := Vector3(0.7, 0.42, 1.6).lerp(Vector3(2.9, 0.40, 6.6), k) + Vector3(crawl, absf(crawl) * 0.6, 0)
	var look := Vector3(2.4, 0.05, 4.4).lerp(Vector3(6.0, 0.25, 12.0), k)
	var roll := 0.10 * (1.0 - k) + crawl * 0.6
	var up := ez((t - T_STAND) / 1.6)
	eye = eye.lerp(Vector3(3.3, 1.12, 7.6), up)
	look = look.lerp(Vector3(8.0, 1.0, 14.0), up)
	# Blick zurück auf das Wrack und die Furche
	var back := ez((t - T_STAND - 0.9) / 2.2) * (1.0 - ez((t - T_HUD - 1.2) / 2.8))
	var yaw_a := atan2(-(look.x - eye.x), -(look.z - eye.z))
	var tgt := Vector3(-1.4, 1.05, 0).lerp(Vector3(0.2, 1.3, 0), ez((t - T_STAND - 3.0) / 4.0))
	var yaw_b := atan2(-(tgt.x - eye.x), -(tgt.z - eye.z))
	var pitch := lerpf(-0.06, 0.02, back)
	# danach Umgebung absuchen bis zum Eisenfels
	var scan := ez((t - T_HUD - 1.2) / 2.8)
	var pan := ez((t - T_ORE + 1.6) / 2.2)
	var yaw_c := yaw_a - 0.75 + 0.95 * ez((t - T_HUD - 3.6) / 6.5)
	var yaw_d := atan2(-(ORE.x - 1.1 - eye.x), -(ORE.z - 2.0 - eye.z))
	var yaw := yaw_a
	if t < T_HUD + 1.2:
		yaw = lerp_angle(yaw_a, yaw_b, back)
	else:
		yaw = lerp_angle(lerp_angle(yaw_b, yaw_c, scan), yaw_d, pan)
	pitch = lerpf(pitch, -0.13, pan)
	var step := ez((t - T_ORE) / 3.6)
	eye += Vector3(1.9, 0.02 * sin(t * 6.0) * step * (1.0 - step) * 4.0, 0.7) * step
	eye.y += sin(t * 1.6) * 0.008
	if t < T_STAND + 0.9:
		_look(cam, eye, look, 70.0, roll)
	else:
		var d := Vector3(-sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch))
		_look(cam, eye, eye + d, lerpf(lerpf(70.0, 44.0, back * (1.0 - scan)), 58.0, pan), sin(t * 0.7) * 0.008)

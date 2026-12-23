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
const T_ARM := 78.8
const ORE := Vector3(9.4, 0.0, 10.2)
const SCRAP := Vector3(7.7, 0.0, 7.75)

var stage = null
var pit: Node3D                 # Cockpit
var screens: Array = []
var red: OmniLight3D
var spark_l: OmniLight3D
var sparks: Array = []
var lever: Node3D
var hatch: Node3D
var arm: Node3D
var holo: MeshInstance3D
var burst: CPUParticles3D
var wind_dust: CPUParticles3D
var _next_spark := 28.0
var _blown := false
var rng := RandomNumberGenerator.new()


func setup(s) -> void:
	stage = s
	rng.seed = 12
	_build_pit()
	_build_outside()
	_build_arm()


# ---------------------------------------------------------------- Cockpit
func _rb(p: Node3D, size: Vector3, mat: Material, pos: Vector3, rot := Vector3.ZERO, r := 0.03) -> MeshInstance3D:
	return M.add(p, G.rbox(size, minf(r, minf(size.x, minf(size.y, size.z)) * 0.45)), mat, pos, rot)


func _build_pit() -> void:
	pit = Node3D.new()
	pit.position = Vector3(0.6, 0.62, 0)
	pit.rotation = Vector3(0.24, 0.10, -0.10)          # das Wrack liegt schief
	add_child(pit)
	var dark := M.paint(Color(0.075, 0.078, 0.088), 0.62)
	var grey := M.paint(Color(0.20, 0.205, 0.22), 0.55)
	var steel := M.metal(Color(0.45, 0.46, 0.48), 0.85, 0.35)
	var rub := M.rubber()
	var org := M.paint(Color(0.85, 0.32, 0.06), 0.45)
	# Pult mit Blendschutz
	_rb(pit, Vector3(0.62, 0.34, 2.10), dark, Vector3(1.12, 0.50, 0), Vector3(0, 0, -0.42), 0.09)
	_rb(pit, Vector3(0.10, 0.75, 2.16), dark, Vector3(0.98, 0.16, 0), Vector3(0, 0, 0.10), 0.03)
	_rb(pit, Vector3(0.46, 0.07, 2.16), rub, Vector3(1.20, 0.815, 0), Vector3(0, 0, 0.06), 0.034)
	_rb(pit, Vector3(0.70, 0.44, 0.46), dark, Vector3(0.72, 0.20, 0), Vector3(0, 0, 0.16), 0.08)
	# Bildschirme
	for i in 5:
		var z := (i - 2) * 0.395
		_rb(pit, Vector3(0.035, 0.265, 0.36), grey, Vector3(0.795, 0.655, z), Vector3(0, -z * 0.18, -0.42), 0.015)
		var q := QuadMesh.new()
		q.size = Vector2(0.325, 0.225)
		var m := ShaderMaterial.new()
		m.shader = preload("res://scripts/intro/screen.gdshader")
		m.set_shader_parameter("seed", float(i) * 3.7)
		m.set_shader_parameter("kind", [2, 0, 1, 0, 2][i])
		var mi := MeshInstance3D.new()
		mi.mesh = q
		mi.material_override = m
		var fb := Basis.from_euler(Vector3(0, -z * 0.18, -0.42))
		mi.position = Vector3(0.795, 0.655, z) + fb * Vector3(-0.021, 0, 0)
		mi.basis = fb * Basis(Vector3.UP, -PI * 0.5)
		pit.add_child(mi)
		screens.append(m)
	# Schalter, Regler und Lämpchen in Reihen
	var cols := [Color(1.0, 0.12, 0.06), Color(1.0, 0.55, 0.1), Color(0.3, 0.32, 0.36)]
	for row in 3:
		for i in 17:
			var z := (i - 8) * 0.112 + rng.randf_range(-0.01, 0.01)
			var k := rng.randi() % 5
			var on: Material = M.emissive(cols[0 if k == 0 else 1], 1.6) if k < 2 else grey
			var base := Vector3(0.800 - row * 0.022 + absf(z) * 0.03, 0.475 - row * 0.046, z)
			if absf(z) < 0.25 and row > 0:
				continue
			if k == 4:
				M.add(pit, G.rcyl(0.018, 0.018, 0.05, 12), steel, base, Vector3(0, 0, 1.15))
			else:
				_rb(pit, Vector3(0.020, 0.028, 0.055), on, base, Vector3(0, 0, -0.42), 0.006)
	# Schubhebel auf der Mittelkonsole
	for i in 2:
		M.add(pit, G.rcyl(0.014, 0.014, 0.24, 12), steel, Vector3(0.60, 0.52, -0.07 + i * 0.14), Vector3(0, 0, 0.4 + i * 0.35))
		M.sphere(pit, 0.034, rub, Vector3(0.55 - i * 0.05, 0.635 - i * 0.02, -0.07 + i * 0.14), Vector3(1, 0.8, 1.3))
	# Rahmen der Scheibe
	for z in [-1.02, -0.36, 0.36, 1.02]:
		M.add(pit, G.sweep(([Vector3(1.42, 0.78, z), Vector3(1.24, 1.12, z * 0.985), Vector3(0.90, 1.48, z * 0.93), Vector3(0.42, 1.70, z * 0.86)]), 0.040, 12), grey, Vector3.ZERO)
	for e in [[Vector3(1.42, 0.80, 0), 2.1], [Vector3(0.44, 1.70, 0), 1.86]]:
		_rb(pit, Vector3(0.10, 0.09, e[1]), grey, e[0], Vector3.ZERO, 0.035)
	# geborstene Scheibe als gebogene Fläche
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var prof := [Vector2(1.42, 0.82), Vector2(1.34, 0.96), Vector2(1.22, 1.13), Vector2(1.07, 1.31), Vector2(0.90, 1.47), Vector2(0.68, 1.60), Vector2(0.44, 1.69)]
	for j in prof.size():
		for i in 13:
			var u := i / 12.0
			st.set_uv(Vector2(u, float(j) / (prof.size() - 1)))
			st.set_normal(Vector3(-0.7, -0.7, 0))
			st.add_vertex(Vector3(prof[j].x, prof[j].y, lerpf(-1.0, 1.0, u) * lerpf(1.0, 0.86, float(j) / 6.0)))
	for j in prof.size() - 1:
		for i in 12:
			var a := j * 13 + i
			for q in [a, a + 1, a + 14, a, a + 14, a + 13]:
				st.add_index(q)
	var gl := MeshInstance3D.new()
	gl.mesh = st.commit()
	var gm := ShaderMaterial.new()
	gm.shader = preload("res://scripts/intro/glass.gdshader")
	gm.set_shader_parameter("dirt", Gfx.terrain("macro"))
	gl.material_override = gm
	gl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pit.add_child(gl)
	# Decke mit Schalttafel, Wände, Boden
	_rb(pit, Vector3(1.9, 0.10, 1.9), dark, Vector3(-0.52, 1.74, 0), Vector3(0, 0, 0.03), 0.04)
	_rb(pit, Vector3(0.72, 0.09, 0.62), grey, Vector3(-0.02, 1.665, 0), Vector3(0, 0, -0.10), 0.03)
	for i in 28:
		var k := rng.randi() % 6
		_rb(pit, Vector3(0.030, 0.03, 0.022), M.emissive(cols[mini(k, 1)], 1.4) if k < 2 else steel, Vector3(-0.28 + (i % 7) * 0.085, 1.610 + (i % 7) * -0.008 + 0.012, -0.21 + (i / 7) * 0.14), Vector3(0, 0, -0.10), 0.006)
	for s in [-1.0, 1.0]:
		_rb(pit, Vector3(2.9, 1.5, 0.08), dark, Vector3(-0.35, 0.95, s * 1.10), Vector3(s * 0.08, 0, 0), 0.03)
		_rb(pit, Vector3(0.75, 1.25, 0.07), dark, Vector3(1.22, 0.62, s * 1.075), Vector3(s * 0.08, 0, 0), 0.03)
		_rb(pit, Vector3(1.7, 0.26, 0.24), grey, Vector3(0.10, 0.42, s * 0.98), Vector3.ZERO, 0.05)
		for i in 5:
			M.add(pit, G.sweep(([Vector3(-1.3 + i * 0.52, 0.25, s * 1.05), Vector3(-1.3 + i * 0.52, 1.0, s * 1.08), Vector3(-1.3 + i * 0.52, 1.55, s * 0.99), Vector3(-1.3 + i * 0.52, 1.70, s * 0.72)]), 0.034, 10), grey, Vector3.ZERO)
	_rb(pit, Vector3(3.2, 0.08, 2.2), dark, Vector3(-0.2, -0.04, 0), Vector3.ZERO, 0.03)
	_rb(pit, Vector3(0.08, 1.8, 2.1), dark, Vector3(-1.55, 0.9, 0), Vector3.ZERO, 0.03)
	# heraushängende Kabel
	for i in 9:
		var x := rng.randf_range(-0.6, 0.7)
		var z := rng.randf_range(-0.85, 0.85)
		var l := rng.randf_range(0.18, 0.55)
		var o := Vector3(rng.randf_range(-0.12, 0.12), 0, rng.randf_range(-0.12, 0.12))
		M.add(pit, G.sweep(([Vector3(x, 1.70, z), Vector3(x, 1.70 - l * 0.5, z) + o * 0.4, Vector3(x, 1.70 - l * 0.92, z) + o, Vector3(x, 1.70 - l * 0.86, z) + o * 2.0]), 0.008 + rng.randf() * 0.006, 7), rub if i % 3 != 0 else org, Vector3.ZERO)
	# Notausstieg rechts mit Hebel
	hatch = Node3D.new()
	hatch.position = Vector3(-0.42, 0.92, 1.035)
	pit.add_child(hatch)
	_rb(hatch, Vector3(0.78, 1.10, 0.07), grey, Vector3.ZERO, Vector3.ZERO, 0.032)
	var hz := M.textured("res://assets/tex3d/hazard.png", Color(0.9, 0.9, 0.9), 2.4)
	_rb(hatch, Vector3(0.70, 0.09, 0.02), hz, Vector3(0, 0.44, -0.04), Vector3.ZERO, 0.008)
	_rb(hatch, Vector3(0.70, 0.09, 0.02), hz, Vector3(0, -0.44, -0.04), Vector3.ZERO, 0.008)
	var lb := Label3D.new()
	lb.text = "NOTAUSSTIEG"
	lb.font_size = 64
	lb.pixel_size = 0.0012
	lb.modulate = Color(1.0, 0.35, 0.2)
	lb.position = Vector3(0, 0.29, -0.040)
	lb.rotation.y = PI
	hatch.add_child(lb)
	lever = Node3D.new()
	lever.position = Vector3(0.0, 0.04, -0.06)
	hatch.add_child(lever)
	M.add(hatch, G.rcyl(0.075, 0.075, 0.05, 24), steel, Vector3(0, 0.04, -0.045), Vector3(PI * 0.5, 0, 0))
	M.add(lever, G.rcyl(0.019, 0.019, 0.30, 14), M.paint(Color(0.85, 0.05, 0.03), 0.35), Vector3(0, 0.14, -0.03))
	M.add(lever, G.rcyl(0.030, 0.030, 0.13, 14), rub, Vector3(0, 0.27, -0.03))
	# Licht: pulsierendes Rot, etwas Himmel von vorn
	red = M.light(pit, Vector3(0.05, 1.45, -0.25), Color(1.0, 0.10, 0.05), 3.6)
	var sky := M.light(pit, Vector3(1.0, 1.35, 0.1), Color(0.62, 0.50, 0.95), 2.6)
	sky.light_energy = 0.9
	sky.light_specular = 0.08
	red.light_specular = 0.12
	spark_l = M.light(pit, Vector3(0.7, 0.9, 0.6), Color(0.75, 0.85, 1.0), 3.0)
	spark_l.light_energy = 0.0
	spark_l.light_specular = 0.2
	for e in [Vector3(0.80, 0.62, 0.72), Vector3(0.1, 1.62, -0.55), Vector3(0.86, 0.55, -0.30)]:
		var p: CPUParticles3D = stage._streaks(pit, e, 26, 0.7, Vector2(0.7, 2.6), Color(1.0, 0.75, 0.4), Vector2(0.0022, 0.018))
		p.gravity = Vector3(0, -5, 0)
		p.one_shot = true
		p.explosiveness = 0.9
		p.material_override.albedo_color = Color(1.0, 0.8, 0.6)
		sparks.append(p)
	# Rauch aus den Konsolen
	for e in [Vector3(0.90, 0.72, 0.55), Vector3(0.95, 0.70, -0.75)]:
		var sm: CPUParticles3D = stage._puffs(pit, e, 26, 4.0, Vector2(0.14, 0.26), Vector2(0.5, 2.6), 0.30, Vector3(-0.15, 1, 0), 16.0,
			[[0.0, Color(0.35, 0.28, 0.28, 0.0)], [0.15, Color(0.30, 0.25, 0.26, 0.22)], [1.0, Color(0.2, 0.18, 0.2, 0.0)]])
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
	# abgebrochenes Metall
	var white := M.paint(Color(0.70, 0.70, 0.69), 0.55)
	var steel := M.metal(Color(0.42, 0.42, 0.44), 0.85, 0.45)
	var dark := M.paint(Color(0.05, 0.05, 0.055), 0.8)
	for e in [[Vector3(0.9, 0.035, 0.62), white, Vector3(0, 0.24, 0), Vector3(0.5, 0.4, 0.62)], [Vector3(0.62, 0.04, 0.42), dark, Vector3(0.42, 0.12, 0.3), Vector3(-0.3, 1.2, 0.25)],
			[Vector3(0.5, 0.03, 0.36), white, Vector3(-0.5, 0.06, 0.28), Vector3(0.12, 2.0, -0.1)]]:
		_rb(self, e[0], e[1], SCRAP + e[2], e[3], 0.014)
	for i in 5:
		M.add(self, G.sweep(([Vector3.ZERO, Vector3(0.05, 0.22, 0.04), Vector3(0.16, 0.40, 0.02 * i), Vector3(0.32, 0.48, -0.03 * i)]), 0.018, 9), steel, SCRAP + Vector3(-0.25 + i * 0.13, 0.05, -0.1), Vector3(0, i * 1.1, 0.2))
	burst = stage._puffs(self, Vector3(0.6, 1.0, 1.9), 60, 2.4, Vector2(0.7, 1.4), Vector2(0.6, 3.0), 4.0, Vector3(0.2, 0.15, 1), 38.0,
		[[0.0, Color(0.75, 0.48, 0.34, 0.0)], [0.06, Color(0.72, 0.46, 0.33, 0.85)], [0.5, Color(0.58, 0.38, 0.29, 0.45)], [1.0, Color(0.5, 0.33, 0.26, 0.0)]])
	burst.one_shot = true
	burst.explosiveness = 0.85
	# treibender Staub
	wind_dust = stage._puffs(self, Vector3(6, 0.5, 3), 46, 7.0, Vector2(1.4, 3.2), Vector2(0.6, 1.8), 1.6, Vector3(-1, 0.04, 0.35), 10.0,
		[[0.0, Color(0.62, 0.40, 0.31, 0.0)], [0.3, Color(0.62, 0.40, 0.31, 0.085)], [0.7, Color(0.62, 0.40, 0.31, 0.07)], [1.0, Color(0.6, 0.4, 0.3, 0.0)]])
	wind_dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	wind_dust.emission_box_extents = Vector3(12, 0.4, 9)
	wind_dust.preprocess = 7.0
	wind_dust.emitting = true


func _build_arm() -> void:
	# linker Unterarm mit Handgelenk-Scanner, hängt an der Kamera
	arm = Node3D.new()
	stage.cam.add_child(arm)
	var suit := M.textured("res://assets/tex3d/fabric.png", Color(0.86, 0.86, 0.85), 6.0)
	var hard := M.paint(Color(0.78, 0.78, 0.77), 0.45)
	var org := M.paint(Color(0.9, 0.36, 0.06), 0.45)
	var glove := M.paint(Color(0.10, 0.10, 0.11), 0.7)
	M.add(arm, G.tube_x([[-0.34, 0.066, 0.064], [-0.20, 0.060, 0.058], [-0.04, 0.050, 0.048], [0.02, 0.046, 0.044]], 28), suit, Vector3.ZERO)
	M.add(arm, G.tube_x([[0.00, 0.050, 0.050], [0.012, 0.054, 0.054], [0.034, 0.054, 0.054], [0.046, 0.050, 0.050]], 28), org, Vector3.ZERO)
	# Handschuh: Handfläche und gekrümmte Finger
	M.add(arm, G.tube_x([[0.04, 0.040, 0.042], [0.08, 0.034, 0.052], [0.13, 0.028, 0.055], [0.16, 0.018, 0.048]], 24), glove, Vector3.ZERO)
	for i in 4:
		var z := -0.040 + i * 0.027
		M.add(arm, G.sweep(([Vector3(0.145, 0.006, z), Vector3(0.190, 0.002, z), Vector3(0.222, -0.022, z), Vector3(0.226, -0.052, z)]), 0.0125, 10), glove, Vector3.ZERO)
	M.add(arm, G.sweep(([Vector3(0.07, -0.004, 0.044), Vector3(0.10, -0.012, 0.074), Vector3(0.14, -0.026, 0.084)]), 0.0145, 10), glove, Vector3.ZERO)
	# Scanner
	_rb(arm, Vector3(0.150, 0.026, 0.100), hard, Vector3(-0.075, 0.064, 0), Vector3.ZERO, 0.012)
	_rb(arm, Vector3(0.128, 0.006, 0.080), M.emissive(Color(0.10, 0.75, 0.95), 1.3), Vector3(-0.075, 0.079, 0), Vector3.ZERO, 0.002)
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
	holo.position = Vector3(-0.075, 0.175, 0)
	arm.add_child(holo)
	arm.visible = false


# ---------------------------------------------------------------- Ablauf
static func ez(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return x * x * x * (x * (x * 6.0 - 15.0) + 10.0)


func update(t: float, dt: float) -> void:
	var cam: Camera3D = stage.cam
	var inside := t < T_OUT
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
		arm.position = Vector3(-0.30 + 0.06 * k, lerpf(-0.62, -0.185, k), -0.50)
		arm.rotation = Vector3(0.50, 1.02 + 0.04 * sin(t * 1.3), 0.30 + 0.02 * sin(t * 1.9))
		holo.visible = t > T_ARM + 0.8 and fmod(t * 9.0, 7.0) > 0.4
		holo.scale = Vector3.ONE * ez((t - T_ARM - 0.8) * 3.0)


func _look(cam: Camera3D, p: Vector3, to: Vector3, fov: float, roll: float) -> void:
	cam.fov = fov
	cam.look_at_from_position(p, to, Vector3.UP.rotated((to - p).normalized(), roll))


func _cockpit(t: float, dt: float, cam: Camera3D) -> void:
	# Warnlicht im Takt des Pieptons
	var ph := fmod(t - T_WAKE, 1.3)
	red.light_energy = 0.35 + 2.6 * exp(-ph * 3.2)
	for m in screens:
		m.set_shader_parameter("life", clampf((t - 28.0) * 0.5, 0.0, 1.0))
	spark_l.light_energy = maxf(0.0, spark_l.light_energy - dt * 16.0)
	if t > _next_spark:
		_next_spark = t + rng.randf_range(0.9, 2.6)
		var s: CPUParticles3D = sparks[rng.randi() % sparks.size()]
		s.restart()
		spark_l.position = s.position + Vector3(-0.1, 0.1, 0)
		spark_l.light_energy = 3.2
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
		eye = eye.lerp(Vector3(-0.42, 0.40, 0.22), f * f)
		roll = lerpf(0.16, 0.42, f) * lerpf(1.0, 0.35, ez((t - T_LEVER + 0.6) / 1.4))
		look = look.lerp(Vector3(-0.30, 0.55, 1.0), ez((t - T_FALL) / 0.8))
		eye = eye.lerp(Vector3(-0.44, 0.80, 0.30), ez((t - T_FALL - 0.9) / 1.4))
		look = look.lerp(Vector3(-0.42, 0.98, 1.03), ez((t - T_FALL - 0.9) / 1.0))
		eye += Vector3(sin(t * 60.0), sin(t * 71.0), 0) * 0.02 * hitk
		fov = 62.0
	lever.rotation.z = -1.9 * ez((t - T_LEVER - 0.6) / 0.9)
	if t > T_LEVER + 0.4:
		eye += Vector3(sin(t * 53.0), sin(t * 47.0), 0) * 0.004
	if t >= T_BLOW:
		var b := (t - T_BLOW) / 0.8
		hatch.position = Vector3(-0.42, 0.92, 1.035) + Vector3(0.1, 0.2, 3.4) * b
		hatch.rotation = Vector3(b * 1.8, 0, b * 0.8)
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

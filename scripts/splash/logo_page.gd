extends Control
## Studio-Logo mit Animation: Zahnring dreht ein, Klammern schnappen zu, der Rhein fließt hindurch, Schriftzug erscheint.

const DIR := "res://assets/branding/studio/"
const EMB := 1024.0
const WORT_W := 1336.0

var back: ShaderMaterial
var stage: Control
var ring: TextureRect
var clamps: Array = []
var river: TextureRect
var w1: TextureRect
var w2: TextureRect
var sparks: CPUParticles2D
var _burst := false


static func ease_out(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return 1.0 - pow(1.0 - x, 3.0)


static func back_out(x: float) -> float:
	x = clampf(x, 0.0, 1.0) - 1.0
	return 1.0 + 2.2 * x * x * x + 1.2 * x * x


func _tex(name: String, shader: Shader, size: Vector2) -> TextureRect:
	var r := TextureRect.new()
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.texture = load(DIR + name)
	r.size = size
	r.pivot_offset = size * 0.5
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var m := ShaderMaterial.new()
	m.shader = shader
	r.material = m
	stage.add_child(r)
	return r


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var b := ColorRect.new()
	b.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back = ShaderMaterial.new()
	back.shader = preload("res://scripts/splash/logo_back.gdshader")
	b.material = back
	add_child(b)
	# Bühne in Logo-Pixeln (Emblem 1024, darunter der Schriftzug), wird auf das Fenster skaliert
	stage = Control.new()
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(stage)
	var metal := preload("res://scripts/splash/logo_metal.gdshader")
	ring = _tex("ring.png", metal, Vector2(EMB, EMB))
	for k in 2:
		# linke und rechte Klammer getrennt bewegen: je eine Bildhälfte
		var at := AtlasTexture.new()
		at.atlas = load(DIR + "klammern.png")
		at.region = Rect2(k * EMB * 0.5, 0, EMB * 0.5, EMB)
		var c := _tex("klammern.png", metal, Vector2(EMB * 0.5, EMB))
		c.material = null
		c.texture = at
		clamps.append(c)
	river = _tex("rhein.png", preload("res://scripts/splash/logo_river.gdshader"), Vector2(EMB, EMB))
	var tx := preload("res://scripts/splash/logo_text.gdshader")
	w1 = _tex("wort1.png", tx, Vector2(WORT_W, 300))
	w2 = _tex("wort2.png", tx, Vector2(WORT_W, 300))
	w1.position = Vector2(EMB * 0.5 - WORT_W * 0.5, 1050)
	w2.position = w1.position
	sparks = CPUParticles2D.new()
	sparks.position = Vector2(EMB, EMB) * 0.5
	sparks.amount = 90
	sparks.lifetime = 1.1
	sparks.one_shot = true
	sparks.explosiveness = 0.95
	sparks.emitting = false
	sparks.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	sparks.emission_sphere_radius = 60.0
	sparks.spread = 180.0
	sparks.gravity = Vector2(0, 900)
	sparks.initial_velocity_min = 260.0
	sparks.initial_velocity_max = 1050.0
	sparks.damping_min = 100.0
	sparks.damping_max = 300.0
	sparks.scale_amount_min = 0.10
	sparks.scale_amount_max = 0.30
	sparks.texture = Gfx.glow
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	g.colors = PackedColorArray([Color(1.0, 0.95, 0.8), Color(1.0, 0.55, 0.15), Color(0.8, 0.15, 0.0, 0.0)])
	sparks.color_ramp = g
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	sparks.material = add
	stage.add_child(sparks)
	stage.move_child(sparks, 0)
	update(0.0)


func update(t: float) -> void:
	var vs := size if size.x > 1.0 else get_viewport_rect().size
	var s := minf(vs.y / 1560.0, vs.x / 1560.0) * (1.0 + 0.02 * t / 4.8)        # ganz leichte Fahrt auf das Logo zu
	stage.scale = Vector2(s, s)
	stage.position = vs * 0.5 - Vector2(EMB * 0.5, 1350.0 * 0.5) * s
	back.set_shader_parameter("aspect", vs.x / maxf(vs.y, 1.0))
	back.set_shader_parameter("k", ease_out(t / 1.4))
	# Zahnring
	var r := ease_out((t - 0.10) / 1.15)
	ring.rotation = deg_to_rad(-75.0) * (1.0 - r)
	ring.scale = Vector2.ONE * lerpf(1.35, 1.0, r)
	ring.modulate.a = clampf((t - 0.10) / 0.45, 0.0, 1.0)
	ring.material.set_shader_parameter("sweep", lerpf(-0.3, 1.8, clampf((t - 2.35) / 0.95, 0.0, 1.0)))
	# Klammern
	var c := back_out((t - 0.75) / 0.50)
	for k in 2:
		clamps[k].position = Vector2(k * EMB * 0.5 + (-1.0 if k == 0 else 1.0) * (1.0 - c) * 330.0, 0.0)
		clamps[k].modulate.a = clampf((t - 0.75) / 0.25, 0.0, 1.0)
	# Rhein, Einschlag mit Funken
	var f := clampf((t - 1.10) / 0.62, 0.0, 1.0)
	river.material.set_shader_parameter("reveal", f)
	river.visible = f > 0.0
	var hit := exp(-maxf(t - 1.25, 0.0) * 4.5) if t > 1.25 else 0.0
	river.material.set_shader_parameter("boost", hit * 0.35)
	back.set_shader_parameter("pulse", hit)
	ring.material.set_shader_parameter("glow", hit * 0.25)
	ring.material.set_shader_parameter("glow_col", Color(0.3, 0.75, 1.0))
	if t > 1.25 and not _burst:
		_burst = true
		sparks.emitting = true
		if t < 2.0:
			Sfx.play("impact", 0.35)
	# Schriftzug
	w1.material.set_shader_parameter("reveal", ease_out((t - 1.55) / 0.85))
	w2.material.set_shader_parameter("reveal", ease_out((t - 2.05) / 0.75))
	w1.material.set_shader_parameter("sweep", lerpf(-0.2, 1.4, clampf((t - 2.7) / 0.9, 0.0, 1.0)))
	w2.material.set_shader_parameter("sweep", lerpf(-0.2, 1.4, clampf((t - 2.8) / 0.9, 0.0, 1.0)))

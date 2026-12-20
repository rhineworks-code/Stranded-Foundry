extends Control
## Intro: Flug durchs All, Asteroidenhagel, Absturz auf dem Planeten.

const UITheme := preload("res://scripts/ui_theme.gd")
const SpaceView := preload("res://scripts/space_view.gd")
const END_TIME := 33.0

const LINES := [
	[0.8, 6.5, "Logbuch der Raumfähre AURORA, Mission AX-07, Tag 412.\nNutzlast gesichert. Kurs: Heimatsystem."],
	[6.8, 10.5, "WARNUNG: Asteroidenhagel voraus!\nAusweichmanöver eingeleitet …"],
	[10.8, 14.5, "Hüllenbruch! Haupttriebwerk 2 ausgefallen!\nHitzeschild beschädigt!"],
	[14.8, 19.5, "Schwerkraftfeld erfasst.\nNotlandung auf unbekanntem Planeten wird eingeleitet …"],
]
const FINAL := "Ich habe den Absturz überlebt.\nDie AURORA ist fast vollständig zerstört.\n\nWenn ich je nach Hause will, muss ich sie reparieren –\nmit allem, was dieser Planet hergibt."

var space
var fx: Control
var sub: Label
var final_label: Label
var skip_label: Label
var fade: ColorRect
var alarm: ColorRect
var t := 0.0
var ship_pos := Vector2.ZERO
var ship_rot := 0.0
var damage := 0.0
var shake := 0.0
var _boom := false
var asteroids: Array = []
var particles: Array = []
var impacts := [9.2, 10.6, 12.0]
var next_impact := 0
var spawn_cd := 0.0
var rng := RandomNumberGenerator.new()
var done := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UITheme.build()
	rng.seed = 12
	space = SpaceView.new()
	space.show_planet = false
	add_child(space)
	fx = Control.new()
	fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx.draw.connect(_draw_fx)
	add_child(fx)
	alarm = ColorRect.new()
	alarm.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	alarm.color = Color(0.8, 0.05, 0.05, 0)
	alarm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(alarm)
	sub = Label.new()
	sub.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	sub.anchor_left = 0.0
	sub.anchor_right = 1.0
	sub.offset_top = -170
	sub.offset_bottom = -80
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 24)
	sub.add_theme_color_override("font_outline_color", Color.BLACK)
	sub.add_theme_constant_override("outline_size", 8)
	add_child(sub)
	fade = ColorRect.new()
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fade.color = Color(0, 0, 0, 1)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fade)
	final_label = Label.new()
	final_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	final_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	final_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	final_label.add_theme_font_size_override("font_size", 26)
	final_label.add_theme_color_override("font_color", Color(0.95, 0.88, 0.75))
	add_child(final_label)
	skip_label = Label.new()
	skip_label.text = "Überspringen: Leertaste"
	skip_label.theme_type_variation = "Small"
	skip_label.anchor_left = 1.0
	skip_label.anchor_right = 1.0
	skip_label.anchor_top = 1.0
	skip_label.anchor_bottom = 1.0
	skip_label.offset_left = -220
	skip_label.offset_top = -40
	add_child(skip_label)


func _unhandled_input(ev: InputEvent) -> void:
	if (ev is InputEventKey and ev.pressed and ev.keycode in [KEY_SPACE, KEY_ESCAPE, KEY_ENTER]) or \
			(ev is InputEventMouseButton and ev.pressed and t > 1.0):
		_finish()


func _exit_tree() -> void:
	Sfx.stop_loops()


func _finish() -> void:
	if done:
		return
	done = true
	Settings.launch_mode = "new"
	get_tree().change_scene_to_file("res://main.tscn")


func _typed(text: String, t0: float, speed := 38.0) -> String:
	var n := int((t - t0) * speed)
	return text.substr(0, clampi(n, 0, text.length()))


func _process(delta: float) -> void:
	t += delta
	var sz := size
	# --- Bewegung des Schiffs ---
	var base := Vector2(sz.x * 0.36, sz.y * 0.48)
	var flight_speed := 520.0
	if t < 6.5:
		ship_pos = base + Vector2(0, sin(t * 1.3) * 10)
	elif t < 13.0:
		ship_pos = base + Vector2(sin(t * 2.1) * 25, sin(t * 2.7) * 45)
	else:
		var k := clampf((t - 13.0) / 9.0, 0.0, 1.0)
		ship_pos = base.lerp(Vector2(sz.x * 0.58, sz.y * 0.62), k) + Vector2(sin(t * 7.0), cos(t * 9.0)) * (4.0 + k * 10.0)
		ship_rot = sin((t - 13.0) * 0.8) * 0.35 + (t - 13.0) * 0.05
		flight_speed = lerpf(520.0, 160.0, k)
	space.scroll += Vector2(flight_speed, 0) * delta
	# --- Planet taucht auf ---
	if t > 13.0:
		space.show_planet = true
		var k := clampf((t - 13.0) / 10.0, 0.0, 1.0)
		k = k * k
		space.planet_pos = Vector2(lerpf(1.25, 0.6, k), lerpf(1.6, 1.45, k))
		space.planet_radius = lerpf(0.5, 1.4, k)
	# --- Asteroiden ---
	if t > 6.8 and t < 14.0:
		spawn_cd -= delta
		if spawn_cd <= 0.0:
			spawn_cd = rng.randf_range(0.12, 0.3)
			_spawn_asteroid(Vector2(sz.x + 80, rng.randf_range(-50, sz.y + 50)), Vector2(-rng.randf_range(700, 1200), rng.randf_range(-120, 120)), rng.randf_range(18, 60))
	if next_impact < impacts.size() and t > impacts[next_impact] - 0.7 and not _has_target():
		# gezielter Treffer
		var a := _spawn_asteroid(ship_pos + Vector2(700, rng.randf_range(-60, 60)), Vector2.ZERO, 34)
		a["target"] = true
		a["hit_time"] = impacts[next_impact]
	for a in asteroids:
		if a.get("target", false):
			var rem: float = maxf(0.02, a["hit_time"] - t)
			a["v"] = (ship_pos + Vector2(30, 0) - a["p"]) / rem
		a["p"] += a["v"] * delta
		a["r"] += a["rs"] * delta
	for a in asteroids.duplicate():
		if a.get("target", false) and t >= a["hit_time"]:
			asteroids.erase(a)
			_impact(a["p"])
		elif a["p"].x < -200:
			asteroids.erase(a)
	# --- Rauch & Feuer hinter dem Schiff ---
	if damage > 0.0 and not done:
		var back := ship_pos + Vector2(-60, -8).rotated(ship_rot)
		for i in int(1 + damage * 2):
			particles.append({"p": back + Vector2(rng.randf_range(-8, 8), rng.randf_range(-12, 12)), "v": Vector2(-flight_speed * 0.6 - rng.randf_range(0, 80), rng.randf_range(-30, 30)),
				"life": 0.0, "max": rng.randf_range(0.8, 1.6), "size": rng.randf_range(10, 22), "kind": "smoke"})
	if t > 19.0 and t < 23.5:
		# Eintritt in die Atmosphäre: Plasma
		for i in 3:
			particles.append({"p": ship_pos + Vector2(70, 0).rotated(ship_rot) + Vector2(rng.randf_range(-20, 20), rng.randf_range(-40, 40)),
				"v": Vector2(-rng.randf_range(300, 600), rng.randf_range(-60, 60)), "life": 0.0, "max": 0.5, "size": rng.randf_range(14, 30), "kind": "fire"})
		shake = maxf(shake, 9.0)
	for p in particles:
		p["life"] += delta
		p["p"] += p["v"] * delta
	particles = particles.filter(func(p): return p["life"] < p["max"])
	shake = maxf(0.0, shake - delta * 18.0)
	space.shake = Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * shake
	# --- Ton ---
	Sfx.set_loop("loop_engine", 0.0 if t > 23.5 else (0.5 + 0.4 * clampf((t - 19.0) / 3.0, 0.0, 1.0)))
	Sfx.set_loop("loop_fire", clampf(damage, 0.0, 1.0) * 0.6 if t < 23.5 else 0.0)
	if t > 6.8 and t < 19.0 and fmod(t - 6.8, 0.9) < delta:
		Sfx.play("alarm", 0.5, 0.0, 0.3)
	if t > 21.5 and not _boom:
		_boom = true
		Sfx.play("explosion", 1.0, 0.0)
	# --- Alarm ---
	if t > 6.8 and t < 19.0:
		alarm.color.a = 0.10 * (0.5 + 0.5 * sin(t * 8.0))
	else:
		alarm.color.a = maxf(0.0, alarm.color.a - delta)
	# --- Untertitel ---
	sub.text = ""
	for l in LINES:
		if t >= l[0] and t < l[1]:
			sub.text = _typed(l[2], l[0])
			sub.add_theme_color_override("font_color", Color(1, 0.45, 0.35) if l[0] > 6 and l[0] < 15 else Color(0.85, 0.92, 1.0))
	# --- Blenden ---
	if t < 1.0:
		fade.color = Color(0, 0, 0, 1.0 - t)
	elif t > 21.5 and t < 23.5:
		fade.color = Color(1, 0.95, 0.85, clampf((t - 21.5) / 1.5, 0, 1))
	elif t >= 23.5:
		fade.color = fade.color.lerp(Color(0, 0, 0, 1), minf(1.0, delta * 3.0))
		final_label.text = _typed(FINAL, 24.2, 30.0)
		final_label.modulate.a = clampf((END_TIME - t) / 1.0, 0.0, 1.0)
	else:
		fade.color = Color(0, 0, 0, 0)
	if t >= END_TIME:
		_finish()
	fx.queue_redraw()


func _has_target() -> bool:
	for a in asteroids:
		if a.get("target", false):
			return true
	return false


func _spawn_asteroid(p: Vector2, v: Vector2, r: float) -> Dictionary:
	var a := {"p": p, "v": v, "s": r, "r": rng.randf() * TAU, "rs": rng.randf_range(-3, 3), "tex": rng.randi() % 3}
	asteroids.append(a)
	return a


func _impact(p: Vector2) -> void:
	next_impact += 1
	damage = minf(1.0, damage + 0.4)
	shake = 22.0
	Sfx.play("impact", 1.0, 0.1, 0.1)
	particles.append({"p": p, "v": Vector2.ZERO, "life": 0.0, "max": 0.35, "size": 160.0, "kind": "flash"})
	for i in 40:
		var a := rng.randf() * TAU
		var sp := rng.randf_range(150, 600)
		particles.append({"p": p, "v": Vector2(cos(a), sin(a)) * sp, "life": 0.0, "max": rng.randf_range(0.3, 0.8), "size": rng.randf_range(2, 5), "kind": "spark"})
	for i in 6:
		var a := rng.randf() * TAU
		_spawn_asteroid(p, Vector2(cos(a), sin(a)) * rng.randf_range(200, 400) + Vector2(-300, 0), rng.randf_range(6, 14))


func _draw_fx() -> void:
	var off: Vector2 = space.shake
	# Asteroiden
	for a in asteroids:
		var tex: Texture2D = Gfx.story["asteroid_%d" % a["tex"]]
		var s: float = a["s"]
		fx.draw_set_transform(a["p"] + off, a["r"], Vector2.ONE)
		fx.draw_texture_rect(tex, Rect2(-s, -s, s * 2, s * 2), false)
	fx.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# Rauch hinter dem Schiff
	for p in particles:
		if p["kind"] == "smoke":
			var k: float = p["life"] / p["max"]
			var r: float = p["size"] * (1.0 + k * 2.0)
			fx.draw_texture_rect(Gfx.soft, Rect2(p["p"] + off - Vector2(r, r), Vector2(r, r) * 2), false, Color(0.35, 0.33, 0.32, 0.55 * (1.0 - k)))
	# Schiff
	if not done and t < 23.5:
		var s := Vector2(240, 160)
		fx.draw_set_transform(ship_pos + off, ship_rot, Vector2.ONE)
		# Triebwerksflammen
		for y in [-31.0, 31.0]:
			var weak: bool = damage > 0.5 and y > 0
			var fl := (46.0 if not weak else 14.0) + 8.0 * sin(t * 40.0 + y)
			fx.draw_texture_rect(Gfx.glow, Rect2(Vector2(-s.x * 0.5 - fl * 1.7, y - 13), Vector2(fl * 2.0, 26)), false, Color(0.5, 0.75, 1.0, 0.9))
		fx.draw_texture_rect(Gfx.story["ship"], Rect2(-s * 0.5, s), false)
		if damage > 0.0:
			fx.draw_texture_rect(Gfx.story["ship_wreck"], Rect2(-s * 0.5, s), false, Color(1, 1, 1, damage))
			# Feuer
			var fl2 := 0.7 + 0.3 * sin(t * 17.0)
			fx.draw_texture_rect(Gfx.glow, Rect2(Vector2(-70, -45), Vector2(50, 50)), false, Color(1, 0.5, 0.1, damage * fl2))
		if t > 19.0:
			var g := clampf((t - 19.0) / 2.0, 0.0, 1.0)
			fx.draw_texture_rect(Gfx.glow, Rect2(Vector2(20, -110), Vector2(200, 220)), false, Color(1, 0.5, 0.15, 0.8 * g))
		fx.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# Funken, Feuer, Blitze
	for p in particles:
		var k: float = p["life"] / p["max"]
		match p["kind"]:
			"spark":
				var tail: Vector2 = p["v"] * 0.03
				fx.draw_line(p["p"] + off, p["p"] + off - tail, Color(1, 0.8, 0.4, 1.0 - k), p["size"])
			"fire":
				var r: float = p["size"] * (1.0 - k * 0.5)
				fx.draw_texture_rect(Gfx.glow, Rect2(p["p"] + off - Vector2(r, r), Vector2(r, r) * 2), false, Color(1, 0.55 - k * 0.3, 0.15, 0.8 * (1.0 - k)))
			"flash":
				var r: float = p["size"] * (0.5 + k)
				fx.draw_texture_rect(Gfx.glow, Rect2(p["p"] + off - Vector2(r, r), Vector2(r, r) * 2), false, Color(1, 0.9, 0.7, 1.0 - k))

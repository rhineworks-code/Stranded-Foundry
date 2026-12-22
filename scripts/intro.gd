extends Control
## Intro in 3D: Flug durchs All, Asteroidenhagel, Wiedereintritt, Absturzort (Bühne: intro/stage.gd).
## Hier liegen Zeitachse, Ton, Untertitel und Filmlook.

const UITheme := preload("res://scripts/ui_theme.gd")
const Stage := preload("res://scripts/intro/stage.gd")
const END_TIME := 41.0

const LINES := [
	[0.8, 6.5, "Logbuch der Raumfähre AURORA, Mission AX-07, Tag 412.\nNutzlast gesichert. Kurs: Heimatsystem."],
	[6.8, 10.5, "WARNUNG: Asteroidenhagel voraus!\nAusweichmanöver eingeleitet …"],
	[10.8, 14.5, "Hüllenbruch! Haupttriebwerk 2 ausgefallen!\nHitzeschild beschädigt!"],
	[14.8, 19.5, "Schwerkraftfeld erfasst.\nNotlandung auf unbekanntem Planeten wird eingeleitet …"],
]
const FINAL := "Ich habe den Absturz überlebt.\nDie AURORA ist fast vollständig zerstört.\n\nWenn ich je nach Hause will, muss ich sie reparieren –\nmit allem, was dieser Planet hergibt."

var stage
var film: ColorRect
var film_mat: ShaderMaterial
var bars: Array = []
var sub: Label
var final_label: Label
var title: Label
var skip_label: Label
var fade: ColorRect
var t := 0.0
var alarm := 0.0
var _boom := false
var done := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UITheme.build()
	stage = Stage.new()
	add_child(stage)
	film = _rect(Color.WHITE)
	film_mat = ShaderMaterial.new()
	film_mat.shader = preload("res://scripts/intro/film.gdshader")
	film.material = film_mat
	# Kinobalken
	for k in 2:
		bars.append(_rect(Color.BLACK))
	fade = _rect(Color(0, 0, 0, 1))
	title = _label(20, Color(0.86, 0.90, 0.96))
	title.text = "A U R O R A   ·   M I S S I O N   A X - 0 7"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	sub = _label(24, Color(0.85, 0.92, 1.0))
	final_label = _label(25, Color(0.97, 0.91, 0.80))
	final_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	skip_label = _label(14, Color(0.7, 0.72, 0.76))
	skip_label.text = "Überspringen: Leertaste"
	skip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_layout()
	resized.connect(_layout)


func _rect(c: Color) -> ColorRect:
	var r := ColorRect.new()
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	r.color = c
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(r)
	return r


func _label(fs: int, c: Color) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", c)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l


func _layout() -> void:
	var sz := size
	var fs := clampf(minf(sz.y / 860.0, sz.x / 1500.0), 0.7, 2.6)
	for e in [[title, 20], [sub, 25], [final_label, 27], [skip_label, 14]]:
		e[0].add_theme_font_size_override("font_size", int(e[1] * fs))
	# Kinoformat 2,2 : 1, auf Breitbildschirmen ohne Balken
	var bar := maxf(0.0, (sz.y - sz.x / 2.2) * 0.5)
	bars[0].set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	bars[0].offset_bottom = bar
	bars[1].set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bars[1].offset_top = -bar
	film_mat.set_shader_parameter("aspect", sz.x / maxf(sz.y, 1.0))
	sub.position = Vector2(0, sz.y - bar - 104 * fs)
	sub.size = Vector2(sz.x, 80 * fs)
	title.position = Vector2(sz.x * 0.06, sz.y - bar - 150 * fs)
	title.size = Vector2(sz.x * 0.6, 30)
	final_label.position = Vector2(sz.x * 0.055, bar + (sz.y - 2.0 * bar) * 0.12)
	final_label.size = Vector2(sz.x * 0.5, 240)
	skip_label.position = Vector2(sz.x - 330 * fs, sz.y - 34 * fs)
	skip_label.size = Vector2(310 * fs, 24 * fs)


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
	delta = minf(delta, 0.1)
	t += delta
	var hit: float = stage.update(t, delta)
	# --- Ton ---
	if hit > 0.0:
		Sfx.play("impact", 1.0, 0.1, 0.1)
		Sfx.play("explosion", 0.55, 0.1, 0.1)
	var dmg := 0.0 if t < 9.2 else (0.4 if t < 10.6 else (0.75 if t < 12.0 else 1.0))
	Sfx.set_loop("loop_engine", 0.0 if t > 23.0 else (0.5 + 0.4 * clampf((t - 19.0) / 3.0, 0.0, 1.0)))
	Sfx.set_loop("loop_fire", (dmg * 0.6 + 0.4 * clampf((t - 19.5) / 2.0, 0.0, 1.0)) if t < 23.0 else (0.45 if t > 25.0 else 0.0))
	Sfx.set_loop("amb_wind", 0.35 if t > 25.0 else 0.0)
	if t > 6.8 and t < 19.0 and fmod(t - 6.8, 0.9) < delta:
		Sfx.play("alarm", 0.5, 0.0, 0.3)
	if t > 23.0 and not _boom:
		_boom = true
		Sfx.play("explosion", 1.0, 0.0)
	# --- Filmlook ---
	alarm = lerpf(alarm, 0.42 * (0.5 + 0.5 * sin(t * 7.0)) if t > 6.8 and t < 19.0 else 0.0, minf(1.0, delta * 8.0))
	film_mat.set_shader_parameter("alarm", alarm)
	film_mat.set_shader_parameter("shock", stage.shake)
	var ss: Array = stage.sun_screen()
	film_mat.set_shader_parameter("sun_uv", ss[0])
	film_mat.set_shader_parameter("sun_vis", ss[1])
	# --- Untertitel ---
	title.modulate.a = clampf(t - 3.7, 0.0, 1.0) * clampf((6.6 - t) * 2.0, 0.0, 1.0)
	sub.text = ""
	for l in LINES:
		if t >= l[0] and t < l[1]:
			sub.text = _typed(l[2], l[0])
			sub.add_theme_color_override("font_color", Color(1, 0.50, 0.40) if l[0] > 6 and l[0] < 14 else Color(0.85, 0.92, 1.0))
	# --- Blenden: Schwarz -> All -> Glut -> Aufschlag (schwarz) -> Absturzort ---
	if t < 1.2:
		fade.color = Color(0, 0, 0, 1.0 - t / 1.2)
	elif t > 22.0 and t < 23.0:
		var k := (t - 22.0) / 1.0
		fade.color = Color(1, 0.90 - 0.1 * k, 0.72, k * k)
	elif t >= 23.0 and t < 24.6:
		fade.color = Color(1, 0.8, 0.6).lerp(Color.BLACK, clampf((t - 23.0) * 5.0, 0.0, 1.0))
	elif t >= 24.6 and t < 27.0:
		fade.color = Color(0, 0, 0, 1.0 - (t - 24.6) / 2.4)
	elif t > END_TIME - 1.4:
		fade.color = Color(0, 0, 0, clampf((t - END_TIME + 1.4) / 1.3, 0.0, 1.0))
	else:
		# kurzes Aufblitzen bei Treffern
		fade.color = Color(1, 0.85, 0.65, stage.flash * 0.45)
	if t >= 27.4:
		final_label.text = _typed(FINAL, 27.4, 22.0)
		final_label.modulate.a = clampf((END_TIME - 0.6 - t) / 1.0, 0.0, 1.0)
	skip_label.modulate.a = clampf(t - 1.0, 0.0, 0.7)
	if t >= END_TIME:
		_finish()

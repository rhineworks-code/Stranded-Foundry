extends Control
## Intro in 3D: Flug durchs All, Asteroidenhagel, Wiedereintritt, Absturzort (Bühne: intro/stage.gd).
## Hier liegen Zeitachse, Ton, Untertitel und Filmlook.

const UITheme := preload("res://scripts/ui_theme.gd")
const Stage := preload("res://scripts/intro/stage.gd")
const Visor := preload("res://scripts/intro/visor.gd")
const Crash := preload("res://scripts/intro/crash.gd")
const END_TIME := 91.0

const LINES := [
	[0.8, 6.5, "Logbuch der Raumfähre AURORA, Mission AX-07, Tag 412.\nNutzlast gesichert. Kurs: Heimatsystem."],
	[6.8, 10.5, "WARNUNG: Asteroidenhagel voraus!\nAusweichmanöver eingeleitet …"],
	[10.8, 14.5, "Hüllenbruch! Haupttriebwerk 2 ausgefallen!\nHitzeschild beschädigt!"],
	[14.8, 19.5, "Schwerkraftfeld erfasst.\nNotlandung auf unbekanntem Planeten wird eingeleitet …"],
]
# AURA meldet sich: [Beginn, Stimme, Text, Dauer]
const AURA := [
	[30.0, "aura_status", "Systemstatus: kritisch. Hüllenintegrität bei 14 %.", 5.9],
	[36.2, "aura_life", "Lebenserhaltungssysteme … auf Notstrom.\nSauerstoffreserve: 12 Minuten.", 6.2],
	[42.7, "aura_evac", "Empfehlung: Sofortige Evakuierung der Kapsel.", 4.0],
	[64.0, "aura_air", "Atmosphäre atembar, aber mit erhöhter Staubkonzentration.\nFilter aktiv.", 5.8],
	[70.0, "aura_core", "Warnung: Treibstoffzellen zerstört. Antriebskern offline.", 4.8],
	[75.4, "aura_iron", "Metallische Signatur erkannt: Eisenerz.", 3.3],
	[80.2, "aura_handover", "Notfall-Fertigungsprotokoll initialisiert.\nManueller Abbau von Rohstoffen empfohlen.", 6.2],
	[86.7, "aura_luck", "Übergebe Kontrolle … Viel Glück.", 3.6],
]
# eigene Gedanken
const THOUGHTS := [
	[24.6, 27.2, "Stille.\nNur das leise Knacken von abkühlendem Metall."],
	[58.0, 62.8, "Die AURORA … Wenn ich je nach Hause will, muss ich sie reparieren.\nMit allem, was dieser Planet hergibt."],
]
# einzelne Geräusche: [Zeit, Name, Lautstärke]
const CUES := [[24.3, "creak_0", 0.5], [25.5, "creak_2", 0.35], [26.6, "creak_1", 0.45], [28.9, "creak_1", 0.4], [34.4, "creak_0", 0.35], [40.4, "creak_2", 0.4],
	[46.8, "ui_click", 0.9], [47.35, "impact", 0.8], [47.4, "creak_0", 0.7], [49.4, "creak_1", 0.8], [50.8, "hatch", 1.0], [50.85, "explosion", 0.45],
	[56.6, "step_sand", 0.5], [57.3, "step_sand", 0.5], [63.0, "hud_beep", 0.7], [63.25, "hud_beep", 0.7], [64.0, "hud_beep", 0.4], [66.2, "hud_beep", 0.4], [67.6, "hud_beep", 0.4],
	[70.0, "hud_beep", 0.5], [72.0, "hud_beep", 0.5], [74.6, "hud_beep", 0.9], [74.8, "hud_beep", 0.9], [79.0, "hud_beep", 0.5], [80.0, "hud_beep", 0.9], [80.2, "hud_beep", 0.9]]
var _cue := 0
var _said := 0
var _beep := 0.0
var visor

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


var bereit: bool:                # der Ladebildschirm wartet darauf
	get: return stage != null and stage.bereit


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UITheme.build()
	stage = Stage.new()
	add_child(stage)
	film = _rect(Color.WHITE)
	film_mat = ShaderMaterial.new()
	film_mat.shader = preload("res://scripts/intro/film.gdshader")
	film.material = film_mat
	visor = Visor.new()
	add_child(visor)
	fade = _rect(Color(0, 0, 0, 1))
	# Kinobalken
	for k in 2:
		bars.append(_rect(Color.BLACK))
	title = _label(20, Color(0.86, 0.90, 0.96))
	title.text = "A U R O R A   ·   M I S S I O N   A X - 0 7"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	sub = _label(24, Color(0.85, 0.92, 1.0))
	final_label = _label(25, Color(0.97, 0.91, 0.80))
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
	final_label.position = Vector2(0, sz.y - bar - 150 * fs)
	final_label.size = Vector2(sz.x, 90 * fs)
	skip_label.position = Vector2(sz.x - 330 * fs, sz.y - 34 * fs)
	skip_label.size = Vector2(310 * fs, 24 * fs)


func _unhandled_input(ev: InputEvent) -> void:
	if (ev is InputEventKey and ev.pressed and ev.keycode in [KEY_SPACE, KEY_ESCAPE, KEY_ENTER]) or \
			(ev is InputEventMouseButton and ev.pressed and t > 1.0):
		if not bereit or Lade.aktiv:
			return
		_finish()


func _exit_tree() -> void:
	Sfx.stop_loops()


func _finish() -> void:
	if done:
		return
	done = true
	Settings.launch_mode = "new"
	Lade.wechsel("res://main.tscn", "Neue Welt …")


func _typed(text: String, t0: float, speed := 38.0) -> String:
	var n := int((t - t0) * speed)
	return text.substr(0, clampi(n, 0, text.length()))


func _process(delta: float) -> void:
	if not bereit:
		return
	delta = minf(delta, 0.1)
	t += delta
	var hit: float = stage.update(t, delta)
	# --- Ton ---
	if hit > 0.0:
		Sfx.play("impact", 1.0, 0.1, 0.1)
		Sfx.play("explosion", 0.55, 0.1, 0.1)
	var dmg := 0.0 if t < 9.2 else (0.4 if t < 10.6 else (0.75 if t < 12.0 else 1.0))
	Sfx.set_loop("loop_engine", 0.0 if t > 23.0 else (0.5 + 0.4 * clampf((t - 19.0) / 3.0, 0.0, 1.0)))
	Sfx.set_loop("loop_fire", (dmg * 0.6 + 0.4 * clampf((t - 19.5) / 2.0, 0.0, 1.0)) if t < 23.0 else (0.0 if t < Crash.T_OUT else 0.35 * clampf(1.0 - (t - 63.0) / 8.0, 0.35, 1.0)))
	Sfx.set_loop("amb_wind", 0.0 if t < Crash.T_OUT else clampf(0.3 + (t - 76.0) * 0.05, 0.3, 0.75))
	if t > 6.8 and t < 19.0 and fmod(t - 6.8, 0.9) < delta:
		Sfx.play("alarm", 0.5, 0.0, 0.3)
	if t > 23.0 and not _boom:
		_boom = true
		Sfx.play("explosion", 1.0, 0.0)
	while _cue < CUES.size() and t >= CUES[_cue][0]:
		if t - CUES[_cue][0] < 0.5:
			Sfx.play(CUES[_cue][1], CUES[_cue][2], 0.03, 0.0)
		_cue += 1
	while _said < AURA.size() and t >= AURA[_said][0]:
		if t - AURA[_said][0] < 0.5:
			Sfx.play(AURA[_said][1], 0.95, 0.0, 0.0)
		_said += 1
	# einsames Warnpiepen im Wrack, dazu der eigene Herzschlag
	if t > 25.2 and t < Crash.T_OUT:
		_beep -= delta
		if _beep <= 0.0:
			_beep = 1.3 - fmod(maxf(t - Crash.T_WAKE, 0.0), 1.3) if t > Crash.T_WAKE else 1.3
			_beep = maxf(_beep, 0.4)
			Sfx.play("hud_beep", 0.30, 0.0, 0.2)
			if t < 42.0:
				Sfx.play("heartbeat", 0.75 * clampf((43.0 - t) / 14.0, 0.25, 1.0), 0.0, 0.2)
	visor.step(t, stage.cam)
	# --- Filmlook ---
	var w := t - Crash.T_WAKE
	var lid := 1.0
	var haze := 0.0
	if t > 23.5 and t < 40.0:
		# Augen öffnen: ein Blinzeln, ein zweites, dann offen
		lid = 0.0 if w < 0.4 else (0.34 * sin(clampf((w - 0.4) / 1.3, 0.0, 1.0) * PI) if w < 1.7 else (0.62 * sin(clampf((w - 1.9) / 1.5, 0.0, 1.0) * PI) if w < 3.0 else smoothstep(3.0, 4.6, w) * 0.72 + 0.28 * smoothstep(4.2, 6.0, w)))
		haze = clampf(1.0 - (w - 1.5) / 6.5, 0.0, 1.0) * 0.95
	if t > Crash.T_FALL and t < Crash.T_OUT:
		haze = maxf(haze, 0.6 * exp(-absf(t - Crash.T_FALL - 0.7) * 1.6))
	if t > Crash.T_OUT and t < 60.0:
		haze = 0.35 * clampf(1.0 - (t - Crash.T_OUT) / 4.0, 0.0, 1.0)
	film_mat.set_shader_parameter("lid", lid)
	film_mat.set_shader_parameter("haze", haze)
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
	for l in AURA:
		if t >= l[0] and t < l[0] + l[3]:
			sub.text = "AURA:  " + _typed(l[2], l[0], 24.0)
			sub.add_theme_color_override("font_color", Color(0.55, 0.92, 1.0))
	final_label.text = ""
	for l in THOUGHTS:
		if t >= l[0] and t < l[1]:
			final_label.text = l[2]
			final_label.modulate.a = clampf((t - l[0]) * 1.4, 0.0, 1.0) * clampf((l[1] - t) * 1.6, 0.0, 1.0)
	# --- Blenden: Schwarz -> All -> Glut -> Aufschlag (schwarz) -> Absturzort ---
	if t < 1.2:
		fade.color = Color(0, 0, 0, 1.0 - t / 1.2)
	elif t > 22.0 and t < 23.0:
		var k := (t - 22.0) / 1.0
		fade.color = Color(1, 0.90 - 0.1 * k, 0.72, k * k)
	elif t >= 23.0 and t < 24.6:
		fade.color = Color(1, 0.8, 0.6).lerp(Color.BLACK, clampf((t - 23.0) * 5.0, 0.0, 1.0))
	elif t >= 24.6 and t < Crash.T_WAKE:
		fade.color = Color.BLACK
	elif t > Crash.T_BLOW and t < Crash.T_OUT + 2.4:
		# Sprengung, dann beißender Staub
		var b := clampf((t - Crash.T_BLOW) * 3.0, 0.0, 1.0) * clampf(1.0 - (t - Crash.T_OUT - 0.3) / 2.1, 0.0, 1.0)
		fade.color = Color(0.60, 0.54, 0.47).lerp(Color(1, 0.96, 0.90), clampf(1.0 - (t - Crash.T_BLOW) * 2.2, 0.0, 1.0)) * Color(1, 1, 1, b * 0.88)
	elif t > END_TIME - 1.4:
		fade.color = Color(0, 0, 0, clampf((t - END_TIME + 1.4) / 1.3, 0.0, 1.0))
	else:
		# kurzes Aufblitzen bei Treffern
		fade.color = Color(1, 0.85, 0.65, stage.flash * 0.45)
	skip_label.modulate.a = clampf(t - 1.0, 0.0, 0.7)
	if t >= END_TIME:
		_finish()

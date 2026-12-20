extends PanelContainer
## Einstellungsfenster (Hauptmenü und Pausenmenü).

signal closed

var _fps: CheckBox


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	v.custom_minimum_size = Vector2(440, 0)
	add_child(v)
	var t := Label.new()
	t.text = "Einstellungen"
	t.theme_type_variation = "Title"
	t.add_theme_font_size_override("font_size", 22)
	v.add_child(t)
	var sep := ColorRect.new()
	sep.color = Color(0.05, 0.05, 0.05)
	sep.custom_minimum_size = Vector2(0, 2)
	v.add_child(sep)

	_section(v, "Grafik")
	_check(v, "Vollbild", Settings.fullscreen, func(on): Settings.fullscreen = on; Settings.apply())
	_check(v, "VSync", Settings.vsync, func(on): Settings.vsync = on; Settings.apply())
	_fps = _check(v, "FPS anzeigen", Settings.show_fps, func(on): Settings.show_fps = on)
	_ui_size_row(v)

	_section(v, "Spiel")
	_check(v, "Intro bei neuem Spiel zeigen", Settings.show_intro, func(on): Settings.show_intro = on)
	_check(v, "Tag-/Nacht-Wechsel", Settings.day_night, func(on): Settings.day_night = on)
	_slider(v, "Zoom-Geschwindigkeit", 0.5, 2.0, 0.1, Settings.zoom_speed, func(x): Settings.zoom_speed = x, "%.1f ×", 1.0)

	_section(v, "Ton")
	_slider(v, "Gesamtlautstärke", 0.0, 1.0, 0.05, Settings.vol_master, func(x): Settings.vol_master = x; Sfx.apply_volumes(), "%d %%", 100.0)
	_slider(v, "Effekte & Maschinen", 0.0, 1.0, 0.05, Settings.vol_sfx, func(x): Settings.vol_sfx = x; Sfx.apply_volumes(); Sfx.play("ui_click"), "%d %%", 100.0)
	_slider(v, "Umgebung (Wind, Vögel)", 0.0, 1.0, 0.05, Settings.vol_ambient, func(x): Settings.vol_ambient = x; Sfx.apply_volumes(), "%d %%", 100.0)
	_slider(v, "Musik", 0.0, 1.0, 0.05, Settings.vol_music, func(x): Settings.vol_music = x; Sfx.apply_volumes(), "%d %%", 100.0)

	var b := Button.new()
	b.text = "Fertig"
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 40)
	b.pressed.connect(func():
		Settings.save_settings()
		visible = false
		closed.emit())
	v.add_child(b)


## Oberflächengröße: Klein / Mittel / Groß / Sehr groß
func _ui_size_row(v: VBoxContainer) -> void:
	var h := HBoxContainer.new()
	var l := Label.new()
	l.text = "Oberfläche"
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	var grp := ButtonGroup.new()
	# nächstliegende Stufe zur gespeicherten Größe markieren
	var best := 0
	for i in Settings.UI_SIZES.size():
		if absf(Settings.UI_SIZES[i][1] - Settings.ui_scale) < absf(Settings.UI_SIZES[best][1] - Settings.ui_scale):
			best = i
	for i in Settings.UI_SIZES.size():
		var b := Button.new()
		b.text = Settings.UI_SIZES[i][0]
		b.toggle_mode = true
		b.button_group = grp
		b.button_pressed = i == best
		b.focus_mode = Control.FOCUS_NONE
		var val: float = Settings.UI_SIZES[i][1]
		b.pressed.connect(func():
			Settings.ui_scale = val
			Settings.apply_ui())
		h.add_child(b)
	v.add_child(h)


func _section(v: VBoxContainer, text: String) -> void:
	var l := Label.new()
	l.text = text.to_upper()
	l.theme_type_variation = "Title"
	l.add_theme_font_size_override("font_size", 14)
	v.add_child(l)


func _check(v: VBoxContainer, text: String, val: bool, cb: Callable) -> CheckBox:
	var c := CheckBox.new()
	c.text = text
	c.button_pressed = val
	c.focus_mode = Control.FOCUS_NONE
	c.toggled.connect(cb)
	v.add_child(c)
	return c


func _slider(v: VBoxContainer, text: String, mn: float, mx: float, step: float, val: float, cb: Callable, fmt: String, mul: float) -> void:
	var h := HBoxContainer.new()
	var l := Label.new()
	l.text = text
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	var s := HSlider.new()
	s.min_value = mn
	s.max_value = mx
	s.step = step
	s.value = val
	s.custom_minimum_size = Vector2(160, 20)
	s.focus_mode = Control.FOCUS_NONE
	h.add_child(s)
	var vl := Label.new()
	vl.custom_minimum_size = Vector2(60, 0)
	vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	vl.text = fmt % (val * mul)
	h.add_child(vl)
	s.value_changed.connect(func(x):
		cb.call(x)
		vl.text = fmt % (x * mul))
	v.add_child(h)

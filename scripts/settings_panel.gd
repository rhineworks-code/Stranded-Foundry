extends PanelContainer
## Einstellungsfenster (Hauptmenü und Pausenmenü) mit Reitern: Anzeige · Grafik · Spiel · Controller · Tasten · Ton.

signal closed

const TABS := ["Anzeige", "Grafik", "Spiel", "Controller", "Tasten", "Ton"]
static var last_tab := 0

var _tab_btns: Array = []
var _page: VBoxContainer
var _tab := 0
var _preset_btns: Array = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	v.custom_minimum_size = Vector2(660, 0)
	add_child(v)
	var t := Label.new()
	t.text = "Einstellungen"
	t.theme_type_variation = "Title"
	t.add_theme_font_size_override("font_size", 22)
	v.add_child(t)
	# Reiter
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	v.add_child(tabs)
	var grp := ButtonGroup.new()
	for i in TABS.size():
		var b := Button.new()
		b.text = TABS[i]
		b.toggle_mode = true
		b.button_group = grp
		b.focus_mode = Control.FOCUS_NONE
		b.set_meta("pad_reiter", "einstellungen")
		b.custom_minimum_size = Vector2(104, 36)
		b.add_theme_font_size_override("font_size", 16)
		b.pressed.connect(_show_tab.bind(i))
		tabs.add_child(b)
		_tab_btns.append(b)
	var sep := ColorRect.new()
	sep.color = Color(0.05, 0.05, 0.05)
	sep.custom_minimum_size = Vector2(0, 2)
	v.add_child(sep)
	_page = VBoxContainer.new()
	_page.add_theme_constant_override("separation", 9)
	_page.custom_minimum_size = Vector2(0, 430)
	v.add_child(_page)

	var b := Button.new()
	b.text = "Fertig"
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 40)
	b.pressed.connect(func():
		Settings.save_settings()
		visible = false
		closed.emit())
	v.add_child(b)
	visibility_changed.connect(func():
		if not is_visible_in_tree():
			Music.anhoeren_ende())
	tree_exiting.connect(Music.anhoeren_ende)
	_show_tab(last_tab)


func _show_tab(i: int) -> void:
	_tab = i
	last_tab = i
	Eingabe.fang = Callable()
	_tab_btns[i].button_pressed = true
	for c in _page.get_children():
		c.queue_free()
	match i:
		0: _build_display()
		1: _build_graphics()
		2: _build_game()
		3: _build_pad()
		4: _build_tasten()
		5: _build_sound()


func _rebuild() -> void:
	call_deferred("_show_tab", _tab)


# ---------------------------------------------------------------- Anzeige
func _build_display() -> void:
	var v := _page
	_option(v, "Fenstermodus", Settings.WINDOW_MODES, Settings.window_mode, func(i):
		Settings.window_mode = i
		Settings.apply_display()
		_rebuild())
	var res_list: Array = Settings.RESOLUTIONS.duplicate()
	if not Settings.resolution in res_list:
		res_list.append(Settings.resolution)
	var ro := _option(v, "Fenstergröße", res_list, res_list.find(Settings.resolution), func(i):
		Settings.resolution = res_list[i]
		Settings.apply_display())
	ro.disabled = Settings.window_mode != 0
	if Settings.window_mode != 0:
		_hint(v, "Im Vollbild wird die Bildschirmauflösung genutzt – die Bildschärfe stellst du unter Grafik → Render-Auflösung ein.")
	_check(v, "VSync (Bild ohne Zerreißen, begrenzt auf die Bildschirmfrequenz)", Settings.vsync, func(on):
		Settings.vsync = on
		Settings.apply_display())
	var fps_names := []
	for f in Settings.FPS_LIMITS:
		fps_names.append("Unbegrenzt" if f == 0 else "%d FPS" % f)
	_option(v, "FPS-Grenze", fps_names, maxi(0, Settings.FPS_LIMITS.find(Settings.max_fps)), func(i):
		Settings.max_fps = Settings.FPS_LIMITS[i]
		Settings.apply_display())
	_check(v, "FPS anzeigen", Settings.show_fps, func(on): Settings.show_fps = on)
	_check(v, "Kompassband oben am Bildschirm", Settings.show_compass, func(on): Settings.show_compass = on)
	_check(v, "Störungszeichen über Maschinen", Settings.show_problems, func(on): Settings.show_problems = on)
	_ui_size_row(v)


# ---------------------------------------------------------------- Grafik
func _build_graphics() -> void:
	var v := _page
	# Voreinstellungen
	var h := HBoxContainer.new()
	var l := Label.new()
	l.text = "Qualität"
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	var grp := ButtonGroup.new()
	grp.allow_unpress = true
	_preset_btns = []
	for i in Settings.QUALITY_NAMES.size():
		var b := Button.new()
		b.text = Settings.QUALITY_NAMES[i]
		b.toggle_mode = true
		b.button_group = grp
		b.button_pressed = i == Settings.quality
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(78, 0)
		b.pressed.connect(func():
			Settings.set_quality(i)
			_rebuild())
		h.add_child(b)
		_preset_btns.append(b)
	v.add_child(h)
	# Renderer
	var cur_compat := Settings.is_compat()
	var want_compat := Settings.renderer == "gl_compatibility"
	_option(v, "Renderer", ["Vulkan – beste Qualität", "OpenGL – für ältere PCs"], 1 if want_compat else 0, func(i):
		var r := "gl_compatibility" if i == 1 else "forward_plus"
		Settings.set_renderer(r)
		_rebuild())
	if want_compat != cur_compat:
		var hb := HBoxContainer.new()
		var hl := Label.new()
		hl.text = "Der Renderer wechselt nach einem Neustart."
		hl.add_theme_color_override("font_color", Color(1.0, 0.8, 0.4))
		hl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(hl)
		var rb := Button.new()
		rb.text = "Jetzt neu starten"
		rb.focus_mode = Control.FOCUS_NONE
		rb.disabled = not OS.has_feature("template")
		rb.pressed.connect(func(): Settings.restart_game())
		hb.add_child(rb)
		v.add_child(hb)
	if not cur_compat:
		_option(v, "Hochskalierung (FSR 2)", Settings.FSR2_NAMES, Settings.fsr2, func(i):
			Settings.fsr2 = i
			Settings.apply_graphics()
			Settings.save_settings()
			_rebuild())
	if cur_compat or Settings.fsr2 == 0:
		_slider(v, "Render-Auflösung", 0.5, 1.0, 0.05, Settings.render_scale, func(x):
			Settings.render_scale = x
			_custom(), "%d %%", 100.0)
	else:
		_hint(v, "FSR 2 rechnet das Bild mit %d %% und macht daraus ein scharfes, geglättetes Bild. Render-Auflösung und Kantenglättung sind so lange fest eingestellt." % roundi(Settings.FSR2_SCALE[Settings.fsr2] * 100.0))
	_option(v, "Schatten", Settings.SHADOW_NAMES, Settings.shadows, func(i):
		Settings.shadows = i
		_custom())
	_option(v, "Kantenglättung", Settings.AA_NAMES, Settings.aa, func(i):
		Settings.aa = i
		_custom())
	_option(v, "Gras & Pflanzen", Settings.VEG_NAMES, Settings.vegetation, func(i):
		Settings.vegetation = i
		_custom())
	_slider(v, "Sichtweite (Bäume, Steine)", 0.5, 1.5, 0.05, Settings.view_dist, func(x):
		Settings.view_dist = x
		_custom(), "%d %%", 100.0)
	var c := _check(v, "Umgebungsverdeckung (SSAO)", Settings.ssao, func(on):
		Settings.ssao = on
		_custom())
	if cur_compat:
		c.disabled = true
		c.tooltip_text = "Mit OpenGL nicht verfügbar"
	_check(v, "Leuchteffekte (Glow)", Settings.glow, func(on):
		Settings.glow = on
		_custom())
	c = _check(v, "Lichtstrahlen (Volumetric Light)", Settings.strahlen, func(on):
		Settings.strahlen = on
		_custom())
	if cur_compat:
		c.disabled = true
		c.tooltip_text = "Mit OpenGL nicht verfügbar"
	else:
		c.tooltip_text = "Sonnenstrahlen durch Laub und Fenster, Lichtkegel an Lampen. Kostet auf älteren Grafikkarten Bilder pro Sekunde."
	_check(v, "Farbstimmung (Color Grading)", Settings.grading, func(on):
		Settings.grading = on
		Settings.save_settings())
	_check(v, "Wolkenschatten", Settings.clouds, func(on):
		Settings.clouds = on
		_custom())
	_hint(v, "Grafikkarte: %s · %s" % [RenderingServer.get_video_adapter_name(), "OpenGL" if cur_compat else "Vulkan"])


## Einzelne Grafikoption geändert → „Benutzerdefiniert“
func _custom() -> void:
	Settings.apply_graphics()
	Settings.quality = -1
	for b in _preset_btns:
		if is_instance_valid(b):
			b.set_pressed_no_signal(false)


# ---------------------------------------------------------------- Spiel / Ton
func _build_game() -> void:
	var v := _page
	_check(v, "Intro bei neuem Spiel zeigen", Settings.show_intro, func(on): Settings.show_intro = on)
	_check(v, "Erste Schritte: Führung zu Beginn eines Spiels", Settings.fuehrung, func(on): Settings.fuehrung = on)
	_check(v, "Tag-/Nacht-Wechsel", Settings.day_night, func(on): Settings.day_night = on)
	_check(v, "Kamera am Bildschirmrand verschieben", Settings.edge_scroll, func(on): Settings.edge_scroll = on)
	_slider(v, "Minikarte: Sichtbarkeit (mit der Maus darauf immer 100 %)", 0.1, 1.0, 0.05, Settings.mini_sicht, func(x): Settings.mini_sicht = x, "%d %%", 100.0)
	_slider(v, "Zoom-Geschwindigkeit", 0.5, 2.0, 0.1, Settings.zoom_speed, func(x): Settings.zoom_speed = x, "%.1f ×", 1.0)
	_slider(v, "Maus-Empfindlichkeit (Ego-Ansicht)", 0.3, 3.0, 0.1, Settings.mouse_sens, func(x): Settings.mouse_sens = x, "%.1f ×", 1.0)
	_slider(v, "Automatisch speichern alle (0 = aus)", 0.0, 30.0, 1.0, float(Settings.autosave_min), func(x): Settings.autosave_min = int(x), "%d min", 1.0)
	_check(v, "Maus-Y invertieren (Ego-Ansicht)", Settings.invert_y, func(on): Settings.invert_y = on)
	_check(v, "Updates automatisch herunterladen (Windows)", Settings.auto_update, func(on): Settings.auto_update = on)
	_hint(v, "Spielkonsole: Taste ^ (links neben der 1) – alle Befehle in KONSOLE.md")


# ---------------------------------------------------------------- Controller und Tasten
func _rollfeld(h: float) -> VBoxContainer:
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size = Vector2(0, h)
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_page.add_child(sc)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 6)
	sc.add_child(v)
	if _roll_y.has(_tab):
		sc.get_v_scroll_bar().changed.connect(func(): sc.scroll_vertical = _roll_y[_tab], CONNECT_ONE_SHOT)
	sc.get_v_scroll_bar().value_changed.connect(func(y): _roll_y[_tab] = int(y))
	return v

var _roll_y := {}


func _build_pad() -> void:
	var da := Input.get_connected_joypads()
	_hint(_page, ("Verbunden: %s" % Input.get_joy_name(da[0])) if not da.is_empty() else "Kein Controller verbunden. Sobald du einen Knopf darauf drückst, schaltet das Spiel von selbst um.")
	var v := _rollfeld(400)
	var e = Eingabe
	_slider(v, "Umsehen in der Ich-Ansicht", 0.3, 2.5, 0.1, e.blick, func(x): e.blick = x; e.speichern(), "%.1f ×", 1.0)
	_slider(v, "Tempo des Zielpunkts", 0.4, 2.5, 0.1, e.zeiger, func(x): e.zeiger = x; e.speichern(), "%.1f ×", 1.0)
	_slider(v, "Totzone der Sticks", 0.05, 0.40, 0.01, e.tot, func(x): e.tot = x; e.speichern(), "%d %%", 100.0)
	_slider(v, "Vibration", 0.0, 1.0, 0.1, e.rumpeln, func(x):
		e.rumpeln = x
		e.speichern()
		e.ruckeln(0.6, 0.6, 0.18), "%d %%", 100.0)
	_check(v, "Zielhilfe mit Waffen", e.zielhilfe, func(on): e.zielhilfe = on; e.speichern())
	_check(v, "Hoch und runter beim Umsehen vertauschen", e.y_um, func(on): e.y_um = on; e.speichern())
	_check(v, "Knopfhilfen einblenden", e.hinweise, func(on): e.hinweise = on; e.speichern())
	_ueberschrift(v, "Belegung im Spiel")
	for p in e.PAD:
		_belegung(v, p[0], p[1], true)
	_hint(v, "Die Sticks bewegen Figur und Ziel. In Fenstern bleiben die Knöpfe immer gleich.")
	_standard(v, e.PAD, e.knoepfe)


func _build_tasten() -> void:
	var v := _rollfeld(430)
	for t in Eingabe.TASTEN:
		_belegung(v, t[0], t[1], false)
	_hint(v, "Fest belegt: 1 bis 0 (Schnellleiste), Pfeiltasten (laufen), Esc (zurück), Enter (Nachricht), Pos1 (Norden), ^ (Konsole).")
	_standard(v, Eingabe.TASTEN, Eingabe.tasten)


func _ueberschrift(v: VBoxContainer, t: String) -> void:
	var l := Label.new()
	l.text = t
	l.theme_type_variation = "Title"
	l.add_theme_font_size_override("font_size", 15)
	v.add_child(l)


func _belegung(v: VBoxContainer, id: String, name_: String, ist_pad: bool) -> void:
	var h := HBoxContainer.new()
	var l := Label.new()
	l.text = name_
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	var b := Button.new()
	b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	var zeig := func():
		b.text = Eingabe.knopf_text(id) if ist_pad else Eingabe.tasten_name(Eingabe.tasten[id])
	zeig.call()
	b.custom_minimum_size = Vector2(190, 32)
	b.focus_mode = Control.FOCUS_NONE
	if ist_pad:
		b.add_theme_font_size_override("font_size", 19)
	b.pressed.connect(func():
		b.text = "Knopf drücken …" if ist_pad else "Taste drücken …"
		b.add_theme_font_size_override("font_size", 15)
		Eingabe.fang = func(wert: int, vom_pad: bool):
			var fest: bool = wert in [KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_HOME] or (wert >= KEY_0 and wert <= KEY_9)
			if vom_pad == ist_pad and (ist_pad or not fest) and (not ist_pad or Eingabe.ZEICHEN.has(wert)):
				Eingabe.belege(id, wert, ist_pad)
				Sfx.play("ui_click", 0.7)
			elif is_instance_valid(b) and fest and wert != KEY_ESCAPE:
				Sfx.play("error", 0.5)
			if is_inside_tree():
				_rebuild())
	h.add_child(b)
	v.add_child(h)


func _standard(v: VBoxContainer, liste: Array, ziel: Dictionary) -> void:
	var b := Button.new()
	b.text = "Alles auf Standard zurücksetzen"
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 34)
	b.pressed.connect(func():
		for t in liste:
			ziel[t[0]] = t[2]
		Eingabe._neu()
		Eingabe.speichern()
		Eingabe.belegung.emit()
		Eingabe._auffrischen()
		_rebuild())
	v.add_child(b)


func _build_sound() -> void:
	var v := _page
	_slider(v, "Gesamtlautstärke", 0.0, 1.0, 0.05, Settings.vol_master, func(x): Settings.vol_master = x; Sfx.apply_volumes(), "%d %%", 100.0)
	_slider(v, "Musik", 0.0, 1.0, 0.05, Settings.vol_music, func(x): Settings.vol_music = x; Sfx.apply_volumes(), "%d %%", 100.0)
	_slider(v, "Effekte & Maschinen", 0.0, 1.0, 0.05, Settings.vol_sfx, func(x): Settings.vol_sfx = x; Sfx.apply_volumes(); Sfx.play("ui_click"), "%d %%", 100.0)
	_slider(v, "Umgebung (Wind, Vögel)", 0.0, 1.0, 0.05, Settings.vol_ambient, func(x): Settings.vol_ambient = x; Sfx.apply_volumes(), "%d %%", 100.0)
	_titelliste(v)


## Musiktitel: Klick auf einen Titel spielt ihn an, das Häkchen nimmt ihn in die Dauerschleife auf
func _titelliste(v: VBoxContainer) -> void:
	var kopf := HBoxContainer.new()
	var l := Label.new()
	l.text = "Musik im Spiel"
	l.theme_type_variation = "Title"
	l.add_theme_font_size_override("font_size", 16)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kopf.add_child(l)
	var alle := CheckButton.new()
	alle.text = "Alle abspielen"
	alle.focus_mode = Control.FOCUS_NONE
	kopf.add_child(alle)
	v.add_child(kopf)
	var liste := VBoxContainer.new()
	liste.add_theme_constant_override("separation", 1)
	v.add_child(liste)
	var hin := Label.new()
	hin.add_theme_font_size_override("font_size", 13)
	hin.add_theme_color_override("font_color", Color(0.65, 0.7, 0.78))
	var zeilen := []
	var stand := func() -> void:
		var n: int = Music.auswahl().size()
		alle.set_pressed_no_signal(n == zeilen.size())
		hin.text = "Klick auf einen Titel spielt ihn an. Angehakte Titel laufen im Spiel in Dauerschleife." if n > 0 else "Kein Titel angehakt – im Spiel bleibt es still."
		for z in zeilen:
			(z[2] as CheckBox).set_pressed_no_signal(Music.gewaehlt(z[0]))
	var leer := StyleBoxEmpty.new()
	leer.content_margin_left = 6
	var hell := StyleBoxFlat.new()
	hell.bg_color = Color(1, 1, 1, 0.07)
	hell.content_margin_left = 6
	for i in Music.available():
		var t: Dictionary = Music.TRACKS[i]
		var h := HBoxContainer.new()
		var b := Button.new()
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = true
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 25)
		b.add_theme_font_size_override("font_size", 14)
		b.tooltip_text = "Anhören (noch einmal klicken beendet)"
		for s in ["normal", "disabled", "focus"]:
			b.add_theme_stylebox_override(s, leer)
		for s in ["hover", "pressed"]:
			b.add_theme_stylebox_override(s, hell)
		b.set_meta("titel", "%s  –  %s" % [t["title"], t["artist"]])
		b.pressed.connect(func(): Music.anhoeren(i))
		h.add_child(b)
		var c := CheckBox.new()
		c.focus_mode = Control.FOCUS_NONE
		c.tooltip_text = "In der Dauerschleife abspielen"
		c.toggled.connect(func(an):
			Music.waehlen(i, an)
			stand.call())
		h.add_child(c)
		liste.add_child(h)
		zeilen.append([i, b, c])
	alle.toggled.connect(func(an):
		Music.alle_waehlen(an)
		stand.call())
	stand.call()
	v.add_child(hin)
	# laufenden Titel hervorheben
	var zeit := func(s: float) -> String: return "%d:%02d" % [int(s) / 60, int(s) % 60]
	var zeigen := func() -> void:
		var c: Dictionary = Music.current_info()
		for z in zeilen:
			var b: Button = z[1]
			var an: bool = Music.current == z[0] and Music.is_playing()
			b.text = ("▶  " if an else "♪  ") + str(b.get_meta("titel")) + ("     %s / %s" % [zeit.call(c["pos"]), zeit.call(c["len"])] if an else "")
			b.add_theme_color_override("font_color", Color(1.0, 0.72, 0.3) if an else Color(0.86, 0.88, 0.92))
	zeigen.call()
	var uhr := Timer.new()
	uhr.wait_time = 0.25
	uhr.autostart = true
	uhr.timeout.connect(zeigen)
	liste.add_child(uhr)


# ---------------------------------------------------------------- Bausteine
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


func _hint(v: VBoxContainer, text: String) -> void:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", Color(0.65, 0.7, 0.78))
	v.add_child(l)


func _option(v: VBoxContainer, text: String, items: Array, sel: int, cb: Callable) -> OptionButton:
	var h := HBoxContainer.new()
	var l := Label.new()
	l.text = text
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	var o := OptionButton.new()
	for it in items:
		o.add_item(str(it))
	o.selected = clampi(sel, 0, items.size() - 1)
	o.custom_minimum_size = Vector2(260, 32)
	o.focus_mode = Control.FOCUS_NONE
	o.item_selected.connect(cb)
	h.add_child(o)
	v.add_child(h)
	return o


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
	s.custom_minimum_size = Vector2(200, 20)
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

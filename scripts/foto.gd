extends CanvasLayer
## Fotomodus [F8]: Die Zeit steht still, die Kamera fliegt frei. Mit Blickwinkel, Tiefenschärfe, Neigung und Bildlook.
## Bilder landen im Bilder-Ordner unter „Stranded Foundry“.

const UITheme := preload("res://scripts/ui_theme.gd")
const WEIT := 70.0                # so weit darf sich die Kamera von der Figur entfernen (Kacheln)
const LOOKS := [["Natürlich", 1.0, 1.0, 1.0], ["Kräftig", 1.35, 1.12, 1.02], ["Warm", 1.1, 1.05, 1.03], ["Kühl", 0.9, 1.06, 1.0], ["Film", 0.72, 1.22, 0.96], ["Schwarz-Weiß", 0.0, 1.18, 1.02]]

var main = null
var view = null
var an := false
var pos := Vector3.ZERO           # wie view.cam.position (verschobener Ursprung)
var yaw := 0.0
var pitch := 0.0
var werte := {}
var look := 0
var _alt := {}
var _panel: PanelContainer
var _info: Label
var _schau := false               # rechte Maustaste gehalten
var _knipst := false
var _ziel := Vector3.ZERO         # Kamera gleitet nach


func _ready() -> void:
	layer = 60
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = main.ui.root.theme
	add_child(root)
	_panel = PanelContainer.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_panel.offset_right = -16
	root.add_child(_panel)
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(290, 0)
	v.add_theme_constant_override("separation", 6)
	_panel.add_child(v)
	var t := Label.new()
	t.text = "Fotomodus"
	t.theme_type_variation = "Title"
	t.add_theme_font_size_override("font_size", 20)
	v.add_child(t)
	_regler(v, "Blickwinkel", "fov", 12.0, 100.0, 60.0, 1.0)
	_regler(v, "Tiefenschärfe", "dof", 0.0, 1.0, 0.0, 0.01)
	_regler(v, "Schärfe bei (m)", "fern", 1.0, 160.0, 16.0, 0.5)
	_regler(v, "Neigung", "roll", -45.0, 45.0, 0.0, 1.0)
	_regler(v, "Helligkeit", "hell", 0.5, 1.6, 1.0, 0.01)
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", 4)
	f.add_theme_constant_override("v_separation", 4)
	for i in LOOKS.size():
		var b := _knopf(LOOKS[i][0], func():
			look = i
			for k in f.get_child_count():
				(f.get_child(k) as Button).set_pressed_no_signal(k == i)
			_bild())
		b.toggle_mode = true
		b.button_pressed = i == 0
		f.add_child(b)
	v.add_child(f)
	var fig := CheckBox.new()
	fig.text = "Figur zeigen"
	fig.button_pressed = true
	fig.focus_mode = Control.FOCUS_NONE
	fig.toggled.connect(func(ja): werte["figur"] = ja)
	v.add_child(fig)
	werte["figur"] = true
	v.add_child(_knopf("Aufnehmen", func(): knipsen()))
	v.add_child(_knopf("Bilderordner öffnen", func(): OS.shell_open(ordner())))
	_info = Label.new()
	_info.theme_type_variation = "Small"
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_info)


func _knopf(t: String, f: Callable) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 13)
	b.pressed.connect(f)
	return b


func _regler(v: Control, t: String, k: String, a: float, b: float, w: float, s: float) -> void:
	var h := HBoxContainer.new()
	var l := Label.new()
	l.text = t
	l.theme_type_variation = "Small"
	l.custom_minimum_size = Vector2(112, 0)
	h.add_child(l)
	var r := HSlider.new()
	r.min_value = a
	r.max_value = b
	r.step = s
	r.value = w
	r.focus_mode = Control.FOCUS_NONE
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.value_changed.connect(func(x):
		werte[k] = x
		_bild())
	h.add_child(r)
	v.add_child(h)
	werte[k] = w
	werte["_" + k] = r


static func ordner() -> String:
	var b := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
	var o := b.path_join("Stranded Foundry") if b != "" and DirAccess.dir_exists_absolute(b) else ProjectSettings.globalize_path("user://fotos")
	DirAccess.make_dir_recursive_absolute(o)
	return o


# ---------------------------------------------------------------- An und aus
func umschalten() -> void:
	if an:
		aus()
	else:
		ein()


func ein() -> void:
	if an or main.outro or main.paused:
		return
	an = true
	view = main.view
	main.ui.close_windows()
	var c: Camera3D = view.cam
	_alt = {"fp": view.fp, "fov": c.fov, "near": c.near, "attr": c.attributes, "sat": view.env.adjustment_saturation, "kon": view.env.adjustment_contrast, "hell": view.env.adjustment_brightness, "ui": main.ui.visible,
		"yaw": view.yaw, "pitch": view.fp_pitch, "target": view.target, "maus": Input.mouse_mode, "pause": not Net.is_multi()}
	pos = c.position
	_ziel = pos
	var e := c.basis.get_euler(EULER_ORDER_YXZ)
	yaw = e.y
	pitch = clampf(e.x, -1.5, 1.5)
	werte["_fov"].value = clampf(c.fov, 12.0, 100.0)
	werte["_roll"].value = 0.0
	view.fp = true
	view.foto = self
	for i in Eingabe.achse.size():
		Eingabe.achse[i] = 0.0             # der Fotomodus liest die Sticks selbst
	if view.vm != null:
		view.vm.visible = false
	if _alt["pause"]:
		main.paused = true
	main.ui.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	visible = true
	_panel.visible = true
	_info.text = _hilfe()
	_bild()
	Sfx.play("ui_open")


func _hilfe() -> String:
	if Eingabe.pad:
		return "Linker Stick: fliegen · rechter Stick: umsehen · LT/RT: tiefer, höher · LB/RB: Blickwinkel · Steuerkreuz und A: Leiste bedienen · X: Aufnahme · Y: Leiste ausblenden · B: Ende"
	return "WASD fliegen, Q/E tiefer und höher, Umschalt schneller · rechte Maustaste halten: umsehen · Mausrad: Blickwinkel · Leertaste: Aufnahme · H: Leiste ausblenden · Esc: Ende"


func _leiste() -> void:
	_panel.visible = not _panel.visible
	Eingabe.anzeige.aus = not _panel.visible


func aus() -> void:
	if not an:
		return
	an = false
	Eingabe.anzeige.aus = false
	visible = false
	view.foto = null
	view.fp = _alt["fp"]
	view.yaw = _alt["yaw"]
	view.fp_pitch = _alt["pitch"]
	view.target = _alt["target"]
	var c: Camera3D = view.cam
	c.fov = _alt["fov"]
	c.near = _alt["near"]
	c.attributes = _alt["attr"]
	view.env.adjustment_saturation = _alt["sat"]
	view.env.adjustment_contrast = _alt["kon"]
	view.env.adjustment_brightness = _alt["hell"]
	view.player_p["root"].visible = true
	if _alt["pause"]:
		main.paused = false
	main.ui.visible = _alt["ui"]
	Input.mouse_mode = _alt["maus"]
	Sfx.play("ui_close")


## Bildlook und Tiefenschärfe
func _bild() -> void:
	if not an:
		return
	var l: Array = LOOKS[look]
	view.env.adjustment_saturation = _alt["sat"] * l[1]
	view.env.adjustment_contrast = _alt["kon"] * l[2]
	view.env.adjustment_brightness = _alt["hell"] * l[3] * float(werte["hell"])
	var c: Camera3D = view.cam
	if float(werte["dof"]) <= 0.005 or Settings.is_compat():
		c.attributes = _alt["attr"]
		return
	var a := CameraAttributesPractical.new()
	var f: float = float(werte["fern"]) * 0.5             # eine Kachel sind zwei Meter
	a.dof_blur_far_enabled = true
	a.dof_blur_far_distance = f * 1.15
	a.dof_blur_far_transition = maxf(0.4, f * 0.9)
	a.dof_blur_near_enabled = f > 1.0
	a.dof_blur_near_distance = f * 0.85
	a.dof_blur_near_transition = maxf(0.2, f * 0.5)
	a.dof_blur_amount = float(werte["dof"]) * 0.22
	c.attributes = a


# ---------------------------------------------------------------- Kamera
## von view3d je Bild gerufen
func kamera(dt: float) -> void:
	var hin := Vector3.ZERO
	var v := 9.0
	if not Eingabe.pad:
		if Input.is_physical_key_pressed(KEY_W): hin.z -= 1.0
		if Input.is_physical_key_pressed(KEY_S): hin.z += 1.0
		if Input.is_physical_key_pressed(KEY_A): hin.x -= 1.0
		if Input.is_physical_key_pressed(KEY_D): hin.x += 1.0
		if Input.is_physical_key_pressed(KEY_E): hin.y += 1.0
		if Input.is_physical_key_pressed(KEY_Q): hin.y -= 1.0
		if Input.is_key_pressed(KEY_SHIFT): v = 26.0
	else:
		var l := _stick(JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y)
		var r := _stick(JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y)
		hin = Vector3(l.x, Input.get_joy_axis(Eingabe.nr, JOY_AXIS_TRIGGER_RIGHT) - Input.get_joy_axis(Eingabe.nr, JOY_AXIS_TRIGGER_LEFT), l.y)
		yaw -= r.x * dt * 1.9 * float(werte["fov"]) / 60.0
		pitch = clampf(pitch - r.y * dt * 1.5 * float(werte["fov"]) / 60.0, -1.55, 1.55)
		v = 14.0
	var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
	_ziel += (b * Vector3(hin.x, 0, hin.z) + Vector3(0, hin.y, 0)) * v * dt
	var me: Vector2 = main.player_vis() / 32.0
	var ab := Vector2(_ziel.x, _ziel.z) - me
	if ab.length() > WEIT:
		ab = ab.normalized() * WEIT
		_ziel.x = me.x + ab.x
		_ziel.z = me.y + ab.y
	_ziel.y = clampf(_ziel.y, view.gy(_ziel.x, _ziel.z) + 0.25, 90.0)
	pos = pos.lerp(_ziel, 1.0 - exp(-dt * 9.0))
	var c: Camera3D = view.cam
	c.near = 0.08
	c.fov = float(werte["fov"])
	c.position = pos
	c.basis = b * Basis(Vector3.BACK, deg_to_rad(float(werte["roll"])))
	view.yaw = yaw
	view.fp_pitch = pitch
	view.target = Vector3(pos.x, 0.0, pos.z)
	view.player_p["root"].visible = werte["figur"]


static func _stick(x: int, y: int) -> Vector2:
	var v := Vector2(Input.get_joy_axis(Eingabe.nr, x), Input.get_joy_axis(Eingabe.nr, y))
	return v if v.length() > 0.18 else Vector2.ZERO


func _input(ev: InputEvent) -> void:
	if not an:
		return
	if ev is InputEventMouseMotion:
		if _schau:
			var k: float = 0.0022 * float(werte["fov"]) / 60.0 * Settings.mouse_sens
			yaw = wrapf(yaw - ev.relative.x * k, -PI, PI)
			pitch = clampf(pitch - ev.relative.y * k * (-1.0 if Settings.invert_y else 1.0), -1.55, 1.55)
			get_viewport().set_input_as_handled()
		return
	if ev is InputEventMouseButton:
		if ev.button_index == MOUSE_BUTTON_RIGHT:
			_schau = ev.pressed
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if _schau else Input.MOUSE_MODE_VISIBLE
			get_viewport().set_input_as_handled()
		elif ev.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and ev.pressed:
			werte["_fov"].value += -3.0 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else 3.0
			get_viewport().set_input_as_handled()
		return
	if ev is InputEventKey:
		if ev.pressed and not ev.echo:
			match ev.keycode:
				KEY_ESCAPE, KEY_F8:
					aus()
				KEY_SPACE, KEY_ENTER:
					knipsen()
				KEY_H:
					_leiste()
		get_viewport().set_input_as_handled()
		return
	if ev is InputEventJoypadButton:
		if ev.button_index in [JOY_BUTTON_A, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]:
			return                             # Steuerkreuz und A bedienen die Leiste (eingabe/fokus.gd)
		if ev.pressed:
			match ev.button_index:
				JOY_BUTTON_B:
					aus()
				JOY_BUTTON_X:
					knipsen()
				JOY_BUTTON_Y:
					_leiste()
				JOY_BUTTON_LEFT_SHOULDER:
					werte["_fov"].value += 4.0
				JOY_BUTTON_RIGHT_SHOULDER:
					werte["_fov"].value -= 4.0
		get_viewport().set_input_as_handled()
	elif ev is InputEventJoypadMotion:
		get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- Aufnahme
func knipsen() -> String:
	if _knipst or not an:
		return ""
	_knipst = true
	visible = false
	Eingabe.anzeige.aus = true
	Eingabe.anzeige.visible = false
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img: Image = view.get_viewport().get_texture().get_image()
	visible = true
	Eingabe.anzeige.aus = not _panel.visible
	_knipst = false
	var d := Time.get_datetime_dict_from_system()
	var p := ordner().path_join("Stranded Foundry %04d-%02d-%02d %02d-%02d-%02d.png" % [d["year"], d["month"], d["day"], d["hour"], d["minute"], d["second"]])
	if img == null or img.save_png(p) != OK:
		_info.text = "Das Bild ließ sich nicht speichern."
		Sfx.play("error", 0.6)
		return ""
	_info.text = "Gespeichert: " + p
	main.world.on_produced("foto", 1)
	Sfx.play("kamera", 0.9, 0.0)
	return p

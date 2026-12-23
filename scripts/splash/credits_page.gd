extends Control
## Wer das Spiel gemacht hat. Kurzfassung als Startseite, mit full = true die ganze Quellenliste (Knopf „Credits“ im Hauptmenü).

signal closed

const FONT := preload("res://assets/fonts/ChakraPetch-Regular.ttf")
const FONT_B := preload("res://assets/fonts/ChakraPetch-SemiBold.ttf")
const FONT_T := preload("res://assets/fonts/Michroma-Regular.ttf")
const ORANGE := Color(1.0, 0.58, 0.18)
const BLUE := Color(0.36, 0.80, 0.98)
const LIGHT := Color(0.94, 0.96, 0.98)
const GREY := Color(0.74, 0.78, 0.83)

var full := false
var pic: TextureRect
var rows: Array = []            # [Knoten, Startzeit]


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP if full else Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	pic = TextureRect.new()
	pic.texture = load("res://assets/branding/studio/credits_bg.jpg")
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.modulate = Color(0.66, 0.60, 0.66) if not full else Color(0.16, 0.15, 0.18)
	add_child(pic)
	var gt := GradientTexture2D.new()
	gt.gradient = Gradient.new()
	gt.gradient.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	gt.gradient.colors = PackedColorArray([Color(0.01, 0.01, 0.02, 0.60), Color(0.01, 0.01, 0.02, 0.42), Color(0.01, 0.01, 0.02, 0.88)])
	gt.fill_to = Vector2(0, 1)
	var sh := TextureRect.new()
	sh.texture = gt
	sh.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sh.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sh.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(sh)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cc)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 6)
	cc.add_child(v)
	if full:
		_full(v)
	else:
		_short(v)


func _lab(p: Node, text: String, font: Font, fs: int, col: Color, at := 0.0) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(l)
	if not full:
		l.modulate.a = 0.0
		rows.append([l, at])
	return l


func _gap(p: Node, h: float) -> void:
	var g := Control.new()
	g.custom_minimum_size = Vector2(0, h)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(g)


func _short(v: VBoxContainer) -> void:
	_lab(v, "EIN SPIEL VON", FONT_B, 20, ORANGE, 0.15)
	_lab(v, "Alexander Horle", FONT_T, 54, LIGHT, 0.30)
	var line := ColorRect.new()
	line.color = ORANGE
	line.custom_minimum_size = Vector2(120, 3)
	line.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.modulate.a = 0.0
	v.add_child(line)
	rows.append([line, 0.50])
	_gap(v, 2)
	_lab(v, "Idee · Konzept · Entwicklung", FONT, 21, GREY, 0.55)
	_lab(v, "Rhineworks GMNG · Game Development", FONT_B, 21, BLUE, 0.65)
	_gap(v, 34)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 48)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(h)
	var mc: Dictionary = Music.menu_credit()
	var cols := [
		["TITELMUSIK", ["„%s“" % mc["title"], mc["artist"]]],
		["MUSIK", ["Hitctrl · Synth-thetic", "TinyWorlds · Tsorthan Grove", "Ville Seppänen · vitalezzz", "Alexandr Zhelanov"]],
		["GERÄUSCHE", ["FilmCow", "freesound.org", "OpenGameArt"]],
		["SPIELFIGUR", ["MakeHuman", "CMU Motion Capture"]],
		["TECHNIK", ["Godot Engine", "Claude (Anthropic)", "Supertonic (Stimme AURA)"]]]
	for i in cols.size():
		var c := VBoxContainer.new()
		c.add_theme_constant_override("separation", 1)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(c)
		_lab(c, cols[i][0], FONT_B, 15, ORANGE, 0.85 + i * 0.12)
		for t in cols[i][1]:
			_lab(c, t, FONT, 17, LIGHT, 0.92 + i * 0.12)
	_gap(v, 30)
	_lab(v, "© 2026 Alexander Horle", FONT, 15, Color(GREY, 0.75), 1.4)


func _full(v: VBoxContainer) -> void:
	_lab(v, "Credits", FONT_T, 32, LIGHT)
	var box := RichTextLabel.new()
	box.bbcode_enabled = true
	box.custom_minimum_size = Vector2(980, 520)
	box.add_theme_font_override("normal_font", FONT)
	box.add_theme_font_override("bold_font", FONT_B)
	box.add_theme_font_size_override("normal_font_size", 17)
	box.add_theme_font_size_override("bold_font_size", 17)
	box.add_theme_color_override("default_color", GREY)
	box.text = _full_text()
	box.meta_clicked.connect(func(m): OS.shell_open(str(m)))
	v.add_child(box)
	_gap(v, 6)
	var b := Button.new()
	b.text = "Zurück"
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(220, 44)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(func(): closed.emit())
	v.add_child(b)


func _full_text() -> String:
	var o := "[color=#ff942e][b]%s[/b][/color]\n"
	var s := o % "Idee, Konzept und Entwicklung"
	s += "[color=#f0f4f8]Alexander Horle[/color] · Rhineworks GMNG Game Development\n\n"
	s += o % "Technik"
	s += "Godot Engine (MIT-Lizenz, godotengine.org) · erstellt mit Unterstützung von Claude (Anthropic)\nSchriften: Michroma, Chakra Petch (SIL Open Font License)\n\n"
	s += o % "Spielfigur"
	s += "Körper- und Handform: MakeHuman (CC0, gemeinfrei), Raumanzug eigener Entwurf\nBewegungen: The data used in this project was obtained from mocap.cs.cmu.edu. The database was created with funding from NSF EIA-0196217. (Carnegie Mellon University Motion Capture Database)\n\n"
	for f in [["Musik", "res://assets/music/CREDITS.txt"], ["Geräusche und Stimme", "res://assets/sfx/CREDITS.txt"]]:
		s += o % f[0]
		if FileAccess.file_exists(f[1]):
			s += FileAccess.get_file_as_string(f[1]).replace("[", "[lb]").strip_edges() + "\n\n"
	return s


func update(t: float) -> void:
	pic.pivot_offset = size * 0.5
	var z := 1.03 + 0.012 * t
	pic.scale = Vector2(z, z)
	for r in rows:
		r[0].modulate.a = smoothstep(0.0, 0.45, t - float(r[1]))

extends RefCounted
## Aussehen: warmes, dunkles Metall wie im Spiel, Bernstein nur für das, was gerade aktiv oder wichtig ist.

const GRUND := Color("151413")
const LEISTE := Color("1c1a18")
const FLAECHE := Color("24211e")
const FELD := Color("121110")
const LINIE := Color("3a3530")
const TEXT := Color("e6e1d8")
const LEISE := Color("a39a8d")
const AKZENT := Color("ffa82e")
const GRUEN := Color("7ccf6b")
const ROT := Color("ff6b57")


static func kasten(bg: Color, rand := Color.TRANSPARENT, breite := 0, x := 0.0, y := 0.0, radius := 4) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = rand
	s.set_border_width_all(breite)
	s.set_corner_radius_all(radius)
	s.content_margin_left = x
	s.content_margin_right = x
	s.content_margin_top = y
	s.content_margin_bottom = y
	return s


static func thema() -> Theme:
	var t := Theme.new()
	var normal: Font = load("res://fonts/ChakraPetch-Regular.ttf")
	var fett: Font = load("res://fonts/ChakraPetch-SemiBold.ttf")
	var titel: Font = load("res://fonts/Michroma-Regular.ttf")
	t.default_font = normal
	t.default_font_size = 16
	t.set_color("font_color", "Label", TEXT)
	for v in [["Titel", titel, 22, TEXT], ["Abschnitt", fett, 18, TEXT], ["Leise", normal, 15, LEISE], ["Zahl", titel, 20, TEXT], ["Fett", fett, 16, TEXT]]:
		t.set_type_variation(v[0], "Label")
		t.set_font("font", v[0], v[1])
		t.set_font_size("font_size", v[0], v[2])
		t.set_color("font_color", v[0], v[3])
	t.set_stylebox("panel", "PanelContainer", kasten(FLAECHE, Color.TRANSPARENT, 0, 20, 18, 6))
	t.set_type_variation("Zeile", "PanelContainer")
	var z := kasten(Color.TRANSPARENT, LINIE, 0, 0, 9, 0)
	z.border_width_bottom = 1
	t.set_stylebox("panel", "Zeile", z)
	# Knöpfe: normal, Haupt (Bernstein), Gefahr (rot), Nav (Seitenleiste), Wahl (Umschalter)
	_knopf(t, "Button", fett, Color("38332d"), Color("4a433a"), Color("2b2723"), TEXT, TEXT)
	t.set_type_variation("Haupt", "Button")
	_knopf(t, "Haupt", fett, AKZENT, Color("ffbd5c"), Color("d98a1a"), Color("1a1206"), Color("1a1206"))
	t.set_type_variation("Gefahr", "Button")
	_knopf(t, "Gefahr", fett, Color("4a2722"), Color("653029"), Color("38201c"), Color("ffb3a6"), Color("ffd3cb"))
	t.set_type_variation("Wahl", "Button")
	_knopf(t, "Wahl", fett, FELD, Color("2f2a25"), Color("5a3f16"), LEISE, TEXT)
	for k in ["font_pressed_color", "font_hover_pressed_color"]:
		t.set_color(k, "Wahl", Color("ffce85"))
	t.set_type_variation("Nav", "Button")
	for k in [["normal", Color.TRANSPARENT], ["hover", Color("2a2622")], ["pressed", Color("332b20")], ["hover_pressed", Color("332b20")], ["disabled", Color.TRANSPARENT]]:
		var s := kasten(k[1], AKZENT, 0, 20, 10, 0)
		if str(k[0]).contains("pressed"):
			s.border_width_left = 3
		t.set_stylebox(k[0], "Nav", s)
	t.set_font("font", "Nav", fett)
	t.set_font_size("font_size", "Nav", 17)
	t.set_color("font_color", "Nav", LEISE)
	t.set_color("font_hover_color", "Nav", TEXT)
	for k in ["font_pressed_color", "font_hover_pressed_color"]:
		t.set_color(k, "Nav", TEXT)
	t.set_color("font_disabled_color", "Nav", Color(LEISE, 0.4))
	# Eingaben
	for typ in ["LineEdit", "TextEdit"]:
		t.set_stylebox("normal", typ, kasten(FELD, LINIE, 1, 12, 8))
		t.set_stylebox("read_only", typ, kasten(FELD, Color.TRANSPARENT, 0, 12, 8))
		t.set_stylebox("focus", typ, kasten(Color.TRANSPARENT, AKZENT, 1, 12, 8))
		t.set_color("font_color", typ, TEXT)
		t.set_color("font_placeholder_color", typ, Color(LEISE, 0.6))
		t.set_color("caret_color", typ, AKZENT)
		t.set_color("selection_color", typ, Color(AKZENT, 0.35))
	for k in ["normal", "hover", "pressed", "focus", "disabled"]:
		t.set_stylebox(k, "OptionButton", kasten(FELD, AKZENT if k == "focus" else LINIE, 1, 12, 8))
	t.set_font("font", "OptionButton", normal)
	t.set_constant("arrow_margin", "OptionButton", 12)
	t.set_font("font", "CheckBox", normal)
	for k in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		t.set_stylebox(k, "CheckBox", kasten(Color.TRANSPARENT, Color.TRANSPARENT, 0, 2, 4))
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		t.set_color(k, "CheckBox", TEXT)
		t.set_color(k, "OptionButton", TEXT)
	t.set_stylebox("focus", "CheckBox", kasten(Color.TRANSPARENT, AKZENT, 1, 2, 4))
	t.set_icon("unchecked", "CheckBox", _haken(false))
	t.set_icon("checked", "CheckBox", _haken(true))
	t.set_stylebox("panel", "PopupMenu", kasten(Color("2c2824"), LINIE, 1, 6, 6))
	t.set_stylebox("hover", "PopupMenu", kasten(Color("4a3a20"), Color.TRANSPARENT, 0, 6, 4))
	t.set_color("font_color", "PopupMenu", TEXT)
	t.set_color("font_hover_color", "PopupMenu", TEXT)
	t.set_constant("v_separation", "PopupMenu", 8)
	t.set_stylebox("panel", "ItemList", kasten(FELD, LINIE, 1, 8, 6))
	t.set_stylebox("focus", "ItemList", kasten(Color.TRANSPARENT, AKZENT, 1, 8, 6))
	for k in ["selected", "selected_focus", "hovered_selected", "hovered_selected_focus"]:
		t.set_stylebox(k, "ItemList", kasten(Color("5a3f16"), Color.TRANSPARENT, 0, 4, 2, 3))
	t.set_stylebox("hovered", "ItemList", kasten(Color("2f2a25"), Color.TRANSPARENT, 0, 4, 2, 3))
	t.set_color("font_color", "ItemList", TEXT)
	t.set_color("font_selected_color", "ItemList", Color("ffdca6"))
	t.set_constant("v_separation", "ItemList", 7)
	t.set_stylebox("slider", "HSlider", kasten(FELD, LINIE, 1, 0, 3))
	t.set_stylebox("grabber_area", "HSlider", kasten(Color("8a5c1c"), Color.TRANSPARENT, 0, 0, 3))
	t.set_stylebox("grabber_area_highlight", "HSlider", kasten(AKZENT, Color.TRANSPARENT, 0, 0, 3))
	for typ in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", typ, kasten(Color(0, 0, 0, 0.25), Color.TRANSPARENT, 0, 4, 4))
		t.set_stylebox("grabber", typ, kasten(Color("4d463d"), Color.TRANSPARENT, 0, 4, 4))
		t.set_stylebox("grabber_highlight", typ, kasten(Color("6b6153"), Color.TRANSPARENT, 0, 4, 4))
		t.set_stylebox("grabber_pressed", typ, kasten(AKZENT, Color.TRANSPARENT, 0, 4, 4))
	t.set_stylebox("panel", "TooltipPanel", kasten(Color("2c2824"), LINIE, 1, 10, 6))
	t.set_color("font_color", "TooltipLabel", TEXT)
	t.set_color("default_color", "RichTextLabel", TEXT)
	t.set_font("bold_font", "RichTextLabel", fett)
	t.set_constant("line_separation", "RichTextLabel", 3)
	for b in ["HBoxContainer", "VBoxContainer"]:
		t.set_constant("separation", b, 12)
	t.set_constant("h_separation", "HFlowContainer", 10)
	t.set_constant("v_separation", "HFlowContainer", 10)
	return t


static func _haken(an: bool) -> Texture2D:
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="20" height="20"><rect x="1" y="1" width="18" height="18" rx="3" fill="%s" stroke="%s" stroke-width="1.5"/>%s</svg>' % \
		["#ffa82e" if an else "#121110", "#ffa82e" if an else "#8a8073", '<path d="M5 10.5l3.5 3.5L15 6.5" fill="none" stroke="#1a1206" stroke-width="2.4"/>' if an else ""]
	var i := Image.new()
	i.load_svg_from_string(svg)
	return ImageTexture.create_from_image(i)


static func _knopf(t: Theme, typ: String, f: Font, n: Color, h: Color, p: Color, text: Color, texth: Color) -> void:
	for k in [["normal", n], ["hover", h], ["pressed", p], ["hover_pressed", p.lightened(0.06)], ["disabled", Color(n, 0.4)]]:
		t.set_stylebox(k[0], typ, kasten(k[1], Color.TRANSPARENT, 0, 16, 8))
	t.set_stylebox("focus", typ, kasten(Color.TRANSPARENT, Color("ffe0b0"), 2, 16, 8))
	t.set_font("font", typ, f)
	t.set_font_size("font_size", typ, 16)
	for k in ["font_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		t.set_color(k, typ, text)
	t.set_color("font_hover_color", typ, texth)
	t.set_color("font_disabled_color", typ, Color(text, 0.4))

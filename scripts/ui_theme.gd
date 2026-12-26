extends RefCounted
## Industrie-Look für die Oberfläche.

const BG := Color(0.165, 0.16, 0.155, 0.96)
const BG_DARK := Color(0.10, 0.098, 0.095, 1.0)
const BORDER := Color(0.06, 0.06, 0.06, 1.0)
const HILITE := Color(0.30, 0.29, 0.27, 1.0)
const ACCENT := Color(1.0, 0.66, 0.18)
const TITLE := Color(1.0, 0.86, 0.62)
const TEXT := Color(0.90, 0.88, 0.84)


static func box(bg: Color, border: Color, bw := 2, radius := 3, margin := 8.0, shadow := 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(margin)
	if shadow > 0:
		sb.shadow_size = shadow
		sb.shadow_color = Color(0, 0, 0, 0.45)
		sb.shadow_offset = Vector2(2, 3)
	return sb


static func panel_box() -> StyleBoxFlat:
	var sb := box(BG, BORDER, 2, 4, 10.0, 8)
	sb.border_width_top = 3
	sb.border_color = Color(0.05, 0.05, 0.05)
	return sb


static func inner_box() -> StyleBoxFlat:
	var sb := box(Color(0.12, 0.118, 0.113), Color(0.06, 0.06, 0.06), 1, 2, 6.0)
	sb.border_width_bottom = 1
	return sb


static func build() -> Theme:
	var th := Theme.new()
	th.default_font_size = 15
	var bold := SystemFont.new()
	bold.font_names = PackedStringArray(["Segoe UI", "Noto Sans", "Arial", "sans-serif"])
	bold.font_weight = 700
	var reg := SystemFont.new()
	reg.font_names = PackedStringArray(["Segoe UI", "Noto Sans", "Arial", "sans-serif"])
	# Knopfsymbole des Controllers
	var pad: Font = load("res://assets/fonts/pad.ttf")
	bold.fallbacks = [pad]
	reg.fallbacks = [pad]
	th.default_font = reg
	th.set_color("font_color", "Label", TEXT)
	th.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0.6))
	th.set_constant("shadow_offset_x", "Label", 1)
	th.set_constant("shadow_offset_y", "Label", 1)
	# Titel
	th.set_type_variation("Title", "Label")
	th.set_font("font", "Title", bold)
	th.set_font_size("font_size", "Title", 18)
	th.set_color("font_color", "Title", TITLE)
	th.set_type_variation("Small", "Label")
	th.set_font_size("font_size", "Small", 13)
	th.set_color("font_color", "Small", Color(0.75, 0.73, 0.7))
	# Panels
	th.set_stylebox("panel", "PanelContainer", panel_box())
	th.set_type_variation("Inner", "PanelContainer")
	th.set_stylebox("panel", "Inner", inner_box())
	# Knöpfe
	var bn := box(Color(0.33, 0.32, 0.30), Color(0.06, 0.06, 0.06), 1, 3, 6.0)
	bn.border_width_bottom = 3
	var bh := box(Color(0.42, 0.40, 0.36), Color(0.06, 0.06, 0.06), 1, 3, 6.0)
	bh.border_width_bottom = 3
	var bp := box(ACCENT.darkened(0.15), Color(0.06, 0.06, 0.06), 1, 3, 6.0)
	bp.border_width_top = 3
	var bd := box(Color(0.22, 0.21, 0.2), Color(0.06, 0.06, 0.06), 1, 3, 6.0)
	for k in [["normal", bn], ["hover", bh], ["pressed", bp], ["hover_pressed", bp], ["disabled", bd]]:
		th.set_stylebox(k[0], "Button", k[1])
	th.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	th.set_color("font_color", "Button", TEXT)
	th.set_color("font_hover_color", "Button", Color.WHITE)
	th.set_color("font_pressed_color", "Button", Color(0.1, 0.08, 0.05))
	th.set_font("font", "Button", bold)
	th.set_font_size("font_size", "Button", 14)
	# Slots
	th.set_type_variation("Slot", "Button")
	var sn := box(Color(0.21, 0.205, 0.195), Color(0.07, 0.07, 0.07), 1, 2, 3.0)
	sn.border_width_bottom = 2
	sn.border_color = Color(0.06, 0.06, 0.06)
	var sh := box(Color(0.30, 0.28, 0.24), ACCENT, 2, 2, 3.0)
	var sp := box(Color(0.38, 0.30, 0.16), ACCENT, 2, 2, 3.0)
	var sd := box(Color(0.16, 0.15, 0.145), Color(0.07, 0.07, 0.07), 1, 2, 3.0)
	for k in [["normal", sn], ["hover", sh], ["pressed", sp], ["hover_pressed", sp], ["disabled", sd]]:
		th.set_stylebox(k[0], "Slot", k[1])
	th.set_stylebox("focus", "Slot", StyleBoxEmpty.new())
	th.set_constant("icon_max_width", "Slot", 64)
	# Tooltip
	th.set_stylebox("panel", "TooltipPanel", box(Color(0.12, 0.115, 0.11, 0.97), Color(0.45, 0.38, 0.25), 1, 3, 8.0, 4))
	th.set_color("font_color", "TooltipLabel", TEXT)
	# Fortschrittsbalken
	var pb_bg := box(Color(0.08, 0.08, 0.08), Color(0.03, 0.03, 0.03), 1, 2, 0.0)
	var pb_fg := box(ACCENT, Color(0, 0, 0, 0), 0, 2, 0.0)
	th.set_stylebox("background", "ProgressBar", pb_bg)
	th.set_stylebox("fill", "ProgressBar", pb_fg)
	# Scrollbar
	th.set_stylebox("scroll", "VScrollBar", box(Color(0.1, 0.1, 0.1), Color(0, 0, 0), 0, 3, 0.0))
	th.set_stylebox("grabber", "VScrollBar", box(Color(0.4, 0.38, 0.34), Color(0, 0, 0), 0, 3, 0.0))
	th.set_stylebox("grabber_highlight", "VScrollBar", box(ACCENT, Color(0, 0, 0), 0, 3, 0.0))
	return th

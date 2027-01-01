extends CanvasLayer
## Benutzeroberfläche: HUD, Schnellleiste, Inventar/Handwerk, Gebäudefenster, Minikarte, Menüs.

const UITheme := preload("res://scripts/ui_theme.gd")
const SettingsPanel := preload("res://scripts/settings_panel.gd")
const ResearchWindow := preload("res://scripts/research_window.gd")
const StatsWindow := preload("res://scripts/stats_window.gd")
const T := 32

var main = null
var root: Control
var bw_tp: HBoxContainer
var bw_ht: HBoxContainer
var bw_strom: HFlowContainer
var bw_strom_t: Label
var open_b = null

# HUD
var power_bar: ProgressBar
var power_label: Label
var time_label: Label
var fps_label: Label
var goal_title: Label
var goal_bar: ProgressBar
var goal_label: Label
var goal_zahl: Label
var ziel_panel: PanelContainer
const BW_BREIT := 312.0        # Breite des Maschinenfensters
var _bw_wer = null
var _bw_neu := 0
var _tafel_n := 7
var _bw_eng := false           # Maschinenfenster steht links neben der Minikarte
var hotbar_panel: PanelContainer
var hotbar_slots: Array = []
var hotbar_sig := ""
var tip_panel: PanelContainer
var tip_label: Label
var msg_label: Label
var msg_time := 0.0
# Minikarte
var minimap_panel: PanelContainer
var compass_label: Label
var minimap_rect: TextureRect
var minimap_overlay: Control
var minimap_base: Image
var minimap_img: Image
var minimap_tex: ImageTexture
var minimap_atlas: AtlasTexture
var minimap_region := Rect2()
var minimap_timer := 0.0
# Inventar
var inv_window: PanelContainer
var inv_grid: GridContainer
var inv_sig := ""
var craft_list: VBoxContainer
var craft_tab_btns: Array = []
var craft_cat := 0
var craft_rows: Array = []
var queue_box: HBoxContainer
var queue_bar: ProgressBar
var queue_text: Label
var queue_sig := ""
# Gebäudefenster
var bwin: PanelContainer
var bw_icon: TextureRect
var bw_title: Label
var bw_status: Label
var bw_bar: ProgressBar
var bw_slots: HFlowContainer
var bw_lv: VBoxContainer         # Ebenen (Lagercontainer, Vertikalband)
var bw_mod: VBoxContainer        # Modulplätze der Produktionsgebäude
var bw_mod_sig := ""
var bw_rollen: ScrollContainer    # Rezeptliste
var bw_lv_sig := ""
var bw_ebene := 0                # gezeigte Ebene eines Containerstapels
var bw_info: Label
var bw_stil: HBoxContainer        # Einstellungen merken und übernehmen
var bw_regler: VBoxContainer
var bw_fern: VBoxContainer
var bw_insert_title: Label
var bw_insert: GridContainer
var bw_recipes_box: VBoxContainer
var bw_recipes: GridContainer
var bw_take: Button
var bw_dreh: Button
var bw_sig := ""
var bw_slot_sig := ""
# Menüs
var menu_panel: PanelContainer
var help_panel: PanelContainer
var story_panel: PanelContainer
var victory_panel: PanelContainer
var victory_stats: Label
var settings_panel: PanelContainer
var ship_bar: ProgressBar
var ship_label: Label
var bw_heimat: Button
var bw_launch: Button
var bw_sonar: VBoxContainer
var bw_sonar_lbl: Label
var bw_sonar_go: Button
var bw_sonar_add: HBoxContainer
var bw_sonar_auto: CheckBox
var bw_sonar_sig := ""
var research_win
var res_label: Label
var res_bar: ProgressBar
var recipe_locks := {}
var reach_cool := 0.0
var mine_bar: ColorRect
var mine_fill: ColorRect
var mine_box: Control
var mine_plate: PanelContainer
var mine_icon: TextureRect
var mine_label: Label
var ui_timer := 0.0


var einstieg := preload("res://scripts/einstieg.gd").new()   # Erste Schritte
var einstieg_karte
var tier_hud                 # Namen und Zutrauen über den Tieren
var strom_tafel: PanelContainer
var kompass                  # Kompassband (kompass.gd)
var plan_win                 # Baupläne [F2]
var fern_win                 # Fernverkehr [F4]
var erf_win                  # Erfolge [F7]
var log_win                  # Logbuch [F6]
var heimat_win               # Neue Heimat [F10]
var buch_win                 # Rezeptbuch [F3]
var craft_such: LineEdit     # Suche im Handwerk
var tier_win                 # Partner-Fenster und Tafel (tiere/fenster.gd)


func _ready() -> void:
	Music.track_changed.connect(_on_track)
	layer = 2
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UITheme.build()
	add_child(root)
	var ph := ProblemHud.new()
	ph.main = main
	root.add_child(ph)
	var mh := MarkerHud.new()
	mh.main = main
	root.add_child(mh)
	tier_hud = preload("res://scripts/tiere/anzeige.gd").new()
	tier_hud.main = main
	root.add_child(tier_hud)
	aura = Aura.new()
	aura.main = main
	root.add_child(aura)
	kompass = preload("res://scripts/kompass.gd").new()
	kompass.main = main
	root.add_child(kompass)
	_build_hud()
	einstieg.main = main
	einstieg_karte = preload("res://scripts/einstieg_karte.gd").new()
	einstieg_karte.bauen(self, main, einstieg)
	root.add_child(einstieg_karte)
	_build_minimap()
	_build_hotbar()
	_build_ziel()
	_build_hp_bar()
	for c in root.get_children():
		c.set_meta("pad_hud", true)          # ständige Anzeige: beim Controller nie der erste Halt
	_build_inventory()
	_build_building_window()
	_build_menu()
	_build_help()
	_build_story()
	_build_victory()
	_build_chat()
	problem_win = ProblemWindow.new()
	problem_win.main = main
	problem_win.visible = false
	_center(problem_win)
	bau_win = preload("res://scripts/bau/menue.gd").new()
	bau_win.main = main
	bau_win.ui = self
	bau_win.visible = false
	_center(bau_win)
	tier_win = preload("res://scripts/tiere/fenster.gd").new()
	tier_win.bauen(self, main)
	bau_leiste = preload("res://scripts/bau/leiste.gd").new()
	bau_leiste.main = main
	bau_leiste.visible = false
	var bl := CenterContainer.new()
	bl.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bl.offset_top = -210
	bl.offset_bottom = -124
	bl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bl.add_child(bau_leiste)
	root.add_child(bl)
	plan_win = preload("res://scripts/plan_window.gd").new()
	plan_win.main = main
	plan_win.ui = self
	plan_win.visible = false
	_center(plan_win)
	stats_win = StatsWindow.new()
	stats_win.main = main
	stats_win.visible = false
	_center(stats_win)
	research_win = ResearchWindow.new()
	research_win.main = main
	research_win.visible = false
	_center(research_win)
	erf_win = preload("res://scripts/erfolge_window.gd").new()
	erf_win.main = main
	erf_win.visible = false
	_center(erf_win)
	heimat_win = preload("res://scripts/heimat/heimat_win.gd").new()
	heimat_win.main = main
	heimat_win.visible = false
	_center(heimat_win)
	log_win = preload("res://scripts/logbuch_window.gd").new()
	log_win.main = main
	log_win.ui = self
	log_win.visible = false
	_center(log_win)
	buch_win = preload("res://scripts/rezeptbuch.gd").new()
	buch_win.main = main
	buch_win.ui = self
	buch_win.visible = false
	_center(buch_win)
	root.add_child(einstieg_karte.rahmen)
	fern_win = preload("res://scripts/fern_window.gd").new()
	fern_win.main = main
	fern_win.ui = self
	fern_win.visible = false
	_center(fern_win)
	map_win = MapWindow.new()
	map_win.main = main
	map_win.ui = self
	map_win.visible = false
	root.add_child(map_win)
	settings_panel = SettingsPanel.new()
	settings_panel.visible = false
	_center(settings_panel)
	settings_panel.closed.connect(func():
		if main.paused:
			menu_panel.visible = true)
	_build_tooltip()
	# Abbau-Anzeige: Symbol + Name + Menge, darunter ein schmaler Balken
	mine_box = Control.new()
	mine_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mine_box.visible = false
	root.add_child(mine_box)
	var plate := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.06, 0.08, 0.72)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 5
	sb.content_margin_right = 7
	sb.content_margin_top = 1
	sb.content_margin_bottom = 1
	plate.add_theme_stylebox_override("panel", sb)
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mine_box.add_child(plate)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 4)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_child(hb)
	mine_icon = TextureRect.new()
	mine_icon.custom_minimum_size = Vector2(18, 18)
	mine_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mine_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mine_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(mine_icon)
	mine_label = Label.new()
	mine_label.add_theme_font_size_override("font_size", 13)
	mine_label.add_theme_color_override("font_outline_color", Color.BLACK)
	mine_label.add_theme_constant_override("outline_size", 3)
	mine_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(mine_label)
	mine_plate = plate
	# schmaler Fortschrittsbalken (zwei Farbflächen)
	mine_bar = ColorRect.new()
	mine_bar.color = Color(0.02, 0.02, 0.03, 0.8)
	mine_bar.size = Vector2(64, 5)
	mine_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mine_box.add_child(mine_bar)
	mine_fill = ColorRect.new()
	mine_fill.color = Color(1.0, 0.68, 0.2)
	mine_fill.position = Vector2(1, 1)
	mine_fill.size = Vector2(0, 3)
	mine_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mine_bar.add_child(mine_fill)


func set_mine_bar(on: bool, pos: Vector2, v: float, text := "", icon_item := "") -> void:
	mine_box.visible = on
	if not on:
		return
	mine_fill.size = Vector2(62.0 * clampf(v, 0.0, 1.0), 3)
	if mine_label.text != text:
		mine_label.text = text
	mine_icon.visible = icon_item != ""
	if icon_item != "":
		mine_icon.texture = Gfx.icon(icon_item)
	var c := pos / Settings.ui_factor()
	mine_bar.position = Vector2(-32, 0)
	mine_plate.reset_size()
	mine_plate.position = Vector2(-mine_plate.size.x * 0.5, -mine_plate.size.y - 3)
	mine_box.position = c


var console = null


func blocks_input() -> bool:
	if console != null and console.is_open():
		return true
	return (main.foto != null and main.foto.an) or map_win.visible or story_panel.visible or victory_panel.visible or settings_panel.visible or save_win.visible or chat_open() or task_input_active() or plan_win.schreibt() or buch_win.schreibt() or craft_such.has_focus() or bau_win.schreibt() or tier_win.schreibt() or (_schild != null and _schild.visible)


var crosshair: Control = null


func set_crosshair(on: bool) -> void:
	if crosshair == null:
		if not on:
			return
		crosshair = Control.new()
		crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
		crosshair.set_anchors_preset(Control.PRESET_FULL_RECT)
		crosshair.draw.connect(func():
			var c: Vector2 = crosshair.size * 0.5
			var col := Color(1, 1, 1, 0.85)
			var sh := Color(0, 0, 0, 0.5)
			for o in [Vector2(1, 1)]:
				crosshair.draw_line(c + o + Vector2(-9, 0), c + o + Vector2(-3, 0), sh, 2.0)
				crosshair.draw_line(c + o + Vector2(3, 0), c + o + Vector2(9, 0), sh, 2.0)
				crosshair.draw_line(c + o + Vector2(0, -9), c + o + Vector2(0, -3), sh, 2.0)
				crosshair.draw_line(c + o + Vector2(0, 3), c + o + Vector2(0, 9), sh, 2.0)
			crosshair.draw_line(c + Vector2(-9, 0), c + Vector2(-3, 0), col, 2.0)
			crosshair.draw_line(c + Vector2(3, 0), c + Vector2(9, 0), col, 2.0)
			crosshair.draw_line(c + Vector2(0, -9), c + Vector2(0, -3), col, 2.0)
			crosshair.draw_line(c + Vector2(0, 3), c + Vector2(0, 9), col, 2.0)
			crosshair.draw_circle(c, 1.5, col))
		root.add_child(crosshair)
		root.move_child(crosshair, 0)
	crosshair.visible = on
	crosshair.queue_redraw()


## Braucht der Spieler gerade den Mauszeiger (Fenster, Menü, Eingabe)?
func pointer_needed() -> bool:
	if blocks_input():
		return true
	if fern_win.visible or heimat_win.visible or plan_win.visible or buch_win.visible or erf_win.visible or inv_window.visible or bwin.visible or help_panel.visible or research_win.visible or stats_win.visible or problem_win.visible or bau_win.visible or tier_win.fenster.visible:
		return true
	if menu_panel.visible or victory_panel.visible:
		return true
	if task_win != null and task_win.visible:
		return true
	if log_win.visible:
		return true
	return false


func reach_hint() -> void:
	if reach_cool <= 0.0:
		reach_cool = 1.5
		toast("Außer Reichweite – lauf näher heran", Color(1, 0.7, 0.4))


# ======================================================================
# Bausteine
# ======================================================================
func slot(item: String, count: int, sz := 46, show_count := true) -> Button:
	var b := Button.new()
	b.theme_type_variation = "Slot"
	b.custom_minimum_size = Vector2(sz, sz)
	b.focus_mode = Control.FOCUS_NONE
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if item != "":
		b.icon = Gfx.icon(Data.recipes.get(item, {}).get("icon", item))
		b.tooltip_text = Data.item_name(item)
		if Data.MODULE.has(item):
			b.tooltip_text += "\n%s\nFür Produktionsgebäude: im Fenster des Gebäudes einsetzen" % Data.modul_text(Data.MODULE[item])
	if show_count and count > 0:
		var l := Label.new()
		l.text = _fmt(count)
		l.add_theme_font_size_override("font_size", 13)
		l.add_theme_color_override("font_color", Color.WHITE)
		l.add_theme_color_override("font_outline_color", Color.BLACK)
		l.add_theme_constant_override("outline_size", 5)
		l.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		l.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		l.grow_vertical = Control.GROW_DIRECTION_BEGIN
		l.offset_right = -3
		l.offset_bottom = 1
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.name = "Count"
		b.add_child(l)
	return b


func _fmt(n: int) -> String:
	if n >= 10000:
		return "%dk" % (n / 1000)
	if n >= 1000:
		return "%.1fk" % (n / 1000.0)
	return str(n)


func _window(title: String, closable := true) -> Array:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	p.add_child(v)
	var head := HBoxContainer.new()
	var t := Label.new()
	t.theme_type_variation = "Title"
	t.text = title
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	if closable:
		var x := Button.new()
		x.text = "✕"
		x.focus_mode = Control.FOCUS_NONE
		x.custom_minimum_size = Vector2(30, 28)
		x.pressed.connect(func():
			p.visible = false
			if p == bwin:
				close_building())
		head.add_child(x)
	v.add_child(head)
	var sep := ColorRect.new()
	sep.color = Color(0.05, 0.05, 0.05)
	sep.custom_minimum_size = Vector2(0, 2)
	v.add_child(sep)
	return [p, v, t]


func _center(p: Control) -> void:
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cc.grow_horizontal = Control.GROW_DIRECTION_BOTH
	cc.grow_vertical = Control.GROW_DIRECTION_BOTH
	cc.add_child(p)
	root.add_child(cc)
	# Fenster, die bei großer Anzeige nicht ins Bild passen, werden entsprechend kleiner gezeigt
	var passt := func():
		if p.size.x > 1.0 and root.size.x > 100.0:
			var m := minf(1.0, minf((root.size.x - 16.0) / p.size.x, (root.size.y - 16.0) / p.size.y))
			cc.pivot_offset = cc.size * 0.5
			cc.scale = Vector2(m, m)
	p.resized.connect(passt)
	cc.resized.connect(passt)


# ======================================================================
# HUD
# ======================================================================
func _build_hud() -> void:
	var p := PanelContainer.new()
	p.position = Vector2(12, 12)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	p.add_child(v)
	var h := HBoxContainer.new()
	var t := Label.new()
	t.theme_type_variation = "Title"
	t.text = "⚡ Strom"
	t.add_theme_font_size_override("font_size", 15)
	h.add_child(t)
	power_label = Label.new()
	power_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	power_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	power_label.theme_type_variation = "Small"
	h.add_child(power_label)
	v.add_child(h)
	power_bar = ProgressBar.new()
	power_bar.custom_minimum_size = Vector2(240, 10)
	power_bar.show_percentage = false
	power_bar.max_value = 1.0
	v.add_child(power_bar)
	var h2 := HBoxContainer.new()
	time_label = Label.new()
	time_label.theme_type_variation = "Small"
	time_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h2.add_child(time_label)
	fps_label = Label.new()
	fps_label.theme_type_variation = "Small"
	h2.add_child(fps_label)
	v.add_child(h2)
	problem_btn = Button.new()
	problem_btn.focus_mode = Control.FOCUS_NONE
	problem_btn.visible = false
	problem_btn.add_theme_font_size_override("font_size", 14)
	problem_btn.tooltip_text = "Zeigt, welche Maschinen stehen und was ihnen fehlt"
	problem_btn.pressed.connect(toggle_problems)
	v.add_child(problem_btn)
	root.add_child(p)
	strom_tafel = p

	# Toast
	msg_label = Label.new()
	msg_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	msg_label.anchor_left = 0.0
	msg_label.anchor_right = 1.0
	msg_label.offset_top = -132
	msg_label.offset_bottom = -104
	msg_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	msg_label.add_theme_font_size_override("font_size", 18)
	msg_label.add_theme_color_override("font_outline_color", Color.BLACK)
	msg_label.add_theme_constant_override("outline_size", 7)
	msg_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(msg_label)


func _build_minimap() -> void:
	minimap_panel = PanelContainer.new()
	minimap_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	minimap_panel.anchor_left = 1.0
	minimap_panel.anchor_right = 1.0
	minimap_panel.anchor_top = 1.0
	minimap_panel.anchor_bottom = 1.0
	minimap_panel.offset_left = -248
	minimap_panel.offset_right = -12
	var v := VBoxContainer.new()
	minimap_panel.add_child(v)
	minimap_rect = TextureRect.new()
	minimap_rect.custom_minimum_size = Vector2(212, 212)
	minimap_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	minimap_rect.stretch_mode = TextureRect.STRETCH_SCALE
	minimap_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	minimap_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(minimap_rect)
	minimap_overlay = Control.new()
	minimap_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	minimap_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	minimap_overlay.draw.connect(_draw_minimap_overlay)
	minimap_rect.add_child(minimap_overlay)
	# Kompass / Kartendrehung
	var rot := HBoxContainer.new()
	rot.alignment = BoxContainer.ALIGNMENT_CENTER
	rot.add_theme_constant_override("separation", 6)
	v.add_child(rot)
	var bl := Button.new()
	bl.text = "◀"
	bl.tooltip_text = "Karte drehen [Q]"
	bl.focus_mode = Control.FOCUS_NONE
	bl.custom_minimum_size = Vector2(34, 24)
	bl.pressed.connect(func(): main.view.rotate_view(-1))
	rot.add_child(bl)
	compass_label = Label.new()
	compass_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	compass_label.custom_minimum_size = Vector2(120, 0)
	compass_label.add_theme_font_size_override("font_size", 13)
	rot.add_child(compass_label)
	var br := Button.new()
	br.text = "▶"
	br.tooltip_text = "Karte drehen [E]"
	br.focus_mode = Control.FOCUS_NONE
	br.custom_minimum_size = Vector2(34, 24)
	br.pressed.connect(func(): main.view.rotate_view(1))
	rot.add_child(br)
	root.add_child(minimap_panel)
	minimap_panel.modulate.a = Settings.mini_sicht


## Ziel, Schiff und Forschung: flache Tafel links neben der Schnellleiste (bei wenig Platz darüber)
func _build_ziel() -> void:
	ziel_panel = PanelContainer.new()
	ziel_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	ziel_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	ziel_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	ziel_panel.add_child(v)
	var kopf := HBoxContainer.new()
	v.add_child(kopf)
	goal_title = Label.new()
	goal_title.theme_type_variation = "Title"
	goal_title.add_theme_font_size_override("font_size", 13)
	goal_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kopf.add_child(goal_title)
	goal_zahl = Label.new()
	goal_zahl.add_theme_font_size_override("font_size", 13)
	kopf.add_child(goal_zahl)
	goal_label = Label.new()
	goal_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	goal_label.add_theme_font_size_override("font_size", 14)
	goal_label.add_theme_constant_override("line_spacing", -2)
	v.add_child(goal_label)
	goal_bar = _duenn(null)
	v.add_child(goal_bar)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	v.add_child(h)
	var l := VBoxContainer.new()
	var r := VBoxContainer.new()
	for q in [l, r]:
		q.add_theme_constant_override("separation", 2)
		q.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(q)
	ship_label = Label.new()
	res_label = Label.new()
	for q in [[ship_label, l], [res_label, r]]:
		q[0].add_theme_font_size_override("font_size", 12)
		q[0].clip_text = true
		q[0].text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		q[0].mouse_filter = Control.MOUSE_FILTER_PASS
		q[1].add_child(q[0])
	ship_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.6))
	ship_bar = _duenn(Color(0.35, 0.7, 1.0))
	l.add_child(ship_bar)
	res_bar = _duenn(Color(0.45, 0.85, 1.0))
	r.add_child(res_bar)
	root.add_child(ziel_panel)


func _duenn(col) -> ProgressBar:
	var b := ProgressBar.new()
	b.custom_minimum_size = Vector2(0, 5)
	b.show_percentage = false
	b.max_value = 1.0
	b.add_theme_font_size_override("font_size", 1)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if col != null:
		b.add_theme_stylebox_override("fill", UITheme.box(col, Color(0, 0, 0, 0), 0, 2, 0.0))
	return b


## Ziele links und Minikarte rechts neben der Schnellleiste (bei wenig Platz darüber), Chat über den Zielen
func _tafeln(dt: float) -> void:
	var drauf: bool = Input.mouse_mode == Input.MOUSE_MODE_VISIBLE and minimap_panel.get_global_rect().has_point(root.get_global_mouse_position())
	minimap_panel.modulate.a = move_toward(minimap_panel.modulate.a, 1.0 if drauf else Settings.mini_sicht, dt * 5.0)
	_tafel_n += 1
	if _tafel_n % 8 != 0 and not bwin.visible:
		return                              # die Plätze ändern sich selten
	var frei: float = hotbar_panel.global_position.x - 22.0
	var daneben := frei >= 250.0
	var br := clampf(frei, 250.0, 400.0) if daneben else 340.0
	ziel_panel.custom_minimum_size.x = br
	ziel_panel.offset_left = 12.0
	ziel_panel.offset_right = 12.0 + br
	ziel_panel.offset_bottom = -10.0 if daneben else -94.0
	ziel_panel.offset_top = ziel_panel.offset_bottom - ziel_panel.get_combined_minimum_size().y
	chat_input.offset_bottom = ziel_panel.offset_top - 6.0
	chat_input.offset_top = chat_input.offset_bottom - 32.0
	chat_box.offset_bottom = chat_input.offset_top - 6.0
	chat_box.offset_top = chat_box.offset_bottom - 220.0
	minimap_panel.offset_bottom = -10.0 if frei >= 244.0 else -94.0
	minimap_panel.offset_top = minimap_panel.offset_bottom - minimap_panel.get_combined_minimum_size().y
	# Maschinenfenster oben rechts; reicht es bis zur Minikarte hinunter, rückt es daneben
	if bwin.visible:
		if _bw_wer != open_b:
			_bw_wer = open_b
			_bw_neu = 6
		if _bw_neu > 0:                    # die ersten Bilder steht noch der Inhalt des vorigen Gebäudes darin
			_bw_neu -= 1
			_bw_eng = false
		if minimap_panel.visible and bwin.offset_top + bwin.size.y > root.size.y + minimap_panel.offset_top - 6.0:
			_bw_eng = true
		bwin.offset_right = -262.0 if _bw_eng else -12.0
		bwin.offset_left = bwin.offset_right - BW_BREIT
		# die Rezeptliste gibt nach, damit das Fenster auch bei großer Oberfläche ganz zu sehen ist
		var rest: float = root.size.y - 24.0 - (bwin.get_combined_minimum_size().y - bw_rollen.custom_minimum_size.y)
		bw_rollen.custom_minimum_size.y = clampf(rest, 90.0, 226.0)
		bwin.custom_minimum_size.x = BW_BREIT
		bwin.size = Vector2(BW_BREIT, 0.0)
		var eng := minf(1.0, (root.size.y - 24.0) / maxf(bwin.size.y, 1.0))
		bwin.pivot_offset = Vector2(bwin.size.x, 0.0)
		bwin.scale = Vector2(eng, eng)


func on_new_world() -> void:
	main.diag.clear()
	main.spot = {}
	einstieg.on_new_world()
	aura.on_new_world.call_deferred()
	var w = main.world
	mini_scale = 1
	mini_rect = Rect2i(Vector2i(w.center()) - Vector2i(256, 256), Vector2i(512, 512))
	minimap_tex = null
	minimap_img = null
	minimap_base = Image.create_empty(512, 512, false, Image.FORMAT_RGB8)
	minimap_base.fill(MINI_FOG)
	for s in range(1, w.slot_c.size()):
		if w.cstate[s] == 2:
			_mini_chunk(w.slot_c[s])
	if not w.chunk_revealed.is_connected(_on_chunk_revealed):
		w.chunk_revealed.connect(_on_chunk_revealed)
		w.map_seen.connect(_on_map_seen)
	minimap_img = minimap_base.duplicate()
	minimap_tex = ImageTexture.create_from_image(minimap_img)
	near_rect = Rect2i()
	near_base = Image.create_empty(NEAR / NS, NEAR / NS, false, Image.FORMAT_RGB8)
	near_img = near_base.duplicate()
	near_tex = ImageTexture.create_from_image(near_img)
	_near_todo = []
	minimap_atlas = AtlasTexture.new()
	minimap_atlas.atlas = near_tex
	minimap_rect.texture = minimap_atlas
	minimap_region = Rect2()
	_calc_minimap_region()
	minimap_timer = 0.0
	inv_sig = ""
	queue_sig = ""
	map_win.on_new_world()


const Aura := preload("res://scripts/aura.gd")
const MapWindow := preload("res://scripts/map_window.gd")
const MarkerHud := preload("res://scripts/marker_hud.gd")
const ProblemHud := preload("res://scripts/problem_hud.gd")
const ProblemWindow := preload("res://scripts/problem_window.gd")
const Diagnose := preload("res://scripts/diagnose.gd")
var problem_win: PanelContainer
var bau_win: PanelContainer        # Baumenü für Hallen [Y]
var bau_leiste: PanelContainer
var _schild: PanelContainer
var _schild_edit: LineEdit
var _schild_u := 0


func toggle_bau() -> void:
	if bau_win.visible:
		bau_win.visible = false
		Sfx.play("ui_close")
		return
	close_windows()
	bau_win.oeffnen()
	Sfx.play("ui_open")


## Beschriftung eines Schilds ändern
func schild_text(p: Dictionary) -> void:
	if _schild == null:
		var w := _window("Schild beschriften")
		_schild = w[0]
		_schild_edit = LineEdit.new()
		_schild_edit.max_length = 60
		_schild_edit.custom_minimum_size = Vector2(420, 36)
		_schild_edit.text_submitted.connect(func(_t): _schild_fertig())
		w[1].add_child(_schild_edit)
		var b := Button.new()
		b.text = "Übernehmen"
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(0, 38)
		b.pressed.connect(_schild_fertig)
		w[1].add_child(b)
		_center(_schild)
	_schild_u = int(p["u"])
	_schild.visible = true
	_schild_edit.text = str(p.get("t", ""))
	_schild_edit.grab_focus()
	_schild_edit.select_all()


func _schild_fertig() -> void:
	_schild.visible = false
	_schild_edit.release_focus()
	Net.request("bau_stil", [_schild_u, "", -1, _schild_edit.text.strip_edges()])
	Sfx.play("place", 0.6)


var problem_btn: Button
var _prob_t := 0.0


func toggle_problems() -> void:
	problem_win.visible = not problem_win.visible
	Sfx.play("ui_open" if problem_win.visible else "ui_close")
	if problem_win.visible:
		problem_win._sig = ""
		problem_win.refresh()


## Knopf unter der Stromanzeige: Zahl der Störungen, gefärbt nach der dringendsten
func _refresh_problems() -> void:
	var g: Array = main.diag.groups()
	var n := 0
	for e in g:
		n += e["list"].size()
	problem_btn.visible = n > 0
	if n == 0:
		return
	problem_btn.text = "⚠  %d Störung%s   [O]" % [n, "" if n == 1 else "en"]
	problem_btn.add_theme_color_override("font_color", Diagnose.color(g[0]["kind"]).lightened(0.2))
const Markers := preload("res://scripts/markers.gd")
var map_win                # große Karte [M]
var aura: Control
var mini_scale := 1        # Kacheln je Bildpunkt des Kartenbilds
var mini_rect := Rect2i()  # Bereich, den das Kartenbild gerade abdeckt (Kacheln)
const MINI_FOG := Color(0.04, 0.05, 0.07)


func _on_chunk_revealed(c: Vector2i) -> void:
	if minimap_base != null:
		_mini_chunk(c)


func _on_map_seen(r: Rect2i) -> void:
	if minimap_base == null:
		return
	_mini_need(r)
	for y in range(r.position.y - posmod(r.position.y, mini_scale), r.end.y, mini_scale):
		for x in range(r.position.x - posmod(r.position.x, mini_scale), r.end.x, mini_scale):
			_mini_set(Vector2i(x, y), _mini_color(Vector2i(x, y)))
	for y in range(r.position.y >> 4, ((r.end.y - 1) >> 4) + 1):
		for x in range(r.position.x >> 4, ((r.end.x - 1) >> 4) + 1):
			_near_chunk(Vector2i(x, y))


func _mini_chunk(c: Vector2i) -> void:
	var r := Rect2i(c * 16, Vector2i(16, 16))
	_near_chunk(c)
	_mini_need(r)
	if mini_scale > 16:
		_mini_set(r.position, _mini_color(r.position + Vector2i(8, 8)))
		return
	var h := mini_scale / 2
	for y in range(r.position.y, r.end.y, mini_scale):
		for x in range(r.position.x, r.end.x, mini_scale):
			_mini_set(Vector2i(x, y), _mini_color(Vector2i(x + h, y + h)))


## Das Kartenbild wächst mit der erkundeten Fläche. Wird es zu groß, halbiert sich die Auflösung.
const MINI_MAX := 1536

func _mini_need(r: Rect2i) -> void:
	if mini_rect.encloses(r):
		return
	var n := mini_rect.merge(r.grow(192))
	var sc := mini_scale
	while maxi(n.size.x, n.size.y) / sc > MINI_MAX:
		sc *= 2
	# auf ein Raster legen, das auch nach mehrfachem Halbieren noch passt
	var g := maxi(256, sc * 16)
	var a := Vector2i((Vector2(n.position) / g).floor()) * g
	var b := Vector2i((Vector2(n.end) / g).ceil()) * g
	if sc != mini_scale:
		# altes Bild an das gröbere Raster angleichen
		var a0 := Vector2i((Vector2(mini_rect.position) / sc).floor()) * sc
		var b0 := Vector2i((Vector2(mini_rect.end) / sc).ceil()) * sc
		var q := Image.create_empty((b0.x - a0.x) / mini_scale, (b0.y - a0.y) / mini_scale, false, Image.FORMAT_RGB8)
		q.fill(MINI_FOG)
		q.blit_rect(minimap_base, Rect2i(Vector2i.ZERO, minimap_base.get_size()), (mini_rect.position - a0) / mini_scale)
		q.resize((b0.x - a0.x) / sc, (b0.y - a0.y) / sc, Image.INTERPOLATE_BILINEAR)
		minimap_base = q
		mini_rect = Rect2i(a0, b0 - a0)
		mini_scale = sc
	var big := Image.create_empty((b.x - a.x) / sc, (b.y - a.y) / sc, false, Image.FORMAT_RGB8)
	big.fill(MINI_FOG)
	big.blit_rect(minimap_base, Rect2i(Vector2i.ZERO, minimap_base.get_size()), (mini_rect.position - a) / sc)
	minimap_base = big
	mini_rect = Rect2i(a, b - a)
	if minimap_tex != null and minimap_img != null:
		# sofort hochladen, sonst passen Bild und Lage bis zur nächsten Auffrischung nicht zusammen
		minimap_img.copy_from(minimap_base)
		minimap_tex.set_image(minimap_img)
		minimap_timer = 0.0


# ---------------- Bild für die Minikarte ----------------
# Eigenes, feines Bild der Umgebung, das mit der Figur wandert: Die Minikarte bleibt scharf, egal wie groß die Welt ist.
const NEAR := 1024         # Kantenlänge in Kacheln
const NS := 2              # Kacheln je Bildpunkt
var near_rect := Rect2i()
var near_base: Image
var near_img: Image
var near_tex: ImageTexture
var _near_todo: Array = []


func _near_move(r: Rect2) -> void:
	if near_rect.has_area() and near_rect.encloses(Rect2i(r.grow(2.0))):
		return
	var alt := near_rect
	near_rect = Rect2i(Vector2i((r.get_center() / 64.0).round()) * 64 - Vector2i(NEAR, NEAR) / 2, Vector2i(NEAR, NEAR))
	var neu := Image.create_empty(NEAR / NS, NEAR / NS, false, Image.FORMAT_RGB8)
	neu.fill(MINI_FOG)
	if alt.has_area():
		neu.blit_rect(near_base, Rect2i(Vector2i.ZERO, near_base.get_size()), (alt.position - near_rect.position) / NS)
	near_base = neu
	near_img.copy_from(neu)
	near_tex.update(near_img)
	minimap_timer = 0.0
	var w = main.world
	_near_todo = _near_todo.filter(func(c): return near_rect.has_point(c * 16))
	var a := near_rect.position / 16
	for y in NEAR / 16:
		for x in NEAR / 16:
			var c := a + Vector2i(x, y)
			if w.chunk_charted(c) and not (alt.has_area() and alt.has_point(c * 16)):
				_near_todo.append(c)
	var mid := r.get_center() / 16.0
	_near_todo.sort_custom(func(u, v): return Vector2(u).distance_squared_to(mid) > Vector2(v).distance_squared_to(mid))
	if not (alt.has_area() and alt.intersects(near_rect)):
		_near_fill(60.0)            # neue Welt oder Teleport: den Umkreis gleich zeigen


func _near_chunk(c: Vector2i) -> void:
	var o := c * 16
	if not near_rect.has_point(o):
		return
	for y in range(0, 16, NS):
		for x in range(0, 16, NS):
			var t := o + Vector2i(x, y)
			near_base.set_pixelv((t - near_rect.position) / NS, _mini_color(t))


func _near_fill(budget_ms: float) -> void:
	if _near_todo.is_empty():
		return
	var t0 := Time.get_ticks_usec()
	while not _near_todo.is_empty() and (Time.get_ticks_usec() - t0) * 0.001 < budget_ms:
		_near_chunk(_near_todo.pop_back())
	minimap_timer = minf(minimap_timer, 0.12)


## Kachel -> Bildpunkt des Kartenbilds
func mini_px(t: Vector2) -> Vector2:
	return (t - Vector2(mini_rect.position)) / mini_scale


func _mini_set(t: Vector2i, col: Color) -> void:
	minimap_base.set_pixelv((t - mini_rect.position) / mini_scale, col)


## alles Erkundete samt Startgebiet, in Kacheln
func explored_rect() -> Rect2:
	var w = main.world
	var b: Rect2i = w.charted_bounds()
	var r := Rect2(Vector2(b.position * w.CHUNK), Vector2(b.size * w.CHUNK))
	var h: Vector2 = Vector2(w.START_SIZE, w.START_SIZE) * w.CHUNK
	return r.merge(Rect2(w.center() - h * 0.5, h))


## Sichtbereich der Minikarte: Startgebiet bzw. alles Erkundete (quadratisch); ist das zu groß, der Umkreis der Figur
const MINI_VIEW := 720.0

func _calc_minimap_region() -> void:
	var r := explored_rect().grow(8)
	var side := maxf(r.size.x, r.size.y)
	var c := r.get_center()
	if side > MINI_VIEW:
		side = MINI_VIEW
		c = (main.player_pos / T).round()
	r = Rect2(c - Vector2(side, side) * 0.5, Vector2(side, side))
	if r != minimap_region:
		_near_move(r)
		minimap_region = r
		minimap_atlas.region = Rect2((r.position - Vector2(near_rect.position)) / NS, r.size / NS)


func _mini_color(t: Vector2i) -> Color:
	var w = main.world
	if not w.is_charted(t):
		return MINI_FOG
	if not w.bau.list.is_empty() and w.bau.belegt(t):
		return Color(0.50, 0.51, 0.52) if (t.x + t.y) % 2 == 0 else Color(0.47, 0.48, 0.49)
	if w.is_water(t):
		if w.gen >= 3:
			var wb: int = w.biome_at(t)
			if wb == 3:
				return Color(0.95, 0.36, 0.06)      # Lava
			if wb == 2:
				return Color(0.42, 0.62, 0.74)
		return Color(0.12, 0.25, 0.33)
	if w.is_rock(t) or (w.is_cave(t) and not w.is_surveyed(t)):
		var lit := 0.30 + 0.10 * (float(w._hash(floori(t.x / 3.0), floori(t.y / 3.0), 9) % 100) / 100.0)
		return Color(lit, lit * 0.95, lit * 0.90)
	var rt: int = w.resource_type(t)
	if rt == 0 and w.is_cave(t):
		return Color(0.10, 0.09, 0.09)
	if rt != 0:
		if rt == Data.RES_OIL:
			return Color(0.55, 0.2, 0.6)
		return Data.RES_COLOR[rt].darkened(0.1) if rt != 3 else Color(0.1, 0.1, 0.1)
	var dv: int = w.deco_at(t)
	if Data.deco_fest(dv):
		if w.gen >= 3 and w.biome_at(t) > 0 and Data.deco_is_tree(dv):
			return [Color.BLACK, Color(0.60, 0.20, 0.12), Color(0.52, 0.64, 0.74), Color(0.07, 0.06, 0.06), Color(0.10, 0.62, 0.55)][w.biome_at(t)]
		return Color(0.13, 0.22, 0.08) if Data.deco_is_tree(dv) else Color(0.45, 0.43, 0.4)
	var g: Vector4 = w.ground_at(t.x, t.y)
	var col := Color(0.25, 0.33, 0.14)
	col = col.lerp(Color(0.38, 0.37, 0.17), g.x * 0.8)
	col = col.lerp(Color(0.33, 0.27, 0.18), g.y * 0.8)
	col = col.lerp(Color(0.6, 0.54, 0.38), g.z * 0.9)
	col = col.lerp(Color(0.4, 0.38, 0.35), g.w * 0.8)
	if w.gen >= 3:
		var bk: int = w.biome_at(t)
		if bk > 0:
			col = col.lerp([Color.BLACK, Color(0.52, 0.27, 0.13), Color(0.72, 0.80, 0.88), Color(0.13, 0.11, 0.11), Color(0.15, 0.24, 0.33)][bk], 0.85)
		# Höhenstufen heller, Klippen als dunkle Linie
		col = col.lightened(clampf(w.height_at(Vector2(t) + Vector2(0.5, 0.5)) * 0.045, 0.0, 0.25))
		if w.slope_at(t) == 2:
			col = col.darkened(0.42)
	return col


func _update_minimap() -> void:
	var w = main.world
	_calc_minimap_region()
	near_img.copy_from(near_base)
	var nah := Rect2i(Vector2i.ZERO, near_img.get_size())
	var gross: bool = map_win.visible
	var full := Rect2i(Vector2i.ZERO, minimap_base.get_size())
	if gross:
		minimap_img.copy_from(minimap_base)
	for b in w.buildings:
		var col := Color(0.85, 0.7, 0.2) if Data.is_belt(b.type) else Color(0.75, 0.8, 0.85)
		var dabei := near_rect.has_point(b.kachel())
		if not dabei and not gross:
			continue
		for tt: Vector2i in b.tiles():
			var t: Vector2i = w.unten(tt)
			var q: Vector2i = (t - near_rect.position) / NS
			if dabei and nah.has_point(q):
				near_img.set_pixelv(q, col)
			if gross:
				q = (t - mini_rect.position) / mini_scale
				if full.has_point(q):
					minimap_img.set_pixelv(q, col)
	if gross:
		if Vector2i(minimap_tex.get_size()) == minimap_img.get_size():
			minimap_tex.update(minimap_img)
		else:
			minimap_tex.set_image(minimap_img)
	# Hallenwände, danach hochladen
	for e: Vector3i in w.bau.edges:
		var t := Vector2i(e.x, e.y)
		if near_rect.has_point(t):
			near_img.set_pixelv((t - near_rect.position) / NS, Color(0.80, 0.82, 0.85))
	near_tex.update(near_img)
	minimap_overlay.queue_redraw()


## Kachel hat sich geändert (Abbau / Baum gefällt)
func refresh_minimap_tile(t: Vector2i) -> void:
	if minimap_base and mini_rect.has_point(t):
		_mini_set(t, _mini_color(t))
		_near_chunk(Vector2i(t.x >> 4, t.y >> 4))


func _mini_pos(px: Vector2) -> Vector2:
	return (px / T - minimap_region.position) * (minimap_rect.size / minimap_region.size)


func _draw_minimap_overlay() -> void:
	if main == null or minimap_region.size.x <= 0.0:
		return
	var w = main.world
	var vr: Rect2 = w.view_rect.abs()
	if vr.size.x > 240.0 and vr.size.y > 240.0:
		vr = vr.grow(-96)
	var a := _mini_pos(vr.position)
	var b := _mini_pos(vr.end)
	var r := Rect2(a, b - a).abs().intersection(Rect2(Vector2.ZERO, minimap_rect.size))
	if r.size.x > 0.0 and r.size.y > 0.0:
		minimap_overlay.draw_rect(r, Color(1, 1, 1, 0.7), false, 1.0)
	if main.ship != null:
		var sp: Vector2 = _mini_pos(main.ship.center_px()).clamp(Vector2(5, 5), minimap_rect.size - Vector2(5, 5))
		minimap_overlay.draw_circle(sp, 4.5, Color(0.2, 0.6, 1.0))
		minimap_overlay.draw_arc(sp, 4.5, 0, TAU, 16, Color.WHITE, 1.0)
	var pp: Vector2 = _mini_pos(main.player_pos)
	# Smog, Nester, Wracks, Kreaturen
	var hz = w.hz
	var cs: float = w.CHUNK * minimap_rect.size.x / minimap_region.size.x
	var mr := Rect2(Vector2.ZERO, minimap_rect.size)
	for hc: Vector2i in hz.hot:
		var pv: float = hz.pollution.get(hc, 0.0)
		var cpos := _mini_pos(Vector2(hc * w.CHUNK) * T)
		if not mr.encloses(Rect2(cpos, Vector2(cs, cs))):
			continue
		minimap_overlay.draw_rect(Rect2(cpos, Vector2(cs, cs)), Color(0.9, 0.2, 0.1, clampf(pv / 60.0, 0.05, 0.35)))
	for np in hz.nests:
		if w.is_charted(np) and mr.has_point(_mini_pos(Vector2(np * T))):
			minimap_overlay.draw_circle(_mini_pos(Vector2(np * T) + Vector2(48, 48)), 3.0, Color(0.9, 0.15, 0.15))
	for wp in hz.wrecks:
		if w.is_charted(wp) and mr.has_point(_mini_pos(Vector2(wp * T))):
			minimap_overlay.draw_rect(Rect2(_mini_pos(Vector2(wp * T)) - Vector2(2, 2), Vector2(5, 5)), Color(1.0, 0.85, 0.2))
	for g in aura.ziele():
		var gp := _mini_pos(g["pos"] * T).clamp(Vector2(6, 6), minimap_rect.size - Vector2(6, 6))
		minimap_overlay.draw_arc(gp, 5.0 + sin(Time.get_ticks_msec() * 0.006), 0, TAU, 18, Color(0.42, 0.93, 1.0), 1.8, true)
	for fz in w.fern.fz:
		var fp := _mini_pos(w.fern.ort(fz) * T)
		if mr.has_point(fp):
			minimap_overlay.draw_circle(fp, 2.4, {"zug": Color(0.45, 0.85, 1.0), "lkw": Color(1.0, 0.68, 0.2), "drohne": Color(0.5, 1.0, 0.75)}[fz["art"]])
	for cr in hz.creatures:
		if mr.has_point(_mini_pos(cr["pos"])):
			minimap_overlay.draw_circle(_mini_pos(cr["pos"]), 1.6, Color(1, 0.3, 0.3))
	for e in main.all_markers():
		var m: Dictionary = e[0]
		var mp := _mini_pos(Vector2(m["x"] + 0.5, m["y"] + 0.5) * T)
		if Rect2(Vector2.ZERO, minimap_rect.size).has_point(mp):
			minimap_overlay.draw_circle(mp, 5.0, Color(0.05, 0.05, 0.06), true, -1.0, true)
			minimap_overlay.draw_circle(mp, 3.8, Markers.color(m), true, -1.0, true)
	if Net.is_multi():
		for id in Net.players:
			if id != Net.my_id():
				minimap_overlay.draw_circle(_mini_pos(Net.players[id]["pos"]).clamp(Vector2(3, 3), minimap_rect.size - Vector2(3, 3)), 3.0, Net.players[id]["color"])
	minimap_overlay.draw_circle(pp, 3.5, Color(1, 0.6, 0.15))
	minimap_overlay.draw_arc(pp, 3.5, 0, TAU, 16, Color.BLACK, 1.0)


func toggle_map() -> void:
	if map_win.visible:
		map_win.close()
		return
	close_windows()
	map_win.open()
	_update_minimap()
	Sfx.play("ui_open", 0.7)


func toggle_minimap() -> void:
	minimap_panel.visible = not minimap_panel.visible


# ======================================================================
# Schnellleiste
# ======================================================================
var hp_bar: ProgressBar
var shield_bar: ProgressBar
var jet_bar: ProgressBar
var _jet_leer := false
var suit_slots: Array = []
var suit_info: Label


func _build_hp_bar() -> void:
	var wrap := CenterContainer.new()
	wrap.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	wrap.offset_top = -120
	wrap.offset_bottom = -92
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 3)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_child(vb)
	shield_bar = ProgressBar.new()
	shield_bar.custom_minimum_size = Vector2(300, 7)
	shield_bar.show_percentage = false
	shield_bar.max_value = 1.0
	shield_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shield_bar.add_theme_stylebox_override("fill", UITheme.box(Color(0.35, 0.65, 1.0), Color(0, 0, 0, 0), 0, 2, 0.0))
	shield_bar.add_theme_stylebox_override("background", UITheme.box(Color(0, 0, 0, 0.6), Color(0.3, 0.3, 0.3), 1, 2, 0.0))
	vb.add_child(shield_bar)
	hp_bar = ProgressBar.new()
	hp_bar.custom_minimum_size = Vector2(300, 12)
	hp_bar.show_percentage = false
	hp_bar.max_value = 1.0
	hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_bar.add_theme_stylebox_override("fill", UITheme.box(Color(0.9, 0.25, 0.2), Color(0, 0, 0, 0), 0, 2, 0.0))
	hp_bar.add_theme_stylebox_override("background", UITheme.box(Color(0, 0, 0, 0.6), Color(0.3, 0.3, 0.3), 1, 2, 0.0))
	vb.add_child(hp_bar)
	jet_bar = ProgressBar.new()
	jet_bar.custom_minimum_size = Vector2(300, 9)
	jet_bar.show_percentage = false
	jet_bar.max_value = 1.0
	jet_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	jet_bar.add_theme_stylebox_override("fill", UITheme.box(Color(1.0, 0.70, 0.24), Color(0, 0, 0, 0), 0, 2, 0.0))
	jet_bar.add_theme_stylebox_override("background", UITheme.box(Color(0, 0, 0, 0.6), Color(0.3, 0.3, 0.3), 1, 2, 0.0))
	jet_bar.visible = false
	vb.add_child(jet_bar)
	wrap.visible = false
	root.add_child(wrap)


## Tank des Jetpacks (jedes Bild): sichtbar, solange geflogen oder nachgefüllt wird
func jet_anzeige() -> void:
	var an: bool = not main.jet().is_empty() and (main.jet_tank < 0.995 or main.jet_an)
	if not an and not jet_bar.visible:
		return
	jet_bar.visible = an
	jet_bar.value = main.jet_tank
	hp_bar.get_parent().get_parent().visible = an or hp_bar.visible
	var leer: bool = main.jet_tank < 0.2
	if leer != _jet_leer:
		_jet_leer = leer
		jet_bar.add_theme_stylebox_override("fill", UITheme.box(Color(1.0, 0.34, 0.20) if leer else Color(1.0, 0.70, 0.24), Color(0, 0, 0, 0), 0, 2, 0.0))


## Fund aus einem Wrackteil: neuer Eintrag im Logbuch oder, wenn alle gefunden sind, nur eine Meldung
func show_wreck_log(n: int, inv: Dictionary, tech: String) -> void:
	if n <= log_win.Logbuch.EINTRAEGE.size():
		log_win.fund(n, inv, tech)
		Sfx.play("log", 0.8, 0.0)
		return
	var got := []
	for k in inv:
		got.append("%d × %s" % [int(inv[k]), Data.item_name(k)])
	toast("Im Wrackteil: " + ", ".join(got) + ("  ·  Bauplan: " + tech if tech != "" else ""), Color(0.75, 1.0, 0.8))
	Sfx.play("craft_done", 0.8)


func _build_hotbar() -> void:
	var wrap := CenterContainer.new()
	wrap.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	wrap.offset_top = -86
	wrap.offset_bottom = -10
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var p := PanelContainer.new()
	hotbar_panel = p
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	p.add_child(h)
	wrap.add_child(p)
	root.add_child(wrap)
	hotbar_slots = []
	for i in Data.HOTBAR_MAX:
		var holder := Control.new()
		holder.custom_minimum_size = Vector2(56, 56)
		var b := slot("", 0, 56, false)
		b.set_anchors_preset(Control.PRESET_FULL_RECT)
		b.toggle_mode = true
		var idx := i
		b.set_meta("pad_platz", idx)
		b.pressed.connect(func(): _hotbar_click(idx))
		b.gui_input.connect(func(ev):
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT:
				if idx < main.world.hotbar_size():
					main.world.hotbar[idx] = ""
					hotbar_sig = ""
					refresh(false))
		b.set_drag_forwarding(func(_pos): return _hotbar_drag(idx),
			func(_pos, data): return _can_drop_hotbar(idx, data),
			func(_pos, data): _drop_hotbar(idx, data))
		holder.add_child(b)
		var key := Label.new()
		key.text = str((i + 1) % 10) if i < 10 else ""
		key.add_theme_font_size_override("font_size", 11)
		key.add_theme_color_override("font_color", Color(1, 0.85, 0.6))
		key.add_theme_color_override("font_outline_color", Color.BLACK)
		key.add_theme_constant_override("outline_size", 4)
		key.position = Vector2(4, 1)
		key.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(key)
		var cnt := Label.new()
		cnt.add_theme_font_size_override("font_size", 13)
		cnt.add_theme_color_override("font_outline_color", Color.BLACK)
		cnt.add_theme_constant_override("outline_size", 5)
		cnt.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		cnt.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		cnt.grow_vertical = Control.GROW_DIRECTION_BEGIN
		cnt.offset_right = -4
		cnt.offset_bottom = 0
		cnt.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(cnt)
		var lk := _lock_icon(Vector2(36, 2))
		holder.add_child(lk)
		# Gesperrter Platz (noch nicht erforscht)
		var big_lock := _lock_icon(Vector2(16, 14))
		big_lock.custom_minimum_size = Vector2(24, 24)
		big_lock.size = Vector2(24, 24)
		holder.add_child(big_lock)
		h.add_child(holder)
		hotbar_slots.append({"holder": holder, "b": b, "cnt": cnt, "lk": lk, "key": key, "slot_lock": big_lock})


func _hotbar_click(i: int) -> void:
	var w = main.world
	if i >= w.hotbar_size():
		return
	var id: String = w.hotbar[i]
	if id != "":
		main.select_item(id)
	else:
		toast("Leerer Platz – " + ("im Inventar legt %s ein Gebäude hierher" % Eingabe.zeichen(JOY_BUTTON_Y) if Eingabe.pad else "ziehe ein Gebäude aus dem Inventar [Tab] hierher"), Color(0.8, 0.9, 1.0))


func _hotbar_drag(i: int) -> Variant:
	var w = main.world
	if i >= w.hotbar_size() or w.hotbar[i] == "":
		return null
	_drag_preview(w.hotbar[i], hotbar_slots[i]["b"])
	return {"hb_item": w.hotbar[i], "from": i}


## Ziehbare Gegenstände (Inventar / Handwerk): nur Gebäude
func item_drag(id: String, src: Control) -> Variant:
	if (not Data.is_building(id) and not Data.WEAPONS.has(id) and id != "copper_cable") or id in Data.UNANTASTBAR:
		return null
	_drag_preview(id, src)
	return {"hb_item": id, "from": -1}


func _drag_preview(id: String, src: Control) -> void:
	var tr := TextureRect.new()
	tr.texture = Gfx.icon(id)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.size = Vector2(48, 48)
	tr.position = Vector2(-24, -24)
	tr.modulate = Color(1, 1, 1, 0.85)
	var c := Control.new()
	c.add_child(tr)
	src.set_drag_preview(c)


func _can_drop_hotbar(i: int, data) -> bool:
	return data is Dictionary and data.has("hb_item") and i < main.world.hotbar_size()


func _drop_hotbar(i: int, data) -> void:
	var w = main.world
	var id: String = data["hb_item"]
	var from: int = data["from"]
	if from >= 0:
		var tmp: String = w.hotbar[i]
		w.hotbar[i] = id
		w.hotbar[from] = tmp
	else:
		w.hotbar_set(i, id)
	hotbar_sig = ""
	refresh(false)


## Controller: Gegenstand aus dem Inventar in die Schnellleiste legen (freier Platz, sonst der letzte)
func pad_in_leiste(id: String) -> void:
	var w = main.world
	var n: int = w.hotbar_size()
	var i: int = w.hotbar.slice(0, n).find(id)
	if i >= 0:
		toast("%s liegt schon auf Platz %d" % [Data.item_name(id), i + 1], Color(0.8, 0.9, 1.0))
		return
	i = w.hotbar.slice(0, n).find("")
	if i < 0:
		i = n - 1
	w.hotbar_set(i, id)
	hotbar_sig = ""
	refresh(false)
	Sfx.play("place", 0.5)
	toast("%s liegt jetzt auf Platz %d der Schnellleiste" % [Data.item_name(id), i + 1], Color(0.7, 1.0, 0.75))


## Controller: Platz i der Schnellleiste mit dem Nachbarn tauschen, liefert die neue Nummer
func pad_leiste_schieben(i: int, um: int) -> int:
	var w = main.world
	var n: int = w.hotbar_size()
	if i >= n:
		return i
	var j := posmod(i + um, n)
	var tmp: String = w.hotbar[i]
	w.hotbar[i] = w.hotbar[j]
	w.hotbar[j] = tmp
	hotbar_sig = ""
	refresh(false)
	Sfx.play("ui_click", 0.5)
	return j


func _refresh_hotbar() -> void:
	var w = main.world
	var n: int = w.hotbar_size()
	var sig := "%d|%s" % [n, ",".join(w.hotbar)]
	var rebuild := sig != hotbar_sig
	hotbar_sig = sig
	for i in hotbar_slots.size():
		var e: Dictionary = hotbar_slots[i]
		var b: Button = e["b"]
		var id: String = w.hotbar[i]
		var open := i < n
		e["holder"].visible = i <= n and i < Data.HOTBAR_MAX
		if rebuild:
			e["slot_lock"].visible = not open
			e["key"].visible = open
			b.disabled = not open
			if not open:
				b.icon = null
				b.tooltip_text = "Gesperrter Platz – wird durch weitere Forschung freigeschaltet"
			elif id == "":
				b.icon = null
				b.tooltip_text = "Leerer Platz\nZiehe ein Gebäude aus dem Inventar oder Handwerksmenü hierher"
			else:
				b.icon = Gfx.icon(id)
				b.tooltip_text = "%s%s\nZiehen: verschieben   Rechtsklick: entfernen" % [
					Data.item_name(id), ("  [%d]" % ((i + 1) % 10)) if i < 10 else ""]
		var c: int = w.inv_count(id) if id != "" and open else 0
		e["cnt"].text = _fmt(c) if c > 0 else ""
		e["lk"].visible = open and id != "" and c == 0 and not w.is_unlocked(id)
		b.set_pressed_no_signal(open and id != "" and (main.selected == id or main.weapon == id or (id == "copper_cable" and main.kabel.an())))
		if not open:
			b.modulate = Color(0.4, 0.4, 0.42, 0.7)
		elif id == "":
			b.modulate = Color(0.75, 0.75, 0.75, 0.6)
		else:
			b.modulate = Color.WHITE if c > 0 else Color(0.55, 0.55, 0.55)


# ======================================================================
# Inventar & Handwerk
# ======================================================================
const PLATZ := 42                 # Kantenlänge der Felder in Inventar und Handwerk
const SPALTEN := 10

func _build_inventory() -> void:
	var w := _window("Inventar & Handwerk")
	inv_window = w[0]
	inv_window.visible = false
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 12)
	w[1].add_child(body)
	var breit := SPALTEN * PLATZ + (SPALTEN - 1) * 2
	# Links: alles, was man bei sich hat, dazu der Raumanzug
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 6)
	var lp := PanelContainer.new()
	lp.theme_type_variation = "Inner"
	lp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var ls := ScrollContainer.new()
	ls.custom_minimum_size = Vector2(breit + 10, 0)
	ls.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	inv_grid = GridContainer.new()
	inv_grid.columns = SPALTEN
	inv_grid.add_theme_constant_override("h_separation", 2)
	inv_grid.add_theme_constant_override("v_separation", 2)
	ls.add_child(inv_grid)
	lp.add_child(ls)
	lv.add_child(lp)
	var sh := HBoxContainer.new()
	sh.add_theme_constant_override("separation", 2)
	var st := Label.new()
	st.text = "Raumanzug "
	st.theme_type_variation = "Title"
	st.add_theme_font_size_override("font_size", 15)
	sh.add_child(st)
	suit_slots = []
	for i in Data.SUIT_SLOTS:
		var b := slot("", 0, PLATZ, false)
		var idx := i
		b.pressed.connect(func(): main.unequip(idx); refresh(true))
		sh.add_child(b)
		suit_slots.append(b)
	suit_info = Label.new()
	suit_info.theme_type_variation = "Small"
	suit_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	suit_info.clip_text = true
	sh.add_child(suit_info)
	lv.add_child(sh)
	body.add_child(lv)
	# Rechts: Gruppen, darunter die Rezepte als Felder und unten das gewählte Rezept
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 6)
	rv.custom_minimum_size = Vector2(breit + 14, 0)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 2)
	rv.add_child(tabs)
	craft_tab_btns = []
	for i in Data.CRAFT_CATS.size():
		var tb := Button.new()
		tb.toggle_mode = true
		tb.icon = Gfx.icon(Data.CRAFT_CATS[i][3])
		tb.expand_icon = true
		tb.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tb.tooltip_text = Data.CRAFT_CATS[i][0]
		tb.custom_minimum_size = Vector2(0, 50)
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.set_meta("pad_reiter", "handwerk")
		tb.focus_mode = Control.FOCUS_NONE
		var ci := i
		tb.pressed.connect(func():
			craft_such.text = ""
			_show_craft_cat(ci))
		tabs.add_child(tb)
		craft_tab_btns.append(tb)
	var rk := HBoxContainer.new()
	rk.add_theme_constant_override("separation", 6)
	craft_titel = Label.new()
	craft_titel.theme_type_variation = "Title"
	craft_titel.add_theme_font_size_override("font_size", 15)
	craft_titel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rk.add_child(craft_titel)
	craft_such = LineEdit.new()
	craft_such.placeholder_text = "Suchen …"
	craft_such.clear_button_enabled = true
	craft_such.custom_minimum_size = Vector2(170, 30)
	craft_such.text_changed.connect(func(_x): _show_craft_cat(craft_cat))
	craft_such.text_submitted.connect(func(_x): craft_such.release_focus())
	rk.add_child(craft_such)
	var rb := Button.new()
	rb.text = "Rezeptbuch"
	rb.focus_mode = Control.FOCUS_NONE
	rb.tooltip_text = "Woraus entsteht was, wofür wird es gebraucht, wie viele Maschinen? [F3]"
	rb.pressed.connect(func(): toggle_buch(""))
	rk.add_child(rb)
	rv.add_child(rk)
	var rp := PanelContainer.new()
	rp.theme_type_variation = "Inner"
	rp.custom_minimum_size = Vector2(0, 6 * (PLATZ + 5) + 12)
	craft_list = VBoxContainer.new()
	craft_list.add_theme_constant_override("separation", 5)
	rp.add_child(craft_list)
	rv.add_child(rp)
	craft_info = PanelContainer.new()
	craft_info.theme_type_variation = "Inner"
	craft_info.custom_minimum_size = Vector2(0, 128)
	rv.add_child(craft_info)
	_show_craft_cat(0)
	queue_text = Label.new()
	queue_text.theme_type_variation = "Small"
	queue_text.add_theme_font_size_override("font_size", 13)
	rv.add_child(queue_text)
	queue_box = HBoxContainer.new()
	queue_box.custom_minimum_size = Vector2(0, 34)
	queue_box.add_theme_constant_override("separation", 2)
	rv.add_child(queue_box)
	queue_bar = ProgressBar.new()
	queue_bar.custom_minimum_size = Vector2(0, 8)
	queue_bar.show_percentage = false
	queue_bar.max_value = 1.0
	rv.add_child(queue_bar)
	body.add_child(rv)
	inv_window.position = Vector2(12, 110)
	root.add_child(inv_window)
	inv_window.minimum_size_changed.connect(func(): inv_window.reset_size.call_deferred())
	inv_window.resized.connect(_inventar_platz)
	inv_window.visibility_changed.connect(_inventar_platz)
	root.resized.connect(_inventar_platz)


## Das Fenster passt bei jeder Anzeigegröße ganz ins Bild und lässt die Schnellleiste frei
func _inventar_platz() -> void:
	var g := inv_window.size
	var frei := root.size - Vector2(24, 12 + 80)
	if g.x < 1.0 or frei.y < 100.0:
		return
	var m := minf(1.0, minf(frei.x / g.x, frei.y / g.y))
	inv_window.scale = Vector2(m, m)
	inv_window.position = Vector2(12, clampf(12.0 + frei.y - g.y * m, 12.0, 110.0))


var craft_titel: Label
var craft_info: PanelContainer        # Zutaten und Knöpfe des gezeigten Rezepts
var _rez_wahl := ""                   # zuletzt angeklickt, bleibt stehen
var _rez_maus := ""                   # unter dem Mauszeiger
var _rez_da := ""                     # gerade gezeigt


func _show_craft_cat(i: int) -> void:
	craft_cat = i
	for k in craft_tab_btns.size():
		craft_tab_btns[k].set_pressed_no_signal(k == i)
	for ch in craft_list.get_children():
		ch.queue_free()
	craft_rows = []
	_rez_maus = ""
	var such := craft_such.text.strip_edges().to_lower()
	var zeilen: Array = Data.CRAFT_CATS[i][2]
	craft_titel.text = Data.CRAFT_CATS[i][0]
	if such != "":
		# Suche über alle Gruppen
		var alle := []
		for c in Data.CRAFT_CATS:
			for rid in c[1]:
				if Data.recipes.has(rid) and such in Data.item_name(rid).to_lower() and not rid in alle and alle.size() < SPALTEN * 6:
					alle.append(rid)
		zeilen = []
		for k in range(0, alle.size(), SPALTEN):
			zeilen.append(alle.slice(k, k + SPALTEN))
		craft_titel.text = "%d gefunden" % alle.size()
		for tb in craft_tab_btns:
			tb.set_pressed_no_signal(false)
	for z in zeilen:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 2)
		craft_list.add_child(h)
		for rid in z:
			if not Data.recipes.has(rid):
				continue               # gibt es nur im Handel
			var e := _craft_feld(rid)
			h.add_child(e["btns"][0])
			craft_rows.append(e)
	if craft_rows.all(func(e): return e["rid"] != _rez_wahl):
		_rez_wahl = craft_rows[0]["rid"] if not craft_rows.is_empty() else ""
	if main != null:
		_refresh_craft_rows()


## Ein Rezept als Feld: Klick stellt eins her, Rechtsklick fünf, Umschalt + Klick so viele wie möglich
func _craft_feld(rid: String) -> Dictionary:
	var b := slot(rid, 0, PLATZ, false)
	b.tooltip_text = ""
	b.set_meta("rezept", rid)
	b.pressed.connect(func(): _rezept_klick(rid, 100 if Input.is_key_pressed(KEY_SHIFT) else 1))
	b.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT:
			_rezept_klick(rid, 5))
	b.mouse_entered.connect(func(): _rez_maus = rid; _rezept_zeigen())
	b.mouse_exited.connect(func():
		if _rez_maus == rid:
			_rez_maus = ""
			_rezept_zeigen())
	if Data.is_building(rid):
		b.set_meta("pad_item", rid)
		b.set_drag_forwarding(func(_p): return item_drag(rid, b), Callable(), Callable())
	var lk := _lock_icon(Vector2(PLATZ - 18, 2))
	b.add_child(lk)
	return {"rid": rid, "btns": [b], "lock": lk}


## Ein Auftrag in der Warteschlange: Klick bricht eins ab, Rechtsklick fünf, Umschalt + Klick alle
func _auftrag_feld(i: int, rid: String) -> Button:
	var b := slot(rid, 1, 34)
	b.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	b.tooltip_text = "%s\nKlick: 1 abbrechen   Rechtsklick: 5   Umschalt + Klick: alle\nDas Material kommt zurück" % Data.item_name(rid)
	b.set_meta("auftrag", rid)
	b.pressed.connect(func(): _abbrechen(i, rid, 100000 if Input.is_key_pressed(KEY_SHIFT) else 1))
	b.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT:
			_abbrechen(i, rid, 5))
	var x := Label.new()
	x.text = "×"
	x.add_theme_font_size_override("font_size", 26)
	x.add_theme_color_override("font_color", Color(1.0, 0.35, 0.25))
	x.add_theme_color_override("font_outline_color", Color.BLACK)
	x.add_theme_constant_override("outline_size", 6)
	x.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	x.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	x.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	x.mouse_filter = Control.MOUSE_FILTER_IGNORE
	x.visible = false
	b.add_child(x)
	b.mouse_entered.connect(func(): x.visible = true)
	b.mouse_exited.connect(func(): x.visible = false)
	return b


func _abbrechen(i: int, rid: String, n: int) -> void:
	main.abbrechen(i, rid, n)
	refresh.call_deferred(true)


func _rezept_klick(rid: String, n: int) -> void:
	_rez_wahl = rid
	if main.world.is_unlocked(rid) and Data.hand_craftable(rid):
		main.craft(rid, n)
	refresh(true)


func _rezept_zeigen() -> void:
	var rid := _rez_maus if _rez_maus != "" else _rez_wahl
	if main == null or main.world == null:
		return
	_rez_da = rid
	for ch in craft_info.get_children():
		ch.queue_free()
	if rid == "":
		return
	var w = main.world
	var rec: Dictionary = Data.recipes[rid]
	var unl: bool = w.is_unlocked(rid)
	var hand: bool = Data.hand_craftable(rid)
	var ok: bool = unl and hand and main.can_craft(rid)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	craft_info.add_child(v)
	var k := HBoxContainer.new()
	k.add_theme_constant_override("separation", 6)
	v.add_child(k)
	var nm := Label.new()
	nm.text = Data.item_name(rid) + ((" ×%d" % rec["out"]) if int(rec["out"]) > 1 else "")
	nm.add_theme_font_size_override("font_size", 16)
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nm.clip_text = true
	k.add_child(nm)
	for n in [1, 5, -1, 0]:
		var b := Button.new()
		b.text = {1: "1", 5: "5", -1: "Max", 0: "?"}[n]
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(36, 28)
		if n == 0:
			b.tooltip_text = "Im Rezeptbuch nachschlagen"
			b.pressed.connect(func(): toggle_buch(rid))
		else:
			b.tooltip_text = {1: "Klick auf das Feld", 5: "Rechtsklick auf das Feld", -1: "Umschalt + Klick auf das Feld"}[n]
			b.disabled = not ok
			b.pressed.connect(func(): _rezept_klick(rid, n if n > 0 else 100))
		k.add_child(b)
	var z := HFlowContainer.new()
	z.add_theme_constant_override("h_separation", 10)
	z.add_theme_constant_override("v_separation", 2)
	v.add_child(z)
	for q in rec["in"]:
		var ih := HBoxContainer.new()
		ih.add_theme_constant_override("separation", 3)
		var t := TextureRect.new()
		t.texture = Gfx.icon(q)
		t.custom_minimum_size = Vector2(26, 26)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		t.tooltip_text = Data.item_name(q)
		t.mouse_filter = Control.MOUSE_FILTER_PASS
		ih.add_child(t)
		var l := Label.new()
		var have: int = w.inv_count(q)
		l.text = "%s/%d" % [_fmt(have), int(rec["in"][q])]
		l.add_theme_font_size_override("font_size", 14)
		l.add_theme_color_override("font_color", Color(0.55, 1.0, 0.55) if have >= int(rec["in"][q]) else Color(1.0, 0.55, 0.45))
		ih.add_child(l)
		z.add_child(ih)
	var tl := Label.new()
	tl.text = ("%.1f s" % rec["time"]).replace(".", ",")
	tl.add_theme_font_size_override("font_size", 14)
	tl.add_theme_color_override("font_color", Color(0.75, 0.73, 0.7))
	z.add_child(tl)
	var note := Label.new()
	note.theme_type_variation = "Small"
	note.add_theme_font_size_override("font_size", 14)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD
	note.custom_minimum_size = Vector2(SPALTEN * PLATZ, 0)
	v.add_child(note)
	if not unl:
		note.text = "Benötigt Forschung: " + Data.TECHS[Data.tech_for(rid)]["name"]
		note.add_theme_color_override("font_color", Color(1, 0.7, 0.4))
	elif not hand:
		note.text = "Nur in der %s herstellbar" % Data.item_name(rec.get("machine", "assembler"))
		if rec.has("fin"):
			var fl := []
			for f in rec["fin"]:
				fl.append("%d %s" % [int(rec["fin"][f]), Data.fluid_name(f)])
			note.text += " (braucht " + ", ".join(fl) + ")"
	elif Data.HAND_SMELT.has(rid):
		note.text = "Von Hand geschmolzen – im Steinofen geht es schneller"
	elif not ok:
		note.text = "Es fehlt Material. Zwischenprodukte stellst du automatisch mit her."
	elif Data.MODULE.has(rid):
		note.text = Data.modul_text(Data.MODULE[rid])
	elif Data.SUIT_MODULES.has(rid):
		note.text = Data.SUIT_MODULES[rid]


func _refresh_craft_rows() -> void:
	var w = main.world
	for e in craft_rows:
		var rid: String = e["rid"]
		var unl: bool = w.is_unlocked(rid)
		var ok: bool = unl and Data.hand_craftable(rid) and main.can_craft(rid)
		e["lock"].visible = not unl
		var b: Button = e["btns"][0]
		b.modulate = Color.WHITE if ok else (Color(1, 1, 1, 0.72) if unl else Color(0.75, 0.73, 0.7, 0.5))
	_rezept_zeigen()


func _lock_icon(pos: Vector2) -> TextureRect:
	var lk := TextureRect.new()
	lk.texture = Gfx.lock
	lk.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	lk.size = Vector2(16, 16)
	lk.position = pos
	lk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lk.visible = false
	return lk


var stats_win


func toggle_stats() -> void:
	stats_win.visible = not stats_win.visible
	Sfx.play("ui_open" if stats_win.visible else "ui_close")
	if stats_win.visible:
		stats_win.refresh()


func toggle_plaene() -> void:
	if plan_win.visible:
		plan_win.visible = false
	else:
		plan_win.oeffnen()
	Sfx.play("ui_open" if plan_win.visible else "ui_close")


func toggle_fern(id := 0) -> void:
	if fern_win.visible and id == 0:
		fern_win.visible = false
	else:
		close_building()
		fern_win.oeffnen(id)
	Sfx.play("ui_open" if fern_win.visible else "ui_close")


func toggle_buch(id := "") -> void:
	if buch_win.visible and id == "":
		buch_win.visible = false
	else:
		buch_win.oeffnen(id)
	Sfx.play("ui_open" if buch_win.visible else "ui_close")


func toggle_logbuch() -> void:
	if log_win.visible:
		log_win.visible = false
	else:
		log_win.oeffnen()
	Sfx.play("ui_open" if log_win.visible else "ui_close")


func toggle_heimat() -> void:
	if main.world.heimat == null:
		return
	heimat_win.umschalten()
	Sfx.play("ui_open" if heimat_win.visible else "ui_close")


func toggle_erfolge() -> void:
	if erf_win.visible:
		erf_win.visible = false
	else:
		erf_win.oeffnen()
	Sfx.play("ui_open" if erf_win.visible else "ui_close")


var _erf_zeigt: Array = []
var _erf_karte: Control = null


## Tafel oben in der Mitte: ein neuer Erfolg
func erfolg_zeigen(e: Array) -> void:
	_erf_zeigt.append(e)
	if _erf_karte == null:
		_erfolg_naechster()


func _erfolg_naechster() -> void:
	if _erf_zeigt.is_empty() or not is_inside_tree():
		return
	var e: Array = _erf_zeigt.pop_front()
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", UITheme.box(Color(0.09, 0.085, 0.08, 0.95), Color(1.0, 0.78, 0.3), 2, 5, 12.0, 6))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	p.add_child(h)
	var b := TextureRect.new()
	b.texture = Gfx.icon(e[3])
	b.custom_minimum_size = Vector2(52, 52)
	b.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	b.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	h.add_child(b)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	h.add_child(v)
	for q in [["ERFOLG", 11, Color(1.0, 0.78, 0.3)], [e[1], 18, Color.WHITE], [e[2], 13, Color(0.82, 0.8, 0.76)]]:
		var l := Label.new()
		l.text = q[0]
		l.add_theme_font_size_override("font_size", q[1])
		l.add_theme_color_override("font_color", q[2])
		v.add_child(l)
	root.add_child(p)
	_erf_karte = p
	p.reset_size()
	var br: float = root.size.x
	p.position = Vector2((br - p.size.x) * 0.5, -90.0)
	var tw := create_tween()
	# unter dem Kompassband und unter AURAs Funksprüchen
	tw.tween_property(p, "position:y", 212.0 * clampf(root.size.y / 1080.0, 0.85, 1.6), 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(4.2)
	tw.tween_property(p, "modulate:a", 0.0, 0.5)
	tw.tween_callback(func():
		p.queue_free()
		_erf_karte = null
		_erfolg_naechster())


func toggle_research() -> void:
	research_win.visible = not research_win.visible
	Sfx.play("ui_open" if research_win.visible else "ui_close")
	research_win.refresh()


func toggle_inventory() -> void:
	inv_window.visible = not inv_window.visible
	craft_such.release_focus()
	Sfx.play("ui_open" if inv_window.visible else "ui_close")
	refresh(true)


# ======================================================================
# Gebäudefenster
# ======================================================================
func _build_building_window() -> void:
	var w := _window("Gebäude")
	bwin = w[0]
	bwin.visible = false
	bw_title = w[2]
	var v: VBoxContainer = w[1]
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	var ip := PanelContainer.new()
	ip.theme_type_variation = "Inner"
	bw_icon = TextureRect.new()
	bw_icon.custom_minimum_size = Vector2(46, 46)
	bw_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bw_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ip.add_child(bw_icon)
	top.add_child(ip)
	var sv := VBoxContainer.new()
	sv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bw_status = Label.new()
	bw_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bw_status.custom_minimum_size = Vector2(200, 0)
	bw_status.add_theme_font_size_override("font_size", 15)
	sv.add_child(bw_status)
	bw_bar = ProgressBar.new()
	bw_bar.custom_minimum_size = Vector2(200, 8)
	bw_bar.show_percentage = false
	bw_bar.max_value = 1.0
	sv.add_child(bw_bar)
	top.add_child(sv)
	v.add_child(top)
	bw_lv = VBoxContainer.new()
	bw_lv.add_theme_constant_override("separation", 5)
	v.add_child(bw_lv)
	bw_slots = HFlowContainer.new()
	bw_slots.add_theme_constant_override("h_separation", 6)
	bw_slots.add_theme_constant_override("v_separation", 6)
	v.add_child(bw_slots)
	bw_mod = VBoxContainer.new()
	bw_mod.add_theme_constant_override("separation", 3)
	v.add_child(bw_mod)
	bw_info = Label.new()
	bw_info.theme_type_variation = "Small"
	bw_info.add_theme_font_size_override("font_size", 14)
	bw_info.autowrap_mode = TextServer.AUTOWRAP_WORD
	bw_info.custom_minimum_size = Vector2(280, 0)
	v.add_child(bw_info)
	bw_recipes_box = VBoxContainer.new()
	var rl := Label.new()
	rl.text = "Rezept wählen"
	rl.theme_type_variation = "Title"
	rl.add_theme_font_size_override("font_size", 14)
	bw_recipes_box.add_child(rl)
	var rp := PanelContainer.new()
	rp.theme_type_variation = "Inner"
	bw_rollen = ScrollContainer.new()
	bw_rollen.custom_minimum_size = Vector2(0, 262)
	bw_rollen.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rp.add_child(bw_rollen)
	bw_recipes = GridContainer.new()
	bw_recipes.columns = 7
	bw_recipes.add_theme_constant_override("h_separation", 3)
	bw_recipes.add_theme_constant_override("v_separation", 3)
	bw_rollen.add_child(bw_recipes)
	bw_recipes_box.add_child(rp)
	v.add_child(bw_recipes_box)
	var all_r: Array = Data.machine_recipes("assembler")
	for m in ["oil_refinery", "chemical_plant", "centrifuge", "fermenter", "greenhouse", "field"]:
		all_r += Data.machine_recipes(m)
	for rid in all_r:
		var b := slot(Data.recipe_icon(rid), 0, 36, false)
		b.tooltip_text = Data.recipe_name(rid) + ("\nAlternatives Rezept" if Data.ALT.has(rid) else "")
		if Data.ALT.has(rid):
			var am := Label.new()
			am.text = "A"
			am.add_theme_font_size_override("font_size", 12)
			am.add_theme_color_override("font_color", Color(0.35, 0.95, 1.0))
			am.position = Vector2(4, 0)
			am.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(am)
		b.toggle_mode = true
		b.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
		b.pressed.connect(_on_recipe_selected.bind(rid))
		b.set_meta("rid", rid)
		var lk := _lock_icon(Vector2(25, 1))
		b.add_child(lk)
		recipe_locks[rid] = lk
		bw_recipes.add_child(b)
	bw_insert_title = Label.new()
	bw_insert_title.text = "Aus dem Inventar einlegen (Klick)"
	bw_insert_title.theme_type_variation = "Small"
	v.add_child(bw_insert_title)
	bw_insert = GridContainer.new()
	bw_insert.columns = 7
	bw_insert.add_theme_constant_override("h_separation", 3)
	v.add_child(bw_insert)
	bw_take = Button.new()
	bw_take.text = "Alles entnehmen"
	bw_take.focus_mode = Control.FOCUS_NONE
	bw_take.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	bw_take.pressed.connect(_take_all)
	v.add_child(bw_take)
	bw_dreh = Button.new()
	bw_dreh.text = "[R]  Greifarm drehen"
	bw_dreh.focus_mode = Control.FOCUS_NONE
	bw_dreh.pressed.connect(func(): main.greifarm_drehen(1, open_b))
	v.add_child(bw_dreh)
	bw_stil = HBoxContainer.new()
	bw_stil.add_theme_constant_override("separation", 6)
	for e in [["Einstellungen merken", func(): main.planer.merke_stil(open_b, bw_ebene); _refresh_building()], ["Übernehmen", func(): main.planer.gib_stil(open_b, false, bw_ebene); bw_dirty()]]:
		var sb := Button.new()
		sb.text = e[0]
		sb.focus_mode = Control.FOCUS_NONE
		sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sb.add_theme_font_size_override("font_size", 13)
		sb.pressed.connect(e[1])
		bw_stil.add_child(sb)
	v.add_child(bw_stil)
	bw_regler = preload("res://scripts/regler.gd").new()
	bw_regler.ui = self
	v.add_child(bw_regler)
	v.move_child(bw_regler, bw_insert_title.get_index())
	# Teleportband: verbinden, umdrehen, trennen
	bw_tp = HBoxContainer.new()
	bw_tp.add_theme_constant_override("separation", 6)
	for e in [["Verbinden …", func(): main.start_link(open_b)],
			["Richtung umdrehen", func(): Net.request("tp_swap", [open_b.pos.x, open_b.pos.y]); _refresh_building()],
			["Trennen", func(): Net.request("tp_unlink", [open_b.pos.x, open_b.pos.y]); _refresh_building()]]:
		var tb := Button.new()
		tb.text = e[0]
		tb.focus_mode = Control.FOCUS_NONE
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.pressed.connect(e[1])
		bw_tp.add_child(tb)
	v.add_child(bw_tp)
	bw_ht = HBoxContainer.new()
	bw_ht.add_theme_constant_override("separation", 6)
	for e in [["Einsteigen", func():
				var hb = open_b
				close_building()
				main.enter_tube(hb)],
			["Verbinden …", func(): main.start_link(open_b)],
			["Trennen", func(): Net.request("ht_unlink", [open_b.pos.x, open_b.pos.y]); _refresh_building()]]:
		var hbtn := Button.new()
		hbtn.text = e[0]
		hbtn.focus_mode = Control.FOCUS_NONE
		hbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hbtn.pressed.connect(e[1])
		bw_ht.add_child(hbtn)
	v.add_child(bw_ht)
	# Strom: Versorgung wie an der Statuslampe, Kabel ziehen und abnehmen
	bw_strom = HFlowContainer.new()
	bw_strom.add_theme_constant_override("separation", 6)
	bw_strom_t = Label.new()
	bw_strom_t.theme_type_variation = "Small"
	bw_strom_t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bw_strom_t.clip_text = true
	bw_strom_t.custom_minimum_size = Vector2(270, 0)
	bw_strom.add_child(bw_strom_t)
	for e in [["Kabel ziehen", func():
				var sb = open_b
				close_building()
				main.kabel.ein(sb)],
			["Abnehmen", func():
				main.planer.neue_gruppe()
				Net.request("kabel_weg", [main.world.kabel_an.get(open_b.pos, []).map(func(k): return [k.x, k.y, k.z, k.w])])
				_refresh_building()]]:
		var sbtn := Button.new()
		sbtn.text = e[0]
		sbtn.focus_mode = Control.FOCUS_NONE
		sbtn.pressed.connect(e[1])
		bw_strom.add_child(sbtn)
	bw_strom.get_child(2).tooltip_text = "Alle Kabel an diesem Gebäude abnehmen"
	v.add_child(bw_strom)
	# Fernverkehr: Fahrzeug einsetzen, Fahrpläne, Gleise
	bw_fern = VBoxContainer.new()
	bw_fern.add_theme_constant_override("separation", 5)
	for z in [[["Fahrzeug einsetzen", func(): _fern_einsetzen()], ["Fahrzeuge und Fahrpläne", func(): _fern_plan()]],
			[["Gleis verbinden …", func(): main.start_link(open_b)], ["Gleise trennen", func(): Net.request("gl_unlink", [open_b.pos.x, open_b.pos.y]); _refresh_building()]]]:
		var fh := HBoxContainer.new()
		fh.add_theme_constant_override("separation", 6)
		for e in z:
			var fb := Button.new()
			fb.text = e[0]
			fb.focus_mode = Control.FOCUS_NONE
			fb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			fb.add_theme_font_size_override("font_size", 13)
			fb.pressed.connect(e[1])
			fh.add_child(fb)
		bw_fern.add_child(fh)
	v.add_child(bw_fern)
	bw_heimat = Button.new()
	bw_heimat.text = "Neue Heimat: Bewohner und Schiffe  [F10]"
	bw_heimat.focus_mode = Control.FOCUS_NONE
	bw_heimat.custom_minimum_size = Vector2(0, 40)
	bw_heimat.pressed.connect(func():
		var wohin: int = 2 if open_b != null and open_b.type == "freight_yard" else 0
		close_building()
		toggle_heimat()
		if heimat_win.visible:
			heimat_win.seite(wohin))
	v.add_child(bw_heimat)
	bw_launch = Button.new()
	bw_launch.text = "▲  AURORA starten!"
	bw_launch.focus_mode = Control.FOCUS_NONE
	bw_launch.custom_minimum_size = Vector2(0, 46)
	bw_launch.pressed.connect(func(): main.request_launch())
	v.add_child(bw_launch)
	# Sonar-Roboter (nur im Fenster der AURORA)
	bw_sonar = VBoxContainer.new()
	bw_sonar.add_theme_constant_override("separation", 6)
	var st := Label.new()
	st.text = "SONAR-ROBOTER"
	st.theme_type_variation = "Title"
	st.add_theme_font_size_override("font_size", 14)
	bw_sonar.add_child(st)
	bw_sonar_lbl = Label.new()
	bw_sonar_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bw_sonar_lbl.add_theme_font_size_override("font_size", 13)
	bw_sonar.add_child(bw_sonar_lbl)
	bw_sonar_go = Button.new()
	bw_sonar_go.focus_mode = Control.FOCUS_NONE
	bw_sonar_go.custom_minimum_size = Vector2(0, 38)
	bw_sonar_go.pressed.connect(func(): main.survey_command())
	bw_sonar.add_child(bw_sonar_go)
	bw_sonar_auto = CheckBox.new()
	bw_sonar_auto.text = "Selbst erkunden"
	bw_sonar_auto.tooltip_text = "Die Roboter starten von allein und suchen Ring für Ring weiter nach außen"
	bw_sonar_auto.focus_mode = Control.FOCUS_NONE
	bw_sonar_auto.toggled.connect(func(an: bool): Net.request("bots_auto", [an]); Sfx.play("ui_click"))
	bw_sonar.add_child(bw_sonar_auto)
	bw_sonar_add = HBoxContainer.new()
	bw_sonar.add_child(bw_sonar_add)
	v.add_child(bw_sonar)
	bwin.anchor_left = 1.0
	bwin.anchor_right = 1.0
	bwin.offset_left = -620
	bwin.offset_right = -262
	bwin.offset_top = 12
	root.add_child(bwin)


const RECIPE_MACHINES := Data.REZEPTER


func open_building(b) -> void:
	if open_b != b:
		main.Spur.z("Fenster %s" % b.type)
		Sfx.play("ui_open", 0.7)
	open_b = b
	bw_sig = ""
	bw_slot_sig = ""
	bw_lv_sig = ""
	bw_mod_sig = ""
	bw_ebene = main.view.ziel_ebene if b.type == "container" else 0
	bwin.visible = true
	bw_title.text = Data.item_name(b.type)
	bw_icon.texture = Gfx.icon(b.type)
	bw_recipes_box.visible = b.type in RECIPE_MACHINES
	if bw_recipes_box.visible:
		var allowed: Array = Data.machine_recipes(b.type)
		for rb in bw_recipes.get_children():
			rb.visible = str(rb.get_meta("rid")) in allowed
			if str(rb.get_meta("rid")) == b.recipe:
				bw_rollen.ensure_control_visible.call_deferred(rb)
		bw_rollen.custom_minimum_size.y = minf(262.0, ceilf(allowed.size() / 7.0) * 45.0 + 2.0)
	_refresh_building()


func close_building() -> void:
	open_b = null
	if bwin:
		bwin.visible = false


func close_windows() -> bool:
	if map_win.visible:
		if map_win.editor.visible:
			map_win._close_editor()
		else:
			map_win.close()
		return true
	var any: bool = fern_win.visible or heimat_win.visible or plan_win.visible or buch_win.visible or erf_win.visible or inv_window.visible or bwin.visible or help_panel.visible or story_panel.visible or settings_panel.visible or research_win.visible or stats_win.visible or problem_win.visible or bau_win.visible or tier_win.fenster.visible or (_schild != null and _schild.visible)
	if task_win != null and task_win.visible:
		any = true
		task_win.visible = false
	if log_win.visible:
		any = true
		log_win.visible = false
	inv_window.visible = false
	stats_win.visible = false
	problem_win.visible = false
	bau_win.visible = false
	plan_win.visible = false
	erf_win.visible = false
	heimat_win.visible = false
	buch_win.visible = false
	fern_win.visible = false
	tier_win.fenster.visible = false
	if _schild != null:
		_schild.visible = false
	research_win.visible = false
	help_panel.visible = false
	story_panel.visible = false
	if settings_panel.visible:
		settings_panel.visible = false
		Settings.save_settings()
		if main.paused:
			menu_panel.visible = true
	close_building()
	return any


func _fern_einsetzen() -> void:
	var it: String = main.world.fern.ITEM[main.world.fern.ART[open_b.type]]
	if main.world.inv_count(it) > 0:
		Net.request("fern_neu", [open_b.pos.x, open_b.pos.y, it])
		Sfx.play("deliver", 0.7)
		_refresh_building()


## Fenster mit den Fahrplänen; wenn hier ein Fahrzeug hält, gleich dieses
func _fern_plan() -> void:
	var id := 0
	for f in main.world.fern.fz:
		if f["art"] == main.world.fern.ART[open_b.type] and f["plan"].any(func(e): return e["s"] == open_b.pos):
			id = f["id"]
	close_building()
	fern_win.oeffnen(id)
	Sfx.play("ui_open")


func _on_recipe_selected(rid: String) -> void:
	if open_b == null or not open_b.type in RECIPE_MACHINES:
		return
	if rid == open_b.recipe:
		return
	Net.request("recipe", [open_b.pos.x, open_b.pos.y, rid])
	bw_sig = ""
	bw_slot_sig = ""
	_refresh_building()


func _insert_all(item: String) -> void:
	if open_b == null:
		return
	var have: int = main.world.inv_count(item)
	if open_b.type == "container":
		if have > 0 and open_b.frei(bw_ebene) > 0:
			Net.request("insert", [open_b.pos.x, open_b.pos.y, item, have, bw_ebene])
	elif have > 0 and open_b.accepts(item):
		Net.request("insert", [open_b.pos.x, open_b.pos.y, item, have])
	_refresh_building()


func _take_all() -> void:
	if open_b == null:
		return
	Net.request("take", [open_b.pos.x, open_b.pos.y] + ([bw_ebene] if open_b.type == "container" else []))
	_refresh_building()


func bw_dirty() -> void:
	bw_sig = ""
	bw_slot_sig = ""
	if open_b != null:
		_refresh_building()


# ======================================================================
# Mehrspieler: Chat & Spielerliste
# ======================================================================
var chat_box: VBoxContainer
var chat_input: LineEdit
var chat_lines: Array = []      # [Label, Zeit]
var players_label: Label


func _build_chat() -> void:
	chat_box = VBoxContainer.new()
	chat_box.anchor_top = 1.0
	chat_box.anchor_bottom = 1.0
	chat_box.offset_left = 14
	chat_box.offset_top = -330
	chat_box.offset_bottom = -110
	chat_box.offset_right = 560
	chat_box.alignment = BoxContainer.ALIGNMENT_END
	chat_box.add_theme_constant_override("separation", 2)
	chat_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(chat_box)
	chat_input = LineEdit.new()
	chat_input.anchor_top = 1.0
	chat_input.anchor_bottom = 1.0
	chat_input.offset_left = 14
	chat_input.offset_right = 520
	chat_input.offset_top = -104
	chat_input.offset_bottom = -72
	chat_input.placeholder_text = "Nachricht an alle …  (Enter senden, Esc abbrechen)"
	chat_input.max_length = 200
	chat_input.visible = false
	chat_input.text_submitted.connect(func(t):
		Net.send_chat(t)
		close_chat())
	chat_input.gui_input.connect(func(ev):
		if ev is InputEventKey and ev.pressed and ev.keycode == KEY_ESCAPE:
			close_chat()
			get_viewport().set_input_as_handled())
	root.add_child(chat_input)
	players_label = Label.new()
	players_label.position = Vector2(14, 96)
	players_label.add_theme_font_size_override("font_size", 13)
	players_label.add_theme_color_override("font_outline_color", Color.BLACK)
	players_label.add_theme_constant_override("outline_size", 4)
	players_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(players_label)
	Net.players_changed.connect(_update_players_label)
	_update_players_label()


func _update_players_label() -> void:
	if players_label == null:
		return
	if not Net.is_multi():
		players_label.text = ""
		return
	var names := []
	for id in Net.players:
		var r: String = Net.players[id].get("role", "")
		names.append(Net.players[id]["name"] + ((" [" + Data.ROLES[r].split(" (")[0] + "]") if r != "" and Data.ROLES.has(r) else ""))
	players_label.text = "Online (%d): %s" % [names.size(), ", ".join(names)]


# ======================================================================
# Team & Aufgaben (L)
# ======================================================================
var task_win: PanelContainer
var task_list: VBoxContainer
var task_edit: LineEdit
var role_opt: OptionButton
var role_row: HBoxContainer
var task_sig := ""


func _build_tasks() -> void:
	var w := _window("Team & Aufgaben")
	task_win = w[0]
	task_win.visible = false
	var v: VBoxContainer = w[1]
	role_row = HBoxContainer.new()
	role_row.add_theme_constant_override("separation", 8)
	var rl := Label.new()
	rl.text = "Meine Rolle:"
	role_row.add_child(rl)
	role_opt = OptionButton.new()
	role_opt.focus_mode = Control.FOCUS_NONE
	for k in Data.ROLES:
		role_opt.add_item(Data.ROLES[k])
		role_opt.set_item_metadata(role_opt.item_count - 1, k)
	role_opt.item_selected.connect(func(i): main.set_role(str(role_opt.get_item_metadata(i))))
	role_row.add_child(role_opt)
	v.add_child(role_row)
	var tl := Label.new()
	tl.text = "Gemeinsame Aufgabenliste"
	tl.theme_type_variation = "Title"
	tl.add_theme_font_size_override("font_size", 15)
	v.add_child(tl)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(480, 260)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var ip := PanelContainer.new()
	ip.theme_type_variation = "Inner"
	ip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ip.size_flags_vertical = Control.SIZE_EXPAND_FILL
	task_list = VBoxContainer.new()
	task_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ip.add_child(task_list)
	sc.add_child(ip)
	v.add_child(sc)
	var h := HBoxContainer.new()
	task_edit = LineEdit.new()
	task_edit.placeholder_text = "Neue Aufgabe, z. B. „Kupfer-Schmelze ausbauen“"
	task_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	task_edit.text_submitted.connect(func(_t): _add_task())
	h.add_child(task_edit)
	var ab := Button.new()
	ab.text = "Hinzufügen"
	ab.focus_mode = Control.FOCUS_NONE
	ab.pressed.connect(_add_task)
	h.add_child(ab)
	v.add_child(h)
	var hint := Label.new()
	hint.theme_type_variation = "Small"
	hint.text = "M: Karte mit Markern  ·  K: Marker setzen/entfernen  ·  N: Ping an der Mausposition  ·  B: Rover ein-/aussteigen"
	v.add_child(hint)
	_center(task_win)


func _add_task() -> void:
	var t := task_edit.text.strip_edges()
	if t == "":
		return
	Net.request("task_add", [t, Net.player_name if Net.is_multi() else ""])
	task_edit.text = ""
	task_edit.release_focus()
	_refresh_tasks(true)


func toggle_tasks() -> void:
	if task_win == null:
		_build_tasks()
	task_win.visible = not task_win.visible
	if task_win.visible:
		role_row.visible = Net.is_multi()
		for i in role_opt.item_count:
			if str(role_opt.get_item_metadata(i)) == main.my_role:
				role_opt.select(i)
		_refresh_tasks(true)


func _refresh_tasks(force: bool) -> void:
	if task_win == null or not task_win.visible:
		return
	var w = main.world
	var sig := JSON.stringify(w.tasks)
	if sig == task_sig and not force:
		return
	task_sig = sig
	for ch in task_list.get_children():
		ch.queue_free()
	if w.tasks.is_empty():
		var l := Label.new()
		l.text = "Noch keine Aufgaben – unten eine eintragen."
		l.theme_type_variation = "Small"
		task_list.add_child(l)
	for t in w.tasks:
		var row := HBoxContainer.new()
		var cb := CheckBox.new()
		cb.button_pressed = t["done"]
		cb.focus_mode = Control.FOCUS_NONE
		var tid: int = t["id"]
		cb.toggled.connect(func(_on): Net.request("task_toggle", [tid, Net.player_name if Net.is_multi() else ""]); _refresh_tasks(true))
		row.add_child(cb)
		var l := Label.new()
		l.text = t["text"] + (("   – " + t["by"]) if t["by"] != "" else "")
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.autowrap_mode = TextServer.AUTOWRAP_WORD
		if t["done"]:
			l.modulate = Color(0.6, 0.65, 0.6)
		row.add_child(l)
		var del := Button.new()
		del.text = "✕"
		del.focus_mode = Control.FOCUS_NONE
		del.pressed.connect(func(): Net.request("task_del", [tid]); _refresh_tasks(true))
		row.add_child(del)
		task_list.add_child(row)


func task_input_active() -> bool:
	return task_edit != null and task_edit.has_focus()


func add_chat(from: String, text: String, col: Color) -> void:
	var l := Label.new()
	l.text = ("%s: %s" % [from, text]) if from != "" else ("» " + text)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", 14)
	l.add_theme_color_override("font_color", col.lightened(0.25) if from != "" else Color(0.85, 0.9, 0.8))
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 5)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chat_box.add_child(l)
	chat_lines.append([l, 12.0])
	while chat_lines.size() > 9:
		chat_lines.pop_front()[0].queue_free()
	if from != "":
		Sfx.play("ui_click", 0.6)


func open_chat() -> void:
	chat_input.visible = true
	chat_input.text = ""
	chat_input.grab_focus()
	for e in chat_lines:
		e[1] = maxf(e[1], 8.0)


func close_chat() -> void:
	chat_input.release_focus()
	chat_input.visible = false


func chat_open() -> bool:
	return chat_input != null and chat_input.visible


func _update_chat(delta: float) -> void:
	for e in chat_lines:
		if not chat_open():
			e[1] -= delta
		e[0].modulate.a = clampf(e[1], 0.0, 1.0) if not chat_open() else 1.0


func _update_sonar_box() -> void:
	var sv = main.world.sv
	var mk1: int = sv.count("mk1")
	var mk2: int = sv.count("mk2")
	var out: int = sv.busy()
	var t := "%d Roboter an Bord" % (mk1 + mk2)
	if mk2 > 0:
		t += " (davon %d Mk2)" % mk2
	t += " · %s" % ("%d unterwegs" % out if out > 0 else "alle bereit")
	t += "\nSucht erst rund um die %s nach Bodenschätzen, dann Ring für Ring weiter draußen (bis %d Felder)." % [Data.schiff, int(sv.WEIT)]
	bw_sonar_auto.set_pressed_no_signal(sv.auto)
	bw_sonar_lbl.text = t
	var idle: int = sv.bots.size() - out
	bw_sonar_go.text = ("Umgebung erkunden  [J]" if idle > 0 else "Alle zurückrufen  [J]")
	bw_sonar_go.disabled = sv.fertig()
	if bw_sonar_go.disabled:
		bw_sonar_lbl.text = "%d Roboter an Bord · %s" % [mk1 + mk2, sv.fertig_text()]
		bw_sonar_go.text = "Alles erkundet"
	# Knöpfe zum Einsetzen gebauter Roboter
	var sig := "%d,%d" % [main.world.inv_count("survey_bot"), main.world.inv_count("survey_bot_mk2")]
	if sig == bw_sonar_sig:
		return
	bw_sonar_sig = sig
	for c in bw_sonar_add.get_children():
		c.queue_free()
	for it in ["survey_bot", "survey_bot_mk2"]:
		var n: int = main.world.inv_count(it)
		if n <= 0:
			continue
		var b := Button.new()
		b.text = "+ %s einsetzen (%d)" % [Data.item_name(it), n]
		b.icon = Gfx.icon(it)
		b.expand_icon = true
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(func(): Net.request("bot_add", [it]); Sfx.play("deliver"))
		bw_sonar_add.add_child(b)


## Knöpfe zum Wählen einer Ebene: beim Container die gezeigte, beim Vertikalband Eingang und Ausgang
func _ebenen_box() -> void:
	var b = open_b
	var ist_c: bool = b.type == "container"
	bw_lv.visible = ist_c or b.type in Data.VERTICALS
	if not bw_lv.visible:
		return
	if ist_c:
		bw_ebene = clampi(bw_ebene, 0, b.ebenen() - 1)
	# [Überschrift, Ebenen (0 = alle), gewählt, Aktion, Container]
	var zeilen := []
	if ist_c:
		zeilen.append(["", range(1, b.ebenen() + 1), bw_ebene + 1, func(i): bw_ebene = i - 1; bw_sig = ""; bw_slot_sig = ""; _refresh_building(), b])
	else:
		for s in 2:
			var c = b.quelle() if s == 0 else b.ziel()
			if c == null:
				continue
			var l: Array = b.oeffnungen(c, b.pos, 2 if s == 0 else 1)
			var wahl: int = b.ein if s == 0 else b.aus
			if wahl > 0 and not wahl in l:
				l.append(wahl)
			if l.size() > 1 or wahl > 0:
				l.push_front(0)
			zeilen.append(["Holt aus" if s == 0 else "Legt in", l, wahl if l.size() > 1 else l[0] if not l.is_empty() else -1,
				func(i): Net.request("vb_ebene", [b.pos.x, b.pos.y, s, i]); _refresh_building(), c])
	# Drehen einer Ebene bzw. Wahl des Eingangs
	var tausch := ""
	if ist_c:
		tausch = "Ebene %d umdrehen" % (bw_ebene + 1)
	elif not b.oeffnungen(b.ziel(), b.pos, 1).is_empty() and not b.oeffnungen(b.ziel(), b.pos, 2).is_empty():
		tausch = "Stattdessen vom Band am Boden heben" if b.seite == 0 else "Stattdessen aus dem Container davor holen"
	var sig := tausch + "|"
	for z in zeilen:
		sig += "%s|%s|%d|" % [z[0], z[1], z[2]]
		for i in z[1]:
			sig += "%d," % (int(100.0 * z[4].summe[i - 1] / Data.CONT_CAP) if i > 0 and i <= z[4].ebenen() else -1)
	if sig == bw_lv_sig:
		return
	bw_lv_sig = sig
	for ch in bw_lv.get_children():
		bw_lv.remove_child(ch)
		ch.queue_free()
	for z in zeilen:
		if z[0] != "":
			var l := Label.new()
			l.text = z[0]
			l.theme_type_variation = "Small"
			bw_lv.add_child(l)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 4)
		for i in z[1]:
			var da: bool = i <= z[4].ebenen()
			var k := Button.new()
			k.text = "Alle" if i == 0 else "Ebene %d\n%s" % [i, "%d %%" % int(100.0 * z[4].summe[i - 1] / Data.CONT_CAP) if da else "fehlt"]
			k.add_theme_font_size_override("font_size", 12)
			k.focus_mode = Control.FOCUS_NONE
			k.toggle_mode = true
			k.set_pressed_no_signal(i == z[2])
			k.disabled = not da and i != z[2]
			k.custom_minimum_size = Vector2(64, 44)
			k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			k.pressed.connect((z[3] as Callable).bind(i))
			# Farbstreifen in der Lackfarbe des Containers
			var f := ColorRect.new()
			f.color = Data.CONT_COL[i - 1].lightened(0.18) if i > 0 else Color(0.75, 0.72, 0.66)
			f.mouse_filter = Control.MOUSE_FILTER_IGNORE
			f.anchor_right = 1.0
			f.offset_left = 5
			f.offset_right = -5
			f.offset_top = 3
			f.offset_bottom = 7
			k.add_child(f)
			h.add_child(k)
		bw_lv.add_child(h)
	if tausch != "":
		var t := Button.new()
		t.text = tausch
		if ist_c:
			t.tooltip_text = "Eingang und Ausgang tauschen die Seite"
		t.add_theme_font_size_override("font_size", 13)
		t.focus_mode = Control.FOCUS_NONE
		t.pressed.connect(func():
			if ist_c:
				Net.request("cont_um", [b.pos.x, b.pos.y, bw_ebene])
			else:
				Net.request("vb_seite", [b.pos.x, b.pos.y, 2 if b.seite == 0 else 0])
			_refresh_building())
		bw_lv.add_child(t)


## Modulplätze: Klick auf ein eingesetztes Modul nimmt es heraus, darunter steht die Wirkung aller zusammen
func _modul_box() -> void:
	var b = open_b
	bw_mod.visible = not b.mods.is_empty()
	var da: bool = b.mods.any(func(m): return m != "") or Data.MODULE.keys().any(func(k): return main.world.inv_count(k) > 0)
	var sig := "%s|%s|%s" % [b.get_instance_id(), b.mods, da]
	if not bw_mod.visible or sig == bw_mod_sig:
		return
	bw_mod_sig = sig
	for ch in bw_mod.get_children():
		bw_mod.remove_child(ch)
		ch.queue_free()
	var t := Label.new()
	t.text = "Module"
	t.theme_type_variation = "Small"
	bw_mod.add_child(t)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	for i in b.mods.size():
		var id: String = b.mods[i]
		var k := slot(id, 0, 42)
		if id == "":
			k.text = "+"
			k.add_theme_font_size_override("font_size", 20)
			k.add_theme_color_override("font_color", Color(0.62, 0.59, 0.53))
			k.tooltip_text = "Freier Modulplatz\nModul unten aus dem Inventar einsetzen" if da else "Freier Modulplatz\nModule stellt die Montagemaschine her (Forschung „Module“)"
		else:
			k.tooltip_text = "%s\n%s\nKlick: herausnehmen" % [Data.item_name(id), Data.modul_text(Data.MODULE[id])]
			k.pressed.connect(func(): Net.request("modul_raus", [b.pos.x, b.pos.y, i]); Sfx.play("remove", 0.5); _refresh_building())
			var f := ColorRect.new()
			f.color = Data.MODUL_FARBE[Data.MODULE[id]["art"]]
			f.mouse_filter = Control.MOUSE_FILTER_IGNORE
			f.anchor_right = 1.0
			f.anchor_top = 1.0
			f.anchor_bottom = 1.0
			f.offset_left = 5
			f.offset_right = -5
			f.offset_top = -7
			f.offset_bottom = -4
			k.add_child(f)
		h.add_child(k)
	var l := Label.new()
	l.theme_type_variation = "Small"
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.text = Data.modul_text(b.modul_summe(), "\n")
	h.add_child(l)
	bw_mod.add_child(h)


func _status(b) -> Array:
	if b.type == "ship":
		if b.is_repaired():
			return ["✔ Gelandet" if main.world.heimat != null else "✔ Startbereit", Color(0.45, 1.0, 0.45)]
		return ["Beschädigt – %d %% repariert" % int(b.progress_frac() * 100), Color(1, 0.6, 0.3)]
	var r: Dictionary = Diagnose.of(b)
	if not r.is_empty():
		return [r["text"], Diagnose.color(r["kind"]).lightened(0.15)]
	if Data.is_flat_belt(b.type):
		var st: String = Diagnose.belt_text(b) if "items" in b and b.type != "teleport_belt" else ""
		return [st, Diagnose.color("full").lightened(0.15)]
	if b.working:
		return ["● Arbeitet", Color(0.45, 1.0, 0.45)]
	if b.type == "container":
		return ["Ebene %d ist voll" % (bw_ebene + 1), Diagnose.color("full").lightened(0.15)] if b == open_b and b.frei(bw_ebene) <= 0 and bw_ebene < b.ebenen() else ["", Color.WHITE]
	if b.type in ["chest", "wall", "lightning_rod", "rover"] or Data.is_pole(b.type) or Data.is_pipe(b.type):
		return ["", Color.WHITE]
	return ["● Bereit", Color(0.75, 0.85, 0.75)]


## Rechtsklick auf einen Platz im Maschinenfenster: die Hälfte ins Inventar, mit Strg alles
func _platz_rechts(ev: InputEvent, s: Array) -> void:
	if not (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT) or open_b == null:
		return
	get_viewport().set_input_as_handled()
	var n: int = int(s[2]) if ev.ctrl_pressed else ceili(int(s[2]) * 0.5)
	Net.request("nimm", [open_b.pos.x, open_b.pos.y, str(s[1]), n, str(s[0]), bw_ebene])
	Sfx.play("pickup", 0.6)
	_refresh_building()


func _refresh_building() -> void:
	if open_b == null:
		return
	if not main.world.buildings.has(open_b):
		close_building()
		return
	_ebenen_box()
	_modul_box()
	var ist_c: bool = open_b.type == "container"
	var st := _status(open_b)
	bw_status.text = st[0]
	bw_status.add_theme_color_override("font_color", st[1])
	var has_prog: bool = "progress" in open_b
	bw_bar.visible = has_prog
	if has_prog:
		bw_bar.value = open_b.progress
	bw_info.text = open_b.info_at(bw_ebene) if ist_c else open_b.info()
	var zu: String = open_b.zustand_text()
	if zu != "":
		bw_info.text += ("\n" if bw_info.text != "" and not bw_info.text.ends_with("\n") else "") + zu
	for k in open_b.pause:
		bw_info.text += "\nNachschub pausiert: %s, noch %d s" % [Data.item_name(k), ceili(open_b.pause[k])]
	bw_strom.visible = main.world.Kabel.strom(open_b)
	if bw_strom.visible:
		var nk: int = main.world.Kabel.belegt(main.world, open_b.pos)
		var mk: int = main.world.Kabel.anschluesse(open_b.type)
		(bw_strom.get_child(1) as Button).disabled = nk >= mk
		(bw_strom.get_child(2) as Button).disabled = nk == 0
		var li: int = main.world.power.licht(open_b)
		bw_strom_t.add_theme_color_override("font_color", Color(0.75, 0.75, 0.72))
		bw_strom_t.text = "Kabel %d/%d" % [nk, mk]
		if open_b.is_consumer():
			var wort: String = "kein Anschluss" if open_b.network < 0 else ("durch Signal aus" if not open_b.sig_frei else "%d %%" % int(main.world.power.versorgung(open_b) * 100.0))
			bw_strom_t.text = "● Strom: %s · Kabel %d/%d" % [wort, nk, mk]
			bw_strom_t.add_theme_color_override("font_color", [Color(1.0, 0.36, 0.28), Color(1.0, 0.8, 0.25), Color(0.4, 1.0, 0.5)][li])
	# Slots
	var sl: Array = open_b.slots_at(bw_ebene) if ist_c else open_b.ui_slots()
	var ssig := str(sl)
	if ssig != bw_slot_sig:
		bw_slot_sig = ssig
		for ch in bw_slots.get_children():
			ch.queue_free()
		for s in sl:
			var col := VBoxContainer.new()
			col.add_theme_constant_override("separation", 1)
			var b := slot(str(s[1]) if int(s[2]) > 0 else "", int(s[2]), 42)
			b.mouse_filter = Control.MOUSE_FILTER_PASS
			if ist_c:
				b.tooltip_text = "%s entnehmen (Klick)" % Data.item_name(s[1])
				b.pressed.connect(func():
					if open_b != null and open_b.type == "container":
						Net.request("take", [open_b.pos.x, open_b.pos.y, bw_ebene, s[1]])
						_refresh_building())
			if int(s[2]) > 0 and not open_b.type in ["ship", "recycler", "drone_hub"]:
				b.tooltip_text += "\nRechtsklick: Hälfte entnehmen\n[Strg] + Rechtsklick: alles entnehmen"
				b.gui_input.connect(_platz_rechts.bind(s))
			col.add_child(b)
			if str(s[0]) != "":
				var l := Label.new()
				l.text = s[0]
				l.theme_type_variation = "Small"
				l.add_theme_font_size_override("font_size", 11)
				l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				col.add_child(l)
			bw_slots.add_child(col)
	# Rezept-Auswahl
	if open_b.type in RECIPE_MACHINES:
		for b in bw_recipes.get_children():
			var rid: String = b.get_meta("rid")
			b.set_pressed_no_signal(rid == open_b.recipe)
			var ok: bool = main.world.is_unlocked(rid)
			b.disabled = not ok
			recipe_locks[rid].visible = not ok
			b.modulate = Color.WHITE if ok else Color(0.6, 0.58, 0.55)
	# Einlegen
	var ins := []
	for k in Data.items:
		if main.world.inv_count(k) > 0 and (open_b.frei(bw_ebene) > 0 if ist_c else open_b.accepts(k) and not Data.is_vertical(open_b.type)) and (ist_c or not Data.is_building(k)):
			ins.append(k)
	if open_b.modul_frei() >= 0:
		for k in Data.MODULE:
			if main.world.inv_count(k) > 0:
				ins.append(k)
	var sig := "-"                    # nie leer: "" heißt „auf jeden Fall neu aufbauen“
	for k in ins:
		sig += "%s:%d," % [k, main.world.inv_count(k)]
	if sig != bw_sig:
		bw_sig = sig
		for ch in bw_insert.get_children():
			ch.queue_free()
		for k in ins:
			var b := slot(k, main.world.inv_count(k), 36)
			b.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
			b.tooltip_text = "%s einlegen" % Data.item_name(k)
			if Data.MODULE.has(k) and not ist_c:
				b.tooltip_text = "%s einsetzen\n%s" % [Data.item_name(k), Data.modul_text(Data.MODULE[k])]
				b.pressed.connect(func():
					if open_b != null:
						Net.request("modul", [open_b.pos.x, open_b.pos.y, k, 1])
						Sfx.play("place", 0.5)
						_refresh_building())
			else:
				b.pressed.connect(_insert_all.bind(k))
			b.set_meta("id", k)
			bw_insert.add_child(b)
	bw_insert_title.visible = not ins.is_empty()
	bw_take.visible = int(open_b.summe[bw_ebene]) > 0 if ist_c else not open_b.outputs().is_empty()
	bw_take.text = "Ebene %d leeren" % (bw_ebene + 1) if ist_c and open_b.ebenen() > 1 else "Alles entnehmen"
	var mein: Dictionary = open_b.einstellung_ebene(bw_ebene) if ist_c else open_b.einstellung()
	var passt: bool = not main.planer.stil.is_empty() and open_b.nimmt_einstellung(main.planer.stil["type"], main.planer.stil["s"]) and mein != main.planer.stil["s"]
	bw_stil.visible = not mein.is_empty() or passt
	bw_dreh.visible = Data.is_inserter(open_b.type)
	bw_stil.get_child(0).disabled = mein.is_empty()
	bw_stil.get_child(1).disabled = not passt
	bw_stil.get_child(1).tooltip_text = "Gemerkt: " + open_b.einstellung_text(main.planer.stil["s"]) if passt else "Noch nichts Passendes gemerkt"
	bw_regler.zeige(open_b, bw_ebene)
	bw_tp.visible = open_b.type == "teleport_belt"
	var st_art: String = main.world.fern.ART.get(open_b.type, "")
	bw_fern.visible = st_art != "" or Data.is_rail(open_b.type)
	if bw_fern.visible:
		bw_fern.get_child(0).visible = st_art != ""
		bw_fern.get_child(1).visible = Data.is_rail(open_b.type)
		if st_art != "":
			var it: String = main.world.fern.ITEM[st_art]
			var eb: Button = bw_fern.get_child(0).get_child(0)
			eb.text = "%s einsetzen (%d)" % [Data.item_name(it), main.world.inv_count(it)]
			eb.disabled = main.world.inv_count(it) <= 0
		if Data.is_rail(open_b.type):
			bw_fern.get_child(1).get_child(0).disabled = not open_b.is_free()
			bw_fern.get_child(1).get_child(1).disabled = open_b.mates().is_empty()
	bw_ht.visible = open_b.type.begins_with("hypertube")
	if bw_ht.visible:
		bw_ht.get_child(0).visible = open_b.type == "hypertube"
		bw_ht.get_child(0).disabled = open_b.type != "hypertube" or open_b.other_end() == null
		bw_ht.get_child(1).disabled = not open_b.is_free()
		bw_ht.get_child(2).disabled = open_b.mates().is_empty()
	if bw_tp.visible:
		bw_tp.get_child(2).disabled = open_b.mate() == null
	bw_launch.visible = open_b.type == "ship" and open_b.is_repaired() and main.world.heimat == null
	bw_heimat.visible = main.world.heimat != null and (open_b.type in ["ship", "supply_depot", "landing_site", "freight_yard"] or open_b.type in Data.Heimat.BETTEN)
	bw_sonar.visible = open_b.type == "ship"
	if bw_sonar.visible:
		_update_sonar_box()


# ======================================================================
# Menü, Hilfe, Tooltip, Meldungen
# ======================================================================
func _build_menu() -> void:
	var w := _window("Pause", false)
	menu_panel = w[0]
	menu_panel.visible = false
	var v: VBoxContainer = w[1]
	v.custom_minimum_size = Vector2(280, 0)
	var entries := [
		["Weiterspielen", func(): main.toggle_menu()],
		["Speichern …", func(): menu_panel.visible = false; save_win.open(true, main.save_id)],
		["Laden …", func(): menu_panel.visible = false; save_win.open(false, main.save_id)],
		["Einstellungen", func(): menu_panel.visible = false; settings_panel.visible = true],
		["Steuerung  [F1]", func(): main.toggle_menu(); show_help(true)],
		["Logbuch  [F6]", func(): main.toggle_menu(); toggle_logbuch()],
		["Erfolge  [F7]", func(): main.toggle_menu(); toggle_erfolge()],
		["Fotomodus  [F8]", func(): main.toggle_menu(); main.foto.ein()],
		["Speichern & Hauptmenü", func(): main.to_main_menu(true)],
		["Spiel beenden", func(): get_tree().quit()],
	]
	if Net.is_client():
		entries = [entries[0], entries[3], entries[4], entries[5], entries[6], entries[7],
			["Verbindung trennen", func(): main.to_main_menu(false)], entries[9]]
	elif Net.is_server():
		entries = [entries[0], entries[1], entries[3], entries[4], entries[5], entries[6], entries[7],
			["Speichern & Server beenden", func(): main.to_main_menu(true)], entries[9]]
	for e in entries:
		var b := Button.new()
		b.text = e[0]
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(0, 40)
		b.pressed.connect(e[1])
		v.add_child(b)
	_center(menu_panel)
	save_win = SaveWindow.new()
	save_win.visible = false
	_center(save_win)
	save_win.closed.connect(func(): menu_panel.visible = true)
	save_win.save_requested.connect(func(id, n):
		save_win.visible = false
		if main.save_to(id, n):
			main.toggle_menu()
		else:
			save_win.visible = true)
	save_win.chosen.connect(func(id):
		save_win.visible = false
		main.toggle_menu()
		main.load_game(id))


const SaveWindow := preload("res://scripts/save_window.gd")
var save_win: PanelContainer


func show_menu(on: bool) -> void:
	if not on:
		save_win.visible = false
	menu_panel.visible = on


## Kurzfassung für den ersten Tag
func _pad_kurz() -> String:
	var e = Eingabe
	return "Laufen: %s  ·  Zielen: %s  ·  Abbauen: %s  ·  Benutzen, Springen: %s  ·  Inventar & Handwerk: %s  ·  Ringmenü: %s halten  ·  Karte: %s" % [char(e.STICK_L), char(e.STICK_R), e.knopf_text("abbauen"), e.knopf_text("benutzen"), e.knopf_text("inventar"), e.knopf_text("leiste_l"), e.knopf_text("karte")]


func _hilfe_text() -> String:
	return ("Mach diesen Planeten zur neuen Heimat: Baue Industrie und Wohnungen und empfange die Schiffe von der Erde." if Data.heimat else "Repariere deine Raumfähre AURORA mit den Rohstoffen dieses Planeten.") + "\n\nSTEUERUNG\n" + (_hilfe_pad() if Eingabe.pad else HILFE_TASTEN) + "\n\n" + (HILFE.replace("   5. Montagemaschinen stellen die komplexen Schiffsteile her.\n   6. Bring alle Teile zur AURORA (anklicken oder per Greifarm).", HILFE_HEIMAT) if Data.heimat else HILFE)


func _hilfe_pad() -> String:
	var e = Eingabe
	var k := func(id): return e.knopf_text(id)
	return "\n".join([
		"   %s  laufen, leicht geneigt langsam   ·   %s  schleichen an/aus (Tiere erschrecken nicht)" % [char(e.STICK_L), k.call("schleichen")],
		"   %s  Ziel bewegen, in der Ich-Ansicht umsehen   ·   %s  Ich-Ansicht an/aus" % [char(e.STICK_R), k.call("ansicht")],
		"   %s  bauen (gehalten: in einer Reihe), mit Waffe feuern   ·   %s  abbauen, abreißen (halten)" % [k.call("bauen"), k.call("abbauen")],
		"   %s  springen (im Laufen oder ohne Ziel), mit Jetpack in der Luft halten: fliegen" % k.call("benutzen"),
		"   %s  Gebäude öffnen, Wrackteil durchsuchen   ·   %s halten  Gebäude im Ziel in die Hand nehmen" % [k.call("benutzen"), k.call("benutzen")],
		"   %s  zurück, Bauteil ablegen, Waffe wegstecken" % k.call("zurueck"),
		"   %s  Tier füttern, in den Rover ein- und aussteigen   ·   %s halten  vom Förderband aufheben" % [k.call("tier"), k.call("tier")],
		"   %s  Inventar & Handwerk   ·   im Hallenbau das Baumenü" % k.call("inventar"),
		"   %s %s  in der Schnellleiste blättern" % [k.call("leiste_l"), k.call("leiste_r")],
		"   %s halten  Ringmenü: Forschung, Hallen, Kabel, Baupläne, Rezeptbuch, Erfolge, Fotomodus, Waffe, Rover, Partner, Sonar, Marker, Dächer, Statistik, Störungen, Aufgaben, Hilfe" % k.call("leiste_l"),
		"   %s halten  Schnellwahl: die ganze Leiste als Ring" % k.call("leiste_r"),
		"   %s %s  Bauteil drehen, sonst die Karte   ·   %s %s  Zoom, im Hallenbau die Höhe" % [k.call("dreh_l"), k.call("dreh_r"), k.call("hoch"), k.call("runter")],
		"   %s  Karte   ·   %s  Pause, Speichern und Laden" % [k.call("karte"), k.call("pause")],
		"   In Fenstern: Steuerkreuz oder %s wählt, %s bestätigt, %s zurück, %s %s Reiter, %s blättert, %s legt Gebäude in die Schnellleiste." % [char(e.STICK_L), e.zeichen(JOY_BUTTON_A), e.zeichen(JOY_BUTTON_B), e.zeichen(JOY_BUTTON_LEFT_SHOULDER), e.zeichen(JOY_BUTTON_RIGHT_SHOULDER), char(e.STICK_R), e.zeichen(JOY_BUTTON_Y)],
		"   Empfindlichkeit, Vibration und Belegung stellst du unter Einstellungen → Controller ein."])


const HILFE_TASTEN := """   [W] [A] [S] [D] oder Pfeiltasten  Spielfigur bewegen   ·   Mausrad  Zoom
   Rechtsklick halten  Erz abbauen, Bäume fällen (nur in der Nähe), Gebäude abreißen
   1 – 0  Gebäude aus der Schnellleiste nehmen
   Linksklick  Bauen (halten und ziehen für Förderbänder)
   [R]  Gebäude drehen, auch einen platzierten Greifarm unter der Maus   ·   [P]  Ablegen, Gebäude unter der Maus kopieren
   Linksklick auf Gebäude  Gebäudefenster (befüllen, entnehmen, Rezept)
   [Tab]  Inventar & Handwerk   ·   [T]  Forschung   ·   [G]  Statistik   ·   [Esc]  Menü
   Im Handwerk: Klick auf ein Rezept stellt 1 her   ·   Rechtsklick 5   ·   Umschalt + Klick so viele wie möglich   ·   Klick auf einen laufenden Auftrag bricht ihn ab
   [M]  Große Karte mit Markern   ·   Umschalt + [M]  Minikarte ein/aus
   [Leertaste] halten  nächstes Erz, nächsten Baum abbauen
   [Leertaste] tippen  springen · mit einem Jetpack in der Luft weiter halten: fliegen
   [F] halten  Gegenstände vom Förderband aufheben
   [Q] [E]  Karte um 90° drehen (N – W – S – O)
   [U]  Handwaffe ziehen, wechseln, wegstecken – dann Linksklick (halten) feuert zur Maus
   [B]  Rover ein-/aussteigen   ·   [J]  Sonar-Roboter   ·   [L]  Aufgaben   ·   [K]  Marker setzen   ·   [N]  Ping
   Mittlere Maustaste ziehen  Kamera neigen (hoch/runter) und drehen (links/rechts)
   [V]  Ich-Ansicht ein/aus – Maus schaut, Mausrad wählt Gebäude aus der Leiste
   Umschalt + [V]  Draufsicht ↔ Schrägansicht   ·   Pos1  Kamera nach Norden ausrichten
   [O]  Störungen: welche Maschinen stehen, was ihnen fehlt und wo sie sind
   [H]  Tier füttern oder streicheln, sonst Partner-Fenster   ·   [Strg] halten  langsam gehen (Tiere erschrecken nicht)
   [Strg] + Z  Rückgängig   ·   [Strg] + Y  Wiederholen   ·   [Strg] + C  Fläche kopieren   ·   [Strg] + X  ausschneiden   ·   [Strg] + V  einfügen
   [Entf]  Fläche abreißen, auf einem Meteoritenfeld: Feld wegräumen   ·   [F2]  Baupläne   ·   [F3]  Rezeptbuch mit Bedarfsrechner   ·   [F4]  Fernverkehr   ·   [F6]  Logbuch   ·   [F7]  Erfolge   ·   [F8]  Fotomodus
   Strg + Klick  Kohle oder Munition nachfüllen, gedrückt gehalten auch bei allen Gebäuden, über die du fährst
   Umschalt + Rechtsklick  Einstellungen eines Gebäudes merken   ·   Umschalt + Linksklick  auf andere übertragen
   [Y]  Hallen & Gebäude bauen   ·   [X]  Dächer: von selbst öffnen / immer zu / immer offen
   [C] oder Klick auf Kupferkabel  Stromkabel ziehen: Anfang und Ende anklicken, Rechtsklick lässt los oder nimmt ein Kabel ab
   [F5]  Speichern   ·   [F9]  Laden
   Alle Tasten lassen sich unter Einstellungen → Tasten ändern. Ein Controller wird von selbst erkannt."""

const HILFE_HEIMAT := """   5. Erforsche den Siedlungsbau: Wohnmodule bieten Betten, das Versorgungsdepot verteilt Wasser und Rationen.
   6. Der Landeplatz ruft die Schiffe von der Erde. Was sie brauchen, steht im Fenster „Neue Heimat“ [F10]."""

const HILFE := """ERSTE SCHRITTE
   Die Karte links führt dich durch den Anfang. Ausgeschaltet? Unter Einstellungen → Spiel lässt sie sich wieder einschalten.
   1. Lauf zum Eisenerz und baue es von Hand ab.
   2. Brenner-Bohrer auf Erz setzen, Steinofen davor, Holz oder Kohle einlegen.
   3. Kohle abbauen und mit Bändern + Greifarmen verteilen.
   4. Strom: Kohlegenerator bauen, mit [C] Kabel zu Masten und Maschinen ziehen.
   5. Montagemaschinen stellen die komplexen Schiffsteile her.
   6. Bring alle Teile zur AURORA (anklicken oder per Greifarm).

BAUPLÄNE  [F2]
   Kopiere ein fertiges Stück Fabrik und setze es beliebig oft ein, mit allen Rezepten. [R] dreht den Plan. In der Sammlung bleibt er für alle Spielstände.
   Fehlt Material, bleiben blaue Umrisse stehen: Sie bauen sich von selbst, sobald du mit dem Material in der Nähe bist. Zerstörtes wird ebenso vorgemerkt.
   Fläche aufrüsten ersetzt Bänder, Bandteiler, Tunnel, Greifarme und Öfen im markierten Bereich durch die beste Stufe aus deinem Inventar.
   Forschung: Klick mehrere Technologien nacheinander an, sie werden der Reihe nach erforscht.

LOGISTIK
   Lagercontainer: Bänder laufen am blauen Eingang hinein und am orangen Ausgang heraus. Auf einen stehenden Container klicken, um zu stapeln (bis 5).
   Vertikalbänder direkt vor eine Öffnung setzen: Sie verbinden die Ebenen miteinander oder mit einem Band am Boden. [R] dreht um.
   Aufrüsten: Band, Vertikalband, Bandteiler, Tunnel, Greifarm oder Ofen einfach mit der besseren Stufe überbauen.
   Module: im Fenster eines Produktionsgebäudes einsetzen. Blau = schneller, grün = sparsamer, orange = Teile gratis.
   Teleportbänder: Eingang bauen, Ausgang im Umkreis bauen, beide an den Strom – sie verbinden sich von selbst.

SORTIEREN
   Bandteiler anklicken: Jeder Ausgang bekommt eine Regel – alles, nur ein bestimmtes Teil, nur Überlauf oder zu. Der Eingang kann einer Seite Vorrang geben.
   Greifarme: „Nur diese“ oder „Alles außer“ mit bis zu vier Teilen. Kisten und jede Containerebene: nur ein bestimmtes Teil annehmen, höchstens bis zu einer Menge.
   Verwerter: nimmt jeden Überschuss direkt vom Band, prägt daraus Wertmarken und tauscht sie gegen fertige Waren.

SIGNALE
   Messfühler: misst das Gebäude vor sich, zum Beispiel Kohle in einer Kiste oder den Stand der Stromspeicher, und sendet die Zahl auf einem Kanal (A bis Z).
   Logikbaustein: vergleicht, verknüpft, rechnet, merkt sich etwas oder gibt den Takt an. Das Ergebnis geht auf einen anderen Kanal.
   Fast jedes Gebäude hört auf einen Kanal: Im Fenster unter „Signal“ einstellen, bei welchem Wert es läuft. Signalleuchten zeigen den Zustand an.

DROHNENZENTRALE
   Baudrohnen holen Material aus Kisten, Containern und Stationen im Umkreis von 40 Feldern, bauen Vorgemerktes und reparieren Schäden.
   Wunschliste im Fenster der Zentrale: Was dir fehlt, bringen dir die Drohnen von selbst.

NACH DEM START
   Forsche die Orbitaltechnik und baue eine Startrampe. Eine Forschungssonde bringt 100 Sternen-Pakete zurück. Damit läuft die Forschung ohne Ende.
   Die Startrampe trägt auch fünf Module zur Raumstation MORGENROT. Jedes hilft deinen Fabriken, und in der Ich-Ansicht siehst du die Station am Himmel wachsen.
   Montagemaschine 2 und 3 und der Laserbohrer ersetzen ihre Vorgänger: einfach darüberbauen, Rezept und Module bleiben.
   Datenkerne aus Wrackteilen schalten alternative Rezepte frei: unten im Forschungsfenster aussuchen, dann in der Montagemaschine wählen (Zeichen „A“).

KAMPF
   Speier, Schwirrer und Titanen kommen erst, wenn der Smog die Aliens lange genug gereizt hat. Speier greifen aus der Ferne an, Schwirrer überfliegen Mauern.
   Dagegen helfen Schrotflinte, Lasergewehr (lädt sich selbst auf), Raketenwerfer, Titanmunition für Geschütztürme und Raketentürme.

TIERE & PARTNER  [H]
   Alle Tiere sind friedlich, aber scheu: Halte [Strg] und geh langsam heran, dann bleib stehen: Neugierige Tiere kommen ganz zu dir. Gib ihnen mit [H] ihr Lieblingsfutter, das über ihnen steht.
   Nach drei Portionen vertrauen sie dir. Rako (Grasland), Dornrücken (Wüste), Frostschwinge (Eisregion), Glutmolch (Vulkangebiet)
   und Sporenling (Pilzwald) können dein Partner werden. Jeder hilft anders gegen Aliens. Du hast immer genau einen Partner.
   Purpurbeeren, Dornfrüchte und Frostbeeren fallen beim Fällen der Bäume in der jeweiligen Region ab.

HALLEN & GEBÄUDE  [Y]
   Fertighalle wählen und mit gedrückter Maustaste aufziehen (oder zwei Ecken anklicken) – oder einzeln: Bodenplatte setzen, Wände, Fenster und Tore auf die Kante, Dach darauf.
   Teile rasten von selbst ein und finden ihre Höhe. Ziehen setzt mehrere, [Bild↑/↓] geht ein Stockwerk höher oder tiefer,
   [R] dreht, [Umschalt] setzt frei, [P] übernimmt das Teil unter der Maus. Rechtsklick reißt ab, das Material kommt voll zurück.
   Bänder und Rohre laufen einfach durch die Wand: Die Öffnung entsteht von selbst. Kreaturen kommen nicht durch Wände und Türen,
   greifen sie aber an.

STOCKWERKE
   Maschinen, Bänder, Rohre und Masten stehen auch auf Decken und Flachdächern. Lauf hinauf und baue dort weiter, oder wechsle in der Ansicht von oben
   mit [Bild↑/↓] das Stockwerk. Auf dem Boden bleiben Bohrer, Ölpumpe, Wasserpumpe, Windrad, Überlandmast und alles für den Fernverkehr.
   Förderlift: unten setzen, er reicht durch die nächste Decke. Er fährt nach oben, wenn unten ein Band ankommt, sonst nach unten. Heraus geht es vorne.
   Steigrohr: verbindet Rohre auf beiden Stockwerken. Stromkabel lassen sich auch von Stockwerk zu Stockwerk ziehen.
   Decken lassen sich erst abreißen, wenn nichts mehr darauf steht. Stürzt eine Decke ein, wird alles darauf zum Wiederaufbau vorgemerkt.

UNTERHOLZ & GRÜNKRAFT
   Büsche, Farne und Gräser wachsen überall. Du läufst hindurch und erntest sie wie Bäume: Gräser geben Blätter, Sträucher auch Holz.
   Wer baut, räumt den Bewuchs von selbst weg und bekommt den Ertrag. Mit der Motorsense im Gepäck mähst du einen ganzen Kreis auf einmal.
   Häcksler: Blätter oder Holz → Grünhäcksel.   Brikettpresse: Grünhäcksel → Grünbriketts (doppelter Brennwert von Kohle).
   Gärkessel: Grünhäcksel + Wasser → Grünsprit (vorne ans Rohr).   Der Grünmeiler macht daraus Strom, fast ohne Smog:
   600 kW mit festem Brennstoff, 1200 kW mit Grünsprit.

WINDKRAFT
   Windräder laufen Tag und Nacht, je nach Wind mit 25 bis 130 % (bei Gewitter und Sandsturm am stärksten).
   Am besten stehen sie frei auf einer Anhöhe. Bäume und andere Windräder in der Nähe bremsen den Wind.

STROM
   [C] zieht ein Kabel: Mast oder Gebäude anklicken, dann das andere Ende. Klick auf freien Boden setzt gleich den nächsten Mast, [R] wechselt die Mastart.
   Kabellänge und Anschlüsse: Strommast 12 Felder und 4, Stahlmast 20 und 8, Überlandmast 40 und 10, Umspannwerk 24 und 12. Jedes Kabel hat seinen eigenen Isolator. Zwischen zwei Gebäuden reicht ein Kabel 8 Felder.
   Wand an Wand: Gebäude, die sich berühren, teilen sich den Strom über ein grün leuchtendes Kabel. Ein Anschluss genügt für die ganze Reihe.
   Greifarme holen sich den Strom vom Nachbarn, geben ihn aber nicht an Maschinen weiter. Im Fenster eines Gebäudes lässt sich das Teilen abschalten.
   Umspannwerk: versorgt ringsum alles, was kein eigenes Kabel hat. Lampe an jeder Maschine: grün = genug Strom, gelb = etwa die Hälfte, rot = aus oder kaum Strom.
   Sonne und Wind werden zuerst verbraucht, dann alles mit Brennstoff. Überschuss lädt die Stromspeicher, bei Mangel geben sie ihn wieder ab.
   Stromschalter: je ein Kabel zu den beiden Netzen ziehen. An, aus oder von selbst nach dem Stand der Speicher.
   Kernkraft: Brennstäbe und Wasser in den Reaktor, Heißdampf vorne heraus zu vier Dampfturbinen (36 MW). Reaktoren direkt nebeneinander leisten mehr.
   Abgebrannte Stäbe mit einem Greifarm herausholen und in der Zentrifuge aufbereiten.

FERNVERKEHR  [F4]
   Zwei Stationen derselben Art bauen, beide an den Strom, eine auf „beladen“, die andere auf „entladen“. Bänder laufen von jeder Seite direkt hinein und hinaus.
   Im Fenster der Station ein Fahrzeug einsetzen, dann unter [F4] mindestens zwei Halte in den Fahrplan aufnehmen.
   LKW (400 Teile) suchen sich ihren Weg durchs Gelände. Drohnen (200) fliegen über alles hinweg.
   Magnetbahn: Bahnhof, alle 20 Felder eine Bahnstütze, am Ziel der zweite Bahnhof. Die Teile verbinden sich von selbst. An Endbahnhöfen entsteht eine Wendeschleife.
   Eine Stütze neben der Strecke wird zum Abzweig. Züge ziehen bis zu sechs Wagen (je 800 Teile) und halten von selbst Abstand.

HYPERTUBE
   Station bauen, alle 16 Felder eine Stütze, am Ziel die zweite Station – die Teile verbinden sich von selbst.
   Zum Einsteigen vorne in die Röhre laufen. Die Station, an der du einsteigst, braucht Strom.

FLÜSSIGKEITEN
   Wasserpumpe ans Ufer → Rohr → Dampfkessel → Rohr → Dampfmaschinen (900 kW).
   Gebäude mit Ein- und Ausgang geben vorne (Pfeilrichtung) aus, die übrigen Seiten sind Eingänge.
   Ein Rohrnetz führt immer nur eine Flüssigkeit – Netze nicht vermischen.
   Tunnelrohr: erstes Stück taucht ab, zweites in gleicher Richtung (bis 10 Felder dazwischen) kommt wieder hoch. Der Flüssigkeitstank gehört zum Rohrnetz und fasst 25 000.
   Öl gibt es weiter draußen: Ölpumpe → Raffinerie → Chemiefabrik (Kunststoff, Schwefel, Festbrennstoff).
   Uran und Xeno-Kristalle liegen weiter draußen und brauchen den Elektro-Bohrer.
   Die Welt hat keinen Rand: Sie entsteht beim Erkunden immer weiter. Je weiter draußen, desto ergiebiger
   sind die Vorkommen – und desto größer die Nester."""


func _build_help() -> void:
	var w := _window("Steuerung & Hilfe")
	help_panel = w[0]
	help_panel.visible = false
	var v: VBoxContainer = w[1]
	var l := Label.new()
	l.text = _hilfe_text()
	var hs := func(_p = false): l.text = _hilfe_text()
	Eingabe.geraet.connect(hs)
	Eingabe.belegung.connect(hs)
	root.tree_exiting.connect(func():
		Eingabe.geraet.disconnect(hs)
		Eingabe.belegung.disconnect(hs))
	var roll := ScrollContainer.new()
	roll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	roll.custom_minimum_size = Vector2(980, 740)
	roll.add_child(l)
	v.add_child(roll)
	var b := Button.new()
	b.text = "Los geht's!"
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 42)
	b.pressed.connect(func(): help_panel.visible = false)
	v.add_child(b)
	_center(help_panel)


func _build_story() -> void:
	var w := _window("Willkommen in der neuen Heimat" if Data.heimat else "Tag 1 auf dem Planeten", false)
	story_panel = w[0]
	story_panel.visible = false
	var v: VBoxContainer = w[1]
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	var ic := TextureRect.new()
	ic.texture = Gfx.icon("habitat") if Data.heimat else Gfx.story["ship_wreck"]
	ic.custom_minimum_size = Vector2(240, 160)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	h.add_child(ic)
	var l := Label.new()
	l.custom_minimum_size = Vector2(420, 0)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.text = "Der Asteroidenhagel hat mein Schiff zerfetzt. Die Notlandung habe ich überlebt – das Schiff kaum.\n\nDie Bordsysteme melden, was für den Rückflug fehlt:\n" + _repair_list() + "\n\nDieser Planet ist reich an Erzen. Mit etwas Geschick kann ich hier alles herstellen, was ich brauche."
	if Data.heimat:
		l.text = "Zweimal ist die Suche nach einer zweiten Erde an diesem Planeten vorbeigeflogen. Erst das Notsignal der AURORA hat uns hergeführt.\n\n95 Prozent wie zu Hause. Fünf Prozent fehlen: atembare Luft, sauberes Wasser, fruchtbarer Boden, ruhiges Wetter und Frieden mit den Tieren.\n\nDie HELIOS ist die Vorhut. Bau eine Industrie auf, schaffe Platz zum Wohnen und hol die Menschen her. Sie werden dir helfen."
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	v.add_child(h)
	var hint := Label.new()
	hint.theme_type_variation = "Small"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD
	hint.custom_minimum_size = Vector2(860, 0)
	var hs := func(_p = false): hint.text = _pad_kurz() if Eingabe.pad else "Laufen: [W] [A] [S] [D]  ·  Abbauen: [Leertaste] halten  ·  Springen: [Leertaste] tippen  ·  Aufheben: [F]  ·  Ansicht drehen: [Q] [E]  ·  Forschung: [T]  ·  Inventar & Handwerk: [Tab]  ·  Hallen: [Y]  ·  Hilfe: [F1]"
	hs.call()
	Eingabe.geraet.connect(hs)
	root.tree_exiting.connect(func(): Eingabe.geraet.disconnect(hs))
	v.add_child(hint)
	var b := Button.new()
	b.text = "An die Arbeit!"
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 44)
	b.pressed.connect(func(): story_panel.visible = false)
	v.add_child(b)
	_center(story_panel)


func _repair_list() -> String:
	var parts := []
	for r in Data.REPAIR:
		parts.append("   •  %d × %s" % [r[1], Data.item_name(r[0])])
	return "\n".join(parts)


func show_story_start() -> void:
	story_panel.visible = true


func _build_victory() -> void:
	var w := _window("Geschafft!", false)
	victory_panel = w[0]
	victory_panel.visible = false
	var v: VBoxContainer = w[1]
	var l := Label.new()
	l.text = "Die AURORA hebt ab und lässt den fremden Planeten hinter sich.\nKurs: Heimat."
	l.add_theme_font_size_override("font_size", 18)
	v.add_child(l)
	victory_stats = Label.new()
	victory_stats.theme_type_variation = "Small"
	victory_stats.add_theme_font_size_override("font_size", 15)
	v.add_child(victory_stats)
	var wei := Label.new()
	wei.text = "Der Weg nach Hause ist frei. Wenn du bleibst, warten neue Ziele:\nForschungssonden, die Raumstation MORGENROT und Forschung ohne Ende."
	wei.add_theme_color_override("font_color", Color(0.72, 0.9, 1.0))
	v.add_child(wei)
	var by := Label.new()
	by.text = "Ein Spiel von Alexander Horle · Rhineworks GMNG"
	by.add_theme_color_override("font_color", Color(1.0, 0.66, 0.28))
	v.add_child(by)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	var b1 := Button.new()
	b1.text = "Weiterspielen"
	b1.custom_minimum_size = Vector2(200, 44)
	b1.focus_mode = Control.FOCUS_NONE
	b1.pressed.connect(func():
		victory_panel.visible = false
		main.end_outro())
	h.add_child(b1)
	var b2 := Button.new()
	b2.text = "Hauptmenü"
	b2.custom_minimum_size = Vector2(200, 44)
	b2.focus_mode = Control.FOCUS_NONE
	b2.pressed.connect(func(): main.to_main_menu(true))
	h.add_child(b2)
	v.add_child(h)
	_center(victory_panel)


func show_victory() -> void:
	var w = main.world
	var circ: int = w.produced.get("circuit", 0)
	victory_stats.text = "Spielzeit: %s\nGebäude errichtet: %d\nSchaltkreise produziert: %d\nEisenplatten geschmolzen: %d" % [
		main.format_time(main.play_time), w.buildings.size() - 1, circ, w.produced.get("iron_plate", 0)]
	victory_panel.visible = true


func victory_visible() -> bool:
	return victory_panel.visible


func show_help(on: bool) -> void:
	help_panel.visible = on


func help_visible() -> bool:
	return help_panel.visible


func _build_tooltip() -> void:
	tip_panel = PanelContainer.new()
	tip_panel.add_theme_stylebox_override("panel", UITheme.box(Color(0.1, 0.095, 0.09, 0.9), Color(0.4, 0.34, 0.24), 1, 3, 6.0, 3))
	tip_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tip_label = Label.new()
	tip_label.add_theme_font_size_override("font_size", 14)
	tip_panel.add_child(tip_label)
	root.add_child(tip_panel)
	_build_kabel_anzeige()


func _on_track(title: String, artist: String) -> void:
	toast("♪  %s – %s" % [title, artist], Color(0.7, 0.82, 1.0))


func toast(t: String, col := Color.WHITE) -> void:
	msg_label.text = t
	msg_label.add_theme_color_override("font_color", col)
	msg_time = 3.0
	msg_label.modulate.a = 1.0


# ======================================================================
# Laufende Aktualisierung
# ======================================================================
func _process(delta: float) -> void:
	if main == null or main.world == null or not main.bereit:
		return
	_update_chat(delta)
	tier_win.auffrischen()
	if msg_time > 0.0:
		msg_time -= delta
		var hoch := 38.0 if Eingabe.pad and Eingabe.hinweise else 0.0       # Platz für die Knopfhilfen
		msg_label.offset_top = -132.0 - hoch
		msg_label.offset_bottom = -104.0 - hoch
		msg_label.modulate.a = clampf(msg_time, 0.0, 1.0)
	reach_cool -= delta
	fps_label.visible = Settings.show_fps
	_update_tip()
	_tafeln(delta)
	_kabel_anzeige()
	minimap_overlay.queue_redraw()
	minimap_timer -= delta
	_near_fill(1.5)
	if minimap_region.size.x == MINI_VIEW and near_tex != null:
		# Ausschnitt wandert flüssig mit der Figur
		var alt := minimap_region
		_calc_minimap_region()
		if alt != minimap_region:
			minimap_overlay.queue_redraw()
	if minimap_timer <= 0.0 and minimap_img != null:
		minimap_timer = 0.5
		_update_minimap()
	ui_timer -= delta
	if ui_timer <= 0.0:
		ui_timer = 0.15
		refresh(false)


func refresh(force: bool) -> void:
	var w = main.world
	var ps: Vector2 = w.power.total_stats()
	power_label.text = "%s / %s" % [_kw(ps.x), _kw(ps.y)]
	var sp: Vector3 = w.power.speicher_stats()
	if sp.y > 0.0:
		power_label.text += "  ·  Speicher %d %% %s" % [int(100.0 * sp.x / sp.y), "▲" if sp.z > 0.5 else ("▼" if sp.z < -0.5 else "")]
	power_bar.value = (ps.x / ps.y) if ps.y > 0.0 else 0.0
	var fill := Color(0.4, 0.9, 0.4) if ps.x <= ps.y else (Color(1.0, 0.8, 0.3) if sp.x > 0.0 else Color(1, 0.35, 0.3))
	power_bar.add_theme_stylebox_override("fill", UITheme.box(fill, Color(0, 0, 0, 0), 0, 2, 0.0))
	var l: float = w.daylight()
	var hour := int(fmod(w.time / w.DAY_LENGTH * 24.0 + 12.0, 24.0))
	time_label.text = "%s  %02d:00" % ["☀ Tag" if l > 0.6 else ("☾ Nacht" if l < 0.1 else "◐ Dämmerung"), hour]
	if w.hz.weather != "clear":
		time_label.text += "   ·   " + {"sandstorm": "≋ Sandsturm", "storm": "⚡ Gewitter", "rain": "☂ Regen", "meteors": "☄ Meteoriten"}.get(w.hz.weather, "")
	# Lebenspunkte
	if hp_bar != null:
		var sm: float = main.shield_max()
		var wund: bool = main.player_hp < main.MAX_HP - 0.5 or (sm > 0.0 and main.shield_hp < sm - 0.5)
		hp_bar.visible = wund
		hp_bar.get_parent().get_parent().visible = wund or jet_bar.visible
		hp_bar.value = main.player_hp / main.MAX_HP
		shield_bar.visible = sm > 0.0 and wund
		shield_bar.value = main.shield_hp / sm if sm > 0.0 else 0.0
	fps_label.text = "%d FPS" % Engine.get_frames_per_second()
	# Ziel
	if w.goals_done < Data.ziele.size():
		var g: Dictionary = Data.ziele[w.goals_done]
		var have: int = w.produced.get(g["item"], 0)
		goal_title.text = "ZIEL %d / %d" % [w.goals_done + 1, Data.ziele.size()]
		goal_label.text = g["text"].replace("AURORA", Data.schiff)
		goal_zahl.text = "%d / %d" % [mini(have, int(g["count"])), int(g["count"])]
		goal_bar.value = clampf(float(have) / float(g["count"]), 0.0, 1.0)
	else:
		goal_title.text = "ALLE ZIELE ERREICHT"
		goal_label.text = "Du bist ein Fabrik-Meister!"
		goal_zahl.text = ""
		goal_bar.value = 1.0
	if w.current_research != "":
		res_label.text = "Forschung: " + Data.TECHS[w.current_research]["name"]
		res_bar.value = w.research_progress(w.current_research)
	else:
		res_label.text = "Keine Forschung  [T]"
		res_bar.value = 0.0
	if research_win.visible:
		research_win.refresh()
	if main.ship != null:
		var pf: float = main.ship.progress_frac()
		ship_bar.value = pf
		ship_label.text = "AURORA  %d %%" % int(pf * 100)
		if w.heimat != null:
			ship_bar.value = w.heimat.prozent() / 100.0
			ship_label.text = "%s · %d Bew. [F10]" % [("Bewohnbar: %.1f %%" % w.heimat.prozent()).replace(".", ",") if w.heimat.planet == "" else w.heimat.planet, w.heimat.siedler.size()]
	if compass_label != null and main.view != null:
		var hd: String = main.view.heading()
		compass_label.text = "▲ %s  oben" % {"N": "Norden", "W": "Westen", "S": "Süden", "O": "Osten"}[hd]
	_refresh_hotbar()
	_prob_t -= 0.15
	if _prob_t <= 0.0 or force:
		_prob_t = 0.6
		_refresh_problems()
	_refresh_tasks(false)
	if inv_window.visible:
		_refresh_inventory(force)
	_refresh_building()


func _kw(v: float) -> String:
	if v >= 1000.0:
		return "%.1f MW" % (v / 1000.0)
	return "%d kW" % int(v)


## Rechtsklick auf einen Gegenstand schlägt ihn im Rezeptbuch nach
func _nachschlagen(b: Control, id: String) -> void:
	b.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT:
			toggle_buch(id))


func _refresh_inventory(force: bool) -> void:
	var w = main.world
	var sig := ""
	for k in Data.items:
		if w.inv_count(k) > 0:
			sig += "%s:%d," % [k, w.inv_count(k)]
	sig += "|" + ",".join(w.suit)
	if sig != inv_sig or force:
		var effects := []
		for i in Data.SUIT_SLOTS:
			var m: String = w.suit[i]
			suit_slots[i].icon = Gfx.icon(m) if m != "" else null
			suit_slots[i].tooltip_text = ("%s – %s\nKlick: ablegen" % [Data.item_name(m), Data.SUIT_MODULES[m]]) if m != "" else "Freier Modulplatz"
			if m != "":
				effects.append(Data.SUIT_MODULES[m].split(":")[0])
		suit_info.text = (" " + ", ".join(effects)) if not effects.is_empty() else " Keine Module angelegt"
		suit_info.tooltip_text = "\n".join(effects)
		inv_sig = sig
		for ch in inv_grid.get_children():
			ch.queue_free()
		var n := 0
		var da: Array = Data.items.keys().filter(func(q): return w.inv_count(q) > 0)
		da.sort_custom(func(q, r): return Data.rang(q) < Data.rang(r))
		for k in da:
			var c: int = w.inv_count(k)
			var b := slot(k, c, PLATZ)
			if Data.is_building(k) or Data.WEAPONS.has(k) or k == "copper_cable":
				b.set_meta("pad_item", k)
			if Data.is_building(k) or k == "copper_cable":
				b.pressed.connect(func():
					main.select_item(k)
					if k == "copper_cable" and main.kabel.an():
						inv_window.visible = false)        # gleich losziehen
				if k == "copper_cable":
					b.tooltip_text += "\nKlick: in die Hand nehmen und Stromkabel ziehen [C]\nZiehen: in die Schnellleiste legen"
				b.set_drag_forwarding(func(_p): return item_drag(k, b), Callable(), Callable())
			elif Data.WEAPONS.has(k):
				b.pressed.connect(func(): main.draw_weapon(k))
				b.set_drag_forwarding(func(_p): return item_drag(k, b), Callable(), Callable())
				b.tooltip_text += "\nKlick: ziehen/wegstecken [U] · Linksklick halten feuert"
			elif Data.SUIT_MODULES.has(k):
				b.pressed.connect(func(): main.equip(k); refresh(true))
				b.tooltip_text += "\n" + Data.SUIT_MODULES[k] + "\nKlick: anlegen"
			b.tooltip_text += "\nRechtsklick: im Rezeptbuch nachschlagen"
			_nachschlagen(b, k)
			b.set_meta("id", k)
			inv_grid.add_child(b)
			n += 1
		while n < SPALTEN * 9 or n % SPALTEN != 0:
			var e := slot("", 0, PLATZ)
			e.disabled = true
			inv_grid.add_child(e)
			n += 1
		_refresh_craft_rows()
	# Warteschlange
	var q: Array = main.craft_queue
	var auf: Array = main.auftraege()
	var qsig := "-"
	for e in auf:
		qsig += str(e[0]) + ","
	if qsig != queue_sig:
		queue_sig = qsig
		for ch in queue_box.get_children():
			ch.queue_free()
			queue_box.remove_child(ch)
		for i in mini(auf.size(), 12):
			queue_box.add_child(_auftrag_feld(i, auf[i][0]))
		queue_text.text = "" if auf.is_empty() else ("Controller: auf einen Auftrag gehen, um ihn abzubrechen" if Eingabe.pad else "In Arbeit – abbrechen: Klick 1 · Rechtsklick 5 · Umschalt + Klick alle")
	for i in queue_box.get_child_count():
		var qn: int = auf[i][1].size() * int(Data.recipes[auf[i][0]]["out"])
		queue_box.get_child(i).get_node("Count").text = _fmt(qn)
	if q.is_empty():
		queue_bar.value = 0.0
	else:
		queue_bar.value = 1.0 - float(q[0]["left"]) / float(q[0]["total"])


var kabel_leiste: CenterContainer
var kabel_zeile: Label
var kabel_maus: Control
var kabel_zahl: Label


func _build_kabel_anzeige() -> void:
	kabel_leiste = CenterContainer.new()
	kabel_leiste.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	kabel_leiste.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UITheme.box(Color(0.13, 0.09, 0.05, 0.94), Color(1.0, 0.62, 0.16), 2, 4, 8.0, 4))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	kabel_leiste.add_child(p)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(h)
	h.add_child(_kabel_bild(36))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(v)
	var t := Label.new()
	t.text = "Kabel ziehen"
	t.theme_type_variation = "Title"
	t.add_theme_font_size_override("font_size", 16)
	v.add_child(t)
	kabel_zeile = Label.new()
	kabel_zeile.add_theme_font_size_override("font_size", 14)
	v.add_child(kabel_zeile)
	kabel_leiste.visible = false
	root.add_child(kabel_leiste)
	# das Kupferkabel hängt am Mauszeiger
	kabel_maus = Control.new()
	kabel_maus.mouse_filter = Control.MOUSE_FILTER_IGNORE
	kabel_maus.add_child(_kabel_bild(40))
	kabel_zahl = Label.new()
	kabel_zahl.position = Vector2(0, 26)
	kabel_zahl.size = Vector2(40, 18)
	kabel_zahl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	kabel_zahl.add_theme_font_size_override("font_size", 14)
	kabel_zahl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	kabel_zahl.add_theme_constant_override("outline_size", 5)
	kabel_maus.add_child(kabel_zahl)
	kabel_maus.visible = false
	root.add_child(kabel_maus)


func _kabel_bild(g: int) -> TextureRect:
	var t := TextureRect.new()
	t.texture = Gfx.icon("copper_cable")
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(g, g)
	t.size = Vector2(g, g)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


## Solange Kabel gezogen werden: Hinweis über der Schnellleiste und das Kupferkabel am Mauszeiger
func _kabel_anzeige() -> void:
	var an: bool = main.kabel.an()
	kabel_leiste.visible = an
	kabel_maus.visible = an and not Eingabe.ueber_ui(root.get_viewport())
	if not an:
		return
	var hoch := 60.0 if Eingabe.pad else 0.0
	kabel_leiste.offset_top = -186.0 - hoch
	kabel_leiste.offset_bottom = -126.0 - hoch
	var n: int = main.world.inv_count("copper_cable")
	kabel_zahl.text = _fmt(n)
	kabel_zahl.add_theme_color_override("font_color", Color.WHITE if n > 0 else Color(1.0, 0.45, 0.35))
	var s := "Anfang anklicken: Mast oder Gebäude"
	if n <= 0:
		s = "Kein Kupferkabel dabei – im Handwerk [Tab] unter „Bauteile“ herstellen"
	elif main.kabel.haelt():
		s = "Anderes Ende anklicken – freier Boden setzt den nächsten Mast"
	if not Eingabe.pad:
		s += "   ·   " + ("Rechtsklick: loslassen" if main.kabel.haelt() else "Rechtsklick oder [Esc]: fertig")
	kabel_zeile.text = s
	var m: Vector2 = Eingabe.zeiger_pos(root.get_viewport())
	if crosshair != null and crosshair.visible:
		m = root.get_viewport().get_visible_rect().size * 0.5
	kabel_maus.position = m / Settings.ui_factor() + Vector2(-48, 12)


func _update_tip() -> void:
	var w = main.world
	# Maus über einem Fenster: keine Infos zu dem, was dahinter in der Welt liegt
	if Eingabe.ueber_ui(root.get_viewport()):
		tip_panel.visible = false
		return
	var t: Vector2i = main.hover_tile
	var txt := ""
	var b = w.building_at(t)
	if main.bau.an():
		pass
	elif main.kabel.an():
		txt = main.kabel.text()
	elif main.planer.an():
		txt = main.planer.text()
	elif main.selected != "":
		txt = "%s  ×%d" % [Data.item_name(main.selected), w.inv_count(main.selected)]
		if not Eingabe.pad:                    # beim Controller stehen die Knöpfe unten in der Leiste
			txt += "\n[R] drehen   [P] ablegen   [Esc] abbrechen"
		if main.note != "":
			txt += "\n" + main.note
	elif main.view.fp and main.view.fp_leer:
		pass                                   # Blick in den Himmel oder in die Ferne
	elif b != null:
		txt = Data.item_name(b.type)
		if b.type == "container":
			var e: int = clampi(main.view.ziel_ebene, 0, b.ebenen() - 1)
			var hk: String = b.haupt(e)
			txt += "\nEbene %d von %d: %s" % [e + 1, b.ebenen(), "leer" if hk == "" else "%d × %s" % [int(b.lager[e][hk]), Data.item_name(hk)]]
			if b.lager[e].size() > 1:
				txt += " und %d weitere" % (b.lager[e].size() - 1)
		var st := _status(b)
		if st[0] != "":
			txt += "\n" + st[0]
		if Data.is_inserter(b.type) and not Eingabe.pad:
			txt += "\n[R] drehen"
		var tk: Array = [] if Eingabe.pad else main.tank(b)
		if not tk.is_empty() and (Input.is_key_pressed(KEY_CTRL) or int(tk[0]) < maxi(5, int(tk[1]) / 2)):
			txt += "\n[Strg] + Klick: %s nachfüllen (%d von %d)" % ["Munition" if b.type == "gun_turret" else "Raketen" if b.type == "missile_turret" else "Brennstoff", tk[0], tk[1]]
	elif main.planer.geist_an(t) != null:
		var ge: Array = w.geister[main.planer.geist_an(t)]
		txt = "Vorgemerkt: %s\n%s · Rechtsklick entfernt" % [Data.item_name(ge[0]), "Baut sich, wenn du näher kommst" if w.inv_count(ge[0]) > 0 else "Es fehlt: %s" % Data.item_name(ge[0])]
	elif not w.hz.feature_at(t).is_empty():
		var f: Array = w.hz.feature_at(t)
		if f[0] == "wreck":
			txt = "Wrackteil der AURORA\nLinksklick: durchsuchen"
		else:
			var nd: Dictionary = w.hz.nests.get(f[1], {})
			txt = "Alien-Nest  (%d %%)\n%s" % [ceili(100.0 * float(nd.get("hp", 0.0)) / float(nd.get("max", 300.0))),
				"Linksklick halten: schießen, bis es platzt" if main.weapon != "" else "Zerstören: Waffe ziehen und Linksklick halten"]
	elif w.etage(t) != 0:
		pass
	elif w.is_water(t):
		txt = "Lava – zu heiß zum Betreten" if w.is_lava(t) else ("Eis – zugefrorener See, trägt dich" if w.is_frozen(t) else "Wasser")
	elif w.deco_at(t) != w.NO_DECO:
		var dv: int = w.deco_at(t)
		if Data.deco_is_busch(dv):
			var y: Dictionary = Data.deco_yield(dv)
			txt = "%s – Rechtsklick halten: %s" % [Data.deco_name(dv), ", ".join(y.keys().map(func(k): return Data.item_name(k)))]
		else:
			txt = ("Baum – Rechtsklick halten: Holz und Blätter" if Data.deco_is_tree(dv) else "Felsen – Rechtsklick halten: Stein")
	else:
		var rt: int = w.resource_type(t)
		if rt != 0:
			var how := "Rechtsklick halten: abbauen"
			if rt == Data.RES_OIL:
				how = "Ölquelle – mit einer Ölpumpe fördern"
			elif not Data.res_minable(rt, "hand"):
				how = "Nur mit dem Elektro-Bohrer abbaubar"
			txt = "%s: %d\n%s" % [Data.item_name(Data.RES_ITEM[rt]), w.resource_amount(t), how]
			var kr = w.hz.krater_bei(t)
			if kr != null:
				var z: int = int(w.hz.krater[kr]["z"])
				txt += "\nMeteoritenfeld – zerfällt unbenutzt in %d:%02d" % [z / 60, z % 60]
				if not Eingabe.pad:
					txt += "\n[Entf] sofort wegräumen"
	if main.selected != "" or main.planer.an() or main.kabel.an():
		var et: String = main.view.ebene_text(t)
		if et != "":
			txt += "\n" + et + ("" if Eingabe.pad or main.view.fp else "   [Bild ↑] [Bild ↓]")
	if not main.craft_queue.is_empty() and not inv_window.visible:
		txt += ("\n" if txt != "" else "") + "Handwerk: %s (%d)" % [Data.item_name(main.craft_queue[0]["rid"]), main.craft_queue.size()]
	tip_panel.visible = txt != ""
	tip_label.text = txt
	tip_panel.size = Vector2.ZERO
	var mpos: Vector2 = Eingabe.zeiger_pos(root.get_viewport())
	if crosshair != null and crosshair.visible:
		mpos = root.get_viewport().get_visible_rect().size * 0.5
	tip_panel.position = mpos / Settings.ui_factor() + Vector2(20, 18)

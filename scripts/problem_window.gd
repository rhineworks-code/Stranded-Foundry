extends PanelContainer
## Übersicht aller Störungen [O]: gleiche zusammengefasst, Dringendes zuerst. Klick zeigt den Weg dorthin.

const Diag := preload("res://scripts/diagnose.gd")
const T := 32.0

var main = null
var list: VBoxContainer
var head: Label
var empty: Label
var _sig := ""
var _t := 0.0
var _pick := {}              # Gruppe -> zuletzt gezeigte Maschine


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	add_child(v)
	var h := HBoxContainer.new()
	head = Label.new()
	head.text = "Störungen"
	head.theme_type_variation = "Title"
	head.add_theme_font_size_override("font_size", 22)
	head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(head)
	var tg := CheckButton.new()
	tg.text = "Zeichen über Maschinen"
	tg.focus_mode = Control.FOCUS_NONE
	tg.button_pressed = Settings.show_problems
	tg.toggled.connect(func(on: bool):
		Settings.show_problems = on
		Settings.save_settings())
	h.add_child(tg)
	var x := Button.new()
	x.text = "✕"
	x.focus_mode = Control.FOCUS_NONE
	x.custom_minimum_size = Vector2(30, 28)
	x.pressed.connect(func(): visible = false)
	h.add_child(x)
	v.add_child(h)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(640, 420)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list = VBoxContainer.new()
	list.add_theme_constant_override("separation", 4)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(list)
	v.add_child(sc)
	empty = Label.new()
	empty.text = "Alles läuft. Keine Maschine meldet eine Störung."
	empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	empty.custom_minimum_size = Vector2(0, 120)
	empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var hint := Label.new()
	hint.theme_type_variation = "Small"
	hint.text = "Klick auf eine Zeile zeigt dir den Weg zur nächsten betroffenen Maschine, jeder weitere Klick zur folgenden."
	v.add_child(hint)
	v.add_child(empty)


func _process(delta: float) -> void:
	if not visible:
		return
	_t -= delta
	if _t <= 0.0:
		_t = 0.5
		refresh()


func refresh() -> void:
	var g: Array = main.diag.groups()
	var me: Vector2 = main.player_pos
	var sig := ""
	for e in g:
		e["list"].sort_custom(func(a, b): return a.center_px().distance_squared_to(me) < b.center_px().distance_squared_to(me))
		sig += "%s%s%s%d|%s|%d;" % [e["type"], e["kind"], e["item"], e["list"].size(), e["text"] if e["list"].size() == 1 else "", int(e["list"][0].center_px().distance_to(me) / 160.0)]
	empty.visible = g.is_empty()
	list.get_parent().visible = not g.is_empty()
	if sig == _sig:
		return
	_sig = sig
	for c in list.get_children():
		c.queue_free()
	for e in g:
		list.add_child(_row(e))


func _row(e: Dictionary) -> Control:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 58)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var h := HBoxContainer.new()
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
	h.add_theme_constant_override("separation", 12)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	var ic := TextureRect.new()
	ic.texture = Gfx.icon(e["type"])
	ic.custom_minimum_size = Vector2(44, 44)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(ic)
	var bg := Zeichen.new()
	bg.data = e
	bg.custom_minimum_size = Vector2(48, 46)
	h.add_child(bg)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var n: int = e["list"].size()
	var l1 := Label.new()
	l1.text = ("%d × %s" % [n, Data.item_name(e["type"])]) if n > 1 else Data.item_name(e["type"])
	l1.add_theme_font_size_override("font_size", 16)
	v.add_child(l1)
	var l2 := Label.new()
	l2.text = e["text"]
	l2.theme_type_variation = "Small"
	l2.add_theme_color_override("font_color", Diag.color(e["kind"]).lightened(0.25))
	l2.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(l2)
	h.add_child(v)
	var d := Label.new()
	d.theme_type_variation = "Small"
	d.text = main.ui.MarkerHud._dist(e["list"][0].center_px().distance_to(main.player_pos) / T)
	d.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(d)
	b.pressed.connect(_show.bind(e))
	return b


## Nächste Maschine dieser Zeile zeigen: Wegweiser und Rahmen in der Welt
func _show(e: Dictionary) -> void:
	var key := "%s|%s|%s" % [e["type"], e["kind"], e["item"]]
	var l: Array = e["list"].filter(func(b): return main.world.buildings.has(b))
	if l.is_empty():
		return
	var i := (int(_pick.get(key, -1)) + 1) % l.size()
	_pick[key] = i
	main.show_spot(l[i], str(e["text"]))


class Zeichen extends "res://scripts/problem_hud.gd":
	var data := {}

	func _ready() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE
		_font = get_theme_default_font()

	func _process(_d: float) -> void:
		pass

	func _draw() -> void:
		badge(size * 0.5 - Vector2(0, 3), data, 0.84, 1.0)

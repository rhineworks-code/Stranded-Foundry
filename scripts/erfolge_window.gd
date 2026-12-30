extends PanelContainer
## Fenster „Erfolge“ [F7]: alle Erfolge mit Stand in dieser Welt.

const Erfolge := preload("res://scripts/erfolge.gd")

var main = null
var _titel: Label
var _gitter: GridContainer
var _t := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	add_child(v)
	var kopf := HBoxContainer.new()
	_titel = Label.new()
	_titel.theme_type_variation = "Title"
	_titel.add_theme_font_size_override("font_size", 22)
	_titel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kopf.add_child(_titel)
	var x := Button.new()
	x.text = "✕"
	x.focus_mode = Control.FOCUS_NONE
	x.custom_minimum_size = Vector2(30, 28)
	x.pressed.connect(func(): visible = false)
	kopf.add_child(x)
	v.add_child(kopf)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(900, 500)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	_gitter = GridContainer.new()
	_gitter.columns = 3
	_gitter.add_theme_constant_override("h_separation", 8)
	_gitter.add_theme_constant_override("v_separation", 8)
	sc.add_child(_gitter)


func oeffnen() -> void:
	visible = true
	refresh()


func _process(dt: float) -> void:
	if not visible:
		return
	_t -= dt
	if _t <= 0.0:
		refresh()


func refresh() -> void:
	_t = 2.0
	var er = main.erfolge
	_titel.text = "Erfolge   %d / %d" % [er.hat.size(), Erfolge.sichtbar(er.hat).size()]
	for c in _gitter.get_children():
		_gitter.remove_child(c)
		c.queue_free()
	var l: Array = Erfolge.sichtbar(er.hat)
	l.sort_custom(func(a, b): return er.hat.has(a[0]) and not er.hat.has(b[0]))
	for e in l:
		_gitter.add_child(karte(e, er))


func karte(e: Array, er) -> Control:
	var da: bool = er.hat.has(e[0])
	var p := PanelContainer.new()
	p.theme_type_variation = "Inner"
	p.custom_minimum_size = Vector2(288, 74)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	p.add_child(h)
	var b := TextureRect.new()
	b.texture = Gfx.icon(e[3])
	b.custom_minimum_size = Vector2(48, 48)
	b.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	b.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	b.modulate = Color.WHITE if da else Color(0.25, 0.25, 0.27)
	h.add_child(b)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 1)
	h.add_child(v)
	var n := Label.new()
	n.text = e[1]
	n.theme_type_variation = "Title"
	n.add_theme_font_size_override("font_size", 14)
	n.add_theme_color_override("font_color", Color(1.0, 0.82, 0.35) if da else Color(0.75, 0.73, 0.7))
	v.add_child(n)
	var t := Label.new()
	t.text = e[2]
	t.theme_type_variation = "Small"
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(t)
	var soll: int = Erfolge.soll(e)
	if da:
		var d := Time.get_datetime_dict_from_unix_time(int(er.hat[e[0]]))
		p.tooltip_text = "Geschafft am %02d.%02d.%04d" % [d["day"], d["month"], d["year"]]
	elif soll > 1:
		var ist: int = mini(er.stand(e[0]), soll)
		var r := ProgressBar.new()
		r.custom_minimum_size = Vector2(0, 5)
		r.show_percentage = false
		r.max_value = soll
		r.value = ist
		v.add_child(r)
		p.tooltip_text = "%d von %d" % [ist, soll]
	return p

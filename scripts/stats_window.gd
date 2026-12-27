extends PanelContainer
## Statistik: Produktion pro Minute je Gegenstand, Verlauf als Diagramm, Strom-Angebot/-Bedarf.

const RANGES := [["1 Min", 60.0], ["10 Min", 600.0], ["1 Std", 3600.0]]
var main = null
var range_i := 1
var sel := ""
var list: VBoxContainer
var chart: Control
var power_chart: Control
var title_lbl: Label
var env_lbl: Label
var range_btns := []
var _t := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	add_child(v)
	var head := HBoxContainer.new()
	var t := Label.new()
	t.text = "Statistik"
	t.theme_type_variation = "Title"
	t.add_theme_font_size_override("font_size", 22)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	for i in RANGES.size():
		var b := Button.new()
		b.text = RANGES[i][0]
		b.toggle_mode = true
		b.set_meta("pad_reiter", "statistik")
		b.focus_mode = Control.FOCUS_NONE
		var ii := i
		b.pressed.connect(func(): _set_range(ii))
		head.add_child(b)
		range_btns.append(b)
	var x := Button.new()
	x.text = "✕"
	x.focus_mode = Control.FOCUS_NONE
	x.custom_minimum_size = Vector2(30, 28)
	x.pressed.connect(func(): visible = false)
	head.add_child(x)
	v.add_child(head)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	v.add_child(h)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(330, 430)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var lp := PanelContainer.new()
	lp.theme_type_variation = "Inner"
	lp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list = VBoxContainer.new()
	list.add_theme_constant_override("separation", 2)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lp.add_child(list)
	sc.add_child(lp)
	h.add_child(sc)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 6)
	h.add_child(rv)
	title_lbl = Label.new()
	title_lbl.add_theme_font_size_override("font_size", 15)
	rv.add_child(title_lbl)
	chart = Control.new()
	chart.custom_minimum_size = Vector2(440, 220)
	chart.draw.connect(_draw_item_chart)
	rv.add_child(chart)
	var pl := Label.new()
	pl.text = "Strom: Angebot (gelb) / Bedarf (rot)"
	pl.add_theme_font_size_override("font_size", 15)
	rv.add_child(pl)
	power_chart = Control.new()
	power_chart.custom_minimum_size = Vector2(440, 160)
	power_chart.draw.connect(_draw_power_chart)
	rv.add_child(power_chart)
	env_lbl = Label.new()
	env_lbl.theme_type_variation = "Small"
	env_lbl.add_theme_font_size_override("font_size", 14)
	rv.add_child(env_lbl)
	_set_range(1)


func _set_range(i: int) -> void:
	range_i = i
	for k in range_btns.size():
		range_btns[k].set_pressed_no_signal(k == i)
	refresh()


func _process(delta: float) -> void:
	if not visible:
		return
	_t -= delta
	if _t <= 0.0:
		_t = 1.0
		refresh()


func refresh() -> void:
	if main == null or list == null:
		return
	var w = main.world
	var win: float = RANGES[range_i][1]
	var rows := []
	for item in w.stats:
		var r: float = w.stat_rate(item, win)
		if r > 0.001:
			rows.append([item, r])
	rows.sort_custom(func(a, b): return a[1] > b[1])
	for ch in list.get_children():
		ch.queue_free()
	if rows.is_empty():
		var l := Label.new()
		l.text = "Noch keine Produktion in diesem Zeitraum."
		l.theme_type_variation = "Small"
		list.add_child(l)
	var mx: float = rows[0][1] if not rows.is_empty() else 1.0
	if sel == "" or not w.stats.has(sel):
		sel = rows[0][0] if not rows.is_empty() else ""
	for r in rows:
		list.add_child(_row(r[0], r[1], mx))
	title_lbl.text = "%s – pro Minute" % Data.item_name(sel) if sel != "" else "Verlauf"
	chart.queue_redraw()
	power_chart.queue_redraw()
	var hz = w.hz
	var pol := 0.0
	for v in hz.pollution:
		pol += v
	var txt := "Smog gesamt: %d  ·  Wetter: %s" % [int(pol), hz.WEATHER_NAMES[hz.weather]]
	if hz.hostile():
		txt += "\nEvolution der Kreaturen: %d %%  ·  bekannte Nester: %d  ·  Kreaturen unterwegs: %d" % [int(hz.evolution * 100.0), hz.nests.size(), hz.creatures.size()]
	var sp: Vector3 = w.power.speicher_stats()
	if sp.y > 0.0:
		txt += "\nStromspeicher: %.1f von %.0f MJ, %s" % [sp.x / 1000.0, sp.y / 1000.0, "laden mit %d kW" % int(sp.z) if sp.z > 0.5 else ("geben %d kW ab" % int(-sp.z) if sp.z < -0.5 else "in Bereitschaft")]
	txt += "\nWrackteile durchsucht: %d" % hz.wrecks_opened.size()
	env_lbl.text = txt


func _row(item: String, rate: float, mx: float) -> Control:
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 30)
	b.pressed.connect(func():
		sel = item
		refresh())
	var h := HBoxContainer.new()
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 6)
	b.add_child(h)
	var ic := TextureRect.new()
	ic.texture = Gfx.icon(item)
	ic.custom_minimum_size = Vector2(24, 24)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(ic)
	var nm := Label.new()
	nm.text = Data.item_name(item)
	nm.custom_minimum_size = Vector2(130, 0)
	nm.clip_text = true
	nm.add_theme_font_size_override("font_size", 13)
	if item == sel:
		nm.add_theme_color_override("font_color", Color(1, 0.8, 0.4))
	h.add_child(nm)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.max_value = 1.0
	bar.value = rate / maxf(mx, 0.001)
	bar.custom_minimum_size = Vector2(70, 8)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(bar)
	var rl := Label.new()
	rl.text = ("%.1f" % rate) if rate < 10.0 else str(int(round(rate)))
	rl.custom_minimum_size = Vector2(54, 0)
	rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	rl.add_theme_font_size_override("font_size", 13)
	h.add_child(rl)
	return b


func _series(item: String) -> PackedFloat32Array:
	var w = main.world
	var win: float = RANGES[range_i][1]
	var buckets := int(win / w.STAT_BUCKET)
	var n := mini(60, buckets)
	var per := maxi(1, buckets / n)
	return w.stat_series(item, n, per)


func _frame(c: Control) -> Rect2:
	var r := Rect2(Vector2(36, 6), c.size - Vector2(44, 26))
	c.draw_rect(Rect2(Vector2.ZERO, c.size), Color(0, 0, 0, 0.25))
	for i in 5:
		var y := r.position.y + r.size.y * i / 4.0
		c.draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), Color(1, 1, 1, 0.07))
	return r


func _plot(c: Control, r: Rect2, s: PackedFloat32Array, mx: float, col: Color, fill: bool) -> void:
	if s.size() < 2:
		return
	var pts := PackedVector2Array()
	for i in s.size():
		pts.append(Vector2(r.position.x + r.size.x * i / float(s.size() - 1), r.end.y - r.size.y * clampf(s[i] / mx, 0.0, 1.0)))
	if fill:
		var poly := pts.duplicate()
		poly.append(Vector2(r.end.x, r.end.y))
		poly.append(Vector2(r.position.x, r.end.y))
		c.draw_colored_polygon(poly, Color(col, 0.18))
	c.draw_polyline(pts, col, 2.0, true)


func _labels(c: Control, r: Rect2, mx: float, unit: String) -> void:
	var f := c.get_theme_default_font()
	c.draw_string(f, Vector2(2, r.position.y + 10), _fmt(mx), HORIZONTAL_ALIGNMENT_LEFT, 34, 11, Color(1, 1, 1, 0.6))
	c.draw_string(f, Vector2(2, r.end.y), "0", HORIZONTAL_ALIGNMENT_LEFT, 34, 11, Color(1, 1, 1, 0.6))
	c.draw_string(f, Vector2(r.position.x, c.size.y - 4), "−" + RANGES[range_i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 1, 1, 0.5))
	c.draw_string(f, Vector2(r.end.x - 40, c.size.y - 4), "jetzt  " + unit, HORIZONTAL_ALIGNMENT_RIGHT, 60, 11, Color(1, 1, 1, 0.5))


func _fmt(v: float) -> String:
	return ("%.1f" % v) if v < 10.0 else str(int(round(v)))


func _draw_item_chart() -> void:
	var r := _frame(chart)
	if main == null or sel == "":
		return
	var w = main.world
	var s := _series(sel)
	var per_bucket_min: float = 60.0 / (w.STAT_BUCKET * float(maxi(1, int(RANGES[range_i][1] / w.STAT_BUCKET) / s.size())))
	for i in s.size():
		s[i] *= per_bucket_min
	var mx := 1.0
	for v in s:
		mx = maxf(mx, v)
	_plot(chart, r, s, mx * 1.1, Color(1.0, 0.7, 0.25), true)
	_labels(chart, r, mx * 1.1, "/min")


func _draw_power_chart() -> void:
	var r := _frame(power_chart)
	if main == null:
		return
	var sup := _series("#supply")
	var dem := _series("#demand")
	var mx := 10.0
	for v in sup:
		mx = maxf(mx, v)
	for v in dem:
		mx = maxf(mx, v)
	_plot(power_chart, r, sup, mx * 1.1, Color(1.0, 0.85, 0.2), true)
	_plot(power_chart, r, dem, mx * 1.1, Color(1.0, 0.35, 0.3), false)
	_labels(power_chart, r, mx * 1.1, "kW")

extends PanelContainer
## Forschungsfenster: Technologiebaum in 4 Stufen, aktuelle Forschung, Tempo-Übersicht.

var main = null
var cards := {}            # tech -> {btn, bar, lock, cost}
var cur_icon: TextureRect
var cur_name: Label
var cur_bar: ProgressBar
var cur_info: Label
var speed_info: Label
var queue_row: HBoxContainer
var roll: ScrollContainer
var _qsig := "?"
var _sig := ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	add_child(v)
	var head := HBoxContainer.new()
	var t := Label.new()
	t.text = "Forschung"
	t.theme_type_variation = "Title"
	t.add_theme_font_size_override("font_size", 22)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	var x := Button.new()
	x.text = "✕"
	x.focus_mode = Control.FOCUS_NONE
	x.custom_minimum_size = Vector2(30, 28)
	x.pressed.connect(func(): visible = false)
	head.add_child(x)
	v.add_child(head)

	# Aktuelle Forschung
	var cp := PanelContainer.new()
	cp.theme_type_variation = "Inner"
	var ch := HBoxContainer.new()
	ch.add_theme_constant_override("separation", 12)
	cp.add_child(ch)
	cur_icon = TextureRect.new()
	cur_icon.custom_minimum_size = Vector2(56, 56)
	cur_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cur_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ch.add_child(cur_icon)
	var cv := VBoxContainer.new()
	cv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cur_name = Label.new()
	cur_name.theme_type_variation = "Title"
	cur_name.add_theme_font_size_override("font_size", 17)
	cv.add_child(cur_name)
	cur_bar = ProgressBar.new()
	cur_bar.custom_minimum_size = Vector2(0, 12)
	cur_bar.show_percentage = false
	cur_bar.max_value = 1.0
	cv.add_child(cur_bar)
	cur_info = Label.new()
	cur_info.theme_type_variation = "Small"
	cv.add_child(cur_info)
	ch.add_child(cv)
	speed_info = Label.new()
	speed_info.theme_type_variation = "Small"
	speed_info.custom_minimum_size = Vector2(360, 0)
	speed_info.autowrap_mode = TextServer.AUTOWRAP_WORD
	ch.add_child(speed_info)
	v.add_child(cp)

	# Warteschlange
	queue_row = HBoxContainer.new()
	queue_row.add_theme_constant_override("separation", 4)
	queue_row.custom_minimum_size = Vector2(0, 40)
	v.add_child(queue_row)

	# Baum
	var tree := HBoxContainer.new()
	tree.add_theme_constant_override("separation", 14)
	roll = ScrollContainer.new()
	roll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	roll.add_child(tree)
	v.add_child(roll)
	var col: VBoxContainer = null
	for tier in [1, 2, 3, 4]:
		if tier != 4:
			col = VBoxContainer.new()
			col.add_theme_constant_override("separation", 6)
		else:
			col.add_child(Control.new())
		var tl := Label.new()
		tl.text = Data.TIER_NAMES[tier].to_upper()
		tl.theme_type_variation = "Title"
		tl.add_theme_font_size_override("font_size", 13)
		col.add_child(tl)
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 6)
		grid.add_theme_constant_override("v_separation", 6)
		col.add_child(grid)
		for id in Data.TECHS:
			if Data.TECHS[id]["tier"] == tier:
				grid.add_child(_card(id))
		if tier != 3:
			tree.add_child(col)
	var hint := Label.new()
	hint.theme_type_variation = "Small"
	hint.text = "Klick auf eine Technologie startet die Forschung oder stellt sie hinten an, samt fehlender Voraussetzungen. Noch ein Klick nimmt sie heraus. Labore brauchen Strom und die angezeigten Forschungspakete.   Schneller forschen: mehr Labore · Forschungstempo-Technologien · Geschwindigkeitsmodule im Labor · reparierter Bordcomputer (ab 50 % Schiff)"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD
	hint.custom_minimum_size = Vector2(1100, 0)
	v.add_child(hint)


static func tech_icon(id: String) -> Texture2D:
	var t: Dictionary = Data.TECHS[id]
	if not t["unlocks"].is_empty():
		return Gfx.icon(t["unlocks"][0]) if Gfx.icon(t["unlocks"][0]) != null else Gfx.icon("iron_plate")
	var b: Dictionary = t.get("bonus", {})
	if b.has("research"):
		return Gfx.icon("lab")
	if b.has("mining"):
		return Gfx.icon("electric_drill")
	if b.has("teleport"):
		return Gfx.icon("teleport_belt")
	if b.has("hand"):
		return Gfx.icon("bulk_inserter")
	return Gfx.icon("inserter")


func _card(id: String) -> Control:
	var t: Dictionary = Data.TECHS[id]
	var b := Button.new()
	b.theme_type_variation = "Slot"
	b.custom_minimum_size = Vector2(230, 54)
	b.focus_mode = Control.FOCUS_NONE
	b.toggle_mode = true
	b.pressed.connect(func(): _select(id))
	var h := HBoxContainer.new()
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 6
	h.offset_right = -6
	h.offset_top = 4
	h.offset_bottom = -4
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 8)
	var ic := TextureRect.new()
	ic.texture = tech_icon(id)
	ic.custom_minimum_size = Vector2(40, 40)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(ic)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 1)
	var n := Label.new()
	n.text = t["name"]
	n.add_theme_font_size_override("font_size", 13)
	n.clip_text = true
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(n)
	var cost := HBoxContainer.new()
	cost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cost.add_theme_constant_override("separation", 1)
	var cl := Label.new()
	cl.text = "%d ×" % t["cost"]
	cl.add_theme_font_size_override("font_size", 12)
	cl.add_theme_color_override("font_color", Color(0.8, 0.78, 0.72))
	cl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cost.add_child(cl)
	for p in t["packs"]:
		var pi := TextureRect.new()
		pi.texture = Gfx.icon(p)
		pi.custom_minimum_size = Vector2(16, 16)
		pi.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pi.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pi.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cost.add_child(pi)
	v.add_child(cost)
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(0, 5)
	bar.show_percentage = false
	bar.max_value = 1.0
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(bar)
	h.add_child(v)
	var lock := TextureRect.new()
	lock.texture = Gfx.lock
	lock.custom_minimum_size = Vector2(16, 16)
	lock.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	lock.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	lock.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	lock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(lock)
	var check := Label.new()
	check.text = "✔"
	check.add_theme_color_override("font_color", Color(0.45, 1.0, 0.45))
	check.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	check.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(check)
	b.add_child(h)
	# Tooltip
	var un := []
	for r in t["unlocks"]:
		un.append(Data.recipe_name(r))
	var pre := []
	for p in t["pre"]:
		pre.append(Data.TECHS[p]["name"])
	var tip: String = t["name"] + "\n" + t["desc"]
	if not un.is_empty():
		tip += "\n\nSchaltet frei: " + ", ".join(un)
	if not pre.is_empty():
		tip += "\nVoraussetzung: " + ", ".join(pre)
	var names := []
	for p in t["packs"]:
		names.append(Data.item_name(p))
	tip += "\n\nKosten: %d Einheiten à (%s), je %.0f s" % [t["cost"], " + ".join(names), t["time"]]
	b.tooltip_text = tip
	var nr := Label.new()
	nr.add_theme_font_size_override("font_size", 14)
	nr.add_theme_color_override("font_color", Color(0.55, 0.85, 1.0))
	nr.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	nr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(nr)
	cards[id] = {"nr": nr, "btn": b, "bar": bar, "lock": lock, "check": check, "name": n}
	return b


func _select(id: String) -> void:
	var w = main.world
	var n: String = Data.TECHS[id]["name"]
	if w.researched.has(id):
		main.ui.toast("Bereits erforscht", Color(0.6, 1, 0.6))
	elif id == w.current_research or id in w.research_queue:
		Net.request("research", [id, "weg"])
		main.ui.toast("Aus der Warteschlange genommen: " + n, Color(1, 0.8, 0.5))
	else:
		var davor: Array = w.kette(id).slice(0, -1).filter(func(t): return t != w.current_research and not t in w.research_queue)
		var los: bool = w.current_research == ""
		Net.request("research", [id])
		if not davor.is_empty():
			main.ui.toast("Eingereiht: %s, vorher noch %s" % [n, ", ".join(davor.map(func(t): return Data.TECHS[t]["name"]))], Color(0.6, 0.85, 1))
		else:
			main.ui.toast(("Forschung gestartet: " if los else "Eingereiht: ") + n, Color(0.6, 0.85, 1))
	refresh()


func _schlange() -> void:
	var w = main.world
	var sig := "%s|%s" % [w.current_research, ",".join(w.research_queue)]
	if sig == _qsig:
		return
	_qsig = sig
	for c in queue_row.get_children():
		queue_row.remove_child(c)
		c.queue_free()
	var l := Label.new()
	l.theme_type_variation = "Small"
	l.text = "Danach:" if not w.research_queue.is_empty() else "Warteschlange leer – klick mehrere Technologien an, sie werden der Reihe nach erforscht."
	l.custom_minimum_size = Vector2(60, 0)
	queue_row.add_child(l)
	var i := 0
	for id in w.research_queue:
		if i >= 20:
			var m := Label.new()
			m.text = "+ %d" % (w.research_queue.size() - i)
			queue_row.add_child(m)
			break
		i += 1
		var b := Button.new()
		b.theme_type_variation = "Slot"
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(40, 40)
		b.expand_icon = true
		b.icon = tech_icon(id)
		b.tooltip_text = "%d. %s\nKlick: als Nächstes erforschen\nRechtsklick: herausnehmen" % [i, Data.TECHS[id]["name"]]
		b.pressed.connect(func():
			Net.request("research", [id, "vor"])
			refresh())
		b.gui_input.connect(func(ev):
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT:
				Net.request("research", [id, "weg"])
				refresh())
		queue_row.add_child(b)


func refresh() -> void:
	if main == null or not visible:
		return
	var w = main.world
	# der Baum rollt, wenn er höher ist als der Bildschirm
	var frei: float = get_viewport_rect().size.y / Settings.ui_factor() - 300.0
	var hoch := minf(roll.get_child(0).get_combined_minimum_size().y, maxf(300.0, frei))
	if absf(roll.custom_minimum_size.y - hoch) > 1.0:
		roll.custom_minimum_size.y = hoch
	_schlange()
	for id in cards:
		var c: Dictionary = cards[id]
		var platz: int = w.research_queue.find(id)
		c["nr"].text = str(platz + 1) if platz >= 0 else ""
		var done: bool = w.researched.has(id)
		var avail: bool = w.tech_available(id)
		c["btn"].set_pressed_no_signal(w.current_research == id)
		c["bar"].value = 1.0 if done else w.research_progress(id)
		c["lock"].visible = not done and not avail
		c["check"].visible = done
		if done:
			c["btn"].modulate = Color(0.75, 1.0, 0.75)
		elif avail:
			c["btn"].modulate = Color.WHITE
		else:
			c["btn"].modulate = Color(0.55, 0.53, 0.5)
	var cur: String = w.current_research
	if cur == "":
		cur_icon.texture = Gfx.icon("lab")
		cur_name.text = "Keine Forschung aktiv – wähle unten eine Technologie"
		cur_bar.value = 0.0
		cur_info.text = ""
	else:
		var t: Dictionary = Data.TECHS[cur]
		cur_icon.texture = tech_icon(cur)
		cur_name.text = t["name"]
		cur_bar.value = w.research_progress(cur)
		var eta := _eta(cur)
		cur_info.text = "%d / %d Einheiten%s" % [w.research_units.get(cur, 0), t["cost"], ("   ·   noch ca. " + eta) if eta != "" else ""]
	speed_info.text = _speed_text()


func _labs() -> Array:
	var r := []
	for b in main.world.buildings:
		if b.type == "lab":
			r.append(b)
	return r


func _eta(id: String) -> String:
	var labs := _labs()
	var rate := 0.0
	for l in labs:
		if l.working:
			rate += l.speed_factor() / float(Data.TECHS[id]["time"])
	if rate <= 0.0:
		return ""
	var left: float = float(Data.TECHS[id]["cost"] - main.world.research_units.get(id, 0)) / rate
	var s := int(left)
	return "%d:%02d min" % [s / 60, s % 60]


func _speed_text() -> String:
	var w = main.world
	var labs := _labs()
	var active := 0
	var mods := 0
	for l in labs:
		if l.working:
			active += 1
		if l.m_tempo > 1.0:
			mods += 1
	var parts := ["Grundtempo 100 %"]
	if w.bonus("research") > 0.0:
		parts.append("Technologien +%d %%" % int(w.bonus("research") * 100))
	if w.ship_bonus() > 0.0:
		parts.append("Bordcomputer +%d %%" % int(w.ship_bonus() * 100))
	return "Forschungstempo je Labor: %d %%\n(%s)\nLabore: %d (aktiv: %d)  ·  mit schnelleren Modulen: %d" % [
		int(w.research_speed() * 100), ", ".join(parts), labs.size(), active, mods]

extends PanelContainer
## Fenster „Fernverkehr“ [F4]: alle Züge, LKW und Drohnen mit Fahrplan.

const Fern := preload("res://scripts/fern/fern.gd")

var main = null
var ui = null
var _liste: VBoxContainer
var _rechts: VBoxContainer
var _sig := ""
var _akt := 0                      # Nummer des gewählten Fahrzeugs
var _t := 0.0
var _st_txt: Label
var _ware: HFlowContainer
var _zeilen := {}                  # Nummer -> Textzeile in der Liste


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	add_child(v)
	var kopf := HBoxContainer.new()
	var t := _label("Fernverkehr", "Title", 22)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kopf.add_child(t)
	kopf.add_child(_knopf("✕", func(): visible = false, Vector2(30, 28)))
	v.add_child(kopf)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	v.add_child(h)
	var ip := PanelContainer.new()
	ip.theme_type_variation = "Inner"
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(360, 470)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_liste = VBoxContainer.new()
	_liste.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_liste.add_theme_constant_override("separation", 3)
	sc.add_child(_liste)
	ip.add_child(sc)
	h.add_child(ip)
	var rs := ScrollContainer.new()
	rs.custom_minimum_size = Vector2(500, 470)
	rs.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_rechts = VBoxContainer.new()
	_rechts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rechts.add_theme_constant_override("separation", 7)
	rs.add_child(_rechts)
	h.add_child(rs)


static func _label(t: String, art := "", gr := 0) -> Label:
	var l := Label.new()
	l.text = t
	if art != "":
		l.theme_type_variation = art
	if gr > 0:
		l.add_theme_font_size_override("font_size", gr)
	return l


func _knopf(t: String, f: Callable, sz := Vector2.ZERO) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = sz
	b.add_theme_font_size_override("font_size", 14)
	b.pressed.connect(func(): f.call())
	return b


func oeffnen(id := 0) -> void:
	visible = true
	if id > 0:
		_akt = id
	_sig = ""
	_neu()


func _process(dt: float) -> void:
	if not visible or main == null:
		return
	_t -= dt
	if _t <= 0.0:
		_t = 0.3
		_neu()


func _neu() -> void:
	var F = main.world.fern
	if F.finde(_akt).is_empty() and not F.fz.is_empty():
		_akt = F.fz[0]["id"]
	var sig := "%d|" % _akt
	for f in F.fz:
		sig += "%d %s %s %d %s;" % [f["id"], f["name"], f["an"], f["wagen"], str(f["plan"]) if f["id"] == _akt else ""]
	for b in main.world.fernorte:
		sig += b.name_ + str(b.beladen)
	sig += str(main.world.inv_count("rail_wagon"))
	if sig != _sig:
		_sig = sig
		_bauen()
	# laufende Angaben ohne Neuaufbau
	for f in F.fz:
		if _zeilen.has(f["id"]):
			_zeilen[f["id"]].text = f["txt"]
	var a: Dictionary = F.finde(_akt)
	if not a.is_empty() and _st_txt != null:
		_st_txt.text = a["txt"] + "\nLadung: %d / %d" % [Fern.summe(a), F.cap(a)]
		var ws := str(a["cargo"])
		if _ware.get_meta("s", "") != ws:
			_ware.set_meta("s", ws)
			for c in _ware.get_children():
				c.queue_free()
			for k in a["cargo"]:
				_ware.add_child(ui.slot(k, int(a["cargo"][k]), 44))


func _bauen() -> void:
	var F = main.world.fern
	_zeilen = {}
	for c in _liste.get_children():
		_liste.remove_child(c)
		c.queue_free()
	for c in _rechts.get_children():
		_rechts.remove_child(c)
		c.queue_free()
	_st_txt = null
	for art in ["zug", "lkw", "drohne"]:
		var l: Array = F.fz.filter(func(f): return f["art"] == art)
		if l.is_empty():
			continue
		_liste.add_child(_label({"zug": "Züge", "lkw": "LKW", "drohne": "Drohnen"}[art], "Title", 14))
		for f in l:
			var b := Button.new()
			b.toggle_mode = true
			b.focus_mode = Control.FOCUS_NONE
			b.set_pressed_no_signal(f["id"] == _akt)
			b.custom_minimum_size = Vector2(0, 50)
			b.icon = Gfx.icon(Fern.ITEM[art])
			b.expand_icon = true
			b.pressed.connect(func():
				_akt = f["id"]
				_sig = ""
				_neu())
			var vb := VBoxContainer.new()
			vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			vb.offset_left = 54
			vb.alignment = BoxContainer.ALIGNMENT_CENTER
			vb.add_theme_constant_override("separation", -2)
			vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
			vb.add_child(_label(f["name"] + ("" if f["an"] else "  (angehalten)")))
			var z := _label(f["txt"], "Small", 12)
			z.clip_text = true
			z.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			vb.add_child(z)
			_zeilen[f["id"]] = z
			b.add_child(vb)
			_liste.add_child(b)
	if F.fz.is_empty():
		var l := _label("Noch keine Fahrzeuge.\n\nBaue zwei Stationen derselben Art (LKW-Station, Güterbahnhof oder Drohnenhafen), schließe sie an den Strom an und setze im Fenster einer Station ein Fahrzeug ein.\n\nStelle eine Station auf „beladen“, die andere auf „entladen“.", "Small", 14)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(340, 0)
		_liste.add_child(l)
		return
	var f: Dictionary = F.finde(_akt)
	if f.is_empty():
		return
	var kopf := HBoxContainer.new()
	kopf.add_theme_constant_override("separation", 8)
	var nm := LineEdit.new()
	nm.text = f["name"]
	nm.max_length = 28
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nm.text_submitted.connect(func(_x): nm.release_focus())
	nm.focus_exited.connect(func():
		if nm.text != f["name"]:
			_setz({"name": nm.text}))
	kopf.add_child(nm)
	kopf.add_child(_knopf("Anhalten" if f["an"] else "Losfahren", func(): _setz({"an": not f["an"]}), Vector2(110, 34)))
	kopf.add_child(_knopf("Auf der Karte", func(): _karte(f), Vector2(120, 34)))
	_rechts.add_child(kopf)
	_st_txt = _label("", "Small", 14)
	_st_txt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_rechts.add_child(_st_txt)
	_ware = HFlowContainer.new()
	_rechts.add_child(_ware)
	if f["art"] == "zug":
		var w := HBoxContainer.new()
		w.add_theme_constant_override("separation", 8)
		var wl := _label("Wagen: %d von %d  (%d im Inventar)" % [f["wagen"], Fern.WAGEN_MAX, main.world.inv_count("rail_wagon")])
		wl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		w.add_child(wl)
		var m := _knopf("−", func(): Net.request("fern_wagen", [f["id"], -1]), Vector2(38, 32))
		m.disabled = int(f["wagen"]) <= 1
		w.add_child(m)
		var pl := _knopf("+", func(): Net.request("fern_wagen", [f["id"], 1]), Vector2(38, 32))
		pl.disabled = int(f["wagen"]) >= Fern.WAGEN_MAX or main.world.inv_count("rail_wagon") <= 0
		pl.tooltip_text = "Hängt einen Güterwagen aus dem Inventar an"
		w.add_child(pl)
		_rechts.add_child(w)
	_rechts.add_child(_label("Fahrplan", "Title", 15))
	var plan: Array = f["plan"]
	for i in plan.size():
		var st = F.station(plan[i]["s"])
		if st == null:
			continue
		var z := HBoxContainer.new()
		z.add_theme_constant_override("separation", 5)
		var dran := _label("▶" if i == int(f["i"]) else "%d." % (i + 1))
		dran.custom_minimum_size = Vector2(24, 0)
		z.add_child(dran)
		var sl := _label("%s\n%s" % [st.name_, "wird hier beladen" if st.beladen else "wird hier entladen"], "", 13)
		sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		z.add_child(sl)
		var o := OptionButton.new()
		o.focus_mode = Control.FOCUS_NONE
		o.add_theme_font_size_override("font_size", 13)
		for w in Fern.WARTEN:
			o.add_item(w[0])
		o.select(int(plan[i]["w"]))
		o.tooltip_text = "So lange wartet das Fahrzeug hier"
		o.item_selected.connect(func(k: int): _plan(func(l): l[i][2] = k))
		z.add_child(o)
		var hoch := _knopf("▲", func(): _plan(func(l): l.insert(i - 1, l.pop_at(i))), Vector2(30, 30))
		hoch.disabled = i == 0
		z.add_child(hoch)
		z.add_child(_knopf("✕", func(): _plan(func(l): l.remove_at(i)), Vector2(30, 30)))
		_rechts.add_child(z)
	var zu := HBoxContainer.new()
	zu.add_theme_constant_override("separation", 6)
	var wahl := OptionButton.new()
	wahl.focus_mode = Control.FOCUS_NONE
	wahl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var orte: Array = F.stationen(f["art"])
	for st in orte:
		wahl.add_item("%s  (%s)" % [st.name_, "beladen" if st.beladen else "entladen"])
	for i in orte.size():
		if not plan.any(func(e): return e["s"] == orte[i].pos):
			wahl.select(i)
			break
	zu.add_child(wahl)
	zu.add_child(_knopf("Halt hinzufügen", func():
		if wahl.selected >= 0 and wahl.selected < orte.size():
			var p: Vector2i = orte[wahl.selected].pos
			_plan(func(l): l.append([p.x, p.y, 0])), Vector2(150, 34)))
	_rechts.add_child(zu)
	if plan.size() < 2:
		var hl := _label("Ein Fahrplan braucht mindestens zwei Halte." + ("" if orte.size() > 1 else " Baue eine zweite Station derselben Art."), "Small", 13)
		hl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_rechts.add_child(hl)
	var ab := _knopf("Fahrzeug abbauen (kommt mit Ladung ins Inventar)", func(): Net.request("fern_ab", [f["id"]]); _sig = "", Vector2(0, 34))
	_rechts.add_child(ab)


func _setz(d: Dictionary) -> void:
	Net.request("fern_set", [_akt, d])
	Sfx.play("ui_click", 0.6)
	_sig = ""
	_neu()


func _plan(f: Callable) -> void:
	var l: Array = main.world.fern.finde(_akt)["plan"].map(func(e): return [e["s"].x, e["s"].y, e["w"]])
	f.call(l)
	_setz({"plan": l})


func _karte(f: Dictionary) -> void:
	visible = false
	var o: Vector2 = main.world.fern.ort(f)
	ui.map_win.open()
	if ui.map_win.has_method("zeige_ort"):
		ui.map_win.zeige_ort(o)

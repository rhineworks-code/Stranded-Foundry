extends VBoxContainer
## Bedienelemente im Gebäudefenster, die ein Gebäude über regler() beschreibt: Auswahlknöpfe, Zahlen und Gegenstände.
## Jede Änderung geht als Einstellung {Schlüssel: Wert} an das Gebäude (auch im Mehrspieler).

var ui = null
var b = null
var ebene := 0
var _sig := ""
var _offen := ""                 # Schlüssel des Gegenstands, der gerade ausgewählt wird
var _such := ""


func zeige(p_b, p_ebene := 0) -> void:
	if p_b != b or p_ebene != ebene:
		_offen = ""
		_such = ""
	b = p_b
	ebene = p_ebene
	var l: Array = b.regler_ebene(ebene) if b != null else []
	visible = not l.is_empty()
	var sig := str(l) + _offen + ("" if b == null else str(b.get_instance_id()))
	if l.any(func(e): return e.has("laden")):
		sig += str(b.world.inv_count("voucher"))
	if sig == _sig:
		return
	_sig = sig
	for c in get_children():
		remove_child(c)
		c.queue_free()
	add_theme_constant_override("separation", 5)
	for e in l:
		_zeile(e)


func _setz(k: String, w, e := {}) -> void:
	if e.has("lokal"):
		(e["lokal"] as Callable).call(w)
		Sfx.play("ui_click", 0.6)
		_sig = ""
		ui.bw_dirty()
		return
	ui.main.planer.neue_gruppe()
	Net.request("stil", [b.pos.x, b.pos.y, b.type, {k: w, "l": ebene} if b.type == "container" else {k: w}])
	Sfx.play("ui_click", 0.6)
	_sig = ""
	ui.bw_dirty()


func _knopf(t: String, f: Callable, an := false) -> Button:
	var k := Button.new()
	k.text = t
	k.focus_mode = Control.FOCUS_NONE
	k.toggle_mode = an
	k.add_theme_font_size_override("font_size", 13)
	k.pressed.connect(f)
	return k


func _zeile(e: Dictionary) -> void:
	if e.has("wahl"):
		if str(e.get("t", "")) != "":
			_text(e["t"])
		var f := HFlowContainer.new()
		f.add_theme_constant_override("h_separation", 4)
		f.add_theme_constant_override("v_separation", 4)
		for w in e["wahl"]:
			var k := _knopf(w[0], func(): _setz(e["k"], w[1]), true)
			k.set_pressed_no_signal(w[1] == e["w"])
			f.add_child(k)
		add_child(f)
	elif e.has("stufen"):
		# Auswahl aus einer langen Liste: vor und zurück blättern
		var h := HBoxContainer.new()
		var l := Label.new()
		l.text = e["t"]
		l.theme_type_variation = "Small"
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(l)
		var i := 0
		for j in e["stufen"].size():
			if e["stufen"][j][1] == e["w"]:
				i = j
		for q in [-1, 0, 1]:
			if q == 0:
				var z := Label.new()
				z.text = e["stufen"][i][0]
				z.custom_minimum_size = Vector2(92, 0)
				z.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				h.add_child(z)
				continue
			var k := _knopf("‹" if q < 0 else "›", func(): _setz(e["k"], e["stufen"][posmod(i + q * (5 if Input.is_key_pressed(KEY_SHIFT) else 1), e["stufen"].size())][1], e))
			k.custom_minimum_size = Vector2(34, 0)
			k.tooltip_text = "Mit Umschalt: 5 weiter"
			h.add_child(k)
		add_child(h)
	elif e.has("zahl"):
		var h := HBoxContainer.new()
		var l := Label.new()
		l.text = e["t"]
		l.theme_type_variation = "Small"
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(l)
		var um: int = e.get("um", 1)
		for q in [-1, 0, 1]:
			if q == 0:
				var z := Label.new()
				z.text = "%d%s" % [int(e["zahl"]), e.get("einheit", "")]
				z.custom_minimum_size = Vector2(58, 0)
				z.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				h.add_child(z)
				continue
			var k := _knopf("−" if q < 0 else "+", func(): _setz(e["k"], clampi(int(e["zahl"]) + q * um * (10 if Input.is_key_pressed(KEY_SHIFT) else 1), int(e.get("min", 0)), int(e.get("max", 9999))), e))
			k.custom_minimum_size = Vector2(34, 0)
			k.tooltip_text = "Mit Umschalt: ×10"
			h.add_child(k)
		add_child(h)
	elif e.has("teil"):
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		var s: Button = ui.slot(str(e["teil"]), 0, 42, false)
		s.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
		s.tooltip_text = "Gegenstand wählen"
		s.pressed.connect(func():
			_offen = "" if _offen == e["k"] else str(e["k"])
			_such = ""
			zeige(b, ebene))
		h.add_child(s)
		var l := Label.new()
		l.text = "%s%s" % [e["t"], ("\n" + Data.item_name(e["teil"])) if str(e["teil"]) != "" else "\n" + str(e.get("leer", "nicht gesetzt"))]
		l.theme_type_variation = "Small"
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		h.add_child(l)
		if str(e["teil"]) != "":
			h.add_child(_knopf("✕", func():
				_offen = ""
				_setz(e["k"], "", e)))
		add_child(h)
		if _offen == e["k"]:
			_auswahl(e)
	elif e.has("laden"):
		_text(e["t"])
		var h := HBoxContainer.new()
		h.add_child(_bild("voucher", 22))
		var l := Label.new()
		l.text = "%d Wertmarken im Inventar" % b.world.inv_count("voucher")
		h.add_child(l)
		add_child(h)
		var g := HFlowContainer.new()
		g.add_theme_constant_override("h_separation", 4)
		g.add_theme_constant_override("v_separation", 4)
		for i in e["laden"].size():
			var a: Array = e["laden"][i]
			if not b.world.kennt(a[0]):
				continue
			var sp := VBoxContainer.new()
			sp.add_theme_constant_override("separation", 0)
			var k: Button = ui.slot(a[0], a[1], 50)
			k.tooltip_text = "%d × %s\nfür %d %s" % [a[1], Data.item_name(a[0]), a[2], "Wertmarke" if a[2] == 1 else "Wertmarken"]
			k.disabled = b.world.inv_count("voucher") < int(a[2])
			k.modulate = Color(1, 1, 1, 0.45) if k.disabled else Color.WHITE
			k.pressed.connect(func():
				if b.world.inv_count("voucher") >= int(a[2]):
					Net.request("tausch", [b.pos.x, b.pos.y, i])
					Sfx.play("craft_done", 0.7)
					_sig = ""
					ui.bw_dirty())
			sp.add_child(k)
			var pr := HBoxContainer.new()
			pr.alignment = BoxContainer.ALIGNMENT_CENTER
			pr.add_child(_bild("voucher", 14))
			var pl := Label.new()
			pl.text = str(a[2])
			pl.theme_type_variation = "Small"
			pr.add_child(pl)
			sp.add_child(pr)
			g.add_child(sp)
		add_child(g)
	elif e.has("text"):
		var h := HBoxContainer.new()
		var l := Label.new()
		l.text = e["t"]
		l.theme_type_variation = "Small"
		h.add_child(l)
		var f := LineEdit.new()
		f.text = e["text"]
		f.max_length = 28
		f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		f.text_submitted.connect(func(_x): f.release_focus())
		f.focus_exited.connect(func():
			if f.text != str(e["text"]) and f.text.strip_edges() != "":
				_setz(e["k"], f.text))
		h.add_child(f)
		add_child(h)
	elif e.has("knopf"):
		var k := _knopf(e["knopf"], func(): _setz(e["k"], e.get("w", 1)))
		k.disabled = e.get("zu", false)
		add_child(k)
	else:
		_text(e["t"])


func _bild(id: String, sz: int) -> TextureRect:
	var t := TextureRect.new()
	t.texture = Gfx.icon(id)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(sz, sz)
	return t


func _text(t: String) -> void:
	var l := Label.new()
	l.text = t
	l.theme_type_variation = "Small"
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(l)


## Gegenstand aussuchen: Suche und Raster direkt im Fenster
func _auswahl(e: Dictionary) -> void:
	var such := LineEdit.new()
	such.placeholder_text = "Suchen …"
	such.text = _such
	such.clear_button_enabled = true
	add_child(such)
	var roll := ScrollContainer.new()
	roll.custom_minimum_size = Vector2(0, 230)
	roll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(roll)
	var g := GridContainer.new()
	g.columns = 7
	g.add_theme_constant_override("h_separation", 3)
	g.add_theme_constant_override("v_separation", 3)
	roll.add_child(g)
	var l: Array = e.get("aus", [])
	if l.is_empty():
		l = Data.items.keys().filter(func(i): return not Data.FLUIDS.has(i) and Data.gibt_es(i))
		# was es schon gibt zuerst
		var w = b.world
		var da := func(i): return w.produced.get(i, 0) > 0 or w.inv_count(i) > 0
		l = l.filter(da) + l.filter(func(i): return not da.call(i))
	for i in l:
		var s: Button = ui.slot(i, 0, 42, false)
		s.action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
		s.tooltip_text = Data.item_name(i)
		s.set_meta("name", Data.item_name(i).to_lower())
		s.visible = _such == "" or _such.to_lower() in s.get_meta("name")
		s.pressed.connect(func():
			_offen = ""
			_setz(e["k"], i, e))
		g.add_child(s)
	such.text_changed.connect(func(t: String):
		_such = t
		for s in g.get_children():
			s.visible = t == "" or t.strip_edges().to_lower() in s.get_meta("name"))

extends PanelContainer
## Rezeptbuch [F3]: jeden Gegenstand suchen, sehen, woraus er entsteht und wofür er gebraucht wird,
## und ausrechnen, wie viele Maschinen eine gewünschte Menge braucht.

var main = null
var ui = null
var _suche: LineEdit
var _raster: GridContainer
var _rechts: VBoxContainer
var _titel: Label
var _bild: TextureRect
var _zur: Button
var _item := "circuit"
var _verlauf: Array = []
var _menge := 60.0                 # je Minute
var _knoepfe := {}
var _netto: Dictionary = {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	add_child(v)
	var kopf := HBoxContainer.new()
	var t := _label("Rezeptbuch", "Title", 22)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kopf.add_child(t)
	kopf.add_child(_knopf("✕", func(): visible = false, Vector2(30, 28)))
	v.add_child(kopf)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	v.add_child(h)
	var l := VBoxContainer.new()
	l.add_theme_constant_override("separation", 6)
	h.add_child(l)
	_suche = LineEdit.new()
	_suche.placeholder_text = "Suchen …"
	_suche.clear_button_enabled = true
	_suche.custom_minimum_size = Vector2(368, 34)
	_suche.text_changed.connect(func(_x): _filtern())
	_suche.text_submitted.connect(func(_x):
		_suche.release_focus()
		for id in _knoepfe:
			if _knoepfe[id].visible:
				zeige(id)
				break)
	l.add_child(_suche)
	var ip := PanelContainer.new()
	ip.theme_type_variation = "Inner"
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(368, 470)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_raster = GridContainer.new()
	_raster.columns = 7
	_raster.add_theme_constant_override("h_separation", 3)
	_raster.add_theme_constant_override("v_separation", 3)
	sc.add_child(_raster)
	ip.add_child(sc)
	l.add_child(ip)
	var r := VBoxContainer.new()
	r.custom_minimum_size = Vector2(560, 0)
	r.add_theme_constant_override("separation", 8)
	h.add_child(r)
	var rk := HBoxContainer.new()
	rk.add_theme_constant_override("separation", 10)
	_bild = TextureRect.new()
	_bild.custom_minimum_size = Vector2(52, 52)
	_bild.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bild.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rk.add_child(_bild)
	_titel = _label("", "Title", 20)
	_titel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_titel.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	rk.add_child(_titel)
	_zur = _knopf("Zurück", func():
		if not _verlauf.is_empty():
			var id: String = _verlauf.pop_back()
			_item = id
			_auffrischen(), Vector2(90, 32))
	_zur.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rk.add_child(_zur)
	r.add_child(rk)
	var rsc := ScrollContainer.new()
	rsc.custom_minimum_size = Vector2(560, 448)
	rsc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_rechts = VBoxContainer.new()
	_rechts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rechts.add_theme_constant_override("separation", 6)
	rsc.add_child(_rechts)
	r.add_child(rsc)


func _label(t: String, art: String, gr: int) -> Label:
	var l := Label.new()
	l.text = t
	l.theme_type_variation = art
	l.add_theme_font_size_override("font_size", gr)
	return l


func _knopf(t: String, f: Callable, gr: Vector2) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = gr
	b.pressed.connect(func():
		Sfx.play("ui_click", 0.6)
		f.call())
	return b


func schreibt() -> bool:
	return visible and _suche.has_focus()


func oeffnen(id := "") -> void:
	visible = true
	if _knoepfe.is_empty():
		for k in Data.items:
			if k == "ship":
				continue
			var b: Button = ui.slot(k, 0, 46, false)
			b.pressed.connect(func(): zeige(k))
			_raster.add_child(b)
			_knoepfe[k] = b
	_suche.text = ""
	_filtern()
	if id != "":
		zeige(id)
	else:
		_auffrischen()


func _filtern() -> void:
	var s := _suche.text.strip_edges().to_lower()
	for k in _knoepfe:
		_knoepfe[k].visible = s == "" or s in Data.item_name(k).to_lower()


func zeige(id: String) -> void:
	if id != _item:
		_verlauf.append(_item)
		if _verlauf.size() > 40:
			_verlauf.pop_front()
	_item = id
	_auffrischen()


# ---------------------------------------------------------------- Wissen
## Alle Wege, einen Gegenstand herzustellen: [{"id", "masch", "in", "fin", "out", "time", "speed"}]
static func wege(id: String) -> Array:
	var out := []
	for k in Data.recipes:
		var r: Dictionary = Data.recipes[k]
		if Data.HAND_SMELT.has(k):
			continue
		if (k == id and int(r["out"]) > 0 and not r.has("gibt")) or r.get("fout", {}).has(id) or r.get("gibt", "") == id:
			var m: String = r.get("machine", "assembler")
			var n: float = float(r["fout"][id]) if r.get("fout", {}).has(id) else float(r["out"])
			out.append({"id": k, "masch": m, "in": r["in"], "fin": r.get("fin", {}), "out": n, "time": float(r["time"]), "speed": float(Data.buildings[m].get("speed", 1.0)), "hand": r.get("hand", true)})
	for k in Data.smelting:
		var r: Dictionary = Data.smelting[k]
		if r["out"] == id:
			out.append({"id": id, "masch": "furnace", "in": {k: r["in"]}, "fin": {}, "out": 1.0, "time": float(r["time"]), "speed": 1.0, "hand": Data.HAND_SMELT.has(id)})
	for m in Data.PROCESS:
		for k in Data.PROCESS[m]:
			var r: Dictionary = Data.PROCESS[m][k]
			if r["out"] == id:
				out.append({"id": id, "masch": m, "in": {k: r["in"]}, "fin": {}, "out": float(r["n"]), "time": float(r["time"]), "speed": 1.0, "hand": false})
	match id:
		"water":
			out.append({"id": id, "masch": "offshore_pump", "in": {}, "fin": {}, "out": 0.0, "time": 1.0, "speed": 1.0, "hand": false})
		"crude_oil":
			out.append({"id": id, "masch": "pumpjack", "in": {}, "fin": {}, "out": 0.0, "time": 1.0, "speed": 1.0, "hand": false})
		"steam":
			out.append({"id": id, "masch": "boiler", "in": {}, "fin": {"water": 1}, "out": 0.0, "time": 1.0, "speed": 1.0, "hand": false})
		"hot_steam":
			out.append({"id": id, "masch": "nuclear_reactor", "in": {"fuel_rod": 1}, "fin": {"water": 48000}, "out": 48000.0, "time": 200.0, "speed": 1.0, "hand": false})
		"voucher":
			out.append({"id": id, "masch": "recycler", "in": {}, "fin": {}, "out": 0.0, "time": 1.0, "speed": 1.0, "hand": false})
		"spent_rod":
			out.append({"id": id, "masch": "nuclear_reactor", "in": {"fuel_rod": 1}, "fin": {}, "out": 1.0, "time": 200.0, "speed": 1.0, "hand": false})
	return out


## Wofür wird ein Gegenstand gebraucht? [Gegenstand, …]
static func wofuer(id: String) -> Array:
	var out := []
	for k in Data.recipes:
		if (Data.recipes[k]["in"].has(id) or Data.recipes[k].get("fin", {}).has(id)) and not k in out:
			out.append(k)
	if id == "fuel_rod":
		out.append("spent_rod")
		out.append("hot_steam")
	for k in Data.smelting:
		if k == id and not Data.smelting[k]["out"] in out:
			out.append(Data.smelting[k]["out"])
	for m in Data.PROCESS:
		if Data.PROCESS[m].has(id) and not Data.PROCESS[m][id]["out"] in out:
			out.append(Data.PROCESS[m][id]["out"])
	return out


static func ist_rohstoff(id: String) -> bool:
	return id in Data.RES_ITEM.values() or id in ["water", "wood", "leaves", "berry", "thorn_fruit", "frost_berry", "data_core", "star_science"]


## Bedarf für n Stück je Minute, über alle Vorstufen: {"masch": {[Maschine, Gegenstand]: Anzahl}, "roh": {Gegenstand: je Minute}, "kw"}
static func bedarf(id: String, n: float) -> Dictionary:
	var out := {"masch": {}, "roh": {}, "kw": 0.0}
	_sammle(id, n, out, 0)
	return out


static func _sammle(id: String, n: float, out: Dictionary, tief: int) -> void:
	var l := wege(id) if not ist_rohstoff(id) and tief < 14 else []
	if l.is_empty() or float(l[0]["out"]) <= 0.0:
		out["roh"][id] = float(out["roh"].get(id, 0.0)) + n
		return
	var w: Dictionary = l[0]
	var je: float = 60.0 / float(w["time"]) * float(w["speed"]) * float(w["out"])
	var key := [w["masch"], id]
	out["masch"][key] = float(out["masch"].get(key, 0.0)) + n / je
	out["kw"] = float(out["kw"]) + n / je * float(Data.buildings[w["masch"]].get("power", 0.0))
	for k in w["in"]:
		_sammle(k, n / float(w["out"]) * float(w["in"][k]), out, tief + 1)
	for k in w["fin"]:
		_sammle(k, n / float(w["out"]) * float(w["fin"][k]), out, tief + 1)


# ---------------------------------------------------------------- Anzeige
func _auffrischen() -> void:
	for k in _knoepfe:
		_knoepfe[k].modulate = Color(1.25, 1.1, 0.75) if k == _item else Color.WHITE
	_bild.texture = Gfx.icon(_item)
	_titel.text = _nm(_item)
	_zur.disabled = _verlauf.is_empty()
	for c in _rechts.get_children():
		c.queue_free()
	var w = main.world
	var hab: int = w.inv_count(_item)
	var techt: String = Data.tech_for(_item)
	var zeile := []
	if Data.items.has(_item) and not Data.FLUIDS.has(_item):
		zeile.append("Im Inventar: %d" % hab)
	if techt != "" and not w.researched.has(techt):
		zeile.append("Braucht Forschung: %s" % Data.TECHS[techt]["name"])
	if Data.buildings.has(_item) and Data.buildings[_item].has("power"):
		zeile.append("Strombedarf: %d kW" % int(Data.buildings[_item]["power"]))
	if Data.FUEL_VALUE.has(_item):
		zeile.append("Brennwert: %.1f MJ" % (Data.FUEL_VALUE[_item] / 1000.0))
	if not zeile.is_empty():
		_rechts.add_child(_label("   ·   ".join(zeile), "Small", 13))
	var l := wege(_item)
	_rechts.add_child(_label("Herstellung", "Title", 15))
	if ist_rohstoff(_item):
		_rechts.add_child(_label(_fundort(_item), "Small", 14))
	elif l.is_empty():
		_rechts.add_child(_label("Lässt sich nicht herstellen.", "Small", 14))
	for q in l:
		if not ist_rohstoff(_item) or not q["in"].is_empty():
			_rechts.add_child(_weg(q))
	if techt != "" and not w.researched.has(techt):
		var tn: String = Data.TECHS[techt]["name"]
		_rechts.add_child(_knopf("„%s“ in die Forschungs-Warteschlange" % tn, func():
			Net.request("research", [techt])
			ui.toast("Vorgemerkt: " + tn, Color(0.6, 0.85, 1))
			_auffrischen(), Vector2(0, 32)))
	var f := wofuer(_item)
	_rechts.add_child(_label("Wird gebraucht für" if not f.is_empty() else "Wird für nichts weiter gebraucht", "Title", 15))
	if not f.is_empty():
		var g := HFlowContainer.new()
		g.add_theme_constant_override("h_separation", 3)
		g.add_theme_constant_override("v_separation", 3)
		g.custom_minimum_size = Vector2(540, 0)
		for k in f:
			g.add_child(_kachel(k, 0.0))
		_rechts.add_child(g)
	if not l.is_empty() and float(l[0]["out"]) > 0.0 and not ist_rohstoff(_item):
		_rechner()


func _nm(id: String) -> String:
	return Data.item_name(id) if Data.items.has(id) else (Data.recipe_name(id) if Data.recipes.has(id) else Data.fluid_name(id))


static func _fundort(id: String) -> String:
	return {"crude_oil": "Kommt aus Ölquellen: Ölpumpe daraufstellen.", "water": "Wasserpumpe ans Ufer stellen.", "wood": "Bäume fällen, Sträucher ernten.", "leaves": "Gräser, Farne und Bäume ernten.",
		"titanium_ore": "Vorkommen in der Wüste, nur mit dem Elektro-Bohrer.", "cryo_ice": "Vorkommen in der Eisregion.", "sulfur": "Vorkommen im Vulkangebiet.", "glow_spore": "Vorkommen im Pilzwald.",
		"uranium_ore": "Vorkommen weit draußen, nur mit dem Elektro-Bohrer.", "xeno_crystal": "Vorkommen weit draußen, nur mit dem Elektro-Bohrer.", "berry": "Pflanzen im Grasland.", "thorn_fruit": "Pflanzen in der Wüste.",
		"frost_berry": "Pflanzen in der Eisregion.", "data_core": "Steckt in den Wrackteilen der AURORA. Jeder schaltet ein alternatives Rezept frei [T].", "star_science": "Bringen Forschungssonden von der Startrampe zurück (%d je Flug)." % Data.SONDE_PAKETE}.get(id, "Vorkommen im Boden: von Hand oder mit Bohrern abbauen.")


## Symbol mit Zahl; Klick blättert dorthin
func _kachel(id: String, n: float) -> Control:
	var b: Button = ui.slot(id if Gfx.icon(id) != null else "", int(n) if n >= 1.0 else 0, 44, n >= 1.0)
	if b.icon == null:
		b.icon = Gfx.icon(Data.recipe_icon(id))
	b.tooltip_text = _nm(id)
	b.pressed.connect(func():
		Sfx.play("ui_click", 0.6)
		zeige(id if Data.items.has(id) or not Data.recipes.has(id) else (Data.recipes[id].get("fout", {id: 1}).keys()[0])))
	return b


func _weg(q: Dictionary) -> Control:
	var p := PanelContainer.new()
	p.theme_type_variation = "Inner"
	var v := VBoxContainer.new()
	p.add_child(v)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	v.add_child(h)
	h.add_child(_kachel(q["masch"], 0.0))
	var dp := _label(":", "Title", 18)
	dp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(dp)
	for k in q["in"]:
		h.add_child(_kachel(k, float(q["in"][k])))
	for k in q["fin"]:
		h.add_child(_kachel(k, float(q["fin"][k])))
	var pf := _label(" → ", "Title", 18)
	pf.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(pf)
	h.add_child(_kachel(_item, float(q["out"])))
	var s: String = _nm(q["masch"])
	if float(q["out"]) > 0.0:
		var je: float = 60.0 / float(q["time"]) * float(q["speed"]) * float(q["out"])
		s += ": %s je Minute und Maschine (%.1f s je Durchgang)" % [_z(je), float(q["time"]) / float(q["speed"])]
	if Data.ALT.has(q["id"]):
		s += " · alternatives Rezept" + ("" if main.world.is_unlocked(q["id"]) else ", braucht einen Datenkern")
	if q["masch"] == "assembler" and q["hand"]:
		s += " · auch von Hand"
	v.add_child(_label(s, "Small", 13))
	return p


static func _z(x: float) -> String:
	return "%d" % roundi(x) if x >= 20.0 or absf(x - roundf(x)) < 0.05 else ("%.1f" % x).replace(".", ",")


func _rechner() -> void:
	var kopf := HBoxContainer.new()
	kopf.add_theme_constant_override("separation", 6)
	var t := _label("Bedarf für %s je Minute" % _z(_menge), "Title", 15)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kopf.add_child(t)
	for e in [["−10", -10.0], ["−1", -1.0], ["+1", 1.0], ["+10", 10.0], ["×2", 0.0]]:
		kopf.add_child(_knopf(e[0], func():
			_menge = clampf(_menge * 2.0 if e[1] == 0.0 else _menge + e[1], 1.0, 9999.0)
			_auffrischen(), Vector2(46, 28)))
	_rechts.add_child(kopf)
	var b := bedarf(_item, _menge)
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 18)
	g.add_theme_constant_override("v_separation", 3)
	for k in b["masch"]:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 6)
		h.add_child(_klein(k[0]))
		h.add_child(_klein(k[1]))
		var n: float = b["masch"][k]
		h.add_child(_label("%d × %s" % [ceili(n - 0.001), Data.item_name(k[0])], "Small", 13))
		h.tooltip_text = "%s: rechnerisch %.2f Maschinen" % [_nm(k[1]), n]
		g.add_child(h)
	_rechts.add_child(g)
	var roh := []
	for k in b["roh"]:
		roh.append("%s %s" % [_z(b["roh"][k]), _nm(k)])
	var s := "Rohstoffe je Minute: " + ", ".join(roh)
	if b["kw"] > 0.0:
		s += "\nStrom: rund %s ohne Greifarme und Module" % ui._kw(b["kw"])
	var l := _label(s, "Small", 13)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(540, 0)
	_rechts.add_child(l)


func _klein(id: String) -> TextureRect:
	var t := TextureRect.new()
	t.texture = Gfx.icon(id)
	t.custom_minimum_size = Vector2(24, 24)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	return t

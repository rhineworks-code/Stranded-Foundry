extends PanelContainer
## Fenster „Neue Heimat“ [F10]: wie bewohnbar der Planet ist, wie es den Bewohnern geht und was das nächste Schiff braucht.

const D := preload("res://scripts/heimat/daten.gd")
const GUT := Color(0.42, 0.92, 0.66)
const FEHLT := Color(1.0, 0.62, 0.32)
const BLAU := Color(0.42, 0.80, 1.0)

var main = null
var _t := 0.0
var _ring: Control
var _werte: Array = []           # je Wert: [Balken, Zahl]
var _lage: Label
var _naechst: Label
var _bed: VBoxContainer
var _ruf: Button
var _ruf_text: Label
var _leute: GridContainer
var _leute_kopf: Label
var _sig := "-"
var _seiten: Array = []
var _berufe := {}                # Beruf -> {"n", "stand", "mehr", "weniger"}
var _frei: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	add_child(v)
	var kopf := HBoxContainer.new()
	var titel := _text("Neue Heimat", 22, "Title")
	titel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kopf.add_child(titel)
	var x := Button.new()
	x.text = "✕"
	x.focus_mode = Control.FOCUS_NONE
	x.custom_minimum_size = Vector2(30, 28)
	x.pressed.connect(func(): visible = false)
	kopf.add_child(x)
	v.add_child(kopf)
	var reiter := HBoxContainer.new()
	reiter.add_theme_constant_override("separation", 6)
	v.add_child(reiter)
	var gr := ButtonGroup.new()
	for i in 2:
		var b := Button.new()
		b.text = ["Übersicht", "Berufe"][i]
		b.toggle_mode = true
		b.button_group = gr
		b.button_pressed = i == 0
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(150, 34)
		b.pressed.connect(func(): _seite(i))
		reiter.add_child(b)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 26)
	v.add_child(h)
	_seiten = [h, _berufe_bauen()]
	v.add_child(_seiten[1])
	_seiten[1].visible = false
	# links: der Planet
	var l := VBoxContainer.new()
	l.add_theme_constant_override("separation", 9)
	l.custom_minimum_size = Vector2(400, 0)
	h.add_child(l)
	_ring = Control.new()
	_ring.custom_minimum_size = Vector2(400, 176)
	_ring.draw.connect(_ring_malen)
	l.add_child(_ring)
	for e in D.WERTE:
		var z := VBoxContainer.new()
		z.add_theme_constant_override("separation", 2)
		var o := HBoxContainer.new()
		var n := _text(e[1], 15)
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		o.add_child(n)
		var p := _text("", 14)
		o.add_child(p)
		z.add_child(o)
		var b := ProgressBar.new()
		b.max_value = 1.0
		b.show_percentage = false
		b.custom_minimum_size = Vector2(0, 6)
		z.add_child(b)
		var u := _text(e[2][0], 12, "Small", 390)
		z.add_child(u)
		l.add_child(z)
		_werte.append([b, p, u])
	# rechts: Bewohner und nächstes Schiff
	var r := VBoxContainer.new()
	r.add_theme_constant_override("separation", 9)
	r.custom_minimum_size = Vector2(470, 0)
	h.add_child(r)
	r.add_child(_kopf("Versorgung"))
	_lage = _text("", 15, "", 460)
	r.add_child(_lage)
	r.add_child(_kopf("Nächstes Schiff"))
	_naechst = _text("", 16, "", 460)
	r.add_child(_naechst)
	_bed = VBoxContainer.new()
	_bed.add_theme_constant_override("separation", 4)
	r.add_child(_bed)
	_ruf = Button.new()
	_ruf.text = "Schiff rufen"
	_ruf.focus_mode = Control.FOCUS_NONE
	_ruf.custom_minimum_size = Vector2(0, 42)
	_ruf.pressed.connect(_rufen)
	r.add_child(_ruf)
	_ruf_text = _text("", 13, "Small", 460)
	r.add_child(_ruf_text)
	_leute_kopf = _kopf("Bewohner")
	r.add_child(_leute_kopf)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(460, 150)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	r.add_child(sc)
	_leute = GridContainer.new()
	_leute.columns = 2
	_leute.add_theme_constant_override("h_separation", 14)
	sc.add_child(_leute)


func _seite(i: int) -> void:
	for k in _seiten.size():
		_seiten[k].visible = k == i
	reset_size()
	_t = 0.0


## Zweite Seite: wer macht was
func _berufe_bauen() -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	v.custom_minimum_size = Vector2(896, 0)
	_frei = _text("", 16)
	v.add_child(_frei)
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 12)
	g.add_theme_constant_override("v_separation", 10)
	v.add_child(g)
	for id in D.BERUFE:
		var e: Dictionary = D.BERUFE[id]
		var p := PanelContainer.new()
		p.custom_minimum_size = Vector2(442, 118)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.10, 0.12, 0.14, 0.75)
		sb.set_corner_radius_all(6)
		sb.set_content_margin_all(11)
		p.add_theme_stylebox_override("panel", sb)
		g.add_child(p)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		p.add_child(h)
		var ic := TextureRect.new()
		ic.texture = Gfx.icon(e["icon"])
		ic.custom_minimum_size = Vector2(52, 52)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		h.add_child(ic)
		var m := VBoxContainer.new()
		m.add_theme_constant_override("separation", 3)
		m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(m)
		m.add_child(_text(e["name"], 17))
		m.add_child(_text(e["text"], 12, "Small", 240))
		var st := _text("", 13)
		st.modulate = BLAU
		m.add_child(st)
		var r := HBoxContainer.new()
		r.add_theme_constant_override("separation", 4)
		r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(r)
		var d := {"stand": st}
		for z in [-1, 1]:
			var b := Button.new()
			b.text = "−" if z < 0 else "+"
			b.focus_mode = Control.FOCUS_NONE
			b.custom_minimum_size = Vector2(34, 34)
			b.pressed.connect(func():
				Net.request("heimat_beruf", [id, z])
				_t = 0.0)
			r.add_child(b)
			d["weniger" if z < 0 else "mehr"] = b
			if z < 0:
				var n := _text("0", 20)
				n.custom_minimum_size = Vector2(32, 0)
				n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				r.add_child(n)
				d["n"] = n
		_berufe[id] = d
	return v


func _berufe_zeigen(h) -> void:
	var frei: int = h.im_beruf("")
	_frei.text = ("%d Bewohner, %d davon ohne Beruf." % [h.siedler.size(), frei]) if not h.siedler.is_empty() else "Noch lebt hier niemand. Mit dem ersten Schiff kommen sechs Leute, die mit anpacken."
	if not h.siedler.is_empty() and not h.arbeitszeit():
		_frei.text += "  Gerade ruht die Arbeit: Es ist Nacht, stürmt oder die Stimmung ist zu schlecht."
	for id in _berufe:
		var d: Dictionary = _berufe[id]
		var n: int = h.im_beruf(id)
		d["n"].text = str(n)
		d["mehr"].disabled = frei == 0
		d["weniger"].disabled = n == 0
		var t := ""
		if D.BERUFE[id].has("je"):
			t = "Wirkung: %d %%" % roundi(h.wirkung(id) * 100.0) if n > 0 else ""
		else:
			for tr in h.trupps:
				if tr.art == id and n > 0:
					t = "%d von %d unterwegs  ·  %d Aufträge erledigt" % [tr.fluege.size(), n, tr.fertig_n]
		d["stand"].text = t


func _text(t: String, gr := 14, art := "", breit := 0) -> Label:
	var l := Label.new()
	l.text = t
	if art != "":
		l.theme_type_variation = art
	l.add_theme_font_size_override("font_size", gr)
	if breit > 0:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(breit, 0)
	return l


func _kopf(t: String) -> Label:
	return _text(t.to_upper(), 13, "Title")


func umschalten() -> void:
	visible = not visible
	if visible:
		_sig = "-"
		auffrischen()


func _process(dt: float) -> void:
	if not visible:
		return
	_t -= dt
	if _t <= 0.0:
		auffrischen()


## der eigene Landeplatz, der am ehesten ein Schiff rufen kann
func _platz():
	var l: Array = main.world.buildings.filter(func(b): return b.type == "landing_site")
	l.sort_custom(func(a, b): return a.power_sat > b.power_sat)
	return l[0] if not l.is_empty() else null


func _rufen() -> void:
	var b = _platz()
	if b != null:
		Net.request("heimat_ruf", [b.pos.x, b.pos.y])
		Sfx.play("ui_click", 0.7)
		_t = 0.0


func _pz(x: float) -> String:
	return ("%.1f %%" % (x * 100.0)).replace(".", ",")


func auffrischen() -> void:
	_t = 0.4
	var h = main.world.heimat
	if h == null:
		visible = false
		return
	for i in D.WERTE.size():
		var w: float = h.werte[D.WERTE[i][0]]
		_werte[i][0].value = w
		var tag: float = h.am_tag(D.WERTE[i][0])
		_werte[i][1].text = ("+%s am Tag    " % _pz(tag) if tag > 0.0005 and w < 1.0 else "") + "%d %%" % int(w * 100.0)
		var st: int = 3 if w >= 1.0 else (2 if w >= 0.5 else (1 if w >= 0.25 else 0))
		var satz: String = D.WERTE[i][2][st] + ("" if w >= 1.0 else "  Hilft: %s." % D.WERTE[i][3])
		if _werte[i][2].text != satz:
			_werte[i][2].text = satz
		_werte[i][1].modulate = GUT if w >= 1.0 else Color(0.75, 0.80, 0.84)
	_ring.queue_redraw()
	_berufe_zeigen(h)
	var n: int = h.siedler.size()
	if n == 0:
		_lage.text = "Noch lebt hier niemand außer dir. Baue Wohnmodule und ein Versorgungsdepot, dann rufst du über den Landeplatz das erste Schiff."
		_lage.modulate = Color(0.80, 0.85, 0.88)
	else:
		var fehlt: Array = D.BEDARF.keys().filter(func(w): return h.gut.get(w, 1.0) < 0.9).map(func(w): return D.BEDARF[w]["name"])
		if h.nass < 0.9:
			fehlt.append("Wasser")
		_lage.text = "%d Bewohner, %d Betten.  Stimmung: %s (%d %%)\nVorrat: %d Rationen (%s Tage), %d Liter Wasser." % [
			n, h.betten(), "sehr gut" if h.stimmung > 0.85 else ("gut" if h.stimmung > 0.65 else ("mäßig" if h.stimmung > 0.4 else "schlecht")), int(h.stimmung * 100), h.rationen(), ("%.1f" % h.tage()).replace(".", ","), int(h.wasser())]
		if n >= int(D.BEDARF["clothes"]["ab"]):
			_lage.text += "\nKleidung: %d" % h.ware("clothes")
		if n >= int(D.BEDARF["medicine"]["ab"]):
			_lage.text += "  ·  Medizin: %d  ·  Möbel: %d" % [h.ware("medicine"), h.ware("furniture")]
		if n >= D.STADT_AB:
			_lage.text += "\nMobilität: %d %%  ·  Freizeit: %d %%" % [int(h.mobil * 100), int(h.freizeit * 100)]
			if h.mobil < 0.6:
				fehlt.append("Straßen mit Autos oder Bussen")
			if h.freizeit < 0.6:
				fehlt.append("Park, Café oder Markt")
		if not fehlt.is_empty():
			_lage.text += "\nEs fehlt: " + ", ".join(fehlt)
		_lage.text += "\nZufriedene Bewohner packen mit an: Deine Maschinen laufen %s schneller." % _pz(h.bonus())
		_lage.modulate = Color.WHITE if h.stimmung > 0.5 else FEHLT
	_schiff(h)
	var sig := str(h.rev, h.siedler.size())
	if sig != _sig:
		_sig = sig
		_leute_kopf.text = ("Bewohner  (%d)" % n).to_upper()
		for c in _leute.get_children():
			c.queue_free()
		for s in h.siedler:
			_leute.add_child(_text("%s%s" % [s["name"], "  ·  " + D.BERUFE[s["beruf"]]["name"] if s["beruf"] != "" else ""], 14, "", 218))


func _schiff(h) -> void:
	for c in _bed.get_children():
		c.queue_free()
	var nx: Dictionary = h.naechstes()
	if not h.schiff.is_empty():
		var s: Dictionary = h.schiff
		_ruf.visible = false
		match s["z"]:
			"anflug":
				_naechst.text = "%s mit %d Menschen im Anflug" % [nx.get("name", "Fähre"), s["n"]]
				_ruf_text.text = "Landung in %d Sekunden. Bitte den Landeplatz räumen." % maxi(0, ceili(h.ANFLUG - s["t"]))
			"steht":
				_naechst.text = "Die Fähre ist gelandet"
				_ruf_text.text = "%d von %d sind ausgestiegen." % [s["raus"], s["n"]]
			_:
				_naechst.text = "Die Fähre startet"
				_ruf_text.text = ""
		return
	if nx.is_empty():
		_naechst.text = "Alle angekündigten Schiffe sind gelandet"
		_ruf.visible = false
		_ruf_text.text = "Die nächsten Menschen kommen, sobald der Planet weiter ist."
		return
	_naechst.text = "%s mit %d Menschen" % [nx["name"], nx["n"]]
	for e in h.bedingungen():
		var z := HBoxContainer.new()
		var t := _text(("✔  " if e[1] else "○  ") + e[0], 14)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.modulate = GUT if e[1] else FEHLT
		z.add_child(t)
		var q := _text("%d / %d" % [e[2], e[3]], 14)
		q.modulate = t.modulate
		z.add_child(q)
		_bed.add_child(z)
	var b = _platz()
	var hin: String = h.hindernis(b) if b != null else "Es fehlt ein Landeplatz"
	_ruf.visible = true
	_ruf.disabled = hin != ""
	_ruf_text.text = hin


func _ring_malen() -> void:
	var h = main.world.heimat
	if h == null:
		return
	var c := Vector2(92, 88)
	var p: float = h.prozent()
	var f := get_theme_default_font()
	# Der Ring zeigt nur das letzte Stück von 95 bis 100 %, geteilt in die fünf fehlenden Prozent
	_ring.draw_arc(c, 70, 0, TAU, 96, Color(1, 1, 1, 0.07), 11.0, true)
	for i in 5:
		var a0 := -PI * 0.5 + i * TAU / 5.0 + 0.045
		var a1 := -PI * 0.5 + (i + 1) * TAU / 5.0 - 0.045
		_ring.draw_arc(c, 70, a0, a1, 22, Color(0.35, 0.45, 0.52, 0.55), 11.0, true)
		var w: float = h.werte[D.WERTE[i][0]]
		if w > 0.0:
			_ring.draw_arc(c, 70, a0, lerpf(a0, a1, w), 22, GUT if w >= 1.0 else BLAU, 11.0, true)
	var t := ("%.1f" % p).replace(".", ",")
	var gr := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 34)
	_ring.draw_string(f, c + Vector2(-gr.x * 0.5, 9), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Color.WHITE)
	_ring.draw_string(f, c + Vector2(-34, 30), "% bewohnbar", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.72, 0.82, 0.88))
	_ring.draw_string(f, Vector2(190, 44), "95 % wie die Erde", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.WHITE)
	_ring.draw_multiline_string(f, Vector2(190, 70), "Fünf Prozent fehlen noch, bis Menschen hier ohne Schutz leben können. Jeder Abschnitt des Rings ist eines davon.", HORIZONTAL_ALIGNMENT_LEFT, 215, 13, -1, Color(0.72, 0.80, 0.85))

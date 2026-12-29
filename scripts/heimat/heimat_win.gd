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
var _titel: Label
var _handel := {}                # Teile der Seite „Handel“
var _leben := {}                 # Teile der Seite „Leben“
var _knoepfe: Array = []         # Reiter
var _gefragt := false            # schon einmal nach dem Namen des Planeten gefragt?


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	add_child(v)
	var kopf := HBoxContainer.new()
	var titel := _text("Neue Heimat", 22, "Title")
	_titel = titel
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
	for i in 4:
		var b := Button.new()
		b.text = ["Übersicht", "Berufe", "Handel", "Leben"][i]
		b.toggle_mode = true
		b.button_group = gr
		b.button_pressed = i == 0
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(150, 34)
		b.pressed.connect(func(): _seite(i))
		reiter.add_child(b)
		_knoepfe.append(b)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 26)
	v.add_child(h)
	_seiten = [h, _berufe_bauen(), _handel_bauen(), _leben_bauen()]
	for i in range(1, _seiten.size()):
		v.add_child(_seiten[i])
		_seiten[i].visible = false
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
	_knoepfe[i].button_pressed = true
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


## Seite aufschlagen: 0 Übersicht, 1 Berufe, 2 Handel, 3 Leben
func seite(i: int) -> void:
	_seite(i)


func umschalten() -> void:
	visible = not visible
	if visible:
		_sig = "-"
		auffrischen()


func _process(dt: float) -> void:
	if not visible:
		# Ist die Arche ausgeladen, braucht der Planet einen Namen: Das Fenster geht einmal von selbst auf
		var w = main.world if main != null else null
		if not _gefragt and w != null and w.heimat != null and w.heimat.planet == "" and w.heimat.schiff.is_empty() and w.heimat.arche_ab >= 0 and w.heimat.arche() != null and main.bereit and not main.ui.pointer_needed():
			_gefragt = true
			visible = true
			_seite(3)
		return
	_t -= dt
	if _t <= 0.0:
		auffrischen()


# ---------------------------------------------------------------- Handel
func _karte(breit: int, hoch := 0) -> Array:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(breit, hoch)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.10, 0.12, 0.14, 0.75)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(10)
	p.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	p.add_child(v)
	return [p, v]


func _bild(id: String, gr: int) -> TextureRect:
	var ic := TextureRect.new()
	ic.texture = Gfx.icon(id)
	ic.custom_minimum_size = Vector2(gr, gr)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return ic


func _knopf(t: String, was: Callable, breit := 0, hoch := 30) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(breit, hoch)
	b.pressed.connect(func():
		was.call()
		Sfx.play("ui_click", 0.7)
		_t = 0.0)
	return b


func _handel_bauen() -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	v.custom_minimum_size = Vector2(896, 0)
	var kopf := HBoxContainer.new()
	kopf.add_theme_constant_override("separation", 18)
	v.add_child(kopf)
	_handel["cr"] = _text("0 Credits", 22)
	(_handel["cr"] as Label).modulate = Color(1.0, 0.84, 0.42)
	kopf.add_child(_handel["cr"])
	_handel["kapsel"] = _text("", 14)
	(_handel["kapsel"] as Label).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	kopf.add_child(_handel["kapsel"])
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 22)
	v.add_child(h)
	var l := VBoxContainer.new()
	l.add_theme_constant_override("separation", 8)
	l.custom_minimum_size = Vector2(420, 0)
	h.add_child(l)
	l.add_child(_kopf("Aufträge der Erde"))
	_handel["liste"] = VBoxContainer.new()
	(_handel["liste"] as VBoxContainer).add_theme_constant_override("separation", 8)
	l.add_child(_handel["liste"])
	var r := VBoxContainer.new()
	r.add_theme_constant_override("separation", 8)
	r.custom_minimum_size = Vector2(454, 0)
	h.add_child(r)
	r.add_child(_kopf("Bestellen"))
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(454, 470)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	r.add_child(sc)
	var k := VBoxContainer.new()
	k.add_theme_constant_override("separation", 6)
	k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(k)
	_handel["kat"] = []
	for i in D.KATALOG.size():
		var e: Array = D.KATALOG[i]
		var ka := _karte(436)
		var z := HBoxContainer.new()
		z.add_theme_constant_override("separation", 10)
		ka[1].add_child(z)
		z.add_child(_bild(e[0] if e[0] != "" else {"genuss": "berry", "saat": "house_plant"}[e[5]], 40))
		var m := VBoxContainer.new()
		m.add_theme_constant_override("separation", 1)
		m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		z.add_child(m)
		m.add_child(_text(("%d × %s" % [e[1], Data.item_name(e[0])] if int(e[1]) > 1 else Data.item_name(e[0])) if e[0] != "" else {"genuss": "Kaffee und Post", "saat": "Saatgut"}[e[5]], 15))
		if e[3] != "":
			m.add_child(_text(e[3], 12, "Small", 240))
		var b := _knopf("%d Cr" % e[2], func(): Net.request("heimat_order", [i]), 104, 34)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		z.add_child(b)
		_handel["kat"].append([ka[0], b])
		k.add_child(ka[0])
	return v


func _handel_zeigen(h) -> void:
	var hd = h.handel
	_handel["cr"].text = "%d Credits" % hd.credits
	var hof = hd.hof()
	var s := ""
	if hof == null:
		s = "Noch steht kein Frachthof. Erforsche den Außenhandel und stelle einen auf, dann schickt die Erde Aufträge."
	elif hof.power_sat < 0.3:
		s = "Der Frachthof hat zu wenig Strom, die Kapsel bleibt am Boden."
	else:
		s = {"da": "Kapsel steht bereit. Sie startet von selbst, sobald ein Auftrag vollständig ist oder etwas bestellt wurde.", "hoch": "Kapsel ist auf dem Weg nach oben.",
			"oben": "Kapsel ist am Frachter, zurück in %d Sekunden." % ceili(hd.OBEN + hd.RUNTER - float(hd.kapsel["t"])), "runter": "Kapsel ist im Anflug."}[hd.kapsel["z"]]
	var unterwegs: int = hd.bestellt.size() + hd.kapsel["rein"].size()
	if unterwegs > 0:
		s += "  Bestellungen unterwegs: %d." % unterwegs
	_handel["kapsel"].text = s
	(_handel["kapsel"] as Label).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	(_handel["kapsel"] as Label).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sig := str(hd.auftraege.map(func(e): return [e["nr"], e["braucht"].keys().map(func(w): return hd.menge(w)), int((e["bis"] - h.world.time) / 48.0)]), hof != null)
	if sig != str(_handel.get("sig", "")):
		_handel["sig"] = sig
		var l: VBoxContainer = _handel["liste"]
		for c in l.get_children():
			c.queue_free()
		if hof != null and hd.auftraege.is_empty():
			l.add_child(_text("Gerade liegt nichts vor. Der nächste Auftrag kommt gleich.", 14, "Small", 410))
		for e in hd.auftraege:
			var a: Array = D.AUFTRAEGE[e["art"]]
			var ka := _karte(420)
			var o := HBoxContainer.new()
			ka[1].add_child(o)
			var n := _text(a[0], 16)
			n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			o.add_child(n)
			var lo := _text("%d Cr" % e["lohn"], 16)
			lo.modulate = Color(1.0, 0.84, 0.42)
			o.add_child(lo)
			ka[1].add_child(_text("„%s“" % a[1], 12, "Small", 396))
			for w in e["braucht"]:
				var z := HBoxContainer.new()
				z.add_theme_constant_override("separation", 8)
				z.add_child(_bild(w, 26))
				var da: int = mini(hd.menge(w), e["braucht"][w])
				var t := _text(Data.item_name(w), 14)
				t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				z.add_child(t)
				var q := _text("%d / %d" % [da, e["braucht"][w]], 14)
				q.modulate = GUT if da >= int(e["braucht"][w]) else Color(0.82, 0.86, 0.90)
				z.add_child(q)
				ka[1].add_child(z)
			var u := HBoxContainer.new()
			var f := _text("Noch %s Tage Zeit" % ("%.1f" % maxf(0.0, (e["bis"] - h.world.time) / h.world.DAY_LENGTH)).replace(".", ","), 12, "Small")
			f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			f.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			u.add_child(f)
			var nr: int = e["nr"]
			u.add_child(_knopf("Ablehnen", func(): Net.request("heimat_ablehnen", [nr]), 90, 26))
			ka[1].add_child(u)
			l.add_child(ka[0])
	for i in D.KATALOG.size():
		var e: Array = D.KATALOG[i]
		var b: Button = _handel["kat"][i][1]
		var zu: bool = hd.fertig < int(e[4])
		b.text = "ab %d Auftr." % e[4] if zu else "%d Cr" % e[2]
		b.tooltip_text = "Dafür müssen erst %d Aufträge erfüllt sein" % e[4] if zu else ""
		b.disabled = zu or hof == null or hd.credits < int(e[2])
		_handel["kat"][i][0].modulate.a = 0.55 if zu else 1.0


# ---------------------------------------------------------------- Leben: Feste, Ereignisse, Name
func _leben_bauen() -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 22)
	h.custom_minimum_size = Vector2(896, 0)
	var l := VBoxContainer.new()
	l.add_theme_constant_override("separation", 10)
	l.custom_minimum_size = Vector2(430, 0)
	h.add_child(l)
	l.add_child(_kopf("Was gerade los ist"))
	var ka := _karte(430, 112)
	l.add_child(ka[0])
	_leben["titel"] = _text("", 19)
	ka[1].add_child(_leben["titel"])
	_leben["text"] = _text("", 14, "", 406)
	ka[1].add_child(_leben["text"])
	_leben["zeit"] = _text("", 13, "Small", 406)
	ka[1].add_child(_leben["zeit"])
	l.add_child(_kopf("Feiern"))
	_leben["fest"] = _knopf("Stadtfest ansetzen", func(): Net.request("heimat_fest", []), 0, 42)
	l.add_child(_leben["fest"])
	_leben["fest_t"] = _text("", 13, "Small", 430)
	l.add_child(_leben["fest_t"])
	var r := VBoxContainer.new()
	r.add_theme_constant_override("separation", 10)
	r.custom_minimum_size = Vector2(444, 0)
	h.add_child(r)
	r.add_child(_kopf("Der Planet"))
	_leben["name"] = _text("", 26)
	r.add_child(_leben["name"])
	_leben["name_t"] = _text("", 14, "", 440)
	r.add_child(_leben["name_t"])
	var z := HBoxContainer.new()
	z.add_theme_constant_override("separation", 8)
	_leben["zeile"] = z
	r.add_child(z)
	var e := LineEdit.new()
	e.max_length = 24
	e.placeholder_text = "Name des Planeten"
	e.custom_minimum_size = Vector2(300, 40)
	e.add_theme_font_size_override("font_size", 18)
	e.text_submitted.connect(func(_x): _taufen())
	z.add_child(e)
	_leben["feld"] = e
	z.add_child(_knopf("So soll er heißen", _taufen, 134, 40))
	var g := GridContainer.new()
	g.columns = 4
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	_leben["vor"] = g
	r.add_child(g)
	for n in D.PLANETENNAMEN:
		g.add_child(_knopf(n, func(): e.text = n, 104, 30))
	r.add_child(_kopf("Bis hierher"))
	_leben["bilanz"] = _text("", 15, "", 440)
	r.add_child(_leben["bilanz"])
	return h


func _taufen() -> void:
	var t: String = (_leben["feld"] as LineEdit).text.strip_edges()
	if t == "":
		return
	Net.request("heimat_name", [t])
	(_leben["feld"] as LineEdit).release_focus()
	_leben["neu"] = false
	_t = 0.0


func _leben_zeigen(h) -> void:
	var ev = h.ereig
	var w = h.world
	if ev.akt.is_empty():
		_leben["titel"].text = "Alles ruhig" if not h.siedler.is_empty() else "Noch ist niemand hier"
		_leben["text"].text = ("Zuletzt: %s." % str(h.neuigkeit[0]).trim_suffix(".")) if not h.neuigkeit.is_empty() else "Feste, Hochzeiten, eine Grippewelle: Sobald hier Leute leben, passiert auch etwas."
		_leben["zeit"].text = ""
	else:
		_leben["titel"].text = ev.titel()
		_leben["text"].text = ev.text()
		var bis: float = float(ev.akt["ab"]) - w.time
		if D.EREIGNISSE[ev.akt["id"]].get("fest", false):
			_leben["zeit"].text = "Beginnt in %s." % _dauer(bis) if bis > 0.0 else "Läuft noch %s." % _dauer(float(ev.akt["ende"]) - w.time)
		elif ev.akt["id"] == "grippe":
			_leben["zeit"].text = "Medizin im Depot: %d  ·  Ärzte: %d" % [h.ware("medicine"), h.im_beruf("arzt")]
		else:
			_leben["zeit"].text = "Dauert höchstens noch %s." % _dauer(float(ev.akt["ende"]) - w.time)
	_leben["titel"].modulate = FEHLT if D.EREIGNISSE.get(ev.akt.get("id", ""), {}).get("stoerung", false) else Color.WHITE
	var hin: String = ev.hindernis_fest()
	_leben["fest"].disabled = hin != ""
	_leben["fest_t"].text = hin if hin != "" else "Kostet %d Rationen. Danach sind alle zwei Tage lang besser gelaunt." % h.siedler.size()
	var darf: bool = h.arche() != null and h.arche_ab >= 0
	_leben["name"].text = h.planet if h.planet != "" else "Noch ohne Namen"
	_leben["name_t"].text = ("Die Arche ist da, und alle sehen dich an. Wie soll dieser Planet heißen?" if darf else "Einen Namen bekommt er, wenn die Arche gelandet ist.") if h.planet == "" else "95 % wie die Erde. Die letzten fünf Prozent wart ihr."
	_leben["zeile"].visible = darf
	_leben["vor"].visible = darf and h.planet == ""
	var tage := int((w.time - h.erste_landung) / w.DAY_LENGTH) if h.erste_landung > 0.0 else 0
	var b: Array = ["%d Bewohner" % h.siedler.size() + (", %d Kinder" % ev.kinder.size() if ev.kinder.size() > 1 else (", ein Kind" if ev.kinder.size() == 1 else "")), "%d Tage seit der ersten Landung" % tage,
		"%d gepflanzte Bäume" % h.baeume, "%d Straßenstücke" % h.strassen.stuecke.size(), "%d erfüllte Aufträge der Erde" % h.handel.fertig, "%d Feste" % ev.gefeiert]
	if not ev.kinder.is_empty():
		b.append("Hier geboren: " + ", ".join(ev.kinder.slice(-8)))
	_leben["bilanz"].text = "\n".join(b)


func _dauer(s: float) -> String:
	var m := maxi(0, ceili(s))
	return "%d Sekunden" % m if m < 90 else "%d Minuten" % roundi(m / 60.0)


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
	_titel.text = h.planet if h.planet != "" else "Neue Heimat"
	_ring.queue_redraw()
	_berufe_zeigen(h)
	if _seiten[2].visible:
		_handel_zeigen(h)
	if _seiten[3].visible:
		_leben_zeigen(h)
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
				_ruf_text.text = "Landung in %d Sekunden. Bitte den Landeplatz räumen." % maxi(0, ceili(h.anflug_t() - s["t"]))
			"steht":
				_naechst.text = "Die %s ist gelandet" % nx.get("name", "Fähre")
				_ruf_text.text = "%d von %d sind ausgestiegen." % [s["raus"], s["n"]]
			_:
				_naechst.text = "Die Fähre startet"
				_ruf_text.text = ""
		return
	if nx.is_empty():
		_naechst.text = "Hier leben jetzt %d Menschen" % h.siedler.size()
		_ruf.visible = false
		_ruf_text.text = "Mehr sollen es vorerst nicht werden."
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
	var voll := p >= 99.9999
	_ring.draw_string(f, Vector2(190, 44), h.planet if h.planet != "" else ("Ganz wie die Erde" if voll else "95 % wie die Erde"), HORIZONTAL_ALIGNMENT_LEFT, 205, 18, Color.WHITE)
	_ring.draw_multiline_string(f, Vector2(190, 70), "Luft, Wasser, Boden, Wetter und Tiere: Hier können Menschen leben, ganz ohne Schutz." if voll else "Fünf Prozent fehlen noch, bis Menschen hier ohne Schutz leben können. Jeder Abschnitt des Rings ist eines davon.", HORIZONTAL_ALIGNMENT_LEFT, 215, 13, -1, Color(0.72, 0.80, 0.85))

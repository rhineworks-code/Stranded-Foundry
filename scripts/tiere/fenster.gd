extends RefCounted
## Fenster und kleine Tafel für den Partner: Name, Zustand, Bindung, Befehle. Ohne Partner: wer wo lebt.

const Tiere := preload("res://scripts/tiere/tiere.gd")
const UITheme := preload("res://scripts/ui_theme.gd")
const WO := {"rako": 0, "dornruecken": 1, "frostschwinge": 2, "glutmolch": 3, "sporenling": 4}

var ui
var main
var fenster: PanelContainer
var tafel: PanelContainer
var _inhalt: VBoxContainer
var _titel: Label
var _taufe := {}             # {id, art, bio}: ein Tier wartet auf seinen Namen
var _sig := ""
var _name: LineEdit
var _hp: ProgressBar
var _hp_text: Label
var _frei_t := 0
var _t_bild: TextureRect
var _t_name: Label
var _t_hp: ProgressBar
var _t_zeile: Label


func bauen(p_ui, p_main) -> void:
	ui = p_ui
	main = p_main
	var w: Array = ui._window("Dein Partner")
	fenster = w[0]
	_inhalt = w[1]
	_titel = w[2]
	fenster.visible = false
	ui._center(fenster)
	# ---- Tafel links
	tafel = PanelContainer.new()
	tafel.mouse_filter = Control.MOUSE_FILTER_STOP
	tafel.position = Vector2(292, 12)       # rechts neben der Stromanzeige
	tafel.visible = false
	tafel.tooltip_text = "Partner anzeigen (H)"
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tafel.add_child(h)
	_t_bild = _bild(54)
	h.add_child(_t_bild)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(v)
	_t_name = _text("", "Title", 15)
	v.add_child(_t_name)
	_t_hp = _balken(Vector2(118, 8))
	v.add_child(_t_hp)
	_t_zeile = _text("", "Small", 12)
	v.add_child(_t_zeile)
	tafel.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			umschalten())
	ui.root.add_child(tafel)
	ui.root.move_child(tafel, 0)


func _bild(gr: int) -> TextureRect:
	var t := TextureRect.new()
	t.custom_minimum_size = Vector2(gr, gr)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


static func bild(art: String) -> Texture2D:
	return load("res://assets/icons/tiere/%s.png" % art)


func _text(t: String, art: String, gr: int) -> Label:
	var l := Label.new()
	l.text = t
	if art != "":
		l.theme_type_variation = art
	l.add_theme_font_size_override("font_size", gr)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _balken(gr: Vector2) -> ProgressBar:
	var b := ProgressBar.new()
	b.custom_minimum_size = gr
	b.show_percentage = false
	b.max_value = 1.0
	b.step = 0.001
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_theme_stylebox_override("background", UITheme.box(Color(0.05, 0.05, 0.055), Color(0, 0, 0), 1, 2, 0.0))
	b.add_theme_stylebox_override("fill", UITheme.box(Color(0.42, 0.78, 0.42), Color(0.2, 0.4, 0.2), 0, 2, 0.0))
	return b


func _knopf(t: String, f: Callable, an := false, breit := 0) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(breit, 36)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if an:
		b.modulate = Color(1.0, 0.85, 0.5)
	b.pressed.connect(f)
	return b


func schreibt() -> bool:
	return fenster.visible and _name != null and is_instance_valid(_name) and _name.has_focus()


func umschalten() -> void:
	if fenster.visible:
		fenster.visible = false
		return
	_taufe = {}
	ui.close_windows()
	fenster.visible = true
	_neu()


## Ein Tier vertraut dem Spieler: Namen aussuchen und als Partner nehmen
func taufen(a: Dictionary) -> void:
	_taufe = {"id": a["id"], "art": a["art"], "bio": a["bio"]}
	ui.close_windows()
	fenster.visible = true
	_neu()
	_name.grab_focus()
	_name.select_all()


func _leeren() -> void:
	for i in range(_inhalt.get_child_count() - 1, 1, -1):
		var k := _inhalt.get_child(i)
		_inhalt.remove_child(k)
		k.queue_free()
	_name = null


func _neu() -> void:
	_leeren()
	_sig = _signatur()
	_frei_t = 0
	var wer: String = Net.wer()
	if not _taufe.is_empty():
		_taufe_zeigen(wer)
	elif main.world.tiere.partner.has(wer):
		_partner_zeigen(main.world.tiere.partner[wer])
	else:
		_uebersicht()
	fenster.reset_size()


func _signatur() -> String:
	var p: Dictionary = main.world.tiere.partner.get(Net.wer(), {})
	return "%s|%s|%s|%d|%s|%d" % [p.get("art", ""), p.get("name", ""), p.get("modus", ""), Tiere.stufe(float(p.get("xp", 0.0))), str(_taufe), main.world.inv_count(Tiere.futter(p["art"], p["bio"])) if not p.is_empty() else 0]


func _kopf(art: String) -> VBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 18)
	var pl := PanelContainer.new()
	pl.add_theme_stylebox_override("panel", UITheme.inner_box())
	var b := _bild(190)
	b.texture = bild(art)
	pl.add_child(b)
	h.add_child(pl)
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(420, 0)
	v.add_theme_constant_override("separation", 7)
	h.add_child(v)
	_inhalt.add_child(h)
	return v


func _absatz(t: String, breite := 420) -> Label:
	var l := _text(t, "", 15)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(breite, 0)
	return l


func _eingabe(t: String) -> LineEdit:
	_name = LineEdit.new()
	_name.text = t
	_name.max_length = 18
	_name.custom_minimum_size = Vector2(260, 36)
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return _name


func _taufe_zeigen(wer: String) -> void:
	var d: Dictionary = Tiere.ARTEN[_taufe["art"]]
	_titel.text = "Ein neuer Freund"
	var v := _kopf(_taufe["art"])
	v.add_child(_text("%s vertraut dir" % d["name"], "Title", 20))
	v.add_child(_absatz(d["text"]))
	var h := HBoxContainer.new()
	h.add_child(_text("Name", "", 15))
	h.add_child(_eingabe(_vorschlag(_taufe["art"])))
	v.add_child(h)
	var alt: Dictionary = main.world.tiere.partner.get(wer, {})
	if not alt.is_empty():
		var l := _absatz("Du kannst nur einen Partner haben. %s kehrt dann in die Wildnis zurück." % alt["name"])
		l.add_theme_color_override("font_color", Color(1.0, 0.78, 0.45))
		v.add_child(l)
	var z := HBoxContainer.new()
	z.add_theme_constant_override("separation", 8)
	var ja := func():
		Net.request("tier_partner", [_taufe["id"], wer, _name.text, _taufe["art"], _taufe["bio"]])
		Sfx.play("tier_" + _taufe["art"], 0.9, 0.05)
		_taufe = {}
		fenster.visible = false
	_name.text_submitted.connect(func(_x): ja.call())
	z.add_child(_knopf("Als Partner nehmen", ja, true))
	z.add_child(_knopf("Nur Freunde bleiben", func():
		_taufe = {}
		fenster.visible = false))
	v.add_child(z)


static func _vorschlag(art: String) -> String:
	var l: Array = {"rako": ["Kiro", "Mika", "Funke", "Nala"], "dornruecken": ["Brocken", "Hilda", "Rufus", "Kaktus"], "frostschwinge": ["Skadi", "Yuki", "Eira", "Nordri"], "glutmolch": ["Ember", "Lavo", "Pyro", "Glimmer"], "sporenling": ["Lumi", "Morchel", "Plopp", "Nimbus"]}.get(art, ["Freund"])
	return l.pick_random()


func _partner_zeigen(p: Dictionary) -> void:
	var wer: String = Net.wer()
	var d: Dictionary = Tiere.ARTEN[p["art"]]
	_titel.text = "Dein Partner"
	var v := _kopf(p["art"])
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	h.add_child(_eingabe(p["name"]))
	var taufen_f := func():
		Net.request("tier_name", [wer, _name.text])
		_name.release_focus()
	_name.text_submitted.connect(func(_x): taufen_f.call())
	var k := _knopf("Umbenennen", taufen_f, false, 120)
	k.size_flags_horizontal = Control.SIZE_SHRINK_END
	h.add_child(k)
	v.add_child(h)
	v.add_child(_text("%s aus der Region %s" % [d["name"], Tiere.REGION[int(p["bio"])]], "Small", 14))
	_hp = _balken(Vector2(420, 14))
	v.add_child(_hp)
	_hp_text = _text("", "Small", 13)
	v.add_child(_hp_text)
	var st := Tiere.stufe(float(p["xp"]))
	v.add_child(_text("Bindung  %s   %s" % ["♥".repeat(st) + "♡".repeat(5 - st), ["frisch kennengelernt", "gute Freunde", "eingespielt", "unzertrennlich", "ein Herz und eine Seele"][st - 1]], "", 16))
	v.add_child(_absatz(d["text"]))
	var f := Tiere.futter(p["art"], p["bio"])
	var z := HBoxContainer.new()
	z.add_theme_constant_override("separation", 8)
	for m in Tiere.MODI:
		z.add_child(_knopf({"folgen": "Folgen", "warten": "Hier warten", "wachen": "Ort bewachen"}[m], func(): Net.request("tier_befehl", [wer, m]); Sfx.play("tier_" + p["art"], 0.7, 0.08), p["modus"] == m))
	_inhalt.add_child(z)
	var y := HBoxContainer.new()
	y.add_theme_constant_override("separation", 8)
	var n: int = main.world.inv_count(f)
	var fb := _knopf("%s geben (%d)" % [Data.item_name(f), n], func(): main.tier_versorgen(main.world.tiere.partner_tier(wer), true))
	fb.icon = Gfx.icon(f)
	fb.expand_icon = true
	fb.disabled = n <= 0
	y.add_child(fb)
	var frei := _knopf("Freilassen", func(): pass)
	frei.pressed.connect(func():
		_frei_t += 1
		if _frei_t >= 2:
			Net.request("tier_frei", [wer])
			fenster.visible = false
		else:
			frei.text = "Wirklich freilassen?"
			frei.modulate = Color(1.0, 0.6, 0.5))
	y.add_child(frei)
	_inhalt.add_child(y)


func _uebersicht() -> void:
	_titel.text = "Tiere und Partner"
	_inhalt.add_child(_absatz("Du hast noch keinen Partner. In jeder Region lebt eine Art, die dich begleiten und dir gegen Aliens helfen kann. Geh mit [Strg] langsam heran und gib ihr dreimal ihr Lieblingsfutter [H].", 640))
	for art in WO:
		var d: Dictionary = Tiere.ARTEN[art]
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 14)
		var b := _bild(62)
		b.texture = bild(art)
		h.add_child(b)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 1)
		v.custom_minimum_size = Vector2(400, 0)
		v.add_child(_text("%s  ·  %s" % [d["name"], Tiere.REGION[WO[art]]], "Title", 16))
		v.add_child(_text(d["kurz"], "", 14))
		h.add_child(v)
		var f := Tiere.futter(art, WO[art])
		var fi := _bild(34)
		fi.texture = Gfx.icon(f)
		h.add_child(fi)
		var ft := _text("%s\n%s" % [Data.item_name(f), {"berry": "beim Fällen im Grasland", "thorn_fruit": "beim Fällen in der Wüste", "frost_berry": "beim Fällen im Eis", "coal": "Erzfelder", "glow_spore": "Pilze und Sporenfelder"}[f]], "Small", 13)
		h.add_child(ft)
		_inhalt.add_child(h)


## jedes Bild: Tafel und offenes Fenster nachführen
func auffrischen() -> void:
	var wer: String = Net.wer()
	var p: Dictionary = main.world.tiere.partner.get(wer, {})
	tafel.visible = not p.is_empty() and not main.outro
	if not p.is_empty():
		# auf schmalen Bildschirmen unter die Stromanzeige, damit oben Platz für das Kompassband bleibt
		var st: Control = ui.strom_tafel
		if ui.root.size.x * 0.5 - (st.position.x + st.size.x + 10.0 + tafel.size.x) < 260.0:
			tafel.position = Vector2(st.position.x, st.position.y + st.size.y + 8.0)
		else:
			tafel.position = Vector2(st.position.x + st.size.x + 10.0, st.position.y)
		if ui.players_label != null:
			ui.players_label.position.y = maxf(96.0, tafel.position.y + tafel.size.y + 6.0) if tafel.position.x < 100.0 else 96.0
		var a: Variant = main.world.tiere.partner_tier(wer)
		var mx := Tiere.hp_max(p["art"], Tiere.stufe(float(p["xp"])))
		var k := clampf(float(p["hp"]) / mx, 0.0, 1.0)
		if _t_name.text != p["name"]:
			_t_name.text = p["name"]
		_t_bild.texture = bild(p["art"])
		_t_hp.value = k
		_t_hp.modulate = Color(1.0, 0.45, 0.35) if k < 0.35 else Color.WHITE
		var z: String = "erschöpft" if float(p.get("aus", 0.0)) > 0.0 else ("kämpft" if a != null and (a["tun"] == "angriff" or int(a.get("feind", -1)) >= 0) else ("schläft" if a != null and a["tun"] == "schlaf" else Tiere.MODI[p["modus"]]))
		_t_zeile.text = z
		if fenster.visible and _taufe.is_empty() and _hp != null and is_instance_valid(_hp):
			_hp.value = k
			_hp_text.text = "%d von %d Lebenspunkten  ·  %s" % [int(p["hp"]), int(mx), z]
	if fenster.visible and not schreibt() and _signatur() != _sig:
		_neu()

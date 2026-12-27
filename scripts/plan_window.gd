extends PanelContainer
## Fenster „Baupläne“ [F2]: Werkzeuge (kopieren, einfügen, Fläche abreißen und aufrüsten, rückgängig) und die eigene Sammlung.

const Plan := preload("res://scripts/plan.gd")
const Menue := preload("res://scripts/bau/menue.gd")

var main = null
var ui = null
var _liste: VBoxContainer
var _bild: Control
var _name: LineEdit
var _info: Label
var _akt: Array = []               # Knöpfe, die einen gewählten Plan brauchen
var _plaene: Array = []
var _wahl := {}
var _auto: CheckButton
var _geist: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	add_child(v)
	var kopf := HBoxContainer.new()
	var t := _label("Baupläne", "Title", 22)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kopf.add_child(t)
	kopf.add_child(_knopf("✕", func(): visible = false, Vector2(30, 28)))
	v.add_child(kopf)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	v.add_child(h)
	# ---- Werkzeuge
	var w := VBoxContainer.new()
	w.custom_minimum_size = Vector2(284, 0)
	w.add_theme_constant_override("separation", 5)
	h.add_child(w)
	w.add_child(_label("Werkzeuge", "Title", 14))
	for e in [["Fläche kopieren", "Strg + C", func(): _los("kopieren")], ["Fläche ausschneiden", "Strg + X", func(): _los("ausschneiden")],
			["Zuletzt Kopiertes einfügen", "Strg + V", func(): _einfuegen(main.planer.ablage)], ["Fläche abreißen", "Entf", func(): _los("abriss")],
			["Fläche aufrüsten", "", func(): _los("aufruesten")], ["Rückgängig", "Strg + Z", func(): main.planer.rueckgaengig()], ["Wiederholen", "Strg + Y", func(): main.planer.wiederholen()]]:
		var b := _knopf(e[0], e[2], Vector2(284, 36))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		if e[1] != "":
			b.tooltip_text = "Taste: " + e[1]
			var l := _label(e[1], "Small", 12)
			l.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
			l.grow_horizontal = Control.GROW_DIRECTION_BEGIN
			l.grow_vertical = Control.GROW_DIRECTION_BOTH
			l.offset_right = -8
			l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(l)
		w.add_child(b)
	var lz := Control.new()
	lz.size_flags_vertical = Control.SIZE_EXPAND_FILL
	w.add_child(lz)
	_geist = _label("", "Small", 13)
	_geist.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_geist.custom_minimum_size = Vector2(284, 0)
	w.add_child(_geist)
	_auto = CheckButton.new()
	_auto.text = "Vorgemerktes selbst bauen"
	_auto.focus_mode = Control.FOCUS_NONE
	_auto.add_theme_font_size_override("font_size", 13)
	_auto.toggled.connect(func(on: bool): main.planer.auto_bau = on)
	w.add_child(_auto)
	w.add_child(_knopf("Alles Vorgemerkte löschen", func():
		var g: Array = main.world.geister.keys().map(func(p): return [p.x, p.y])
		if not g.is_empty():
			Net.request("geist_weg", [g])
		if not main.world.geister_t.is_empty():
			Net.request("geist_t_weg", [main.world.geister_t.keys()])
		_auffrischen(), Vector2(284, 32)))
	# ---- Sammlung
	var m := VBoxContainer.new()
	m.add_theme_constant_override("separation", 5)
	h.add_child(m)
	m.add_child(_label("Meine Sammlung", "Title", 14))
	var ip := PanelContainer.new()
	ip.theme_type_variation = "Inner"
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(300, 420)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_liste = VBoxContainer.new()
	_liste.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_liste.add_theme_constant_override("separation", 3)
	sc.add_child(_liste)
	ip.add_child(sc)
	m.add_child(ip)
	m.add_child(_knopf("Aus geteiltem Text laden", _aus_text, Vector2(300, 34)))
	# ---- Vorschau
	var r := VBoxContainer.new()
	r.custom_minimum_size = Vector2(380, 0)
	r.add_theme_constant_override("separation", 7)
	h.add_child(r)
	_name = LineEdit.new()
	_name.max_length = 60
	_name.placeholder_text = "Name des Bauplans"
	_name.custom_minimum_size = Vector2(380, 34)
	_name.text_submitted.connect(func(_x): _name.release_focus())
	_name.focus_exited.connect(_umbenennen)
	r.add_child(_name)
	var bp := PanelContainer.new()
	bp.theme_type_variation = "Inner"
	_bild = Control.new()
	_bild.custom_minimum_size = Vector2(368, 260)
	_bild.clip_contents = true
	_bild.draw.connect(_male)
	bp.add_child(_bild)
	r.add_child(bp)
	_info = _label("", "Small", 13)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.custom_minimum_size = Vector2(380, 78)
	r.add_child(_info)
	var k1 := HBoxContainer.new()
	k1.add_theme_constant_override("separation", 6)
	r.add_child(k1)
	var k2 := HBoxContainer.new()
	k2.add_theme_constant_override("separation", 6)
	r.add_child(k2)
	for e in [[k1, "Einfügen", func(): _einfuegen(_wahl)], [k1, "Drehen", func():
				var id: String = _wahl.get("id", "")
				_wahl = Plan.drehe(_wahl)
				if id != "":
					_wahl["id"] = id
				_zeigen()],
			[k2, "In Sammlung legen", _speichern], [k2, "Als Text kopieren", _als_text], [k2, "Löschen", _loeschen]]:
		var b := _knopf(e[1], e[2], Vector2(0, 38))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		e[0].add_child(b)
		_akt.append(b)
	var hint := _label("Umschalt + Rechtsklick auf ein Gebäude merkt sich Rezept und Einstellungen, Umschalt + Linksklick überträgt sie. Was beim Einfügen an Material fehlt, bleibt als blauer Umriss stehen und baut sich, sobald du mit dem Material danebenstehst.", "Small", 13)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size = Vector2(900, 0)
	v.add_child(hint)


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
		Sfx.play("ui_click", 0.7)
		f.call())
	return b


func schreibt() -> bool:
	return visible and _name.has_focus()


func oeffnen() -> void:
	visible = true
	if not Plan.leer(main.planer.ablage) and not _wahl.has("id"):
		_wahl = main.planer.ablage
	_laden()
	_auffrischen()


func _los(was: String) -> void:
	visible = false
	main.planer.beginne(was)


func _einfuegen(p: Dictionary) -> void:
	if Plan.leer(p):
		ui.toast("Noch nichts kopiert", Color(1, 0.8, 0.5))
		return
	visible = false
	main.planer.nimm(p)


func _laden() -> void:
	_plaene = Plan.liste()
	for c in _liste.get_children():
		c.queue_free()
	if not Plan.leer(main.planer.ablage):
		_liste.add_child(_zeile(main.planer.ablage, "Zuletzt kopiert"))
	for p in _plaene:
		_liste.add_child(_zeile(p, str(p["n"])))
	if _plaene.is_empty():
		var l := _label("Noch keine Pläne gespeichert.\nKopiere eine Fläche und lege sie mit „In Sammlung legen“ hier ab. Die Sammlung gilt für alle deine Spielstände.", "Small", 13)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(270, 0)
		_liste.add_child(l)
	_zeigen()


func _zeile(p: Dictionary, name_: String) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 44)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.clip_text = true
	b.text = "%s\n%d × %d · %d Teile" % [name_ if name_ != "" else "Ohne Namen", p["w"], p["h"], Plan.zahl(p)]
	b.add_theme_font_size_override("font_size", 13)
	b.pressed.connect(func():
		_wahl = p
		Sfx.play("ui_click", 0.6)
		_zeigen())
	return b


func _zeigen() -> void:
	var da := not Plan.leer(_wahl)
	_name.text = str(_wahl.get("n", "")) if da else ""
	_name.editable = da
	for b in _akt:
		b.disabled = not da
	_akt[2].text = "Gespeichert" if _wahl.has("id") else "In Sammlung legen"
	_akt[2].disabled = not da or _wahl.has("id")
	_akt[4].disabled = not _wahl.has("id")
	if da:
		var inv: Dictionary = main.world.inventory
		var l := []
		var d := Plan.bedarf(_wahl)
		var ks: Array = d.keys()
		ks.sort_custom(func(a, b): return d[a] > d[b])
		for k in ks:
			l.append("%d × %s%s" % [d[k], Data.item_name(k), "" if int(inv.get(k, 0)) >= d[k] else " (hast %d)" % int(inv.get(k, 0))])
		var s := ", ".join(l)
		if not _wahl["t"].is_empty():
			s += ("\n" if s != "" else "") + "%d Hallenteile: %s" % [_wahl["t"].size(), Menue.kosten_text(Plan.material(_wahl), inv)]
		_info.text = s
	else:
		_info.text = "Wähle links einen Plan oder kopiere eine Fläche deiner Fabrik."
	_bild.queue_redraw()


func _auffrischen() -> void:
	_auto.set_pressed_no_signal(main.planer.auto_bau)
	var n: int = main.world.geister.size() + main.world.geister_t.size()
	_geist.text = "Nichts vorgemerkt" if n == 0 else "%d Teile vorgemerkt" % n


## Draufsicht aus Symbolen
func _male() -> void:
	if Plan.leer(_wahl):
		return
	var gr := _bild.size
	var k := minf((gr.x - 12.0) / _wahl["w"], (gr.y - 12.0) / _wahl["h"])
	k = minf(k, 34.0)
	var o := (gr - Vector2(_wahl["w"], _wahl["h"]) * k) * 0.5
	_bild.draw_rect(Rect2(o, Vector2(_wahl["w"], _wahl["h"]) * k), Color(0.16, 0.24, 0.34, 0.55))
	for i in int(_wahl["w"]) + 1:
		if k >= 7.0:
			_bild.draw_line(o + Vector2(i * k, 0), o + Vector2(i * k, _wahl["h"] * k), Color(1, 1, 1, 0.05))
	for i in int(_wahl["h"]) + 1:
		if k >= 7.0:
			_bild.draw_line(o + Vector2(0, i * k), o + Vector2(_wahl["w"] * k, i * k), Color(1, 1, 1, 0.05))
	for e in _wahl["t"]:
		var s := Vector2(Plan.Bauwerk.size_of(e[0], e[6]))
		if Plan.Bauwerk.is_edge(e[0]):
			_bild.draw_line(o + Vector2(e[3], e[4]) * k, o + (Vector2(e[3], e[4]) + s) * k, Color(0.85, 0.9, 1.0, 0.75), 2.0)
		else:
			_bild.draw_rect(Rect2(o + Vector2(e[3], e[4]) * k, s * k), Color(0.7, 0.75, 0.8, 0.10))
	for e in _wahl["b"]:
		var s := Vector2(Data.building_size(e[0], e[3])) * k
		var p: Vector2 = o + Vector2(e[1], e[2]) * k
		var ic: Texture2D = Gfx.icon(e[0])
		if s.x > 9.0 and not Data.is_flat_belt(e[0]):
			_bild.draw_rect(Rect2(p + Vector2.ONE, s - Vector2.ONE * 2.0), Color(0, 0, 0, 0.35))
			_bild.draw_rect(Rect2(p + Vector2.ONE, s - Vector2.ONE * 2.0), Color(1, 1, 1, 0.22), false, 1.0)
		if Data.is_flat_belt(e[0]):
			var c: Color = Data.BELT_COL[Data.tier(e[0])]
			_bild.draw_rect(Rect2(p + s * 0.1, s * 0.8), Color(c, 0.5))
			var d := Vector2(Data.DIRS[e[3]]) * k * 0.28
			if k > 6.0:
				_bild.draw_colored_polygon(PackedVector2Array([p + s * 0.5 + d, p + s * 0.5 - d * 0.5 + d.orthogonal(), p + s * 0.5 - d * 0.5 - d.orthogonal()]), Color(1, 1, 1, 0.85))
		elif ic != null:
			var m := minf(s.x, s.y) * 0.86
			_bild.draw_texture_rect(ic, Rect2(p + (s - Vector2(m, m)) * 0.5, Vector2(m, m)), false)


func _umbenennen() -> void:
	if Plan.leer(_wahl) or _name.text.strip_edges() == str(_wahl.get("n", "")):
		return
	_wahl["n"] = _name.text.strip_edges()
	if _wahl.has("id"):
		Plan.speichere(_wahl)
		_laden()


func _speichern() -> void:
	var p: Dictionary = _wahl.duplicate(true)
	p.erase("id")
	p["n"] = _name.text.strip_edges()
	if p["n"] == "":
		p["n"] = "Bauplan %d" % (_plaene.size() + 1)
	p["id"] = Plan.speichere(p)
	if p["id"] == "":
		ui.toast("Der Plan ließ sich nicht speichern", Color(1, 0.6, 0.4))
		return
	_wahl = p
	ui.toast("„%s“ liegt in deiner Sammlung" % p["n"], Color(0.7, 1.0, 0.8))
	_laden()


func _loeschen() -> void:
	Plan.loesche(str(_wahl.get("id", "")))
	_wahl = {}
	_laden()


func _als_text() -> void:
	var p := _wahl.duplicate(true)
	p.erase("id")
	DisplayServer.clipboard_set(Plan.als_text(p))
	ui.toast("Text liegt in der Zwischenablage – so lässt sich der Plan verschicken", Color(0.7, 1.0, 0.8))


func _aus_text() -> void:
	var p := Plan.aus_text(DisplayServer.clipboard_get())
	if p.is_empty():
		ui.toast("In der Zwischenablage steht kein Bauplan", Color(1, 0.8, 0.5))
		return
	_wahl = p
	_zeigen()
	ui.toast("Bauplan geladen: %s" % (p["n"] if p["n"] != "" else "ohne Namen"), Color(0.7, 1.0, 0.8))

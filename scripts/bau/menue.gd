extends PanelContainer
## Baumenü für Hallen [Y]: Gruppen links, Teile mit Bild rechts, darunter Werkstoff, Farbe und Werkzeuge.

const Teile := preload("res://scripts/bau/teile.gd")

var main = null
var ui = null
var kat := 0
var _knoepfe: Array = []
var _raster: GridContainer
var _werk: HBoxContainer
var _farben: HBoxContainer
var _titel: Label
var _info: Label
var _text: LineEdit
var _text_reihe: HBoxContainer
var _dach: Button
var _zeig := ""
static var _bilder := {}


static func bild(id: String) -> Texture2D:
	if not _bilder.has(id):
		var p := "res://assets/icons/bau/%s.png" % id
		_bilder[id] = load(p) if ResourceLoader.exists(p) else null
	return _bilder[id]


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	add_child(v)
	var kopf := HBoxContainer.new()
	var t := _label("Hallen & Gebäude", "Title", 22)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kopf.add_child(t)
	kopf.add_child(_knopf("✕", func(): visible = false, Vector2(30, 28)))
	v.add_child(kopf)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	v.add_child(h)
	var links := VBoxContainer.new()
	links.custom_minimum_size = Vector2(190, 0)
	links.add_theme_constant_override("separation", 4)
	h.add_child(links)
	for i in Teile.KAT.size():
		var b := _knopf(Teile.KAT[i], func(): _gruppe(i), Vector2(190, 36))
		b.toggle_mode = true
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.set_meta("pad_reiter", "hallen")
		links.add_child(b)
		_knoepfe.append(b)
	var lz := Control.new()
	lz.size_flags_vertical = Control.SIZE_EXPAND_FILL
	links.add_child(lz)
	links.add_child(_knopf("Umfärben", func(): _los("farbe"), Vector2(190, 36)))
	links.add_child(_knopf("Abreißen", func(): _los("abriss"), Vector2(190, 36)))
	_dach = _knopf("", func():
		main.view.bv.modus = (main.view.bv.modus + 1) % 3
		_auffrischen(), Vector2(190, 36))
	_dach.add_theme_font_size_override("font_size", 12)
	links.add_child(_dach)
	var rechts := VBoxContainer.new()
	rechts.add_theme_constant_override("separation", 8)
	h.add_child(rechts)
	var innen := PanelContainer.new()
	innen.theme_type_variation = "Inner"
	rechts.add_child(innen)
	var roll := ScrollContainer.new()
	roll.custom_minimum_size = Vector2(812, 372)
	roll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	innen.add_child(roll)
	_raster = GridContainer.new()
	_raster.columns = 7
	_raster.add_theme_constant_override("h_separation", 6)
	_raster.add_theme_constant_override("v_separation", 6)
	roll.add_child(_raster)
	var info := VBoxContainer.new()
	info.custom_minimum_size = Vector2(812, 74)
	_titel = _label("", "Title", 16)
	_info = _label("", "Small", 13)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.custom_minimum_size = Vector2(812, 0)
	info.add_child(_titel)
	info.add_child(_info)
	rechts.add_child(info)
	_werk = _reihe(rechts, "Werkstoff")
	_farben = _reihe(rechts, "Farbe")
	for i in Teile.FARBEN.size():
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(38, 30)
		b.tooltip_text = Teile.FARBEN[i][0]
		b.pressed.connect(func():
			main.bau.c = i
			_auffrischen())
		_farben.add_child(b)
	_text_reihe = _reihe(rechts, "Beschriftung")
	_text = LineEdit.new()
	_text.custom_minimum_size = Vector2(420, 32)
	_text.max_length = 60
	_text.placeholder_text = "z. B. Eisenschmelze 1"
	_text.text_changed.connect(func(x: String): main.bau.text = x)
	_text.text_submitted.connect(func(_x): _text.release_focus())
	_text_reihe.add_child(_text)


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


func _reihe(v: VBoxContainer, name_: String) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 5)
	var l := _label(name_, "Small", 13)
	l.custom_minimum_size = Vector2(92, 0)
	h.add_child(l)
	v.add_child(h)
	return h


func schreibt() -> bool:
	return visible and _text.has_focus()


func oeffnen() -> void:
	visible = true
	if not Teile.get_teil(main.bau.k).is_empty():
		kat = int(Teile.get_teil(main.bau.k)["kat"])
	main.bau.aus()
	_gruppe(kat)


func _gruppe(i: int) -> void:
	kat = i
	for x in _raster.get_children():
		x.queue_free()
	_zeig = ""
	for id in Teile.alle():
		var d := Teile.get_teil(id)
		if int(d["kat"]) != i:
			continue
		if _zeig == "":
			_zeig = id
		var b := Button.new()
		b.theme_type_variation = "Slot"
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(110, 118)
		var v := VBoxContainer.new()
		v.set_anchors_preset(Control.PRESET_FULL_RECT)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		var tr := TextureRect.new()
		tr.texture = bild(id)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.custom_minimum_size = Vector2(76, 74)
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(tr)
		var l := _label(d["name"], "Small", 11)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(104, 30)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(l)
		b.add_child(v)
		b.mouse_entered.connect(func():
			_zeig = id
			_beschreiben())
		b.pressed.connect(func(): _los(id))
		_raster.add_child(b)
	_auffrischen()


func _los(id: String) -> void:
	Sfx.play("ui_click", 0.7)
	main.bau.waehlen(id)
	visible = false


func _auffrischen() -> void:
	for i in _knoepfe.size():
		_knoepfe[i].set_pressed_no_signal(i == kat)
	_dach.text = main.view.bv.modus_text() + "  [X]"
	# Werkstoffe aller Teile dieser Gruppe
	for x in _werk.get_children().slice(1):
		x.queue_free()
	var gruppen := []
	for id in Teile.alle():
		var d := Teile.get_teil(id)
		if int(d["kat"]) == kat and d["werk"] != "" and not gruppen.has(d["werk"]):
			gruppen.append(d["werk"])
	_werk.visible = not gruppen.is_empty()
	for g in gruppen:
		if g != gruppen[0]:
			_werk.add_child(_label(" · ", "Small", 13))
		for w in Teile.WERK[g]:
			var b := _knopf(w[1], func():
				main.bau.werk[g] = w[0]
				_auffrischen(), Vector2(0, 30))
			b.toggle_mode = true
			b.add_theme_font_size_override("font_size", 12)
			b.set_pressed_no_signal(main.bau.werk[g] == w[0])
			_werk.add_child(b)
	for i in Teile.FARBEN.size():
		var b: Button = _farben.get_child(i + 1)
		var an: bool = main.bau.c == i
		for s in ["normal", "hover", "pressed"]:
			var sb := StyleBoxFlat.new()
			sb.bg_color = Teile.FARBEN[i][1]
			sb.set_border_width_all(3 if an else 1)
			sb.border_color = Color(1.0, 0.72, 0.2) if an else (Color(0.9, 0.9, 0.9) if s == "hover" else Color(0.05, 0.05, 0.05))
			sb.set_corner_radius_all(3)
			b.add_theme_stylebox_override(s, sb)
	_text_reihe.visible = kat == 9
	_text.text = main.bau.text
	_beschreiben()


func _beschreiben() -> void:
	var d := Teile.get_teil(_zeig)
	if d.is_empty():
		return
	_titel.text = d["name"]
	var t := kosten_text(d["kost"], main.world.inventory) if not d["kost"].is_empty() else "Kosten: Summe der Teile, wird beim Aufziehen angezeigt"
	if d.has("text"):
		t += "\n" + str(d["text"])
	_info.text = t


static func kosten_text(k: Dictionary, inv: Dictionary) -> String:
	var l := []
	for i in k:
		l.append("%d × %s (%d vorhanden)" % [int(k[i]), Data.item_name(i), int(inv.get(i, 0))])
	return "Kosten: " + ",  ".join(l)

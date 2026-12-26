extends PanelContainer
## Kleine Leiste unten, solange gebaut wird: Teil, Kosten, Hinweis, Tasten.

const Teile := preload("res://scripts/bau/teile.gd")
const Bauwerk := preload("res://scripts/bau/bauwerk.gd")
const Menue := preload("res://scripts/bau/menue.gd")

var main = null
var _bild: TextureRect
var _name: Label
var _kosten: HBoxContainer
var _hinweis: Label
var _tasten: Label
var _sig := ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(h)
	_bild = TextureRect.new()
	_bild.custom_minimum_size = Vector2(64, 64)
	_bild.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bild.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	h.add_child(_bild)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 2)
	h.add_child(v)
	var o := HBoxContainer.new()
	o.add_theme_constant_override("separation", 14)
	v.add_child(o)
	_name = Label.new()
	_name.theme_type_variation = "Title"
	_name.add_theme_font_size_override("font_size", 16)
	o.add_child(_name)
	_kosten = HBoxContainer.new()
	_kosten.add_theme_constant_override("separation", 8)
	o.add_child(_kosten)
	_hinweis = Label.new()
	v.add_child(_hinweis)
	_tasten = Label.new()
	_tasten.theme_type_variation = "Small"
	_tasten.add_theme_font_size_override("font_size", 12)
	v.add_child(_tasten)
	for q in find_children("*", "Control", true, false):
		q.mouse_filter = Control.MOUSE_FILTER_IGNORE


## Tastenzeile, solange der Controller benutzt wird
func _pad(k: String) -> String:
	var e = Eingabe
	var o := []
	match k:
		"abriss":
			o = [[e.knopf_text("bauen"), "halten: abreißen, das Material kommt zurück"]]
		"farbe":
			o = [[e.knopf_text("bauen"), "umfärben"]]
		_:
			o = [[e.knopf_text("bauen"), "setzen, gehalten ziehen"], [e.knopf_text("abbauen"), "abreißen"], [char(e.KREUZ_QUER), "drehen"], [char(e.KREUZ_SENK), "Höhe"], [e.knopf_text("tier"), "halten: frei setzen"], [e.knopf_text("leiste_r"), "Teil übernehmen"]]
	o.append([e.knopf_text("inventar"), "Baumenü"])
	o.append([e.knopf_text("zurueck"), "fertig"])
	return "    ".join(o.map(func(h): return "%s %s" % h))


func auffrischen() -> void:
	var b = main.bau
	visible = b.an() and not main.outro
	if not visible:
		_sig = ""
		return
	_hinweis.text = b.hinweis if b.hinweis != "" else " "
	var fehlt := false
	for f in b.fehler:
		fehlt = fehlt or f != ""
	_hinweis.add_theme_color_override("font_color", Color(1.0, 0.62, 0.42) if fehlt else Color(0.80, 0.90, 0.95))
	var kost := Bauwerk.cost_sum(b.plan)
	var inv: Dictionary = main.world.inventory
	var sig := str(Eingabe.pad, b.k, b.c, b.werk, kost, kost.keys().map(func(i): return inv.get(i, 0)))
	if sig == _sig:
		return
	_sig = sig
	var d := Teile.get_teil(b.k)
	_bild.texture = Menue.bild(b.k) if not d.is_empty() else null
	_bild.visible = _bild.texture != null
	match b.k:
		"abriss":
			_name.text = "Abreißen"
			_tasten.text = "Linksklick halten: Teile abreißen, das Material kommt zurück  ·  [Y] Baumenü  ·  [X] Dächer  ·  [Esc] fertig"
		"farbe":
			_name.text = "Umfärben:  " + str(Teile.FARBEN[b.c][0])
			_tasten.text = "Linksklick: Teil in Werkstoff und Farbe ändern  ·  [Y] Baumenü  ·  [X] Dächer  ·  [Esc] fertig"
		_:
			_name.text = d["name"]
			_tasten.text = "Klick setzen, ziehen für mehrere  ·  Rechtsklick abreißen  ·  [R] drehen  ·  [Bild↑/↓] Höhe  ·  [Umschalt] frei setzen  ·  [P] Teil übernehmen  ·  [X] Dächer  ·  [Y] Menü"
	if Eingabe.pad:
		_tasten.text = _pad(b.k)
	for x in _kosten.get_children():
		x.queue_free()
	for i in kost:
		var da := int(inv.get(i, 0))
		var tr := TextureRect.new()
		tr.texture = Gfx.icon(i)
		tr.custom_minimum_size = Vector2(22, 22)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_kosten.add_child(tr)
		var l := Label.new()
		l.text = "%d / %d" % [int(kost[i]), da]
		l.add_theme_color_override("font_color", Color(0.75, 0.95, 0.75) if da >= int(kost[i]) else Color(1.0, 0.5, 0.4))
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_kosten.add_child(l)

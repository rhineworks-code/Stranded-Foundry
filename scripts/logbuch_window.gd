extends PanelContainer
## Fenster „Logbuch“ [F6]: Einträge der Besatzung aus den Wrackteilen, zum Nachlesen. Öffnet sich auch bei jedem Fund.

const Logbuch := preload("res://scripts/logbuch.gd")
const BILD := {"Kapitänin": "ship", "Ingenieur": "iron_gear", "Biologin": "berry", "Navigator": "nav_computer", "Wetterboje": "lightning_rod", "Die": "ship"}
const CY := Color(0.42, 0.93, 1.0)

var main = null
var ui = null
var _titel: Label
var _liste: VBoxContainer
var _knoepfe: Array = []
var _bild: TextureRect
var _wer: Label
var _wo: Label
var _ueber: Label
var _text: Label
var _fund: HBoxContainer
var _fund_t: Label
var _unten: Label
var _nr := 0
var _tippt := -1.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	add_child(v)
	var kopf := HBoxContainer.new()
	_titel = _label("Logbuch", "Title", 22)
	_titel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kopf.add_child(_titel)
	var x := Button.new()
	x.text = "✕"
	x.focus_mode = Control.FOCUS_NONE
	x.custom_minimum_size = Vector2(30, 28)
	x.pressed.connect(func(): visible = false)
	kopf.add_child(x)
	v.add_child(kopf)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	v.add_child(h)
	var lp := PanelContainer.new()
	lp.theme_type_variation = "Inner"
	h.add_child(lp)
	_liste = VBoxContainer.new()
	_liste.add_theme_constant_override("separation", 2)
	lp.add_child(_liste)
	for i in Logbuch.EINTRAEGE.size():
		var b := Button.new()
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(220, 28)
		b.add_theme_font_size_override("font_size", 14)
		var n := i
		b.pressed.connect(func():
			Sfx.play("ui_click", 0.5)
			zeige(n, false))
		_liste.add_child(b)
		_knoepfe.append(b)
	var r := VBoxContainer.new()
	r.custom_minimum_size = Vector2(500, 0)
	r.add_theme_constant_override("separation", 8)
	h.add_child(r)
	var rk := HBoxContainer.new()
	rk.add_theme_constant_override("separation", 12)
	_bild = TextureRect.new()
	_bild.custom_minimum_size = Vector2(52, 52)
	_bild.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bild.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rk.add_child(_bild)
	var wv := VBoxContainer.new()
	wv.add_theme_constant_override("separation", 0)
	_wer = _label("", "Title", 17)
	wv.add_child(_wer)
	_wo = _label("", "Small", 13)
	_wo.add_theme_color_override("font_color", CY)
	wv.add_child(_wo)
	rk.add_child(wv)
	r.add_child(rk)
	var tp := PanelContainer.new()
	tp.theme_type_variation = "Inner"
	tp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 8)
	tp.add_child(tv)
	_ueber = _label("", "Title", 20)
	tv.add_child(_ueber)
	_text = _label("", "", 17)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size = Vector2(480, 0)
	_text.add_theme_constant_override("line_spacing", 5)
	tv.add_child(_text)
	r.add_child(tp)
	_fund_t = _label("Außerdem im Wrackteil", "Small", 13)
	r.add_child(_fund_t)
	_fund = HBoxContainer.new()
	_fund.add_theme_constant_override("separation", 6)
	r.add_child(_fund)
	_unten = _label("", "Small", 14)
	_unten.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_unten.custom_minimum_size = Vector2(480, 0)
	r.add_child(_unten)


func _label(t: String, art: String, sz: int) -> Label:
	var l := Label.new()
	l.text = t
	if art != "":
		l.theme_type_variation = art
	l.add_theme_font_size_override("font_size", sz)
	return l


## zum Nachlesen: der neueste Eintrag
func oeffnen() -> void:
	visible = true
	_fund_zeigen([], "")
	zeige(maxi(0, Logbuch.gefunden(main.world) - 1), false)


## Fund: n = Nummer des durchsuchten Wrackteils, inv = Fundstücke, tech = Name einer freigeschalteten Forschung
func fund(n: int, inv: Dictionary, tech: String) -> void:
	visible = true
	_fund_zeigen(inv.keys().map(func(k): return [k, int(inv[k])]), tech)
	zeige(n - 1, true)


func _fund_zeigen(teile: Array, tech: String) -> void:
	for c in _fund.get_children():
		_fund.remove_child(c)
		c.queue_free()
	for t in teile:
		var b: Button = ui.slot(t[0], t[1], 46)
		b.tooltip_text = "%d × %s" % [t[1], Data.item_name(t[0])]
		_fund.add_child(b)
	_fund_t.visible = not teile.is_empty()
	_fund.visible = not teile.is_empty()
	_unten.text = "" if tech == "" else "Bauplan entdeckt – Forschung abgeschlossen: " + tech
	_unten.visible = tech != ""


func zeige(i: int, neu: bool) -> void:
	_nr = i
	var da: int = maxi(Logbuch.gefunden(main.world), i + 1 if neu else 0)
	var alle: int = Logbuch.EINTRAEGE.size()
	_titel.text = "Logbuch der Besatzung   %d / %d" % [da, alle]
	for k in alle:
		var b: Button = _knoepfe[k]
		b.disabled = k >= da
		b.text = "%2d   %s" % [k + 1, Logbuch.EINTRAEGE[k][2] if k < da else "fehlt noch"]
		b.set_pressed_no_signal(k == i and da > 0)
	if da == 0:
		_bild.texture = Gfx.icon("ship")
		_wer.text = "Noch keine Einträge"
		_wo.text = "AURORA, Mission AX-07"
		_ueber.text = "Verstreut"
		_text.text = "Beim Absturz hat es das Archiv zerrissen. Die Einträge der Besatzung stecken in den Wrackteilen, die ringsum verstreut liegen. Auf der Minikarte sind sie gelb markiert, anklicken durchsucht sie."
		_text.visible_characters = -1
		return
	var e: Array = Logbuch.EINTRAEGE[i]
	_bild.texture = Gfx.icon(BILD.get(str(e[0]).get_slice(" ", 0), "ship"))
	_wer.text = e[0]
	_wo.text = e[1]
	_ueber.text = e[2]
	_text.text = e[3]
	_tippt = 0.0 if neu else -1.0
	_text.visible_characters = 0 if neu else -1


func _process(dt: float) -> void:
	if not visible or _tippt < 0.0:
		return
	_tippt += dt * 55.0
	_text.visible_characters = int(_tippt)
	if _tippt >= _text.text.length():
		_tippt = -1.0
		_text.visible_characters = -1


## Klick ins Fenster zeigt den ganzen Text sofort
func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and _tippt >= 0.0:
		_tippt = -1.0
		_text.visible_characters = -1

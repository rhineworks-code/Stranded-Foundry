extends PanelContainer
## Karte „Erste Schritte“ in der linken Spalte: die Teilschritte zum laufenden Ziel, der aktuelle mit einem Satz Hilfe.
## Dazu ein Rahmen, der in Leiste, Handwerk und Forschung zeigt, was gerade gebraucht wird.

const CY := Color(0.42, 0.93, 1.0)
const GRUEN := Color(0.5, 0.95, 0.6)
const ZEILEN := 8

var ui
var main
var f                              # einstieg.gd
var rahmen: Control
var _kopf: Label
var _weg: Button
var _titel: Label
var _hilfe: Label
var _rand: MarginContainer
var _box: VBoxContainer
var _zeilen: Array = []
var _sig := ""
var _t := 0.0
var _okn := -1                     # so viele Schritte waren zuletzt erledigt
var _ziel := -1


## Häkchen, Pfeil oder Kreis vor einem Schritt
class Punkt extends Control:
	var art := 0:                  # 0 offen, 1 dran, 2 erledigt
		set(v):
			if v != art:
				art = v
				queue_redraw()

	func _init() -> void:
		custom_minimum_size = Vector2(16, 16)
		mouse_filter = MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var m := Vector2(8, 10)
		match art:
			2: draw_polyline(PackedVector2Array([m + Vector2(-5, 0), m + Vector2(-1.5, 4), m + Vector2(5.5, -5)]), GRUEN, 2.2, true)
			1: draw_colored_polygon(PackedVector2Array([m + Vector2(-4, -5.5), m + Vector2(5.5, 0), m + Vector2(-4, 5.5)]), CY)
			_: draw_arc(m, 3.6, 0, TAU, 20, Color(0.6, 0.65, 0.68, 0.75), 1.4, true)


## Pulsierender Rahmen um ein Bedienelement; liegt über allen Fenstern
class Rahmen extends Control:
	var karte
	var _t := 0.0

	func _init() -> void:
		set_anchors_preset(PRESET_FULL_RECT)
		mouse_filter = MOUSE_FILTER_IGNORE
		z_index = 40

	func _process(d: float) -> void:
		_t += d
		queue_redraw()

	func _draw() -> void:
		var r: Rect2 = karte.hell()
		if r.size.x <= 0.0:
			return
		var p := 0.5 + 0.5 * sin(_t * 5.0)
		r = r.grow(2.0 + 2.5 * p)
		draw_rect(r.grow(2.0), Color(CY, 0.18 + 0.2 * p), false, 5.0)
		draw_rect(r, Color(CY, 0.75 + 0.25 * p), false, 2.0)
		var o := Vector2(r.get_center().x, r.position.y - 6.0 - 4.0 * p)
		draw_colored_polygon(PackedVector2Array([o, o + Vector2(-8, -11), o + Vector2(8, -11)]), CY)


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	visible = false


func bauen(u, m, fuehrung) -> void:
	ui = u
	main = m
	f = fuehrung
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	add_child(v)
	var h := HBoxContainer.new()
	_kopf = Label.new()
	_kopf.theme_type_variation = "Small"
	_kopf.add_theme_color_override("font_color", CY)
	_kopf.add_theme_font_size_override("font_size", 12)
	_kopf.size_flags_horizontal = SIZE_EXPAND_FILL
	h.add_child(_kopf)
	var x := Button.new()
	x.text = "Überspringen"
	x.focus_mode = FOCUS_NONE
	x.add_theme_font_size_override("font_size", 11)
	x.tooltip_text = "Führung ausschalten. Unter Einstellungen → Spiel lässt sie sich wieder einschalten."
	x.pressed.connect(func():
		Settings.fuehrung = false
		Settings.save_settings()
		Sfx.play("ui_close", 0.6)
		ui.toast("Führung aus – wieder einschalten unter Einstellungen → Spiel", Color(0.8, 0.9, 1.0)))
	h.add_child(x)
	_weg = x
	v.add_child(h)
	_titel = Label.new()
	_titel.theme_type_variation = "Title"
	_titel.add_theme_font_size_override("font_size", 15)
	v.add_child(_titel)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 2)
	v.add_child(_box)
	for i in ZEILEN:
		var z := HBoxContainer.new()
		z.add_theme_constant_override("separation", 6)
		var p := Punkt.new()
		z.add_child(p)
		var l := Label.new()
		l.add_theme_font_size_override("font_size", 13)
		l.size_flags_horizontal = SIZE_EXPAND_FILL
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(222, 0)
		z.add_child(l)
		_box.add_child(z)
		_zeilen.append([z, p, l])
	_hilfe = Label.new()
	_hilfe.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hilfe.custom_minimum_size = Vector2(218, 0)
	_hilfe.add_theme_font_size_override("font_size", 13)
	_hilfe.add_theme_color_override("font_color", Color(0.86, 0.94, 0.97))
	_rand = MarginContainer.new()
	_rand.add_theme_constant_override("margin_left", 22)
	_rand.add_theme_constant_override("margin_bottom", 3)
	_rand.mouse_filter = MOUSE_FILTER_IGNORE
	_rand.add_child(_hilfe)
	_box.add_child(_rand)
	rahmen = Rahmen.new()
	rahmen.karte = self
	# Unterelemente fangen keine Klicks ab, nur der Knopf
	for c in [v, h, _box, _kopf, _titel, _hilfe]:
		c.mouse_filter = MOUSE_FILTER_IGNORE
	for z in _zeilen:
		z[0].mouse_filter = MOUSE_FILTER_IGNORE
		z[2].mouse_filter = MOUSE_FILTER_IGNORE


func _process(d: float) -> void:
	if f == null or main.world == null:
		return
	_t -= d
	if _t <= 0.0:
		_t = 0.3
		f.update(0.3)
		_fuellen()
	if visible:
		var y: float = ui.strom_tafel.position.y + ui.strom_tafel.size.y + 8.0
		var tf = ui.tier_win.tafel if ui.tier_win != null else null
		if tf != null and tf.visible and tf.position.x < 100.0:
			y = maxf(y, tf.position.y + tf.size.y + 8.0)
		if ui.players_label != null and ui.players_label.visible and ui.players_label.text != "":
			y = maxf(y, ui.players_label.position.y + ui.players_label.size.y + 6.0)
		position = Vector2(ui.strom_tafel.position.x, y)
		custom_minimum_size.x = ui.strom_tafel.size.x


func _fuellen() -> void:
	var schluss: bool = f.fertig_t > 0.0
	visible = (f.jetzt >= 0 or schluss) and not main.outro
	if not visible:
		_sig = ""
		_okn = -1
		return
	var sig := "ende" if schluss else "%d|%s" % [f.jetzt, "|".join(f.liste.map(func(s): return "%s%s%s" % [s["t"], s["ok"], s["h"]]))]
	if sig == _sig:
		return
	_sig = sig
	_weg.visible = not schluss
	if schluss:
		_kopf.text = "ERSTE SCHRITTE"
		_titel.text = "Geschafft"
		for z in _zeilen:
			z[0].visible = false
		_hilfe.text = "Eisen, Strom, Forschung, die erste Maschine: Ab hier baust du die Fabrik, wie du willst. Die Ziele oben rechts zeigen den Weg bis %s. Hilfe gibt es mit [F1]." % ("zum ersten Schiff von der Erde" if Data.heimat else "zum Start der AURORA")
		_rand.visible = true
		size = Vector2.ZERO
		return
	var ziel: int = main.world.goals_done
	_kopf.text = "ERSTE SCHRITTE  %d / %d" % [ziel + 1, f.LETZTES + 1]
	_titel.text = f.titel
	var n := 0
	for i in ZEILEN:
		var z: Array = _zeilen[i]
		z[0].visible = i < f.liste.size()
		if i >= f.liste.size():
			continue
		var s: Dictionary = f.liste[i]
		n += int(s["ok"])
		z[1].art = 2 if s["ok"] else (1 if i == f.jetzt else 0)
		z[2].text = s["t"]
		z[2].add_theme_color_override("font_color", Color(0.62, 0.78, 0.66) if s["ok"] else (Color.WHITE if i == f.jetzt else Color(0.62, 0.65, 0.68)))
	_hilfe.text = f.liste[f.jetzt]["h"]
	_rand.visible = _hilfe.text != ""
	_box.move_child(_rand, f.jetzt + 1)
	if ziel == _ziel and _okn >= 0 and n > _okn:
		Sfx.play("hud_beep", 0.45, 0.0)
	_ziel = ziel
	_okn = n
	size = Vector2.ZERO


## Rechteck des Bedienelements, das der laufende Schritt braucht (leer = nichts hervorheben)
func hell() -> Rect2:
	if not visible or f.jetzt < 0 or f.jetzt >= f.liste.size() or main.paused:
		return Rect2()
	var s: Dictionary = f.liste[f.jetzt]
	var h: String = s["hell"]
	if s["z"].has("b") and ui.bwin.visible and ui.open_b == s["z"]["b"]:
		return _einlegen(s)
	if h == "":
		return Rect2()
	var art := h.get_slice(":", 0)
	var id := h.get_slice(":", 1)
	match art:
		"leiste":
			if main.selected == id:
				return Rect2()
			var i: int = main.world.hotbar.slice(0, main.world.hotbar_size()).find(id)
			if i >= 0 and not ui.inv_window.visible:
				return _flaeche(ui.hotbar_slots[i]["b"])
			if ui.inv_window.visible:
				for c in ui.inv_grid.get_children():
					if str(c.get_meta("id", "")) == id:
						return _flaeche(c)
		"bau":
			if not ui.inv_window.visible:
				return Rect2()
			for e in ui.craft_rows:
				if e["rid"] == id:
					return _flaeche(e["btns"][0])
			for i in Data.CRAFT_CATS.size():
				if id in Data.CRAFT_CATS[i][1]:
					return _flaeche(ui.craft_tab_btns[i])
		"tech":
			if ui.research_win.visible and ui.research_win.cards.has(id):
				return _flaeche(ui.research_win.cards[id]["btn"])
	return Rect2()


## im Gebäudefenster: was hinein soll oder der Knopf zum Entnehmen
func _einlegen(s: Dictionary) -> Rect2:
	match s["z"].get("was", ""):
		"brennstoff":
			for k in ["coal", "wood"]:
				for c in ui.bw_insert.get_children():
					if str(c.get_meta("id", "")) == k:
						return _flaeche(c)
			for c in ui.bw_insert.get_children():
				if Data.FUEL_VALUE.has(str(c.get_meta("id", ""))):
					return _flaeche(c)
		"leeren":
			return _flaeche(ui.bw_take)
		"pakete":
			for c in ui.bw_insert.get_children():
				if str(c.get_meta("id", "")) == "red_science":
					return _flaeche(c)
	return Rect2()


## sichtbarer Teil eines Elements; in Rollfeldern nur, wenn es wirklich zu sehen ist
func _flaeche(c: Control) -> Rect2:
	if c == null or c.is_queued_for_deletion() or not c.is_visible_in_tree():
		return Rect2()
	var r := c.get_global_rect()
	var p := c.get_parent()
	while p is Control:
		if p is ScrollContainer and not p.get_global_rect().grow(4.0).encloses(r):
			return Rect2()
		p = p.get_parent()
	return r

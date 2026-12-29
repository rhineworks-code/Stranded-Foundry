extends PanelContainer
## Fenster „Spiel speichern“ / „Spiel laden“ mit Liste aller Stände
## (Hauptmenü und Pausemenü).

signal closed
signal chosen(id: String)              # Laden
signal save_requested(id: String, name: String)

const Saves := preload("res://scripts/saves.gd")
const UITheme := preload("res://scripts/ui_theme.gd")

var saving := false
var current := ""                      # Stand, der gerade gespielt wird
var _title: Label
var _list: VBoxContainer
var _new_row: HBoxContainer
var _name: LineEdit
var _confirm := ""                     # id+Aktion, die noch bestätigt werden muss
var _rename := ""


func _init() -> void:
	add_theme_stylebox_override("panel", UITheme.panel_box())
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	v.custom_minimum_size = Vector2(820, 0)
	add_child(v)
	_title = Label.new()
	_title.theme_type_variation = "Title"
	v.add_child(_title)
	_new_row = HBoxContainer.new()
	_new_row.add_theme_constant_override("separation", 8)
	v.add_child(_new_row)
	_name = LineEdit.new()
	_name.placeholder_text = "Name für den neuen Spielstand"
	_name.max_length = 40
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name.custom_minimum_size = Vector2(0, 40)
	_name.text_submitted.connect(func(_t): _save_new())
	_new_row.add_child(_name)
	_new_row.add_child(_btn("Neu speichern", _save_new, 170))
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(0, 430)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 8)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(_list)
	v.add_child(_btn("Zurück", func(): visible = false; closed.emit(), 0))


func _btn(text: String, cb: Callable, w := 110) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(w, 36)
	b.pressed.connect(cb)
	return b


func open(p_saving: bool, p_current := "") -> void:
	saving = p_saving
	current = p_current
	_confirm = ""
	_rename = ""
	_title.text = "Spiel speichern" if saving else "Spiel laden"
	_new_row.visible = saving
	_name.text = ""
	visible = true
	rebuild()


func _save_new() -> void:
	var n := _name.text.strip_edges()
	if n == "":
		n = "Spielstand " + Saves.stamp()
	save_requested.emit(Saves.new_id(), n)


func rebuild() -> void:
	for c in _list.get_children():
		c.queue_free()
	var all := Saves.list()
	if all.is_empty():
		var l := Label.new()
		l.text = "Noch keine Spielstände vorhanden."
		l.theme_type_variation = "Small"
		_list.add_child(l)
	for m in all:
		_list.add_child(_row(m))


func _row(m: Dictionary) -> Control:
	var id: String = m["id"]
	var auto: bool = m["kind"] == "auto"
	var p := PanelContainer.new()
	p.theme_type_variation = "Inner"
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	p.add_child(h)
	var tr := TextureRect.new()
	tr.custom_minimum_size = Vector2(160, 90)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tr.texture = Saves.thumb(id)
	h.add_child(tr)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(info)
	if _rename == id:
		var le := LineEdit.new()
		le.text = m["name"]
		le.max_length = 40
		le.text_submitted.connect(func(t): _apply_rename(id, t))
		info.add_child(le)
		le.grab_focus.call_deferred()
		info.add_child(_btn("Übernehmen", func(): _apply_rename(id, le.text), 0))
	else:
		var n := Label.new()
		n.text = str(m["name"]) + ("   ● aktuell" if id == current else "")
		n.add_theme_font_size_override("font_size", 18)
		n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		info.add_child(n)
		var s := Label.new()
		s.theme_type_variation = "Small"
		var parts := [Saves.when(int(m["time"]))]
		if m.has("play"):
			var pt := int(m["play"])
			parts.append("Spielzeit %d:%02d h" % [pt / 3600, (pt / 60) % 60])
		s.text = "  ·  ".join(parts)
		info.add_child(s)
		if m.has("ship"):
			var s2 := Label.new()
			s2.theme_type_variation = "Small"
			s2.text = ("%s: %.1f %%, %d Bewohner" % [m["heimat"][2] if m["heimat"].size() > 2 and str(m["heimat"][2]) != "" else "Neue Heimat", m["heimat"][1], int(m["heimat"][0])] if m.has("heimat") else "AURORA %d %%" % int(m["ship"])) + "  ·  %s  ·  %d Gebäude" % [str(m.get("mode", "")), int(m.get("buildings", 0))]
			info.add_child(s2)
	var acts := VBoxContainer.new()
	acts.add_theme_constant_override("separation", 4)
	acts.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(acts)
	if saving:
		if not auto:
			var ow := _confirm == id + "ow"
			acts.add_child(_btn("Wirklich?" if ow else "Überschreiben", func():
				if ow:
					save_requested.emit(id, m["name"])
				else:
					_ask(id + "ow"), 140))
	else:
		acts.add_child(_btn("Laden", func(): chosen.emit(id), 140))
	var h2 := HBoxContainer.new()
	h2.add_theme_constant_override("separation", 4)
	acts.add_child(h2)
	var ren := _btn("Name", func(): _rename = id; _confirm = ""; rebuild(), 68)
	h2.add_child(ren)
	var dl := _confirm == id + "del"
	h2.add_child(_btn("Sicher?" if dl else "Löschen", func():
		if dl:
			Saves.remove(id)
			_confirm = ""
			rebuild()
		else:
			_ask(id + "del"), 68))
	return p


func _ask(k: String) -> void:
	_confirm = k
	_rename = ""
	rebuild()


func _apply_rename(id: String, t: String) -> void:
	if t.strip_edges() != "":
		Saves.rename(id, t.strip_edges())
	_rename = ""
	rebuild()

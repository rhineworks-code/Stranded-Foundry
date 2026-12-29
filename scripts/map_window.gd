extends PanelContainer
## Große Karte (Taste M): verschieben, zoomen, Marker setzen, beschriften und löschen.
## Weit weg wird das Bild der Minikarte gezeigt, beim Heranzoomen kommen Kacheln in voller Auflösung mit Relief dazu.

const Markers := preload("res://scripts/markers.gd")
const Hud := preload("res://scripts/marker_hud.gd")
const T := 32.0
const PAGE := 128                       # Kantenlänge eines Kartenblatts in Kacheln
const FOG := Color(0.040, 0.050, 0.070)
const Z_MAX := 14.0

var main = null
var ui = null
var ctr := Vector2.ZERO                 # Kachel in der Bildmitte
var zoom := 4.0                         # Bildpunkte je Kachel
var _zoom_to := 4.0
var _anchor := Vector2.ZERO             # Mausziel beim Zoomen
var _anchor_px := Vector2.ZERO

var map: Control                        # Gelände, Gitter, Gebäude
var top: Control                        # Spieler, Marker, Beschriftung
var list: VBoxContainer
var list_title: Label
var pos_label: Label
var editor: PanelContainer
var e_title: Label
var e_name: LineEdit
var e_note: TextEdit
var e_icons: Array = []
var e_cols: Array = []
var e_share: OptionButton
var e_share_row: Control
var e_track: CheckBox
var e_del: Button
var _edit := []                         # [gemeinsam?, Nummer] oder leer bei neuem Marker
var _draft := {}                        # Marker im Entwurf

var _pages := {}                        # Blatt -> {img, tex, todo (Chunks), dirty}
var _drag := false
var _moved := 0.0
var _press := Vector2.ZERO
var _hot := []
var _sig := ""
var _font: Font
var _tick := 0.0
var _seen_view := Vector3.INF
var _t := 0.0


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 26)
	_font = get_theme_default_font()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	v.add_child(head)
	var t := Label.new()
	t.theme_type_variation = "Title"
	t.text = "Karte"
	head.add_child(t)
	pos_label = Label.new()
	pos_label.theme_type_variation = "Small"
	pos_label.size_flags_horizontal = SIZE_EXPAND_FILL
	pos_label.size_flags_vertical = SIZE_SHRINK_CENTER
	head.add_child(pos_label)
	for b in [["−", func(): _zoom_by(1.0 / 1.5)], ["+", func(): _zoom_by(1.5)], ["Zu mir", center_player], ["Alles", show_all]]:
		head.add_child(_button(b[0], b[1], Vector2(34 if str(b[0]).length() == 1 else 0, 28)))
	head.add_child(_button("✕", func(): close(), Vector2(30, 28)))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	h.size_flags_vertical = SIZE_EXPAND_FILL
	v.add_child(h)
	map = Control.new()
	map.clip_contents = true
	map.size_flags_horizontal = SIZE_EXPAND_FILL
	map.size_flags_vertical = SIZE_EXPAND_FILL
	map.mouse_filter = MOUSE_FILTER_STOP
	map.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	map.focus_mode = Control.FOCUS_ALL
	map.draw.connect(_draw_map)
	map.gui_input.connect(_map_input)
	map.mouse_exited.connect(func(): _hot = [])
	h.add_child(map)
	top = Control.new()
	top.mouse_filter = MOUSE_FILTER_IGNORE
	top.set_anchors_preset(PRESET_FULL_RECT)
	top.draw.connect(_draw_top)
	map.add_child(top)
	h.add_child(_sidebar())
	_build_editor()


func _button(text: String, fn: Callable, sz := Vector2.ZERO) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = sz
	b.pressed.connect(fn)
	return b


func _small(text: String) -> Label:
	var l := Label.new()
	l.theme_type_variation = "Small"
	l.text = text
	return l


# ---------------------------------------------------------------- Seitenleiste
func _sidebar() -> Control:
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(290, 0)
	v.add_theme_constant_override("separation", 6)
	list_title = Label.new()
	list_title.theme_type_variation = "Title"
	list_title.add_theme_font_size_override("font_size", 15)
	v.add_child(list_title)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	var ip := PanelContainer.new()
	ip.theme_type_variation = "Inner"
	ip.size_flags_horizontal = SIZE_EXPAND_FILL
	ip.size_flags_vertical = SIZE_EXPAND_FILL
	sc.add_child(ip)
	list = VBoxContainer.new()
	list.add_theme_constant_override("separation", 4)
	ip.add_child(list)
	var lg := Control.new()
	lg.custom_minimum_size = Vector2(0, 126)
	lg.mouse_filter = MOUSE_FILTER_IGNORE
	lg.draw.connect(_draw_legend.bind(lg))
	v.add_child(lg)
	v.add_child(_small("Linksklick: Marker setzen oder bearbeiten\nRechtsklick auf Marker: löschen\nZiehen: verschieben  ·  Mausrad: Zoom\nLeertaste: zu mir  ·  M / Esc: schließen"))
	return v


func _draw_legend(c: Control) -> void:
	var it := [[Data.schiff, Color(0.25, 0.65, 1.0)], ["Wrackteil", Color(1.0, 0.85, 0.2)], ["Nest", Color(0.9, 0.15, 0.15)], ["Gebäude", Color(0.78, 0.82, 0.88)],
		["Eisen", Data.RES_COLOR[1]], ["Kupfer", Data.RES_COLOR[2]], ["Kohle", Color(0.1, 0.1, 0.1)], ["Stein", Data.RES_COLOR[4]], ["Öl", Color(0.55, 0.2, 0.6)], ["Uran", Data.RES_COLOR[6]],
		["Wasser", Color(0.12, 0.25, 0.33)], ["Fels", Color(0.35, 0.33, 0.31)]]
	for i in it.size():
		var p := Vector2((i % 2) * 145.0, (i / 2) * 20.0)
		c.draw_rect(Rect2(p + Vector2(1, 4), Vector2(13, 13)), it[i][1])
		c.draw_rect(Rect2(p + Vector2(1, 4), Vector2(13, 13)), Color(0.45, 0.44, 0.42), false, 1.0)
		c.draw_string(_font, p + Vector2(22, 15), it[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.80, 0.78, 0.75))


func _refresh_list(force := false) -> void:
	var ms: Array = main.all_markers()
	var sig := JSON.stringify([ms, main.track, Net.is_multi()])
	if sig != _sig or force:
		_sig = sig
		for c in list.get_children():
			list.remove_child(c)
			c.queue_free()
		list_title.text = "Marker (%d)" % ms.size()
		if ms.is_empty():
			var l := _small("Noch keine Marker.\nKlick auf die Karte, um den ersten zu setzen.")
			l.autowrap_mode = TextServer.AUTOWRAP_WORD
			list.add_child(l)
		var me: Vector2 = main.player_pos / T
		ms.sort_custom(func(a, b): return Vector2(a[0]["x"], a[0]["y"]).distance_squared_to(me) < Vector2(b[0]["x"], b[0]["y"]).distance_squared_to(me))
		for e in ms:
			list.add_child(_row(e[0], e[1]))
	for r in list.get_children():
		if r.has_meta("m"):
			var m: Dictionary = r.get_meta("m")
			(r.get_meta("d") as Label).text = "%s %s%s" % [Hud._dist(_pos(m).distance_to(main.player_pos / T)), _compass(_pos(m) - main.player_pos / T), r.get_meta("by")]


func _row(m: Dictionary, shared: bool) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	h.mouse_filter = MOUSE_FILTER_STOP
	h.tooltip_text = str(m["note"])
	h.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var ic := Control.new()
	ic.custom_minimum_size = Vector2(26, 34)
	ic.mouse_filter = MOUSE_FILTER_IGNORE
	ic.draw.connect(func(): Markers.draw_pin(ic, Vector2(13, 33), m, 0.92, shared))
	h.add_child(ic)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", -2)
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	v.mouse_filter = MOUSE_FILTER_IGNORE
	var l := Label.new()
	l.text = str(m["name"])
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.add_theme_color_override("font_color", Markers.color(m).lightened(0.35))
	v.add_child(l)
	var d := _small("")
	d.clip_text = true
	v.add_child(d)
	h.add_child(v)
	var key := [shared, int(m["id"])]
	var tr := _button("➤", func():
		main.track = [] if main.track == key else key
		_refresh_list(true), Vector2(30, 28))
	tr.tooltip_text = "Als Ziel verfolgen: Pfeil am Bildrand"
	tr.toggle_mode = true
	tr.set_pressed_no_signal(main.track == key)
	h.add_child(tr)
	var x := _button("✕", func():
		if _edit == key:
			editor.visible = false
		main.marker_del(key)
		_refresh_list(true), Vector2(28, 28))
	x.tooltip_text = "Marker löschen"
	h.add_child(x)
	h.set_meta("m", m)
	h.set_meta("d", d)
	h.set_meta("by", ("  ·  für alle" + ((" (" + str(m["by"]) + ")") if str(m["by"]) != "" else "") if shared else "") if Net.is_multi() or shared else "")
	h.set_meta("pad_klick", true)
	h.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			ctr = _pos(m)
			_zoom_to = maxf(zoom, 3.0)
			_anchor_px = map.size * 0.5
			_anchor = ctr
			_open_editor(m, key))
	return h


static func _pos(m: Dictionary) -> Vector2:
	return Vector2(m["x"] + 0.5, m["y"] + 0.5)


static func _compass(d: Vector2) -> String:
	if d.length() < 1.0:
		return ""
	return ["O", "SO", "S", "SW", "W", "NW", "N", "NO"][posmod(roundi(d.angle() / (PI * 0.25)), 8)]


# ---------------------------------------------------------------- Marker bearbeiten
func _build_editor() -> void:
	editor = PanelContainer.new()
	editor.visible = false
	editor.mouse_filter = MOUSE_FILTER_STOP
	editor.custom_minimum_size = Vector2(330, 0)
	map.add_child(editor)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	editor.add_child(v)
	e_title = Label.new()
	e_title.theme_type_variation = "Title"
	e_title.add_theme_font_size_override("font_size", 15)
	v.add_child(e_title)
	e_name = LineEdit.new()
	e_name.max_length = Markers.NAME_MAX
	e_name.placeholder_text = "Name, z. B. Kupfermine Nord"
	e_name.text_submitted.connect(func(_s): _save())
	v.add_child(e_name)
	e_note = TextEdit.new()
	e_note.placeholder_text = "Beschreibung (optional)"
	e_note.custom_minimum_size = Vector2(0, 66)
	e_note.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	e_note.text_changed.connect(func():
		if e_note.text.length() > Markers.NOTE_MAX:
			e_note.text = e_note.text.left(Markers.NOTE_MAX)
			e_note.set_caret_line(e_note.get_line_count() - 1)
			e_note.set_caret_column(e_note.get_line(e_note.get_line_count() - 1).length()))
	v.add_child(e_note)
	var ri := HBoxContainer.new()
	ri.add_theme_constant_override("separation", 5)
	for i in Markers.ICONS.size():
		var b := Button.new()
		b.theme_type_variation = "Slot"
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(46, 38)
		b.tooltip_text = Markers.ICONS[i]
		b.draw.connect(func(): Markers.draw_icon(b, b.size * 0.5, i, 10.0, Markers.COLORS[int(_draft.get("col", 0))]))
		b.pressed.connect(func():
			_draft["icon"] = i
			_sync_editor())
		ri.add_child(b)
		e_icons.append(b)
	v.add_child(ri)
	var rc := HBoxContainer.new()
	rc.add_theme_constant_override("separation", 5)
	for i in Markers.COLORS.size():
		var b := Button.new()
		b.theme_type_variation = "Slot"
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(46, 26)
		b.draw.connect(func(): b.draw_rect(Rect2(Vector2(6, 6), b.size - Vector2(12, 12)), Markers.COLORS[i]))
		b.pressed.connect(func():
			_draft["col"] = i
			_sync_editor())
		rc.add_child(b)
		e_cols.append(b)
	v.add_child(rc)
	e_share_row = HBoxContainer.new()
	e_share_row.add_child(_small("Sichtbar für"))
	e_share = OptionButton.new()
	e_share.focus_mode = Control.FOCUS_NONE
	e_share.size_flags_horizontal = SIZE_EXPAND_FILL
	e_share.add_item("nur mich")
	e_share.add_item("alle Mitspieler")
	e_share_row.add_child(e_share)
	v.add_child(e_share_row)
	e_track = CheckBox.new()
	e_track.text = "Als Ziel verfolgen"
	e_track.focus_mode = Control.FOCUS_NONE
	v.add_child(e_track)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	var sv := _button("Speichern", _save, Vector2(0, 32))
	sv.size_flags_horizontal = SIZE_EXPAND_FILL
	hb.add_child(sv)
	e_del = _button("Löschen", func():
		if not _edit.is_empty():
			main.marker_del(_edit)
		_close_editor(), Vector2(0, 32))
	hb.add_child(e_del)
	hb.add_child(_button("Abbrechen", _close_editor, Vector2(0, 32)))
	v.add_child(hb)


func _open_editor(m: Dictionary, key: Array) -> void:
	_edit = key
	_draft = m.duplicate()
	e_title.text = "Neuer Marker" if key.is_empty() else "Marker bearbeiten"
	e_name.text = str(m.get("name", ""))
	e_note.text = str(m.get("note", ""))
	e_del.visible = not key.is_empty()
	e_share_row.visible = Net.is_multi() or (not key.is_empty() and key[0])
	e_share.select(1 if not key.is_empty() and key[0] else 0)
	e_track.set_pressed_no_signal(not key.is_empty() and main.track == key)
	_sync_editor()
	editor.visible = true
	editor.reset_size()
	e_name.grab_focus()
	e_name.select_all()


func _sync_editor() -> void:
	for i in e_icons.size():
		e_icons[i].set_pressed_no_signal(i == int(_draft.get("icon", 0)))
		e_icons[i].queue_redraw()
	for i in e_cols.size():
		e_cols[i].set_pressed_no_signal(i == int(_draft.get("col", 0)))


func _close_editor() -> void:
	editor.visible = false
	_edit = []
	_draft = {}
	map.grab_focus()


func _save() -> void:
	var nm := e_name.text.strip_edges()
	_draft["name"] = nm if nm != "" else Markers.ICONS[int(_draft.get("icon", 0))]
	_draft["note"] = e_note.text.strip_edges()
	var shared: bool = e_share_row.visible and e_share.selected == 1
	if _edit.is_empty():
		var a: Array = main.world.markers if shared else main.world.my_markers
		if e_track.button_pressed:
			main.track = [shared, Markers.next_id(a)]
		main.marker_add(_draft, shared)
	else:
		var was := _edit.duplicate()
		var follow: bool = e_track.button_pressed
		var a: Array = main.world.markers if shared else main.world.my_markers
		var id: int = was[1] if was[0] == shared else Markers.next_id(a)
		main.marker_set(was, _draft, shared)
		if follow:
			main.track = [shared, id]
		elif main.track == was:
			main.track = []
	_close_editor()
	_refresh_list(true)


# ---------------------------------------------------------------- Öffnen, Ansicht
func open() -> void:
	visible = true
	if zoom < 0.5 or ctr == Vector2.ZERO:
		zoom = 4.0
	_zoom_to = zoom
	ctr = main.player_pos / T
	_anchor = ctr
	_anchor_px = map.size * 0.5
	_seen_view = Vector3.INF
	_refresh_list(true)
	map.grab_focus()


## Karte auf einen Ort zentrieren (Kacheln)
func zeige_ort(o: Vector2) -> void:
	ctr = o
	_anchor = o
	_anchor_px = map.size * 0.5
	_seen_view = Vector3.INF


func close() -> void:
	visible = false
	editor.visible = false
	_edit = []
	_drag = false


func typing() -> bool:
	return visible and (e_name.has_focus() or e_note.has_focus())


func on_new_world() -> void:
	_pages = {}
	ctr = Vector2.ZERO
	main.track = []
	var w = main.world
	if not w.chunk_revealed.is_connected(_mark):
		w.chunk_revealed.connect(_mark)
		w.map_seen.connect(func(r: Rect2i):
			for y in range(r.position.y >> 4, ((r.end.y - 1) >> 4) + 1):
				for x in range(r.position.x >> 4, ((r.end.x - 1) >> 4) + 1):
					_mark(Vector2i(x, y)))


func center_player() -> void:
	ctr = main.player_pos / T
	_anchor = ctr
	_anchor_px = map.size * 0.5
	_zoom_to = maxf(_zoom_to, 3.0)


func show_all() -> void:
	var r: Rect2 = ui.explored_rect().grow(8)
	ctr = r.get_center()
	_zoom_to = minf(map.size.x / r.size.x, map.size.y / r.size.y) * 0.96
	zoom = _zoom_to


func _zoom_by(f: float) -> void:
	_anchor_px = map.size * 0.5
	_anchor = ctr
	_zoom_to = clampf(_zoom_to * f, _z_min(), Z_MAX)


func _z_min() -> float:
	var r: Rect2 = ui.explored_rect()
	return minf(map.size.x, map.size.y) / maxf(maxf(r.size.x, r.size.y), 1200.0) * 0.8


func w2s(t: Vector2) -> Vector2:
	return (t - ctr) * zoom + map.size * 0.5


func s2w(p: Vector2) -> Vector2:
	return (p - map.size * 0.5) / zoom + ctr


func _process(delta: float) -> void:
	if not visible or main == null or main.world == null:
		return
	_t += delta
	if absf(zoom - _zoom_to) > 0.0005:
		zoom = lerpf(zoom, _zoom_to, 1.0 - exp(-delta * 14.0))
		if absf(zoom / _zoom_to - 1.0) < 0.002:
			zoom = _zoom_to
		ctr = _anchor - (_anchor_px - map.size * 0.5) / zoom
	if not typing():
		var mv := Vector2.ZERO
		if not Eingabe.pad:                # der Controller schiebt selbst (eingabe/fokus.gd)
			mv = Eingabe.bewegung()
		if mv != Vector2.ZERO:
			ctr += mv.normalized() * delta * 700.0 / zoom
			_zoom_to = zoom
	var er: Rect2 = ui.explored_rect().grow(200)
	ctr = ctr.clamp(er.position, er.end)
	var changed := _fill_pages(4.0)
	_tick -= delta
	var vw := Vector3(ctr.x, ctr.y, zoom)
	if _tick <= 0.0:
		_tick = 0.5
		_refresh_list()
		changed = true
	if vw != _seen_view or changed:
		_seen_view = vw
		map.queue_redraw()
	top.queue_redraw()
	if editor.visible:
		var p := w2s(_pos(_draft)) + Vector2(24, -editor.size.y * 0.5)
		if p.x + editor.size.x > map.size.x - 8.0:
			p.x -= editor.size.x + 48.0
		editor.position = p.clamp(Vector2(8, 8), (map.size - editor.size - Vector2(8, 8)).max(Vector2(8, 8))).round()
	var m := s2w(map.get_local_mouse_position())
	var c: Vector2 = main.world.center()
	pos_label.text = "%s %s  ·  %s %s vom Absturzort  ·  %s" % ["Ost" if m.x >= c.x else "West", _weit((m.x - c.x) * 2.0), "Süd" if m.y >= c.y else "Nord", _weit((m.y - c.y) * 2.0), _place(Vector2i(m.floor()))]


func _place(t: Vector2i) -> String:
	var w = main.world
	if not w.in_bounds(t) or not w.is_charted(t):
		return "unerforscht"
	var rt: int = w.resource_type(t)
	if rt != 0:
		return Data.item_name(Data.RES_ITEM[rt])
	if w.is_lava(t):
		return "Lava"
	if w.is_water(t):
		return "Wasser"
	if w.is_cave(t):
		return "Höhle"
	if w.is_rock(t):
		return "Gebirge"
	return w.land.NAMES[w.biome_at(t)] if w.gen >= 3 else "Ebene"


# ---------------------------------------------------------------- Eingabe
func _map_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton:
		match ev.button_index:
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				if ev.pressed:
					_anchor_px = ev.position
					_anchor = s2w(ev.position)
					_zoom_to = clampf(_zoom_to * (1.22 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.22), _z_min(), Z_MAX)
			MOUSE_BUTTON_LEFT, MOUSE_BUTTON_MIDDLE:
				if ev.pressed:
					_drag = true
					_moved = 0.0
					_press = ev.position
					map.grab_focus()
				elif _drag:
					_drag = false
					if _moved < 6.0 and ev.button_index == MOUSE_BUTTON_LEFT:
						_click(ev.position)
			MOUSE_BUTTON_RIGHT:
				if ev.pressed:
					var hit := _marker_at(ev.position)
					if not hit.is_empty():
						if _edit == hit[1]:
							_close_editor()
						main.marker_del(hit[1])
						_refresh_list(true)
					elif editor.visible:
						_close_editor()
		map.accept_event()
	elif ev is InputEventMouseMotion:
		if _drag:
			_moved += ev.relative.length()
			if _moved >= 6.0:
				ctr -= ev.relative / zoom
				_zoom_to = zoom
		_hot = _marker_at(ev.position)
		map.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if not _hot.is_empty() else (Control.CURSOR_DRAG if _drag and _moved >= 6.0 else Control.CURSOR_CROSS)


func _click(p: Vector2) -> void:
	var hit := _marker_at(p)
	if not hit.is_empty():
		_open_editor(hit[0], hit[1])
		return
	if editor.visible:
		_close_editor()
		return
	var t := Vector2i(s2w(p).floor())
	if main.world.in_bounds(t):
		var n: int = main.world.my_markers.size() + main.world.markers.size()
		_open_editor(Markers.clean({"x": t.x, "y": t.y, "name": "", "col": n % 5}), [])


## Marker unter der Maus: [Marker, [gemeinsam?, Nummer]]
func _marker_at(p: Vector2) -> Array:
	var best := 18.0
	var out := []
	for e in main.all_markers():
		var d := (w2s(_pos(e[0])) - Vector2(0, 17)).distance_to(p)
		if d < best:
			best = d
			out = [e[0], [e[1], int(e[0]["id"])]]
	return out


func key(ev: InputEventKey) -> bool:
	match Eingabe.kanon(ev):
		KEY_SPACE, KEY_HOME:
			center_player()
		KEY_PLUS, KEY_KP_ADD, KEY_EQUAL:
			_zoom_by(1.4)
		KEY_MINUS, KEY_KP_SUBTRACT:
			_zoom_by(1.0 / 1.4)
		_:
			return false
	return true


# ---------------------------------------------------------------- Kartenblätter in voller Auflösung
# Ein Blatt hat PAGE x PAGE Bildpunkte; auf Stufe l steht jeder Punkt für 2^l Kacheln. So bleibt die Zahl der
# Blätter gleich, egal wie weit man herauszoomt und wie groß die Welt geworden ist.
func _mark(c: Vector2i) -> void:
	for l in L_MAX + 1:
		var n := (PAGE / 16) << l
		var p := Vector3i(floori(float(c.x) / n), floori(float(c.y) / n), l)
		if _pages.has(p) and not c in _pages[p]["todo"]:
			_pages[p]["todo"].append(c)


const L_MAX := 7
var _level := 0

## sichtbare Blätter Stück für Stück ausrechnen; true, wenn sich etwas geändert hat
func _fill_pages(budget_ms: float) -> bool:
	_level = clampi(floori(log(1.0 / zoom) / log(2.0) + 0.05), 0, L_MAX)
	if zoom * ui.mini_scale < 1.6:
		return false
	var w = main.world
	var sz := PAGE << _level
	var er: Rect2 = ui.explored_rect()
	var a := (s2w(Vector2.ZERO).max(er.position) / sz).floor()
	var b := (s2w(map.size).min(er.end) / sz).floor()
	var t0 := Time.get_ticks_usec()
	var hit := {}
	var n: int = sz / 16
	var mid := (ctr / 16.0).floor()
	for py in range(int(a.y), int(b.y) + 1):
		for px in range(int(a.x), int(b.x) + 1):
			var p := Vector3i(px, py, _level)
			if (Time.get_ticks_usec() - t0) * 0.001 >= budget_ms:
				break
			if not _pages.has(p):
				var todo := []
				for y in n:
					for x in n:
						var c := Vector2i(px * n + x, py * n + y)
						if w.chunk_charted(c):
							todo.append(c)
				_pages[p] = {"img": Image.create_empty(PAGE, PAGE, false, Image.FORMAT_RGBA8), "tex": null, "todo": todo}
			var pg: Dictionary = _pages[p]
			var td: Array = pg["todo"]
			if td.is_empty():
				continue
			if td.size() > 1:
				td.sort_custom(func(u, v): return Vector2(u).distance_squared_to(mid) > Vector2(v).distance_squared_to(mid))
			while not td.is_empty() and (Time.get_ticks_usec() - t0) * 0.001 < budget_ms:
				var c: Vector2i = td.pop_back()
				if w.chunk_charted(c):
					_paint(pg["img"], c, Vector2i(px, py) * sz, _level)
					hit[p] = true
	for p in hit:
		var pg: Dictionary = _pages[p]
		if pg["tex"] == null:
			pg["tex"] = ImageTexture.create_from_image(pg["img"])
		else:
			pg["tex"].update(pg["img"])
	# Speicher begrenzen: Blätter anderer Stufen fallen zuerst weg
	if _pages.size() > 700:
		for p in _pages.keys():
			if p.z != _level or p.x < a.x - 4 or p.y < a.y - 4 or p.x > b.x + 4 or p.y > b.y + 4:
				_pages.erase(p)
	return not hit.is_empty()


func _paint(img: Image, c: Vector2i, off: Vector2i, l: int) -> void:
	var w = main.world
	var near: Array = w.mountains.around(Rect2(Vector2(c * 16), Vector2(17, 17))) if w.gen >= 2 else []
	var st := mini(1 << l, 16)
	for y in range(c.y * 16 + st / 2, c.y * 16 + 16, st):
		for x in range(c.x * 16 + st / 2, c.x * 16 + 16, st):
			var t := Vector2i(x, y)
			var q := Vector2i((x - off.x) >> l, (y - off.y) >> l)
			var col: Color
			if not near.is_empty() and w.is_rock(t):
				# Gebirge als Relief statt einfarbiger Fläche
				var h0 := _berg(near, x + 0.5, y + 0.5)
				var h1 := _berg(near, x + 1.5, y + 1.5)
				var k := clampf(0.36 + (h1 - h0) * 0.13 + h0 * 0.010, 0.13, 0.72)
				img.set_pixelv(q, Color(k, k * 0.955, k * 0.905))
				continue
			col = ui._mini_color(t)
			if w.gen >= 3 and not w.is_water(t) and w.slope_at(t) > 0:
				# Licht von Nordwesten: Hänge plastisch
				var s: float = clampf((w.height_at(Vector2(x + 1, y + 1)) - w.height_at(Vector2(x, y))) * 0.55, -0.45, 0.45)
				col = col.lightened(s) if s > 0.0 else col.darkened(-s)
			img.set_pixelv(q, col)


func _berg(near: Array, x: float, y: float) -> float:
	var f := -1.0
	for e in near:
		f = maxf(f, main.world.mountains.field(e["m"], x, y))
	return main.world.mountains.height(near, x, y, f)


# ---------------------------------------------------------------- Zeichnen
func _draw_map() -> void:
	var w = main.world
	map.draw_rect(Rect2(Vector2.ZERO, map.size), FOG)
	if ui.minimap_tex == null:
		return
	var a := s2w(Vector2.ZERO)
	var b := s2w(map.size)
	var mr := Rect2(ui.mini_rect).intersection(Rect2(a, b - a))
	if mr.has_area():
		map.draw_texture_rect_region(ui.minimap_tex, Rect2(w2s(mr.position), mr.size * zoom), Rect2(ui.mini_px(mr.position), mr.size / ui.mini_scale))
	if zoom * ui.mini_scale >= 1.6:
		var bs := PAGE << _level
		for p in _pages:
			if p.z == _level and _pages[p]["tex"] != null:
				var r := Rect2(w2s(Vector2(p.x, p.y) * bs), Vector2(bs, bs) * zoom)
				if r.intersects(Rect2(Vector2.ZERO, map.size)):
					map.draw_texture_rect(_pages[p]["tex"], r, false)
		for q in w.buildings:
			var bp := Vector2(q.pos)
			if q.type == "ship" or bp.x < a.x - 8 or bp.y < a.y - 8 or bp.x > b.x or bp.y > b.y:
				continue
			var belt: bool = Data.is_belt(q.type)
			var sz := Vector2(Data.building_size(q.type, q.dir)) * zoom
			var gap := clampf(zoom * 0.10, 0.0, 1.0) if not belt else 0.0
			map.draw_rect(Rect2(w2s(bp) + Vector2(gap, gap), sz - Vector2(gap, gap) * 2.0), Color(0.86, 0.70, 0.22) if belt else Color(0.76, 0.81, 0.88))
	# Magnetbahn
	for q in w.rails:
		for n in q.mates():
			if q.pos.x < n.pos.x or (q.pos.x == n.pos.x and q.pos.y < n.pos.y):
				map.draw_line(w2s(q.center()), w2s(n.center()), Color(0.02, 0.05, 0.08, 0.8), clampf(zoom * 1.6, 3.5, 12.0))
				map.draw_line(w2s(q.center()), w2s(n.center()), Color(0.45, 0.85, 1.0, 0.95), clampf(zoom * 0.9, 1.6, 7.0))
	# Gitter mit Entfernungen zum Absturzort
	var c: Vector2 = w.center()
	var step := 25.0
	while step * zoom < 90.0:
		step *= 2.0
	var g0 := ((a - c) / step).ceil()
	var g1 := ((b - c) / step).floor()
	var gc := Color(0.75, 0.90, 1.0, 0.10)
	for i in range(int(g0.x), int(g1.x) + 1):
		var x := w2s(c + Vector2(i * step, 0)).x
		map.draw_line(Vector2(x, 0), Vector2(x, map.size.y), Color(gc, 0.24) if i == 0 else gc, 1.0)
		_label(map, Vector2(x + 4, 14), "0" if i == 0 else "%s %s" % [_weit(i * step * 2.0), "O" if i > 0 else "W"], 11, Color(0.75, 0.85, 0.92, 0.75), false)
	for i in range(int(g0.y), int(g1.y) + 1):
		var y := w2s(c + Vector2(0, i * step)).y
		map.draw_line(Vector2(0, y), Vector2(map.size.x, y), Color(gc, 0.24) if i == 0 else gc, 1.0)
		if i != 0:
			_label(map, Vector2(5, y - 4), "%s %s" % [_weit(i * step * 2.0), "S" if i > 0 else "N"], 11, Color(0.75, 0.85, 0.92, 0.75), false)


static func _weit(mt: float) -> String:
	mt = absf(mt)
	return "%d m" % int(mt) if mt < 10000.0 else ("%.1f km" % (mt / 1000.0)).replace(".", ",")


func _label(ci: CanvasItem, p: Vector2, s: String, sz: int, col: Color, mid := true) -> void:
	if mid:
		p.x -= _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x * 0.5
	ci.draw_string_outline(_font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, 4, Color(0, 0.02, 0.04, 0.8 * col.a))
	ci.draw_string(_font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)


func _arrow(p: Vector2, ang: float, col: Color, s: float) -> void:
	var u := Vector2.from_angle(ang)
	var n := u.orthogonal()
	for e in [[1.35, Color(0.03, 0.03, 0.04)], [1.0, col]]:
		var k: float = e[0] * s
		top.draw_colored_polygon(PackedVector2Array([p + u * 11.0 * k, p - u * 8.0 * k + n * 7.5 * k, p - u * 4.0 * k, p - u * 8.0 * k - n * 7.5 * k]), e[1])


func _draw_top() -> void:
	var w = main.world
	var hz = w.hz
	var area := Rect2(Vector2.ZERO, map.size).grow(40)
	# weit herausgezoomt werden Nester und Wrackteile klein und blass, sonst decken sie die Karte zu
	var small := clampf(zoom * 5.0, 1.0, 2.5) if zoom < 2.7 else minf(zoom * 0.9, 6.0)
	var fade := clampf(0.35 + zoom * 1.6, 0.4, 1.0)
	var rim := 1.0 if zoom > 0.4 else 0.0
	for np in hz.nests:
		var p := w2s(Vector2(np) + Vector2(1.5, 1.5))
		if w.is_charted(np) and area.has_point(p):
			if rim > 0.0:
				top.draw_circle(p, small + 1.0, Color(0.1, 0, 0), true, -1.0, true)
			top.draw_circle(p, small, Color(0.9, 0.15, 0.15, fade), true, -1.0, true)
	for wp in hz.wrecks:
		var p := w2s(Vector2(wp) + Vector2.ONE)
		if w.is_charted(wp) and area.has_point(p):
			if rim > 0.0:
				top.draw_rect(Rect2(p - Vector2.ONE * (small + 1.0), Vector2.ONE * (small + 1.0) * 2.0), Color(0.12, 0.08, 0.0))
			top.draw_rect(Rect2(p - Vector2.ONE * small, Vector2.ONE * small * 2.0), Color(1.0, 0.85, 0.2, fade))
	for cr in hz.creatures:
		var p := w2s(cr["pos"] / T)
		if area.has_point(p) and w.is_charted(Vector2i((cr["pos"] / T).floor())):
			top.draw_circle(p, 2.2, Color(1, 0.35, 0.3), true, -1.0, true)
	if main.ship != null:
		var p := w2s(main.ship.center_px() / T)
		var tex: Texture2D = Gfx.icon("ship")
		var sz := clampf(zoom * 11.0, 30.0, 110.0)
		top.draw_texture_rect(tex, Rect2(p - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), false)
		_label(top, p - Vector2(0, sz * 0.30), Data.schiff, 12, Color(0.65, 0.85, 1.0))
	for st in w.fernorte:
		var p := w2s(st.center())
		if area.has_point(p):
			var fs := clampf(zoom * 4.5, 16.0, 40.0)
			top.draw_texture_rect(Gfx.icon(st.type), Rect2(p - Vector2(fs, fs) * 0.5, Vector2(fs, fs)), false)
			if zoom > 0.7:
				_label(top, p + Vector2(0, fs * 0.5 + 12), st.name_, 11, Color(0.95, 0.85, 0.6))
	for f in w.fern.fz:
		var p := w2s(w.fern.ort(f))
		if area.has_point(p):
			top.draw_circle(p, 9.0, Color(0.03, 0.05, 0.08, 0.85), true, -1.0, true)
			top.draw_arc(p, 9.0, 0, TAU, 24, {"zug": Color(0.45, 0.85, 1.0), "lkw": Color(1.0, 0.68, 0.2), "drohne": Color(0.5, 1.0, 0.75)}[f["art"]], 1.6, true)
			top.draw_texture_rect(Gfx.icon(w.fern.ITEM[f["art"]]), Rect2(p - Vector2(7, 7), Vector2(14, 14)), false)
			if zoom > 2.0 and f["z"] == "faehrt":
				_label(top, p + Vector2(0, 22), f["name"], 11, Color(0.85, 0.95, 1.0))
	for g in ui.aura.ziele():
		var p := w2s(g["pos"])
		top.draw_arc(p, 11.0 + 1.5 * sin(_t * 5.0), 0, TAU, 28, Color(0.42, 0.93, 1.0), 2.0, true)
		_label(top, p + Vector2(0, 27), g["name"], 12, Color(0.42, 0.93, 1.0))
	if Net.is_multi():
		for id in Net.players:
			if id != Net.my_id():
				var pl: Dictionary = Net.players[id]
				var p := w2s(pl["pos"] / T)
				_arrow(p, float(pl["facing"]), pl["color"], 0.95)
				_label(top, p + Vector2(0, 24), pl["name"], 12, (pl["color"] as Color).lightened(0.35))
	var me := w2s(main.player_vis() / T)
	top.draw_circle(me, 15.0 + 2.0 * sin(_t * 3.0), Color(1.0, 0.62, 0.15, 0.16), true, -1.0, true)
	_arrow(me, main.facing, Color(1.0, 0.66, 0.18), 1.15)
	var hot: Array = _hot[1] if not _hot.is_empty() else []
	for e in main.all_markers():
		var m: Dictionary = e[0]
		var key := [e[1], int(m["id"])]
		if editor.visible and _edit == key:
			continue
		var p := w2s(_pos(m))
		if not area.has_point(p):
			continue
		var h := hot == key
		if main.track == key:
			top.draw_arc(p, 9.0 + 2.0 * sin(_t * 4.0), 0, TAU, 24, Markers.color(m), 2.0, true)
		Markers.draw_pin(top, p, m, 1.12 if h else 1.0, e[1], h)
		_label(top, p + Vector2(0, 15), m["name"], 13, Markers.color(m).lightened(0.35))
		if h and str(m["note"]) != "":
			var y := 32.0
			for l in str(m["note"]).split("\n"):
				_label(top, p + Vector2(0, y), l, 12, Color(0.92, 0.94, 0.95))
				y += 16.0
	if editor.visible:
		Markers.draw_pin(top, w2s(_pos(_draft)), Markers.clean(_draft), 1.2, e_share_row.visible and e_share.selected == 1, false)
	top.draw_rect(Rect2(Vector2.ZERO, map.size), Color(0.03, 0.03, 0.03), false, 2.0)
	# Maßstab
	var m100 := 50.0
	while m100 * zoom < 70.0:
		m100 *= 2.0
	var q := map.size - Vector2(18.0 + m100 * zoom, 18)
	top.draw_line(q, q + Vector2(m100 * zoom, 0), Color(0.9, 0.93, 0.95), 2.0)
	for x in [0.0, m100 * zoom]:
		top.draw_line(q + Vector2(x, -5), q + Vector2(x, 1), Color(0.9, 0.93, 0.95), 2.0)
	_label(top, q + Vector2(m100 * zoom * 0.5, -8), _weit(m100 * 2.0), 12, Color(0.9, 0.93, 0.95))

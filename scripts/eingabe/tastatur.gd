extends CanvasLayer
## Bildschirmtastatur für Eingabefelder, wenn mit dem Controller gespielt wird.

const REIHEN := [["1234567890ß", "qwertzuiopü", "asdfghjklöä", "yxcvbnm,.-!"], ["1234567890=", "!\"§$%&/()?*", "@#+'~_:;<>|", "[]{}\\^°€–…·"]]
const B := 58.0
const H := 52.0

var e
var offen := false
var feld: Control = null
var gross := false
var seite := 0
var _z := Vector2i(4, 1)
var _wdh := 0.0
var _richt := Vector2i.ZERO
var _malen: Control
var _alt := ""
var _font: Font
var _fett: Font


func _ready() -> void:
	layer = 125
	visible = false
	_font = e.anzeige.schrift
	_fett = e.anzeige.fett
	_malen = Control.new()
	_malen.set_anchors_preset(Control.PRESET_FULL_RECT)
	_malen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_malen.draw.connect(_draw_feld)
	add_child(_malen)


func auf(f: Control) -> void:
	if f == null or offen:
		return
	feld = f
	offen = true
	visible = true
	gross = f.text == "" and not (f is LineEdit and f.secret)
	seite = 0
	_z = Vector2i(4, 1)
	_alt = f.text
	f.grab_focus()
	if f is LineEdit:
		f.edit()
		f.deselect()
		f.caret_column = f.text.length()
	Sfx.play("ui_open", 0.5)
	_malen.queue_redraw()


## fertig = wie Enter, sonst nur schließen
func zu(fertig: bool) -> void:
	if not offen:
		return
	offen = false
	visible = false
	var f := feld
	feld = null
	if f == null or not is_instance_valid(f):
		return
	if fertig and f is LineEdit:
		f.text_submitted.emit(f.text)
	if is_instance_valid(f) and f.is_visible_in_tree() and f.has_focus():
		f.release_focus()
	# das Nachrichtenfeld gehört zu keinem Fenster, es geht mit der Tastatur zu
	var ui = e.fokus._ui()
	if ui != null and f == ui.chat_input and ui.chat_open():
		ui.close_chat()
	Sfx.play("ui_close" if not fertig else "ui_click", 0.5)


func takt(dt: float) -> void:
	if feld == null or not is_instance_valid(feld) or not feld.is_visible_in_tree():
		zu(false)
		return
	var d := Vector2i.ZERO
	var u: Dictionary = e.unten
	if u.has(JOY_BUTTON_DPAD_LEFT): d.x -= 1
	if u.has(JOY_BUTTON_DPAD_RIGHT): d.x += 1
	if u.has(JOY_BUTTON_DPAD_UP): d.y -= 1
	if u.has(JOY_BUTTON_DPAD_DOWN): d.y += 1
	if d == Vector2i.ZERO:
		var s := Vector2(e.achse[0], e.achse[1])
		if s.length() > (0.42 if _richt != Vector2i.ZERO else 0.6):
			d = Vector2i(int(signf(s.x)), 0) if absf(s.x) > absf(s.y) else Vector2i(0, int(signf(s.y)))
	if d == Vector2i.ZERO:
		_richt = d
	elif d != _richt:
		_richt = d
		_wdh = 0.34
		_geh(d)
	else:
		_wdh -= dt
		if _wdh <= 0.0:
			_wdh = 0.08
			_geh(d)
	# gehaltene Rücktaste
	if u.has(JOY_BUTTON_X) and Time.get_ticks_msec() - int(u[JOY_BUTTON_X]) > 450:
		_wdh2 -= dt
		if _wdh2 <= 0.0:
			_wdh2 = 0.06
			_loesche()
	_malen.queue_redraw()

var _wdh2 := 0.0


func _geh(d: Vector2i) -> void:
	_z.y = posmod(_z.y + d.y, 5)
	if _z.y == 4:
		if d.x != 0:
			var i := _unten(_z.x)
			_z.x = [0, 3, 7, 9][posmod(i + d.x, 4)]
	else:
		_z.x = posmod(_z.x + d.x, 11)
	Sfx.play("ui_click", 0.18, 0.02)


## Knöpfe der untersten Reihe: Umschalt, Leerzeichen, Zeichen, Fertig
static func _unten(x: int) -> int:
	return 0 if x < 2 else (1 if x < 7 else (2 if x < 9 else 3))


func knopf(k: int, an: bool) -> void:
	if not an or feld == null or not is_instance_valid(feld):
		return
	match k:
		JOY_BUTTON_A:
			if _z.y < 4:
				_tippe(_taste(_z.y, _z.x))
			else:
				match _unten(_z.x):
					0: gross = not gross
					1: _tippe(" ")
					2: seite = 1 - seite
					3: zu(true)
		JOY_BUTTON_B: zu(false)
		JOY_BUTTON_X: _loesche()
		JOY_BUTTON_Y: _tippe(" ")
		JOY_BUTTON_START: zu(true)
		JOY_BUTTON_LEFT_SHOULDER: _schreibmarke(-1)
		JOY_BUTTON_RIGHT_SHOULDER: _schreibmarke(1)
		e.LT, JOY_BUTTON_LEFT_STICK: gross = not gross
		e.RT: seite = 1 - seite
	_malen.queue_redraw()


func _taste(y: int, x: int) -> String:
	var c: String = REIHEN[seite][y][x]
	if gross and seite == 0:
		return "?" if c == "ß" else c.to_upper()
	return c


func _tippe(c: String) -> void:
	if feld is LineEdit:
		if feld.max_length > 0 and feld.text.length() >= feld.max_length:
			Sfx.play("error", 0.4)
			return
		feld.insert_text_at_caret(c)
	else:
		feld.insert_text_at_caret(c)
	if gross and c != " ":
		gross = false
	Sfx.play("ui_click", 0.4, 0.06)
	e.ruckeln(0.08, 0.0, 0.02)


func _loesche() -> void:
	if feld is LineEdit:
		if feld.caret_column > 0:
			feld.delete_char_at_caret() if false else _weg()
	else:
		feld.backspace()
	Sfx.play("ui_click", 0.25, 0.02)


func _weg() -> void:
	var p: int = feld.caret_column
	feld.delete_text(p - 1, p)
	feld.caret_column = p - 1


func _schreibmarke(um: int) -> void:
	if feld is LineEdit:
		feld.caret_column = clampi(feld.caret_column + um, 0, feld.text.length())
	else:
		feld.set_caret_column(clampi(feld.get_caret_column() + um, 0, feld.get_line(feld.get_caret_line()).length()))


func _draw_feld() -> void:
	if feld == null or not is_instance_valid(feld):
		return
	var g := Vector2(B * 11 + 40, H * 5 + 118)
	var vs := _malen.size
	var o := Vector2((vs.x - g.x) * 0.5, vs.y - g.y - 40)
	# das Eingabefeld darf nicht verdeckt sein
	var fr: Rect2 = feld.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, feld.size)
	if fr.end.y > o.y - 6:
		o.y = maxf(20.0, fr.position.y - g.y - 14.0) if fr.position.y > g.y + 40.0 else o.y
	var sb: StyleBoxFlat = e.anzeige.kasten(Color(0.10, 0.098, 0.095, 0.97), Color(1.0, 0.66, 0.18, 0.55), 10)
	_malen.draw_style_box(sb, Rect2(o, g))
	# Textzeile
	var t: String = feld.text
	var cp: int = feld.caret_column if feld is LineEdit else t.length()
	if feld is LineEdit and feld.secret:
		t = "•".repeat(t.length())
	var zeile := Rect2(o + Vector2(20, 16), Vector2(g.x - 40, 38))
	_malen.draw_style_box(e.anzeige.kasten(Color(0.05, 0.048, 0.045), Color(0.3, 0.29, 0.27), 5), zeile)
	var vor := t.substr(0, cp).split("\n")[-1] if t != "" else ""
	var breite := _font.get_string_size(vor, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	var ab := maxf(0.0, breite - zeile.size.x + 30.0)
	var rest := t.substr(cp).split("\n")[0]
	while ab > 0.0 and vor.length() > 1 and _font.get_string_size(vor, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x > zeile.size.x - 30.0:
		vor = vor.substr(1)
	breite = _font.get_string_size(vor, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	_malen.draw_string(_font, zeile.position + Vector2(10, 26), vor + rest, HORIZONTAL_ALIGNMENT_LEFT, zeile.size.x - 16.0, 20, Color(1, 0.96, 0.9))
	if fmod(Time.get_ticks_msec() / 1000.0, 1.0) < 0.6:
		_malen.draw_rect(Rect2(zeile.position + Vector2(11 + breite, 7), Vector2(2, 24)), Color(1.0, 0.7, 0.25))
	var y0 := o.y + 66
	for y in 4:
		for x in 11:
			var r := Rect2(o.x + 20 + x * B + 2, y0 + y * H + 2, B - 4, H - 4)
			_key(r, _taste(y, x), _z == Vector2i(x, y), 22)
	var teile := [[0, 2, "Groß", gross], [2, 5, "Leerzeichen", false], [7, 2, "ABC" if seite == 1 else "#+=", false], [9, 2, "Fertig", false]]
	for i in 4:
		var p: Array = teile[i]
		var r := Rect2(o.x + 20 + p[0] * B + 2, y0 + 4 * H + 2, p[1] * B - 4, H - 4)
		_key(r, p[2], _z.y == 4 and _unten(_z.x) == i, 17, p[3])
	e.anzeige.zeile(_malen, Vector2(o.x + g.x * 0.5, o.y + g.y - 14), [[e.zeichen(JOY_BUTTON_X), "löschen"], [e.zeichen(JOY_BUTTON_Y), "Leerzeichen"], [e.zeichen(e.LT), "groß"], [e.zeichen(e.RT), "Zeichen"], [e.zeichen(JOY_BUTTON_START), "fertig"], [e.zeichen(JOY_BUTTON_B), "schließen"]], 14)


func _key(r: Rect2, t: String, an: bool, gr: int, aktiv := false) -> void:
	_malen.draw_style_box(e.anzeige.kasten(Color(1.0, 0.70, 0.24) if an else (Color(0.34, 0.27, 0.16) if aktiv else Color(0.21, 0.205, 0.195)), Color(1, 0.86, 0.6) if an else Color(0.30, 0.29, 0.27), 6), r)
	var s := _fett.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, gr)
	_malen.draw_string(_fett, r.get_center() + Vector2(-s.x * 0.5, gr * 0.36), t, HORIZONTAL_ALIGNMENT_LEFT, -1, gr, Color(0.10, 0.07, 0.02) if an else Color(0.93, 0.91, 0.87))

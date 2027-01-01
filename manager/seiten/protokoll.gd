extends "res://seite.gd"
## Was der Server ausgibt: Chat, Beitritte, Speichern, Fehler

const FEST := true
var _text: RichTextLabel
var _art := {}
var _suche: LineEdit
var _chat: LineEdit
var _gezeigt := ""


func aufbauen() -> void:
	var h := reihe()
	_art = wahl({"alle": "Alles", "chat": "Chat", "fehler": "Fehler"}, func(_id): _zeigen(), h, false)
	waehle(_art, "alle")
	_suche = eingabe("", "Suchen", h)
	_suche.text_changed.connect(func(_t): _zeigen())
	knopf("Kopieren", func():
		DisplayServer.clipboard_set("\n".join(_zeilen().map(func(z): return "%s  %s" % [uhr(z), z[3]])))
		haupt.melden("In die Zwischenablage kopiert"), "", h)
	var p := PanelContainer.new()
	p.size_flags_vertical = SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", Stil.kasten(Stil.FELD, Stil.LINIE, 1, 14, 12))
	add_child(p)
	_text = RichTextLabel.new()
	_text.selection_enabled = true
	_text.scroll_following = true
	p.add_child(_text)
	var c := reihe()
	_chat = eingabe("", "Nachricht an alle Spieler", c)
	_chat.max_length = 200
	var senden := func():
		if _chat.text.strip_edges() != "":
			tu("chat", {"text": _chat.text})
			_chat.clear()
	_chat.text_submitted.connect(func(_t): senden.call())
	knopf("Senden", senden, "", c)


func _zeilen() -> Array:
	var a := gewaehlt(_art)
	var t := _suche.text
	return haupt.protokoll.filter(func(z): return (a == "alle" or z[2] == a) and (t == "" or str(z[3]).containsn(t)))


func neu(_i: Dictionary) -> void:
	_zeigen()


func _zeigen() -> void:
	var l := _zeilen()
	var s := "%s|%s|%d|%s" % [gewaehlt(_art), _suche.text, l.size(), str(l.back())]
	if s == _gezeigt:
		return
	_gezeigt = s
	_text.clear()
	for z in l:
		_text.push_color(Stil.LEISE)
		_text.add_text("%-10s" % uhr(z))
		_text.pop()
		_text.push_color(Stil.ROT if z[2] == "fehler" else Color("c9b18a") if z[2] == "warnung" else Color("ffce85") if z[2] == "chat" else Stil.TEXT)
		_text.add_text(str(z[3]).trim_prefix("[Chat] ") + "\n")
		_text.pop()
	if l.is_empty():
		_text.add_text("Noch nichts passiert.")

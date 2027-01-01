extends "res://seite.gd"
## Wie geht es dem Server? Zustand, wer spielt, wann zuletzt gespeichert wurde.

var _werte := {}
var _spieler: VBoxContainer
var _log: RichTextLabel
var _chat: LineEdit


func aufbauen() -> void:
	var oben := block("")
	var g := GridContainer.new()
	g.columns = 4
	g.add_theme_constant_override("h_separation", 28)
	g.add_theme_constant_override("v_separation", 18)
	oben.add_child(g)
	for k in [["online", "Spieler online"], ["laeuft", "Läuft seit"], ["zeit", "Tag und Uhrzeit"], ["wetter", "Wetter"], ["aurora", "AURORA repariert"], ["forschung", "Forschungen"], ["gebaeude", "Gebäude"], ["last", "Auslastung"]]:
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 2)
		v.size_flags_horizontal = SIZE_EXPAND_FILL
		g.add_child(v)
		label(k[1], "Leise", v)
		_werte[k[0]] = label("–", "Abschnitt", v)
	_werte["last"].mouse_filter = MOUSE_FILTER_PASS
	_werte["last"].tooltip_text = "Rechenzeit je Spielschritt. Bis etwa 16 ms läuft der Server flüssig."
	var h := reihe()
	h.size_flags_vertical = SIZE_EXPAND_FILL
	h.add_theme_constant_override("separation", 16)
	var links := block("Gerade im Spiel", "", h)
	links.get_parent().size_flags_stretch_ratio = 0.8
	_spieler = VBoxContainer.new()
	_spieler.add_theme_constant_override("separation", 6)
	links.add_child(_spieler)
	var luft := Control.new()
	luft.size_flags_vertical = SIZE_EXPAND_FILL
	links.add_child(luft)
	label("Nachricht an alle", "Leise", links)
	var c := reihe(links)
	_chat = eingabe("", "Text", c)
	_chat.max_length = 200
	_chat.text_submitted.connect(func(_t): _senden())
	knopf("Senden", _senden, "", c)
	var rechts := block("Zuletzt passiert", "", h)
	_log = RichTextLabel.new()
	_log.size_flags_vertical = SIZE_EXPAND_FILL
	_log.custom_minimum_size.y = 200
	_log.scroll_following = true
	rechts.add_child(_log)
	var s := reihe(rechts)
	_werte["gespeichert"] = label("", "Leise", s)
	_werte["gespeichert"].size_flags_horizontal = SIZE_EXPAND_FILL
	knopf("Jetzt speichern", func(): tu("speichern", {}, "Gespeichert"), "", s)


func _senden() -> void:
	var t := _chat.text.strip_edges()
	if t == "":
		return
	_chat.clear()
	tu("chat", {"text": t}, "Nachricht gesendet")


func neu(i: Dictionary) -> void:
	if i.is_empty():
		for k in _werte:
			_werte[k].text = "–"
		return
	var st: Dictionary = i["status"]
	_werte["online"].text = "%d von %d" % [st["players"].size(), int(st["max_players"])]
	_werte["laeuft"].text = dauer(int(st["uptime_s"]))
	_werte["zeit"].text = "Tag %d, %s" % [int(i["welt"]["tag"]), st["day_time"]]
	_werte["wetter"].text = str(st["weather"])
	_werte["aurora"].text = "%d %%" % int(st["aurora_percent"])
	_werte["forschung"].text = "%d von %d" % [int(st["researched"]), int(st["techs"])]
	_werte["gebaeude"].text = str(int(st["buildings"]))
	var ms := float(i["tick_ms"])
	_werte["last"].text = "%s ms" % str(ms).replace(".", ",")
	_werte["last"].add_theme_color_override("font_color", Stil.ROT if ms > 16.0 else Stil.TEXT)
	var z := str(i["speicher"]["zuletzt"])
	if z != "" and i["speicher"].has("unix"):
		z = "T" + ortszeit(int(i["speicher"]["unix"]))
	_werte["gespeichert"].text = "%s, wieder in %s" % ["Seit dem Start noch nicht gespeichert" if z == "" else "Gespeichert um " + z.get_slice("T", 1).left(5), dauer(int(i["speicher"]["naechstes_s"]))] if st["players"].size() > 0 or z == "" else "Gespeichert um " + z.get_slice("T", 1).left(5)
	leeren(_spieler)
	for p in i["spieler"]:
		if p["online"]:
			label(str(p["name"]), "Fett", _spieler)
	if st["players"].is_empty():
		label("Niemand online.", "Leise", _spieler)
	_log.clear()
	for zl in haupt.protokoll.slice(-40):
		_log.push_color(Stil.LEISE)
		_log.add_text(uhr(zl).left(5) + "  ")
		_log.pop()
		_log.push_color(Stil.ROT if zl[2] == "fehler" else Color("e8c47a") if zl[2] == "chat" else Stil.TEXT)
		_log.add_text(str(zl[3]).trim_prefix("[Chat] ") + "\n")
		_log.pop()

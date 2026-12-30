extends "res://seite.gd"
## Name, Spielpasswort, Plätze, Speicherabstand

var _f := {}


func aufbauen() -> void:
	var b := block("", "")
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 24)
	g.add_theme_constant_override("v_separation", 16)
	b.add_child(g)
	label("Name des Servers", "", g)
	_f["name"] = eingabe("", "", g)
	_f["name"].max_length = 60
	label("Spielpasswort", "", g)
	var h := reihe(g)
	h.size_flags_horizontal = SIZE_EXPAND_FILL
	_f["passwort"] = eingabe("", "leer = jeder darf beitreten", h)
	_f["passwort"].secret = true
	_f["passwort"].max_length = 80
	var z := CheckBox.new()
	z.text = "Anzeigen"
	z.toggled.connect(func(an): _f["passwort"].secret = not an)
	h.add_child(z)
	label("Höchstens gleichzeitig", "", g)
	_f["max"] = zahl(1, 8, 4, g, "Spieler")
	label("Automatisch speichern alle", "", g)
	_f["autosave"] = zahl(1, 240, 5, g, "Min.")
	label("Automatische Sicherungen behalten", "", g)
	_f["backups"] = zahl(1, 500, 10, g)
	label("Alles gilt sofort, ohne Neustart. Wer schon spielt, bleibt auch bei geändertem Passwort verbunden.", "Leise", b, true)
	knopf("Speichern", _speichern, "Haupt", b).size_flags_horizontal = SIZE_SHRINK_BEGIN
	label("Diese Werte liegen auf dem Server in server-data/server.json und gehen vor denen in der docker-compose.yml. Das Admin-Passwort lässt sich nur dort ändern.", "Leise", self, true)


func oeffnen() -> void:
	if haupt.info.is_empty():
		return
	var e: Dictionary = haupt.info["einstellungen"]
	for k in ["name", "passwort"]:
		_f[k].text = str(e[k])
	for k in ["max", "autosave", "backups"]:
		_f[k].value = float(e[k])


func _speichern() -> void:
	if _f["name"].text.strip_edges() == "":
		haupt.melden("Der Server braucht einen Namen", true)
		return
	for k in ["max", "autosave", "backups"]:
		_f[k].apply()
	tu("einstellungen", {"werte": {"name": _f["name"].text.strip_edges(), "passwort": _f["passwort"].text, "max": int(_f["max"].value), "autosave": int(_f["autosave"].value), "backups": int(_f["backups"].value)}}, "Einstellungen gespeichert")

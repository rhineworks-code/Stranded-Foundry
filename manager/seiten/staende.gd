extends "res://seite.gd"
## Sicherungen anlegen, zurückholen, herunter- und hochladen; neue Welt beginnen.

var _liste: VBoxContainer
var _name: LineEdit


func aufbauen() -> void:
	var a := block("Sicherung anlegen", "Vor jedem Wechsel des Spielstands legt der Server von selbst eine Sicherung an.")
	var h := reihe(a)
	_name = eingabe("", "Name (freiwillig), z. B. Vor dem Umbau", h)
	_name.max_length = 40
	_name.text_submitted.connect(func(_t): _sichern())
	knopf("Sichern", _sichern, "Haupt", h)
	var b := block("Spielstand austauschen", "")
	var bh := reihe(b, true)
	knopf("Laufenden Stand herunterladen", func(): _holen("world.json", "Stranded-Foundry_Welt.json"), "", bh)
	knopf("Spielstand hochladen …", _hochladen, "", bh)
	knopf("Neue Welt …", _neue_welt, "", bh)
	_liste = block("Sicherungen")


func oeffnen() -> void:
	var r: Dictionary = await haupt.netz.ruf("sicherungen")
	if r.has("fehler"):
		return
	while _liste.get_child_count() > 1:
		var c := _liste.get_child(1)
		_liste.remove_child(c)
		c.queue_free()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	_liste.add_child(v)
	if r["liste"].is_empty():
		label("Noch keine Sicherungen vorhanden.", "Leise", v)
	for s in r["liste"]:
		var z := PanelContainer.new()
		z.theme_type_variation = "Zeile"
		v.add_child(z)
		var h := reihe(z)
		var t := VBoxContainer.new()
		t.size_flags_horizontal = SIZE_EXPAND_FILL
		t.add_theme_constant_override("separation", 0)
		h.add_child(t)
		var d := str(s["datei"])
		var wann := datum(int(s["zeit"]))
		var titel := _titel(d)
		var tl := label(titel, "Fett", t)
		tl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		tl.tooltip_text = d
		tl.mouse_filter = MOUSE_FILTER_PASS
		label("%s, %s" % [wann, groesse(int(s["groesse"]))], "Leise", t)
		knopf("Zurückholen", func():
			if await haupt.frage("Diesen Stand zurückholen?", "Der Server lädt „%s“ vom %s und startet dafür neu. Wer gerade spielt, wird kurz getrennt. Der jetzige Stand wird vorher gesichert." % [titel, wann], "Zurückholen", false):
				_wechsel(await tu("wiederherstellen", {"datei": d}, "Stand wird geladen, der Server startet neu", 60.0)), "", h)
		knopf("Herunterladen", func(): _holen(d, d), "", h)
		knopf("Löschen", func():
			if await haupt.frage("Sicherung löschen?", "„%s“ vom %s wird endgültig gelöscht." % [titel, wann], "Löschen"):
				await tu("loeschen", {"datei": d}, "Sicherung gelöscht")
				oeffnen(), "", h)


static func _titel(d: String) -> String:
	if d.begins_with("world_"):
		return "Automatisch"
	if d.begins_with("vor_wechsel_"):
		return "Vor dem Zurückholen"
	if d.begins_with("vor_neuer_welt_"):
		return "Vor der neuen Welt"
	var n := d.trim_suffix(".json").trim_prefix("manuell_")
	n = n.left(maxi(n.length() - 20, 0)).replace("_", " ").strip_edges()       # ohne den Zeitstempel am Ende
	return n if n != "" else "Von Hand"


func _wechsel(r: Dictionary) -> void:
	if not r.has("fehler"):
		haupt.listen = {}
		haupt.zeige("uebersicht")


func _sichern() -> void:
	var n := _name.text
	_name.clear()
	await tu("sichern", {"name": n}, "Sicherung angelegt", 60.0)
	oeffnen()


func _dialog(speichern: bool, titel: String, vorschlag := "") -> String:
	var f := FileDialog.new()
	f.use_native_dialog = true
	f.access = FileDialog.ACCESS_FILESYSTEM
	f.file_mode = FileDialog.FILE_MODE_SAVE_FILE if speichern else FileDialog.FILE_MODE_OPEN_FILE
	f.title = titel
	f.filters = PackedStringArray(["*.json;Spielstand"])
	f.current_dir = OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS)
	f.current_file = vorschlag
	haupt.add_child(f)
	var erg := [null]
	f.file_selected.connect(func(p): erg[0] = p)
	f.canceled.connect(func(): erg[0] = "")
	f.popup_centered(Vector2i(900, 600))
	while erg[0] == null:
		await get_tree().process_frame
	f.queue_free()
	return erg[0]


func _holen(datei: String, vorschlag: String) -> void:
	var ziel := await _dialog(true, "Spielstand speichern", vorschlag)
	if ziel == "":
		return
	haupt.melden("Wird heruntergeladen …")
	var r := await tu("holen", {"datei": datei}, "", 180.0)
	if not r.has("bytes"):
		return
	var f := FileAccess.open(ziel, FileAccess.WRITE)
	if f == null or not f.store_buffer(r["bytes"]):
		haupt.melden("Die Datei konnte hier nicht gespeichert werden", true)
		return
	f.close()
	haupt.melden("Gespeichert als %s" % ziel.get_file())


func _hochladen() -> void:
	var p := await _dialog(false, "Spielstand auswählen")
	if p == "":
		return
	var t := FileAccess.get_file_as_string(p)
	if t.length() > 40 << 20:
		haupt.melden("Die Datei ist zu groß", true)
		return
	if not JSON.parse_string(t) is Dictionary:
		haupt.melden("Das ist kein Spielstand von Stranded Foundry", true)
		return
	if await haupt.frage("Diesen Spielstand auf den Server laden?", "„%s“ ersetzt die laufende Welt. Der Server startet dafür neu, der jetzige Stand wird vorher gesichert." % p.get_file(), "Hochladen", false):
		haupt.melden("Wird hochgeladen …")
		_wechsel(await tu("hochladen", {"inhalt": t, "name": p.get_file()}, "Hochgeladen, der Server startet neu", 180.0))


func _neue_welt() -> void:
	var w := {}
	var bauen := func(v):
		for k in [["modus", "Schwierigkeit", MODI, "normal"], ["karte", "Karte", KARTEN, "endless"], ["rohstoffe", "Rohstoffe", MENGEN, "normal"]]:
			v.label(k[1], "Leise", v)
			w[k[0]] = v.wahl(k[2], func(_id): pass, v)
			v.waehle(w[k[0]], k[3])
		v.label("Seed (leer = zufällig)", "Leise", v)
		w["seed"] = v.eingabe("", "Zahl", v)
	if await haupt.fenster("Neue Welt beginnen", "Die laufende Welt wird gesichert und dann durch eine neue ersetzt. Auch Inventare und Forschungen fangen von vorn an.", "Neue Welt beginnen", true, bauen):
		_wechsel(await tu("neue_welt", {"modus": gewaehlt(w["modus"]), "karte": gewaehlt(w["karte"]), "rohstoffe": gewaehlt(w["rohstoffe"]), "seed": w["seed"].text.to_int()}, "Neue Welt wird erzeugt, der Server startet neu", 60.0))

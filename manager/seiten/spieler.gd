extends "res://seite.gd"
## Wer war schon da, wer ist online: Gegenstände geben, trennen, sperren, Daten löschen.

var _liste: VBoxContainer
var _sperr: VBoxContainer
var _sperr_block: Control
var _stand := ""


func aufbauen() -> void:
	_liste = block("", "")
	_liste.add_theme_constant_override("separation", 0)
	_sperr = block("Gesperrt", "Diese Namen können dem Server nicht beitreten.")
	_sperr_block = _sperr.get_parent()


func neu(i: Dictionary) -> void:
	if i.is_empty():
		return
	var s := JSON.stringify([i["spieler"], i["gesperrt"]])
	if s == _stand:
		return
	_stand = s
	leeren(_liste)
	var l: Array = i["spieler"].duplicate()
	l.sort_custom(func(a, b): return a["online"] and not b["online"] if a["online"] != b["online"] else str(a["name"]).naturalnocasecmp_to(str(b["name"])) < 0)
	if l.is_empty():
		label("Hier war noch niemand. Sobald jemand beitritt, steht er in dieser Liste.", "Leise", _liste, true)
	for p in l:
		var z := PanelContainer.new()
		z.theme_type_variation = "Zeile"
		_liste.add_child(z)
		var h := reihe(z)
		var v := VBoxContainer.new()
		v.size_flags_horizontal = SIZE_EXPAND_FILL
		v.add_theme_constant_override("separation", 0)
		h.add_child(v)
		var n := str(p["name"])
		var kopf := reihe(v)
		label(n, "Fett", kopf)
		var on := label("online" if p["online"] else "offline", "Leise", kopf)
		if p["online"]:
			on.add_theme_color_override("font_color", Stil.GRUEN)
		label("Position %d, %d. %d Teile im Inventar" % [int(p["x"]), int(p["y"]), int(p["teile"])], "Leise", v)
		knopf("Gegenstand geben", _geben.bind(n), "", h)
		if p["online"]:
			knopf("Trennen", _trennen.bind(n), "", h)
		else:
			knopf("Daten löschen", _loeschen.bind(n), "", h)
		if not n in i["gesperrt"]:
			knopf("Sperren", _sperren.bind(n), "Gefahr", h)
	_sperr_block.visible = not i["gesperrt"].is_empty()
	while _sperr.get_child_count() > 1:
		var c := _sperr.get_child(1)
		_sperr.remove_child(c)
		c.queue_free()
	for n in i["gesperrt"]:
		var h := reihe(_sperr)
		label(str(n), "Fett", h).size_flags_horizontal = SIZE_EXPAND_FILL
		knopf("Entsperren", func(): tu("sperren", {"name": n, "an": false}, "%s darf wieder beitreten" % n), "", h)


func _trennen(n: String) -> void:
	var g: Array = [null]
	if await haupt.fenster("%s trennen?" % n, "Der Spieler fliegt raus, kann aber sofort wieder beitreten.", "Trennen", true, func(v): g[0] = v.eingabe("", "Grund (sieht der Spieler)", v)):
		tu("kick", {"name": n, "grund": g[0].text}, "%s wurde getrennt" % n)


func _sperren(n: String) -> void:
	if await haupt.frage("%s sperren?" % n, "Unter diesem Namen kann niemand mehr beitreten. Mit einem anderen Namen geht es weiterhin; sicher fernhalten lässt sich jemand nur mit einem neuen Spielpasswort.", "Sperren"):
		tu("sperren", {"name": n, "an": true}, "%s ist gesperrt" % n)


func _loeschen(n: String) -> void:
	if await haupt.frage("Daten von %s löschen?" % n, "Inventar, Schnellleiste, Anzug und Markierungen dieses Spielers sind dann weg. Kommt er wieder, fängt er damit neu an. Gebäude bleiben stehen.", "Löschen"):
		tu("spieler_loeschen", {"name": n}, "Daten von %s gelöscht" % n)


func _geben(n: String) -> void:
	var items: Array = haupt.listen.get("items", [])
	var wahl_ := [null, null]
	var bauen := func(v):
		var suche: LineEdit = v.eingabe("", "Suchen, z. B. Eisenplatte", v)
		var l := ItemList.new()
		l.custom_minimum_size = Vector2(0, 280)
		v.add_child(l)
		var h: Container = v.reihe(v)
		v.label("Anzahl", "", h)
		wahl_[1] = v.zahl(1, 100000, 100, h)
		wahl_[0] = l
		var fuell := func(t: String):
			l.clear()
			for it in items:
				if t == "" or str(it[1]).containsn(t):
					l.add_item(str(it[1]))
					l.set_item_metadata(l.item_count - 1, it[0])
			if l.item_count > 0:
				l.select(0)
		fuell.call("")
		suche.text_changed.connect(fuell)
		suche.grab_focus.call_deferred()
	if not await haupt.fenster("%s etwas geben" % n, "", "Geben", false, bauen):
		return
	var l: ItemList = wahl_[0]
	if l.get_selected_items().is_empty():
		haupt.melden("Kein Gegenstand gewählt", true)
		return
	var i: int = l.get_selected_items()[0]
	var anz := int(wahl_[1].value)
	tu("geben", {"name": n, "item": l.get_item_metadata(i), "n": anz}, "%d × %s an %s" % [anz, l.get_item_text(i), n])

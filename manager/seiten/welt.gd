extends "res://seite.gd"
## Die laufende Welt: Uhrzeit, Wetter, Schwierigkeit, Kreaturen, Forschung, AURORA.

const WETTER := {"clear": "Klar", "rain": "Regen", "sandstorm": "Sandsturm", "storm": "Gewitter", "meteors": "Meteoriten"}

var _uhr: HSlider
var _uhr_text: Label
var _jetzt: Label
var _dauer: OptionButton
var _modus := {}
var _wetter := {}
var _evo: HSlider
var _evo_text: Label
var _kreaturen: Label
var _gefahr_zeilen: Array = []
var _techs: ItemList
var _suche: LineEdit
var _aurora: Label


func aufbauen() -> void:
	var z := block("Uhrzeit")
	_jetzt = label("", "Leise", z)
	var h := reihe(z)
	_uhr = _regler(0.0, 23.75, 0.25, 12.0, h)
	_uhr_text = label("12:00", "Fett", h)
	_uhr_text.custom_minimum_size.x = 60
	_uhr.value_changed.connect(func(v): _uhr_text.text = "%02d:%02d" % [int(v), int(fmod(v, 1.0) * 60.0)])
	knopf("Uhr stellen", func(): _zeit(_uhr.value), "", h)
	var s := reihe(z, true)
	for t in [["Morgen", 7.0], ["Mittag", 12.0], ["Abend", 18.0], ["Mitternacht", 0.0]]:
		knopf(t[0], func(): _zeit(t[1]), "", s)

	var w := block("Wetter", "Ein Klick ändert das Wetter sofort. Danach wechselt es wieder von selbst.")
	_wetter = wahl(WETTER, func(id): tu("wetter", {"art": id, "sek": _dauer.get_selected_id()}, "Wetter: %s" % WETTER[id]), w)
	var d := reihe(w)
	label("Dauer", "Leise", d)
	_dauer = OptionButton.new()
	for m in [1, 2, 5, 10, 30]:
		_dauer.add_item("%d Minuten" % m if m > 1 else "1 Minute", m * 60)
	_dauer.select(1)
	d.add_child(_dauer)

	var g := block("Schwierigkeit und Kreaturen", "Gilt sofort für alle. Bei „Friedlich“ gibt es keine Angriffe.")
	_modus = wahl(MODI, func(id): tu("modus", {"modus": id}, "Schwierigkeit: %s" % MODI[id]), g)
	var e := reihe(g)
	label("Evolution", "", e)
	_evo = _regler(0.0, 100.0, 1.0, 0.0, e)
	_evo_text = label("0 %", "Fett", e)
	_evo_text.custom_minimum_size.x = 60
	_evo.value_changed.connect(func(v): _evo_text.text = "%d %%" % int(v))
	knopf("Setzen", func(): tu("evolution", {"wert": _evo.value / 100.0}, "Evolution auf %d %% gesetzt" % int(_evo.value)), "", e)
	var k := reihe(g)
	_kreaturen = label("", "", k)
	_kreaturen.size_flags_horizontal = SIZE_EXPAND_FILL
	knopf("Alle Kreaturen entfernen", func(): tu("kreaturen_weg", {}, "Kreaturen entfernt"), "", k)
	_gefahr_zeilen = [e, k]

	var f := block("Forschung", "Offene Forschungen sofort abschließen, ohne Forschungspakete.")
	_suche = eingabe("", "Suchen", f)
	_techs = ItemList.new()
	_techs.custom_minimum_size.y = 260
	f.add_child(_techs)
	_suche.text_changed.connect(func(_t): _techs_zeigen())
	var fk := reihe(f)
	knopf("Auswahl abschließen", _forschen, "", fk)
	knopf("Alles erforschen", _alles, "Gefahr", fk)

	var a := block("AURORA")
	var ah := reihe(a)
	_aurora = label("", "", ah)
	_aurora.size_flags_horizontal = SIZE_EXPAND_FILL
	knopf("Fertig reparieren", func():
		if await haupt.frage("AURORA fertig reparieren?", "Alle noch fehlenden Teile werden eingebaut. Zurück geht es nur über eine Sicherung.", "Reparieren"):
			tu("aurora", {}, "Alle Teile sind eingebaut"), "", ah)


func _regler(von: float, bis: float, schritt: float, wert: float, eltern: Node) -> HSlider:
	var s := HSlider.new()
	s.min_value = von
	s.max_value = bis
	s.step = schritt
	s.value = wert
	s.size_flags_horizontal = SIZE_EXPAND_FILL
	s.size_flags_vertical = SIZE_SHRINK_CENTER
	eltern.add_child(s)
	return s


func _zeit(h: float) -> void:
	tu("zeit", {"h": h}, "Uhr auf %02d:%02d gestellt" % [int(h), int(fmod(h, 1.0) * 60.0)])


func oeffnen() -> void:
	if not haupt.info.is_empty():
		_uhr.value = snappedf(int(str(haupt.info["status"]["day_time"]).get_slice(":", 0)) + int(str(haupt.info["status"]["day_time"]).get_slice(":", 1)) / 60.0, 0.25)
		_evo.value = roundf(float(haupt.info["welt"]["evolution"]) * 100.0)
	var l: Dictionary = await haupt.netz.ruf("listen")
	if not l.has("fehler"):
		haupt.listen = l
	_techs_zeigen()


func _techs_zeigen() -> void:
	_techs.clear()
	for t in haupt.listen.get("techs", []):
		if not bool(t[3]) and (_suche.text == "" or str(t[1]).containsn(_suche.text)):
			_techs.add_item("%s  (Stufe %d)" % [t[1], int(t[2])])
			_techs.set_item_metadata(_techs.item_count - 1, t[0])


func _forschen() -> void:
	if _techs.get_selected_items().is_empty():
		haupt.melden("Bitte zuerst eine Forschung anklicken", true)
		return
	var i: int = _techs.get_selected_items()[0]
	await tu("forschen", {"id": _techs.get_item_metadata(i)}, "Abgeschlossen: %s" % _techs.get_item_text(i))
	oeffnen()


func _alles() -> void:
	if await haupt.frage("Alles erforschen?", "Alle offenen Forschungen gelten danach als abgeschlossen. Zurück geht es nur über eine Sicherung.", "Alles erforschen"):
		await tu("forschen", {"id": "alle"}, "Alle Forschungen abgeschlossen")
		oeffnen()


func neu(i: Dictionary) -> void:
	if i.is_empty():
		return
	_jetzt.text = "Im Spiel ist gerade Tag %d, %s Uhr." % [int(i["welt"]["tag"]), i["status"]["day_time"]]
	waehle(_wetter, str(i["welt"]["wetter"]))
	var m := str(i["status"]["mode"])
	waehle(_modus, m)
	for z in _gefahr_zeilen:
		z.visible = m != "peaceful"
	_kreaturen.text = "%d Kreaturen unterwegs, %d Nester" % [int(i["status"]["creatures"]), int(i["status"]["nests"])]
	_aurora.text = "Zu %d %% repariert" % int(i["status"]["aurora_percent"])

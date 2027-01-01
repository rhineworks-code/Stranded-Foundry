extends VBoxContainer
## Grundlage aller Seiten: Bausteine und Zugriff auf das Hauptprogramm.

const Stil := preload("res://stil.gd")
const MODI := {"peaceful": "Friedlich", "normal": "Normal", "survival": "Überleben"}
const KARTEN := {"endless": "Ohne Rand", "small": "Klein", "medium": "Mittel", "large": "Groß"}
const MENGEN := {"low": "Wenig", "normal": "Normal", "high": "Viel"}

var haupt                          # main.gd


func aufbauen() -> void:           # einmal nach dem Verbinden
	pass


func oeffnen() -> void:            # jedes Mal, wenn die Seite angezeigt wird
	pass


func neu(_info: Dictionary) -> void:      # alle zwei Sekunden, solange die Seite offen ist
	pass


## Befehl senden, Fehler unten anzeigen; bei Erfolg optional eine Meldung
func tu(cmd: String, werte := {}, meldung := "", warten := 20.0) -> Dictionary:
	var r: Dictionary = await haupt.netz.ruf(cmd, werte, warten)
	if r.has("fehler"):
		haupt.melden(str(r["fehler"]), true)
	else:
		if meldung != "":
			haupt.melden(meldung)
		haupt.gleich_abfragen()
	return r


func label(text: String, art := "", eltern: Node = null, umbruch := false) -> Label:
	var l := Label.new()
	l.text = text
	l.theme_type_variation = art
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if umbruch:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 120
	if eltern != null:
		eltern.add_child(l)
	return l


func knopf(text: String, tun: Callable, art := "", eltern: Node = null) -> Button:
	var b := Button.new()
	b.text = text
	b.theme_type_variation = art
	b.pressed.connect(tun)
	if eltern != null:
		eltern.add_child(b)
	return b


## Feld mit Überschrift; gibt die Spalte für den Inhalt zurück
func block(titel: String, hinweis := "", eltern: Node = null) -> VBoxContainer:
	var p := PanelContainer.new()
	p.size_flags_horizontal = SIZE_EXPAND_FILL
	(eltern if eltern != null else self).add_child(p)
	var v := VBoxContainer.new()
	p.add_child(v)
	if titel != "":
		var k := VBoxContainer.new()
		k.add_theme_constant_override("separation", 2)
		v.add_child(k)
		label(titel, "Abschnitt", k)
		if hinweis != "":
			label(hinweis, "Leise", k, true)
	return v


func reihe(eltern: Node = null, fluss := false) -> Container:
	var h: Container = HFlowContainer.new() if fluss else HBoxContainer.new()
	(eltern if eltern != null else self).add_child(h)
	return h


func eingabe(text := "", platz := "", eltern: Node = null, breite := 0.0) -> LineEdit:
	var e := LineEdit.new()
	e.text = text
	e.placeholder_text = platz
	e.context_menu_enabled = true
	if breite > 0.0:
		e.custom_minimum_size.x = breite
	else:
		e.size_flags_horizontal = SIZE_EXPAND_FILL
	if eltern != null:
		eltern.add_child(e)
	return e


func zahl(von: int, bis: int, wert: int, eltern: Node, einheit := "") -> SpinBox:
	var s := SpinBox.new()
	s.min_value = von
	s.max_value = bis
	s.value = wert
	s.suffix = einheit
	s.custom_minimum_size.x = 150
	s.size_flags_horizontal = SIZE_SHRINK_BEGIN
	eltern.add_child(s)
	return s


## Eine Auswahl als Knopfreihe. tun(id) beim Anklicken; gibt {id: Button} zurück
func wahl(werte: Dictionary, tun: Callable, eltern: Node, fluss := true) -> Dictionary:
	var h := reihe(eltern, fluss)
	h.add_theme_constant_override("separation", 4)
	h.add_theme_constant_override("h_separation", 4)
	h.add_theme_constant_override("v_separation", 4)
	var g := ButtonGroup.new()
	var alle := {}
	for id in werte:
		var b := knopf(str(werte[id]), func(): tun.call(id), "Wahl", h)
		b.toggle_mode = true
		b.button_group = g
		alle[id] = b
	return alle


func gewaehlt(alle: Dictionary) -> String:
	for id in alle:
		if alle[id].button_pressed:
			return str(id)
	return ""


func waehle(alle: Dictionary, id: String) -> void:
	for k in alle:
		alle[k].set_pressed_no_signal(k == id)


func leeren(n: Node) -> void:
	for c in n.get_children():
		n.remove_child(c)
		c.queue_free()


static func dauer(s: int) -> String:
	if s >= 86400:
		return "%d T. %d Std." % [s / 86400, s % 86400 / 3600]
	if s >= 3600:
		return "%d Std. %d Min." % [s / 3600, s % 3600 / 60]
	return "%d Min." % (s / 60) if s >= 60 else "%d Sek." % s


static func groesse(b: int) -> String:
	return "%.1f MB" % (b / 1048576.0) if b >= 1048576 else "%d KB" % maxi(b / 1024, 1)


## Uhrzeit einer Protokollzeile in der Zeit dieses PCs (der Server läuft im Container meist in Weltzeit)
static func uhr(z: Array) -> String:
	return ortszeit(int(z[4])) if z.size() > 4 else str(z[1])


static func ortszeit(unix: int) -> String:
	return Time.get_time_string_from_unix_time(unix + Time.get_time_zone_from_system()["bias"] * 60)


static func datum(unix: int) -> String:
	var o: int = Time.get_time_zone_from_system()["bias"] * 60
	var d := Time.get_datetime_dict_from_unix_time(unix + o)
	return "%02d.%02d.%d, %02d:%02d Uhr" % [d["day"], d["month"], d["year"], d["hour"], d["minute"]]

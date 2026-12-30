extends Control
## Server-Manager für Stranded Foundry: Startseite (Server wählen), dann Seitenleiste mit den Verwaltungsseiten.

const Stil := preload("res://stil.gd")
const Netz := preload("res://netz.gd")
const Seite := preload("res://seite.gd")
const VERSION_URL := "https://github.com/rhineworks-code/Stranded-Foundry/releases/download/latest/version.json"
const SEITEN := [["uebersicht", "Übersicht"], ["spieler", "Spieler"], ["welt", "Welt"], ["staende", "Spielstände"], ["einstellungen", "Einstellungen"], ["protokoll", "Protokoll"], ["wartung", "Updates & Neustart"]]

var netz
var server: Array = []             # gemerkte Server: {name, adresse, passwort, ssh, ordner, port, sudo}
var aktiv := {}                    # der gerade verwaltete
var info := {}                     # letzte Antwort auf "info"
var listen := {}                   # Gegenstände und Forschungen
var protokoll: Array = []
var online := false
var version := {}                  # neueste Spielversion bei GitHub
var seiten := {}
var offen := ""
var _nr := 0                       # letzte Protokollzeile
var _uptime := -1
var _t := 0.0
var _fragt := false
var _ausfall := 0
var _inhalt: Control
var _nav := {}
var _lampe: Panel
var _zustand: Label
var _meldung: PanelContainer
var _meldung_t := 0.0


func _ready() -> void:
	theme = Stil.thema()
	set_anchors_preset(PRESET_FULL_RECT)
	var w := get_window()
	w.min_size = Vector2i(1000, 640)
	if DisplayServer.get_name() != "headless":
		var f := clampf(DisplayServer.screen_get_dpi(w.current_screen) / 96.0, 1.0, 3.0) if OS.get_name() == "Windows" else 1.0
		if f > 1.05:
			w.content_scale_factor = f
			var platz := DisplayServer.screen_get_usable_rect(w.current_screen)
			w.size = Vector2i(Vector2(w.size) * f).min(platz.size - Vector2i(40, 60))
			w.min_size = Vector2i(Vector2(w.min_size) * f).min(w.size)
			w.position = platz.position + (platz.size - w.size) / 2
	get_window().title = "Stranded Foundry Server-Manager"
	netz = Netz.new()
	add_child(netz)
	_laden()
	startseite()


func _process(d: float) -> void:
	if _meldung != null:
		_meldung_t -= d
		if _meldung_t <= 0.0:
			_meldung.queue_free()
			_meldung = null
	if aktiv.is_empty() or offen == "":
		return
	_t -= d
	if _t <= 0.0 and not _fragt:
		_t = 2.0
		_abfragen()


# ---------------------------------------------------------------- gemerkte Server
func _schluessel() -> String:
	return "stranded-foundry/" + OS.get_unique_id()


func _laden() -> void:
	var c := ConfigFile.new()
	if c.load_encrypted_pass("user://server.cfg", _schluessel()) == OK:
		server = c.get_value("manager", "server", [])


func sichern() -> void:
	var c := ConfigFile.new()
	c.set_value("manager", "server", server.map(func(s):
		var k: Dictionary = s.duplicate()
		if not bool(k.get("merken", false)):
			k.erase("passwort")
		return k))
	c.save_encrypted_pass("user://server.cfg", _schluessel())


# ---------------------------------------------------------------- Startseite
func _weg() -> void:
	for c in get_children():
		if c != netz and c != _meldung:
			remove_child(c)
			c.queue_free()
	var g := ColorRect.new()
	g.color = Stil.GRUND
	g.set_anchors_preset(PRESET_FULL_RECT)
	add_child(g)
	move_child(g, 0)


func startseite(vorgabe := {}, fehler := "") -> void:
	offen = ""
	aktiv = {}
	seiten = {}
	_weg()
	var mitte := CenterContainer.new()
	mitte.set_anchors_preset(PRESET_FULL_RECT)
	add_child(mitte)
	var v := Seite.new()
	v.haupt = self
	v.custom_minimum_size.x = 560
	v.add_theme_constant_override("separation", 18)
	mitte.add_child(v)
	var bild := TextureRect.new()
	bild.texture = load("res://schriftzug.png")
	bild.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bild.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	bild.custom_minimum_size = Vector2(0, 120)
	v.add_child(bild)
	var t: Label = v.label("Server-Manager", "Titel", v)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if not server.is_empty():
		var b: VBoxContainer = v.block("Deine Server", "", v)
		b.add_theme_constant_override("separation", 4)
		for s in server:
			var z := PanelContainer.new()
			z.theme_type_variation = "Zeile"
			b.add_child(z)
			var h: Container = v.reihe(z)
			var n := VBoxContainer.new()
			n.size_flags_horizontal = SIZE_EXPAND_FILL
			n.add_theme_constant_override("separation", 0)
			h.add_child(n)
			v.label(str(s["name"]), "Fett", n)
			v.label(str(s["adresse"]), "Leise", n)
			v.knopf("Entfernen", func():
				if await frage("Server entfernen?", "„%s“ wird nur aus dieser Liste entfernt. Am Server selbst ändert sich nichts." % s["name"], "Entfernen"):
					server.erase(s)
					sichern()
					startseite(), "", h)
			v.knopf("Verbinden", func():
				if str(s.get("passwort", "")) == "":
					startseite(s)
				else:
					verbinden(s), "Haupt", h)
	var neu: VBoxContainer = v.block("Verbinden" if not vorgabe.is_empty() or server.is_empty() else "Anderer Server", "", v)
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 16)
	g.add_theme_constant_override("v_separation", 10)
	neu.add_child(g)
	v.label("Adresse", "", g)
	var adr: LineEdit = v.eingabe(str(vorgabe.get("adresse", "")), "z. B. 192.168.1.20", g)
	adr.tooltip_text = "IP oder Name des Servers. Ohne Angabe wird Port 8080 benutzt (Port der Statusseite)."
	v.label("Admin-Passwort", "", g)
	var pw: LineEdit = v.eingabe(str(vorgabe.get("passwort", "")), "FG_ADMIN_PASSWORD des Servers", g)
	pw.secret = true
	v.label("", "", g)
	var merken := CheckBox.new()
	merken.text = "Passwort auf diesem PC merken"
	merken.button_pressed = bool(vorgabe.get("merken", true))
	g.add_child(merken)
	var meld: Label = v.label(fehler, "", neu, true)
	meld.add_theme_color_override("font_color", Stil.ROT)
	meld.visible = fehler != ""
	var los := func():
		var a: String = Netz.adresse(adr.text)
		if a == "" or pw.text == "":
			meld.text = "Bitte Adresse und Admin-Passwort eintragen."
			meld.visible = true
			return
		var s := {}
		for x in server:
			if Netz.adresse(x["adresse"]) == a:
				s = x
		s["adresse"] = adr.text.strip_edges()
		s["passwort"] = pw.text
		s["merken"] = merken.button_pressed
		s["name"] = str(s.get("name", s["adresse"]))
		verbinden(s)
	v.knopf("Verbinden", los, "Haupt", neu)
	pw.text_submitted.connect(func(_t2): los.call())
	adr.text_submitted.connect(func(_t2): pw.grab_focus())
	(pw if not vorgabe.is_empty() and str(vorgabe.get("adresse", "")) != "" else adr).grab_focus()


func verbinden(s: Dictionary) -> void:
	netz.url = Netz.adresse(s["adresse"])
	netz.passwort = str(s["passwort"])
	netz._nummer = ""
	melden("Verbinde mit %s …" % s["adresse"])
	var r: Dictionary = await netz.ruf("info", {"log": 0})
	if r.has("fehler"):
		_meldung_t = 0.0
		if r.get("grund", "") == "netz" and server.has(s) and str(s.get("ssh", "")) != "":
			# Der Server ist aus: trotzdem hinein, damit man ihn von hier starten kann
			aktiv = s
			online = false
			info = {}
			_rahmen()
			zeige("wartung")
			melden("Der Server antwortet nicht. Hier kannst du ihn starten.", true)
			return
		startseite(s, str(r["fehler"]))
		return
	s["name"] = str(r["einstellungen"]["name"])
	if not server.has(s):
		server.append(s)
	sichern()
	aktiv = s
	info = {}
	protokoll = []
	_nr = 0
	_uptime = -1
	online = true
	listen = await netz.ruf("listen")
	_rahmen()
	_uebernehmen(r)
	zeige("uebersicht")
	_meldung_t = 0.0
	if int(r.get("api", 1)) > Netz.API:
		melden("Der Server ist neuer als dieses Programm. Bitte den Server-Manager neu herunterladen.", true)
	version = await netz.json(VERSION_URL)


# ---------------------------------------------------------------- Rahmen mit Seitenleiste
func _rahmen() -> void:
	_weg()
	seiten = {}
	_nav = {}
	var h := HBoxContainer.new()
	h.set_anchors_preset(PRESET_FULL_RECT)
	h.add_theme_constant_override("separation", 0)
	add_child(h)
	var leiste := PanelContainer.new()
	leiste.add_theme_stylebox_override("panel", Stil.kasten(Stil.LEISTE, Color.TRANSPARENT, 0, 0, 20, 0))
	leiste.custom_minimum_size.x = 250
	h.add_child(leiste)
	var l := VBoxContainer.new()
	l.add_theme_constant_override("separation", 2)
	leiste.add_child(l)
	var kopf := MarginContainer.new()
	for k in ["margin_left", "margin_right"]:
		kopf.add_theme_constant_override(k, 20)
	kopf.add_theme_constant_override("margin_bottom", 22)
	l.add_child(kopf)
	var kv := VBoxContainer.new()
	kv.add_theme_constant_override("separation", 6)
	kopf.add_child(kv)
	var name_ := Label.new()
	name_.text = str(aktiv["name"])
	name_.theme_type_variation = "Abschnitt"
	name_.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_.name = "Name"
	kv.add_child(name_)
	_nav["_name"] = name_
	var zz := HBoxContainer.new()
	zz.add_theme_constant_override("separation", 8)
	kv.add_child(zz)
	_lampe = Panel.new()
	_lampe.custom_minimum_size = Vector2(10, 10)
	_lampe.size_flags_vertical = SIZE_SHRINK_CENTER
	zz.add_child(_lampe)
	_zustand = Label.new()
	_zustand.theme_type_variation = "Leise"
	zz.add_child(_zustand)
	for s in SEITEN:
		var b := Button.new()
		b.text = s[1]
		b.theme_type_variation = "Nav"
		b.toggle_mode = true
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(zeige.bind(s[0]))
		l.add_child(b)
		_nav[s[0]] = b
	var luft := Control.new()
	luft.size_flags_vertical = SIZE_EXPAND_FILL
	l.add_child(luft)
	var weg := Button.new()
	weg.text = "Anderer Server"
	weg.theme_type_variation = "Nav"
	weg.alignment = HORIZONTAL_ALIGNMENT_LEFT
	weg.pressed.connect(func(): startseite())
	l.add_child(weg)
	_inhalt = MarginContainer.new()
	_inhalt.size_flags_horizontal = SIZE_EXPAND_FILL
	for k in ["margin_left", "margin_right"]:
		_inhalt.add_theme_constant_override(k, 28)
	for k in ["margin_top", "margin_bottom"]:
		_inhalt.add_theme_constant_override(k, 24)
	h.add_child(_inhalt)
	_zeige_zustand()


func zeige(id: String) -> void:
	if not online and id != "wartung":
		melden("Der Server ist gerade nicht erreichbar.", true)
		id = "wartung"
	offen = id
	for k in _nav:
		if _nav[k] is Button:
			_nav[k].set_pressed_no_signal(k == id)
	for c in _inhalt.get_children():
		_inhalt.remove_child(c)
	if not seiten.has(id):
		var s = load("res://seiten/%s.gd" % id).new()
		s.haupt = self
		s.size_flags_horizontal = SIZE_EXPAND_FILL
		s.size_flags_vertical = SIZE_EXPAND_FILL
		s.add_theme_constant_override("separation", 16)
		var halter: Control = s
		if not s.get("FEST"):              # Seiten mit eigener Liste rollen selbst
			var r := ScrollContainer.new()
			r.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
			var m := MarginContainer.new()
			m.size_flags_horizontal = SIZE_EXPAND_FILL
			m.size_flags_vertical = SIZE_EXPAND_FILL
			m.add_theme_constant_override("margin_right", 14)
			r.add_child(m)
			m.add_child(s)
			halter = r
		seiten[id] = [s, halter]
		_inhalt.add_child(halter)
		for x in SEITEN:
			if x[0] == id:
				s.label(x[1], "Titel", s)
		s.aufbauen()
	else:
		_inhalt.add_child(seiten[id][1])
	seiten[id][0].oeffnen()
	seiten[id][0].neu(info if online else {})


# ---------------------------------------------------------------- laufende Abfrage
func gleich_abfragen() -> void:
	_t = minf(_t, 0.15)


func _abfragen() -> void:
	_fragt = true
	var wer := aktiv
	var r: Dictionary = await netz.ruf("info", {"log": _nr}, 8.0)
	_fragt = false
	if aktiv != wer or offen == "":
		return
	if r.has("fehler"):
		if r.get("grund", "") in ["passwort", "aus", "zu_oft"]:
			startseite(aktiv, str(r["fehler"]))
			return
		_ausfall += 1
		if online and _ausfall >= 2:
			online = false
			_zeige_zustand()
			for id in seiten:
				seiten[id][0].neu({})
		return
	_ausfall = 0
	if not online:
		online = true
		melden("Der Server ist wieder da.")
		if listen.is_empty() or listen.has("fehler"):
			listen = await netz.ruf("listen")
		_t = 0.1
	_uebernehmen(r)
	if seiten.has(offen):
		seiten[offen][0].neu(info)


func _uebernehmen(r: Dictionary) -> void:
	var up := int(r["status"]["uptime_s"])
	if up < _uptime:                       # neu gestartet: Protokoll beginnt von vorn, Listen neu holen
		if _nr > 0:
			_nr = 0
			protokoll.append([0, "", "info", "—— Server neu gestartet ——"])
			_t = 0.1
	else:
		for z in r["log"]:
			if int(z[0]) > _nr:
				_nr = int(z[0])
				protokoll.append(z)
	while protokoll.size() > 2000:
		protokoll.pop_front()
	_uptime = up
	info = r
	var n := str(r["einstellungen"]["name"])
	if n != str(aktiv.get("name", "")):
		aktiv["name"] = n
		sichern()
	_zeige_zustand()


func _zeige_zustand() -> void:
	if _nav.has("_name"):
		_nav["_name"].text = str(aktiv.get("name", ""))
	var farbe: Color = Stil.GRUEN if online else Stil.ROT
	_lampe.add_theme_stylebox_override("panel", Stil.kasten(farbe, Color.TRANSPARENT, 0, 0, 0, 5))
	if not online:
		_zustand.text = "Nicht erreichbar"
	elif info.is_empty():
		_zustand.text = "Verbunden"
	else:
		_zustand.text = "Läuft, %d von %d online" % [info["status"]["players"].size(), int(info["status"]["max_players"])]


# ---------------------------------------------------------------- Meldungen und Rückfragen
func melden(text: String, fehler := false) -> void:
	if _meldung != null:
		remove_child(_meldung)
		_meldung.queue_free()
	_meldung = PanelContainer.new()
	_meldung.add_theme_stylebox_override("panel", Stil.kasten(Color("4a2722") if fehler else Color("3b3226"), Stil.ROT if fehler else Stil.AKZENT, 1, 18, 12))
	var l := Label.new()
	l.text = text
	_meldung.add_child(l)
	_meldung.mouse_filter = MOUSE_FILTER_IGNORE
	_meldung.z_index = 20
	add_child(_meldung)
	_meldung.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM, PRESET_MODE_MINSIZE, 28)
	_meldung.grow_horizontal = GROW_DIRECTION_BOTH
	_meldung.grow_vertical = GROW_DIRECTION_BEGIN
	_meldung_t = 7.0 if fehler else 3.5


## Fenster über allem. fuellen(spalte) baut den Inhalt; Ergebnis true bei Bestätigung
func fenster(titel: String, text: String, ja: String, gefahr := false, fuellen := Callable()) -> bool:
	var grund := ColorRect.new()
	grund.color = Color(0, 0, 0, 0.6)
	grund.z_index = 10
	add_child(grund)
	grund.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var c := CenterContainer.new()
	grund.add_child(c)
	c.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Stil.kasten(Stil.FLAECHE, Stil.LINIE, 1, 26, 22, 8))
	p.custom_minimum_size.x = 480
	c.add_child(p)
	var v := Seite.new()
	v.haupt = self
	v.add_theme_constant_override("separation", 16)
	p.add_child(v)
	v.label(titel, "Abschnitt", v)
	if text != "":
		v.label(text, "", v, true)
	if fuellen.is_valid():
		fuellen.call(v)
	var h: Container = v.reihe(v)
	h.alignment = BoxContainer.ALIGNMENT_END
	var fertig := [null]
	var nein: Button = v.knopf("Abbrechen", func(): fertig[0] = false, "", h)
	var bj: Button = v.knopf(ja, func(): fertig[0] = true, "Gefahr" if gefahr else "Haupt", h)
	(nein if gefahr else bj).grab_focus()
	while fertig[0] == null:
		await get_tree().process_frame
		if not is_instance_valid(grund):
			return false
		if Input.is_action_just_pressed("ui_cancel"):
			fertig[0] = false
	grund.queue_free()
	return fertig[0]


func frage(titel: String, text: String, ja: String, gefahr := true) -> bool:
	return await fenster(titel, text, ja, gefahr)

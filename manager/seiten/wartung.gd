extends "res://seite.gd"
## Neustart über die Verwaltung; Update, Start und Stopp des Containers per SSH (das ssh von Windows in einem eigenen Fenster).

var _stand: Label
var _ziel: LineEdit
var _ordner: LineEdit
var _port: SpinBox
var _sudo: CheckBox
var _neustart: Button


func aufbauen() -> void:
	var v := block("Spielversion")
	_stand = label("", "", v, true)
	var n := block("Neustart", "Speichert, trennt alle Spieler und startet nach wenigen Sekunden wieder.")
	_neustart = knopf("Server neu starten", func():
		if await haupt.frage("Server neu starten?", "Vorher wird gespeichert. Wer gerade spielt, wird getrennt und kann gleich wieder beitreten.", "Neu starten"):
			tu("neustart", {}, "Der Server startet neu"), "", n)
	_neustart.size_flags_horizontal = SIZE_SHRINK_BEGIN
	var s := block("Docker-Container", "Update, Start und Stopp laufen über SSH. Es öffnet sich ein Fenster, dort gibst du das Passwort deines Servers ein. Der Manager bekommt es nicht zu sehen.")
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 24)
	g.add_theme_constant_override("v_separation", 10)
	s.add_child(g)
	var a: Dictionary = haupt.aktiv
	label("SSH-Anmeldung", "", g)
	_ziel = eingabe(str(a.get("ssh", "")), "benutzer@%s" % str(a["adresse"]).trim_prefix("http://").trim_prefix("https://").get_slice(":", 0), g)
	label("SSH-Port", "", g)
	_port = zahl(1, 65535, int(a.get("port", 22)), g)
	label("Ordner der docker-compose.yml", "", g)
	_ordner = eingabe(str(a.get("ordner", "")), "z. B. /opt/stranded-foundry-server", g)
	label("", "", g)
	_sudo = CheckBox.new()
	_sudo.text = "Mit sudo ausführen"
	_sudo.button_pressed = bool(a.get("sudo", false))
	g.add_child(_sudo)
	var h := reihe(s, true)
	knopf("Auf neueste Version bringen", func():
		if await haupt.frage("Server aktualisieren?", "Die neueste Version wird geladen und der Server damit neu gestartet. Die Welt bleibt erhalten.", "Aktualisieren", false):
			if haupt.online:
				await tu("speichern")
			_ssh("%s pull && %s up -d", "Update"), "Haupt", h)
	knopf("Starten", func(): _ssh("%s up -d", "Start"), "", h)
	knopf("Stoppen", func():
		if await haupt.frage("Server stoppen?", "Der Server speichert und bleibt aus, bis du ihn wieder startest.", "Stoppen"):
			_ssh("%s stop", "Stopp"), "Gefahr", h)
	knopf("Docker-Protokoll", func(): _ssh("%s logs --tail 200 -f", "Protokoll"), "", h)


func neu(i: Dictionary) -> void:
	_neustart.disabled = i.is_empty()
	if i.is_empty():
		_stand.text = "Der Server ist gerade nicht erreichbar. Läuft der Container nicht, kannst du ihn unten starten."
		return
	var b := str(i["status"]["build"])
	var neueste := str(haupt.version.get("label", ""))
	_stand.text = "Auf dem Server läuft: %s" % (b if b != "" else "Entwicklerversion")
	if neueste != "" and b != "":
		_stand.text += "\nDas ist die neueste Version." if b == neueste else "\nNeu verfügbar: %s" % neueste


## Baut den Aufruf. Nur harmlose Zeichen in Ziel und Ordner, damit nichts davon als Befehl verstanden wird.
static func befehl(ziel: String, port: int, ordner: String, sudo: bool, was: String) -> PackedStringArray:
	var rz := RegEx.create_from_string("^[A-Za-z0-9_][A-Za-z0-9_.-]*@[A-Za-z0-9][A-Za-z0-9_.-]*$")
	var ro := RegEx.create_from_string("^[~/][A-Za-z0-9_./-]*$")
	if rz.search(ziel) == null or ro.search(ordner) == null:
		return PackedStringArray()
	return PackedStringArray(["-t", "-p", str(port), ziel, "cd %s && %s" % [ordner, was.replace("%s", "sudo docker compose" if sudo else "docker compose")]])


func _ssh(was: String, name_: String) -> void:
	var z := _ziel.text.strip_edges()
	var o := _ordner.text.strip_edges()
	_port.apply()
	var b := befehl(z, int(_port.value), o, _sudo.button_pressed, was)
	if b.is_empty():
		haupt.melden("Bitte SSH-Anmeldung (benutzer@server) und Ordner eintragen, ohne Leer- und Sonderzeichen", true)
		return
	haupt.aktiv.merge({"ssh": z, "ordner": o, "port": int(_port.value), "sudo": _sudo.button_pressed}, true)
	haupt.sichern()
	# cmd /k lässt das Fenster offen, damit man das Ergebnis lesen kann
	var pid := OS.create_process("cmd.exe", PackedStringArray(["/k", "ssh"]) + b, true) if OS.get_name() == "Windows" else -1
	haupt.melden("%s: Weiter geht es im neuen Fenster" % name_ if pid > 0 else "Das SSH-Fenster ließ sich nicht öffnen", pid <= 0)

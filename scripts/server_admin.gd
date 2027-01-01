extends RefCounted
## Fernverwaltung des dedizierten Servers für den Server-Manager (manager/).
## Aktiv nur, wenn FG_ADMIN_PASSWORD gesetzt ist. Das Passwort selbst geht nie über die Leitung: Jede Anfrage trägt eine
## Einmalnummer vom Server und eine HMAC-SHA256-Unterschrift über Einmalnummer, Pfad und Inhalt.
##   GET  /admin/nonce            -> {"nonce", "api", "an"}
##   POST /admin   {"cmd": …}     Kopfzeilen X-SF-Nonce und X-SF-Sig
## Der Inhalt ist nicht verschlüsselt: im Heimnetz oder über VPN benutzen, nicht offen ins Internet stellen.

const API := 1
const NONCE_MS := 60000
const FEHLER_MAX := 8             # falsche Versuche je Adresse und Minute
const LOG_MAX := 600
const MAX_SPIELER := 8
const MODI := ["peaceful", "normal", "survival"]
const KARTEN := ["endless", "small", "medium", "large"]
const MENGEN := ["low", "normal", "high"]
const WETTER := ["clear", "rain", "sandstorm", "storm", "meteors"]

var server                        # server.gd
var passwort := ""
var gesperrt: Array = []          # Namen, die nicht mehr beitreten dürfen
var neue_welt := {}               # Vorgaben für die nächste neue Welt (überschreiben die Umgebungsvariablen)
var _nonces := {}                 # Einmalnummer -> Zeit
var _fehler := {}                 # Adresse -> [Zeit, …]
var _krypto := Crypto.new()
var protokoll: Protokoll


## Schreibt alles mit, was der Server ausgibt (auch aus Hintergrund-Threads)
class Protokoll extends Logger:
	var zeilen: Array = []        # [Nummer, Uhrzeit, Art, Text]
	var nr := 0
	var _m := Mutex.new()

	func _dazu(art: String, text: String) -> void:
		_m.lock()
		for z in text.strip_edges().split("\n", false):
			nr += 1
			zeilen.append([nr, Time.get_time_string_from_system(), art, z.left(400), int(Time.get_unix_time_from_system())])
		while zeilen.size() > LOG_MAX:
			zeilen.pop_front()
		_m.unlock()

	func _log_message(message: String, error: bool) -> void:
		_dazu("fehler" if error else "chat" if message.begins_with("[Chat]") else "info", message)

	func _log_error(_f: String, file: String, line: int, code: String, why: String, _e: bool, typ: int, _b: Array[ScriptBacktrace]) -> void:
		_dazu("warnung" if typ == ERROR_TYPE_WARNING else "fehler", "%s (%s:%d)" % [why if why != "" else code, file.get_file(), line])

	func ab(n: int) -> Array:
		_m.lock()
		var l := zeilen.filter(func(z): return z[0] > n)
		_m.unlock()
		return l


func setup(p_server) -> void:
	server = p_server
	passwort = OS.get_environment("FG_ADMIN_PASSWORD")
	if passwort != "":
		protokoll = Protokoll.new()
		OS.add_logger(protokoll)


func an() -> bool:
	return passwort != ""


# ---------------------------------------------------------------- Einstellungen (Datei server.json, geht vor den Umgebungsvariablen)
func _datei() -> String:
	return server.data_dir + "/server.json"


func laden() -> void:
	var d = JSON.parse_string(FileAccess.get_file_as_string(_datei())) if FileAccess.file_exists(_datei()) else null
	if not d is Dictionary:
		return
	_anwenden(d.get("einstellungen", {}))
	gesperrt = Array(d.get("gesperrt", [])).map(func(n): return str(n))
	neue_welt = d.get("neue_welt", {})


func _merken() -> bool:
	var f := FileAccess.open(_datei(), FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify({"einstellungen": einstellungen(), "gesperrt": gesperrt, "neue_welt": neue_welt}, "\t"))
	f.close()
	return true


func einstellungen() -> Dictionary:
	return {"name": Net.server_name, "passwort": Net.password if Net.mode != Net.OFFLINE else server.spiel_passwort, "max": Net.max_players,
		"autosave": server.autosave_min, "backups": server.backups}


func _anwenden(e: Dictionary) -> void:
	if e.has("name") and str(e["name"]).strip_edges() != "":
		Net.server_name = str(e["name"]).strip_edges().left(60)
	if e.has("passwort"):
		server.spiel_passwort = str(e["passwort"]).left(80)
		if Net.mode != Net.OFFLINE:
			Net.password = server.spiel_passwort
	if e.has("max"):
		Net.max_players = clampi(int(e["max"]), 1, MAX_SPIELER)
	if e.has("autosave"):
		server.autosave_min = clampf(float(e["autosave"]), 1.0, 240.0)
		server._autosave_t = minf(server._autosave_t, server.autosave_min * 60.0)
	if e.has("backups"):
		server.backups = clampi(int(e["backups"]), 1, 500)


# ---------------------------------------------------------------- Anmeldung
func neue_nummer() -> String:
	var jetzt := Time.get_ticks_msec()
	for n in _nonces.keys():
		if jetzt - int(_nonces[n]) > NONCE_MS:
			_nonces.erase(n)
	while _nonces.size() > 500:
		_nonces.erase(_nonces.keys()[0])
	var s := _krypto.generate_random_bytes(16).hex_encode()
	_nonces[s] = jetzt
	return s


func zu_oft(adresse: String) -> bool:
	var jetzt := Time.get_ticks_msec()
	var l: Array = Array(_fehler.get(adresse, [])).filter(func(t): return jetzt - int(t) < 60000)
	if l.is_empty():
		_fehler.erase(adresse)
	else:
		_fehler[adresse] = l
	return l.size() >= FEHLER_MAX


static func unterschrift(pw: String, nummer: String, pfad: String, inhalt: PackedByteArray) -> String:
	var hc := HashingContext.new()
	hc.start(HashingContext.HASH_SHA256)
	if not inhalt.is_empty():
		hc.update(inhalt)
	var text := "%s\n%s\n%s" % [nummer, pfad, hc.finish().hex_encode()]
	return Crypto.new().hmac_digest(HashingContext.HASH_SHA256, pw.to_utf8_buffer(), text.to_utf8_buffer()).hex_encode()


## "" = in Ordnung, sonst "nummer" (abgelaufen, neue holen) oder "passwort"
func pruefen(nummer: String, sig: String, pfad: String, inhalt: PackedByteArray, adresse: String) -> String:
	if not _nonces.has(nummer) or Time.get_ticks_msec() - int(_nonces[nummer]) > NONCE_MS:
		return "nummer"
	_nonces.erase(nummer)
	var soll := unterschrift(passwort, nummer, pfad, inhalt)
	if sig.length() == soll.length() and _krypto.constant_time_compare(soll.to_utf8_buffer(), sig.to_utf8_buffer()):
		return ""
	if not _fehler.has(adresse):
		_fehler[adresse] = []
	_fehler[adresse].append(Time.get_ticks_msec())
	print("Verwaltung: falsches Admin-Passwort von %s" % adresse)
	return "passwort"


# ---------------------------------------------------------------- Befehle
## Antwort: {"ok": true, …} oder {"fehler": "Text"}
func ausfuehren(d: Dictionary) -> Dictionary:
	var cmd := str(d.get("cmd", ""))
	var w = server.world
	match cmd:
		"info":
			return _info(int(d.get("log", 0)))
		"listen":
			return {"ok": true, "items": _items(), "techs": _techs()}
		"einstellungen":
			var e: Dictionary = d.get("werte", {})
			_anwenden(e)
			print("Verwaltung: Einstellungen geändert (%s)" % ", ".join(e.keys()))
			return {"ok": true} if _merken() else {"fehler": "server.json konnte nicht geschrieben werden"}
		"chat":
			var t := str(d.get("text", "")).strip_edges().left(200)
			if t == "":
				return {"fehler": "Kein Text"}
			Net.broadcast_chat("Server", t, Color(1.0, 0.72, 0.3))
			return {"ok": true}
		"kick":
			return _kick(str(d.get("name", "")), str(d.get("grund", "")))
		"sperren":
			var n := str(d.get("name", ""))
			if n == "":
				return {"fehler": "Kein Name"}
			if bool(d.get("an", true)):
				if not ist_gesperrt(n):
					gesperrt.append(n)
				_kick(n, "Du bist auf diesem Server gesperrt")
			else:
				gesperrt = gesperrt.filter(func(x): return str(x).to_lower() != n.to_lower())
			print("Verwaltung: %s %s" % [n, "gesperrt" if bool(d.get("an", true)) else "entsperrt"])
			_merken()
			return {"ok": true}
		"geben":
			return _geben(str(d.get("name", "")), str(d.get("item", "")), int(d.get("n", 1)))
		"spieler_loeschen":
			var n := str(d.get("name", ""))
			if _peer(n) != 0:
				return {"fehler": "%s ist gerade online" % n}
			if not Net.stored.erase(n):
				return {"fehler": "Spieler unbekannt"}
			print("Verwaltung: Spielerdaten von %s gelöscht" % n)
			return {"ok": true}
		"zeit":
			var frac := fposmod(float(d.get("h", 12.0)) - 12.0, 24.0) / 24.0
			var nt: float = (floorf(w.time / w.DAY_LENGTH) + frac) * w.DAY_LENGTH
			w.time = nt if nt >= w.time else nt + w.DAY_LENGTH
			return {"ok": true}
		"wetter":
			if not str(d.get("art", "")) in WETTER:
				return {"fehler": "Unbekanntes Wetter"}
			Net.server_event("weather", [str(d["art"]), clampf(float(d.get("sek", 120.0)), 5.0, 3600.0)])
			return {"ok": true}
		"modus":
			if not str(d.get("modus", "")) in MODI:
				return {"fehler": "Unbekannte Schwierigkeit"}
			w.opts["mode"] = str(d["modus"])
			if w.opts["mode"] == "peaceful":
				w.hz.creatures.clear()
			print("Verwaltung: Schwierigkeit jetzt %s" % w.opts["mode"])
			return {"ok": true}
		"evolution":
			w.hz.evolution = clampf(float(d.get("wert", 0.0)), 0.0, 1.0)
			return {"ok": true}
		"kreaturen_weg":
			var n: int = w.hz.creatures.size()
			w.hz.creatures.clear()
			return {"ok": true, "n": n}
		"forschen":
			return _forschen(str(d.get("id", "")))
		"aurora":
			for r in Data.REPAIR:
				while server.ship.accepts(r[0]):
					server.ship.insert(r[0])
			return {"ok": true}
		"speichern":
			return {"ok": true} if server.save() else {"fehler": "Speichern fehlgeschlagen"}
		"sicherungen":
			return {"ok": true, "liste": sicherungen()}
		"sichern":
			return _sichern("manuell_" + _name(str(d.get("name", ""))))
		"holen":
			var p := _pfad(str(d.get("datei", "")))
			if str(d.get("datei", "")) == "world.json":
				server.save()
				p = server.data_dir + "/world.json"
			return {"fehler": "Datei nicht gefunden"} if p == "" else {"ok": true, "_roh": p}
		"loeschen":
			var p := _pfad(str(d.get("datei", "")))
			return {"fehler": "Datei nicht gefunden"} if p == "" or DirAccess.remove_absolute(p) != OK else {"ok": true}
		"wiederherstellen":
			var p := _pfad(str(d.get("datei", "")))
			return {"fehler": "Datei nicht gefunden"} if p == "" else _einsetzen(FileAccess.get_file_as_string(p), str(d["datei"]))
		"hochladen":
			return _einsetzen(str(d.get("inhalt", "")), str(d.get("name", "Datei")))
		"neue_welt":
			return _neue_welt(d)
		"neustart":
			if not server.save():
				return {"fehler": "Speichern fehlgeschlagen, Neustart abgebrochen"}
			server.neustart(str(d.get("grund", "")))
			return {"ok": true}
	return {"fehler": "Unbekannter Befehl"}


func ist_gesperrt(n: String) -> bool:
	return gesperrt.any(func(x): return str(x).to_lower() == n.to_lower())


func _peer(n: String) -> int:
	for id in Net.players:
		if Net.players[id]["name"] == n:
			return id
	return 0


func _info(ab: int) -> Dictionary:
	var w = server.world
	var sp := []
	for id in Net.players:
		var p: Dictionary = Net.players[id]
		sp.append({"name": p["name"], "online": true, "x": int(p["pos"].x / 32.0), "y": int(p["pos"].y / 32.0), "rolle": str(p.get("role", "")), "teile": _teile(p["name"])})
	for n in Net.stored:
		if _peer(n) == 0:
			var o: Vector2 = Net.stored[n].get("pos", Vector2.ZERO)
			sp.append({"name": n, "online": false, "x": int(o.x / 32.0), "y": int(o.y / 32.0), "rolle": "", "teile": _teile(n)})
	return {"ok": true, "api": API, "status": server.status(), "spieler": sp, "gesperrt": gesperrt, "einstellungen": einstellungen(),
		"welt": {"seed": w.seed_value, "opts": w.opts, "tag": int(w.time / w.DAY_LENGTH + 0.5) + 1, "wetter": w.hz.weather, "evolution": w.hz.evolution, "schiff": Data.schiff},
		"speicher": {"zuletzt": server.gespeichert_um, "unix": server.gespeichert_unix, "naechstes_s": int(server._autosave_t)},
		"fps": Engine.get_frames_per_second(), "tick_ms": snappedf(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, 0.1),
		"ram_mb": int(OS.get_static_memory_usage() / 1048576.0), "log": protokoll.ab(ab) if protokoll != null else []}


func _teile(n: String) -> int:
	var s := 0
	for k in Net.stored.get(n, {}).get("inv", {}):
		s += int(Net.stored[n]["inv"][k])
	return s


func _items() -> Array:
	var l := []
	for id in Data.items:
		if Data.gibt_es(id) and not id in Data.UNANTASTBAR:
			l.append([id, Data.item_name(id)])
	l.sort_custom(func(a, b): return str(a[1]).naturalnocasecmp_to(str(b[1])) < 0)
	return l


func _techs() -> Array:
	var l := []
	for id in Data.TECHS:
		l.append([id, Data.TECHS[id]["name"], int(Data.TECHS[id].get("tier", 1)), server.world.researched.has(id)])
	return l


func _kick(n: String, grund: String) -> Dictionary:
	var id := _peer(n)
	if id == 0:
		return {"fehler": "%s ist nicht online" % n}
	Net._kick(id, grund if grund.strip_edges() != "" else "Vom Server getrennt")
	print("Verwaltung: %s getrennt" % n)
	return {"ok": true}


func _geben(n: String, item: String, anzahl: int) -> Dictionary:
	if not Data.items.has(item) or item in Data.UNANTASTBAR:
		return {"fehler": "Gegenstand unbekannt"}
	anzahl = clampi(anzahl, 1, 100000)
	var id := _peer(n)
	if id != 0:
		Net.schenken(id, {item: anzahl})
	elif Net.stored.has(n):
		var inv: Dictionary = Net.stored[n]["inv"]
		inv[item] = int(inv.get(item, 0)) + anzahl
	else:
		return {"fehler": "Spieler unbekannt"}
	print("Verwaltung: %d × %s an %s" % [anzahl, Data.item_name(item), n])
	return {"ok": true}


func _forschen(id: String) -> Dictionary:
	var w = server.world
	var n := 0
	if id == "alle":
		for t in Data.TECHS:
			if not w.researched.has(t) and not Data.TECHS[t].has("endlos"):
				w._complete(t)
				n += 1
	elif not Data.TECHS.has(id):
		return {"fehler": "Forschung unbekannt"}
	elif not w.researched.has(id):
		w._complete(id)
		n = 1
	return {"ok": true, "n": n}


# ---------------------------------------------------------------- Sicherungen
func _name(s: String) -> String:
	var o := ""
	for c in s.strip_edges().replace(" ", "_").left(40):
		if c.is_valid_int() or c.to_lower() != c.to_upper() or c in "_-":
			o += c
	return (o + "_" if o != "" else "") + Time.get_datetime_string_from_system().replace(":", "-")


func sicherungen() -> Array:
	var l := []
	var ord: String = server.data_dir + "/backups/"
	for f in DirAccess.get_files_at(ord):
		if f.ends_with(".json"):
			l.append({"datei": f, "groesse": FileAccess.get_size(ord + f), "zeit": FileAccess.get_modified_time(ord + f), "auto": f.begins_with("world_")})
	l.sort_custom(func(a, b): return a["zeit"] > b["zeit"])
	return l


## Nur Dateien, die wirklich im Sicherungsordner liegen
func _pfad(datei: String) -> String:
	return server.data_dir + "/backups/" + datei if datei in DirAccess.get_files_at(server.data_dir + "/backups") else ""


func _sichern(name_: String) -> Dictionary:
	if not server.save():
		return {"fehler": "Speichern fehlgeschlagen"}
	var ziel: String = "%s/backups/%s.json" % [server.data_dir, name_]
	if DirAccess.copy_absolute(server.data_dir + "/world.json", ziel) != OK:
		return {"fehler": "Sicherung konnte nicht geschrieben werden"}
	print("Verwaltung: Sicherung %s.json" % name_)
	return {"ok": true, "datei": name_ + ".json"}


## Anderen Stand einsetzen: prüfen, den jetzigen sichern, austauschen, neu starten
func _einsetzen(text: String, woher: String) -> Dictionary:
	var d = JSON.parse_string(text)
	if not d is Dictionary or int(d.get("version", 0)) < 3 or not d.get("buildings") is Array or not (d.has("chunks") or d.has("chunk_list")):
		return {"fehler": "Das ist kein gültiger Spielstand"}
	var s := _sichern("vor_wechsel_" + _name(""))
	if s.has("fehler"):
		return s
	var tmp: String = server.data_dir + "/world.neu"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return {"fehler": "Spielstand konnte nicht geschrieben werden"}
	f.store_string(text)
	f.close()
	if f.get_error() != OK or DirAccess.rename_absolute(tmp, server.data_dir + "/world.json") != OK:
		return {"fehler": "Spielstand konnte nicht geschrieben werden"}
	print("Verwaltung: Spielstand gewechselt (%s)" % woher)
	server.neustart("Der Server lädt einen anderen Spielstand")
	return {"ok": true, "sicherung": s["datei"]}


func _neue_welt(d: Dictionary) -> Dictionary:
	if not str(d.get("modus", "")) in MODI or not str(d.get("karte", "")) in KARTEN or not str(d.get("rohstoffe", "")) in MENGEN:
		return {"fehler": "Ungültige Vorgaben"}
	var s := _sichern("vor_neuer_welt_" + _name(""))
	if s.has("fehler"):
		return s
	neue_welt = {"FG_MODE": str(d["modus"]), "FG_MAP": str(d["karte"]), "FG_RESOURCES": str(d["rohstoffe"]), "FG_SEED": str(int(d.get("seed", 0)))}
	if not _merken() or DirAccess.remove_absolute(server.data_dir + "/world.json") != OK:
		return {"fehler": "Die alte Welt konnte nicht weggelegt werden"}
	print("Verwaltung: neue Welt wird erzeugt")
	server.neustart("Der Server startet eine neue Welt")
	return {"ok": true, "sicherung": s["datei"]}

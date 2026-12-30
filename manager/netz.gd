extends Node
## Verbindung zur Verwaltung des Servers (Gegenstück: scripts/server_admin.gd im Spiel).
## Das Admin-Passwort wird nie gesendet, nur eine Unterschrift (HMAC-SHA256) über Einmalnummer, Pfad und Inhalt.

const API := 1

var url := ""
var passwort := ""
var _nummer := ""
var _belegt := false


## "192.168.1.20", "server:8081" oder "https://name" -> vollständige Adresse ("" = unbrauchbar)
static func adresse(text: String) -> String:
	var t := text.strip_edges().trim_suffix("/")
	var schema := "http://"
	for s in ["http://", "https://"]:
		if t.begins_with(s):
			schema = s
			t = t.substr(s.length())
	t = t.get_slice("/", 0)
	if t == "" or t.contains(" ") or t.contains("@"):
		return ""
	var hat_port := t.get_slice("]", 1).contains(":") if t.begins_with("[") else t.contains(":")
	return schema + t + ("" if hat_port or schema == "https://" else ":8080")


## Antwort immer ein Dictionary. Bei Problemen "fehler" (Text) und "grund" (netz, alt, aus, passwort, zu_oft)
func ruf(cmd: String, werte := {}, warten := 12.0) -> Dictionary:
	while _belegt:
		await get_tree().process_frame
	_belegt = true
	var r: Dictionary = await _ruf(cmd, werte, warten)
	_belegt = false
	return r


func _ruf(cmd: String, werte: Dictionary, warten: float) -> Dictionary:
	for versuch in 2:
		if _nummer == "":
			var n: Dictionary = await _hol(url + "/admin/nonce", PackedStringArray(), PackedByteArray(), 6.0)
			if n.has("fehler"):
				return n
			if not n.has("nonce"):
				return {"fehler": "Dieser Server kennt die Verwaltung noch nicht. Bitte zuerst den Server aktualisieren.", "grund": "alt"}
			if not bool(n["an"]):
				return {"fehler": "Am Server ist noch kein Admin-Passwort gesetzt (FG_ADMIN_PASSWORD in der docker-compose.yml).", "grund": "aus"}
			_nummer = str(n["nonce"])
		var inhalt := JSON.stringify(werte.merged({"cmd": cmd}, true)).to_utf8_buffer()
		var kopf := PackedStringArray(["Content-Type: application/json", "X-SF-Nonce: " + _nummer, "X-SF-Sig: " + unterschrift(passwort, _nummer, "/admin", inhalt)])
		_nummer = ""
		var r: Dictionary = await _hol(url + "/admin", kopf, inhalt, warten)
		_nummer = str(r.get("nonce", ""))
		if r.get("grund", "") != "nummer":
			return r
	return {"fehler": "Der Server hat die Anfrage nicht angenommen", "grund": "netz"}


static func unterschrift(pw: String, nummer: String, pfad: String, inhalt: PackedByteArray) -> String:
	var hc := HashingContext.new()
	hc.start(HashingContext.HASH_SHA256)
	if not inhalt.is_empty():
		hc.update(inhalt)
	var text := "%s\n%s\n%s" % [nummer, pfad, hc.finish().hex_encode()]
	return Crypto.new().hmac_digest(HashingContext.HASH_SHA256, pw.to_utf8_buffer(), text.to_utf8_buffer()).hex_encode()


func _hol(ziel: String, kopf: PackedStringArray, inhalt: PackedByteArray, warten: float) -> Dictionary:
	var h := HTTPRequest.new()
	h.timeout = warten
	h.use_threads = true
	add_child(h)
	var err := h.request_raw(ziel, kopf, HTTPClient.METHOD_GET if inhalt.is_empty() else HTTPClient.METHOD_POST, inhalt)
	if err != OK:
		h.queue_free()
		return {"fehler": "Die Adresse ist ungültig", "grund": "netz"}
	var a: Array = await h.request_completed
	h.queue_free()
	if a[0] != HTTPRequest.RESULT_SUCCESS:
		return {"fehler": "Der Server antwortet nicht", "grund": "netz"}
	var bytes: PackedByteArray = a[3]
	for z in a[2]:
		if str(z).to_lower().begins_with("content-type:") and str(z).contains("octet-stream"):
			return {"ok": true, "bytes": bytes}
	var d = JSON.parse_string(bytes.get_string_from_utf8())
	if d is Dictionary:
		return d
	return {} if int(a[1]) == 200 else {"fehler": "Unerwartete Antwort (%d)" % int(a[1]), "grund": "netz"}


## Beliebige JSON-Datei aus dem Netz (Versionsinfo)
func json(ziel: String) -> Dictionary:
	return await _hol(ziel, PackedStringArray(), PackedByteArray(), 10.0)

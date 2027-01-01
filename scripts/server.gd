extends Node
## Dedizierter Server (ohne Grafik). Start:  godot --headless --path <Projekt> res://server.tscn
## Einstellungen über Umgebungsvariablen (siehe SERVER.md / docker-compose.yml).

const WorldScript := preload("res://scripts/world.gd")
const T := 32

var world
var ship = null
var data_dir := "user://server"
var autosave_min := 10.0
var backups := 10
var spiel_passwort := ""
var gespeichert_um := ""
var gespeichert_unix := 0
var admin = null                 # Fernverwaltung (server_admin.gd)
var _ende := false              # beendet sich gerade: nicht noch einmal speichern
var http_port := 8080
var _autosave_t := 0.0
var _launch_t := 0.0
var _http: TCPServer
var _clients: Array = []

# Werte, die der Spiel-Code von "game" erwartet
var player_pos := Vector2.ZERO
var facing := 0.0
var moving := false
var walk_anim := 0.0
var is_mining := false
var mining_anim := 0.0


func _env(k: String, def: String) -> String:
	if admin != null and admin.neue_welt.has(k):
		return str(admin.neue_welt[k])
	var v := OS.get_environment(k)
	return v if v != "" else def


func _ready() -> void:
	Engine.physics_ticks_per_second = 60
	data_dir = _env("FG_DATA_DIR", "user://server")
	DirAccess.make_dir_recursive_absolute(data_dir + "/backups")
	autosave_min = float(_env("FG_AUTOSAVE_MIN", "5"))
	backups = int(_env("FG_BACKUPS", "10"))
	http_port = int(_env("FG_HTTP_PORT", "8080"))
	Net.max_players = int(_env("FG_MAX_PLAYERS", "4"))
	Net.server_name = _env("FG_SERVER_NAME", "Stranded-Foundry-Server")
	spiel_passwort = _env("FG_PASSWORD", "")
	admin = preload("res://scripts/server_admin.gd").new()
	admin.setup(self)
	admin.laden()
	Net.sperre = admin.ist_gesperrt
	world = WorldScript.new()
	add_child(world)
	world.goal_reached.connect(func(t): Net.broadcast_chat("", "Ziel erreicht: " + t, Color(0.55, 1.0, 0.55)))
	if not _load():
		_new_world(int(_env("FG_SEED", "0")))
	Net.attach(self, world)
	var port := int(_env("FG_PORT", str(Net.DEFAULT_PORT)))
	var err: Error = Net.host(port, spiel_passwort, true)
	if err != OK:
		push_error("Server konnte Port %d nicht öffnen (%s)" % [port, error_string(err)])
		get_tree().quit(1)
		return
	Net.attach(self, world)
	print("Stranded-Foundry-Server '%s' läuft auf UDP-Port %d (max. %d Spieler, Passwort: %s)" % [
		Net.server_name, port, Net.max_players, "ja" if Net.password != "" else "nein"])
	print("Spielversion: %s" % str(ProjectSettings.get_setting("application/config/version", "Entwicklerversion")))
	if http_port > 0:
		_http = TCPServer.new()
		if _http.listen(http_port) == OK:
			print("Statusseite: http://<server>:%d/" % http_port)
			print("Server-Manager: %s" % ("bereit auf Port %d" % http_port if admin.an() else "aus (FG_ADMIN_PASSWORD setzen)"))
		else:
			_http = null
	_autosave_t = autosave_min * 60.0
	# wenn der letzte Spieler geht: sofort speichern
	Net.players_changed.connect(func():
		if Net.players.is_empty() and world != null:
			save())


func _new_world(seed_v: int) -> void:
	world.clear_buildings()
	world.opts = {"mode": _env("FG_MODE", "normal"), "map": "large" if _env("FG_MAP", "endless") == "endless" else _env("FG_MAP", "endless"), "res": _env("FG_RESOURCES", "normal"), "gen": 5, "endless": _env("FG_MAP", "endless") == "endless"}
	if _env("FG_SPIEL", "") == "heimat" and Settings.HEIMAT_AN:
		world.opts["spiel"] = "heimat"
	world.generate(seed_v if seed_v != 0 else randi())
	world.time = 30.0
	world.inventory = {}
	world.produced = {}
	world.goals_done = 0
	world.reset_research()
	_ensure_ship()
	world.chart_around(spawn_pos(0) / T, world.CHART_R + 0.4, true)
	print("Neue Welt erzeugt (Seed %d)" % world.seed_value)


func _ensure_ship() -> void:
	ship = null
	for b in world.buildings:
		if b.type == "ship":
			ship = b
			world.ship_ref = ship
			return
	world.clear_area(world.ship_pos() - Vector2i(3, 3), Vector2i(12, 10))
	if Data.schiff_gross():
		var f := Data.schiff_feld(Vector2(world.ship_pos()) + Vector2(Data.building_size("ship", 0)) * 0.5).grow(2)
		world.clear_area(f.position, f.size)
	ship = world.place("ship", world.ship_pos(), 0)
	world.ship_ref = ship


func spawn_pos(i: int) -> Vector2:
	var base: Vector2 = ship.center_px() + Vector2(0, Data.schiff_vor() * T)
	return base + Vector2((i % 4) * 1.2 - 1.8, (i / 4) * 1.2) * T


func launch_ship() -> void:
	if ship == null or not ship.is_repaired():
		return
	ship.launching = true
	ship.launch_t = 0.0
	_launch_t = 12.0
	Net.broadcast_chat("", "Die AURORA startet!", Color(1, 0.8, 0.4))


func on_action_result(_a: String, _p: Array, _r: Dictionary) -> void:
	pass


func _physics_process(delta: float) -> void:
	world.simulate(delta)
	if _launch_t > 0.0:
		_launch_t -= delta
		if _launch_t <= 0.0:
			ship.launching = false
			ship.launch_t = 0.0
	_autosave_t -= delta
	if _autosave_t <= 0.0 and autosave_min > 0.0:
		_autosave_t = autosave_min * 60.0
		save()


func _process(_delta: float) -> void:
	_poll_http()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE:
		if world != null and is_inside_tree() and not _ende:
			save()


# ======================================================================
# Speichern mit Backups
# ======================================================================
func save() -> bool:
	if _ende:                      # der nächste Start soll genau das finden, was jetzt daliegt
		return true
	var d: Dictionary = world.to_dict()
	d.erase("inventory")
	d["players"] = Net.save_players()
	var path := data_dir + "/world.json"
	if FileAccess.file_exists(path):
		var stamp := Time.get_datetime_string_from_system().replace(":", "-")
		DirAccess.copy_absolute(path, data_dir + "/backups/world_%s.json" % stamp)
		_prune_backups()
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_error("Speichern fehlgeschlagen: " + path)
		return false
	f.store_string(JSON.stringify(d))
	f.close()
	gespeichert_um = Time.get_datetime_string_from_system()
	gespeichert_unix = int(Time.get_unix_time_from_system())
	print("Gespeichert")
	return true


## Beenden und neu starten. Im Container übernimmt das Docker (restart: unless-stopped), sonst der Server selbst.
func neustart(grund: String) -> void:
	if _ende:
		return
	_ende = true
	for id in Net.players.keys():
		Net._kick(id, grund if grund != "" else "Der Server startet neu – gleich wieder da")
	print("Neustart …")
	await get_tree().create_timer(1.5).timeout
	if not FileAccess.file_exists("/.dockerenv") and not FileAccess.file_exists("/run/.containerenv") and OS.get_environment("FG_CONTAINER") == "":
		_http = null
		Net.leave()
		OS.create_process(OS.get_executable_path(), OS.get_cmdline_args())
	get_tree().quit()


func _prune_backups() -> void:
	var dir := DirAccess.open(data_dir + "/backups")
	if dir == null:
		return
	var files := []
	for f in dir.get_files():
		if f.begins_with("world_") and f.ends_with(".json"):
			files.append(f)
	files.sort()
	while files.size() > backups:
		dir.remove(files.pop_front())


func _load() -> bool:
	var path := data_dir + "/world.json"
	if not FileAccess.file_exists(path):
		return false
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(d) != TYPE_DICTIONARY or not world.from_dict(d):
		push_error("Spielstand %s nicht lesbar – neue Welt" % path)
		return false
	_ensure_ship()
	Net.load_players(d.get("players", {}))
	print("Spielstand geladen: %s" % path)
	return true


# ======================================================================
# Kleine Statusseite (HTTP)
# ======================================================================
func status() -> Dictionary:
	var pl := []
	for id in Net.players:
		var p: Dictionary = Net.players[id]
		pl.append({"name": p["name"], "x": int(p["pos"].x / T), "y": int(p["pos"].y / T)})
	var day: float = fmod(world.time / world.DAY_LENGTH + 0.5, 1.0)
	return {
		"server": Net.server_name, "version": Net.VERSION, "build": str(ProjectSettings.get_setting("application/config/version", "")), "players": pl, "max_players": Net.max_players,
		"uptime_s": int((Time.get_ticks_msec() - Net.start_msec) / 1000.0),
		"aurora_percent": int(ship.progress_frac() * 100.0) if ship != null else 0,
		"research": Data.TECHS[world.current_research]["name"] if world.current_research != "" else "",
		"researched": world.researched.size(), "techs": Data.TECHS.size(),
		"goals_done": world.goals_done, "goals": Data.ziele.size(),
		"buildings": world.buildings.size(), "day_time": "%02d:%02d" % [int(day * 24.0), int(fmod(day * 1440.0, 60.0))],
		"mode": world.mode(), "weather": world.hz.WEATHER_NAMES[world.hz.weather], "evolution_percent": int(world.hz.evolution * 100.0),
		"creatures": world.hz.creatures.size(), "nests": world.hz.nests.size(), "wrecks_opened": world.hz.wrecks_opened.size(),
	}.merged({"heimat": {"prozent": snappedf(world.heimat.prozent(), 0.1), "bewohner": world.heimat.siedler.size()}} if world.heimat != null else {})


const HTTP_MAX := 48 << 20         # größte Anfrage (hochgeladener Spielstand)

func _poll_http() -> void:
	if _http == null:
		return
	while _http.is_connection_available():
		var c := _http.take_connection()
		if _clients.size() >= 24:
			c.disconnect_from_host()
			continue
		_clients.append({"c": c, "t": Time.get_ticks_msec(), "rein": PackedByteArray(), "kopf": "", "len": 0, "raus": PackedByteArray(), "weg": 0})
	var keep := []
	for e in _clients:
		if _http_client(e):
			keep.append(e)
	_clients = keep


## Eine Verbindung ein Stück weiterbringen; false = fertig. Weder Empfang noch Versand halten das Spiel auf.
func _http_client(e: Dictionary) -> bool:
	var c: StreamPeerTCP = e["c"]
	c.poll()
	if c.get_status() != StreamPeerTCP.STATUS_CONNECTED:
		return false
	var jetzt := Time.get_ticks_msec()
	if not e["raus"].is_empty():
		var r: Array = c.put_partial_data(e["raus"].slice(e["weg"], e["weg"] + 262144))
		if r[0] != OK:
			return false
		if int(r[1]) > 0:
			e["weg"] += int(r[1])
			e["t"] = jetzt
		if e["weg"] < e["raus"].size():
			return jetzt - int(e["t"]) < 15000
		c.disconnect_from_host()
		return false
	var n := c.get_available_bytes()
	if n > 0:
		var r: Array = c.get_data(mini(n, 1 << 20))
		if r[0] != OK:
			return false
		e["rein"].append_array(r[1])
		e["t"] = jetzt
	if e["kopf"] == "":
		var t: String = e["rein"].slice(0, 16384).get_string_from_ascii()
		var i := t.find("\r\n\r\n")
		var l := 4
		if i < 0:
			i = t.find("\n\n")
			l = 2
		if i >= 0:
			e["kopf"] = t.substr(0, i)
			e["rein"] = e["rein"].slice(i + l)
			e["len"] = int(_kopfzeile(e["kopf"], "content-length"))
			# große Inhalte nur für Anfragen, die nach Verwaltung aussehen und eine gültige Einmalnummer tragen
			if e["len"] < 0 or e["len"] > HTTP_MAX or (e["len"] > 65536 and not admin._nonces.has(_kopfzeile(e["kopf"], "x-sf-nonce"))):
				_antwort(e, 413, "text/plain", "zu groß".to_utf8_buffer())
				return true
		elif e["rein"].size() >= 16384:
			return false
	if e["kopf"] != "" and e["rein"].size() >= e["len"]:
		_respond(e)
		return true
	return jetzt - int(e["t"]) < 5000


static func _kopfzeile(kopf: String, name_: String) -> String:
	for z in kopf.split("\n"):
		if z.get_slice(":", 0).strip_edges().to_lower() == name_:
			return z.substr(z.find(":") + 1).strip_edges()
	return ""


func _antwort(e: Dictionary, code: int, ctype: String, bytes: PackedByteArray) -> void:
	var text: String = {200: "OK", 401: "Unauthorized", 403: "Forbidden", 404: "Not Found", 413: "Payload Too Large", 429: "Too Many Requests"}.get(code, "Error")
	var raus := ("HTTP/1.1 %d %s\r\nContent-Type: %s\r\nContent-Length: %d\r\nConnection: close\r\nCache-Control: no-store\r\n\r\n" % [code, text, ctype, bytes.size()]).to_utf8_buffer()
	raus.append_array(bytes)
	e["raus"] = raus
	e["rein"] = PackedByteArray()


func _respond(e: Dictionary) -> void:
	var path: String = e["kopf"].get_slice("\n", 0).get_slice(" ", 1).get_slice("?", 0)
	if path.begins_with("/admin"):
		_verwaltung(e, path)
	elif path.begins_with("/api"):
		_antwort(e, 200, "application/json; charset=utf-8", JSON.stringify(status(), "  ").to_utf8_buffer())
	else:
		_antwort(e, 200, "text/html; charset=utf-8", _html(status()).to_utf8_buffer())


func _verwaltung(e: Dictionary, path: String) -> void:
	var j := func(code: int, d: Dictionary): _antwort(e, code, "application/json; charset=utf-8", JSON.stringify(d).to_utf8_buffer())
	if path == "/admin/nonce":
		j.call(200, {"api": admin.API, "an": admin.an(), "nonce": admin.neue_nummer() if admin.an() else "", "server": Net.server_name})
		return
	if not admin.an():
		j.call(403, {"fehler": "Die Verwaltung ist aus. Am Server FG_ADMIN_PASSWORD setzen.", "grund": "aus"})
		return
	var wer: String = e["c"].get_connected_host()
	if admin.zu_oft(wer):
		j.call(429, {"fehler": "Zu viele falsche Versuche. Bitte eine Minute warten.", "grund": "zu_oft"})
		return
	var p: String = admin.pruefen(_kopfzeile(e["kopf"], "x-sf-nonce"), _kopfzeile(e["kopf"], "x-sf-sig"), path, e["rein"], wer)
	if p != "":
		j.call(401, {"fehler": "Das Admin-Passwort stimmt nicht." if p == "passwort" else "Anfrage abgelaufen", "grund": p, "nonce": admin.neue_nummer()})
		return
	var d = JSON.parse_string(e["rein"].get_string_from_utf8())
	if not d is Dictionary:
		j.call(200, {"fehler": "Anfrage unlesbar"})
		return
	var r: Dictionary = {"fehler": "Der Server startet gerade neu"} if _ende else admin.ausfuehren(d)
	if r.has("_roh"):
		_antwort(e, 200, "application/octet-stream", FileAccess.get_file_as_bytes(r["_roh"]))
		return
	r["nonce"] = admin.neue_nummer()
	j.call(200, r)


func _html(st: Dictionary) -> String:
	var rows := ""
	for p in st["players"]:
		rows += "<li><b>%s</b> <span>bei %d / %d</span></li>" % [str(p["name"]).xml_escape(), p["x"], p["y"]]
	if rows == "":
		rows = "<li class='none'>Gerade niemand online</li>"
	var up: int = st["uptime_s"]
	return """<!doctype html><html lang="de"><head><meta charset="utf-8"><meta http-equiv="refresh" content="10">
<meta name="viewport" content="width=device-width,initial-scale=1"><title>%s</title><style>
body{margin:0;font-family:system-ui,sans-serif;background:#14161b;color:#e8e4dc}
main{max-width:640px;margin:40px auto;padding:0 20px}
h1{color:#ffb84d;margin:0 0 4px;font-size:28px}.sub{color:#8f96a3;margin-bottom:24px}
.grid{display:grid;grid-template-columns:repeat(2,1fr);gap:12px;margin-bottom:20px}
.card{background:#1f232b;border:1px solid #2c323d;border-radius:10px;padding:14px 16px}
.k{color:#8f96a3;font-size:13px}.v{font-size:22px;margin-top:4px}
.bar{height:8px;background:#2c323d;border-radius:4px;margin-top:8px;overflow:hidden}.bar i{display:block;height:100%%;background:#ffb84d}
ul{list-style:none;padding:0;margin:0}li{padding:8px 0;border-bottom:1px solid #2c323d}li span{color:#8f96a3;font-size:13px;margin-left:6px}
.none{color:#8f96a3}</style></head><body><main>
<h1>%s</h1><div class="sub">Stranded-Foundry-Server · Laufzeit %dh %02dm · Spielzeit %s Uhr</div>
<div class="grid">
<div class="card"><div class="k">Spieler online</div><div class="v">%d / %d</div></div>
<div class="card"><div class="k">%s</div><div class="v">%s</div><div class="bar"><i style="width:%d%%"></i></div></div>
<div class="card"><div class="k">Forschung</div><div class="v">%d / %d</div><div class="k">%s</div></div>
<div class="card"><div class="k">Ziele · Gebäude</div><div class="v">%d / %d · %d</div></div>
<div class="card"><div class="k">Wetter · Modus</div><div class="v">%s</div><div class="k">%s</div></div>
<div class="card"><div class="k">Kreaturen (Evolution %d %%)</div><div class="v">%d unterwegs · %d Nester</div></div>
</div><div class="card"><div class="k">Online</div><ul>%s</ul></div></main></body></html>""" % [
		str(st["server"]).xml_escape(), str(st["server"]).xml_escape(), up / 3600, (up / 60) % 60, st["day_time"],
		st["players"].size(), st["max_players"], "Bewohnbar" if st.has("heimat") else "AURORA repariert", "%.1f %% · %d Bewohner" % [st["heimat"]["prozent"], st["heimat"]["bewohner"]] if st.has("heimat") else "%d %%" % st["aurora_percent"], st["heimat"]["prozent"] if st.has("heimat") else st["aurora_percent"],
		st["researched"], st["techs"], (("läuft: " + str(st["research"])) if st["research"] != "" else "keine aktiv").xml_escape(),
		st["goals_done"], st["goals"], st["buildings"], st["weather"], {"peaceful": "Friedlich", "normal": "Normal", "survival": "Überleben"}.get(st["mode"], ""),
		st["evolution_percent"], st["creatures"], st["nests"], rows]

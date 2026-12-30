extends Node
## Mehrspieler über ENet. Der Server (Host im Spiel oder dedizierter Server) ist maßgeblich:
## Aktionen der Clients laufen über den Server, der sie prüft, ausführt und an alle verteilt.
## Alle simulieren die Fabrik selbst; der Server schickt regelmäßig Abgleichs-Schnappschüsse.

const Actions := preload("res://scripts/actions.gd")
const Markers := preload("res://scripts/markers.gd")
const VERSION := "fg-mp-27"
const DEFAULT_PORT := 24600
const COLORS := [Color(1.0, 0.55, 0.15), Color(0.25, 0.6, 1.0), Color(0.3, 0.85, 0.4), Color(0.85, 0.35, 0.85),
	Color(1.0, 0.85, 0.2), Color(0.3, 0.9, 0.9), Color(1.0, 0.35, 0.35), Color(0.7, 0.7, 0.75)]
const SNAP_RADIUS := 3         # Chunks rund um jeden Spieler im Abgleich
const SNAP_INTERVAL := 1.0
const STATE_INTERVAL := 0.1

enum { OFFLINE, HOST, CLIENT, DEDICATED }

signal joined
signal failed(reason: String)
signal chat_msg(from: String, text: String, col: Color)
signal players_changed

var mode := OFFLINE
var player_name := "Astronaut"
var password := ""
var port := DEFAULT_PORT
var max_players := 4
var server_name := "Stranded Foundry"
var sperre := Callable()           # dedizierter Server: ist dieser Name gesperrt?
var want_host := false            # Menü: nach dem Laden der Welt als Host starten

var game          # main.gd bzw. server.gd
var world
var players := {}                 # Peer-ID -> {name, color, pos, facing, moving, walk, mining, mine}
var stored := {}                  # Server: Name -> {inv, hotbar, pos} (auch für Spieler, die offline sind)
var welcome_world := {}
var welcome_player := {}
var start_msec := 0

var _snap_t := 0.0
var _state_t := 0.0
var _pdata_t := 0.0
var _req_id := 0
var _pending := {}               # Anfrage-Nr. -> [Aktion, Parameter]
var _signals_ok := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _exit_tree() -> void:
	# Beim Beenden sauber abmelden, damit der Server es sofort merkt
	if is_multi() and multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()


func is_multi() -> bool:
	return mode != OFFLINE


func is_server() -> bool:
	return mode == HOST or mode == DEDICATED


func is_client() -> bool:
	return mode == CLIENT


func my_id() -> int:
	return multiplayer.get_unique_id() if is_multi() else 1


func _connect_signals() -> void:
	if _signals_ok:
		return
	_signals_ok = true
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(func(): _fail("Verbindung zum Server fehlgeschlagen"))
	multiplayer.server_disconnected.connect(func(): _fail("Verbindung zum Server verloren"))


# ======================================================================
# Starten / Beitreten / Verlassen
# ======================================================================
func host(p_port: int, p_password: String, dedicated := false) -> Error:
	leave()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(p_port, maxi(max_players, 8) if dedicated else max_players)      # die Grenze prüft _hello, sie lässt sich im Betrieb ändern
	if err != OK:
		return err
	peer.host.compress(ENetConnection.COMPRESS_RANGE_CODER)
	_connect_signals()
	multiplayer.multiplayer_peer = peer
	mode = DEDICATED if dedicated else HOST
	port = p_port
	password = p_password
	start_msec = Time.get_ticks_msec()
	players = {}
	if not dedicated:
		players[1] = _new_player(player_name, COLORS[0])
	# Status-Abfrage für die Serverliste (TCP auf derselben Portnummer)
	_status_srv = TCPServer.new()
	if _status_srv.listen(p_port) != OK:
		_status_srv = null
	players_changed.emit()
	return OK


# ---------------- Status-Abfrage (Serverliste im Menü) ----------------
var _status_srv: TCPServer


func status_info() -> Dictionary:
	var names := []
	for id in players:
		names.append(players[id]["name"])
	var d := {"game": "strandedfoundry", "version": VERSION, "name": server_name if mode == DEDICATED else player_name + "s Spiel",
		"players": names, "max": max_players + (0 if mode == DEDICATED else 1), "password": password != "",
		"build": str(ProjectSettings.get_setting("application/config/version", ""))}
	if world != null:
		d["mode"] = world.mode()
	return d


func _poll_status() -> void:
	if _status_srv == null:
		return
	while _status_srv.is_connection_available():
		var c := _status_srv.take_connection()
		c.put_data((JSON.stringify(status_info()) + "\n").to_utf8_buffer())
		c.disconnect_from_host()


func join(ip: String, p_port: int, p_password: String) -> Error:
	leave()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(ip, p_port)
	if err != OK:
		return err
	peer.host.compress(ENetConnection.COMPRESS_RANGE_CODER)
	_connect_signals()
	multiplayer.multiplayer_peer = peer
	mode = CLIENT
	port = p_port
	password = p_password
	return OK


func leave() -> void:
	if multiplayer.multiplayer_peer != null and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	mode = OFFLINE
	if _status_srv != null:
		_status_srv.stop()
		_status_srv = null
	players = {}
	_pending = {}
	haelt = false
	_wartet = []
	game = null
	world = null
	players_changed.emit()


func attach(p_game, p_world) -> void:
	game = p_game
	world = p_world
	if world != null:
		world.game_ref = game
		if not world.hz.player_hit.is_connected(hit_player):
			world.hz.player_hit.connect(hit_player)


func _fail(reason: String) -> void:
	var was := mode
	leave()
	if was != OFFLINE:
		failed.emit(reason)


func _new_player(n: String, c: Color) -> Dictionary:
	return {"name": n, "color": c, "pos": Vector2.ZERO, "facing": 0.0, "moving": false, "walk": 0.0, "mining": false, "mine": 0.0, "riding": false, "role": ""}


func _public_players() -> Dictionary:
	var d := {}
	for id in players:
		d[id] = {"name": players[id]["name"], "color": players[id]["color"], "role": players[id].get("role", "")}
	return d


# ======================================================================
# Server: Verbindungen
# ======================================================================
func _on_peer_connected(id: int) -> void:
	if is_server():          # Mitspieler erfahren auch voneinander, verbunden sind sie nur mit dem Server
		_geduld(id)          # wartet auf _hello


## Verbindung hält auch lange Ladepausen aus: erst nach 25 bis 60 s ohne Antwort gilt sie als abgerissen
func _geduld(id: int) -> void:
	var mp := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if mp == null:
		return
	var p := mp.get_peer(id)
	if p != null:
		p.set_timeout(64, 25000, 60000)


func _on_peer_disconnected(id: int) -> void:
	if not is_server() or not players.has(id):
		return
	var pl: Dictionary = players[id]
	if stored.has(pl["name"]):
		stored[pl["name"]]["pos"] = pl["pos"]
	players.erase(id)
	rpc("_plist", _public_players())
	players_changed.emit()
	broadcast_chat("", "%s hat das Spiel verlassen" % pl["name"], Color(0.8, 0.8, 0.8))


@rpc("any_peer", "reliable")
func _hello(n: String, pw: String, ver: String) -> void:
	if not is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	if ver != VERSION:
		_kick(id, "Andere Spielversion (Server: %s, du: %s)" % [VERSION, ver])
		return
	if password != "" and pw != password:
		_kick(id, "Falsches Passwort")
		return
	if players.size() >= max_players:
		_kick(id, "Der Server ist voll (%d Spieler)" % max_players)
		return
	if world == null or game == null:
		_kick(id, "Der Server startet noch – bitte gleich nochmal versuchen")
		return
	n = n.strip_edges().left(20)
	if n == "":
		n = "Astronaut"
	if sperre.is_valid() and sperre.call(n):
		_kick(id, "Du bist auf diesem Server gesperrt")
		return
	var used := []
	for pid in players:
		used.append(players[pid]["name"])
	var base := n
	var k := 2
	while n in used:
		n = "%s %d" % [base, k]
		k += 1
	var col: Color = COLORS[0]
	var cols := []
	for pid in players:
		cols.append(players[pid]["color"])
	for c in COLORS:
		if not c in cols:
			col = c
			break
	var pd: Dictionary = stored.get(n, {})
	if pd.is_empty():
		pd = {"inv": Data.start_inventory(world.mode()), "hotbar": [], "pos": game.spawn_pos(players.size())}
		stored[n] = pd
	players[id] = _new_player(n, col)
	players[id]["pos"] = pd["pos"]
	var wd: Dictionary = world.to_dict()
	wd.erase("inventory")
	wd.erase("hotbar")
	wd.erase("suit")
	wd.erase("my_markers")
	var raw := var_to_bytes(wd)
	rpc_id(id, "_welcome", raw.compress(FileAccess.COMPRESSION_ZSTD), raw.size(), pd, _public_players(), n)
	rpc("_plist", _public_players())
	players_changed.emit()
	broadcast_chat("", "%s ist beigetreten" % n, Color(0.6, 1.0, 0.6))


func _kick(id: int, reason: String) -> void:
	rpc_id(id, "_kicked", reason)
	get_tree().create_timer(0.5).timeout.connect(func():
		if is_server() and id in multiplayer.get_peers():
			multiplayer.multiplayer_peer.disconnect_peer(id))


# ======================================================================
# Client: Beitritt
# ======================================================================
func _on_connected() -> void:
	_geduld(1)
	rpc_id(1, "_hello", player_name, password, VERSION)


@rpc("authority", "reliable")
func _kicked(reason: String) -> void:
	_fail(reason)


@rpc("authority", "reliable")
func _welcome(data: PackedByteArray, raw_size: int, pd: Dictionary, plist: Dictionary, my_name: String) -> void:
	welcome_world = bytes_to_var(data.decompress(raw_size, FileAccess.COMPRESSION_ZSTD))
	welcome_player = pd
	player_name = my_name
	haelt = true                     # bis die Welt steht, warten alle Änderungen
	_wartet = []
	_set_plist(plist)
	joined.emit()


@rpc("authority", "reliable")
func _plist(plist: Dictionary) -> void:
	_set_plist(plist)


func _set_plist(plist: Dictionary) -> void:
	var old := players
	players = {}
	for id in plist:
		var p := _new_player(plist[id]["name"], plist[id]["color"])
		p["role"] = plist[id].get("role", "")
		if old.has(id):
			for k in ["pos", "facing", "moving", "walk", "mining", "mine", "riding"]:
				p[k] = old[id][k]
		players[int(id)] = p
	players_changed.emit()


# ======================================================================
# Aktionen
# ======================================================================
## Aktion auslösen (vom eigenen Spieler). Gibt bei sofortiger Ausführung das Ergebnis zurück.
func request(a: String, p: Array) -> Dictionary:
	if game != null and "planer" in game:
		game.planer.vorher(a, p)
	_apply_inv(Actions.prepay(a, p))
	if not is_client():
		var r: Dictionary = Actions.exec(world, game, a, p)
		_apply_inv(r.get("inv", {}))
		if game != null and game.has_method("on_action_result"):
			game.on_action_result(a, p, r)
		if is_server():
			rpc("_apply", a, p)
		return r
	_req_id += 1
	_pending[_req_id] = [a, p]
	rpc_id(1, "_req", _req_id, a, p)
	return {"pending": true}


## Ereignis vom Server bzw. Einzelspiel (Wetter, Zerstörung …): ausführen und an alle Clients spiegeln
func server_event(a: String, p: Array) -> void:
	if is_client() or world == null:
		return
	Actions.exec(world, game, a, p)
	if is_server():
		rpc("_apply", a, p)


@rpc("any_peer", "reliable")
func _req(rid: int, a: String, p: Array) -> void:
	if not is_server() or world == null:
		return
	var id := multiplayer.get_remote_sender_id()
	if not players.has(id):
		return
	var r: Dictionary = Actions.exec(world, game, a, p)
	rpc_id(id, "_result", rid, r)
	for pid in players:
		if pid != id and pid != 1:
			rpc_id(pid, "_apply", a, p)


@rpc("authority", "reliable")
func _result(rid: int, r: Dictionary) -> void:
	if not _pending.has(rid) or world == null:
		return
	var e: Array = _pending[rid]
	_pending.erase(rid)
	# Welt wie der Server verändern, Inventar aber nur nach Server-Ergebnis
	var inv_before: Dictionary = world.inventory.duplicate()
	world.bestaetigt = true
	Actions.exec(world, game, e[0], e[1])
	world.bestaetigt = false
	world.inventory = inv_before
	_apply_inv(r.get("inv", {}))
	if game != null and game.has_method("on_action_result"):
		game.on_action_result(e[0], e[1], r)


## Während die Welt noch lädt, kommen schon Änderungen vom Server an: der Reihe nach merken
var haelt := false
var _wartet: Array = []


## Welt ist geladen: Aufgelaufenes nachholen
func weiter() -> void:
	haelt = false
	var l := _wartet
	_wartet = []
	for e in l:
		callv(e[0], e[1])


@rpc("authority", "reliable")
func _apply(a: String, p: Array) -> void:
	if haelt:
		_wartet.append(["_apply", [a, p]])
		return
	if world == null:
		return
	var inv_before: Dictionary = world.inventory.duplicate()
	world.bestaetigt = true
	Actions.exec(world, game, a, p)
	world.bestaetigt = false
	world.inventory = inv_before


## Server legt einem Spieler etwas ins Inventar (Server-Manager)
func schenken(peer: int, d: Dictionary) -> void:
	if is_server() and players.has(peer):
		rpc_id(peer, "_geschenk", d)


@rpc("authority", "reliable")
func _geschenk(d: Dictionary) -> void:
	if haelt:
		_wartet.append(["_geschenk", [d]])
		return
	_apply_inv(d)
	if world != null:
		for k in d:
			world.message.emit("Vom Server: %d × %s" % [int(d[k]), Data.item_name(str(k))])


func _apply_inv(d: Dictionary) -> void:
	if world == null or mode == DEDICATED:
		return
	for k in d:
		if int(d[k]) != 0:
			world.inv_add(str(k), int(d[k]))


# ======================================================================
# Chat
# ======================================================================
func send_chat(text: String) -> void:
	text = text.strip_edges().left(200)
	if text == "":
		return
	if is_server():
		broadcast_chat(player_name, text, players.get(1, {}).get("color", Color.WHITE))
	elif is_client():
		rpc_id(1, "_chat_req", text)


@rpc("any_peer", "reliable")
func _chat_req(text: String) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not is_server() or not players.has(id):
		return
	broadcast_chat(players[id]["name"], text.strip_edges().left(200), players[id]["color"])


func broadcast_chat(from: String, text: String, col: Color) -> void:
	if mode == DEDICATED:
		print("[Chat] %s%s" % [(from + ": ") if from != "" else "", text])
	chat_msg.emit(from, text, col)
	rpc("_chat", from, text, col)


@rpc("authority", "reliable")
func _chat(from: String, text: String, col: Color) -> void:
	chat_msg.emit(from, text, col)


# ======================================================================
# Laufender Abgleich
# ======================================================================
func _physics_process(delta: float) -> void:
	_poll_status()
	if not is_multi() or world == null or haelt:
		return
	if is_client():
		_client_tick(delta)
	else:
		_server_tick(delta)


func _client_tick(delta: float) -> void:
	_state_t -= delta
	if _state_t <= 0.0 and game != null:
		_state_t = STATE_INTERVAL
		rpc_id(1, "_pstate", game.player_pos, game.facing, game.moving, game.walk_anim, game.is_mining, game.mining_anim, game.fahr_art(), game.weapon, game.fly(), game.jet_code())
	_pdata_t -= delta
	if _pdata_t <= 0.0:
		_pdata_t = 5.0
		rpc_id(1, "_pdata", world.inventory, world.hotbar, world.suit, world.my_markers)
	# andere Spieler decken die Karte ebenfalls auf
	for id in players:
		if id != my_id():
			world.update_exploration(players[id]["pos"] / world.T, delta)


func _server_tick(delta: float) -> void:
	if mode == HOST and game != null and players.has(1):
		var me: Dictionary = players[1]
		me["pos"] = game.player_pos
		me["facing"] = game.facing
		me["moving"] = game.moving
		me["walk"] = game.walk_anim
		me["mining"] = game.is_mining
		me["mine"] = game.mining_anim
		me["riding"] = game.fahr_art()
		me["weapon"] = game.weapon
		me["fly"] = game.fly()
		me["jet"] = game.jet_code()
	for id in players:
		if id != 1 or mode == DEDICATED:
			world.update_exploration(players[id]["pos"] / world.T, delta)
	if players.size() <= (1 if mode == HOST else 0):
		return
	_state_t -= delta
	if _state_t <= 0.0:
		_state_t = STATE_INTERVAL
		var d := {}
		for id in players:
			var p: Dictionary = players[id]
			d[id] = [p["pos"], p["facing"], p["moving"], p["walk"], p["mining"], p["mine"], p.get("riding", false), p.get("weapon", ""), p.get("fly", Vector2.ZERO), p.get("jet", 0)]
		rpc("_pstates", d)
		rpc("_cstates", world.hz.pack_creatures())
		_tier_i += 1
		for id in players:
			if id != 1 and (_tier_i + id) % 2 == 0:
				rpc_id(id, "_tstates", world.tiere.packen(players[id]["pos"] / world.T))
	_snap_t -= delta
	if _snap_t <= 0.0:
		_snap_t = SNAP_INTERVAL
		_send_snapshots()


@rpc("any_peer", "unreliable_ordered")
func _pstate(pos: Vector2, facing: float, moving: bool, walk: float, mining: bool, mine: float, riding = 0, weapon := "", fly := Vector2.ZERO, jet := 0) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not players.has(id):
		return
	var p: Dictionary = players[id]
	p["pos"] = pos
	p["facing"] = facing
	p["moving"] = moving
	p["walk"] = walk
	p["mining"] = mining
	p["mine"] = mine
	p["riding"] = riding
	p["fly"] = fly
	p["jet"] = jet
	p["weapon"] = weapon


@rpc("any_peer", "reliable")
func _pdata(inv: Dictionary, hotbar: Array, suit: Array = [], marks: Array = []) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not is_server() or not players.has(id):
		return
	var n: String = players[id]["name"]
	stored[n] = {"inv": inv, "hotbar": hotbar, "suit": suit, "marks": Markers.clean_all(marks), "pos": players[id]["pos"]}


# ---------------- Ping & Rollen ----------------
signal pinged(from: String, pos: Vector2, col: Color)


func send_ping(pos: Vector2) -> void:
	if not is_multi():
		pinged.emit("", pos, Color(1, 0.8, 0.3))
		return
	if is_server():
		_ping(player_name, pos, players[1]["color"] if players.has(1) else Color.WHITE)
		rpc("_ping", player_name, pos, players[1]["color"] if players.has(1) else Color.WHITE)
	else:
		rpc_id(1, "_ping_req", pos)


@rpc("any_peer", "reliable")
func _ping_req(pos: Vector2) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not is_server() or not players.has(id):
		return
	var p: Dictionary = players[id]
	if mode == HOST:
		_ping(p["name"], pos, p["color"])
	rpc("_ping", p["name"], pos, p["color"])


@rpc("authority", "reliable")
func _ping(from: String, pos: Vector2, col: Color) -> void:
	pinged.emit(from, pos, col)


func set_role(r: String) -> void:
	if is_server():
		if players.has(1):
			players[1]["role"] = r
		rpc("_plist", _public_players())
		players_changed.emit()
	elif is_client():
		rpc_id(1, "_role_req", r)


@rpc("any_peer", "reliable")
func _role_req(r: String) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not is_server() or not players.has(id) or not Data.ROLES.has(r):
		return
	players[id]["role"] = r
	rpc("_plist", _public_players())
	players_changed.emit()
	broadcast_chat("", "%s ist jetzt %s" % [players[id]["name"], Data.ROLES[r].split(" (")[0]], Color(0.7, 0.85, 1.0))


@rpc("authority", "unreliable_ordered")
func _pstates(d: Dictionary) -> void:
	for id in d:
		var iid := int(id)
		if iid == my_id() or not players.has(iid):
			continue
		var p: Dictionary = players[iid]
		var v: Array = d[id]
		p["pos"] = v[0]
		p["facing"] = v[1]
		p["moving"] = v[2]
		p["walk"] = v[3]
		p["mining"] = v[4]
		p["mine"] = v[5]
		p["riding"] = v[6] if v.size() > 6 else false
		p["weapon"] = v[7] if v.size() > 7 else ""
		p["fly"] = v[8] if v.size() > 8 else Vector2.ZERO
		p["jet"] = v[9] if v.size() > 9 else 0


@rpc("authority", "unreliable_ordered")
func _cstates(a: Array) -> void:
	if world != null and not haelt:
		world.hz.unpack_creatures(a)


var _tier_i := 0


@rpc("authority", "unreliable_ordered")
func _tstates(a: Array) -> void:
	if world != null and not haelt:
		world.tiere.entpacken(a)


## Schlüssel eines Spielers für seinen Partner: Einzelspieler und Host "", Mitspieler ihr Name
func wer(peer := 0) -> String:
	if peer == 0:
		peer = my_id()
	return "" if peer == 1 or not players.has(peer) else str(players[peer]["name"])


## Sporenling heilt einen Spieler (Server)
func heile(peer: int, n: float) -> void:
	if not is_multi() or peer == my_id():
		if game != null and game.has_method("heal"):
			game.heal(n)
	elif is_server() and players.has(peer):
		rpc_id(peer, "_heal", n)


@rpc("authority", "unreliable")
func _heal(n: float) -> void:
	if game != null and game.has_method("heal"):
		game.heal(n)


@rpc("authority", "reliable")
func _hurt(dmg: float) -> void:
	if game != null and game.has_method("hurt"):
		game.hurt(dmg)


## Treffer an einem Spieler weiterleiten (Server)
func hit_player(peer: int, dmg: float) -> void:
	if not is_multi() or peer == my_id():
		if game != null and game.has_method("hurt"):
			game.hurt(dmg)
	elif is_server() and players.has(peer):
		rpc_id(peer, "_hurt", dmg)


## Speicherstand des Servers um die Spielerdaten ergänzen
func save_players() -> Dictionary:
	for id in players:
		if id == 1 and mode == HOST:
			continue
		var n: String = players[id]["name"]
		if stored.has(n):
			stored[n]["pos"] = players[id]["pos"]
	var out := {}
	for n in stored:
		var s: Dictionary = stored[n]
		out[n] = {"inv": s["inv"], "hotbar": s.get("hotbar", []), "suit": s.get("suit", []), "marks": s.get("marks", []), "x": s["pos"].x, "y": s["pos"].y}
	return out


func load_players(d: Dictionary) -> void:
	stored = {}
	for n in d:
		var s: Dictionary = d[n]
		var inv := {}
		for k in s.get("inv", {}):
			inv[str(k)] = int(s["inv"][k])
		stored[str(n)] = {"inv": inv, "hotbar": s.get("hotbar", []), "suit": s.get("suit", []), "marks": Markers.clean_all(s.get("marks", [])), "pos": Vector2(float(s.get("x", 0)), float(s.get("y", 0)))}


# ======================================================================
# Schnappschüsse (Server -> Client)
# ======================================================================
func _send_snapshots() -> void:
	var by_chunk := {}
	for b in world.buildings:
		var c: Vector2i = world.chunk_of(b.pos)
		if not by_chunk.has(c):
			by_chunk[c] = []
		by_chunk[c].append(b)
	var glob := {"time": world.time, "mode": world.mode(), "researched": world.researched.keys(), "units": world.research_units,
		"current": world.current_research, "queue": world.research_queue, "goals": world.goals_done, "station": world.station, "alt": world.alt_frei.keys(), "produced": world.produced,
		"weather": [world.hz.weather, world.hz.weather_t], "evo": world.hz.evolution,
		"pol": world.hz.pack_smog(),
		"bots": world.sv.pack(), "bots_auto": world.sv.auto, "fern": world.fern.packen()}
	if world.heimat != null:
		glob["heimat"] = world.heimat.packen()
	if game != null and game.ship != null:
		glob["ship"] = game.ship.save_state()
	for id in players:
		if id == 1:
			continue
		var pc: Vector2i = world.chunk_of(Vector2i((players[id]["pos"] / world.T).floor()))
		var chunks := []
		for dy in range(-SNAP_RADIUS, SNAP_RADIUS + 1):
			for dx in range(-SNAP_RADIUS, SNAP_RADIUS + 1):
				var c := pc + Vector2i(dx, dy)
				var sl: int = world.slots.get(c, 0)
				if sl == 0:
					continue
				var bl := []
				for b in by_chunk.get(c, []):
					bl.append([b.type, b.pos.x, b.pos.y, b.dir, b.save_state(), b.hp])
				chunks.append([c.x, c.y, bl, world.res_amount.slice(sl * 256, sl * 256 + 256), world.deco.slice(sl * 256, sl * 256 + 256)])
		var raw := var_to_bytes({"g": glob, "c": chunks})
		rpc_id(id, "_snap", raw.compress(FileAccess.COMPRESSION_ZSTD), raw.size())


@rpc("authority", "reliable")
func _snap(data: PackedByteArray, raw_size: int) -> void:
	if haelt:
		_wartet.append(["_snap", [data, raw_size]])
		return
	if world == null:
		return
	var d: Dictionary = bytes_to_var(data.decompress(raw_size, FileAccess.COMPRESSION_ZSTD))
	_apply_global(d["g"])
	var by_chunk := {}
	for b in world.buildings:
		var c: Vector2i = world.chunk_of(b.pos)
		if not by_chunk.has(c):
			by_chunk[c] = []
		by_chunk[c].append(b)
	world.ensure_chunks(d["c"].map(func(e): return Vector2i(e[0], e[1])))
	for e in d["c"]:
		_apply_chunk(Vector2i(e[0], e[1]), e[2], e[3], e[4], by_chunk.get(Vector2i(e[0], e[1]), []))


func _apply_global(g: Dictionary) -> void:
	world.time = g["time"]
	for id in g["researched"]:
		if not world.researched.has(id):
			world._complete(id)
	world.research_units = g["units"]
	world.current_research = g["current"]
	world.research_queue = g.get("queue", [])
	world.goals_done = g["goals"]
	for k in g.get("alt", []):
		world.alt_frei[k] = true
	if int(g.get("station", 0)) != world.station:
		world.station = int(g["station"])
		world._recalc_bonuses()
	world.produced = g["produced"]
	if g.has("ship") and game != null and game.ship != null:
		game.ship.load_state(g["ship"])
	if g.has("mode"):
		world.opts["mode"] = str(g["mode"])
	if g.has("bots"):
		world.sv.unpack(g["bots"])
		world.sv.auto = bool(g.get("bots_auto", false))
	if g.has("fern"):
		world.fern.entpacken(g["fern"])
	if g.has("heimat") and world.heimat != null:
		world.heimat.entpacken(g["heimat"])
	if g.has("weather"):
		if world.hz.weather != g["weather"][0]:
			world.hz.set_weather(g["weather"][0], g["weather"][1])
		world.hz.weather_t = g["weather"][1]
		world.hz.evolution = g["evo"]
		world.hz.unpack_smog(g["pol"][0], g["pol"][1])


func _apply_chunk(c: Vector2i, bl: Array, am: PackedInt32Array, de: PackedByteArray, existing: Array) -> void:
	if not world.slots.has(c):
		world._gen_chunk(c)
	var at: int = int(world.slots.get(c, 0)) << 8
	if at == 0:
		return
	if world.res_amount.slice(at, at + 256) != am or world.deco.slice(at, at + 256) != de:
		for k in 256:
			var i := at + k
			var t := Vector2i(c.x * world.CHUNK + (k & 15), c.y * world.CHUNK + (k >> 4))
			if world.deco[i] != de[k] and de[k] == world.NO_DECO:
				world.remove_deco(t)
			var old: int = world.res_amount[i]
			if am[k] < old:
				world.deplete(t, old - am[k])
			elif am[k] > old:
				world.res_amount[i] = am[k]
				world.touch(t)
	var have := {}
	for b in existing:
		have[b.pos] = b
	var seen := {}
	for e in bl:
		var type: String = e[0]
		var pos := Vector2i(e[1], e[2])
		var dir: int = e[3]
		var b = have.get(pos)
		if b != null and b.type == type and b.dir == dir:
			b.load_state(e[4])
			if e.size() > 5:
				b.hp = e[5]
			seen[pos] = true
			continue
		if b != null and b.type == type and Data.is_belt(type):
			b.dir = dir
			world.belts_dirty = true
			b.load_state(e[4])
			seen[pos] = true
			continue
		# anderes oder fehlendes Gebäude: Platz frei machen und neu setzen
		var sz: Array = e[4].get("sz", [])      # Gebäude mit früheren Maßen
		var gr := Vector2i(int(sz[0]), int(sz[1])) if sz.size() == 2 else Data.building_size(type, dir)
		for i in gr.x * gr.y:
			var t := pos + Vector2i(i % gr.x, i / gr.x)
			var o = world.building_at(t)
			if o != null and o.type != "ship":
				world.remove(o)
		var nb = world.place(type, pos, dir, gr)
		if nb != null:
			nb.load_state(e[4])
		seen[pos] = true
	for pos in have:
		if not seen.has(pos) and have[pos].type != "ship" and is_instance_valid(have[pos]) and world.building_at(pos) == have[pos]:
			world.remove(have[pos])

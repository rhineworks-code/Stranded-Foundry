extends Node2D
## Hauptszene: Spielfigur, Kamera, Eingabe, Bauen, Abbauen, Handwerk, Speichern.

const WorldScript := preload("res://scripts/world.gd")
const UIScript := preload("res://scripts/ui.gd")
const View3D := preload("res://scripts/view3d/view3d.gd")
const T := 32
const MINE_TIME := 0.6
const DECON_TIME := 0.35
const BUSCH_TIME := 0.42
const TREE_TIME := 1.0
const ROCK_TIME := 2.0
const BUILD_REACH := 10.0       # Kacheln
const MINE_REACH := 3.2         # Kacheln
const WALK_SPEED := 190.0       # Pixel pro Sekunde
const MINE_RATE := 4.4          # Takt der Spitzhacke (ein Schlag dauert rund 0,9 s)
const MINE_START := TAU / 1.6 * 0.14   # Anfangslage der Schlagbewegung (0,75 = Aufprall)
const Pilot := preload("res://scripts/view3d/pilot.gd")
const Tiere := preload("res://scripts/tiere/tiere.gd")
const PLAYER_HALF := 7.0

var world
var ui
var view

# Spielfigur
var player_pos := Vector2.ZERO
var player_prev := Vector2.ZERO    # Position im vorigen Physik-Schritt (für weiche Darstellung)
var walk_prev := 0.0
var facing := 0.0
var walk_anim := 0.0
var moving := false
var mining_anim := 0.0
var mine_pause := 9.0           # Sekunden seit dem letzten Schlagen
var is_mining := false

var selected := ""
var rot := 0
var _stil_zug := false        # Umschalt + linke Taste gehalten: Einstellungen auf alles unter der Maus
var lmb := false
var rmb := false
var last_place := Vector2i(-9999, -9999)
var last_belt_pos := Vector2i(-9999, -9999)
var mine_tile := Vector2i(-9999, -9999)
var mine_item := ""       # zuletzt abgebauter Rohstoff
var mine_count := 0       # davon in dieser Abbau-Serie gesammelt
var mine_idle := 0.0
var mine_progress := 0.0
var _fertig := []              # gerade abgebaut: [Kachel, Gebäude oder null, Art der Pflanze]; hält den Balken an
var _erz_dauer := 0.6          # bis zum nächsten Aufprall der Spitzhacke
var craft_queue: Array = []
var paused := false
var hover_tile := Vector2i.ZERO
var zoom_target := 1.7
var zoom := 1.7
var view_center := Vector2.ZERO
const MAX_TILT := 62.0
const MIN_TILT := 0.0
var mmb := false
var space_target := Vector2i(-9999, -9999)
var play_time := 0.0
var outro := false
var outro_t := 0.0
var ship = null
var ship_warned := false
var console = null              # Spielkonsole (^)
var cheat_god := false
var cheat_speed := 1.0


var bereit := false            # Welt und Ansicht stehen; vorher läuft hinter dem Ladebildschirm nichts


func _ready() -> void:
	Data.heimat_setzen(Settings.heimat_kommt())
	bau.main = self
	planer.main = self
	kabel.main = self
	randomize()
	var host_err := ""
	if Net.want_host:
		Net.want_host = false
		if Net.host(Net.port, Net.password) != OK:
			host_err = "Server konnte nicht gestartet werden (Port %d belegt?)" % Net.port
	world = WorldScript.new()
	add_child(world)
	world.game_ref = self
	await Lade.schritt("Modelle und Pflanzen", 0.38)
	view = View3D.new()
	add_child(view)
	await view.setup(self)
	await Lade.schritt("Bordcomputer", 0.45)
	ui = UIScript.new()
	ui.main = self
	_ui_ruht(true)
	add_child(ui)
	foto = preload("res://scripts/foto.gd").new()
	foto.main = self
	add_child(foto)
	erfolge = preload("res://scripts/erfolge.gd").new()
	erfolge.main = self
	console = preload("res://scripts/console.gd").new()
	console.main = self
	add_child(console)
	ui.console = console
	leistung_zeigen()
	world.goal_reached.connect(func(t): ui.toast("Ziel erreicht: " + t.replace("AURORA", Data.schiff), Color(0.55, 1.0, 0.55)))
	world.message.connect(func(t): ui.toast(t, Color(1, 0.9, 0.6)))
	Net.failed.connect(_on_net_failed)
	Net.chat_msg.connect(func(from, text, col): ui.add_chat(from, text, col))
	Net.pinged.connect(_on_ping)
	if Net.is_client():
		Net.attach(self, world)
		if await _start_from_net():
			await _aufbauen()
			Net.weiter()
			await _los()
		return
	if Settings.launch_mode == "load" and Settings.has_save():
		await load_game(Settings.load_id)
		if world.map_img == null:
			await new_game()             # Stand fehlt oder ist beschädigt: lieber eine neue Welt als gar keine
	else:
		await new_game()
		if not landet_noch():
			ui.show_story_start()
	await _aufbauen()
	if host_err != "":
		ui.toast(host_err, Color(1, 0.5, 0.4))
	elif Net.mode == Net.HOST:
		ui.add_chat("", "Server läuft auf Port %d – Mitspieler treten mit deiner IP bei" % Net.port, Color(0.6, 1.0, 0.6))
	Net.attach(self, world)
	await _los()


## Umgebung in Etappen aufbauen, solange der Ladebildschirm steht
func _aufbauen() -> void:
	if Lade.aktiv:
		await view.sanft_aufbauen()


## Spiel freigeben
func _los() -> void:
	await Lade.fertig()
	player_prev = player_pos
	_ui_ruht(false)
	bereit = true
	WorkerThreadPool.add_task(Spur.start)      # die Treiberabfrage dauert unter Windows manchmal lange
	Eingabe.spiel = preload("res://scripts/eingabe/pad_spiel.gd").new(self)


## Solange keine Welt da ist, bleibt die Oberfläche unsichtbar und rechnet nichts
func _ui_ruht(ja: bool) -> void:
	ui.visible = not ja
	ui.process_mode = Node.PROCESS_MODE_DISABLED if ja else Node.PROCESS_MODE_INHERIT


## Mehrspieler-Client: Welt vom Server übernehmen
func _start_from_net() -> bool:
	world.clear_buildings()
	await Lade.schritt("Welt vom Server", 0.46)
	if not await world.from_dict(Net.welcome_world):
		_on_net_failed("Welt vom Server konnte nicht geladen werden")
		return false
	Net.welcome_world = {}
	var pd: Dictionary = Net.welcome_player
	world.inventory = {}
	for k in pd.get("inv", {}):
		world.inventory[str(k)] = int(pd["inv"][k])
	var hb: Array = pd.get("hotbar", [])
	if hb.size() == Data.HOTBAR_MAX:
		world.hotbar = hb.duplicate()
	var su: Array = pd.get("suit", [])
	if su.size() == Data.SUIT_SLOTS:
		world.suit = su.duplicate()
	world.my_markers = Markers.clean_all(pd.get("marks", []))
	craft_queue = []
	selected = ""
	if bau.an():
		bau.aus()
	_ensure_ship()
	player_pos = pd.get("pos", ship.center_px() + Vector2(0, Data.schiff_vor() * T))
	player_prev = player_pos
	world.chart_around(player_pos / T, world.CHART_R + 0.4, true)
	facing = -PI * 0.5
	view_center = player_pos
	zoom_target = 1.7
	zoom = zoom_target
	view.yaw = 0.0
	view.yaw_target = 0.0
	view.on_new_world()
	ui.on_new_world()
	ui.add_chat("", "Verbunden als %s" % Net.player_name, Color(0.6, 1.0, 0.6))
	return true


func _on_net_failed(reason: String) -> void:
	Settings.net_error = reason
	Settings.to_menu()


## Spawnpunkt für neue Mitspieler (Host)
func spawn_pos(i: int) -> Vector2:
	var base: Vector2 = ship.center_px() + Vector2(0, Data.schiff_vor() * T)
	return base + Vector2((i % 4) * 1.2 - 1.8, (i / 4) * 1.2) * T


## Rückmeldung nach einer Aktion (sofort oder vom Server)
func on_action_result(a: String, p: Array, r: Dictionary) -> void:
	if r.has("err"):
		ui.toast(str(r["err"]), Color(1, 0.6, 0.4))
		Sfx.play("error", 0.7, 0.0, 0.25)
	match a:
		"pickup":
			var inv: Dictionary = r.get("inv", {})
			for k in inv:
				_pick_sum[k] = _pick_sum.get(k, 0) + int(inv[k])
				Sfx.play("pickup", 0.7, 0.12, 0.05)
		"insert":
			if p.size() > 4 and int(p[4]) == -1:
				# Strg + Klick: eine laufende Summe statt vieler Meldungen
				if int(r.get("n", 0)) > 0:
					_tank_zahl += 1
					_tank_summe[p[2]] = int(_tank_summe.get(p[2], 0)) + int(r["n"])
					var l := _tank_summe.keys().map(func(k): return "%d × %s" % [_tank_summe[k], Data.item_name(k)])
					ui.toast("%s nachgefüllt%s" % [", ".join(l), "" if _tank_zahl < 2 else " in %d Gebäude" % _tank_zahl])
					Sfx.play("pickup", 0.7, 0.1, 0.05)
			elif int(r.get("n", 0)) > 0:
				ui.toast("%d × %s eingelegt" % [r["n"], Data.item_name(p[2])])
			ui.bw_dirty()
		"tier_futter":
			if int(r.get("zu", 0)) >= int(Tiere.VOLL):
				var ta: Variant = world.tiere.nach_id(int(r["id"]))
				if ta != null and Tiere.ARTEN[r["art"]].get("partner", false):
					ui.tier_win.taufen(ta)
				elif ta != null:
					ui.toast("%s vertraut dir jetzt" % Tiere.ARTEN[r["art"]]["name"] + (" und bedankt sich mit einem Geschenk" if r.has("inv") else ""), Color(0.65, 1.0, 0.7))
		"take":
			var n := 0
			for k in r.get("inv", {}):
				n += int(r["inv"][k])
			if n > 0:
				ui.toast("%d Gegenstände entnommen" % n)
			ui.bw_dirty()
		"recipe":
			ui.bw_dirty()
		"loot":
			if r.has("log"):
				ui.show_wreck_log(int(r["log_n"]), r.get("inv", {}), Data.TECHS[r["tech"]]["name"] if r.has("tech") else "")


func _on_ping(from: String, pos: Vector2, col: Color) -> void:
	view.hv.ping(pos, col)
	Sfx.play("ui_open", 0.9)
	if from != "":
		ui.add_chat("", "%s pingt bei %d, %d" % [from, floori(pos.x / T), floori(pos.y / T)], col)


func on_tasks_changed() -> void:
	ui._refresh_tasks(true)


# ---------------- Kartenmarkierungen ----------------
const Markers := preload("res://scripts/markers.gd")
const Diagnose := preload("res://scripts/diagnose.gd")
var diag := Diagnose.new()     # was den Maschinen fehlt
var spot := {}                 # aus der Störungsliste gezeigte Maschine: {"b", "name", "t"}


## Wegweiser und Rahmen zu einer Maschine zeigen
## Stand die Figur in einem älteren Spielstand dort, wo jetzt das größere Wrack liegt? Dann davor stellen
func _aus_dem_wrack() -> void:
	var c: Vector2 = ship.center_px() / T
	var p := player_pos / T
	if not Data.schiff_feld(c).has_point(Vector2i(p.floor())):
		return
	for r in range(0, 24):
		for s in ([0] if r == 0 else [-r, r]):
			var q := c + Vector2(s, Data.schiff_vor())
			if not world.grid.has(Vector2i(q.floor())) and not world.is_water(Vector2i(q.floor())):
				player_pos = q * T
				return


## Umkreis einer Wartungsstation; Maschinen, die Pflege brauchen, sind umrandet
func _wartungskreis(ctr: Vector2, st) -> void:
	var r: float = world.SCRIPTS["service_station"].RADIUS * T
	view.ov_ring(ctr, r, Color(0.45, 0.9, 1.0, 0.55))
	var n := 0
	for b in world.buildings:
		if n < 80 and b.nutzt and b.wear >= world.SCRIPTS["service_station"].AB and b.center_px().distance_to(ctr) <= r:
			view.ov_geb(b, 3, Color(0.95, 0.62, 0.35, 0.9) if b.matt() else Color(0.55, 0.85, 0.95, 0.7))
			n += 1
	if st == null:
		for s in world.wartungen:
			view.ov_ring(s.center_px(), r, Color(0.45, 0.9, 1.0, 0.25))


func show_spot(b, text: String) -> void:
	spot = {"b": b, "name": Data.item_name(b.type), "text": text, "t": 30.0}
	ui.toast("%s: %s" % [spot["name"], text], Color(1.0, 0.85, 0.4))


func _update_diag(delta: float) -> void:
	if not paused:
		diag.main = self
		diag.update(delta, Time.get_ticks_msec() / 1000.0)
	if spot.is_empty():
		return
	spot["t"] = float(spot["t"]) - delta
	if spot["t"] <= 0.0 or not world.buildings.has(spot["b"]):
		spot = {}
var track := []                # verfolgter Marker: [gemeinsam?, Nummer]


## Alle sichtbaren Marker: [[Marker, gemeinsam?], ...]
func all_markers() -> Array:
	var out := []
	for m in world.my_markers:
		out.append([m, false])
	for m in world.markers:
		out.append([m, true])
	var ge = world.heimat.ereig.gesucht() if world.heimat != null else null
	if ge != null:
		var we = world.heimat.wer(int(world.heimat.ereig.akt["wer"]))
		out.append([{"id": -7, "x": floori(ge.x), "y": floori(ge.y), "name": "Letztes Signal: %s" % (we["name"] if we != null else "?"), "note": "", "icon": 4, "col": 3, "by": ""}, true])
	return out


func marker_add(m: Dictionary, shared: bool) -> void:
	m = Markers.clean(m)
	if shared:
		m["by"] = Net.player_name if Net.is_multi() else ""
		Net.request("marker_add", [m])
	else:
		m["id"] = Markers.next_id(world.my_markers)
		world.my_markers.append(m)
	Sfx.play("place", 0.6)


## Marker ändern; was = [gemeinsam?, Nummer] vorher, shared = künftig für alle
func marker_set(was: Array, m: Dictionary, shared: bool) -> void:
	m = Markers.clean(m)
	if was[0] != shared:
		marker_del(was, true)
		marker_add(m, shared)
		return
	m["id"] = was[1]
	if shared:
		Net.request("marker_set", [was[1], m])
	else:
		for i in world.my_markers.size():
			if int(world.my_markers[i]["id"]) == int(was[1]):
				world.my_markers[i] = m
	Sfx.play("ui_click", 0.6)


func marker_del(which: Array, silent := false) -> void:
	if which[0]:
		Net.request("marker_del", [which[1]])
	else:
		world.my_markers = world.my_markers.filter(func(m): return int(m["id"]) != int(which[1]))
	if track == which:
		track = []
	if not silent:
		Sfx.play("remove", 0.6)


## Taste K: Schnellmarker unter der Maus setzen bzw. wieder entfernen
func _toggle_marker(t: Vector2i) -> void:
	for e in all_markers():
		if Vector2i(e[0]["x"], e[0]["y"]).distance_to(t) < 2.5:
			marker_del([e[1], int(e[0]["id"])])
			return
	var shared := Net.is_multi()
	var n: int = (world.markers if shared else world.my_markers).size() + 1
	marker_add({"x": t.x, "y": t.y, "name": "Marker %d" % n}, shared)
	ui.toast("Marker gesetzt – beschriften auf der Karte [M]")


# ---------------- Lebenspunkte & Waffe ----------------
const MAX_HP := 100.0
const SHOT_RANGE := 9.0
var player_hp := MAX_HP
var _hurt_t := 99.0
var _shot_cd := 0.0
var weapon := ""          # gezogene Handwaffe ("" = keine, "pistol", "machine_gun")
var weapon_kick := 0.0    # Rückstoß 0..1 für die Animation
var _wpn_cd := 0.0
var _ammo_hint_t := 0.0


func hurt(dmg: float) -> void:
	if not tube.is_empty():
		return
	if outro or cheat_god:
		return
	_hurt_t = 0.0
	if has_module("titanium_armor"):
		dmg *= 0.6
	if shield_hp > 0.0:
		var ab := minf(shield_hp, dmg)
		shield_hp -= ab
		dmg -= ab
	player_hp -= dmg
	view.fx_hurt()
	Sfx.play("hurt", 0.8, 0.1)
	if player_hp <= 0.0:
		player_hp = MAX_HP
		luft = false
		auf = false
		jet_an = false
		player_pos = ship.center_px() + Vector2(0, Data.schiff_vor() * T)
		player_prev = player_pos
		view_center = player_pos
		ui.toast("Du wurdest überwältigt und bist zur AURORA zurückgekrochen …".replace("AURORA", Data.schiff), Color(1, 0.45, 0.4))


func heal(n: float) -> void:
	player_hp = minf(MAX_HP, player_hp + n)


## Meldung vom eigenen Partner: art 0 = schlecht, 1 = gut, 2 = Warnung mit Ort
func tier_ruf(text: String, art: int, ort: Vector2) -> void:
	ui.toast(text, [Color(1.0, 0.6, 0.45), Color(0.65, 1.0, 0.7), Color(1.0, 0.85, 0.4)][art])
	if art == 2:
		view.hv.ping(ort * T, Color(1.0, 0.45, 0.3))
		Sfx.play("tier_frostschwinge", 0.9, 0.05)


# ---------------------------------------------------------------- Tiere
func player_speed() -> float:
	return player_prev.distance_to(player_pos) / T * Engine.physics_ticks_per_second


## Tier, mit dem man gerade etwas machen kann: das nächste vor der Figur
func tier_nah(weit := 7.5) -> Variant:
	var me := player_pos / T
	var best: Variant = null
	var bd := weit
	for a in world.tiere.liste:
		var d: Dictionary = Tiere.ARTEN[a["art"]]
		if d.get("segelt", false) or d.get("schwarm", false) or (a.has("p") and a["wer"] != Net.wer()) or a["hoch"] > 1.4:
			continue
		var n: float = me.distance_to(a["pos"])
		if a.has("p") and not (a["tun"] == "aus" or a["hp"] < a["max"] * 0.6):
			n += 1.6                       # gesunder Partner lässt anderen den Vortritt
		if n < bd:
			bd = n
			best = a
	return best


func tier_taste() -> void:
	var a: Variant = null if ui.tier_win.fenster.visible else tier_nah(Tiere.NAH + 2.0)
	if a != null and player_pos.distance_to(a["pos"] * T) > (Tiere.reichweite(a["art"]) + 0.1) * T:
		if a.has("p"):
			a = null
		else:
			ui.toast("Noch etwas näher heran – bleib kurz stehen, dann kommt es zu dir. Mit [Strg] erschrickst du es nicht", Color(1.0, 0.85, 0.55))
			return
	if a == null:
		ui.tier_win.umschalten()
		return
	tier_versorgen(a)


## füttern, streicheln oder Freundschaft schließen
func tier_versorgen(a: Variant, aus_fenster := false) -> void:
	if a == null:
		return
	var wer: String = Net.wer()
	var d: Dictionary = Tiere.ARTEN[a["art"]]
	if player_pos.distance_to(a["pos"] * T) > (Tiere.reichweite(a["art"]) + (4.0 if aus_fenster else 0.6)) * T:
		ui.toast("%s ist zu weit weg" % (a["p"]["name"] if a.has("p") else d["name"]), Color(1, 0.7, 0.4))
		return
	if not a.has("p") and float(a["zu"].get(wer, 0.0)) >= Tiere.VOLL and d.get("partner", false):
		ui.tier_win.taufen(a)
		return
	var f := Tiere.futter(a["art"], a["bio"])
	var satt: bool = a.has("p") and a["hp"] >= a["max"] * 0.98 and not aus_fenster
	var item := f if world.inv_count(f) > 0 and not satt and float(a["zu"].get(wer, 0.0)) < Tiere.VOLL else ""
	Net.request("tier_futter", [int(a["id"]), wer, item])
	ui.tier_hud.herzen(a["pos"], 6 if item != "" else 3)
	view.tt.stimme(a, 0.9, "froh")
	if item == "" and not a.has("p"):
		# ohne Futter wächst das Vertrauen nur bis zu einem Punkt: sagen, was fehlt
		var zu := float(a["zu"].get(wer, 0.0))
		if zu < 30.0:
			ui.toast("%s mag %s" % [d["name"], Data.item_name(f)], Color(1.0, 0.85, 0.55))
		elif d.get("partner", false):
			var n := int(ceil((Tiere.VOLL - zu) / Tiere.HAPPEN))
			ui.toast("%s mag dich schon. Für eine Freundschaft fehlt noch Futter: %d × %s" % [d["name"], n, Data.item_name(f)], Color(1.0, 0.85, 0.55))


func _tier_klick() -> bool:
	var p := mouse_world() / T
	for a in world.tiere.liste:
		var d: Dictionary = Tiere.ARTEN[a["art"]]
		if d.get("segelt", false) or d.get("schwarm", false) or a["pos"].distance_to(p) > 0.7 + float(d["r"]):
			continue
		if a.has("p"):
			if a["wer"] == Net.wer():
				ui.tier_win.umschalten()
				return true
		elif player_pos.distance_to(a["pos"] * T) < (Tiere.reichweite(a["art"]) + 0.6) * T:
			tier_versorgen(a)
			return true
	return false


## Partner hat etwas ausgegraben
func tier_fund(item: String, n: int, name_: String) -> void:
	world.inv_add(item, n)
	ui.toast("%s bringt dir %d × %s" % [name_, n, Data.item_name(item)], Color(0.65, 1.0, 0.7))
	Sfx.play("pickup", 0.8, 0.05)


func _combat(delta: float) -> void:
	_hurt_t += delta
	if _hurt_t > 6.0 and player_hp < MAX_HP:
		player_hp = minf(MAX_HP, player_hp + delta * 6.0)
	_wpn_cd -= delta
	_ammo_hint_t -= delta
	weapon_kick = maxf(0.0, weapon_kick - delta * 9.0)
	_weit_hint_t = maxf(0.0, _weit_hint_t - delta)
	for k in akku:
		akku[k] = minf(float(Data.WEAPONS[k]["akku"]), float(akku[k]) + delta * float(Data.WEAPONS[k]["laden"]))
	if weapon != "" and world.inv_count(weapon) <= 0:
		weapon = ""
	if weapon != "":
		# Mit gezogener Waffe zielt der Spieler selbst (Linksklick halten)
		if lmb and selected == "" and not _tank_zug and not riding and not ui.blocks_input():
			_fire_weapon()
		return
	_shot_cd -= delta
	if _shot_cd > 0.0 or world.inv_count("ammo") <= 0:
		return
	var e: Dictionary = world.hz.nearest_enemy(player_pos, SHOT_RANGE * T)
	if e.is_empty():
		return
	_shot_cd = 0.32
	facing = (e["pos"] - player_pos).angle()
	if e["kind"] == "creature":
		Net.request("shoot", ["c", int(e["id"]), 7.0 * damage_mult()])
	else:
		Net.request("shoot", ["n", e["id"].x, e["id"].y, 7.0 * damage_mult()])
	view.fx_shot(player_pos, e["pos"], false)
	Sfx.play_at("shot", player_pos, 0.7, 0.15)


## Greifarm zum Drehen: der unter der Maus, sonst der im offenen Fenster
func dreh_greifarm():
	if not Eingabe.ueber_ui(get_viewport()):
		var b = world.building_at(hover_tile)
		if b != null and Data.is_inserter(b.type):
			return b
	if ui.bwin.visible and ui.open_b != null and Data.is_inserter(ui.open_b.type):
		return ui.open_b
	return null


## Platzierten Greifarm um 90° drehen
func greifarm_drehen(um := 1, b = null) -> bool:
	if b == null:
		b = dreh_greifarm()
	if b == null:
		return false
	Net.request("orient", [b.pos.x, b.pos.y, (b.dir + um) % 4])
	Sfx.play("rotate")
	return true


func on_building_destroyed(b) -> void:
	if ui.open_b == b:
		ui.close_building()
	if b.center_px().distance_to(player_pos) < 40.0 * T:
		ui.toast("%s wurde zerstört!" % Data.item_name(b.type), Color(1, 0.45, 0.35))


func new_game() -> void:
	world.clear_buildings()
	var o: Dictionary = Settings.new_opts
	var mp := str(o.get("map", "endless"))
	world.opts = {"mode": o.get("mode", "normal"), "map": "large" if mp == "endless" else mp, "res": o.get("res", "normal"), "gen": int(o.get("gen", 5)), "aura": 0, "endless": mp == "endless"}
	if o.get("spiel", "") == "heimat":
		world.opts["spiel"] = "heimat"
		world.opts["aura"] = 1               # kein Wrackteil neben dem Schiff
	var sd := int(o.get("seed", 0))
	await Lade.schritt("Gelände, Berge und Rohstoffe", 0.46)
	await world.generate(sd if sd != 0 else randi())
	world.time = 30.0
	world.inventory = Data.start_inventory(world.mode())
	world.produced = {}
	world.goals_done = 0
	world.reset_research()
	craft_queue = []
	selected = ""
	if bau.an():
		bau.aus()
	planer.vergiss()
	play_time = 0.0
	ui.close_building()
	_ensure_ship()
	player_pos = ship.center_px() + Vector2(0, Data.schiff_vor() * T)
	player_prev = player_pos
	world.chart_around(player_pos / T, world.CHART_R + 0.4, true)
	facing = -PI * 0.5
	view_center = player_pos
	zoom_target = 1.7
	zoom = zoom_target
	view.yaw = 0.0
	view.yaw_target = 0.0
	if world.heimat != null and Settings.show_intro:
		ship.landet = 0.0
	view.on_new_world()
	ui.on_new_world()


## Läuft gerade die Landung der HELIOS (Modus „Neue Heimat“)? Die Spielfigur sitzt so lange im Schiff
func landet_noch() -> bool:
	return ship != null and ship.landet >= 0.0


## Landung überspringen oder beenden: aussteigen und loslegen
func landung_ende() -> void:
	ship.landet = -1.0
	if _landebild != null:
		_landebild.ende()
		_landebild = null
	ui.visible = true
	ui.show_story_start()


var _landebild = null            # heimat/landung.gd
const ANKUNFT := preload("res://scripts/heimat/ankunft.gd")
var _ankunft = null              # Film: die Arche landet
var _ankunft_zu := false         # übersprungen


## Zeigt die Landung der Arche, wenn gerade nichts anderes offen ist
func _arche_film(dt: float) -> void:
	var t: float = ANKUNFT.rest(world.heimat)
	if t == INF:
		_ankunft_zu = false
	var laeuft: bool = t < ANKUNFT.LANG and t > -ANKUNFT.NACH and not _ankunft_zu
	if not laeuft:
		if _ankunft != null:
			ankunft_ende()
		return
	if _ankunft == null:
		if paused or outro or ui.blocks_input() or t < 2.0:
			_ankunft_zu = true
			return
		ui.close_windows()
		_ankunft = ANKUNFT.new()
		_ankunft.main = self
		add_child(_ankunft)
	ui.visible = paused
	_ankunft.kamera(dt)


## Hat der Planet gerade seinen Namen bekommen, steht er einmal groß im Bild
var _planet_name = null
func _planet_titel() -> void:
	var n: String = world.heimat.planet
	if _planet_name == "" and n != "":
		var t = preload("res://scripts/heimat/taufe.gd").new()
		t.main = self
		add_child(t)
	_planet_name = n


func ankunft_ende() -> void:
	_ankunft_zu = true
	if _ankunft != null:
		_ankunft.ende()
		_ankunft = null
	ui.visible = true


func _landung(dt: float) -> void:
	if _landebild == null:
		_landebild = preload("res://scripts/heimat/landung.gd").new()
		_landebild.main = self
		add_child(_landebild)
	ui.visible = paused
	_landebild.kamera(dt)


func _ensure_ship() -> void:
	ship = null
	for b in world.buildings:
		if b.type == "ship":
			ship = b
			world.ship_ref = ship
			return
	world.clear_area(world.ship_pos() - Vector2i(3, 3), Data.building_size("ship", 0) + Vector2i(6, 6))
	if Data.schiff_gross():
		var f := Data.schiff_feld(Vector2(world.ship_pos()) + Vector2(Data.building_size("ship", 0)) * 0.5).grow(2)
		world.clear_area(f.position, f.size)
	ship = world.place("ship", world.ship_pos(), 0)
	world.ship_ref = ship


# ======================================================================
# Simulation
# ======================================================================
func _physics_process(delta: float) -> void:
	if not bereit or (paused and not Net.is_multi()):
		return
	if paused:
		world.simulate(delta)
		return
	play_time += delta
	_autosave(delta)
	world.simulate(delta)
	if not craft_queue.is_empty():
		var e: Dictionary = craft_queue[0]
		e["left"] = float(e["left"]) - delta * craft_mult()
		if e["left"] <= 0.0:
			craft_queue.pop_front()
			var rec: Dictionary = Data.recipes[e["rid"]]
			if e["give"]:
				world.inv_add(e["rid"], int(rec["out"]))
				Sfx.play("craft_done", 0.6, 0.03)
			world.on_produced(e["rid"], int(rec["out"]))
	player_prev = player_pos
	walk_prev = walk_anim
	_move_player(delta)
	if player_prev.distance_to(player_pos) > T * 2.0:
		player_prev = player_pos
	world.focus_window(player_pos / T)
	world.update_exploration(player_pos / T, delta)
	if tube.is_empty() and not luft:
		_pickup_from_belts(delta)
	if not outro:
		if tube.is_empty():
			_combat(delta)
		_update_suit(delta)
	is_mining = false
	var space: bool = Eingabe.aktiv("abbau") and not ui.blocks_input() and not paused and _spr_abbau()
	if luft:
		mine_progress = 0.0
	elif rmb and not outro and tube.is_empty():
		_handle_mining(delta, hover_tile)
	elif space and not outro and tube.is_empty():
		var t := _space_target()
		if t.x > -9000:
			_handle_mining(delta, t)
		else:
			mine_progress = 0.0
	else:
		mine_progress = 0.0
		_fertig = []
	if is_mining:
		if mine_pause > 0.3:
			mining_anim = MINE_START     # erster Schlag beginnt immer mit dem Anheben
		mine_pause = 0.0
		var ph0 := fmod(mining_anim * 1.6, TAU)
		var erz: bool = world.building_at(mine_tile) == null and world.deco_at(mine_tile) == world.NO_DECO
		mining_anim += delta * (TAU / 1.6 / MINE_TIME if erz else MINE_RATE)
		var ph1 := fmod(mining_anim * 1.6, TAU)
		if (ph0 < PI * 1.5 and ph1 >= PI * 1.5) or (ph1 < ph0 and ph0 < PI * 1.5):
			_hit_sound(mine_tile)
			Eingabe.ruckeln(0.30, 0.22, 0.07)
			view.mine_hit(mine_tile)
	else:
		mine_pause += delta
	if mine_progress <= 0.0:
		mine_idle += delta
		if mine_idle > 2.0:
			mine_count = 0
	else:
		mine_idle = 0.0


## Leistungsanzeige (Konsole: leistung) an- oder ausschalten
var _leistung = null

func leistung_zeigen() -> void:
	var an: bool = Settings.leistung != "" and DisplayServer.get_name() != "headless"
	if an and _leistung == null:
		_leistung = preload("res://scripts/leistung.gd").new()
		add_child(_leistung)
	elif not an and _leistung != null:
		_leistung.queue_free()
		_leistung = null


# ---------------- Spielfigur ----------------
const CLIMB_SPEED := 1.45      # Klettertempo in Kacheln pro Sekunde
const FALL := 11.0             # Beschleunigung beim Hinunterspringen
var _view_h := 0.0
var foot_y := 0.0              # Standhöhe der Figur auf dem sichtbaren Boden
var foot_prev := 0.0
var climb := 0.0               # 0..1: klettert gerade (Haltung)
var swim := 0.0                # 0..1: so weit im Wasser
var _swimming := false
var _fall_v := 0.0


## Kachel, die niemand betreten kann: Lava, für den Rover auch steile Hänge. Bergwände laufen quer durch die Kacheln,
## dafür gibt es footing.berg()
func _voll(t: Vector2i) -> bool:
	return (world.is_water(t) and not (world.is_frozen(t) or (world.is_swim(t) and not riding))) or (riding and world.slope_at(t) == 2)


## Steht auf dieser Kachel etwas? (grob, für Rover und Partner; die Figur rechnet mit der Form: _im_weg)
func _solid_at(t: Vector2i) -> bool:
	if _voll(t) or Data.deco_fest(world.deco_at(t)):
		return true
	var b = world.gebaeude_bei(t, foot_y)
	if b != null and b.type == "ship" and view.foot.wreck_on():
		return false            # am Wrack zählt die echte Form
	return b != null and b.type != "road" and (not Data.is_belt(b.type) or Data.is_vertical(b.type))


func _box_free(p: Vector2, half := PLAYER_HALF) -> bool:
	if luft or auf:
		return _luft_frei(p, half)
	for o in [Vector2(-half, -half), Vector2(half, -half), Vector2(-half, half), Vector2(half, half)]:
		var q: Vector2 = p + o
		var t := Vector2i(floori(q.x / T), floori(q.y / T))
		if _solid_at(t) if riding else _voll(t):
			return false
	# Gebäude und Bäume versperren nur dort den Weg, wo man sie auch sieht
	if not riding and view.foot.im_weg(p.x / T, p.y / T, half / T, foot_y):
		return false
	if riding and half >= PLAYER_HALF:
		# der Rover ist breiter als die Figur: durch Tore ja, durch Türen nein
		for i in 8:
			var q: Vector2 = p / T + Vector2.from_angle(i * PI / 4.0) * 0.78
			if view.foot.berg(q.x, q.y) or (not world.bau.edges.is_empty() and world.bau.solid(q.x, q.y, foot_y)):
				return false
	return not view.foot.wall(p.x / T, p.y / T, foot_y, half / T)


## Wie viel Platz hat die Figur hier? 5 = ganz frei, 0 = steckt mit der Körpermitte fest
func _room(p: Vector2) -> int:
	for i in 5:
		if _box_free(p, PLAYER_HALF * (1.0 - i * 0.22)):
			return 5 - i
	return 0


## Schritt nach p: erst wenn die Füße hoch genug sind. Vor einer Klippe klettert die Figur außen an der Wand hoch.
var _climb_to := -99.0

func _step_to(p: Vector2, room: int) -> void:
	# Eingeklemmt (z. B. Gebäude direkt daneben)? Dann darf sich die Figur befreien, aber nicht tiefer hinein
	if p == player_pos or not (_box_free(p) or (room < 5 and _room(p) >= room)):
		return
	var h: float = _stand_h(p)
	if h - foot_y > view.foot.WALL * 0.5:
		if not riding and not luft:
			_climb_to = maxf(_climb_to, h)
		return
	player_pos = p


## An einer Fels- oder Höhlenwand entlanggleiten: die kleinste Drehung nehmen, mit der es weitergeht. Je schräger zur
## Wand, desto langsamer; wer genau dagegen läuft, bleibt stehen
var _wandseite := 1.0

func _entlang(weg: Vector2) -> void:
	for w: float in [0.0, 0.2, 0.4, 0.65, 0.9, 1.15, 1.4]:
		for s: float in [_wandseite, -_wandseite]:
			var q := player_pos + weg.rotated(w * s) * maxf(cos(w), 0.25)
			if not _box_free(q):
				continue
			var h: float = _stand_h(q)
			if h - foot_y > view.foot.WALL * 0.5:
				if not riding and not luft:
					_climb_to = maxf(_climb_to, h)
				continue
			player_pos = q
			if w > 0.0:
				_wandseite = s
			return


## Vor einem Mast, einer Hausecke oder einem Türrahmen hängen geblieben: ein Stück zur Seite, wenn es daneben weitergeht
func _vorbei(dir: Vector2, weit: float) -> void:
	var quer := dir.orthogonal()
	for s: float in [0.07, 0.14, 0.21, 0.28]:
		for seite: float in [1.0, -1.0]:
			var q := player_pos + quer * seite * s * T
			if _box_free(q + dir * 0.10 * T) and _box_free(q) and _box_free(q - quer * seite * s * 0.5 * T):
				if absf(_stand_h(q + dir * 0.10 * T) - foot_y) < 0.3:
					player_pos += quer * seite * minf(weit * 0.8, s * T)
					return


# ---------------- Hypertube ----------------
const TubePath := preload("res://scripts/hypertube_path.gd")
const TUBE_V := 24.0           # Reisetempo in Kacheln je Sekunde (gut 170 km/h)
const TUBE_A := 16.0
const TUBE_OUT := 7.0          # Tempo beim Ausstieg
const TUBE_LOW := 0.45         # Standhöhe der Figur unter der Röhrenmitte
var tube := {}                 # laufende Fahrt: {"cv", "s", "v", "len", "nodes", "rev"}
var tube_pitch := 0.0
var _tube_cd := 0.0


## Läuft die Figur gerade vorne in eine Station hinein?
func _tube_door(mv: Vector2) -> void:
	for b in world.tubes:
		if not b.station() or b.center_px().distance_squared_to(player_pos) > 25.0 * T * T:
			continue
		var d := Vector2(b.dir_vec())
		var m: Vector2 = b.center_px() + d * (b.size.x * 0.5 + 0.35) * T
		var o := player_pos - m
		if mv.dot(-d) > 0.6 and absf(o.dot(d.orthogonal())) < 0.62 * T and absf(o.dot(d)) < 0.55 * T:
			enter_tube(b)
			return


## Einsteigen (von vorne hineinlaufen oder Knopf im Fenster der Station)
func enter_tube(b) -> bool:
	_tube_cd = 1.6
	var e = b.other_end()
	var err := ""
	if riding:
		err = "Mit dem Rover passt du nicht in die Röhre"
	elif e == null:
		err = "Die Strecke ist noch nicht fertig – am anderen Ende fehlt eine Station"
	elif not b.powered():
		err = "Die Station hat keinen Strom"
	if err != "":
		ui.toast(err, Color(1, 0.7, 0.4))
		Sfx.play("error", 0.6)
		return false
	var nodes: Array = b.route()
	var cv := TubePath.curve(world, nodes)
	tube = {"cv": cv, "s": 0.0, "v": 5.0, "len": cv.get_baked_length(), "nodes": nodes, "rev": world.tube_rev, "end": e}
	is_mining = false
	mine_progress = 0.0
	weapon_kick = 0.0
	Net.request("ht_ride", [b.pos.x, b.pos.y, e.pos.x, e.pos.y, tube["len"] / TUBE_V + 2.0])
	Sfx.play("tube_in", 0.9, 0.03)
	return true


func _ride_tube(delta: float) -> void:
	moving = false
	swim = 0.0
	_swimming = false
	climb = 0.0
	_fall_v = 0.0
	luft = false
	auf = false
	jet_an = false
	if tube["rev"] != world.tube_rev:
		# An den Röhren wurde gebaut: Ist diese Strecke noch heil?
		tube["rev"] = world.tube_rev
		var l: Array = tube["nodes"]
		for i in l.size():
			if not world.tubes.has(l[i]) or (i > 0 and not l[i - 1] in l[i].mates()):
				ui.toast("Die Röhre ist unterbrochen!", Color(1, 0.6, 0.4))
				_leave_tube(player_pos)
				return
	var cv: Curve3D = tube["cv"]
	var rest: float = tube["len"] - tube["s"]
	# vor dem Ausstieg abbremsen
	var want := minf(TUBE_V, sqrt(TUBE_OUT * TUBE_OUT + 2.0 * TUBE_A * 1.3 * maxf(rest, 0.0)))
	tube["v"] = move_toward(tube["v"], want, TUBE_A * (1.0 if want > tube["v"] else 4.0) * delta)
	tube["s"] = minf(tube["len"], tube["s"] + tube["v"] * delta)
	var s: float = tube["s"]
	var p := cv.sample_baked(s, true)
	var t := cv.sample_baked(minf(s + 0.4, tube["len"]), true) - cv.sample_baked(maxf(s - 0.4, 0.0), true)
	var h := Vector2(t.x, t.z)
	if h.length() > 0.001:
		var a := h.angle()
		if view.fp and tube.has("a"):
			view.yaw -= angle_difference(tube["a"], a)
			view.yaw_target = view.yaw
		tube["a"] = a
		facing = lerp_angle(facing, a, minf(1.0, delta * 14.0))
		tube_pitch = lerpf(tube_pitch, atan2(t.y, h.length()), minf(1.0, delta * 10.0))
	player_pos = Vector2(p.x, p.z) * T
	foot_prev = foot_y
	foot_y = p.y - TUBE_LOW
	if s >= tube["len"] - 0.01:
		var e = tube["end"]
		_leave_tube(e.center_px() + Vector2(e.dir_vec()) * (e.size.x * 0.5 + 0.45) * T)
		Sfx.play("tube_out", 0.9, 0.03)


## Fahrt beenden: an die nächste freie Stelle neben p
func _leave_tube(p: Vector2) -> void:
	tube = {}
	tube_pitch = 0.0
	_tube_cd = 1.2
	var y: float = foot_y
	for r in 40:
		for k in 12:
			var q := p + Vector2.from_angle(facing + k * TAU / 12.0) * r * 0.25 * T
			foot_y = view.foot.feet(q.x / T, q.y / T)
			if _box_free(q):
				player_pos = q
				foot_y = maxf(foot_y, y) if absf(y - foot_y) < 5.5 else foot_y
				foot_prev = foot_y
				return
			if r == 0:
				break
	player_pos = p


func _move_player(delta: float) -> void:
	_tube_cd = maxf(0.0, _tube_cd - delta)
	if not tube.is_empty():
		_ride_tube(delta)
		return
	var mv := Vector2.ZERO
	if not paused and not outro and not landet_noch() and _ankunft == null and not ui.blocks_input():
		mv = Eingabe.bewegung()
	mv = view.rotate_input(mv)
	_sprung(delta)
	walk(mv, delta)
	if mv != Vector2.ZERO and _tube_cd <= 0.0 and not world.tubes.is_empty():
		_tube_door(mv.normalized())


## Schleichen (Strg bzw. linker Stick gedrückt): langsam gehen, damit Tiere nicht erschrecken
func schleicht() -> bool:
	return Eingabe.aktiv("schleichen") and not riding and not ui.blocks_input()


## Figur in Richtung mv bewegen (auch von den Tests benutzt)
func walk(mv: Vector2, delta: float) -> void:
	swim = view.foot.swim(player_pos.x / T, player_pos.y / T) if not riding and not luft and not auf else 0.0
	# mit dem Stick gibt die Neigung das Tempo vor
	var vel := mv.limit_length(1.0) * WALK_SPEED * speed_mult() * lerpf(1.0, 0.5, swim) * (0.36 if schleicht() else 1.0)
	moving = mv != Vector2.ZERO
	if swim > 0.6 and not _swimming:
		Sfx.play("splash", 0.9, 0.08)
	_swimming = swim > (0.3 if _swimming else 0.6)
	# Förderbänder tragen die Spielfigur mit
	var pt := Vector2i(floori(player_pos.x / T), floori(player_pos.y / T))
	var under = world.gebaeude_bei(pt, foot_y)
	if under != null and Data.is_belt(under.type) and not Data.is_vertical(under.type) and not luft and not auf:
		vel += Vector2(under.dir_vec()) * under.speed * T
	if luft:
		# in der Luft bleibt der Schwung, die Richtung lässt sich nur nach und nach ändern
		if jet_an:
			vel *= float(jet().get("tempo", 1.0))
		luft_v = luft_v.move_toward(vel, (16.0 if jet_an else 14.0 if mv == Vector2.ZERO else 9.0) * T * delta)
		vel = luft_v
	else:
		luft_v = vel
	if moving and luft:
		facing = lerp_angle(facing, mv.angle(), minf(1.0, delta * 9.0))
	elif moving:
		facing = lerp_angle(facing, mv.angle(), minf(1.0, delta * 14.0))
		var st0 := floori(walk_anim / PI)
		# Schritttakt passt zum Tempo (1 Kachel = 2 m); beim Schwimmen ruhige Armzüge
		walk_anim += delta * TAU * (Pilot.SWIM_RATE if _swimming else Pilot.cadence(vel.length() / T * 2.0))
		if floori(walk_anim / PI) != st0 and not riding:
			if _swimming:
				Sfx.play("swim", 0.7, 0.10, 0.05)
			else:
				_step_sound()
	foot_prev = foot_y
	_climb_to = -99.0
	if vel != Vector2.ZERO:
		var room := _room(player_pos)
		# in kleinen Schritten, damit niemand durch ein dünnes Geländer rutscht
		var vorher := player_pos
		var teile := 1 if world.bau.list.is_empty() else clampi(ceili(vel.length() * delta / (0.09 * T)), 1, 4)
		var weg := vel * delta / teile
		for i in teile:
			_step_to(player_pos + Vector2(weg.x, 0), room)
			_step_to(player_pos + Vector2(0, weg.y), room)
		if moving and player_pos.distance_to(vorher) < vel.length() * delta * 0.6 and view.foot.am_berg(player_pos.x / T, player_pos.y / T):
			player_pos = vorher
			_entlang(vel * delta)
		elif moving and not riding and not luft and player_pos.distance_to(vorher) < vel.length() * delta * 0.35:
			_vorbei(vel.normalized(), vel.length() * delta)
		if moving and not riding and not luft:
			_climb_to = maxf(_climb_to, world.bau.ladder(player_pos.x / T, player_pos.y / T, foot_y, mv.normalized()))
		player_pos = player_pos.clamp(Vector2.ONE * (world.lo + 3) * T, Vector2.ONE * (world.hi - 3) * T)
	_update_foot(delta)


## Standhöhe nachführen: klettern, Stufen nehmen, hinunterspringen
func _update_foot(delta: float) -> void:
	var vorher := auf
	var h: float = _stand_h(player_pos, true)
	if luft and player_prev.distance_to(player_pos) < T * 2.0:
		_fliege(delta, h)
		return
	luft = false
	if foot_y - h > 0.6 and foot_y - h < (60.0 if vorher or not world.bau.list.is_empty() else 6.0) and not riding and climb <= 0.0 and player_prev.distance_to(player_pos) < T:
		luft = true                     # über eine Kante gelaufen
		vy = 0.0
		jet_an = false
		return
	var oben: bool = h > world.height_at(player_pos / T) + 0.05 or world.bau.belegt(Vector2i((player_pos / T).floor()))
	if absf(h - foot_y) > 6.0 and not world.bau.list.is_empty() and player_prev.distance_to(player_pos) < T:
		pass                            # Sprung von einem Hallendach
	elif absf(h - foot_y) > 6.0 or player_prev.distance_to(player_pos) > T * 2.0:
		foot_y = h                      # neue Welt, Teleport
		foot_prev = h
		_fall_v = 0.0
		climb = 0.0
		return
	var up := maxf(h, _climb_to)
	if up > foot_y:
		_fall_v = 0.0
		var fast := CLIMB_SPEED if up > h else (7.0 if oben else maxf(CLIMB_SPEED, 2.6))
		foot_y = minf(up, foot_y + fast * delta)
	elif foot_y - h > 0.02:
		_fall_v += FALL * delta
		foot_y = maxf(h, foot_y - _fall_v * delta - (0.8 * delta if foot_y - h < 0.2 else 0.0))
	else:
		foot_y = h
		_fall_v = 0.0
	climb = move_toward(climb, 1.0 if _climb_to > h else 0.0, delta * (7.0 if _climb_to > h else 3.0))
	if not auf and not world.is_water(Vector2i((player_pos / T).floor())):
		_sicher = player_pos


# ---------------- Springen und Jetpack ----------------
const GRAV := 6.2              # Schwerkraft in der Luft: spürbar weicher als auf der Erde, ohne zu schweben
const SPRUNG := 2.8            # Absprungtempo in Kacheln je Sekunde: gut 1,3 m hoch
const TIPPEN := 0.17           # so kurz gilt die Taste als getippt (Springen), länger gehalten wird abgebaut
var luft := false              # Figur ist in der Luft
var auf := false               # Figur steht auf einem Gebäude, Felsen oder dem Wrack
var vy := 0.0                  # Steigtempo
var luft_v := Vector2.ZERO     # waagerechtes Tempo in der Luft (Pixel je Sekunde)
var jet_an := false            # Düsen laufen
var jet_tank := 1.0            # Tankfüllung 0..1
var jet_inf := false           # Konsole: Tank wird nie leer
var landung := 0.0             # 1..0 nach dem Aufkommen (Haltung federt nach)
var _spr_war := false          # Taste war im letzten Schritt gedrückt
var _spr_t := 0.0              # wie lange schon
var _spr_modus := ""           # was dieser Tastendruck tut: "warten", "abbau", "sprung"
var _sicher := Vector2.ZERO    # letzte Stelle mit festem Boden


## angelegtes Jetpack (Data.JETS) oder leer
func jet() -> Dictionary:
	for m in world.suit:
		if Data.JETS.has(m):
			return Data.JETS[m]
	return {}


## Für die Ansicht und die Mitspieler: Stufe + 4 in der Luft + 8 Düsen an
func jet_code() -> int:
	return int(jet().get("stufe", 0)) + (4 if luft else 0) + (8 if jet_an else 0)


## Lautstärke der Düsen: eigene und die der Mitspieler in Hörweite
func _jet_laut() -> float:
	var l := 0.55 if jet_an else 0.0
	for id in Net.players:
		if id != Net.my_id() and int(Net.players[id].get("jet", 0)) & 8:
			l = maxf(l, 0.5 * clampf(1.0 - player_pos.distance_to(Net.players[id]["pos"]) / (22.0 * T), 0.0, 1.0))
	return l


## Darf die Abbautaste gerade abbauen? Springen und Abbauen liegen ab Werk auf derselben Taste.
func _spr_abbau() -> bool:
	return not luft and (not _spr_gleich() or Eingabe.halt.has("abbau") or _spr_modus == "abbau")


func _spr_gleich() -> bool:
	return Eingabe.tasten["abbau"] == Eingabe.tasten["springen"]


func _sprung(delta: float) -> void:
	landung = maxf(0.0, landung - delta * 3.2)
	var an: bool = Eingabe.aktiv("springen") and not Eingabe.halt.has("abbau") and not ui.blocks_input() and not paused and not outro
	var neu := an and not _spr_war
	var los := not an and _spr_war
	_spr_war = an
	_spr_t = 0.0 if neu else _spr_t + delta
	if neu:
		_spr_modus = "sprung"
		if not luft and not riding and _spr_gleich() and not Eingabe.halt.has("springen") and _space_target().x > -9000:
			_spr_modus = "warten"          # kurz abwarten: tippen = springen, halten = abbauen
		elif not luft:
			springe()
	elif an and _spr_modus == "warten" and _spr_t > TIPPEN:
		_spr_modus = "abbau"
	elif los:
		if _spr_modus == "warten":
			springe()
		_spr_modus = ""
	# Düsen: in der Luft halten. Nach dem Absprung zünden sie kurz vor dem höchsten Punkt
	var j := jet()
	var war := jet_an
	jet_an = false
	if j.is_empty() or riding or not tube.is_empty():
		jet_tank = 1.0 if j.is_empty() else jet_tank
	elif an and _spr_modus == "sprung" and jet_tank > 0.0 and (luft and vy < 1.1 or war or _swimming):
		if not luft:
			luft = true                    # Start aus dem Wasser
			vy = 0.6
			Sfx.play("splash", 0.7, 0.1)
		jet_an = true
		if not jet_inf:
			jet_tank = maxf(0.0, jet_tank - delta / float(j["zeit"]))
			if jet_tank <= 0.0:
				Sfx.play("error", 0.5)
	elif not luft:
		jet_tank = minf(1.0, jet_tank + delta / float(j["laden"]))
	if jet_inf:
		jet_tank = 1.0
	Sfx.set_loop("loop_jet", _jet_laut())
	if jet_an and not war:
		Sfx.play("jet_start", 0.6, 0.06)
		Eingabe.ruckeln(0.3, 0.3, 0.15)


## Abspringen (auch von den Tests benutzt)
func springe() -> bool:
	if luft or riding or outro or not tube.is_empty() or swim > 0.3 or climb > 0.4:
		return false
	luft = true
	vy = SPRUNG
	_spr_modus = "sprung"
	Sfx.play("jump", 0.8, 0.07)
	return true


## Standhöhe an einer Stelle. In der Luft und auf Gebäuden zählt alles, was unter den Füßen liegt
func _stand_h(p: Vector2, merken := false) -> float:
	var h: float = view.foot.feet(p.x / T, p.y / T, view.foot.R, foot_y)
	if not luft and not auf:
		var so: float = view.foot.sockel(p.x / T, p.y / T, foot_y) if not riding else -99.0
		return maxf(h, so)              # über Sockel und Fundamente gehen
	var o: float = view.foot.oben(p.x / T, p.y / T, foot_y, view.foot.WALL * 0.5 + 0.02 if luft else DACH_STUFE)
	if merken:
		auf = o > h + 0.04 and not luft
	return maxf(h, o)


## Ist in der Luft (oder auf einem Dach) an dieser Stelle Platz?
func _luft_frei(p: Vector2, half: float) -> bool:
	var tief: bool = not auf and foot_y < world.height_at(p / T) + 0.40
	for o in [Vector2(-half, -half), Vector2(half, -half), Vector2(-half, half), Vector2(half, half)]:
		var q: Vector2 = (p + o) / T
		var t := Vector2i(q.floor())
		if tief and not world.is_water(t) and _voll(t):
			return false
		for b in world.alle_an(t):
			if view.foot._fest(b) and view.foot.luft_zu(b, q.x, q.y, foot_y + (view.foot.WALL * 0.5 if luft else DACH_STUFE), foot_y + 0.95):
				return false
		if Data.deco_is_tree(world.deco_at(t)) and q.distance_to(Vector2(t) + Vector2(0.5, 0.5)) < 0.40 and foot_y < world.height_at(q) + BAUM_H:
			return false
	return not view.foot.wall(p.x / T, p.y / T, foot_y, half / T)

const BAUM_H := 4.6            # darüber sind nur noch dünne Zweige
const DACH_STUFE := 0.62       # so hohe Stufen klettert die Figur auf Maschinen und Containern hinauf


## Höhe, gegen die der Kopf stößt
func _decke() -> float:
	var t := Vector2i((player_pos / T).floor())
	var d := INF
	if not world.bau.list.is_empty():
		d = world.bau.roof_over(t, foot_y)
	if world.in_hoehle(player_pos / T):
		d = minf(d, world.height_at(player_pos / T) + 2.2)
	return d - 0.98


func _fliege(delta: float, h: float) -> void:
	climb = move_toward(climb, 0.0, delta * 6.0)
	_fall_v = 0.0
	var boden: float = world.height_at(player_pos / T)
	if jet_an:
		var j := jet()
		var ziel: float = float(j["steig"]) * clampf((boden + float(j["hoch"]) - foot_y) / 1.5, -0.4, 1.0)
		vy = move_toward(vy, ziel, 11.0 * delta)
	else:
		vy = maxf(vy - GRAV * delta, -13.0)
	var y := foot_y + vy * delta
	var d := _decke()
	if vy > 0.0 and y > d:
		y = maxf(foot_y, d)
		vy = 0.0
	if y > h:
		foot_y = y
		if vy < 0.0 and y < h + 1.6:
			_abrutschen(delta)
		return
	foot_y = h
	if vy > 0.4:
		return                          # beim Steigen über eine Kante gestreift
	_lande()


## Über einem Baum oder dicht neben einer Maschine: sanft dorthin schieben, wo man stehen kann
func _abrutschen(delta: float) -> void:
	if view.foot.oben(player_pos.x / T, player_pos.y / T, foot_y) > world.height_at(player_pos / T) + 0.4:
		return
	var frei := func(p: Vector2) -> bool:
		for o in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			var t := Vector2i(((p + o * PLAYER_HALF) / T).floor())
			if _voll(t) and not world.is_water(t):
				return false
		return not view.foot.berg(p.x / T, p.y / T) and not view.foot.im_weg(p.x / T, p.y / T, PLAYER_HALF / T, world.height_at(p / T))
	if frei.call(player_pos):
		return
	for r in range(1, 9):
		for k in 12:
			var q := player_pos + Vector2.from_angle(k * TAU / 12.0) * r * 0.2 * T
			if frei.call(q):
				player_pos = player_pos.move_toward(q, 3.2 * T * delta)
				return


func _lande() -> void:
	var hart := clampf(-vy / 6.0, 0.15, 1.0)
	luft = false
	jet_an = false
	vy = 0.0
	_stand_h(player_pos)
	auf = true
	_stand_h(player_pos, true)              # steht die Figur auf einem Gebäude oder am Boden?
	var t := Vector2i((player_pos / T).floor())
	if not auf and world.is_water(t) and not world.is_frozen(t) and not world.is_swim(t):
		# Lava: ein Satz zurück ans Ufer
		hurt(25.0)
		if player_hp < MAX_HP or cheat_god or shield_hp > 0.0:
			player_pos = _sicher
			player_prev = _sicher
			foot_y = view.foot.feet(_sicher.x / T, _sicher.y / T)
			foot_prev = foot_y
		ui.toast("Zu heiß! Du hast dich gerade noch ans Ufer gerettet.", Color(1, 0.6, 0.35))
		return
	landung = hart
	if view.foot.swim(player_pos.x / T, player_pos.y / T) < 0.5 or auf:
		Sfx.play("land", 0.35 + 0.6 * hart, 0.07)
		_step_sound()
		Eingabe.ruckeln(0.2 * hart, 0.5 * hart, 0.09)
		if hart > 0.3:
			view.landestaub(player_pos / T, foot_y, hart)


## Für die Mitspieler: Höhe und Neigung während einer Fahrt in der Hypertube (sonst 0)
func fly() -> Vector2:
	if tube.is_empty() and (luft or auf):
		return Vector2(foot_y, 99.0)
	if tube.is_empty():
		# auf Decken, Treppen und Dächern sehen auch die anderen, wie hoch man steht
		var g: float = world.height_at(player_pos / T)
		return Vector2(foot_y, 99.0) if not world.bau.list.is_empty() and foot_y > g + 0.3 and world.bau.surf(player_pos.x / T, player_pos.y / T, foot_y) > g + 0.2 else Vector2.ZERO
	return Vector2(foot_y, tube_pitch)


func foot_vis() -> float:
	return lerpf(foot_prev, foot_y, Engine.get_physics_interpolation_fraction())


func player_rect() -> Rect2:
	return Rect2(player_pos - Vector2(PLAYER_HALF, PLAYER_HALF), Vector2(PLAYER_HALF, PLAYER_HALF) * 2)


func in_reach(p: Vector2, tiles: float) -> bool:
	return player_pos.distance_to(p) <= (tiles + reach_bonus()) * T


# ---------------- Anzug, Rolle, Rover ----------------
var riding := false
var fahrzeug := "rover"            # womit: rover oder car („Neue Heimat“)
var _fuel_t := 0.0


## Für Ansicht und Mitspieler: 0 zu Fuß, 1 Rover, 2 Auto
func fahr_art() -> int:
	return 0 if not riding else (2 if fahrzeug == "car" else 1)
var shield_hp := 0.0
var my_role := ""


func has_module(m: String) -> bool:
	return m in world.suit


func reach_bonus() -> float:
	return (3.0 if has_module("reach_module") else 0.0) + (2.0 if my_role == "builder" else 0.0)


func speed_mult() -> float:
	var m := cheat_speed
	if has_module("exoskeleton"):
		m *= 1.35
	if my_role == "explorer":
		m *= 1.15
	if riding:
		# Auf der Straße rollt alles leichter; das Auto fährt mit Strom, taugt im Gelände aber wenig
		var b = world.building_at(Vector2i(floori(player_pos.x / T), floori(player_pos.y / T)))
		var str: bool = b != null and b.type == "road"
		if fahrzeug == "car":
			m *= 3.7 if str else 1.6
		else:
			m *= (2.6 if _fuel_t > 0.0 else 1.3) * (1.25 if str else 1.0)
	return m


func craft_mult() -> float:
	return 1.25 if my_role == "logistics" else 1.0


func damage_mult() -> float:
	return (1.5 if my_role == "defender" else 1.0) * (1.0 + world.bonus("waffen"))


func shield_max() -> float:
	return 60.0 if has_module("shield_module") else 0.0


func set_role(r: String) -> void:
	my_role = r
	if Net.is_multi():
		Net.set_role(r)


## Modul anlegen (aus dem Inventar) bzw. ablegen
func equip(item: String) -> void:
	if not Data.SUIT_MODULES.has(item) or world.inv_count(item) <= 0:
		return
	if Data.JETS.has(item):
		# es passt nur ein Jetpack auf den Rücken: ein anderes wird getauscht
		for i in Data.SUIT_SLOTS:
			if world.suit[i] == item:
				ui.toast("%s ist schon angelegt" % Data.item_name(item), Color(1, 0.7, 0.4))
				return
		for i in Data.SUIT_SLOTS:
			if Data.JETS.has(world.suit[i]):
				world.inv_add(world.suit[i], 1)
				world.suit[i] = ""
	for i in Data.SUIT_SLOTS:
		if world.suit[i] == "":
			world.suit[i] = item
			world.inv_add(item, -1)
			Sfx.play("place", 0.6)
			ui.toast("%s angelegt: %s" % [Data.item_name(item), Data.SUIT_MODULES[item]], Color(0.6, 1, 0.6))
			return
	ui.toast("Alle Anzug-Plätze sind belegt", Color(1, 0.7, 0.4))


func unequip(i: int) -> void:
	if world.suit[i] == "":
		return
	world.inv_add(world.suit[i], 1)
	world.suit[i] = ""
	Sfx.play("remove", 0.6)


## B: in den Rover ein- bzw. aussteigen
func toggle_rover() -> void:
	if not tube.is_empty() or luft or auf:
		return
	if riding:
		var p := Vector2i(floori(player_pos.x / T) - 1, floori(player_pos.y / T) - 1)
		var orte := [Vector2i.ZERO]
		for r in range(1, 5):                  # von der Straße aus bis an den Straßenrand
			for d: Vector2i in Data.DIRS:
				orte.append(d * r)
		for off: Vector2i in orte:
			if world.can_place(fahrzeug, p + off, rot) == "" and not Rect2(Vector2((p + off) * T), Vector2(2, 2) * T).intersects(player_rect().grow(-4)):
				riding = false
				Net.request("place", [fahrzeug, p.x + off.x, p.y + off.y, rot])
				Sfx.play("place")
				return
		riding = false
		ui.toast("%s eingepackt – hier ist kein Platz zum Abstellen" % Data.item_name(fahrzeug))
		return
	if _swimming:
		ui.toast("Im Wasser kannst du nicht einsteigen", Color(1, 0.7, 0.4))
		return
	# nächsten abgestellten Rover suchen
	var best = null
	for b in world.buildings:
		if b.type in ["rover", "car"] and b.center_px().distance_to(player_pos) < 3.5 * T and (best == null or b.center_px().distance_to(player_pos) < best.center_px().distance_to(player_pos)):
			best = b
	if best != null:
		fahrzeug = best.type
		Net.request("remove", [best.pos.x, best.pos.y])
		player_pos = best.center_px()
		player_prev = player_pos
		riding = true
		rot = best.dir
		Sfx.play("craft_done", 0.6)
		return
	for f in ["car", "rover"]:
		if world.inv_count(f) > 0:
			fahrzeug = f
			riding = true
			Sfx.play("craft_done", 0.6)
			return
	ui.toast("Kein Fahrzeug in der Nähe oder im Inventar", Color(1, 0.7, 0.4))


func _update_suit(delta: float) -> void:
	if riding:
		if world.inv_count(fahrzeug) <= 0:
			riding = false
		elif moving and fahrzeug == "rover":
			_fuel_t -= delta
			if _fuel_t <= 0.0:
				for f in ["solid_fuel", "bio_brick", "coal", "wood"]:
					if world.inv_count(f) > 0:
						world.inv_add(f, -1)
						_fuel_t = Data.FUEL_VALUE[f] / 300.0
						break
	if _hurt_t > 4.0:
		shield_hp = minf(shield_max(), shield_hp + delta * 8.0)
	shield_hp = minf(shield_hp, shield_max())


# ---------------- Abbauen ----------------
func mining_time(t: Vector2i) -> float:
	var b = world.building_at(t)
	if b != null:
		return 0.0 if b.type in Data.UNANTASTBAR else DECON_TIME
	var dv: int = world.deco_at(t)
	if Data.deco_is_busch(dv):
		return BUSCH_TIME if world.inv_count("brush_cutter") <= 0 else BUSCH_TIME * 0.7
	if dv != world.NO_DECO:
		return TREE_TIME if Data.deco_is_tree(dv) else ROCK_TIME
	if Data.res_minable(world.resource_type(t), "hand"):
		return MINE_TIME
	return 0.0


## Ziel für die Leertaste: Kachel unter der Maus, sonst das nächste Erz / der nächste Baum in Reichweite
func _minable_nature(t: Vector2i) -> bool:
	return world.building_at(t) == null and (world.deco_at(t) != world.NO_DECO or Data.res_minable(world.resource_type(t), "hand"))


func _tile_in_mine_reach(t: Vector2i) -> bool:
	return in_reach(mitte_px(t), MINE_REACH)


func _space_target() -> Vector2i:
	if _minable_nature(hover_tile) and _tile_in_mine_reach(hover_tile):
		return hover_tile
	if _minable_nature(space_target) and _tile_in_mine_reach(space_target) and not Data.deco_is_busch(world.deco_at(space_target)):
		return space_target
	var pt := Vector2i(floori(player_pos.x / T), floori(player_pos.y / T))
	var best := Vector2i(-9999, -9999)
	var bd := INF
	var r := int(ceil(MINE_REACH))
	for y in range(pt.y - r, pt.y + r + 1):
		for x in range(pt.x - r, pt.x + r + 1):
			var t := Vector2i(x, y)
			if not _minable_nature(t) or not _tile_in_mine_reach(t):
				continue
			var d := player_pos.distance_squared_to(Vector2(t * T) + Vector2(16, 16))
			if Data.deco_is_busch(world.deco_at(t)):
				d += 1.0e6                  # Erz, Bäume und Felsen gehen vor; Unterholz nur, wenn sonst nichts da ist
			if d < bd:
				bd = d
				best = t
	space_target = best
	return best


## Richtung unter dem Mauszeiger: daran zeigt sich, ob die Maus seit dem letzten Abriss weitergezogen wurde
func _blickrichtung() -> Vector3:
	var vp := get_viewport()
	return view.cam.project_ray_normal(vp.get_visible_rect().size * 0.5 if view.fp else vp.get_mouse_position())


func _handle_mining(delta: float, t: Vector2i) -> void:
	if t != mine_tile:
		mine_tile = t
		mine_progress = 0.0
	var b = world.building_at(t)
	# Nach einem Abriss läuft der Balken nicht gleich noch einmal los: Erst muss das Alte wirklich weg sein, und
	# was darunter zum Vorschein kommt, braucht einen neuen Druck auf die Taste
	if not _fertig.is_empty():
		if _fertig[1] != null and (b == null or t != _fertig[0] and _blickrichtung().dot(_fertig[3]) > 0.99996) or t == _fertig[0] and (b == _fertig[1] if _fertig[1] != null else world.deco_at(t) == _fertig[2]):
			mine_progress = 0.0
			return
		if t != _fertig[0] or b != null or _fertig[1] == null:
			_fertig = []
	if b != null and b.type == "ship":
		if not ship_warned:
			ship_warned = true
			ui.toast("Die Raumfähre %s kann nicht abgerissen werden%s" % [Data.schiff, "" if world.heimat != null else " – du willst ja nach Hause!"], Color(1, 0.7, 0.4))
		return
	var mt := mining_time(t)
	if mt <= 0.0:
		mine_progress = 0.0
		return
	var center := mitte_px(t)
	var reach := BUILD_REACH if b != null else MINE_REACH
	if not in_reach(center, reach):
		mine_progress = 0.0
		ui.reach_hint()
		return
	is_mining = b == null
	if is_mining:
		facing = lerp_angle(facing, (center - player_pos).angle(), minf(1.0, delta * 16.0))
	if b == null and world.deco_at(t) == world.NO_DECO:
		# Erz: der Balken ist genau beim Aufprall der Spitzhacke voll
		if mine_progress <= 0.0:
			if mine_pause > 0.3:
				mining_anim = MINE_START
				mine_pause = 0.0
			var rest := fposmod(0.75 - mining_anim * 1.6 / TAU, 1.0)
			_erz_dauer = mt * (rest if rest > 0.25 else rest + 1.0)
		mine_progress += delta / _erz_dauer
	else:
		mine_progress += delta / mt
	if mine_progress < 1.0:
		return
	mine_progress = 0.0
	if b != null:
		if b.type != "container" or b.ebenen() <= 1:
			_fertig = [t, b, 0, _blickrichtung()]
		if b == ui.open_b and not (b.type == "container" and b.ebenen() > 1):
			ui.close_building()
		if b.pos == last_belt_pos:
			last_belt_pos = Vector2i(-9999, -9999)
		Net.request("remove", [b.pos.x, b.pos.y])
		Sfx.play("remove")
		return
	var dv: int = world.deco_at(t)
	if dv != world.NO_DECO:
		_fertig = [t, null, dv, _blickrichtung()]
		var got: Dictionary = Data.deco_yield(dv)
		if Data.deco_is_busch(dv):
			var r: float = preload("res://scripts/actions.gd").SENSE_R if world.inv_count("brush_cutter") > 0 else 0.0
			if r > 0.0:
				got = {}
				for y in range(-int(r), int(r) + 1):
					for x in range(-int(r), int(r) + 1):
						var bv: int = world.deco_at(t + Vector2i(x, y))
						if Vector2(x, y).length() <= r + 0.3 and Data.deco_is_busch(bv):
							var e: Dictionary = Data.deco_yield(bv)
							for k in e:
								got[k] = int(got.get(k, 0)) + int(e[k])
			Net.request("deco", [t.x, t.y, r])
			Sfx.play_at("sense" if r > 0.0 else "rascheln", center, 0.8)
		else:
			Net.request("deco", [t.x, t.y])
			Sfx.play_at("tree_fall" if Data.deco_is_tree(dv) else "rock_break", center)
		ui.refresh_minimap_tile(t)
		var msg := []
		for k in got:
			_count_mined(k, got[k])
			msg.append("+%d %s" % [got[k], Data.item_name(k)])
		ui.toast("  ".join(msg))
		return
	var rt: int = world.resource_type(t)
	if Data.res_minable(rt, "hand"):
		Net.request("mine", [t.x, t.y])
		_count_mined(Data.RES_ITEM[rt], 1)
		Sfx.play("collect", 0.7, 0.1)
		if world.resource_type(t) == 0:
			ui.refresh_minimap_tile(t)


## Aufprall der Spitzhacke / Axt
func _hit_sound(t: Vector2i) -> void:
	var p := Vector2(t * T) + Vector2(16, 16)
	var dv: int = world.deco_at(t)
	if Data.deco_is_busch(dv):
		Sfx.play_at("rascheln", p, 0.7)
	elif dv != world.NO_DECO:
		Sfx.play_at("chop" if Data.deco_is_tree(dv) else "mine_stone", p, 0.9)
	elif world.resource_type(t) != 0:
		var rt: int = world.resource_type(t)
		Sfx.play_at("mine_stone" if rt == Data.RES_STONE or rt == Data.RES_COAL else "mine_ore", p, 0.9)


## Schritte je nach Untergrund
func _step_sound() -> void:
	var t := Vector2i(floori(player_pos.x / T), floori(player_pos.y / T))
	var g: Vector4 = world.ground_at(t.x, t.y)
	var kind := "step_grass"
	if world.bau.belegt(t) or (foot_y > world.height_at(player_pos / T) + 0.1 and not world.bau.list.is_empty()):
		kind = "step_cave"             # Beton und Blech
	elif world.in_hoehle(player_pos / T):
		kind = "step_cave"
	elif world.biome_at(t) == 2 and world.building_at(t) == null:
		kind = "step_snow"
	elif world.biome_at(t) == 4 and world.building_at(t) == null and g.w < 0.5:
		kind = "step_leaves"
	elif world.resource_type(t) != 0 or g.w > 0.5:
		kind = "step_gravel"
	elif g.z > 0.5 or world.wet(t.x, t.y) > 0.24:
		kind = "step_sand"
	elif world.building_at(t) != null:
		kind = "step_gravel"
	Sfx.play(kind, 0.8, 0.1, 0.05)


## Maschinen- und Umgebungsgeräusche rund um die Kamera
var _snd_t := 0.0
var _snd_cave := 0.0
const LOOP_OF := {"furnace": "loop_furnace", "electric_furnace": "loop_furnace", "electric_furnace_2": "loop_furnace", "burner_drill": "loop_burner_drill", "electric_drill_2": "loop_electric_drill", "electric_drill": "loop_electric_drill",
	"assembler": "loop_assembler", "assembler_2": "loop_assembler", "assembler_3": "loop_assembler", "generator": "loop_generator", "wind_turbine": "loop_wind_turbine", "lab": "loop_lab",
	"boiler": "loop_furnace", "steam_engine": "loop_steam", "nuclear_reactor": "loop_steam", "steam_turbine": "loop_generator", "offshore_pump": "loop_pump", "pumpjack": "loop_pump",
	"oil_refinery": "loop_chem", "chemical_plant": "loop_chem", "centrifuge": "loop_centrifuge",
	"shredder": "loop_shredder", "bale_press": "loop_assembler", "recycler": "loop_shredder", "fermenter": "loop_chem", "bio_plant": "loop_furnace", "greenhouse": "loop_pump",
	"field": "loop_pump", "nursery": "loop_pump", "water_works": "loop_pump", "air_works": "loop_wind_turbine", "weather_tower": "loop_electric"}


func _update_sound(delta: float) -> void:
	Sfx.listener = view_center
	Sfx.hear_range = 420.0 + view.dist * T * 0.55
	_snd_t -= delta
	if _snd_t > 0.0:
		return
	_snd_t = 0.25
	if paused:
		Sfx.stop_loops()
		return
	var day: float = world.daylight()
	Sfx.set_loop("loop_engine", 0.0)
	var wk: float = world.hz.weather_k
	var cave: bool = world.in_hoehle(player_pos / T)
	_snd_cave = move_toward(_snd_cave, 1.0 if cave else 0.0, 0.2)
	var outd := 1.0 - _snd_cave * 0.94
	Sfx.set_loop("amb_cave", _snd_cave * 0.8)
	Sfx.set_loop("amb_wind", (0.30 + 0.25 * view.atm.bio.x) * outd)
	Sfx.set_loop("loop_electric", 0.7 if riding and fahrzeug == "rover" else 0.0)
	Sfx.set_loop("loop_tube", 0.25 + 0.75 * float(tube["v"]) / TUBE_V if not tube.is_empty() else 0.0)
	Sfx.set_loop("amb_rain", wk * 0.8 * outd if world.hz.weather in ["storm", "rain"] and view.atm.bio.y < 0.5 else 0.0)
	Sfx.set_loop("amb_storm", wk * 0.8 * outd if world.hz.weather == "sandstorm" else 0.0)
	var bio: Vector4 = view.atm.bio
	var green := clampf(1.0 - bio.x - bio.y - bio.z - bio.w, 0.0, 1.0)
	Sfx.set_loop("amb_birds", day * 0.55 * (1.0 - wk) * outd * green)
	Sfx.set_loop("amb_night", (1.0 - day) * 0.5 * outd * maxf(green, bio.w * 0.6))
	Sfx.set_loop("amb_ice", bio.y * 0.65 * outd)
	Sfx.set_loop("amb_lava", bio.z * 0.65 * outd)
	Sfx.set_loop("amb_shroom", bio.w * 0.6 * outd)
	var lv := {}
	var belts := 0.0
	var netz_n := 0
	var netz_an := 0
	var r := Sfx.hear_range
	for b in world.buildings:
		var d: float = b.center_px().distance_to(view_center)
		if d > r:
			continue
		var w := pow(1.0 - d / r, 2.0)
		if b.power_kw > 0.0 and b.network >= 0:
			netz_n += 1
			netz_an += int(world.power.versorgung(b) > 0.3)
		if Data.is_belt(b.type):
			if not b.items.is_empty():
				belts += w
			continue
		var ln: String = LOOP_OF.get(b.type, "")
		if ln != "" and (b.working or b.type == "wind_turbine"):
			lv[ln] = float(lv.get(ln, 0.0)) + w
	_strom_laut(netz_n, netz_an)
	var bd := 0.0
	for h in world.zentralen:
		for f in h.fluege:
			var dd: float = ((h.ort(f)[0] as Vector2) * T).distance_to(view_center)
			if dd < r:
				bd += pow(1.0 - dd / r, 2.0) * 0.7
	# Fahrzeuge: Drohnen surren, LKW brummen, Züge rauschen
	var engine := 0.0
	var tubel := 0.0
	for f in world.fern.fz:
		if f["z"] != "faehrt" or float(f["v"]) < 0.3 and f["art"] != "drohne":
			continue
		var d: float = (world.fern.ort(f) * T).distance_to(view_center)
		if d < r:
			var w := pow(1.0 - d / r, 2.0)
			match f["art"]:
				"drohne": bd += w * 0.8
				"lkw": engine += w * 0.7
				"zug": tubel += w * 0.8 * clampf(float(f["v"]) / 8.0, 0.0, 1.0)
	Sfx.set_loop("loop_drohne", minf(0.8, bd))
	Sfx.set_loop("loop_engine", minf(0.8, engine))
	if tube.is_empty():
		Sfx.set_loop("loop_tube", minf(0.7, tubel))
	for e in world.fern.neue:
		Sfx.play_at("hatch" if e[0].ends_with("zug") else "deliver", e[1], 0.35, 0.06)
	world.fern.neue.clear()
	var seen := {}
	for ln in LOOP_OF.values():
		if seen.has(ln):
			continue
		seen[ln] = true
		Sfx.set_loop(ln, minf(1.0, float(lv.get(ln, 0.0)) * 0.7))
	Sfx.set_loop("loop_belt", minf(0.8, belts * 0.08))
	var fire := 0.0
	if ship != null and not ship.launching:
		var d2: float = ship.center_px().distance_to(view_center)
		fire = (1.0 - ship.progress_frac()) * clampf(1.0 - d2 / r, 0.0, 1.0) * 0.7
	Sfx.set_loop("loop_fire", fire)


var _netz_war := -1.0          # Anteil versorgter Maschinen in Hörweite beim letzten Mal
var _netz_ort := Vector2.ZERO
var _netz_n := 0


## Fällt ringsum der Strom aus, laufen die Maschinen hörbar aus; kommt er wieder, laufen sie an
func _strom_laut(n: int, an: int) -> void:
	var k: float = float(an) / n if n > 0 else -1.0
	if n > 0 and _netz_war >= 0.0 and _netz_ort.distance_to(view_center) < 5.0 * T and absi(n - _netz_n) <= 2:
		if _netz_war > 0.6 and k < 0.25:
			Sfx.play("strom_aus", 0.75, 0.0, 6.0)
		elif _netz_war < 0.25 and k > 0.6:
			Sfx.play("strom_an", 0.7, 0.0, 6.0)
	_netz_war = k
	_netz_n = n
	_netz_ort = view_center


## Taste F halten: Gegenstände von Förderbändern rund um die Spielfigur aufheben
var _pick_t := 0.0
var _pick_sum := {}
var _pick_msg_t := 0.0


func _pickup_from_belts(delta: float) -> void:
	_pick_msg_t -= delta
	if not _pick_sum.is_empty() and _pick_msg_t <= 0.0:
		var parts := []
		for k in _pick_sum:
			parts.append("+%d %s" % [_pick_sum[k], Data.item_name(k)])
		ui.toast("  ".join(parts), Color(0.85, 1.0, 0.85))
		_pick_sum = {}
	if not Eingabe.aktiv("aufheben") or ui.blocks_input() or paused or outro:
		_pick_t = 0.0
		return
	_pick_t -= delta
	if _pick_t > 0.0:
		return
	_pick_t = 0.06
	var pt := player_pos / T
	var c := Vector2i(floori(pt.x), floori(pt.y))
	var best = null
	var best_d := INF
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			var b = world.gebaeude_bei(c + Vector2i(dx, dy), foot_y)
			if b == null or not Data.is_belt(b.type) or b.items.is_empty():
				continue
			var d: float = (b.center_px() / T).distance_to(pt)
			if d < 1.9 and d < best_d:
				best_d = d
				best = b
	if best == null:
		return
	Net.request("pickup", [best.pos.x, best.pos.y, 2])
	if _pick_msg_t <= 0.0:
		_pick_msg_t = 0.6


func _count_mined(item: String, n: int) -> void:
	if item != mine_item:
		mine_item = item
		mine_count = 0
	mine_count += n
	mine_idle = 0.0


## Text & Symbol über dem Abbau-Balken
func _mine_info(t: Vector2i) -> Array:
	var b = world.building_at(t)
	if b != null:
		if b.type == "container" and b.ebenen() > 1:
			return ["Obersten Container abbauen (Ebene %d)" % b.ebenen(), b.type]
		return ["%s abbauen" % Data.item_name(b.type), b.type]
	var dv: int = world.deco_at(t)
	if dv != world.NO_DECO:
		var ert: Dictionary = Data.deco_yield(dv)
		var it: String = ert.keys()[0]
		var nm := "Baum fällen" if Data.deco_is_tree(dv) else ("%s schneiden" % Data.deco_name(dv) if Data.deco_is_busch(dv) else "Felsen zerschlagen")
		if mine_item == it and mine_count > 0:
			return ["%s  ·  %s +%d" % [nm, Data.item_name(it), mine_count], it]
		return ["%s  →  %s" % [nm, Data.item_name(it)], it]
	var rt: int = world.resource_type(t)
	if rt != 0:
		var it: String = Data.RES_ITEM[rt]
		var n := mine_count if mine_item == it else 0
		return ["%s  +%d   (%d übrig)" % [Data.item_name(it), n, world.resource_amount(t)], it]
	return ["", ""]


# ======================================================================
# Eingabe & Kamera
# ======================================================================
## Darstellungs-Position: zwischen den Physik-Schritten interpoliert, damit die
## Figur bei hohen Bildraten nicht ruckelt / doppelt erscheint
func player_vis() -> Vector2:
	return player_prev.lerp(player_pos, Engine.get_physics_interpolation_fraction())


func walk_vis() -> float:
	return lerpf(walk_prev, walk_anim, Engine.get_physics_interpolation_fraction())


func _process(delta: float) -> void:
	if not bereit:
		return
	_update_sound(delta)
	Spur.puls(self)
	zoom = lerpf(zoom, zoom_target, minf(1.0, delta * 12.0))
	var target := player_vis()
	if outro and ship != null:
		target = ship.center_px() + ship.camera_offset()
		outro_t += delta
		if outro_t > 7.5 and not ui.victory_visible():
			ui.show_victory()
	if landet_noch():
		target = ship.center_px() + Vector2(0, T)
		if ship.landet > ship.LANDUNG - 0.2:
			landung_ende()
			target = player_vis()
			view_center = target
	view_center = view_center.lerp(target, minf(1.0, delta * 8.0))
	var gh: float = foot_vis()
	_view_h = gh if absf(gh - _view_h) > 3.0 else lerpf(_view_h, gh, minf(1.0, get_process_delta_time() * 5.0))
	view.target = Vector3(view_center.x / T, 0.4 + _view_h, view_center.y / T)
	if outro and ship != null:
		view.target = ship.model_pos()
	view.dist = 39.0 / zoom if not view.fp else 30.0
	_update_fp_mouse()
	view.update(delta)
	if landet_noch():
		_landung(delta)
	elif world.heimat != null:
		_arche_film(delta)
		_planet_titel()
	_update_diag(delta)
	_overlay()
	ui.jet_anzeige()
	if not paused and not outro:
		_wunsch_update(delta)
		erfolge.update(delta)
		bau.update(delta)
		planer.update(delta)
		kabel.update(delta)
	ui.bau_leiste.auffrischen()
	var mp: Vector2 = mouse_world()
	hover_tile = kachel_bei(mp)
	if selected == "" and not bau.an() and not planer.an() and (view.fp or Eingabe.ziel.x < 0.0) and not Eingabe.ueber_ui(get_viewport()):
		var gt: Variant = view.gebaeude_an(mp, hover_tile)
		if gt != null:
			hover_tile = gt
	if lmb and selected != "" and not _tank_zug and not paused and hover_tile != last_place:
		_place_drag(_ghost_pos())
	elif lmb and _stil_zug and not paused:
		planer.gib_stil(world.building_at(hover_tile), true)
	elif lmb and _tank_zug and not paused:
		nachfuellen(world.building_at(hover_tile), true)


# ---------------------------------------------------------------- Nachfüllen: Strg + Klick, auch über mehrere Gebäude gezogen
const NACHFUELLEN := ["coal", "bio_brick", "mulch", "leaves", "wood", "solid_fuel", "glow_spore"]      # in dieser Reihenfolge
var _tank_zug := false
var _tank_schon := {}                # Gebäude, über die in diesem Zug schon gefahren wurde
var _tank_summe := {}
var _tank_zahl := 0


## Was dieses Gebäude verfeuert oder verschießt: [Vorrat, Höchstmenge, mögliche Teile], leer = nichts zum Nachfüllen
func tank(b) -> Array:
	if b == null:
		return []
	if b.type in ["gun_turret", "missile_turret"]:
		return [b.ammo, b.AMMO_MAX, ["rocket"] if b.type == "missile_turret" else ["ammo"]]
	if Data.buildings[b.type].has("fuel_kw") or b.type in ["generator", "boiler", "bio_plant"]:
		return [b.fuel, b.fuel_max, NACHFUELLEN]
	return []


func nachfuellen(b, zug := false) -> void:
	if b == null or (zug and _tank_schon.has(b)):
		return
	var t := tank(b)
	if t.is_empty():
		return
	_tank_schon[b] = true
	if not in_reach(b.center_px(), BUILD_REACH + maxf(b.size.x, b.size.y) * 0.5):
		_tank_schon.erase(b)                  # näher dran klappt es noch im selben Zug
		if not zug:
			ui.reach_hint()
		return
	var da: int = t[0]
	# erst halb voll, damit der Vorrat für viele Gebäude reicht; der nächste Klick macht ganz voll
	var halb: int = maxi(5, int(t[1]) / 2)
	var bis: int = halb if da < halb else int(t[1])
	if da >= int(t[1]):
		if not zug:
			ui.toast("%s ist schon voll" % Data.item_name(b.type))
		return
	for item in t[2]:
		var n := mini(mini(bis, int(t[1])) - da, world.inv_count(item))
		if n > 0 and b.accepts(item):
			Net.request("insert", [b.pos.x, b.pos.y, item, n, -1])
			return
	if not zug:
		var was := "Munition" if b.type == "gun_turret" else "Raketen" if b.type == "missile_turret" else (Data.item_name(b.fuel_item) if da > 0 else "Kohle")
		ui.toast("Kein Nachschub dabei: %s braucht %s" % [Data.item_name(b.type), was], Color(1, 0.7, 0.4))
		Sfx.play("error", 0.5, 0.0, 0.25)


func _tank_beginnt(b) -> void:
	_tank_zug = true
	_tank_schon = {}
	_tank_summe = {}
	_tank_zahl = 0
	nachfuellen(b)


func _input(event: InputEvent) -> void:
	if not bereit:
		return
	if _ankunft != null and not paused:
		_ankunft.eingabe(event)
		if not event is InputEventMouseMotion:
			get_viewport().set_input_as_handled()
		return
	if landet_noch() and not paused and _landebild != null:
		_landebild.eingabe(event)
		if not event is InputEventMouseMotion:
			get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and not event.pressed:
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				lmb = false
				_stil_zug = false
				_tank_zug = false
				kabel.maus(MOUSE_BUTTON_LEFT, false)
				planer.maus(MOUSE_BUTTON_LEFT, false)
				last_belt_pos = Vector2i(-9999, -9999)
				last_place = Vector2i(-9999, -9999)
				bau.maus(MOUSE_BUTTON_LEFT, false)
			MOUSE_BUTTON_RIGHT:
				rmb = false
				mine_progress = 0.0
				planer.maus(MOUSE_BUTTON_RIGHT, false)
				bau.maus(MOUSE_BUTTON_RIGHT, false)
			MOUSE_BUTTON_MIDDLE:
				mmb = false
	if event is InputEventMouseMotion and view.fp and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		view.fp_look(event.relative)
		if moving == false:
			facing = Vector2(-sin(view.yaw), -cos(view.yaw)).angle()
		return
	if event is InputEventMouseMotion and mmb:
		view.tilt_target = clampf(view.tilt_target - event.relative.y * 0.25, MIN_TILT, MAX_TILT)
		view.yaw -= event.relative.x * 0.006
		view.yaw_target = view.yaw


func _unhandled_input(event: InputEvent) -> void:
	if not bereit or (foto != null and foto.an):
		return
	if event is InputEventKey and console != null and console.is_open():
		return
	if event is InputEventMouseButton and event.pressed:
		if paused or outro:
			return
		planer.neue_gruppe()
		if kabel.maus(event.button_index, true) or planer.maus(event.button_index, true) or bau.maus(event.button_index, true):
			return
		# Mausrad über einem Fenster/einer Liste: nicht zoomen (auch wenn die Liste am Ende ist)
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and get_viewport().gui_get_hovered_control() != null:
			return
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP when view.fp:
				_cycle_hotbar(-1)
			MOUSE_BUTTON_WHEEL_DOWN when view.fp:
				_cycle_hotbar(1)
			MOUSE_BUTTON_WHEEL_UP:
				zoom_target = clampf(zoom_target * (1.0 + 0.15 * Settings.zoom_speed), 0.35, 4.0)
			MOUSE_BUTTON_WHEEL_DOWN:
				zoom_target = clampf(zoom_target / (1.0 + 0.15 * Settings.zoom_speed), 0.35, 4.0)
			MOUSE_BUTTON_MIDDLE:
				mmb = true
			MOUSE_BUTTON_LEFT:
				lmb = true
				if (event.ctrl_pressed or event.meta_pressed) and link_from == null and not tank(world.building_at(hover_tile)).is_empty():
					_tank_beginnt(world.building_at(hover_tile))
				elif weapon != "" and selected == "":
					pass
				elif selected == "" and link_from == null and event.shift_pressed and not planer.stil.is_empty() and world.building_at(hover_tile) != null:
					_stil_zug = true
					planer.gib_stil(world.building_at(hover_tile))
				elif selected != "":
					last_place = Vector2i(-9999, -9999)
					_place_drag(_ghost_pos())
				else:
					var b = world.building_at(hover_tile)
					if link_from != null:
						_finish_link(b)
						return
					var feat: Array = world.hz.feature_at(hover_tile)
					if b != null:
						if in_reach(b.center_px(), BUILD_REACH + max(b.size.x, b.size.y) * 0.5):
							ui.open_building(b)
						else:
							ui.reach_hint()
					elif feat.is_empty() and _schild_klick():
						pass
					elif feat.is_empty() and _tier_klick():
						pass
					elif not feat.is_empty() and feat[0] == "wreck":
						var wp: Vector2i = feat[1]
						if in_reach(Vector2(wp * T) + Vector2(T, T), BUILD_REACH + 1.0):
							Net.request("loot", [wp.x, wp.y])
						else:
							ui.reach_hint()
					else:
						ui.close_building()
			MOUSE_BUTTON_RIGHT:
				if link_from != null:
					link_from = null
					ui.toast("Verbinden abgebrochen")
					return
				if event.shift_pressed and selected == "" and world.building_at(hover_tile) != null:
					planer.merke_stil(world.building_at(hover_tile))
					return
				if world.building_at(hover_tile) == null:
					var gp: Variant = planer.geist_an(hover_tile)
					if gp != null:
						Net.request("geist_weg", [[[gp.x, gp.y]]])
						Sfx.play("remove", 0.6)
						return
				rmb = true
				mine_progress = 0.0
				mine_tile = hover_tile
	elif event is InputEventKey and event.pressed and not event.echo:
		var k: int = Eingabe.kanon(event)
		if ui.map_win.visible and not k in [KEY_ESCAPE, KEY_M]:
			if ui.map_win.key(event):
				get_viewport().set_input_as_handled()
			return
		if k == KEY_ESCAPE:
			if outro:
				return
			if link_from != null:
				link_from = null
				ui.toast("Verbinden abgebrochen")
				return
			if kabel.an():
				kabel.zurueck()
				return
			if planer.an():
				planer.aus()
				Sfx.play("ui_close", 0.6)
				return
			if bau.an():
				bau.aus()
				Sfx.play("ui_close", 0.6)
				return
			if selected != "":
				selected = ""
			elif not ui.close_windows():
				toggle_menu()
			return
		if paused or outro:
			return
		planer.neue_gruppe()
		if kabel.taste(k, event) or planer.taste(k, event) or bau.taste(k, event):
			return
		match k:
			KEY_F2:
				ui.toggle_plaene()
			KEY_F4:
				ui.toggle_fern()
			KEY_F3:
				ui.toggle_buch()
			KEY_F6:
				ui.toggle_logbuch()
			KEY_F7:
				ui.toggle_erfolge()
			KEY_F10:
				ui.toggle_heimat()
			KEY_F8:
				foto.umschalten()
			KEY_Q when not view.fp:
				view.rotate_view(-1)
				Sfx.play("rotate", 0.6)
			KEY_E when not view.fp:
				view.rotate_view(1)
				Sfx.play("rotate", 0.6)
			KEY_Q, KEY_E:
				pass
			KEY_R:
				if selected == "" and greifarm_drehen(3 if event.shift_pressed else 1):
					return
				if _stapel() != null:
					stapel_gleich = not stapel_gleich
				elif selected in Data.VERTICALS and VertikalBand.an_oeffnung(world, hover_tile):
					rot = (_ghost_dir() + 2) % 4          # vor einer Öffnung gibt es nur hin oder weg
				else:
					rot = (rot + (3 if event.shift_pressed else 1)) % 4
				Sfx.play("rotate")
			KEY_PAGEUP, KEY_PAGEDOWN:
				ebene_wechsel(1 if k == KEY_PAGEUP else -1)
			KEY_P:
				planer.aus()
				kabel.aus()
				if selected != "":
					selected = ""
				else:
					var b = world.building_at(hover_tile)
					if b != null and not b.type in Data.UNANTASTBAR:
						selected = b.type
						rot = b.dir
						stil_typ = b.type
						stil_s = b.alles_einstellung()
						if world.inv_count(b.type) <= 0:
							ui.toast("Keine %s im Inventar – [Umschalt] + Klick merkt den Platz vor" % Data.item_name(b.type), Color(1, 0.8, 0.5))
			KEY_TAB, KEY_I:
				ui.toggle_inventory()
			KEY_F1:
				ui.show_help(not ui.help_visible())
			KEY_M:
				if event.shift_pressed:
					ui.toggle_minimap()
				else:
					ui.toggle_map()
			KEY_T:
				ui.toggle_research()
			KEY_G:
				ui.toggle_stats()
			KEY_B:
				toggle_rover()
			KEY_U:
				cycle_weapon()
			KEY_K:
				_toggle_marker(world.unten(hover_tile))
			KEY_N:
				Net.send_ping(mitte_px(hover_tile))
			KEY_L:
				ui.toggle_tasks()
			KEY_O:
				ui.toggle_problems()
			KEY_J:
				survey_command()
			KEY_H:
				tier_taste()
			KEY_V:
				if event.shift_pressed and not view.fp:
					view.tilt_target = 45.0 if view.tilt_target < 20.0 else 0.0
				else:
					toggle_first_person()
			KEY_HOME:
				view.yaw_target = 0.0
			KEY_X:
				view.bv.modus = (view.bv.modus + 1) % 3
				Sfx.play("ui_click", 0.7)
				ui.toast(view.bv.modus_text(), Color(0.8, 0.9, 1.0))
			KEY_Y, KEY_Z:
				ui.toggle_bau()
			KEY_ENTER, KEY_KP_ENTER:
				if Net.is_multi():
					ui.open_chat()
			KEY_F5:
				save_game()
			KEY_F9:
				load_game()
			_:
				if k >= KEY_0 and k <= KEY_9:
					var idx := (k - KEY_1) if k != KEY_0 else 9
					if idx < world.hotbar_size() and world.hotbar[idx] != "":
						select_item(world.hotbar[idx])


## Schild angeklickt: Beschriftung ändern
func _schild_klick() -> bool:
	if world.bau.list.is_empty():
		return false
	var h: Dictionary = bau.zeigen()
	if h.is_empty() or not bau.Teile.get_teil(h["p"]["k"]).has("schrift") or world.bau.center_of(h["p"]).distance_to(player_pos / T) > 12.0:
		return false
	ui.schild_text(h["p"])
	return true


## Handwaffe ziehen / wegstecken
func draw_weapon(id: String) -> void:
	if id == "" or weapon == id:
		if weapon != "":
			ui.toast("%s weggesteckt" % Data.item_name(weapon), Color(0.8, 0.9, 1.0))
		weapon = ""
		return
	if world.inv_count(id) <= 0:
		ui.toast("Keine %s im Inventar – im Handwerk [Tab] herstellen" % Data.item_name(id), Color(1, 0.7, 0.4))
		return
	weapon = id
	selected = ""
	kabel.aus()
	if bau.an():
		bau.aus()
	_wpn_cd = 0.25
	Sfx.play("pickup", 0.7, 0.05)
	ui.toast("%s gezogen – Linksklick (halten) feuert · [U] wechselt/steckt weg · %s" % [Data.item_name(id), munition_text(id)], Color(1.0, 0.85, 0.5))


## U: der Reihe nach durch alle Waffen im Gepäck, dann wegstecken
func cycle_weapon() -> void:
	var order: Array = [""] + Data.WEAPONS.keys()
	var i := order.find(weapon)
	for k in range(1, order.size() + 1):
		var id: String = order[(i + k) % order.size()]
		if id == "" or world.inv_count(id) > 0:
			if id == "":
				draw_weapon("")
			else:
				draw_weapon(id)
			return


# ---------------- Wunschliste: das bringen Drohnen von selbst ----------------
var foto = null               # Fotomodus [F8]
var erfolge = null            # Erfolge [F7]
const WUNSCH_DATEI := "user://wuensche.json"
const WUNSCH_MAX := 8
var wuensche := {}             # Gegenstand -> gewünschte Menge im Inventar
var _wunsch_t := 0.0
var _lieferungen: Array = []
var _wunsch_welt := -1


func _wunsch_laden() -> void:
	_wunsch_welt = world.seed_value
	wuensche = {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(WUNSCH_DATEI)) if FileAccess.file_exists(WUNSCH_DATEI) else null
	if d is Dictionary and d.get(str(_wunsch_welt)) is Dictionary:
		for k in d[str(_wunsch_welt)]:
			if Data.items.has(str(k)):
				wuensche[str(k)] = clampi(int(d[str(_wunsch_welt)][k]), 1, 1000)


func _wunsch_sichern() -> void:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(WUNSCH_DATEI)) if FileAccess.file_exists(WUNSCH_DATEI) else {}
	if not d is Dictionary:
		d = {}
	d[str(_wunsch_welt)] = wuensche
	var f := FileAccess.open(WUNSCH_DATEI, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(d))


## Zeilen für das Fenster der Drohnenzentrale
func wunsch_regler() -> Array:
	var l := [{"t": "\nWunschliste: Das bringen dir die Drohnen, sobald du weniger dabeihast."}]
	var ks: Array = wuensche.keys()
	for i in mini(ks.size() + 1, WUNSCH_MAX):
		var k: String = ks[i] if i < ks.size() else ""
		l.append({"t": "%d. Wunsch" % (i + 1), "k": "wunsch%d" % i, "teil": k, "leer": "klicken und wählen", "lokal": func(w):
			var neu := {}
			for j in ks.size():
				if j != i:
					neu[ks[j]] = wuensche[ks[j]]
				elif str(w) != "":
					neu[str(w)] = wuensche[ks[j]]
			if i >= ks.size() and str(w) != "" and not neu.has(str(w)):
				neu[str(w)] = 50
			wuensche = neu
			_wunsch_sichern()})
		if k != "":
			l.append({"t": "Menge", "k": "menge%d" % i, "zahl": int(wuensche[k]), "min": 1, "max": 1000, "um": 5, "lokal": func(w):
				wuensche[k] = int(w)
				_wunsch_sichern()})
	return l


func _wunsch_update(dt: float) -> void:
	if not _lieferungen.is_empty():
		_lieferungen_buchen()
	_wunsch_t -= dt
	if _wunsch_t > 0.0 or world.zentralen.is_empty():
		return
	_wunsch_t = 1.0
	if _wunsch_welt != world.seed_value:
		_wunsch_laden()
	if wuensche.is_empty():
		return
	var me := player_pos / T
	var ich: int = Net.my_id() if Net.is_multi() else 1
	var frei := []
	var unterwegs := {}
	for h in world.zentralen:
		for f in h.fluege:
			if f["a"] == "bring" and int(f["x"]) == ich and not f["da"]:
				for i in f["i"]:
					unterwegs[i] = int(unterwegs.get(i, 0)) + int(f["i"][i])
		if h.liefern and h.power_sat > 0.3 and h.daheim() > 0 and h.in_reichweite(me):
			frei.append(h)
	if frei.is_empty():
		return
	for k in wuensche:
		var fehlt: int = int(wuensche[k]) - world.inv_count(k) - int(unterwegs.get(k, 0))
		if fehlt <= 0 or (fehlt < 5 and fehlt < int(wuensche[k]) / 4):
			continue
		for h in frei:
			var b = h.finde({k: 1}, me)
			if b != null:
				Net.request("bring", [h.pos.x, h.pos.y, b.pos.x, b.pos.y, k, mini(fehlt, h.TRAGLAST), ich, me.x, me.y])
				return


## Eine Drohne ist mit einer Lieferung da; falsch, wenn sie nicht mir gilt und niemand sonst sie nimmt
func on_lieferung(f: Dictionary) -> bool:
	if int(f["x"]) != (Net.my_id() if Net.is_multi() else 1):
		return true
	_lieferungen.append(f["i"].duplicate())        # im Mehrspieler setzt Net das Inventar nach dem Ereignis zurück: erst danach einbuchen
	return true


func _lieferungen_buchen() -> void:
	var s := []
	for d in _lieferungen:
		for i in d:
			world.inv_add(i, int(d[i]))
			s.append("%d × %s" % [int(d[i]), Data.item_name(i)])
	_lieferungen.clear()
	if not s.is_empty():
		Sfx.play("pickup", 0.8, 0.05)
		ui.toast("Lieferung: " + ", ".join(s), Color(0.7, 0.95, 1.0))


## Womit diese Waffe schießt: Titanmunition geht vor
func _munition(w: Dictionary) -> String:
	var m: String = w.get("mun", "")
	return "titan_ammo" if m == "ammo" and world.inv_count("titan_ammo") > 0 else m


var akku := {}                 # Ladung der Energiewaffen


func akku_stand(id: String) -> float:
	return float(akku.get(id, Data.WEAPONS[id].get("akku", 0)))


## „24 Schuss“ oder „Akku 80 %“
func munition_text(id: String) -> String:
	var w: Dictionary = Data.WEAPONS[id]
	if w.has("akku"):
		return "Akku %d %%" % int(100.0 * akku_stand(id) / float(w["akku"]))
	return "%s: %d" % [Data.item_name(w["mun"]), world.inv_count(w["mun"]) + (world.inv_count("titan_ammo") if w["mun"] == "ammo" else 0)]


var _weit_hint_t := 0.0


func _fire_weapon() -> void:
	if _wpn_cd > 0.0:
		return
	var w: Dictionary = Data.WEAPONS[weapon]
	var mun := _munition(w)
	var leer: bool = akku_stand(weapon) < 1.0 if w.has("akku") else world.inv_count(mun) <= 0
	if leer:
		_wpn_cd = 0.35
		Sfx.play("error", 0.5, 0.05)
		if _ammo_hint_t <= 0.0:
			_ammo_hint_t = 3.0
			ui.toast("Der Akku lädt noch" if w.has("akku") else "Keine %s – im Handwerk [Tab] herstellen" % ("Raketen" if mun == "rocket" else "Munition"), Color(1, 0.6, 0.4))
		return
	if w.has("akku"):
		akku[weapon] = akku_stand(weapon) - 1.0
	_wpn_cd = float(w["cd"])
	var rng: float = float(w["range"]) * T
	var muzzle := player_pos
	var aim: Vector2 = mouse_world()
	var dir: Vector2
	if view.fp:
		dir = Vector2(-sin(view.yaw), -cos(view.yaw))
	else:
		dir = aim - muzzle
		if dir.length() < 4.0:
			dir = Vector2.from_angle(facing)
		dir = dir.normalized()
		# Zielhilfe: Kreatur direkt unter dem Mauszeiger anvisieren
		var near: Dictionary = world.hz.nearest_enemy(aim, T * 1.3, false)
		if not near.is_empty() and (near["pos"] as Vector2).distance_to(muzzle) <= rng:
			dir = ((near["pos"] as Vector2) - muzzle).normalized()
	facing = dir.angle()
	var y0: float = 0.6 if view.fp else 0.66
	var dmg: float = float(w["dmg"]) * damage_mult() * (1.8 if mun == "titan_ammo" else 1.0)
	var treffer := []
	var rakete := []
	for i in int(w.get("kugeln", 1)):
		var d := dir.rotated(randf_range(-1.0, 1.0) * float(w["spread"]))
		var hit := _ray_enemy(muzzle, d, rng)
		var end: Vector2 = muzzle + d * rng
		if not hit.is_empty():
			end = hit["pos"]
		elif not view.fp and aim.distance_to(muzzle) < rng:
			end = muzzle + d * maxf(aim.distance_to(muzzle), T * 2.0)
		if w.has("radius"):
			rakete = [muzzle.x, muzzle.y, end.x, end.y, float(w["radius"]), dmg]
			view.hv.rakete(muzzle + d * T * 0.6, end, y0)
			continue
		if not hit.is_empty():
			treffer.append(["c", int(hit["id"]), dmg] if hit["kind"] == "creature" else ["n", hit["id"].x, hit["id"].y, dmg])
		view.fx_shot(muzzle + d * T * 0.6, end, w.has("akku"), y0)
	Net.request("schuss", [mun, treffer, rakete])
	if treffer.is_empty() and not view.fp and _weit_hint_t <= 0.0 and aim.distance_to(muzzle) > rng:
		var f: Array = world.hz.feature_at(Vector2i((aim / T).floor()))
		if not f.is_empty() and f[0] == "nest":
			_weit_hint_t = 4.0
			ui.toast("Zu weit weg – %s reicht %d Felder weit. Geh näher an das Nest heran." % [Data.item_name(weapon), int(w["range"])], Color(1, 0.75, 0.4))
	weapon_kick = 1.0
	Eingabe.ruckeln(0.35, (0.55 if weapon == "pistol" else 0.35) + float(w.get("kraft", 0.0)) * 0.4, 0.07 + 0.08 * float(w.get("kraft", 0.0)))
	Sfx.play({"laser_rifle": "lasergewehr", "rocket_launcher": "rakete", "shotgun": "schrot"}.get(weapon, "shot"), {"pistol": 0.55, "shotgun": 0.9, "rocket_launcher": 1.0}.get(weapon, 0.45), 0.12)


## Erster Gegner entlang der Schusslinie (Kreaturen ~0,9 Felder, Nester ~1,7 Felder Radius)
func _ray_enemy(from: Vector2, dir: Vector2, rng: float) -> Dictionary:
	var best := {}
	var bt := rng
	for cr in world.hz.creatures:
		var rel: Vector2 = (cr["pos"] as Vector2) - from
		var t := rel.dot(dir)
		if t < 0.0 or t > bt:
			continue
		if (rel - dir * t).length() <= T * (0.9 + float(world.hz.CREATURE[cr["kind"]].get("dick", 0.0)) * 0.5):
			bt = t
			best = {"kind": "creature", "id": cr["id"], "pos": cr["pos"]}
	for p in world.hz.nests:
		var np := Vector2(p) * T + Vector2(48, 48)
		var rel2 := np - from
		var t2 := rel2.dot(dir)
		if t2 < 0.0 or t2 - T * 1.5 > bt:          # der Rand zählt, nicht die Mitte
			continue
		if (rel2 - dir * t2).length() <= T * 1.7:
			bt = minf(bt, t2)
			best = {"kind": "nest", "id": p, "pos": from + dir * maxf(0.0, t2 - T)}
	return best


## Ego-Ansicht ein/aus (Taste V)
func toggle_first_person() -> void:
	Spur.z("Ich-Ansicht %s" % ("aus" if view.fp else "an"))
	if not view.fp:
		ui.close_windows()           # ein offenes Fenster hielte den Mauszeiger fest, umsehen ginge erst nach dem Schließen
	view.set_fp(not view.fp)
	if view.fp:
		ui.toast("Ich-Ansicht – Maus schaut · Linksklick bauen/öffnen · Rechtsklick abbauen · [V] zurück", Color(0.8, 0.9, 1.0))
	elif not Eingabe.pad:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	ui.set_crosshair(view.fp)


var _maus_soll := -1

func _update_fp_mouse() -> void:
	if not view.fp:
		return
	var want_cursor: bool = paused or outro or ui.pointer_needed()
	var mode := Input.MOUSE_MODE_HIDDEN if Eingabe.pad else (Input.MOUSE_MODE_VISIBLE if want_cursor else Input.MOUSE_MODE_CAPTURED)
	if Input.mouse_mode != mode:
		if _maus_soll != mode:
			Spur.z("Mauszeiger %s" % ("gefangen" if mode == Input.MOUSE_MODE_CAPTURED else "frei"))
		_maus_soll = mode
		Input.mouse_mode = mode
	ui.set_crosshair(not want_cursor)


func _cycle_hotbar(step: int) -> void:
	var n: int = world.hotbar_size()
	var cur := -1
	for i in n:
		if world.hotbar[i] != "" and world.hotbar[i] == selected:
			cur = i
	for k in n:
		cur = posmod(cur + step, n)
		if world.hotbar[cur] != "" and Data.is_building(world.hotbar[cur]):
			select_item(world.hotbar[cur])
			return


## Sonar-Roboter losschicken bzw. zurückrufen (Taste J oder AURORA-Fenster)
func survey_command() -> void:
	var sv = world.sv
	if sv.busy() < sv.bots.size():
		Net.request("bots_go", [])
		Sfx.play("ui_click")
	else:
		Net.request("bots_recall", [])


func select_item(id: String) -> void:
	if Data.WEAPONS.has(id):
		draw_weapon(id)
		return
	if id == "copper_cable":
		if kabel.an():
			kabel.aus()
		else:
			kabel.ein()
		return
	if not Data.is_building(id) or id in Data.UNANTASTBAR:
		return
	kabel.aus()
	bau.aus()
	planer.aus()
	stil_typ = ""
	if selected == id:
		selected = ""
	else:
		selected = id
		if world.inv_count(id) == 0:
			ui.toast("Keine %s im Inventar – im Handwerk [Tab] herstellen" % Data.item_name(id), Color(1, 0.7, 0.4))


## Containerstapel unter der Maus, auf den der nächste Container käme (sonst null)
func _stapel():
	return world.stapel_at(hover_tile) if selected == "container" else null


## Baurichtung. Auf einem Stapel steht der nächste Container von selbst andersherum: So liegt sein Eingang über dem
## Ausgang darunter, und ein Vertikalband verbindet beide. R dreht ihn. Vertikalbänder richten sich nach der Öffnung.
var stapel_gleich := false

func _ghost_dir() -> int:
	var st = _stapel()
	if st != null:
		return (st.aus_dir(st.ebenen() - 1) + (0 if stapel_gleich else 2)) % 4
	if selected in Data.VERTICALS:
		var hb = world.building_at(hover_tile)
		return hb.dir if hb != null and hb.type in Data.VERTICALS else VertikalBand.richtung(world, hover_tile, rot)
	return rot


func _ghost_pos() -> Vector2i:
	if selected == "":
		return hover_tile
	var st = _stapel()
	if st != null:
		return st.pos
	var s := Data.building_size(selected, rot)
	# über einem Gebäude gleicher Bauart rastet die Vorschau ein: so lässt es sich direkt aufrüsten
	var hb = world.building_at(hover_tile)
	if hb != null and hb.type != selected and Data.same_kind(hb.type, selected):
		return hb.pos
	if selected in Data.SCHACHT and hb == null:
		return Schacht.fuss(world, hover_tile)
	if selected == "road" and world.heimat != null:
		# rastet an der nächsten Straße ein; beim Ziehen bleibt es im Raster des ersten Stücks
		var o := hover_tile - Vector2i(1, 1)
		return world.heimat.strassen.raster(o, _str_letzte if lmb and last_place.x > -9000 and _str_letzte.x > -9000 else null)
	return hover_tile - Vector2i((s.x - 1) / 2, (s.y - 1) / 2)


var _str_letzte := Vector2i(-9999, -9999)      # zuletzt gelegtes Straßenstück beim Ziehen


## Straße ziehen: Stück für Stück bis zur Maus, erst die längere Richtung
func _strasse_zug(p: Vector2i, zieht: bool) -> void:
	if not zieht or _str_letzte.x < -9000:
		var da = world.building_at(p)
		_str_letzte = p if da != null and da.type == "road" and da.pos == p or _try_place("road", p, 0, true) else Vector2i(-9999, -9999)
		return
	for i in 40:
		var d := p - _str_letzte
		if d == Vector2i.ZERO:
			return
		var s := Vector2i(signi(d.x) * 3, 0) if absi(d.x) >= absi(d.y) else Vector2i(0, signi(d.y) * 3)
		var q := _str_letzte + s
		var da = world.building_at(q)
		if not (da != null and da.type == "road" and da.pos == q) and not _try_place("road", q, 0, i == 0):
			return
		_str_letzte = q


func _place_drag(p: Vector2i) -> void:
	var prev := last_place
	last_place = hover_tile
	if selected == "road" and world.heimat != null:
		_strasse_zug(p, prev.x > -9000)
		return
	if selected == "pipe" and prev.x > -9000 and prev != hover_tile and (prev - hover_tile).length() < 12:
		# Rohre lückenlos entlang des Mauswegs legen
		var cur2: Vector2i = prev
		while cur2 != hover_tile:
			if cur2.x != hover_tile.x:
				cur2.x += signi(hover_tile.x - cur2.x)
			else:
				cur2.y += signi(hover_tile.y - cur2.y)
			if world.building_at(cur2) == null:
				_try_place("pipe", cur2, 0, false)
		return
	if Data.is_flat_belt(selected) and last_belt_pos.x > -9000 and prev.x > -9000:
		var cur: Vector2i = prev
		while cur != hover_tile:
			var step := Vector2i.ZERO
			if cur.x != hover_tile.x:
				step.x = signi(hover_tile.x - cur.x)
			else:
				step.y = signi(hover_tile.y - cur.y)
			var d: int = Data.DIRS.find(step)
			rot = d
			if last_belt_pos == cur:
				Net.request("orient", [cur.x, cur.y, d])
			cur += step
			if _try_place(selected, cur, d, false):
				last_belt_pos = cur
			else:
				last_belt_pos = Vector2i(-9999, -9999)
				break
		return
	if selected == "container":
		# je Klick ein Container – beim Ziehen nur neben schon stehenden, sonst wüchse der Stapel beim kleinsten Wackeln
		if prev.x > -9000 and _stapel() != null:
			return
		_try_place(selected, p, _ghost_dir(), prev.x <= -9000)
		return
	if Data.is_pole(selected) and selected != "power_switch":
		_mast_zug(p, prev.x > -9000)
		return
	var ok := _try_place(selected, p, _ghost_dir(), true)
	if Data.is_flat_belt(selected):
		last_belt_pos = p if ok else Vector2i(-9999, -9999)


## Masten mit gedrückter Taste ziehen: im größten möglichen Abstand, gleich mit Kabel dazwischen
var _mast_letzter := Vector2i(-9999, -9999)


func _mast_zug(p: Vector2i, zieht: bool) -> void:
	if not zieht:
		_mast_letzter = p if _try_place(selected, p, rot, true) else Vector2i(-9999, -9999)
		return
	if _mast_letzter.x < -9000 or world.etage(p) != world.etage(_mast_letzter):
		return
	var s := Data.building_size(selected, rot)
	var weit: float = Data.POLES[selected]["weit"]
	var l: float = world.Kabel.laenge(Rect2i(world.unten(_mast_letzter), s), 0.0, Rect2i(world.unten(p), s), 0.0)
	if l < weit - 1.0:
		return
	# zurück bis auf Kabellänge
	var von := Vector2(_mast_letzter)
	var hin := Vector2(p) - von
	for i in 12:
		var q := Vector2i((von + hin * (1.0 - i / 12.0)).round())
		if world.Kabel.laenge(Rect2i(world.unten(_mast_letzter), s), world.stand_y(_mast_letzter, s), Rect2i(world.unten(q), s), world.stand_y(q, s)) > weit or world.inv_count(selected) <= 0:
			continue
		if placement_error(selected, q, rot) == "" and _try_place(selected, q, rot, false):
			kabel.legen(_mast_letzter, q, mini(world.inv_count("copper_cable"), 20))
			_mast_letzter = q
			return


func placement_error(type: String, p: Vector2i, d: int) -> String:
	var s := Data.building_size(type, d)
	var r := Rect2(Vector2(world.unten(p) * T), Vector2(s * T))
	if not in_reach(r.get_center(), BUILD_REACH + maxf(r.size.x, r.size.y) / T * 0.5 - 0.5):
		return "Außer Reichweite – lauf näher heran"
	if world.upgradable(type, p, d) != null:
		return ""
	var err: String = world.can_place(type, p, d)
	if err != "":
		return err
	if (not Data.is_belt(type) or Data.is_vertical(type)) and r.intersects(player_rect()) and absf(world.stand_y(p, s) - foot_y) < 1.3:
		return "Die Spielfigur steht im Weg"
	return ""


func _try_place(type: String, p: Vector2i, d: int, verbose: bool) -> bool:
	var existing = world.building_at(p)
	if Data.is_flat_belt(type) and existing != null and existing.type == type:
		if existing.dir != d:
			Net.request("orient", [p.x, p.y, d])
		return true
	if world.inv_count(type) <= 0 and Input.is_key_pressed(KEY_SHIFT) and type != "container":
		# ohne Material: Platz vormerken
		if world.geister.has(p) or world.can_place(type, p, d) != "":
			return false
		Net.request("geist", [[[type, p.x, p.y, d, stil_s if stil_typ == type else {}]]])
		Sfx.play("place", 0.5, 0.1)
		return true
	if world.inv_count(type) <= 0:
		if verbose:
			ui.toast("Keine %s im Inventar" % Data.item_name(type), Color(1, 0.6, 0.4))
		return false
	var err := placement_error(type, p, d)
	if err != "":
		if verbose:
			ui.toast(err, Color(1, 0.6, 0.4))
			Sfx.play("error", 0.7, 0.0, 0.25)
		return false
	Sfx.play("place", 0.9, 0.08, 0.06)
	Net.request("place", [type, p.x, p.y, d] + ([stil_s] if stil_typ == type and not stil_s.is_empty() else []))
	return true


# ======================================================================
# Handwerk
# ======================================================================
func craft(rid: String, times: int) -> void:
	if not world.is_unlocked(rid):
		ui.toast("%s muss erst erforscht werden (%s)" % [Data.item_name(rid), Data.TECHS[Data.tech_for(rid)]["name"]], Color(1, 0.7, 0.4))
		return
	if not Data.hand_craftable(rid):
		ui.toast("%s kann nur in der %s hergestellt werden" % [Data.item_name(rid), Data.item_name(Data.recipes[rid].get("machine", "assembler"))], Color(1, 0.7, 0.4))
		return
	var inv: Dictionary = world.inventory.duplicate()
	var plan := []
	var made := 0
	for i in times:
		var inv_try := inv.duplicate()
		var plan_try := []
		if _plan(rid, inv_try, plan_try, 0):
			# Was dieses Stück unterm Strich kostet (minus: Zwischenprodukte, die übrig bleiben), für das Abbrechen
			var netto := {}
			for k in inv.keys() + inv_try.keys():
				var n: int = int(inv.get(k, 0)) - int(inv_try.get(k, 0)) + (int(Data.recipes[rid]["out"]) if k == rid else 0)
				if n != 0:
					netto[k] = n
			_stueck += 1
			for e in plan_try:
				e["stueck"] = _stueck
				e["fuer"] = rid
			plan_try.back()["netto"] = netto
			inv = inv_try
			plan.append_array(plan_try)
			made += 1
		else:
			break
	if made == 0:
		ui.toast("Nicht genug Material für %s" % Data.item_name(rid), Color(1, 0.6, 0.4))
		return
	inv[rid] = inv.get(rid, 0) - made * int(Data.recipes[rid]["out"])
	if inv[rid] <= 0:
		inv.erase(rid)
	world.inventory = inv
	craft_queue.append_array(plan)


var _stueck := 0               # laufende Nummer: alle Schritte für ein bestelltes Stück gehören zusammen


## Warteschlange zum Anzeigen: aufeinanderfolgende gleiche Bestellungen als [Gegenstand, [Nummern der Stücke]]
func auftraege() -> Array:
	var l := []
	for e in craft_queue:
		if l.is_empty() or l.back()[0] != e["fuer"]:
			l.append([e["fuer"], [e["stueck"]]])
		elif l.back()[1].back() != e["stueck"]:
			l.back()[1].append(e["stueck"])
	return l


## Die letzten n Stücke eines Auftrags abbrechen, das Material kommt zurück
func abbrechen(i: int, rid: String, n: int) -> void:
	var l := auftraege()
	if i >= l.size() or l[i][0] != rid:
		return                         # inzwischen fertig geworden
	var weg: Array = l[i][1].slice(maxi(0, l[i][1].size() - n))
	weg.reverse()
	for s in weg:
		_erstatten(s, world.inventory)
	craft_queue = craft_queue.filter(func(e): return not e["stueck"] in weg)
	Sfx.play("ui_close", 0.6)
	ui.toast("Abgebrochen: %d × %s – Material zurück" % [weg.size() * int(Data.recipes[rid]["out"]), Data.item_name(rid)], Color(0.85, 0.85, 0.8))


func _erstatten(stueck: int, inv: Dictionary) -> void:
	for e in craft_queue:
		if e["stueck"] != stueck or not e.has("netto"):
			continue
		var z: Dictionary = e["netto"]
		# Übrig gebliebene Zwischenprodukte sind schon verbraucht: dann gibt es die Zutaten des letzten Schritts zurück
		if z.keys().any(func(k): return int(z[k]) < 0 and int(inv.get(k, 0)) < -int(z[k])):
			z = Data.recipes[e["rid"]]["in"]
		for k in z:
			inv[k] = int(inv.get(k, 0)) + int(z[k])
			if inv[k] <= 0:
				inv.erase(k)


func _plan(rid: String, inv: Dictionary, plan: Array, depth: int) -> bool:
	if depth > 6 or not Data.hand_craftable(rid) or not world.is_unlocked(rid):
		return false
	var rec: Dictionary = Data.recipes[rid]
	for k in rec["in"]:
		var need := int(rec["in"][k])
		var guard := 0
		while inv.get(k, 0) < need:
			guard += 1
			if guard > 50 or not Data.recipes.has(k):
				return false
			if not _plan(k, inv, plan, depth + 1):
				return false
	for k in rec["in"]:
		inv[k] = inv.get(k, 0) - int(rec["in"][k])
		if inv[k] <= 0:
			inv.erase(k)
	inv[rid] = inv.get(rid, 0) + int(rec["out"])
	var tm := float(rec["time"]) * (2.0 if world.mode() == "survival" and Data.HAND_SMELT.has(rid) else 1.0)
	plan.append({"rid": rid, "left": tm, "total": tm, "give": depth == 0})
	return true


func can_craft(rid: String) -> bool:
	return _plan(rid, world.inventory.duplicate(), [], 0)


# ======================================================================
# Speichern / Laden / Menü / Finale
# ======================================================================
const Saves := preload("res://scripts/saves.gd")
const Spur := preload("res://scripts/spur.gd")
var save_id := ""              # Stand, in den F5 speichert ("" = noch keiner)
var _auto_t := 0.0


## F5: in den gerade gespielten Stand speichern (beim ersten Mal neu anlegen)
func save_game() -> bool:
	if save_id == "" or save_id.begins_with("auto_") or not Saves.exists(save_id):
		return save_to(Saves.new_id(), "Spielstand " + Saves.stamp())
	return save_to(save_id, Saves.meta(save_id)["name"])


func save_to(id: String, title: String, auto := false) -> bool:
	if Net.is_client():
		ui.toast("Im Mehrspieler speichert der Server", Color(1, 0.8, 0.5))
		return false
	var d: Dictionary = world.to_dict()
	if not craft_queue.is_empty():
		# laufende Aufträge stehen nicht im Spielstand, ihr Material schon
		var inv: Dictionary = world.inventory.duplicate()
		var st := {}
		for e in craft_queue:
			st[e["stueck"]] = true
		var l := st.keys()
		l.reverse()
		for s in l:
			_erstatten(s, inv)
		d["inventory"] = inv
	if Net.mode == Net.HOST:
		d["players"] = Net.save_players()
	d["player_x"] = player_pos.x
	d["player_y"] = player_pos.y
	d["play_time"] = play_time
	var modes := {"peaceful": "Friedlich", "normal": "Normal", "survival": "Überleben"}
	var m := {"name": title, "kind": "auto" if auto else "manual", "play": int(play_time),
		"ship": int(round((ship.progress_frac() if ship != null else 0.0) * 100.0)),
		"mode": modes.get(world.mode(), world.mode()), "buildings": maxi(world.buildings.size() - 1, 0)}
	if world.heimat != null:
		m["heimat"] = [world.heimat.siedler.size(), snappedf(world.heimat.prozent(), 0.1), world.heimat.planet]
	if auto:
		# im Hintergrund schreiben, damit das Spiel nicht hakt
		_auto_t = 0.0
		var img := _thumb()
		if _auto_task >= 0:
			WorkerThreadPool.wait_for_task_completion(_auto_task)
		_auto_task = WorkerThreadPool.add_task(func(): Saves.write(id, d, m, img))
		ui.toast("Automatisch gespeichert", Color(0.6, 1, 0.6))
		return true
	if not Saves.write(id, d, m, _thumb()):
		ui.toast("Speichern fehlgeschlagen – ist der Datenträger voll?", Color(1, 0.4, 0.4))
		return false
	save_id = id
	_auto_t = 0.0
	ui.toast("Gespeichert: " + title, Color(0.6, 1, 0.6))
	return true


var _auto_task := -1
var _menu_shot: Image = null       # Bild vor dem Öffnen des Pausemenüs


func _exit_tree() -> void:
	if Eingabe.spiel != null and Eingabe.spiel.main == self:
		Eingabe.spiel = null
	if _auto_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_auto_task)


func _thumb() -> Image:
	if DisplayServer.get_name() == "headless":
		return null
	var img: Image = _menu_shot if paused and _menu_shot != null else view.get_viewport().get_texture().get_image()
	if img == null or img.is_empty():
		return null
	var w := mini(img.get_width(), img.get_height() * 16 / 9)
	img = img.get_region(Rect2i((img.get_width() - w) / 2, 0, w, w * 9 / 16))
	img.resize(320, 180, Image.INTERPOLATE_LANCZOS)
	return img


func _autosave(delta: float) -> void:
	if Settings.autosave_min <= 0 or paused or outro or Net.is_client():
		return
	_auto_t += delta
	if _auto_t >= Settings.autosave_min * 60.0:
		save_to(Saves.auto_id(), "Automatisch gespeichert", true)


func load_game(id := "") -> void:
	if Net.is_client() or (Net.is_server() and Net.players.size() > 1):
		ui.toast("Laden ist nur ohne Mitspieler möglich", Color(1, 0.8, 0.5))
		return
	if id == "":
		id = save_id if Saves.exists(save_id) else Saves.latest()
	if not Saves.exists(id):
		ui.toast("Kein Spielstand vorhanden", Color(1, 0.6, 0.4))
		return
	var imSpiel := bereit
	if imSpiel and Saves.meta(id).has("heimat") != Data.heimat:
		Settings.continue_game(id)              # anderer Spielmodus: Oberfläche neu aufbauen
		return
	if imSpiel and Lade.an:
		await Lade.zeigen("Spielstand wird geladen …")
		bereit = false
		_ui_ruht(true)
	await Lade.schritt("Spielstand wird gelesen", 0.46)
	var d = Saves.read(id)
	if typeof(d) != TYPE_DICTIONARY:
		ui.toast("Spielstand beschädigt", Color(1, 0.4, 0.4))
		if imSpiel:
			await _los()
		return
	await Lade.schritt("Gelände und Fabrik", 0.47)
	save_id = id
	_auto_t = 0.0
	ui.close_building()
	craft_queue = []
	selected = ""
	if bau.an():
		bau.aus()
	planer.vergiss()
	if not await world.from_dict(d):
		ui.toast("Spielstand stammt aus einer älteren Version – neues Spiel gestartet", Color(1, 0.7, 0.4))
		await new_game()
		if imSpiel:
			await _aufbauen()
			await _los()
		return
	_ensure_ship()
	Net.load_players(d.get("players", {}))
	if d.has("player_x"):
		player_pos = Vector2(float(d["player_x"]), float(d["player_y"]))
	else:
		player_pos = ship.center_px() + Vector2(0, Data.schiff_vor() * T)
	if Data.schiff_gross() and not ship.is_repaired():
		_aus_dem_wrack()
	player_prev = player_pos
	play_time = float(d.get("play_time", 0.0))
	view_center = player_pos
	view.on_new_world()
	ui.on_new_world()
	if imSpiel:
		await _aufbauen()
		await _los()
	ui.toast("Geladen: " + str(Saves.meta(id)["name"]), Color(0.6, 1, 0.6))


func toggle_menu() -> void:
	if not paused and DisplayServer.get_name() != "headless":
		_menu_shot = get_viewport().get_texture().get_image()
	paused = not paused
	ui.show_menu(paused)
	lmb = false
	rmb = false


func to_main_menu(save_first: bool) -> void:
	if save_first and not Net.is_client() and not save_game():
		return
	Net.leave()
	Settings.to_menu()


## Start der AURORA anfordern (im Mehrspieler für alle)
func request_launch() -> void:
	Net.request("launch", [])


func launch_ship() -> void:
	if ship == null or not ship.is_repaired() or world.heimat != null:
		return
	ui.close_windows()
	selected = ""
	kabel.aus()
	if bau.an():
		bau.aus()
	outro = true
	outro_t = 0.0
	ship.launching = true
	ship.launch_t = 0.0
	zoom_target = 0.8
	Sfx.play("launch", 1.0, 0.0)


func end_outro() -> void:
	outro = false
	ship.launching = false
	ship.launch_t = 0.0
	zoom_target = 1.7
	ui.toast("AURA: Die AURORA pendelt jetzt zwischen Orbit und Boden. Bau etwas, das bleibt: Orbitaltechnik, Startrampe, Raumstation.", Color(0.7, 1, 0.7))


## Kachel unter einem Punkt, im angepeilten Stockwerk (siehe world.gd: Streifen)
func kachel_bei(mp: Vector2) -> Vector2i:
	return world.oben(Vector2i(floori(mp.x / T), floori(mp.y / T)), view.ziel_etage)


## Mitte einer Kachel in Pixeln, auch auf Decken
func mitte_px(t: Vector2i) -> Vector2:
	return Vector2(world.unten(t) * T) + Vector2(16, 16)


## Ansicht von oben: ein Stockwerk höher oder tiefer bauen, ohne hinaufzulaufen
func ebene_wechsel(um: int) -> void:
	if view.fp:
		ui.toast("In der Ich-Ansicht zählt, wohin du schaust", Color(1, 0.85, 0.5))
		return
	var e: Array = view.ebene_wechsel(um, world.unten(hover_tile))
	if e[1] < 2:
		ui.toast("Hier gibt es keine Decken – Stockwerke entstehen im Hallenbau [Y]", Color(1, 0.85, 0.5))
		return
	Sfx.play("ui_click", 0.6)
	ui.toast("Erdgeschoss" if e[0] == 0 else "Stockwerk %d von %d" % [e[0], e[1] - 1], Color(0.7, 0.9, 1.0))


## Mausposition in Weltkoordinaten (Pixel)
func mouse_world() -> Vector2:
	if not view.fp and Eingabe.ziel.x >= 0.0 and Eingabe.in_welt():
		view.ziel_ebene = 0
		view.ziel_etage = view.ebene_an(Vector2i(Eingabe.spiel.ziel_w.floor()))
		return Eingabe.spiel.ziel_w * T
	return view.mouse_world()


func format_time(t: float) -> String:
	var s := int(t)
	return "%d:%02d:%02d" % [s / 3600, (s / 60) % 60, s % 60]


# ======================================================================
# Vorschau-Zeichnung
# ======================================================================
func _overlay() -> void:
	view.overlay_begin()
	if view.foto != null:
		view.overlay_end()
		return
	var bd: Dictionary = Data.buildings.get(selected, {})
	var power_view: bool = bd.has("power") or bd.has("supply") or Data.is_pole(selected) or selected == "accumulator"
	if power_view:
		for b in world.buildings:
			if Data.is_pole(b.type) and b.um >= 0:
				var ri: Rect2i = b.bereich()
				var r := Rect2(Vector2(ri.position * T), Vector2(ri.size * T))
				if world.view_rect.intersects(r):
					view.ov_y = b.fuss_y() if b.oben() else INF
					view.ov_rect(r, Color(0.3, 0.65, 1.0, 0.14), 0.02)
	view.ov_y = INF
	if not spot.is_empty():
		var puls := 0.65 + 0.35 * sin(Time.get_ticks_msec() * 0.006)
		view.ov_geb(spot["b"], 5.0, Color(1.0, 0.78, 0.25, puls), 0.12, 0.09)
	var hb = world.building_at(hover_tile) if not (view.fp and view.fp_leer) else null
	# Maus über einem Fenster/Bedienelement: keine Markierung und kein Bau-Geist in der Welt
	var over_ui: bool = Eingabe.ueber_ui(get_viewport())
	if over_ui:
		pass
	elif bau.an():
		pass
	elif kabel.an():
		kabel.zeichne()
	elif planer.an():
		planer.zeichne()
	elif selected == "" and hb != null and not outro:
		view.ov_geb(hb, 2, Color(1, 0.8, 0.3, 0.95))
	elif selected == "" and not outro and not (view.fp and view.fp_leer) and (Data.deco_fest(world.deco_at(hover_tile)) or world.resource_type(hover_tile) != 0):
		view.ov_frame(Rect2(Vector2(world.unten(hover_tile) * T), Vector2(T, T)), Color(1, 1, 1, 0.55), 0.04)
	if ui.open_b != null:
		view.ov_geb(ui.open_b, 3, Color(0.4, 0.9, 1.0, 0.95))
		if ui.open_b.type == "service_station":
			_wartungskreis(ui.open_b.center_px(), ui.open_b)
	_teleport_overlay(hb)
	note = ""
	if selected != "" and not over_ui:
		view.ov_y = world.et_y(_ghost_pos()) if world.etage(_ghost_pos()) != 0 else INF
		_ghost(hb)
		view.ov_y = INF
	view.overlay_end()
	# Abbau-Fortschritt als Balken über dem Ziel
	if mine_progress > 0.0 or (mine_idle < 0.12 and mine_tile.x > -9000 and (rmb or Eingabe.aktiv("abbau"))):
		view.ov_y = world.et_y(mine_tile) if world.etage(mine_tile) != 0 else INF
		var sp: Vector2 = view.screen_pos(mitte_px(mine_tile), 1.2)
		view.ov_y = INF
		var info := _mine_info(mine_tile)
		ui.set_mine_bar(true, sp, mine_progress, info[0], info[1])
	else:
		ui.set_mine_bar(false, Vector2.ZERO, 0.0)


# ---------------- Teleportbänder verbinden ----------------
var note := ""                # Hinweis zum Bauplatz (steht mit im Mausfenster)
const Werkzeug := preload("res://scripts/bau/werkzeug.gd")
var bau = Werkzeug.new()       # Bauwerkzeug für Hallenteile
var kabel = preload("res://scripts/kabelwerkzeug.gd").new()   # Stromkabel ziehen [C]
var planer = preload("res://scripts/planer.gd").new()   # Kopieren, Baupläne, Rückgängig, Baugeister
var stil_typ := ""            # mit [P] übernommen: diese Bauart bekommt beim Setzen die Einstellungen stil_s
var stil_s := {}
var link_from = null         # Teleportband, zu dem gerade die Gegenstelle gesucht wird


func start_link(b) -> void:
	kabel.aus()
	link_from = b
	selected = ""
	if bau.an():
		bau.aus()
	ui.close_building()
	if b.type.begins_with("hypertube"):
		ui.toast("Klicke auf die Station oder Stütze, zu der die Röhre führen soll ([Esc] bricht ab)", Color(0.6, 1.0, 1.0))
		return
	if Data.is_rail(b.type):
		ui.toast("Klicke auf die Bahnstütze oder den Bahnhof, zu dem das Gleis führen soll ([Esc] bricht ab)", Color(0.6, 1.0, 1.0))
		return
	ui.toast("Klicke auf das Teleportband, das der Ausgang werden soll ([Esc] bricht ab)", Color(0.6, 1.0, 1.0))


func _finish_link(b) -> void:
	var a = link_from
	link_from = null
	if a == null or not world.buildings.has(a):
		return
	if a.type.begins_with("hypertube"):
		var he: String = a.link_error(b)
		if he != "":
			ui.toast(he, Color(1, 0.7, 0.4))
			return
		Net.request("ht_link", [a.pos.x, a.pos.y, b.pos.x, b.pos.y])
		Sfx.play("deliver")
		return
	if Data.is_rail(a.type):
		var ge: String = a.link_error(b)
		if ge != "":
			ui.toast(ge, Color(1, 0.7, 0.4))
			return
		Net.request("gl_link", [a.pos.x, a.pos.y, b.pos.x, b.pos.y])
		Sfx.play("deliver")
		return
	if b == null or b.type != "teleport_belt" or b == a:
		ui.toast("Kein anderes Teleportband angeklickt – Verbindung abgebrochen", Color(1, 0.7, 0.4))
		return
	if not a.in_reach_of(b.pos):
		ui.toast("Zu weit weg – Teleportbänder verbinden sich über höchstens %d Felder" % int(a.reach()), Color(1, 0.7, 0.4))
		return
	Net.request("tp_link", [a.pos.x, a.pos.y, b.pos.x, b.pos.y])
	Sfx.play("deliver")
	ui.toast("Teleportbänder verbunden", Color(0.6, 1.0, 1.0))


## Hypertube: Reichweite und das Teil, an das angeschlossen wird
func _tube_overlay(hb) -> void:
	var cy := Color(0.3, 0.9, 1.0, 0.9)
	var a = link_from
	if a != null and a.type.begins_with("hypertube"):
		view.ov_ring(a.center_px(), a.SPAN * T, Color(cy, 0.6))
		view.ov_geb(a, 3, cy)
		for b in world.tubes:
			if a.link_error(b) == "":
				view.ov_geb(b, 3, Color(1.0, 0.85, 0.3, 0.95))
		if hb != null and a.link_error(hb) == "":
			view.ov_bogen(a, hb, cy)
		return
	if selected.begins_with("hypertube"):
		var p := _ghost_pos()
		var s := Data.building_size(selected, rot)
		var ctr := Vector2(p * T) + Vector2(s * T) * 0.5
		view.ov_ring(ctr, 16.0 * T, Color(cy, 0.55))
		for i in range(world.tubes.size() - 1, -1, -1):
			var b = world.tubes[i]
			if b.is_free() and b.center_px().distance_to(ctr) <= 16.0 * T:
				view.ov_beam(b.center_px(), ctr, cy)
				view.ov_geb(b, 3, cy)
				return


## Magnetbahn: Reichweite und die Teile, die sich verbinden
func _gleis_overlay(hb) -> void:
	var cy := Color(0.3, 0.9, 1.0, 0.9)
	var a = link_from
	if a != null and Data.is_rail(a.type):
		view.ov_ring(a.center_px(), a.SPAN * T, Color(cy, 0.6))
		view.ov_geb(a, 3, cy)
		for b in world.rails:
			if a.link_error(b) == "":
				view.ov_geb(b, 3, Color(1.0, 0.85, 0.3, 0.95))
		if hb != null and a.link_error(hb) == "":
			view.ov_bogen(a, hb, cy)
		return
	if not Data.is_rail(selected):
		return
	var p := _ghost_pos()
	var s := Data.building_size(selected, rot)
	var ctr := Vector2(p * T) + Vector2(s * T) * 0.5
	view.ov_ring(ctr, 20.0 * T, Color(cy, 0.55))
	# Probe: mit welchen Teilen verbände es sich?
	if _gleis_probe == null or _gleis_probe.type != selected:
		_gleis_probe = world.SCRIPTS[selected].new()
		_gleis_probe.type = selected
		_gleis_probe.world = world
	_gleis_probe.pos = p
	_gleis_probe.dir = rot
	_gleis_probe.size = s
	var l: Array = _gleis_probe.vorschlag()
	for b in l:
		view.ov_beam(b.center_px(), ctr, cy)
		view.ov_geb(b, 3, cy)
	if selected == "rail_station":
		var d := Vector2(Data.DIRS[rot]) * T
		var h: float = (s.x if rot % 2 == 0 else s.y) * 0.5
		for q in [-1.0, 1.0]:
			view.ov_arrow(ctr + d * q * (h + 1.6), d * q, 1.1, cy)
	note = "Verbindet sich mit %d %s" % [l.size(), "Teil" if l.size() == 1 else "Teilen"] if not l.is_empty() else "Nichts in Reichweite – das nächste Teil höchstens 20 Felder entfernt bauen"


var _gleis_probe = null


## Umkreis, mögliche Ziele und bestehende Verbindungen zeigen
func _teleport_overlay(hb) -> void:
	_tube_overlay(hb)
	_gleis_overlay(hb)
	if link_from != null and link_from.type != "teleport_belt":
		return
	var cy := Color(0.3, 1.0, 1.0, 0.9)
	var a = link_from
	if a != null:
		view.ov_ring(a.center_px(), a.reach() * T, Color(0.3, 1.0, 1.0, 0.6))
		view.ov_geb(a, 3, cy)
		for b in world.buildings:
			if b != a and b.type == "teleport_belt" and a.in_reach_of(b.pos):
				view.ov_geb(b, 3, Color(1.0, 0.85, 0.3, 0.95))
		if hb != null and hb != a and hb.type == "teleport_belt" and a.in_reach_of(hb.pos):
			view.ov_bogen(a, hb, cy)
		return
	var show := []
	if selected == "teleport_belt":
		show = world.buildings.filter(func(b): return b.type == "teleport_belt" and b.mode == "in" and world.view_rect.intersects(b.rect_px().grow(T * 30.0)))
	else:
		for b in [hb, ui.open_b]:
			if b != null and b.type == "teleport_belt":
				show.append(b)
				if b.mate() == null:
					view.ov_ring(b.center_px(), b.reach() * T, Color(0.3, 1.0, 1.0, 0.45))
	for b in show:
		var m = b.mate()
		if m != null:
			var f = b if b.mode == "in" else m
			view.ov_beam(f.center_px(), f.mate().center_px(), Color(0.3, 1.0, 1.0, 0.8))


const WindRad := preload("res://scripts/buildings/wind.gd")
const VertikalBand := preload("res://scripts/buildings/vertical.gd")
const Schacht := preload("res://scripts/bau/schacht.gd")
const Lift := preload("res://scripts/buildings/lift.gd")

func _ghost(hb) -> void:
	var p := _ghost_pos()
	var gd := _ghost_dir()
	var s := Data.building_size(selected, gd)
	var u: Vector2i = world.unten(p)
	var r := Rect2(Vector2(u * T), Vector2(s * T))
	var err := placement_error(selected, p, gd)
	var ok: bool = err == "" and world.inv_count(selected) > 0
	if Data.is_flat_belt(selected) and hb != null and hb.type == selected:
		ok = true
	var sta = _stapel()
	var form := ""
	if sta != null:
		note = err
		if err == "":
			note = "Kommt als Ebene %d auf den Stapel, %s · R dreht ihn um" % [sta.ebenen() + 1, "Eingang und Ausgang wie darunter" if stapel_gleich else "Eingang über dem Ausgang darunter"]
	elif selected in Data.SCHACHT:
		var ob: Array = Schacht.kacheln(world, p, 1)
		var hh: float = world.stand_y(ob[-1], Vector2i.ONE) - world.stand_y(p, Vector2i.ONE) if not ob.is_empty() else 2.0
		if selected == "belt_lift":
			var w: Array = Lift.plan(world, p, ob[-1] if not ob.is_empty() else p, gd)
			form = Lift.bauform(w[0], w[1], hh)
			note = "Fährt nach %s · kommt vorne heraus" % ("oben" if w[0] else "unten")
		else:
			form = "%.2f" % hh
			note = "Schließt auf beiden Stockwerken ringsum an"
		if err != "":
			note = err
	elif Data.is_vertical(selected):
		var se: int = VertikalBand.seite_fuer(world, p, gd)
		var g: Dictionary = VertikalBand.lage(world, p, gd, se)
		form = g["form"]
		var cq = world.stapel_at(p + Data.DIRS[(gd + se) % 4])
		var cz = world.stapel_at(p + Data.DIRS[gd])
		var oe: bool = cq != null and not VertikalBand.oeffnungen(cq, p, 2).is_empty()
		var oa: bool = cz != null and not VertikalBand.oeffnungen(cz, p, 1).is_empty()
		if oe and oa:
			note = "Von %s nach %s" % [VertikalBand._liste(g["e"]), VertikalBand._liste(g["a"])]
		elif oa:
			note = "Hebt vom Band am Boden in %s" % VertikalBand._liste(g["a"])
		elif oe:
			note = "Holt aus %s und legt vorne aufs Band" % VertikalBand._liste(g["e"])
		else:
			note = "Direkt vor eine Öffnung eines Lagercontainers setzen"
	view.ov_ghost(selected, r, gd, ok, form, sta.ebenen() * Data.CONT_H if sta != null else 0.0)
	view.ov_rect(r, Color(0.4, 1.0, 0.5, 0.18) if ok else Color(1.0, 0.3, 0.25, 0.22), 0.025)
	if not in_reach(r.get_center(), BUILD_REACH + maxf(r.size.x, r.size.y) / T * 0.5 - 0.5):
		view.ov_ring(player_pos, BUILD_REACH * T, Color(1, 1, 1, 0.45))
	var d := Vector2(Data.DIRS[gd])
	var ctr := r.get_center()
	if selected == "container":
		# Felder vor den Öffnungen: blau = Eingang, gelb = Ausgang
		for q in 2:
			for o in (sta.tueren(gd if q == 1 else (gd + 2) % 4).map(func(t): return (Vector2(world.unten(t)) + Vector2(0.5, 0.5)) * T) if sta != null else [ctr + d * (maxf(s.x, s.y) * 0.5 + 0.5) * (1.0 if q == 1 else -1.0) * T]):
				view.ov_frame(Rect2(o - Vector2(14, 14), Vector2(28, 28)), Color(1.0, 0.8, 0.25, 0.9) if q == 1 else Color(0.4, 0.7, 1.0, 0.9), 0.05)
				view.ov_arrow(o, d, 0.55, Color(1.0, 0.8, 0.25, 0.95) if q == 1 else Color(0.45, 0.75, 1.0, 0.95))
	if not Data.is_pole(selected) and not selected in ["pipe", "pipe_riser", "fluid_tank", "accumulator", "recycler", "supply_depot", "rail_pylon", "rail_station", "drone_port", "wall", "lightning_rod", "solar_panel", "wind_turbine", "lab", "radar", "service_station", "chest", "container", "gun_turret", "laser_turret"]:
		# Richtungspfeil: zeigt, wohin Band/Maschine ausgibt
		var al: float = 0.75 if s == Vector2i(1, 1) else minf(s.x, s.y) * 0.55
		view.ov_arrow(ctr, d, al, Color(1.0, 0.92, 0.35, 0.95))
	if selected == "wind_turbine":
		# Güte des Standorts am Bauplatz, Mindestabstand als Kreis, störende Nachbarn hervorheben
		var st: Dictionary = WindRad.site(world, p, s)
		view.ov_ring(ctr, WindRad.WAKE * T, Color(0.6, 0.9, 1.0, 0.45))
		if st["near"] > 0:
			for b in world.buildings:
				if b.type == "wind_turbine" and b.center_px().distance_to(ctr) <= WindRad.WAKE * T:
					view.ov_geb(b, 3, Color(1.0, 0.7, 0.3, 0.95))
		note = WindRad.site_text(st)
	if Data.is_drill(selected):
		var ar := Rect2i(u, s).grow(Data.drill_ring(selected))
		view.ov_frame(Rect2(Vector2(ar.position * T), Vector2(ar.size * T)), Color(1, 0.85, 0.3, 0.8), 0.05)
	if selected == "service_station":
		_wartungskreis(ctr, null)
	if selected == "radar":
		view.ov_ring(ctr, 7.0 * 16.0 * T, Color(0.5, 0.9, 1.0, 0.5))
	if Data.is_tunnel(selected):
		for k in range(1, Data.TUNNEL_GAP[Data.tier(selected)] + 2):
			var t: Vector2i = u + Data.DIRS[rot] * k
			view.ov_rect(Rect2(Vector2(t * T), Vector2(T, T)), Color(1, 0.85, 0.3, 0.1), 0.02)
	if Data.is_pole(selected):
		var pd: Dictionary = Data.POLES[selected]
		if pd["um"] >= 0:
			view.ov_rect(Rect2(Vector2((u - Vector2i.ONE * int(pd["um"])) * T), Vector2(s + Vector2i.ONE * 2 * int(pd["um"])) * T), Color(0.3, 0.7, 1.0, 0.2), 0.02)
		view.ov_ring(ctr, pd["weit"] * T, Color(1.0, 0.7, 0.3, 0.6))
		# Masten, die ein Kabel von hier erreicht
		var n_verb := 0
		for b in world.buildings:
			if Data.is_pole(b.type) and world.Kabel.laenge(Rect2i(b.kachel(), b.size), b.fuss_y(), Rect2i(u, s), world.stand_y(p, s)) <= minf(b.weit, pd["weit"]) + 0.01:
				view.ov_geb(b, 3, Color(1.0, 0.7, 0.3, 0.95))
				n_verb += 1
		note = "Kabel bis %d Felder, %d Anschlüsse" % [int(pd["weit"]), int(pd["n"])]
		if n_verb > 0:
			note += " · %d %s in Reichweite" % [n_verb, "Mast" if n_verb == 1 else "Masten"]
		note += "\n[C] zieht das Kabel"
	if selected == "truck_station":
		# Haltepunkt der LKW vor der Rampe
		var hp := ctr + d * T * ((s.x if gd % 2 == 0 else s.y) * 0.5 + 1.7)
		view.ov_rect(Rect2(hp - Vector2(52, 36) if gd % 2 == 0 else hp - Vector2(36, 52), Vector2(104, 72) if gd % 2 == 0 else Vector2(72, 104)), Color(1.0, 0.75, 0.2, 0.25), 0.02)
	if selected == "pipe_tunnel":
		for k in range(1, 12):
			view.ov_rect(Rect2(Vector2((u + Data.DIRS[rot] * k) * T), Vector2(T, T)), Color(0.45, 0.75, 1.0, 0.12), 0.02)
	if Data.is_inserter(selected):
		var rd := d * T * float(world.SCRIPTS[selected].KINDS[selected]["reach"])
		view.ov_frame(Rect2(ctr - rd - Vector2(13, 13), Vector2(26, 26)), Color(0.4, 0.7, 1.0, 0.9), 0.05)
		view.ov_frame(Rect2(ctr + rd - Vector2(13, 13), Vector2(26, 26)), Color(1.0, 0.8, 0.25, 0.9), 0.05)
	if selected == "teleport_belt":
		view.ov_ring(ctr, (Data.TELEPORT_R + world.bonus("teleport")) * T, Color(0.3, 1.0, 1.0, 0.55))
	if selected in Data.AUSLAUF:
		var ft := Data.front(u, s, rot)
		view.ov_frame(Rect2(Vector2(ft * T), Vector2(T, T)), Color(1, 0.8, 0.25, 0.9), 0.05)
	if selected in ["boiler", "oil_refinery", "chemical_plant", "fermenter", "nuclear_reactor"]:
		# Flüssigkeits-Ausgang: ganze Vorderseite
		for k in (s.y if rot % 2 == 0 else s.x):
			var t2: Vector2i
			match rot:
				0: t2 = Vector2i(u.x + s.x, u.y + k)
				1: t2 = Vector2i(u.x + k, u.y + s.y)
				2: t2 = Vector2i(u.x - 1, u.y + k)
				_: t2 = Vector2i(u.x + k, u.y - 1)
			view.ov_rect(Rect2(Vector2(t2 * T), Vector2(T, T)), Color(0.75, 0.4, 1.0, 0.22), 0.03)
	if selected == "offshore_pump":
		var wt: Vector2i = p + Data.DIRS[rot]
		view.ov_frame(Rect2(Vector2(wt * T), Vector2(T, T)), Color(0.3, 0.6, 1.0, 0.9), 0.05)

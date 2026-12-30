extends RefCounted
## Controller in der Spielwelt: Zielpunkt, Umsehen, Bauen, Abbauen, Leiste und Ringmenüs.

const T := 32
const LANG := 0.28                 # ab dieser Haltezeit gilt ein Knopf als „gehalten“
const Tiere := preload("res://scripts/tiere/tiere.gd")
const Aim := 7.0

var main
var ui
var aus := Vector2(0, 1.7)         # Ziel relativ zur Figur (Kacheln)
var ziel_w := Vector2.ZERO         # Ziel in der Welt (Kacheln), nach dem Magneten
var frisch := 0.0                  # wie lange ist es her, dass der Stick das Ziel bewegt hat
var ring := ""                     # offenes Ringmenü: "menue", "leiste" oder ""
var ring_n := -1                   # gewählter Eintrag
var ring_liste := []               # [{bild, text, tu}]
var ring_t := 0.0
var _seit := {}                    # Aktion -> gedrückt seit (s)
var _t := 0.0
var _halt_maus := 0                # 1 links, 2 rechts gedrückt
var _schleich := false
var _ziel_dir := Vector2(0, 1)
var _wdh := 0.0
var _voll := 0.0
var _haft := Vector2(-9999, -9999)
var _fest := Vector2.ZERO
var _tief := false                 # A lang gedrückt wurde schon ausgewertet


func _init(m) -> void:
	main = m
	ui = m.ui


func dran() -> bool:
	return is_instance_valid(main) and main.bereit and not main.paused and not main.outro and not ui.pointer_needed()


func getrennt() -> void:
	ruhe()
	if is_instance_valid(main) and main.bereit and not main.outro:
		if not main.paused:
			main.toggle_menu()
		ui.toast("Controller getrennt – Spiel angehalten", Color(1, 0.8, 0.45))


## alles Gehaltene loslassen (Fenster offen, Gerät gewechselt)
func ruhe() -> void:
	ring = ""
	if _halt_maus == 0 and Eingabe.halt.is_empty() and _seit.is_empty():
		return
	_seit = {}
	Eingabe.halt = {}
	_schleich = false
	if _halt_maus != 0 and is_instance_valid(main):
		_los_maus()


# ---------------------------------------------------------------- Knöpfe
func knopf(k: int, an: bool) -> void:
	if not is_instance_valid(main):
		return
	var a: String = Eingabe.aktion(k)
	if an:
		if not dran():
			return
		_seit[a] = _t
		if ring != "":
			if a == "zurueck":
				ring = ""
				Sfx.play("ui_close", 0.5)
			return
		_druck(a)
	elif _seit.has(a):
		var dauer: float = _t - float(_seit[a])
		_seit.erase(a)
		_loslassen(a, dauer)


func _druck(a: String) -> void:
	var bau = main.bau
	match a:
		"benutzen":
			_tief = false
			if springt():
				# nichts zum Benutzen im Ziel, im Laufen oder schon in der Luft: springen, gehalten zündet das Jetpack
				_tief = true
				Eingabe.halt["springen"] = true
			elif bau.an() or main.planer.an() or main.selected != "" or _hand():
				_maus(MOUSE_BUTTON_LEFT, true)
		"bauen":
			var zb = main.world.building_at(main.hover_tile)
			if not bau.an() and not main.planer.an() and main.selected == "" and main.weapon == "" and not _hand() and not main.tank(zb).is_empty():
				main.lmb = true                    # nachfüllen, gehalten auch bei allen weiteren im Ziel
				main._tank_beginnt(zb)
			else:
				_maus(MOUSE_BUTTON_LEFT, true)
		"abbauen":
			if bau.an() or main.planer.an() or _hand():
				_maus(MOUSE_BUTTON_RIGHT, true)
			elif main.world.building_at(main.hover_tile) != null and not main.world.building_at(main.hover_tile).type == "ship":
				_fest = ziel_w
				_maus(MOUSE_BUTTON_RIGHT, true)
			else:
				Eingabe.halt["abbau"] = true      # sucht sich das nächste Erz, den nächsten Baum
		"zurueck":
			if _hand() or bau.an() or main.planer.an() or main.selected != "":
				_taste(KEY_ESCAPE)
			elif main.weapon != "":
				main.draw_weapon("")
		"tier":
			if bau.an():
				Eingabe.halt["frei"] = true
		"inventar":
			_taste(KEY_Y if bau.an() else KEY_TAB)
		"schleichen":
			_schleich = not _schleich
			if _schleich:
				Eingabe.halt["schleichen"] = true
			else:
				Eingabe.halt.erase("schleichen")
		"ansicht":
			_taste(KEY_V)
			aus = Vector2.from_angle(main.facing) * 1.7
		"karte":
			_taste(KEY_M)
		"pause":
			_taste(KEY_ESCAPE) if not _hand() and not bau.an() and main.selected == "" else main.toggle_menu()
		"hoch", "runter", "dreh_l", "dreh_r":
			_wdh = 0.38
			_kreuz(a, true)


func _loslassen(a: String, dauer: float) -> void:
	match a:
		"benutzen":
			Eingabe.halt.erase("springen")
			if _halt_maus == 1:
				_los_maus()
			elif not _tief and ring == "":
				benutzen()
		"bauen":
			if main._tank_zug:
				main._tank_zug = false
				main.lmb = false
			if _halt_maus == 1:
				_los_maus()
		"abbauen":
			Eingabe.halt.erase("abbau")
			main.mine_progress = 0.0
			if _halt_maus == 2:
				_los_maus()
		"tier":
			Eingabe.halt.erase("frei")
			var gehalten: bool = Eingabe.halt.has("aufheben")
			Eingabe.halt.erase("aufheben")
			if not gehalten and dauer < LANG + 0.1 and not main.bau.an() and ring == "":
				_naechstes()
		"leiste_l", "leiste_r":
			if ring != "":
				_ring_wahl()
			elif dauer < LANG:
				if a == "leiste_r" and main.bau.an():
					_taste(KEY_P)
				else:
					leiste(-1 if a == "leiste_l" else 1)


## Steuerkreuz: drehen, Höhe, Zoom
func _kreuz(a: String, neu: bool) -> void:
	var halle: bool = main.bau.an()
	match a:
		"dreh_l", "dreh_r":
			if halle or main.planer.an() or main.kabel.an() or main.selected != "":
				_taste(KEY_R, a == "dreh_l")
			elif neu:
				if main.view.fp:
					leiste(-1 if a == "dreh_l" else 1)
				else:
					_taste(KEY_Q if a == "dreh_l" else KEY_E)
		"hoch", "runter":
			var um := 1 if a == "hoch" else -1
			if halle:
				_taste(KEY_PAGEUP if um > 0 else KEY_PAGEDOWN)
			elif main.view.fp:
				if neu:
					if um > 0:
						_taste(KEY_P)
					else:
						_taste(KEY_V)              # aus der Ich-Ansicht heraus
			elif (main.selected != "" or main.planer.an()) and main.view.stockwerke(main.world.unten(main.hover_tile)).size() > 1:
				if neu:
					_taste(KEY_PAGEUP if um > 0 else KEY_PAGEDOWN)
			elif um > 0 and main.zoom_target >= 3.95:
				if neu:
					_taste(KEY_V)                  # ganz nah: in die Ich-Ansicht
			else:
				main.zoom_target = clampf(main.zoom_target * (1.12 if um > 0 else 1.0 / 1.12), 0.35, 4.0)


## Kabel oder eine Verbindung in der Hand?
func _hand() -> bool:
	return main.link_from != null or main.kabel.an()


## Springt der Knopf „Benutzen“ gerade?
func springt() -> bool:
	if main.luft or main._swimming:
		return true
	if main.riding or main.bau.an() or main.planer.an() or main.selected != "" or _hand():
		return false
	if Eingabe.stick(0).length() > 0.55:
		return true
	return main.world.building_at(main.hover_tile) == null and main.world.hz.feature_at(main.hover_tile).is_empty()


## Benutzen: Gebäude öffnen, Wrackteil durchsuchen, Tier versorgen – auch mit gezogener Waffe
func benutzen() -> void:
	var w: String = main.weapon
	main.weapon = ""
	_maus(MOUSE_BUTTON_LEFT, true)
	_los_maus()
	if main.weapon == "" and main.world.inv_count(w) > 0:
		main.weapon = w


## X: Tier in der Nähe, sonst Rover, sonst das Partnerfenster
func _naechstes() -> void:
	if main.riding:
		main.toggle_rover()
		return
	var a: Variant = main.tier_nah(Tiere.NAH + 0.6)
	if a != null:
		main.tier_taste()
	elif rover_nah() or main.world.inv_count("rover") > 0 or main.world.inv_count("car") > 0:
		main.toggle_rover()
	else:
		ui.tier_win.umschalten()


func rover_nah() -> bool:
	for b in main.world.buildings:
		if b.type in ["rover", "car"] and b.center_px().distance_to(main.player_pos) < 3.5 * T:
			return true
	return false


## in der Schnellleiste weitergehen; dazwischen liegt immer die leere Hand
func leiste(um: int) -> void:
	var w = main.world
	var l := [""]
	for i in w.hotbar_size():
		if w.hotbar[i] != "" and w.inv_count(w.hotbar[i]) > 0 and not w.hotbar[i] in l:
			l.append(w.hotbar[i])
	if l.size() < 2:
		ui.toast("Die Schnellleiste ist leer – im Inventar legt %s etwas hinein" % Eingabe.knopf_text("inventar"), Color(0.85, 0.9, 1.0))
		return
	var jetzt: String = main.selected if main.selected != "" else main.weapon
	var i := l.find(jetzt)
	waehle(l[posmod(maxi(i, 0) + um, l.size())])


func waehle(id: String) -> void:
	if id == "":
		main.selected = ""
		if main.weapon != "":
			main.draw_weapon("")
	elif Data.WEAPONS.has(id):
		main.selected = ""
		if main.weapon != id:
			main.draw_weapon(id)
	elif main.selected != id:
		main.select_item(id)
	Sfx.play("ui_click", 0.5)


# ---------------------------------------------------------------- Takt
func takt(dt: float) -> void:
	_t += dt
	var ls: Vector2 = Eingabe.stick(0)
	var rs: Vector2 = Eingabe.stick(1)
	if ring != "":
		ring_t += dt
		var r: Vector2 = rs if rs.length() > ls.length() else ls
		if r.length() > 0.45 and not ring_liste.is_empty():
			var n := posmod(roundi((r.angle() + PI * 0.5) / TAU * ring_liste.size()), ring_liste.size())
			if n != ring_n:
				ring_n = n
				Sfx.play("ui_click", 0.35)
				Eingabe.ruckeln(0.15, 0.0, 0.03)
		return
	# gehaltene Knöpfe
	for a in ["leiste_l", "leiste_r"]:
		if _seit.has(a) and _t - float(_seit[a]) > LANG:
			_ring_auf("menue" if a == "leiste_l" else "leiste")
			return
	if _seit.has("tier") and not main.bau.an() and _t - float(_seit["tier"]) > LANG:
		Eingabe.halt["aufheben"] = true
	if _seit.has("benutzen") and _halt_maus == 0 and not _tief and _t - float(_seit["benutzen"]) > 0.42:
		_tief = true
		_taste(KEY_P)
		Eingabe.ruckeln(0.2, 0.0, 0.05)
	for a in ["hoch", "runter", "dreh_l", "dreh_r"]:
		if _seit.has(a):
			_wdh -= dt
			if _wdh <= 0.0:
				var zoomt: bool = a in ["hoch", "runter"] and not main.bau.an()
				_wdh = 0.05 if zoomt else 0.22
				_kreuz(a, false)
	if main.view.fp:
		_ego(rs, dt)
	else:
		_ziel(ls, rs, dt)


# ---------------------------------------------------------------- Ich-Ansicht: umsehen
func _ego(rs: Vector2, dt: float) -> void:
	Eingabe.ziel = Vector2(-1, -1)
	var v = main.view
	var l := rs.length()
	_voll = minf(_voll + dt, 0.5) if l > 0.93 else maxf(_voll - dt * 4.0, 0.0)
	if l <= 0.0:
		return
	var f := 0.22 + 0.78 * l * l
	f *= 1.0 + _voll * 0.9                       # am Anschlag schneller, damit man sich zügig umdreht
	if Eingabe.zielhilfe and main.weapon != "":
		var g := _feind(main.player_pos / T, Vector2(-sin(v.yaw), -cos(v.yaw)), 24.0, 0.12)
		if not g.is_empty():
			f *= 0.5                              # am Gegner wird der Blick träger
	var d := rs / l * l * f * dt * float(Eingabe.blick)
	v.yaw = wrapf(v.yaw - d.x * 3.3, 0.0, TAU)
	v.yaw_target = v.yaw
	v.fp_pitch = clampf(v.fp_pitch - d.y * 2.1 * (-1.0 if Eingabe.y_um else 1.0), -1.45, 1.3)
	if not main.moving:
		main.facing = Vector2(-sin(v.yaw), -cos(v.yaw)).angle()


# ---------------------------------------------------------------- Draufsicht: Zielpunkt
func _ziel(ls: Vector2, rs: Vector2, dt: float) -> void:
	var me: Vector2 = main.player_pos / T
	var l := rs.length()
	var bau = main.bau
	var baut: bool = main.selected != "" or bau.an() or _hand()
	var rw: Vector2 = main.view.rotate_input(rs)
	frisch = 0.0 if l > 0.0 else frisch + dt
	if main.weapon != "" and not baut:
		if l > 0.3:
			_ziel_dir = rw.normalized()
		elif ls != Vector2.ZERO and frisch > 0.7:
			_ziel_dir = Vector2.from_angle(main.facing)
		ziel_w = me + _ziel_dir * Aim
		if Eingabe.zielhilfe:
			var g := _feind(me, _ziel_dir, float(Data.WEAPONS[main.weapon]["range"]), 0.24 if l > 0.3 else 1.1)
			if not g.is_empty():
				ziel_w = g["pos"] / T
				if l <= 0.3:
					_ziel_dir = (ziel_w - me).normalized()
		aus = _ziel_dir * 2.0
		_setze(ziel_w)
		return
	if l > 0.0:
		var weit: float = main.view.dist / 39.0
		aus += rw / l * lerpf(2.0, 17.0, pow(l, 1.7)) * clampf(weit, 0.6, 2.2) * dt * float(Eingabe.zeiger)
	elif not baut and ls.length() > 0.2 and frisch > 0.35:
		aus = aus.lerp(Vector2.from_angle(main.facing) * 1.6, 1.0 - exp(-dt * 9.0))      # beim Gehen liegt das Ziel vor der Figur
	var weite: float = 10.0 + main.reach_bonus() if not bau.an() else 26.0
	aus = aus.limit_length(weite)
	# auf dem Bildschirm bleiben
	var vs: Vector2 = main.get_viewport().get_visible_rect().size
	var feld := Rect2(vs * Vector2(0.05, 0.08), vs * Vector2(0.90, 0.80))
	for i in 30:
		if feld.has_point(_schirm(me + aus)) or aus.length() < 0.3:
			break
		aus *= 0.95
	ziel_w = me + aus
	if _halt_maus == 2 and not baut:
		# beim Abreißen bleibt das Ziel stehen, sonst spränge es gleich aufs nächste Gebäude
		if l <= 0.0:
			ziel_w = _fest
	elif (not baut or main.kabel.an()) and frisch > 0.10:
		ziel_w = _magnet(ziel_w)
	_setze(ziel_w)


func _hoehe(p: Vector2) -> float:
	var w = main.world
	var h: float = w.height_at(p)
	return h if w.bau.list.is_empty() else maxf(h, w.bau.surf(p.x, p.y, main.foot_y))


func _schirm(p: Vector2) -> Vector2:
	return main.view.unproject(Vector3(p.x, _hoehe(p), p.y))


func _setze(p: Vector2) -> void:
	Eingabe.ziel = _schirm(p)


## springt auf das nächste Brauchbare: Gebäude, Wrackteil, Tier, Erz oder Baum
func _magnet(p: Vector2) -> Vector2:
	var t := Vector2i(p.floor())
	var best := p
	var bd := 1.9
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			var q := t + Vector2i(dx, dy)
			var g := _wert(q)
			if g < 0.0:
				continue
			var m := Vector2(q) + Vector2(0.5, 0.5)
			var d := (p.clamp(Vector2(q), Vector2(q) + Vector2.ONE)).distance_to(p) + g
			if m == _haft:
				d -= 0.3
			if d < bd:
				bd = d
				best = m
	for a in main.world.tiere.liste:
		var d2: float = p.distance_to(a["pos"]) - 0.35
		if d2 < minf(bd, 1.4) and a["hoch"] < 1.4 and not Tiere.ARTEN[a["art"]].get("schwarm", false):
			bd = d2
			best = a["pos"]
	_haft = best
	return best


## Aufschlag je nach Wichtigkeit, -1 = nichts
func _wert(q: Vector2i) -> float:
	var w = main.world
	var b = w.building_at(q)
	if b != null:
		return 0.7 if Data.is_belt(b.type) or b.type in ["pipe", "pole", "medium_pole", "pipe_tunnel", "wall"] else 0.0
	if not w.hz.feature_at(q).is_empty():
		return 0.0
	return 0.35 if main._minable_nature(q) else -1.0


## nächster Gegner in einem Winkel um die Zielrichtung (Kacheln)
func _feind(me: Vector2, dir: Vector2, weit: float, winkel: float) -> Dictionary:
	var best := {}
	var bd := INF
	for c in main.world.hz.creatures:
		var r: Vector2 = c["pos"] / T - me
		var l := r.length()
		if l > weit or l < 0.1:
			continue
		var w := absf(r.angle_to(dir))
		if w > winkel + 0.5 / l:
			continue
		if l * (1.0 + w * 2.0) < bd:
			bd = l * (1.0 + w * 2.0)
			best = c
	return best


# ---------------------------------------------------------------- Ringmenüs
func _ring_auf(art: String) -> void:
	ring = art
	ring_n = -1
	ring_t = 0.0
	ring_liste = []
	Sfx.play("ui_open", 0.5)
	if _halt_maus != 0:
		_los_maus()
	Eingabe.halt.erase("abbau")
	if art == "leiste":
		var w = main.world
		for i in w.hotbar_size():
			var id: String = w.hotbar[i]
			ring_liste.append({"bild": Gfx.icon(id) if id != "" else null, "text": Data.item_name(id) if id != "" else "Leere Hand", "zahl": w.inv_count(id) if id != "" else -1, "tu": func(): waehle(id)})
			if id != "" and (id == main.selected or id == main.weapon):
				ring_n = i
		return
	var multi: bool = Net.is_multi()
	for z in [["lab", "Forschung", KEY_T], ["bau", "Hallen bauen", KEY_Y], ["copper_cable", "Kabel ziehen", KEY_C], ["plan", "Baupläne", KEY_F2], ["buch", "Rezeptbuch", KEY_F3], ["fern", "Fernverkehr", KEY_F4], ["log", "Logbuch", KEY_F6], ["pokal", "Erfolge", KEY_F7], ["foto", "Fotomodus", KEY_F8], ["habitat", "Neue Heimat", KEY_F10], ["pistol", "Waffe wechseln", KEY_U], ["rover", "Rover", KEY_B], ["tier", "Partner", -1], ["sonar", "Sonar-Roboter", KEY_J],
			["marker", "Marker setzen", KEY_K], ["ping", "Ping für alle", KEY_N], ["chat", "Nachricht", KEY_ENTER], ["dach", "Dächer ein/aus", KEY_X], ["statistik", "Statistik", KEY_G], ["stoerung", "Störungen", KEY_O], ["aufgaben", "Aufgaben", KEY_L], ["hilfe", "Hilfe", KEY_F1]]:
		if not multi and z[0] in ["ping", "chat"] or z[0] == "habitat" and main.world.heimat == null:
			continue
		var k: int = z[2]
		ring_liste.append({"zeichen": z[0], "bild": Gfx.icon(z[0]) if z[0] in ["lab", "pistol", "rover", "copper_cable", "habitat"] else null, "text": z[1], "tu": (func(): ui.tier_win.umschalten()) if k < 0 else (func(): _taste(k))})


func _ring_wahl() -> void:
	var n := ring_n
	ring = ""
	if n >= 0 and n < ring_liste.size():
		Eingabe.ruckeln(0.25, 0.0, 0.05)
		(ring_liste[n]["tu"] as Callable).call()
	else:
		Sfx.play("ui_close", 0.4)


# ---------------------------------------------------------------- Ereignisse an das Spiel
func _maus(k: int, an: bool) -> void:
	# erst das Ziel nachführen: die Eingabe kommt vor dem nächsten Bild
	var mp: Vector2 = main.mouse_world()
	main.hover_tile = main.kachel_bei(mp)
	var ev := InputEventMouseButton.new()
	ev.device = Eingabe.SELBST
	ev.button_index = k
	ev.pressed = an
	if an:
		_halt_maus = 1 if k == MOUSE_BUTTON_LEFT else 2
		main._unhandled_input(ev)
	else:
		_halt_maus = 0
		main._input(ev)


func _los_maus() -> void:
	_maus(MOUSE_BUTTON_LEFT if _halt_maus == 1 else MOUSE_BUTTON_RIGHT, false)


func _taste(k: int, umschalt := false) -> void:
	var mp: Vector2 = main.mouse_world()
	main.hover_tile = main.kachel_bei(mp)
	var ev := InputEventKey.new()
	ev.device = Eingabe.SELBST
	ev.keycode = k
	ev.shift_pressed = umschalt
	ev.pressed = true
	main._unhandled_input(ev)


# ---------------------------------------------------------------- Knopfhilfen
## [[Zeichen, Text], …] passend zur Lage
func hilfen() -> Array:
	var e = Eingabe
	var A: String = e.knopf_text("benutzen")
	var B: String = e.knopf_text("zurueck")
	var X: String = e.knopf_text("tier")
	var RT_: String = e.knopf_text("bauen")
	var LT_: String = e.knopf_text("abbauen")
	if ring != "":
		return [[char(e.STICK_R), "wählen"], [e.knopf_text("leiste_l" if ring == "menue" else "leiste_r"), "loslassen: nehmen"], [B, "abbrechen"]]
	if main.kabel.an():
		return [[RT_, "Kabel anlegen" if main.kabel.haelt() else "Kabel nehmen"], [LT_, "loslassen" if main.kabel.haelt() else "Kabel abnehmen"], [char(e.KREUZ_QUER), "Mastart"], [B, "zurück"]]
	if _hand():
		return [[A, "verbinden"], [B, "abbrechen"]]
	if main.bau.an():
		return []
	if main.planer.an():
		return [[RT_, "einsetzen"], [char(e.KREUZ_QUER), "drehen"], [B, "fertig"]] if main.planer.art == "einfuegen" else [[RT_, "halten und aufziehen"], [B, "abbrechen"]]
	var o := []
	if main.selected != "":
		o = [[RT_, "bauen"], [char(e.KREUZ_QUER), "drehen"], [LT_, "abbauen"], [B, "ablegen"]]
		return o
	if main.weapon != "":
		o = [[RT_, "feuern"], [char(e.STICK_R), "umsehen" if main.view.fp else "zielen"], [B, "wegstecken"]]
	var w = main.world
	var t: Vector2i = main.hover_tile
	var b = w.building_at(t)
	if main.riding:
		o.append([X, "aussteigen"])
	else:
		if b != null:
			o.append([A, "öffnen"])
			if main.weapon == "" and not main.tank(b).is_empty():
				o.append([RT_, "nachfüllen"])
			if b.type != "ship":
				o.append([LT_, "abbauen"])
		elif not w.hz.feature_at(t).is_empty() and w.hz.feature_at(t)[0] == "wreck":
			o.append([A, "durchsuchen"])
		elif main._minable_nature(t) or main._minable_nature(main._space_target()):
			o.append([LT_, "abbauen"])
		var a: Variant = main.tier_nah(Tiere.NAH + 0.6)
		if a != null:
			o.append([X, ("%s versorgen" % a["p"]["name"]) if a.has("p") else ("%s füttern" % Tiere.ARTEN[a["art"]]["name"])])
		elif rover_nah():
			o.append([X, "Rover"])
	if main.luft and not main.jet().is_empty():
		o.push_front([A, "halten: fliegen"])
	elif springt():
		o = o.filter(func(q): return q[0] != A)
		o.append([A, "springen"])
	if main.weapon == "":
		o.append([e.knopf_text("inventar"), "Inventar"])
		o.append([e.knopf_text("leiste_l"), "halten: Menü"])
	return o

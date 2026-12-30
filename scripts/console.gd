extends CanvasLayer
## Spielkonsole: öffnen/schließen mit ^ (Taste links neben der 1).
## Befehle siehe KONSOLE.md oder in der Konsole „help“.

var main = null            # main.gd
var panel: PanelContainer
var out: RichTextLabel
var input: LineEdit
var history: Array = []
var hist_i := -1

const HELP := [
	["help [befehl]", "Hilfe anzeigen"],
	["give <gegenstand> [anzahl]", "Gegenstand ins Inventar (z. B. give eisenplatte 100)"],
	["give all [anzahl]", "Von jedem Gegenstand etwas (Standard 50)"],
	["take <gegenstand> [anzahl]", "Gegenstand aus dem Inventar entfernen"],
	["clearinv", "Inventar leeren"],
	["items [filter]", "Gegenstände mit ID und Namen auflisten"],
	["research <tech|all>", "Forschung sofort abschließen"],
	["techs", "Alle Forschungen mit Status auflisten"],
	["unlock <rezept|all>", "Rezept/Gebäude freischalten"],
	["aurora [fill|prozent]", "Reparaturstand der AURORA anzeigen oder alles liefern"],
	["time [hh:mm|tag|nacht]", "Uhrzeit anzeigen oder setzen"],
	["weather <clear|rain|sandstorm|storm|meteors> [sek]", "Wetter setzen"],
	["evolution [0-1]", "Stärke der Kreaturen anzeigen/setzen"],
	["killall", "Alle Kreaturen auf der Karte entfernen"],
	["god", "Unverwundbar an/aus"],
	["heal", "Gesundheit und Schild auffüllen"],
	["speed [faktor]", "Laufgeschwindigkeit (1 = normal)"],
	["jetpack [unbegrenzt|normal|1|2|3|aus]", "Jetpack: Tank unbegrenzt, Stufe anlegen oder ablegen"],
	["timescale [faktor]", "Spielgeschwindigkeit (1 = normal, max. 10)"],
	["tp <x> <y> | tp ship", "Teleportieren (Kachel-Koordinaten)"],
	["pos", "Eigene Position anzeigen"],
	["reveal [radius]", "Karte aufdecken (Radius in Chunks, Standard 12)"],
	["survey [radius|all]", "Bodenschätze aufdecken (Radius in Feldern, Standard 40; all = ganze bekannte Karte)"],
	["bots [go|home|auto|add mk1|add mk2]", "Sonar-Roboter anzeigen, losschicken, zurückrufen, hinzufügen"],
	["leistung [an|aus|links|rechts]", "Leistungsanzeige unten in der Ecke: FPS, CPU, GPU, RAM"],
	["music [next|list|stop|play <nr>]", "Musik: aktuellen Titel zeigen, weiter, Liste, stoppen, Titel wählen"],
	["set <einstellung> <wert>", "Einstellung ändern (siehe „settings“)"],
	["settings", "Alle Einstellungen mit aktuellem Wert"],
	["save", "Spiel speichern"],
	["seed", "Welt-Seed anzeigen"],
	["version", "Spielversion anzeigen"],
	["cls", "Konsole leeren"],
	["quit", "Spiel beenden"],
]

const CHEATS := ["give", "take", "clearinv", "research", "unlock", "aurora", "time", "weather", "evolution",
	"killall", "god", "heal", "speed", "jetpack", "timescale", "tp", "reveal", "survey"]


func _ready() -> void:
	layer = 90
	panel = PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	panel.offset_bottom = 380
	panel.visible = false
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.035, 0.05, 0.92)
	sb.border_color = Color(1.0, 0.65, 0.2, 0.8)
	sb.border_width_bottom = 2
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	panel.add_theme_stylebox_override("panel", sb)
	add_child(panel)
	var v := VBoxContainer.new()
	panel.add_child(v)
	out = RichTextLabel.new()
	out.bbcode_enabled = true
	out.scroll_following = true
	out.selection_enabled = true
	out.size_flags_vertical = Control.SIZE_EXPAND_FILL
	out.add_theme_font_size_override("normal_font_size", 15)
	out.add_theme_font_size_override("bold_font_size", 15)
	v.add_child(out)
	input = LineEdit.new()
	input.placeholder_text = "Befehl eingeben … (help für Hilfe, Tab ergänzt, ↑/↓ Verlauf)"
	input.add_theme_font_size_override("font_size", 16)
	input.text_submitted.connect(_submit)
	input.text_changed.connect(_strip_caret)
	input.gui_input.connect(_input_keys)
	v.add_child(input)
	_print("[color=#ffb347][b]Stranded Foundry – Konsole[/b][/color]  ·  „help“ zeigt alle Befehle  ·  ^ schließt")


func _exit_tree() -> void:
	Engine.time_scale = 1.0


## „^“ und „`“ (Konsolentaste/Tottaste) nie in die Eingabe übernehmen
func _strip_caret(t: String) -> void:
	if t.contains("^") or t.contains("`"):
		var col := input.caret_column
		input.text = t.replace("^", "").replace("`", "")
		input.caret_column = mini(col, input.text.length())


func is_open() -> bool:
	return panel.visible


func toggle() -> void:
	panel.visible = not panel.visible
	if panel.visible:
		input.clear()
		input.call_deferred("grab_focus")
	else:
		input.release_focus()


func _input(event: InputEvent) -> void:
	if main != null and not main.bereit:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var k: InputEventKey = event
		# Nur die Taste selbst (links neben der 1). Auf deutschen Tastaturen ist ^ eine Tottaste:
		# Windows schickt das Zeichen „^“ beim nächsten Buchstaben noch einmal – das darf nicht schließen.
		if k.physical_keycode == KEY_QUOTELEFT and k.unicode != 94:
			toggle()
			get_viewport().set_input_as_handled()
		elif k.keycode == KEY_ESCAPE and panel.visible:
			toggle()
			get_viewport().set_input_as_handled()


func _input_keys(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed):
		return
	match event.keycode:
		KEY_UP:
			if not history.is_empty():
				hist_i = clampi(hist_i - 1 if hist_i >= 0 else history.size() - 1, 0, history.size() - 1)
				input.text = history[hist_i]
				input.caret_column = input.text.length()
			input.accept_event()
		KEY_DOWN:
			if hist_i >= 0:
				hist_i += 1
				if hist_i >= history.size():
					hist_i = -1
					input.text = ""
				else:
					input.text = history[hist_i]
				input.caret_column = input.text.length()
			input.accept_event()
		KEY_TAB:
			_complete()
			input.accept_event()


func _print(t: String) -> void:
	out.append_text(t + "\n")


func _ok(t: String) -> void:
	_print("[color=#8fe388]" + t + "[/color]")


func _err(t: String) -> void:
	_print("[color=#ff7a6b]" + t + "[/color]")


func _submit(text: String) -> void:
	text = text.strip_edges()
	input.clear()
	if text == "":
		return
	if history.is_empty() or history[-1] != text:
		history.append(text)
	hist_i = -1
	_print("[color=#9aa4b8]> " + text.replace("[", "[lb]") + "[/color]")
	run(text)


## Führt einen Befehl aus (auch für Tests nutzbar)
func run(text: String) -> void:
	var parts := text.split(" ", false)
	if parts.is_empty():
		return
	var cmd := parts[0].to_lower()
	var args: Array = []
	for i in range(1, parts.size()):
		args.append(parts[i])
	if cmd in CHEATS and Net.is_client():
		_err("Im Mehrspieler können nur der Host bzw. der Server solche Befehle ausführen.")
		return
	if not has_method("_cmd_" + cmd):
		_err("Unbekannter Befehl „%s“ – „help“ zeigt alle Befehle." % cmd)
		return
	call("_cmd_" + cmd, args)
	if main != null and main.ui != null:
		main.ui.refresh(true)


# ---------------------------------------------------------------- Hilfen
func _w():
	return main.world


func _num(s, def: float) -> float:
	if s == null or not str(s).is_valid_float():
		return def
	return float(s)


## Gegenstand per ID, deutschem Namen oder eindeutigem Teilwort finden
func find_item(q: String) -> String:
	q = q.to_lower().replace("_", " ")
	var exact := []
	var part := []
	for id in Data.items:
		if not Data.gibt_es(id):
			continue
		var n: String = str(Data.items[id]["name"]).to_lower()
		var idn: String = str(id).replace("_", " ")
		if idn == q or n == q:
			exact.append(id)
		elif idn.contains(q) or n.contains(q):
			part.append(id)
	if exact.size() >= 1:
		return exact[0]
	if part.size() == 1:
		return part[0]
	if part.size() > 1:
		var names := []
		for id in part.slice(0, 12):
			names.append("%s (%s)" % [Data.item_name(id), id])
		_err("Mehrdeutig: " + ", ".join(names))
		return "?"
	return ""


func _item_arg(args: Array) -> Array:
	# Mehrwortige Namen erlauben: „give rohes eisen 5“ → Name = alles außer letzter Zahl
	var n := 1
	var words := args.duplicate()
	if words.size() > 1 and str(words[-1]).is_valid_int():
		n = int(words.pop_back())
	return [" ".join(words), n]


func _complete() -> void:
	var t := input.text
	var parts := t.split(" ")
	var cands := []
	if parts.size() <= 1:
		for h in HELP:
			var c: String = h[0].split(" ")[0]
			if c.begins_with(t.to_lower()) and not c in cands:
				cands.append(c)
	elif parts[0].to_lower() in ["give", "take"] and parts.size() == 2:
		for id in Data.items:
			if str(id).begins_with(parts[1].to_lower()):
				cands.append(id)
	elif parts[0].to_lower() == "research" and parts.size() == 2:
		for id in Data.TECHS:
			if str(id).begins_with(parts[1].to_lower()):
				cands.append(id)
	elif parts[0].to_lower() == "set" and parts.size() == 2:
		for k in _settings_keys():
			if k.begins_with(parts[1].to_lower()):
				cands.append(k)
	if cands.size() == 1:
		parts[parts.size() - 1] = cands[0]
		input.text = " ".join(parts) + " "
		input.caret_column = input.text.length()
	elif cands.size() > 1:
		cands.sort()
		_print("[color=#9aa4b8]" + "  ".join(cands.slice(0, 40)) + "[/color]")


# ---------------------------------------------------------------- Befehle
func _cmd_help(args: Array) -> void:
	var f: String = args[0].to_lower() if args.size() > 0 else ""
	for h in HELP:
		if f == "" or h[0].begins_with(f):
			_print("[color=#ffd27a]%s[/color]  –  %s" % [h[0], h[1]])


func _cmd_give(args: Array) -> void:
	if args.is_empty():
		_err("Benutzung: give <gegenstand> [anzahl]  ·  give all [anzahl]")
		return
	if str(args[0]).to_lower() == "all":
		var n := int(_num(args[1] if args.size() > 1 else null, 50))
		for id in Data.items:
			_w().inv_add(id, n)
		_ok("Je %d Stück von allen %d Gegenständen erhalten." % [n, Data.items.size()])
		return
	var a := _item_arg(args)
	var id := find_item(a[0])
	if id == "?":
		return
	if id == "":
		_err("Gegenstand „%s“ nicht gefunden – „items“ listet alle." % a[0])
		return
	_w().inv_add(id, a[1])
	Sfx.play("pickup", 0.6)
	_ok("+%d %s (jetzt %d)" % [a[1], Data.item_name(id), _w().inv_count(id)])


func _cmd_take(args: Array) -> void:
	if args.is_empty():
		_err("Benutzung: take <gegenstand> [anzahl]")
		return
	var a := _item_arg(args)
	var id := find_item(a[0])
	if id == "" or id == "?":
		if id == "":
			_err("Gegenstand „%s“ nicht gefunden." % a[0])
		return
	var n: int = mini(a[1], _w().inv_count(id))
	_w().inv_add(id, -n)
	_ok("-%d %s" % [n, Data.item_name(id)])


func _cmd_clearinv(_args: Array) -> void:
	_w().inventory.clear()
	_ok("Inventar geleert.")


func _cmd_items(args: Array) -> void:
	var f: String = " ".join(args).to_lower()
	var ids := Data.items.keys()
	ids.sort()
	var n := 0
	for id in ids:
		var nm := Data.item_name(id)
		if f == "" or str(id).contains(f) or nm.to_lower().contains(f):
			_print("[color=#ffd27a]%s[/color]  %s  [color=#9aa4b8](%d im Inventar)[/color]" % [id, nm, _w().inv_count(id)])
			n += 1
	_print("[color=#9aa4b8]%d Gegenstände[/color]" % n)


func _cmd_research(args: Array) -> void:
	if args.is_empty():
		_err("Benutzung: research <tech|all>  ·  „techs“ listet alle")
		return
	var w = _w()
	var q: String = " ".join(args).to_lower()
	if q == "all":
		var n := 0
		var guard := 0
		while guard < 100:
			guard += 1
			var done_any := false
			for id in Data.TECHS:
				if not w.researched.has(id) and not Data.TECHS[id].has("endlos"):
					w._complete(id)
					n += 1
					done_any = true
			if not done_any:
				break
		_ok("%d Forschungen abgeschlossen." % n)
		return
	var tid := ""
	for id in Data.TECHS:
		if str(id) == q or str(Data.TECHS[id]["name"]).to_lower() == q:
			tid = id
	if tid == "":
		for id in Data.TECHS:
			if str(id).contains(q) or str(Data.TECHS[id]["name"]).to_lower().contains(q):
				tid = id
				break
	if tid == "":
		_err("Forschung „%s“ nicht gefunden – „techs“ listet alle." % q)
		return
	if w.researched.has(tid):
		_print("„%s“ ist schon erforscht." % Data.TECHS[tid]["name"])
		return
	w._complete(tid)
	_ok("Erforscht: " + Data.TECHS[tid]["name"])


func _cmd_techs(_args: Array) -> void:
	var w = _w()
	for id in Data.TECHS:
		if Data.TECHS[id].has("endlos") and not w.researched.has(id) and not w.tech_available(id):
			continue
		var st := "[color=#8fe388]erforscht[/color]" if w.researched.has(id) else ("[color=#ffd27a]verfügbar[/color]" if w.tech_available(id) else "[color=#9aa4b8]gesperrt[/color]")
		_print("%s  %s  –  %s" % [id, Data.TECHS[id]["name"], st])


func _cmd_unlock(args: Array) -> void:
	if args.is_empty():
		_err("Benutzung: unlock <rezept|all>")
		return
	var w = _w()
	var q := str(args[0]).to_lower()
	if q == "all":
		for r in Data.tech_of:
			w.unlocked[r] = true
		_ok("Alle Rezepte und Gebäude freigeschaltet (%d)." % Data.tech_of.size())
		return
	var id := find_item(" ".join(args))
	if id == "" or id == "?":
		if id == "":
			_err("„%s“ nicht gefunden." % q)
		return
	w.unlocked[id] = true
	_ok("Freigeschaltet: " + Data.item_name(id))


func _cmd_aurora(args: Array) -> void:
	var s = main.ship
	if s == null:
		_err("Keine AURORA gefunden.")
		return
	if args.size() > 0 and str(args[0]).to_lower() in ["fill", "voll", "100"]:
		for r in Data.REPAIR:
			while s.accepts(r[0]):
				s.insert(r[0])
		_ok("AURORA vollständig beliefert – sie kann starten.")
		return
	_print("AURORA: %d %% repariert" % int(s.progress_frac() * 100.0))
	for r in Data.REPAIR:
		_print("  %s: %d / %d" % [Data.item_name(r[0]), s.delivered.get(r[0], 0), r[1]])


func _cmd_time(args: Array) -> void:
	var w = _w()
	var day: float = w.DAY_LENGTH
	if args.is_empty():
		var h := fmod(w.time / day * 24.0 + 12.0, 24.0)
		_print("Uhrzeit: %02d:%02d  ·  Tag %d" % [int(h), int(fmod(h, 1.0) * 60.0), int(w.time / day) + 1])
		return
	var a := str(args[0]).to_lower()
	var hh := 0.0
	if a in ["tag", "day", "mittag"]:
		hh = 12.0
	elif a in ["nacht", "night", "mitternacht"]:
		hh = 0.0
	elif a in ["morgen", "morning"]:
		hh = 7.0
	elif a in ["abend", "evening"]:
		hh = 19.0
	elif a.contains(":"):
		hh = float(a.get_slice(":", 0)) + float(a.get_slice(":", 1)) / 60.0
	elif a.is_valid_float():
		hh = float(a)
	else:
		_err("Benutzung: time [hh:mm|tag|nacht|morgen|abend]")
		return
	var frac := fposmod(hh - 12.0, 24.0) / 24.0
	var base := floorf(w.time / day) * day
	var nt := base + frac * day
	if nt < w.time:
		nt += day
	w.time = nt
	_ok("Uhrzeit auf %02d:%02d gesetzt." % [int(hh), int(fmod(hh, 1.0) * 60.0)])


func _cmd_weather(args: Array) -> void:
	var opts := ["clear", "rain", "sandstorm", "storm", "meteors"]
	if args.is_empty() or not str(args[0]).to_lower() in opts:
		_print("Wetter: %s  ·  Benutzung: weather <%s> [sekunden]" % [_w().hz.weather, "|".join(opts)])
		return
	var wtr := str(args[0]).to_lower()
	var dur := _num(args[1] if args.size() > 1 else null, 120.0)
	if Net.is_multi():
		Net.server_event("weather", [wtr, dur])
	else:
		_w().hz.set_weather(wtr, dur)
		_w().message.emit("Wetter: " + str(_w().hz.WEATHER_NAMES.get(wtr, wtr)))
	_ok("Wetter: %s für %d s" % [wtr, int(dur)])


func _cmd_evolution(args: Array) -> void:
	var hz = _w().hz
	if args.is_empty():
		_print("Evolution: %.2f" % hz.evolution)
		return
	hz.evolution = clampf(_num(args[0], hz.evolution), 0.0, 1.0)
	_ok("Evolution auf %.2f gesetzt." % hz.evolution)


func _cmd_killall(_args: Array) -> void:
	var hz = _w().hz
	var n: int = hz.creatures.size() if "creatures" in hz else 0
	if "creatures" in hz:
		hz.creatures.clear()
	_ok("%d Kreaturen entfernt." % n)


func _cmd_god(_args: Array) -> void:
	main.cheat_god = not main.cheat_god
	_ok("Unverwundbar: " + ("AN" if main.cheat_god else "AUS"))


func _cmd_heal(_args: Array) -> void:
	main.player_hp = main.MAX_HP
	main.shield_hp = main.shield_max()
	_ok("Gesundheit aufgefüllt.")


func _cmd_speed(args: Array) -> void:
	if args.is_empty():
		_print("Laufgeschwindigkeit: %.1f×" % main.cheat_speed)
		return
	main.cheat_speed = clampf(_num(args[0], 1.0), 0.1, 10.0)
	_ok("Laufgeschwindigkeit: %.1f×" % main.cheat_speed)


func _cmd_jetpack(args: Array) -> void:
	var a: String = str(args[0]).to_lower() if args.size() > 0 else ""
	var ids := ["jetpack", "jetpack_2", "jetpack_3"]
	match a:
		"unbegrenzt", "unendlich", "inf", "unlimited", "infinite":
			main.jet_inf = true
			if main.jet().is_empty():
				_jetpack_an("jetpack_3")
			_ok("Jetpack: Tank unbegrenzt (zurück mit „jetpack normal“)")
		"normal", "begrenzt", "limited":
			main.jet_inf = false
			_ok("Jetpack: Der Tank leert sich wieder")
		"1", "2", "3":
			_jetpack_an(ids[int(a) - 1])
			_ok("%s angelegt" % Data.item_name(ids[int(a) - 1]))
		"aus", "off", "0":
			for i in Data.SUIT_SLOTS:
				if Data.JETS.has(_w().suit[i]):
					main.unequip(i)
			main.jet_inf = false
			_ok("Jetpack abgelegt")
		"":
			var j: Dictionary = main.jet()
			_print("Jetpack: %s · Tank %s" % ["keins angelegt" if j.is_empty() else "Stufe %d" % j["stufe"], "unbegrenzt" if main.jet_inf else "%d %%" % int(main.jet_tank * 100)])
		_:
			_err("Benutzung: jetpack [unbegrenzt|normal|1|2|3|aus]")


func _jetpack_an(id: String) -> void:
	var w = _w()
	for i in Data.SUIT_SLOTS:
		if w.suit[i] == id:
			return
	if not Data.JETS.keys().any(func(k): return k in w.suit) and not "" in w.suit:
		main.unequip(Data.SUIT_SLOTS - 1)
	w.inv_add(id, 1)
	main.equip(id)


func _cmd_timescale(args: Array) -> void:
	if args.is_empty():
		_print("Spielgeschwindigkeit: %.2f×" % Engine.time_scale)
		return
	Engine.time_scale = clampf(_num(args[0], 1.0), 0.1, 10.0)
	_ok("Spielgeschwindigkeit: %.2f×" % Engine.time_scale)


func _cmd_tp(args: Array) -> void:
	var T: float = Data.TILE
	var p := Vector2.ZERO
	if args.size() == 1 and str(args[0]).to_lower() in ["ship", "aurora", "home"]:
		p = main.ship.center_px() + Vector2(0, Data.schiff_vor() * T)
	elif args.size() >= 2 and str(args[0]).is_valid_float() and str(args[1]).is_valid_float():
		p = Vector2(float(args[0]) + 0.5, float(args[1]) + 0.5) * T
	else:
		_err("Benutzung: tp <x> <y>  ·  tp ship")
		return
	main.player_pos = p
	main.player_prev = p
	main.view_center = p
	_w().chart_around(p / T, _w().CHART_R + 0.4, true)
	_ok("Teleportiert nach %d, %d" % [floori(p.x / T), floori(p.y / T)])


func _cmd_pos(_args: Array) -> void:
	var T: float = Data.TILE
	_print("Position: %d, %d (Kacheln)" % [floori(main.player_pos.x / T), floori(main.player_pos.y / T)])


func _cmd_reveal(args: Array) -> void:
	var r := _num(args[0] if args.size() > 0 else null, 12.0)
	_w().chart_around(main.player_pos / Data.TILE, r, true)
	_ok("Karte im Umkreis von %d Chunks aufgedeckt." % int(r))


func _cmd_leistung(args: Array) -> void:
	var a: String = str(args[0]).to_lower() if args.size() > 0 else ("aus" if Settings.leistung != "" else "an")
	match a:
		"an", "on", "1", "links": Settings.leistung = "links"
		"rechts": Settings.leistung = "rechts"
		"aus", "off", "0": Settings.leistung = ""
		_:
			_err("Benutzung: leistung [an|aus|links|rechts]")
			return
	Settings.save_settings()
	main.leistung_zeigen()
	_ok("Leistungsanzeige aus." if Settings.leistung == "" else "Leistungsanzeige an, unten %s. CPU und GPU: Rechenzeit des Spiels je Bild." % Settings.leistung)


func _cmd_perf(args: Array) -> void:
	_cmd_leistung(args)


func _cmd_music(args: Array) -> void:
	var a: String = str(args[0]).to_lower() if args.size() > 0 else ""
	match a:
		"next", "weiter", "skip":
			Music.play_next()
		"stop":
			Music.stop()
			_ok("Musik gestoppt („music next“ startet wieder).")
			return
		"list", "liste":
			for i in Music.TRACKS.size():
				var t: Dictionary = Music.TRACKS[i]
				_print("%s%2d  %s – %s" % ["▶" if i == Music.current else " ", i + 1, t["title"], t["artist"]])
			return
		"play":
			var n := int(_num(args[1] if args.size() > 1 else null, 0))
			if n < 1 or n > Music.TRACKS.size():
				_err("Benutzung: music play <1–%d>" % Music.TRACKS.size())
				return
			Music.play_index(n - 1)
		"":
			pass
		_:
			_err("Benutzung: music [next|list|stop|play <nr>]")
			return
	var c: Dictionary = Music.current_info()
	if c.is_empty() or not Music.is_playing():
		_print("Gerade läuft keine Musik.")
	else:
		_print("♪ %s – %s  (%d:%02d / %d:%02d)  ·  Lautstärke %d %%" % [c["title"], c["artist"], int(c["pos"]) / 60, int(c["pos"]) % 60, int(c["len"]) / 60, int(c["len"]) % 60, int(Settings.vol_music * 100)])


func _cmd_survey(args: Array) -> void:
	var w = _w()
	if args.size() > 0 and str(args[0]).to_lower() == "all":
		for i in range(256, w.surveyed.size()):
			if w.surveyed[i] == 0:
				w.surveyed[i] = 1
		for sl in range(1, w.slot_c.size()):
			w.touched[sl] = 1
			w._write_chunk_pixels(w.slot_c[sl])
		w.map_dirty = true
		var mid: Vector2 = main.player_pos / Data.TILE
		w.surveyed_area.emit(Rect2i(Vector2i(mid.floor()) - Vector2i(300, 300), Vector2i(600, 600)))
		main.ui.on_new_world()
		_ok("Alle Bodenschätze der bekannten Karte aufgedeckt.")
		return
	var r := _num(args[0] if args.size() > 0 else null, 40.0)
	var found: Dictionary = w.survey_circle(main.player_pos / Data.TILE, r)
	var tot := 0
	for k in found:
		tot += int(found[k])
	_ok("Umkreis %d Felder erkundet – %d neue Erzfelder." % [int(r), tot])


func _cmd_bots(args: Array) -> void:
	var sv = _w().sv
	var a: String = str(args[0]).to_lower() if args.size() > 0 else ""
	match a:
		"go", "los":
			main.survey_command()
		"home", "zurück", "zurueck":
			Net.request("bots_recall", [])
		"auto", "selbst":
			Net.request("bots_auto", [not sv.auto])
		"add":
			if Net.is_client():
				_err("Nur der Host kann Roboter hinzufügen.")
				return
			var k: String = str(args[1]).to_lower() if args.size() > 1 else "mk1"
			if not sv.KINDS.has(k):
				_err("Benutzung: bots add mk1|mk2")
				return
			sv.add_bot(k)
			_ok(sv.KINDS[k]["name"] + " hinzugefügt.")
	for b in sv.bots:
		var st := {"idle": "bereit an der AURORA", "travel": "fliegt", "scan": "scannt", "home": "kehrt zurück"}
		_print("#%d %s – %s (%d, %d)" % [b["id"], sv.KINDS[b["kind"]]["name"], st.get(b["state"], b["state"]), int(b["pos"].x / Data.TILE), int(b["pos"].y / Data.TILE)])


func _cmd_seed(_args: Array) -> void:
	_print("Seed: %d" % _w().seed_value)


func _cmd_version(_args: Array) -> void:
	var b := str(ProjectSettings.get_setting("application/config/version", ""))
	_print("Stranded Foundry %s · Godot %s · Netzwerk %s" % [b if b != "" else "(Entwicklerversion)", Engine.get_version_info()["string"], Net.VERSION])


func _cmd_save(_args: Array) -> void:
	if Net.is_client():
		_err("Speichern kann nur der Host.")
		return
	main.save_game()
	_ok("Gespeichert.")


func _cmd_cls(_args: Array) -> void:
	out.clear()


func _cmd_clear(args: Array) -> void:
	_cmd_cls(args)


func _cmd_quit(_args: Array) -> void:
	get_tree().quit()


# ---------------------------------------------------------------- Einstellungen
func _settings_keys() -> Array:
	return ["fullscreen", "window", "resolution", "vsync", "fpslimit", "fps", "ui", "quality", "renderer", "renderscale",
		"fsr2", "shadows", "aa", "vegetation", "viewdist", "ssao", "glow", "strahlen", "clouds", "zoomspeed", "daynight", "intro", "edgescroll",
		"volume", "sfx", "ambient", "music"]


func _bool(s: String):
	s = s.to_lower()
	if s in ["1", "an", "on", "ja", "true", "yes"]:
		return true
	if s in ["0", "aus", "off", "nein", "false", "no"]:
		return false
	return null


func _cmd_settings(_args: Array) -> void:
	var ui_name := "Mittel"
	for u in Settings.UI_SIZES:
		if is_equal_approx(u[1], Settings.ui_scale):
			ui_name = u[0]
	var onoff := func(b): return "an" if b else "aus"
	var rows := [
		["window", Settings.WINDOW_MODES[Settings.window_mode], "fenster|vollbild|exklusiv"],
		["resolution", Settings.resolution, "z. B. 1920x1080 (Fenstergröße)"],
		["vsync", onoff.call(Settings.vsync), "an|aus"],
		["fpslimit", "unbegrenzt" if Settings.max_fps == 0 else str(Settings.max_fps), "0 = unbegrenzt, z. B. 60"],
		["quality", Settings.QUALITY_NAMES[Settings.quality] if Settings.quality >= 0 else "Benutzerdefiniert", "niedrig|mittel|hoch|ultra"],
		["renderer", "OpenGL" if Settings.renderer == "gl_compatibility" else "Vulkan", "vulkan|opengl (Neustart)"],
		["fsr2", Settings.FSR2_NAMES[Settings.fsr2], "0–3 (aus|qualitaet|ausgewogen|leistung)"],
		["renderscale", "%d %%" % int(Settings.render_scale * 100), "50–100"],
		["shadows", Settings.SHADOW_NAMES[Settings.shadows], "0–3 (aus|niedrig|mittel|hoch)"],
		["aa", Settings.AA_NAMES[Settings.aa], "0–3 (aus|fxaa|msaa2|msaa4)"],
		["vegetation", Settings.VEG_NAMES[Settings.vegetation], "0–3 (aus|wenig|normal|dicht)"],
		["viewdist", "%d %%" % int(Settings.view_dist * 100), "50–150"],
		["ssao", onoff.call(Settings.ssao), "an|aus"],
		["glow", onoff.call(Settings.glow), "an|aus"],
		["strahlen", onoff.call(Settings.strahlen), "an|aus"],
		["clouds", onoff.call(Settings.clouds), "an|aus"],
		["fps", "an" if Settings.show_fps else "aus", "an|aus"],
		["ui", "%s (%.2f)" % [ui_name, Settings.ui_scale], "klein|mittel|gross|sehrgross oder Zahl 0.5–2"],
		["zoomspeed", "%.1f" % Settings.zoom_speed, "0.5–2"],
		["daynight", "an" if Settings.day_night else "aus", "an|aus"],
		["intro", "an" if Settings.show_intro else "aus", "an|aus"],
		["edgescroll", "an" if Settings.edge_scroll else "aus", "an|aus"],
		["volume", "%d %%" % int(Settings.vol_master * 100), "0–100"],
		["sfx", "%d %%" % int(Settings.vol_sfx * 100), "0–100"],
		["ambient", "%d %%" % int(Settings.vol_ambient * 100), "0–100"],
		["music", "%d %%" % int(Settings.vol_music * 100), "0–100"],
	]
	for r in rows:
		_print("[color=#ffd27a]%s[/color] = %s   [color=#9aa4b8](%s)[/color]" % r)


func _cmd_set(args: Array) -> void:
	if args.size() < 2:
		_err("Benutzung: set <einstellung> <wert>  ·  „settings“ zeigt alle")
		return
	var k := str(args[0]).to_lower()
	var v := str(args[1]).to_lower()
	var b = _bool(v)
	match k:
		"fullscreen", "vollbild":
			if b == null:
				_err("Wert: an|aus")
				return
			Settings.window_mode = 1 if b else 0
		"window", "fenster":
			var wm := {"fenster": 0, "window": 0, "windowed": 0, "vollbild": 1, "fullscreen": 1, "randlos": 1, "exklusiv": 2, "exclusive": 2}
			if not wm.has(v):
				_err("Wert: fenster|vollbild|exklusiv")
				return
			Settings.window_mode = wm[v]
		"resolution", "aufloesung", "auflösung":
			if Settings.res_size(v) == Vector2i(1600, 900) and v != "1600x900":
				_err("Wert z. B. 1920x1080")
				return
			Settings.resolution = v
		"fpslimit", "maxfps":
			Settings.max_fps = clampi(int(_num(v, 0)), 0, 1000)
		"quality", "qualitaet", "qualität", "preset":
			var qn := {"niedrig": 0, "low": 0, "mittel": 1, "medium": 1, "hoch": 2, "high": 2, "ultra": 3}
			if not qn.has(v):
				_err("Wert: niedrig|mittel|hoch|ultra")
				return
			Settings.set_quality(qn[v])
		"renderer":
			if not v in ["vulkan", "opengl"]:
				_err("Wert: vulkan|opengl")
				return
			Settings.set_renderer("gl_compatibility" if v == "opengl" else "forward_plus")
			_print("Der Renderer wechselt beim nächsten Start.")
		"renderscale":
			Settings.render_scale = clampf(_num(v, 100) / 100.0, 0.5, 1.0)
			Settings.quality = -1
		"shadows", "schatten":
			var sn := {"aus": 0, "off": 0, "niedrig": 1, "low": 1, "mittel": 2, "medium": 2, "hoch": 3, "high": 3}
			Settings.shadows = sn[v] if sn.has(v) else clampi(int(_num(v, 2)), 0, 3)
			Settings.quality = -1
		"aa":
			var an := {"aus": 0, "off": 0, "fxaa": 1, "msaa2": 2, "msaa4": 3}
			Settings.aa = an[v] if an.has(v) else clampi(int(_num(v, 1)), 0, 3)
			Settings.quality = -1
		"vegetation", "gras":
			var vn := {"aus": 0, "off": 0, "wenig": 1, "low": 1, "normal": 2, "dicht": 3, "high": 3}
			Settings.vegetation = vn[v] if vn.has(v) else clampi(int(_num(v, 2)), 0, 3)
			Settings.quality = -1
		"viewdist", "sichtweite":
			Settings.view_dist = clampf(_num(v, 100) / 100.0, 0.5, 1.5)
			Settings.quality = -1
		"fsr2":
			var fn := {"aus": 0, "off": 0, "qualitaet": 1, "qualität": 1, "ausgewogen": 2, "leistung": 3}
			Settings.fsr2 = fn[v] if fn.has(v) else clampi(int(_num(v, 0)), 0, 3)
		"ssao", "glow", "strahlen", "clouds":
			if b == null:
				_err("Wert: an|aus")
				return
			Settings.set(k, b)
			Settings.quality = -1
		"vsync":
			if b == null:
				_err("Wert: an|aus")
				return
			Settings.vsync = b
		"fps":
			if b == null:
				_err("Wert: an|aus")
				return
			Settings.show_fps = b
		"daynight":
			if b == null:
				_err("Wert: an|aus")
				return
			Settings.day_night = b
		"intro":
			if b == null:
				_err("Wert: an|aus")
				return
			Settings.show_intro = b
		"edgescroll":
			if b == null:
				_err("Wert: an|aus")
				return
			Settings.edge_scroll = b
		"ui", "gui", "oberflaeche", "oberfläche":
			var names := {"klein": 0, "small": 0, "mittel": 1, "medium": 1, "gross": 2, "groß": 2, "large": 2, "sehrgross": 3, "sehrgroß": 3, "xl": 3}
			if names.has(v):
				Settings.ui_scale = Settings.UI_SIZES[names[v]][1]
			elif v.is_valid_float():
				Settings.ui_scale = clampf(float(v), 0.5, 2.0)
			else:
				_err("Wert: klein|mittel|gross|sehrgross oder Zahl")
				return
		"zoomspeed":
			Settings.zoom_speed = clampf(_num(v, 1.0), 0.5, 2.0)
		"volume", "lautstaerke", "lautstärke":
			Settings.vol_master = clampf(_num(v, 80) / 100.0, 0.0, 1.0)
		"sfx":
			Settings.vol_sfx = clampf(_num(v, 80) / 100.0, 0.0, 1.0)
		"ambient":
			Settings.vol_ambient = clampf(_num(v, 60) / 100.0, 0.0, 1.0)
		"music", "musik":
			Settings.vol_music = clampf(_num(v, 45) / 100.0, 0.0, 1.0)
		_:
			_err("Unbekannte Einstellung „%s“ – „settings“ zeigt alle." % k)
			return
	Settings.apply()
	Sfx.apply_volumes()
	Settings.save_settings()
	_ok("%s = %s (gespeichert)" % [k, v])

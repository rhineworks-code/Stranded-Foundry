extends RefCounted
## Erfolge: gelten für alle Spielstände und liegen in user://erfolge.json. Geprüft wird jede Sekunde am Stand der Welt.

const DATEI := "user://erfolge.json"
## [Kennung, Name, Beschreibung, Symbol, Zielwert]
## Erfolge für die Anzeige: Die aus „Neue Heimat“ (h_…) fehlen, solange der Modus abgeschaltet ist, außer man hat sie schon
static func sichtbar(hat) -> Array:
	return LISTE.filter(func(e): return Settings.HEIMAT_AN or Data.heimat or not str(e[0]).begins_with("h_") or hat.has(e[0]))


const LISTE := [
	["erz", "Erste Schläge", "Baue dein erstes Erz ab", "iron_ore", 1],
	["strom", "Es werde Licht", "Bring ein Stromnetz zum Laufen", "pole", 1],
	["forschung", "Wissensdurst", "Schließe eine Forschung ab", "red_science", 1],
	["forschung25", "Forscherdrang", "Erforsche 25 Technologien", "lab", 25],
	["forschung_alle", "Alles gelernt", "Erforsche jede Technologie der fünf Stufen", "blue_science", -1],
	["eisen", "Eisenhütte", "Schmelze 10 000 Eisenplatten", "iron_plate", 10000],
	["schaltkreis", "Lötmeister", "Fertige 10 000 Schaltkreise", "circuit", 10000],
	["halle", "Bauherr", "Verbaue 250 Hallenteile in einer Welt", "stone_brick", 250],
	["stockwerk", "Hoch hinaus", "Stelle 20 Maschinen auf Decken oder Dächer", "belt_lift", 20],
	["stapel", "Hochstapler", "Stapele fünf Lagercontainer übereinander", "container", 5],
	["module", "Feinabstimmung", "Setze 20 Module ein", "speed_module", 20],
	["wrack", "Spurensuche", "Durchsuche 10 Wrackteile der AURORA", "hull_plate", 10],
	["alt", "Neue Wege", "Schalte alle alternativen Rezepte frei", "data_core", 12],
	["partner", "Beste Freunde", "Gewinne ein Tier als Partner", "berry", 1],
	["weit", "Weltenbummler", "Entferne dich 2 km von deinem Schiff", "rover", 1000],
	["jetpack", "Schwerelos", "Lege ein Jetpack der Stufe 3 an", "jetpack_3", 1],
	["rohr", "Rohrpost", "Reise durch eine Hypertube", "hypertube", 1],
	["zug", "Freie Fahrt", "Lass einen Zug nach Fahrplan fahren", "rail_train", 1],
	["drohnen", "Fleißige Helfer", "Lass Baudrohnen 200 Aufträge erledigen", "build_drone", 200],
	["logik", "Digitale Fabrik", "Betreibe fünf Messfühler und Logikbausteine", "logic_unit", 5],
	["marken", "Resteverwertung", "Präge 25 Wertmarken", "recycler", 25],
	["speicher", "Reserve", "Speichere 1 GJ in Stromspeichern", "accumulator", 1000],
	["reaktor", "Heißes Eisen", "Bring einen Kernreaktor in Betrieb", "nuclear_reactor", 1],
	["aliens", "Abwehrbereit", "Besiege 500 Aliens", "gun_turret", 500],
	["titan", "Riesentöter", "Besiege einen Titanen", "rocket_launcher", 1],
	["nest", "Ruhe im Tal", "Zerstöre 10 Alien-Nester", "machine_gun", 10],
	["aurora", "Startklar", "Repariere die AURORA vollständig", "thruster", 1],
	["start", "Abgehoben", "Starte die AURORA", "nav_computer", 1],
	["sonde", "Erster Kontakt", "Starte eine Forschungssonde", "probe", 1],
	["station", "Fuß im All", "Bringe das erste Modul der MORGENROT in den Orbit", "launch_pad", 1],
	["station5", "Morgenrot", "Vollende die Raumstation", "star_science", 5],
	["endlos", "Kein Ende in Sicht", "Schließe 10 Endlos-Technologien ab", "assembler_3", 10],
	["h_schiff", "Willkommen", "Neue Heimat: Empfange die ersten sechs Pioniere", "landing_site", 6],
	["h_dorf", "Mehr als ein Lager", "Neue Heimat: 30 Bewohner leben auf dem Planeten", "habitat", 30],
	["h_stadt", "Stadtluft", "Neue Heimat: 80 Bewohner leben auf dem Planeten", "apartment", 80],
	["h_handel", "Exportschlager", "Neue Heimat: Erfülle 10 Aufträge der Erde", "freight_yard", 10],
	["h_fest", "Feste soll man feiern", "Neue Heimat: Feiere fünf Feste", "ferris_wheel", 5],
	["h_gruen", "Wie zu Hause", "Neue Heimat: Mach den Planeten zu 100 % bewohnbar", "nursery", 100],
	["h_name", "Ein Name auf der Karte", "Neue Heimat: Hol die Arche und gib dem Planeten einen Namen", "ark", 1],
	["foto", "Schnappschuss", "Mach ein Bild im Fotomodus", "solar_panel", 1],
]

var main = null
var hat := {}                  # Kennung -> Zeitpunkt (Unix)
var _t := 2.0
var _i := 0
var _rohr := false
var _weit := 0.0


func _init() -> void:
	if FileAccess.file_exists(DATEI):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATEI))
		if d is Dictionary:
			for k in d:
				hat[str(k)] = int(d[k])


static func soll(e: Array) -> int:
	if int(e[4]) > 0:
		return int(e[4])
	var n := 0
	for t in Data.TECHS:
		n += int(not Data.TECHS[t].has("endlos"))
	return n


## Stand eines Erfolgs in dieser Welt
func stand(id: String) -> int:
	var w = main.world
	var p: Dictionary = w.produced
	match id:
		"erz": return int(p.get("iron_ore", 0)) + int(p.get("copper_ore", 0)) + int(p.get("stone", 0)) + int(p.get("coal", 0))
		"strom": return int(p.get("power", 0))
		"forschung", "forschung25", "forschung_alle": return w.researched.keys().filter(func(t): return not Data.TECHS[t].has("endlos")).size()
		"endlos": return int(p.get("endlos", 0))
		"eisen": return int(p.get("iron_plate", 0))
		"schaltkreis": return int(p.get("circuit", 0))
		"halle": return w.bau.list.size()
		"stockwerk": return w.buildings.filter(func(b): return b.oben() and not Data.is_belt(b.type) and not Data.is_pipe(b.type)).size()
		"stapel": return w.tuerme.reduce(func(m, b): return maxi(m, b.ebenen()) if b.type == "container" else m, 0)
		"module": return w.buildings.reduce(func(m, b): return m + b.mods.filter(func(q): return q != "").size(), 0)
		"wrack": return w.hz.wrecks_opened.size()
		"alt": return w.alt_frei.size()
		"partner": return int(not w.tiere.partner.is_empty())
		"weit":
			_weit = maxf(_weit, (main.player_pos / 32.0).distance_to(w.center()))
			return int(_weit)
		"jetpack": return int("jetpack_3" in w.suit)
		"rohr":
			_rohr = _rohr or not main.tube.is_empty()
			return int(_rohr)
		"zug": return w.fern.fz.filter(func(f): return f["art"] == "zug" and f["z"] == "faehrt").size()
		"drohnen": return w.zentralen.reduce(func(m, b): return m + b.fertig_n, 0)
		"logik": return w.sig.sender.filter(func(b): return b.power_sat > 0.1).size()
		"marken": return w.marken_n
		"speicher": return int(w.power.speicher_stats().x / 1000.0)
		"reaktor": return w.buildings.filter(func(b): return b.type == "nuclear_reactor" and b.working).size()
		"aliens": return int(p.get("alien", 0))
		"titan": return int(p.get("alien_titan", 0))
		"nest": return w.hz.nests_dead.size()
		"aurora": return int(p.get("ship_repaired", 0))
		"start": return int(p.get("aurora_start", 0))
		"sonde": return int(p.get("probe_start", 0))
		"station": return int(w.station > 0)
		"station5": return w.station
		"h_schiff", "h_dorf", "h_stadt": return int(p.get("h_siedler", 0))
		"h_handel", "h_fest", "h_name": return int(p.get(id, 0))
		"h_gruen": return int(p.get("h_prozent", 0))
		"foto": return int(p.get("foto", 0))
	return 0


## je Bild; pro Durchgang nur ein paar Erfolge, damit es nicht ruckelt
func update(dt: float) -> void:
	_t -= dt
	if _t > 0.0:
		return
	_t = 0.12
	for k in 3:
		_i = (_i + 1) % LISTE.size()
		var e: Array = LISTE[_i]
		if not hat.has(e[0]) and stand(e[0]) >= soll(e):
			gib(e)


func gib(e: Array) -> void:
	hat[e[0]] = int(Time.get_unix_time_from_system())
	var f := FileAccess.open(DATEI, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(hat))
	if main.ui != null:
		main.ui.erfolg_zeigen(e)
	Sfx.play("erfolg", 0.9, 0.0, 0.5)

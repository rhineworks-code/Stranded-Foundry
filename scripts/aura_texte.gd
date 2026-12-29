extends RefCounted
## AURAs Funksprüche zu Ereignissen. Jeder kommt einmal je Welt; was beim Laden schon gilt, bleibt stumm.
## [Kennung, Bedingung, Text, Sekunden]. Bedingung: „ziel:n“ = Ziel n ist dran (Führung), „stand:x“ = Stand eines Erfolgs,
## „made:x“ = schon hergestellt, sonst eine eigene Prüfung in wahr(). Aufnahmen: assets/sfx/aura_<Kennung>.wav (tools/gen_aura_voice.py)

const T := 32.0
const LISTE := [
	["g_sonar", "ziel:1", "Der Sonar-Roboter ist startklar.\nEr findet Kupfer, Kohle und Stein.", 6.0],
	["g_bohrer", "ziel:2", "Von Hand dauert das zu lange. Ein Bohrer ins Erz,\nein Ofen davor, dann läuft es von allein.", 7.5],
	["g_kupfer", "ziel:3", "Eisen läuft. Jetzt Kupfer:\ngleicher Aufbau, anderes Erz.", 5.5],
	["g_labor", "ziel:4", "Genug Material für ein Labor. Dort finden wir heraus,\nwas sich hier bauen lässt.", 7.0],
	["g_strom", "ziel:5", "Das Labor braucht Strom.\nGenerator aufstellen und anschließen.", 5.5],
	["g_forschung", "ziel:6", "Strom liegt an. Empfehlung für die erste Forschung:\nAutomatisierung.", 6.5],
	["g_maschine", "ziel:7", "Automatisierung verfügbar.\nAb jetzt bauen Maschinen für uns.", 6.0],
	["g_ende", "fuehrung_ende", "Die Grundlagen stehen.\nDen Rest der Fabrik überlasse ich dir.", 6.0],
	["stahl", "made:steel_plate", "Erster Stahl. Daraus besteht\ndas halbe Schiff.", 5.0],
	["huelle", "made:hull_plate", "Platten für die Außenhülle fertig.\nDamit lässt sich der Rumpf wieder schließen.", 6.0],
	["schiff50", "schiff:0.5", "Reparatur bei 50 Prozent. Es melden sich Systeme zurück,\ndie ich schon abgeschrieben hatte.", 7.5],
	["schiff100", "stand:aurora", "Alle Systeme bereit.\nDie AURORA kann starten, sobald du willst.", 6.5],
	["start", "stand:start", "Umlaufbahn erreicht. Von hier oben\nsieht der Planet fast friedlich aus.", 7.0],
	["rampe", "bau:launch_pad", "Startrampe betriebsbereit.\nEine Sonde könnte Daten aus dem All holen.", 6.5],
	["sonde", "stand:sonde", "Sonde unterwegs.\nIch melde mich, wenn sie zurück ist.", 5.5],
	["sonde_da", "made:star_science", "Die Sonde ist zurück.\nDie Sternendaten liegen in der Startrampe.", 6.0],
	["station1", "stand:station", "Das erste Modul ist oben.\nWir haben eine Raumstation.", 6.0],
	["station5", "station_voll", "Station vollständig. Aus einer Notlandung\nist ein Außenposten geworden.", 7.0],
	["reaktor", "stand:reaktor", "Kernreaktor in Betrieb.\nBitte behalte das Kühlwasser im Auge.", 6.0],
	["zug", "stand:zug", "Erster Zug auf der Strecke.\nPünktlich, wie es aussieht.", 5.5],
	["drohnen", "bau:drone_hub", "Baudrohnen verbunden.\nSie bauen, was auf dem Plan steht.", 5.5],
	["datenkern", "hat:data_core", "Datenkern geborgen.\nDarin stecken Bauverfahren aus dem Bordarchiv.", 6.5],
	["partner", "stand:partner", "Ungewöhnlich.\nDieses Tier scheint dir zu vertrauen.", 5.5],
	["log", "stand:wrack", "Ein Eintrag aus unserem Logbuch.\nIch lege ihn im Archiv ab.", 5.5],
	["log_alle", "log_alle", "Das war der letzte Eintrag unserer Besatzung.\nIch hebe sie alle auf.", 6.5],
	["h_da", "heimat_da", "Landung abgeschlossen. 95 Prozent wie die Erde.\nUm den Rest kümmern wir uns.", 6.5],
	["h_modul", "bau:habitat", "Das erste Wohnmodul steht.\nBald wohnt hier jemand.", 5.0],
	["h_platz", "bau:landing_site", "Landeplatz bereit. Wenn Betten, Essen und Wasser reichen,\nkannst du das erste Schiff rufen.", 7.0],
	["h_ruf", "made:h_ruf", "Signal gesendet.\nAnkunft in gut einer Minute.", 5.0],
	["h_anflug", "anflug", "Da kommen sie.\nBitte den Landeplatz freihalten.", 5.0],
	["h_beruf", "made:h_beruf", "Verstanden.\nIch gebe die Einteilung weiter.", 4.5],
	["h_ernte", "made:vegetable", "Erste Ernte. Frisches Gemüse,\ngewachsen unter einer fremden Sonne.", 6.0],
	["h_haus", "made:h_zimmer", "Vier Wände, ein Dach und ein Bett.\nSo fängt eine Stadt an.", 5.5],
	["h_dorf", "bewohner:30", "Dreißig Menschen. Das ist kein Lager mehr,\ndas ist ein Dorf.", 6.0],
	["h_leute", "bewohner:6", "Sechs neue Lebenszeichen.\nWillkommen zu Hause.", 5.5],
	["h_baum", "made:h_baum", "Der erste Baum ist gesetzt.\nIn ein paar Minuten spendet er Schatten.", 5.5],
	["h_stadt", "stand_p:h_freizeit:20", "Lichterketten, Stände, Tische im Freien.\nLangsam fühlt es sich nach Stadt an.", 5.5],
	["h_auto", "made:h_auto", "Die ersten Autos rollen.\nBitte erst schauen, dann über die Straße gehen.", 5.0],
	["h_bus", "made:h_bus", "Die erste Buslinie fährt.\nFahrplanabweichung: null Sekunden.", 5.0],
	["h_handel", "made:h_handel", "Auftrag erfüllt, Credits gutgeschrieben.\nDie Erde kauft jetzt bei uns ein.", 5.5],
	["h_kind", "made:h_kind", "Ein neues Lebenszeichen, ganz ohne Schiff.\nDas erste Kind dieses Planeten.", 6.0],
	["h_50", "bewohner:50", "Fünfzig Menschen.\nIch habe mir alle Namen gemerkt.", 5.0],
	["h_100", "prozent:100", "100 Prozent. Auf diesem Planeten können\nMenschen leben. Ich habe es dreimal geprüft.", 6.5],
	["h_arche_an", "arche_an", "Großes Objekt im Anflug. Sehr großes Objekt.\nDas ist die Arche.", 6.0],
	["h_arche", "arche_da", "Die Arche ist gelandet.\nIhre lange Reise ist zu Ende.", 6.0],
	["h_name", "made:h_name", "Name gespeichert, auf allen Karten, für immer.\nJetzt hat unser Zuhause einen Namen.", 7.0],
	["h_boden", "wert:boden:0.25", "Der Boden erholt sich.\nVon hier aus wird das Land grün.", 5.5],
	["h_wasser", "wert:wasser:0.5", "Die Seen werden klar. Laut Messung\nkann man daraus trinken.", 5.5],
	["h_helm", "wert:luft:0.5", "Sauerstoff im grünen Bereich.\nIhr könnt die Helme abnehmen.", 6.0],
	["h_wetter", "wert:wetter:0.5", "Die Stürme lassen nach.\nSandstürme sind kaum noch zu erwarten.", 5.5],
	["h_leben", "wert:leben:0.5", "Die Tiere weichen uns nicht mehr aus.\nAuch in den Nestern ist es ruhig.", 6.0],
	["h_98", "prozent:98", "98 Prozent. So nah an der Erde\nwar noch kein anderer Planet.", 6.0],
	["angriff", "nah:", "Bewegung erkannt. Die Abgase haben\ndie Nester aufgescheucht.", 6.0],
	["speier", "nah:spitter", "Neue Art erkannt.\nSie verspritzt Säure. Abstand halten.", 5.5],
	["schwirrer", "nah:wasp", "Flugfähige Wesen im Anflug.\nMauern halten sie nicht auf.", 5.5],
	["titan", "nah:titan", "Achtung. Etwas sehr Großes\nkommt auf uns zu.", 5.0],
]
## kommen öfter: Kennung -> [Text, Sekunden, Mindestabstand in Sekunden]
const OEFTER := {
	"stromaus": ["Stromausfall. Der Verbrauch\nliegt über der Leistung.", 5.5, 900.0],
	"h_hunger": ["Die Vorräte sind aufgebraucht.\nUnsere Leute brauchen Essen.", 5.5, 600.0],
	"h_mangel": ["Im Depot geht etwas zur Neige.\nDie Übersicht zeigt, was fehlt.", 5.5, 900.0],
	"h_durst": ["Kein Trinkwasser mehr im Depot.\nBitte die Pumpe prüfen.", 5.5, 600.0],
	"h_vermisst": ["Jemand aus der Siedlung wird vermisst.\nDas letzte Signal ist markiert.", 5.5, 300.0],
	"h_grippe": ["Erhöhte Temperatur bei mehreren Bewohnern.\nWir brauchen Medizin.", 5.5, 300.0],
	"h_fest": ["Heute wird gefeiert.\nIch dimme die Alarme ein wenig.", 5.0, 300.0],
	"vital": ["Vitalwerte kritisch.\nRückzug empfohlen.", 4.5, 240.0],
}

## passen nicht zu „Neue Heimat“, dort ist das Schiff heil
const NUR_AURORA := ["stahl", "huelle", "schiff50", "schiff100", "start", "station5"]

var main = null
var aura = null
var gesagt := {}
var _zuletzt := {}                 # Kennung -> Zeitpunkt
var _strom_t := 0.0                # so lange fehlt schon Strom
var _hatte_strom := false
var _alter := 0.0
var _i := -1
var _fuehrung := false


func on_new_world() -> void:
	gesagt = {}
	_zuletzt = {}
	_strom_t = 0.0
	_hatte_strom = false
	_alter = 0.0
	_i = -1
	_fuehrung = main.ui.einstieg.an()
	for e in LISTE:
		if wahr(e[1]) or main.world.heimat != null and e[0] in NUR_AURORA:
			gesagt[e[0]] = true


func wahr(b: String) -> bool:
	var w = main.world
	var art := b.get_slice(":", 0)
	var x := b.get_slice(":", 1)
	match art:
		"ziel": return w.goals_done >= int(x)
		"fuehrung_ende": return w.goals_done > main.ui.einstieg.LETZTES or main.ui.einstieg._montage
		"heimat_da": return w.heimat != null and not main.landet_noch()
		"bewohner": return w.heimat != null and w.heimat.siedler.size() >= int(x)
		"stand_p": return int(w.produced.get(x, 0)) >= int(b.get_slice(":", 2))
		"wert": return w.heimat != null and w.heimat.werte[x] >= float(b.get_slice(":", 2))
		"prozent": return w.heimat != null and w.heimat.prozent() >= float(x)
		"anflug": return w.heimat != null and w.heimat.schiff.get("z", "") == "anflug" and float(w.heimat.schiff["t"]) > w.heimat.anflug_t() - w.heimat.sichtbar_t()
		"arche_an": return w.heimat != null and w.heimat.ist_arche() and w.heimat.schiff.get("z", "") == "anflug" and float(w.heimat.schiff["t"]) > w.heimat.anflug_t() - w.heimat.sichtbar_t() + 6.0
		"arche_da": return w.heimat != null and w.heimat.arche() != null and (not w.heimat.ist_arche() or w.heimat.schiff.get("z", "") != "steht" or float(w.heimat.schiff["t"]) > 6.0)
		"stand": return main.erfolge.stand(x) > 0
		"made": return int(w.produced.get(x, 0)) > 0
		"hat": return w.inv_count(x) > 0
		"schiff": return main.ship != null and main.ship.progress_frac() >= float(x)
		"bau": return w.buildings.any(func(q): return q.type == x)
		"station_voll": return w.station >= Data.STATION.size()
		"log_alle": return w.hz.wrecks_opened.size() >= Logbuch.EINTRAEGE.size()
		"nah":
			if int(w.produced.get("alien" if x == "" else "alien_" + x, 0)) > 0:
				return true
			for c in w.hz.creatures:
				if (x == "" or c["kind"] == x) and (c["pos"] as Vector2).distance_to(main.player_pos) < 26.0 * T:
					return true
	return false


const Logbuch := preload("res://scripts/logbuch.gd")


## alle 0,4 s
func pruefen(dt: float) -> void:
	_alter += dt
	var fuehrt: bool = main.ui.einstieg.an()
	# je Durchgang nur ein Teil der Liste, damit große Fabriken nicht ruckeln
	for k in 8:
		_i = (_i + 1) % LISTE.size()
		var e: Array = LISTE[_i]
		if gesagt.has(e[0]) or not wahr(e[1]):
			continue
		gesagt[e[0]] = true
		if str(e[0]).begins_with("g_"):
			# Sätze der Führung nur, wenn sie läuft; ein neuer verdrängt ältere, die noch warten
			if not Settings.fuehrung or not (fuehrt or _fuehrung):
				continue
			aura.raus("aura_g_")
		if e[0] == "angriff" and w_neu("nah:spitter", "nah:wasp", "nah:titan"):
			continue
		aura.say("aura_" + e[0], e[2], e[3])
	_fuehrung = fuehrt
	_strom(dt)
	var h = main.world.heimat
	if h != null and h.siedler.size() > 0:
		if h.ereig.laeuft("vermisst"):
			_oefter("h_vermisst")
		elif h.ereig.laeuft("grippe"):
			_oefter("h_grippe")
		elif h.ereig.fest():
			_oefter("h_fest")
		if h.satt < 0.9 and h.rationen() == 0:
			_oefter("h_hunger")
		elif h.nass < 0.9 and h.wasser() < 1.0:
			_oefter("h_durst")
		elif h.gut.values().min() < 0.8:
			_oefter("h_mangel")
	if main.player_hp < main.MAX_HP * 0.3 and main.player_hp > 0.0:
		_oefter("vital")


## taucht gleichzeitig eine besondere Art auf, reicht deren Satz
func w_neu(a: String, b: String, c: String) -> bool:
	return wahr(a) or wahr(b) or wahr(c)


func _strom(dt: float) -> void:
	var p = main.world.power
	var s: Vector2 = p.total_stats()
	if s.y > 0.0 and s.x <= s.y:
		_hatte_strom = true
	var aus: bool = _hatte_strom and _alter > 15.0 and s.x > 20.0 and s.y < s.x * 0.6 and p.speicher_stats().x < 1.0
	_strom_t = _strom_t + dt if aus else 0.0
	if _strom_t > 5.0:
		_oefter("stromaus")


func _oefter(id: String) -> void:
	var o: Array = OEFTER[id]
	if _alter - float(_zuletzt.get(id, -99999.0)) < float(o[2]):
		return
	_zuletzt[id] = _alter
	aura.say("aura_" + id, o[0], o[1])

extends RefCounted
## Basisklasse aller Gebäude.

const T := 32

var type := ""
var pos := Vector2i.ZERO      # obere linke Kachel
var size := Vector2i.ONE
var dir := 0
var world = null               # Referenz auf world.gd

# Strom
var power_kw := 0.0
var power_sat := 0.0
var network := -1
# für power.gd: 0 Maschine, 1 Greifarm, 2 Mast, -1 ohne Strom; Nummer im Bestand, Berührungen rechts und unten
var s_art := -1
var s_quelle := false
var s_i := -1
var s_k: Array = []
var s_neu := true
var working := false
var anim := 0.0

# Brennstoff (für Brenner-Gebäude)
var fuel_item := ""
var fuel := 0
var energy := 0.0
var fuel_max := 20


# Zustand (Schaden durch Kreaturen, Blitze, Meteoriten)
var hp := 100.0
var full_hp := 100.0  # max_hp(), einmal beim Aufstellen berechnet
var stun := 0.0      # durch Blitz lahmgelegt (Sekunden)
var wear := 0.0      # Abnutzung 0..1: wächst mit der Betriebszeit, eine Wartungsstation macht sie rückgängig
var nutzt := false   # Maschine, die abgenutzt langsamer arbeitet (Data.VERSCHLEISS)
var hit_t := 0.0     # kürzlich getroffen – keine Selbstreparatur


func max_hp() -> float:
	if Data.buildings.has(type) and Data.buildings[type].has("hp"):
		return float(Data.buildings[type]["hp"])
	return 80.0 + 60.0 * size.x * size.y if not type in Data.UNANTASTBAR else 0.0


func armor() -> float:
	return 1.0


# ---------- Module ----------
var mods: Array = []      # Modulplätze: Kennung (Data.MODULE) oder ""
var gratis := 0.0         # angesammelter Anteil am nächsten Gratis-Erzeugnis
var m_tempo := 1.0        # Arbeitstempo
var m_strom := 1.0        # Verbrauch von Strom oder Brennstoff
var m_gratis := 0.0       # Anteil zusätzlicher Erzeugnisse


func modul_plaetze() -> int:
	return Data.MODUL_PLAETZE.get(type, 0)


func modul_frei() -> int:
	return mods.find("")


func modul_rein(id: String) -> bool:
	var i := modul_frei()
	if i < 0 or not Data.MODULE.has(id):
		return false
	mods[i] = id
	modul_neu()
	return true


## Modul herausnehmen; gibt die Kennung zurück
func modul_raus(i: int) -> String:
	if i < 0 or i >= mods.size() or mods[i] == "":
		return ""
	var id: String = mods[i]
	mods[i] = ""
	modul_neu()
	return id


## Wirkung aller Module zusammenzählen
func modul_neu() -> void:
	var t: float = 1.0 + world.bonus("tempo")
	var s := 1.0
	m_gratis = world.bonus("gratis")
	for id in mods:
		if id != "":
			var m: Dictionary = Data.MODULE[id]
			t += float(m.get("tempo", 0.0))
			s += float(m.get("strom", 0.0))
			m_gratis += float(m.get("gratis", 0.0))
	m_tempo = maxf(0.2, t)
	m_strom = maxf(0.2, s)
	power_kw = float(Data.buildings[type].get("power", 0.0)) * m_strom


## Wie viele Erzeugnisse gibt es zu n Stück gratis dazu?
func gratis_dazu(n: int) -> int:
	if m_gratis <= 0.0:
		return 0
	gratis += n * m_gratis
	var k := int(gratis + 0.0001)
	gratis = maxf(0.0, gratis - k)
	return k


func modul_summe() -> Dictionary:
	return {"tempo": m_tempo - 1.0 - world.bonus("tempo"), "strom": m_strom - 1.0, "gratis": m_gratis - world.bonus("gratis")}


## für Spielstand und Aufrüsten
func modul_stand(d: Dictionary) -> void:
	if mods.any(func(m): return m != ""):
		d["_mod"] = mods.duplicate()
		d["_mg"] = snappedf(gratis, 0.0001)


func modul_laden(d: Dictionary) -> void:
	var l: Array = d.get("_mod", [])
	for i in mods.size():
		mods[i] = str(l[i]) if i < l.size() and Data.MODULE.has(str(l[i])) else ""
	gratis = float(d.get("_mg", 0.0))
	modul_neu()


# Flüssigkeiten (für Rohre & Flüssigkeitsgebäude)
var fluids := {}          # Flüssigkeit -> Menge im Gebäude
var fnets: Array = []     # angrenzende Rohrnetze (Index)


func has_fluids() -> bool:
	return false


func fluid_inputs() -> Array:
	return []


func fluid_outputs() -> Array:
	return []


func fluid_cap(_f: String) -> float:
	return 200.0


## Rolle eines angrenzenden Rohrs: 1 = Eingang, 2 = Ausgang, 3 = beides.
## Gebäude mit Ein- und Ausgängen geben vorne (Pfeilrichtung) aus und nehmen an den übrigen Seiten auf.
func fluid_role(t: Vector2i) -> int:
	var has_in := not fluid_inputs().is_empty() or _fluid_in_possible()
	var has_out := not fluid_outputs().is_empty() or _fluid_out_possible()
	if has_in and has_out:
		return 2 if _is_front(t) else 1
	return 1 if has_in else 2


func _fluid_in_possible() -> bool:
	return false


func _fluid_out_possible() -> bool:
	return false


func _is_front(t: Vector2i) -> bool:
	match dir:
		0: return t.x == pos.x + size.x
		1: return t.y == pos.y + size.y
		2: return t.x == pos.x - 1
		_: return t.y == pos.y - 1


func save_fluids(d: Dictionary) -> Dictionary:
	if not fluids.is_empty():
		d["fl"] = fluids.duplicate()
	return d


func load_fluids(d: Dictionary) -> void:
	fluids = {}
	var fl: Dictionary = d.get("fl", {})
	for k in fl:
		fluids[str(k)] = float(fl[k])


## p_size: abweichende Größe (nur für Bohrer aus alten Spielständen)
func setup(p_type: String, p_pos: Vector2i, p_dir: int, p_world, p_size := Vector2i.ZERO) -> void:
	type = p_type
	pos = p_pos
	dir = p_dir
	world = p_world
	size = Data.building_size(type, dir) if p_size == Vector2i.ZERO else p_size
	var def: Dictionary = Data.buildings[type]
	power_kw = def.get("power", 0.0)
	nutzt = Data.VERSCHLEISS.has(type) or Data.is_inserter(type)
	full_hp = max_hp()
	hp = full_hp
	mods.resize(modul_plaetze())
	mods.fill("")
	if not mods.is_empty():
		modul_neu()
	_init_building()


func _init_building() -> void:
	pass


func tiles() -> Array:
	var r := []
	for x in size.x:
		for y in size.y:
			r.append(pos + Vector2i(x, y))
	return r


func rect_px() -> Rect2:
	return Rect2(Vector2(world.unten(pos) * T), Vector2(size * T))


func center_px() -> Vector2:
	return Vector2(world.unten(pos) * T) + Vector2(size * T) * 0.5


## Höhe, auf der das Gebäude steht
func fuss_y() -> float:
	if pos.x < world.ET_HALB:
		return world.stand_y(pos, size)
	if _fuss == INF:
		_fuss = world.et_y(pos)
	return _fuss


var _fuss := INF


## wirkliche Kachel, auch für Maschinen auf Decken
func kachel() -> Vector2i:
	return world.unten(pos)


func oben() -> bool:
	return pos.x >= world.ET_HALB


func dir_vec() -> Vector2i:
	return Data.DIRS[dir]


## Ausgabefeld vor der Maschine (passend zur gedrehten 3D-Rutsche)
func front_tile() -> Vector2i:
	return Data.front(pos, size, dir)


## Platz, an dem dasselbe Gebäude in heutiger Größe stünde (Bauplan, Rückgängig)
func pos_heute() -> Vector2i:
	return pos if size == Data.building_size(type, dir) else pos + Data.versatz(type, dir, size)


## Frisch ausgegebenes Teil: Die Ansicht lässt es aus der Maschine heraus aufs Band laufen (view3d.gd). d = Seite der
## Maschine, q = Stelle auf dem Band, an der es liegt
const WEG_AUS := 0.42            # so weit hinter der Kachelkante wird es sichtbar

static func auslauf_weg(d: int, band_dir: int, q: float) -> Vector3:
	var w: Vector2 = Vector2(Data.DIRS[d]) * (WEG_AUS + (0.0 if band_dir == d else 0.5))
	return Vector3(w.x, w.y, q)


## Ausgang: ein Teil direkt auf das Förderband vor der Maschine legen
var _out_cd := 0.0


func push_to_belt(item: String, dt: float, interval := 0.2) -> bool:
	_out_cd -= dt
	if _out_cd > 0.0:
		return false
	var t = world.building_at(front_tile())
	if t == null or not Data.is_belt(t.type):
		return false
	if ((t.dir + 2) % 4 == dir and t.type != "belt_lift") or not t.nimmt_von(front_tile() - dir_vec()):
		return false          # Band läuft in die Maschine hinein
	var entry := 0.0 if t.dir == dir else 0.5
	if t.can_insert_at(entry):
		t.insert_at(item, entry, 1, auslauf_weg(dir, t.dir, entry))
	elif not t.try_put(item, entry):
		var q: float = t.find_slot(entry) if t.dir != dir else -1.0
		if q < 0.0:
			return false
		t.insert_at(item, q, 1, auslauf_weg(dir, t.dir, q))
	_out_cd = interval
	return true


# ---------- Brennstoff ----------
func accepts_fuel(item: String) -> bool:
	if not Data.FUEL_VALUE.has(item):
		return false
	if fuel >= fuel_max:
		return false
	return fuel == 0 or fuel_item == item


func add_fuel(item: String) -> bool:
	if not accepts_fuel(item):
		return false
	fuel_item = item
	fuel += 1
	return true


## Verbraucht Energie (kJ). Gibt false zurück wenn kein Brennstoff.
func burn(kj: float) -> bool:
	if energy <= 0.0:
		if fuel > 0:
			fuel -= 1
			energy += Data.FUEL_VALUE[fuel_item]
			if fuel == 0:
				pass
		else:
			return false
	energy -= kj
	return true


func has_fuel() -> bool:
	return fuel > 0 or energy > 0.0


func fuel_contents(d: Dictionary) -> void:
	if fuel > 0:
		add_to(d, fuel_item, fuel)


func fuel_text() -> String:
	if fuel == 0:
		return "Brennstoff: leer"
	return "Brennstoff: %d × %s" % [fuel, Data.item_name(fuel_item)]


func save_fuel(d: Dictionary) -> Dictionary:
	d["fuel"] = fuel
	d["fuel_item"] = fuel_item
	d["energy"] = energy
	return d


func load_fuel(d: Dictionary) -> void:
	fuel = int(d.get("fuel", 0))
	fuel_item = str(d.get("fuel_item", "coal"))
	energy = float(d.get("energy", 0.0))


# ---------- Strom ----------
func is_consumer() -> bool:
	return power_kw > 0.0


func is_generator() -> bool:
	return false


## Stromspeicher (lädt und gibt ab)
func ist_speicher() -> bool:
	return false


func wants_power() -> bool:
	return false


func available_supply() -> float:
	return 0.0


func consume_supply(_kj: float) -> void:
	pass


# ---------- Logistik ----------
func accepts(_item: String) -> bool:
	return false


func insert(_item: String) -> bool:
	return false


const PAUSE := 20.0             # so lange (Sekunden) füllen Bänder und Greifarme nichts nach, was man von Hand entnommen hat
var pause := {}                 # Gegenstand -> Restzeit


## Wie accepts(), aber für Bänder, Greifarme und Bohrer
func nimmt(item: String) -> bool:
	return accepts(item) and (pause.is_empty() or not pause.has(item))


func _pausen(dt: float) -> void:
	for k in pause.keys():
		pause[k] -= dt
		if pause[k] <= 0.0:
			pause.erase(k)


func outputs() -> Array:
	return []


func take(_item: String) -> bool:
	return false


func contents() -> Dictionary:
	return {}


## Von Hand aus einem Platz im Fenster nehmen. fach = Beschriftung des Platzes; liefert, wie viele es wurden
func entnehmen(item: String, n: int, fach: String) -> int:
	if fach == "Brennstoff":
		if item != fuel_item:
			return 0
		var m := clampi(n, 0, fuel)
		fuel -= m
		return m
	var k := 0
	while k < n and take(item):
		k += 1
	return k


## Hilfe für entnehmen(): aus einem Vorrat (Gegenstand -> Anzahl)
func _aus(d: Dictionary, item: String, n: int) -> int:
	var m := clampi(n, 0, int(d.get(item, 0)))
	if m > 0:
		add_to(d, item, -m)
	return m


# ---------- Simulation / Anzeige ----------
## Ein Simulationsschritt: Lähmung, Selbstreparatur, Signalsteuerung, Arbeit (tick) und Abnutzung
func schritt(dt: float) -> void:
	if not pause.is_empty():
		_pausen(dt)
	if stun > 0.0:
		stun -= dt
		working = false
		return
	if hit_t > 0.0:
		hit_t -= dt
	elif hp < full_hp and hp > 0.0:
		hp = minf(full_hp, hp + dt * 2.0)
	if sk != "" and not signal_pruefen():
		working = false
		if type == "power_switch":
			call("schalte", false)
		return
	tick(dt if wear < ABGENUTZT or not nutzt else dt * (1.0 - MINDERUNG))
	if wear < 1.0:
		wear += dt * (VERSCHLEISS_LAUF if working else VERSCHLEISS_RUHE)


# ---------- Abnutzung ----------
const ABGENUTZT := 0.8                       # ab hier gilt eine Maschine als abgenutzt
const MINDERUNG := 0.25                      # so viel langsamer arbeitet sie dann
const VERSCHLEISS_LAUF := 0.8 / (4.0 * 3600.0)    # abgenutzt nach vier Stunden Betrieb
const VERSCHLEISS_RUHE := VERSCHLEISS_LAUF / 20.0


func matt() -> bool:
	return nutzt and wear >= ABGENUTZT


## Arbeitstempo durch den Zustand: 1 oder 0,75
func zustand_tempo() -> float:
	return 1.0 - MINDERUNG if matt() else 1.0


func zustand_text() -> String:
	if not nutzt or wear < 0.05:
		return ""
	var s := "Zustand %d %%" % roundi((1.0 - wear) * 100.0)
	return s + " – abgenutzt, arbeitet 25 % langsamer" if matt() else s


func tick(_dt: float) -> void:
	pass


## Für das Gebäudefenster: [[Beschriftung, Gegenstand, Anzahl], ...]
func ui_slots() -> Array:
	return []


func info() -> String:
	return ""


func save_state() -> Dictionary:
	return {}


func load_state(_d: Dictionary) -> void:
	pass


# ---------- Einstellungen (übertragen, Baupläne) ----------
## Was der Spieler an diesem Gebäude eingestellt hat; leer = nichts zu übertragen
func einstellung() -> Dictionary:
	return {}


## Zustand ohne Einstellungen (für Rückgängig)
func ohne_einstellung() -> Dictionary:
	return {}


# ---------- Signalsteuerung ----------
## Läuft das Gebäude nur, wenn auf einem Kanal ein bestimmter Wert liegt? sk = Kanal ("" = immer), so = > < =, sw = Zahl
const Signale := preload("res://scripts/signale.gd")
var sk := ""
var so := 0
var sw := 0
var sig_frei := true      # Bedingung gerade erfüllt
var leiter := true        # gibt Strom an Gebäude Wand an Wand weiter (power.gd)


## je Schritt vor tick(); falsch: das Gebäude steht still
func signal_pruefen() -> bool:
	sig_frei = sk == "" or Signale.stimmt(world.sig.wert(sk), so, sw)
	return sig_frei


func steuerbar() -> bool:
	return not type in ["ship", "rover", "wall", "pipe", "pipe_riser", "pipe_tunnel", "fluid_tank", "lightning_rod", "hypertube_pylon", "rail_pylon", "sensor", "logic_unit", "container", "chest"] and not (Data.is_pole(type) and type != "power_switch")


func signal_stand() -> Dictionary:
	var d := {"_sk": sk, "_so": so, "_sw": sw} if sk != "" else {}
	if not leiter:
		d["_l"] = 0
	return d


func signal_stellen(d: Dictionary) -> void:
	if d.has("_l") and leiter != (int(d["_l"]) == 1):
		leiter = int(d["_l"]) == 1
		world.power.dirty = true
	if d.has("_sk"):
		sk = Signale.pruefe(d["_sk"]) if steuerbar() else ""
	so = clampi(int(d.get("_so", so)), 0, 2)
	sw = clampi(int(d.get("_sw", sw)), -99999, 999999)
	signal_pruefen()


## Einstellungen samt Signalsteuerung (Kopieren, Baupläne, Wiederaufbau)
func alles_einstellung() -> Dictionary:
	return einstellung().merged(signal_stand())


func alles_einstellen(d: Dictionary) -> Dictionary:
	signal_stellen(d)
	return einstellen(d)


func signal_regler() -> Array:
	if not steuerbar() or not (sk != "" or world.is_unlocked("sensor")):
		return []
	var l := [{"t": "Leuchtet" if type == "signal_lamp" else ("Verbindet" if type == "power_switch" else "Läuft"), "k": "_sk", "stufen": Signale.stufen("Immer"), "w": sk}]
	if sk != "":
		l.append({"t": "", "k": "_so", "wahl": [["größer als", 0], ["kleiner als", 1], ["gleich", 2]], "w": so})
		l.append({"t": "Zahl (Kanal %s führt gerade %d)" % [sk, world.sig.wert(sk)], "k": "_sw", "zahl": sw, "min": -99999, "max": 999999})
	return l


## Gibt dieses Gebäude Strom an seine Nachbarn weiter?
func strom_regler() -> Array:
	if Data.is_pole(type) or not world.Kabel.strom(self):
		return []
	return [{"t": "Nimmt Strom von Nachbarn" if world.Kabel.blatt(type) else "Teilt Strom mit Nachbarn", "k": "_l", "wahl": [["Ja", 1], ["Nein", 0]], "w": int(leiter)}]


func einstellung_ebene(_l: int) -> Dictionary:
	return {}


## Einstellungen übernehmen; gibt zurück, was dabei herausfällt
func einstellen(_d: Dictionary) -> Dictionary:
	return {}


## Passen Einstellungen eines Gebäudes der Art t hierher?
func nimmt_einstellung(t: String, _d: Dictionary) -> bool:
	return t == type or Data.same_kind(t, type)


func einstellung_text(_d: Dictionary) -> String:
	return Data.item_name(type)


## Bedienelemente im Gebäudefenster, je Eintrag {"t": Text, "k": Schlüssel} und eine Art:
## "wahl": [[Text, Wert], …] mit "w" = aktuell; "zahl": Wert mit "min", "max", "um", "einheit"; "teil": Gegenstand ("" = keiner) mit "aus" = Auswahl.
## Eine Änderung kommt als einstellen({Schlüssel: Wert}) zurück.
func regler() -> Array:
	return []


## Bedienelemente für eine Ebene (Containerstapel)
func regler_ebene(_l: int) -> Array:
	return regler() + signal_regler() + strom_regler()


## Gegenstände, die als Schildchen am Gebäude schweben (Filter): [[Kennung, seitlicher Versatz in Kacheln, durchgestrichen], …]
func marken() -> Array:
	return []


# ---------- Hilfsfunktionen ----------
func add_to(dict: Dictionary, item: String, n: int) -> void:
	dict[item] = dict.get(item, 0) + n
	if dict[item] <= 0:
		dict.erase(item)


func dict_text(d: Dictionary) -> String:
	if d.is_empty():
		return "leer"
	var parts := []
	for k in d:
		parts.append("%s × %d" % [Data.item_name(k), d[k]])
	return ", ".join(parts)

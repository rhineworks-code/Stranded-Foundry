extends RefCounted
## Basisklasse aller Gebäude.

const T := 32
const SHADOW := Vector2(7, 6)
const SHADOW_COL := Color(0, 0, 0, 0.38)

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
var wear := 0.0      # Alterung 0..1 (nur Optik): wächst mit der Betriebszeit
var hit_t := 0.0     # kürzlich getroffen – keine Selbstreparatur


func max_hp() -> float:
	if Data.buildings.has(type) and Data.buildings[type].has("hp"):
		return float(Data.buildings[type]["hp"])
	return 80.0 + 60.0 * size.x * size.y if type != "ship" else 0.0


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


func fluid_text() -> String:
	var parts := []
	for f in fluids:
		if float(fluids[f]) >= 0.5:
			parts.append("%s %d" % [Data.FLUIDS[f]["name"] if Data.FLUIDS.has(f) else f, int(fluids[f])])
	return ", ".join(parts) if not parts.is_empty() else "keine Flüssigkeit"


## p_size: abweichende Größe (nur für Bohrer aus alten Spielständen)
func setup(p_type: String, p_pos: Vector2i, p_dir: int, p_world, p_size := Vector2i.ZERO) -> void:
	type = p_type
	pos = p_pos
	dir = p_dir
	world = p_world
	size = Data.building_size(type, dir) if p_size == Vector2i.ZERO else p_size
	var def: Dictionary = Data.buildings[type]
	power_kw = def.get("power", 0.0)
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
	match dir:
		0: return Vector2i(pos.x + size.x, pos.y + (size.y - 1) / 2)
		1: return Vector2i(pos.x + size.x / 2, pos.y + size.y)
		2: return Vector2i(pos.x - 1, pos.y + size.y / 2)
		_: return Vector2i(pos.x + (size.x - 1) / 2, pos.y - 1)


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
	if not t.try_put(item, entry):
		var q: float = t.find_slot(entry) if t.dir != dir else -1.0
		if q < 0.0:
			return false
		t.insert_at(item, q)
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


func outputs() -> Array:
	return []


func take(_item: String) -> bool:
	return false


func contents() -> Dictionary:
	return {}


# ---------- Simulation / Anzeige ----------
func tick(_dt: float) -> void:
	pass


func draw(_c: CanvasItem) -> void:
	pass


func draw_shadow(_c: CanvasItem) -> void:
	pass


func draw_glow(_c: CanvasItem, _night: float) -> void:
	pass


func draw_fx(_c: CanvasItem) -> void:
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


## Sprite zeichnen; rect in Weltkoordinaten (unrotiert), Drehung um die Mitte
func sprite(c: CanvasItem, tex: Texture2D, center: Vector2, sz: Vector2, rot := 0.0, mod := Color.WHITE, flip_y := false) -> void:
	if tex == null:
		return
	c.draw_set_transform(center, rot, Vector2(1, -1 if flip_y else 1))
	c.draw_texture_rect(tex, Rect2(-sz * 0.5, sz), false, mod)
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func body(c: CanvasItem, tex: Texture2D, shadow := false) -> void:
	var r := rect_px()
	if shadow:
		c.draw_texture_rect(tex, Rect2(r.position + SHADOW, r.size), false, SHADOW_COL)
	else:
		c.draw_texture_rect(tex, r, false)


func draw_smoke(c: CanvasItem, at: Vector2, strength: float, seed_off := 0.0) -> void:
	var t0: float = world.time * 0.55 + seed_off
	for k in 5:
		var t := fmod(t0 + k / 5.0, 1.0)
		var p := at + Vector2(t * 26.0 + sin(t * 6.0 + k) * 3.0, -t * 38.0)
		var r := 5.0 + t * 16.0
		var a := (1.0 - t) * 0.45 * strength * minf(1.0, t * 6.0)
		c.draw_texture_rect(Gfx.soft, Rect2(p - Vector2(r, r), Vector2(r, r) * 2), false, Color(0.55, 0.55, 0.55, a))


func draw_status_icon(c: CanvasItem, kind: String) -> void:
	# kind: "power" oder "fuel"
	if int(Time.get_ticks_msec() / 500) % 2 == 1:
		return
	var p := center_px()
	var bg := Color(0.85, 0.15, 0.1, 0.95) if kind == "power" else Color(0.95, 0.55, 0.1, 0.95)
	c.draw_circle(p + Vector2(1, 2), 11, Color(0, 0, 0, 0.4))
	c.draw_circle(p, 11, bg)
	c.draw_arc(p, 11, 0, TAU, 24, Color(0, 0, 0, 0.8), 1.5)
	if kind == "power":
		c.draw_colored_polygon(PackedVector2Array([p + Vector2(2, -8), p + Vector2(-5, 1), p + Vector2(-0.5, 1), p + Vector2(-2, 8), p + Vector2(5, -1), p + Vector2(0.5, -1)]), Color(1, 0.95, 0.35))
	else:
		var ic: Texture2D = Gfx.icon("coal")
		if ic:
			c.draw_texture_rect(ic, Rect2(p - Vector2(8, 8), Vector2(16, 16)), false)


func draw_power_warning(c: CanvasItem) -> void:
	if is_consumer() and wants_power() and power_sat < 0.05:
		draw_status_icon(c, "power")


func dict_text(d: Dictionary) -> String:
	if d.is_empty():
		return "leer"
	var parts := []
	for k in d:
		parts.append("%s × %d" % [Data.item_name(k), d[k]])
	return ", ".join(parts)


func draw_item_icon(c: CanvasItem, item: String, p: Vector2, sz := 13.0) -> void:
	var ic: Texture2D = Gfx.icon(item)
	if ic == null:
		c.draw_circle(p, sz * 0.35, Data.item_color(item))
		return
	c.draw_texture_rect(ic, Rect2(p - Vector2(sz, sz) * 0.5 + Vector2(1.2, 1.6), Vector2(sz, sz)), false, Color(0, 0, 0, 0.45))
	c.draw_texture_rect(ic, Rect2(p - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), false)

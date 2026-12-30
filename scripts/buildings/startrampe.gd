extends "res://scripts/buildings/building.gd"
## Startrampe: schießt Forschungssonden ins All und bringt die Module der Raumstation in den Orbit.
## Sonden kehren nach einer Weile zurück und bringen Sternen-Forschungspakete mit.

const SONDEN_MAX := 3
const PAKETE_MAX := 600
## Ablauf eines Flugs in Sekunden
const ZAEHLT := 8.0
const STEIGT := 11.0
const ORBIT := 45.0
const LANDET := 9.0

var auftrag := 0          # 0 = Sonden, 1 = Raumstation
var lager := {}           # angelieferte Teile für das nächste Modul
var sonden := 0
var pakete := 0           # Sternenpakete im Ausgabefach
var z := "bereit"         # bereit, zaehlt, steigt, orbit, landet
var t := 0.0
var fracht := 0           # Auftrag des laufenden Flugs
var strom := false


func modul() -> Dictionary:
	return Data.STATION[world.station] if world.station < Data.STATION.size() else {}


func soll(item: String) -> int:
	return int(modul().get("in", {}).get(item, 0))


func fertig() -> bool:
	var m := modul()
	if m.is_empty():
		return false
	for k in m["in"]:
		if int(lager.get(k, 0)) < int(m["in"][k]):
			return false
	return true


func accepts(item: String) -> bool:
	if auftrag == 0:
		return item == "probe" and sonden < SONDEN_MAX
	return int(lager.get(item, 0)) < soll(item)


func insert(item: String) -> bool:
	if not accepts(item):
		return false
	if item == "probe" and auftrag == 0:
		sonden += 1
	else:
		add_to(lager, item, 1)
	return true


func outputs() -> Array:
	return ["star_science"] if pakete > 0 else []


func take(item: String) -> bool:
	if item != "star_science" or pakete <= 0:
		return false
	pakete -= 1
	return true


func contents() -> Dictionary:
	var d := lager.duplicate()
	if sonden > 0:
		add_to(d, "probe", sonden)
	if pakete > 0:
		add_to(d, "star_science", pakete)
	return d


func wants_power() -> bool:
	return true


## Kann es losgehen? "" = ja
func hindernis() -> String:
	if auftrag == 0:
		if sonden <= 0:
			return "Es fehlt eine Forschungssonde"
		if pakete + Data.SONDE_PAKETE > PAKETE_MAX:
			return "Das Ausgabefach ist voll"
	else:
		if modul().is_empty():
			return "Die Raumstation ist vollendet"
		if not fertig():
			return "Es fehlen noch Teile für das Modul"
	return ""


func tick(dt: float) -> void:
	strom = power_sat > 0.3
	working = z != "bereit" and z != "orbit"
	if pakete > 0 and push_to_belt("star_science", dt, 0.08):
		pakete -= 1
	match z:
		"bereit":
			if strom and hindernis() == "":
				z = "zaehlt"
				t = 0.0
				fracht = auftrag
		"zaehlt":
			if strom:
				if t < ZAEHLT - 2.4 and t + dt >= ZAEHLT - 2.4:
					Sfx.play_at("rampe_countdown", center_px(), 0.8, 0.0)
				t += dt
			if t >= ZAEHLT:
				if fracht == 0 and sonden <= 0 or fracht == 1 and not fertig():
					z = "bereit"
					return
				if fracht == 0:
					sonden -= 1
				else:
					var m := modul()
					for k in m["in"]:
						add_to(lager, k, -int(m["in"][k]))
				z = "steigt"
				t = 0.0
				Sfx.play_at("launch", center_px(), 1.0, 0.0)
		"steigt":
			t += dt
			if t >= STEIGT:
				z = "orbit"
				t = 0.0
				if fracht == 0:
					world.on_produced("probe_start", 1)
				else:
					Net.server_event("station", [world.station + 1])
		"orbit":
			t += dt * (1.0 if fracht == 0 else 4.0)
			if t >= ORBIT:
				z = "landet"
				t = 0.0
		"landet":
			if t < LANDET - 2.5 and t + dt >= LANDET - 2.5:
				Sfx.play_at("sonde_landet", center_px(), 0.95, 0.0)
			t += dt
			if t >= LANDET:
				if fracht == 0:
					pakete += Data.SONDE_PAKETE
					world.on_produced("star_science", Data.SONDE_PAKETE)
				z = "bereit"
				t = 0.0


func ui_slots() -> Array:
	var r := []
	if auftrag == 0:
		r.append(["Sonden", "probe", sonden])
	else:
		for k in modul().get("in", {}):
			r.append(["", k, int(lager.get(k, 0))])
	r.append(["Ausgabe", "star_science", pakete])
	return r


func regler() -> Array:
	var l := [{"t": "Auftrag", "k": "a", "wahl": [["Forschungssonden", 0], ["Raumstation MORGENROT", 1]], "w": auftrag}]
	if auftrag == 1:
		var m := modul()
		if m.is_empty():
			l.append({"t": "Die Raumstation ist vollendet."})
		else:
			var s := "Modul %d von %d: %s\n%s\n" % [world.station + 1, Data.STATION.size(), m["name"], m["text"]]
			for k in m["in"]:
				s += "\n%s  %d / %d" % [Data.item_name(k), int(lager.get(k, 0)), int(m["in"][k])]
			l.append({"t": s})
	return l


func einstellung() -> Dictionary:
	return {"a": auftrag} if auftrag != 0 else {}


func ohne_einstellung() -> Dictionary:
	return {"a": 0}


func einstellen(d: Dictionary) -> Dictionary:
	auftrag = clampi(int(d.get("a", auftrag)), 0, 1)
	return {}


func status_text() -> String:
	match z:
		"zaehlt": return "Start in %d s" % ceili(ZAEHLT - t) if strom else "Countdown angehalten – kein Strom"
		"steigt": return "Start!"
		"orbit": return "Sonde im All, zurück in %d s" % ceili(ORBIT - t) if fracht == 0 else "Träger kehrt zurück"
		"landet": return "Kapsel landet"
	return hindernis() if strom else "Kein Strom"


func info() -> String:
	var s := status_text() + "\n"
	if auftrag == 0:
		s += "Jede Sonde bringt %d Sternen-Forschungspakete zurück." % Data.SONDE_PAKETE
	return s


func save_state() -> Dictionary:
	return {"a": auftrag, "l": lager, "s": sonden, "p": pakete, "z": z, "t": snappedf(t, 0.01), "f": fracht}


func load_state(d: Dictionary) -> void:
	auftrag = clampi(int(d.get("a", 0)), 0, 1)
	lager = {}
	for k in d.get("l", {}):
		lager[str(k)] = int(d["l"][k])
	sonden = int(d.get("s", 0))
	pakete = int(d.get("p", 0))
	z = str(d.get("z", "bereit"))
	t = float(d.get("t", 0.0))
	fracht = int(d.get("f", 0))


func entnehmen(item: String, n: int, fach: String) -> int:
	if fach == "Sonden":
		var m := clampi(n, 0, sonden)
		sonden -= m
		return m
	return _aus(lager, item, n) if fach == "" else super(item, n, fach)

extends "res://scripts/buildings/building.gd"
## Messfühler: liest das Gebäude vor seinem Auge aus und sendet den Wert auf einem Kanal.

const Sig := preload("res://scripts/signale.gd")
const NAMEN := {"chest": "Menge", "belt": "Teile auf dem Band", "fluid": "Füllmenge", "strom": "Ladestand der Speicher in %", "masch": "1, solange sie läuft"}

var kanal := "A"
var teil := ""             # nur diesen Gegenstand zählen
var prozent := false
var letzter := 0


func ziel():
	return world.building_at(pos + dir_vec())


static func art(b) -> String:
	if b == null:
		return ""
	if b.type in ["chest", "container", "rail_station", "truck_station", "drone_port", "drone_hub", "launch_pad"]:
		return "chest"
	if Data.is_belt(b.type):
		return "belt"
	if Data.is_pipe(b.type):
		return "fluid"
	if Data.is_pole(b.type) or b.type == "accumulator":
		return "strom"
	return "masch"


func messen() -> int:
	var b = ziel()
	match art(b):
		"chest", "belt":
			var d: Dictionary = b.contents()
			if teil != "":
				return int(d.get(teil, 0))
			var n := 0
			for k in d:
				n += int(d[k])
			return n
		"fluid":
			var net: Dictionary = world.fluids.net_of(b)
			if net.is_empty():
				return 0
			return int(100.0 * float(net["amount"]) / maxf(1.0, float(net["cap"]))) if prozent else int(net["amount"])
		"strom":
			if b.network < 0 or b.network >= world.power.networks.size():
				return 0
			var n: Dictionary = world.power.networks[b.network]
			return int(100.0 * float(n["bat"]) / float(n["bat_max"])) if float(n.get("bat_max", 0.0)) > 0.0 else 0
		"masch":
			return int(b.working)
	return 0


func sende(_dt: float) -> int:
	letzter = messen() if power_sat > 0.1 and stun <= 0.0 else 0
	return letzter


func an() -> bool:
	return letzter != 0


func wants_power() -> bool:
	return true


func tick(_dt: float) -> void:
	working = power_sat > 0.1


func regler() -> Array:
	var a := art(ziel())
	var l := [{"t": "Sendet auf", "k": "k", "stufen": Sig.stufen(""), "w": kanal}]
	if a in ["chest", "belt"]:
		l.append({"t": "Zählt", "k": "i", "teil": teil, "leer": "alles"})
	if a == "fluid":
		l.append({"t": "Einheit", "k": "p", "wahl": [["Menge", 0], ["Prozent", 1]], "w": int(prozent)})
	return l


func einstellung() -> Dictionary:
	return {"k": kanal, "i": teil, "p": int(prozent)}


func ohne_einstellung() -> Dictionary:
	return {"k": "A", "i": "", "p": 0}


func einstellen(d: Dictionary) -> Dictionary:
	if d.has("k") and Sig.pruefe(d["k"]) != "":
		kanal = str(d["k"])
	if d.has("i"):
		teil = str(d["i"]) if Data.items.has(str(d["i"])) else ""
	prozent = int(d.get("p", int(prozent))) == 1
	return {}


func einstellung_text(d: Dictionary) -> String:
	return "Messfühler auf Kanal %s" % str(d.get("k", "A"))


func info() -> String:
	var b = ziel()
	if b == null:
		return "Vor dem Auge steht nichts – direkt an ein Gebäude setzen"
	return "Misst: %s\n%s\nKanal %s: %d" % [Data.item_name(b.type), NAMEN[art(b)] if not (art(b) == "fluid" and prozent) else "Füllstand in %", kanal, letzter]


func marken() -> Array:
	return [[teil, 0.0, false]] if teil != "" else []


func save_state() -> Dictionary:
	return einstellung()


func load_state(d: Dictionary) -> void:
	einstellen(d)

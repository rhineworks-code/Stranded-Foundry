extends "res://scripts/buildings/building.gd"
## Signalleuchte: leuchtet, solange ihre Bedingung stimmt (siehe Signalsteuerung in building.gd). Ohne Bedingung immer.

const FARBEN := [Color(1.0, 0.75, 0.25), Color(1.0, 0.12, 0.08), Color(0.20, 1.0, 0.30), Color(0.20, 0.55, 1.0), Color(1.0, 0.95, 0.90)]

var ton := 0


func farbe() -> Color:
	return FARBEN[ton]


func an() -> bool:
	return power_sat > 0.1 and sig_frei


func wants_power() -> bool:
	return true


func tick(_dt: float) -> void:
	working = an()


func regler() -> Array:
	return [{"t": "Farbe", "k": "f", "wahl": [["Gelb", 0], ["Rot", 1], ["Grün", 2], ["Blau", 3], ["Weiß", 4]], "w": ton}]


func einstellung() -> Dictionary:
	return {"f": ton} if ton != 0 else {}


func ohne_einstellung() -> Dictionary:
	return {"f": 0}


func einstellen(d: Dictionary) -> Dictionary:
	ton = clampi(int(d.get("f", ton)), 0, FARBEN.size() - 1)
	return {}


func save_state() -> Dictionary:
	return {"f": ton}


func load_state(d: Dictionary) -> void:
	einstellen(d)

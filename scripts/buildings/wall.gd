extends "res://scripts/buildings/building.gd"
## Steinmauer: hält Kreaturen auf (sie müssen sich durchbeißen).


func info() -> String:
	return "Haltbarkeit: %d / %d" % [int(hp), int(max_hp())]

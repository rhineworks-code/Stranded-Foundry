extends "res://scripts/buildings/building.gd"
## Blitzableiter: fängt Blitzeinschläge im Umkreis von 10 Feldern ab.

var flash := 0.0


func tick(dt: float) -> void:
	flash = maxf(0.0, flash - dt)


func info() -> String:
	return "Schützt Gebäude im Umkreis von 10 Feldern vor Blitzen.\nHaltbarkeit: %d / %d" % [int(hp), int(max_hp())]

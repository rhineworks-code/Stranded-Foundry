extends "res://scripts/buildings/building.gd"
## Wasserpumpe: steht am Ufer und pumpt Wasser in angrenzende Rohre (ohne Strom).

const RATE := 1200.0


func has_fluids() -> bool:
	return true


func fluid_outputs() -> Array:
	return ["water"]


func tick(dt: float) -> void:
	var w := float(fluids.get("water", 0.0))
	fluids["water"] = minf(fluid_cap("water"), w + RATE * dt)
	working = not fnets.is_empty()
	if working:
		anim += dt


func info() -> String:
	if fnets.is_empty():
		return "Wasserpumpe – kein Rohr angeschlossen"
	return "Fördert bis zu %d Wasser/s\nPuffer: %d" % [int(RATE), int(fluids.get("water", 0.0))]


func save_state() -> Dictionary:
	return save_fluids({})


func load_state(d: Dictionary) -> void:
	load_fluids(d)

extends "res://scripts/buildings/building.gd"
## Dampfkessel: verbrennt Brennstoff und macht aus Wasser Dampf.
## Wasser kommt seitlich/hinten herein, Dampf geht vorne (Pfeilrichtung) hinaus.

const STEAM_RATE := 60.0      # Dampf pro Sekunde bei voller Leistung

var fuel_kw := 1800.0
var rate := 0.0


func _init_building() -> void:
	fuel_kw = Data.buildings[type].get("fuel_kw", 1800.0)
	fuel_max = 50


func has_fluids() -> bool:
	return true


func fluid_inputs() -> Array:
	return ["water"]


func fluid_outputs() -> Array:
	return ["steam"]


func accepts(item: String) -> bool:
	return accepts_fuel(item)


func insert(item: String) -> bool:
	return add_fuel(item)


func contents() -> Dictionary:
	var d := {}
	fuel_contents(d)
	return d


func tick(dt: float) -> void:
	var water := float(fluids.get("water", 0.0))
	var steam := float(fluids.get("steam", 0.0))
	var amt := minf(STEAM_RATE * dt, minf(water, fluid_cap("steam") - steam))
	working = false
	rate = 0.0
	if amt <= 0.001:
		return
	if not burn(fuel_kw * dt * amt / (STEAM_RATE * dt)):
		return
	fluids["water"] = water - amt
	fluids["steam"] = steam + amt
	rate = amt / dt
	working = true
	anim += dt


func ui_slots() -> Array:
	return [["Brennstoff", fuel_item, fuel]]


func info() -> String:
	var s := fuel_text() + "\n"
	s += "Wasser: %d   Dampf: %d\n" % [int(fluids.get("water", 0.0)), int(fluids.get("steam", 0.0))]
	s += "Leistung: %d Dampf/s\n" % int(rate)
	s += "Wasser hinten/seitlich, Dampf vorne (Pfeil)"
	return s


func save_state() -> Dictionary:
	return save_fluids(save_fuel({}))


func load_state(d: Dictionary) -> void:
	load_fuel(d)
	load_fluids(d)

extends "res://scripts/buildings/building.gd"
## Kohlegenerator: verbrennt Kohle/Holz und liefert bis zu 900 kW.


var supply_kw := 900.0
var last_kj := 0.0
var spin := 0.0


func _init_building() -> void:
	supply_kw = Data.buildings[type]["supply"]
	fuel_max = 50


func is_generator() -> bool:
	return true


func available_supply() -> float:
	return supply_kw if has_fuel() else 0.0


func consume_supply(kj: float) -> void:
	working = kj > 0.0
	last_kj = kj
	if kj <= 0.0:
		return
	var left := kj
	while left > 0.0:
		if energy <= 0.0:
			if fuel <= 0:
				energy = 0.0
				return
			fuel -= 1
			energy += Data.FUEL_VALUE[fuel_item]
		var use := minf(left, energy)
		energy -= use
		left -= use


func accepts(item: String) -> bool:
	return accepts_fuel(item)


func insert(item: String) -> bool:
	return add_fuel(item)


func contents() -> Dictionary:
	var d := {}
	fuel_contents(d)
	return d


func tick(dt: float) -> void:
	var load_f := clampf(last_kj / (supply_kw * dt), 0.0, 1.0) if working else 0.0
	spin += dt * (0.3 + load_f * 1.7) * (1.0 if working else 0.0)
	anim += dt


func ui_slots() -> Array:
	return [["Brennstoff", fuel_item, fuel]]


func info() -> String:
	var s := fuel_text() + "\n"
	s += "Leistung: %d / %d kW\n" % [int(last_kj * 60.0), int(supply_kw)]
	if network < 0:
		s += "Kein Stromanschluss – mit [C] ein Kabel ziehen"
	else:
		s += world.power.network_text(network)
	return s


func save_state() -> Dictionary:
	return save_fuel({})


func load_state(d: Dictionary) -> void:
	load_fuel(d)

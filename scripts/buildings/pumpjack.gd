extends "res://scripts/buildings/building.gd"
## Ölpumpe: fördert Rohöl aus den Ölquellen unter sich (mit Strom).

var wells: Array = []
var rate := 0.0


func _init_building() -> void:
	wells = []
	for t in tiles():
		if world.resource_type(t) == Data.RES_OIL:
			wells.append(t)


func has_fluids() -> bool:
	return true


func fluid_outputs() -> Array:
	return ["crude_oil"]


func base_rate() -> float:
	var r := 0.0
	for t in wells:
		r += clampf(float(world.resource_amount(t)) / 1500.0, 0.2, 3.0) * 4.0
	return r


func wants_power() -> bool:
	return float(fluids.get("crude_oil", 0.0)) < fluid_cap("crude_oil") - 1.0 and not wells.is_empty()


func tick(dt: float) -> void:
	working = false
	rate = 0.0
	if power_sat <= 0.0 or not wants_power():
		return
	rate = base_rate() * power_sat * (1.0 + world.bonus("mining")) * m_tempo * (1.0 + m_gratis)
	fluids["crude_oil"] = minf(fluid_cap("crude_oil"), float(fluids.get("crude_oil", 0.0)) + rate * dt)
	working = true
	anim += dt * power_sat


func info() -> String:
	var s := "Ölquellen: %d\n" % wells.size()
	s += "Förderung: %.1f Rohöl/s\n" % (base_rate() * m_tempo * (1.0 + m_gratis))
	s += "Puffer: %d   Strom: %d%%" % [int(fluids.get("crude_oil", 0.0)), int(power_sat * 100)]
	if fnets.is_empty():
		s += "\nKein Rohr angeschlossen!"
	return s


func save_state() -> Dictionary:
	return save_fluids({})


func load_state(d: Dictionary) -> void:
	load_fluids(d)

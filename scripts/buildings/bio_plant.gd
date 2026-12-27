extends "res://scripts/buildings/generator.gd"
## Grünmeiler: verheizt nur Pflanzliches. Fester Brennstoff bringt 600 kW, Grünsprit aus dem Rohr 1200 kW.
## Dafür entsteht kaum Smog.

var fluessig := false          # läuft gerade mit Grünsprit


func has_fluids() -> bool:
	return true


func fluid_inputs() -> Array:
	return ["bio_spirit"]


func sprit() -> float:
	return float(fluids.get("bio_spirit", 0.0))


func available_supply() -> float:
	fluessig = sprit() >= 0.5
	return supply_kw if fluessig else (supply_kw * 0.5 if has_fuel() else 0.0)


func consume_supply(kj: float) -> void:
	var rest := kj
	if fluessig and kj > 0.0:
		var m := minf(sprit(), kj / Data.SPRIT_KJ)
		fluids["bio_spirit"] = sprit() - m
		rest = kj - m * Data.SPRIT_KJ
	if rest > 0.0001:
		super.consume_supply(rest)
	working = kj > 0.0
	last_kj = kj


func accepts(item: String) -> bool:
	return item in Data.PLANT_FUEL and accepts_fuel(item)


func insert(item: String) -> bool:
	return accepts(item) and add_fuel(item)


func info() -> String:
	var s := fuel_text() + "\n"
	s += "Grünsprit: %d\n" % int(sprit())
	s += "Leistung: %d / %d kW\n" % [int(last_kj * 60.0), int(supply_kw if fluessig else supply_kw * 0.5)]
	if not fluessig:
		s += "Mit Grünsprit aus einem Rohr: bis %d kW\n" % int(supply_kw)
	if network < 0:
		s += "Kein Stromanschluss – mit [C] ein Kabel ziehen"
	else:
		s += world.power.network_text(network)
	return s


func save_state() -> Dictionary:
	return save_fluids(save_fuel({}))


func load_state(d: Dictionary) -> void:
	load_fuel(d)
	load_fluids(d)

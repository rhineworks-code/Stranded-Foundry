extends "res://scripts/buildings/steam_engine.gd"
## Dampfturbine: macht aus Heißdampf eines Kernreaktors bis zu 9 MW Strom (60 Einheiten je Sekunde bei Volllast).

const KJ_JE_DAMPF := 150.0


func fluid_inputs() -> Array:
	return ["hot_steam"]


func available_supply() -> float:
	return supply_kw if float(fluids.get("hot_steam", 0.0)) >= 1.0 else 0.0


func consume_supply(kj: float) -> void:
	working = kj > 0.0
	last_kj = kj
	fluids["hot_steam"] = maxf(0.0, float(fluids.get("hot_steam", 0.0)) - kj / KJ_JE_DAMPF)


func info() -> String:
	var s := "Heißdampf: %d\n" % int(fluids.get("hot_steam", 0.0))
	s += "Leistung: %.1f / %.0f MW\n" % [last_kj * 60.0 / 1000.0, supply_kw / 1000.0]
	return s + ("Kein Stromanschluss – mit [C] ein Kabel ziehen" if network < 0 else world.power.network_text(network))

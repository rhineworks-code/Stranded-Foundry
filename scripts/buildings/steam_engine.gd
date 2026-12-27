extends "res://scripts/buildings/building.gd"
## Dampfmaschine: wandelt Dampf in bis zu 900 kW Strom um (30 Dampf/s bei Volllast).

const STEAM_PER_KJ := 1.0 / 30.0

var supply_kw := 900.0
var last_kj := 0.0
var spin := 0.0


func _init_building() -> void:
	supply_kw = Data.buildings[type]["supply"]


func has_fluids() -> bool:
	return true


func fluid_inputs() -> Array:
	return ["steam"]


func is_generator() -> bool:
	return true


func available_supply() -> float:
	var st := float(fluids.get("steam", 0.0))
	return supply_kw if st >= 1.0 else 0.0


func consume_supply(kj: float) -> void:
	working = kj > 0.0
	last_kj = kj
	fluids["steam"] = maxf(0.0, float(fluids.get("steam", 0.0)) - kj * STEAM_PER_KJ)


func tick(dt: float) -> void:
	var load_f := clampf(last_kj / (supply_kw * dt), 0.0, 1.0) if working else 0.0
	spin += dt * load_f * 6.0
	anim += dt


func info() -> String:
	var s := "Dampf: %d\n" % int(fluids.get("steam", 0.0))
	s += "Leistung: %d / %d kW\n" % [int(last_kj * 60.0), int(supply_kw)]
	if network < 0:
		s += "Kein Stromanschluss – mit [C] ein Kabel ziehen"
	else:
		s += world.power.network_text(network)
	return s


func save_state() -> Dictionary:
	return save_fluids({})


func load_state(d: Dictionary) -> void:
	load_fluids(d)

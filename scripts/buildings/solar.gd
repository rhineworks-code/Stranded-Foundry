extends "res://scripts/buildings/building.gd"
## Solarmodul: liefert tagsüber bis zu 60 kW (mit den Solarflügeln der Raumstation das Doppelte).

var supply_kw := 60.0


func _init_building() -> void:
	supply_kw = Data.buildings[type]["supply"]


func is_generator() -> bool:
	return true


func available_supply() -> float:
	return supply_kw * world.daylight() * world.hz.solar_factor() * (1.0 + world.bonus("solar"))


func consume_supply(kj: float) -> void:
	working = kj > 0.0


func draw_shadow(c: CanvasItem) -> void:
	body(c, Gfx.b["solar_panel"], true)


func draw(c: CanvasItem) -> void:
	body(c, Gfx.b["solar_panel"])


func info() -> String:
	var s := "Leistung: %d kW\n" % int(available_supply())
	if network < 0:
		s += "Kein Stromanschluss – mit [C] ein Kabel ziehen"
	else:
		s += world.power.network_text(network)
	return s

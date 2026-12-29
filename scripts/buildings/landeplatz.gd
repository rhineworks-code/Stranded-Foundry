extends "res://scripts/buildings/building.gd"
## Landeplatz für die Schiffe von der Erde. Gerufen werden sie im Fenster (heimat/heimat.gd, rufen).


func wants_power() -> bool:
	return true


func tick(dt: float) -> void:
	working = world.heimat != null and not world.heimat.schiff.is_empty() and world.heimat.schiff["ort"] == pos
	if power_sat > 0.3:
		anim += dt


func info() -> String:
	return "Strom: %d %%" % int(power_sat * 100)

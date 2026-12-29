extends "res://scripts/buildings/building.gd"
## Wohngebäude: Betten für Bewohner (heimat/heimat.gd). Braucht Strom für Licht, Luft und Heizung.


func betten() -> int:
	return int(Data.Heimat.BETTEN.get(type, 0))


func wants_power() -> bool:
	return true


func tick(dt: float) -> void:
	working = power_sat > 0.5
	if working:
		anim += dt


func info() -> String:
	if world.heimat == null:
		return ""
	var l: Array = world.heimat.bewohner(self)
	var s := "Betten: %d, belegt: %d\nStrom: %d %%" % [betten(), l.size(), int(power_sat * 100)]
	for e in l:
		s += "\n  %s" % e["name"]
	if l.is_empty():
		s += "\nHier wohnt noch niemand. Neue Bewohner kommen mit dem nächsten Schiff."
	return s

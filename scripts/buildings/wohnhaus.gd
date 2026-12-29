extends "res://scripts/buildings/building.gd"
## Wohngebäude: Betten für Bewohner (heimat/heimat.gd). Braucht Strom für Licht, Luft und Heizung.


func betten() -> int:
	return int(Data.Heimat.BETTEN.get(type, 0))


func wants_power() -> bool:
	return type != "ark"


func tick(dt: float) -> void:
	working = power_sat > 0.5 or type == "ark"
	if working:
		anim += dt


func info() -> String:
	if world.heimat == null:
		return ""
	var l: Array = world.heimat.bewohner(self)
	var s := "Betten: %d, belegt: %d\n" % [betten(), l.size()] + ("Eigener Reaktor an Bord" if type == "ark" else "Strom: %d %%" % int(power_sat * 100))
	for e in l.slice(0, 12):
		s += "\n  %s" % e["name"]
	if l.size() > 12:
		s += "\n  … und %d weitere" % (l.size() - 12)
	if l.is_empty():
		s += "\nHier wohnt noch niemand. Neue Bewohner kommen mit dem nächsten Schiff."
	return s

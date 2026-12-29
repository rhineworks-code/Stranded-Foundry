extends "res://scripts/buildings/building.gd"
## Versorgungsdepot: Nahrungsrationen und Trinkwasser für alle Bewohner. Rationen kommen von Hand, per Greifarm oder
## Förderband, Wasser durch ein Rohr.

const RATIONEN_MAX := 400
const WASSER_MAX := 1200.0

var rationen := 0


func liter() -> float:
	return float(fluids.get("water", 0.0))


func has_fluids() -> bool:
	return true


func fluid_inputs() -> Array:
	return ["water"]


func fluid_cap(_f: String) -> float:
	return WASSER_MAX


## bis zu n Liter ausgeben; ohne Strom läuft die Aufbereitung nicht
func trinken(n: float) -> float:
	if power_sat < 0.3:
		return 0.0
	var g := minf(n, liter())
	fluids["water"] = liter() - g
	return g


func accepts(item: String) -> bool:
	return item == "ration" and rationen < RATIONEN_MAX


func insert(item: String) -> bool:
	if not accepts(item):
		return false
	rationen += 1
	return true


func outputs() -> Array:
	return ["ration"] if rationen > 0 else []


func take(item: String) -> bool:
	if item != "ration" or rationen <= 0:
		return false
	rationen -= 1
	return true


func contents() -> Dictionary:
	return {"ration": rationen} if rationen > 0 else {}


func wants_power() -> bool:
	return true


func tick(dt: float) -> void:
	working = power_sat > 0.3
	if working:
		anim += dt


func ui_slots() -> Array:
	return [["Rationen", "ration", rationen]]


func info() -> String:
	var s := "Rationen: %d / %d\nTrinkwasser: %d / %d Liter\nStrom: %d %%" % [rationen, RATIONEN_MAX, int(liter()), int(WASSER_MAX), int(power_sat * 100)]
	if world.heimat != null and not world.heimat.siedler.is_empty():
		s += "\n%d Bewohner. Der Vorrat aller Depots reicht %.1f Tage." % [world.heimat.siedler.size(), world.heimat.tage()]
	s += "\nJeder isst eine Ration am Tag."
	return s


func save_state() -> Dictionary:
	return save_fluids({"r": rationen})


func load_state(d: Dictionary) -> void:
	rationen = clampi(int(d.get("r", 0)), 0, RATIONEN_MAX)
	load_fluids(d)

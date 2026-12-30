extends "res://scripts/buildings/building.gd"
## Versorgungsdepot: Nahrungsrationen und Trinkwasser für alle Bewohner. Rationen kommen von Hand, per Greifarm oder
## Förderband, Wasser durch ein Rohr.

const WASSER_MAX := 1200.0

var waren := {"ration": 0, "clothes": 0, "medicine": 0, "furniture": 0}
var rationen: int:
	get:
		return waren["ration"]
	set(v):
		waren["ration"] = v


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


static func platz(item: String) -> int:
	return int(Data.Heimat.BEDARF[item]["lager"])


func accepts(item: String) -> bool:
	return waren.has(item) and int(waren[item]) < platz(item)


func insert(item: String) -> bool:
	if not accepts(item):
		return false
	waren[item] += 1
	return true


func outputs() -> Array:
	return waren.keys().filter(func(w): return waren[w] > 0)


func take(item: String) -> bool:
	if int(waren.get(item, 0)) <= 0:
		return false
	waren[item] -= 1
	return true


func contents() -> Dictionary:
	var d := {}
	for w in waren:
		if waren[w] > 0:
			d[w] = waren[w]
	return d


func wants_power() -> bool:
	return true


func tick(dt: float) -> void:
	working = power_sat > 0.3
	if working:
		anim += dt


func ui_slots() -> Array:
	return waren.keys().map(func(w): return ["%s %d/%d" % [Data.item_name(w), waren[w], platz(w)], w, waren[w]])


func info() -> String:
	var s := "Trinkwasser: %d / %d Liter\nStrom: %d %%" % [int(liter()), int(WASSER_MAX), int(power_sat * 100)]
	var h = world.heimat
	if h != null and not h.siedler.is_empty():
		s += "\n%d Bewohner. Das Essen aller Depots reicht %.1f Tage." % [h.siedler.size(), h.tage()]
		var fehlt := waren.keys().filter(func(w): return h.gut.get(w, 1.0) < 0.9)
		if not fehlt.is_empty():
			s += "\nEs fehlt: " + ", ".join(fehlt.map(func(w): return Data.Heimat.BEDARF[w]["name"]))
	s += "\nJeder isst eine Ration am Tag. Kleidung, Medizin und Möbel brauchen erst größere Siedlungen."
	return s


func save_state() -> Dictionary:
	return save_fluids({"w": waren})


func load_state(d: Dictionary) -> void:
	var w: Dictionary = d.get("w", {"ration": d.get("r", 0)})
	for k in waren:
		waren[k] = clampi(int(w.get(k, 0)), 0, platz(k))
	load_fluids(d)


func entnehmen(item: String, n: int, _fach: String) -> int:
	var m := clampi(n, 0, int(waren.get(item, 0)))
	if m > 0:
		waren[item] -= m
	return m

extends "res://scripts/buildings/building.gd"
## Gebäude für das Leben in der Siedlung („Neue Heimat“, Paket 5): Straßenstück, Auto, Parkplatz, Haltestelle, Busdepot,
## Stadtpark, Café und Marktplatz.

## Fahrzeuge, die hineinpassen
const HOF := {"car_park": ["car", 4], "bus_depot": ["bus", 2]}

var n := 0                       # Fahrzeuge auf dem Hof


func _strasse():
	return world.heimat.strassen if world.heimat != null else null


## Liegt das Gebäude an einer Straße?
func an_strasse() -> bool:
	return _strasse() != null and _strasse().anschluss(self) != null


func accepts(item: String) -> bool:
	return HOF.has(type) and item == HOF[type][0] and n < int(HOF[type][1])


func insert(item: String) -> bool:
	if not accepts(item):
		return false
	n += 1
	return true


func outputs() -> Array:
	return [HOF[type][0]] if n > 0 else []


func take(item: String) -> bool:
	if n <= 0 or item != HOF[type][0]:
		return false
	n -= 1
	return true


func contents() -> Dictionary:
	return {HOF[type][0]: n} if n > 0 else {}


func wants_power() -> bool:
	return float(Data.buildings[type].get("power", 0.0)) > 0.0


func tick(dt: float) -> void:
	if type in ["road", "car", "park", "market", "monument"]:
		return
	working = not wants_power() or power_sat > 0.3
	if working:
		anim += dt


func ui_slots() -> Array:
	return [["%s %d/%d" % [Data.item_name(HOF[type][0]), n, HOF[type][1]], HOF[type][0], n]] if HOF.has(type) else []


func info() -> String:
	var h = world.heimat
	if h == null:
		return ""
	var s := ""
	match type:
		"road":
			var st = h.strassen
			st.pruefen()
			var k: int = st.netz.get(pos, 0)
			var an := 0
			for b in world.buildings:
				an += int(b.type != "road" and st.netz_von(b) == k)
			return "Straßennetz: %d Stücke, %d Gebäude liegen daran" % [st.groesse.get(k, 0), an]
		"car":
			return "Mit B steigst du ein. Auf Straßen fährt es am schnellsten.\nAuf einem Parkplatz nutzen es die Bewohner."
		"car_park", "bus_depot":
			s = "Fahrzeuge: %d / %d\n" % [n, HOF[type][1]]
		"bus_stop":
			var hs: Array = h.halte()
			s = "Haltestellen im Netz: %d\n" % hs.filter(func(b): return h.strassen.netz_von(b) == h.strassen.netz_von(self)).size()
	if D_FREI.has(type):
		s += "Platz für %d Leute nach Feierabend\n" % D_FREI[type]
	elif not an_strasse():
		s += "Liegt an keiner Straße – höchstens drei Felder Abstand\n"
	if wants_power():
		s += "Strom: %d %%\n" % int(power_sat * 100)
	s += "Mobilität: %d %%, Freizeit: %d %%" % [int(h.mobil * 100), int(h.freizeit * 100)]
	return s


const D_FREI := {"park": 10, "cafe": 14, "market": 12, "monument": 4, "ferris_wheel": 20}


func save_state() -> Dictionary:
	return {"n": n} if n > 0 else {}


func load_state(d: Dictionary) -> void:
	n = int(d.get("n", 0))

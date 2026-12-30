extends "res://scripts/buildings/building.gd"
## Kernreaktor: macht aus Brennstäben und Wasser Heißdampf für Dampfturbinen. Er drosselt sich selbst, wenn niemand
## Dampf abnimmt. Stehen laufende Reaktoren direkt nebeneinander, steigt die Leistung. Abgebrannte Stäbe müssen heraus.

const STAB_KJ := 7200000.0         # Energie eines Brennstabs
const RATE := 240.0                # Heißdampf je Sekunde
const JE_DAMPF := 150.0            # kJ je Einheit Heißdampf
const ALT_MAX := 10                # so viele abgebrannte Stäbe fasst er
const NACHBAR := 0.5               # Mehrleistung je laufendem Nachbarn

var alt := 0
var last_k := 0.0                  # Auslastung (Anzeige)
var nachbarn := 0
var _nt := 0.0


func _init_building() -> void:
	fuel_max = 10


func has_fluids() -> bool:
	return true


func fluid_inputs() -> Array:
	return ["water"]


func fluid_outputs() -> Array:
	return ["hot_steam"]


func fluid_cap(_f: String) -> float:
	return 800.0


func accepts(item: String) -> bool:
	return item == "fuel_rod" and fuel < fuel_max


func insert(item: String) -> bool:
	if not accepts(item):
		return false
	fuel += 1
	return true


func outputs() -> Array:
	return ["spent_rod"] if alt > 0 else []


func take(item: String) -> bool:
	if item != "spent_rod" or alt <= 0:
		return false
	alt -= 1
	return true


func contents() -> Dictionary:
	var d := {}
	if fuel > 0:
		d["fuel_rod"] = fuel
	if alt > 0:
		d["spent_rod"] = alt
	return d


func has_fuel() -> bool:
	return fuel > 0 or energy > 0.0


func _zaehle_nachbarn() -> int:
	var da := {}
	for x in size.x:
		for t in [pos + Vector2i(x, -1), pos + Vector2i(x, size.y)]:
			da[world.building_at(t)] = true
	for y in size.y:
		for t in [pos + Vector2i(-1, y), pos + Vector2i(size.x, y)]:
			da[world.building_at(t)] = true
	var n := 0
	for b in da:
		if b != null and b.type == type and b.has_fuel():
			n += 1
	return n


func tick(dt: float) -> void:
	_nt -= dt
	if _nt <= 0.0:
		_nt = 1.0
		nachbarn = _zaehle_nachbarn()
	working = false
	last_k = 0.0
	if energy <= 0.0:
		if fuel <= 0 or alt >= ALT_MAX:
			return
		fuel -= 1
		energy += STAB_KJ
	var stark := RATE * (1.0 + NACHBAR * nachbarn) * dt
	var wasser := float(fluids.get("water", 0.0))
	var dampf := float(fluids.get("hot_steam", 0.0))
	var n := minf(stark, minf(wasser, fluid_cap("hot_steam") - dampf))
	if n <= 0.001:
		return
	fluids["water"] = wasser - n
	fluids["hot_steam"] = dampf + n
	energy -= n * JE_DAMPF
	if energy <= 0.0:
		energy = 0.0
		alt += 1
	working = true
	last_k = n / stark
	anim += dt


func ui_slots() -> Array:
	return [["Brennstäbe", "fuel_rod", fuel], ["Abgebrannt", "spent_rod", alt]]


func info() -> String:
	var s := "Leistung: %.1f MW" % (last_k * RATE * (1.0 + NACHBAR * nachbarn) * JE_DAMPF / 1000.0)
	if nachbarn > 0:
		s += "  (+%d %% durch %d Nachbarn)" % [int(NACHBAR * nachbarn * 100), nachbarn]
	s += "\nStab im Kern: %d %%\n" % int(100.0 * energy / STAB_KJ)
	s += "Wasser: %d   Heißdampf: %d\n" % [int(fluids.get("water", 0.0)), int(fluids.get("hot_steam", 0.0))]
	if alt >= ALT_MAX:
		s += "Voll mit abgebrannten Stäben – mit einem Greifarm herausholen\n"
	return s + "Wasser hinten/seitlich, Heißdampf vorne (Pfeil) zu Dampfturbinen. Ein Reaktor versorgt vier Turbinen."


func save_state() -> Dictionary:
	return save_fluids({"fuel": fuel, "energy": energy, "alt": alt})


func load_state(d: Dictionary) -> void:
	fuel = int(d.get("fuel", 0))
	energy = float(d.get("energy", 0.0))
	alt = int(d.get("alt", 0))
	load_fluids(d)


func entnehmen(item: String, n: int, fach: String) -> int:
	if item != "fuel_rod":
		return super(item, n, fach)
	var m := clampi(n, 0, fuel)
	fuel -= m
	return m

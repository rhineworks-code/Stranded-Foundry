extends "res://scripts/buildings/rail.gd"
## Umschlagplatz für den Fernverkehr: Güterbahnhof (Magnetbahn), LKW-Station und Drohnenhafen.
## „Beladen“: Bänder und Greifarme füllen das Lager, Fahrzeuge holen es ab.
## „Entladen“: Fahrzeuge laden hier ab, das Lager gibt von selbst auf angrenzende Bänder aus.

const CAP := {"rail_station": 4800, "truck_station": 2400, "drone_port": 1200}

var store := {}
var summe := 0
var beladen := true          # Fahrzeuge werden hier beladen
var name_ := ""
var aktiv := 0.0             # ein Fahrzeug ist hier oder hierher unterwegs (braucht Strom)
var _cd := 0.0


func _init_building() -> void:
	name_ = world.fern.neuer_name(type) if world != null and world.fern != null else ""


func slots() -> int:
	return 2 if type == "rail_station" else 0


func cap() -> int:
	return CAP[type]


func frei() -> int:
	return cap() - summe


func rein(item: String, n: int) -> int:
	n = clampi(n, 0, frei())
	if n > 0:
		store[item] = int(store.get(item, 0)) + n
		summe += n
	return n


func raus(item: String, n: int) -> int:
	n = mini(n, int(store.get(item, 0)))
	if n > 0:
		add_to(store, item, -n)
		summe -= n
	return n


func accepts(_item: String) -> bool:
	return beladen and summe < cap()


func insert(item: String) -> bool:
	return rein(item, 1) == 1


func outputs() -> Array:
	return store.keys()


func take(item: String) -> bool:
	return raus(item, 1) == 1


func contents() -> Dictionary:
	return store.duplicate()


func wants_power() -> bool:
	return aktiv > 0.0


## Arbeitstempo der Verladung (0 = kein Strom)
func kraft() -> float:
	return power_sat if network >= 0 else 0.0


func tick(dt: float) -> void:
	aktiv = maxf(0.0, aktiv - dt)
	working = aktiv > 0.0 and power_sat > 0.05
	if working:
		anim += dt
	if beladen or summe <= 0:
		return
	# Ausgabe auf alle Bänder, die von hier wegführen
	for t in _rand():
		var nb = world.building_at(t[0])
		if nb == null or summe <= 0:
			continue
		var item: String = store.keys()[0]
		if Data.is_belt(nb.type) and (not Data.is_vertical(nb.type) or nb.type == "belt_lift"):
			if ((nb.dir + 2) % 4 == t[1] and nb.type != "belt_lift") or not nb.nimmt_von(t[0] - Data.DIRS[t[1]]):
				continue
			var n: int = mini(Data.STACK if nb.heap else 1, int(store[item]))
			if nb.hand_over({"item": item, "n": n}, 0.0 if nb.dir == t[1] else 0.5, nb.speed * dt):
				raus(item, n)
		elif Data.is_splitter(nb.type) and nb.dir == t[1] and nb.put(item, 1):
			raus(item, 1)


## Kacheln ringsum mit der Richtung, in der sie liegen
func _rand() -> Array:
	var r := []
	for y in size.y:
		r.append([pos + Vector2i(size.x, y), 0])
		r.append([pos + Vector2i(-1, y), 2])
	for x in size.x:
		r.append([pos + Vector2i(x, size.y), 1])
		r.append([pos + Vector2i(x, -1), 3])
	return r


func ui_slots() -> Array:
	var r := []
	for k in store:
		r.append(["", k, store[k]])
	return r


func info() -> String:
	var s := "Lager: %d / %d\n" % [summe, cap()]
	if type == "rail_station":
		var n := mates().size()
		s += "Kein Gleis angeschlossen – baue Bahnstützen vor oder hinter den Bahnhof\n" if n == 0 else ("Endbahnhof mit Wendeschleife\n" if n == 1 else "Durchgangsbahnhof\n")
	var f: Array = world.fern.fz.filter(func(q): return q["art"] == world.fern.ART[type] and q["plan"].any(func(p): return p["s"] == pos))
	return s + ("Noch kein Fahrzeug hält hier." if f.is_empty() else "%d %s hier." % [f.size(), "Fahrzeug hält" if f.size() == 1 else "Fahrzeuge halten"])


func regler() -> Array:
	return [{"t": "Fahrzeuge werden hier", "k": "m", "wahl": [["beladen", 1], ["entladen", 0]], "w": int(beladen)},
		{"t": "Name", "k": "nm", "text": name_}]


func einstellung() -> Dictionary:
	return {"m": int(beladen)}


func einstellen(d: Dictionary) -> Dictionary:
	if d.has("m"):
		beladen = int(d["m"]) == 1
	if d.has("nm") and str(d["nm"]).strip_edges() != "":
		name_ = str(d["nm"]).strip_edges().left(28)
	return {}


func nimmt_einstellung(t: String, _d: Dictionary) -> bool:
	return CAP.has(t)


func einstellung_text(d: Dictionary) -> String:
	return "beladen" if int(d.get("m", 1)) == 1 else "entladen"


func save_state() -> Dictionary:
	var d := super.save_state()
	d.merge({"store": store, "m": int(beladen), "nm": name_, "a": snappedf(aktiv, 0.01)})
	return d


func load_state(d: Dictionary) -> void:
	super.load_state(d)
	store = {}
	summe = 0
	var s: Dictionary = d.get("store", {})
	for k in s:
		store[str(k)] = int(s[k])
		summe += int(s[k])
	beladen = int(d.get("m", 1)) == 1
	name_ = str(d.get("nm", name_))
	aktiv = float(d.get("a", 0.0))

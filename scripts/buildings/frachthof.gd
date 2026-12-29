extends "res://scripts/buildings/building.gd"
## Frachthof: sammelt Waren für die Aufträge der Erde und nimmt Bestellungen an (heimat/handel.gd). Beliefert wird er von
## Hand, per Greifarm oder Förderband; was von der Erde kommt, holen Greifarme oder du ab.

var waren := {}                  # für die Erde
var eingang := {}                # von der Erde


func _handel():
	return world.heimat.handel if world.heimat != null else null


func accepts(item: String) -> bool:
	var l = _handel()
	return l != null and l.menge(item) < l.gesucht(item)


func insert(item: String) -> bool:
	if not accepts(item):
		return false
	waren[item] = int(waren.get(item, 0)) + 1
	return true


## Greifarme holen nur die Lieferungen heraus, nicht was für die Erde bereitliegt
func outputs() -> Array:
	return eingang.keys().filter(func(w): return eingang[w] > 0)


func take(item: String) -> bool:
	for d in [eingang, waren]:
		if int(d.get(item, 0)) > 0:
			d[item] -= 1
			if d[item] <= 0:
				d.erase(item)
			return true
	return false


func contents() -> Dictionary:
	var d := {}
	for q in [waren, eingang]:
		for w in q:
			if q[w] > 0:
				d[w] = int(d.get(w, 0)) + int(q[w])
	return d


func wants_power() -> bool:
	return true


func tick(dt: float) -> void:
	working = power_sat > 0.3
	if working:
		anim += dt


func ui_slots() -> Array:
	var l := []
	var hd = _handel()
	if hd != null:
		for w in waren.keys() + hd.auftraege.reduce(func(a, e): return a + e["braucht"].keys().filter(func(q): return not a.has(q) and not waren.has(q)), []):
			l.append(["%s %d/%d" % [Data.item_name(w), int(waren.get(w, 0)), hd.gesucht(w)], w, int(waren.get(w, 0))])
	for w in eingang:
		l.append(["Von der Erde: %s" % Data.item_name(w), w, eingang[w]])
	return l


func info() -> String:
	var hd = _handel()
	if hd == null:
		return ""
	var s := "Strom: %d %%\nCredits: %d  ·  erfüllte Aufträge: %d\n" % [int(power_sat * 100), hd.credits, hd.fertig]
	if hd.hof() != self:
		s += "Die Kapsel startet vom ersten Frachthof. Dieser hier ist ein zusätzliches Lager.\n"
	else:
		s += {"da": "Die Kapsel steht bereit.", "hoch": "Die Kapsel startet.", "oben": "Die Kapsel ist beim Frachter im Orbit.", "runter": "Die Kapsel landet."}[hd.kapsel["z"]] + "\n"
	return s + "Aufträge und Bestellungen findest du unter [F10], Reiter Handel."


func save_state() -> Dictionary:
	return {"w": waren, "e": eingang}


func load_state(d: Dictionary) -> void:
	waren = {}
	eingang = {}
	for k in d.get("w", {}):
		waren[k] = int(d["w"][k])
	for k in d.get("e", {}):
		eingang[k] = int(d["e"][k])

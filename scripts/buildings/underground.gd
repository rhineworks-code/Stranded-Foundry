extends "res://scripts/buildings/belt.gd"
## Unterirdisches Band: Eingang ("in") taucht ab, Ausgang ("out") bis zu MAX_GAP Kacheln weiter vorne.
## Der erste gesetzte wird Eingang; ein zweiter in gleicher Richtung dahinter wird automatisch Ausgang.

const MAX_GAP := 5
var mode := ""            # "in" / "out"
var partner = null


func _init_building() -> void:
	super._init_building()
	speed = SPEED
	# Liegt hinter mir ein freier Eingang gleicher Richtung? Dann bin ich der Ausgang.
	mode = "in"
	for k in range(1, MAX_GAP + 2):
		var b = world.building_at(pos - dir_vec() * k)
		if b != null and b.type == "underground_belt" and b.dir == dir:
			if b.mode == "in" and b._find_partner(pos) == null:
				mode = "out"
			break


## nächster Ausgang vor einem Eingang (ignore = Kachel, die schon belegt werden soll)
func _find_partner(extra := Vector2i(-99999, -99999)):
	for k in range(1, MAX_GAP + 2):
		var t: Vector2i = pos + dir_vec() * k
		if t == extra:
			return null
		var b = world.building_at(t)
		if b != null and b.type == "underground_belt" and b.dir == dir:
			return b if b.mode == "out" else null
	return null


func update_curve() -> void:
	curve = 0
	partner = _find_partner() if mode == "in" else null


func input_tile() -> Vector2i:
	return pos - dir_vec()


func tick(dt: float) -> void:
	if mode == "out":
		super.tick(dt)
		return
	if items.is_empty():
		return
	var step := speed * dt
	for i in items.size():
		var limit := 1.0 if i == 0 else float(items[i - 1]["p"]) - SPACING
		items[i]["p"] = maxf(minf(float(items[i]["p"]) + step, limit), float(items[i]["p"]))
	if float(items[0]["p"]) >= 1.0 and partner != null and is_instance_valid(partner) and partner.can_insert_at(0.0):
		partner.insert_at(items[0]["item"], 0.0)
		items.remove_at(0)


func info() -> String:
	var s := ("Eingang" if mode == "in" else "Ausgang")
	if mode == "in":
		s += " – " + ("verbunden" if partner != null else "kein Ausgang in Reichweite (max. %d Felder)" % MAX_GAP)
	return s + "\n" + super.info()


func save_state() -> Dictionary:
	var d := super.save_state()
	d["mode"] = mode
	return d


func load_state(d: Dictionary) -> void:
	super.load_state(d)
	mode = str(d.get("mode", mode))

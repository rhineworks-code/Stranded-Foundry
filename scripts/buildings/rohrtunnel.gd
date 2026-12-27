extends "res://scripts/buildings/pipe.gd"
## Tunnelrohr: führt ein Rohr unter Bändern, Wegen und anderen Rohren hindurch.
## Wie beim Tunnelband: Das erste taucht ab, das zweite in gleicher Richtung kommt wieder hoch.

const WEIT := 11                   # höchster Abstand der beiden Enden

var mode := "in"


func _init_building() -> void:
	for k in range(1, WEIT + 1):
		var b = world.building_at(pos - dir_vec() * k)
		if b != null and b.type == type and b.dir == dir:
			if b.mode == "in" and b.gegen() == null:
				mode = "out"
			break


## das andere Ende
func gegen():
	var d: Vector2i = dir_vec() * (1 if mode == "in" else -1)
	for k in range(1, WEIT + 1):
		var b = world.building_at(pos + d * k)
		if b != null and b.type == type and b.dir == dir:
			return b if b.mode != mode else null
	return null


## Kachel, an der das Rohr oberirdisch weitergeht
func muendung() -> Vector2i:
	return pos - dir_vec() if mode == "in" else pos + dir_vec()


func anschluesse() -> Array:
	return [[pos, muendung()]]


func info() -> String:
	return ("Verbunden mit dem Gegenstück" if gegen() != null else "Kein Gegenstück – setze ein zweites Tunnelrohr in gleicher Richtung, höchstens %d Felder weiter" % WEIT) + "\n" + world.fluids.pipe_text(self)


func save_state() -> Dictionary:
	var d := super.save_state()
	d["mode"] = mode
	return d


func load_state(d: Dictionary) -> void:
	super.load_state(d)
	mode = str(d.get("mode", mode))

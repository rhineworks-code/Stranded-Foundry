extends "res://scripts/buildings/building.gd"
## Rohr: verbindet Flüssigkeitsgebäude. Der Vorrat liegt im Rohrnetz (siehe fluids.gd).

var ftype := ""
var amount := 0.0
var fnet := -1


## so viel fasst dieses Stück
func rohr_cap() -> float:
	return 100.0


## Übergänge: [[eigene Kachel, Nachbarkachel], …]
func anschluesse() -> Array:
	return [[pos, pos + Vector2i(1, 0)], [pos, pos + Vector2i(0, 1)], [pos, pos + Vector2i(-1, 0)], [pos, pos + Vector2i(0, -1)]]


## Stück ohne Nachbarkachel verbunden (Gegenstück eines Tunnelrohrs)
func gegen():
	return null


func info() -> String:
	return world.fluids.pipe_text(self) + "\nTipp: Netze führen immer nur eine Flüssigkeit."


func fill() -> float:
	var n: Dictionary = world.fluids.net_of(self)
	if n.is_empty() or n["cap"] <= 0.0:
		return 0.0
	return n["amount"] / n["cap"]


func current_fluid() -> String:
	var n: Dictionary = world.fluids.net_of(self)
	return "" if n.is_empty() else str(n["fluid"])


func save_state() -> Dictionary:
	var n: Dictionary = world.fluids.net_of(self)
	if n.is_empty():
		return {"f": ftype, "a": amount}
	return {"f": n["fluid"], "a": n["amount"] * rohr_cap() / maxf(1.0, n["cap"])}


func load_state(d: Dictionary) -> void:
	ftype = str(d.get("f", ""))
	amount = float(d.get("a", 0.0))

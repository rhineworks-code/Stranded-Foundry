extends "res://scripts/buildings/pipe.gd"
## Steigrohr: führt Flüssigkeit durch die Decke. Steht unten und reicht bis nach oben; auf beiden Stockwerken schließt es
## ringsum an wie ein gewöhnliches Rohr.

const Schacht := preload("res://scripts/bau/schacht.gd")
const Lift := preload("res://scripts/buildings/lift.gd")

var stock := 1
var oben_l: Array = []
var _belegt: Array = []
var rev := 0
var _form := ""


func _init_building() -> void:
	pruefe_decken()


func tiles() -> Array:
	return [pos] + oben_l


func fertig() -> bool:
	return not oben_l.is_empty()


func kopf() -> Vector2i:
	return oben_l[-1] if not oben_l.is_empty() else pos


func hoehe_oben() -> float:
	return world.stand_y(kopf(), Vector2i.ONE) - fuss_y() if fertig() else 0.0


func hoehe() -> float:
	return hoehe_oben() + 0.8


func form() -> String:
	return _form


## Decken nachsehen (beim Bauen, beim Laden und wenn sich das Rohrnetz ändert)
func pruefe_decken() -> void:
	oben_l = Schacht.kacheln(world, pos, stock)
	if not _belegt.is_empty() and _belegt != tiles():
		world.umlegen(self, _belegt)
	var f := "%.2f" % hoehe_oben()
	if f != _form:
		_form = f
		rev += 1


func rohr_cap() -> float:
	return 200.0


func anschluesse() -> Array:
	var r := super.anschluesse()
	if fertig():
		for d in Data.DIRS:
			r.append([kopf(), kopf() + d])
	return r


func regler() -> Array:
	var n: int = Schacht.decken(world, pos).size()
	return [{"t": "Stockwerke auf einmal", "k": "n", "zahl": stock, "min": 1, "max": maxi(1, mini(n, Schacht.HOCH_MAX))}] if n > 1 or stock > 1 else []


func einstellung() -> Dictionary:
	return {"n": stock} if stock != 1 else {}


func ohne_einstellung() -> Dictionary:
	return {"n": 1}


func einstellen(d: Dictionary) -> Dictionary:
	stock = Lift.Schacht_stock(world, type, pos, dir, clampi(int(d.get("n", stock)), 1, Schacht.HOCH_MAX), oben_l)
	pruefe_decken()
	world.fluids.dirty = true
	return {}


func info() -> String:
	return ("Führt %.1f Felder nach oben\n" % hoehe_oben() if fertig() else "Darüber fehlt eine Decke\n") + world.fluids.pipe_text(self)


func save_state() -> Dictionary:
	var d := super.save_state()
	if stock != 1:
		d["n"] = stock
	return d


func load_state(d: Dictionary) -> void:
	super.load_state(d)
	stock = clampi(int(d.get("n", 1)), 1, Schacht.HOCH_MAX)
	pruefe_decken()

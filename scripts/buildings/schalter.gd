extends "res://scripts/buildings/pole.gd"
## Stromschalter: verbindet zwei Stromnetze oder trennt sie. Von Hand oder von selbst nach dem Stand der Stromspeicher.

var an := true
var auto := false
var unter := 20                    # Automatik: einschalten, wenn die Speicher darunter fallen (%)
var ueber := 80                    # … und ausschalten, wenn sie darüber steigen (%)
var _t := 0.0


func covers(_b) -> bool:
	return false


func schalte(ja: bool) -> void:
	if an != ja:
		an = ja
		world.power.dirty = true


## Ladestand der angeschlossenen Netze (niedrigster), -1 = kein Speicher angeschlossen
func speicherstand() -> float:
	var best := -1.0
	for n in world.power.netze_an(self):
		if float(n["bat_max"]) > 0.0:
			var f: float = float(n["bat"]) / float(n["bat_max"])
			best = f if best < 0.0 else minf(best, f)
	return best


func tick(dt: float) -> void:
	if sk != "":
		schalte(true)                    # die Signalsteuerung hat Vorrang
		return
	_t -= dt
	if not auto or _t > 0.0:
		return
	_t = 0.5
	var s := speicherstand()
	if s < 0.0:
		return
	if s * 100.0 <= unter:
		schalte(true)
	elif s * 100.0 >= ueber:
		schalte(false)


func regler() -> Array:
	var l := [{"t": "Schalter", "k": "m", "wahl": [["An", 1], ["Aus", 0], ["Automatik", 2]], "w": 2 if auto else int(an)}]
	if auto:
		l.append({"t": "Einschalten, wenn die Speicher fallen unter", "k": "u", "zahl": unter, "min": 0, "max": 95, "um": 5, "einheit": " %"})
		l.append({"t": "Ausschalten, wenn sie steigen über", "k": "o", "zahl": ueber, "min": 5, "max": 100, "um": 5, "einheit": " %"})
	return l


func einstellung() -> Dictionary:
	return {"m": 2 if auto else int(an), "u": unter, "o": ueber}


func einstellen(d: Dictionary) -> Dictionary:
	if d.has("m"):
		auto = int(d["m"]) == 2
		if not auto:
			schalte(int(d["m"]) == 1)
	unter = clampi(int(d.get("u", unter)), 0, 95)
	ueber = clampi(int(d.get("o", ueber)), unter + 5, 100)
	return {}


func einstellung_text(d: Dictionary) -> String:
	return ["Aus", "An", "Automatik"][clampi(int(d.get("m", 0)), 0, 2)]


func info() -> String:
	var s := "Verbunden" if an else "Getrennt"
	if auto:
		var f := speicherstand()
		s += "\nAutomatik: " + ("kein Stromspeicher angeschlossen" if f < 0.0 else "Speicher zu %d %% voll" % int(f * 100.0))
	return s + "\nSetze ihn zwischen zwei Stromnetze, deren Masten sich nicht direkt erreichen."


func save_state() -> Dictionary:
	return {"an": an, "auto": auto, "u": unter, "o": ueber}


func load_state(d: Dictionary) -> void:
	auto = bool(d.get("auto", false))
	unter = int(d.get("u", 20))
	ueber = int(d.get("o", 80))
	schalte(bool(d.get("an", true)))

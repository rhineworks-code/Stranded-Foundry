extends "res://scripts/buildings/building.gd"
## Stromspeicher: lädt mit überschüssigem Strom und springt ein, sobald die Erzeugung nicht reicht.

const MAX_KJ := 20000.0
const LEISTUNG := 400.0            # kW, höchstens hinein oder heraus

var energie := 0.0                 # kJ
var fluss := 0.0                   # kW, positiv = lädt


func ist_speicher() -> bool:
	return true


func stand() -> float:
	return energie / MAX_KJ


## so viel kann er gerade abgeben bzw. aufnehmen (kW) bei Schrittweite dt
func kann_geben(dt: float) -> float:
	return minf(LEISTUNG, energie / dt)


func kann_nehmen(dt: float) -> float:
	return minf(LEISTUNG, (MAX_KJ - energie) / dt)


## kw > 0 laden, < 0 entladen
func fliesse(kw: float, dt: float) -> void:
	energie = clampf(energie + kw * dt, 0.0, MAX_KJ)
	fluss = kw
	working = absf(kw) > 0.5


func tick(dt: float) -> void:
	if working:
		anim += dt


func info() -> String:
	var s := "Ladung: %d %%  (%.1f von %.0f MJ)\n" % [int(stand() * 100.0), energie / 1000.0, MAX_KJ / 1000.0]
	s += "Lädt mit %d kW" % int(fluss) if fluss > 0.5 else ("Gibt %d kW ab" % int(-fluss) if fluss < -0.5 else "In Bereitschaft")
	return s + "\n" + ("Kein Stromanschluss – mit [C] ein Kabel ziehen" if network < 0 else world.power.network_text(network))


func save_state() -> Dictionary:
	return {"e": snappedf(energie, 0.1)}


func load_state(d: Dictionary) -> void:
	energie = clampf(float(d.get("e", 0.0)), 0.0, MAX_KJ)

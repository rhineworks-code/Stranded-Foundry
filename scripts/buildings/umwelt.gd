extends "res://scripts/buildings/building.gd"
## Gebäude, die den Planeten verändern („Neue Heimat“, Paket 4): Klärwerk, Luftwerk, Wetterturm, Baumschule, Futterstelle.
## Jedes hebt einen der fünf Werte aus heimat/heimat.gd, solange Strom, Wasser und Nachschub reichen.

## wert = was steigt, waren = Nachschub, dauer = Sekunden je Stück, lager = so viel passt hinein, liter = Wasser je Sekunde
const ART := {
	"water_works": {"wert": "wasser", "waren": ["air_filter"], "dauer": 60.0, "lager": 20},
	"air_works": {"wert": "luft", "waren": ["air_filter"], "dauer": 60.0, "lager": 20, "liter": 2.0},
	"weather_tower": {"wert": "wetter", "waren": [], "dauer": 1.0, "lager": 0},
	"nursery": {"wert": "boden", "waren": ["fertilizer"], "dauer": 24.0, "lager": 20, "liter": 1.0},
	"feeder": {"wert": "leben", "waren": ["vegetable", "berry", "thorn_fruit", "frost_berry", "grain"], "dauer": 24.0, "lager": 40},
}
const NAME := {"luft": "Luft", "wasser": "Wasser", "boden": "Boden", "wetter": "Wetter", "leben": "Zusammenleben"}

var waren := {}
var rest := 0.0                  # Sekunden, die das angebrochene Stück noch reicht
var zeit := 0.0                  # Baumschule: bis zum nächsten Setzling
var am_wasser := false


func _art() -> Dictionary:
	return ART[type]


func wert() -> String:
	return ART[type]["wert"]


func menge() -> int:
	return waren.values().reduce(func(a, b): return a + b, 0)


func has_fluids() -> bool:
	return ART[type].has("liter")


func fluid_inputs() -> Array:
	return ["water"] if has_fluids() else []


func _fluid_in_possible() -> bool:
	return has_fluids()


func fluid_cap(_f: String) -> float:
	return 300.0


func accepts(item: String) -> bool:
	return item in ART[type]["waren"] and menge() < int(ART[type]["lager"])


func insert(item: String) -> bool:
	if not accepts(item):
		return false
	add_to(waren, item, 1)
	return true


func outputs() -> Array:
	return waren.keys()


func take(item: String) -> bool:
	if int(waren.get(item, 0)) <= 0:
		return false
	add_to(waren, item, -1)
	if int(waren.get(item, 0)) <= 0:
		waren.erase(item)
	return true


func contents() -> Dictionary:
	return waren.duplicate()


## Fehlt etwas außer Strom? "" = alles da
func fehlt() -> String:
	var a: Dictionary = _art()
	if world.heimat == null:
		return "ohne Siedlung"
	if a.has("liter") and float(fluids.get("water", 0.0)) < 1.0:
		return "water"
	if not (a["waren"] as Array).is_empty() and rest <= 0.0 and waren.is_empty():
		return a["waren"][0]
	return ""


func wants_power() -> bool:
	return float(Data.buildings[type]["power"]) > 0.0 and fehlt() == ""


func tick(dt: float) -> void:
	working = false
	if fehlt() != "":
		return
	var k: float = power_sat if float(Data.buildings[type]["power"]) > 0.0 else 1.0
	if k <= 0.02:
		return
	working = true
	anim += dt * k
	var a: Dictionary = _art()
	var h := dt * k * m_tempo
	if not (a["waren"] as Array).is_empty():
		rest -= h
		if rest <= 0.0 and not waren.is_empty():
			var w: String = waren.keys()[0]
			take(w)
			rest += float(a["dauer"])
		rest = maxf(rest, 0.0)
	if a.has("liter"):
		fluids["water"] = maxf(0.0, float(fluids.get("water", 0.0)) - float(a["liter"]) * h)
	if type == "nursery":
		zeit += h * (1.0 + world.heimat.wirkung("garten"))
		if zeit >= float(a["dauer"]):
			zeit = 0.0
			world.heimat.pflanzen(self)
	else:
		world.heimat.beitrag(wert(), h, type)


func ui_slots() -> Array:
	return (ART[type]["waren"] as Array).filter(func(w): return type != "feeder" or waren.has(w) or w == "vegetable").map(func(w): return ["%s %d" % [Data.item_name(w), int(waren.get(w, 0))], w, int(waren.get(w, 0))])


func info() -> String:
	var a: Dictionary = _art()
	var s := ""
	if a.has("liter"):
		s += "Wasser: %d / %d Liter\n" % [int(fluids.get("water", 0.0)), int(fluid_cap(""))]
	if int(a["lager"]) > 0:
		s += "Vorrat: %d / %d, reicht noch %d Minuten\n" % [menge(), int(a["lager"]), roundi((rest + menge() * float(a["dauer"])) / 60.0)]
	if float(Data.buildings[type]["power"]) > 0.0:
		s += "Strom: %d %%\n" % int(power_sat * 100)
	var h = world.heimat
	if h != null:
		s += "%s: %d %%" % [NAME[wert()], int(floorf(h.werte[wert()] * 100.0))]
		var r: float = h.am_tag(wert())
		if h.werte[wert()] >= 1.0:
			s += " – geschafft!"
		elif r > 0.0:
			s += " (alle zusammen +%s %% am Tag)" % ("%.1f" % (r * 100.0)).replace(".", ",")
	return s


func save_state() -> Dictionary:
	return save_fluids({"w": waren, "rest": snappedf(rest, 0.01), "zeit": snappedf(zeit, 0.01)})


func load_state(d: Dictionary) -> void:
	waren = {}
	var w: Dictionary = d.get("w", {})
	for k in w:
		if str(k) in ART[type]["waren"]:
			waren[str(k)] = int(w[k])
	rest = float(d.get("rest", 0.0))
	zeit = float(d.get("zeit", 0.0))
	load_fluids(d)

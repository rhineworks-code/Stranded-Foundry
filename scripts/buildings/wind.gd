extends "res://scripts/buildings/building.gd"
## Windkraftrad: läuft Tag und Nacht, aber nur so stark, wie der Wind weht. Auf Anhöhen und auf freiem Feld
## bringt es mehr, Bäume und andere Windräder in der Nähe nehmen ihm den Wind weg.

const WAKE := 9.0            # Kacheln: so nah stören sich Windräder gegenseitig
const TREES := 5             # Kacheln: Bäume in diesem Umkreis bremsen den Wind

var supply_kw := 200.0
var place := {}              # Güte des Standorts, siehe site()
var _t := 0.0


func _init_building() -> void:
	supply_kw = Data.buildings[type]["supply"]


func is_generator() -> bool:
	return true


## Standort bewerten: {"k": Faktor, "h": Höhe in Kacheln, "trees", "near"}
static func site(w, p: Vector2i, sz: Vector2i, me = null) -> Dictionary:
	var c := Vector2(p) + Vector2(sz) * 0.5
	var h: float = w.height_at(c) if w.gen >= 3 else 0.0
	var trees := 0
	var ci := Vector2i(c.floor())
	for y in range(-TREES, TREES + 1):
		for x in range(-TREES, TREES + 1):
			var v: int = w.deco_at(ci + Vector2i(x, y))
			if v != w.NO_DECO and Data.deco_is_tree(v):
				trees += 1
	var near := 0
	var seen := {}
	var r := int(ceil(WAKE)) + 1
	for y in range(-r, r + 1):
		for x in range(-r, r + 1):
			var b = w.building_at(ci + Vector2i(x, y))
			if b != null and b != me and b.type == "wind_turbine" and not seen.has(b) and c.distance_to(b.center_px() / T) <= WAKE:
				seen[b] = true
				near += 1
	var k := (0.78 if w.gen >= 3 else 0.88) + 0.055 * maxf(h, 0.0)
	k = minf(k, 1.25) * maxf(0.55, 1.0 - 0.04 * trees) * maxf(0.35, 1.0 - 0.15 * near)
	return {"k": k, "h": h, "trees": trees, "near": near}


static func site_text(s: Dictionary) -> String:
	var t := "Standort %d %%" % roundi(s["k"] * 100.0)
	var l := []
	if s["h"] > 0.5:
		l.append("%d m hoch" % roundi(s["h"] * 2.0))
	if s["trees"] > 0:
		l.append("%d %s bremsen" % [s["trees"], "Bäume"] if s["trees"] > 1 else "1 Baum bremst")
	if s["near"] > 0:
		l.append("%d Windräder zu nah" % s["near"] if s["near"] > 1 else "1 Windrad zu nah")
	return t + (" (" + ", ".join(l) + ")" if not l.is_empty() else "")


## Anteil der Nennleistung gerade jetzt (bei Sturm bis 130 %)
func wind_k() -> float:
	return minf(1.3, world.wind() * float(place.get("k", 0.8)))


func tick(dt: float) -> void:
	_t -= dt
	if _t <= 0.0:
		_t = 3.0
		place = site(world, pos, size, self)


func available_supply() -> float:
	return supply_kw * wind_k()


func consume_supply(kj: float) -> void:
	working = kj > 0.0


func info() -> String:
	if place.is_empty():
		place = site(world, pos, size, self)
	var s := "Leistung: %d von %d kW\nWind: %d %%\n%s\n" % [int(available_supply()), int(supply_kw), roundi(world.wind() * 100.0), site_text(place)]
	if network < 0:
		return s + "Kein Stromanschluss – mit [C] ein Kabel ziehen"
	return s + world.power.network_text(network)

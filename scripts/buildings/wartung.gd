extends "res://scripts/buildings/building.gd"
## Wartungsstation: Pflegedrohnen fliegen im weiten Umkreis die am stärksten abgenutzten Maschinen an, reinigen und
## überholen sie. Braucht nur Strom. Läuft bei jedem Mitspieler gleich, denn alle rechnen mit demselben Zustand.

const RADIUS := 48.0           # Kacheln
const DROHNEN := 2
const TEMPO := 8.0             # Kacheln je Sekunde
const PFLEGE := 0.07           # so viel Abnutzung nimmt eine Drohne je Sekunde weg
const AB := 0.25               # erst ab dieser Abnutzung lohnt der Weg

var drohnen: Array = []        # [{"z": Gebäude oder null, "p": Ort in Kacheln, "da": arbeitet gerade am Ziel}]
var gepflegt := 0
var _cd := 0.0
var offen := 0                 # Maschinen im Umkreis, die Pflege brauchen


func _init_building() -> void:
	for i in DROHNEN:
		drohnen.append({"z": null, "p": heim(i), "da": false})


func heim(i: int) -> Vector2:
	return center_px() / T + Vector2(-0.55, -0.62 if i == 0 else 0.62).rotated(dir * PI * 0.5)


func unterwegs(i: int) -> bool:
	return drohnen[i]["z"] != null or (drohnen[i]["p"] as Vector2).distance_to(heim(i)) > 0.05


func in_reichweite(p: Vector2) -> bool:
	return p.distance_to(center_px() / T) <= RADIUS


func wants_power() -> bool:
	return offen > 0 or unterwegs(0) or unterwegs(1)


func tick(dt: float) -> void:
	working = false
	_cd -= dt
	if _cd <= 0.0:
		_cd = 1.0
		_suchen()
	var k := clampf(power_sat, 0.0, 1.0)
	for i in DROHNEN:
		var d: Dictionary = drohnen[i]
		var z = d["z"]
		if z != null and (not is_instance_valid(z) or world.building_at(z.pos) != z):
			z = null
			d["z"] = null
		var ort: Vector2 = heim(i) if z == null or k < 0.05 else z.center_px() / T
		d["da"] = false
		if (d["p"] as Vector2).distance_to(ort) > 0.02:
			# ohne Strom kehren die Drohnen mit ihrem Akku noch nach Hause zurück
			d["p"] = (d["p"] as Vector2).move_toward(ort, TEMPO * dt * maxf(k, 0.35))
			working = working or k > 0.05
		elif z != null and k >= 0.05:
			d["da"] = true
			working = true
			z.wear = maxf(0.0, z.wear - PFLEGE * k * dt)
			if z.wear <= 0.01:
				gepflegt += 1
				d["z"] = null
				_cd = minf(_cd, 0.1)


## Die am stärksten abgenutzten Maschinen zuerst; was mit Leistung bezahlt, geht vor Kisten und Masten
func _suchen() -> void:
	offen = 0
	var weg := {}
	for s in world.wartungen:
		for d in s.drohnen:
			if d["z"] != null:
				weg[d["z"]] = true
	var l := []
	for b in world.buildings:
		if b.wear >= AB and not Data.is_flat_belt(b.type) and not b.type in Data.UNANTASTBAR and in_reichweite(b.center_px() / T):
			offen += 1
			if not weg.has(b):
				l.append([b.wear + (1.0 if b.nutzt else 0.0), b])
	if power_sat < 0.05 or l.is_empty():
		return
	for d in drohnen:
		if d["z"] == null and not l.is_empty():
			var best := 0
			for i in l.size():
				# bei ähnlichem Zustand die nähere
				var a: float = l[i][0] - (d["p"] as Vector2).distance_to(l[i][1].center_px() / T) * 0.004
				var c: float = l[best][0] - (d["p"] as Vector2).distance_to(l[best][1].center_px() / T) * 0.004
				if a > c:
					best = i
			d["z"] = l[best][1]
			l.remove_at(best)


func info() -> String:
	var s := "Pflegt alle Maschinen im Umkreis von %d Feldern.\n" % int(RADIUS)
	if network < 0 or power_sat < 0.05:
		if offen > 0:
			s += "Ohne Strom bleiben die Drohnen hier.\n"
	if offen == 0:
		s += "Alles in gutem Zustand."
	else:
		s += "%d %s Pflege" % [offen, "Gebäude braucht" if offen == 1 else "Gebäude brauchen"]
	return s + "\n%d mal gewartet" % gepflegt


func save_state() -> Dictionary:
	return {"g": gepflegt}


func load_state(d: Dictionary) -> void:
	gepflegt = int(d.get("g", 0))

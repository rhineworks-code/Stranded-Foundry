extends "res://scripts/buildings/building.gd"
## Magnetbahn: Stützen und Bahnhöfe, zwischen denen ein doppelter Fahrbalken über alles andere hinwegführt.
## Eine Stütze trägt bis zu vier Strecken (Weiche), ein Bahnhof hat vorne und hinten je einen Anschluss.

const SPAN := 20.0

var links: Array = []        # Kacheln der verbundenen Nachbarn


func station() -> bool:
	return type == "rail_station"


func slots() -> int:
	return 2 if station() else 4


func center() -> Vector2:
	return Vector2(pos) + Vector2(size) * 0.5


## bestehende Nachbarn (beide Seiten müssen voneinander wissen)
func mates() -> Array:
	var out := []
	for l in links:
		var b = world.building_at(l)
		if b != null and b.pos == l and Data.is_rail(b.type) and pos in b.links:
			out.append(b)
	return out


func is_free() -> bool:
	return mates().size() < slots()


## Bahnhof: Seite, auf der ein Teil liegt (1 vorne, -1 hinten, 0 passt nicht)
func seite(o) -> int:
	var f: float = (o.center() - center()).normalized().dot(Vector2(dir_vec()))
	return 1 if f >= 0.6 else (-1 if f <= -0.6 else 0)


func _anschluss_frei(o) -> bool:
	if not station():
		return is_free()
	var s := seite(o)
	return s != 0 and mates().all(func(m): return seite(m) != s)


## Warum lässt sich dieses Teil nicht mit o verbinden? "" = geht
func link_error(o) -> String:
	if o == null or o == self or not Data.is_rail(o.type):
		return "Hier steht keine Magnetbahn"
	if o in mates():
		return "Schon verbunden"
	var d: float = center().distance_to(o.center())
	if d > SPAN + 0.01:
		return "Zu weit weg – höchstens %d Felder" % int(SPAN)
	if d < 4.0:
		return "Zu nah beieinander"
	if (station() and seite(o) == 0) or (o.station() and o.seite(self) == 0):
		return "Ein Bahnhof hat seine Gleise nur vorne und hinten"
	if not _anschluss_frei(o) or not o._anschluss_frei(self):
		return "Kein Anschluss mehr frei"
	for q in [[self, o], [o, self]]:
		for m in q[0].mates():
			if (m.center() - q[0].center()).normalized().dot((q[1].center() - q[0].center()).normalized()) > 0.80:
				return "Der Winkel zum nächsten Gleis ist zu eng"
	return ""


func connect_to(o) -> String:
	var e := link_error(o)
	if e != "":
		return e
	_clean()
	o._clean()
	links.append(o.pos)
	o.links.append(pos)
	world.rail_rev += 1
	return ""


func _clean() -> void:
	links = mates().map(func(b): return b.pos)


func unlink() -> void:
	for m in mates():
		m.links.erase(pos)
	links = []
	world.rail_rev += 1


## Nach dem Aufstellen: Anschluss an das zuletzt gebaute offene Ende, sonst an eine Lücke in gerader Linie,
## sonst an die nächste Stütze (Weiche). Liegt gegenüber noch ein offenes Ende oder eine Lücke, wird auch diese geschlossen
func auto_link() -> void:
	for b in vorschlag():
		connect_to(b)


func vorschlag() -> Array:
	var out := []
	for runde in 2:
		var best = null
		var wert := INF
		for i in world.rails.size():
			var b = world.rails[i]
			if b == self or b in out or link_error(b) != "":
				continue
			var zu: Vector2 = (b.center() - center()).normalized()
			if not out.is_empty() and (out[0].center() - center()).normalized().dot(zu) > -0.3:
				continue
			if station() and not out.is_empty() and seite(b) == seite(out[0]):
				continue
			var d: float = b.center().distance_to(center())
			var n: int = b.mates().size()
			var k := 0.0
			if n == 0 or (n == 1 and not b.station()):
				k = -float(i) * 100.0                     # offenes Ende, das jüngste zuerst
			elif b.mates().any(func(m): return (m.center() - b.center()).normalized().dot(-zu) < -0.8):
				k = 1000.0 + d                            # hier fehlt ein Stück in der Linie
			elif out.is_empty() and not b.station():
				k = 5000.0 + d                            # Abzweig
			else:
				continue
			if k < wert:
				wert = k
				best = b
		if best == null:
			break
		out.append(best)
	return out


func info() -> String:
	var n := mates().size()
	return "Verbunden mit %d von %d Nachbarn%s\nHöchstens %d Felder Abstand. Ab drei Strecken wird die Stütze zur Weiche." % [n, slots(), " – Weiche" if n > 2 else "", int(SPAN)]


func save_state() -> Dictionary:
	return {"links": links.map(func(q): return [q.x, q.y])}


func load_state(d: Dictionary) -> void:
	var l := []
	for q in d.get("links", []):
		l.append(Vector2i(int(q[0]), int(q[1])))
	if l != links:
		links = l
		world.rail_rev += 1

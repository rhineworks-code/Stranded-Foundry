extends "res://scripts/buildings/building.gd"
## Hypertube: Röhre, die den Spieler befördert. Zwei Bauteile: die Station (Ein- und Ausstieg, braucht Strom)
## und die Stütze, die die Röhre trägt. Nachbarn der Strecke liegen höchstens SPAN Kacheln auseinander;
## neue Teile verbinden sich von selbst mit dem zuletzt gebauten freien Teil in Reichweite.

const SPAN := 16.0
const NONE := Vector2i(-99999, -99999)

var links: Array = []        # Kacheln der verbundenen Nachbarn
var ride := 0.0              # so lange läuft der Antrieb noch (jemand ist unterwegs)


func station() -> bool:
	return type == "hypertube"


func slots() -> int:
	return 1 if station() else 2


## bestehende Nachbarn (beide Seiten müssen voneinander wissen)
func mates() -> Array:
	var out := []
	for l in links:
		var b = world.building_at(l)
		if b != null and b.pos == l and b.type.begins_with("hypertube") and pos in b.links:
			out.append(b)
	return out


func is_free() -> bool:
	return mates().size() < slots()


func center() -> Vector2:
	return center_px() / T


## alle Teile der Strecke, der Reihe nach ab diesem Ende
func route() -> Array:
	var out := [self]
	var prev = null
	var cur = self
	while out.size() < 2000:
		var nx = null
		for m in cur.mates():
			if m != prev:
				nx = m
				break
		if nx == null or nx in out:
			break
		out.append(nx)
		prev = cur
		cur = nx
	return out


## Warum lässt sich dieses Teil nicht mit o verbinden? "" = geht
func link_error(o) -> String:
	if o == null or o == self or not o.type.begins_with("hypertube"):
		return "Hier steht keine Hypertube"
	if o in mates():
		return "Schon verbunden"
	if center().distance_to(o.center()) > SPAN + 0.01:
		return "Zu weit weg – höchstens %d Felder" % int(SPAN)
	if not is_free() or not o.is_free():
		return "Kein Anschluss mehr frei"
	if o in _net():
		return "Das ergäbe einen Kreis"
	var a := center()
	var b: Vector2 = o.center()
	for i in 41:
		if world.is_rock(Vector2i(a.lerp(b, i / 40.0).floor())):
			return "Ein Berg ist im Weg"
	return ""


## alle Teile, die mit diesem zusammenhängen
func _net() -> Array:
	var out := [self]
	var i := 0
	while i < out.size() and i < 4000:
		for m in out[i].mates():
			if not m in out:
				out.append(m)
		i += 1
	return out


func connect_to(o) -> String:
	var e := link_error(o)
	if e != "":
		return e
	_clean()
	o._clean()
	links.append(o.pos)
	o.links.append(pos)
	_face()
	o._face()
	world.tube_rev += 1
	return ""


func _clean() -> void:
	links = mates().map(func(b): return b.pos)


func unlink() -> void:
	for m in mates():
		m.links.erase(pos)
	links = []
	world.tube_rev += 1


## Die Station dreht sich so, dass die Röhre hinten hinausführt und der Einstieg frei liegt
func _face() -> void:
	if not station():
		return
	var l := mates()
	if l.is_empty():
		return
	var d: Vector2 = center() - l[0].center()
	if absf(d.x) >= absf(d.y):
		dir = 0 if d.x >= 0.0 else 2
	else:
		dir = 1 if d.y >= 0.0 else 3


## Nach dem Aufstellen: Anschluss an das zuletzt gebaute freie Teil in Reichweite. Eine Stütze schließt
## dazu eine Lücke, wenn auf der gegenüberliegenden Seite noch ein loses Ende wartet
func auto_link() -> void:
	for i in range(world.tubes.size() - 1, -1, -1):
		var b = world.tubes[i]
		if b == self or link_error(b) != "":
			continue
		var l := mates()
		if not l.is_empty() and (l[0].center() - center()).normalized().dot((b.center() - center()).normalized()) > -0.17:
			continue
		connect_to(b)
		if not is_free():
			return


## Gegenstation, wenn die Strecke vollständig ist
func other_end():
	if not station():
		return null
	var e = route()[-1]
	return e if e != self and e.station() else null


func powered() -> bool:
	return network >= 0 and network < world.power.networks.size() and float(world.power.networks[network].get("supply", 0.0)) > 1.0


func wants_power() -> bool:
	return ride > 0.0


func tick(dt: float) -> void:
	if ride > 0.0:
		ride = maxf(0.0, ride - dt)
		anim += dt
	working = ride > 0.0


func info() -> String:
	if not station():
		var n := mates().size()
		return "Trägt die Röhre. Verbunden mit %d von 2 Nachbarn\n(höchstens %d Felder Abstand)" % [n, int(SPAN)]
	var o = other_end()
	if o == null:
		if mates().is_empty():
			return "Noch keine Röhre. Baue im Umkreis von %d Feldern eine Stütze\noder die zweite Station." % int(SPAN)
		return "Die Strecke endet nach %d Teilen offen.\nAm anderen Ende fehlt eine Station." % (route().size() - 1)
	return "Verbunden: %d Felder bis zur anderen Station.\nVorne in die Röhre laufen, um einzusteigen." % int(length())


func length() -> float:
	var r := route()
	var s := 0.0
	for i in range(1, r.size()):
		s += r[i].center().distance_to(r[i - 1].center())
	return s


func save_state() -> Dictionary:
	var l := []
	for q in links:
		l.append([q.x, q.y])
	return {"links": l, "ride": ride}


func load_state(d: Dictionary) -> void:
	var l := []
	for q in d.get("links", []):
		l.append(Vector2i(int(q[0]), int(q[1])))
	ride = float(d.get("ride", 0.0))
	if l != links:
		links = l
		world.tube_rev += 1

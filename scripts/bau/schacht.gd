extends RefCounted
## Gemeinsames von Förderlift und Steigrohr: Beide stehen auf einem Stockwerk und reichen durch die Decke bis auf ein
## höheres. Sie belegen ihre Kachel auf beiden Stockwerken und auf allen dazwischen.

const FREI := 0.9            # so hoch muss die nächste Decke mindestens liegen
const HOCH_MAX := 8          # so viele Stockwerke auf einmal


## Höhen der Decken über Kachel p, von unten nach oben
static func decken(world, p: Vector2i) -> Array:
	var y: float = world.stand_y(p, Vector2i.ONE)
	var da := []
	for q in world.bau.tiles.get(world.unten(p), []):
		var d: Dictionary = world.bau.def(q)
		if d["art"] != "platte" or d.get("aufsatz", false) or q.get("b", false):
			continue
		var h: float = world.bau.top_at(q, 0, 0)
		if h > y + FREI and not da.any(func(k): return absf(k - h) < 0.04):
			da.append(h)
	da.sort()
	return da


## Kacheln auf den Decken darüber: bis zum n-ten Stockwerk ([] = keine Decke)
static func kacheln(world, p: Vector2i, n: int) -> Array:
	var l := decken(world, p)
	return l.slice(0, clampi(n, 1, HOCH_MAX)).map(func(h): return world.oben(p, world.et_von(h)))


## Bauplatz: Steht der Zeiger auf dem obersten Stockwerk, beginnt der Schacht eines tiefer
static func fuss(world, p: Vector2i) -> Vector2i:
	if world.etage(p) == 0 or not decken(world, p).is_empty():
		return p
	var y: float = world.et_y(p)
	var best := -INF
	for q in world.bau.tiles.get(world.unten(p), []):
		var d: Dictionary = world.bau.def(q)
		if d["art"] == "platte" and not d.get("aufsatz", false) and not q.get("b", false):
			var h: float = world.bau.top_at(q, 0, 0)
			if h < y - FREI:
				best = maxf(best, h)
	return world.unten(p) if best == -INF else world.oben(p, world.et_von(best))


## Was oben gegen den Schacht spricht ("" = nichts)
static func fehler(world, type: String, p: Vector2i, d: int, n := 1) -> String:
	var l := kacheln(world, p, n)
	if l.is_empty():
		return "Darüber fehlt eine Decke – %s verbindet zwei Stockwerke" % ("der Förderlift" if type == "belt_lift" else "das Steigrohr")
	for t in l:
		var why: String = world._oben_error(type, t, d)
		if why != "":
			return "Ein Stockwerk höher: " + why
	return ""

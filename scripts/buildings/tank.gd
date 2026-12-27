extends "res://scripts/buildings/pipe.gd"
## Flüssigkeitstank: zählt wie ein sehr großes Rohrstück, Rohre und Maschinen schließen ringsum an.

const INHALT := 25000.0


func rohr_cap() -> float:
	return INHALT


func anschluesse() -> Array:
	var l := []
	for x in size.x:
		l.append([pos + Vector2i(x, 0), pos + Vector2i(x, -1)])
		l.append([pos + Vector2i(x, size.y - 1), pos + Vector2i(x, size.y)])
	for y in size.y:
		l.append([pos + Vector2i(0, y), pos + Vector2i(-1, y)])
		l.append([pos + Vector2i(size.x - 1, y), pos + Vector2i(size.x, y)])
	return l


func info() -> String:
	var n: Dictionary = world.fluids.net_of(self)
	if n.is_empty() or str(n["fluid"]) == "":
		return "Leer\nFasst %d Einheiten. Rohre schließen an allen Seiten an." % int(INHALT)
	return "%s: %d von %d  (%d %%)\n%s" % [Data.fluid_name(n["fluid"]), int(fill() * INHALT), int(INHALT), int(fill() * 100.0), world.fluids.pipe_text(self)]

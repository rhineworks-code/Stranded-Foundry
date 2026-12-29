extends RefCounted
## Wo sich Leute in Park, Café und Markt aufhalten. Maße im Modell (pack11.gd): Vorderseite +X, Ursprung in der Mitte, Kacheln.

const PARK := [[1, 1], [-1, 1], [-1, -1], [1, -1]]
const TISCHE := [Vector2(1.25, -1.35), Vector2(1.05, 0.0), Vector2(1.25, 1.35)]


## [[Platz, Blickpunkt, sitzt?], …]
static func plaetze(type: String) -> Array:
	var l := []
	match type:
		"park":
			for e in PARK:
				# Bänke auf den Diagonalen, zwei Plätze je Bank, Blick zum Brunnen
				var d := Vector2(e[0], e[1]).normalized()
				for s in [-0.24, 0.24]:
					var p: Vector2 = d * 1.72 + d.orthogonal() * s
					l.append([p, p - d * 3.0, true])
			l.append([Vector2(1.15, 0.10), Vector2.ZERO, false])
			l.append([Vector2(-0.15, -1.15), Vector2.ZERO, false])
		"cafe":
			for t: Vector2 in TISCHE:
				for s in [-1.0, 1.0]:
					l.append([t + Vector2(0, 0.40 * s), t, true])
				l.append([t + Vector2(0.42, 0), t, true])
			l.append([Vector2(0.62, 0.72), Vector2(-1.0, 0.72), false])
			l.append([Vector2(0.62, -0.72), Vector2(-1.0, -0.72), false])
		"market":
			for z in [-1.0, 1.0]:
				for x in [-1.55, -0.95, 0.95, 1.55]:
					l.append([Vector2(x, 1.12 * z), Vector2(x, 2.2 * z), false])
			l.append([Vector2(0.35, 0.1), Vector2(-0.4, 0.0), false])
			l.append([Vector2(-0.35, 0.0), Vector2(0.4, 0.1), false])
		"monument":
			for w in [0.3, 1.5, -0.9, 2.7, -2.1]:
				l.append([Vector2.from_angle(w) * 1.95, Vector2.ZERO, false])
		"ferris_wheel":
			for z in [-3.0, -2.0, -0.9, 0.9, 2.0, 3.0]:
				l.append([Vector2(2.0 - 0.12 * absf(z), z), Vector2(-1.0, z * 0.4), false])
			for x in [2.5, 3.1, 3.7]:
				l.append([Vector2(x, 0.35), Vector2(-1.0, 0.0), false])
	return l


## Kann man über diese Kachel des Gebäudes laufen?
static func begehbar(b, t: Vector2i) -> bool:
	var v: Vector2 = Vector2(t) + Vector2(0.5, 0.5) - b.center_px() / 32.0
	var d := Vector2(Data.DIRS[b.dir])
	var x: float = v.dot(d)
	var y: float = absf(v.dot(d.orthogonal()))
	match b.type:
		"park":
			return maxf(absf(x), y) > 0.6 and minf(absf(x), y) < 1.6
		"cafe":
			return x > 0.0
		"monument":
			return maxf(absf(x), y) > 1.0
		"ferris_wheel":
			return x > 1.0
		"market":
			return y < 1.6 or absf(x) < 0.6
	return false

extends RefCounted
## Verlauf der Hypertube im Raum: weiche Kurve durch alle Teile einer Strecke.

const H := 4.1               # Höhe der Röhrenmitte über dem Boden an den Stützen
const R := 0.52              # Halbmesser der Röhre


static func radius() -> float:
	return R if Data.big else 0.36


static func ground(world, b) -> float:
	if world.gen < 3:
		return 0.0
	var y := -INF
	for j in b.size.y + 1:
		for i in b.size.x + 1:
			y = maxf(y, world.height_at(Vector2(b.pos) + Vector2(clampf(i, 0.02, b.size.x - 0.02), clampf(j, 0.02, b.size.y - 0.02))))
	return y


## Mitte der Einstiegsöffnung einer Station über ihrem Boden
static func port(b) -> float:
	return 0.62 * b.size.x * 0.5


static func mouth(world, b) -> Vector3:
	var c: Vector2 = b.center() + Vector2(b.dir_vec()) * b.size.x * 0.46
	return Vector3(c.x, ground(world, b) + port(b), c.y)


## [Punkt, Richtung] je Stützstelle; Stationen liefern Öffnung und Rückseite
static func curve(world, nodes: Array) -> Curve3D:
	var pts := []            # [Punkt, Richtung]
	var n := nodes.size()
	for i in n:
		var b = nodes[i]
		var c: Vector2 = b.center()
		var g := ground(world, b)
		if b.station():
			var d := Vector3(b.dir_vec().x, 0, b.dir_vec().y)
			var m := Vector3(c.x, g + port(b), c.y)
			var a := [m + d * b.size.x * 0.46, -d]
			var z := [m - d * b.size.x * 0.40, -d]
			if i == 0:
				pts.append(a)
				pts.append(z)
			else:
				pts.append([z[0], d])
				pts.append([a[0], d])
		else:
			var p := Vector3(c.x, g + H, c.y)
			var q0: Vector2 = nodes[maxi(0, i - 1)].center()
			var q1: Vector2 = nodes[mini(n - 1, i + 1)].center()
			var t := Vector3(q1.x - q0.x, 0, q1.y - q0.y)
			if t.length() < 0.01:
				t = Vector3.RIGHT
			# am Hang steigt die Röhre gleichmäßig mit
			if i > 0 and i < n - 1 and not nodes[i - 1].station() and not nodes[i + 1].station():
				t.y = ground(world, nodes[i + 1]) - ground(world, nodes[i - 1])
			pts.append([p, t.normalized()])
	var cv := Curve3D.new()
	cv.bake_interval = 0.2
	for i in pts.size():
		var a := 0.0
		var z := 0.0
		if i > 0:
			a = (pts[i][0] as Vector3).distance_to(pts[i - 1][0]) * 0.36
		if i < pts.size() - 1:
			z = (pts[i][0] as Vector3).distance_to(pts[i + 1][0]) * 0.36
		cv.add_point(pts[i][0], -(pts[i][1] as Vector3) * a, (pts[i][1] as Vector3) * z)
	return cv

extends RefCounted
## Wegsuche für LKW: Die Karte zwischen zwei Stationen wird über mehrere Bilder verteilt gelesen, dann sucht
## AStarGrid2D den Weg. Nur auf dem Server bzw. im Einzelspiel.

const RAND := [14, 48, 110]          # so weit darf der Weg seitlich ausholen (nacheinander versucht)
const FLAECHE := 420000

var world = null
var stand := 1                       # zählt hoch, wenn alte Wege nicht mehr gelten
var _fertig := {}                    # [von, nach] -> [x, y, x, y, …] ([] = kein Weg)
var _auftrag: Array = []
var _rev := -1


func leeren() -> void:
	_fertig = {}
	_auftrag = []
	stand += 1


func vergiss() -> void:
	leeren()


## Kosten einer Kachel für LKW: 0 = geht nicht
func kosten(t: Vector2i) -> float:
	if not world.is_charted(t) or world.is_rock(t) or (world.is_water(t) and not world.is_frozen(t)):
		return 0.0
	var b = world.building_at(t)
	if b != null:
		return 6.0 if Data.is_flat_belt(b.type) or b.type == "pipe" else 0.0
	if world.bau_blocks(t, true) != "":
		return 0.0
	if Data.deco_fest(world.deco_at(t)):
		return 5.0
	return 1.0


func passierbar(t: Vector2i) -> bool:
	return kosten(t) > 0.0


## Weg zwischen den Haltepunkten zweier Stationen; null = wird noch gesucht
func weg(a: Vector2i, z: Vector2i) -> Variant:
	var k := [a, z]
	if _fertig.has(k):
		# gibt es keinen Weg, wird nach einer Weile neu gesucht
		var e: Array = _fertig[k]
		if e[0].is_empty() and Time.get_ticks_msec() - e[1] > 15000:
			_fertig.erase(k)
		else:
			return e[0]
	var sa = world.fern.station(a)
	var sz = world.fern.station(z)
	if sa == null or sz == null:
		return []
	_bestellen(k, world.fern._andock(sa), world.fern._andock(sz), Vector2(sa.dir_vec()), Vector2(sz.dir_vec()))
	return null


## Weg von einer beliebigen Kachel aus (unterwegs versperrt)
func weg_ab(t: Vector2i, z: Vector2i, id: int) -> Variant:
	var k := [t, z, id]
	if _fertig.has(k):
		var e: Array = _fertig[k]
		_fertig.erase(k)
		return e[0]
	var sz = world.fern.station(z)
	if sz == null:
		return []
	for j in _auftrag:
		if j["k"].size() == 3 and j["k"][2] == id:
			return null
	_bestellen(k, Vector2(t) + Vector2(0.5, 0.5), world.fern._andock(sz), Vector2.ZERO, Vector2(sz.dir_vec()))
	return null


func _bestellen(k: Array, a: Vector2, z: Vector2, da: Vector2, dz: Vector2) -> void:
	for j in _auftrag:
		if j["k"] == k:
			return
	_auftrag.append({"k": k, "a": a, "z": z, "da": da, "dz": dz, "n": 0, "g": null})


func arbeiten(sek: float) -> void:
	if _auftrag.is_empty():
		return
	var bis := Time.get_ticks_usec() + int(sek * 1e6)
	var j: Dictionary = _auftrag[0]
	if j["g"] == null:
		var ta := Vector2i((j["a"] as Vector2).floor())
		var tz := Vector2i((j["z"] as Vector2).floor())
		var r := Rect2i(ta, Vector2i.ONE).merge(Rect2i(tz, Vector2i.ONE)).grow(RAND[j["n"]])
		if r.get_area() > FLAECHE:
			_fertigstellen(j, [])
			return
		var g := AStarGrid2D.new()
		g.region = r
		g.cell_size = Vector2.ONE
		g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		g.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
		g.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
		g.update()
		j["g"] = g
		j["r"] = r
		j["y"] = r.position.y
		var leer := PackedFloat32Array()
		leer.resize(r.size.x)
		j["h"] = leer
		var karte := PackedByteArray()
		karte.resize(r.size.x * r.size.y)
		j["zu"] = karte
		return
	var g: AStarGrid2D = j["g"]
	var r: Rect2i = j["r"]
	var zu: PackedByteArray = j["zu"]
	var hoch: PackedFloat32Array = j["h"]
	while j["y"] < r.end.y and Time.get_ticks_usec() < bis:
		var y: int = j["y"]
		var vor := NAN
		for x in range(r.position.x, r.end.x):
			var t := Vector2i(x, y)
			var k := kosten(t)
			var i := x - r.position.x
			var h: float = world.height_at(Vector2(t) + Vector2(0.5, 0.5)) if k > 0.0 else NAN
			# steile Stufen sind unpassierbar
			if k > 0.0 and ((not is_nan(vor) and absf(h - vor) > 0.75) or (y > r.position.y and not is_nan(hoch[i]) and absf(h - hoch[i]) > 0.75)):
				k = 0.0
			vor = h
			hoch[i] = h
			if k <= 0.0:
				g.set_point_solid(t)
				zu[(y - r.position.y) * r.size.x + i] = 1
			elif k > 1.0:
				g.set_point_weight_scale(t, k)
		j["y"] = y + 1
	j["zu"] = zu
	j["h"] = hoch
	if j["y"] < r.end.y:
		return
	# Abstand zu Hindernissen halten
	var sx := r.size.x
	for i in zu.size():
		if zu[i] == 1:
			var tx := i % sx
			var ty := i / sx
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = Vector2i(tx, ty) + d
				if q.x >= 0 and q.y >= 0 and q.x < sx and q.y < r.size.y and zu[q.y * sx + q.x] == 0:
					g.set_point_weight_scale(r.position + q, 4.0)
	var ta := Vector2i((j["a"] as Vector2).floor())
	var tz := Vector2i((j["z"] as Vector2).floor())
	var id: Array = [] if g.is_point_solid(ta) or g.is_point_solid(tz) else Array(g.get_id_path(ta, tz))
	if id.is_empty():
		if j["n"] + 1 < RAND.size():
			j["n"] += 1
			j["g"] = null
			return
		_fertigstellen(j, [])
		return
	_fertigstellen(j, _glaetten(j, id, zu, r))


func _fertigstellen(j: Dictionary, w: Array) -> void:
	_auftrag.erase(j)
	_fertig[j["k"]] = [w, Time.get_ticks_msec()]
	if j["k"].size() == 2 and not w.is_empty():
		var u := []
		for i in range(w.size() - 2, -1, -2):
			u.append(w[i])
			u.append(w[i + 1])
		_fertig[[j["k"][1], j["k"][0]]] = [u, Time.get_ticks_msec()]


## Zickzack der Kacheln zu geraden Strecken mit runden Ecken machen
func _glaetten(j: Dictionary, id: Array, zu: PackedByteArray, r: Rect2i) -> Array:
	var g: AStarGrid2D = j["g"]
	var frei := func(a: Vector2, b: Vector2) -> bool:
		var n := int(ceil(a.distance_to(b) * 2.5))
		var quer := (b - a).normalized().orthogonal() * 0.55
		for i in n + 1:
			for s in [-1.0, 0.0, 1.0]:
				var t := Vector2i((a.lerp(b, float(i) / maxf(1.0, n)) + quer * s).floor()) - r.position
				if t.x < 0 or t.y < 0 or t.x >= r.size.x or t.y >= r.size.y or zu[t.y * r.size.x + t.x] == 1 or g.get_point_weight_scale(t + r.position) > 4.5:
					return false
		return true
	var p := [j["a"]]
	if j["da"] != Vector2.ZERO:
		p.append(j["a"] + j["da"] * 0.8)
	var i := 0
	while i < id.size() - 1:
		var k := mini(i + 24, id.size() - 1)
		while k > i + 1 and not frei.call(Vector2(id[i]) + Vector2(0.5, 0.5), Vector2(id[k]) + Vector2(0.5, 0.5)):
			k -= 1
		i = k
		p.append(Vector2(id[i]) + Vector2(0.5, 0.5))
	p[-1] = j["z"] + j["dz"] * 0.8
	p.append(j["z"])
	for n in 2:
		var q := [p[0]]
		for e in range(1, p.size() - 1):
			var a: Vector2 = p[e - 1]
			var m: Vector2 = p[e]
			var b: Vector2 = p[e + 1]
			q.append(m + (a - m).limit_length(minf(1.6 / (n + 1), a.distance_to(m) * 0.35)))
			q.append(m + (b - m).limit_length(minf(1.6 / (n + 1), b.distance_to(m) * 0.35)))
		q.append(p[-1])
		p = q
	var out := []
	for i2 in p.size():
		var e: Vector2 = p[i2]
		if out.size() >= 2 and i2 < p.size() - 1:
			# doppelte Punkte und Punkte auf gerader Linie weglassen
			var vor := e - Vector2(out[-2], out[-1])
			if vor.length() < 0.05 or absf(vor.normalized().cross((p[i2 + 1] - e).normalized())) < 0.004:
				continue
		out.append(snappedf(e.x, 0.01))
		out.append(snappedf(e.y, 0.01))
	return out

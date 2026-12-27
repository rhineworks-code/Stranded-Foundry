extends RefCounted
## Verlauf der Magnetbahn im Raum: doppelter Fahrbalken (rechts gefahren), Weichen und Wendeschleifen an Endbahnhöfen.
## Alle Stücke sind Punktlisten mit Länge; sie gelten, bis sich am Gleis etwas ändert (world.rail_rev).

const SPUR := 1.05               # Abstand der Fahrspur von der Mitte
const WEICHE := 3.0              # so weit vor der Mitte einer Weiche endet die freie Strecke
const SCHLEIFE_R := 2.1
const V_FREI := 14.0
const V_BOGEN := 5.5
const HPath := preload("res://scripts/hypertube_path.gd")

var world = null
var _rev := -1
var _st := {}                    # Schlüssel -> {"p", "l", "len", "vm"}
var _kn := {}                    # Kachel -> Vector3 der Balkenmitte


static func hoehe() -> float:
	return 4.6 if Data.big else 3.2


func _frisch() -> void:
	if _rev != world.rail_rev:
		_rev = world.rail_rev
		_st = {}
		_kn = {}


func b(p: Vector2i):
	var x = world.building_at(p)
	return x if x != null and x.pos == p and Data.is_rail(x.type) else null


func knoten(n) -> Vector3:
	_frisch()
	if not _kn.has(n.pos):
		var c: Vector2 = n.center()
		_kn[n.pos] = Vector3(c.x, HPath.ground(world, n) + hoehe(), c.y)
	return _kn[n.pos]


## halbe Länge des Bahnhofs in Gleisrichtung
static func halb(n) -> float:
	return (n.size.x if n.dir % 2 == 0 else n.size.y) * 0.5


static func ist_weiche(n) -> bool:
	return not n.station() and n.mates().size() > 2


## Richtung, in der das Gleis von n zu o hinausführt
func tangente(n, o) -> Vector3:
	var zu: Vector2 = (o.center() - n.center()).normalized()
	if n.station():
		var d: Vector2 = Vector2(n.dir_vec()) * n.seite(o)
		return Vector3(d.x, 0, d.y)
	# Gegenüber: das Gleis, das am ehesten geradeaus weiterführt
	var best = null
	var bf := -0.35 if n.mates().size() > 2 else 2.0       # mit nur zwei Gleisen geht es immer durch
	for m in n.mates():
		if m != o:
			var f: float = (m.center() - n.center()).normalized().dot(zu)
			if f < bf:
				bf = f
				best = m
	if best != null and n.mates().size() > 2:
		# nur wenn beide einander meinen
		var zb: Vector2 = (best.center() - n.center()).normalized()
		for m in n.mates():
			if m != o and m != best and (m.center() - n.center()).normalized().dot(zb) < bf - 0.001:
				best = null
				break
	var t: Vector2 = (o.center() - best.center()).normalized() if best != null else zu
	return Vector3(t.x, 0, t.y)


static func rechts(d: Vector3) -> Vector3:
	return Vector3(-d.z, 0, d.x)


func _abstand(n) -> float:
	return halb(n) if n.station() else (WEICHE if ist_weiche(n) else 0.0)


static func _bezier(a: Vector3, ta: Vector3, z: Vector3, tz: Vector3, k := 0.36) -> PackedVector3Array:
	var d := a.distance_to(z)
	var n := maxi(2, int(ceil(d / 0.5)))
	var out := PackedVector3Array()
	for i in n + 1:
		out.append(a.bezier_interpolate(a + ta * d * k, z - tz * d * k, z, float(i) / n))
	return out


func _ablegen(key, p: PackedVector3Array, vm: float) -> Dictionary:
	var l := PackedFloat32Array([0.0])
	for i in range(1, p.size()):
		l.append(l[i - 1] + p[i].distance_to(p[i - 1]))
	_st[key] = {"p": p, "l": l, "len": l[-1], "vm": vm}
	return _st[key]


## freie Strecke von a nach o (eine Fahrtrichtung)
func strecke(a, o) -> Dictionary:
	_frisch()
	var key := [a.pos, o.pos]
	if _st.has(key):
		return _st[key]
	var ta := tangente(a, o)
	var tz := -tangente(o, a)
	return _ablegen(key, _bezier(knoten(a) + ta * _abstand(a) + rechts(ta) * SPUR, ta, knoten(o) - tz * _abstand(o) + rechts(tz) * SPUR, tz), V_FREI)


## Stück im Knoten n auf dem Weg von a nach o (o = null: Halt im Bahnhof). Einfache Stützen haben kein eigenes Stück
func durch(a, n, o) -> Dictionary:
	_frisch()
	var key := [a.pos, n.pos, o.pos if o != null else Vector2i(-99999, -99999)]
	if _st.has(key):
		return _st[key]
	var ein := -tangente(n, a)
	var k := knoten(n)
	var ab := _abstand(n)
	var p := PackedVector3Array([k - ein * ab + rechts(ein) * SPUR])
	if n.station():
		p.append(k + rechts(ein) * SPUR)
		p.append(k + ein * ab + rechts(ein) * SPUR)
		if o == a:
			# Wendeschleife hinter dem Bahnhof
			var r := rechts(ein)
			var m := k + ein * (ab + 3.2)
			p.append_array(_bezier(p[-1], ein, m + r * SCHLEIFE_R, ein, 0.45).slice(1))
			for i in range(1, 13):
				var w := PI * i / 12.0
				p.append(m + r * cos(w) * SCHLEIFE_R + ein * sin(w) * SCHLEIFE_R)
			p.append_array(_bezier(p[-1], -ein, k + ein * ab - r * SPUR, -ein, 0.45).slice(1))
			p.append(k - r * SPUR)
			p.append(k - ein * ab - r * SPUR)
		return _ablegen(key, p, V_BOGEN)
	if ab <= 0.0 or o == null:
		return _ablegen(key, p, V_FREI)
	var aus := tangente(n, o)
	var gerade := ein.dot(aus) > 0.96
	return _ablegen(key, _bezier(p[0], ein, k + aus * ab + rechts(aus) * SPUR, aus, 0.40), V_FREI if gerade else V_BOGEN)


## Punkt und Fahrtrichtung auf einem Stück
static func bei(st: Dictionary, s: float) -> Array:
	var p: PackedVector3Array = st["p"]
	if p.size() < 2:
		return [p[0], Vector3.RIGHT]
	var l: PackedFloat32Array = st["l"]
	var i := clampi(l.bsearch(s) - 1, 0, p.size() - 2)
	var d := l[i + 1] - l[i]
	return [p[i].lerp(p[i + 1], clampf((s - l[i]) / d, 0.0, 1.0) if d > 0.0001 else 0.0), (p[i + 1] - p[i]).normalized()]


## Darf ein Zug hier auf demselben Weg zurück? (Endbahnhof mit Wendeschleife)
static func wendet(n) -> bool:
	return n.station() and n.mates().size() == 1


## Kürzester Weg: von Stütze/Bahnhof `an` (gekommen aus `von`) zum Bahnhof ziel. Liste der Kacheln nach `an`, [] = keiner
func weg(von: Vector2i, an: Vector2i, ziel: Vector2i) -> Array:
	var start := [von, an]
	var kost := {start: 0.0}
	var vor := {}
	var offen := [[0.0, start]]
	while not offen.is_empty():
		var bi := 0
		for i in range(1, offen.size()):
			if offen[i][0] < offen[bi][0]:
				bi = i
		var e: Array = offen[bi]
		offen[bi] = offen[-1]
		offen.pop_back()
		var z: Array = e[1]
		if e[0] > float(kost[z]) + 0.0001:
			continue
		var n = b(z[1])
		if n == null:
			continue
		if z[1] == ziel and z != start:
			var out := []
			while z != start:
				out.push_front(z[1])
				z = vor[z]
			return out
		for m in n.mates():
			if m.pos == z[0] and not wendet(n):
				continue
			var w := [n.pos, m.pos]
			var k: float = e[0] + n.center().distance_to(m.center()) + (6.0 if ist_weiche(m) else 0.0) + (10.0 if m.station() and m.pos != ziel else 0.0)
			if k < float(kost.get(w, INF)):
				kost[w] = k
				vor[w] = z
				offen.append([k, w])
	return []

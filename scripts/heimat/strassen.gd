extends RefCounted
## Straßennetz der Siedlung („Neue Heimat“). Ein Straßenstück ist ein Gebäude „road“ von 3 × 3 Kacheln; Stücke im Abstand von
## genau drei Kacheln hängen zusammen. Hier stehen Nachbarn, zusammenhängende Netze, Anschlüsse der Gebäude und Fahrwege.
## Gerechnet wird in Kacheln, Himmelsrichtungen wie Data.DIRS (0 Ost, 1 Süd, 2 West, 3 Nord). Es gilt Rechtsverkehr.

const GR := 3
const SPUR := 0.56               # Fahrspur: Abstand von der Straßenmitte
const NAH := 3                   # so viele Kacheln darf ein Gebäude von der Straße entfernt sein

var world = null
var stuecke := {}                # Kachel links oben -> Gebäude
var netz := {}                   # Kachel -> Nummer des zusammenhängenden Netzes
var groesse := {}                # Nummer -> Anzahl Stücke
var rev := 0                     # zählt hoch, wenn sich Straßen geändert haben
var _rev := -1
var _sig := 0
var _an := {}                    # Gebäude (Instanz) -> Kachel des nächsten Stücks oder null
var _feld := {}                  # Kachel in der Nähe einer Straße -> nächstes Stück


func pruefen() -> void:
	if _rev == world.rev_bau():
		return
	_rev = world.rev_bau()
	_an = {}
	var neu := {}
	var sig := 0
	for b in world.buildings:
		if b.type == "road":
			neu[b.pos] = b
			sig = hash([sig, b.pos])
	if sig == _sig and neu.size() == stuecke.size():
		stuecke = neu
		return
	_sig = sig
	stuecke = neu
	rev += 1
	netz = {}
	groesse = {}
	_feld = {}
	for p: Vector2i in stuecke:
		var m := mitte(p)
		for y in range(p.y - NAH, p.y + GR + NAH):
			for x in range(p.x - NAH, p.x + GR + NAH):
				var t := Vector2i(x, y)
				var alt = _feld.get(t)
				if alt == null or mitte(alt).distance_squared_to(Vector2(t) + Vector2(0.5, 0.5)) > m.distance_squared_to(Vector2(t) + Vector2(0.5, 0.5)):
					_feld[t] = p
	var nr := 0
	for p in stuecke:
		if netz.has(p):
			continue
		nr += 1
		var offen := [p]
		netz[p] = nr
		var n := 0
		while not offen.is_empty():
			var q: Vector2i = offen.pop_back()
			n += 1
			for d in 4:
				var x: Vector2i = q + Data.DIRS[d] * GR
				if stuecke.has(x) and not netz.has(x):
					netz[x] = nr
					offen.append(x)
		groesse[nr] = n


## Anschlüsse eines Stücks als Bits (1 Ost, 2 Süd, 4 West, 8 Nord)
func maske(p: Vector2i) -> int:
	var m := 0
	for d in 4:
		if stuecke.has(p + Data.DIRS[d] * GR):
			m |= 1 << d
	return m


static func mitte(p: Vector2i) -> Vector2:
	return Vector2(p) + Vector2(1.5, 1.5)


## Straßenstück unter einem Punkt oder null
func bei(q: Vector2) -> Variant:
	var b = world.building_at(Vector2i(q.floor()))
	return b.pos if b != null and b.type == "road" else null


## Straßenstück, an dem ein Gebäude liegt, oder null
func anschluss(b) -> Variant:
	pruefen()
	var id: int = b.get_instance_id()
	if not _an.has(id):
		var best = null
		if not _feld.is_empty() and b.type != "road":
			var bd := INF
			var m: Vector2 = b.center_px() / 32.0
			for t: Vector2i in b.tiles():
				var p = _feld.get(t)
				if p != null:
					var e := mitte(p).distance_squared_to(m)
					if e < bd:
						bd = e
						best = p
		_an[id] = best
	return _an[id]


## Kürzester Weg von Stück a nach Stück b, beide enthalten; leer = nicht verbunden. ohne: Richtung, in die es nicht losgeht
func weg(a: Vector2i, b: Vector2i, ohne := -1) -> Array:
	if not stuecke.has(a) or not stuecke.has(b) or netz.get(a) != netz.get(b):
		return []
	if a == b:
		return [a]
	var von := {a: a}
	var offen := [a]
	var i := 0
	while i < offen.size():
		var q: Vector2i = offen[i]
		i += 1
		for d in 4:
			if q == a and d == ohne and maske(a) != 1 << d:
				continue
			var x: Vector2i = q + Data.DIRS[d] * GR
			if von.has(x) or not stuecke.has(x):
				continue
			von[x] = q
			if x == b:
				var out := [b]
				while out[0] != a:
					out.push_front(von[out[0]])
				return out
			offen.append(x)
	return []


## Weg mit Fahrtrichtung: Start in Stück a mit Richtung ra (-1 = egal), Ziel z möglichst mit Richtung rz. Gewendet wird
## nur in Sackgassen. Leer = geht nicht
func fahrweg(a: Vector2i, ra: int, z: Vector2i, rz := -1) -> Array:
	if not stuecke.has(a) or not stuecke.has(z) or netz.get(a) != netz.get(z):
		return []
	var von := {}
	var offen := []
	for d in 4:
		var x: Vector2i = a + Data.DIRS[d] * GR
		if not stuecke.has(x) or (ra >= 0 and d == (ra + 2) % 4 and maske(a) != 1 << d):
			continue
		von[[x, d]] = null
		offen.append([x, d])
	var ersatz = null
	var i := 0
	while i < offen.size():
		var s: Array = offen[i]
		i += 1
		if s[0] == z:
			if rz < 0 or s[1] == rz:
				return _zurueck(von, s, a)
			if ersatz == null:
				ersatz = s
		var m := maske(s[0])
		var back: int = (int(s[1]) + 2) % 4
		for d in 4:
			if not (m >> d) & 1 or (d == back and m != 1 << d):
				continue
			var x := [s[0] + Data.DIRS[d] * GR, d]
			if not von.has(x):
				von[x] = s
				offen.append(x)
	return _zurueck(von, ersatz, a) if ersatz != null else []


static func _zurueck(von: Dictionary, s: Array, a: Vector2i) -> Array:
	var out := []
	var x = s
	while x != null:
		out.push_front(x[0])
		x = von[x]
	out.push_front(a)
	return out


## Fahrspur durch eine Folge von Stücken: Punkte rechts der Mitte, in Kurven Bögen, am Ende einer Sackgasse eine Wende.
## Die Spur beginnt und endet in der Mitte des ersten und letzten Stücks. rein: Fahrtrichtung beim Start (-1 = egal)
func spur(w: Array, rein := -1) -> PackedVector2Array:
	var out := PackedVector2Array()
	if w.size() < 2:
		return out
	for i in w.size():
		var m := mitte(w[i])
		var a: int = _richtung(w[i - 1], w[i]) if i > 0 else -1            # Fahrtrichtung hinein
		var b: int = _richtung(w[i], w[i + 1]) if i + 1 < w.size() else -1     # und hinaus
		if i == 0:
			if rein >= 0 and rein != b:
				_bogen(out, m, rein, b, true)
			else:
				out.append(m + _rechts(b) * SPUR)
				out.append(m + _rechts(b) * SPUR + Vector2(Data.DIRS[b]) * 1.5)
		elif b < 0:
			out.append(m + _rechts(a) * SPUR)
		else:
			_bogen(out, m, a, b, false)
	return out


static func _richtung(a: Vector2i, b: Vector2i) -> int:
	return Data.DIRS.find((b - a) / GR)


static func _rechts(d: int) -> Vector2:
	return Vector2(Data.DIRS[(d + 1) % 4])


## Ein Stück durchfahren: hinein in Richtung a, hinaus in Richtung b
static func _bogen(out: PackedVector2Array, m: Vector2, a: int, b: int, halb: bool) -> void:
	var va := Vector2(Data.DIRS[a])
	var vb := Vector2(Data.DIRS[b])
	var ein := m - va * 1.5 + _rechts(a) * SPUR
	var aus := m + vb * 1.5 + _rechts(b) * SPUR
	if halb:
		ein = m + _rechts(a) * SPUR
	if a == b:
		out.append(aus)
		return
	if (a + 2) % 4 == b:
		# Wende im Halbkreis
		if not halb:
			out.append(m + _rechts(a) * SPUR)
		for k in range(1, 7):
			var w := k * PI / 6.0
			out.append(m + _rechts(a) * SPUR * cos(w) + va * SPUR * sin(w))
		out.append(aus)
		return
	# Kreisbogen um die Ecke zwischen den beiden Straßen
	var z := m - va * 1.5 + vb * 1.5
	if halb:
		for k in range(1, 5):
			var t := k / 4.0
			out.append(ein.lerp(m + (va + vb) * 0.2, t).lerp((m + (va + vb) * 0.2).lerp(aus, t), t))
		return
	var r0 := ein - z
	var w0 := r0.angle()
	var dw := angle_difference(w0, (aus - z).angle())
	for k in range(1, 8):
		out.append(z + Vector2.from_angle(w0 + dw * k / 7.0) * r0.length())


# ---------------------------------------------------------------- Bauen
## Rastet eine Stelle auf das Raster der nächsten Straße ein (sonst bleibt sie, wo sie ist)
func raster(p: Vector2i, bezug = null) -> Vector2i:
	pruefen()
	var best = bezug
	if best == null:
		var bd := 10.0
		for y in range(-8, 9):
			for x in range(-8, 9):
				var e := Vector2(x, y).length()
				if e >= bd:
					continue
				var b = world.building_at(p + Vector2i(1 + x, 1 + y))
				if b != null and b.type == "road":
					bd = e
					best = b.pos
	if best == null:
		return p
	var o: Vector2i = best
	return o + Vector2i(roundi((p.x - o.x) / float(GR)), roundi((p.y - o.y) / float(GR))) * GR


# ---------------------------------------------------------------- Kennzahlen
## Nummer des größten Netzes (0 = keine Straße)
func hauptnetz() -> int:
	pruefen()
	var best := 0
	for n in groesse:
		if best == 0 or groesse[n] > groesse[best]:
			best = n
	return best


## Netz, an dem ein Gebäude liegt (0 = keins)
func netz_von(b) -> int:
	var p = anschluss(b)
	return netz.get(p, 0) if p != null else 0

extends "res://scripts/buildings/belt.gd"
## Vertikalband: ein Förderband, das innerhalb seiner Kachel nach oben oder unten läuft. Es dockt an die Öffnungen eines
## Containerstapels an und verbindet sie mit einem Band am Boden, mit einem anderen Stapel oder untereinander.
## Ausgang ist immer vorne (dir). Der Eingang liegt je nach Lage hinten, an einer Seite oder ebenfalls vorne:
## Dann holt es die Teile aus dem Ausgang der unteren Ebene und legt sie in den Eingang der Ebene darüber.
## p läuft von 0 bis lang: eine halbe Kachel waagerecht, dann der Schacht, dann wieder eine halbe Kachel.

var ein := 0              # gewählte Ebene am Eingang (0 = alle passenden Öffnungen)
var aus := 0              # gewählte Ebene am Ausgang (0 = alle)
var seite := 2            # Lage des Eingangs gegenüber dem Ausgang: 2 = hinten, 1/3 = seitlich, 0 = gleiche Seite
var seite_soll := -1      # von Hand gewählt: 0 = aus dem Container davor, 2 = vom Boden, -1 = von selbst
var lang := 1.0
var rev := 0              # ändert sich mit der Bauform (für die Ansicht)
var rein_l: Array = [1]   # Ebenen, aus denen es holt, in Laufrichtung
var raus_l: Array = [1]   # Ebenen, in die es legt, in Laufrichtung
var y_ein := 0.0          # sichtbare Höhe der Enden über dem eigenen Fuß
var y_aus := 0.0
var y_top := 0.0
var _form := ""
var lauf := 0.0           # Weg der leeren Tragbleche (nur Optik)


func _init_building() -> void:
	super._init_building()
	_anschluesse()


# ---------- Anschlüsse ----------
static func _cont(world, t: Vector2i):
	var b = world.building_at(t)
	return b if b != null and b.type == "container" else null


func ein_dir() -> Vector2i:
	return Data.DIRS[(dir + seite) % 4]


## Container am Eingang, aus dem das Band Teile holt
func quelle():
	return _cont(world, pos + ein_dir())


## Container vorne, in den es Teile legt
func ziel():
	return _cont(world, pos + dir_vec())


## Nimmt das Band am Boden Teile von einem Förderband oder Greifarm an?
func offen() -> bool:
	return quelle() == null


func hoehe() -> float:
	return y_top + 1.0


func form() -> String:
	return _form


## Ebenen eines Containers, die zur Kachel p hin eine Öffnung dieser Art haben (1 = Eingang, 2 = Ausgang)
static func oeffnungen(c, p: Vector2i, art: int) -> Array:
	var r := []
	if c != null:
		for l in c.ebenen():
			if c.anschluss(p, l) == art:
				r.append(l + 1)
	return r


## Wo liegt der Eingang? Ein Container oder Band hinten geht vor, dann ein Band von der Seite, dann der Container vorne
static func seite_fuer(world, p: Vector2i, d: int, soll := -1) -> int:
	if soll == 0:
		return 0
	var h = world.building_at(p - Data.DIRS[d])
	if h != null and (h.type == "container" or (_fuehrt(h, p))):
		return 2
	for k in [1, 3]:
		var q = world.building_at(p + Data.DIRS[(d + k) % 4])
		if q != null and _fuehrt(q, p):
			return k
	var c = _cont(world, p + Data.DIRS[d])
	if soll < 0 and not oeffnungen(c, p, 1).is_empty() and not oeffnungen(c, p, 2).is_empty():
		return 0
	return 2


static func _fuehrt(b, p: Vector2i) -> bool:
	return (Data.is_belt(b.type) or Data.is_splitter(b.type)) and p - Data.DIRS[b.dir] in b.tiles()


## Liegt an einer Seite der Kachel eine Containeröffnung?
static func an_oeffnung(world, p: Vector2i) -> bool:
	for s in 4:
		var c = _cont(world, p + Data.DIRS[s])
		if c != null and c.anschluss(p, 0) != 0:
			return true
	return false


## Baurichtung an einem Container: zum Eingang hin, vom Ausgang weg. Gibt es dort beides, entscheidet der Spieler (d)
static func richtung(world, p: Vector2i, d: int) -> int:
	for k in [0, 2, 1, 3]:
		var s: int = (d + k) % 4
		var c = _cont(world, p + Data.DIRS[s])
		if c == null:
			continue
		var hin: bool = not oeffnungen(c, p, 1).is_empty()
		var weg: bool = not oeffnungen(c, p, 2).is_empty()
		if not hin and not weg:
			continue
		if hin and weg:
			return d if k in [0, 2] else s
		return s if hin else (s + 2) % 4
	return d


## Alles, was sich aus der Lage ergibt: {"e": Ebenen Eingang, "a": Ebenen Ausgang, "lang", "ye", "ya", "form"}
static func lage(world, p: Vector2i, d: int, s: int, e_soll := 0, a_soll := 0) -> Dictionary:
	var cq = _cont(world, p + Data.DIRS[(d + s) % 4])
	var cz = _cont(world, p + Data.DIRS[d])
	var e: Array = [1] if cq == null else oeffnungen(cq, p, 2)
	var a: Array = [1] if cz == null else oeffnungen(cz, p, 1)
	if cq != null and e_soll > 0:
		e = [e_soll]
	if cz != null and a_soll > 0:
		a = [a_soll]
	if e.is_empty():
		e = [1]
	if a.is_empty():
		a = [1]
	# Laufrichtung: nach oben, solange über jedem Eingang noch ein Ausgang liegt
	var auf: bool = false if cz == null else (e.min() < a.max() if s == 0 else a.max() >= e.max())
	if auf:
		e = e.filter(func(l): return l <= a.max())
		a = a.filter(func(l): return l >= e.min())
	else:
		e = e.filter(func(l): return l >= a.min())
		a = a.filter(func(l): return l <= e.max())
		e.reverse()
		a.reverse()
	if e.is_empty():
		e = [a[0]]
	if a.is_empty():
		a = [e[0]]
	var fuss: float = world.stand_y(p, Vector2i.ONE)
	var qy: float = world.stand_y(cq.pos, cq.size) - fuss if cq != null else 0.0
	var zy: float = world.stand_y(cz.pos, cz.size) - fuss if cz != null else 0.0
	var f := "u" if auf else "d"
	var top := 0.0
	for q in [[e, s, "e", qy, cq], [a, 0, "a", zy, cz]]:
		for l in q[0]:
			var y := maxf(0.0, (l - 1) * Data.CONT_H + float(q[3]))
			top = maxf(top, y)
			f += ";%d,%.2f,%s,%d" % [q[1], y, q[2], 1 if q[4] != null else 0]
	return {"e": e, "a": a, "lang": 1.0 + absi(a[-1] - e[0]) * Data.CONT_H, "ye": maxf(0.0, (e[0] - 1) * Data.CONT_H + qy), "ya": maxf(0.0, (a[-1] - 1) * Data.CONT_H + zy), "top": top, "form": f}


## Ebene von Hand wählen: ende 0 = Eingang, 1 = Ausgang; l = 0: alle passenden Öffnungen
func setze_ebene(ende: int, l: int) -> void:
	l = clampi(l, 0, Data.CONT_MAX)
	if ende == 0:
		ein = l
	else:
		aus = l
	_anschluesse()


## Eingang von Hand legen: 0 = aus dem Container davor, 2 = vom Band hinten oder seitlich, -1 = von selbst
func setze_seite(s: int) -> void:
	seite_soll = s
	ein = 0
	_anschluesse()


## Anschlüsse, Länge und Bauform nachführen. Teile unterwegs rücken im Verhältnis mit; wird das Band kürzer als der Platz,
## den sie brauchen, stehen die letzten vor dem Eingang (p < 0) und laufen von selbst nach
func _anschluesse() -> void:
	if world == null:
		return
	seite = seite_fuer(world, pos, dir, seite_soll)
	var g := lage(world, pos, dir, seite, ein, aus)
	rein_l = g["e"]
	raus_l = g["a"]
	y_ein = g["ye"]
	y_aus = g["ya"]
	y_top = g["top"]
	var l: float = g["lang"]
	if absf(l - lang) > 0.001:
		var grenze := INF
		for it in items:
			it["p"] = minf(float(it["p"]) * l / lang, grenze)
			it.erase("x")
			grenze = float(it["p"]) - gap
		lang = l
		_rest_n = -1
	cap = maxi(2, int(floor(lang / gap + 0.001)))
	if g["form"] != _form:
		_form = g["form"]
		rev += 1


func update_curve() -> void:
	curve = 0
	_anschluesse()


func input_tile() -> Vector2i:
	return pos + ein_dir()


func next_belt():
	return super.next_belt() if ziel() == null else null


## Weg bis zu einer Ebene
func _weg(l: int) -> float:
	return 0.5 + absi(l - int(rein_l[0])) * Data.CONT_H


# ---------- Annahme am Boden ----------
func try_put(item: String, p: float, n := 1, merge := false) -> bool:
	return p < 0.45 and offen() and super.try_put(item, p, n, merge)


func find_slot(_p: float) -> float:
	return -1.0


func accepts(item: String) -> bool:
	return offen() and (can_insert_at(0.0) or (heap and _heap_at(item, 0.0, 1) >= 0))


func drop(item: String, n: int, merge := false) -> bool:
	return try_put(item, 0.0, n, merge)


# ---------- Bewegung ----------
func tick(dt: float) -> void:
	var weit := speed * dt
	if not items.is_empty():
		var over := _advance(weit, lang)
		if float(items[0]["p"]) >= lang - 0.0001:
			_abgeben(over)
		if raus_l.size() > 1:
			_unterwegs(weit)
	_holen(weit)
	working = not items.is_empty() and _rest_n < 0
	if working or items.is_empty():
		lauf = fposmod(lauf + weit, 1.0)


## vorderstes Teil am Ende abgeben
func _abgeben(over: float) -> void:
	var c = ziel()
	if c != null:
		_einlegen(c, 0, raus_l[-1])
	else:
		var m := items.size()
		_give(over)
		if items.size() != m:
			_rest_n = -1


func _einlegen(c, i: int, l: int) -> bool:
	if c.anschluss(pos, l - 1) != 1:
		return false
	var it: Dictionary = items[i]
	var n: int = c.rein(l - 1, it["item"], int(it["n"]))
	if n > 0:
		it["n"] = int(it["n"]) - n
		if int(it["n"]) <= 0:
			items.remove_at(i)
			_rest_n = -1
			return true
	return false


## Unterwegs an jeder Öffnung abladen, solange dahinter Platz ist
func _unterwegs(weit: float) -> void:
	var c = ziel()
	if c == null:
		return
	var fenster := maxf(gap, weit) + 0.001
	for k in raus_l.size() - 1:
		var l: int = raus_l[k]
		if c.frei(l - 1) <= 0:
			continue
		var s := _weg(l)
		for i in range(items.size() - 1, -1, -1):
			var p: float = items[i]["p"]
			if p >= s + fenster:
				break
			if p >= s:
				_einlegen(c, i, l)


## Teile aus dem Container aufs Band holen
func _holen(weit: float) -> void:
	var c = quelle()
	if c == null:
		return
	for k in rein_l.size():
		if items.size() >= cap:
			return
		var l: int = rein_l[k]
		if l > c.ebenen() or int(c.summe[l - 1]) <= 0 or c.anschluss(pos, l - 1) != 2:
			continue
		var q := 0.0
		if k == 0:
			if not items.is_empty():
				q = float(items[-1]["p"]) - gap
				if q < -0.0001:
					continue
				q = clampf(q, 0.0, weit)
		else:
			q = _weg(l)
			if not can_insert_at(q):
				continue
		var item: String = c.lager[l - 1].keys()[0]
		var n: int = c.raus(l - 1, item, Data.STACK if heap else 1)
		if n > 0:
			insert_at(item, q, n)
			if k > 0:
				for it in items:
					if float(it["p"]) == q:
						it["x"] = q          # kommt mitten im Schacht dazu: gleitet von der Öffnung herein (nur Optik)
						break


# ---------- Anzeige ----------
## Ort eines Teils über der Kachelmitte in Weltrichtungen (x, Höhe über dem Fuß, z)
func ort(it: Dictionary) -> Vector3:
	var p: float = it["p"]
	var h := lang - 1.0
	var v := Vector2.ZERO
	var y := y_ein
	if p < 0.5:
		v = Vector2(ein_dir()) * (0.5 - p)
	elif p <= 0.5 + h:
		y = lerpf(y_ein, y_aus, (p - 0.5) / h if h > 0.001 else 1.0)
		if it.has("x"):
			v = Vector2(ein_dir()) * maxf(0.0, 0.5 - (p - float(it["x"])) * 1.4)
	else:
		y = y_aus
		v = Vector2(dir_vec()) * (p - h - 0.5)
	return Vector3(v.x, y, v.y)


func hoehe_bei(p: float) -> float:
	return lerpf(y_ein, y_aus, clampf((p - 0.5) / maxf(lang - 1.0, 0.001), 0.0, 1.0))


func item_pos(p: float) -> Vector2:
	var o := ort({"p": p})
	return center_px() + Vector2(o.x, o.z) * T


static func _liste(l: Array) -> String:
	var s := l.duplicate()
	s.sort()
	return ("Ebene " if s.size() == 1 else "Ebenen ") + ", ".join(s.map(func(x): return str(x)))


func info() -> String:
	var h := "Container, %s" % _liste(rein_l) if quelle() != null else "Förderband am Boden"
	var v := "Container, %s" % _liste(raus_l) if ziel() != null else "Förderband am Boden"
	return "Von: %s\nNach: %s\n%s" % [h, v, super.info()]


## Was fehlt oder klemmt: [Art, Text] oder []
func stoerung() -> Array:
	var c = quelle()
	var z = ziel()
	if c == null and z == null:
		return ["setup", "Kein Lagercontainer angeschlossen – das Vertikalband gehört direkt vor eine Öffnung"]
	if c != null:
		if ein > c.ebenen():
			return ["setup", "Es gibt keine Ebene %d – der Stapel ist nur %d hoch" % [ein, c.ebenen()]]
		var o := oeffnungen(c, pos, 2)
		if o.is_empty():
			return ["setup", "An dieser Seite hat der Container keinen Ausgang"]
		if ein > 0 and not ein in o:
			return ["setup", "Ebene %d hat hier ihren Eingang, nicht den Ausgang" % ein]
	if z != null:
		if aus > z.ebenen():
			return ["setup", "Es gibt keine Ebene %d – der Stapel ist nur %d hoch" % [aus, z.ebenen()]]
		var o := oeffnungen(z, pos, 1)
		if o.is_empty():
			return ["setup", "An dieser Seite hat der Container keinen Eingang"]
		if aus > 0 and not aus in o:
			return ["setup", "Ebene %d hat hier ihren Ausgang, nicht den Eingang" % aus]
		if not items.is_empty() and float(items[0]["p"]) >= lang - 0.001 and z.frei(int(raus_l[-1]) - 1) <= 0:
			return ["full", "%s %s voll" % [_liste(raus_l), "ist" if raus_l.size() == 1 else "sind"]]
		if not items.is_empty() and float(items[0]["p"]) >= lang - 0.001 and not z.passt(int(raus_l[-1]) - 1, items[0]["item"]):
			return ["wrong", "%s nimmt %s nicht an" % [_liste(raus_l), Data.item_name(items[0]["item"])]]
	else:
		var v = world.building_at(pos + dir_vec())
		if v == null:
			return ["setup", "Vorne fehlt ein Förderband oder ein Container"]
		if not (Data.is_belt(v.type) or Data.is_splitter(v.type)):
			return ["setup", "%s nimmt vom Vertikalband nichts an – Förderband dazwischen setzen" % Data.item_name(v.type)]
		if Data.is_belt(v.type) and (v.dir + 2) % 4 == dir:
			return ["setup", "Das Band vorne läuft dem Vertikalband entgegen"]
	if c == null and items.is_empty() and world.building_at(input_tile()) == null:
		return ["setup", "Es fehlt ein Förderband, das Teile bringt"]
	return []


func einstellung() -> Dictionary:
	return {"ein": ein, "aus": aus, "seite": seite_soll} if ein != 0 or aus != 0 or seite_soll >= 0 else {}


func ohne_einstellung() -> Dictionary:
	return {"ein": 0, "aus": 0, "seite": -1}


func einstellen(d: Dictionary) -> Dictionary:
	setze_seite(int(d.get("seite", -1)))
	setze_ebene(0, int(d.get("ein", 0)))
	setze_ebene(1, int(d.get("aus", 0)))
	world.belts_dirty = true
	return {}


func save_state() -> Dictionary:
	var d := super.save_state()
	d["v"] = 2
	d["ein"] = ein
	d["aus"] = aus
	if seite_soll >= 0:
		d["s"] = seite_soll
	d["l"] = snappedf(lang, 0.0001)
	return d


func load_state(d: Dictionary) -> void:
	super.load_state(d)
	ein = clampi(int(d.get("ein", 0)), 0, Data.CONT_MAX)
	aus = clampi(int(d.get("aus", 0)), 0, Data.CONT_MAX)
	if not d.has("v"):
		# früher stand die Ebene immer fest dabei, auch wenn niemand sie gewählt hatte (1 = Boden)
		if not d.get("fest", false) or ein == 1:
			ein = 0
		if not d.get("fest", false) or aus == 1:
			aus = 0
		lang = 1.0 + absf(int(d.get("aus", 1)) - int(d.get("ein", 1))) * Data.CONT_H
	else:
		lang = maxf(1.0, float(d.get("l", 1.0)))
	seite_soll = int(d.get("s", -1))

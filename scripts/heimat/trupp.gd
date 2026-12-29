extends "res://scripts/buildings/drohnenzentrale.gd"
## Arbeitstrupp der Bewohner („Neue Heimat“): arbeitet wie eine Drohnenzentrale, nur zu Fuß oder mit dem Lastkarren.
## art: "bau" setzt Vorgemerktes um, "technik" repariert, hilft nach Blitzschlag und füllt Brennstoff nach,
## "fahrt" bringt Waren in die Versorgungsdepots. Steht in keiner Karte; Ereignisse erkennen ihn an pos.x (siehe KENN).

const KENN := -999999
const ARTEN := ["bau", "technik", "fahrt"]
const WEIT := 55.0               # Kacheln um die Siedlung
const UMWEG := 0.78              # Luftlinie geteilt durch Laufweg
const LADUNG := 20

var art := "bau"
var heimat = null
var _suche := 0


func einrichten(h, a: String) -> void:
	heimat = h
	world = h.world
	art = a
	type = "trupp"
	pos = Vector2i(KENN, ARTEN.find(a))
	bauen = a == "bau"
	pflegen = a == "technik"
	power_sat = 1.0


func leute() -> Array:
	return heimat.siedler.filter(func(s): return s["beruf"] == art)


## wer gerade Zeit hat (Kennungen)
func frei() -> Array:
	var weg := fluege.map(func(f): return int(f["wer"]))
	return leute().filter(func(s): return not int(s["id"]) in weg and not heimat.fehlt(int(s["id"]))).map(func(s): return int(s["id"]))


func daheim() -> int:
	return frei().size() if heimat.arbeitszeit() else 0


func center_px() -> Vector2:
	return heimat.mitte() * T


func in_reichweite(p: Vector2) -> bool:
	return p.distance_to(heimat.mitte()) <= WEIT + 45.0 * heimat.mobil          # mit Auto und Bus geht es weiter hinaus


func tempo() -> float:
	return (2.4 if art == "fahrt" else 1.15) * UMWEG * (1.0 + 0.5 * heimat.mobil)


## Zeitpunkte wie bei den Drohnen, nur mit längerer Arbeit am Ziel
func zeiten(f: Dictionary) -> Array:
	var s := strecken(f)
	var v := tempo()
	var a: float = s[0] / v + (1.2 if not f["l"].is_empty() else 0.0)
	var b: float = a + s[1] / v
	var c: float = b + {"bau": 2.4, "teil": 2.0, "kabel": 2.0, "pflege": 4.0, "blitz": 3.0, "tanken": 1.5, "ware": 1.5}.get(f["a"], 2.0)
	return [a, b, c, c + 0.5]


## Der Weg beginnt dort, wo der Auftrag vergeben wurde (letztes Ziel oder die Siedlung)
func strecken(f: Dictionary) -> Array:
	var h: Vector2 = _p(f["ab"]) if f.has("ab") else heimat.mitte()
	var z := _p(f["z"])
	var l: Vector2 = _p(f["l"]) if not f["l"].is_empty() else h
	return [h.distance_to(l), l.distance_to(z), 0.0]


## Abstand zum Ziel, in dem jemand stehen bleibt (sonst stünde er mitten im neuen Gebäude)
func _abstand(f: Dictionary) -> float:
	if f["a"] == "bau":
		var s := Data.building_size(str(f["x"][0]), int(f["x"][3]))
		return maxf(s.x, s.y) * 0.5 + 0.55
	return 0.9


## Was der Bewohner gerade tut: [Ziel in Kacheln, arbeitet er?, Ware in der Hand, Sekunden bis dahin, Abstand]
func lage(id: int) -> Array:
	for f in fluege:
		if int(f["wer"]) == id:
			var q := zeiten(f)
			var t: float = f["t"]
			if t < q[0]:
				return [_p(f["l"]) if not f["l"].is_empty() else _p(f["z"]), false, "", q[0] - t, 0.5]
			var last: String = f["i"].keys()[0] if not f["i"].is_empty() else ""
			if t < q[1]:
				return [_p(f["z"]), false, last, q[1] - t, _abstand(f)]
			return [_p(f["z"]), true, "", 0.0, _abstand(f)]
	return []


func tick(dt: float) -> void:
	for f in fluege.duplicate():
		f["t"] = float(f["t"]) + dt
		var q := zeiten(f)
		if not f["da"] and float(f["t"]) >= q[2] - 0.3 and not Net.is_client():
			Net.server_event("bd_da", [pos.x, pos.y, int(f["id"])])
		if float(f["t"]) >= q[3]:
			heimat.zuletzt[int(f["wer"])] = [_p(f["z"]), world.time]
			fluege.erase(f)
	if Net.is_client():
		return
	_cd -= dt
	if _cd > 0.0:
		return
	_cd = 0.5
	if daheim() <= 0:
		return
	match art:
		"bau":
			if _bauauftrag() or _teilauftrag() or _kabelauftrag():
				return
		"technik":
			_pflegeauftrag()
		"fahrt":
			_fahrauftrag()


func _los(a: String, b, z: Vector2, h: float, was: Dictionary, x, key: String) -> void:
	world.bd_ziele[key] = world.time
	var wer: int = frei()[0]
	# wer am nächsten ist, geht
	var start: Vector2 = b.center_px() / T if b != null else z
	var best := INF
	for id in frei():
		var d: float = heimat.wo(id).distance_to(start)
		if d < best:
			best = d
			wer = id
	var ab: Vector2 = heimat.wo(wer)
	Net.server_event("bd_los", [pos.x, pos.y, a, [] if b == null else [b.pos.x, b.pos.y], [z.x, z.y], h, was, x, key, wer, [ab.x, ab.y]])


## Ereignis „los“: Material holen und den Auftrag eintragen (bei allen gleich)
func ev_los_wer(p: Array) -> void:
	var l: Array = p[3]
	var b = null
	if not l.is_empty():
		b = self if int(l[0]) == KENN else world.building_at(Vector2i(int(l[0]), int(l[1])))
	var mit := {}
	if b != null:
		for i in p[6]:
			for n in int(p[6][i]):
				if not b.take(i):
					break
				add_to(mit, i, 1)
	var lp: Array = [] if b == null else ([p[10][0], p[10][1]] if b == self else [b.center_px().x / T, b.center_px().y / T])
	fluege.append({"id": _id, "a": str(p[2]), "l": lp, "z": p[4], "h": float(p[5]), "i": mit, "x": p[7], "t": 0.0, "da": false, "k": str(p[8]), "wer": int(p[9]), "ab": p[10]})
	_id += 1


# ---------------------------------------------------------------- Technik
func _pflegeauftrag() -> bool:
	# je Aufruf nur ein Teil der Gebäude, damit große Fabriken nichts kosten
	var n: int = world.buildings.size()
	var schritt := mini(n, 400)
	for k in schritt:
		_suche = (_suche + 1) % maxi(1, n)
		var b = world.buildings[_suche]
		if b.type in Data.UNANTASTBAR or not in_reichweite(b.center_px() / T):
			continue
		var c: Vector2 = b.center_px() / T
		if b.stun > 0.0 and not _vergeben("b%s" % b.pos):
			_los("blitz", null, c, b.fuss_y(), {}, [b.pos.x, b.pos.y], "b%s" % b.pos)
			return true
		if b.hp < b.max_hp() * 0.9 and b.hit_t <= 0.0 and not _vergeben("p%s" % b.pos):
			_los("pflege", null, c, b.fuss_y(), {}, [b.pos.x, b.pos.y], "p%s" % b.pos)
			return true
		if b.fuel_max > 0 and b.accepts_fuel("coal") and b.type in Diagnose.FUELED and b.fuel <= 1 and not _vergeben("t%s" % b.pos):
			for item in ["coal", "wood"]:
				var l = finde({item: 5}, c)
				if l != null and b.accepts_fuel(item):
					_los("tanken", l, c, b.fuss_y(), {item: 10 if int(l.contents().get(item, 0)) >= 10 else 5}, [b.pos.x, b.pos.y], "t%s" % b.pos)
					return true
	return false


const Diagnose := preload("res://scripts/diagnose.gd")


# ---------------------------------------------------------------- Fahrten
## Lager und Maschinen, aus denen Waren fürs Depot kommen
func _quellen() -> Array:
	if world.time - _lager_t > 3.0 or world.time < _lager_t:
		_lager_t = world.time
		_lager = world.buildings.filter(func(b): return (b.type in LAGER or b.type in Data.ASSEMBLERS) and in_reichweite(b.center_px() / T))
	return _lager


func lager() -> Array:
	return _quellen() if art == "fahrt" else super()


func _fahrauftrag() -> bool:
	var depots: Array = heimat.depots()
	if depots.is_empty():
		return false
	var waren: Array = Data.Heimat.BEDARF.keys()
	# was am knappsten ist, zuerst
	waren.sort_custom(func(a, b): return heimat.ware(a) / float(Data.Heimat.BEDARF[a]["lager"]) < heimat.ware(b) / float(Data.Heimat.BEDARF[b]["lager"]))
	for w in waren:
		var best = null
		var menge := 0
		for b in _quellen():
			if not is_instance_valid(b) or world.building_at(b.pos) != b:
				continue
			if b.type in Data.ASSEMBLERS and (b.recipe == "" or Data.produkt(b.recipe) != w):
				continue
			var n: int = int(b.contents().get(w, 0))
			if n > menge:
				menge = n
				best = b
		if best == null or menge < 4 and heimat.ware(w) > 10:
			continue
		var ziel = null
		for d in depots:
			if int(d.waren[w]) + LADUNG / 2 < d.platz(w) and (ziel == null or int(d.waren[w]) < int(ziel.waren[w])):
				ziel = d
		if ziel == null or _vergeben("w%s%s" % [w, best.pos]):
			continue
		_los("ware", best, ziel.center_px() / T, ziel.fuss_y(), {w: mini(LADUNG, menge)}, [ziel.pos.x, ziel.pos.y], "w%s%s" % [w, best.pos])
		return true
	return false


# ---------------------------------------------------------------- Ankunft: Arbeiten, die Drohnen nicht können
## gibt true zurück, wenn der Auftrag hier erledigt wurde
func angekommen(f: Dictionary) -> bool:
	match f["a"]:
		"blitz":
			var b = world.building_at(Vector2i(int(f["x"][0]), int(f["x"][1])))
			if b != null:
				b.stun = 0.0
		"tanken":
			var b = world.building_at(Vector2i(int(f["x"][0]), int(f["x"][1])))
			for i in f["i"]:
				for n in int(f["i"][i]):
					if b == null or not b.accepts_fuel(i) or not b.add_fuel(i):
						add_to(rest, i, 1)
		"ware":
			var d = world.building_at(Vector2i(int(f["x"][0]), int(f["x"][1])))
			for i in f["i"]:
				for n in int(f["i"][i]):
					if d == null or not d.insert(i):
						add_to(rest, i, 1)
		_:
			return false
	f["i"] = {}
	return true


func save_state() -> Dictionary:
	return {"f": fluege.duplicate(true), "id": _id, "e": fertig_n, "r": rest}


func load_state(d: Dictionary) -> void:
	super(d)
	bauen = art == "bau"
	pflegen = art == "technik"

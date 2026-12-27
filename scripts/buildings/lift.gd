extends "res://scripts/buildings/vertical.gd"
## Förderlift: bringt Teile durch die Decke auf ein anderes Stockwerk. Steht unten und reicht bis nach oben, belegt also
## dieselbe Kachel auf beiden Stockwerken. Heraus geht es immer vorne (dir), hinein von dort, wo ein Band ankommt.
## Läuft nach oben, solange unten ein Band ankommt, sonst nach unten – oder so, wie man es einstellt.

const Schacht := preload("res://scripts/bau/schacht.gd")

var stock := 1            # so viele Stockwerke weit
var soll := 0             # Laufrichtung: 0 = von selbst, 1 = hoch, 2 = runter
var auf := true
var oben_l: Array = []    # belegte Kacheln auf den Decken, die oberste zuletzt
var _belegt: Array = []   # im Raster eingetragen


func _init_building() -> void:
	set_tier(3)
	heap = false
	_anschluesse()


func tiles() -> Array:
	return [pos] + oben_l


func fertig() -> bool:
	return not oben_l.is_empty()


func kopf() -> Vector2i:
	return oben_l[-1] if not oben_l.is_empty() else pos


## Kachel, auf der die Teile ankommen, und die, auf der sie herauskommen
func anfang() -> Vector2i:
	return pos if auf else kopf()


func ende() -> Vector2i:
	return kopf() if auf else pos


func input_tile() -> Vector2i:
	return anfang() + ein_dir()


func quelle():
	return null


func ziel():
	return null


func offen() -> bool:
	return fertig()


func hoehe_oben() -> float:
	return world.stand_y(kopf(), Vector2i.ONE) - fuss_y() if fertig() else 0.0


## Bringt ein Gebäude auf Kachel t etwas auf Kachel nach?
static func bringt(world, t: Vector2i, nach: Vector2i) -> bool:
	var b = world.building_at(t)
	if b == null:
		return false
	if Data.is_belt(b.type):
		return b.vorne() == nach
	if Data.is_splitter(b.type):
		return nach - Data.DIRS[b.dir] == t
	if b.type == "container":
		return b.anschluss(nach, 0) == 2
	if b.type in ["rail_station", "truck_station", "drone_port"]:
		return not b.beladen
	return (Data.is_drill(b.type) or Data.is_furnace(b.type) or Data.is_assembler(b.type) or b.type in ["launch_pad", "chemical_plant", "centrifuge", "shredder", "bale_press"]) and b.front_tile() == nach


## Seite, von der auf Kachel t etwas ankommt (-1 = keine)
static func seite_an(world, t: Vector2i, d: int) -> int:
	for k in [2, 1, 3, 0]:
		if bringt(world, t + Data.DIRS[(d + k) % 4], t):
			return k
	return -1


## Wohin läuft ein Lift hier? [nach oben?, Seite des Eingangs]
static func plan(world, u: Vector2i, o: Vector2i, d: int, p_soll := 0, jetzt := true) -> Array:
	var su := seite_an(world, u, d)
	var so := seite_an(world, o, d) if o != u else -1
	var hoch: bool = p_soll == 1 if p_soll > 0 else (true if su >= 0 else (false if so >= 0 else jetzt))
	var s := su if hoch else so
	return [hoch, s if s >= 0 else 2]


static func bauform(hoch: bool, s: int, h: float) -> String:
	return "%s;%d,%.2f,e,0;0,%.2f,a,0" % ["u" if hoch else "d", s, 0.0 if hoch else h, h if hoch else 0.0]


func _anschluesse() -> void:
	if world == null:
		return
	oben_l = Schacht.kacheln(world, pos, stock)
	if not _belegt.is_empty() and _belegt != tiles():
		world.umlegen(self, _belegt)
	var w := plan(world, pos, kopf(), dir, soll, auf) if items.is_empty() or soll > 0 else [auf, seite]
	if not items.is_empty():
		var s := seite_an(world, pos if w[0] else kopf(), dir)
		w[1] = s if s >= 0 else seite
	if w[0] != auf:
		# umgedreht: Teile im Schacht fahren zurück
		for it in items:
			it["p"] = clampf(lang - float(it["p"]), 0.0, lang)
		items.reverse()
		_rest_n = -1
	auf = w[0]
	seite = w[1]
	var h := hoehe_oben()
	y_ein = 0.0 if auf else h
	y_aus = h if auf else 0.0
	y_top = h
	var l := 1.0 + h
	if absf(l - lang) > 0.001:
		var grenze := INF
		for it in items:
			it["p"] = minf(float(it["p"]) * l / lang, grenze)
			grenze = float(it["p"]) - gap
		lang = l
		_rest_n = -1
	cap = maxi(2, int(floor(lang / gap + 0.001)))
	var f := bauform(auf, seite, h)
	if f != _form:
		_form = f
		rev += 1


func next_belt():
	var nb = world.building_at(vorne())
	return nb if nb != null and Data.is_belt(nb.type) and (nb.dir + 2) % 4 != dir else null


func try_put(item: String, p: float, n := 1, merge := false) -> bool:
	if not fertig():
		return false
	if can_insert_at(p if p < 0.45 else 0.0):
		insert_at(item, p if p < 0.45 else 0.0, n)
		return true
	return false


func accepts(_item: String) -> bool:
	return false


func drop(_item: String, _n: int, _merge := false) -> bool:
	return false


func outputs() -> Array:
	return []


func tick(dt: float) -> void:
	if fertig():
		super.tick(dt)
	else:
		working = false


func info() -> String:
	return "%s, %.1f Felder hoch\nInhalt: %s" % ["Fährt nach oben" if auf else "Fährt nach unten", hoehe_oben(), dict_text(contents())]


func stoerung() -> Array:
	if not fertig():
		return ["setup", "Darüber fehlt eine Decke"]
	var v = world.building_at(vorne())
	var wo := "Oben" if auf else "Unten"
	if v == null:
		return ["setup", "%s fehlt vorne ein Förderband" % wo]
	if not (Data.is_belt(v.type) or Data.is_splitter(v.type) or v.type in ["container", "chest", "recycler"]):
		return ["setup", "%s nimmt vom Förderlift nichts an – Förderband dazwischen setzen" % Data.item_name(v.type)]
	if Data.is_belt(v.type) and (v.dir + 2) % 4 == dir:
		return ["setup", "%s läuft das Band dem Förderlift entgegen" % wo]
	if items.is_empty() and seite_an(world, anfang(), dir) < 0:
		return ["setup", "%s kommt kein Förderband an" % ("Unten" if auf else "Oben")]
	return []


func regler() -> Array:
	var l := [{"t": "Laufrichtung", "k": "r", "wahl": [["Von selbst", 0], ["Nach oben", 1], ["Nach unten", 2]], "w": soll}]
	var n: int = Schacht.decken(world, pos).size()
	if n > 1 or stock > 1:
		l.append({"t": "Stockwerke auf einmal", "k": "n", "zahl": stock, "min": 1, "max": maxi(1, mini(n, Schacht.HOCH_MAX))})
	return l


func einstellung() -> Dictionary:
	return {"r": soll, "n": stock} if soll != 0 or stock != 1 else {}


func ohne_einstellung() -> Dictionary:
	return {"r": 0, "n": 1}


func einstellen(d: Dictionary) -> Dictionary:
	soll = clampi(int(d.get("r", soll)), 0, 2)
	stock = Schacht_stock(world, type, pos, dir, clampi(int(d.get("n", stock)), 1, Schacht.HOCH_MAX), oben_l)
	_anschluesse()
	world.belts_dirty = true
	return {}


## Höchste freie Zahl von Stockwerken bis n
static func Schacht_stock(w, t: String, p: Vector2i, d: int, n: int, eigen: Array) -> int:
	var l := Schacht.kacheln(w, p, n)
	var r := 0
	for q in l:
		if not q in eigen and w._oben_error(t, q, d) != "":
			break
		r += 1
	return maxi(r, 1)


func save_state() -> Dictionary:
	var d := super.save_state()
	d["r"] = soll
	d["n"] = stock
	d["auf"] = auf
	return d


func load_state(d: Dictionary) -> void:
	super.load_state(d)
	ein = 0
	aus = 0
	soll = clampi(int(d.get("r", 0)), 0, 2)
	stock = clampi(int(d.get("n", 1)), 1, Schacht.HOCH_MAX)
	auf = bool(d.get("auf", true))
	_anschluesse()

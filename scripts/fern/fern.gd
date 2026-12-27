extends RefCounted
## Fernverkehr: Züge der Magnetbahn, selbstfahrende LKW und Frachtdrohnen mit Fahrplan.
## Läuft bei allen Mitspielern gleich mit; der Server gleicht die Fahrzeuge einmal je Sekunde ab und sucht die Wege der LKW.

const Gleis := preload("res://scripts/fern/gleis.gd")
const Sucher := preload("res://scripts/fern/sucher.gd")
const ART := {"rail_station": "zug", "truck_station": "lkw", "drone_port": "drohne"}
const ITEM := {"zug": "rail_train", "lkw": "truck", "drohne": "cargo_drone"}
const STATION := {"zug": "rail_station", "lkw": "truck_station", "drohne": "drone_port"}
const WORT := {"zug": "Zug", "lkw": "LKW", "drohne": "Drohne"}
const CAP := {"zug": 800, "lkw": 400, "drohne": 200}         # je Wagen bzw. Fahrzeug
const LADEN := {"zug": 160.0, "lkw": 60.0, "drohne": 50.0}   # Teile je Sekunde
const WAGEN_MAX := 6
const LOK := 3.3                # Länge der Lok in Kacheln
const WAGEN := 3.1
const WARTEN := [["bis voll oder leer", 0.0], ["höchstens 30 s", 30.0], ["höchstens 2 min", 120.0], ["nur 5 s", 5.0]]

const BREMSE := 3.2
const SCHUB := 2.6
const V_ZUG := 14.0
const V_LKW := 6.5
const V_DROHNE := 16.0
const FLUGHOEHE := 13.0

var world = null
var gleis = null
var sucher = null
var fz: Array = []
var _id := 1
var _zahl := {}                 # Station-/Fahrzeugart -> Nummern für Namen
var _rail_rev := -1
var res := {}                   # belegte Gleisabschnitte -> Fahrzeugnummer
var neue: Array = []            # Ereignisse für Töne: [Art, Ort]


func setup(w) -> void:
	world = w
	gleis = Gleis.new()
	gleis.world = w
	sucher = Sucher.new()
	sucher.world = w


func leeren() -> void:
	fz = []
	_id = 1
	_zahl = {}
	res = {}
	if sucher != null:
		sucher.leeren()


func neuer_name(type: String) -> String:
	_zahl[type] = int(_zahl.get(type, 0)) + 1
	return "%s %d" % [{"rail_station": "Bahnhof", "truck_station": "LKW-Station", "drone_port": "Drohnenhafen", "zug": "Zug", "lkw": "LKW", "drohne": "Drohne"}.get(type, type), _zahl[type]]


func finde(id: int) -> Dictionary:
	for f in fz:
		if f["id"] == id:
			return f
	return {}


func station(p: Vector2i):
	var b = world.building_at(p)
	return b if b != null and b.pos == p and ART.has(b.type) else null


func stationen(art: String) -> Array:
	return world.fernorte.filter(func(b): return ART[b.type] == art)


func cap(f: Dictionary) -> int:
	return CAP[f["art"]] * (int(f["wagen"]) if f["art"] == "zug" else 1)


static func summe(f: Dictionary) -> int:
	var n := 0
	for k in f["cargo"]:
		n += int(f["cargo"][k])
	return n


## Ort eines Fahrzeugs in Kacheln
func ort(f: Dictionary) -> Vector2:
	if f["art"] != "zug":
		return f["p"]
	var a := zug_punkt(f, 0.0)
	return Vector2(a[0].x, a[0].z) if a.size() == 2 else Vector2(f["pf"][-1])


func laenge(f: Dictionary) -> float:
	return LOK + WAGEN * int(f["wagen"])


# ---------------------------------------------------------------- Bedienen
## Fahrzeug an einer Station einsetzen; gibt einen Fehlertext zurück
func einsetzen(st) -> String:
	var art: String = ART[st.type]
	if art == "zug":
		if st.mates().is_empty():
			return "Erst ein Gleis anschließen: Bahnstützen vor oder hinter den Bahnhof bauen"
		for f in fz:
			if f["art"] == "zug" and f["pf"].size() > 0 and f["z"] == "steht" and f["pf"][-1] == st.pos:
				return "Im Bahnhof steht schon ein Zug"
	var f := {"id": _id, "art": art, "name": neuer_name(art), "plan": [{"s": st.pos, "w": 0}], "i": 0, "z": "steht", "t": 0.0, "an": true, "cargo": {}, "wagen": 1 if art == "zug" else 0, "v": 0.0, "txt": ""}
	_id += 1
	match art:
		"zug": _aufgleisen(f, st)
		_:
			f["p"] = _andock(st)
			f["r"] = Vector2(st.dir_vec()).angle()
			f["w"] = []
			f["s"] = 0.0
			f["ort"] = st.pos
	fz.append(f)
	return ""


func _aufgleisen(f: Dictionary, st) -> void:
	var m = st.mates()[0]
	for q in st.mates():
		if st.seite(q) < 0:
			m = q
	f["pf"] = [m.pos, st.pos]
	f["j"] = 1
	f["vor"] = 1
	f["s"] = _halt(st)
	f["v"] = 0.0
	f["z"] = "steht"
	f["t"] = 0.0


func entfernen(id: int) -> Dictionary:
	var f := finde(id)
	if f.is_empty():
		return {}
	fz.erase(f)
	for k in res.keys():
		if res[k] == id:
			res.erase(k)
	var d: Dictionary = f["cargo"].duplicate()
	d[ITEM[f["art"]]] = 1
	if int(f["wagen"]) > 1:
		d["rail_wagon"] = int(f["wagen"]) - 1
	return d


func wagen(id: int, n: int) -> Dictionary:
	var f := finde(id)
	if f.is_empty() or f["art"] != "zug" or int(f["wagen"]) + n < 1 or int(f["wagen"]) + n > WAGEN_MAX:
		return {"rail_wagon": 1} if n > 0 else {}
	f["wagen"] = int(f["wagen"]) + n
	var out := {}
	if n < 0:
		out["rail_wagon"] = 1
		# was nicht mehr hineinpasst, fällt heraus
		var zu_viel := summe(f) - cap(f)
		for k in f["cargo"].keys():
			var q := mini(zu_viel, int(f["cargo"][k]))
			if q > 0:
				f["cargo"][k] = int(f["cargo"][k]) - q
				if f["cargo"][k] <= 0:
					f["cargo"].erase(k)
				out[k] = q
				zu_viel -= q
	return out


func aendern(id: int, d: Dictionary) -> void:
	var f := finde(id)
	if f.is_empty():
		return
	if d.has("name") and str(d["name"]).strip_edges() != "":
		f["name"] = str(d["name"]).strip_edges().left(28)
	if d.has("an"):
		f["an"] = bool(d["an"])
	if d.has("plan"):
		var ziel: Vector2i = f["plan"][f["i"]]["s"] if not f["plan"].is_empty() else Vector2i.MAX
		var l := []
		for e in d["plan"]:
			var p := Vector2i(int(e[0]), int(e[1]))
			var st = station(p)
			if st != null and ART[st.type] == f["art"] and l.size() < 20:
				l.append({"s": p, "w": clampi(int(e[2]), 0, WARTEN.size() - 1)})
		f["plan"] = l
		f["i"] = 0
		for k in l.size():
			if l[k]["s"] == ziel:
				f["i"] = k
				break
		if f["z"] != "steht" and (l.is_empty() or l[f["i"]]["s"] != ziel) and not l.is_empty():
			f["neu"] = true          # unterwegs umplanen


# ---------------------------------------------------------------- Ablauf
func simulate(dt: float) -> void:
	if world.rail_rev != _rail_rev:
		_rail_rev = world.rail_rev
		_gleise_pruefen()
	if fz.is_empty():
		return
	_belegen()
	for f in fz:
		f["t"] = float(f["t"]) + dt
		for e in f["plan"]:
			var st = station(e["s"])
			if st != null and f["an"] and f["plan"].size() > 1:
				st.aktiv = 1.5
		_plan_putzen(f)
		if f["z"] == "steht":
			_im_halt(f, dt)
		match f["art"]:
			"zug": _zug(f, dt)
			"lkw": _lkw(f, dt)
			"drohne": _drohne(f, dt)
	if not Net.is_client():
		sucher.arbeiten(0.004)


## abgerissene Stationen aus dem Fahrplan nehmen
func _plan_putzen(f: Dictionary) -> void:
	var l: Array = f["plan"]
	for k in range(l.size() - 1, -1, -1):
		if station(l[k]["s"]) == null:
			l.remove_at(k)
			if int(f["i"]) > k or int(f["i"]) >= l.size():
				f["i"] = maxi(0, int(f["i"]) - 1)
			if f["z"] != "steht":
				f["neu"] = true


func hier(f: Dictionary):
	return station(f["pf"][-1] if f["art"] == "zug" else f["ort"])


## Beladen, entladen und auf das Abfahren warten
func _im_halt(f: Dictionary, dt: float) -> void:
	var st = hier(f)
	if st == null:
		f["txt"] = "Station fehlt"
		return
	var n := summe(f)
	var max_n := cap(f)
	var voll := false
	var k: float = st.kraft()
	if k > 0.05:
		f["rest"] = float(f.get("rest", 0.0)) + LADEN[f["art"]] * k * dt
		var m := int(f["rest"])
		f["rest"] -= m
		if st.beladen:
			for i in st.store.keys():
				var q: int = st.raus(i, mini(m, max_n - n))
				if q > 0:
					f["cargo"][i] = int(f["cargo"].get(i, 0)) + q
					n += q
					m -= q
				if m <= 0 or n >= max_n:
					break
			voll = n >= max_n
		else:
			for i in f["cargo"].keys():
				var q: int = st.rein(i, mini(m, int(f["cargo"][i])))
				if q > 0:
					f["cargo"][i] = int(f["cargo"][i]) - q
					if f["cargo"][i] <= 0:
						f["cargo"].erase(i)
					n -= q
					m -= q
				if m <= 0:
					break
			voll = n <= 0
	f["txt"] = ("Kein Strom in %s" % st.name_) if k <= 0.05 else ("%s in %s" % ["Wird beladen" if st.beladen else "Wird entladen", st.name_])
	if not f["an"]:
		f["txt"] = "Angehalten in %s" % st.name_
		return
	if f["plan"].size() < 2:
		f["txt"] = "Wartet in %s – es fehlt ein zweiter Halt im Fahrplan" % st.name_
		return
	# steht das Fahrzeug an einer Station, die gar nicht dran ist, fährt es gleich weiter
	var dran: Dictionary = f["plan"][f["i"]]
	if dran["s"] == st.pos:
		var frist: float = WARTEN[dran["w"]][1]
		if not (voll and float(f["t"]) > 1.0) and (frist <= 0.0 or float(f["t"]) < frist):
			return
		var ni: int = (int(f["i"]) + 1) % f["plan"].size()
		if f["plan"][ni]["s"] == st.pos:
			f["i"] = ni
			f["t"] = 0.0
			return
		if not _losfahren(f, f["plan"][ni]["s"]):
			return
		f["i"] = ni
	elif not _losfahren(f, dran["s"]):
		return
	f["z"] = "faehrt"
	f["t"] = 0.0
	neue.append(["los_" + f["art"], st.center_px()])


func _losfahren(f: Dictionary, ziel: Vector2i) -> bool:
	if f["art"] == "zug":
		var w: Array = gleis.weg(f["pf"][-2], f["pf"][-1], ziel)
		if w.is_empty():
			f["txt"] = "Kein Gleis nach %s – am Ende einer Strecke muss ein Bahnhof mit Wendeschleife stehen" % station(ziel).name_
			return false
		f["pf"].append_array(w)
		return true
	if f["art"] == "drohne":
		f["von"] = f["p"]
		f["zu"] = _andock(station(ziel))
		f["s"] = 0.0
		f["ziel"] = ziel
		return true
	# LKW: der Server sucht den Weg und gibt ihn allen bekannt
	f["ziel"] = ziel
	if not Net.is_client():
		var w = sucher.weg(f["ort"], ziel)
		if w == null:
			f["txt"] = "Sucht einen Weg nach %s …" % station(ziel).name_
			return false
		if w.is_empty():
			f["txt"] = "Kein fahrbarer Weg nach %s (Wasser, Berge, Gebäude oder unerforschtes Gebiet)" % station(ziel).name_
			return false
		if f.get("weg_fuer", []) != [f["ort"], ziel, sucher.stand]:
			Net.server_event("fern_weg", [f["id"], f["ort"].x, f["ort"].y, ziel.x, ziel.y, w, sucher.stand])
	return f.get("w", []).size() > 1 and f.get("weg_fuer", []).size() == 3 and f["weg_fuer"][0] == f["ort"] and f["weg_fuer"][1] == ziel


## Ereignis vom Server: der gefundene Weg eines LKW
func weg_setzen(p: Array) -> void:
	var f := finde(int(p[0]))
	if f.is_empty() or f["art"] != "lkw":
		return
	f["w"] = p[5]
	f["weg_fuer"] = [Vector2i(int(p[1]), int(p[2])), Vector2i(int(p[3]), int(p[4])), int(p[6])]
	f["s"] = 0.0


func _angekommen(f: Dictionary, st) -> void:
	f["z"] = "steht"
	f["t"] = 0.0
	f["v"] = 0.0
	f["neu"] = false
	neue.append(["an_" + f["art"], st.center_px()])


# ---------------------------------------------------------------- Züge
## Haltepunkt der Spitze im Bahnhof
static func _halt(st) -> float:
	return Gleis.halb(st) * 2.0 - 0.4


## Stück j des Wegs: gerade Zahl = Strecke, ungerade = Knoten
func stueck(f: Dictionary, j: int) -> Dictionary:
	var pf: Array = f["pf"]
	var e := j / 2
	if j < 0 or e + 1 >= pf.size():
		return {}
	var a = gleis.b(pf[e])
	var n = gleis.b(pf[e + 1])
	if a == null or n == null:
		return {}
	if j % 2 == 0:
		return gleis.strecke(a, n)
	return gleis.durch(a, n, gleis.b(pf[e + 2]) if e + 2 < pf.size() else null)


func _res(f: Dictionary, j: int) -> Variant:
	var pf: Array = f["pf"]
	var e := j / 2
	if j % 2 == 0:
		return [pf[e], pf[e + 1]]
	var n = gleis.b(pf[e + 1])
	if n == null:
		return null
	if n.station():
		return [pf[e + 1]] if Gleis.wendet(n) else [pf[e + 1], pf[e], 0]
	return [pf[e + 1]] if Gleis.ist_weiche(n) else null


## erstes Stück, auf dem noch ein Teil des Zugs steht
func _ende(f: Dictionary) -> int:
	var rest := laenge(f) - float(f["s"])
	var j := int(f["j"])
	while rest > 0.0 and j > 0:
		j -= 1
		rest -= float(stueck(f, j).get("len", 0.0))
	return j


func _belegen() -> void:
	res = {}
	for f in fz:
		if f["art"] != "zug" or f["z"] == "kaputt":
			continue
		for j in range(_ende(f), int(f["vor"]) + 1):
			var k = _res(f, j)
			if k != null and not res.has(k):
				res[k] = f["id"]


func _zug(f: Dictionary, dt: float) -> void:
	if f["z"] == "kaputt":
		_bergen(f, dt)
		return
	if f["z"] == "steht":
		return
	var pf: Array = f["pf"]
	var letzt := pf.size() * 2 - 3
	var j := int(f["j"])
	if f.get("neu", false):
		f["neu"] = false
		_umplanen(f)
		letzt = pf.size() * 2 - 3
	# Strecke voraus reservieren, so weit der Bremsweg reicht
	var v := float(f["v"])
	var weit := v * v / (2.0 * BREMSE) + 7.0
	var kraft := _bahnstrom(f)
	var vmax := V_ZUG * (kraft if kraft > 0.12 else 0.12)
	var st0 := stueck(f, j)
	if st0.is_empty():
		f["z"] = "kaputt"
		f["t"] = 0.0
		return
	var frei: float = float(st0["len"]) - float(f["s"])
	if j == letzt:
		frei = _halt(gleis.b(pf[-1])) - float(f["s"])
	var grenze := sqrt(2.0 * BREMSE * maxf(0.0, frei))
	vmax = minf(vmax, float(st0["vm"]) if j < letzt else V_ZUG)
	var q := j + 1
	while q <= letzt:
		if q > int(f["vor"]):
			if frei > weit:
				break
			var k = _res(f, q)
			if k != null and int(res.get(k, f["id"])) != f["id"]:
				f["wartet"] = true
				break
			# in eine Weiche nur, wenn auch die Strecke dahinter frei ist
			if k != null and q % 2 == 1 and q + 1 <= letzt and k.size() == 1 and not gleis.b(pf[q / 2 + 1]).station():
				if int(res.get(_res(f, q + 1), f["id"])) != f["id"]:
					f["wartet"] = true
					break
			if k != null:
				res[k] = f["id"]
			f["vor"] = q
		f["wartet"] = false
		var sq := stueck(f, q)
		if sq.is_empty():
			break
		if q < letzt:
			var vq := float(sq["vm"])
			vmax = minf(vmax, sqrt(vq * vq + 2.0 * BREMSE * maxf(0.0, frei)))
			frei += float(sq["len"])
		else:
			frei += _halt(gleis.b(pf[-1]))
		q += 1
	grenze = sqrt(2.0 * BREMSE * maxf(0.0, frei - (0.0 if int(f["vor"]) >= letzt else 0.6)))
	v = minf(move_toward(v, vmax, SCHUB * dt) if v < vmax else maxf(vmax, v - BREMSE * dt), grenze)
	f["v"] = v
	f["s"] = float(f["s"]) + v * dt
	while int(f["j"]) < letzt:
		var l := float(stueck(f, int(f["j"])).get("len", 0.0))
		if float(f["s"]) < l:
			break
		f["s"] = float(f["s"]) - l
		f["j"] = int(f["j"]) + 1
	f["txt"] = ("Wartet auf freie Strecke nach %s" if f.get("wartet", false) and v < 0.5 else "Unterwegs nach %s") % station_name(pf[-1])
	if kraft <= 0.12:
		f["txt"] += " (kein Bahnstrom – Notbetrieb)"
	if int(f["j"]) >= letzt and frei < 0.06:
		f["vor"] = letzt
		_angekommen(f, gleis.b(pf[-1]))
	# zurückliegende Knoten vergessen
	var e := _ende(f) / 2
	if e > 1:
		f["pf"] = pf.slice(e - 1)
		f["j"] = int(f["j"]) - (e - 1) * 2
		f["vor"] = int(f["vor"]) - (e - 1) * 2


func station_name(p: Vector2i) -> String:
	var st = station(p)
	return st.name_ if st != null else "?"


## Strom für den Fahrbalken: Mittel über die Bahnhöfe im Fahrplan
func _bahnstrom(f: Dictionary) -> float:
	var s := 0.0
	var n := 0
	for e in f["plan"]:
		var st = station(e["s"])
		if st != null:
			s += st.kraft()
			n += 1
	return s / n if n > 0 else 0.0


## Neues Ziel während der Fahrt: ab dem Ende der reservierten Strecke neu planen
func _umplanen(f: Dictionary) -> void:
	if f["plan"].is_empty():
		return
	var ziel: Vector2i = f["plan"][f["i"]]["s"]
	var pf: Array = f["pf"]
	var e := (maxi(int(f["vor"]), int(f["j"])) + 1) / 2
	e = clampi(e, 1, pf.size() - 1)
	var kopf: Array = pf.slice(0, e + 1)
	if kopf[-1] == ziel:
		f["pf"] = kopf
		return
	var w: Array = gleis.weg(kopf[-2], kopf[-1], ziel)
	if not w.is_empty():
		f["pf"] = kopf + w


## Gleise haben sich geändert: Wege aller Züge prüfen
func _gleise_pruefen() -> void:
	for f in fz:
		if f["art"] != "zug" or f["z"] == "kaputt":
			continue
		var pf: Array = f["pf"]
		var gut := pf.size()
		for i in range(1, pf.size()):
			var a = gleis.b(pf[i - 1])
			var n = gleis.b(pf[i])
			if a == null or n == null or not n in a.mates():
				gut = i
				break
		if gut >= pf.size():
			continue
		if gut >= 2 and (int(f["j"]) + 1) / 2 < gut and int(f["vor"]) <= (gut - 1) * 2:
			# Bruch liegt voraus: von dort anders weiter
			f["pf"] = pf.slice(0, gut)
			_umplanen(f)
			if not f["plan"].is_empty() and f["pf"][-1] == f["plan"][f["i"]]["s"]:
				continue
		f["z"] = "kaputt"
		f["t"] = 0.0


## Gleis unter dem Zug verschwunden: nach ein paar Sekunden im nächsten freien Bahnhof des Fahrplans aufgleisen
func _bergen(f: Dictionary, _dt: float) -> void:
	f["txt"] = "Gleis unterbrochen – wird geborgen"
	f["v"] = 0.0
	if float(f["t"]) < 4.0:
		return
	f["t"] = 3.0
	for k in f["plan"].size():
		var i: int = (int(f["i"]) + k) % f["plan"].size()
		var st = station(f["plan"][i]["s"])
		if st == null or st.mates().is_empty():
			continue
		var besetzt := false
		for g in fz:
			besetzt = besetzt or (g != f and g["art"] == "zug" and g["z"] != "kaputt" and g["pf"].has(st.pos))
		if not besetzt:
			f["i"] = i
			_aufgleisen(f, st)
			return


## Lage eines Punkts d Kacheln hinter der Zugspitze: [Ort, Richtung]
func zug_punkt(f: Dictionary, d: float) -> Array:
	var j := int(f["j"])
	var s := float(f["s"]) - d
	var st := stueck(f, j)
	while s < 0.0 and j > 0:
		j -= 1
		st = stueck(f, j)
		s += float(st.get("len", 0.0))
	if st.is_empty():
		return []
	if st["p"].size() < 2 and j > 0:
		st = stueck(f, j - 1)
		s = float(st.get("len", 0.0))
		if st.is_empty():
			return []
	if s < 0.0:
		var a := Gleis.bei(st, 0.0)
		return [a[0] + a[1] * s, a[1]]
	return Gleis.bei(st, s)


# ---------------------------------------------------------------- LKW
## Haltepunkt vor einer Station (Kachelkoordinaten)
func _andock(st) -> Vector2:
	if st.type == "drone_port":
		return st.center()
	return st.center() + Vector2(st.dir_vec()) * (Gleis.halb(st) + 1.7)


## Punkt und Richtung auf dem Weg eines LKW
static func weg_bei(w: Array, s: float) -> Array:
	for i in range(0, w.size() - 3, 2):
		var a := Vector2(w[i], w[i + 1])
		var b := Vector2(w[i + 2], w[i + 3])
		var d := a.distance_to(b)
		if s <= d or i + 4 >= w.size():
			var t := (b - a) / maxf(d, 0.001)
			return [a + t * minf(s, d), t]
		s -= d
	return [Vector2(w[0], w[1]), Vector2.RIGHT] if w.size() >= 2 else [Vector2.ZERO, Vector2.RIGHT]


static func weg_laenge(w: Array) -> float:
	var l := 0.0
	for i in range(0, w.size() - 3, 2):
		l += Vector2(w[i], w[i + 1]).distance_to(Vector2(w[i + 2], w[i + 3]))
	return l


func _lkw(f: Dictionary, dt: float) -> void:
	if f["z"] == "steht":
		return
	if f["z"] == "sucht":
		# unterwegs neu planen: zurück zur letzten Station gerechnet
		f["txt"] = "Der Weg ist versperrt – sucht einen anderen"
		if not Net.is_client() and float(f["t"]) > 1.0:
			f["t"] = 0.0
			var w = sucher.weg_ab(Vector2i(Vector2(f["p"]).floor()), f["ziel"], f["id"])
			if w != null and not w.is_empty():
				Net.server_event("fern_weg", [f["id"], f["ort"].x, f["ort"].y, f["ziel"].x, f["ziel"].y, w, sucher.stand])
				f["z"] = "faehrt"
		return
	if f.get("neu", false) and not f["plan"].is_empty():
		f["neu"] = false
		f["ziel"] = f["plan"][f["i"]]["s"]
		f["z"] = "sucht"
		f["t"] = 9.0
		return
	var w: Array = f["w"]
	var lng := weg_laenge(w)
	var rest := lng - float(f["s"])
	var soll := minf(V_LKW, sqrt(2.0 * 3.0 * maxf(rest, 0.0)) + 0.15)
	# Abstand halten zu anderen, die in dieselbe Richtung fahren oder am Halt stehen
	var hier_ := weg_bei(w, float(f["s"]))
	var p: Vector2 = hier_[0]
	var r: Vector2 = hier_[1]
	for g in fz:
		if g != f and g["art"] == "lkw":
			var d: Vector2 = Vector2(g["p"]) - p
			if d.length() < 5.0 and d.dot(r) > 0.3 and absf(d.cross(r)) < 1.2 and (Vector2.from_angle(g["r"]).dot(r) > 0.2 and g["z"] == "faehrt" or g["z"] == "steht"):
				if not (d.length() < 1.0 and int(g["id"]) > int(f["id"])):
					soll = minf(soll, maxf(0.0, (d.length() - 3.4) * 2.0))
	f["v"] = move_toward(float(f["v"]), soll, (3.5 if soll < float(f["v"]) else 2.0) * dt)
	f["s"] = float(f["s"]) + float(f["v"]) * dt
	var q := weg_bei(w, float(f["s"]))
	f["p"] = q[0]
	f["r"] = (q[1] as Vector2).angle()
	f["txt"] = ("Wartet vor %s" if float(f["v"]) < 0.3 and rest < 14.0 else "Unterwegs nach %s") % station_name(f["ziel"])
	# Weg voraus frei? Bäume am Weg fallen
	var kachel := Vector2i((q[0] as Vector2).floor())
	if kachel != f.get("k", Vector2i.MAX):
		f["k"] = kachel
		if Data.deco_fest(world.deco_at(kachel)) or Data.deco_is_busch(world.deco_at(kachel)):
			world.remove_deco(kachel)
		if not Net.is_client() and rest > 3.0:
			var vk := Vector2i((weg_bei(w, float(f["s"]) + 2.5)[0] as Vector2).floor())
			if not sucher.passierbar(vk):
				sucher.vergiss()
				f["z"] = "sucht"
				f["t"] = 9.0
				f["v"] = 0.0
				return
	if rest <= 0.1:
		var st = station(f["ziel"])
		f["ort"] = f["ziel"]
		if st != null:
			_angekommen(f, st)


# ---------------------------------------------------------------- Drohnen
func _drohne(f: Dictionary, dt: float) -> void:
	if f["z"] == "steht":
		f["h"] = maxf(0.0, float(f.get("h", 0.0)) - 5.0 * dt)
		return
	if f.get("neu", false) and not f["plan"].is_empty():
		f["neu"] = false
		f["ziel"] = f["plan"][f["i"]]["s"]
		f["von"] = f["p"]
		f["zu"] = _andock(station(f["ziel"]))
		f["s"] = 0.0
	var a: Vector2 = f["von"]
	var z: Vector2 = f["zu"]
	var lng := a.distance_to(z)
	var rest := lng - float(f["s"])
	var h := float(f.get("h", 0.0))
	# warten, bis der Platz frei ist
	var reihe := 0
	for g in fz:
		if g != f and g["art"] == "drohne" and (g["z"] == "steht" and g.get("ort") == f["ziel"] or g["z"] == "faehrt" and g.get("ziel") == f["ziel"] and Vector2(g["p"]).distance_to(z) < 6.0 and int(g["id"]) < int(f["id"])):
			reihe += 1
	f["txt"] = ("Kreist über %s" if reihe > 0 and rest < 6.0 else "Unterwegs nach %s") % station_name(f["ziel"])
	var soll_h := FLUGHOEHE
	var soll_v := 0.0
	if h > FLUGHOEHE * 0.35 or rest < 1.0:
		soll_v = minf(V_DROHNE * (1.0 + world.bonus("drohnen")), sqrt(2.0 * 5.0 * maxf(0.0, rest - (5.0 if reihe > 0 else 0.0))) + 0.1)
	if rest < 0.3 and reihe == 0:
		soll_h = 0.0
	f["v"] = move_toward(float(f["v"]), soll_v, 6.0 * dt) if soll_v > float(f["v"]) else soll_v
	f["s"] = minf(lng, float(f["s"]) + float(f["v"]) * dt)
	f["h"] = move_toward(h, soll_h, (5.5 if soll_h > h else 4.5) * dt)
	f["p"] = a.lerp(z, float(f["s"]) / lng if lng > 0.01 else 1.0)
	if lng > 0.5:
		f["r"] = (z - a).angle()
	if rest < 0.3 and float(f["h"]) <= 0.05:
		f["ort"] = f["ziel"]
		var st = station(f["ziel"])
		if st != null:
			_angekommen(f, st)


# ---------------------------------------------------------------- Speichern und Abgleich
const FELDER := ["id", "art", "name", "i", "z", "t", "an", "cargo", "wagen", "v", "s", "j", "vor", "r", "h"]
const KACHELN := ["ort", "ziel"]
const PUNKTE := ["p", "von", "zu"]


func _packe(f: Dictionary, mit_weg: bool) -> Dictionary:
	var d := {}
	for k in FELDER:
		if f.has(k):
			d[k] = snappedf(f[k], 0.001) if f[k] is float else (f[k].duplicate() if f[k] is Dictionary else f[k])
	for k in KACHELN + PUNKTE:
		if f.has(k):
			d[k] = [f[k].x, f[k].y]
	d["plan"] = f["plan"].map(func(e): return [e["s"].x, e["s"].y, e["w"]])
	if f.has("pf"):
		d["pf"] = f["pf"].map(func(q): return [q.x, q.y])
	if f.get("neu", false):
		d["neu"] = true
	if mit_weg and f.has("w"):
		d["w"] = f["w"].map(func(x): return snappedf(x, 0.01))
	return d


func _entpacke(d: Dictionary) -> Dictionary:
	var f := {"neu": bool(d.get("neu", false)), "txt": ""}
	for k in FELDER:
		if d.has(k):
			f[k] = d[k]
	for k in ["id", "i", "wagen", "j", "vor"]:
		if f.has(k):
			f[k] = int(f[k])
	var c := {}
	for k in f["cargo"]:
		c[str(k)] = int(f["cargo"][k])
	f["cargo"] = c
	for k in KACHELN:
		if d.has(k):
			f[k] = Vector2i(int(d[k][0]), int(d[k][1]))
	for k in PUNKTE:
		if d.has(k):
			f[k] = Vector2(d[k][0], d[k][1])
	f["plan"] = d["plan"].map(func(e): return {"s": Vector2i(int(e[0]), int(e[1])), "w": int(e[2])})
	if d.has("pf"):
		f["pf"] = d["pf"].map(func(q): return Vector2i(int(q[0]), int(q[1])))
	if d.has("w"):
		f["w"] = d["w"].map(func(x): return float(x))
	return f


func to_dict() -> Dictionary:
	return {"fz": fz.map(func(f): return _packe(f, true)), "id": _id, "zahl": _zahl}


func from_dict(d: Dictionary) -> void:
	fz = d.get("fz", []).map(func(f): return _entpacke(f))
	_id = int(d.get("id", 1))
	_zahl = {}
	for k in d.get("zahl", {}):
		_zahl[str(k)] = int(d["zahl"][k])
	for f in fz:
		if f["art"] == "lkw":
			f["weg_fuer"] = []
			if f["z"] == "sucht":
				f["t"] = 9.0
	_rail_rev = -1


## kurzer Stand für die Mitspieler (ohne die Wege der LKW, die kommen als Ereignis)
func packen() -> Array:
	return [fz.map(func(f): return _packe(f, false)), _id, _zahl]


func entpacken(a: Array) -> void:
	var alt := {}
	for f in fz:
		alt[f["id"]] = f
	var l := []
	for d in a[0]:
		var f := _entpacke(d)
		var o: Dictionary = alt.get(f["id"], {})
		if not o.is_empty():
			for k in ["w", "weg_fuer", "k", "txt", "rest"]:
				if o.has(k):
					f[k] = o[k]
			# kleine Abweichungen sanft ausgleichen
			if o["z"] == f["z"] and f.get("j", 0) == o.get("j", 0) and f.get("pf", []) == o.get("pf", []) and absf(float(f["s"]) - float(o["s"])) < 2.0:
				f["s"] = lerpf(float(o["s"]), float(f["s"]), 0.35)
		if f["art"] == "lkw" and not f.has("w"):
			f["w"] = [f["p"].x, f["p"].y, f["p"].x + 0.01, f["p"].y]
		l.append(f)
	fz = l
	_id = a[1]
	_zahl = a[2]

extends RefCounted
## Spielmodus „Neue Heimat“: Bewohner, Versorgung, Schiffe von der Erde und wie bewohnbar der Planet schon ist.
## Gibt es nur in Welten mit opts["spiel"] == "heimat" (world.heimat, sonst null). Rechnet auf jedem Rechner mit,
## der Server gleicht im Schnappschuss ab (packen). Figuren und Schiffe zeichnet heimat_view.gd.

const D := preload("res://scripts/heimat/daten.gd")
const T := 32.0
## Ablauf eines Besuchs in Sekunden
const ANFLUG := 75.0             # vom Ruf bis zum Aufsetzen
const SICHTBAR := 16.0           # so lange vor dem Aufsetzen erscheint das Schiff am Himmel
const RAUS := 2.4                # je Mensch, der aussteigt
const ABFLUG := 14.0
const WARTET := 12.0             # nach dem letzten Aussteigenden bis zum Abflug
const LITER := 12.0              # Wasser je Mensch und Tag
const TAGE_VORRAT := 2.0         # so viele Tage müssen Essen und Wasser für alle reichen, bevor ein Schiff kommt

var world = null
var siedler: Array = []          # {"id", "name", "w", "haus": Vector2i oder null, "seit": Weltzeit}
var nr := 0                      # bisher vergebene Kennungen
var welle := 0                   # so viele Schiffe sind schon gelandet
var schiff := {}                 # {"z": anflug | steht | abflug, "t", "ort": Vector2i des Landeplatzes, "n", "raus"}
var werte := {"luft": 0.0, "wasser": 0.0, "boden": 0.0, "wetter": 0.0, "leben": 0.0}      # je 0 … 1, zusammen die fehlenden 5 %
var satt := 1.0                  # 0 … 1, sinkt ohne Essen
var nass := 1.0                  # dasselbe für Wasser
var stimmung := 1.0
var rev := 0                     # zählt hoch, wenn Leute kommen oder umziehen
var _hunger := 0.0               # angefangene Mahlzeit
var _sek := 0.0
var _bonus := 0.0


func setup(w) -> void:
	world = w


# ---------------------------------------------------------------- Zahlen
func prozent() -> float:
	var s := 95.0
	for k in werte:
		s += float(werte[k])
	return s


func depots() -> Array:
	return world.buildings.filter(func(b): return b.type == "supply_depot")


func haeuser() -> Array:
	return world.buildings.filter(func(b): return D.BETTEN.has(b.type))


func betten() -> int:
	return haeuser().reduce(func(a, b): return a + int(D.BETTEN[b.type]), 0)


func rationen() -> int:
	return depots().reduce(func(a, b): return a + b.rationen, 0)


func wasser() -> float:
	return depots().reduce(func(a, b): return a + b.liter(), 0.0)


func naechstes() -> Dictionary:
	return D.SCHIFFE[welle] if welle < D.SCHIFFE.size() else {}


## Was das nächste Schiff verlangt: [[Text, erfüllt?, ist, soll], …]
func bedingungen() -> Array:
	var n := naechstes()
	if n.is_empty():
		return []
	var leute: int = siedler.size() + int(n["n"])
	var essen := ceili(leute * TAGE_VORRAT)
	var trinken := leute * LITER * TAGE_VORRAT
	var bett := betten()
	var ohne: int = haeuser().filter(func(b): return b.power_sat < 0.5).size()
	return [
		["Betten", bett >= leute, bett, leute],
		["Nahrungsrationen im Depot", rationen() >= essen, rationen(), essen],
		["Trinkwasser im Depot", wasser() >= trinken, int(wasser()), int(trinken)],
		["Wohnungen mit Strom", ohne == 0 and bett > 0, haeuser().size() - ohne, maxi(1, haeuser().size())],
	]


## Kann der Landeplatz b ein Schiff rufen? "" = ja
func hindernis(b) -> String:
	if not schiff.is_empty():
		return "Es ist schon ein Schiff unterwegs"
	if naechstes().is_empty():
		return "Im Moment ist kein weiteres Schiff unterwegs"
	if b == null or b.power_sat < 0.3:
		return "Der Landeplatz braucht Strom"
	for e in bedingungen():
		if not e[1]:
			return "Es fehlt noch: %s (%d von %d)" % [e[0], e[2], e[3]]
	return ""


func rufen(p: Vector2i) -> String:
	var b = world.building_at(p)
	if b == null or b.type != "landing_site":
		return "Hier ist kein Landeplatz"
	var h := hindernis(b)
	if h != "":
		return h
	schiff = {"z": "anflug", "t": 0.0, "ort": b.pos, "n": int(naechstes()["n"]), "raus": 0}
	world.on_produced("h_ruf", 1)
	world.message.emit("Signal gesendet. Die %s ist unterwegs." % naechstes()["name"])
	return ""


## Tage, die der Vorrat noch reicht
func tage() -> float:
	return rationen() / float(siedler.size()) if not siedler.is_empty() else INF


# ---------------------------------------------------------------- Ablauf
func simulate(dt: float) -> void:
	_schiff(dt)
	_sek += dt
	if _sek < 1.0:
		return
	_sek -= 1.0
	_versorgen()
	_wohnen()
	_melden()
	var bo := snappedf(bonus(), 0.005)
	if bo != _bonus:
		_bonus = bo
		world._recalc_bonuses()


func _schiff(dt: float) -> void:
	if schiff.is_empty():
		return
	schiff["t"] += dt
	var t: float = schiff["t"]
	var b = world.building_at(schiff["ort"])
	var platz: bool = b != null and b.type == "landing_site"
	match schiff["z"]:
		"anflug":
			if not platz:
				schiff = {}
				world.message.emit("Der Landeplatz ist weg. Das Schiff bleibt im Orbit.")
			elif t >= ANFLUG:
				schiff["z"] = "steht"
				schiff["t"] = 0.0
		"steht":
			while int(schiff["raus"]) < int(schiff["n"]) and t >= 4.0 + int(schiff["raus"]) * RAUS:
				schiff["raus"] += 1
				_neuer()
			if t >= 4.0 + int(schiff["n"]) * RAUS + WARTET:
				schiff["z"] = "abflug"
				schiff["t"] = 0.0
				welle += 1
				world.message.emit("Die Fähre startet wieder. Bewohner: %d" % siedler.size())
		"abflug":
			if t >= ABFLUG:
				schiff = {}


func _neuer() -> void:
	nr += 1
	var g := RandomNumberGenerator.new()
	g.seed = hash([world.seed_value, nr])
	var w := g.randf() < 0.5
	var vor: Array = D.NAMEN_W if w else D.NAMEN_M
	siedler.append({"id": nr, "name": "%s %s" % [vor[g.randi() % vor.size()], D.NACHNAMEN[g.randi() % D.NACHNAMEN.size()]], "w": w, "haus": null, "seit": world.time})
	rev += 1
	_wohnen()
	if not Net.is_client():
		world.on_produced("h_siedler", 1)


## je Sekunde: essen und trinken, Stimmung
func _versorgen() -> void:
	var n := siedler.size()
	if n == 0:
		return
	var tag: float = n / float(world.DAY_LENGTH)
	var da := depots()
	_hunger += tag
	while _hunger >= 1.0:
		var gab := false
		for b in da:
			if b.rationen > 0:
				b.rationen -= 1
				gab = true
				break
		if not gab:
			_hunger = 1.0
			break
		_hunger -= 1.0
	satt = move_toward(satt, 0.0 if _hunger >= 1.0 else 1.0, 1.0 / 240.0 if _hunger >= 1.0 else 1.0 / 60.0)
	var durst := tag * LITER
	for b in da:
		durst -= b.trinken(durst)
		if durst <= 0.0001:
			break
	nass = move_toward(nass, 0.0 if durst > 0.0001 else 1.0, 1.0 / 180.0 if durst > 0.0001 else 1.0 / 60.0)
	var hell := 0
	for s in siedler:
		var h = haus_von(s)
		hell += int(h != null and h.power_sat >= 0.5)
	var ziel := 0.35 * satt + 0.35 * nass + 0.30 * float(hell) / n
	stimmung = move_toward(stimmung, ziel, 1.0 / 90.0)


func haus_von(s: Dictionary):
	if s["haus"] == null:
		return null
	var b = world.building_at(s["haus"])
	return b if b != null and D.BETTEN.has(b.type) and b.pos == s["haus"] else null


func bewohner(b) -> Array:
	return siedler.filter(func(s): return s["haus"] == b.pos)


## Wer kein Bett (mehr) hat, bekommt das nächste freie
func _wohnen() -> void:
	var frei := {}
	for b in haeuser():
		frei[b.pos] = int(D.BETTEN[b.type])
	for s in siedler:
		if s["haus"] != null:
			if int(frei.get(s["haus"], 0)) > 0:
				frei[s["haus"]] -= 1
			else:
				s["haus"] = null
				rev += 1
	for s in siedler:
		if s["haus"] != null:
			continue
		for p in frei:
			if frei[p] > 0:
				frei[p] -= 1
				s["haus"] = p
				rev += 1
				break


## Stände, an denen die Ziele hängen: Höchstwerte in world.produced
func _melden() -> void:
	if Net.is_client():
		return
	for e in [["h_betten", betten()], ["h_vorrat", rationen() if wasser() >= 50.0 else 0]]:
		if int(e[1]) > int(world.produced.get(e[0], 0)):
			world.produced[e[0]] = int(e[1])
			world._check_goals()


## Zufriedene Bewohner packen mit an: je Kopf 0,5 % schneller, höchstens 15 %
func bonus() -> float:
	return snappedf(minf(0.15, siedler.size() * 0.005) * clampf(stimmung * 1.6 - 0.6, 0.0, 1.0), 0.005)


## Ein Satz, der zur Lage passt
func satz(s: Dictionary, zufall: int) -> String:
	var h = haus_von(s)
	var lage := {"hunger": satt < 0.6, "durst": nass < 0.6, "obdach": h == null, "dunkel": h != null and h.power_sat < 0.5, "nacht": world.daylight() < 0.25, "regen": world.hz.weather in ["rain", "storm"], "": true}
	for k in ["hunger", "durst", "dunkel", "obdach"]:
		if lage[k]:
			return D.SAETZE.filter(func(e): return e[0] == k)[0][1]
	var l: Array = D.SAETZE.filter(func(e): return lage.get(e[0], false))
	return l[posmod(hash([s["id"], zufall]), l.size())][1]


# ---------------------------------------------------------------- Tagesablauf
const WEILE := 44.0              # so lange bleibt jemand bei einer Sache, in Sekunden
var _orte: Array = []            # [Gebäude, Gewicht]
var _orte_rev := -1


## Stelle vor einem Gebäude (Kacheln), quer = seitlich versetzt
func davor(b, ab := 0.7, quer := 0.0) -> Vector2:
	var d := Vector2(Data.DIRS[b.dir])
	return b.center_px() / T + d * (Vector2(b.size).dot(d.abs()) * 0.5 + ab) + d.orthogonal() * quer


func _orte_neu() -> void:
	_orte_rev = world.rev_bau()
	_orte = []
	var mitte := Vector2.ZERO
	var n := 0
	for b in haeuser():
		mitte += b.center_px() / T
		n += 1
	if n == 0:
		return
	mitte /= n
	for b in world.buildings:
		var c: Vector2 = b.center_px() / T
		if c.distance_to(mitte) > 42.0:
			continue
		var g := 0.0
		if b.type in ["supply_depot", "landing_site"]:
			g = 3.0
		elif b.type == "ship":
			g = 2.0
		elif D.BETTEN.has(b.type):
			g = 0.7
		elif b.size.x >= 2 and not Data.is_belt(b.type) and b.power_kw > 0.0:
			g = 0.8
		if g > 0.0:
			_orte.append([b, g])


## Was jemand gerade vorhat: {"haus": drin?, "ort": Vector2, "blick": Vector2}. Hängt nur an Weltzeit und Kennung,
## deshalb sieht jeder im Mehrspieler dieselben Leute an denselben Stellen.
func plan(s: Dictionary) -> Dictionary:
	var h = haus_von(s)
	var id: int = s["id"]
	var nacht: bool = Settings.day_night and world.daylight() < (0.10 if id % 6 == 0 else 0.35)
	if h != null and (nacht or world.hz.weather in ["sandstorm", "storm"] and world.hz.weather_k > 0.4):
		return {"haus": true, "ort": davor(h, 0.3), "blick": h.center_px() / T}
	if _orte_rev != world.rev_bau():
		_orte_neu()
	var takt := int(floor(world.time / WEILE + id * 0.381))
	var g := RandomNumberGenerator.new()
	g.seed = hash([id, takt, 77])
	var daheim: Vector2 = davor(h, 1.2) if h != null else (world.ship_ref.center_px() / T + Vector2(0, 5) if world.ship_ref != null else world.center())
	if g.randf() < 0.22 or _orte.is_empty():
		var w := g.randf() * TAU                   # ein paar Schritte ins Grüne
		var ort := daheim + Vector2(cos(w), sin(w)) * g.randf_range(3.0, 9.0)
		return {"haus": false, "ort": ort, "blick": ort + Vector2(cos(w), sin(w)) * 3.0}
	var summe := 0.0
	for e in _orte:
		summe += e[1]
	var z := g.randf() * summe
	for e in _orte:
		z -= e[1]
		if z <= 0.0:
			var b = e[0]
			var ort: Vector2 = davor(b, g.randf_range(0.7, 1.5), g.randf_range(-0.45, 0.45) * b.size.x)
			return {"haus": false, "ort": ort, "blick": b.center_px() / T}
	return {"haus": false, "ort": daheim, "blick": daheim + Vector2(1, 0)}


# ---------------------------------------------------------------- Speichern und Mehrspieler
func to_dict() -> Dictionary:
	return {"leute": siedler.map(func(s): return [s["id"], s["name"], int(s["w"]), [s["haus"].x, s["haus"].y] if s["haus"] != null else [], snappedf(s["seit"], 0.1)]),
		"nr": nr, "welle": welle, "werte": werte, "satt": snappedf(satt, 0.001), "nass": snappedf(nass, 0.001), "stimmung": snappedf(stimmung, 0.001), "hunger": snappedf(_hunger, 0.001),
		"schiff": {} if schiff.is_empty() else {"z": schiff["z"], "t": snappedf(schiff["t"], 0.01), "ort": [schiff["ort"].x, schiff["ort"].y], "n": schiff["n"], "raus": schiff["raus"]}}


func from_dict(d: Dictionary) -> void:
	siedler = []
	for e in d.get("leute", []):
		siedler.append({"id": int(e[0]), "name": str(e[1]), "w": int(e[2]) == 1, "haus": Vector2i(int(e[3][0]), int(e[3][1])) if e[3].size() == 2 else null, "seit": float(e[4])})
	nr = int(d.get("nr", siedler.size()))
	welle = int(d.get("welle", 0))
	for k in werte:
		werte[k] = clampf(float(d.get("werte", {}).get(k, 0.0)), 0.0, 1.0)
	satt = float(d.get("satt", 1.0))
	nass = float(d.get("nass", 1.0))
	stimmung = float(d.get("stimmung", 1.0))
	_hunger = float(d.get("hunger", 0.0))
	var s: Dictionary = d.get("schiff", {})
	schiff = {} if s.is_empty() else {"z": str(s["z"]), "t": float(s["t"]), "ort": Vector2i(int(s["ort"][0]), int(s["ort"][1])), "n": int(s["n"]), "raus": int(s["raus"])}
	rev += 1


func packen() -> Dictionary:
	return to_dict()


## Schnappschuss des Servers; kleine Zeitunterschiede beim Schiff bleiben stehen, damit nichts ruckelt
func entpacken(d: Dictionary) -> void:
	var alt := schiff.duplicate()
	from_dict(d)
	if not alt.is_empty() and not schiff.is_empty() and alt["z"] == schiff["z"] and absf(float(alt["t"]) - float(schiff["t"])) < 0.7:
		schiff["t"] = alt["t"]

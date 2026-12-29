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
var gut := {"ration": 1.0, "clothes": 1.0, "medicine": 1.0, "furniture": 1.0}      # Ware -> 0 … 1, sinkt, wenn sie fehlt
var nass := 1.0                  # dasselbe für Wasser
var satt: float:
	get:
		return gut["ration"]
var stimmung := 1.0
var rev := 0                     # zählt hoch, wenn Leute kommen oder umziehen
var _rest := {}                  # Ware -> angefangener Bedarf
var raeume = preload("res://scripts/heimat/raum.gd").new()      # selbst gebaute Häuser
const Trupp := preload("res://scripts/heimat/trupp.gd")
var strassen := preload("res://scripts/heimat/strassen.gd").new()
var mobil := 0.0                 # so viele der Bewohner kommen mit Auto oder Bus ans Ziel (0 … 1)
var freizeit := 0.0              # so viele finden nach Feierabend einen Platz
var handel := preload("res://scripts/heimat/handel.gd").new()
var ereig := preload("res://scripts/heimat/ereignisse.gd").new()
var erste_landung := 0.0         # Weltzeit, zu der das erste Schiff aufgesetzt hat
var neuigkeit := []              # [Text, Weltzeit, gut?] fürs Fenster
var planet := ""                 # Name, den die Siedler ihrem Planeten gegeben haben
var arche_ort := []              # [Vector2i, Richtung]: hier landet die Arche
var arche_ab := -1               # Kennungen darüber kamen mit der Arche
var trupps: Array = []           # Bau, Technik, Fahrt (Reihenfolge wie Trupp.ARTEN)
var zuletzt := {}                # Kennung -> wo der letzte Auftrag endete
var _mitte := Vector2.ZERO
var _l_rev := -1
var _depots: Array = []
var _haeuser: Array = []
var _sek := 0.0
var _bonus := {}


func setup(w) -> void:
	world = w
	raeume.world = w
	strassen.world = w
	handel.h = self
	ereig.h = self
	for a in Trupp.ARTEN:
		var t = Trupp.new()
		t.einrichten(self, a)
		trupps.append(t)


# ---------------------------------------------------------------- Zahlen
func prozent() -> float:
	var s := 95.0
	for k in werte:
		s += float(werte[k])
	return s


## Häuser und Depots neu zusammensuchen, wenn gebaut wurde
func _listen() -> void:
	if _l_rev == world.rev_bau():
		return
	_l_rev = world.rev_bau()
	_depots = []
	_haeuser = []
	for b in world.buildings:
		if b.type == "supply_depot":
			_depots.append(b)
		elif D.BETTEN.has(b.type) or b.type == "bed" and raeume.von(b)["ok"]:
			_haeuser.append(b)
	_mitte = world.center() if world.ship_ref == null else world.ship_ref.center_px() / T
	var kern := _haeuser.filter(func(b): return b.type != "ark")
	if not kern.is_empty():
		_mitte = Vector2.ZERO
		for b in kern:
			_mitte += b.center_px() / T / kern.size()


func mitte() -> Vector2:
	_listen()
	return _mitte


func depots() -> Array:
	_listen()
	return _depots


## alles, worin jemand schlafen kann: fertige Häuser und Betten in selbst gebauten
func haeuser() -> Array:
	_listen()
	return _haeuser


func betten_in(b) -> int:
	return int(D.BETTEN.get(b.type, 1))


func betten() -> int:
	return haeuser().reduce(func(a, b): return a + betten_in(b), 0)


func hat_strom(b) -> bool:
	return b.type in ["bed", "ark"] or b.power_sat >= 0.5


func ware(id: String) -> int:
	return depots().reduce(func(a, b): return a + int(b.waren.get(id, 0)), 0)


func rationen() -> int:
	return ware("ration")


func wasser() -> float:
	return depots().reduce(func(a, b): return a + b.liter(), 0.0)


func wer(id: int) -> Variant:
	for s in siedler:
		if s["id"] == id:
			return s
	return null


## bis zu n Stück aus den Depots nehmen; gibt zurück, wie viel es war
func entnehmen(item: String, n: int) -> int:
	var rest := n
	for b in depots():
		var g := mini(rest, int(b.waren.get(item, 0)))
		if g > 0:
			b.waren[item] -= g
			rest -= g
	return n - rest


## Das nächste Schiff; nach der Arche kommen weiter Großraumfähren
func naechstes() -> Dictionary:
	if welle < D.SCHIFFE.size():
		return D.SCHIFFE[welle]
	return D.WEITERE if siedler.size() + int(D.WEITERE["n"]) <= D.VIELE else {}


func ist_arche() -> bool:
	return schiff.get("arche", false) if not schiff.is_empty() else naechstes().get("arche", false)


func arche() -> Variant:
	for b in haeuser():
		if b.type == "ark":
			return b
	return null


## Sekunden vom Ruf bis zum Aufsetzen, davon sichtbar, und je Mensch, der aussteigt
func anflug_t() -> float:
	return 80.0 if ist_arche() else ANFLUG


func sichtbar_t() -> float:
	return 46.0 if ist_arche() else SICHTBAR


func raus_t() -> float:
	return 0.9 if ist_arche() else (1.5 if naechstes().get("gross", false) else RAUS)


## Anteil des Trinkwassers, der aus dem Depot kommen muss
func trinkt() -> float:
	return (1.0 if werte["wasser"] < 0.5 else maxf(0.0, 1.0 - werte["wasser"])) * (2.0 if ereig.laeuft("duerre") else 1.0)


## Was das nächste Schiff verlangt: [[Text, erfüllt?, ist, soll], …]
func bedingungen() -> Array:
	var n := naechstes()
	if n.is_empty():
		return []
	var leute: int = siedler.size() + int(n["n"])
	var essen := ceili(leute * TAGE_VORRAT)
	var trinken := leute * LITER * TAGE_VORRAT * trinkt()
	var bett := betten() + (int(D.BETTEN["ark"]) if n.get("arche", false) else 0)
	var ohne: int = haeuser().filter(func(b): return not hat_strom(b)).size()
	var l := [
		["Betten", bett >= leute, bett, leute],
		["Nahrungsrationen im Depot", rationen() >= essen, rationen(), essen],
		["Trinkwasser im Depot", wasser() >= trinken, int(wasser()), int(trinken)],
		["Wohnungen mit Strom", ohne == 0 and bett > 0, haeuser().size() - ohne, maxi(1, haeuser().size())],
	]
	if trinken < 1.0:
		l.remove_at(2)
	if n.has("tech"):
		l.push_front(["Forschung „%s“" % D.TECHS[n["tech"]]["name"], world.researched.has(n["tech"]), int(world.researched.has(n["tech"])), 1])
	if n.has("prozent"):
		l.push_front(["Planet bewohnbar (%)", prozent() >= float(n["prozent"]) - 0.0001, int(prozent() + 0.0001), int(n["prozent"])])
	if n.has("freizeit"):
		l.append(["Freizeitangebot (%)", freizeit >= float(n["freizeit"]), int(freizeit * 100.0), int(n["freizeit"] * 100.0)])
	if n.has("mobil"):
		l.append(["Mobilität (%)", mobil >= float(n["mobil"]), int(mobil * 100.0), int(n["mobil"] * 100.0)])
	for w in n.get("braucht", {}):
		l.append(["%s im Depot" % Data.item_name(w), ware(w) >= int(n["braucht"][w]), ware(w), int(n["braucht"][w])])
	return l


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
	if ist_arche() and not Net.is_client():
		var o := _arche_platz()
		if o.is_empty():
			return "Die Arche braucht in der Nähe der Siedlung eine freie, flache Fläche von 29 × 13 Feldern"
		Net.server_event("heimat_arche", [o[0].x, o[0].y, o[1]])
	schiff = {"z": "anflug", "t": 0.0, "ort": b.pos, "n": int(naechstes()["n"]), "raus": 0, "arche": naechstes().get("arche", false)}
	world.on_produced("h_ruf", 1)
	world.message.emit("Signal gesendet. Die %s ist unterwegs." % naechstes()["name"])
	return ""


## Freie, möglichst flache Fläche am Rand der Siedlung: [Vector2i, Richtung] oder []
func _arche_platz() -> Array:
	var kand := []
	for r in range(24, 124, 5):
		for k in 28:
			var c: Vector2 = mitte() + Vector2.from_angle(k * TAU / 28.0) * r
			for d in 2:
				var sz := Data.building_size("ark", d)
				var o := Vector2i((c - Vector2(sz) * 0.5).floor())
				var lo := INF
				var hi := -INF
				var gut := true
				for y in range(-2, sz.y + 3, 4):
					for x in range(-2, sz.x + 3, 4):
						var t := o + Vector2i(x, y)
						if not _arche_frei(t):
							gut = false
							break
						var hh: float = world.height_at(Vector2(t))
						lo = minf(lo, hh)
						hi = maxf(hi, hh)
					if not gut or hi - lo > 3.0:
						gut = false
						break
				if gut:
					kand.append([(hi - lo) * 12.0 + r * 0.35, o, d])
	kand.sort_custom(func(a, b): return a[0] < b[0])
	for e in kand.slice(0, 60):
		var sz := Data.building_size("ark", e[2])
		var gut := true
		for y in range(-1, sz.y + 1):
			for x in range(-1, sz.x + 1):
				gut = gut and _arche_frei(e[1] + Vector2i(x, y))
			if not gut:
				break
		if gut:
			return [e[1], e[2]]
	return []


func _arche_frei(t: Vector2i) -> bool:
	return world.slots.has(world.chunk_of(t)) and not world.is_water(t) and not world.is_rock(t) and not world.grid.has(t) and not world.bau.belegt(t)


## Die Arche setzt auf und bleibt für immer (actions.gd, „heimat_arche_da“)
func arche_da() -> void:
	if arche_ort.is_empty() or arche() != null:
		return
	var p: Vector2i = arche_ort[0]
	# ringsum ein paar Kacheln frei räumen, vor der Rampe etwas mehr
	var vor: Vector2i = Data.DIRS[arche_ort[1]] * 5
	world.clear_area(p - Vector2i(3, 3), Data.building_size("ark", arche_ort[1]) + Vector2i(6, 6) + vor)
	var b = world.place("ark", p, arche_ort[1])
	if not schiff.is_empty():
		schiff["z"] = "steht"
		schiff["t"] = 0.0
		schiff["ort"] = b.pos
	arche_ab = nr
	world.message.emit("Die Arche ist gelandet")
	if not Net.is_client():
		world.on_produced("h_arche", 1)


## Der Planet bekommt seinen Namen; beim ersten Mal wird das gefeiert
func taufen(n: String) -> void:
	n = n.strip_edges().left(24)
	if n == "" or arche() == null:
		return
	var neu := planet == ""
	planet = n
	world.message.emit("Dieser Planet heißt ab heute %s" % n)
	if neu and not Net.is_client():
		world.on_produced("h_name", 1)
		ereig.akt = {}
		ereig.ausloesen("gruendung")


## Tage, die der Vorrat noch reicht
func tage() -> float:
	return rationen() / float(siedler.size()) if not siedler.is_empty() else INF


# ---------------------------------------------------------------- Ablauf
func simulate(dt: float) -> void:
	_schiff(dt)
	for t in trupps:
		t.tick(dt)
	handel.bewegen(dt)
	_sek += dt
	if _sek < 1.0:
		return
	_sek -= 1.0
	_planet()
	_stadt()
	handel.tick()
	ereig.tick()
	_versorgen()
	_wohnen()
	_melden()
	_boni_neu()


func _schiff(dt: float) -> void:
	if schiff.is_empty():
		return
	schiff["t"] += dt
	var t: float = schiff["t"]
	var b = world.building_at(schiff["ort"])
	var platz: bool = b != null and b.type in ["landing_site", "ark"]
	var gast := ist_arche()
	var je := raus_t()
	match schiff["z"]:
		"anflug":
			if not platz:
				schiff = {}
				world.message.emit("Der Landeplatz ist weg. Das Schiff bleibt im Orbit.")
			elif t >= anflug_t():
				if gast:
					if not Net.is_client():
						Net.server_event("heimat_arche_da", [])
					return
				schiff["z"] = "steht"
				schiff["t"] = 0.0
		"steht":
			while int(schiff["raus"]) < int(schiff["n"]) and t >= 4.0 + int(schiff["raus"]) * je:
				schiff["raus"] += 1
				_neuer()
			if t >= 4.0 + int(schiff["n"]) * je + WARTET:
				if gast:
					schiff = {}
					welle += 1
					return
				schiff["z"] = "abflug"
				schiff["t"] = 0.0
				welle += 1
				world.message.emit("Die Fähre startet wieder. Bewohner: %d" % siedler.size())
		"abflug":
			if t >= ABFLUG:
				schiff = {}


func _neuer() -> void:
	nr += 1
	if erste_landung <= 0.0:
		erste_landung = world.time
	var g := RandomNumberGenerator.new()
	g.seed = hash([world.seed_value, nr])
	var w := g.randf() < 0.5
	var vor: Array = D.NAMEN_W if w else D.NAMEN_M
	siedler.append({"id": nr, "name": "%s %s" % [vor[g.randi() % vor.size()], D.NACHNAMEN[g.randi() % D.NACHNAMEN.size()]], "w": w, "haus": null, "seit": world.time, "beruf": D.AUTO[(nr - 1) % D.AUTO.size()] if auto else ""})
	rev += 1
	_wohnen()
	if not Net.is_client():
		world.on_produced("h_siedler", 1)


## je Sekunde: essen, trinken und alles andere aus dem Depot, dazu die Stimmung
func _versorgen() -> void:
	var n := siedler.size()
	if n == 0:
		return
	var tag: float = n / float(world.DAY_LENGTH)
	var da := depots()
	var summe := 0.0
	for w in D.BEDARF:
		var e: Dictionary = D.BEDARF[w]
		if n < int(e["ab"]):
			gut[w] = 1.0
			summe += e["gewicht"]
			continue
		_rest[w] = float(_rest.get(w, 0.0)) + tag * float(e["je"]) * (1.0 - wirkung("arzt") if w == "medicine" else 1.0)
		while _rest[w] >= 1.0:
			var gab := false
			for b in da:
				if int(b.waren.get(w, 0)) > 0:
					b.waren[w] -= 1
					gab = true
					break
			if not gab:
				_rest[w] = 1.0
				break
			_rest[w] -= 1.0
		var leer: bool = _rest[w] >= 1.0
		gut[w] = move_toward(gut.get(w, 1.0), 0.0 if leer else 1.0, 1.0 / (240.0 if leer else 60.0))
		summe += float(e["gewicht"]) * gut[w]
	var durst := tag * LITER * trinkt()
	for b in da:
		durst -= b.trinken(durst)
		if durst <= 0.0001:
			break
	nass = move_toward(nass, 0.0 if durst > 0.0001 else 1.0, 1.0 / 180.0 if durst > 0.0001 else 1.0 / 60.0)
	# Wohnen: ein Bett mit Licht, und mit der Zeit darf es auch gemütlich sein
	var soll := 0.5 if n < 17 else 0.65
	var wohnen := 0.0
	for s in siedler:
		var h = haus_von(s)
		if h != null and hat_strom(h):
			wohnen += minf(1.0, gemuetlich(h) / soll)
	var ziel := minf(1.0, summe + 0.26 * nass + 0.23 * wohnen / n + 0.1 * wirkung("arzt") + (0.06 if ohne_helm() else 0.0))
	if n >= D.STADT_AB:
		var g: float = D.STADT["mobil"] + D.STADT["freizeit"]
		ziel = (ziel + mobil * D.STADT["mobil"] + freizeit * D.STADT["freizeit"]) / (1.0 + g)
	ziel += ereig.laune() + (0.10 if world.time < handel.genuss_bis else 0.0) + (0.05 if _denkmal else 0.0)
	stimmung = move_toward(stimmung, clampf(ziel, 0.0, 1.0), 1.0 / 90.0)


func gemuetlich(h) -> float:
	return raeume.von(h)["gemuetlich"] if h.type == "bed" else float(D.GEMUETLICH.get(h.type, 0.5))


func haus_von(s: Dictionary):
	if s["haus"] == null:
		return null
	var b = world.building_at(s["haus"])
	return b if b != null and b.pos == s["haus"] and (D.BETTEN.has(b.type) or b.type == "bed" and raeume.von(b)["ok"]) else null


func bewohner(b) -> Array:
	return siedler.filter(func(s): return s["haus"] == b.pos)


## Wer kein Bett (mehr) hat, bekommt das nächste freie
func _wohnen() -> void:
	var frei := {}
	for b in haeuser():
		frei[b.pos] = betten_in(b)
	for s in siedler:
		if s["haus"] != null:
			if int(frei.get(s["haus"], 0)) > 0:
				frei[s["haus"]] -= 1
			else:
				s["haus"] = null
				rev += 1
	# die gemütlichsten Betten zuerst
	var l := []
	for b in haeuser():
		if frei[b.pos] > 0:
			l.append([gemuetlich(b), b.pos])
	if l.is_empty():
		return
	l.sort_custom(func(x, y): return x[0] > y[0])
	for s in siedler:
		if s["haus"] != null:
			continue
		for e in l:
			if frei[e[1]] > 0:
				frei[e[1]] -= 1
				s["haus"] = e[1]
				rev += 1
				break
	# ab und zu zieht jemand aus einem Modul in etwas Schöneres um
	if int(world.time) % 12 != 0:
		return
	for e in l:
		if frei[e[1]] <= 0:
			continue
		for s in siedler:
			var h = haus_von(s)
			if h != null and gemuetlich(h) < e[0] - 0.2:
				s["haus"] = e[1]
				rev += 1
				return


## Stände, an denen die Ziele hängen: Höchstwerte in world.produced
func _melden() -> void:
	if Net.is_client():
		return
	for e in [["h_betten", betten()], ["h_vorrat", rationen() if wasser() >= 50.0 else 0], ["h_zimmer", haeuser().filter(func(b): return b.type == "bed").size()], ["h_prozent", int(prozent() + 0.001)], ["h_freizeit", _plaetze], ["h_strasse", _angeschlossen], ["h_auto", _autos], ["h_bus", _busse if halte().size() >= 2 else 0]] + werte.keys().map(func(k): return ["h_" + k, int(werte[k] * 100.0 + 0.001)]):
		if int(e[1]) > int(world.produced.get(e[0], 0)):
			world.produced[e[0]] = int(e[1])
			world._check_goals()


# ---------------------------------------------------------------- Der Planet verändert sich
const UMWELT := preload("res://scripts/buildings/umwelt.gd")
var jung: Array = []             # Setzlinge: [Kachel, Nummer des Baums, gepflanzt (Weltzeit)]
var baeume := 0                  # gepflanzte Bäume
var _dazu := {}                  # Wert -> Fortschritt in der laufenden Sekunde
var _tempo := {}                 # Wert -> geglättet je Sekunde


## So viel schneller geht alles mit Umweltpflegern
func _pflege() -> float:
	return 1.0 + wirkung("umwelt")


## Ein Gebäude hat t Sekunden gearbeitet
func beitrag(w: String, t: float, art: String) -> void:
	var n: float = t * float(D.TEMPO.get(art, 0.0)) * _pflege()
	if w == "luft":
		n /= 1.0 + world.hz.smog() / 900.0
	_mehr(w, n)


func _mehr(w: String, n: float) -> void:
	n = minf(n, 1.0 - werte[w])
	werte[w] += n
	_dazu[w] = _dazu.get(w, 0.0) + n


## Ernte auf einem Acker: Zwischenfrucht und Dünger bleiben im Boden
func geerntet() -> void:
	_mehr("boden", D.ERNTE_BODEN * _pflege())


## Fortschritt am Tag (geglättet), 0 … 1
func am_tag(w: String) -> float:
	return _tempo.get(w, 0.0) * world.DAY_LENGTH


func ohne_helm() -> bool:
	return werte["luft"] >= D.HELM_AB


## Mitte und Reichweite des grünen Landes: [Vector2, Kacheln, Stärke 0 … 1]
func gruen_kreis() -> Array:
	var m: Vector2 = world.ship_ref.center_px() / T if world.ship_ref != null else world.center()
	return [m, 24.0 + 330.0 * pow(werte["boden"], 1.2), smoothstep(0.01, 0.12, werte["boden"])]


## Wie grün es hier geworden ist, 0 … 1 (dieselbe Rechnung wie in planet.gdshaderinc)
func gruen(t: Vector2, k := []) -> float:
	if k.is_empty():
		k = gruen_kreis()
	return float(k[2]) * smoothstep(float(k[1]), float(k[1]) * 0.55, t.distance_to(k[0]))


var futter: Array = []           # Mitten der gefüllten Futterstellen (Kacheln)

func _planet() -> void:
	futter = []
	for b in world.buildings:
		if b.type == "feeder" and b.working:
			futter.append(b.center_px() / T)
	for w in werte:
		_tempo[w] = lerpf(_tempo.get(w, 0.0), _dazu.get(w, 0.0), 0.02 if _tempo.get(w, 0.0) > 0.0 else 0.3)
		if _tempo[w] < 1e-7:
			_tempo[w] = 0.0
	_dazu = {}
	if Net.is_client():
		return
	for e in jung.duplicate():
		if world.time - float(e[2]) >= D.WACHSEN:
			Net.server_event("heimat_baum", [e[0].x, e[0].y, e[1]])


## nächste gefüllte Futterstelle in Reichweite oder null
func futter_bei(p: Vector2, weit := 46.0) -> Variant:
	var best = null
	for q in futter:
		var e: float = q.distance_to(p)
		if e < weit:
			weit = e
			best = q
	return best


## Kann hier ein Baum wachsen?
func _platz_frei(t: Vector2i, eng := false) -> bool:
	if not world.is_charted(t) or world.is_water(t) or world.is_rock(t) or world.grid.has(t) or world.resource_type(t) != Data.RES_NONE or world.slope_at(t) == 2 or world.bau.belegt(t):
		return false
	if Data.deco_fest(world.deco_at(t)) and world.deco_at(t) != world.NO_DECO:
		return false
	if world.biome_at(t) in [2, 3]:
		return false
	for e in jung:
		if maxi(absi(e[0].x - t.x), absi(e[0].y - t.y)) < 3:
			return false
	var r := 1 if eng else 2
	for y in range(-r, r + 1):
		for x in range(-r, r + 1):
			var q := t + Vector2i(x, y)
			if world.grid.has(q) or world.bau.belegt(q):
				return false
			if maxi(absi(x), absi(y)) <= 2 and world.deco_at(q) != world.NO_DECO and Data.deco_fest(world.deco_at(q)):
				return false
	return true


## Die Baumschule setzt einen Baum in ihrer Umgebung
func pflanzen(b) -> void:
	if Net.is_client():
		return
	var c: Vector2 = b.center_px() / T
	for i in 60:
		var r := 5.0 + 17.0 * sqrt(randf()) * (0.5 + 0.5 * i / 60.0)
		var o := c + Vector2.from_angle(randf() * TAU) * r
		var t := Vector2i(o.floor())
		if _platz_frei(t):
			Net.server_event("heimat_setzling", [t.x, t.y, randi() % 4])
			return


func setzling(t: Vector2i, art: int) -> void:
	if world.deco_at(t) != world.NO_DECO:
		world.remove_deco(t)
	jung.append([t, art, world.time])
	baeume += 1
	for w in D.BAUM:
		_mehr(w, float(D.BAUM[w]) * _pflege())
	world.on_produced("h_baum", 1)


func ausgewachsen(t: Vector2i, art: int) -> void:
	jung = jung.filter(func(e): return e[0] != t)
	if _platz_frei(t, true):
		world.set_deco(t, art)


# ---------------------------------------------------------------- Stadt
const STADTORT := preload("res://scripts/heimat/stadtort.gd")
const STADTBAU := preload("res://scripts/buildings/stadt.gd")
var _halte: Array = []
var _plaetze := 0                # Freizeitplätze
var _angeschlossen := 0          # Gebäude am größten Straßennetz
var _autos := 0
var _busse := 0
var orte_frei: Array = []        # Park, Café, Markt, Riesenrad, Denkmal
var _denkmal := false


## Hier wird gefeiert: am liebsten auf dem Markt, sonst im Park
func festplatz():
	for t in ["market", "park", "monument"]:
		for b in orte_frei:
			if b.type == t:
				return b
	return orte_frei[0] if not orte_frei.is_empty() else null


## Haltestellen mit Straße davor
func halte() -> Array:
	return _halte


## Straßen, Fahrzeuge und Freizeit zusammenzählen
func _stadt() -> void:
	strassen.pruefen()
	var haupt: int = strassen.hauptnetz()
	_halte = []
	orte_frei = []
	_denkmal = false
	_plaetze = 0
	_angeschlossen = 0
	_autos = 0
	_busse = 0
	var platz := {}                  # Netz -> so viele Leute befördern seine Fahrzeuge
	var halt := {}                   # Netz -> Haltestellen
	for b in world.buildings:
		if b.type == "road" or Data.is_belt(b.type):
			continue
		if STADTBAU.D_FREI.has(b.type):
			_denkmal = _denkmal or b.type == "monument"
			if not b.type in ["cafe", "ferris_wheel"] or b.power_sat > 0.3:
				orte_frei.append(b)
				_plaetze += STADTBAU.D_FREI[b.type]
		if haupt == 0:
			continue
		var k: int = strassen.netz_von(b)
		if k == 0:
			continue
		_angeschlossen += int(k == haupt)
		if b.type == "car_park" and b.power_sat > 0.3:
			platz[k] = platz.get(k, 0) + b.n * D.JE_AUTO
			_autos += b.n
		elif b.type == "bus_stop":
			_halte.append(b)
			halt[k] = halt.get(k, 0) + 1
	for b in world.buildings:
		if b.type == "bus_depot" and b.power_sat > 0.3 and b.n > 0:
			var k: int = strassen.netz_von(b)
			if halt.get(k, 0) >= 2:
				platz[k] = platz.get(k, 0) + b.n * D.JE_BUS
				_busse += b.n
	var n := siedler.size()
	if n == 0:
		mobil = 0.0
		freizeit = 0.0
		return
	# wer an einem Netz wohnt, bekommt dort einen Platz, solange welche frei sind
	var wohnt := {}
	for s in siedler:
		var h = haus_von(s)
		if h != null:
			var k: int = strassen.netz_von(h)
			if k > 0:
				wohnt[k] = wohnt.get(k, 0) + 1
	var m := 0
	for k in wohnt:
		m += mini(wohnt[k], platz.get(k, 0))
	mobil = snappedf(m / float(n), 0.001)
	freizeit = snappedf(minf(1.0, _plaetze / float(n)), 0.001)


# ---------------------------------------------------------------- Berufe
var auto := true                 # Neue bekommen gleich einen Beruf


## Wo jemand ungefähr ist: am Ort des letzten Auftrags oder dort, wo der Tagesplan ihn hinschickt
func wo(id: int) -> Vector2:
	var z: Array = zuletzt.get(id, [])
	if not z.is_empty() and absf(world.time - float(z[1])) < 12.0:
		return z[0]
	for s in siedler:
		if int(s["id"]) == id:
			return plan(s)["ort"]
	return mitte()


func im_beruf(b: String) -> int:
	return siedler.reduce(func(a, s): return a + int(s["beruf"] == b), 0)


## Kranke und Vermisste arbeiten nicht
func fehlt(id: int) -> bool:
	return ereig.krank.has(id) or ereig.laeuft("vermisst") and int(ereig.akt["wer"]) == id


## Der Nachmittag gehört den Leuten, sobald es einen Park, ein Café oder einen Markt gibt
func feierabend() -> bool:
	return ereig.fest() or Settings.day_night and not orte_frei.is_empty() and siedler.size() >= 8 and absf(fmod(world.time, world.DAY_LENGTH) - 172.0) < 66.0


## Wann jemand zu Hause ist: ohne Freizeitorte mit der Dämmerung, sonst bleiben alle verschieden lange draußen
func _nachts(id: int) -> bool:
	if not Settings.day_night or ereig.fest():
		return false
	if orte_frei.is_empty():
		return world.daylight() < (0.10 if id % 6 == 0 else 0.35)
	var z := fmod(world.time, world.DAY_LENGTH)
	var f := fposmod(id * 0.618, 1.0)
	return z > 158.0 + 62.0 * f and z < 334.0 - 14.0 * f


## Tagsüber wird gearbeitet, solange die Leute nicht völlig bedient sind
func arbeitszeit() -> bool:
	return (not Settings.day_night or world.daylight() > 0.3 and not feierabend()) and stimmung > 0.3 and not (world.hz.weather in ["sandstorm", "storm"] and world.hz.weather_k > 0.4)


## n Leute mehr oder weniger in einem Beruf. Wer frei ist, fängt an; sind alle vergeben, passiert nichts
func beruf_stellen(b: String, n: int) -> void:
	if not D.BERUFE.has(b):
		return
	for i in absi(n):
		var l: Array = siedler.filter(func(s): return s["beruf"] == ("" if n > 0 else b))
		if l.is_empty():
			break
		l[0 if n > 0 else -1]["beruf"] = b if n > 0 else ""
		if n > 0:
			world.on_produced("h_beruf", 1)
	auto = false
	rev += 1
	_boni_neu()


## Wirkung der Berufe, die keine Wege haben (0 … Höchstwert), abhängig von der Stimmung
func wirkung(b: String) -> float:
	var e: Dictionary = D.BERUFE[b]
	return snappedf(minf(e.get("max", 0.0), (im_beruf(b) - ereig.krank.keys().reduce(func(a, i): return a + int(_beruf_von(i) == b), 0)) * float(e.get("je", 0.0))) * clampf(stimmung * 1.5 - 0.4, 0.0, 1.0), 0.005)


func _beruf_von(id: int) -> String:
	var s = wer(id)
	return s["beruf"] if s != null else "-"


func boni() -> Dictionary:
	return {"tempo": bonus(), "garten": wirkung("garten") + (snappedf(werte["boden"] * 0.3, 0.05) if werte["boden"] >= 0.5 else 0.0), "labor": wirkung("forschung")}


func _boni_neu() -> void:
	var b := boni()
	if b != _bonus:
		_bonus = b
		world._recalc_bonuses()


## Zufriedene Bewohner packen mit an: je Kopf 0,5 % schneller, höchstens 15 %, mit guten Verkehrswegen bis 25 %
func bonus() -> float:
	return snappedf(minf(0.15 + 0.10 * mobil, siedler.size() * 0.005) * clampf(stimmung * 1.6 - 0.6, 0.0, 1.0), 0.005)


## Ein Satz, der zur Lage passt
func satz(s: Dictionary, zufall: int) -> String:
	var h = haus_von(s)
	var lage := {"hunger": gut["ration"] < 0.6, "durst": nass < 0.6, "obdach": h == null, "dunkel": h != null and not hat_strom(h), "eigen": h != null and h.type == "bed",
		"clothes": gut["clothes"] < 0.6, "medicine": gut["medicine"] < 0.6, "furniture": gut["furniture"] < 0.6, "nacht": world.daylight() < 0.25, "regen": world.hz.weather in ["rain", "storm"],
		"helm_auf": not ohne_helm(), "helm_ab": ohne_helm(), "klar": werte["wasser"] > 0.6, "gruen": werte["boden"] > 0.45, "karg": werte["boden"] < 0.2, "baum": baeume > 12, "tiere": not futter.is_empty(),
		"feierabend": feierabend(), "fahrt": mobil > 0.2, "laufen": siedler.size() >= D.STADT_AB and mobil < 0.2, "langweilig": siedler.size() >= D.STADT_AB and freizeit < 0.3, "": true,
		"fest": ereig.fest() or world.time < ereig.froh_bis and ereig.gefeiert > 0, "krank": false, "vermisst": ereig.laeuft("vermisst"), "duerre": ereig.laeuft("duerre"), "handel": handel.fertig > 0,
		"kinder": not ereig.kinder.is_empty(), "rad": orte_frei.any(func(b): return b.type == "ferris_wheel"), "arche": arche_ab >= 0 and int(s["id"]) > arche_ab and int(s["id"]) <= arche_ab + 60, "name": planet != ""}
	if ereig.krank.has(int(s["id"])):
		return D.SAETZE.filter(func(e): return e[0] == "krank")[0][1]
	for k in ["hunger", "durst", "dunkel", "obdach"] + (["clothes", "medicine", "furniture"] if posmod(zufall + int(s["id"]), 2) == 0 else []):
		if lage[k]:
			return D.SAETZE.filter(func(e): return e[0] == k)[0][1]
	var l: Array = D.SAETZE.filter(func(e): return lage.get(e[0], false))
	return l[posmod(hash([s["id"], zufall]), l.size())][1]


# ---------------------------------------------------------------- Tagesablauf
const WEILE := 44.0              # so lange bleibt jemand bei einer Sache, in Sekunden
var _orte: Array = []            # [Gebäude, Gewicht]
var _orte_rev := -1
var _platz := {}                 # Beruf -> feste Arbeitsplätze


## Stelle vor einem Gebäude (Kacheln), quer = seitlich versetzt
func davor(b, ab := 0.7, quer := 0.0) -> Vector2:
	var d := Vector2(Data.DIRS[b.dir])
	return b.center_px() / T + d * (Vector2(b.size).dot(d.abs()) * 0.5 + ab) + d.orthogonal() * quer


func _orte_neu() -> void:
	_orte_rev = world.rev_bau()
	_orte = []
	_platz = {"garten": world.buildings.filter(func(b): return b.type in ["greenhouse", "field", "nursery"]), "umwelt": world.buildings.filter(func(b): return UMWELT.ART.has(b.type)), "forschung": world.buildings.filter(func(b): return b.type == "lab"),
		"arzt": depots() + haeuser().filter(func(b): return b.type != "bed")}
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
		if b.type in ["supply_depot", "landing_site", "park", "market", "cafe"]:
			g = 3.0
		elif b.type == "ship":
			g = 2.0
		elif D.BETTEN.has(b.type):
			g = 0.7
		elif b.type in D.EINRICHTUNG or b.type in ["greenhouse", "field", "feeder"]:
			g = 1.0
		elif b.size.x >= 2 and not Data.is_belt(b.type) and b.power_kw > 0.0:
			g = 0.8
		if g > 0.0:
			_orte.append([b, g])


## Was jemand gerade vorhat: {"haus": drin?, "ort": Vector2, "blick": Vector2}. Hängt nur an Weltzeit und Kennung,
## deshalb sieht jeder im Mehrspieler dieselben Leute an denselben Stellen.
func plan(s: Dictionary) -> Dictionary:
	var h = haus_von(s)
	var id: int = s["id"]
	var nacht := _nachts(id)
	if ereig.laeuft("vermisst") and int(ereig.akt["wer"]) == id:
		return {"haus": false, "ort": ereig.akt["ort"], "blick": ereig.akt["ort"] + Vector2(1, 0), "verirrt": true}
	if h != null and (nacht or ereig.krank.has(id) or world.hz.weather in ["sandstorm", "storm"] and world.hz.weather_k > 0.4):
		if h.type == "bed":
			return {"haus": true, "bett": true, "ort": h.center_px() / T, "blick": h.center_px() / T}
		return {"haus": true, "ort": davor(h, 0.3), "blick": h.center_px() / T}
	if _orte_rev != world.rev_bau():
		_orte_neu()
	for t in trupps:
		if t.art == s["beruf"]:
			var lg: Array = t.lage(id)
			if not lg.is_empty():
				return {"haus": false, "ort": lg[0], "blick": lg[0], "arbeit": lg[1], "last": lg[2], "frist": lg[3], "nah": lg[4], "auftrag": true}
	var takt := int(floor(world.time / WEILE + id * 0.381))
	var g := RandomNumberGenerator.new()
	g.seed = hash([id, takt, 77])
	var daheim: Vector2 = davor(h, 1.2) if h != null else (world.ship_ref.center_px() / T + Vector2(0, 5) if world.ship_ref != null else world.center())
	# wer einen festen Arbeitsplatz hat, geht dorthin
	var platz: Array = _platz.get(s["beruf"], []) if not ereig.fest() else []
	if not platz.is_empty() and arbeitszeit() and g.randf() < 0.85:
		var b = platz[posmod(id * 7 + takt / 3, platz.size())]
		var seite: int = g.randi() % 4
		var rv := Vector2(Data.DIRS[seite])
		var ort: Vector2 = b.center_px() / T + rv * (Vector2(b.size).dot(rv.abs()) * 0.5 + 0.55) + rv.orthogonal() * g.randf_range(-0.35, 0.35) * b.size.x
		return {"haus": false, "ort": ort, "blick": b.center_px() / T, "arbeit": true}
	# Feierabend: in den Park, ins Café oder auf den Markt
	if not orte_frei.is_empty() and g.randf() < (0.96 if ereig.fest() else 0.85 if feierabend() else (0.6 if s["beruf"] == "" else 0.25)):
		var b = festplatz() if ereig.fest() and g.randf() < 0.72 else orte_frei[g.randi() % orte_frei.size()]
		var sitze: Array = STADTORT.plaetze(b.type)
		var e: Array = sitze[posmod(id * 5 + takt, sitze.size())]
		var rv := Vector2(Data.DIRS[b.dir])
		var m: Vector2 = b.center_px() / T
		if ereig.fest() and g.randf() < 0.45:
			# beim Fest stehen und tanzen auch rundherum Leute
			var w := g.randf() * TAU
			var rd: float = Vector2(b.size).length() * 0.5 + g.randf_range(0.3, 2.6)
			return {"haus": false, "ort": m + Vector2.from_angle(w) * rd, "blick": m, "frei": true, "tanzt": g.randf() < 0.5}
		return {"haus": false, "ort": m + rv * e[0].x + rv.orthogonal() * -e[0].y, "blick": m + rv * e[1].x + rv.orthogonal() * -e[1].y, "sitzt": e[2], "bank": b, "frei": true}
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
	return {"handel": handel.to_dict(), "ereig": ereig.to_dict(), "erste": snappedf(erste_landung, 0.1), "planet": planet, "arche": [arche_ort[0].x, arche_ort[0].y, arche_ort[1]] if not arche_ort.is_empty() else [], "arche_ab": arche_ab,
		"leute": siedler.map(func(s): return [s["id"], s["name"], int(s["w"]), [s["haus"].x, s["haus"].y] if s["haus"] != null else [], snappedf(s["seit"], 0.1), s["beruf"]]),
		"auto": auto, "stadt": [mobil, freizeit], "trupps": trupps.map(func(t): return t.save_state()),
		"nr": nr, "welle": welle, "werte": werte, "jung": jung.map(func(e): return [e[0].x, e[0].y, e[1], snappedf(e[2], 0.1)]), "baeume": baeume, "gut": gut, "nass": snappedf(nass, 0.001), "stimmung": snappedf(stimmung, 0.001), "rest": _rest,
		"schiff": {} if schiff.is_empty() else {"z": schiff["z"], "t": snappedf(schiff["t"], 0.01), "ort": [schiff["ort"].x, schiff["ort"].y], "n": schiff["n"], "raus": schiff["raus"], "arche": schiff.get("arche", false)}}


func from_dict(d: Dictionary) -> void:
	siedler = []
	for e in d.get("leute", []):
		siedler.append({"id": int(e[0]), "name": str(e[1]), "w": int(e[2]) == 1, "haus": Vector2i(int(e[3][0]), int(e[3][1])) if e[3].size() == 2 else null, "seit": float(e[4]), "beruf": str(e[5]) if e.size() > 5 else D.AUTO[siedler.size() % D.AUTO.size()]})
	auto = bool(d.get("auto", true))
	var tr: Array = d.get("trupps", [])
	for i in trupps.size():
		trupps[i].load_state(tr[i] if i < tr.size() else {})
	nr = int(d.get("nr", siedler.size()))
	handel.from_dict(d.get("handel", {}))
	ereig.from_dict(d.get("ereig", {}))
	erste_landung = float(d.get("erste", siedler[0]["seit"] if not siedler.is_empty() else 0.0))
	planet = str(d.get("planet", ""))
	var ao: Array = d.get("arche", [])
	arche_ort = [Vector2i(int(ao[0]), int(ao[1])), int(ao[2])] if ao.size() == 3 else []
	arche_ab = int(d.get("arche_ab", -1))
	var sd: Array = d.get("stadt", [0.0, 0.0])
	mobil = float(sd[0])
	freizeit = float(sd[1])
	welle = int(d.get("welle", 0))
	for k in werte:
		werte[k] = clampf(float(d.get("werte", {}).get(k, 0.0)), 0.0, 1.0)
	jung = d.get("jung", []).map(func(e): return [Vector2i(int(e[0]), int(e[1])), int(e[2]), float(e[3])])
	baeume = int(d.get("baeume", 0))
	gut = {}
	_rest = {}
	for w in D.BEDARF:
		gut[w] = float(d.get("gut", {}).get(w, d.get("satt", 1.0) if w == "ration" else 1.0))
		_rest[w] = float(d.get("rest", {}).get(w, d.get("hunger", 0.0) if w == "ration" else 0.0))
	nass = float(d.get("nass", 1.0))
	stimmung = float(d.get("stimmung", 1.0))
	var s: Dictionary = d.get("schiff", {})
	schiff = {} if s.is_empty() else {"z": str(s["z"]), "t": float(s["t"]), "ort": Vector2i(int(s["ort"][0]), int(s["ort"][1])), "n": int(s["n"]), "raus": int(s["raus"]), "arche": bool(s.get("arche", false))}
	rev += 1


func packen() -> Dictionary:
	return to_dict()


## Schnappschuss des Servers; kleine Zeitunterschiede beim Schiff bleiben stehen, damit nichts ruckelt
func entpacken(d: Dictionary) -> void:
	var alt := schiff.duplicate()
	from_dict(d)
	if not alt.is_empty() and not schiff.is_empty() and alt["z"] == schiff["z"] and absf(float(alt["t"]) - float(schiff["t"])) < 0.7:
		schiff["t"] = alt["t"]

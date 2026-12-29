extends RefCounted
## Handel mit der Erde („Neue Heimat“): Aufträge erfüllen, Credits verdienen, Waren bestellen. Die Kapsel pendelt zwischen dem
## Frachthof (buildings/frachthof.gd) und den Frachtern im Orbit. Alles hängt an Weltzeit und Startwert, der Server gleicht ab.

const D := preload("res://scripts/heimat/daten.gd")
const OFFEN := 3                 # so viele Aufträge liegen gleichzeitig vor
const FRIST := 1920.0            # vier Tage
const PAUSE := 60.0              # bis nach einem erledigten Auftrag der nächste kommt
const LADEN := 3.0               # so lange steht die Kapsel noch, wenn alles beisammen ist
const HOCH := 11.0
const OBEN := 24.0
const RUNTER := 11.0

var h = null                     # heimat.gd
var credits := 0
var fertig := 0                  # erfüllte Aufträge
var nr := 0
var auftraege: Array = []        # {"nr", "art", "braucht": {}, "lohn", "bis"}
var neu_ab := 0.0                # Weltzeit, ab der ein neuer Auftrag kommt
var bestellt: Array = []         # Nummern im KATALOG, der Reihe nach
var kapsel := {"z": "da", "t": 0.0, "lohn": 0, "rein": []}      # da | hoch | oben | runter
var genuss_bis := 0.0            # Weltzeit, bis zu der Kaffee und Schokolade wirken


func hoefe() -> Array:
	return h.world.buildings.filter(func(b): return b.type == "freight_yard")


## von diesem Frachthof startet die Kapsel
func hof():
	for b in h.world.buildings:
		if b.type == "freight_yard":
			return b
	return null


func menge(item: String) -> int:
	return hoefe().reduce(func(a, b): return a + int(b.waren.get(item, 0)), 0)


## So viel braucht die Erde noch von einer Ware (alle offenen Aufträge zusammen)
func gesucht(item: String) -> int:
	return auftraege.reduce(func(a, e): return a + int(e["braucht"].get(item, 0)), 0)


func erfuellt(e: Dictionary) -> bool:
	return e["braucht"].keys().all(func(w): return menge(w) >= int(e["braucht"][w]))


## je Sekunde
func tick() -> void:
	var w = h.world
	var b = hof()
	if b == null:
		return
	auftraege = auftraege.filter(func(e): return e["bis"] > w.time)
	while auftraege.size() < OFFEN and w.time >= neu_ab:
		_neuer()
	if kapsel["z"] != "da":
		return
	if b.power_sat < 0.3:
		kapsel["t"] = 0.0
		return
	var los := bestellt.size() > 0
	for e in auftraege:
		if not los and erfuellt(e):
			los = true
	kapsel["t"] = float(kapsel["t"]) + 1.0 if los else 0.0
	if kapsel["t"] >= LADEN:
		_start()


## Fertige Aufträge einladen und abheben
func _start() -> void:
	var lohn := 0
	for e in auftraege.duplicate():
		if not erfuellt(e):
			continue
		for w in e["braucht"]:
			var n: int = e["braucht"][w]
			for b in hoefe():
				var g := mini(n, int(b.waren.get(w, 0)))
				if g > 0:
					b.waren[w] -= g
					n -= g
		lohn += int(e["lohn"])
		fertig += 1
		auftraege.erase(e)
		neu_ab = h.world.time + PAUSE
	kapsel = {"z": "hoch", "t": 0.0, "lohn": lohn, "rein": bestellt.duplicate()}
	bestellt = []


## in jedem Rechenschritt: die Kapsel bewegt sich
func bewegen(dt: float) -> void:
	if kapsel["z"] == "da":
		return
	kapsel["t"] = float(kapsel["t"]) + dt
	var t: float = kapsel["t"]
	match kapsel["z"]:
		"hoch":
			if t >= HOCH:
				kapsel["z"] = "oben"
				kapsel["t"] = 0.0
				if kapsel["lohn"] > 0:
					credits += int(kapsel["lohn"])
					h.world.message.emit("Auftrag erfüllt: %d Credits von der Erde" % kapsel["lohn"])
					if not Net.is_client():
						h.world.on_produced("h_handel", 1)
				kapsel["lohn"] = 0
		"oben":
			if t >= OBEN:
				if hof() == null:
					kapsel["t"] = OBEN - 5.0      # wartet im Orbit, bis wieder ein Frachthof steht
					return
				kapsel["z"] = "runter"
				kapsel["t"] = 0.0
		"runter":
			if t >= RUNTER:
				var rein: Array = kapsel["rein"]
				kapsel = {"z": "da", "t": 0.0, "lohn": 0, "rein": []}
				_ausladen(rein)


func _ausladen(rein: Array) -> void:
	var b = hof()
	for i in rein:
		var e: Array = D.KATALOG[i]
		if e[0] != "":
			if b != null:
				b.eingang[e[0]] = int(b.eingang.get(e[0], 0)) + int(e[1])
		elif e[5] == "genuss":
			genuss_bis = maxf(genuss_bis, h.world.time) + D.GENUSS * h.world.DAY_LENGTH
			h.world.message.emit("Kaffee, Schokolade und Post sind da. Die Leute strahlen.")
		elif e[5] == "saat":
			h.werte["boden"] = minf(1.0, h.werte["boden"] + D.SAAT)
			h.world.message.emit("Die Samen von der Erde sind ausgesät: Der Boden wird besser.")
	if rein.any(func(i): return D.KATALOG[i][0] != ""):
		h.world.message.emit("Lieferung von der Erde ist im Frachthof")


func _neuer() -> void:
	nr += 1
	var g := RandomNumberGenerator.new()
	g.seed = hash([h.world.seed_value, "handel", nr])
	var l := []
	for i in D.AUFTRAEGE.size():
		if fertig >= int(D.AUFTRAEGE[i][3]) and not auftraege.any(func(e): return e["art"] == i):
			l.append(i)
	var i: int = l[g.randi() % l.size()]
	var braucht := {}
	var wert := 0.0
	for w in D.AUFTRAEGE[i][2]:
		var v: Array = D.AUFTRAEGE[i][2][w]
		# mit der Erfahrung werden die Aufträge größer
		var n := int(round(lerpf(v[0], v[1], g.randf()) * (1.0 + minf(fertig, 20) * 0.04)))
		n = maxi(1, n if n < 20 else int(round(n / 10.0)) * 10)
		braucht[w] = n
		wert += n * float(D.WARENWERT.get(w, 1.0))
	auftraege.append({"nr": nr, "art": i, "braucht": braucht, "lohn": maxi(40, int(round(wert * g.randf_range(1.0, 1.25) / 10.0)) * 10), "bis": h.world.time + FRIST})


## Bestellen; "" = geklappt
func bestellen(i: int) -> String:
	if i < 0 or i >= D.KATALOG.size():
		return "Das gibt es nicht"
	var e: Array = D.KATALOG[i]
	if hof() == null:
		return "Es fehlt ein Frachthof"
	if fertig < int(e[4]):
		return "Dafür müssen erst %d Aufträge erfüllt sein" % e[4]
	if credits < int(e[2]):
		return "Dafür fehlen noch %d Credits" % (int(e[2]) - credits)
	credits -= int(e[2])
	bestellt.append(i)
	return ""


func ablehnen(n: int) -> void:
	for e in auftraege:
		if e["nr"] == n:
			auftraege.erase(e)
			neu_ab = h.world.time + PAUSE
			return


func to_dict() -> Dictionary:
	return {"cr": credits, "f": fertig, "nr": nr, "a": auftraege.map(func(e): return [e["nr"], e["art"], e["braucht"], e["lohn"], snappedf(e["bis"], 0.1)]), "ab": snappedf(neu_ab, 0.1), "b": bestellt,
		"k": [kapsel["z"], snappedf(kapsel["t"], 0.01), kapsel["lohn"], kapsel["rein"]], "g": snappedf(genuss_bis, 0.1)}


func from_dict(d: Dictionary) -> void:
	credits = int(d.get("cr", 0))
	fertig = int(d.get("f", 0))
	nr = int(d.get("nr", 0))
	auftraege = []
	for e in d.get("a", []):
		if int(e[1]) >= D.AUFTRAEGE.size():
			continue
		var br := {}
		for w in e[2]:
			br[w] = int(e[2][w])
		auftraege.append({"nr": int(e[0]), "art": int(e[1]), "braucht": br, "lohn": int(e[3]), "bis": float(e[4])})
	neu_ab = float(d.get("ab", 0.0))
	bestellt = d.get("b", []).map(func(i): return int(i)).filter(func(i): return i < D.KATALOG.size())
	var k: Array = d.get("k", ["da", 0.0, 0, []])
	kapsel = {"z": str(k[0]), "t": float(k[1]), "lohn": int(k[2]), "rein": k[3].map(func(i): return int(i)).filter(func(i): return i < D.KATALOG.size())}
	genuss_bis = float(d.get("g", 0.0))

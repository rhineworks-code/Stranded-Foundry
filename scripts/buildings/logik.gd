extends "res://scripts/buildings/building.gd"
## Logikbaustein: rechnet mit den Zahlen auf den Kanälen und sendet das Ergebnis.

const Sig := preload("res://scripts/signale.gd")
const ARTEN := ["Vergleich", "Und", "Oder", "Nicht", "Rechnen", "Speicher", "Taktgeber", "Verzögerung"]
const HILFE := ["Sendet, wenn der Vergleich stimmt.", "Sendet 1, wenn beide Kanäle etwas führen.", "Sendet 1, wenn mindestens ein Kanal etwas führt.",
	"Sendet 1, solange der Kanal leer ist.", "Rechnet beide Werte zusammen.", "Merkt sich: Eingang 1 schaltet ein, Eingang 2 schaltet aus.",
	"Sendet einen kurzen Impuls nach jeder Pause.", "Gibt Eingang 1 erst weiter, wenn er so lange anliegt."]

var kanal := "B"           # Ausgang
var art := 0
var ein1 := "A"
var ein2 := ""             # "" = feste Zahl
var zahl := 0
var op := 0                # Vergleich: > < =   Rechnen: + − × ÷
var wert_durch := false    # Vergleich: den Wert von Eingang 1 weitergeben statt 1
var merk := false
var uhr := 0.0
var letzter := 0


func _zwei() -> int:
	return world.sig.wert(ein2) if ein2 != "" else zahl


func rechne(dt: float) -> int:
	var a: int = world.sig.wert(ein1)
	match art:
		0:
			return (a if wert_durch else 1) if Sig.stimmt(a, op, _zwei()) else 0
		1:
			return int(a != 0 and world.sig.wert(ein2) != 0)
		2:
			return int(a != 0 or world.sig.wert(ein2) != 0)
		3:
			return int(a == 0)
		4:
			var b := _zwei()
			match op:
				0: return a + b
				1: return a - b
				2: return a * b
			return a / b if b != 0 else 0
		5:
			if world.sig.wert(ein2) != 0:
				merk = false
			elif a != 0:
				merk = true
			return int(merk)
		6:
			uhr += dt
			if uhr >= maxf(0.2, zahl):
				uhr = 0.0
				return 1
			return 0
		7:
			uhr = uhr + dt if a != 0 else 0.0
			return a if uhr >= zahl else 0
	return 0


func sende(dt: float) -> int:
	letzter = clampi(rechne(dt), -999999999, 999999999) if power_sat > 0.1 and stun <= 0.0 else 0
	return letzter


func an() -> bool:
	return letzter != 0


func wants_power() -> bool:
	return true


func tick(_dt: float) -> void:
	working = power_sat > 0.1


func regler() -> Array:
	var l := [{"t": "Baustein", "k": "a", "wahl": range(ARTEN.size()).map(func(i): return [ARTEN[i], i]), "w": art}, {"t": HILFE[art]}]
	if art != 6:
		l.append({"t": "Eingang 1", "k": "e1", "stufen": Sig.stufen(""), "w": ein1})
	match art:
		0:
			l.append({"t": "", "k": "o", "wahl": [["größer als", 0], ["kleiner als", 1], ["gleich", 2]], "w": op})
			l.append({"t": "Eingang 2", "k": "e2", "stufen": Sig.stufen("Feste Zahl"), "w": ein2})
			if ein2 == "":
				l.append({"t": "Zahl", "k": "z", "zahl": zahl, "min": -99999, "max": 999999})
			l.append({"t": "Sendet", "k": "d", "wahl": [["1", 0], ["den Wert von Eingang 1", 1]], "w": int(wert_durch)})
		1, 2, 5:
			l.append({"t": "Eingang 2", "k": "e2", "stufen": Sig.stufen(""), "w": ein2 if ein2 != "" else "A"})
		4:
			l.append({"t": "", "k": "o", "wahl": [["+", 0], ["−", 1], ["×", 2], ["÷", 3]], "w": op})
			l.append({"t": "Eingang 2", "k": "e2", "stufen": Sig.stufen("Feste Zahl"), "w": ein2})
			if ein2 == "":
				l.append({"t": "Zahl", "k": "z", "zahl": zahl, "min": -99999, "max": 999999})
		6, 7:
			l.append({"t": "Pause" if art == 6 else "Dauer", "k": "z", "zahl": maxi(1, zahl), "min": 1, "max": 3600, "einheit": " s"})
	l.append({"t": "Sendet auf", "k": "k", "stufen": Sig.stufen(""), "w": kanal})
	return l


func einstellung() -> Dictionary:
	return {"k": kanal, "a": art, "e1": ein1, "e2": ein2, "z": zahl, "o": op, "d": int(wert_durch)}


func ohne_einstellung() -> Dictionary:
	return {"k": "B", "a": 0, "e1": "A", "e2": "", "z": 0, "o": 0, "d": 0}


func einstellen(d: Dictionary) -> Dictionary:
	if d.has("k") and Sig.pruefe(d["k"]) != "":
		kanal = str(d["k"])
	if d.has("e1") and Sig.pruefe(d["e1"]) != "":
		ein1 = str(d["e1"])
	if d.has("e2"):
		ein2 = Sig.pruefe(d["e2"])
	if d.has("a") and int(d["a"]) != art:
		art = clampi(int(d["a"]), 0, ARTEN.size() - 1)
		merk = false
		uhr = 0.0
		if art in [1, 2, 5] and ein2 == "":
			ein2 = "A" if ein1 != "A" else "B"
		if art in [6, 7]:
			zahl = maxi(1, zahl)
	zahl = clampi(int(d.get("z", zahl)), -99999, 999999)
	op = clampi(int(d.get("o", op)), 0, 3 if art == 4 else 2)
	wert_durch = int(d.get("d", int(wert_durch))) == 1
	return {}


func einstellung_text(d: Dictionary) -> String:
	return "%s auf Kanal %s" % [ARTEN[clampi(int(d.get("a", 0)), 0, ARTEN.size() - 1)], str(d.get("k", "B"))]


func info() -> String:
	var s := "%s\n" % ARTEN[art]
	if art != 6:
		s += "Kanal %s: %d\n" % [ein1, world.sig.wert(ein1)]
	if ein2 != "" and art in [0, 1, 2, 4, 5]:
		s += "Kanal %s: %d\n" % [ein2, world.sig.wert(ein2)]
	return s + "Ausgang %s: %d" % [kanal, letzter]


func save_state() -> Dictionary:
	return einstellung().merged({"m": merk, "u": snappedf(uhr, 0.01)})


func load_state(d: Dictionary) -> void:
	einstellen(d)
	merk = bool(d.get("m", false))
	uhr = float(d.get("u", 0.0))

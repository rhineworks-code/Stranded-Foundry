extends RefCounted
## Signaltechnik: 26 Kanäle (A bis Z), auf denen Zahlen unterwegs sind. Messfühler und Logikbausteine senden,
## jede Maschine kann auf einen Kanal hören. Senden mehrere auf demselben Kanal, zählt die Summe.
## Ausgewertet wird alle 0,1 Sekunden, jeweils mit den Werten des Schritts davor.

const TAKT := 0.1
const KANAELE := "ABCDEFGHIJKLMNOPQRSTUVWXYZ"

var world = null
var werte := {}                # Kanal -> Zahl (fehlt = 0)
var sender: Array = []         # Messfühler und Logikbausteine
var _t := 0.0


func wert(k: String) -> int:
	return int(werte.get(k, 0))


## Vergleich: op 0 größer, 1 kleiner, 2 gleich
static func stimmt(a: int, op: int, b: int) -> bool:
	return a > b if op == 0 else (a < b if op == 1 else a == b)


func leeren() -> void:
	werte = {}
	sender = []


func simulate(dt: float) -> void:
	if sender.is_empty():
		if not werte.is_empty():
			werte = {}
		return
	_t += dt
	if _t < TAKT:
		return
	_t = fmod(_t, TAKT)
	var neu := {}
	for b in sender:
		var w: int = b.sende(TAKT)
		if w != 0 and b.kanal != "":
			neu[b.kanal] = int(neu.get(b.kanal, 0)) + w
	werte = neu


## Auswahl aller Kanäle für regler.gd; leer = Text für „keiner“
static func stufen(leer: String) -> Array:
	var l := [[leer, ""]] if leer != "" else []
	for k in KANAELE:
		l.append(["Kanal " + k, k])
	return l


static func pruefe(k: Variant) -> String:
	var s := str(k)
	return s if s.length() == 1 and s in KANAELE else ""

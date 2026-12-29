extends RefCounted
## Feste und Störungen („Neue Heimat“). Der Server würfelt und schickt das Ereignis an alle (heimat_ereignis), der Ablauf
## hängt danach nur noch an der Weltzeit. Immer nur eins zur Zeit.

const D := preload("res://scripts/heimat/daten.gd")
const VON := 106.0               # Tageszeit, zu der ein Fest beginnt (Feierabend) …
const BIS := 246.0               # … und zu der die Letzten nach Hause gehen
const DUNKEL := 168.0            # ab da steigen Raketen
const NACHWIRKUNG := 2.0         # Tage gute Laune nach einem Fest
const GRIPPE := 24.0             # Sekunden, bis mit Medizin wieder einer gesund ist (ohne Ärzte)
const SUCHZEIT := 720.0          # danach findet die vermisste Person allein zurück
const GEFUNDEN := 3.2            # so nah muss man herangehen (Kacheln)
const HEISS := 420.0

var h = null                     # heimat.gd
var akt := {}                    # läuft gerade: {"id", "ab", "ende", …}
var naechstes := 0.0             # Weltzeit, ab der wieder gewürfelt wird
var letzte := {}                 # Kennung -> Weltzeit des letzten Endes
var froh_bis := 0.0              # gute Laune nach einem Fest
var kinder: Array = []           # Namen der hier geborenen Kinder
var krank := {}                  # Kennungen der Kranken
var gefeiert := 0
var _heilt := 0.0


func tag() -> float:
	return h.world.DAY_LENGTH


func uhr() -> float:
	return fmod(h.world.time, tag())


func laeuft(id: String) -> bool:
	return akt.get("id", "") == id and h.world.time >= float(akt["ab"])


## Wird gerade gefeiert?
func fest() -> bool:
	return not akt.is_empty() and D.EREIGNISSE[akt["id"]].get("fest", false) and h.world.time >= float(akt["ab"])


## Dunkel genug fürs Feuerwerk?
func feuerwerk() -> bool:
	return fest() and uhr() > DUNKEL and uhr() < BIS - 12.0


## Wo gesucht wird, oder null
func gesucht() -> Variant:
	return akt["ort"] if laeuft("vermisst") else null


## Aufschlag auf die Stimmung
func laune() -> float:
	var s := 0.0
	if h.world.time < froh_bis or fest():
		s += 0.12
	if not krank.is_empty():
		s -= 0.30 * krank.size() / maxf(1.0, h.siedler.size())
	if laeuft("vermisst"):
		s -= 0.05
	return s


## nächster Festbeginn: heute, wenn noch genug Zeit bleibt, sonst morgen
func festzeit() -> float:
	var z := uhr()
	var beginn: float = h.world.time - z + VON
	return beginn if z < VON - 30.0 else beginn + tag()


func _pause(id: String) -> bool:
	return letzte.has(id) and h.world.time - float(letzte[id]) < float(D.EREIGNISSE[id]["pause"]) * tag()


# ---------------------------------------------------------------- Ablauf
## je Sekunde
func tick() -> void:
	var w = h.world
	if akt.is_empty():
		if not Net.is_client() and h.siedler.size() >= 6 and h.schiff.is_empty():
			if naechstes <= 0.0:
				naechstes = w.time + 1.6 * tag()
			elif w.time >= naechstes:
				_wuerfeln()
		return
	var t: float = w.time
	if t < float(akt["ab"]):
		return
	if not akt.get("an", false):
		akt["an"] = true
		_beginn()
		if akt.is_empty():
			return
	match akt["id"]:
		"grippe":
			_grippe()
		"vermisst":
			if not Net.is_client() and w.hz._players().any(func(p): return (p[1] / 32.0).distance_to(akt["ort"]) < GEFUNDEN):
				Net.server_event("heimat_ereignis", [{"id": "gefunden"}])
				return
	if not akt.is_empty() and t >= float(akt["ende"]):
		_ende()


func _wuerfeln() -> void:
	var w = h.world
	naechstes = w.time + randf_range(1.5, 2.8) * tag()
	var n: int = h.siedler.size()
	# Jahrestag der ersten Landung geht vor
	if h.erste_landung > 0.0 and not _pause("landungstag") and w.time - h.erste_landung > 11.0 * tag():
		ausloesen("landungstag")
		return
	var l := []
	var summe := 0.0
	for id in D.EREIGNISSE:
		var e: Dictionary = D.EREIGNISSE[id]
		if e["gewicht"] <= 0.0 or n < int(e["ab"]) or _pause(id) or id == "duerre" and h.werte["wasser"] >= 0.75 or id == "grippe" and h.depots().is_empty():
			continue
		if id in ["hochzeit", "geburt"] and h.stimmung < 0.55:
			continue
		l.append([id, e["gewicht"]])
		summe += e["gewicht"]
	var z := randf() * summe
	for e in l:
		z -= e[1]
		if z <= 0.0:
			ausloesen(e[0])
			return


## Nur auf dem Server: Einzelheiten festlegen und an alle schicken
func ausloesen(id: String) -> bool:
	var w = h.world
	var d := {"id": id, "ab": w.time + 1.0}
	var e: Dictionary = D.EREIGNISSE[id]
	if e.get("fest", false):
		d["ab"] = festzeit()
		d["ende"] = d["ab"] + BIS - VON
	match id:
		"landungstag":
			d["tage"] = maxi(1, roundi((w.time - h.erste_landung) / tag()))
		"hochzeit":
			var a: Array = h.siedler.duplicate()
			a.shuffle()
			d["paar"] = [a[0]["id"], a[1]["id"]]
		"geburt":
			var frei: Array = D.KINDER.filter(func(k): return not k in kinder)
			d["name"] = (frei if not frei.is_empty() else D.KINDER)[randi() % maxi(1, (frei if not frei.is_empty() else D.KINDER).size())]
			d["ende"] = d["ab"] + 1.0
		"grippe":
			var a: Array = h.siedler.map(func(s): return s["id"])
			a.shuffle()
			d["krank"] = a.slice(0, clampi(roundi(a.size() * randf_range(0.14, 0.22)), 2, 24))
			d["ende"] = d["ab"] + 2.5 * tag()
		"vermisst":
			var ort = _verlaufen()
			if ort == null:
				return false
			d["ort"] = ort
			d["wer"] = h.siedler[randi() % h.siedler.size()]["id"]
			d["ende"] = d["ab"] + SUCHZEIT
		"duerre":
			d["ende"] = d["ab"] + HEISS
	Net.server_event("heimat_ereignis", [d])
	return true


## Eine Stelle weit draußen, an der man stehen kann
func _verlaufen() -> Variant:
	var w = h.world
	for i in 160:
		var p: Vector2 = h.mitte() + Vector2.from_angle(randf() * TAU) * randf_range(48.0, 84.0)
		var t := Vector2i(p.floor())
		if not w.slots.has(w.chunk_of(t)):
			continue
		var gut := true
		for y in range(-1, 2):
			for x in range(-1, 2):
				var q := t + Vector2i(x, y)
				if w.is_water(q) or w.is_rock(q) or w.building_at(q) != null or Data.deco_fest(w.deco_at(q)):
					gut = false
		if gut:
			return Vector2(t) + Vector2(0.5, 0.5)
	return null


## Kommt bei allen an (actions.gd, „heimat_ereignis“)
func starten(d: Dictionary) -> void:
	if d["id"] == "gefunden":
		if laeuft("vermisst"):
			var s = h.wer(int(akt["wer"]))
			_melde("%s ist gefunden und auf dem Weg nach Hause" % (s["name"] if s != null else "Die vermisste Person"), true)
			akt["gefunden"] = true
			froh_bis = maxf(froh_bis, h.world.time + tag())
			_ende()
		return
	if not akt.is_empty() or not D.EREIGNISSE.has(d["id"]):
		return
	akt = d.duplicate(true)
	if akt.has("ort") and akt["ort"] is Array:
		akt["ort"] = Vector2(akt["ort"][0], akt["ort"][1])
	if D.EREIGNISSE[akt["id"]].get("fest", false):
		var wann := "heute Abend" if float(akt["ab"]) - h.world.time < VON else "morgen Abend"
		_melde("%s: Gefeiert wird %s" % [titel(), wann], true)


func titel() -> String:
	return D.EREIGNISSE[akt["id"]]["name"] if not akt.is_empty() else ""


func text() -> String:
	if akt.is_empty():
		return ""
	var s: String = D.EREIGNISSE[akt["id"]]["text"]
	match akt["id"]:
		"landungstag":
			return "Vor %d Tagen kam das erste Schiff. Das muss gefeiert werden." % akt.get("tage", 12)
		"hochzeit":
			var a = h.wer(int(akt["paar"][0]))
			var b = h.wer(int(akt["paar"][1]))
			return s % [a["name"] if a != null else "Zwei", b["name"] if b != null else "Bewohner"]
		"geburt":
			return s % akt["name"]
		"grippe":
			return s % krank.size()
		"vermisst":
			var a = h.wer(int(akt["wer"]))
			return s % (a["name"] if a != null else "Jemand")
	return s


func _melde(t: String, gut := false) -> void:
	h.world.message.emit(t)
	h.neuigkeit = [t, h.world.time, gut]


func _beginn() -> void:
	match akt["id"]:
		"stadtfest":
			var n: int = h.siedler.size()
			if h.rationen() < n:
				_melde("Das Stadtfest fällt aus: Im Depot liegen nur %d von %d Rationen" % [h.rationen(), n])
				letzte.erase("stadtfest")
				akt = {}
				return
			h.entnehmen("ration", n)
			_melde("Das Stadtfest beginnt!", true)
		"landungstag", "hochzeit":
			_melde("%s: Das Fest beginnt!" % titel(), true)
		"geburt":
			kinder.append(akt["name"])
			froh_bis = maxf(froh_bis, h.world.time + tag())
			_melde(("%s ist geboren, das erste Kind dieses Planeten" if kinder.size() == 1 else "%s ist geboren. Willkommen!") % akt["name"], true)
			if not Net.is_client():
				h.world.on_produced("h_kind", 1)
		"grippe":
			krank = {}
			for id in akt["krank"]:
				krank[int(id)] = true
			_heilt = 0.0
			_melde("Grippe in der Siedlung: %d Leute sind krank" % krank.size())
		"vermisst":
			var s = h.wer(int(akt["wer"]))
			_melde("%s wird vermisst. Das letzte Signal ist markiert" % (s["name"] if s != null else "Jemand"))
		"duerre":
			_melde("Trockenheit: Alle brauchen doppelt so viel Wasser")


func _ende() -> void:
	var id: String = akt["id"]
	letzte[id] = h.world.time
	naechstes = maxf(naechstes, h.world.time + 0.8 * tag())
	if D.EREIGNISSE[id].get("fest", false):
		letzte["fest"] = h.world.time
		froh_bis = h.world.time + NACHWIRKUNG * tag()
		gefeiert += 1
		if not Net.is_client():
			h.world.on_produced("h_fest", 1)
	match id:
		"grippe":
			_melde("Alle sind wieder gesund", true)
			krank = {}
		"vermisst":
			if not akt.get("gefunden", false):
				_melde("Die vermisste Person hat allein zurückgefunden, ziemlich erschöpft")
		"duerre":
			_melde("Endlich Regen! Die Trockenheit ist vorbei", true)
			if not Net.is_client() and h.world.hz.weather == "clear":
				h.world.hz.set_weather("rain", 90.0)
	akt = {}


func _grippe() -> void:
	if krank.is_empty():
		_ende()
		return
	_heilt += 1.0
	var wie: float = GRIPPE * 24.0 / maxf(24.0, 8.0 + akt["krank"].size() * 4.0) * (1.0 - h.wirkung("arzt"))
	if _heilt < wie:
		return
	_heilt = 0.0
	if h.entnehmen("medicine", 1) == 1:
		krank.erase(krank.keys()[0])


## Stadtfest auf Wunsch (Fenster [F10]); "" = angesetzt
func hindernis_fest() -> String:
	if h.siedler.size() < int(D.EREIGNISSE["stadtfest"]["ab"]):
		return "Ab %d Bewohnern lohnt sich ein Stadtfest" % D.EREIGNISSE["stadtfest"]["ab"]
	if not akt.is_empty():
		return "Gerade steht schon etwas an: %s" % titel()
	if letzte.has("fest") and h.world.time - float(letzte["fest"]) < 3.0 * tag():
		return "Das letzte Fest ist noch keine drei Tage her"
	if h.rationen() < h.siedler.size():
		return "Dafür braucht das Depot %d Rationen" % h.siedler.size()
	return ""


# ---------------------------------------------------------------- Speichern
func to_dict() -> Dictionary:
	var a := akt.duplicate(true)
	if a.has("ort"):
		a["ort"] = [snappedf(a["ort"].x, 0.01), snappedf(a["ort"].y, 0.01)]
	return {"a": a, "n": snappedf(naechstes, 0.1), "l": letzte, "f": snappedf(froh_bis, 0.1), "k": kinder, "kr": krank.keys(), "g": gefeiert, "h": _heilt}


func from_dict(d: Dictionary) -> void:
	akt = d.get("a", {}).duplicate(true)
	if not D.EREIGNISSE.has(akt.get("id", "")):
		akt = {}
	if akt.has("ort"):
		akt["ort"] = Vector2(akt["ort"][0], akt["ort"][1])
	naechstes = float(d.get("n", 0.0))
	letzte = d.get("l", {}).duplicate()
	froh_bis = float(d.get("f", 0.0))
	kinder = d.get("k", []).duplicate()
	krank = {}
	for i in d.get("kr", []):
		krank[int(i)] = true
	gefeiert = int(d.get("g", 0))
	_heilt = float(d.get("h", 0.0))

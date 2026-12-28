extends "res://scripts/buildings/building.gd"
## Lagercontainer: bis zu Data.CONT_MAX stehen übereinander auf derselben Fläche und bilden zusammen ein Gebäude.
## Jeder Container (Ebene) hat sein eigenes Lager, an der einen Stirnseite den Eingang und gegenüber den Ausgang, beide
## in der Mitte. Container aus alten Spielständen sind schmaler (3 × 2) und haben an jeder Stirnseite zwei Öffnungen.
## Bänder am Boden docken an die unterste Ebene an, Vertikalbänder an alle Ebenen. Vorne (dir) ist der Ausgang der
## untersten Ebene; jede weitere kann gleich herum oder um 180° gedreht auf dem Stapel stehen.

var lager: Array = [{}]          # je Ebene: Gegenstand -> Anzahl; Ebene 0 steht am Boden
var summe: Array = [0]           # je Ebene: Gegenstände insgesamt
var um: Array = [false]          # je Ebene: umgedreht, also Ausgang hinten und Eingang vorne
var nur: Array = [""]            # je Ebene: nimmt nur diesen Gegenstand an ("" = alles)
var bis: Array = [Data.CONT_CAP] # je Ebene: höchstens so viele Teile annehmen
var rev := 0                     # ändert sich mit Zahl und Lage der Ebenen (für die Ansicht)


func ebenen() -> int:
	return lager.size()


## Höhe des ganzen Stapels in Kacheln
func hoehe() -> float:
	return lager.size() * Data.CONT_H


## frühere, schmale Bauart mit zwei Öffnungen je Stirnseite?
func schmal() -> bool:
	return mini(size.x, size.y) == 2


## Kennung der Bauform für die Ansicht: je Ebene 0 oder 1 (umgedreht), davor ein s bei der schmalen Bauart
func form() -> String:
	var s := "s" if schmal() else ""
	for u in um:
		s += "1" if u else "0"
	return s


# ---------- Öffnungen ----------
## Richtung, in die eine Ebene ausgibt
func aus_dir(l: int) -> int:
	return (dir + 2) % 4 if l < um.size() and um[l] else dir


## Was hat eine Ebene zur Kachel p hin? 1 = Eingang, 2 = Ausgang, 0 = nichts (Längsseite)
func anschluss(p: Vector2i, l: int) -> int:
	if l < 0 or l >= lager.size():
		return 0
	var r := Rect2i(pos, size)
	var d: Vector2i = Data.DIRS[aus_dir(l)]
	if r.has_point(p) or not (r.has_point(p - d) or r.has_point(p + d)):
		return 0
	if not schmal() and (p.y != pos.y + size.y / 2 if d.x != 0 else p.x != pos.x + size.x / 2):
		return 0
	return 2 if r.has_point(p - d) else 1


## Ebene um 180° drehen
func umdrehen(l: int) -> void:
	if l >= 0 and l < um.size():
		um[l] = not um[l]
		rev += 1
		world.belts_dirty = true


# ---------- Ebenen ----------
func frei(l: int) -> int:
	return maxi(0, int(bis[l]) - int(summe[l])) if l >= 0 and l < lager.size() else 0


## Nimmt diese Ebene den Gegenstand überhaupt an?
func passt(l: int, item: String) -> bool:
	return l >= 0 and l < lager.size() and (nur[l] == "" or nur[l] == item)


## n gleiche Teile in eine Ebene legen; gibt zurück, wie viele hineinpassten
func rein(l: int, item: String, n: int) -> int:
	n = mini(n, frei(l)) if passt(l, item) else 0
	if n > 0:
		lager[l][item] = int(lager[l].get(item, 0)) + n
		summe[l] = int(summe[l]) + n
	return maxi(n, 0)


## bis zu n Teile einer Art aus einer Ebene nehmen; gibt zurück, wie viele es waren
func raus(l: int, item: String, n: int) -> int:
	if l < 0 or l >= lager.size():
		return 0
	n = mini(n, int(lager[l].get(item, 0)))
	if n > 0:
		add_to(lager[l], item, -n)
		summe[l] = int(summe[l]) - n
	return n


## Gegenstand, der in einer Ebene am häufigsten liegt ("" = leer)
func haupt(l: int) -> String:
	var best := ""
	for k in lager[l]:
		if best == "" or int(lager[l][k]) > int(lager[l][best]):
			best = k
	return best


## noch einen Container obendrauf stellen, der in Richtung d ausgibt
func stapeln(d: int) -> void:
	lager.append({})
	summe.append(0)
	nur.append("")
	bis.append(Data.CONT_CAP)
	um.append(posmod(d - dir, 4) == 2)
	rev += 1


## obersten Container abnehmen; gibt seinen Inhalt zurück
func abnehmen() -> Dictionary:
	summe.pop_back()
	nur.pop_back()
	bis.pop_back()
	um.pop_back()
	rev += 1
	return lager.pop_back()


# ---------- Logistik (unterste Ebene) ----------
## Am Ausgang der untersten Ebene legt der Container von selbst auf die Bänder davor
func tick(dt: float) -> void:
	working = false
	if int(summe[0]) <= 0:
		return
	var a := aus_dir(0)
	for t in tueren(a):
		var nb = world.building_at(t)
		if nb == null or int(summe[0]) <= 0:
			continue
		var item: String = lager[0].keys()[0]
		if Data.is_belt(nb.type):
			if nb.type == "belt_lift":
				if not nb.nimmt_von(t - Data.DIRS[a]):
					continue
			elif Data.is_vertical(nb.type) or (nb.dir + 2) % 4 == a:
				continue               # Vertikalbänder holen selbst, ein entgegenkommendes Band liefert
			var n: int = mini(Data.STACK if nb.heap else 1, int(lager[0][item]))
			if nb.hand_over({"item": item, "n": n}, 0.0 if nb.dir == a else 0.5, nb.speed * dt, a):
				raus(0, item, n)
				working = true
		elif Data.is_splitter(nb.type) and nb.dir == a and nb.put(item, 1):
			raus(0, item, 1)
			working = true


## Kacheln vor den Öffnungen der Stirnseite in Richtung d
func tueren(d: int) -> Array:
	if not schmal():
		return [Data.front(pos, size, d)]
	var r := []
	var v: Vector2i = Data.DIRS[d]
	for t in tiles():
		if not Rect2i(pos, size).has_point(t + v):
			r.append(t + v)
	return r


func accepts(item: String) -> bool:
	return frei(0) > 0 and passt(0, item)


func insert(item: String) -> bool:
	return rein(0, item, 1) == 1


func outputs() -> Array:
	return lager[0].keys()


func take(item: String) -> bool:
	return raus(0, item, 1) == 1


func contents() -> Dictionary:
	var d := {}
	for l in lager:
		for k in l:
			d[k] = int(d.get(k, 0)) + int(l[k])
	return d


# ---------- Anzeige ----------
func slots_at(l: int) -> Array:
	var r := []
	if l < lager.size():
		var ks: Array = lager[l].keys()
		ks.sort_custom(func(a, b): return int(lager[l][a]) > int(lager[l][b]))
		for k in ks:
			r.append(["", k, lager[l][k]])
	return r


func ui_slots() -> Array:
	return slots_at(0)


const HIMMEL := ["Osten", "Süden", "Westen", "Norden"]

static func name_of(l: int) -> String:
	return "Ebene %d" % (l + 1)


func info_at(l: int) -> String:
	l = clampi(l, 0, lager.size() - 1)
	var s := "%s von %d · Belegt: %d / %d" % [name_of(l), lager.size(), int(summe[l]), int(bis[l])]
	s += "\nEingang im %s, Ausgang im %s" % [HIMMEL[(aus_dir(l) + 2) % 4], HIMMEL[aus_dir(l)]]
	if l == 0:
		s += "\nFörderbänder docken in der Mitte der Stirnseite an." if not schmal() else "\nFrühere Bauart mit zwei Öffnungen je Seite. Neu aufgestellt hat er einen Eingang und einen Ausgang in der Mitte."
	else:
		s += "\nVertikalbänder docken an diese Ebene an."
	if lager.size() < Data.CONT_MAX:
		s += "\nWeitere Container kannst du einfach obendrauf stellen (höchstens %d)." % Data.CONT_MAX
	return s


func info() -> String:
	return info_at(0)


func marken() -> Array:
	var l := []
	for k in lager.size():
		if nur[k] != "":
			l.append([nur[k], 0.0, false, k])
	return l


# ---------- Einstellungen (je Ebene) ----------
func regler_ebene(l: int) -> Array:
	if l >= lager.size():
		return []
	return [{"t": "%s: nur annehmen" % name_of(l), "k": "n", "teil": nur[l], "leer": "alles"},
		{"t": "Höchstens füllen bis", "k": "b", "zahl": bis[l], "min": 50, "max": Data.CONT_CAP, "um": 50}]


func einstellung_ebene(l: int) -> Dictionary:
	return {"n": nur[l], "b": bis[l]} if l >= 0 and l < lager.size() and (nur[l] != "" or int(bis[l]) != Data.CONT_CAP) else {}


func einstellung() -> Dictionary:
	return einstellung_ebene(0)


func ohne_einstellung() -> Dictionary:
	return {"n": "", "b": Data.CONT_CAP}


## d["l"]: gemeinte Ebene (ohne Angabe die unterste)
func einstellen(d: Dictionary) -> Dictionary:
	var l := clampi(int(d.get("l", 0)), 0, lager.size() - 1)
	var i := str(d.get("n", nur[l]))
	nur[l] = i if Data.items.has(i) else ""
	bis[l] = clampi(int(d.get("b", bis[l])), 10, Data.CONT_CAP)
	return {}


func nimmt_einstellung(t: String, _d: Dictionary) -> bool:
	return t in ["chest", "container"]


func einstellung_text(d: Dictionary) -> String:
	return ("nur " + Data.item_name(str(d["n"])) if str(d.get("n", "")) != "" else "alles") + ", bis %d" % int(d.get("b", Data.CONT_CAP))


# ---------- Speichern ----------
func save_state() -> Dictionary:
	var d := {"lv": lager, "um": um.map(func(u): return 1 if u else 0)}
	for l in lager.size():
		if not einstellung_ebene(l).is_empty():
			d["nur"] = nur.duplicate()
			d["bis"] = bis.duplicate()
			break
	if size != Data.building_size(type, dir):
		d["sz"] = [size.x, size.y]
	return d


func load_state(d: Dictionary) -> void:
	var alt := form()
	lager = []
	um = []
	summe = []
	var dreh: Array = d.get("um", [])
	for e in d.get("lv", []):
		var s := {}
		var n := 0
		for k in e:
			s[str(k)] = int(e[k])
			n += int(e[k])
		lager.append(s)
		summe.append(n)
		um.append(um.size() < dreh.size() and int(dreh[um.size()]) == 1)
		if lager.size() >= Data.CONT_MAX:
			break
	if lager.is_empty():
		lager = [{}]
		summe = [0]
		um = [false]
	nur = []
	bis = []
	for l in lager.size():
		var n: Array = d.get("nur", [])
		var b: Array = d.get("bis", [])
		nur.append(str(n[l]) if l < n.size() and Data.items.has(str(n[l])) else "")
		bis.append(clampi(int(b[l]), 10, Data.CONT_CAP) if l < b.size() else Data.CONT_CAP)
	if form() != alt:
		rev += 1
		if world != null:
			world.belts_dirty = true

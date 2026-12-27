extends "res://scripts/buildings/building.gd"
## Lagercontainer: bis zu Data.CONT_MAX stehen übereinander auf derselben Fläche und bilden zusammen ein Gebäude.
## Jeder Container (Ebene) hat sein eigenes Lager. Bänder und Greifarme erreichen nur die unterste Ebene,
## alle anderen werden über Vertikalbänder befüllt und geleert.

var lager: Array = [{}]          # je Ebene: Gegenstand -> Anzahl; Ebene 0 steht am Boden
var summe: Array = [0]           # je Ebene: Gegenstände insgesamt
var rev := 0                     # ändert sich mit der Zahl der Ebenen (für die Ansicht)


func ebenen() -> int:
	return lager.size()


## Höhe des ganzen Stapels in Kacheln
func hoehe() -> float:
	return lager.size() * Data.CONT_H


## Kennung der Bauform für die Ansicht
func form() -> String:
	return str(lager.size())


# ---------- Ebenen ----------
func frei(l: int) -> int:
	return Data.CONT_CAP - int(summe[l]) if l >= 0 and l < lager.size() else 0


## n gleiche Teile in eine Ebene legen; gibt zurück, wie viele hineinpassten
func rein(l: int, item: String, n: int) -> int:
	n = mini(n, frei(l))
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


## noch einen Container obendrauf stellen
func stapeln() -> void:
	lager.append({})
	summe.append(0)
	rev += 1


## obersten Container abnehmen; gibt seinen Inhalt zurück
func abnehmen() -> Dictionary:
	summe.pop_back()
	rev += 1
	return lager.pop_back()


# ---------- Logistik (unterste Ebene) ----------
func accepts(_item: String) -> bool:
	return int(summe[0]) < Data.CONT_CAP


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


static func name_of(l: int) -> String:
	return "Ebene %d" % (l + 1)


func info_at(l: int) -> String:
	l = clampi(l, 0, lager.size() - 1)
	var s := "%s von %d · Belegt: %d / %d" % [name_of(l), lager.size(), int(summe[l]), Data.CONT_CAP]
	if l == 0:
		s += "\nFörderbänder und Greifarme reichen an diese Ebene heran."
	else:
		s += "\nDiese Ebene erreichst du mit einem Vertikalband."
	if lager.size() < Data.CONT_MAX:
		s += "\nWeitere Container kannst du einfach obendrauf stellen (höchstens %d)." % Data.CONT_MAX
	return s


func info() -> String:
	return info_at(0)


# ---------- Speichern ----------
func save_state() -> Dictionary:
	return {"lv": lager}


func load_state(d: Dictionary) -> void:
	var alt := lager.size()
	lager = []
	summe = []
	for e in d.get("lv", []):
		var s := {}
		var n := 0
		for k in e:
			s[str(k)] = int(e[k])
			n += int(e[k])
		lager.append(s)
		summe.append(n)
		if lager.size() >= Data.CONT_MAX:
			break
	if lager.is_empty():
		lager = [{}]
		summe = [0]
	if lager.size() != alt:
		rev += 1
		if world != null:
			world.belts_dirty = true

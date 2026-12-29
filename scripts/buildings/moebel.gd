extends "res://scripts/buildings/building.gd"
## Einrichtung für selbst gebaute Häuser (Modus „Neue Heimat“): Bett, Tisch, Küchenzeile, Zimmerpflanze.


func raum() -> Dictionary:
	return world.heimat.raeume.von(self) if world.heimat != null else {}


func info() -> String:
	var r := raum()
	if r.is_empty():
		return ""
	var s := ""
	if type == "bed":
		var l: Array = world.heimat.bewohner(self)
		s = "Hier schläft %s.\n" % l[0]["name"] if not l.is_empty() else ("Noch frei.\n" if r["ok"] else "")
	if not r["ok"]:
		return s + r["grund"] + ".\nEin Haus baust du aus Hallenteilen [Y]: Boden, Wände, Tür und Dach."
	s += "Haus: %d Felder, %d Betten, gemütlich zu %d %%" % [r["felder"], r["betten"], int(r["gemuetlich"] * 100)]
	var fehlt := Data.Heimat.EINRICHTUNG.filter(func(t): return not r["sachen"].has(t))
	if not fehlt.is_empty():
		s += "\nGemütlicher mit: " + ", ".join(fehlt.map(func(t): return Data.item_name(t)))
	return s

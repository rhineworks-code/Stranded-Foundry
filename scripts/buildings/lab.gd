extends "res://scripts/buildings/building.gd"
## Labor: verbraucht Forschungspakete und erforscht die gewählte Technologie.

const PACK_MAX := 200
const KNAPP := 2              # so wenige Pakete im Nachbarlabor rufen den Greifarm …
const SCHUB := 8              # … oder so viel Unterschied zwischen beiden
const PACK_ARM := 30          # ab so vielen Paketen einer Sorte legen Greifarme nichts mehr nach

var packs := {}
var unit_active := false
var unit_tech := ""
var progress := 0.0


func _tech() -> Dictionary:
	var cur: String = world.current_research
	if cur == "":
		return {}
	return Data.TECHS[cur]


func _has_packs(t: Dictionary) -> bool:
	for p in t["packs"]:
		if packs.get(p, 0) <= 0:
			return false
	return true


func speed_factor() -> float:
	return world.research_speed() * m_tempo


func wants_power() -> bool:
	var t := _tech()
	return not t.is_empty() and (unit_active or _has_packs(t))


func accepts(item: String) -> bool:
	return item in Data.PACKS and packs.get(item, 0) < PACK_MAX


func insert(item: String) -> bool:
	if not accepts(item):
		return false
	add_to(packs, item, 1)
	return true


## Pakete, die ein Greifarm ins nächste Labor weitergibt. Er springt an, wenn dort eine Sorte knapp wird oder hier deutlich
## mehr liegt, und gleicht dann in einem Zug aus (schub merkt sich je Greifarm, welche Sorten gerade laufen). So hortet kein
## Labor, keines wird leer geräumt, und der Greifarm schaufelt nicht ununterbrochen einzelne Pakete.
## Was er schon in der Hand hat, zählt drüben mit. Zuerst kommt, was die laufende Forschung braucht.
func ueberschuss(ziel, hand := "", hand_n := 0, schub := {}) -> Array:
	var braucht: Array = _tech().get("packs", [])
	var l := []
	for p in Data.PACKS:
		var hier := int(packs.get(p, 0))
		var dort := int(ziel.packs.get(p, 0)) + (hand_n if p == hand else 0)
		var mehr := hier - dort
		if hier <= 0 or dort >= PACK_ARM or mehr < 2:
			schub.erase(p)
		elif dort <= KNAPP or mehr >= SCHUB:
			schub[p] = true
		# das letzte Paket geht weiter, wenn dieses Labor gerade arbeitet und das andere darauf wartet
		if schub.has(p) or (hier > 0 and dort == 0 and unit_active and not ziel.unit_active and p in braucht):
			l.append(p)
	if l.size() > 1:
		l.sort_custom(func(x, y):
			var bx: bool = x in braucht
			if bx != (y in braucht):
				return bx
			return int(ziel.packs.get(x, 0)) < int(ziel.packs.get(y, 0)))
	return l


func braucht_nachschub(item: String) -> bool:
	return int(packs.get(item, 0)) < PACK_ARM


func take(item: String) -> bool:
	if int(packs.get(item, 0)) <= 0:
		return false
	add_to(packs, item, -1)
	return true


func contents() -> Dictionary:
	return packs.duplicate()


func tick(dt: float) -> void:
	working = false
	var t := _tech()
	if t.is_empty():
		return
	if unit_active and unit_tech != world.current_research:
		# Forschung gewechselt: angefangene Einheit zählt für die neue Forschung
		unit_tech = world.current_research
	if not unit_active:
		if not _has_packs(t):
			return
		for p in t["packs"]:
			add_to(packs, p, -1)
		unit_active = true
		unit_tech = world.current_research
	if power_sat <= 0.0:
		return
	working = true
	var rate := power_sat * speed_factor()
	anim += dt * rate
	progress += dt * rate / float(t["time"])
	if progress >= 1.0:
		progress = minf(progress - 1.0, 0.99)
		unit_active = false
		for i in 1 + gratis_dazu(1):
			world.research_unit_done()


func ui_slots() -> Array:
	var r := []
	for p in Data.PACKS:
		r.append(["", p, packs.get(p, 0)])
	return r


func info() -> String:
	var cur: String = world.current_research
	var s := ""
	if cur == "":
		s = "Keine Forschung gewählt – Forschungsfenster öffnen [T]\n"
	else:
		var t: Dictionary = Data.TECHS[cur]
		var names := []
		for p in t["packs"]:
			names.append(Data.item_name(p))
		s = "Forscht: %s\nBenötigt je Einheit: %s\n" % [t["name"], ", ".join(names)]
		if not unit_active and not _has_packs(t):
			s += "⚠ Es fehlen Forschungspakete!\n"
	s += "Tempo dieses Labors: %d %%\nGreifarme zwischen Laboren verteilen die Pakete gleichmäßig" % int(speed_factor() * 100)
	return s


func save_state() -> Dictionary:
	return {"packs": packs, "active": unit_active, "progress": progress}


func load_state(d: Dictionary) -> void:
	packs = {}
	var pp: Dictionary = d.get("packs", {})
	for k in pp:
		packs[str(k)] = int(pp[k])
	# früher zählte das Labor seine Tempo-Module selbst
	if not d.has("_mod"):
		var l := []
		for e in [["speed_module_2", int(d.get("modules2", 0))], ["speed_module", int(d.get("modules", 0))]]:
			for i in e[1]:
				l.append(e[0])
		if not l.is_empty():
			d["_mod"] = l
	unit_active = bool(d.get("active", false))
	unit_tech = ""
	progress = float(d.get("progress", 0.0))


func entnehmen(item: String, n: int, _fach: String) -> int:
	return _aus(packs, item, n)

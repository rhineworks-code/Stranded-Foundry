extends RefCounted
## Sagt für jedes Gebäude, was ihm fehlt oder wo es klemmt, und führt Buch über alle Störungen.
## Reine Anzeige: verändert nichts an der Simulation und läuft bei jedem Mitspieler für sich.

const T := 32
# Art -> [Farbe, Rang (kleiner = dringender), erst zeigen nach Sekunden]
const KINDS := {
	"damage": [Color(1.0, 0.30, 0.25), 0, 0.0],
	"power": [Color(1.0, 0.34, 0.28), 1, 0.6],
	"fuel": [Color(1.0, 0.56, 0.18), 2, 0.6],
	"setup": [Color(0.80, 0.66, 1.0), 3, 0.6],       # etwas ist nicht eingestellt oder angeschlossen
	"wrong": [Color(1.0, 0.34, 0.28), 4, 2.0],        # falsches Teil klemmt
	"empty": [Color(0.72, 0.74, 0.78), 5, 1.0],       # Vorkommen erschöpft
	"missing": [Color(1.0, 0.82, 0.25), 6, 4.0],      # Zutat fehlt
	"weak": [Color(1.0, 0.72, 0.25), 7, 3.0],         # zu wenig Strom
	"full": [Color(0.42, 0.74, 1.0), 8, 6.0],         # Ausgang staut sich
	"worn": [Color(0.86, 0.58, 0.34), 9, 0.0],        # abgenutzt, läuft langsamer
}
const FUELED := ["burner_drill", "furnace", "generator", "burner_inserter", "boiler"]

var main = null
var known := {}              # Gebäude -> {"kind", "text", "item", "since"}
var shown: Array = []        # sichtbar gewordene Störungen: [[Gebäude, Eintrag], ...]
var _next := {}
var _i := 0


static func color(kind: String) -> Color:
	return KINDS[kind][0]


static func _r(kind: String, text: String, item := "") -> Dictionary:
	return {"kind": kind, "text": text, "item": item}


static func _nm(item: String) -> String:
	if Data.items.has(item):
		return Data.item_name(item)
	return Data.FLUIDS[item]["name"] if Data.FLUIDS.has(item) else item


## Störung eines Gebäudes oder {} wenn alles läuft
static func of(b) -> Dictionary:
	if b.type == "ship":
		return {}
	if b.stun > 0.0:
		return _r("damage", "Durch Blitzschlag lahmgelegt")
	if b.max_hp() > 0.0 and b.hp < b.max_hp() * 0.5:
		return _r("damage", "Beschädigt – Haltbarkeit %d %%" % int(100.0 * b.hp / b.max_hp()))
	if Data.is_flat_belt(b.type) and b.type != "teleport_belt":
		return {}
	var w = b.world
	if b.is_consumer() and b.type != "hypertube":
		if b.network < 0:
			return _r("power", "Kein Stromanschluss – mit [C] ein Kabel ziehen")
		if b.wants_power() and b.power_sat < 0.05:
			return _r("power", "Kein Strom im Netz – Generatoren prüfen")
	if b.type in FUELED and not b.has_fuel():
		if b.type == "boiler" and float(b.fluids.get("water", 0.0)) < 1.0:
			return _r("missing", "Es fehlt Wasser – Rohr zur Pumpe prüfen", "water")
		if not (b.type == "burner_drill" and b.exhausted) and not (b.type == "furnace" and b.src_count == 0):
			return _r("fuel", "Kein Brennstoff – Kohle oder Holz einfüllen", "coal")
	var r := {}
	match b.type:
		"burner_drill", "electric_drill", "electric_drill_2": r = _drill(b)
		"furnace", "electric_furnace", "electric_furnace_2", "shredder", "bale_press": r = _furnace(b)
		"assembler", "assembler_2", "assembler_3", "oil_refinery", "chemical_plant", "centrifuge", "fermenter", "greenhouse", "field": r = _assembler(b)
		"launch_pad":
			if b.z == "bereit" and b.hindernis() != "" and b.strom:
				r = _r("missing", b.hindernis(), "probe" if b.auftrag == 0 else "")
			elif not b.strom:
				r = _r("power", "Die Startrampe hat keinen Strom")
		"lab": r = _lab(b, w)
		"supply_depot":
			var leute: int = w.heimat.siedler.size() if w.heimat != null else 0
			if b.liter() < 1.0:
				r = _r("setup" if b.fnets.is_empty() else "missing", "Kein Rohr angeschlossen – Trinkwasser fehlt" if b.fnets.is_empty() else "Es fehlt Trinkwasser – Rohr zur Pumpe prüfen", "water")
			elif leute > 0 and b.rationen == 0:
				r = _r("missing", "Es fehlen Nahrungsrationen", "ration")
		"nursery", "water_works", "air_works", "feeder":
			var f: String = b.fehlt()
			if f == "water":
				r = _r("setup" if b.fnets.is_empty() else "missing", "Kein Rohr angeschlossen – es fehlt Wasser" if b.fnets.is_empty() else "Es fehlt Wasser – Rohr zur Pumpe prüfen", "water")
			elif Data.items.has(f):
				r = _r("missing", "Futter fehlt – Gemüse, Beeren oder Getreide einfüllen" if b.type == "feeder" else "Es fehlt %s" % Data.item_name(f), f)
		"boiler":
			if float(b.fluids.get("water", 0.0)) < 1.0:
				r = _r("missing", "Es fehlt Wasser – Rohr zur Pumpe prüfen", "water")
		"steam_engine":
			if b.fnets.is_empty():
				r = _r("setup", "Kein Rohr angeschlossen")
			elif float(b.fluids.get("steam", 0.0)) < 1.0:
				r = _r("missing", "Es fehlt Dampf – Kessel prüfen", "steam")
			elif b.network < 0:
				r = _r("setup", "Noch kein Kabel – mit [C] eins zum Netz ziehen")
		"bio_plant":
			if not b.has_fuel() and b.sprit() < 1.0:
				r = _r("fuel", "Kein Brennstoff – Grünhäcksel, Grünbriketts, Holz oder Blätter einfüllen", "mulch")
			elif b.network < 0:
				r = _r("setup", "Noch kein Kabel – mit [C] eins zum Netz ziehen")
		"steam_turbine":
			if b.fnets.is_empty():
				r = _r("setup", "Kein Rohr angeschlossen")
			elif float(b.fluids.get("hot_steam", 0.0)) < 1.0:
				r = _r("missing", "Es fehlt Heißdampf – Kernreaktor prüfen", "hot_steam")
			elif b.network < 0:
				r = _r("setup", "Noch kein Kabel – mit [C] eins zum Netz ziehen")
		"nuclear_reactor":
			if b.alt >= b.ALT_MAX and b.energy <= 0.0:
				r = _r("full", "Voll mit abgebrannten Stäben – mit einem Greifarm herausholen", "spent_rod")
			elif not b.has_fuel():
				r = _r("fuel", "Keine Brennstäbe", "fuel_rod")
			elif float(b.fluids.get("water", 0.0)) < 1.0:
				r = _r("missing", "Es fehlt Wasser – Rohr zur Pumpe prüfen", "water")
		"pipe_riser":
			if not b.fertig():
				r = _r("setup", "Darüber fehlt eine Decke")
		"pipe_tunnel":
			if b.gegen() == null:
				r = _r("setup", "Kein Gegenstück – ein zweites Tunnelrohr in gleicher Richtung setzen")
		"rail_pylon":
			if b.mates().is_empty():
				r = _r("setup", "Kein Gleis angeschlossen")
		"rail_station":
			if b.mates().is_empty():
				r = _r("setup", "Kein Gleis angeschlossen – Bahnstütze vor oder hinter den Bahnhof bauen")
		"power_switch":
			if world_netze(b) < 2:
				r = _r("setup", "Braucht ein Kabel zu jedem der beiden Netze")
		"generator", "solar_panel", "wind_turbine", "accumulator":
			if b.network < 0:
				r = _r("setup", "Noch kein Kabel – mit [C] eins zum Netz ziehen")
		"offshore_pump":
			if b.fnets.is_empty():
				r = _r("setup", "Kein Rohr angeschlossen")
		"pumpjack":
			if b.wells.is_empty():
				r = _r("setup", "Keine Ölquelle unter der Pumpe")
			elif b.fnets.is_empty():
				r = _r("setup", "Kein Rohr angeschlossen")
			elif float(b.fluids.get("crude_oil", 0.0)) >= b.fluid_cap("crude_oil") - 1.0:
				r = _r("full", "Rohöl staut sich – wird nicht abgenommen", "crude_oil")
		"hypertube":
			if b.other_end() == null:
				r = _r("setup", "Noch keine Verbindung zur zweiten Station")
			elif b.network < 0:
				r = _r("setup", "Kein Stromanschluss – hier kann man nur aussteigen")
			elif not b.powered():
				r = _r("power", "Kein Strom im Netz – Generatoren prüfen")
		"hypertube_pylon":
			if b.mates().is_empty():
				r = _r("setup", "Trägt noch keine Röhre")
		"gun_turret", "missile_turret":
			if b.ammo + b.titan <= 0:
				r = _r("missing", "Es fehlen Raketen", "rocket") if b.rakete else _r("missing", "Es fehlt Munition", "ammo")
		"teleport_belt":
			if b.mate() == null:
				r = _r("setup", "Nicht verbunden – im Fenster „Verbinden“ wählen")
			elif not b.items.is_empty() and b.mate().power_sat < 0.05:
				r = _r("power", "Die Gegenstelle hat keinen Strom")
		_:
			if Data.is_inserter(b.type):
				r = _inserter(b)
			elif Data.is_vertical(b.type):
				var vs: Array = b.stoerung()
				if not vs.is_empty():
					r = _r(vs[0], vs[1], str(b.items[0]["item"]) if vs[0] == "full" else "")
	if r.is_empty() and b.is_consumer() and b.wants_power() and b.power_sat < 0.6:
		return _r("weak", "Zu wenig Strom (%d %%) – läuft langsamer" % int(b.power_sat * 100))
	if r.is_empty() and b.matt():
		return _r("worn", "Abgenutzt – arbeitet 25 % langsamer. Eine Wartungsstation hilft")
	return r


static func _filter_leer(b) -> bool:
	return b.art == 1 and b.filter.all(func(i): return i == "")


static func world_netze(b) -> int:
	return b.world.power.nb.get(b, []).size()


static func _drill(b) -> Dictionary:
	if b.exhausted:
		return _r("empty", "Vorkommen erschöpft")
	if b.out_item == "":
		return {}
	var n := _nm(b.out_item)
	var t = b.world.building_at(b.front_tile())
	if t == null:
		return _r("setup", "Kein Band und keine Kiste vor der Ausgabe", b.out_item)
	if Data.is_belt(t.type):
		if (t.dir + 2) % 4 == b.dir:
			return _r("setup", "Das Band läuft dem Bohrer entgegen", b.out_item)
		return _r("full", "%s staut sich – das Band ist voll" % n, b.out_item)
	if t.type == "container":
		return _r("full", "Der Container vor dem Bohrer ist voll", b.out_item)
	if t.type == "chest":
		return _r("full", "Die Kiste vor dem Bohrer ist voll", b.out_item)
	return _r("full", "%s nimmt gerade kein %s mehr an" % [Data.item_name(t.type), n], b.out_item)


static func _furnace(b) -> Dictionary:
	if b.out_count >= b.OUT_MAX:
		return _r("full", "%s wird nicht abgeholt (Ausgang voll)" % _nm(b.out_item), b.out_item)
	if b.src_count == 0:
		if b.type == "shredder":
			return _r("missing", "Es fehlen Blätter oder Holz zum Häckseln", "leaves")
		if b.type == "bale_press":
			return _r("missing", "Es fehlt Grünhäcksel zum Pressen", "mulch")
		return _r("missing", "Es fehlt Erz zum Schmelzen", "iron_ore")
	var rec: Dictionary = b.tab[b.src_item]
	if b.src_count < int(rec["in"]):
		return _r("missing", "Es fehlt %s (%d von %d)" % [_nm(b.src_item), b.src_count, int(rec["in"])], b.src_item)
	if b.out_count > 0 and b.out_item != rec["out"]:
		return _r("full", "Erst muss %s aus dem Ausgang" % _nm(b.out_item), b.out_item)
	return {}


static func _assembler(b) -> Dictionary:
	if b.recipe == "":
		return _r("setup", "Kein Rezept gewählt")
	var rec: Dictionary = Data.recipes[b.recipe]
	if b.out_count + int(rec["out"]) > b.OUT_MAX:
		return _r("full", "%s wird nicht abgeholt (Ausgang voll)" % _nm(Data.produkt(b.recipe)), Data.produkt(b.recipe))
	var fehlt := []
	var first := ""
	for k in rec["in"]:
		var have: int = b.inputs.get(k, 0)
		if have < int(rec["in"][k]):
			fehlt.append("%s (%d von %d)" % [_nm(k), have, int(rec["in"][k])])
			if first == "":
				first = k
	var fin: Dictionary = rec.get("fin", {})
	for f in fin:
		if float(b.fluids.get(f, 0.0)) < float(fin[f]):
			fehlt.append(_nm(f))
			if first == "":
				first = f
	if not fehlt.is_empty():
		return _r("missing", "Es fehlt " + ", ".join(fehlt), first)
	var fout: Dictionary = rec.get("fout", {})
	for f in fout:
		if float(b.fluids.get(f, 0.0)) + float(fout[f]) > b.fluid_cap(f):
			return _r("full", "%s staut sich – wird nicht abgenommen" % _nm(f), f)
	return {}


static func _lab(b, w) -> Dictionary:
	if w.current_research == "":
		return _r("setup", "Keine Forschung gewählt [T]")
	if b.unit_active:
		return {}
	var fehlt := []
	var first := ""
	for p in Data.TECHS[w.current_research]["packs"]:
		if int(b.packs.get(p, 0)) < 1:
			fehlt.append(_nm(p))
			if first == "":
				first = p
	return _r("missing", "Es fehlt " + ", ".join(fehlt), first) if not fehlt.is_empty() else {}


static func _inserter(b) -> Dictionary:
	var s = b.source()
	var t = b.target()
	if t == null:
		return _r("setup", "Vor dem Greifarm ist nichts, wo er ablegen kann", b.hand)
	if s == null and b.hand == "":
		return _r("setup", "Hinter dem Greifarm ist nichts zum Greifen")
	if _filter_leer(b) and b.hand == "":
		return _r("setup", "Filter „Nur diese“ ist leer – im Fenster einen Gegenstand wählen")
	if b.hand != "" and b.phase >= 1.0:
		if _never(t, b.hand):
			return _r("wrong", "Klemmt: %s kann %s nicht gebrauchen" % [Data.item_name(t.type), _nm(b.hand)], b.hand)
		return _r("full", "Wartet mit %s – %s ist voll" % [_nm(b.hand), Data.item_name(t.type)], b.hand)
	return {}


## Kann dieses Ziel das Teil überhaupt je annehmen?
static func _never(t, item: String) -> bool:
	match t.type:
		"chest":
			return t.nur != "" and t.nur != item
		"container":
			return not t.passt(0, item)
		"assembler", "assembler_2", "assembler_3", "oil_refinery", "chemical_plant", "centrifuge", "fermenter", "greenhouse", "field":
			return t.recipe == "" or not Data.recipes[t.recipe]["in"].has(item)
		"bio_plant":
			return not item in Data.PLANT_FUEL or (t.fuel > 0 and t.fuel_item != item)
		"furnace", "electric_furnace", "electric_furnace_2", "shredder", "bale_press":
			if Data.FUEL_VALUE.has(item) and not t.tab.has(item):
				return t.electric or (t.fuel > 0 and t.fuel_item != item)
			return not t.tab.has(item) or (t.src_count > 0 and t.src_item != item)
		"lab":
			return not item in Data.PACKS
	return false


## Staut sich ein Band, sagt diese Zeile, woran es am Ende liegt
static func belt_text(b) -> String:
	if b.items.is_empty() or b._rest_n != b.items.size():
		return ""
	var e = b
	var n := 0
	while n < 400:
		var nb = e.next_belt()
		if nb == null or nb == b or nb.items.is_empty() or nb._rest_n != nb.items.size():
			break
		e = nb
		n += 1
	var was := _nm(str(e.items[0]["item"]))
	var wo := "hier" if n == 0 else "%d Felder weiter" % n
	if e.next_belt() != null:
		return "Stau – %s geht es nicht weiter" % wo
	var v = b.world.building_at(e.pos + e.dir_vec())
	if v != null and Data.is_splitter(v.type) and v.geregelt() and v.wege(str(e.items[0]["item"])) == [[], []]:
		return "Stau – der Bandteiler %s hat für %s keinen Ausgang" % ["vorne" if n == 0 else wo, was]
	if v != null and Data.is_splitter(v.type):
		return "Stau – der Bandteiler %s ist voll" % wo
	if v != null and v.type == "container" and v.anschluss(e.pos, 0) != 1:
		return "Stau – der Container %s hat an dieser Seite keinen Eingang" % ("vorne" if n == 0 else wo)
	if v != null and (v.type == "container" and not v.passt(0, str(e.items[0]["item"])) or v.type == "chest" and v.nur != "" and v.nur != str(e.items[0]["item"])):
		return "Stau – %s %s nimmt %s nicht an (Filter)" % ["der Container" if v.type == "container" else "die Kiste", "vorne" if n == 0 else wo, was]
	if v != null and v.type == "container":
		return "Stau – der Container %s ist voll" % ("vorne" if n == 0 else wo)
	return "Stau – am Bandende (%s) nimmt niemand %s ab" % [wo, was]


# ---------------------------------------------------------------- Buchführung
## Jedes Gebäude wird etwa einmal je Sekunde geprüft
func update(dt: float, now: float) -> void:
	var l: Array = main.world.buildings
	var n := mini(l.size(), int(ceil(l.size() * minf(dt, 0.25) * 1.3)) + 1)
	while n > 0:
		n -= 1
		if _i >= l.size():
			_finish(now)
			_i = 0
			break
		var b = l[_i]
		_i += 1
		if Data.is_flat_belt(b.type) and b.type != "teleport_belt" and b.hp >= b.full_hp * 0.5 and b.stun <= 0.0:
			continue
		if b.matt():
			_matt_n += 1
		var r := of(b)
		if r.is_empty():
			continue
		var old: Dictionary = known.get(b, {})
		r["since"] = old["since"] if not old.is_empty() and old["kind"] == r["kind"] else now
		_next[b] = r


var _matt_n := 0
var _matt_alt := 0               # davon hat der Spieler schon erfahren
var _matt_t := -9999.0

## Meldung, sobald Maschinen abgenutzt sind; höchstens alle zehn Minuten und nur, wenn es mehr geworden sind
func _matt_melden(now: float) -> void:
	var n := _matt_n
	_matt_n = 0
	if n > _matt_alt and now - _matt_t > 600.0:
		_matt_t = now
		_matt_alt = n
		main.world.message.emit("%s abgenutzt und %s 25 %% langsamer. Eine Wartungsstation macht sie wieder fit." % (["1 Maschine ist", "arbeitet"] if n == 1 else ["%d Maschinen sind" % n, "arbeiten"]))
	_matt_alt = mini(_matt_alt, n)


func _finish(now: float) -> void:
	_matt_melden(now)
	known = _next
	_next = {}
	shown = []
	for b in known:
		if now - float(known[b]["since"]) >= float(KINDS[known[b]["kind"]][2]):
			shown.append([b, known[b]])


func clear() -> void:
	known = {}
	_next = {}
	shown = []
	_i = 0
	_matt_n = 0
	_matt_alt = 0
	_matt_t = -9999.0


## Störungen zusammengefasst: [{"type", "kind", "item", "text", "list": [Gebäude, ...]}, ...], Dringendes zuerst
func groups() -> Array:
	var g := {}
	for e in shown:
		var b = e[0]
		var r: Dictionary = e[1]
		var key := "%s|%s|%s" % [b.type, r["kind"], r["item"] if r["kind"] != "missing" or r["item"] != "" else r["text"]]
		if not g.has(key):
			g[key] = {"type": b.type, "kind": r["kind"], "item": r["item"], "text": r["text"], "list": []}
		g[key]["list"].append(b)
	var out: Array = g.values()
	out.sort_custom(func(a, b):
		var ra: int = KINDS[a["kind"]][1]
		var rb: int = KINDS[b["kind"]][1]
		return ra < rb if ra != rb else a["list"].size() > b["list"].size())
	return out

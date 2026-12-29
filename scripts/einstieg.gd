extends RefCounted
## Erste Schritte: führt vom Absturz bis zur ersten Montagemaschine. Zu jedem Ziel gibt es kleine Teilschritte.
## Was erledigt ist, wird am Stand der Welt abgelesen, nicht an einer Reihenfolge: So klappt die Führung auch nach dem Laden,
## im Mehrspieler und wenn jemand vorgreift.

const T := 32.0
const LETZTES := 7                # bis zu diesem Ziel (Stahl) führt die Karte, dort noch die erste Montagemaschine

var main = null
var liste: Array = []             # [{"t": Titel, "h": Hilfe, "ok": erledigt, "z": Ziel in der Welt oder {}, "hell": was die Oberfläche hervorhebt}]
var jetzt := -1                   # Nummer des Schritts, der dran ist
var titel := ""
var fertig_t := 0.0               # Schlusskarte: so lange noch zeigen
var _start := Vector2.INF         # hier stand die Figur am Anfang
var _gelaufen := false
var _platz := {}                  # Rohstoff -> [Zeitpunkt, Bauplatz, Erzfeld, Standort der Figur]
var _aktiv := false
var _montage := false             # die erste Montagemaschine hat etwas gebaut


func on_new_world() -> void:
	liste = []
	jetzt = -1
	_start = Vector2.INF
	_gelaufen = false
	_platz = {}
	_aktiv = false
	_montage = false
	fertig_t = 0.0


func an() -> bool:
	return Settings.fuehrung and main.world != null and main.world.goals_done <= LETZTES and not _montage


## Ziele für die Anzeige in der Welt (Aufbau wie aura.targets)
func ziele() -> Array:
	return [liste[jetzt]["z"]] if an() and jetzt >= 0 and not liste[jetzt]["z"].is_empty() else []


func update(dt: float) -> void:
	fertig_t = maxf(0.0, fertig_t - dt)
	if not an():
		if _aktiv and Settings.fuehrung and main.world.goals_done >= LETZTES:
			fertig_t = 9.0
		_aktiv = false
		liste = []
		jetzt = -1
		return
	_aktiv = true
	var p: Vector2 = main.player_pos / T
	if _start == Vector2.INF:
		_start = p
	_gelaufen = _gelaufen or p.distance_to(_start) > 4.0
	liste = []
	match main.world.goals_done:
		0: _erz()
		1: _sonar()
		2: _platten(Data.RES_IRON, "Eisen", "iron_plate", 50)
		3: _platten(Data.RES_COPPER, "Kupfer", "copper_plate", 30)
		4: _labor()
		5: _strom()
		6: _forschung()
		7: _montagemaschine()
	if Eingabe.pad:
		for s in liste:
			s["h"] = _fuer_pad(s["h"])
			if s["z"].has("tip"):
				s["z"]["tip"] = _fuer_pad(s["z"]["tip"])
	jetzt = -1
	for i in liste.size():
		if not liste[i]["ok"]:
			jetzt = i
			break
	titel = ["Eisenerz von Hand", "Bodenschätze suchen", "Eisenplatten schmelzen", "Kupferplatten schmelzen", "Das erste Labor", "Strom fürs Labor", "Die erste Forschung", "Die erste Montagemaschine"][main.world.goals_done]


func _dazu(t: String, h: String, ok: bool, z := {}, hell := "") -> void:
	liste.append({"t": t, "h": h, "ok": ok, "z": z, "hell": hell})


## Mauswörter für den Controller; die Tasten in Klammern setzt Eingabe selbst um
static func _fuer_pad(s: String) -> String:
	for p in [["Klick auf ", "Wähl "], ["klick auf ", "wähl "], ["darauf klicken", "auswählen"], ["Klick ", "Wähl "], ["klick ", "wähl "], ["anklicken", "anwählen"], [" oder die rechte Maustaste", ""]]:
		s = s.replace(p[0], p[1])
	return s


static func _z(pos: Vector2, name_: String, tip: String, h := 1.2, b = null, was := "") -> Dictionary:
	var d := {"id": "fuehrung", "pos": pos, "name": name_, "tip": tip, "h": h}
	if b != null:
		d["b"] = b
		d["was"] = was
	return d


## „Nimm … aus der Leiste“ oder „aus dem Inventar“
func _nimm(id: String) -> String:
	var w = main.world
	if id in w.hotbar.slice(0, w.hotbar_size()):
		return "Nimm „%s“ unten aus der Leiste" % Data.item_name(id)
	return "Öffne das Inventar [Tab] und klick auf „%s“" % Data.item_name(id)


# ---------------------------------------------------------------- Hilfen
func _n(id: String) -> int:
	return main.world.inv_count(id)


func _alle(arten: Array) -> Array:
	return main.world.buildings.filter(func(b): return b.type in arten)


func _naechstes(l: Array):
	var best = null
	for b in l:
		if best == null or b.center_px().distance_squared_to(main.player_pos) < best.center_px().distance_squared_to(main.player_pos):
			best = b
	return best


func _mitte(b) -> Vector2:
	return b.center_px() / T


## Was fehlt an Grundstoffen, um das von Hand zu bauen?
func fehlt(rid: String) -> String:
	var inv: Dictionary = main.world.inventory.duplicate()
	var roh := {}
	_rohstoffe(rid, 1, inv, roh, 0)
	var s := []
	for k in roh:
		s.append("%d × %s" % [roh[k], Data.item_name(k)])
	return ", ".join(s)


func _rohstoffe(rid: String, n: int, inv: Dictionary, roh: Dictionary, tiefe: int) -> void:
	var rec: Dictionary = Data.recipes[rid]
	for k in rec["in"]:
		var brauch: int = int(rec["in"][k]) * ceili(float(n) / float(rec["out"]))
		var da: int = mini(int(inv.get(k, 0)), brauch)
		inv[k] = int(inv.get(k, 0)) - da
		brauch -= da
		if brauch <= 0:
			continue
		if tiefe > 5 or not Data.recipes.has(k) or not Data.hand_craftable(k) or Data.HAND_SMELT.has(k):
			roh[k] = int(roh.get(k, 0)) + brauch
		else:
			_rohstoffe(k, brauch, inv, roh, tiefe + 1)


## Schritt „herstellen“: fertig, sobald eins im Gepäck ist oder schon steht
func _herstellen(id: String, da: bool, wozu := "") -> void:
	var f: String = "" if main.can_craft(id) else fehlt(id)
	var h := "[Tab] öffnet das Handwerk. Such dort „%s“ und klick auf die 1.%s" % [Data.item_name(id), wozu]
	var z := {}
	if f != "":
		h = "Dafür fehlen noch: %s." % f
		var o = _ofen_mit(f)
		if o != null:
			h += " Im Ofen liegt schon etwas bereit."
			z = _z(_mitte(o), "OFEN", "anklicken: Platten entnehmen", 1.6, o, "leeren")
		elif "Stein" in f and not "Steinziegel" in f:
			h += " Stein steckt in Felsbrocken: davorstellen und [Leertaste] halten."
			z = _deko("FELSBROCKEN", func(v): return v in Data.DECO_ROCKS)
		elif "platte" in f:
			h += " Die Öfen liefern nach, solange Erz und Brennstoff da sind." if not _alle(["furnace"]).is_empty() else " Platten lassen sich im Handwerk [Tab] auch von Hand aus Erz schmelzen, nur langsamer."
	_dazu("%s herstellen" % Data.item_name(id), h, da or _n(id) > 0, z, "bau:" + id if f == "" else "")


## Ofen, in dem etwas von dem liegt, was fehlt
func _ofen_mit(f: String):
	return _naechstes(_alle(["furnace", "electric_furnace", "electric_furnace_2"]).filter(func(o): return o.out_count > 0 and Data.item_name(o.out_item) in f))


## Nächstes sichtbares Erzfeld und ein Bauplatz für den Bohrer darauf
func _erzfeld(rt: int) -> Array:
	var w = main.world
	var jz: float = w.time
	var um := Vector2i((main.player_pos / T).floor())
	if _platz.has(rt):
		var a: Array = _platz[rt]
		if absf(jz - a[0]) < 2.5 or (a[1].x > -9999 and Vector2(um - a[3]).length() < 3.0 and w.resource_type(a[2]) == rt and w.building_at(a[2]) == null and w.can_place("burner_drill", a[1], 0) == ""):
			return a
	var c := Vector2i(w.center())
	var best := INF
	var feld := Vector2i(-99999, 0)
	for y in range(c.y - 60, c.y + 61):
		for x in range(c.x - 60, c.x + 61):
			var t := Vector2i(x, y)
			var d := Vector2(t - um).length_squared()
			if d < best and w.resource_type(t) == rt and w.building_at(t) == null:
				best = d
				feld = t
	var platz := Vector2i(-99999, 0)
	if best < INF:
		var s := Data.building_size("burner_drill", 0)
		var bn := 0
		var bd := INF
		for y in range(feld.y - 6, feld.y + 7):
			for x in range(feld.x - 6, feld.x + 7):
				var n := 0
				for q in s.y:
					for r in s.x:
						n += int(w.resource_type(Vector2i(x + r, y + q)) == rt)
				if n == 0:
					continue
				# lieber dort, wo der Ofen vor den Auswurf passt
				n += 50 * int(w.can_place("furnace", Vector2i(x + s.x, y + (s.y - Data.building_size("furnace", 0).y) / 2), 0) == "")
				if n < bn:
					continue
				var d := Vector2(Vector2i(x, y) - um).length_squared()
				if n == bn and d >= bd:
					continue
				if w.can_place("burner_drill", Vector2i(x, y), 0) == "":
					bn = n
					bd = d
					platz = Vector2i(x, y)
	_platz[rt] = [jz, platz, feld, um]
	return _platz[rt]


func _bohrt(b, rt: int) -> bool:
	for t in b.area:
		if main.world.resource_type(t) == rt:
			return true
	return b.out_item == Data.RES_ITEM[rt]


func _brennstoff() -> bool:
	return Data.FUEL_VALUE.keys().any(func(k): return _n(k) > 0)


## Hinweis, woher Brennstoff kommt, mit dem nächsten Baum als Ziel
func _befeuern(b, was: String, ok: bool) -> void:
	if ok or _brennstoff():
		_dazu("%s befeuern" % was, "Klick den %s an und leg Holz oder Kohle hinein: einfach im Fenster unten darauf klicken." % was, ok, _z(_mitte(b), was.to_upper(), "anklicken und befüllen", 1.6, b, "brennstoff"))
		return
	_dazu("Brennstoff besorgen", "Fäll einen Baum: davorstellen und [Leertaste] halten. Holz brennt, Kohle hält doppelt so lange.", false, _deko("BAUM", Data.deco_is_tree))


## nächster Baum oder Felsbrocken als Ziel
func _deko(name_: String, passt: Callable) -> Dictionary:
	var w = main.world
	var p := Vector2i((main.player_pos / T).floor())
	var best := INF
	var wo := Vector2.INF
	for y in range(-16, 17):
		for x in range(-16, 17):
			var l := Vector2(x, y).length_squared()
			if l < best and passt.call(w.deco_at(p + Vector2i(x, y))):
				best = l
				wo = Vector2(p + Vector2i(x, y)) + Vector2(0.5, 0.5)
	return {} if wo == Vector2.INF else _z(wo, name_, "[Leertaste] halten", 1.8)


# ---------------------------------------------------------------- Schritte je Ziel
func _erz() -> void:
	var da: bool = int(main.world.produced.get("iron_ore", 0)) > 0
	var e := _erzfeld(Data.RES_IRON)
	var z := {} if e[2].x < -9999 else _z(Vector2(e[2]) + Vector2(0.5, 0.5), "EISENERZ", "[Leertaste] halten zum Abbauen", 0.4)
	var nah: bool = not z.is_empty() and (main.player_pos / T).distance_to(z["pos"]) < 4.0
	var lauf := "%s läuft, %s zielt." % [char(Eingabe.STICK_L), char(Eingabe.STICK_R)] if Eingabe.pad else "[W] [A] [S] [D] laufen, das Mausrad zoomt."
	_dazu("Umsehen", lauf + " [V] wechselt in die Ich-Ansicht und zurück.", _gelaufen or da, z)
	_dazu("Zum Eisenerz gehen", "Folge der Markierung. Das Band oben am Bildschirm zeigt die Richtung.", nah or da, z)
	_dazu("10 Erz abbauen", "Zeig auf das Erz und halte [Leertaste] oder die rechte Maustaste.", false, z)


func _sonar() -> void:
	var s = main.ship
	_dazu("Sonar-Roboter losschicken", "[J] schickt ihn los, von überall. Er deckt Kupfer, Kohle und Stein rund um die %s auf. Was er findet, steht auf der Karte [M]." % Data.schiff, false, {} if s == null else _z(_mitte(s), Data.schiff, "anklicken oder [J]", 3.0))


func _platten(rt: int, name_: String, platte: String, ziel: int) -> void:
	var w = main.world
	var bohrer: Array = _alle(["burner_drill", "electric_drill", "electric_drill_2"]).filter(func(b): return _bohrt(b, rt))
	var b = _naechstes(bohrer)
	var e := _erzfeld(rt)
	if b == null and e[2].x < -9999:
		_dazu("%s suchen" % name_, "Der Sonar-Roboter ist noch unterwegs oder braucht einen neuen Auftrag [J]. Funde erscheinen auf der Karte [M].", false)
		return
	if b == null and _n("burner_drill") == 0:
		_herstellen("burner_drill", false)
	var platz: Dictionary = {} if e[2].x < -9999 else _z(Vector2(e[1]) + Vector2(Data.building_size("burner_drill", 0)) * 0.5 if e[1].x > -9999 else Vector2(e[2]) + Vector2(0.5, 0.5), "%s-BOHRER" % name_.to_upper(), "hier aufstellen", 0.6)
	_dazu("Bohrer aufs %s stellen" % ("Eisenerz" if rt == Data.RES_IRON else "Kupfererz"), _nimm("burner_drill") + " und setz ihn auf das Erz. [R] dreht ihn, der Pfeil zeigt, wo das Erz herauskommt.", b != null, platz, "leiste:burner_drill")
	if b == null:
		_dazu("Bohrer befeuern", "", false)
		_dazu("Ofen davorstellen", "", false)
		_dazu("%d %splatten schmelzen" % [ziel, name_], "", false)
		return
	_befeuern(b, "Bohrer", b.type != "burner_drill" or b.has_fuel())
	# Ofen am Auswurf, auch über ein Band hinweg gilt: irgendein Ofen, der dieses Erz schon hat
	var o = w.building_at(b.front_tile())
	var ofen = o if o != null and o.type in ["furnace", "electric_furnace", "electric_furnace_2"] else null
	if ofen == null:
		for f in _alle(["furnace", "electric_furnace", "electric_furnace_2"]):
			if f.src_item == Data.RES_ITEM[rt] or f.out_item == platte:
				ofen = f
	if ofen == null and _n("furnace") == 0:
		_herstellen("furnace", false)
	var vorn := Vector2(b.front_tile() + b.dir_vec() * ((Data.building_size("furnace", 0).x - 1) / 2)) + Vector2(0.5, 0.5)
	_dazu("Ofen vor den Bohrer stellen", _nimm("furnace") + " und setz ihn auf das markierte Feld. Der Bohrer wirft das Erz vorne aus, direkt in den Ofen.", ofen != null, _z(vorn, "OFEN", "hier aufstellen", 0.6), "leiste:furnace")
	if ofen == null:
		_dazu("%d %splatten schmelzen" % [ziel, name_], "", false)
		return
	_befeuern(ofen, "Ofen", ofen.type != "furnace" or ofen.has_fuel() or ofen.out_count > 0)
	_dazu("%d %splatten schmelzen" % [ziel, name_], "Klick den Ofen an und nimm die Platten heraus. Ein zweiter Bohrer mit Ofen macht es doppelt so schnell. Zwischendurch Brennstoff nachlegen.", false, _z(_mitte(ofen), "OFEN", "anklicken: Platten entnehmen", 1.6, ofen, "leeren" if ofen.out_count > 0 else ""))


func _labor() -> void:
	var l = _naechstes(_alle(["lab"]))
	_herstellen("lab", l != null, " Die Zwischenteile entstehen dabei von selbst.")
	_dazu("Labor aufstellen", _nimm("lab") + ". Setz es dorthin, wo noch Platz für mehr ist: Die Fabrik wächst drumherum.", l != null, {}, "leiste:lab")


func _strom() -> void:
	var l = _naechstes(_alle(["lab"]))
	if l == null:
		_labor()
		return
	var quellen: Array = main.world.buildings.filter(func(b): return b.is_generator())
	var g = _naechstes(quellen)
	_herstellen("generator", g != null)
	_dazu("Generator aufstellen", _nimm("generator") + ". Am einfachsten steht er direkt neben dem Labor: Gebäude, die sich berühren, teilen sich den Strom.", g != null, _z(_mitte(l), "LABOR", "Generator daneben stellen", 2.4), "leiste:generator")
	if g == null:
		_dazu("Generator befeuern", "", false)
		_dazu("Labor anschließen", "", false)
		return
	_befeuern(g, "Generator", g.type != "generator" or g.has_fuel())
	var verbunden: bool = l.network >= 0 and l.network == g.network
	var h := "Drück [C], klick den Generator an, dann das Labor. Das Kabel kostet Kupferkabel."
	if not verbunden and _n("copper_cable") == 0:
		h = "Stell zuerst Kupferkabel her [Tab]. Dann [C] drücken, Generator anklicken, Labor anklicken."
	_dazu("Labor anschließen", h, verbunden, _z(_mitte(l), "LABOR", "Kabel [C] vom Generator hierher", 2.4))
	if verbunden:
		_dazu("Auf Strom warten", "Die Lampe am Labor wird grün, sobald genug Strom fließt.", false, _z(_mitte(l), "LABOR", "", 2.4))


func _forschung() -> void:
	var w = main.world
	var l = _naechstes(_alle(["lab"]))
	_dazu("Forschung wählen", "[T] öffnet die Forschung. Klick auf „Automatisierung“.", w.current_research != "", {}, "tech:automation")
	var im_labor: int = 0
	for b in _alle(["lab"]):
		im_labor += int(b.packs.get("red_science", 0)) + int(b.unit_active)
	var units: int = int(w.research_units.get("automation", 0))
	var rest: int = maxi(0, int(Data.TECHS["automation"]["cost"]) - units - im_labor)
	var f := fehlt("red_science")
	_dazu("Rote Pakete herstellen", ("%d fehlen noch. Im Handwerk [Tab] unter „Forschung“: rotes Paket aus Kupferplatte und Zahnrad." % rest) if f == "" else "Für das nächste Paket fehlen: %s." % f, _n("red_science") > 0 or rest == 0, {}, "bau:red_science" if f == "" else "")
	_dazu("Pakete ins Labor legen", "Klick das Labor an und leg die roten Pakete hinein.", rest == 0, {} if l == null else _z(_mitte(l), "LABOR", "anklicken und Pakete einlegen", 2.4, l, "pakete"))
	_dazu("Abwarten", "Das Labor arbeitet, solange es Strom und Pakete hat. Zeit, Holz und Kohle nachzulegen.", false)


func _montagemaschine() -> void:
	var w = main.world
	var ms := _alle(Data.ASSEMBLERS)
	var a = _naechstes(ms)
	for b in ms:
		if b.out_count > 0 or b.working:
			_montage = true
			fertig_t = 9.0
	_herstellen("assembler", a != null, " Sie baut ab jetzt für dich.")
	_dazu("Montagemaschine aufstellen", _nimm("assembler") + ". Neben dem Labor oder dem Generator bekommt sie gleich Strom ab.", a != null, {}, "leiste:assembler")
	if a == null:
		_dazu("Rezept wählen", "", false)
		_dazu("Kiste und Greifarm davor", "", false)
		return
	var z := _z(_mitte(a), "MONTAGEMASCHINE", "anklicken", 2.6)
	_dazu("Rezept wählen", "Klick sie an und wähl zum Beispiel Zahnräder.", a.recipe != "", z)
	_dazu("Strom anschließen", "Mit [C] ein Kabel ziehen oder Wand an Wand neben ein Gebäude mit Strom stellen.", a.network >= 0, z)
	var arm := false
	for g in w.buildings:
		if Data.is_inserter(g.type):
			var t = g.target()
			arm = arm or (t != null and t.type in Data.ASSEMBLERS)
	var g_id := "inserter" if w.is_unlocked("inserter") else "burner_inserter"
	var hilfe := "Eine Kiste mit Eisenplatten, davor ein Greifarm, der zur Maschine zeigt. Er holt hinten und legt vorne ab, [R] dreht ihn."
	var hell := "leiste:" + (g_id if not _alle(["chest"]).is_empty() else "chest")
	for id in ["chest", g_id]:
		if _n(id) == 0 and _alle([id]).is_empty():
			hilfe = "Stell im Handwerk [Tab] eine Kiste und einen %s her. Die Kiste füllst du mit Eisenplatten, der Greifarm legt sie in die Maschine." % Data.item_name(g_id)
			hell = "bau:" + id
			break
	_dazu("Kiste und Greifarm davor", hilfe, arm, z, hell)
	_dazu("Das erste Teil abwarten", "Von hier an läuft es von selbst: Bänder bringen Nachschub, Greifarme verteilen, Maschinen bauen.", false, z)

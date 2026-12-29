extends "res://scripts/buildings/building.gd"
## Förderband: transportiert Gegenstände in Laufrichtung, mit Kurven. Vier Stufen (Data.BELT_SPEED).
## Gleiche Teile dürfen zu Stapeln (bis Data.STACK) übereinander liegen: Stapelgreifarme legen sie so ab,
## und auf dem Hyperspeed-Band rücken dicht folgende Teile von selbst zusammen.


var items: Array = []    # [{ "item": String, "p": float, "n": int, "k": int }] vorderster zuerst; k = zuletzt bewegt; v: siehe building.gd, auslauf_weg()
var curve := 0           # 0 gerade, 1 Eingang rechts, -1 Eingang links
var speed := 2.0         # Kacheln pro Sekunde
var gap := 0.25          # Mindestabstand zweier Teile
var cap := 4             # Plätze je Kachel
var heap := false        # stapelt gleiche Teile von selbst
var zulauf := 0.0        # nur Optik: Steigung des Auslaufbands einer Maschine davor (view3d.gd)
var _rest_n := -1        # Zahl der Teile, wenn alles steht (-1: in Bewegung)


func _init_building() -> void:
	set_tier(Data.tier(type))


func set_tier(t: int) -> void:
	speed = Data.BELT_SPEED[t]
	gap = Data.BELT_GAP[t]
	cap = int(round(1.0 / gap))
	heap = t >= 3


## Kachel, auf der die Teile herauskommen, und die davor
func ende() -> Vector2i:
	return pos


func vorne() -> Vector2i:
	return ende() + dir_vec()


## Darf ein Teil von Kachel t auf dieses Band? Ein Förderlift nimmt nur auf seinem Eingangsstockwerk etwas an
func nimmt_von(t: Vector2i) -> bool:
	return type != "belt_lift" or input_tile() == t


func _speist(b) -> bool:
	return b != null and Data.is_belt(b.type) and (b.type != "belt_lift" or b.vorne() == pos)


func update_curve() -> void:
	curve = 0
	var behind = world.building_at(pos - dir_vec())
	if _speist(behind) and behind.dir == dir:
		return
	var lt: Vector2i = pos + Data.DIRS[(dir + 3) % 4]
	var rt: Vector2i = pos + Data.DIRS[(dir + 1) % 4]
	var l = world.building_at(lt)
	var r = world.building_at(rt)
	var l_in: bool = _speist(l) and l.dir == (dir + 1) % 4
	var r_in: bool = _speist(r) and r.dir == (dir + 3) % 4
	if r_in and not l_in:
		curve = 1
	elif l_in and not r_in:
		curve = -1


func input_tile() -> Vector2i:
	if curve == 1:
		return pos + Data.DIRS[(dir + 1) % 4]
	if curve == -1:
		return pos + Data.DIRS[(dir + 3) % 4]
	return pos - dir_vec()


func can_insert_at(p: float) -> bool:
	if items.size() >= cap:
		return false
	for it in items:
		if absf(it["p"] - p) < gap - 0.001:
			return false
	return true


func insert_at(item: String, p: float, n := 1, weg := Vector3.ZERO) -> void:
	var idx := items.size()
	for i in items.size():
		if items[i]["p"] < p:
			idx = i
			break
	_rest_n = -1
	var it := {"item": item, "p": p, "n": n, "k": world.tick_no}
	if weg != Vector3.ZERO:
		it["v"] = weg
	items.insert(idx, it)


## Stapel, auf den n weitere gleiche Teile in der Nähe von p noch passen (-1: keiner)
func _heap_at(item: String, p: float, n: int) -> int:
	for i in items.size():
		var it: Dictionary = items[i]
		if it["item"] == item and absf(float(it["p"]) - p) < gap and int(it["n"]) + n <= Data.STACK:
			return i
	return -1


## n gleiche Teile bei p auflegen; merge: notfalls auf einen gleichen Stapel legen
func try_put(item: String, p: float, n := 1, merge := false) -> bool:
	if can_insert_at(p):
		insert_at(item, p, n)
		return true
	if merge or heap:
		var i := _heap_at(item, p, n)
		if i >= 0:
			items[i]["n"] = int(items[i]["n"]) + n
			return true
	return false


## Übergabe vom vorigen Band: over = Strecke, die das Teil in diesem Schritt schon zu weit ist.
## So laufen Teile über Bandgrenzen hinweg gleichmäßig schnell.
## aus: Seite des Gebäudes, aus dem das Teil kommt (-1: von einem anderen Band)
func hand_over(it: Dictionary, entry: float, over: float, aus := -1) -> bool:
	var q := entry
	if entry == 0.0 and over > 0.0:
		q = over
		if not items.is_empty():
			q = clampf(float(items[-1]["p"]) - gap, 0.0, over)
	if aus >= 0 and can_insert_at(q):
		insert_at(it["item"], q, int(it["n"]), auslauf_weg(aus, dir, q))
		return true
	return try_put(it["item"], q, int(it["n"])) or (q > entry and try_put(it["item"], entry, int(it["n"])))


func find_slot(p: float) -> float:
	for off in [0.0, 0.25, -0.25, 0.375, -0.375]:
		var q := clampf(p + off, 0.0, 0.875)
		if can_insert_at(q):
			return q
	return -1.0


func accepts(item: String) -> bool:
	return find_slot(0.5) >= 0.0 or (heap and _heap_at(item, 0.5, 1) >= 0)


func insert(item: String) -> bool:
	return drop(item, 1)


## Ablage durch einen Greifarm: n gleiche Teile als ein Stapel
func drop(item: String, n: int, merge := false) -> bool:
	var q := find_slot(0.5)
	if q >= 0.0:
		insert_at(item, q, n)
		return true
	return try_put(item, 0.5, n, merge)


func outputs() -> Array:
	var r := []
	for it in items:
		if not r.has(it["item"]):
			r.append(it["item"])
	return r


func take(item: String) -> bool:
	for i in items.size():
		if items[i]["item"] == item:
			items[i]["n"] = int(items[i]["n"]) - 1
			if items[i]["n"] <= 0:
				items.remove_at(i)
				_rest_n = -1
			return true
	return false


func contents() -> Dictionary:
	var d := {}
	for it in items:
		add_to(d, it["item"], int(it["n"]))
	return d


func tick(dt: float) -> void:
	var n := items.size()
	if n == 0:
		return
	if n != _rest_n:
		_pass_on(_advance(speed * dt))
	elif float(items[0]["p"]) >= 1.0:
		_pass_on(0.0)              # Stau: nur das vorderste Teil will weiter


## Band, an das dieses abgibt (für die Reihenfolge der Simulation)
func next_belt():
	var nb = world.building_at(pos + dir_vec())
	return nb if nb != null and Data.is_belt(nb.type) and (nb.dir + 2) % 4 != dir else null


## Teile vorrücken. Rückgabe: Strecke, die das vorderste Teil über das Bandende hinaus wäre
func _advance(step: float, end := 1.0) -> float:
	var n := items.size()
	if n == _rest_n:
		return 0.0                 # Stau: seit dem letzten Schritt hat sich nichts geändert
	var over := 0.0
	var now: int = world.tick_no
	var moved := false
	var limit := end
	for it: Dictionary in items:
		var p: float = it["p"]
		if it["k"] != now:         # sonst in diesem Schritt schon auf dem vorigen Band bewegt
			it["k"] = now
			var q := p + step
			if q > limit:
				if limit == end:
					over = q - end
				q = limit
			if q > p:
				it["p"] = q
				p = q
				moved = true
		else:
			moved = true
		limit = p - gap
	_rest_n = -1 if moved else n
	return over


## vorderstes Teil weitergeben, wenn es am Ende angekommen ist
func _pass_on(over: float) -> void:
	if float(items[0]["p"]) < 1.0:
		return
	var n := items.size()
	_give(over)
	if items.size() != n:
		_rest_n = -1


func _give(over: float) -> void:
	var hier := ende()
	var nb = world.building_at(hier + dir_vec())
	if nb == null:
		return
	if Data.is_belt(nb.type):
		if ((nb.dir + 2) % 4 == dir and nb.type != "belt_lift") or not nb.nimmt_von(hier):
			return
		var entry := 0.0 if (nb.dir == dir or nb.input_tile() == hier) else 0.5
		if nb.hand_over(items[0], entry, over):
			items.remove_at(0)
	# Maschinen nehmen nichts direkt vom Band – dafür gibt es Greifarme
	elif Data.is_splitter(nb.type):
		if nb.dir == dir and nb.put(items[0]["item"], int(items[0]["n"]), hier):
			items.remove_at(0)
	elif nb.type == "container":
		if nb.anschluss(hier, 0) != 1:
			return                 # hinein geht es nur durch die Eingänge an der Stirnseite
		var c: Dictionary = items[0]
		c["n"] = int(c["n"]) - nb.rein(0, c["item"], int(c["n"]))
		if int(c["n"]) <= 0:
			items.remove_at(0)
	elif nb.type in ["chest", "recycler", "supply_depot"]:
		var it: Dictionary = items[0]
		while int(it["n"]) > 0 and nb.accepts(it["item"]) and nb.insert(it["item"]):
			it["n"] = int(it["n"]) - 1
		if int(it["n"]) <= 0:
			items.remove_at(0)


## Position eines Gegenstands (Fortschritt p) in Weltkoordinaten
func item_pos(p: float) -> Vector2:
	var local: Vector2
	if curve == 0:
		local = Vector2((p - 0.5) * T, 0)
	else:
		var th := PI + p * PI * 0.5
		local = Vector2(16, 16) + Vector2(cos(th), sin(th)) * 16.0
		if curve == -1:
			local.y = -local.y
	return center_px() + local.rotated(dir * PI * 0.5)


func ui_slots() -> Array:
	var r := []
	var d := contents()
	for k in d:
		r.append(["", k, d[k]])
	return r


func info() -> String:
	return "%s Felder je Sekunde\nInhalt: %s" % [str(speed).trim_suffix(".0"), dict_text(contents())]


func save_state() -> Dictionary:
	var l := []
	for it in items:
		var e := {"item": it["item"], "p": snappedf(it["p"], 0.0001)}
		if int(it["n"]) > 1:
			e["n"] = int(it["n"])
		l.append(e)
	return {"items": l}


func load_state(d: Dictionary) -> void:
	_rest_n = -1
	items = []
	for it in d.get("items", []):
		items.append({"item": str(it["item"]), "p": float(it["p"]), "n": clampi(int(it.get("n", 1)), 1, Data.STACK), "k": -1})

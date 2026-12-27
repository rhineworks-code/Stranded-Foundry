extends "res://scripts/buildings/building.gd"
## Drohnenzentrale: Baudrohnen holen Material aus Kisten, Containern und Stationen im Umkreis, bauen Vorgemerktes,
## reparieren Schäden und bringen Spielern, was auf ihrer Wunschliste steht.
## Aufträge vergibt nur der Server (Net.server_event "bd_los" / "bd_da"); geflogen wird überall gleich.

const Bauwerk := preload("res://scripts/bau/bauwerk.gd")
const Teile := preload("res://scripts/bau/teile.gd")
const RADIUS := 40.0
const DROHNEN_MAX := 24
const TEMPO := 11.0            # Kacheln je Sekunde
const LAGER := ["chest", "container", "rail_station", "truck_station", "drone_port"]
const TRAGLAST := 50

var drohnen := 0
var fluege: Array = []         # [{"id", "a": Art, "l": [x, y] Lager, "z": [x, y] Ziel, "h": Höhe am Ziel, "i": {Gegenstand: Zahl}, "x": Zusatz, "t": Zeit, "da": schon abgeliefert}]
var bauen := true
var pflegen := true
var liefern := true
var rest := {}                 # Material, das eine Drohne nicht verbauen konnte
var fertig_n := 0              # erledigte Aufträge
var _id := 1
var _cd := 0.0
var _lager: Array = []
var _lager_t := 0.0


func daheim() -> int:
	return maxi(0, drohnen - fluege.size())


func tempo() -> float:
	return TEMPO * (1.0 + world.bonus("drohnen"))


func accepts(item: String) -> bool:
	return item == "build_drone" and drohnen < DROHNEN_MAX


func insert(item: String) -> bool:
	if not accepts(item):
		return false
	drohnen += 1
	return true


func contents() -> Dictionary:
	var d := rest.duplicate()
	if drohnen > 0:
		d["build_drone"] = drohnen
	for f in fluege:
		if not f["da"]:
			for i in f["i"]:
				add_to(d, i, int(f["i"][i]))
	return d


func outputs() -> Array:
	return []


func take(item: String) -> bool:
	if item == "build_drone" and daheim() > 0:
		drohnen -= 1
		return true
	if int(rest.get(item, 0)) > 0:
		add_to(rest, item, -1)
		return true
	return false


func wants_power() -> bool:
	return drohnen > 0


func in_reichweite(p: Vector2) -> bool:
	return p.distance_to(center_px() / T) <= RADIUS


# ---------------------------------------------------------------- Flug
static func _p(a: Array) -> Vector2:
	return Vector2(float(a[0]), float(a[1]))


func strecken(f: Dictionary) -> Array:
	var h := center_px() / T
	var l := _p(f["l"]) if not f["l"].is_empty() else h
	var z := _p(f["z"])
	return [h.distance_to(l), l.distance_to(z), z.distance_to(h)]


## Zeitpunkte: Material geholt, Ziel erreicht, Arbeit getan, wieder zu Hause
func zeiten(f: Dictionary) -> Array:
	var s := strecken(f)
	var v := tempo()
	var a: float = s[0] / v + (0.6 if s[0] > 0.1 else 0.0)
	var b: float = a + s[1] / v + 0.3
	return [a, b, b + (1.4 if f["a"] == "pflege" else 0.7), b + 0.7 + s[2] / v + 0.4]


## Ort einer Drohne: [Punkt in Kacheln, Höhenanteil 0..1, trägt sie etwas?, Arbeitet sie?]
func ort(f: Dictionary) -> Array:
	var h := center_px() / T
	var l := _p(f["l"]) if not f["l"].is_empty() else h
	var z := _p(f["z"])
	var q := zeiten(f)
	var t: float = f["t"]
	if t < q[0] and h != l:
		var k := clampf(t / maxf(0.01, q[0] - 0.6), 0.0, 1.0)
		return [h.lerp(l, k), sin(k * PI) * 0.8 + 0.2 if k < 1.0 else 0.25, false, false]
	if t < q[1]:
		var k := clampf((t - q[0]) / maxf(0.01, q[1] - q[0]), 0.0, 1.0)
		return [l.lerp(z, k), sin(k * PI) * 0.75 + 0.25, true, false]
	if t < q[2]:
		return [z, 0.25, false, true]
	var k := clampf((t - q[2]) / maxf(0.01, q[3] - q[2]), 0.0, 1.0)
	return [z.lerp(h, k), sin(k * PI) * 0.8 + 0.2, false, false]


func tick(dt: float) -> void:
	working = false
	for f in fluege.duplicate():
		f["t"] = float(f["t"]) + dt
		working = true
		var q := zeiten(f)
		if not f["da"] and float(f["t"]) >= q[1] and not Net.is_client():
			Net.server_event("bd_da", [pos.x, pos.y, int(f["id"])])
		if float(f["t"]) >= q[3]:
			fluege.erase(f)
	if Net.is_client() or power_sat < 0.3 or daheim() <= 0:
		return
	_cd -= dt
	if _cd > 0.0:
		return
	_cd = 0.25
	if bauen and (_bauauftrag() or _teilauftrag() or _kabelauftrag()):
		return
	if pflegen:
		_pflegeauftrag()


# ---------------------------------------------------------------- Aufträge (nur Server)
func lager() -> Array:
	if world.time - _lager_t > 2.0 or world.time < _lager_t:
		_lager_t = world.time
		_lager = world.buildings.filter(func(b): return b.type in LAGER and in_reichweite(b.center_px() / T))
	return _lager


## Lager, in dem all das liegt (das nächste am Ziel), sonst null
func finde(was: Dictionary, z: Vector2):
	if not rest.is_empty() and was.keys().all(func(i): return int(rest.get(i, 0)) >= int(was[i])):
		return self
	var best = null
	var bd := INF
	for b in lager():
		if not is_instance_valid(b) or world.building_at(b.pos) != b:
			continue
		var d: Dictionary = b.contents()
		var ok := true
		for i in was:
			ok = ok and int(d.get(i, 0)) >= int(was[i])
		var e: float = (b.center_px() / T).distance_to(z)
		if ok and e < bd:
			bd = e
			best = b
	return best


## Schon unterwegs, auch von einer anderen Zentrale?
func _vergeben(key: String) -> bool:
	return world.time - float(world.bd_ziele.get(key, -999.0)) < 90.0


func _los(art: String, b, z: Vector2, h: float, was: Dictionary, x, key: String) -> void:
	world.bd_ziele[key] = world.time
	Net.server_event("bd_los", [pos.x, pos.y, art, [] if b == null else [b.pos.x, b.pos.y], [z.x, z.y], h, was, x, key])


func _bauauftrag() -> bool:
	var best = null
	var bd := INF
	for p in world.geister:
		var e: Array = world.geister[p]
		var s := Data.building_size(e[0], int(e[1]))
		var m := Vector2(world.unten(p)) + Vector2(s) * 0.5
		if not in_reichweite(m) or _vergeben("g%s" % p):
			continue
		var d: float = m.distance_to(center_px() / T)
		if d < bd and world.can_place(e[0], p, int(e[1])) == "" and not _spieler_da(m, s):
			var l = finde({e[0]: 1}, m)
			if l != null:
				bd = d
				best = [p, e, l, m]
	if best == null:
		return false
	var p: Vector2i = best[0]
	_los("bau", best[2], best[3], world.stand_y(p, Vector2i.ONE), {best[1][0]: 1}, [best[1][0], p.x, p.y, int(best[1][1]), best[1][2]], "g%s" % p)
	return true


func _spieler_da(m: Vector2, s: Vector2i) -> bool:
	var r := Rect2(m - Vector2(s) * 0.5, Vector2(s)).grow(0.4)
	for pl in world.hz._players():
		if r.has_point(pl[1] / T):
			return true
	return false


func _teilauftrag() -> bool:
	for k in world.geister_t:
		if _vergeben("t" + str(k)):
			continue
		var p := Bauwerk.unpack(world.geister_t[k])
		var m := Bauwerk.center_of(p)
		if not in_reichweite(m) or world.bau.check(p) != "":
			continue
		var kost := Bauwerk.cost(p["k"])
		var l = finde(kost, m)
		if l != null:
			_los("teil", l, m, float(p["z"]), kost, world.geister_t[k], "t" + str(k))
			return true
	return false


func _kabelauftrag() -> bool:
	for k: Vector4i in world.kabel_g:
		if _vergeben("k%s" % k) or world.Kabel.fehler(world, world.Kabel.von(k), world.Kabel.nach(k)) != "":
			continue
		var a = world.building_at(world.Kabel.von(k))
		var m: Vector2 = a.center_px() / T
		if not in_reichweite(m):
			continue
		var kost := {"copper_cable": world.Kabel.kosten_von(world, k)}
		var l = finde(kost, m)
		if l != null:
			_los("kabel", l, m, a.fuss_y(), kost, [k.x, k.y, k.z, k.w], "k%s" % k)
			return true
	return false


func _pflegeauftrag() -> bool:
	for b in world.buildings:
		if b.hp < b.max_hp() * 0.9 and b.hit_t <= 0.0 and b.type != "ship" and not _vergeben("p%s" % b.pos) and in_reichweite(b.center_px() / T):
			_los("pflege", null, b.center_px() / T, b.fuss_y(), {}, [b.pos.x, b.pos.y], "p%s" % b.pos)
			return true
	return false


# ---------------------------------------------------------------- Ereignisse (laufen bei allen gleich ab)
func ev_los(art: String, l: Array, z: Array, h: float, was: Dictionary, x, key: String) -> void:
	var b = world.building_at(Vector2i(int(l[0]), int(l[1]))) if not l.is_empty() else null
	var mit := {}
	if b != null:
		for i in was:
			for n in int(was[i]):
				if not b.take(i):
					break
				add_to(mit, i, 1)
	fluege.append({"id": _id, "a": art, "l": [] if b == null else [b.center_px().x / T, b.center_px().y / T], "z": z, "h": h, "i": mit, "x": x, "t": 0.0, "da": false, "k": key})
	_id += 1


func ev_da(id: int) -> Dictionary:
	for f in fluege:
		if int(f["id"]) == id and not f["da"]:
			f["da"] = true
			f["t"] = maxf(float(f["t"]), float(zeiten(f)[1]))
			fertig_n += 1
			world.bd_ziele.erase(f["k"])
			return f
	return {}


# ---------------------------------------------------------------- Fenster
func ui_slots() -> Array:
	return [["Drohnen", "build_drone", drohnen]]


func regler() -> Array:
	return [
		{"t": "Vorgemerktes bauen", "k": "b", "wahl": [["Ja", 1], ["Nein", 0]], "w": int(bauen)},
		{"t": "Schäden reparieren", "k": "p", "wahl": [["Ja", 1], ["Nein", 0]], "w": int(pflegen)},
		{"t": "Spieler beliefern", "k": "l", "wahl": [["Ja", 1], ["Nein", 0]], "w": int(liefern)},
	] + (world.game_ref.wunsch_regler() if world.game_ref != null and world.game_ref.has_method("wunsch_regler") else [])


func einstellung() -> Dictionary:
	return {"b": int(bauen), "p": int(pflegen), "l": int(liefern)} if not (bauen and pflegen and liefern) else {}


func ohne_einstellung() -> Dictionary:
	return {"b": 1, "p": 1, "l": 1}


func einstellen(d: Dictionary) -> Dictionary:
	bauen = int(d.get("b", int(bauen))) == 1
	pflegen = int(d.get("p", int(pflegen))) == 1
	liefern = int(d.get("l", int(liefern))) == 1
	return {}


func info() -> String:
	var s := "%d von %d Drohnen unterwegs · %d Aufträge erledigt\n" % [fluege.size(), drohnen, fertig_n]
	if drohnen == 0:
		return s + "Lege Baudrohnen ein."
	return s + "Holt Material aus %d Lagern im Umkreis von %d Feldern." % [lager().size(), int(RADIUS)]


func save_state() -> Dictionary:
	return {"n": drohnen, "f": fluege.duplicate(true), "id": _id, "b": int(bauen), "p": int(pflegen), "l": int(liefern), "e": fertig_n, "r": rest}


func load_state(d: Dictionary) -> void:
	drohnen = int(d.get("n", 0))
	_id = int(d.get("id", 1))
	fertig_n = int(d.get("e", 0))
	rest = {}
	for k in d.get("r", {}):
		rest[str(k)] = int(d["r"][k])
	fluege = []
	for f in d.get("f", []):
		var g: Dictionary = f.duplicate(true)
		g["id"] = int(g["id"])
		var it := {}
		for k in g["i"]:
			it[str(k)] = int(g["i"][k])
		g["i"] = it
		fluege.append(g)
		if not g["da"]:
			world.bd_ziele[str(g.get("k", ""))] = world.time
	einstellen(d)

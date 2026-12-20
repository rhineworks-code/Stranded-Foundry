extends "res://scripts/buildings/building.gd"
## Bandteiler (2 Felder breit): nimmt von beiden Bändern dahinter und verteilt
## abwechselnd auf beide Bänder davor. Ist eine Seite voll, geht alles auf die andere.

const BUF := 4
const INTERVAL := 0.07
var buf: Array = []        # Gegenstände im Teiler
var next_lane := 0
var _t := 0.0
var counts := [0, 0]


func lanes() -> Array:
	return tiles()


func accepts(_item: String) -> bool:
	return buf.size() < BUF


func insert(item: String) -> bool:
	if buf.size() >= BUF:
		return false
	buf.append(item)
	return true


func outputs() -> Array:
	return buf.duplicate()


func take(item: String) -> bool:
	var i := buf.find(item)
	if i < 0:
		return false
	buf.remove_at(i)
	return true


func contents() -> Dictionary:
	var d := {}
	for it in buf:
		add_to(d, it, 1)
	return d


func _push(lane: int, item: String) -> bool:
	var l: Array = lanes()
	var t = world.building_at(l[lane] + dir_vec())
	if t == null or not Data.is_belt(t.type) or (t.dir + 2) % 4 == dir:
		return false
	var entry := 0.0 if t.dir == dir else 0.5
	if not t.can_insert_at(entry):
		return false
	t.insert_at(item, entry)
	counts[lane] += 1
	return true


func tick(dt: float) -> void:
	working = not buf.is_empty()
	_t -= dt
	if buf.is_empty() or _t > 0.0:
		return
	_t = INTERVAL
	if _push(next_lane, buf[0]) or _push(1 - next_lane, buf[0]):
		buf.remove_at(0)
		next_lane = 1 - next_lane
	anim += 0.25


func info() -> String:
	return "Verteilt abwechselnd auf beide Bänder davor\nLinks: %d · Rechts: %d" % counts


func ui_slots() -> Array:
	var r := []
	var d := contents()
	for k in d:
		r.append(["", k, d[k]])
	return r


func save_state() -> Dictionary:
	return {"buf": buf, "next": next_lane}


func load_state(d: Dictionary) -> void:
	buf = []
	for it in d.get("buf", []):
		buf.append(str(it))
	next_lane = int(d.get("next", 0))

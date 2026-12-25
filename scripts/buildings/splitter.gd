extends "res://scripts/buildings/building.gd"
## Bandteiler (2 Felder breit): nimmt von beiden Bändern dahinter und verteilt
## abwechselnd auf beide Bänder davor. Ist eine Seite voll, geht alles auf die andere.

var buf_max := 4
var interval := 0.07       # Zeit je Stapel; schnellere Stufen teilen entsprechend flinker
var buf: Array = []        # Stapel im Teiler: [Gegenstand, Anzahl]
var next_lane := 0
var _t := 0.0
var counts := [0, 0]


func lanes() -> Array:
	return tiles()


func _init_building() -> void:
	var t := Data.tier(type)
	interval = 0.07 * Data.BELT_SPEED[0] / Data.BELT_SPEED[t]
	buf_max = 4 + 2 * t


func accepts(_item: String) -> bool:
	return buf.size() < buf_max


func insert(item: String) -> bool:
	return put(item, 1)


func put(item: String, n: int) -> bool:
	if buf.size() >= buf_max:
		return false
	buf.append([item, n])
	return true


func outputs() -> Array:
	var r := []
	for e in buf:
		if not r.has(e[0]):
			r.append(e[0])
	return r


func take(item: String) -> bool:
	for i in buf.size():
		if buf[i][0] == item:
			buf[i][1] -= 1
			if buf[i][1] <= 0:
				buf.remove_at(i)
			return true
	return false


func contents() -> Dictionary:
	var d := {}
	for e in buf:
		add_to(d, e[0], e[1])
	return d


func _push(lane: int, e: Array) -> bool:
	var l: Array = lanes()
	var t = world.building_at(l[lane] + dir_vec())
	if t == null or not Data.is_belt(t.type) or (t.dir + 2) % 4 == dir:
		return false
	var entry := 0.0 if t.dir == dir else 0.5
	if not t.try_put(e[0], entry, e[1]):
		return false
	counts[lane] += e[1]
	return true


func tick(dt: float) -> void:
	working = not buf.is_empty()
	_t = maxf(_t - dt, -interval)
	while _t <= 0.0 and not buf.is_empty():
		if not (_push(next_lane, buf[0]) or _push(1 - next_lane, buf[0])):
			return
		_t += interval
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
	var l := []
	for e in buf:
		l.append([e[0], e[1]])
	return {"buf": l, "next": next_lane}


func load_state(d: Dictionary) -> void:
	buf = []
	for it in d.get("buf", []):
		buf.append([str(it[0]), int(it[1])] if it is Array else [str(it), 1])
	next_lane = int(d.get("next", 0))

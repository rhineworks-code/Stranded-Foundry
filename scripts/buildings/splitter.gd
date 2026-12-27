extends "res://scripts/buildings/building.gd"
## Bandteiler (2 Felder breit): nimmt von beiden Bändern dahinter und verteilt
## abwechselnd auf beide Bänder davor. Ist eine Seite voll, geht alles auf die andere.
## Jede Seite kann eine Regel bekommen (alles, nur ein Gegenstand, nur Überlauf, zu), der Eingang eine Seite mit Vorrang.

var buf_max := 4
var interval := 0.07       # Zeit je Stapel; schnellere Stufen teilen entsprechend flinker
var buf: Array = []        # Stapel im Teiler: [Gegenstand, Anzahl]
var next_lane := 0
var _t := 0.0
var counts := [0, 0]
enum {ALLES, NUR, UEBERLAUF, ZU}
var regel := [ALLES, ALLES]      # links, rechts (in Laufrichtung gesehen)
var teil := ["", ""]             # Gegenstand bei NUR
var vorrang := 0                 # Eingang: 0 beide gleich, 1 links zuerst, 2 rechts zuerst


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


## Nummer der Spur (Kachel) auf der linken (0) oder rechten (1) Seite
func _spur(s: int) -> int:
	var l := tiles()
	return s if l[0] - l[1] == Data.DIRS[(dir + 3) % 4] else 1 - s


func put(item: String, n: int, von = null) -> bool:
	if buf.size() >= buf_max:
		return false
	if vorrang > 0 and von != null:
		# Vorrang: Solange auf dem bevorzugten Band etwas wartet, bleibt das andere stehen
		var t: Vector2i = lanes()[_spur(vorrang - 1)] - dir_vec()
		if von != t:
			var v = world.building_at(t)
			if v != null and Data.is_belt(v.type) and v.dir == dir and not v.items.is_empty() and float(v.items[0]["p"]) > 0.6:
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
	if t == null or not Data.is_belt(t.type) or ((t.dir + 2) % 4 == dir and t.type != "belt_lift") or not t.nimmt_von(l[lane]):
		return false
	var entry := 0.0 if t.dir == dir else 0.5
	if not t.try_put(e[0], entry, e[1]):
		return false
	counts[lane] += e[1]
	return true


func geregelt() -> bool:
	return regel[0] != ALLES or regel[1] != ALLES


## Steht das Band hinter Seite s still (oder fehlt es)?
func _staut(s: int) -> bool:
	var t = world.building_at(lanes()[_spur(s)] + dir_vec())
	if t == null or not Data.is_belt(t.type) or ((t.dir + 2) % 4 == dir and t.type != "belt_lift") or not t.nimmt_von(lanes()[_spur(s)]):
		return true
	return not t.items.is_empty() and t._rest_n == t.items.size()


## Seiten, auf die ein Gegenstand darf: [bevorzugte, Überlauf]
func wege(item: String) -> Array:
	var h := []
	var u := []
	for k in 2:
		var s: int = next_lane if k == 0 else 1 - next_lane
		match regel[s]:
			NUR:
				if teil[s] == item:
					h.append(s)
			ALLES:
				if not (regel[1 - s] == NUR and teil[1 - s] == item):
					h.append(s)
			UEBERLAUF:
				u.append(s)
	return [h, u]


## einen Stapel nach den Regeln weitergeben
func _sortiere() -> bool:
	var voll := [false, false]
	for i in buf.size():
		var w := wege(buf[i][0])
		var stau := true
		for s in w[0]:
			if not voll[s]:
				if _push(_spur(s), buf[i]):
					buf.remove_at(i)
					next_lane = 1 - s
					return true
				voll[s] = true
			stau = stau and _staut(s)
		if stau:
			for s in w[1]:
				if not voll[s]:
					if _push(_spur(s), buf[i]):
						buf.remove_at(i)
						return true
					voll[s] = true
		if voll[0] and voll[1]:
			break
	return false


func tick(dt: float) -> void:
	working = not buf.is_empty()
	_t = maxf(_t - dt, -interval)
	if geregelt():
		while _t <= 0.0 and not buf.is_empty():
			if not _sortiere():
				return
			_t += interval
			anim += 0.25
		return
	while _t <= 0.0 and not buf.is_empty():
		if not (_push(next_lane, buf[0]) or _push(1 - next_lane, buf[0])):
			return
		_t += interval
		buf.remove_at(0)
		next_lane = 1 - next_lane
		anim += 0.25


func info() -> String:
	return ("Verteilt nach deinen Regeln" if geregelt() else "Verteilt abwechselnd auf beide Bänder davor") + "\nLinks: %d · Rechts: %d" % [counts[_spur(0)], counts[_spur(1)]]


func regler() -> Array:
	var l := []
	var w := [["Alles", ALLES], ["Nur …", NUR], ["Überlauf", UEBERLAUF], ["Zu", ZU]]
	for s in 2:
		l.append({"t": ["Ausgang links", "Ausgang rechts"][s] + "  (in Laufrichtung)", "k": "r%d" % s, "wahl": w, "w": regel[s]})
		if regel[s] == NUR:
			l.append({"t": "Nur dieser Gegenstand", "k": "i%d" % s, "teil": teil[s], "leer": "klicken und wählen"})
	l.append({"t": "Eingang: Wer darf zuerst?", "k": "v", "wahl": [["Beide", 0], ["Links", 1], ["Rechts", 2]], "w": vorrang})
	return l


func einstellung() -> Dictionary:
	return {"r0": regel[0], "r1": regel[1], "i0": teil[0], "i1": teil[1], "v": vorrang} if geregelt() or vorrang > 0 else {}


func ohne_einstellung() -> Dictionary:
	return {"r0": 0, "r1": 0, "i0": "", "i1": "", "v": 0}


func einstellen(d: Dictionary) -> Dictionary:
	for s in 2:
		regel[s] = clampi(int(d.get("r%d" % s, regel[s])), 0, 3)
		var i := str(d.get("i%d" % s, teil[s]))
		teil[s] = i if Data.items.has(i) else ""
	vorrang = clampi(int(d.get("v", vorrang)), 0, 2)
	return {}


func einstellung_text(d: Dictionary) -> String:
	var l := []
	for s in 2:
		var r := int(d.get("r%d" % s, 0))
		l.append(["links ", "rechts "][s] + (Data.item_name(str(d["i%d" % s])) if r == NUR and str(d.get("i%d" % s, "")) != "" else ["alles", "nur …", "Überlauf", "zu"][r]))
	return ", ".join(l)


func marken() -> Array:
	var l := []
	for s in 2:
		if regel[s] == NUR and teil[s] != "":
			l.append([teil[s], -0.5 if s == 0 else 0.5, false])
		elif regel[s] == UEBERLAUF:
			l.append(["#ueber", -0.5 if s == 0 else 0.5, false])
		elif regel[s] == ZU:
			l.append(["#zu", -0.5 if s == 0 else 0.5, false])
	return l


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
	var d := {"buf": l, "next": next_lane}
	var e := einstellung()
	if not e.is_empty():
		d["e"] = e
	return d


func load_state(d: Dictionary) -> void:
	buf = []
	for it in d.get("buf", []):
		buf.append([str(it[0]), int(it[1])] if it is Array else [str(it), 1])
	next_lane = int(d.get("next", 0))
	einstellen(d.get("e", ohne_einstellung()))

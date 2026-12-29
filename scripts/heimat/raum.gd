extends RefCounted
## Selbst gebaute Häuser: Ein Bett zählt, wenn es in einem geschlossenen Raum aus Hallenteilen steht – ringsum Wände,
## mindestens eine Tür, überall ein Dach darüber. Gerechnet wird nur neu, wenn irgendwo gebaut wurde.

const GROSS := 260               # mehr Kacheln hat kein Haus
const JE_BETT := 5               # so viele Kacheln braucht ein Bett
const D := preload("res://scripts/heimat/daten.gd")

var world = null
var _rev := -1
var _an := {}                    # Kachel samt Stockwerk -> Raum


## Raum um ein Möbelstück: {"ok", "grund", "felder", "betten", "tuer": [innen, außen], "sachen": {Art: Anzahl}, "gemuetlich"}
func von(b) -> Dictionary:
	if _rev != world.rev_bau():
		_rev = world.rev_bau()
		_an = {}
	if not _an.has(b.pos):
		_messen(b)
	return _an[b.pos]


## Wand zwischen zwei Nachbarkacheln: null = offen, sonst das Teil (bei Türen die Tür)
func _wand(a: Vector2i, n: Vector2i, fuss: float):
	var e := Vector3i(maxi(a.x, n.x), a.y, 1) if a.x != n.x else Vector3i(a.x, maxi(a.y, n.y), 0)
	var l := []
	for p in world.bau.edges.get(e, []):
		var d: Dictionary = world.bau.def(p)
		if not d.get("duenn", false) and not d["bau"] in ["oeffnung", "leiter"]:
			l.append([float(p["z"]), float(p["z"]) + float(d["h"]), p, d["bau"]])
	if l.is_empty():
		return null
	l.sort_custom(func(x, y): return x[0] < y[0])
	# niedrige Wände zählen, wenn sie sich zu einer hohen stapeln
	var zu := fuss + 0.35
	var tuer = null
	var teil = null
	for q in l:
		if q[0] <= zu + 0.1 and q[1] > zu:
			zu = q[1]
			teil = q[2]
			if q[3] in ["tuer", "tor"]:
				tuer = q[2]
	if zu < fuss + 1.4:
		return null
	return tuer if tuer != null else teil


func _messen(b) -> void:
	var et: int = world.etage(b.pos)
	var start: Vector2i = world.unten(b.pos)
	var fuss: float = b.fuss_y()
	var da := {start: true}
	var offen: Array[Vector2i] = [start]
	var r := {"ok": false, "grund": "", "felder": 0, "betten": 0, "tuer": [], "sachen": {}, "gemuetlich": 0.0}
	var ohne_dach := 0
	while not offen.is_empty():
		var t: Vector2i = offen.pop_back()
		if is_inf(world.bau.roof_over(t, fuss)):
			ohne_dach += 1
		for v: Vector2i in Data.DIRS:
			var n := t + v
			var w = _wand(t, n, fuss)
			if w != null:
				if r["tuer"].is_empty() and world.bau.def(w)["bau"] in ["tuer", "tor"]:
					r["tuer"] = [t, n]
				continue
			if da.has(n):
				continue
			if da.size() >= GROSS:
				offen.clear()
				r["grund"] = "Das Haus ist offen oder zu groß. Es braucht ringsum Wände"
				break
			da[n] = true
			offen.append(n)
	r["felder"] = da.size()
	if r["grund"] == "":
		var bett := []
		var hier := {}
		for t in da:
			for g in world.alle_an(t):
				if not hier.has(g) and absf(g.fuss_y() - fuss) < 0.5:
					hier[g] = true
					if g.type == "bed":
						bett.append(g)
					elif g.type in D.EINRICHTUNG:
						r["sachen"][g.type] = int(r["sachen"].get(g.type, 0)) + 1
		r["betten"] = bett.size()
		if ohne_dach > 0:
			r["grund"] = "Es fehlt ein Dach über %d Feldern" % ohne_dach
		elif r["tuer"].is_empty():
			r["grund"] = "Es fehlt eine Tür"
		elif da.size() < bett.size() * JE_BETT:
			r["grund"] = "Zu eng: %d Betten auf %d Feldern, jedes braucht %d" % [bett.size(), da.size(), JE_BETT]
		else:
			r["ok"] = true
			r["gemuetlich"] = minf(1.0, 0.45 + 0.17 * r["sachen"].size() + (0.1 if da.size() >= bett.size() * 9 else 0.0))
	for t in da:
		_an[t if et == 0 else world.oben(t, et)] = r
	_an[b.pos] = r

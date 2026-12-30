extends RefCounted
## Alle gebauten Hallenteile einer Welt: Lage, Zusammenstöße, Begehbarkeit, Speichern.
## Maschinen stehen weiterhin im Kachelraster der Welt; eine Bodenplatte am Boden ("pad") ist für sie neuer Untergrund.
##
## Teil: {u: Nummer, k: Kennung (teile.gd), m: Werkstoff, c: Farbe, x, y: Kachel, z: Höhe, r: Drehung, t: Text,
##        b: Bodenplatte am Boden, s: gespiegelt (Giebel)}
## Flächenteile: x, y = kleinste Kachel. Kanten: x, y = Anfang der Linie, r gerade = entlang x, ungerade = entlang y;
## r bestimmt auch die Außenseite (0 Norden, 1 Osten, 2 Süden, 3 Westen). z ist bei Platten die Oberkante, sonst die Unterkante.

const Teile := preload("res://scripts/bau/teile.gd")

var world = null
var list := {}               # Nummer -> Teil
var next := 1
var tiles := {}              # Kachel -> [Teil, ...]            (Platten, Rampen, Säulen)
var edges := {}              # Vector3i(x, y, Achse) -> [Teil, ...]
var pad := {}                # Kachel -> Höhe der Bodenplatte
var rampen := {}             # Kachel -> Rampe am Boden (Bänder, Rover und Kreaturen können darüber)
var by_chunk := {}           # Chunk -> {Nummer: Teil}
var chunks_dirty := {}       # Chunks, die die Ansicht neu aufbauen muss
var rev := 0


static func def(p: Dictionary) -> Dictionary:
	return Teile.get_teil(p["k"])


## Grundfläche in Kacheln (gedreht); Kanten: Länge entlang der Linie
static func size_of(k: String, r: int) -> Vector2i:
	var g: Vector2i = Teile.get_teil(k)["g"]
	if g.y == 0:
		return Vector2i(g.x, 0) if r % 2 == 0 else Vector2i(0, g.x)
	return g if r % 2 == 0 else Vector2i(g.y, g.x)


static func center_of(p: Dictionary) -> Vector2:
	return Vector2(p["x"], p["y"]) + Vector2(size_of(p["k"], p["r"])) * 0.5


## Weltpunkt -> Lage im ungedrehten Teil (Mitte = 0; -y ist vorne bzw. außen)
static func local(p: Dictionary, x: float, z: float) -> Vector2:
	var c := center_of(p)
	var d := Vector2(x - c.x, z - c.y)
	match int(p["r"]):
		0: return d
		1: return Vector2(d.y, -d.x)
		2: return -d
	return Vector2(-d.y, d.x)


static func is_edge(k: String) -> bool:
	return Teile.get_teil(k).get("art", "") == "kante"


## belegte Kacheln eines Flächenteils (ohne Aussparung)
static func cells(p: Dictionary) -> Array:
	var s := size_of(p["k"], p["r"])
	var loch: Rect2i = def(p).get("loch", Rect2i())
	var out := []
	for y in s.y:
		for x in s.x:
			if loch.has_area() and loch.has_point(Vector2i(x, y)):
				continue
			out.append(Vector2i(p["x"] + x, p["y"] + y))
	return out


## Einheitskanten eines Kantenteils
static func units(p: Dictionary) -> Array:
	var n: int = def(p)["g"].x
	var ax := int(p["r"]) % 2
	var out := []
	for i in n:
		out.append(Vector3i(p["x"] + (i if ax == 0 else 0), p["y"] + (i if ax == 1 else 0), ax))
	return out


static func height(p: Dictionary) -> float:
	var d := def(p)
	return float(d["h"]) + float(d["steig"])


## Anteil 0..1 der Steigung an einer Stelle des Teils
static func slope_f(form: String, u: float, v: float) -> float:
	u = clampf(u, 0.0, 1.0)
	v = clampf(v, 0.0, 1.0)
	match form:
		"aussen": return minf(u, v)
		"innen": return maxf(u, v)
		"doppelt": return 1.0 - absf(2.0 * v - 1.0)
	return v


## begehbare Höhe eines Flächenteils an einem Weltpunkt
static func top_at(p: Dictionary, x: float, z: float) -> float:
	var d := def(p)
	var up: float = Teile.DACH if d.get("dach", false) else 0.0
	if d["art"] == "platte":
		return float(p["z"]) + up
	var l := local(p, x, z)
	var g: Vector2i = d["g"]
	return float(p["z"]) + up + float(d["steig"]) * slope_f(d.get("form", ""), 0.5 + l.x / g.x, 0.5 - l.y / g.y)


# ---------------------------------------------------------------- Bestand
func clear() -> void:
	for c in by_chunk:
		chunks_dirty[c] = true
	list = {}
	next = 1
	tiles = {}
	edges = {}
	pad = {}
	rampen = {}
	by_chunk = {}
	rev += 1


func chunk_of(p: Dictionary) -> Vector2i:
	var c := center_of(p)
	return Vector2i(floori(c.x / 16.0), floori(c.y / 16.0))


## Fläche, in der sich durch dieses Teil etwas an Boden, Nachbarteilen oder Bewuchs ändert
static func rect_of(p: Dictionary) -> Rect2i:
	var s := size_of(p["k"], p["r"])
	return Rect2i(p["x"], p["y"], maxi(s.x, 1), maxi(s.y, 1))


func add(p: Dictionary) -> void:
	if not p.has("u"):
		p["u"] = next
	next = maxi(next, int(p["u"]) + 1)
	list[p["u"]] = p
	var c := chunk_of(p)
	if not by_chunk.has(c):
		by_chunk[c] = {}
	by_chunk[c][p["u"]] = p
	if is_edge(p["k"]):
		for e in units(p):
			if not edges.has(e):
				edges[e] = []
			edges[e].append(p)
	else:
		for t in cells(p):
			if not tiles.has(t):
				tiles[t] = []
			tiles[t].append(p)
			if p.get("b", false):
				if def(p)["art"] == "schraeg":
					rampen[t] = p
				else:
					pad[t] = float(p["z"])
	_touch(p)


func remove(u: int) -> Dictionary:
	if not list.has(u):
		return {}
	var p: Dictionary = list[u]
	list.erase(u)
	by_chunk[chunk_of(p)].erase(u)
	if is_edge(p["k"]):
		for e in units(p):
			_drop(edges, e, p)
	else:
		for t in cells(p):
			_drop(tiles, t, p)
			if p.get("b", false):
				(rampen if def(p)["art"] == "schraeg" else pad).erase(t)
		if world != null and def(p)["art"] == "platte":
			world.decke_weg(p)
	_touch(p)
	return p


func _drop(d: Dictionary, k, p: Dictionary) -> void:
	if d.has(k):
		d[k] = d[k].filter(func(q): return not is_same(q, p))
		if d[k].is_empty():
			d.erase(k)


## Teil und Nachbarn neu zeichnen, Welt über geänderten Boden informieren
func _touch(p: Dictionary) -> void:
	rev += 1
	var r := rect_of(p).grow(1)
	for y in range(r.position.y >> 4, ((r.end.y - 1) >> 4) + 1):
		for x in range(r.position.x >> 4, ((r.end.x - 1) >> 4) + 1):
			chunks_dirty[Vector2i(x, y)] = true
	if p.get("b", false):
		if world != null:
			world.floor_changed.emit(rect_of(p))
	elif not is_edge(p["k"]) and world != null:
		world.tiles_changed.emit(rect_of(p))


## Band oder Rohr an einer Kante hat sich geändert: Wände in der Nähe prüfen
func around_changed(r: Rect2i) -> void:
	if edges.is_empty():
		return
	r = r.grow(1)
	for y in range(r.position.y, r.end.y + 1):
		for x in range(r.position.x, r.end.x + 1):
			for ax in 2:
				var e := Vector3i(x, y, ax)
				if edges.has(e):
					for p in edges[e]:
						chunks_dirty[chunk_of(p)] = true


# ---------------------------------------------------------------- Prüfen
## Darf dieses Teil hier stehen? "" = ja
func check(p: Dictionary) -> String:
	var d := def(p)
	if d.is_empty():
		return "Unbekanntes Bauteil"
	var z := float(p["z"])
	if z > 60.0 or z < -2.0:
		return "Zu hoch"
	if d["art"] == "kante":
		return _check_edge(p, d, z)
	var steig: float = d["steig"]
	for t in cells(p):
		if not world.is_charted(t):
			return "Unerforschtes Gebiet"
		if d["art"] != "pfosten" and not world.tuerme.is_empty():
			# keine Decke durch einen Containerstapel bauen
			var tu = world.building_at(t)
			if tu != null and "rev" in tu:
				var ty: float = world.stand_y(tu.pos, tu.size)
				if z > ty + 0.3 and z < ty + tu.hoehe() - 0.05:
					return "Hier steht: %s" % Data.item_name(tu.type)
		var g: float = world.terrain_at(t)
		if world.is_rock(t) and z < g + 6.0:
			return "Hier ist massiver Fels"
		if p.get("b", false) and not pad.has(t):
			if g > z + 3.0:
				return "Der Hang ist hier zu hoch – mit [Bild↑] höher setzen"
			if z - g > 14.0:
				return "Zu hoch über dem Boden"
			var ft: String = world.hz.blocked_text(t)
			if ft != "":
				return ft
			var b = world.building_at(t)
			if b != null and b.type == "ship":
				return "Hier steht die HELIOS" if Data.heimat else "Hier liegt die AURORA"
		for m in world.alle_an(t):
			if m.type in Data.SCHACHT and m.fertig() and d["art"] != "schraeg" and z > m.fuss_y() + 0.1 and z < m.fuss_y() + m.hoehe_oben() + 0.9 and not (d["art"] == "platte" and absf(top_at(p, 0, 0) - m.fuss_y() - m.hoehe_oben()) < 0.04):
				return "Hier führt durch: %s" % Data.item_name(m.type)
		for m in world.oben_an.get(t, []):
			if m.type in Data.SCHACHT:
				continue
			var my: float = m.fuss_y()
			if (d["art"] == "platte" and z > my + 0.05 and z < my + 0.9) or (d["art"] != "platte" and not d.get("haengt", false) and z < my + 0.8 and z + height(p) > my + 0.1):
				return "Hier steht: %s" % Data.item_name(m.type)
		for q in tiles.get(t, []):
			var dq := def(q)
			var zq := float(q["z"])
			if d.get("aufsatz", false) or dq.get("aufsatz", false):
				if d.get("aufsatz", false) and dq.get("aufsatz", false) and absf(z - zq) < 0.6:
					return "Hier steht schon etwas"
				continue
			match [d["art"], dq["art"]]:
				["platte", "platte"]:
					if absf(z - zq) < 0.3:
						return "Hier liegt schon eine Platte"
				["platte", "schraeg"]:
					if z > zq + 0.1 and z < zq + float(dq["steig"]) - 0.1:
						return "Eine Treppe oder Rampe geht hier hindurch"
				["schraeg", "platte"]:
					if zq > z + 0.1 and zq < z + steig - 0.1:
						return "Hier ist eine Decke im Weg – dort die Platte weglassen"
				["schraeg", "schraeg"]:
					if z < zq + float(dq["steig"]) - 0.05 and z + steig > zq + 0.05:
						return "Hier liegt schon ein Dach" if d.get("dach", false) and dq.get("dach", false) else "Hier steht schon eine Rampe oder Treppe"
				["pfosten", "pfosten"]:
					if z < zq + height(q) - 0.05 and z + height(p) > zq + 0.05:
						return "Hier steht schon etwas"
				["pfosten", "schraeg"], ["schraeg", "pfosten"]:
					if not dq.get("dach", false) and not d.get("dach", false) and z < zq + height(q) - 0.1 and z + height(p) > zq + 0.1:
						return "Hier ist kein Platz"
		if (d["art"] == "pfosten" and not d.get("haengt", false)) or (d["art"] == "schraeg" and not d.get("dach", false)):
			var floor_y: float = pad.get(t, g)
			if z < floor_y + 0.9:
				if rampen.has(t):
					return "Hier ist eine Rampe"
				if world.grid.has(t) and not (p.get("b", false) and (Data.is_flat_belt(world.grid[t].type) or world.grid[t].type in ["pipe", "pipe_tunnel"])):
					return "Hier steht eine Maschine"
				if not pad.has(t) and world.is_water(t) and not p.get("b", false):
					return "Im Wasser geht das nur auf einer Bodenplatte"
				if not pad.has(t) and world.hz.blocked_text(t) != "":
					return world.hz.blocked_text(t)
	return ""


func _check_edge(p: Dictionary, d: Dictionary, z: float) -> String:
	var z1 := z + float(d["h"])
	var thin: bool = d.get("duenn", false)
	for e: Vector3i in units(p):
		var a := Vector2i(e.x, e.y)
		var b := a - (Vector2i(0, 1) if e.z == 0 else Vector2i(1, 0))
		if not world.is_charted(a) and not world.is_charted(b):
			return "Unerforschtes Gebiet"
		for q in edges.get(e, []):
			var dq := def(q)
			if thin != bool(dq.get("duenn", false)) or (thin and d["bau"] != dq["bau"]):
				continue
			if thin and p.get("r", 0) != q.get("r", 0) and d.has("an_wand"):
				continue
			if z < float(q["z"]) + float(dq["h"]) - 0.05 and z1 > float(q["z"]) + 0.05:
				if d["bau"] in ["giebel", "giebel_um", "glasgiebel"] and dq["bau"] in ["giebel", "giebel_um", "glasgiebel"] and d["bau"] != dq["bau"]:
					continue
				return "Hier steht schon %s" % ("eine Wand" if not thin else "etwas")
		var g := minf(floor_at(a), floor_at(b))
		if not thin and z < g + 1.0:
			var ba = world.building_at(a)
			if ba != null and is_same(ba, world.building_at(b)):
				return "%s im Weg" % Data.item_name(ba.type)
	return ""


## Bodenhöhe für Maschinen und Figuren am Boden: Rampe, Platte oder Gelände (Kachelmitte)
func floor_at(t: Vector2i) -> float:
	return world.height_at(Vector2(t) + Vector2(0.5, 0.5))


## Liegt hier eine Bodenplatte oder Rampe über dem Gelände?
func belegt(t: Vector2i) -> bool:
	return pad.has(t) or rampen.has(t)


## Höhe von Bodenplatte oder Rampe an einem Punkt, sonst null
func boden(x: float, z: float):
	var t := Vector2i(floori(x), floori(z))
	if not rampen.is_empty():
		var q = rampen.get(t)
		if q != null:
			return top_at(q, x, z)
	return pad.get(t)


## Darf das Teil weg? "" = ja
func removable(p: Dictionary) -> String:
	if not world.oben_an.is_empty() and def(p)["art"] == "platte" and not p.get("b", false):
		for t in world.oben_auf(p):
			if tiles.get(world.unten(t), []).filter(func(q): return def(q)["art"] == "platte" and not def(q).get("aufsatz", false) and absf(top_at(q, 0, 0) - top_at(p, 0, 0)) < 0.04).size() < 2:
				return "Darauf steht noch: %s – erst die Maschinen abreißen" % Data.item_name(world.grid[t].type)
	if p.get("b", false):
		for t in cells(p):
			if world.grid.has(t) and world.raw_water(t):
				return "Darauf steht noch etwas über dem Wasser"
	return ""


# ---------------------------------------------------------------- Begehen
## höchste begehbare Fläche, die von der Höhe y aus erreichbar ist (-INF = keine)
func surf(x: float, z: float, y: float) -> float:
	var best := -INF
	for p in tiles.get(Vector2i(floori(x), floori(z)), []):
		var d := def(p)
		if d["art"] == "pfosten" or d.get("aufsatz", false):
			continue
		var h := top_at(p, x, z)
		if h <= y + 0.46 and h > best:
			best = h
	return best


const RELING := 0.55             # Höhe der Geländer an Laufstegen und Stahltreppen
const UEBER := 0.12              # so viel höher als die Füße: darüber muss man springen


## Geländer eines Laufstegs: je Seite (vorne, rechts, hinten, links) "0" offen, "1" ganz,
## "2" nur die erste, "3" nur die zweite Hälfte (die andere bleibt für eine Leiter frei)
func steg_seiten(p: Dictionary) -> String:
	if _steg_rev != rev:
		_steg_rev = rev
		_steg = {}
		_steg_e = {}
	if _steg.has(p["u"]):
		return _steg[p["u"]]
	var s := ""
	var c := center_of(p)
	var z: float = p["z"]
	var weit: float = float(def(p)["g"].x) * 0.5
	for q in [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)]:
		var w: Vector2 = (q as Vector2).rotated(int(p["r"]) * PI * 0.5).round()
		var zu := true
		var leiter := [false, false]
		for i in 2:
			var quer: Vector2 = w.orthogonal() * (0.5 if i == 0 else -0.5)
			var a: Vector2 = c + w * (weit + 0.12) + quer
			if surf(a.x, a.y, z) > z - 0.3 or absf(world.height_at(a) - z) < 0.3:
				zu = false
			var m: Vector2 = c + w * weit + quer
			var e := Vector3i(floori(m.x), roundi(m.y), 0) if absf(w.y) > 0.5 else Vector3i(roundi(m.x), floori(m.y), 1)
			for l in edges.get(e, []):
				if def(l)["bau"] == "leiter" and float(l["z"]) < z - 0.1 and float(l["z"]) + float(def(l)["h"]) > z - 0.3:
					leiter[i] = true
		s += "0" if not zu or (leiter[0] and leiter[1]) else "3" if leiter[0] else "2" if leiter[1] else "1"
	if p.has("u"):
		_steg[p["u"]] = s
		# innere Ecken einer Kreuzung oder Kurve: dort stoßen die Geländer der Nachbarn zusammen
		var e := ""
		for q in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var a: Vector2 = c + (q as Vector2).rotated(int(p["r"]) * PI * 0.5) * (weit + 0.12)
			e += "0" if surf(a.x, a.y, z) > z - 0.3 or absf(world.height_at(a) - z) < 0.3 else "1"
		_steg_e[p["u"]] = e
	return s


var _steg_e := {}
var _steg := {}
var _steg_rev := -1


## Geländer, die zu einem Laufsteg oder einer Stahltreppe gehören
func _reling_at(p: Dictionary, d: Dictionary, x: float, z: float, a: float, b: float) -> bool:
	var g: Vector2i = d["g"]
	var l := local(p, x, z)
	if d["bau"] == "steg":
		var z0 := float(p["z"])
		if z0 > b or z0 + RELING < a:
			return false
		var ab := [l.y + g.y * 0.5, g.x * 0.5 - l.x, g.y * 0.5 - l.y, l.x + g.x * 0.5]
		var lang := [l.x, l.y, -l.x, -l.y]         # entlang der Seite, vom ersten zum zweiten Pfosten
		for i in 4:
			if ab[i] < 0.11:
				var s: String = steg_seiten(p)[i]
				if s == "1" or (s == "2" and lang[i] < 0.0) or (s == "3" and lang[i] > 0.0):
					return true
		for i in 4:
			if ab[i] < 0.16 and ab[(i + 3) % 4] < 0.16:
				steg_seiten(p)
				return str(_steg_e.get(p.get("u"), "0000"))[i] == "1"
		return false
	# Treppen und Rampen mit Geländer an beiden Seiten
	if g.x * 0.5 - absf(l.x) > 0.12:
		return false
	var h := top_at(p, x, z)
	return h < b and h + RELING > a


## Steht an diesem Punkt ein Hindernis für eine Figur mit den Füßen auf Höhe foot?
func solid(x: float, z: float, foot: float) -> bool:
	var a := foot + 0.40
	var b := foot + 0.92
	if not tiles.is_empty():
		for p in tiles.get(Vector2i(floori(x), floori(z)), []):
			var d := def(p)
			if d.get("haengt", false) or d.get("aufsatz", false):
				continue
			var z0 := float(p["z"])
			if d.get("bau", "") in ["steg", "stahltreppe", "stegrampe"] and _reling_at(p, d, x, z, foot + UEBER, b):
				return true
			if d["art"] == "pfosten":
				if z0 < b and z0 + height(p) > a:
					var l := local(p, x, z)
					var g: Vector2i = d["g"]
					var half := Vector2(g) * 0.5 - Vector2(0.06, 0.06) if d["bau"] in ["regal", "kisten"] else Vector2(0.24, 0.24) if int(d.get("f", 0)) == 1 else Vector2(0.13, 0.13)
					if absf(l.x) < half.x and absf(l.y) < half.y:
						return true
			elif d["art"] == "schraeg" and not d.get("dach", false):
				# unter einer Treppe ist der Kopf im Weg
				var h := top_at(p, x, z)
				if h > a and h - 0.25 < b and h > z0 + 0.05:
					return true
	if edges.is_empty():
		return false
	var rx := roundf(x)
	if absf(x - rx) < 0.13 and _wall_at(Vector3i(int(rx), floori(z), 1), x, z, absf(x - rx), a, b):
		return true
	var rz := roundf(z)
	return absf(z - rz) < 0.13 and _wall_at(Vector3i(floori(x), int(rz), 0), x, z, absf(z - rz), a, b)


func _wall_at(e: Vector3i, x: float, z: float, off: float, a: float, b: float) -> bool:
	for p in edges.get(e, []):
		var d := def(p)
		if d.has("an_wand") or d.get("haengt", false) or d.get("oben", false):
			continue
		var duenn: bool = d.get("duenn", false)
		if duenn and off > 0.10:
			continue
		var z0 := float(p["z"])
		if z0 > b:
			continue
		var s: float = local(p, x, z).x + float(d["g"].x) * 0.5
		if p.has("s"):
			s = float(d["g"].x) - s
		if z0 + _edge_top(d, s) < (a - 0.40 + UEBER if duenn else a) or z0 + _edge_bottom(d, s) > b:
			continue
		if d["bau"] == "strebe":
			continue
		if d.has("auf"):
			var o: Array = d["auf"]
			if s > float(o[0]) and s < float(o[1]) and z0 + float(o[2]) > b - 0.05:
				continue
		return true
	return false


static func _edge_top(d: Dictionary, s: float) -> float:
	if d["bau"] == "giebel" or d["bau"] == "glasgiebel":
		return float(d["h"]) * clampf(s / float(d["g"].x), 0.0, 1.0)
	return float(d["h"])


static func _edge_bottom(d: Dictionary, s: float) -> float:
	if d["bau"] == "giebel_um":
		return float(d["h"]) * clampf(s / float(d["g"].x), 0.0, 1.0)
	return 0.0


## Leiter in Reichweite: Höhe, bis zu der sie führt (sonst -INF). dir = Laufrichtung
func ladder(x: float, z: float, foot: float, dir: Vector2) -> float:
	var best := -INF
	if edges.is_empty():
		return best
	for ax in 2:
		var line := roundf(z) if ax == 0 else roundf(x)
		var off := (line - z) if ax == 0 else (line - x)
		if absf(off) > 0.62:
			continue
		var into := dir.y if ax == 0 else dir.x
		if into * off <= 0.0 or absf(into) < 0.4:
			continue
		var e := Vector3i(floori(x), int(line), 0) if ax == 0 else Vector3i(int(line), floori(z), 1)
		for p in edges.get(e, []):
			if def(p)["bau"] == "leiter" and float(p["z"]) <= foot + 0.4 and float(p["z"]) + float(def(p)["h"]) > foot + 0.02:
				best = maxf(best, float(p["z"]) + float(def(p)["h"]))
	return best



## Liegt über dieser Höhe irgendetwas, das einen Einschlag abfängt? Dach, Decke, aber auch Rampe oder Treppe
func gedeckt(t: Vector2i, y: float) -> bool:
	if roof_over(t, y) < INF:
		return true
	t = world.unten(t)
	for p in tiles.get(t, []):
		if def(p)["art"] == "schraeg" and top_at(p, t.x + 0.5, t.y + 0.5) > y + 0.9:
			return true
	return false


## Höhe des obersten Dachs oder Bodens über einer Kachel, -INF ohne
func dach(t: Vector2i) -> float:
	var y := -INF
	var z: float = roof_over(t, world.height_at(Vector2(t) + Vector2(0.5, 0.5)))
	while z < INF:
		y = z
		z = roof_over(t, z)
	return y


## Dach oder Decke über einer Stelle: Unterkante (INF = freier Himmel)
func roof_over(t: Vector2i, y: float) -> float:
	t = world.unten(t)
	var best := INF
	for p in tiles.get(t, []):
		var d := def(p)
		if d["art"] == "pfosten" or d.get("aufsatz", false):
			continue
		if d["art"] == "schraeg" and not d.get("dach", false):
			continue
		var z := float(p["z"])
		if z > y + 0.9 and z < best:
			best = z
	return best


## Wand am Boden zwischen zwei benachbarten Kacheln (für Kreaturen), sonst null
func blocks(a: Vector2i, b: Vector2i):
	if edges.is_empty() or a == b:
		return null
	if a.x != b.x and a.y != b.y:
		var m := Vector2i(a.x, b.y)
		var w = blocks(a, m)
		return w if w != null else blocks(m, b)
	var e := Vector3i(maxi(a.x, b.x), a.y, 1) if a.x != b.x else Vector3i(a.x, maxi(a.y, b.y), 0)
	for p in edges.get(e, []):
		var d := def(p)
		if d.get("duenn", false) or d["bau"] in ["oeffnung", "leiter"]:
			continue
		# die Wand kann auf einer erhöhten Platte stehen: beide Seiten zählen
		var ga := floor_at(a)
		var gb := floor_at(b)
		if float(p["z"]) < maxf(ga, gb) + 0.8 and float(p["z"]) + float(d["h"]) > minf(ga, gb) + 0.5:
			return p
	return null


## Wand zwischen zwei Kacheln auf der Höhe fuss (für Maschinen auf Decken)
func wand_bei(a: Vector2i, b: Vector2i, fuss: float):
	var e := Vector3i(maxi(a.x, b.x), a.y, 1) if a.x != b.x else Vector3i(a.x, maxi(a.y, b.y), 0)
	for p in edges.get(e, []):
		var d := def(p)
		if float(p["z"]) < fuss + 0.8 and float(p["z"]) + float(d["h"]) > fuss + 0.3:
			return p
	return null


func full_hp(p: Dictionary) -> float:
	var d := def(p)
	return 90.0 * maxf(1.0, float(d["g"].x)) * (1.6 if p.get("m", "") == "beton" else 1.0)


# ---------------------------------------------------------------- Förderbänder durch Wände
## Läuft an dieser Einheitskante ein Band, Rohr oder Greifarm durch? 0 nein, 1 Band, 2 Rohr
## z = Unterkante der Wand: steht sie auf einer Decke, zählen die Bänder dort oben
func passage(e: Vector3i, z := -INF) -> int:
	var a := Vector2i(e.x, e.y)
	var b := a - (Vector2i(0, 1) if e.z == 0 else Vector2i(1, 0))
	if z > -INF and not world.oben_an.is_empty() and z > maxf(floor_at(a), floor_at(b)) + 0.8:
		a = world.oben(a, world.et_von(z))
		b = world.oben(b, world.et_von(z))
	var ba = world.building_at(a)
	var bb = world.building_at(b)
	if ba == null or bb == null:
		return 0
	for q in [[ba, a, b], [bb, b, a]]:
		var g = q[0]
		if Data.is_belt(g.type) and q[1] + Data.DIRS[g.dir] == q[2] and not (Data.is_tunnel(g.type) and g.get("mode") == "in"):
			return 1
		if Data.is_inserter(g.type) and (q[1] + Data.DIRS[g.dir] == q[2] or q[1] - Data.DIRS[g.dir] == q[2]):
			return 1
	if Data.is_pipe(ba.type) and world.fluids.dicht(a, b) and world.fluids.offen(ba, a, b) or Data.is_pipe(bb.type) and world.fluids.dicht(b, a) and world.fluids.offen(bb, b, a):
		return 2
	return 0


# ---------------------------------------------------------------- Kosten
static func cost(k: String) -> Dictionary:
	return Teile.get_teil(k).get("kost", {})


static func cost_sum(ps: Array) -> Dictionary:
	var out := {}
	for p in ps:
		var c := cost(p["k"])
		for i in c:
			out[i] = out.get(i, 0) + int(c[i])
	return out


# ---------------------------------------------------------------- Aktionen (laufen bei allen Mitspielern gleich ab)
## Liste kompakter Teile [k, m, c, x, y, z, r, t, b] bauen. Rückgabe: {"inv": Erstattung, "n": gebaut}
func build(a: Array) -> Dictionary:
	var back := {}
	var n := 0
	var err := ""
	for e in a:
		if not e is Array or e.size() < 9:
			continue
		var p := unpack(e)
		var why := check(p) if not Teile.get_teil(p["k"]).is_empty() else "Unbekanntes Bauteil"
		if why != "":
			err = why
			for i in cost(p["k"]):
				back[i] = back.get(i, 0) + int(cost(p["k"])[i])
			continue
		if p.get("b", false) or (def(p)["art"] != "kante" and not def(p).get("dach", false) and float(p["z"]) < world.terrain_at(Vector2i(p["x"], p["y"])) + 1.0):
			# Bäume und Felsen darunter werden gefällt und landen im Inventar
			for t in cells(p):
				var dv: int = world.deco_at(t)
				if dv != world.NO_DECO:
					var y: Dictionary = world.ernte(t, dv)
					for i in y:
						back[i] = back.get(i, 0) + int(y[i])
					world.remove_deco(t)
		add(p)
		if not world.geister_t.is_empty() and world.geister_t.erase(world.geist_schl(e)):
			world.geist_rev += 1
		n += 1
	var out := {"n": n}
	if not back.is_empty():
		out["inv"] = back
	if n == 0 and err != "":
		out["err"] = err
	return out


func demolish(us: Array) -> Dictionary:
	var back := {}
	var n := 0
	var err := ""
	for u in us:
		var p: Dictionary = list.get(int(u), {})
		if p.is_empty():
			continue
		var why := removable(p)
		if why != "":
			err = why
			continue
		remove(int(u))
		n += 1
		for i in cost(p["k"]):
			back[i] = back.get(i, 0) + int(cost(p["k"])[i])
	var out := {"n": n}
	if not back.is_empty():
		out["inv"] = back
	if n == 0 and err != "":
		out["err"] = err
	return out


## Aussehen oder Beschriftung ändern
func restyle(u: int, m: String, c: int, t) -> void:
	if not list.has(u):
		return
	var p: Dictionary = list[u]
	if m != "":
		p["m"] = m
	if c >= 0:
		p["c"] = c
	if t != null:
		p["t"] = str(t).left(60)
	rev += 1
	chunks_dirty[chunk_of(p)] = true


static func pack(p: Dictionary) -> Array:
	return [p["k"], p.get("m", ""), int(p.get("c", 0)), int(p["x"]), int(p["y"]), snappedf(float(p["z"]), 0.001), int(p["r"]), str(p.get("t", "")), (1 if p.get("b", false) else 0) + (2 if p.has("s") else 0)]


static func unpack(e: Array) -> Dictionary:
	var p := {"k": str(e[0]), "m": str(e[1]), "c": int(e[2]), "x": int(e[3]), "y": int(e[4]), "z": float(e[5]), "r": posmod(int(e[6]), 4)}
	if str(e[7]) != "":
		p["t"] = str(e[7])
	if int(e[8]) & 1:
		p["b"] = true
	if int(e[8]) & 2:
		p["s"] = 1
	return p


# ---------------------------------------------------------------- Speichern
func to_dict() -> Dictionary:
	var l := []
	for u in list:
		var a := pack(list[u])
		a.append(int(u))
		if list[u].has("hp"):
			a.append(snappedf(list[u]["hp"], 0.1))
		l.append(a)
	return {"next": next, "list": l}


func from_dict(d: Dictionary) -> void:
	clear()
	for a in d.get("list", []):
		if Teile.get_teil(str(a[0])).is_empty():
			continue
		var p := unpack(a)
		p["u"] = int(a[9])
		if a.size() > 10:
			p["hp"] = float(a[10])
		add(p)
	next = maxi(next, int(d.get("next", 1)))

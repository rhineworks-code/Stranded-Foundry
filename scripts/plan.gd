extends RefCounted
## Baupläne: ein Ausschnitt der Fabrik als Daten. Zusammenstellen, drehen, als Text teilen, auf der Platte ablegen.
##
## Aufbau: {"n": Name, "w": Breite, "h": Tiefe, "b": [[Art, x, y, Richtung, Einstellungen, Höhe auf Decken?], …],
##          "k": [[i, j], …] Stromkabel zwischen den Gebäuden i und j aus "b",
##          "m": true, wenn die Orte zu den heutigen Gebäudemaßen passen (Data.FRUEHER),
##          "t": [[Hallenteil, Werkstoff, Farbe, x, y, Höhe über dem Boden, Drehung, Text, Kennzeichen], …]}
## Alle Orte zählen ab der oberen linken Ecke des Ausschnitts.

const Bauwerk := preload("res://scripts/bau/bauwerk.gd")
const Teile := preload("res://scripts/bau/teile.gd")
const ORDNER := "user://bauplaene"
const KOPF := "SFP1:"
const MAX_TEILE := 4000
const NICHT := ["ship", "ark", "rover", "car"]           # lassen sich nicht in einen Plan aufnehmen


static func neu(name_ := "") -> Dictionary:
	return {"n": name_, "w": 1, "h": 1, "b": [], "t": [], "k": [], "m": true}


static func leer(p: Dictionary) -> bool:
	return p.is_empty() or (p["b"].is_empty() and p["t"].is_empty())


static func zahl(p: Dictionary) -> int:
	return p["b"].size() + p["t"].size()


## Gebäude, die ganz oder teilweise im Rechteck stehen (in Kacheln); e = nur dieses Stockwerk, -1 = alle
static func gebaeude_in(world, r: Rect2i, e := -1) -> Array:
	var da := {}
	var out := []
	if r.get_area() < world.buildings.size() * 4:
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				for b in world.alle_an(Vector2i(x, y)):
					if not da.has(b) and (e < 0 or world.etage(b.pos) == e):
						da[b] = true
						out.append(b)
	else:
		for b in world.buildings:
			if r.intersects(Rect2i(b.kachel(), b.size)) and (e < 0 or world.etage(b.pos) == e):
				out.append(b)
	return out.filter(func(b): return not b.type in NICHT)


## Hallenteile, deren Mitte im Rechteck liegt (Wände auch genau auf dem Rand)
static func teile_in(world, r: Rect2i) -> Array:
	var out := []
	var feld := Rect2(r).grow(0.1)
	var c0 := Vector2i((Vector2(r.position) / 16.0).floor()) - Vector2i.ONE
	var c1 := Vector2i((Vector2(r.end) / 16.0).floor()) + Vector2i.ONE
	for cy in range(c0.y, c1.y + 1):
		for cx in range(c0.x, c1.x + 1):
			var ps: Dictionary = world.bau.by_chunk.get(Vector2i(cx, cy), {})
			for u in ps:
				if feld.has_point(Bauwerk.center_of(ps[u])):
					out.append(ps[u])
	return out


## Plan aus Gebäuden und Hallenteilen; schneidet auf die belegte Fläche zu
static func aus(world, gs: Array, ts: Array) -> Dictionary:
	var p := neu()
	if gs.is_empty() and ts.is_empty():
		return p
	var lo := Vector2i(1 << 29, 1 << 29)
	var hi := -lo
	for b in gs:
		var bk: Vector2i = b.kachel() + b.pos_heute() - b.pos
		lo = lo.min(bk)
		hi = hi.max(bk + Data.building_size(b.type, b.dir))
	for q in ts:
		var o := Vector2i(int(q["x"]), int(q["y"]))
		var s := Bauwerk.size_of(q["k"], int(q["r"]))
		if Bauwerk.is_edge(q["k"]):
			s = _kante(q["k"], int(q["r"]))
		lo = lo.min(o)
		hi = hi.max(o + s)
	hi = hi.max(lo + Vector2i.ONE)
	p["w"] = hi.x - lo.x
	p["h"] = hi.y - lo.y
	var boden := _grund(world, Rect2i(lo, hi - lo), ts)
	# Maschinen auf Decken merken sich ihre Höhe über dem Boden; ohne Halle zählt das unterste Stockwerk
	var fuss := boden
	if ts.is_empty() and gs.all(func(b): return b.oben()):
		fuss = gs.reduce(func(m, b): return minf(m, b.fuss_y()), INF)
	var nr := {}                                  # Gebäudeplatz -> Nummer in "b"
	for b in gs:
		nr[b.pos] = p["b"].size()
		var u: Vector2i = b.kachel() + b.pos_heute() - b.pos - lo
		var hoch := []
		if b.oben() and b.fuss_y() - fuss > 0.05:
			hoch = [snappedf(b.fuss_y() - fuss, 0.001)]
		if b.type == "container":
			for l in b.ebenen():
				p["b"].append([b.type, u.x, u.y, b.aus_dir(l), b.einstellung_ebene(l)] + hoch)
			continue
		p["b"].append([b.type, u.x, u.y, b.dir, b.alles_einstellung()] + hoch)
	for k: Vector4i in world.kabel:
		if nr.has(Vector2i(k.x, k.y)) and nr.has(Vector2i(k.z, k.w)):
			p["k"].append([nr[Vector2i(k.x, k.y)], nr[Vector2i(k.z, k.w)]])
	for q in ts:
		var e: Array = Bauwerk.pack(q)
		e[3] = int(e[3]) - lo.x
		e[4] = int(e[4]) - lo.y
		e[5] = snappedf(float(e[5]) - boden, 0.001)
		p["t"].append(e)
	return p


static func _kante(k: String, r: int) -> Vector2i:
	var n: int = Teile.get_teil(k)["g"].x
	return Vector2i(n, 0) if r % 2 == 0 else Vector2i(0, n)


## Bezugshöhe eines Ausschnitts: die Bodenplatten, sonst der höchste Boden darunter
static func _grund(world, r: Rect2i, ts: Array) -> float:
	var h := INF
	for q in ts:
		if q.get("b", false) and Teile.get_teil(q["k"])["art"] == "platte":
			h = minf(h, float(q["z"]))
	if h < INF:
		return h
	return hoehe(world, r)


## Höhe, auf der ein Plan an dieser Stelle steht
static func hoehe(world, r: Rect2i, stufe := 0.0) -> float:
	var h := -INF
	var platte := -INF
	for y in range(r.position.y, r.end.y, 2 if r.size.y > 6 else 1):
		for x in range(r.position.x, r.end.x, 2 if r.size.x > 6 else 1):
			var t := Vector2i(x, y)
			if world.bau.pad.has(t):
				platte = maxf(platte, float(world.bau.pad[t]))
			else:
				h = maxf(h, world.terrain_at(t))
	if stufe > 0.0:
		h = ceilf((h + 0.05) / stufe) * stufe
	return maxf(maxf(h, platte), 0.0)


## Um 90° im Uhrzeigersinn gedreht
static func drehe(p: Dictionary) -> Dictionary:
	var q := {"n": p["n"], "w": p["h"], "h": p["w"], "b": [], "t": [], "k": p.get("k", []), "m": true}
	var H: int = p["h"]
	for e in p["b"]:
		var s := Data.building_size(e[0], int(e[3]))
		var n: Array = e.duplicate()
		n[1] = H - int(e[2]) - s.y
		n[2] = int(e[1])
		n[3] = (int(e[3]) + 1) % 4
		q["b"].append(n)
	for e in p["t"]:
		var s := _kante(e[0], int(e[6])) if Bauwerk.is_edge(e[0]) else Bauwerk.size_of(e[0], int(e[6]))
		var n: Array = e.duplicate()
		n[3] = H - int(e[4]) - s.y
		n[4] = int(e[3])
		n[6] = (int(e[6]) + 1) % 4
		q["t"].append(n)
	return q


## Gebäude, die der Plan braucht: Art -> Anzahl
static func bedarf(p: Dictionary) -> Dictionary:
	var d := {}
	for e in p["b"]:
		d[e[0]] = int(d.get(e[0], 0)) + 1
	return d


## Rohstoffe für die Hallenteile
static func material(p: Dictionary) -> Dictionary:
	var d := {}
	for e in p["t"]:
		var c := Bauwerk.cost(e[0])
		for i in c:
			d[i] = int(d.get(i, 0)) + int(c[i])
	return d


# ---------------------------------------------------------------- Text und Dateien
static func als_text(p: Dictionary) -> String:
	return KOPF + Marshalls.raw_to_base64(JSON.stringify(p).to_utf8_buffer().compress(FileAccess.COMPRESSION_GZIP))


## Plan aus einem geteilten Text; leer, wenn er nicht stimmt
static func aus_text(s: String) -> Dictionary:
	s = s.strip_edges()
	if not s.begins_with(KOPF) or s.length() > 2000000:
		return {}
	var roh := Marshalls.base64_to_raw(s.substr(KOPF.length()))
	if roh.size() < 18:
		return {}
	var txt := roh.decompress_dynamic(8000000, FileAccess.COMPRESSION_GZIP).get_string_from_utf8()
	return pruefe(JSON.parse_string(txt))


## Nur bekannte Teile mit brauchbaren Zahlen übernehmen
static func pruefe(d: Variant) -> Dictionary:
	if not d is Dictionary or not d.get("b") is Array or not d.get("t") is Array:
		return {}
	var p := neu(str(d.get("n", "")).left(60))
	var nr := []                                  # alte Nummer -> neue Nummer oder -1
	for e in d["b"]:
		nr.append(-1)
		if p["b"].size() >= MAX_TEILE or not e is Array or e.size() < 4 or not Data.buildings.has(str(e[0])) or str(e[0]) in NICHT:
			continue
		p["b"].append([str(e[0]), clampi(int(e[1]), 0, 400), clampi(int(e[2]), 0, 400), posmod(int(e[3]), 4), e[4] if e.size() > 4 and e[4] is Dictionary else {}] + ([clampf(float(e[5]), 0.0, 80.0)] if e.size() > 5 and float(e[5]) > 0.0 else []))
		nr[-1] = p["b"].size() - 1
	if d.get("k") is Array:
		for e in d["k"]:
			if e is Array and e.size() == 2 and int(e[0]) >= 0 and int(e[1]) >= 0 and int(e[0]) < nr.size() and int(e[1]) < nr.size() and nr[int(e[0])] >= 0 and nr[int(e[1])] >= 0 and int(e[0]) != int(e[1]):
				p["k"].append([nr[int(e[0])], nr[int(e[1])]])
	else:
		_alt_kabel(p)
	for e in d["t"]:
		if p["t"].size() >= MAX_TEILE or not e is Array or e.size() < 9 or Teile.get_teil(str(e[0])).is_empty() or Teile.get_teil(str(e[0]))["art"] == "halle":
			continue
		p["t"].append([str(e[0]), str(e[1]), int(e[2]), clampi(int(e[3]), 0, 400), clampi(int(e[4]), 0, 400), clampf(float(e[5]), -20.0, 80.0), posmod(int(e[6]), 4), str(e[7]).left(60), int(e[8])])
	if leer(p):
		return {}
	if not d.get("m", false):
		_alte_masse(p)
	var hi := Vector2i.ONE
	for e in p["b"]:
		hi = hi.max(Vector2i(e[1], e[2]) + Data.building_size(e[0], e[3]))
	for e in p["t"]:
		hi = hi.max(Vector2i(e[3], e[4]) + (_kante(e[0], e[6]) if Bauwerk.is_edge(e[0]) else Bauwerk.size_of(e[0], e[6])))
	p["w"] = hi.x
	p["h"] = hi.y
	return p


## Baupläne mit früheren Gebäudemaßen: so verschieben, dass jede Ausgabe auf derselben Kachel bleibt
static func _alte_masse(p: Dictionary) -> void:
	var lo := Vector2i.ZERO
	for e in p["b"]:
		var v: Vector2i = Data.versatz(e[0], e[3])
		e[1] += v.x
		e[2] += v.y
		lo = lo.min(Vector2i(e[1], e[2]))
	for e in p["b"]:
		e[1] -= lo.x
		e[2] -= lo.y
	for e in p["t"]:
		e[3] -= lo.x
		e[4] -= lo.y


## Baupläne aus der Zeit, als sich Masten von selbst verbanden: die Kabel nachtragen
static func _alt_kabel(p: Dictionary) -> void:
	var l := []
	for e in p["b"]:
		var def: Dictionary = Data.buildings[e[0]]
		l.append({"type": e[0], "r": Rect2i(Vector2i(e[1], e[2]), Data.building_size(e[0], e[3])), "y": float(e[5]) if e.size() > 5 else 0.0, "e": roundi(float(e[5]) * 4.0) if e.size() > 5 else 0,
			"strom": Data.is_pole(e[0]) or float(def.get("power", 0.0)) > 0.0 or def.has("supply") or e[0] in Data.GRATIS_STROM or e[0] == "accumulator"})
	var r := preload("res://scripts/kabel.gd").aus_alt(l)
	p["k"] = r["k"]
	for i in r["t"]:
		p["b"][i][4] = p["b"][i][4].merged({"_l": 0}, true)


static func liste() -> Array:
	var out := []
	var d := DirAccess.open(ORDNER)
	if d == null:
		return out
	for f in d.get_files():
		if f.ends_with(".json"):
			var p := pruefe(JSON.parse_string(FileAccess.get_file_as_string(ORDNER + "/" + f)))
			if not p.is_empty():
				p["id"] = f.trim_suffix(".json")
				out.append(p)
	out.sort_custom(func(a, b): return str(a["n"]).naturalnocasecmp_to(str(b["n"])) < 0)
	return out


static func speichere(p: Dictionary) -> String:
	DirAccess.make_dir_recursive_absolute(ORDNER)
	var id: String = p.get("id", "")
	if id == "":
		id = "p%d_%03d" % [int(Time.get_unix_time_from_system()), randi() % 1000]
	var q := p.duplicate()
	q.erase("id")
	var f := FileAccess.open(ORDNER + "/" + id + ".json", FileAccess.WRITE)
	if f == null:
		return ""
	f.store_string(JSON.stringify(q))
	return id


static func loesche(id: String) -> void:
	if id != "" and id.is_valid_filename():
		DirAccess.remove_absolute(ORDNER + "/" + id + ".json")

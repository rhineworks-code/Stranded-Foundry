extends RefCounted
## Stromkabel: Regeln für das Verkabeln von Hand (Reichweite, Anschlüsse, Kosten) und die Liste der verlegten Kabel in world.gd.
## Ein Kabel ist ein Vector4i aus den beiden Gebäudeplätzen (pos), der kleinere zuerst.
## Gebäude Wand an Wand brauchen kein Kabel, siehe power.gd.

const GEB := 8.0                 # höchstens so weit reicht ein Kabel zwischen zwei Gebäuden (Felder)
const GEB_MAST := 20.0           # … zwischen Mast und Gebäude (auch wenn der Mast weiter reicht)
const AN_GEB := 3                # Anschlüsse eines Gebäudes
const AN_KLEIN := 2              # … eines Greifarms oder Teleportbands
## frühere Selbstverkabelung (für alte Spielstände und Baupläne): Mast -> [Reichweite, versorgter Rand]
const FRUEHER := {"pole": [7.5, 2], "medium_pole": [11.0, 4], "big_pole": [32.0, 2], "substation": [20.0, 9], "power_switch": [7.5, -1]}


static func schl(a: Vector2i, b: Vector2i) -> Vector4i:
	return Vector4i(a.x, a.y, b.x, b.y) if a < b else Vector4i(b.x, b.y, a.x, a.y)


static func von(k: Vector4i) -> Vector2i:
	return Vector2i(k.x, k.y)


static func nach(k: Vector4i) -> Vector2i:
	return Vector2i(k.z, k.w)


## Hat dieses Gebäude etwas mit Strom zu tun?
static func strom(b) -> bool:
	return Data.is_pole(b.type) or b.is_consumer() or b.is_generator() or b.ist_speicher()


## Nimmt Strom von Nachbarn, gibt ihn aber nicht an Maschinen weiter
static func blatt(type: String) -> bool:
	return Data.is_inserter(type) or type == "teleport_belt"


static func anschluesse(type: String) -> int:
	return int(Data.POLES[type]["n"]) if Data.is_pole(type) else (AN_KLEIN if blatt(type) else AN_GEB)


static func reich(a: String, b: String) -> float:
	var ma := Data.is_pole(a)
	var mb := Data.is_pole(b)
	if ma and mb:
		return minf(Data.POLES[a]["weit"], Data.POLES[b]["weit"])
	if ma or mb:
		return minf(Data.POLES[a if ma else b]["weit"], GEB_MAST)
	return GEB


## Länge in Feldern: bei großen Gebäuden zählt der Rand, nicht die Mitte
static func laenge(ra: Rect2i, ya: float, rb: Rect2i, yb: float) -> float:
	var a := Rect2(ra).grow(-0.5)
	var b := Rect2(rb).grow(-0.5)
	var dx := maxf(0.0, maxf(b.position.x - a.end.x, a.position.x - b.end.x))
	var dz := maxf(0.0, maxf(b.position.y - a.end.y, a.position.y - b.end.y))
	return Vector3(dx, ya - yb, dz).length()


static func laenge_von(a, b) -> float:
	return laenge(Rect2i(a.kachel(), a.size), a.fuss_y(), Rect2i(b.kachel(), b.size), b.fuss_y())


## Kupferkabel für diese Länge
static func kosten(l: float) -> int:
	return maxi(1, ceili(l * 0.5 - 0.001))


static func kosten_von(world, k: Vector4i) -> int:
	var a = world.building_at(von(k))
	var b = world.building_at(nach(k))
	return kosten(laenge_von(a, b)) if a != null and b != null else 1


## Gebäude, das genau an diesem Platz steht
static func an_platz(world, p: Vector2i):
	var b = world.building_at(p)
	return b if b != null and b.pos == p else null


static func belegt(world, p: Vector2i) -> int:
	return world.kabel_an.get(p, []).size()


static func fehler(world, p: Vector2i, q: Vector2i) -> String:
	var a = an_platz(world, p)
	var b = an_platz(world, q)
	if a == null or b == null:
		return "Hier steht nichts, was Strom braucht"
	if a == b:
		return "Das Kabel braucht zwei verschiedene Enden"
	for c in [a, b]:
		if not strom(c):
			return "%s braucht keinen Strom" % Data.item_name(c.type)
	if world.kabel.has(schl(p, q)):
		return "Hier hängt schon ein Kabel"
	for c in [a, b]:
		if belegt(world, c.pos) >= anschluesse(c.type):
			return "%s: alle %d Anschlüsse belegt" % [Data.item_name(c.type), anschluesse(c.type)]
	var l := laenge_von(a, b)
	var r := reich(a.type, b.type)
	if l > r + 0.01:
		return "Zu weit: %s von höchstens %d Feldern" % [("%.1f" % l).replace(".", ","), int(r)]
	return ""


static func dazu(world, k: Vector4i) -> void:
	world.kabel[k] = true
	for p in [von(k), nach(k)]:
		if not world.kabel_an.has(p):
			world.kabel_an[p] = []
		world.kabel_an[p].append(k)
	world.kabel_g.erase(k)
	world.kabel_rev += 1
	world.power.dirty = true


static func weg(world, k: Vector4i) -> void:
	if not world.kabel.erase(k):
		return
	for p in [von(k), nach(k)]:
		var l: Array = world.kabel_an.get(p, [])
		l.erase(k)
		if l.is_empty():
			world.kabel_an.erase(p)
	world.kabel_rev += 1
	world.power.dirty = true


## Alle Kabel an einem Gebäude abnehmen; gibt das Kupferkabel zurück
static func alle_weg(world, p: Vector2i) -> int:
	var n := 0
	for k in world.kabel_an.get(p, []).duplicate():
		n += kosten_von(world, k)
		weg(world, k)
	return n


## Mehrere Kabel verlegen, solange das Material n reicht. Mit merken wird der Rest vorgemerkt.
static func verlegen(world, liste: Array, n: int, merken: bool) -> Dictionary:
	var rest := n
	var gut := 0
	var err := ""
	for e in liste:
		if not e is Array or e.size() < 4:
			continue
		var p := Vector2i(int(e[0]), int(e[1]))
		var q := Vector2i(int(e[2]), int(e[3]))
		var k := schl(p, q)
		var f := fehler(world, p, q)
		if f == "":
			var c := kosten_von(world, k)
			if c <= rest:
				rest -= c
				gut += 1
				dazu(world, k)
				continue
			f = "Zu wenig Kupferkabel"
		if merken and not world.kabel.has(k) and p != q and world.kabel_g.size() < 4000 and _kommt(world, p) and _kommt(world, q):
			world.kabel_g[k] = true
			world.geist_rev += 1
		err = f
	var out := {"n": gut}
	if rest > 0:
		out["inv"] = {"copper_cable": rest}
	if gut == 0 and err != "" and not merken:
		out["err"] = err
	return out


## Steht hier etwas oder ist hier etwas vorgemerkt?
static func _kommt(world, p: Vector2i) -> bool:
	return an_platz(world, p) != null or world.geister.has(p)


## Vorgemerkte Kabel, deren Enden es nicht mehr gibt
static func putzen(world) -> void:
	for k in world.kabel_g.keys():
		if not _kommt(world, von(k)) or not _kommt(world, nach(k)):
			world.kabel_g.erase(k)
			world.geist_rev += 1


# ---------------------------------------------------------------- frühere Selbstverkabelung
## Für alte Spielstände und Baupläne: welche Kabel ergeben dasselbe Netz wie früher?
## l: [{"type", "r": Rect2i, "y": Höhe, "e": Stockwerk, "strom": braucht oder liefert er Strom}], in Baureihenfolge.
## Ergebnis: {"k": [[i, j], …], "t": [i, …]} – Kabel und Gebäude, die keinen Strom weitergeben dürfen, weil sonst zwei Netze zu einem würden
static func aus_alt(l: Array) -> Dictionary:
	var out := {"k": [], "t": []}
	var masten := []
	var schalter := []
	var korb := {}
	for i in l.size():
		if FRUEHER.has(l[i]["type"]):
			(schalter if l[i]["type"] == "power_switch" else masten).append(i)
			var c := Vector2i((_mitte(l[i]) / 32.0).floor())
			if not korb.has(c):
				korb[c] = []
			korb[c].append(i)
	if masten.is_empty():
		return out
	# Masten: kürzeste Verbindungen zuerst, jede nur, wenn sie zwei Teile zusammenbringt
	var paare := []
	for i in masten:
		for j in _nahe(l, korb, i):
			if j > i and l[j]["type"] != "power_switch":
				paare.append([_ab(l[i], l[j]), i, j])
	paare.sort_custom(func(a, b): return a[0] < b[0] or (a[0] == b[0] and (a[1] < b[1] or (a[1] == b[1] and a[2] < b[2]))))
	var kopf := range(l.size())
	for e in paare:
		if _eins(kopf, e[1], e[2]):
			out["k"].append([e[1], e[2]])
	# Schalter: je ein Kabel zum nächsten Mast jedes angrenzenden Netzes
	for i in schalter:
		var da := {}
		var nah := _nahe(l, korb, i).filter(func(j): return l[j]["type"] != "power_switch")
		nah.sort_custom(func(a, b): return _ab(l[i], l[a]) < _ab(l[i], l[b]))
		for j in nah:
			var w := _wurzel(kopf, j)
			if not da.has(w):
				da[w] = true
				out["k"].append([i, j])
	# Gebäude: der zuerst gebaute Mast in der Nähe versorgte sie
	var feld := {}
	for m in range(masten.size() - 1, -1, -1):
		var e: Dictionary = l[masten[m]]
		var r: Rect2i = (e["r"] as Rect2i).grow(int(FRUEHER[e["type"]][1]))
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				var t := Vector2i(x, y)
				if not feld.has(t):
					feld[t] = []
				feld[t].push_front(masten[m])
	var mast := []                                # versorgender Mast oder -1
	var platz := {}
	for i in l.size():
		mast.append(-1)
		var e: Dictionary = l[i]
		if not e["strom"] or FRUEHER.has(e["type"]):
			continue
		var r: Rect2i = e["r"]
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				platz[Vector3i(x, y, e["e"])] = i
				for m in feld.get(Vector2i(x, y), []):
					if absf(float(l[m]["y"]) - float(e["y"])) < 5.0:
						if mast[i] < 0 or m < mast[i]:
							mast[i] = m
						break
	# Wand an Wand: dieselbe Gruppe, solange beide am selben Netz hingen. Sonst gibt eins von beiden nichts weiter
	var paar := []
	var trenn := {}
	var arme := {}                                # Greifarm -> Nachbarmaschinen
	for i in l.size():
		var e: Dictionary = l[i]
		if not e["strom"] or FRUEHER.has(e["type"]):
			continue
		var r: Rect2i = e["r"]
		var h: int = e["e"]
		var nb := {}
		for y in range(r.position.y, r.end.y):
			nb[platz.get(Vector3i(r.end.x, y, h), -1)] = true
		for x in range(r.position.x, r.end.x):
			nb[platz.get(Vector3i(x, r.end.y, h), -1)] = true
		for j: int in nb:
			if j < 0 or absf(float(l[j]["y"]) - float(e["y"])) > 1.2:
				continue
			var bi := blatt(e["type"])
			if bi != blatt(l[j]["type"]):
				var a: int = i if bi else j
				if not arme.has(a):
					arme[a] = []
				arme[a].append(j if bi else i)
			else:
				paar.append([i, j])
	var gruppe := []
	var g_netz := {}                              # Gruppe -> früheres Netz
	var fertig := false
	while not fertig:
		# träfen sich zwei Netze (auch über bisher unversorgte Gebäude), gibt eins davon nichts weiter; dann von vorn
		fertig = true
		gruppe = range(l.size())
		g_netz = {}
		for i in l.size():
			if mast[i] >= 0:
				g_netz[i] = _wurzel(kopf, mast[i])
		for p in paar:
			if trenn.has(p[0]) or trenn.has(p[1]):
				continue
			var w0 := _wurzel(gruppe, p[0])
			var w1 := _wurzel(gruppe, p[1])
			var n0: int = g_netz.get(w0, -1)
			var n1: int = g_netz.get(w1, -1)
			if n0 >= 0 and n1 >= 0 and n0 != n1:
				trenn[p[0] if mast[p[0]] < 0 else p[1]] = true
				fertig = false
				break
			_eins(gruppe, w0, w1)
			if maxi(n0, n1) >= 0:
				g_netz[_wurzel(gruppe, w0)] = maxi(n0, n1)
	out["t"] = trenn.keys()
	var glieder := {}
	for i in l.size():
		if l[i]["strom"] and not FRUEHER.has(l[i]["type"]):
			var w := _wurzel(gruppe, i)
			if not glieder.has(w):
				glieder[w] = []
			glieder[w].append(i)
	for w in glieder:
		var netz := -1
		var best := []
		var arm := false
		var frei := true                          # Greifarme: nur Nachbarn am selben Netz
		var nachbar := false
		var um := -1                              # zuerst gebautes Umspannwerk in der Nähe
		for i: int in glieder[w]:
			for t in _felder(l[i]["r"]):
				for m in feld.get(t, []):
					if l[m]["type"] == "substation" and absf(float(l[m]["y"]) - float(l[i]["y"])) < 5.0:
						if um < 0 or m < um:
							um = m
						break
			if mast[i] < 0:
				continue
			netz = _wurzel(kopf, mast[i])
			var d := _ab(l[mast[i]], l[i])
			if l[mast[i]]["type"] != "substation" and (best.is_empty() or d < best[0]):
				best = [d, mast[i], i]
			elif best.is_empty():
				best = [d + 100.0, mast[i], i]
		for i: int in glieder[w]:
			if blatt(l[i]["type"]):
				arm = true
				for j in arme.get(i, []):
					var nn: int = -1 if trenn.has(j) else int(g_netz.get(_wurzel(gruppe, j), -1))
					if nn < 0:
						continue
					if nn == netz:
						nachbar = true
					else:
						frei = false
		# versorgt der Nachbar oder das Umspannwerk auch künftig, braucht es kein Kabel
		if netz < 0 or (frei if arm and (nachbar or not frei) else (um >= 0 and _wurzel(kopf, um) == netz)):
			continue
		out["k"].append([best[1], best[2]])
	return out


static func _felder(r: Rect2i) -> Array:
	var out := []
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			out.append(Vector2i(x, y))
	return out


static func _mitte(e: Dictionary) -> Vector2:
	return Vector2((e["r"] as Rect2i).position) + Vector2((e["r"] as Rect2i).size) * 0.5


static func _ab(a: Dictionary, b: Dictionary) -> float:
	var d := _mitte(a) - _mitte(b)
	return Vector3(d.x, float(a["y"]) - float(b["y"]), d.y).length()


## Masten und Schalter in früherer Reichweite
static func _nahe(l: Array, korb: Dictionary, i: int) -> Array:
	var out := []
	var c := Vector2i((_mitte(l[i]) / 32.0).floor())
	for dy in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			for j in korb.get(c + Vector2i(dx, dy), []):
				if j != i and _ab(l[i], l[j]) <= minf(FRUEHER[l[i]["type"]][0], FRUEHER[l[j]["type"]][0]) + 0.01:
					out.append(j)
	return out


static func _wurzel(k: Array, i: int) -> int:
	while k[i] != i:
		k[i] = k[k[i]]
		i = k[i]
	return i


static func _eins(k: Array, a: int, b: int) -> bool:
	a = _wurzel(k, a)
	b = _wurzel(k, b)
	if a == b:
		return false
	k[maxi(a, b)] = mini(a, b)
	return true


## Alter Spielstand ohne Kabelliste: dieselben Netze mit Kabeln nachbauen (kostenlos)
static func altstand(world) -> void:
	var bs: Array = world.buildings
	var e := aus_alt(bs.map(func(b): return {"type": b.type, "r": Rect2i(b.kachel(), b.size), "y": b.fuss_y(), "e": world.etage(b.pos), "strom": strom(b)}))
	for i in e["t"]:
		bs[i].leiter = false
	for p in e["k"]:
		dazu(world, schl(bs[p[0]].pos, bs[p[1]].pos))

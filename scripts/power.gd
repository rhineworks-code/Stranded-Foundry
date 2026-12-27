extends RefCounted
## Stromnetze: Masten verbinden sich per Reichweite (es zählt die kürzere der beiden), Gebäude im Versorgungsbereich hängen am Netz.
## Reihenfolge der Quellen: Sonne und Wind zuerst, dann alles mit Brennstoff, zuletzt die Stromspeicher. Was übrig bleibt, lädt die Speicher.

const KORB := 32                 # Kantenlänge der Suchkörbe für Nachbarmasten (= größte Reichweite)

var world = null
var dirty := true
var networks: Array = []         # [{poles, consumers, renew, generators, speicher, demand, supply, sat, bat, bat_max, bat_kw}]
var links: Array = []            # [[Mast, Mast], …] für die Leitungen
var schalter: Array = []
var nb := {}                     # Mast -> Masten in Reichweite, nächste zuerst


func _neu() -> Dictionary:
	return {"poles": [], "consumers": [], "renew": [], "generators": [], "speicher": [], "demand": 0.0, "supply": 0.0, "sat": 0.0, "bat": 0.0, "bat_max": 0.0, "bat_kw": 0.0}


func rebuild() -> void:
	dirty = false
	networks = []
	links = []
	schalter = []
	nb = {}
	var poles := []
	var korb := {}
	var etagen: bool = not world.oben_an.is_empty()
	for b in world.buildings:
		b.network = -1
		if Data.is_pole(b.type):
			poles.append(b)
			if b.type == "power_switch":
				schalter.append(b)
			var ub: Vector2i = world.unten(b.pos)
			var k := Vector2i(floori(ub.x / float(KORB)), floori(ub.y / float(KORB)))
			if not korb.has(k):
				korb[k] = []
			korb[k].append(b)
	# Nachbarn in Reichweite, nächste zuerst
	for p in poles:
		var up: Vector2i = world.unten(p.pos)
		var kp := Vector2i(floori(up.x / float(KORB)), floori(up.y / float(KORB)))
		var near := []
		for dy in [-1, 0, 1]:
			for dx in [-1, 0, 1]:
				for q in korb.get(kp + Vector2i(dx, dy), []):
					if q == p or (p.type == "power_switch" and q.type == "power_switch"):
						continue
					var d2: float = p.mitte().distance_squared_to(q.mitte())
					if etagen:
						d2 += pow(p.fuss_y() - q.fuss_y(), 2.0)
					var r := minf(p.weit, q.weit)
					if d2 <= r * r + 0.001:
						near.append([d2, q])
		near.sort_custom(func(a, b): return a[0] < b[0])
		nb[p] = near.map(func(e): return e[1])
	# Masten zu Netzen gruppieren; ein ausgeschalteter Schalter verbindet nichts
	for p in poles:
		if p.network >= 0 or (p.type == "power_switch" and not p.an):
			continue
		var id := networks.size()
		var net := _neu()
		networks.append(net)
		var queue := [p]
		p.network = id
		while not queue.is_empty():
			var cur = queue.pop_back()
			net["poles"].append(cur)
			for q in nb[cur]:
				if q.network < 0 and not (q.type == "power_switch" and not q.an):
					q.network = id
					queue.append(q)
	# Leitungen: einfache Masten hängen an bis zu 4 nächsten Nachbarn, alle anderen nur so oft wie nötig (kürzeste zuerst)
	var paare := []
	var seen := {}
	for p in poles:
		for i in mini(6, nb[p].size()):
			var q = nb[p][i]
			var a: int = p.get_instance_id()
			var b: int = q.get_instance_id()
			var key := [mini(a, b), maxi(a, b)]
			if seen.has(key):
				continue
			var klein: bool = p.type == "pole" and q.type == "pole"
			if klein and i >= 4:
				continue
			seen[key] = true
			paare.append([p.mitte().distance_squared_to(q.mitte()) - (1e6 if klein else 0.0), p, q])
	paare.sort_custom(func(x, y): return x[0] < y[0])
	var kopf := {}
	for e in paare:
		var a = e[1]
		while kopf.has(a):
			a = kopf[a]
		var b = e[2]
		while kopf.has(b):
			b = kopf[b]
		if a != b:
			kopf[a] = b
		elif e[0] >= 0.0:
			continue
		links.append([e[1], e[2]])
	# große Masten drehen ihre Ausleger quer zu den Leitungen
	var lauf := {}
	for l in links:
		var d: Vector2 = l[1].mitte() - l[0].mitte()
		var v := Vector2.from_angle(d.angle() * 2.0)
		for p in l:
			lauf[p] = lauf.get(p, Vector2.ZERO) + v
	for p in lauf:
		var a: float = lauf[p].angle() * 0.5
		p.blick = wrapf(-a - PI * 0.5, -PI * 0.5, PI * 0.5)
	# versorgte Felder: Feld -> Rang des Masts (der zuerst gebaute gewinnt)
	var feld := {}
	for i in range(poles.size() - 1, -1, -1):
		var p = poles[i]
		if p.um < 0:
			continue
		var r: Rect2i = p.bereich()
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				var t := Vector2i(x, y)
				if not etagen:
					feld[t] = i
				elif feld.has(t):
					feld[t].push_front(i)
				else:
					feld[t] = [i]
	for b in world.buildings:
		if Data.is_pole(b.type) or not (b.is_consumer() or b.is_generator() or b.ist_speicher()):
			continue
		var best := -1
		for y in b.size.y:
			for x in b.size.x:
				if etagen:
					# Masten versorgen auch das Stockwerk darüber und darunter
					for i: int in feld.get(world.unten(b.pos) + Vector2i(x, y), []):
						if (best < 0 or i < best) and absf(poles[i].fuss_y() - b.fuss_y()) < 5.0:
							best = i
					continue
				var i: int = feld.get(b.pos + Vector2i(x, y), -1)
				if i >= 0 and (best < 0 or i < best):
					best = i
		if best < 0:
			continue
		b.network = poles[best].network
		var net: Dictionary = networks[b.network]
		if b.ist_speicher():
			net["speicher"].append(b)
		elif b.is_generator():
			net["renew" if b.type in Data.GRATIS_STROM else "generators"].append(b)
		else:
			net["consumers"].append(b)


func update(dt: float) -> void:
	if dirty:
		rebuild()
	for b in world.buildings:
		if b.is_consumer() and b.network < 0:
			b.power_sat = 0.0
	for net in networks:
		var demand := 0.0
		for c in net["consumers"]:
			if c.sig_frei and c.wants_power():
				demand += c.power_kw
		var bat := 0.0
		var laden := 0.0
		var geben := 0.0
		var sp: Array = net["speicher"]
		for s in sp:
			bat += s.energie
			laden += s.kann_nehmen(dt)
			geben += s.kann_geben(dt)
		var soll := demand + laden
		var frei := _liefern(net["renew"], soll, dt)
		var rest := _liefern(net["generators"], maxf(0.0, soll - frei.x), dt)
		var ist := frei.x + rest.x
		var kw := 0.0          # Speicher: + lädt, − gibt ab
		if not sp.is_empty():
			if ist >= demand:
				kw = minf(laden, ist - demand)
				for s in sp:
					s.fliesse(kw * s.kann_nehmen(dt) / laden if laden > 0.0 else 0.0, dt)
			else:
				kw = -minf(geben, demand - ist)
				for s in sp:
					s.fliesse(kw * s.kann_geben(dt) / geben if geben > 0.0 else 0.0, dt)
		var sat := 0.0
		if demand > 0.0:
			sat = clampf((ist - maxf(0.0, kw) + maxf(0.0, -kw)) / demand, 0.0, 1.0)
		for c in net["consumers"]:
			c.power_sat = sat
		net["demand"] = demand
		net["supply"] = frei.y + rest.y
		net["sat"] = sat
		net["bat"] = bat
		net["bat_max"] = sp.size() * (sp[0].MAX_KJ if not sp.is_empty() else 0.0)
		net["bat_kw"] = kw
		if net["supply"] - kw > 0.0 and demand > 0.0:
			world.on_produced("power", 1)


## Bedarf gleichmäßig auf die Quellen verteilen; gibt (geliefert, möglich) in kW zurück
func _liefern(quellen: Array, soll: float, dt: float) -> Vector2:
	if quellen.is_empty():
		return Vector2.ZERO
	var kann := 0.0
	var l := PackedFloat64Array()
	for g in quellen:
		var s: float = g.available_supply() if g.sig_frei else 0.0
		l.append(s)
		kann += s
	var f := clampf(soll / kann, 0.0, 1.0) if kann > 0.0 else 0.0
	for i in quellen.size():
		quellen[i].consume_supply(l[i] * f * dt)
	return Vector2(kann * f, kann)


func network_text(id: int) -> String:
	if id < 0 or id >= networks.size():
		return ""
	var n: Dictionary = networks[id]
	var s := "Netz: Bedarf %s / Verfügbar %s (%d%%)" % [Data.kw_text(n["demand"]), Data.kw_text(n["supply"]), int(n["sat"] * 100)]
	if float(n["bat_max"]) > 0.0:
		s += "\nSpeicher: %d %% (%s)" % [int(100.0 * n["bat"] / n["bat_max"]), "lädt" if n["bat_kw"] > 0.5 else ("gibt ab" if n["bat_kw"] < -0.5 else "ruht")]
	return s


## Netze, an die ein Schalter grenzt
func netze_an(s) -> Array:
	var l := []
	for p in nb.get(s, []):
		if p.network >= 0 and p.network < networks.size() and not networks[p.network] in l:
			l.append(networks[p.network])
	return l


func total_stats() -> Vector2:
	var d := 0.0
	var s := 0.0
	for n in networks:
		d += n["demand"]
		s += n["supply"]
	return Vector2(d, s)


## Ladestand aller Speicher: (kJ, größtmöglich, kW)
func speicher_stats() -> Vector3:
	var v := Vector3.ZERO
	for n in networks:
		v += Vector3(n["bat"], n["bat_max"], n["bat_kw"])
	return v

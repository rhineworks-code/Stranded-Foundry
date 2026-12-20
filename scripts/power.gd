extends RefCounted
## Stromnetze: Masten verbinden sich per Reichweite, Gebäude im Versorgungsbereich hängen am Netz.

var world = null
var dirty := true
var networks: Array = []
var links: Array = []      # [[pole, pole], ...] für Leitungen   # [{ "poles": [], "consumers": [], "generators": [], "demand": 0, "supply": 0, "sat": 0 }]


func rebuild() -> void:
	dirty = false
	networks = []
	var poles := []
	for b in world.buildings:
		b.network = -1
		if b.type == "pole":
			poles.append(b)
	# Masten zu Netzen gruppieren (BFS)
	var reach2: float = 7.5 * 7.5
	for p in poles:
		if p.network >= 0:
			continue
		var id := networks.size()
		var net := {"poles": [], "consumers": [], "generators": [], "demand": 0.0, "supply": 0.0, "sat": 0.0}
		networks.append(net)
		var queue := [p]
		p.network = id
		while not queue.is_empty():
			var cur = queue.pop_back()
			net["poles"].append(cur)
			for q in poles:
				if q.network < 0 and Vector2(cur.pos - q.pos).length_squared() <= reach2:
					q.network = id
					queue.append(q)
	# Leitungen (jeder Mast max. 4 nächste Nachbarn)
	links = []
	var seen := {}
	for p in poles:
		var near := []
		for q in poles:
			if q != p and Vector2(p.pos - q.pos).length_squared() <= reach2:
				near.append(q)
		near.sort_custom(func(a, b): return Vector2(p.pos - a.pos).length_squared() < Vector2(p.pos - b.pos).length_squared())
		for i in mini(4, near.size()):
			var q = near[i]
			var key := "%d_%d" % [mini(p.get_instance_id(), q.get_instance_id()), maxi(p.get_instance_id(), q.get_instance_id())]
			if not seen.has(key):
				seen[key] = true
				links.append([p, q])
	# Gebäude zuordnen
	for b in world.buildings:
		if b.type == "pole":
			continue
		if not (b.is_consumer() or b.is_generator()):
			continue
		for p in poles:
			if p.covers(b):
				b.network = p.network
				var net: Dictionary = networks[p.network]
				if b.is_generator():
					net["generators"].append(b)
				else:
					net["consumers"].append(b)
				break


func update(dt: float) -> void:
	if dirty:
		rebuild()
	for b in world.buildings:
		if b.is_consumer() and b.network < 0:
			b.power_sat = 0.0
	for net in networks:
		var demand := 0.0
		for c in net["consumers"]:
			if c.wants_power():
				demand += c.power_kw
		var supply := 0.0
		for g in net["generators"]:
			supply += g.available_supply()
		var sat := 0.0
		if demand > 0.0:
			sat = clampf(supply / demand, 0.0, 1.0)
		for c in net["consumers"]:
			c.power_sat = sat
		var load_frac := 0.0
		if supply > 0.0:
			load_frac = clampf(demand / supply, 0.0, 1.0)
		for g in net["generators"]:
			g.consume_supply(g.available_supply() * load_frac * dt)
		net["demand"] = demand
		net["supply"] = supply
		net["sat"] = sat
		if supply > 0.0 and demand > 0.0:
			world.on_produced("power", 1)


func network_text(id: int) -> String:
	if id < 0 or id >= networks.size():
		return ""
	var n: Dictionary = networks[id]
	return "Netz: Bedarf %d kW / Verfügbar %d kW (%d%%)" % [int(n["demand"]), int(n["supply"]), int(n["sat"] * 100)]


func total_stats() -> Vector2:
	var d := 0.0
	var s := 0.0
	for n in networks:
		d += n["demand"]
		s += n["supply"]
	return Vector2(d, s)

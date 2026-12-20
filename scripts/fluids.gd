extends RefCounted
## Rohrnetze: zusammenhängende Rohre bilden ein Netz mit einer Flüssigkeit und gemeinsamem Vorrat.
## Gebäude mit Flüssigkeits-Anschlüssen tauschen mit allen angrenzenden Netzen aus.
## Ein Netz merkt sich seine Flüssigkeit (auch leer), damit Ein- und Ausgänge sauber getrennt bleiben.

const PIPE_CAP := 100.0
var world = null
var dirty := true
var networks: Array = []      # [{pipes, members, fluid, amount, cap}]


func rebuild() -> void:
	dirty = false
	# Vorräte zurück in die Rohre schreiben
	for n in networks:
		var per: float = n["amount"] / maxf(1.0, n["pipes"].size())
		for p in n["pipes"]:
			p.amount = per
			p.ftype = n["fluid"]
	networks = []
	var pipes := []
	for b in world.buildings:
		b.fnets = []
		if b.type == "pipe":
			b.fnet = -1
			pipes.append(b)
	for p in pipes:
		if p.fnet >= 0:
			continue
		var net := {"pipes": [], "members": [], "fluid": "", "amount": 0.0, "cap": 0.0}
		var id := networks.size()
		networks.append(net)
		var q := [p]
		p.fnet = id
		var totals := {}
		while not q.is_empty():
			var cur = q.pop_back()
			net["pipes"].append(cur)
			if cur.ftype != "":
				totals[cur.ftype] = float(totals.get(cur.ftype, 0.0)) + cur.amount
			for d in Data.DIRS:
				var o = world.building_at(cur.pos + d)
				if o == null:
					continue
				if o.type == "pipe":
					if o.fnet < 0:
						o.fnet = id
						q.append(o)
				elif o.has_fluids():
					var role: int = o.fluid_role(cur.pos)
					var found := false
					for m in net["members"]:
						if m[0] == o:
							m[1] = m[1] | role
							found = true
					if not found:
						net["members"].append([o, role])
		net["cap"] = net["pipes"].size() * PIPE_CAP
		var best := ""
		for f in totals:
			if best == "" or totals[f] > totals[best]:
				best = f
		net["fluid"] = best
		net["amount"] = minf(float(totals.get(best, 0.0)), net["cap"])
		for m in net["members"]:
			m[0].fnets.append(id)


func update(dt: float) -> void:
	if dirty:
		rebuild()
	for n in networks:
		for m in n["members"]:
			var b = m[0]
			var role: int = m[1]
			# Eingänge füllen
			if role & 1:
				for f in b.fluid_inputs():
					if n["fluid"] == f and n["amount"] > 0.0:
						var room: float = b.fluid_cap(f) - float(b.fluids.get(f, 0.0))
						var take := minf(room, n["amount"])
						if take > 0.0:
							b.fluids[f] = float(b.fluids.get(f, 0.0)) + take
							n["amount"] -= take
			# Ausgänge leeren (nie in ein Netz, das eine andere Flüssigkeit führt)
			if role & 2:
				for f in b.fluid_outputs():
					if n["fluid"] != "" and n["fluid"] != f and n["amount"] > 0.5:
						continue
					var have := float(b.fluids.get(f, 0.0))
					var give := minf(have, n["cap"] - n["amount"])
					if give > 0.0:
						n["fluid"] = f
						n["amount"] += give
						b.fluids[f] = have - give


func net_of(pipe) -> Dictionary:
	if pipe.fnet < 0 or pipe.fnet >= networks.size():
		return {}
	return networks[pipe.fnet]


func fluid_name(f: String) -> String:
	return Data.FLUIDS[f]["name"] if Data.FLUIDS.has(f) else "leer"


## Text für die Info-Anzeige eines Rohrs
func pipe_text(pipe) -> String:
	var n := net_of(pipe)
	if n.is_empty():
		return "Rohr (nicht verbunden)"
	return "Rohrnetz: %s %d / %d\n%d Rohre, %d Anschlüsse" % [fluid_name(n["fluid"]), int(n["amount"]), int(n["cap"]), n["pipes"].size(), n["members"].size()]


## Leere Netze vergessen ihre Flüssigkeit nicht, solange etwas drin ist; ganz leere werden wieder frei
func flush(pipe) -> void:
	var n := net_of(pipe)
	if not n.is_empty():
		n["amount"] = 0.0
		n["fluid"] = ""

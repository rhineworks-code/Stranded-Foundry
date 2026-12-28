extends RefCounted
## Stromnetze: Kabel zieht der Spieler von Hand (kabel.gd). Gebäude Wand an Wand reichen Strom weiter,
## Umspannwerke versorgen zusätzlich ihre ganze Umgebung.
## Reihenfolge der Quellen: Sonne und Wind zuerst, dann alles mit Brennstoff, zuletzt die Stromspeicher. Was übrig bleibt, lädt die Speicher.

const Kabel := preload("res://scripts/kabel.gd")

var world = null
var dirty := true
var networks: Array = []         # [{poles, consumers, renew, generators, speicher, demand, supply, sat, bat, bat_max, bat_kw}]
var links: Array = []            # [[Gebäude, Gebäude], …]: verlegte Kabel
var kontakte: Array = []         # [[Gebäude, Gebäude, 0 = nebeneinander / 1 = untereinander], …]: Wand an Wand verbunden
var rev := 0                     # zählt jeden Neuaufbau
var schalter: Array = []
var nb := {}                     # Gebäude -> womit es per Kabel verbunden ist


func _neu() -> Dictionary:
	return {"poles": [], "consumers": [], "renew": [], "generators": [], "speicher": [], "demand": 0.0, "supply": 0.0, "sat": 0.0, "bat": 0.0, "bat_max": 0.0, "bat_kw": 0.0}


## Bestand: alles, was mit Strom zu tun hat, in Baureihenfolge. world.gd meldet jedes Aufstellen und Abreißen.
var kn: Array = []
var ohne: Array = []                 # Verbraucher ohne Netz


func dazu(b) -> void:
	if not Kabel.strom(b):
		return
	b.s_art = 2 if Data.is_pole(b.type) else (1 if Kabel.blatt(b.type) else 0)
	b.s_quelle = b.s_art == 2 or b.is_generator() or b.ist_speicher()
	kn.append(b)
	_beruehrt(b)
	dirty = true


func weg(b) -> void:
	if b.s_art < 0:
		return
	kn.erase(b)
	_beruehrt(b)
	b.s_k = []
	b.s_i = -1
	dirty = true


func leeren() -> void:
	kn = []
	ohne = []
	dirty = true


## Nachbarn links und darüber suchen ihre Berührungen beim nächsten Neuaufbau neu
func _beruehrt(b) -> void:
	b.s_neu = true
	for y in b.size.y:
		var c = world.building_at(b.pos + Vector2i(-1, y))
		if c != null:
			c.s_neu = true
	for x in b.size.x:
		var c = world.building_at(b.pos + Vector2i(x, -1))
		if c != null:
			c.s_neu = true


## Gebäude, die b rechts und unten berühren: [[b, Nachbar, 0 = nebeneinander / 1 = untereinander], …]
func _suche_nachbarn(b) -> void:
	b.s_neu = false
	b.s_k = []
	if b.s_art == 2:
		return
	for seite in 2:
		var letzter = null
		for q in (b.size.y if seite == 0 else b.size.x):
			var c = world.building_at(b.pos + (Vector2i(b.size.x, q) if seite == 0 else Vector2i(q, b.size.y)))
			if c == null or c == letzter or c.s_art < 0 or c.s_art == 2:
				continue
			letzter = c
			if absf(b.fuss_y() - c.fuss_y()) <= 1.2:
				b.s_k.append([b, c, seite])


func rebuild() -> void:
	dirty = false
	networks = []
	links = []
	kontakte = []
	schalter = []
	ohne = []
	nb = {}
	var n := kn.size()
	_kopf = PackedInt32Array(range(n))
	for i in n:
		var b = kn[i]
		b.network = -1
		b.s_i = i
		if b.type == "power_switch":
			schalter.append(b)
	var kabel := PackedByteArray()        # hat ein eigenes Kabel
	kabel.resize(n)
	# ---- von Hand gezogene Kabel; ein ausgeschalteter Schalter verbindet nichts
	for k: Vector4i in world.kabel:
		var a = world.building_at(Vector2i(k.x, k.y))
		var b = world.building_at(Vector2i(k.z, k.w))
		if a == null or b == null or a.s_art < 0 or b.s_art < 0:
			continue
		links.append([a, b])
		for e in [[a, b], [b, a]]:
			if not nb.has(e[0]):
				nb[e[0]] = []
			nb[e[0]].append(e[1])
		kabel[a.s_i] = 1
		kabel[b.s_i] = 1
		if not (a.type == "power_switch" and not a.an) and not (b.type == "power_switch" and not b.an):
			_eins(a.s_i, b.s_i)
	# ---- Wand an Wand: Maschinen reichen Strom weiter, Greifarme nehmen nur ab (untereinander reichen sie ihn durch)
	var arme := {}                        # Greifarm -> [[Nachbarmaschine, Berührung], …]
	for i in n:
		var b = kn[i]
		if b.s_neu:
			_suche_nachbarn(b)
		if b.s_k.is_empty() or not b.leiter:
			continue
		for e in b.s_k:
			var c = e[1]
			if not c.leiter:
				continue
			if b.s_art == c.s_art:
				_eins(i, c.s_i)
				kontakte.append(e)
			elif b.s_art == 1:
				if not arme.has(i):
					arme[i] = []
				arme[i].append([c.s_i, e])
			else:
				if not arme.has(c.s_i):
					arme[c.s_i] = []
				arme[c.s_i].append([i, e])
	# ---- Gruppen: eigenes Kabel? eigene Quelle?
	var g_kabel := PackedByteArray()
	g_kabel.resize(n)
	var g_quelle := PackedByteArray()
	g_quelle.resize(n)
	for i in n:
		if kabel[i] == 1:
			g_kabel[_wurzel(i)] = 1
		if kn[i].s_quelle:
			g_quelle[_wurzel(i)] = 1
	# ---- Umspannwerke versorgen ringsum alles, was kein eigenes Kabel hat (das zuerst gebaute gewinnt)
	var umsp := {}
	for i in n:
		if kn[i].type != "substation":
			continue
		var r: Rect2i = kn[i].bereich()
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				for b in world.alle_an(Vector2i(x, y)):
					if b.s_art == 0 or b.s_art == 1:
						var w := _wurzel(b.s_i)
						if g_kabel[w] == 0 and not umsp.has(w) and kn[i].covers(b):
							umsp[w] = i
	var arm_g := {}                       # Greifarmgruppe -> Nachbarn
	for i in arme:
		var w := _wurzel(i)
		if not arm_g.has(w):
			arm_g[w] = []
		arm_g[w].append_array(arme[i])
	for w in umsp:
		if kn[w].s_art != 1:
			_eins(w, umsp[w])
			g_quelle[_wurzel(w)] = 1
	# ---- Greifarme hängen sich an genau ein Netz: eigenes Kabel, sonst die Maschine daneben, sonst das Umspannwerk
	for i in n:
		if kn[i].s_art != 1 or _wurzel(i) != i or g_kabel[i] == 1 or not (arm_g.has(i) or umsp.has(i)):
			continue
		var ziel := -1
		for e in arm_g.get(i, []):
			if g_quelle[_wurzel(e[0])] == 1 and (ziel < 0 or e[0] < ziel):
				ziel = e[0]
		if ziel < 0:
			ziel = umsp[i] if umsp.has(i) else arm_g[i][0][0]
		var zw := _wurzel(ziel)
		for e in arm_g.get(i, []):
			if _wurzel(e[0]) == zw:
				kontakte.append(e[1])
		_kopf[i] = zw
	# ---- Netze
	var netz := PackedInt32Array()
	netz.resize(n)
	netz.fill(-1)
	for i in n:
		var b = kn[i]
		var w := _wurzel(i)
		if g_quelle[w] == 0 or (b.type == "power_switch" and not b.an):
			b.power_sat = 0.0
			ohne.append(b)
			continue
		if netz[w] < 0:
			netz[w] = networks.size()
			networks.append(_neu())
		b.network = netz[w]
		var net: Dictionary = networks[b.network]
		if b.s_art == 2:
			net["poles"].append(b)
		elif not b.s_quelle:
			net["consumers"].append(b)
		elif b.ist_speicher():
			net["speicher"].append(b)
		else:
			net["renew" if b.type in Data.GRATIS_STROM else "generators"].append(b)
	# große Masten drehen ihre Ausleger quer zu den Leitungen
	var lauf := {}
	for l in links:
		var d: Vector2 = l[1].center_px() - l[0].center_px()
		var v := Vector2.from_angle(d.angle() * 2.0)
		for p in l:
			lauf[p] = lauf.get(p, Vector2.ZERO) + v
	for p in lauf:
		if Data.is_pole(p.type):
			var a: float = lauf[p].angle() * 0.5
			p.blick = wrapf(-a - PI * 0.5, -PI * 0.5, PI * 0.5)
	rev += 1


var _kopf := PackedInt32Array()


func _wurzel(i: int) -> int:
	while _kopf[i] != i:
		_kopf[i] = _kopf[_kopf[i]]
		i = _kopf[i]
	return i


func _eins(a: int, b: int) -> void:
	a = _wurzel(a)
	b = _wurzel(b)
	if a != b:
		_kopf[maxi(a, b)] = mini(a, b)


## Wie gut wird dieses Gebäude versorgt? 0 bis 1; auch ohne Bedarf zählt, ob Strom da wäre
func versorgung(b) -> float:
	if b.network < 0 or b.network >= networks.size():
		return 0.0
	var net: Dictionary = networks[b.network]
	if float(net["demand"]) > 0.0:
		return float(net["sat"])
	return 1.0 if float(net["supply"]) + float(net["bat"]) > 0.0 else 0.0


## Statuslampe: 2 = grün (genug Strom), 1 = gelb (etwa die Hälfte), 0 = rot (aus oder kaum Strom)
func licht(b) -> int:
	if not b.sig_frei or b.stun > 0.0:
		return 0
	var v := versorgung(b)
	return 2 if v >= 0.95 else (1 if v >= 0.3 else 0)


func update(dt: float) -> void:
	if dirty:
		rebuild()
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
		if net["supply"] - kw > 0.0 and not net["consumers"].is_empty():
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

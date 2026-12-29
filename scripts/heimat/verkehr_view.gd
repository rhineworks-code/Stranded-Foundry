extends Node3D
## Autos und Busse der Bewohner. Rein fürs Auge: Jeder Rechner lässt seine eigenen Wagen fahren, gezählt wird in heimat.gd.
## Autos kommen aus den Parkplätzen, halten unterwegs und kehren zurück. Busse fahren die Haltestellen ihres Netzes ab;
## wer weit zu laufen hätte, steigt ein (heimat_view.gd).

const P11 := preload("res://scripts/view3d/pack11.gd")
const BK := preload("res://scripts/view3d/bake.gd")
const T := 32.0
const AUTOS := 9                 # so viele fahren höchstens zugleich
const BUSSE := 4
const LANG := {"car": 1.03, "bus": 1.75}          # halbe Länge
const TEMPO := {"car": 3.4, "bus": 2.8}
const HALT := 7.0                # so lange steht ein Bus an der Haltestelle

var view = null
var world = null
var hmv = null
var wagen: Array = []
var _nr := 0
var _warten := {}                # Hof -> Zeit bis zur nächsten Abfahrt
var _sperre := {}                # Kreuzung -> Wagen, der sie gerade befährt
var _rev := -1
var _t := 0.0


func setup(v, w, h) -> void:
	view = v
	world = w
	hmv = h


func leeren() -> void:
	for f in wagen:
		f["root"].queue_free()
	wagen = []
	_warten = {}
	_sperre = {}
	_rev = -1


func update(dt: float, night: float) -> void:
	var h = world.heimat
	var st = h.strassen
	if st.stuecke.is_empty():
		if not wagen.is_empty():
			leeren()
		_summen(0.0)
		return
	if _rev != st.rev:
		# Straßen umgebaut: wer nicht mehr weiterkommt, verschwindet in den Hof
		_rev = st.rev
		_sperre = {}
		for f in wagen.duplicate():
			if f["stuecke"].any(func(p): return not st.stuecke.has(p)):
				_weg(f)
	_t -= dt
	if _t <= 0.0:
		_t = 0.5
		_abfahrten(h, st, night)
	var laut := 0.0
	for f in wagen.duplicate():
		_fahren(h, st, f, dt, night)
		if f["v"] > 0.2:
			laut = maxf(laut, clampf(1.0 - f["pos"].distance_to(hmv.main.player_vis() / T) / 16.0, 0.0, 1.0) * clampf(f["v"] / 2.0, 0.3, 1.0))
	_summen(laut)


# ---------------------------------------------------------------- Losfahren
func _abfahrten(h, st, night: float) -> void:
	var autos := 0
	var busse := 0
	var weg := {}
	for f in wagen:
		autos += int(f["art"] == "car")
		busse += int(f["art"] == "bus")
		weg[f["hof"]] = weg.get(f["hof"], 0) + 1
	for b in world.buildings:
		if not b.type in ["car_park", "bus_depot"]:
			continue
		var id: int = b.get_instance_id()
		var n: int = weg.get(b, 0)
		if view.bnodes.has(id):
			view.bnodes[id]["weg"] = n
		if b.n <= n or b.power_sat <= 0.3:
			continue
		var a = st.anschluss(b)
		if a == null or st.maske(a) == 0:
			continue
		_warten[b] = float(_warten.get(b, randf_range(1.0, 5.0))) - 0.5
		if _warten[b] > 0.0:
			continue
		if b.type == "car_park":
			_warten[b] = randf_range(5.0, 18.0) * (1.0 + 5.0 * night)
			if autos < AUTOS and not h.siedler.is_empty() and not wagen.any(func(q): return q["pos"].distance_to(st.mitte(a)) < 3.6):
				autos += 1
				_los(b, "car", a, st)
		elif busse < BUSSE:
			_warten[b] = 14.0
			if h.halte().filter(func(x): return st.netz_von(x) == st.netz.get(a)).size() >= 2:
				busse += 1
				_los(b, "bus", a, st)


func _los(hof, art: String, a: Vector2i, st) -> void:
	if not BK.has("fz_" + art):
		var neu := {"root": Node3D.new()}
		if art == "car":
			P11.auto(neu["root"], neu)
		else:
			P11.bus(neu["root"], neu)
		BK.store("fz_" + art, neu)
	var p := BK.instance("fz_" + art)
	add_child(p["root"])
	_nr += 1
	if art == "car":
		p["lack"].albedo_color = P11.LACK[(_nr * 5 + hash(hof.pos)) % P11.LACK.size()]
	var f := {"id": _nr, "art": art, "p": p, "root": p["root"], "hof": hof, "s": 0.0, "v": 0.0, "z": "faehrt", "t": 0.0, "stuecke": [a], "ri": -1, "pos": Vector2.ZERO, "dir": Vector2.RIGHT,
		"halte": randi_range(1, 3) if art == "car" else 0, "punkte": PackedVector2Array(), "cum": PackedFloat32Array(), "tuer": 0.0, "stop": null, "naechste": -1, "wart": 0.0, "ende": "", "y": INF, "nick": 0.0}
	if not _weiter(f, st, true):
		p["root"].queue_free()
		return
	wagen.append(f)


func _weg(f: Dictionary) -> void:
	for k in _sperre.keys():
		if _sperre[k] == f["id"]:
			_sperre.erase(k)
	f["root"].queue_free()
	wagen.erase(f)


## Nächster Abschnitt: ein Ziel aussuchen und die Spur dorthin berechnen
func _weiter(f: Dictionary, st, vom_hof := false) -> bool:
	var a: Vector2i = f["stuecke"][-1]
	var hof_a = st.anschluss(f["hof"]) if is_instance_valid(f["hof"]) else null
	var w := []
	f["ende"] = ""
	f["stop"] = null
	if f["art"] == "bus":
		var l := _linie(st, st.netz.get(a, 0), a)
		if l.size() < 2:
			f["ende"] = "hof"
		else:
			f["naechste"] = (int(f["naechste"]) + 1) % l.size()
			var hs = l[f["naechste"]]
			f["stop"] = hs
			var z: Vector2i = st.anschluss(hs)
			w = st.fahrweg(a, f["ri"], z, _seite(st, hs, z))
			if z == a and w.size() < 2:
				w = []
	elif int(f["halte"]) > 0:
		f["halte"] -= 1
		var ziele := []
		for b in world.buildings:
			if b.type in ["habitat", "house", "supply_depot", "cafe", "market", "park", "lab", "greenhouse", "landing_site", "field", "chest", "assembler", "assembler_2"] and st.netz_von(b) == st.netz.get(a, -1):
				var z = st.anschluss(b)
				if z != a:
					ziele.append(z)
		if ziele.is_empty():
			ziele = st.stuecke.keys().filter(func(q): return q != a and st.netz.get(q) == st.netz.get(a))
		if not ziele.is_empty():
			w = st.fahrweg(a, f["ri"], ziele[randi() % ziele.size()])
	else:
		f["ende"] = "hof"
	if f["ende"] == "hof":
		if hof_a == null:
			return false
		w = st.fahrweg(a, f["ri"], hof_a)
	if w.size() < 2:
		return false
	var pts: PackedVector2Array = st.spur(w, f["ri"])
	if vom_hof:
		pts = _einfahrt(f["hof"], st, w[0], pts, false)
	elif f["ende"] == "hof":
		pts = _einfahrt(f["hof"], st, w[-1], pts, true)
	f["stuecke"] = w
	f["ri"] = st._richtung(w[-2], w[-1])
	f["punkte"] = pts
	f["s"] = 0.0
	var c := PackedFloat32Array([0.0])
	for i in range(1, pts.size()):
		c.append(c[i - 1] + pts[i].distance_to(pts[i - 1]))
	f["cum"] = c
	f["z"] = "faehrt"
	return true


## Verbindung zwischen Hof und Fahrbahn, mit abgerundeten Ecken
func _einfahrt(hof, _st, _stueck: Vector2i, pts: PackedVector2Array, hinein: bool) -> PackedVector2Array:
	var m: Vector2 = hof.center_px() / T
	var tor: Vector2 = m + Vector2(Data.DIRS[hof.dir]) * (Vector2(hof.size).dot(Vector2(Data.DIRS[hof.dir]).abs()) * 0.5 + 0.35)
	var roh := PackedVector2Array([m, tor])
	if hinein:
		roh = PackedVector2Array([pts[-1], tor, m])
	else:
		roh.append(pts[0])
	for k in 3:
		var neu := PackedVector2Array([roh[0]])
		for i in roh.size() - 1:
			neu.append(roh[i].lerp(roh[i + 1], 0.25))
			neu.append(roh[i].lerp(roh[i + 1], 0.75))
		neu.append(roh[-1])
		roh = neu
	if hinein:
		return pts + roh.slice(1)
	return roh + pts.slice(1)


## Reihenfolge der Haltestellen eines Netzes: immer zur nächsten, die noch fehlt
var _linien := {}

func _linie(st, netz: int, ab: Vector2i) -> Array:
	var alle: Array = world.heimat.halte().filter(func(x): return st.netz_von(x) == netz)
	var kenn := hash([st.rev, alle.map(func(x): return x.pos)])
	if _linien.has(netz) and _linien[netz][0] == kenn:
		return _linien[netz][1]
	var out := []
	var p := ab
	alle.sort_custom(func(x, y): return x.pos < y.pos)
	while not alle.is_empty():
		var best = null
		var bd := 1 << 30
		for x in alle:
			var n: int = st.weg(p, st.anschluss(x)).size()
			if n > 0 and n < bd:
				bd = n
				best = x
		if best == null:
			break
		out.append(best)
		alle.erase(best)
		p = st.anschluss(best)
	_linien[netz] = [kenn, out]
	return out


## Fahrtrichtung, bei der die Haltestelle rechts liegt (-1 = egal)
func _seite(st, hs, z: Vector2i) -> int:
	var v: Vector2 = hs.center_px() / T - st.mitte(z)
	for d in 4:
		if (st.maske(z) >> d) & 1 or (st.maske(z) >> ((d + 2) % 4)) & 1:
			if v.dot(st._rechts(d)) > 1.2:
				return d
	return -1


# ---------------------------------------------------------------- Fahren
func _an(f: Dictionary, s: float) -> Vector2:
	var c: PackedFloat32Array = f["cum"]
	var p: PackedVector2Array = f["punkte"]
	if s <= 0.0:
		return p[0] + (p[0] - p[1]).normalized() * -s
	if s >= c[-1]:
		return p[-1] + (p[-1] - p[-2]).normalized() * (s - c[-1])
	var i := c.bsearch(s)
	i = clampi(i, 1, c.size() - 1)
	return p[i - 1].lerp(p[i], (s - c[i - 1]) / maxf(0.0001, c[i] - c[i - 1]))


func _fahren(h, st, f: Dictionary, dt: float, night: float) -> void:
	var lang: float = LANG[f["art"]]
	var rest: float = f["cum"][-1] - float(f["s"])
	var soll := 0.0
	match f["z"]:
		"faehrt":
			soll = TEMPO[f["art"]]
			# Kurven und Kreuzungen langsamer
			var d0: Vector2 = _an(f, f["s"] + 0.3) - _an(f, f["s"])
			var d1: Vector2 = _an(f, f["s"] + 1.5) - _an(f, f["s"] + 1.2)
			soll *= lerpf(1.0, 0.42, clampf(absf(d0.angle_to(d1)) / 1.2, 0.0, 1.0))
			# rechtzeitig vor dem Ziel abbremsen
			soll = minf(soll, sqrt(2.0 * 1.6 * maxf(0.0, rest)) + 0.12)
			soll = minf(soll, _frei(st, f, lang))
			if rest < 0.06:
				if f["ende"] == "hof":
					_weg(f)
					return
				f["z"] = "haelt"
				f["t"] = HALT if f["art"] == "bus" else randf_range(3.0, 7.0)
		"haelt":
			f["t"] = float(f["t"]) - dt
			if f["t"] <= 0.0 and float(f["tuer"]) <= 0.01:
				if not _weiter(f, st):
					if f["ende"] == "hof":
						_weg(f)
						return
					f["halte"] = 0
					f["t"] = 2.0
	var alt: float = f["v"]
	f["v"] = move_toward(alt, soll, dt * (1.5 if soll > alt else 4.0))
	f["s"] = minf(float(f["s"]) + f["v"] * dt, f["cum"][-1])
	# Lage aus Vorder- und Hinterachse
	var achse := lang * 0.6
	var a := _an(f, float(f["s"]) + achse)
	var b := _an(f, float(f["s"]) - achse)
	var m := (a + b) * 0.5
	if a.distance_to(b) > 0.05:
		f["dir"] = (a - b).normalized()
	f["pos"] = m
	var root: Node3D = f["root"]
	var nah: bool = Vector2(view.target.x, view.target.z).distance_to(m) < 120.0
	root.visible = nah
	if not nah:
		return
	var sv = hmv.strv
	var ya: float = sv.hoehe(a) + 0.045
	var yb: float = sv.hoehe(b) + 0.045
	var y := (ya + yb) * 0.5
	f["y"] = y if f["y"] == INF else lerpf(f["y"], y, minf(1.0, dt * 14.0))
	f["nick"] = lerpf(f["nick"], atan2(ya - yb, achse * 2.0) - (float(f["v"]) - alt) / maxf(dt, 0.001) * 0.006, minf(1.0, dt * 9.0))
	root.transform = Transform3D(Basis(Vector3.UP, -(f["dir"] as Vector2).angle()) * Basis(Vector3(0, 0, 1), f["nick"]), Vector3(m.x, f["y"], m.y))
	P11.fahren(f["p"], f["v"], dt, night, f["v"] < alt - 0.0005 or f["z"] == "haelt", 0.165 if f["art"] == "car" else 0.195)
	if f["art"] == "bus":
		var auf := 1.0 if f["z"] == "haelt" and f["stop"] != null and float(f["t"]) > 0.9 else 0.0
		if auf != f["tuer"]:
			f["tuer"] = move_toward(f["tuer"], auf, dt * 1.6)
			for t: Node3D in f["p"]["tueren"]:
				t.position.x = float(t.get_meta("x")) + int(t.get_meta("q")) * 0.235 * smoothstep(0.0, 1.0, f["tuer"])
				t.position.z = 0.514 + 0.030 * smoothstep(0.0, 0.25, f["tuer"])


## Wie schnell darf er höchstens? Bremst für Wagen, Leute und belegte Kreuzungen
func _frei(st, f: Dictionary, lang: float) -> float:
	var best := 99.0
	var folgt := 99.0                # Abstand zum Vordermann, gilt immer
	var p: Vector2 = f["pos"]
	var d: Vector2 = f["dir"]
	if p == Vector2.ZERO:
		return best
	var vor := _an(f, float(f["s"]) + lang + 0.9)
	for o in wagen:
		if o["id"] == f["id"]:
			continue
		var v: Vector2 = o["pos"] - p
		var weit: float = lang + float(LANG[o["art"]])
		var l := v.dot(d)
		if l > 0.0 and l < weit + 2.6 and absf(v.cross(d)) < 0.62 and d.dot(o["dir"]) > 0.2:
			folgt = minf(folgt, maxf(0.0, (l - weit - 0.45) * 1.5))
		elif o["pos"].distance_to(vor) < 0.75 and d.dot(o["dir"]) > -0.7 and (o["id"] < f["id"] or o["z"] == "haelt"):
			best = 0.0
	# Spielfigur und Bewohner auf der Fahrbahn
	var leute := [hmv.main.player_vis() / T] if not hmv.main.riding else []
	for q in hmv.leute.values():
		if not q["drin"] and q["root"].visible:
			leute.append(q["pos"])
	for q: Vector2 in leute:
		var v := q - p
		var l := v.dot(d)
		if l > 0.0 and l < lang + 1.5 and absf(v.cross(d)) < 0.55:
			best = minf(best, maxf(0.0, (l - lang - 0.35) * 1.4))
	if best <= 0.05:
		f["wart"] = float(f["wart"]) + 0.016
		if f["wart"] > 7.0:            # nichts blockiert ewig
			best = 0.5
			if f["wart"] > 8.5:
				f["wart"] = 0.0
	else:
		f["wart"] = maxf(0.0, float(f["wart"]) - 0.03)
	# Kreuzungen: immer nur einer
	for k in _sperre.keys():
		if _sperre[k] == f["id"] and st.mitte(k).distance_to(p) > 1.7 + lang:
			_sperre.erase(k)
	var kr = st.bei(vor)
	if kr != null and st.maske(kr) in [7, 11, 13, 14, 15]:
		if not _sperre.has(kr) or not wagen.any(func(o): return o["id"] == _sperre[kr]):
			_sperre[kr] = f["id"]
		elif _sperre[kr] != f["id"] and st.mitte(kr).distance_to(p) > 1.5:
			return 0.0
	return minf(best, folgt)


# ---------------------------------------------------------------- Mitfahren
## Haltestelle in Laufweite (Kacheln) oder null
func halt_bei(p: Vector2, weit := 14.0):
	var best = null
	for b in world.heimat.halte():
		var e: float = (b.center_px() / T).distance_to(p)
		if e < weit:
			weit = e
			best = b
	return best


## Bus, der gerade mit offenen Türen an dieser Haltestelle steht, oder null
func bus_an(hs):
	for f in wagen:
		if f["art"] == "bus" and f["z"] == "haelt" and f["stop"] == hs and float(f["tuer"]) > 0.7:
			return f
	return null


func bus_nr(id: int):
	for f in wagen:
		if f["id"] == id:
			return f
	return null


## Elektromotor: der lauteste Wagen in der Nähe oder das eigene Auto
func _summen(laut: float) -> void:
	var m = hmv.main
	if m.fahr_art() == 2:
		laut = maxf(laut, 0.75 if m.moving else 0.2)
	Sfx.set_loop("loop_auto", 0.0 if m.paused else laut)

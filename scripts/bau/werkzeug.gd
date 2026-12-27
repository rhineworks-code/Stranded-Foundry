extends RefCounted
## Bauwerkzeug für Hallenteile: Einrasten, Vorschau, Aufziehen mit gedrückter Maustaste, Abreißen, Umfärben.
## Wird von main.gd mit Eingaben gefüttert; gebaut wird über Net.request("bau", ...).

const Teile := preload("res://scripts/bau/teile.gd")
const Bauwerk := preload("res://scripts/bau/bauwerk.gd")
const Halle := preload("res://scripts/bau/halle.gd")
const T := 32.0
const WEIT := 34.0                 # Baureichweite in Kacheln
const MAX := 320                   # Teile je Zug

var main = null
var k := ""                        # gewähltes Teil, "abriss", "farbe" oder "" (aus)
var werk := {"boden": "beton", "wand": "paneel", "dach": "blech", "rahmen": "stahl", "glas": "stahl", "": ""}
var c := 0
var r := 0
var r_fest := false                # mit [R] selbst gedreht: nicht mehr von allein ausrichten
var lift := 0                      # Stockwerke über bzw. unter der selbst gefundenen Höhe
var text := ""
var plan: Array = []
var fehler: Array = []             # je Teil "" oder Grund
var ziel_teil := {}                # Teil unter der Maus
var hinweis := ""
var _start := {}                   # erstes Teil beim Aufziehen
var _zieht := false
var _klick := false                # Fertighalle: erste Ecke angeklickt, der zweite Klick baut
var _weg := false                  # rechte Taste: Teile abreißen, solange sie gedrückt ist
var _weg_t := 0.0
var _bezahlbar := 0
var _sig := []
var _alt := []
var _inv_t := 0.0
var _inv_h := 0


func an() -> bool:
	return k != ""


func waehlen(id: String) -> void:
	main.planer.aus()
	k = id
	lift = 0
	r_fest = false
	_start = {}
	_zieht = false
	_klick = false
	_weg = false
	main.selected = ""
	main.weapon = ""
	main.link_from = null
	main.kabel.aus()


func aus() -> void:
	k = ""
	plan = []
	fehler = []
	_sig = []
	ziel_teil = {}
	hinweis = ""
	_zieht = false
	_klick = false
	_weg = false
	_start = {}
	if main.view != null:
		main.view.bv.geist_anfang()
		main.view.bv.geist_ende()
		main.view.bv.nur_zu = false
		main.view.bv.maus_zu = false


func werk_von(id: String) -> String:
	return werk.get(Teile.get_teil(id).get("werk", ""), "")


# ---------------------------------------------------------------- Eingaben
func maus(knopf: int, runter: bool, ueber_ui := false) -> bool:
	if not an():
		return false
	match knopf:
		MOUSE_BUTTON_LEFT:
			if runter:
				if ueber_ui:
					return false
				if k == "abriss":
					_weg = true
					_weg_t = 0.0
				elif k == "farbe":
					_faerben()
				elif _zieht and _klick:
					_klick = false                 # zweiter Klick: Halle bauen
					_zieht = false
					_setzen()
				elif not plan.is_empty():
					_zieht = true
					_klick = false
					_start = plan[0]
					_zug = {}
					if not _ziel.is_empty():
						var blick := strahl()
						var t: Dictionary = _ziel.get("teil", {})
						_zug = {"fest": _ziel.get("fest", false), "yr": _ziel["yr"], "ab": _ziel["p"] - _ziel["roh"], "p": _ziel["p"], "roh": _ziel["roh"], "ro": blick[0], "rd": blick[1],
							"wand": not t.is_empty() and _ist_wand(Teile.get_teil(t["k"])), "los": false}
					_sig = []
			else:
				if _zieht and not _klick and Teile.get_teil(k)["art"] == "halle" and not _bewegt():
					_klick = true                  # nur geklickt statt gezogen: Größe mit der Maus, zweiter Klick baut
					_sig = []
					return true
				if _zieht and not _klick:
					_zieht = false
					_setzen()
				elif _klick:
					return true
				if k == "abriss":
					_weg = false
				_start = {}
			return true
		MOUSE_BUTTON_RIGHT:
			if runter and _zieht:
				_zieht = false             # Aufziehen abbrechen
				_klick = false
				_start = {}
				return true
			_weg = runter
			_weg_t = 0.0
			return true
	return false


## Hat sich die Maus seit dem Drücken um mindestens ein Raster bewegt?
func _bewegt() -> bool:
	if _start.is_empty() or plan.is_empty():
		return false
	return plan[0].get("zug", false)


func taste(code: int, ev: InputEventKey) -> bool:
	if not an():
		return false
	match code:
		KEY_R:
			r = (r + (3 if ev.shift_pressed else 1)) % 4
			r_fest = true
			Sfx.play("rotate", 0.7)
			return true
		KEY_PAGEUP:
			lift += 1
			Sfx.play("ui_click", 0.6)
			return true
		KEY_PAGEDOWN:
			lift -= 1
			Sfx.play("ui_click", 0.6)
			return true
		KEY_P:
			pipette()
			return true
	return false


## Teil unter der Maus samt Werkstoff und Farbe übernehmen
func pipette() -> void:
	var p := ziel_teil if not ziel_teil.is_empty() else zeigen().get("p", {}) as Dictionary
	if p.is_empty():
		return
	var d := Teile.get_teil(p["k"])
	k = p["k"]
	c = int(p.get("c", 0))
	r = int(p["r"])
	werk[d["werk"]] = p.get("m", "")
	lift = 0
	Sfx.play("ui_click")


func _faerben() -> void:
	if ziel_teil.is_empty():
		return
	var d := Teile.get_teil(ziel_teil["k"])
	Net.request("bau_stil", [int(ziel_teil["u"]), str(werk.get(d["werk"], "")), c, null])
	Sfx.play("place", 0.6, 0.1)


# ---------------------------------------------------------------- Zielpunkt
## Strahl der Maus bzw. des Fadenkreuzes (Weltkacheln)
var probe: Array = []              # fester Strahl für die Selbsttests

func strahl() -> Array:
	if not probe.is_empty():
		return probe
	var v = main.view
	var s: Vector2 = v.get_viewport().get_visible_rect().size * 0.5 if v.fp else Eingabe.zeiger_pos(v.get_viewport())
	return [v.cam.project_ray_origin(s) - v.position, v.cam.project_ray_normal(s)]


func zeigen() -> Dictionary:
	var s := strahl()
	return main.view.bv.pick(s[0], s[1], 90.0 if not main.view.fp else WEIT)


## Punkt, auf den gezielt wird: {"p": Vector2, "y": Höhe der Fläche, "roh": Punkt ohne Einrasten, "yr": gezielte Höhe,
## "teil": getroffenes Teil, "at": Treffer, "ebene": gemeinte Höhe für Decken und Dächer, "fest": beim Aufziehen auf der Ebene bleiben}
var _ziel := {}
var _zug := {}                     # beim Aufziehen: Ebene und Versatz vom ersten Klick

func _punkt() -> Dictionary:
	var s := strahl()
	var ro: Vector3 = s[0]
	var rd: Vector3 = s[1]
	var d := Teile.get_teil(k)
	if _zieht:
		# auf der angeklickten Ebene bleiben: das Aufgezogene folgt genau der Maus
		ziel_teil = {}
		if not _losgezogen(ro, rd):
			return {"p": _zug["p"], "roh": _zug["roh"], "y": _zug["yr"], "yr": _zug["yr"], "fest": _zug["fest"], "steht": true}
		if _zug.get("fest", false):
			var q := _zugpunkt(ro, rd, d)
			# wurde das erste Teil neben den angeklickten Punkt gesetzt, zählt der Versatz nur, bis die Maus dort ist
			var p := q
			var ab: Vector2 = _zug["ab"]
			for i in 2:
				if absf(ab[i]) > 0.01 and (q[i] - _zug["p"][i]) * signf(ab[i]) < 0.0:
					p[i] = _zug["p"][i] if absf(q[i] - _zug["p"][i]) <= absf(ab[i]) + 0.3 else q[i] + ab[i]
			return {"p": p, "roh": q, "y": _zug["yr"], "yr": _zug["yr"], "fest": true}
		return _grund(ro, rd)
	var h := zeigen()
	ziel_teil = h.get("p", {})
	var g := _grund(ro, rd)
	var weit: float = minf(float(h.get("d", INF)), float(g["d"]))
	if _deckt(d) and (d.get("dach", false) or (rd.y > 0.03 and h.is_empty())):
		var e := _luecke(ro, rd, weit, d.get("dach", false))
		if not e.is_empty():
			ziel_teil = {}
			return e
	if h.is_empty() or float(h["d"]) > float(g["d"]) + 0.4 or (d["art"] == "halle" and not main.view.fp):
		return g
	return _treffer(h, rd)


## Decke oder Dach (kein Aufsatz, keine Rampe)?
static func _deckt(d: Dictionary) -> bool:
	return not d.get("aufsatz", false) and (d["art"] == "platte" or (d["art"] == "schraeg" and d.get("dach", false)))


static func _ist_wand(d: Dictionary) -> bool:
	return d.get("art", "") == "kante" and not d.get("duenn", false)


## Boden unter dem Strahl; von oben auch die Ebene, auf der die Figur steht
func _grund(ro: Vector3, rd: Vector3) -> Dictionary:
	var w = main.world
	var p: Vector2 = main.view.fp_hit(probe) if main.view.fp else main.view.ground_ray(ro, rd)
	var y: float = w.height_at(p)
	var fy: float = main.foot_y
	if not main.view.fp and fy > w.height_at(main.player_pos / T) + 0.8 and rd.y < -0.01:
		var q := ro + rd * ((fy - ro.y) / rd.y)
		if w.bau.surf(q.x, q.z, fy) > fy - 0.8:
			p = Vector2(q.x, q.z)
			y = fy
	return {"p": p, "roh": p, "y": y, "yr": y, "d": ro.distance_to(Vector3(p.x, y, p.y))}


## Ein Klick ist noch kein Ziehen: erst wenn sich Maus oder Blick deutlich bewegt haben, wird aus dem Teil eine Fläche
func _losgezogen(ro: Vector3, rd: Vector3) -> bool:
	if not _zug.has("rd"):
		return true
	if not _zug["los"]:
		var weg: Vector3 = ro - _zug["ro"]
		_zug["los"] = rd.angle_to(_zug["rd"]) > (0.035 if main.view.fp else 0.012) or Vector2(weg.x, weg.z).length() > 1.5
	return _zug["los"]


## Wohin wird gezogen? Von oben und beim Blick auf den Boden genau dorthin, wohin gezeigt wird. In der Ego-Ansicht liegt
## die angeklickte Höhe oft fast auf Augenhöhe; da würde ein winziger Schwenk die Fläche bis zum Horizont aufspannen.
## Deshalb zählt dort: zur Seite schauen geht zur Seite, die Tiefe wächst höchstens langsam mit dem Heben des Blicks.
func _zugpunkt(ro: Vector3, rd: Vector3, d: Dictionary) -> Vector2:
	var y := float(_zug["yr"])
	var e := _auf_ebene(ro, rd, y)
	if not main.view.fp or d["art"] == "halle":
		return e
	var h := y - ro.y
	var an_wand: bool = d["art"] == "kante" and _zug["wand"]
	var dachschraege: bool = d["art"] == "schraeg" and d.get("dach", false)
	# bei steilem Blick auf die Ebene ist der Schnittpunkt genau: ein Grad mehr oder weniger macht unter einer Kachel aus
	var steil: bool = h * rd.y > 0.0 and absf(h) / (rd.y * rd.y) < 50.0
	if not an_wand and ((h < -0.6 and not dachschraege) or (absf(h) >= 0.6 and steil)):
		return e
	var auge := Vector2(ro.x, ro.z)
	var ro0: Vector3 = _zug["ro"]
	var rd0: Vector3 = _zug["rd"]
	var hin: Vector2 = _zug["roh"] - Vector2(ro0.x, ro0.z)
	var n := Vector2(signf(hin.x), 0.0) if absf(hin.x) > absf(hin.y) else Vector2(0.0, signf(hin.y))
	if d["art"] == "kante" and not _start.is_empty():
		n = Vector2(0.0, signf(hin.y)) if int(_start["r"]) % 2 == 0 else Vector2(signf(hin.x), 0.0)
	if n == Vector2.ZERO:
		return e
	var flach := Vector2(rd.x, rd.z).normalized()
	if not an_wand and absf(h) >= 0.6 and (flach.dot(n) < 0.35 or flach.dot(hin.normalized()) < 0.3):
		# in eine ganz andere Richtung gezogen: vom letzten genauen Winkel aus gleichmäßig weiter
		var g := asin(sqrt(minf(absf(h) / 50.0, 0.9)))
		return auge + flach * minf(absf(h) / tan(g) + 50.0 * (g - asin(clampf(rd.y * signf(h), -1.0, 1.0))), WEIT)
	var tief := hin.dot(n)
	var heb := asin(clampf(rd.y, -1.0, 1.0)) - asin(clampf(rd0.y, -1.0, 1.0))
	if an_wand:
		tief -= (auge - Vector2(ro0.x, ro0.z)).dot(n)          # die Reihe bleibt in der Flucht der angeklickten Wand
	elif absf(h) < 0.6:
		tief += heb * 20.0
	else:
		tief = clampf((e - auge).dot(n), tief - absf(heb) * 50.0, tief + absf(heb) * 50.0)
	var weg := flach * (maxf(tief, 0.2) / maxf(flach.dot(n), 0.12))
	return auge + weg.limit_length(WEIT)


func _auf_ebene(ro: Vector3, rd: Vector3, y: float) -> Vector2:
	var t := (y - ro.y) / rd.y if absf(rd.y) > 0.001 else INF
	var flach := Vector2(rd.x, rd.z)
	var grenze := WEIT / maxf(flach.length(), 0.02) if main.view.fp else 400.0
	if t < 0.0 or t > grenze:
		t = grenze                      # am Horizont vorbei: so weit wie die Baureichweite
	return Vector2(ro.x, ro.z) + flach * t


func _treffer(h: Dictionary, rd: Vector3) -> Dictionary:
	var t: Dictionary = h["p"]
	var dt := Teile.get_teil(t["k"])
	var at: Vector3 = h["at"]
	var y := at.y
	if dt["art"] == "schraeg":
		# getroffen ist der Kasten: bis zur schrägen Fläche weitergehen
		for i in 40:
			var q := at + rd * (i * 0.2)
			if q.y <= Bauwerk.top_at(t, q.x, q.z):
				if Rect2(Bauwerk.rect_of(t)).grow(0.05).has_point(Vector2(q.x, q.z)):
					at = q
				break
	at -= rd * 0.05
	y = at.y
	if dt["art"] in ["platte", "schraeg"] and not dt.get("aufsatz", false):
		var oben := Bauwerk.top_at(t, at.x, at.z)
		# von unten gegen eine Decke gezielt: gemeint ist der Raum darunter
		y = _ebene(Vector2(at.x, at.z), at.y - 1.3) if rd.y > 0.0 and at.y < oben - 0.1 else oben
	var p := Vector2(at.x, at.z)
	return {"p": p, "roh": p, "y": y, "yr": at.y, "teil": t, "at": at, "fest": true}


## Für Decken und Dächer: Punkt auf die gemeinte Kachel rücken und die gemeinte Höhe merken
func _zielen(d: Dictionary, z: Dictionary, s: Vector2i, frei: bool) -> void:
	var t: Dictionary = z.get("teil", {})
	if t.is_empty() or not _deckt(d):
		return
	var dt := Teile.get_teil(t["k"])
	if _ist_wand(dt):
		_ziel_wand(d, z, t)
	elif dt.get("bau", "") == "saeule":
		z["p"] = Bauwerk.center_of(t)
		var f: Array = []
		for q in main.world.bau.tiles.get(Vector2i(t["x"], t["y"]), []):
			if Teile.get_teil(q["k"]).get("bau", "") == "saeule":
				f.append(float(q["z"]) + Bauwerk.height(q))
		z["ebene"] = _fuge(f, float(z["yr"]), d.get("dach", false))
	elif bool(dt.get("dach", false)) == bool(d.get("dach", false)) and (dt["art"] == "platte" or dt.get("dach", false)) and not dt.get("aufsatz", false):
		_ziel_neben(d, z, t, s, frei)


## Auf eine Wand gezielt: Dächer kommen oben auf den Stapel (oder auf die Fuge, auf die man genau zeigt),
## Decken auf die nächste Fuge – immer auf der Innenseite
func _ziel_wand(d: Dictionary, z: Dictionary, t: Dictionary) -> void:
	var ax := int(t["r"]) % 2
	var at: Vector3 = z["at"]
	var von := float(t["x"] if ax == 0 else t["y"])
	var lang := clampf(at.x if ax == 0 else at.z, von + 0.05, von + float(Teile.get_teil(t["k"])["g"].x) - 0.05)
	var linie := float(t["y"] if ax == 0 else t["x"])
	var n := Vector2(0, 1) if ax == 0 else Vector2(1, 0)
	var m := Vector2(lang, linie) if ax == 0 else Vector2(linie, lang)
	var innen: int = _innenseite(m, n, float(t["z"]))[0]
	z["p"] = m + n * innen * 0.5
	z["wand"] = [ax, int(linie), innen, int(von)]
	z["ebene"] = _fuge(_fugen(t, m), at.y, d.get("dach", false))


## Oberkanten aller Wände, die an dieser Stelle lückenlos übereinander stehen
func _fugen(t: Dictionary, m: Vector2) -> Array:
	var ax := int(t["r"]) % 2
	var e := Vector3i(floori(m.x), roundi(m.y), 0) if ax == 0 else Vector3i(roundi(m.x), floori(m.y), 1)
	var ws: Array = main.world.bau.edges.get(e, []).filter(func(q): return _ist_wand(Teile.get_teil(q["k"])))
	var kante := func(q: Dictionary) -> float:
		var dq := Teile.get_teil(q["k"])
		var sx: float = Bauwerk.local(q, m.x, m.y).x + float(dq["g"].x) * 0.5
		return float(q["z"]) + Bauwerk._edge_top(dq, float(dq["g"].x) - sx if q.has("s") else sx)
	var oben: float = kante.call(t)
	var out := [oben]
	for i in 30:
		var weiter := false
		for q in ws:
			if absf(float(q["z"]) - oben) < 0.06 and float(kante.call(q)) > oben + 0.1:
				oben = kante.call(q)
				out.append(oben)
				weiter = true
				break
		if not weiter:
			break
	var unten := float(t["z"])
	for i in 30:
		var weiter := false
		for q in ws:
			if absf(float(kante.call(q)) - unten) < 0.06:
				out.push_front(unten)
				unten = float(q["z"])
				weiter = true
				break
		if not weiter:
			break
	return out


static func _fuge(f: Array, y: float, dach: bool) -> float:
	var oben: float = f.max()
	var best := oben
	for h: float in f:
		if absf(h - y) < (0.6 if dach else absf(best - y)):
			best = h
	return best


## Auf welcher Seite einer Wand ist innen? [1 oder -1, eindeutig]
func _innenseite(m: Vector2, n: Vector2, y: float) -> Array:
	var bau = main.world.bau
	var wert := [0, 0]
	for i in 2:
		var p := m + n * (0.5 if i == 0 else -0.5)
		if bau.pad.has(Vector2i(p.floor())) or bau.surf(p.x, p.y, y + 0.5) > -INF:
			wert[i] += 1
		if _ringsum(p, y + 0.5)[0] >= 3:
			wert[i] += 2
	if wert[0] != wert[1]:
		return [1 if wert[0] > wert[1] else -1, true]
	var ro: Vector3 = strahl()[0]
	return [1 if (Vector2(ro.x, ro.z) - m).dot(n) >= 0.0 else -1, false]


## In wie vielen der vier Richtungen steht auf dieser Höhe eine Wand oder schließt ein Dach an? [Anzahl, Oberkanten genau hier]
var _rings := {}
var _rings_rev := -1

func _ringsum(p: Vector2, y: float) -> Array:
	var bau = main.world.bau
	if _rings_rev != bau.rev:
		_rings_rev = bau.rev
		_rings = {}
	var t := Vector2i(p.floor())
	var key := [t, snappedf(y, 0.05)]
	if _rings.has(key):
		return _rings[key]
	var n := 0
	var genau := 0
	for i in 4:
		var q := t
		for j in 52:
			var e: Vector3i = [Vector3i(q.x, q.y, 0), Vector3i(q.x + 1, q.y, 1), Vector3i(q.x, q.y + 1, 0), Vector3i(q.x, q.y, 1)][i]
			var da := 0
			for w in bau.edges.get(e, []):
				var dw := Teile.get_teil(w["k"])
				if not _ist_wand(dw):
					continue
				var o := float(w["z"]) + float(dw["h"])
				if y > float(w["z"]) - 0.06 and y < o + 0.06:
					da = maxi(da, 2 if absf(o - y) < 0.06 else 1)
			q += [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)][i]
			for w in bau.tiles.get(q, []):
				var dw := Teile.get_teil(w["k"])
				if dw.get("dach", false) and float(w["z"]) < y + 0.06 and float(w["z"]) + float(dw["steig"]) > y - 0.06:
					da = 2
			if da > 0:
				n += 1
				genau += 1 if da == 2 else 0
				break
	_rings[key] = [n, genau]
	return _rings[key]


## Oberkanten der Wandstapel in der Umgebung, aufsteigend
var _lv := []
var _lv_key := []

func _ebenen() -> Array:
	var bau = main.world.bau
	var c := Vector2i((main.player_pos / T / 16.0).floor())
	var key := [bau.rev, c]
	if key == _lv_key:
		return _lv
	_lv_key = key
	var obere := {}
	for y in range(c.y - 3, c.y + 4):
		for x in range(c.x - 3, c.x + 4):
			var ps: Dictionary = bau.by_chunk.get(Vector2i(x, y), {})
			for u in ps:
				var p: Dictionary = ps[u]
				var d := Teile.get_teil(p["k"])
				if not _ist_wand(d) or d["bau"] in ["giebel", "giebel_um", "glasgiebel"]:
					continue
				var h := snappedf(float(p["z"]) + float(d["h"]), 0.01)
				if not obere.has(h) and _frei_oben(Bauwerk.units(p)[0], h):
					obere[h] = true
	_lv = obere.keys()
	_lv.sort()
	return _lv


func _frei_oben(e: Vector3i, h: float) -> bool:
	for q in main.world.bau.edges.get(e, []):
		if _ist_wand(Teile.get_teil(q["k"])) and absf(float(q["z"]) - h) < 0.06:
			return false
	return true


## Liegt über dieser Stelle schon ein Dach (auch ein höher ansteigendes)?
func _ueberdacht(p: Vector2, h: float) -> bool:
	for q in main.world.bau.tiles.get(Vector2i(p.floor()), []):
		if Teile.get_teil(q["k"]).get("dach", false) and float(q["z"]) > h - 0.1 and float(q["z"]) < h + 12.0:
			return true
	return false


## Zeigt der Strahl durch die offene Oberseite eines umbauten Raums? Dann ist diese Lücke gemeint.
func _luecke(ro: Vector3, rd: Vector3, weit: float, dach := false) -> Dictionary:
	if main.world.bau.edges.is_empty() or absf(rd.y) < 0.03:
		return {}
	var hs: Array = _ebenen().duplicate()
	if rd.y < 0.0:
		hs.reverse()
	for h: float in hs:
		var t := (h - ro.y) / rd.y
		if t < 0.3 or t > weit - 0.05 or (main.view.fp and t > WEIT):
			continue
		var q := ro + rd * t
		var p := Vector2(q.x, q.z)
		var um := _ringsum(p, h)
		if um[0] >= 3 and um[1] >= 1 and not (dach and _ueberdacht(p, h)):
			return {"p": p, "roh": p, "y": h, "yr": h, "ebene": h, "luecke": true, "fest": true}
	return {}


## Auf eine Decke oder ein Dach gezielt: das neue Teil kommt daneben, an die nächste freie Seite.
## Stehen darauf schon Wände oder Säulen, ist die nächste Ebene darüber gemeint.
func _ziel_neben(d: Dictionary, z: Dictionary, t: Dictionary, s: Vector2i, frei: bool) -> void:
	var dach: bool = d.get("dach", false)
	var hoch := 0.0 if t.get("b", false) else 1.0
	if hoch == 0.0 and d.get("bau", "boden") != "boden":
		return                                   # Stege und Gitter gehören über den Boden
	var p: Vector2 = z["p"]
	if frei:
		if hoch > 0.0:
			z["ebene"] = float(t["z"])
		return
	var von_unten: bool = float(z["y"]) < float(z["yr"]) - 0.5
	if lift > 0 and hoch == 0.0:
		return
	var darueber := false
	if not von_unten:
		var eigen := _teil(_raster(p, s, false))
		var ueber := _lagen(eigen, d, Bauwerk.top_at(t, p.x, p.y) + 0.9, dach)
		for h in ueber:
			darueber = darueber or int(ueber[h][0]) < 3
	var g := Bauwerk.size_of(t["k"], t["r"])
	var e0 := Vector2(t["x"], t["y"])
	var rel := (p - e0).clamp(Vector2(0.02, 0.02), Vector2(g) - Vector2(0.02, 0.02))
	var ab := [rel.y, g.x - rel.x, g.y - rel.y, rel.x]
	var folge := [0, 1, 2, 3]
	folge.sort_custom(func(a, b): return ab[a] < ab[b])
	for j in 4:
		var i: int = folge[j]
		if ab[i] > (1.2 if darueber else maxf(1.3, ab[folge[0]] + 0.3)):
			break
		var n: Vector2 = [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)][i]
		var rand: Vector2 = e0 + rel + n * float(ab[i])
		if darueber and _wand_an(rand, i % 2, Bauwerk.top_at(t, p.x, p.y)):
			continue
		var z2 := z.duplicate()
		z2["p"] = rand + n * 0.5
		z2["wand"] = [i % 2, roundi(rand.y if i % 2 == 0 else rand.x), int(n.x + n.y), int(e0.x if i % 2 == 0 else e0.y)]
		if hoch > 0.0:
			z2["ebene"] = Bauwerk.top_at(t, rand.x - n.x * 0.01, rand.y - n.y * 0.01) - (Teile.DACH if dach else 0.0)
		var q := _teil(_buendig(_raster(z2["p"], s, false), s, z2))
		_hoehe(q, d, z2)
		if main.world.bau.check(q).begins_with("Hier liegt schon") or (hoch == 0.0 and not q.get("b", false)):
			continue
		for f in z2:
			z[f] = z2[f]
		return
	if not darueber:
		z["ebene"] = float(t["z"])


## Steht an diesem Plattenrand eine Wand auf (oder neben) der Fläche?
func _wand_an(p: Vector2, ax: int, y: float) -> bool:
	var e := Vector3i(floori(p.x), roundi(p.y), 0) if ax == 0 else Vector3i(roundi(p.x), floori(p.y), 1)
	for q in main.world.bau.edges.get(e, []):
		if _ist_wand(Teile.get_teil(q["k"])) and float(q["z"]) < y + 0.5 and float(q["z"]) + float(Teile.get_teil(q["k"])["h"]) > y + 0.3:
			return true
	return false


## Kachel genau an die Wand (oder Plattenkante) rücken, auf die gezielt wird
func _buendig(o: Vector2i, s: Vector2i, z: Dictionary) -> Vector2i:
	if not z.has("wand"):
		return o
	var w: Array = z["wand"]
	var p: Vector2 = z["p"]
	if w[0] == 0:
		o.y = w[1] if w[2] > 0 else w[1] - s.y
		if p.x < o.x or p.x > o.x + s.x or _anker(p, 9) == null:
			o.x = w[3] + floori((p.x - w[3]) / s.x) * s.x
	else:
		o.x = w[1] if w[2] > 0 else w[1] - s.x
		if p.y < o.y or p.y > o.y + s.y or _anker(p, 9) == null:
			o.y = w[3] + floori((p.y - w[3]) / s.y) * s.y
	return o


## begehbare Fläche an einer Stelle, von der Höhe y aus gesehen
func _ebene(p: Vector2, y: float) -> float:
	return maxf(main.world.height_at(p), main.world.bau.surf(p.x, p.y, y))


# ---------------------------------------------------------------- Vorschau berechnen
func update(dt: float) -> void:
	var v = main.view
	if not an():
		return
	var bau = main.world.bau
	v.bv.geist_anfang()
	hinweis = ""
	plan = []
	fehler = []
	var ueber: bool = Eingabe.ueber_ui(v.get_viewport()) and not v.fp
	if k == "abriss" or k == "farbe" or _weg:
		var h := zeigen() if not ueber else {}
		ziel_teil = h.get("p", {})
		_sig = []
		if not ziel_teil.is_empty():
			var rot := k == "abriss" or _weg
			v.bv.geist([ziel_teil], Color(1.0, 0.16, 0.10, 0.62) if rot else Color(Teile.FARBEN[c][1], 0.55), 1.012)
			hinweis = Teile.get_teil(ziel_teil["k"])["name"]
			if rot:
				hinweis += "  ·  " + ("Klick reißt ab (gedrückt halten für mehrere)" if k == "abriss" else "abreißen")
			else:
				hinweis += "  ·  Klick färbt um"
			if _weg:
				_weg_t -= dt
				if _weg_t <= 0.0:
					_weg_t = 0.11
					_abreissen(ziel_teil)
		v.bv.nur_zu = false
		v.bv.maus_zu = false
		v.bv.geist_ende()
		return
	if ueber and not _zieht:
		_sig = []
		v.bv.geist_ende()
		return
	var d := Teile.get_teil(k)
	v.bv.nur_zu = (d.get("dach", false) or d.get("aufsatz", false) or d["art"] == "halle") and not v.fp
	v.bv.maus_zu = _deckt(d)
	var z := _punkt()
	var frei: bool = Eingabe.aktiv("frei")
	# nur neu rechnen, wenn sich etwas geändert hat
	_inv_t -= dt
	if _inv_t <= 0.0:
		_inv_t = 0.4
		_inv_h = main.world.inventory.hash()
	var sig := [k, (z["p"] * 5.0).round(), roundf(float(z["y"]) * 5.0), r, lift, c, werk.hash(), text, _zieht, not _start.is_empty(), frei, bau.rev, _inv_h, (main.player_pos / 64.0).round(), Eingabe.aktiv("schleichen"), int(z.get("teil", {}).get("u", 0)), z.has("ebene")]
	if sig == _sig:
		plan = _alt[0]
		fehler = _alt[1]
		hinweis = _alt[2]
		v.bv._g_n = _alt[3]
		v.bv.geist_ende()
		return
	_sig = sig
	_ziel = z
	if z.get("steht", false) and d["art"] != "halle" and not _start.is_empty():
		plan = [_start]                    # nur geklickt: genau das eine Teil
	else:
		match str(d["art"]):
			"halle": plan = _plan_halle(d, z)
			"kante": plan = _plan_kante(d, z, frei)
			_: plan = _plan_flaeche(d, z, frei)
	_pruefen()
	var gut := []
	var schlecht := []
	for i in plan.size():
		(gut if fehler[i] == "" else schlecht).append(plan[i])
	if not gut.is_empty():
		v.bv.geist(gut, Color(0.25, 1.0, 0.45, 0.42))
	if not schlecht.is_empty():
		v.bv.geist(schlecht, Color(1.0, 0.18, 0.12, 0.55))
	_hinweis(gut.size(), schlecht)
	_alt = [plan, fehler, hinweis, v.bv._g_n]
	v.bv.geist_ende()


func _pruefen() -> void:
	var w = main.world
	var inv: Dictionary = w.inventory.duplicate()
	var me: Vector2 = main.player_pos / T
	_bezahlbar = 0
	# große Hallen: es genügt, neben einer Ecke zu stehen
	var weit := WEIT + 4.0 if Teile.get_teil(k)["art"] != "halle" else WEIT + 52.0
	for p in plan:
		var why := ""
		if Bauwerk.center_of(p).distance_to(me) > weit:
			why = "Außer Reichweite – geh näher heran"
		if why == "":
			why = w.bau.check(p)
		if why == "":
			var kost := Bauwerk.cost(p["k"])
			for i in kost:
				if inv.get(i, 0) < int(kost[i]):
					why = "Es fehlt: " + Data.item_name(i)
			if why == "":
				for i in kost:
					inv[i] -= int(kost[i])
				_bezahlbar += 1
		fehler.append(why)


func _hinweis(n: int, schlecht: Array) -> void:
	if plan.is_empty():
		return
	var p: Dictionary = plan[0]
	var h: float = float(p["z"]) - (main.world.terrain_at(Vector2i(Bauwerk.center_of(p).floor())) if p.get("b", false) else main.world.height_at(Bauwerk.center_of(p)))
	var out := ["%d Teile" % plan.size()] if plan.size() > 1 else []
	if plan.size() > 1 and p.get("first", false):
		out[0] += " (Satteldach)"
	out.append("Höhe %s%.1f m" % ["+" if h >= 0.0 else "–", absf(h) * 2.0])
	if _deckt(Teile.get_teil(k)) and not p.get("b", false):
		var m := Bauwerk.center_of(p)
		var stock: float = (float(p["z"]) - main.world.height_at(m)) / Teile.STOCK
		if stock > 0.8 and absf(stock - roundf(stock)) < 0.03:
			out.append("%d. Ebene" % roundi(stock))
	if lift != 0:
		out.append("Bild↑/↓: %+d" % lift)
	if Teile.get_teil(k)["art"] == "halle":
		var g: Vector2i = p.get("n", Vector2i.ONE)
		out.append("%d × %d m" % [g.x * 8, g.y * 8])
		out.append("Größe ziehen, Klick baut, Rechtsklick bricht ab" if _klick else ("loslassen zum Bauen" if _zieht else "Ecke anklicken oder gleich aufziehen"))
	hinweis = "  ·  ".join(out)
	if not schlecht.is_empty():
		for i in fehler.size():
			if fehler[i] != "":
				hinweis += "\n" + ("%d Teile: " % schlecht.size() if n > 0 else "") + fehler[i]
				break


# ---------------------------------------------------------------- Flächen
func _plan_flaeche(d: Dictionary, z: Dictionary, frei: bool) -> Array:
	var s := Bauwerk.size_of(k, r)
	if not _zieht:
		_zielen(d, z, s, frei)
	var o := _buendig(_raster(z["p"], s, frei), s, z)
	var p0: Dictionary
	var dachbahn: bool = d["art"] == "schraeg" and d.get("dach", false) and str(d.get("form", "")) == "" and not frei
	if not _start.is_empty() and _zieht and (_start["k"] == k or _start.get("statt", "") == k):
		p0 = _start
		if p0.has("statt"):
			p0 = _start.duplicate()
			p0["k"] = k
			p0.erase("statt")
	else:
		p0 = _teil(o)
		_hoehe(p0, d, z)
		if d["art"] == "schraeg" and s == Vector2i(4, 4) and not r_fest and not frei and not _zieht:
			p0 = _ausrichten(p0, d, z)
		if dachbahn and not r_fest:
			# hinter der Mitte der Halle geht es wieder abwärts
			var b := _dachbahn(p0, d, 0, false)
			if b.get("n", 0) > 1 and int(b["vor"]) >= int(b["n"]) / 2:
				p0 = _dachstueck(p0, d, b, int(b["vor"]))
	if not _zieht or _start.is_empty():
		return [p0]
	# aufziehen: Rechteck, Säulen in einer Reihe
	var a := Vector2i(p0["x"], p0["y"])
	var dx := int(roundf(float(o.x - a.x) / s.x))
	var dy := int(roundf(float(o.y - a.y) / s.y))
	var step := Vector2i(s.x, s.y)
	if d["art"] == "pfosten":
		step = Vector2i(4, 4) if s == Vector2i.ONE and k != "ks" else s
		dx = int(roundf(float(o.x - a.x) / step.x))
		dy = int(roundf(float(o.y - a.y) / step.y))
	if dachbahn:
		var hin := _hang(int(p0["r"]))
		var b := _dachbahn(p0, d, dx * hin.x + dy * hin.y, true)
		if not b.is_empty():
			return _dachflaeche(p0, d, b, dx * hin.x + dy * hin.y, dx if hin.x == 0 else dy)
	var drin: bool = dachbahn and _ringsum(Bauwerk.center_of(p0), float(p0["z"]))[0] >= 3
	var out := []
	for j in absi(dy) + 1:
		for i in absi(dx) + 1:
			if out.size() >= MAX:
				break
			var q := p0.duplicate()
			q["x"] = a.x + i * step.x * signi(dx)
			q["y"] = a.y + j * step.y * signi(dy)
			if drin and _ringsum(Bauwerk.center_of(q), float(p0["z"]))[0] < 3:
				continue                       # nicht über die Halle hinaus
			if d["art"] == "schraeg" and str(d.get("form", "")) == "":
				# Schrägen setzen sich nach oben fort
				var hang := _hang(int(p0["r"]))
				var stufe := i * signi(dx) * hang.x + j * signi(dy) * hang.y
				q["z"] = float(p0["z"]) + stufe * float(d["steig"])
				if not d.get("dach", false):
					q["b"] = _damm(q, d)
					if stufe < 0 and float(q["z"]) + float(d["steig"]) < main.world.terrain_height(Bauwerk.center_of(q)) + 0.1 and not q["z"] > main.world.height_at(Bauwerk.center_of(q)):
						continue               # die Rampe ist unten angekommen
			elif d["art"] == "pfosten" and not d.get("haengt", false):
				q["z"] = _ebene(Vector2(q["x"], q["y"]) + Vector2(0.5, 0.5), float(p0["z"]) + 0.3)
			elif p0.get("b", false) and main.world.bau.pad.has(Vector2i(q["x"], q["y"])):
				continue                       # schon belegt
			out.append(q)
	return out


## Richtung, in die eine Schräge ansteigt
static func _hang(rr: int) -> Vector2i:
	return [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)][rr % 4]


## Oberkante des Wandstapels, der am unteren Rand der Dachreihe j auf Höhe y steht (sonst -INF).
## Reihe 0 ist die von p, die Reihen zählen den Hang hinauf
func _mauer(p: Dictionary, hin: Vector2i, j: int, y: float) -> float:
	var o := Vector2i(p["x"], p["y"]) + hin * 4 * j
	var best := -INF
	for i in [1, 2]:
		var e: Vector3i
		if hin.x == 0:
			e = Vector3i(o.x + i, o.y + (4 if hin.y < 0 else 0), 0)
		else:
			e = Vector3i(o.x + (4 if hin.x < 0 else 0), o.y + i, 1)
		best = maxf(best, _stapel(e, y))
	return best


## Oberkante des Wandstapels an einer Kachelkante, wenn er die Höhe y erreicht
func _stapel(e: Vector3i, y: float) -> float:
	var ws: Array = main.world.bau.edges.get(e, []).filter(func(q): return _ist_wand(Teile.get_teil(q["k"])) and not Teile.get_teil(q["k"])["bau"] in ["giebel", "giebel_um", "glasgiebel"])
	var oben := -INF
	for q in ws:
		var o := float(q["z"]) + float(Teile.get_teil(q["k"])["h"])
		if float(q["z"]) < y + 0.06 and o > y - 0.06:
			oben = maxf(oben, o)
	for i in 30:
		var o := oben
		for q in ws:
			if absf(float(q["z"]) - oben) < 0.06:
				o = maxf(o, float(q["z"]) + float(Teile.get_teil(q["k"])["h"]))
		if o <= oben + 0.05:
			break
		oben = o
	return oben


## Zwischen welchen Wänden liegt eine Dachreihe? {"e": Traufhöhe, "vor": Reihen von der Traufe bis zu p,
## "n": Reihen bis zur gleich hohen Wand gegenüber (0 = keine), "bis": hier steht eine höhere Wand im Weg}
func _dachbahn(p: Dictionary, d: Dictionary, ziel: int, zug: bool) -> Dictionary:
	var hin := _hang(int(p["r"]))
	var steig := float(d["steig"])
	var z0 := float(p["z"])
	var mitte := Bauwerk.center_of(p)
	var trauf := -INF
	var vor := 0
	for j in 20:
		var y := z0 - j * steig
		if absf(_mauer(p, hin, -j, y) - y) < 0.06:
			trauf = y
			vor = j
			break
		# weiter unten muss das Dach schon liegen
		var liegt := false
		for q in main.world.bau.tiles.get(Vector2i((mitte - Vector2(hin) * 4.0 * (j + 1)).floor()), []):
			var dq := Teile.get_teil(q["k"])
			if dq.get("dach", false) and dq["art"] == "schraeg" and int(q["r"]) == int(p["r"]) and absf(float(q["z"]) + float(dq["steig"]) - y) < 0.06:
				liegt = true
		if not liegt:
			break
	if trauf == -INF and zug and _ringsum(mitte, z0)[0] >= 3:
		# mitten im umbauten Raum begonnen: die Traufe ist die Wand dahinter
		for j in 20:
			if absf(_mauer(p, hin, -j, z0) - z0) < 0.06:
				trauf = z0
				vor = j
				break
	if trauf == -INF:
		return {}
	var out := {"e": trauf, "vor": vor, "n": 0, "bis": 0}
	for i in range(vor + 1, 24):
		var j := i - vor                             # Wand zwischen Reihe i-1 und i, von der Traufe aus gezählt
		var o := _mauer(p, hin, j, trauf)
		if absf(o - trauf) < 0.06:
			out["n"] = i
		elif o > trauf + i * steig - 0.06:
			out["bis"] = i
			out["n"] = 0
			break
		var drin: bool = _ringsum(mitte + Vector2(hin) * 4.0 * j, trauf)[0] >= 3
		if out["n"] == i:
			if i > vor + ziel or not drin:
				break
		elif not drin and _ringsum(mitte, trauf)[0] >= 3:
			out["bis"] = i                           # hier endet die Halle
			out["n"] = 0
			break
	return out


## Dachstück für Reihe i: bis zur Mitte hinauf, dann hinunter; bei ungerader Breite oben ein flaches Stück
func _dachstueck(p: Dictionary, d: Dictionary, b: Dictionary, i: int) -> Dictionary:
	var q := p.duplicate()
	var hin := _hang(int(p["r"])) * 4 * (i - int(b["vor"]))
	q["x"] = int(p["x"]) + hin.x
	q["y"] = int(p["y"]) + hin.y
	var n: int = b["n"]
	var stufe := i
	if n > 1:
		stufe = mini(i, n - 1 - i)
		q["first"] = true
		if n % 2 == 1 and i == n / 2:
			q["statt"] = p["k"]
			q["k"] = "dg0" if d["bau"] == "glasdach" else "da0"
		elif i >= n / 2:
			q["r"] = (int(p["r"]) + 2) % 4
	q["z"] = float(b["e"]) + stufe * float(d["steig"])
	return q


## Aufgezogenes Schrägdach: Reihen zwischen den Wänden, seitlich nur bis zur Giebelwand
func _dachflaeche(p0: Dictionary, d: Dictionary, b: Dictionary, reihen: int, spalten: int) -> Array:
	var vor: int = b["vor"]
	var ende: int = b["n"] if int(b["n"]) > 0 else (b["bis"] if int(b["bis"]) > 0 else 1000)
	var i1 := clampi(vor + reihen, 0, ende - 1)
	var hin := _hang(int(p0["r"]))
	var quer := Vector2i(absi(hin.y), absi(hin.x)) * signi(spalten)
	var mitte := Bauwerk.center_of(p0)
	var drin: bool = _ringsum(mitte, float(b["e"]))[0] >= 3
	var out := []
	for s in absi(spalten) + 1:
		if s > 0 and drin and _ringsum(mitte + Vector2(quer) * 4.0 * s, float(b["e"]))[0] < 3:
			break                                      # hinter der Giebelwand ist draußen
		for i in range(mini(vor, i1), maxi(vor, i1) + 1):
			if out.size() >= MAX:
				return out
			var q := _dachstueck(p0, d, b, i)
			q["x"] = int(q["x"]) + quer.x * 4 * s
			q["y"] = int(q["y"]) + quer.y * 4 * s
			out.append(q)
	return out


## Rampe dicht über dem Gelände: wird bis zum Boden unterfüttert und trägt Bänder
func _damm(p: Dictionary, d: Dictionary) -> bool:
	var m := Bauwerk.center_of(p)
	return d["bau"] == "rampe" and lift == 0 and not main.world.bau.pad.has(Vector2i(m.floor())) and float(p["z"]) < main.world.terrain_height(m) + 2.6


## Dachstücke und Rampen von allein so drehen, dass sie an Nachbarn und Wände anschließen
func _ausrichten(p0: Dictionary, d: Dictionary, z: Dictionary) -> Dictionary:
	var best := p0
	# neben einer Dachschräge geht es in derselben Richtung weiter
	var t: Dictionary = z.get("teil", {})
	var dt := Teile.get_teil(t["k"]) if not t.is_empty() else {}
	var wie: int = int(t["r"]) if dt.get("dach", false) and dt["art"] == "schraeg" and str(dt.get("form", "")) == "" and d.get("dach", false) else -1
	var wert := _passt(p0) + 0.5 + (0.6 if r == wie else 0.0)           # nur drehen, wenn es wirklich besser passt
	var r0 := r
	var rb := r
	for i in range(1, 4):
		r = (r0 + i) % 4
		var q := p0.duplicate()
		q.erase("b")
		q["r"] = r
		_hoehe(q, d, z)
		var n := _passt(q) + (0.6 if r == wie else 0.0)
		if n > wert:
			wert = n
			best = q
			rb = r
	r = rb
	return best


## Wie gut schließt eine Schräge rundum an? Plus für bündige Kanten, Minus für Stufen
func _passt(p: Dictionary) -> float:
	var bau = main.world.bau
	var d := Teile.get_teil(p["k"])
	var dach: bool = d.get("dach", false)
	var m := Bauwerk.center_of(p)
	var n := 0.0
	for seite in 4:
		var aus: Vector2 = [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)][seite]
		var laengs := Vector2(-aus.y, aus.x)
		for s in [-1.4, 1.4]:
			var rand: Vector2 = m + aus * 2.0 + laengs * s
			var h := Bauwerk.top_at(p, rand.x - aus.x * 0.01, rand.y - aus.y * 0.01)
			for q in bau.tiles.get(Vector2i((rand + aus * 0.3).floor()), []):
				var dq := Teile.get_teil(q["k"])
				if not dq["art"] in ["platte", "schraeg"] or dq.get("aufsatz", false) or bool(dq.get("dach", false)) != dach:
					continue
				var hq := Bauwerk.top_at(q, rand.x + aus.x * 0.01, rand.y + aus.y * 0.01)
				if absf(hq - h) < 0.06:
					n += 1.0
				elif absf(hq - h) < 2.2:
					n -= 0.4
			if not dach:
				# eine Rampe soll am freien Ende auf dem Boden auslaufen, nicht in der Luft
				if seite % 2 == int(p["r"]) % 2:
					n -= minf(3.0, absf(h - main.world.height_at(rand + aus * 0.3))) * 0.3
				continue
			var ax := 0 if absf(aus.y) > 0.5 else 1
			var e := Vector3i(floori(rand.x), roundi(rand.y), 0) if ax == 0 else Vector3i(roundi(rand.x), floori(rand.y), 1)
			var oben := -INF
			for q in bau.edges.get(e, []):
				var dq := Teile.get_teil(q["k"])
				if dq.get("duenn", false):
					continue
				var sx: float = Bauwerk.local(q, rand.x, rand.y).x + float(dq["g"].x) * 0.5
				if q.has("s"):
					sx = float(dq["g"].x) - sx
				oben = maxf(oben, float(q["z"]) + Bauwerk._edge_top(dq, sx))
			if oben > -INF:
				n += 1.0 if absf(oben + Teile.DACH - h) < 0.06 else -0.4
				if absf(oben - float(p["z"])) < 0.02 and absf(h - float(p["z"]) - Teile.DACH) < 0.02:
					n += 0.35              # die Traufe gehört auf die Wand, der First nach innen
	return n


func _teil(o: Vector2i) -> Dictionary:
	var q := {"k": k, "m": werk_von(k), "c": c, "x": o.x, "y": o.y, "z": 0.0, "r": r}
	if Teile.get_teil(k).has("schrift"):
		q["t"] = text
	return q


## Lage auf dem Raster: an vorhandenen Platten ausrichten, mit Umschalt frei
func _raster(p: Vector2, s: Vector2i, frei: bool) -> Vector2i:
	var o := Vector2i((p - Vector2(s) * 0.5 + Vector2(0.5, 0.5)).floor())
	if frei or s == Vector2i.ONE:
		return o
	var a: Variant = _anker(p, 9)
	if a == null:
		return o
	var as_: Vector2i = a[1]
	var st := Vector2i(mini(s.x, maxi(as_.x, 1)), mini(s.y, maxi(as_.y, 1)))
	return Vector2i(a[0].x + int(roundf((o.x - a[0].x) / float(st.x))) * st.x, a[0].y + int(roundf((o.y - a[0].y) / float(st.y))) * st.y)


## nächste Platte in der Umgebung: [Ecke, Größe, Teil]
func _anker(p: Vector2, weit: int):
	var bau = main.world.bau
	var t := Vector2i(p.floor())
	for ring in weit + 1:
		var best = null
		var bd := INF
		for y in range(-ring, ring + 1):
			for x in range(-ring, ring + 1):
				if maxi(absi(x), absi(y)) != ring:
					continue
				for q in bau.tiles.get(t + Vector2i(x, y), []):
					var d := Teile.get_teil(q["k"])
					if d["art"] in ["platte", "schraeg"] and not d.get("aufsatz", false):
						var dd := Bauwerk.center_of(q).distance_to(p)
						if dd < bd:
							bd = dd
							best = [Vector2i(q["x"], q["y"]), Bauwerk.size_of(q["k"], q["r"]), q]
		if best != null:
			return best
	return null


## passende Höhe für ein Flächenteil finden
func _hoehe(p: Dictionary, d: Dictionary, z: Dictionary) -> void:
	var w = main.world
	var bau = w.bau
	var mitte := Bauwerk.center_of(p)
	var s := Bauwerk.size_of(k, r)
	var zellen := Bauwerk.cells(p)
	if d["art"] == "pfosten":
		var y0 := _ebene(mitte, float(z["y"]) + 0.3)
		if d.get("haengt", false):
			var u := _unterseite(mitte, y0)
			if u == INF and y0 > w.height_at(mitte) + 0.9:
				# von oben auf die Decke gezielt: darunter aufhängen
				u = _unterseite(mitte, _ebene(mitte, y0 - 1.3))
			p["z"] = (u if u < INF else y0 + Teile.STOCK) - float(d["h"]) + lift * 0.5
			return
		# auf eine Säule kommt die nächste
		var frei := false
		while not frei:
			frei = true
			for q in bau.tiles.get(Vector2i(p["x"], p["y"]), []):
				var dq := Teile.get_teil(q["k"])
				if dq["art"] == "pfosten" and not dq.get("haengt", false) and y0 < float(q["z"]) + Bauwerk.height(q) - 0.05 and y0 + 0.1 > float(q["z"]) - 0.05:
					y0 = float(q["z"]) + Bauwerk.height(q)
					frei = false
		p["z"] = y0 + lift * Teile.STOCK
		return
	if d.get("aufsatz", false):
		var best := -INF
		for q in bau.tiles.get(Vector2i(mitte.floor()), []):
			var dq := Teile.get_teil(q["k"])
			if dq["art"] == "platte" and not dq.get("aufsatz", false):
				best = maxf(best, Bauwerk.top_at(q, mitte.x, mitte.y))
		p["z"] = (best if best > -INF else w.height_at(mitte)) + lift * Teile.STOCK
		return
	var am_boden := true
	var pads := []
	for t in zellen:
		if bau.pad.has(t):
			am_boden = false
			pads.append(bau.pad[t])
	if d["art"] == "schraeg" and not d.get("dach", false):
		p["z"] = _rampe_z(p, d, z, mitte) + lift * Teile.STOCK
		# am Boden ist eine Rampe selbst Untergrund: für Bänder, Rover und Kreaturen
		p["b"] = _damm(p, d)
		return
	if d["art"] == "platte" and am_boden and not d.get("dach", false) and not z.has("ebene"):
		var hoch := -INF
		for t in zellen:
			hoch = maxf(hoch, w.terrain_at(t))
		var nb := _nachbar_pad(p, s)
		var y: float = nb if nb > -INF else maxf(0.25, ceilf((hoch + 0.05) / 0.25) * 0.25)
		p["z"] = y + lift * 0.5
		# wer zwei Meter und mehr darübergeht, will eine Brücke oder Plattform
		if nb > -INF and lift == 0 or p["z"] - hoch < 2.0:
			p["b"] = true
		return
	# ---- Decken und Dächer: auf Wände, Säulen oder neben vorhandene Decken
	var unten: float = pads.min() if not pads.is_empty() else w.height_at(mitte)
	var dach: bool = d.get("dach", false)
	var ziel: float = z.get("ebene", INF)            # Höhe, auf die gezielt wird (INF = nur auf den Boden)
	var y_mind := unten + 0.9
	if ziel == INF and float(z["y"]) > unten + 0.5:
		y_mind = maxf(y_mind, float(z["y"]) + 0.9)
	var gut := _lagen(p, d, y_mind, dach and ziel == INF)
	if z.has("luecke"):
		# Lücke im Dach: neben dem, was schon liegt; Wände anderer Höhe zählen nicht
		for h in gut.keys():
			if absf(float(gut[h][1]) - ziel) > (2.6 if int(gut[h][0]) == 3 else 0.6):
				gut.erase(h)
	var hs := gut.keys()
	hs.sort_custom(func(a, b):
		var ga: Array = gut[a]                       # [Gewicht, Berührhöhe, Anzahl]
		var gb: Array = gut[b]
		if ziel < INF:
			var da := snappedf(absf(float(ga[1]) - ziel), 0.1)
			var db := snappedf(absf(float(gb[1]) - ziel), 0.1)
			if da != db and not (z.has("luecke") and ga[0] != gb[0]):
				return da < db
		elif not dach:
			return a < b
		if ga[0] != gb[0]:
			return ga[0] > gb[0]
		if ga[2] != gb[2]:
			return ga[2] > gb[2]
		return a > b)
	# nichts, worauf die Decke liegen könnte: mit Bild↑ schwebt sie ein Stockwerk über dem Boden
	var y := unten + (0.0 if lift > 0 and not dach else Teile.STOCK)
	if ziel < INF:
		y = hs[0] if not hs.is_empty() else ziel
	else:
		if hs.is_empty() and dach:
			y = _wandhoehe(mitte, y_mind, y)
		for h in hs:
			var q := p.duplicate()
			q["z"] = h
			if bau.check(q) == "":
				y = h
				break
	p["z"] = y + lift * Teile.STOCK


## Dach mitten in einer großen Halle: so hoch wie die nächste Wand
func _wandhoehe(m: Vector2, mind: float, sonst: float) -> float:
	var bau = main.world.bau
	var best := 24.0
	var c := Vector2i((m / 16.0).floor())
	for y in range(c.y - 2, c.y + 3):
		for x in range(c.x - 2, c.x + 3):
			var ps: Dictionary = bau.by_chunk.get(Vector2i(x, y), {})
			for u in ps:
				var q: Dictionary = ps[u]
				var dq := Teile.get_teil(q["k"])
				if not _ist_wand(dq) or dq["bau"] in ["giebel", "giebel_um", "glasgiebel"]:
					continue
				var h := float(q["z"]) + float(dq["h"])
				var weit := Bauwerk.center_of(q).distance_to(m)
				if h >= mind and weit < best and _frei_oben(Bauwerk.units(q)[0], h):
					best = weit
					sonst = h
	return sonst


## mögliche Höhen eines Decken- oder Dachteils: Höhe -> [Gewicht, Berührhöhe, Anzahl der Auflagen]
func _lagen(p: Dictionary, d: Dictionary, y_mind: float, nur_oberste: bool) -> Dictionary:
	var bau = main.world.bau
	var mitte := Bauwerk.center_of(p)
	var gut := {}
	var rr := int(p["r"])
	for seite in 4:
		var u: float = [0.5, 1.0, 0.5, 0.0][seite]
		var v: float = [0.0, 0.5, 1.0, 0.5][seite]
		var rel := float(d["steig"]) * Bauwerk.slope_f(d.get("form", ""), u, v)
		var g: Vector2i = d["g"]
		var lok := Vector2((u - 0.5) * g.x, (0.5 - v) * g.y)
		var rand := mitte + lok.rotated(rr * PI * 0.5)
		var aus := (lok.normalized() * 0.3).rotated(rr * PI * 0.5)
		# Nachbardach oder -decke
		for q in bau.tiles.get(Vector2i((rand + aus).floor()), []):
			var dq := Teile.get_teil(q["k"])
			if not dq["art"] in ["platte", "schraeg"] or dq.get("aufsatz", false) or q.get("b", false):
				continue
			if bool(dq.get("dach", false)) != bool(d.get("dach", false)):
				continue
			var hq := Bauwerk.top_at(q, rand.x + aus.x * 0.05, rand.y + aus.y * 0.05) - (Teile.DACH if dq.get("dach", false) else 0.0)
			_stimme(gut, hq - rel, 3, y_mind, hq)
		# Wände auf dieser Seite
		var ax := 0 if absf(aus.y) > absf(aus.x) else 1
		var e := Vector3i(floori(rand.x), int(roundf(rand.y)), 0) if ax == 0 else Vector3i(int(roundf(rand.x)), floori(rand.y), 1)
		for q in bau.edges.get(e, []):
			var dq := Teile.get_teil(q["k"])
			if dq.get("duenn", false) and not dq.get("oben", false):
				continue
			var sx: float = Bauwerk.local(q, rand.x, rand.y).x + float(dq["g"].x) * 0.5
			if q.has("s"):
				sx = float(dq["g"].x) - sx
			var hw := float(q["z"]) + Bauwerk._edge_top(dq, sx)
			if nur_oberste and not _frei_oben(e, float(q["z"]) + float(dq["h"])):
				continue
			_stimme(gut, hw - rel, 2 if rel == 0.0 or dq["bau"] == "giebel" else 1, y_mind, hw)
	for t in Bauwerk.cells(p):
		for q in bau.tiles.get(t, []):
			var dq := Teile.get_teil(q["k"])
			if dq["art"] == "pfosten" and not dq.get("haengt", false) and dq["bau"] == "saeule":
				var hs := float(q["z"]) + Bauwerk.height(q)
				if nur_oberste and bau.tiles[t].any(func(o): return Teile.get_teil(o["k"]).get("bau", "") == "saeule" and absf(float(o["z"]) - hs) < 0.06):
					continue
				_stimme(gut, hs, 2, y_mind, hs)
	return gut


static func _stimme(gut: Dictionary, h: float, wert: int, mind: float, kontakt: float) -> void:
	h = snappedf(h, 0.01)
	if h < mind:
		return
	if not gut.has(h):
		gut[h] = [wert, kontakt, 1]
	else:
		gut[h][2] += 1
		if wert > int(gut[h][0]):
			gut[h][0] = wert
			gut[h][1] = kontakt


func _nachbar_pad(p: Dictionary, s: Vector2i) -> float:
	var bau = main.world.bau
	var best := -INF
	var bd := INF
	var mid := Bauwerk.center_of(p)
	for y in range(-1, s.y + 1):
		for x in range(-1, s.x + 1):
			if x >= 0 and y >= 0 and x < s.x and y < s.y:
				continue
			var t := Vector2i(p["x"] + x, p["y"] + y)
			if bau.pad.has(t):
				var dd := (Vector2(t) + Vector2(0.5, 0.5)).distance_to(mid)
				if dd < bd:
					bd = dd
					best = bau.pad[t]
	return best


## Rampen und Treppen: beginnen auf der Fläche unter dem Fußende oder enden an der Platte am Kopfende
func _rampe_z(p: Dictionary, d: Dictionary, z: Dictionary, mitte: Vector2) -> float:
	var w = main.world
	var g: Vector2i = d["g"]
	var hin := Vector2(0, -1).rotated(r * PI * 0.5)
	var fuss := mitte - hin * (g.y * 0.5 + 0.2)
	var kopf := mitte + hin * (g.y * 0.5 + 0.2)
	var y: float = _ebene(mitte, float(z["y"]) + 0.3)
	if w.bau.pad.has(Vector2i(mitte.floor())) or y > w.height_at(mitte) + 0.3:
		return y
	var hoch: float = _ebene(kopf, y + float(d["steig"]) + 1.2)
	if hoch > w.terrain_height(kopf) + 0.02 and hoch - float(d["steig"]) > y - 0.8 and hoch - float(d["steig"]) < y + 4.5:
		return hoch - float(d["steig"])
	return w.height_at(fuss)


## Unterseite von Decke oder Dach über einem Punkt
func _unterseite(p: Vector2, y: float) -> float:
	var best := INF
	for q in main.world.bau.tiles.get(Vector2i(p.floor()), []):
		var dq := Teile.get_teil(q["k"])
		if dq["art"] == "pfosten" or dq.get("aufsatz", false) or (dq["art"] == "schraeg" and not dq.get("dach", false)):
			continue
		var h := Bauwerk.top_at(q, p.x, p.y) - (Teile.DACH + 0.02 if dq.get("dach", false) else 0.27)
		if h > y + 0.8 and h < best:
			best = h
	return best


# ---------------------------------------------------------------- Kanten
func _plan_kante(d: Dictionary, z: Dictionary, frei: bool) -> Array:
	var n: int = d["g"].x
	var p: Vector2 = z["p"]
	if not _start.is_empty() and _zieht and _start["k"] == k:
		return _reihe(d, n, p)
	var a: Variant = null
	var t: Dictionary = z.get("teil", {})
	var dt := Teile.get_teil(t["k"]) if not t.is_empty() else {}
	var wand: bool = _ist_wand(dt) and not frei
	if wand:
		a = [Vector2i.ZERO, Vector2i.ZERO, t]
	elif not frei:
		if dt.get("art", "") in ["platte", "schraeg"] and not dt.get("aufsatz", false) and float(z["y"]) > float(z["yr"]) - 0.5:
			a = [Vector2i(t["x"], t["y"]), Bauwerk.size_of(t["k"], t["r"]), t]
		else:
			a = _anker(p, 3)
	var o: Vector2i
	var ax: int
	var aussen: int                       # Drehung, deren Außenseite von der Platte wegzeigt
	if wand:
		# auf eine Wand gezielt: das Teil gehört auf diese Wand
		ax = int(t["r"]) % 2
		var gl: int = dt["g"].x
		var von := int(t["x"] if ax == 0 else t["y"])
		var linie := int(t["y"] if ax == 0 else t["x"])
		var at := clampf(p.x if ax == 0 else p.y, von + 0.02, von + gl - 0.02)
		var pos := von
		if n > gl:
			var an: Variant = _anker(p, 3)
			var start: int = von if an == null else (an[0].x if ax == 0 else an[0].y)
			pos = start + floori((at - start) / n) * n
		elif d.has("an_wand"):
			pos = von + clampi(roundi(at - von - n * 0.5), 0, gl - n)
		else:
			pos = von + clampi(floori((at - von) / n) * n, 0, gl - n)
		o = Vector2i(pos, linie) if ax == 0 else Vector2i(linie, pos)
		var m := Vector2(at, linie) if ax == 0 else Vector2(linie, at)
		var innen := _innenseite(m, Vector2(0, 1) if ax == 0 else Vector2(1, 0), float(t["z"]))
		if innen[1]:
			aussen = (0 if innen[0] > 0 else 2) if ax == 0 else (3 if innen[0] > 0 else 1)
		else:
			aussen = int(t["r"]) if r % 2 == 0 else (int(t["r"]) + 2) % 4
	elif a != null:
		# nächste Seite des Plattenfelds; kürzere Teile rücken entlang der Seite
		var ecke: Vector2i = a[0]
		var gr: Vector2i = a[1]
		var rel := p - Vector2(ecke)
		var ab := [rel.y, gr.x - rel.x, gr.y - rel.y, rel.x]
		var s := 0
		for i in 4:
			if absf(ab[i]) < absf(ab[s]):
				s = i
		ax = s % 2
		aussen = s
		var lang := rel.x if ax == 0 else rel.y
		var gl := gr.x if ax == 0 else gr.y
		var off := 0 if n > gl else clampi(int(floorf(lang / n)) * n, -8, gl + 8)
		o = ecke + (Vector2i(off, 0 if s == 0 else gr.y) if ax == 0 else Vector2i(gr.x if s == 1 else 0, off))
	else:
		ax = r % 2
		aussen = r
		if ax == 0:
			o = Vector2i(floori(p.x - n * 0.5 + 0.5), int(roundf(p.y)))
		else:
			o = Vector2i(int(roundf(p.x)), floori(p.y - n * 0.5 + 0.5))
	var q := {"k": k, "m": werk_von(k), "c": c, "x": o.x, "y": o.y, "z": 0.0, "r": aussen}
	var giebel: bool = d["bau"] in ["giebel", "giebel_um", "glasgiebel"]
	if a != null:
		if giebel:
			if r % 2 == 1:
				q["s"] = 1
			if r >= 2:
				q["r"] = (aussen + 2) % 4
		elif r % 2 == 1:
			q["r"] = (aussen + 2) % 4         # umdrehen
	elif giebel and Eingabe.aktiv("schleichen"):
		q["s"] = 1
	if d.has("an_wand"):
		# Lampen und Schilder zeigen zur Seite, auf der man steht bzw. auf die man zeigt
		var norm: Vector2 = [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)][q["r"]]
		var seite := (p - Bauwerk.center_of(q)).dot(norm)
		if (seite < 0.0) != (r % 2 == 1):
			q["r"] = (int(q["r"]) + 2) % 4
	if d["bau"] == "leiter":
		var norm: Vector2 = [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)][q["r"]]
		if ((p - Bauwerk.center_of(q)).dot(norm) > 0.0) != (r % 2 == 1):
			q["r"] = (int(q["r"]) + 2) % 4
	if d.has("schrift"):
		q["t"] = text
	if wand and d.has("an_wand") and not main.view.bv.offen(z["at"] + Vector3(0, 0.06, 0)):
		# Lampen und Schilder kommen dorthin, wohin man zeigt
		var spiel := float(dt["h"]) - float(d["h"])
		q["z"] = float(t["z"]) + clampf(snappedf(float(z["yr"]) - float(t["z"]) - float(d["h"]) * 0.5, 0.25), minf(0.1, spiel), maxf(spiel - 0.1, 0.0)) + lift * 0.5
		return [q]
	q["z"] = _kante_z(q, d, float(z["y"]), t if wand else {})
	return [q]


func _kante_z(q: Dictionary, d: Dictionary, y: float, auf := {}) -> float:
	var hoeher := -INF                    # auf dieser Wand geht es weiter
	if not auf.is_empty() and not (d.has("an_wand") or d.get("oben", false) or d.get("haengt", false) or d["bau"] == "leiter"):
		hoeher = float(auf["z"])
		if d["bau"] in ["gelaender", "barriere", "zaun"]:
			hoeher = _fugen(auf, Bauwerk.center_of(q)).max()
		y = hoeher
	var bau = main.world.bau
	var us := Bauwerk.units(q)
	var y0 := -INF
	for e: Vector3i in us:
		for t in [Vector2i(e.x, e.y), Vector2i(e.x, e.y) - (Vector2i(0, 1) if e.z == 0 else Vector2i(1, 0))]:
			var p := Vector2(t) + Vector2(0.5, 0.5)
			var h: float = _ebene(p, y + 0.3)
			# Platten zählen vor dem Gelände daneben
			if bau.pad.has(t) or bau.surf(p.x, p.y, y + 0.3) > -INF:
				h += 1000.0
			y0 = maxf(y0, h)
	if y0 > 500.0:
		y0 -= 1000.0
	else:
		y0 = ceilf(y0 / 0.25) * 0.25
	if d.get("oben", false) or d.get("haengt", false):
		var top := INF
		for e: Vector3i in us:
			for t in [Vector2i(e.x, e.y), Vector2i(e.x, e.y) - (Vector2i(0, 1) if e.z == 0 else Vector2i(1, 0))]:
				top = minf(top, _unterseite(Vector2(t) + Vector2(0.5, 0.5), y0))
		if top == INF:
			for e in us:
				for w in bau.edges.get(e, []):
					var hw := float(w["z"]) + float(Teile.get_teil(w["k"])["h"])
					if not Teile.get_teil(w["k"]).get("duenn", false) and (top == INF or hw > top):
						top = hw
		if top == INF:
			top = y0 + 2.0 * Teile.STOCK
		return top - float(d["h"]) + lift * 0.5
	if d.has("an_wand"):
		return y0 + float(d["an_wand"]) + lift * 0.5
	y0 = maxf(y0, hoeher)
	# nach oben stapeln, bis Platz ist
	q["z"] = y0
	for i in 40:
		var why: String = bau._check_edge(q, d, float(q["z"]))
		if not why.begins_with("Hier steht schon"):
			break
		var hoch := float(q["z"])
		for e in us:
			for w in bau.edges.get(e, []):
				var dw := Teile.get_teil(w["k"])
				if bool(dw.get("duenn", false)) == bool(d.get("duenn", false)) and float(w["z"]) < hoch + float(d["h"]) - 0.05 and float(w["z"]) + float(dw["h"]) > hoch + 0.05:
					hoch = maxf(hoch, float(w["z"]) + float(dw["h"]))
		if hoch <= float(q["z"]) + 0.01:
			break
		q["z"] = hoch
	return float(q["z"]) + lift * Teile.STOCK


## Wandreihe entlang der Linie; weit über Eck gezogen wird ein ganzes Rechteck daraus
func _reihe(d: Dictionary, n: int, p: Vector2) -> Array:
	var a: Dictionary = _start
	var ax := int(a["r"]) % 2
	var rel := p - Vector2(a["x"], a["y"])
	var entlang := rel.x if ax == 0 else rel.y
	var quer := rel.y if ax == 0 else rel.x
	var von := int(floorf(entlang / n))
	var out := []
	var geh := func(kx: int, ky: int, rr: int) -> void:
		if out.size() < MAX:
			var q := a.duplicate()
			q["x"] = kx
			q["y"] = ky
			q["r"] = rr
			out.append(q)
	var i0 := mini(0, von)
	var i1 := maxi(0, von)
	var tief := int(roundf(quer / n))
	var gerade: bool = d["bau"] in ["giebel", "giebel_um", "glasgiebel"] or d.has("an_wand") or absi(tief) < 1 or absf(quer) < n * 0.75
	for i in range(i0, i1 + 1):
		geh.call(int(a["x"]) + (i * n if ax == 0 else 0), int(a["y"]) + (i * n if ax == 1 else 0), int(a["r"]))
	if gerade:
		return out
	# Rechteck: gegenüberliegende Reihe und die beiden Seiten, Außenseiten nach außen
	var x0: int = int(a["x"]) + (i0 * n if ax == 0 else mini(0, tief) * n)
	var y0: int = int(a["y"]) + (i0 * n if ax == 1 else mini(0, tief) * n)
	var nx: int = (i1 - i0 + 1) if ax == 0 else absi(tief)
	var ny: int = (i1 - i0 + 1) if ax == 1 else absi(tief)
	out.clear()
	var innen := 0 if _aussen_ist(a, tief, ax) else 2
	for i in nx:
		geh.call(x0 + i * n, y0, (0 + innen) % 4)
		geh.call(x0 + i * n, y0 + ny * n, (2 + innen) % 4)
	for i in ny:
		geh.call(x0, y0 + i * n, (3 + innen) % 4)
		geh.call(x0 + nx * n, y0 + i * n, (1 + innen) % 4)
	return out


func _aussen_ist(a: Dictionary, tief: int, ax: int) -> bool:
	var ra := int(a["r"])
	# erste Reihe liegt oben/links, wenn nach unten/rechts gezogen wurde
	var soll := (0 if tief > 0 else 2) if ax == 0 else (3 if tief > 0 else 1)
	return ra == soll


# ---------------------------------------------------------------- Fertighallen
func _plan_halle(d: Dictionary, z: Dictionary) -> Array:
	var w = main.world
	var p: Vector2 = z["p"]
	var o := _raster(p, Vector2i(4, 4), Eingabe.aktiv("frei"))
	var a := o
	if not _start.is_empty() and _zieht:
		a = _start.get("anfang", Vector2i(_start["x"], _start["y"]))
	var n := Vector2i(int(roundf(absf(o.x - a.x) / 4.0)) + 1, int(roundf(absf(o.y - a.y) / 4.0)) + 1).clampi(1, 12)
	var ecke := Vector2i(a.x if o.x >= a.x else a.x - (n.x - 1) * 4, a.y if o.y >= a.y else a.y - (n.y - 1) * 4)
	if not _zieht:
		n = Vector2i(3, 4)                      # Vorschau einer kleinen Halle
	var h := -INF
	for y in range(0, n.y * 4, 2):
		for x in range(0, n.x * 4, 2):
			var t := ecke + Vector2i(x, y)
			h = maxf(h, float(w.bau.pad.get(t, w.terrain_at(t) + 0.05)))
	h = ceilf(h / 0.25) * 0.25 + lift * 0.5
	var ps := Halle.bauen(k, ecke, n, maxf(h, 0.25), [2, 1, 0, 3][r], werk[d["werk"]], c, werk["dach"])
	# vorhandene Bodenplatten weiterverwenden
	ps = ps.filter(func(q): return not (q["k"] == "fl4" and w.bau.pad.has(Vector2i(q["x"], q["y"])) and absf(w.bau.pad[Vector2i(q["x"], q["y"])] - float(q["z"])) < 0.02))
	if not ps.is_empty():
		ps[0]["anfang"] = o
		ps[0]["n"] = n
		ps[0]["zug"] = _zieht and n != Vector2i.ONE
	return ps


# ---------------------------------------------------------------- Ausführen
func _setzen() -> void:
	var gut := []
	var why := ""
	for i in plan.size():
		if fehler[i] == "":
			gut.append(plan[i])
		elif why == "":
			why = fehler[i]
	if gut.is_empty():
		if why != "":
			main.ui.toast(why, Color(1, 0.6, 0.4))
			Sfx.play("error", 0.7, 0.0, 0.25)
		return
	for a in range(0, gut.size(), 60):
		Net.request("bau", [gut.slice(a, a + 60).map(func(p): return Bauwerk.pack(p))])
	Sfx.play("place", 1.0, 0.08, 0.06)
	if gut.size() > 6:
		Sfx.play("deliver", 0.6)
	if why != "" and gut.size() < plan.size():
		main.ui.toast("%d von %d Teilen gebaut – %s" % [gut.size(), plan.size(), why], Color(1, 0.8, 0.5))


func _abreissen(p: Dictionary) -> void:
	if Bauwerk.center_of(p).distance_to(main.player_pos / T) > WEIT + 4.0:
		main.ui.toast("Außer Reichweite – geh näher heran", Color(1, 0.6, 0.4))
		return
	var why: String = main.world.bau.removable(p)
	if why != "":
		main.ui.toast(why, Color(1, 0.6, 0.4))
		return
	Net.request("bau_weg", [[int(p["u"])]])
	Sfx.play("remove", 0.8, 0.1, 0.05)

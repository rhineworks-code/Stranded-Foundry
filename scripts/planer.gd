extends RefCounted
## Planer: Rückgängig und Wiederholen, Kopieren und Einfügen, Fläche abreißen oder aufrüsten, Einstellungen übertragen
## und Baugeister (vorgemerkte Teile, die sich von selbst bauen, sobald das Material da ist und jemand daneben steht).
## Wird von main.gd mit Eingaben gefüttert; gebaut wird über Net.request.

const Plan := preload("res://scripts/plan.gd")
const Bauwerk := preload("res://scripts/bau/bauwerk.gd")
const Teile := preload("res://scripts/bau/teile.gd")
const T := 32.0
const WEIT := 60.0                 # so weit weg (Kacheln) darf eingefügt, abgerissen und rückgängig gemacht werden
const SEITE := 96                  # größte Kantenlänge einer aufgezogenen Fläche
const SCHRITTE := 120              # so viele Schritte merkt sich „Rückgängig“
const PAKET := 60                  # Teile je Aktion

const NAMEN := {"kopieren": "Fläche kopieren", "ausschneiden": "Fläche ausschneiden", "abriss": "Fläche abreißen", "aufruesten": "Fläche aufrüsten", "einfuegen": "Einfügen"}
## Aufrüsten geht nur in diesen Reihen (gleiche Reichweite, gleiche Aufgabe)
const REIHEN := [["burner_inserter", "inserter", "fast_inserter"], ["bulk_inserter", "stack_inserter"]]

var main = null
var art := ""                      # laufende Aufgabe (Schlüssel aus NAMEN) oder ""
var von: Variant = null            # erste Ecke beim Aufziehen
var mit := {"kopieren": [true, true], "ausschneiden": [true, false], "abriss": [true, false], "aufruesten": [true, false]}   # [Maschinen, Hallenteile]
var alle := {"kopieren": true, "ausschneiden": true, "abriss": false, "aufruesten": false}   # alle Stockwerke oder nur das angepeilte
var _etage := 0                    # Stockwerk der ersten Ecke
var platten := false               # Bodenplatten unter Maschinen immer mitkopieren
var plan := {}                     # was gerade eingefügt wird
var ablage := {}                   # zuletzt kopiert
var stil := {}                     # gemerkte Einstellungen: {"type", "s"}
var auto_bau := true               # Baugeister in Reichweite von selbst bauen
var _schritte: Array = []
var _wieder: Array = []
var _gruppe := 0
var _still := false                # eigene Aktionen gerade nicht mitschreiben
var _sig := []
var _erg := {}                     # Ergebnis der letzten Prüfung beim Einfügen
var _bau_t := 0.0
var _rand_sig := []
var _rand := []                    # Rahmen der betroffenen Gebäude


func an() -> bool:
	return art != ""


func aus() -> void:
	art = ""
	von = null
	plan = {}
	_sig = []
	_rand_sig = []
	if main != null and main.view != null:
		main.view.gv.weg("plan")


func beginne(was: String) -> void:
	main.selected = ""
	main.weapon = ""
	main.link_from = null
	main.kabel.aus()
	if main.bau.an():
		main.bau.aus()
	aus()
	art = was
	Sfx.play("ui_click", 0.7)


## Einen Plan in die Hand nehmen
func nimm(p: Dictionary) -> void:
	if Plan.leer(p):
		return
	beginne("einfuegen")
	plan = p


func rechteck() -> Rect2i:
	var w = main.world
	if von == null:
		_etage = w.etage(main.hover_tile)
	var a: Vector2i = w.unten(von) if von != null else w.unten(main.hover_tile)
	var b: Vector2i = w.unten(main.hover_tile)
	b = b.clamp(a - Vector2i(SEITE - 1, SEITE - 1), a + Vector2i(SEITE - 1, SEITE - 1))
	var lo := a.min(b)
	return Rect2i(lo, a.max(b) - lo + Vector2i.ONE)


# ---------------------------------------------------------------- Eingaben
func maus(knopf: int, runter: bool) -> bool:
	if not an():
		return false
	match knopf:
		MOUSE_BUTTON_LEFT:
			if art == "einfuegen":
				if runter:
					_einfuegen()
			elif runter:
				von = main.hover_tile
				_etage = main.world.etage(von)
			elif von != null:
				var r := rechteck()
				von = null
				_fertig(r)
			return true
		MOUSE_BUTTON_RIGHT:
			if runter:
				if von != null:
					von = null
				else:
					aus()
					Sfx.play("ui_close", 0.5)
			return true
	return false


## Tasten; wahr, wenn eine davon dem Planer galt
func taste(k: int, ev: InputEventKey) -> bool:
	var strg: bool = ev.ctrl_pressed or ev.meta_pressed
	if strg:
		match ev.keycode:
			KEY_Z:
				rueckgaengig() if not ev.shift_pressed else wiederholen()
				return true
			KEY_Y:
				wiederholen()
				return true
			KEY_C:
				beginne("kopieren")
				return true
			KEY_X:
				beginne("ausschneiden")
				return true
			KEY_V:
				if Plan.leer(ablage):
					main.ui.toast("Noch nichts kopiert – [Strg] + C und eine Fläche aufziehen", Color(1, 0.8, 0.5))
				else:
					nimm(ablage)
				return true
	if k == KEY_DELETE:
		var kr = main.world.hz.krater_bei(main.hover_tile) if not an() and main.world.building_at(main.hover_tile) == null else null
		if kr != null and not _zu_weit(Vector2(kr)):
			_krater_weg([kr])
		elif art == "abriss":
			aus()
		else:
			beginne("abriss")
		return true
	if not an():
		return false
	match k:
		KEY_R:
			if art == "einfuegen":
				plan = Plan.drehe(plan)
				if ev.shift_pressed:
					plan = Plan.drehe(Plan.drehe(plan))
				_sig = []
				Sfx.play("rotate", 0.7)
			return true
		KEY_1, KEY_2:
			if mit.has(art) and art != "aufruesten":
				umschalten(0 if k == KEY_1 else 1)
			return true
		KEY_4:
			if alle.has(art):
				alle[art] = not alle[art]
				_rand_sig = []
				Sfx.play("ui_click", 0.6)
			return true
		KEY_3:
			if art in ["kopieren", "ausschneiden"]:
				platten = not platten
				_rand_sig = []
				Sfx.play("ui_click", 0.6)
			return true
	return false


## Maschinen (0) oder Hallenteile (1) in der Fläche berücksichtigen
func umschalten(i: int) -> void:
	if not mit.has(art):
		return
	mit[art][i] = not mit[art][i]
	if not mit[art][0] and not mit[art][1]:
		mit[art][1 - i] = true
	_rand_sig = []
	Sfx.play("ui_click", 0.6)


# ---------------------------------------------------------------- Flächen
func _auswahl(r: Rect2i) -> Array:
	var w = main.world
	var m: Array = mit.get(art, [true, true])
	var nur: bool = not alle.get(art, true) and not w.bau.list.is_empty()
	var gs: Array = Plan.gebaeude_in(w, r, _etage if nur else -1) if m[0] else []
	var ts: Array = Plan.teile_in(w, r) if m[1] else []
	if nur:
		var y: float = w.et_y(w.oben(r.get_center(), _etage)) if _etage != 0 else w.height_at(Vector2(r.get_center()))
		ts = ts.filter(func(p): return float(p["z"]) > y - 0.6 and float(p["z"]) < y + 1.9)
	if not platten and not gs.is_empty() and art in ["kopieren", "ausschneiden"] and ts.all(func(p): return p.get("b", false) and Teile.get_teil(p["k"])["art"] == "platte"):
		ts = []                                   # nur Boden unter den Maschinen: bleibt liegen
	return [gs, ts]


func _zu_weit(p: Vector2) -> bool:
	return p.distance_to(main.player_pos / T) > WEIT


func _fertig(r: Rect2i) -> void:
	var w = main.world
	if _zu_weit(Vector2(r.get_center())):
		main.ui.toast("Zu weit entfernt – geh näher heran", Color(1, 0.6, 0.4))
		return
	var s := _auswahl(r)
	match art:
		"kopieren", "ausschneiden":
			var p := Plan.aus(w, s[0], s[1])
			if Plan.leer(p):
				main.ui.toast("In dieser Fläche steht nichts", Color(1, 0.8, 0.5))
				return
			if Plan.zahl(p) > Plan.MAX_TEILE:
				main.ui.toast("Zu viel auf einmal – höchstens %d Teile" % Plan.MAX_TEILE, Color(1, 0.6, 0.4))
				return
			ablage = p
			if art == "ausschneiden":
				_abreissen(s[0], s[1], r)
			nimm(p)
			main.ui.toast("%d Teile kopiert – Klick setzt sie ein, [R] dreht" % Plan.zahl(p), Color(0.7, 1.0, 0.8))
		"abriss":
			var n := _abreissen(s[0], s[1], r)
			var kr := _krater(r)
			if not kr.is_empty():
				_krater_weg(kr)
			if n > 0:
				main.ui.toast("%d Teile abgerissen – [Strg] + Z macht es rückgängig" % n, Color(0.8, 0.9, 1.0))
			elif kr.is_empty() and not alle["abriss"] and not Plan.gebaeude_in(w, r).is_empty():
				main.ui.toast("Auf diesem Stockwerk steht nichts – [4] nimmt alle Stockwerke", Color(1, 0.8, 0.5))
		"aufruesten":
			_aufruesten(s[0])


## Meteoritenfelder in der Fläche (sie liegen am Boden)
func _krater(r: Rect2i) -> Array:
	return main.world.hz.krater_in(r) if alle.get("abriss", true) or _etage == 0 else []


func _krater_weg(l: Array) -> void:
	Net.request("krater_weg", [l.map(func(m): return [m.x, m.y])])
	main.ui.toast("Meteoritenfeld weggeräumt" if l.size() == 1 else "%d Meteoritenfelder weggeräumt" % l.size(), Color(0.8, 0.9, 1.0))


func _abreissen(gs: Array, ts: Array, r: Rect2i) -> int:
	neue_gruppe()
	var w = main.world
	var n: int = gs.size() + ts.size()
	var l: Array = gs.map(func(b): return [b.pos.x, b.pos.y])
	for i in range(0, l.size(), PAKET):
		Net.request("weg_viele", [l.slice(i, i + PAKET)])
	var us: Array = ts.map(func(p): return int(p["u"]))
	us.sort()
	us.reverse()                                  # zuletzt Gebautes zuerst, Böden am Ende
	for i in range(0, us.size(), PAKET):
		Net.request("bau_weg", [us.slice(i, i + PAKET)])
	var g := []
	for p in w.geister:
		if r.intersects(Rect2i(w.unten(p), Data.building_size(w.geister[p][0], w.geister[p][1]))) and (alle.get(art, true) or w.etage(p) == _etage):
			g.append([p.x, p.y])
	if not g.is_empty():
		Net.request("geist_weg", [g])
		n += g.size()
	var gt := []
	for k in w.geister_t:
		var e: Array = w.geister_t[k]
		if r.has_point(Vector2i(int(e[3]), int(e[4]))):
			gt.append(k)
	if not gt.is_empty():
		Net.request("geist_t_weg", [gt])
		n += gt.size()
	if n > 0:
		Sfx.play("remove", 1.0, 0.1)
	return n


## Beste Stufe für ein Gebäude, die erforscht ist und im Inventar liegt ("" = keine)
func _bessere(type: String, inv: Dictionary) -> String:
	for l in reihen():
		var i: int = l.find(type)
		if i < 0:
			continue
		for j in range(l.size() - 1, i, -1):
			if main.world.is_unlocked(l[j]) and int(inv.get(l[j], 0)) > 0:
				return l[j]
	return ""


static func reihen() -> Array:
	return [Data.FLAT_BELTS, Data.TUNNELS, Data.SPLITTERS, Data.VERTICALS, Data.FURNACES] + REIHEN + Data.STUFEN


## Was würde das Aufrüsten der Fläche tun? [[Gebäude, neue Art], …]
func _aufruest_liste(gs: Array) -> Array:
	var inv: Dictionary = main.world.inventory.duplicate()
	var out := []
	for b in gs:
		var z := _bessere(b.type, inv)
		if z != "":
			inv[z] -= 1
			inv[b.type] = int(inv.get(b.type, 0)) + 1
			out.append([b, z])
	return out


func _aufruesten(gs: Array) -> void:
	var l := _aufruest_liste(gs)
	if l.is_empty():
		main.ui.toast("Nichts aufzurüsten – bessere Bänder, Greifarme oder Maschinen müssen erforscht und im Inventar sein", Color(1, 0.8, 0.5))
		return
	neue_gruppe()
	var a: Array = l.map(func(e): return [e[1], e[0].pos.x, e[0].pos.y, e[0].dir])
	for i in range(0, a.size(), PAKET):
		Net.request("viele", [a.slice(i, i + PAKET)])
	Sfx.play("place", 1.0, 0.08)
	main.ui.toast("%d Teile aufgerüstet" % l.size(), Color(0.7, 1.0, 0.8))


# ---------------------------------------------------------------- Einfügen
func _ecke() -> Vector2i:
	var o: Vector2i = main.hover_tile - Vector2i((int(plan["w"]) - 1) / 2, (int(plan["h"]) - 1) / 2)
	if main.view.fp:
		# in der Ich-Ansicht liegt der Plan hinter dem Fadenkreuz statt rund um die Figur
		var hin := Vector2(-sin(main.view.yaw), -cos(main.view.yaw))
		o += Vector2i((hin * Vector2(int(plan["w"]), int(plan["h"])) * 0.5).round())
	return o


## Prüft jedes Teil an der Stelle unter der Maus: baubar, fehlt im Inventar (wird Baugeist), steht schon, geht nicht
func _pruefe() -> Dictionary:
	var w = main.world
	var o := _ecke()
	var sig := [o, plan, w.rev_bau(), w.inventory.hash(), (main.player_pos / 128.0).round()]
	if sig == _sig:
		return _erg
	_sig = sig
	var out := {"o": o, "gut": [], "geist": [], "da": 0, "schlecht": [], "tgut": [], "tgeist": [], "tschlecht": [], "grund": "", "fehlt": {}, "kabel": []}
	var wo := []                                  # Bauplatz je Gebäude des Plans, null = geht nicht
	var inv: Dictionary = w.inventory.duplicate()
	var o0: Vector2i = w.unten(o)
	var r := Rect2i(o0, Vector2i(int(plan["w"]), int(plan["h"])))
	var weit := _zu_weit(Vector2(o0) + Vector2(int(plan["w"]), int(plan["h"])) * 0.5)
	# ---- Hallenteile
	var pads := {}
	var decken := {}                              # Kachel -> Höhen der Decken, die der Plan mitbringt
	var basis: float = w.et_y(o) if w.etage(o) != 0 else INF
	if not plan["t"].is_empty():
		var platten: bool = plan["t"].any(func(e): return int(e[8]) & 1 and Teile.get_teil(e[0])["art"] == "platte")
		var h := Plan.hoehe(w, r, 0.25 if platten else 0.0)
		basis = h
		for e in plan["t"]:
			var q: Array = e.duplicate()
			q[3] = int(e[3]) + o0.x
			q[4] = int(e[4]) + o0.y
			q[5] = snappedf(float(e[5]) + h, 0.001)
			var p := Bauwerk.unpack(q)
			if p.get("b", false):
				for t in Bauwerk.cells(p):
					pads[t] = true
			elif main.view.bv.ist_decke(p):
				for t in Bauwerk.cells(p):
					if not decken.has(t):
						decken[t] = []
					decken[t].append(Bauwerk.top_at(p, 0, 0))
			var why: String = "Zu weit entfernt" if weit else w.bau.check(p)
			if why == "Hier liegt schon eine Platte" and p.get("b", false):
				out["da"] += 1
				continue
			if why != "":
				if _steht(p):
					out["da"] += 1
				else:
					out["tschlecht"].append(p)
					if out["grund"] == "":
						out["grund"] = why
				continue
			var kost := Bauwerk.cost(p["k"])
			var ok := true
			for i in kost:
				ok = ok and int(inv.get(i, 0)) >= int(kost[i])
			if ok:
				for i in kost:
					inv[i] -= int(kost[i])
				out["tgut"].append(p)
			else:
				for i in kost:
					out["fehlt"][i] = int(out["fehlt"].get(i, 0)) + int(kost[i])
				out["tgeist"].append(p)
	# ---- Gebäude
	var turm := {}
	if basis == INF and plan["b"].any(func(e): return e.size() > 5):
		basis = Plan.hoehe(w, r)
	for e in plan["b"]:
		var p := Vector2i(int(e[1]), int(e[2])) + o0
		if e.size() > 5 or (plan["t"].is_empty() and w.etage(o) != 0):
			p = _streifen(p, basis + (float(e[5]) if e.size() > 5 else 0.0), decken)
		var type: String = e[0]
		var d := int(e[3])
		var hoch: int = turm.get(p, 0)
		var q := [type, p.x, p.y, d, e[4], hoch]
		wo.append(p)
		if type == "container":
			turm[p] = hoch + 1
		var ex = w.building_at(p)
		if ex != null and ex.pos == p and ex.type == type and (type != "container" or ex.ebenen() > hoch):
			out["da"] += 1
			continue
		var why := ""
		if weit:
			why = "Zu weit entfernt"
		elif hoch == 0 and w.upgradable(type, p, d) == null:
			why = _platz(type, p, d, pads, decken)
		if why == "" and not Data.is_belt(type) and Rect2(w.unten(p), Data.building_size(type, d)).grow(0.3).has_point(main.player_pos / T) and absf((w.stand_y(p, Vector2i.ONE)) - main.foot_y) < 1.3:
			why = "Die Spielfigur steht im Weg"
		if why != "":
			wo[-1] = null
			out["schlecht"].append(q)
			if out["grund"] == "":
				out["grund"] = why
		elif int(inv.get(type, 0)) > 0:
			inv[type] -= 1
			out["gut"].append(q)
		else:
			out["fehlt"][type] = int(out["fehlt"].get(type, 0)) + 1
			out["geist"].append(q)
	for k in plan.get("k", []):
		if wo[k[0]] != null and wo[k[1]] != null:
			var kk: Vector4i = w.Kabel.schl(wo[k[0]], wo[k[1]])
			if not w.kabel.has(kk):
				out["kabel"].append(_kl(kk))
	_erg = out
	main.view.gv.zeige_plan(out)
	return out


## Kachel t in dem Stockwerk, dessen Decke auf Höhe y liegt (im Plan oder schon gebaut)
func _streifen(t: Vector2i, y: float, decken: Dictionary) -> Vector2i:
	var w = main.world
	for h in decken.get(t, []):
		if absf(h - y) < 0.06:
			return w.oben(t, w.et_von(h))
	for p in w.bau.tiles.get(t, []):
		if main.view.bv.ist_decke(p) and absf(Bauwerk.top_at(p, 0, 0) - y) < 0.06:
			return w.oben(t, w.et_von(Bauwerk.top_at(p, 0, 0)))
	return w.oben(t, w.et_von(y))


## Bauplatz frei? Steht das Gebäude auf Platten, die der Plan selbst mitbringt, zählt der Boden darunter nicht
func _platz(type: String, p: Vector2i, d: int, pads: Dictionary, decken := {}) -> String:
	var w = main.world
	var fp: Array = w.footprint(type, p, d)
	if w.etage(p) != 0:
		var y: float = w.etage(p) * w.ET_STUFE - w.ET_NULL
		if decken.is_empty() or not fp.all(func(t): return decken.get(w.unten(t), []).any(func(h): return absf(h - y) < 0.06)):
			return w.can_place(type, p, d)
		if type in Data.NUR_BODEN:
			return "%s steht nur auf dem Boden" % Data.item_name(type)
		return "Platz belegt" if fp.any(func(t): return w.grid.has(t)) else ""
	if not fp.all(func(t): return pads.has(t)) or type in ["offshore_pump", "pumpjack"] or Data.is_drill(type):
		return w.can_place(type, p, d)
	for t in fp:
		if not w.is_charted(t):
			return "Unerforschtes Gebiet"
		if w.grid.has(t):
			return "Platz belegt"
	return ""


## Steht genau dieses Hallenteil schon da?
func _steht(p: Dictionary) -> bool:
	return finde_teil(p) >= 0


func finde_teil(p: Dictionary) -> int:
	var ps: Dictionary = main.world.bau.by_chunk.get(main.world.bau.chunk_of(p), {})
	for u in ps:
		var q: Dictionary = ps[u]
		if q["k"] == p["k"] and q["x"] == p["x"] and q["y"] == p["y"] and q["r"] == p["r"] and absf(float(q["z"]) - float(p["z"])) < 0.03:
			return int(u)
	return -1


func _einfuegen() -> void:
	_sig = []
	var e := _pruefe()
	var n: int = e["gut"].size() + e["tgut"].size()
	var g: int = e["geist"].size() + e["tgeist"].size()
	if n + g == 0:
		main.ui.toast(e["grund"] if e["grund"] != "" else "Steht hier schon alles", Color(1, 0.6, 0.4))
		Sfx.play("error", 0.7, 0.0, 0.25)
		return
	neue_gruppe()
	setze(e["gut"], e["tgut"], e["geist"], e["tgeist"])
	kabel_legen(e["kabel"])
	Sfx.play("place", 1.0, 0.08)
	if n > 6:
		Sfx.play("deliver", 0.6)
	var s := "%d Teile gebaut" % n
	if g > 0:
		s += " · %d vorgemerkt, weil Material fehlt" % g
	var x: int = e["schlecht"].size() + e["tschlecht"].size()
	if x > 0:
		s += " · %d nicht möglich: %s" % [x, e["grund"]]
	main.ui.toast(s, Color(0.7, 1.0, 0.8) if x == 0 else Color(1, 0.85, 0.5))
	_sig = []


## Bauen und Vormerken in Paketen: erst die Halle, dann die Maschinen
func setze(gs: Array, ts: Array, geist_g := [], geist_t := []) -> void:
	for i in range(0, ts.size(), PAKET):
		Net.request("bau", [ts.slice(i, i + PAKET).map(func(p): return Bauwerk.pack(p))])
	for i in range(0, gs.size(), PAKET):
		Net.request("viele", [gs.slice(i, i + PAKET).map(func(q): return q.slice(0, 5))])
	for i in range(0, geist_t.size(), PAKET):
		Net.request("geist_t", [geist_t.slice(i, i + PAKET).map(func(p): return Bauwerk.pack(p))])
	for i in range(0, geist_g.size(), PAKET):
		Net.request("geist", [geist_g.slice(i, i + PAKET).map(func(q): return q.slice(0, 5))])


# ---------------------------------------------------------------- Einstellungen übertragen
## Rezept, Filter und Ähnliches eines Gebäudes merken
func merke_stil(b, ebene := -1) -> void:
	var s: Dictionary = b.einstellung_ebene(ebene if ebene >= 0 else main.view.ziel_ebene) if b.type == "container" else b.einstellung()
	if s.is_empty():
		main.ui.toast("%s hat keine Einstellungen zum Übertragen" % Data.item_name(b.type), Color(1, 0.8, 0.5))
		return
	stil = {"type": b.type, "s": s}
	main.ui.toast("Einstellungen gemerkt: %s – [Umschalt] + Linksklick überträgt sie" % b.einstellung_text(s), Color(0.7, 1.0, 0.8))
	Sfx.play("ui_click", 0.8)


func gib_stil(b, leise := false, ebene := -1) -> bool:
	if stil.is_empty() or b == null:
		return false
	if not b.nimmt_einstellung(stil["type"], stil["s"]) or (b.type != "container" and b.einstellung() == stil["s"]):
		if not leise and b.einstellung() != stil["s"]:
			main.ui.toast("Passt nicht zu: %s" % Data.item_name(b.type), Color(1, 0.8, 0.5))
		return false
	Net.request("stil", [b.pos.x, b.pos.y, stil["type"], stil["s"].merged({"l": ebene if ebene >= 0 else main.view.ziel_ebene}, true) if b.type == "container" else stil["s"]])
	Sfx.play("place", 0.6, 0.1)
	return true


# ---------------------------------------------------------------- Rückgängig
func neue_gruppe() -> void:
	_gruppe += 1


## Kabel als Liste für Net.request
static func _kl(k: Vector4i) -> Array:
	return [k.x, k.y, k.z, k.w]


## Kabel verlegen; was nicht geht oder nicht bezahlt werden kann, wird vorgemerkt
func kabel_legen(l: Array) -> void:
	if l.is_empty():
		return
	for i in range(0, l.size(), PAKET):
		var a := l.slice(i, i + PAKET)
		Net.request("kabel", [a, mini(main.world.inv_count("copper_cable"), a.size() * 20), 1])


## Wird von Net.request vor jeder eigenen Aktion gerufen
func vorher(a: String, p: Array) -> void:
	if _still:
		return
	var w = main.world
	match a:
		"place":
			_platziert(p)
		"viele":
			for e in p[0]:
				_platziert(e)
		"remove":
			_entfernt(w.building_at(Vector2i(p[0], p[1])), false)
		"weg_viele":
			for e in p[0]:
				_entfernt(w.building_at(Vector2i(e[0], e[1])), true)
		"bau":
			for e in p[0]:
				_dazu(["teil_neu", e.duplicate()])
		"geist":
			for e in p[0]:
				_dazu(["geist_neu", e[0], e[1], e[2], e[3], e[4] if e.size() > 4 else {}])
		"geist_t":
			for e in p[0]:
				_dazu(["teil_geist", e.duplicate()])
		"kabel":
			for e in p[0]:
				_dazu(["kabel_neu", e.duplicate()])
		"kabel_weg":
			for e in p[0]:
				if w.kabel.has(Vector4i(e[0], e[1], e[2], e[3])):
					_dazu(["kabel_weg", e.duplicate()])
		"bau_weg":
			for u in p[0]:
				if w.bau.list.has(int(u)) and w.bau.removable(w.bau.list[int(u)]) == "":
					_dazu(["teil_weg", Bauwerk.pack(w.bau.list[int(u)])])
		"orient":
			var b = w.building_at(Vector2i(p[0], p[1]))
			if b != null and b.dir != int(p[2]):
				_dazu(["dreh", b.pos.x, b.pos.y, b.dir, int(p[2])])
		"stil", "recipe":
			var b = w.building_at(Vector2i(p[0], p[1]))
			if b != null and not _stand(b).is_empty():
				# mehrere Klicks kurz hintereinander am selben Gebäude sind ein Schritt
				var jetzt := Time.get_ticks_msec()
				var gleich: bool = _stil_b == b and jetzt - _stil_t < 1500 and not _schritte.is_empty() and _schritte[-1]["l"][-1][0] == "stil"
				_stil_b = b
				_stil_t = jetzt
				if not gleich:
					_dazu(["stil", b.pos.x, b.pos.y, b.type, _stil_stand(b, p[3] if p.size() > 3 and p[3] is Dictionary else {})])


func _platziert(e: Array) -> void:
	var w = main.world
	var p := Vector2i(e[1], e[2])
	var b = w.building_at(p)
	if b != null and b.type == e[0] and Data.is_flat_belt(b.type):
		if b.dir != int(e[3]):
			_dazu(["dreh", p.x, p.y, b.dir, int(e[3])])
	elif w.upgradable(e[0], p, int(e[3])) != null:
		_dazu(["auf", b.type, e[0], p.x, p.y, b.dir])
	else:
		_dazu(["neu", e[0], p.x, p.y])


func _entfernt(b, ganz: bool) -> void:
	if b == null or b.type in Data.UNANTASTBAR:
		return
	if b.type == "container":
		for l in range(b.ebenen()) if ganz else [b.ebenen() - 1]:
			_dazu(["weg", b.type, b.pos_heute().x, b.pos_heute().y, b.aus_dir(l), b.einstellung_ebene(l)])
		return
	for k in main.world.kabel_an.get(b.pos, []):
		_dazu(["kabel_weg", _kl(k)])
	_dazu(["weg", b.type, b.pos_heute().x, b.pos_heute().y, b.dir, b.alles_einstellung()])


var _stil_b = null
var _stil_t := 0


## jetzige Einstellungen, bei Containern die der Ebene, um die es in d geht
func _stil_stand(b, d: Dictionary) -> Dictionary:
	if b.type != "container":
		return _stand(b)
	var l := int(d.get("l", 0))
	return (b.einstellung_ebene(l) if not b.einstellung_ebene(l).is_empty() else b.ohne_einstellung()).merged({"l": l})


func _stand(b) -> Dictionary:
	var s: Dictionary = b.einstellung()
	s = s if not s.is_empty() else b.ohne_einstellung()
	if b.steuerbar():
		s = s.merged({"_sk": b.sk, "_so": b.so, "_sw": b.sw})
	return s if b.strom_regler().is_empty() else s.merged({"_l": int(b.leiter)})


func _dazu(e: Array) -> void:
	if _schritte.is_empty() or _schritte[-1]["g"] != _gruppe:
		_schritte.append({"g": _gruppe, "l": []})
		if _schritte.size() > SCHRITTE:
			_schritte.pop_front()
	_schritte[-1]["l"].append(e)
	_wieder = []


func vergiss() -> void:
	_schritte = []
	_wieder = []
	stil = {}
	aus()


func rueckgaengig() -> void:
	_zurueck(_schritte, _wieder, "Rückgängig")


func wiederholen() -> void:
	_zurueck(_wieder, _schritte, "Wiederholt")


func _zurueck(aus_l: Array, nach: Array, wort: String) -> void:
	if aus_l.is_empty():
		main.ui.toast("Nichts zum Rückgängigmachen" if wort == "Rückgängig" else "Nichts zum Wiederholen", Color(1, 0.8, 0.5))
		return
	var s: Dictionary = aus_l[-1]
	var w = main.world
	for e in s["l"]:
		var o: Vector2 = Vector2(w.unten(Vector2i(e[1][0], e[1][1]))) if e[0].begins_with("kabel") else Vector2(e[1][3], e[1][4]) if e[0].begins_with("teil") else Vector2(w.unten(Vector2i(e[3], e[4]) if e[0] == "auf" else Vector2i(e[2], e[3]) if e[0] in ["neu", "weg", "geist_neu"] else Vector2i(e[1], e[2])))
		if _zu_weit(o):
			main.ui.toast("Zu weit entfernt – geh näher heran", Color(1, 0.6, 0.4))
			return
	aus_l.pop_back()
	neue_gruppe()
	var g := {"g": _gruppe, "l": []}
	var weg := []
	var tweg := []
	var bauen := []
	var tbauen := []
	var auf := []
	var kabel := {}
	var kweg := {}
	_still = true
	var l: Array = s["l"].duplicate()
	l.reverse()
	for e in l:
		match e[0]:
			"kabel_neu":
				kweg[e[1]] = true
				g["l"].append(["kabel_weg", e[1]])
			"kabel_weg":
				kabel[e[1]] = true
				g["l"].append(["kabel_neu", e[1]])
			"neu":
				var b = w.building_at(Vector2i(e[2], e[3]))
				if b != null and b.type == e[1] and b.pos == Vector2i(e[2], e[3]):
					for k in w.kabel_an.get(b.pos, []):
						if not kweg.has(_kl(k)):
							kweg[_kl(k)] = true
							g["l"].append(["kabel_weg", _kl(k)])
					weg.append([e[2], e[3]])
					g["l"].append(["weg", e[1], e[2], e[3], b.aus_dir(b.ebenen() - 1) if b.type == "container" else b.dir, b.einstellung_ebene(b.ebenen() - 1) if b.type == "container" else b.alles_einstellung()])
			"weg":
				bauen.append([e[1], e[2], e[3], e[4], e[5], 0])
				g["l"].append(["neu", e[1], e[2], e[3]])
			"auf":
				var b = w.building_at(Vector2i(e[3], e[4]))
				if b != null and b.type == e[2]:
					auf.append([e[1], e[3], e[4], e[5]])
					g["l"].append(["auf", e[2], e[1], e[3], e[4], e[5]])
			"dreh":
				Net.request("orient", [e[1], e[2], e[3]])
				g["l"].append(["dreh", e[1], e[2], e[4], e[3]])
			"stil":
				var b = w.building_at(Vector2i(e[1], e[2]))
				if b != null:
					g["l"].append(["stil", e[1], e[2], b.type, _stil_stand(b, e[4])])
					Net.request("stil", [e[1], e[2], e[3], e[4]])
			"geist_neu":
				# schon gebaut? Dann verschwindet das Gebäude selbst
				var gb = w.building_at(Vector2i(e[2], e[3]))
				if w.geister.has(Vector2i(e[2], e[3])):
					Net.request("geist_weg", [[[e[2], e[3]]]])
				elif gb != null and gb.type == e[1] and gb.pos == Vector2i(e[2], e[3]):
					weg.append([e[2], e[3]])
				g["l"].append(["weg", e[1], e[2], e[3], e[4], e[5]])
			"teil_geist":
				var gu := finde_teil(Bauwerk.unpack(e[1]))
				if w.geister_t.has(w.geist_schl(e[1])):
					Net.request("geist_t_weg", [[w.geist_schl(e[1])]])
				elif gu >= 0:
					tweg.append(gu)
				g["l"].append(["teil_weg", e[1]])
			"teil_neu":
				var u := finde_teil(Bauwerk.unpack(e[1]))
				if u >= 0:
					tweg.append(u)
					g["l"].append(["teil_weg", e[1]])
			"teil_weg":
				tbauen.append(Bauwerk.unpack(e[1]))
				g["l"].append(["teil_neu", e[1]])
	if not kweg.is_empty():
		Net.request("kabel_weg", [kweg.keys()])
	for i in range(0, auf.size(), PAKET):
		Net.request("viele", [auf.slice(i, i + PAKET)])
	for i in range(0, weg.size(), PAKET):
		Net.request("weg_einzeln", [weg.slice(i, i + PAKET)])
	for i in range(0, tweg.size(), PAKET):
		Net.request("bau_weg", [tweg.slice(i, i + PAKET)])
	bauen.reverse()                               # Containerstapel wieder von unten nach oben
	# was dafür im Inventar fehlt, wird vorgemerkt
	var inv: Dictionary = w.inventory.duplicate()
	var tg := []
	var tgeist := []
	for p in tbauen:
		var kost := Bauwerk.cost(p["k"])
		var ok := true
		for i in kost:
			ok = ok and int(inv.get(i, 0)) >= int(kost[i])
		for i in kost if ok else {}:
			inv[i] -= int(kost[i])
		(tg if ok else tgeist).append(p)
	var bg := []
	var bgeist := []
	for e in bauen:
		var ok: bool = int(inv.get(e[0], 0)) > 0
		if ok:
			inv[e[0]] -= 1
		(bg if ok else bgeist).append(e)
	setze(bg, tg, bgeist, tgeist)
	kabel_legen(kabel.keys())
	_still = false
	g["l"].reverse()
	nach.append(g)
	main.ui.toast("%s: %d %s" % [wort, s["l"].size(), "Teil" if s["l"].size() == 1 else "Teile"], Color(0.75, 0.9, 1.0))
	Sfx.play("rotate", 0.8)


# ---------------------------------------------------------------- Baugeister
func geist_an(t: Vector2i) -> Variant:
	var w = main.world
	for p in w.geister:
		if Rect2i(p, Data.building_size(w.geister[p][0], w.geister[p][1])).has_point(t):
			return p
	return null


## Vorgemerktes in Reichweite bauen, sobald das Material da ist
func _geister_bauen() -> void:
	var w = main.world
	if not auto_bau or (w.geister.is_empty() and w.geister_t.is_empty() and w.kabel_g.is_empty()):
		return
	var me: Vector2 = main.player_pos / T
	var weit: float = main.BUILD_REACH + main.reach_bonus()
	var tl := []
	for k in w.geister_t:
		var e: Array = w.geister_t[k]
		var p := Bauwerk.unpack(e)
		if Bauwerk.center_of(p).distance_to(me) > weit + 4.0:
			continue
		var kost := Bauwerk.cost(p["k"])
		if kost.keys().all(func(i): return w.inv_count(i) >= int(kost[i])) and w.bau.check(p) == "":
			tl.append(p)
			break
	if not tl.is_empty():
		_still = true
		Net.request("bau", [tl.map(func(p): return Bauwerk.pack(p))])
		_still = false
		Sfx.play("place", 0.6, 0.12, 0.05)
		return
	for k: Vector4i in w.kabel_g:
		var ka = w.Kabel.an_platz(w, w.Kabel.von(k))
		if ka == null or (ka.center_px() / T).distance_to(me) > weit + 12.0 or w.Kabel.fehler(w, w.Kabel.von(k), w.Kabel.nach(k)) != "":
			continue
		var kn: int = w.Kabel.kosten_von(w, k)
		if w.inv_count("copper_cable") >= kn:
			_still = true
			Net.request("kabel", [[_kl(k)], kn])
			_still = false
			Sfx.play("place", 0.5, 0.12, 0.05)
			return
	var best: Variant = null
	var bd := INF
	for p in w.geister:
		var e: Array = w.geister[p]
		if w.inv_count(e[0]) <= 0:
			continue
		var m := Vector2(w.unten(p)) + Vector2(Data.building_size(e[0], e[1])) * 0.5
		var d := m.distance_to(me)
		if d < bd and d <= weit + 2.0 and main.placement_error(e[0], p, e[1]) == "":
			bd = d
			best = p
	if best != null:
		var e: Array = w.geister[best]
		_still = true
		Net.request("place", [e[0], best.x, best.y, e[1], e[2]])
		_still = false
		Sfx.play("place", 0.6, 0.12, 0.05)


# ---------------------------------------------------------------- je Bild
func update(dt: float) -> void:
	_bau_t -= dt
	if _bau_t <= 0.0:
		_bau_t = 0.12
		_geister_bauen()
	if art == "einfuegen":
		_pruefe()


func zeichne() -> void:
	if not an() or art == "einfuegen":
		return
	var v = main.view
	var r := rechteck()
	var f: Color = {"kopieren": Color(0.35, 0.8, 1.0), "ausschneiden": Color(1.0, 0.75, 0.3), "abriss": Color(1.0, 0.3, 0.22), "aufruesten": Color(0.4, 1.0, 0.5)}[art]
	var feld := Rect2(Vector2(r.position) * T, Vector2(r.size) * T)
	v.ov_y = main.world.et_y(main.world.oben(r.position, _etage)) if _etage != 0 else INF
	v.ov_frame(feld, Color(f, 0.95), 0.10)
	v.ov_rect(feld, Color(f, 0.10), 0.03)
	v.ov_y = INF
	var sig := [r, _etage, alle.get(art), art, mit.get(art), main.world.rev_bau(), main.world.inventory.hash() if art == "aufruesten" else 0]
	if sig != _rand_sig:
		_rand_sig = sig
		var s := _auswahl(r)
		var gs: Array = s[0] if art != "aufruesten" else _aufruest_liste(s[0]).map(func(e): return e[0])
		_rand = [gs.slice(0, 220), gs.size(), s[1].size(), _zaehle(s[0], art == "aufruesten")]
		v.bv.geist_anfang()
		if not s[1].is_empty() and s[1].size() <= 600:
			v.bv.geist(s[1], Color(f, 0.35), 1.01)
		v.bv.geist_ende()
	for q in _rand[0]:
		if not q.oben() or not v.verdeckt(q):
			v.ov_geb(q, -2, Color(f, 0.8), 0.05)
	if art == "abriss":
		for m in _krater(r):
			for q in main.world.hz.krater[m]["f"]:
				v.ov_rect(Rect2(Vector2(q) * T, Vector2(T, T)), Color(f, 0.35), 0.05)


func _zaehle(gs: Array, auf: bool) -> String:
	if auf:
		var d := {}
		for e in _aufruest_liste(gs):
			d[e[1]] = int(d.get(e[1], 0)) + 1
		return "\n".join(d.keys().map(func(k): return "%d × %s" % [d[k], Data.item_name(k)]))
	return ""


## Hinweis an der Maus
func text() -> String:
	var s: String = NAMEN[art]
	if art == "einfuegen":
		var e := _erg
		if e.is_empty():
			return s
		if str(plan.get("n", "")) != "":
			s = plan["n"]
		s += "\n%d Teile baubar" % (e["gut"].size() + e["tgut"].size())
		if e["da"] > 0:
			s += " · %d stehen schon" % e["da"]
		if not e["kabel"].is_empty():
			s += " · %d Stromkabel" % e["kabel"].size()
		if not e["fehlt"].is_empty():
			var f := []
			for k in e["fehlt"]:
				f.append("%d × %s" % [e["fehlt"][k], Data.item_name(k)])
				if f.size() >= 6:
					f.append("…")
					break
			s += "\nWird vorgemerkt, es fehlt: " + ", ".join(f)
		if e["schlecht"].size() + e["tschlecht"].size() > 0:
			s += "\n%d gehen nicht: %s" % [e["schlecht"].size() + e["tschlecht"].size(), e["grund"]]
		if not Eingabe.pad:
			s += "\nKlick setzen   [R] drehen   [Esc] fertig"
		return s
	if von == null:
		s += "\nEcke anklicken und mit gedrückter Taste aufziehen"
	elif not _rand.is_empty():
		s += "\n%d × %d Felder · %d Maschinen%s" % [rechteck().size.x, rechteck().size.y, _rand[1], " · %d Hallenteile" % _rand[2] if _rand[2] > 0 else ""]
		if _rand[3] != "":
			s += "\n" + _rand[3]
		var kn: int = _krater(rechteck()).size() if art == "abriss" else 0
		if kn > 0:
			s += "\n%d Meteoritenfeld%s" % [kn, "er" if kn > 1 else ""]
	if mit.has(art) and art != "aufruesten":
		s += "\n[1] Maschinen %s   [2] Hallenteile %s" % ["✔" if mit[art][0] else "–", "✔" if mit[art][1] else "–"]
		if art != "abriss" and mit[art][1]:
			s += "   [3] Boden unter Maschinen %s" % ("✔" if platten else "–")
	if alle.has(art) and not main.world.bau.list.is_empty():
		s += "\n[4] %s" % ("Alle Stockwerke" if alle[art] else "Nur dieses Stockwerk")
	return s

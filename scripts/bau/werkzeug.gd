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
	var s: Vector2 = v.get_viewport().get_visible_rect().size * 0.5 if v.fp else v.get_viewport().get_mouse_position()
	return [v.cam.project_ray_origin(s) - v.position, v.cam.project_ray_normal(s)]


func zeigen() -> Dictionary:
	var s := strahl()
	return main.view.bv.pick(s[0], s[1], 90.0 if not main.view.fp else WEIT)


## Punkt, auf den gezielt wird: {"p": Vector2, "y": Höhe der Fläche}
func _punkt() -> Dictionary:
	var w = main.world
	var s := strahl()
	var ro: Vector3 = s[0]
	var rd: Vector3 = s[1]
	var h := zeigen()
	ziel_teil = h.get("p", {})
	if main.view.fp:
		var g: Vector2 = main.view.fp_hit()
		var gd := Vector2(ro.x, ro.z).distance_to(g) / maxf(Vector2(rd.x, rd.z).length(), 0.05)
		if not h.is_empty() and float(h["d"]) < gd + 0.4:
			var at: Vector3 = h["at"] - rd * 0.05
			return {"p": Vector2(at.x, at.z), "y": at.y}
		return {"p": g, "y": w.height_at(g)}
	# von oben: auf der Ebene, auf der die Figur steht
	var fy: float = main.foot_y
	var gp: Vector2 = main.view.ground_ray(ro, rd)
	if fy > w.height_at(main.player_pos / T) + 0.8 and rd.y < -0.01:
		var q := ro + rd * ((fy - ro.y) / rd.y)
		if w.bau.surf(q.x, q.z, fy) > fy - 0.8:
			return {"p": Vector2(q.x, q.z), "y": fy}
	return {"p": gp, "y": w.height_at(gp)}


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
	var ueber: bool = v.get_viewport().gui_get_hovered_control() != null and not v.fp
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
		v.bv.geist_ende()
		return
	if ueber and not _zieht:
		_sig = []
		v.bv.geist_ende()
		return
	var d := Teile.get_teil(k)
	v.bv.nur_zu = (d.get("dach", false) or d.get("aufsatz", false) or d["art"] == "halle") and not v.fp
	var z := _punkt()
	var frei := Input.is_key_pressed(KEY_SHIFT)
	# nur neu rechnen, wenn sich etwas geändert hat
	_inv_t -= dt
	if _inv_t <= 0.0:
		_inv_t = 0.4
		_inv_h = main.world.inventory.hash()
	var sig := [k, (z["p"] * 5.0).round(), roundf(float(z["y"]) * 5.0), r, lift, c, werk.hash(), text, _zieht, not _start.is_empty(), frei, bau.rev, _inv_h, (main.player_pos / 64.0).round(), Input.is_key_pressed(KEY_CTRL)]
	if sig == _sig:
		plan = _alt[0]
		fehler = _alt[1]
		hinweis = _alt[2]
		v.bv._g_n = _alt[3]
		v.bv.geist_ende()
		return
	_sig = sig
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
	var h: float = float(p["z"]) - main.world.terrain_at(Vector2i(Bauwerk.center_of(p).floor()))
	var out := ["%d Teile" % plan.size()] if plan.size() > 1 else []
	out.append("Höhe %s%.1f m" % ["+" if h >= 0.0 else "–", absf(h) * 2.0])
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
	var o := _raster(z["p"], s, frei)
	var p0: Dictionary
	if not _start.is_empty() and _zieht and _start["k"] == k:
		p0 = _start
	else:
		p0 = _teil(o)
		_hoehe(p0, d, z)
		if d["art"] == "schraeg" and s == Vector2i(4, 4) and not r_fest and not frei and not _zieht:
			p0 = _ausrichten(p0, d, z)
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
	var out := []
	for j in absi(dy) + 1:
		for i in absi(dx) + 1:
			if out.size() >= MAX:
				break
			var q := p0.duplicate()
			q["x"] = a.x + i * step.x * signi(dx)
			q["y"] = a.y + j * step.y * signi(dy)
			if d["art"] == "schraeg" and str(d.get("form", "")) == "":
				# Schrägen setzen sich nach oben fort
				var hang: Vector2i = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)][r]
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


## Rampe dicht über dem Gelände: wird bis zum Boden unterfüttert und trägt Bänder
func _damm(p: Dictionary, d: Dictionary) -> bool:
	var m := Bauwerk.center_of(p)
	return d["bau"] == "rampe" and lift == 0 and not main.world.bau.pad.has(Vector2i(m.floor())) and float(p["z"]) < main.world.terrain_height(m) + 2.6


## Dachstücke und Rampen von allein so drehen, dass sie an Nachbarn und Wände anschließen
func _ausrichten(p0: Dictionary, d: Dictionary, z: Dictionary) -> Dictionary:
	var best := p0
	var wert := _passt(p0) + 0.5           # nur drehen, wenn es wirklich besser passt
	var r0 := r
	var rb := r
	for i in range(1, 4):
		r = (r0 + i) % 4
		var q := p0.duplicate()
		q.erase("b")
		q["r"] = r
		_hoehe(q, d, z)
		var n := _passt(q)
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
	if d["art"] == "platte" and am_boden and not d.get("dach", false):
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
	var y_mind := maxf(unten + 0.9, float(z["y"]) + 0.9 if main.foot_y > unten + 0.9 else -INF)
	var gut := {}
	for seite in 4:
		var u: float = [0.5, 1.0, 0.5, 0.0][seite]
		var v: float = [0.0, 0.5, 1.0, 0.5][seite]
		var rel := float(d["steig"]) * Bauwerk.slope_f(d.get("form", ""), u, v)
		var g: Vector2i = d["g"]
		var lok := Vector2((u - 0.5) * g.x, (0.5 - v) * g.y)
		var rand := mitte + lok.rotated(r * PI * 0.5)
		var aus := (lok.normalized() * 0.3).rotated(r * PI * 0.5)
		# Nachbardach oder -decke
		for q in bau.tiles.get(Vector2i((rand + aus).floor()), []):
			var dq := Teile.get_teil(q["k"])
			if not dq["art"] in ["platte", "schraeg"] or dq.get("aufsatz", false) or q.get("b", false):
				continue
			if bool(dq.get("dach", false)) != bool(d.get("dach", false)):
				continue
			var hq := Bauwerk.top_at(q, rand.x + aus.x * 0.05, rand.y + aus.y * 0.05) - (Teile.DACH if dq.get("dach", false) else 0.0)
			_stimme(gut, hq - rel, 3, y_mind)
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
			_stimme(gut, float(q["z"]) + Bauwerk._edge_top(dq, sx) - rel, 2 if rel == 0.0 or dq["bau"] == "giebel" else 1, y_mind)
	for t in zellen:
		for q in bau.tiles.get(t, []):
			var dq := Teile.get_teil(q["k"])
			if dq["art"] == "pfosten" and not dq.get("haengt", false) and dq["bau"] == "saeule":
				_stimme(gut, float(q["z"]) + Bauwerk.height(q), 2, y_mind)
	var hs := gut.keys()
	hs.sort_custom(func(a, b): return a < b if gut[a] == gut[b] or not d.get("dach", false) else gut[a] > gut[b])
	var y := unten + Teile.STOCK
	for h in hs:
		var q := p.duplicate()
		q["z"] = h
		if bau.check(q) == "":
			y = h
			break
	p["z"] = y + lift * Teile.STOCK


static func _stimme(gut: Dictionary, h: float, wert: int, mind: float) -> void:
	h = snappedf(h, 0.01)
	if h >= mind:
		gut[h] = maxi(gut.get(h, 0), wert)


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
	var w = main.world
	var a: Variant = null
	if not frei:
		a = _anker(p, 3)
	var o: Vector2i
	var ax: int
	var aussen: int                       # Drehung, deren Außenseite von der Platte wegzeigt
	if a != null:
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
	elif giebel and Input.is_key_pressed(KEY_CTRL):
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
	q["z"] = _kante_z(q, d, float(z["y"]))
	return [q]


func _kante_z(q: Dictionary, d: Dictionary, y: float) -> float:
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
	var o := _raster(p, Vector2i(4, 4), Input.is_key_pressed(KEY_SHIFT))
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

extends Node
## Fenster und Menüs mit dem Controller: Steuerkreuz und linker Stick springen von Bedienelement zu Bedienelement.
## Dafür muss ein Fenster nichts Besonderes können – gesucht wird unter allem, was gerade sichtbar und anklickbar ist.
##
## Zusatzangaben an Controls (set_meta):
##   pad_reiter  Name einer Reiterleiste, LB/RB schalten darin um
##   pad_hud     gehört zur ständigen Anzeige, wird beim Öffnen eines Fensters nicht zuerst gewählt
##   pad_klick   anklickbar, obwohl kein Knopf
##   pad_item    Gegenstand, den Y in die Schnellleiste legt
##   pad_platz   Nummer des Platzes in der Schnellleiste

const ZU := ["✕", "×", "X", "x"]
const ZURUECK := ["Zurück", "Abbrechen", "Schließen", "Zum Spiel", "Fertig"]

var e
var ziel: Control = null
var rahmen := Rect2()              # Lage des gewählten Elements (Oberfläche)
var liste := []                    # [{c, r, i, roll, hud}]
var karte := false                 # große Karte: Stick-Cursor
var zeiger := Vector2(-1, -1)      # Stick-Cursor auf der Karte
var _seite := false                # auf der Karte: Seitenleiste statt Karte
var _an := false
var _neu := 0.0
var _wdh := 0.0
var _richt := Vector2i.ZERO
var _gedrueckt := Vector2(-1, -1)
var _hin := Vector2(-1, -1)
var _fokus_alt: Control = null
var _ui_alt := {}


## Fensterbedienung verlassen
func weg() -> void:
	if not _an:
		return
	_an = false
	ziel = null
	karte = false
	liste = []
	_ui_alt = {}
	_hin = Vector2(-1, -1)
	if _gedrueckt.x >= 0.0:
		e.maus(_gedrueckt, MOUSE_BUTTON_LEFT, false)
		_gedrueckt = Vector2(-1, -1)


func _ui():
	return e.spiel.ui if e.spiel != null and is_instance_valid(e.spiel.main) else null


# ---------------------------------------------------------------- sammeln
func sammle() -> void:
	liste = []
	var decken := []
	var stapel := [[get_tree().root, 0, null, false, Rect2(-1e6, -1e6, 2e6, 2e6)]]
	var n := 0
	var alle := []
	# Reihenfolge wie gezeichnet: Ebene, dann Baum
	while not stapel.is_empty():
		var s: Array = stapel.pop_back()
		var k: Node = s[0]
		var ebene: int = s[1]
		var roll = s[2]
		var hud: bool = s[3]
		var feld: Rect2 = s[4]
		if k is CanvasLayer:
			if not k.visible or k == e.anzeige or k == e.tastatur:
				continue
			ebene = k.layer
		elif k is Window and k != get_tree().root:
			continue
		elif k is Node3D or k is SubViewport or k is AudioStreamPlayer:
			continue
		elif k is CanvasItem and not k.visible:
			continue
		if k is Control:
			n += 1
			hud = hud or k.has_meta("pad_hud")
			var r: Rect2 = k.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, k.size)
			var idx: int = ebene * 1000000 + n
			if k.mouse_filter != Control.MOUSE_FILTER_IGNORE and k.modulate.a > 0.05:
				if waehlbar(k):
					alle.append({"c": k, "r": r, "i": idx, "roll": roll, "hud": hud, "feld": feld})
				elif k.mouse_filter == Control.MOUSE_FILTER_STOP and r.size.x > 60 and r.size.y > 30 and not k is ScrollBar:
					decken.append([idx, r, k])
			if k is ScrollContainer:
				roll = k
				feld = feld.intersection(r)
			elif k.clip_contents:
				feld = feld.intersection(r)
		var kinder := k.get_children()
		for i in range(kinder.size() - 1, -1, -1):
			stapel.append([kinder[i], ebene, roll, hud, feld])
	for a in alle:
		var r: Rect2 = a["r"]
		if a["roll"] == null and not a["feld"].intersects(r):
			continue
		var m: Vector2 = r.get_center()
		var sichtbar: bool = a["feld"].has_point(m)
		a["da"] = sichtbar
		if sichtbar:
			var zu := false
			for d in decken:
				if d[0] > a["i"] and d[1].has_point(m) and not a["c"].is_ancestor_of(d[2]):
					zu = true
					break
			if zu:
				continue
		elif a["roll"] == null:
			continue
		else:
			# weggerollt: zählt nur, wenn die Liste selbst frei liegt
			var mm: Vector2 = a["feld"].get_center()
			var zu2 := false
			for d in decken:
				if d[0] > a["i"] and d[1].has_point(mm):
					zu2 = true
					break
			if zu2:
				continue
		liste.append(a)


static func waehlbar(k: Control) -> bool:
	if k is BaseButton:
		return not k.disabled or k.tooltip_text != ""
	if k is Slider:
		return k.editable
	if k is LineEdit or k is TextEdit:
		return k.editable
	return k.has_meta("pad_klick")


## Elemente, die seit dem letzten Sammeln gelöscht wurden (etwa die Felder eines aufgefrischten Inventars), fallen weg
func _gueltig() -> void:
	if not liste.all(func(a): return is_instance_valid(a["c"])):
		liste = liste.filter(func(a): return is_instance_valid(a["c"]))


func _eintrag(c: Control) -> Dictionary:
	_gueltig()
	for a in liste:
		if a["c"] == c:
			return a
	return {}


## bester Startpunkt in einem neuen Fenster
func _start() -> void:
	var f := get_viewport().gui_get_focus_owner()
	if f != null and not _eintrag(f).is_empty() and (f is LineEdit or f is TextEdit):
		_setze(f)
		return
	var best := {}
	var bw := INF
	for a in liste:
		var c: Control = a["c"]
		if not a["da"]:
			continue
		var w: float = a["r"].position.y + a["r"].position.x * 0.25 - (a["i"] % 1000000) * 0.02
		if a["hud"]:
			w += 1e6
		if c is BaseButton and c.disabled:
			w += 3e5
		if c is Button and c.text.strip_edges() in ZU:
			w += 2e5
		if c.has_meta("pad_reiter"):
			w += 1e4 if not (c as BaseButton).button_pressed else 5e3
		if c.has_meta("pad_start"):
			w -= 1e5
		if _ui_alt.has(c.get_instance_id()):
			w += 4e5                              # stand schon vorher da
		if w < bw:
			bw = w
			best = a
	_setze(best["c"] if not best.is_empty() else null)


func _setze(c: Control) -> void:
	if ziel != c:
		_hin = Vector2(-1, -1)
	ziel = c
	if c == null:
		return
	var a := _eintrag(c)
	if not a.is_empty():
		rahmen = a["r"]
		if a["roll"] != null:
			var q: Node = c
			while q != null:
				if q is ScrollContainer:
					q.ensure_control_visible(c)
				q = q.get_parent()


# ---------------------------------------------------------------- Takt
func takt(dt: float) -> void:
	if not _an:
		_an = true
		_neu = 0.0
		_richt = _druck()                     # der Knopf, der die Bedienung weckt, springt noch nicht weiter
		_seite = false
		_wdh = 0.45
	var ui = _ui()
	var war := karte
	karte = ui != null and ui.map_win.visible and not ui.map_win.editor.visible and not _seite and not (ui.main.paused)
	if ui != null and not ui.map_win.visible:
		_seite = false
	if karte:
		if not war:
			zeiger = Vector2(-1, -1)
		_karte(ui.map_win, dt)
		return
	if war:
		ziel = null
	_neu -= dt
	if _neu <= 0.0 or ziel == null or not is_instance_valid(ziel) or not ziel.is_visible_in_tree():
		_neu = 0.25
		var alt := rahmen
		var hatte := ziel != null
		var vorher := {}
		for a in liste:
			if is_instance_valid(a["c"]):
				vorher[a["c"].get_instance_id()] = true
		sammle()
		var da := ziel != null and is_instance_valid(ziel) and not _eintrag(ziel).is_empty()
		if not da:
			_ui_alt = vorher
			ziel = null
			if hatte:
				# Liste neu aufgebaut: an derselben Stelle bleiben
				for a in liste:
					if a["da"] and a["r"].has_point(alt.get_center()) and a["r"].get_center().distance_to(alt.get_center()) < 30.0:
						_setze(a["c"])
						break
			if ziel == null:
				_start()
	# Schreibfelder, die sich selbst in den Vordergrund holen
	var f := get_viewport().gui_get_focus_owner()
	if f != _fokus_alt:
		_fokus_alt = f
		if (f is LineEdit or f is TextEdit) and f.is_visible_in_tree():
			if _eintrag(f).is_empty():
				sammle()
			if ui != null and f == ui.chat_input:
				e.tastatur.auf(f)
				return
			_setze(f)
	_richtung(dt)
	# rechter Stick rollt die Liste
	var rs: Vector2 = e.stick(1)
	if absf(rs.y) > 0.0:
		var sc := _rolle()
		if sc != null:
			sc.scroll_vertical += int(signf(rs.y) * ceilf(absf(rs.y * rs.y) * 1500.0 * dt))
	if ziel != null and is_instance_valid(ziel):
		rahmen = ziel.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, ziel.size)
		var m := _punkt(ziel)
		if m.distance_to(_hin) > 1.0:
			_hin = m
			e.zeige(m, true, 1 if _gedrueckt.x >= 0.0 else 0)


func _punkt(c: Control) -> Vector2:
	var r: Rect2 = c.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, c.size)
	if c is Slider:
		var a: float = c.ratio
		return Vector2(lerpf(r.position.x + 8, r.end.x - 8, a), r.get_center().y)
	return r.get_center()


## untere Kante des Fensters, in dem der Rahmen steht
func unterkante() -> float:
	_gueltig()
	var q: Node = ziel if ziel != null and is_instance_valid(ziel) else null
	var u := 0.0
	while q != null:
		if q is PanelContainer:
			u = maxf(u, (q.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, q.size)).end.y)
		q = q.get_parent()
	return u


func _rolle() -> ScrollContainer:
	var q: Node = ziel if ziel != null and is_instance_valid(ziel) else null
	while q != null:
		if q is ScrollContainer and q.get_v_scroll_bar().visible:
			return q
		q = q.get_parent()
	# sonst die größte sichtbare Liste
	var best: ScrollContainer = null
	var ui = _ui()
	var wurzel: Node = ui.root if ui != null else get_tree().current_scene
	if wurzel == null:
		return null
	for s in wurzel.find_children("*", "ScrollContainer", true, false):
		if s.is_visible_in_tree() and s.get_v_scroll_bar().visible and (best == null or s.size.x * s.size.y > best.size.x * best.size.y):
			best = s
	return best


func _druck() -> Vector2i:
	var d := Vector2i.ZERO
	var u: Dictionary = e.unten
	if u.has(JOY_BUTTON_DPAD_LEFT): d.x -= 1
	if u.has(JOY_BUTTON_DPAD_RIGHT): d.x += 1
	if u.has(JOY_BUTTON_DPAD_UP): d.y -= 1
	if u.has(JOY_BUTTON_DPAD_DOWN): d.y += 1
	if d == Vector2i.ZERO:
		var s := Vector2(e.achse[0], e.achse[1])
		if s.length() > (0.42 if _richt != Vector2i.ZERO else 0.6):
			d = Vector2i(int(signf(s.x)), 0) if absf(s.x) > absf(s.y) else Vector2i(0, int(signf(s.y)))
	elif d.x != 0 and d.y != 0:
		d.x = 0
	return d


func _richtung(dt: float) -> void:
	var d := _druck()
	if d == Vector2i.ZERO:
		_richt = d
		_wdh = 0.0
		return
	if d != _richt:
		_richt = d
		_wdh = 0.36
		geh(d)
	else:
		_wdh -= dt
		if _wdh <= 0.0:
			_wdh = 0.085
			geh(d)


## ein Element weiter in Richtung d
func geh(d: Vector2i) -> void:
	if ziel == null or not is_instance_valid(ziel):
		return
	if d.x != 0 and ziel is Slider:
		var s: Slider = ziel
		var schritt := maxf(s.step, (s.max_value - s.min_value) / 20.0)
		s.value += snappedf(schritt, s.step) * d.x if s.step > 0.0 else schritt * d.x
		Sfx.play("ui_click", 0.25)
		return
	sammle()
	var a := _eintrag(ziel)
	if a.is_empty():
		_start()
		return
	var n := _naechstes(a, d)
	if d.x != 0 and ziel is OptionButton and (n.is_empty() or absf(n["r"].get_center().y - a["r"].get_center().y) > 14.0):
		option(ziel, d.x)
		return
	if n.is_empty():
		# nichts mehr in dieser Richtung: wenigstens weiterrollen
		if d.y != 0:
			var sc := _rolle()
			if sc != null:
				sc.scroll_vertical += d.y * 60
		return
	_setze(n["c"])
	Sfx.play("ui_click", 0.22, 0.02)
	e.ruckeln(0.06, 0.0, 0.02)


func _naechstes(a: Dictionary, d: Vector2i) -> Dictionary:
	var r: Rect2 = a["r"]
	var best := {}
	var bw := INF
	var m := r.get_center()
	for b in liste:
		if b["c"] == a["c"]:
			continue
		# weggerollte Zeilen sind nur von innen erreichbar
		if not b["da"] and b["roll"] != a["roll"]:
			continue
		var q: Rect2 = b["r"]
		var c := q.get_center()
		var vor: float
		var quer: float
		var neben: float
		if d.x != 0:
			if (c.x - m.x) * d.x < 3.0:
				continue
			vor = maxf(0.0, (q.position.x - r.end.x) if d.x > 0 else (r.position.x - q.end.x))
			quer = maxf(0.0, maxf(q.position.y - r.end.y, r.position.y - q.end.y) + 1.0)
			neben = absf(c.y - m.y)
		else:
			if (c.y - m.y) * d.y < 3.0:
				continue
			vor = maxf(0.0, (q.position.y - r.end.y) if d.y > 0 else (r.position.y - q.end.y))
			quer = maxf(0.0, maxf(q.position.x - r.end.x, r.position.x - q.end.x) + 1.0)
			neben = absf(c.x - m.x) if q.size.x < r.size.x * 3.0 and r.size.x < q.size.x * 3.0 else 0.0
		var w := vor + quer * 2.6 + neben * 0.18
		if quer > 0.0:
			w += 24.0
			if d.x != 0 and quer > 90.0:
				continue
		if b["roll"] != a["roll"]:
			w += 70.0
		if b["hud"] and not a["hud"]:
			w += 260.0
		if w < bw:
			bw = w
			best = b
	return best


static func option(o: OptionButton, um: int) -> void:
	if o.item_count < 2:
		return
	var i := o.selected
	for k in o.item_count:
		i = posmod(i + um, o.item_count)
		if not o.is_item_disabled(i) and not o.is_item_separator(i):
			break
	if i != o.selected:
		o.select(i)
		o.item_selected.emit(i)
		Sfx.play("ui_click", 0.5)


# ---------------------------------------------------------------- Knöpfe
func knopf(k: int, an: bool) -> void:
	_gueltig()
	if karte:
		_karte_knopf(k, an)
		return
	var ui = _ui()
	if not an:
		if k == JOY_BUTTON_A and _gedrueckt.x >= 0.0:
			var p := _punkt(ziel) if ziel != null and is_instance_valid(ziel) else _gedrueckt
			e.maus(p, MOUSE_BUTTON_LEFT, false)
			_gedrueckt = Vector2(-1, -1)
		return
	if e.unten.size() > 0 and ziel != null and not is_instance_valid(ziel):
		ziel = null
	match k:
		JOY_BUTTON_A:
			if ziel == null:
				sammle()
				if liste.is_empty():
					e.taste(KEY_SPACE)            # Film: überspringen
				else:
					_start()
				return
			if ziel is LineEdit or ziel is TextEdit:
				ziel.grab_focus()
				_fokus_alt = ziel
				e.tastatur.auf(ziel)
			elif ziel is OptionButton:
				option(ziel, 1)
			elif not ziel is Slider:
				var p := _punkt(ziel)
				e.zeige(p, true)
				_gedrueckt = p
				e.maus(p, MOUSE_BUTTON_LEFT, true)
				_neu = 0.05
		JOY_BUTTON_X:
			if ziel is OptionButton:
				option(ziel, -1)
			elif ziel != null:
				var p := _punkt(ziel)
				e.maus(p, MOUSE_BUTTON_RIGHT, true)
				e.maus(p, MOUSE_BUTTON_RIGHT, false)
				_neu = 0.05
		JOY_BUTTON_Y:
			if ziel != null and ui != null and ziel.has_meta("pad_item"):
				ui.pad_in_leiste(str(ziel.get_meta("pad_item")))
			elif ui != null and ui.inv_window.visible and not ui.main.paused:
				e.taste(KEY_TAB)
		JOY_BUTTON_B:
			_zurueck(ui)
		JOY_BUTTON_START:
			if ui != null and not ui.main.paused:
				ui.close_windows()
				ui.main.toggle_menu()
			else:
				_zurueck(ui)
		JOY_BUTTON_BACK:
			if ui != null and ui.map_win.visible:
				ui.map_win.close()
			elif ui != null and not ui.main.paused:
				ui.close_windows()
				ui.toggle_map()
		JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER:
			_reiter(-1 if k == JOY_BUTTON_LEFT_SHOULDER else 1, ui)
		e.LT, e.RT:
			var sc := _rolle()
			if sc != null:
				sc.scroll_vertical += int(sc.size.y * (0.8 if k == e.RT else -0.8))


func _zurueck(ui) -> void:
	if _seite and ui != null and ui.map_win.visible:
		_seite = false
		return
	# im Menü und in der Pause gibt es für den Rückweg einen eigenen Knopf
	if ui == null or ui.main.paused:
		var best: Button = null
		var bi := -1
		for a in liste:
			var c: Control = a["c"]
			if c is Button and a["da"] and a["i"] > bi and (c.text.strip_edges() in ZURUECK or c.text.strip_edges() in ZU):
				best = c
				bi = a["i"]
		if best != null:
			Sfx.play("ui_close", 0.6)
			best.pressed.emit()
			_neu = 0.0
			return
	Sfx.play("ui_close", 0.4)
	e.taste(KEY_ESCAPE)
	_neu = 0.05


## LB/RB: Reiter wechseln, auf der Schnellleiste den Gegenstand verschieben
func _reiter(um: int, ui) -> void:
	if ziel != null and is_instance_valid(ziel) and ziel.has_meta("pad_platz") and ui != null:
		var n: int = ui.pad_leiste_schieben(int(ziel.get_meta("pad_platz")), um)
		for a in liste:
			if a["c"].has_meta("pad_platz") and int(a["c"].get_meta("pad_platz")) == n:
				_setze(a["c"])
		return
	if ui != null and ui.map_win.visible:
		_seite = false
		return
	var gruppen := {}
	var hoch := {}
	for a in liste:
		if a["c"].has_meta("pad_reiter"):
			var g: String = a["c"].get_meta("pad_reiter")
			if not gruppen.has(g):
				gruppen[g] = []
			gruppen[g].append(a["c"])
			hoch[g] = maxi(int(hoch.get(g, 0)), a["i"])
	var wahl := ""
	for g in gruppen:
		if wahl == "" or hoch[g] > hoch[wahl]:
			wahl = g
	# steht der Fokus in einem Fenster mit eigener Reiterleiste, gilt diese
	var q: Node = ziel if ziel != null and is_instance_valid(ziel) else null
	while q != null:
		for g in gruppen:
			if q != get_tree().root and q is PanelContainer and q.is_ancestor_of(gruppen[g][0]):
				wahl = g
				q = null
				break
		if q != null:
			q = q.get_parent()
	if wahl == "":
		return
	var l: Array = gruppen[wahl]
	var i := 0
	for j in l.size():
		if (l[j] as BaseButton).button_pressed:
			i = j
	var b: BaseButton = l[posmod(i + um, l.size())]
	var p := _punkt(b)
	e.maus(p, MOUSE_BUTTON_LEFT, true)
	e.maus(p, MOUSE_BUTTON_LEFT, false)
	_setze(b)
	_neu = 0.05
	if wahl == "handwerk":
		# gleich auf das erste Rezept der Gruppe
		for k in 3:
			await get_tree().process_frame
		if ziel == b and ui != null and not ui.craft_rows.is_empty():
			_neu = 0.0
			_setze(ui.craft_rows[0]["btns"][0])


# ---------------------------------------------------------------- große Karte
func _karte(m, dt: float) -> void:
	ziel = null
	var kr: Rect2 = m.map.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, m.map.size)
	if zeiger.x < 0.0:
		zeiger = kr.get_center()
	var ls: Vector2 = e.stick(0)
	var rs: Vector2 = e.stick(1)
	m.ctr += ls * ls.length() * dt * 900.0 / m.zoom
	if ls != Vector2.ZERO:
		m._zoom_to = m.zoom
	zeiger += rs * (0.25 + rs.length_squared()) * dt * 720.0 * float(e.zeiger)
	# am Rand schiebt der Cursor die Karte weiter
	var in_: Vector2 = zeiger.clamp(kr.position + Vector2(30, 30), kr.end - Vector2(30, 30))
	if zeiger != in_:
		m.ctr += (zeiger - in_) / m.zoom
		m._zoom_to = m.zoom
		zeiger = in_
	var z: float = maxf(e.achse[JOY_AXIS_TRIGGER_RIGHT], 0.0) - maxf(e.achse[JOY_AXIS_TRIGGER_LEFT], 0.0)
	if e.unten.has(JOY_BUTTON_DPAD_UP): z += 1.0
	if e.unten.has(JOY_BUTTON_DPAD_DOWN): z -= 1.0
	if absf(z) > 0.1:
		m._anchor_px = zeiger - kr.position
		m._anchor = m.s2w(m._anchor_px)
		m._zoom_to = clampf(m._zoom_to * exp(z * dt * 2.6), m._z_min(), m.Z_MAX)
	if zeiger.distance_to(_hin) > 0.6:
		_hin = zeiger
		e.zeige(zeiger, true)


func _karte_knopf(k: int, an: bool) -> void:
	var m = _ui().map_win
	if not an:
		return
	match k:
		JOY_BUTTON_A:
			e.maus(zeiger, MOUSE_BUTTON_LEFT, true)
			e.maus(zeiger, MOUSE_BUTTON_LEFT, false)
		JOY_BUTTON_X:
			e.maus(zeiger, MOUSE_BUTTON_RIGHT, true)
			e.maus(zeiger, MOUSE_BUTTON_RIGHT, false)
		JOY_BUTTON_Y:
			m.center_player()
			zeiger = Vector2(-1, -1)
		JOY_BUTTON_B, JOY_BUTTON_BACK:
			m.close()
		JOY_BUTTON_START:
			m.close()
			_ui().main.toggle_menu()
		JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER:
			_seite = true


# ---------------------------------------------------------------- Knopfhilfen
func hilfen() -> Array:
	_gueltig()
	var A: String = e.zeichen(JOY_BUTTON_A)
	var B: String = e.zeichen(JOY_BUTTON_B)
	var X: String = e.zeichen(JOY_BUTTON_X)
	var Y: String = e.zeichen(JOY_BUTTON_Y)
	var ui = _ui()
	if karte:
		return [[char(e.STICK_L), "verschieben"], [char(e.STICK_R), "zielen"], [A, "Marker"], [X, "löschen"], [e.zeichen(e.LT) + e.zeichen(e.RT), "Zoom"], [Y, "zu mir"], [e.zeichen(JOY_BUTTON_LEFT_SHOULDER), "Liste"], [B, "zurück"]]
	if ziel == null or not is_instance_valid(ziel):
		return [[A, "weiter"]] if liste.is_empty() else []
	var o := []
	if ziel is LineEdit or ziel is TextEdit:
		o.append([A, "schreiben"])
	elif ziel is Slider:
		o.append([char(e.KREUZ_QUER), "ändern"])
	elif ziel is OptionButton:
		o.append([A, "nächster Wert"])
		o.append([X, "voriger Wert"])
	elif ziel.has_meta("auftrag"):
		o.append([A, "1 abbrechen"])
		o.append([X, "5 abbrechen"])
	elif ziel.has_meta("rezept"):
		o.append([A, "herstellen"])
		o.append([X, "5 Stück"])
	else:
		o.append([A, "auswählen"])
	if ziel.has_meta("pad_item"):
		o.append([Y, "in die Leiste"])
	if ziel.has_meta("pad_platz"):
		o.append([X, "entfernen"])
		o.append([e.zeichen(JOY_BUTTON_LEFT_SHOULDER) + e.zeichen(JOY_BUTTON_RIGHT_SHOULDER), "verschieben"])
	else:
		for a in liste:
			if a["c"].has_meta("pad_reiter"):
				o.append([e.zeichen(JOY_BUTTON_LEFT_SHOULDER) + e.zeichen(JOY_BUTTON_RIGHT_SHOULDER), "Reiter"])
				break
	var sc := _rolle()
	if sc != null:
		o.append([char(e.STICK_R), "blättern"])
	# ganz oben im Hauptmenü geht es nicht weiter zurück
	if ui != null or liste.any(func(a): return a["c"] is Button and (a["c"].text.strip_edges() in ZURUECK or a["c"].text.strip_edges() in ZU)):
		o.append([B, "zurück"])
	return o

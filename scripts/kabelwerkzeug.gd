extends RefCounted
## Kabel ziehen [C]: Anfang anklicken, Ende anklicken. Klick auf freien Boden setzt den nächsten Mast und verbindet ihn.
## Rechtsklick lässt das Kabel fallen oder nimmt ein verlegtes ab. Wird von main.gd mit Eingaben gefüttert.

const Kabel := preload("res://scripts/kabel.gd")
const T := 32.0

var main = null
var mast := "pole"                 # diese Mastart setzt ein Klick auf freien Boden
var _an := false
var _gelegt = null                 # in dieser Welt schon einmal in die Schnellleiste gelegt
var _von := Vector2i(-9999, -9999)  # Gebäudeplatz, an dem das Kabel hängt
var _von_t := 0.0                  # so lange darf der Anfang noch fehlen (Mehrspieler: Mast ist noch unterwegs)
var _ziel = null                   # Gebäude unter der Maus
var _platz := Vector2i.ZERO        # sonst: Bauplatz für den nächsten Mast
var _fehler := ""
var _laenge := 0.0
var _kosten := 0
var _neu := false                  # am Ziel entstünde ein neuer Mast
var _kab := []                     # verlegtes Kabel unter der Maus (Eintrag aus kabel_view.linien)
var _druck := Vector2.INF          # hier ging die Maustaste herunter


func an() -> bool:
	return _an


func haelt() -> bool:
	return _von.x > -9000


func ein(b = null) -> void:
	main.selected = ""
	main.weapon = ""
	main.link_from = null
	main.planer.aus()
	if main.bau.an():
		main.bau.aus()
	_an = true
	_von = b.pos if b != null else Vector2i(-9999, -9999)
	_von_t = 0.0
	_mast_waehlen(0)
	_in_leiste()
	Sfx.play("ui_click", 0.7)


## Beim ersten Mal kommt das Kupferkabel auf einen freien Platz der Schnellleiste: dort lässt es sich anklicken wie ein Gebäude
func _in_leiste() -> void:
	var w = main.world
	if _gelegt == w.seed_value or "copper_cable" in w.hotbar:
		return
	_gelegt = w.seed_value
	for i in w.hotbar_size():
		if w.hotbar[i] == "":
			w.hotbar_set(i, "copper_cable")
			return


func aus() -> void:
	if not _an:
		return
	_an = false
	_von = Vector2i(-9999, -9999)
	_ziel = null
	_kab = []
	if main.view != null:
		main.view.kv.vorschau([])


func _anfang():
	return Kabel.an_platz(main.world, _von) if haelt() else null


## Mastart wechseln: nur, was im Gepäck ist
func _mast_waehlen(um: int) -> void:
	var l: Array = ["pole", "medium_pole", "big_pole", "substation"].filter(func(m): return main.world.inv_count(m) > 0)
	if l.is_empty():
		mast = "pole"
	elif not mast in l:
		mast = l[0]
	else:
		mast = l[posmod(l.find(mast) + um, l.size())]


# ---------------------------------------------------------------- Eingaben
func maus(knopf: int, runter: bool) -> bool:
	if not _an:
		return false
	match knopf:
		MOUSE_BUTTON_LEFT:
			if runter:
				_druck = Vector2(main.mouse_world())
				_klick()
			elif haelt() and _druck != Vector2.INF and _ziel != null and _ziel.pos != _von and _druck.distance_to(main.mouse_world()) > T * 0.8:
				_klick()                      # mit gedrückter Taste von Gebäude zu Gebäude gezogen
			return true
		MOUSE_BUTTON_RIGHT:
			if runter:
				if haelt():
					_von = Vector2i(-9999, -9999)
					Sfx.play("kabel_ab", 1.0)
				elif not _kab.is_empty():
					_abnehmen(_kab[0])
				else:
					aus()
					Sfx.play("ui_close", 0.5)
			return true
	return false


func taste(k: int, ev: InputEventKey) -> bool:
	if k == KEY_C and not (ev.ctrl_pressed or ev.meta_pressed):
		if _an:
			aus()
			Sfx.play("ui_close", 0.5)
		else:
			ein()
		return true
	if not _an:
		return false
	if k == KEY_R:
		_mast_waehlen(-1 if ev.shift_pressed else 1)
		Sfx.play("rotate", 0.6)
		return true
	return false


## Esc: erst das Kabel fallen lassen, dann aufhören
func zurueck() -> void:
	if haelt():
		_von = Vector2i(-9999, -9999)
	else:
		aus()
	Sfx.play("ui_close", 0.6)


func _nein(s: String) -> void:
	main.ui.toast(s, Color(1, 0.6, 0.4))
	Sfx.play("error", 0.7, 0.0, 0.25)


func _nah(b) -> bool:
	return main.in_reach(b.center_px(), main.BUILD_REACH + maxf(b.size.x, b.size.y) * 0.5 + 2.0)


func _klick() -> void:
	_pruefen()
	var a = _anfang()
	if not haelt():
		if _ziel == null:
			_nein("Klick zuerst auf einen Mast oder ein Gebäude")
			return
		if not _nah(_ziel):
			main.ui.reach_hint()
			return
		if Kabel.belegt(main.world, _ziel.pos) >= Kabel.anschluesse(_ziel.type):
			_nein("%s: alle %d Anschlüsse belegt" % [Data.item_name(_ziel.type), Kabel.anschluesse(_ziel.type)])
			return
		_von = _ziel.pos
		Sfx.play("kabel_zieh", 1.4)
		return
	if a == null:
		return
	if _ziel != null and _ziel.pos == _von:
		return
	if _fehler != "":
		_nein(_fehler)
		return
	main.planer.neue_gruppe()
	if _ziel != null:
		if not _nah(_ziel):
			main.ui.reach_hint()
			return
		legen(_von, _ziel.pos, _kosten)
		if Data.is_pole(_ziel.type) and Kabel.belegt(main.world, _ziel.pos) < Kabel.anschluesse(_ziel.type):
			_von = _ziel.pos                  # an der Leitung weiterbauen; an Maschinen bleibt der Anfang, wo er ist
		elif Kabel.belegt(main.world, _von) >= Kabel.anschluesse(a.type):
			_von = Vector2i(-9999, -9999)
	elif _neu and main._try_place(mast, _platz, main.rot, true):
		legen(_von, _platz, _kosten)
		_von = _platz
		_von_t = 1.5
		_mast_waehlen(0)


func legen(p: Vector2i, q: Vector2i, n: int) -> void:
	Net.request("kabel", [[[p.x, p.y, q.x, q.y]], n])
	Sfx.play("kabel_an", 1.5, 0.08)


func _abnehmen(k: Vector4i) -> void:
	main.planer.neue_gruppe()
	Net.request("kabel_weg", [[[k.x, k.y, k.z, k.w]]])
	Sfx.play("kabel_ab", 1.5, 0.1)
	_kab = []


# ---------------------------------------------------------------- je Bild
func _pruefen() -> void:
	var w = main.world
	_ziel = null
	_neu = false
	_fehler = ""
	_kosten = 0
	_laenge = 0.0
	var b = w.building_at(main.hover_tile)
	if b != null and Kabel.strom(b):
		_ziel = b
	else:
		# schmale Masten und kleine Teile fangen das Kabel auch knapp daneben
		var bd := 1.3
		var p: Vector2 = main.mouse_world() / T
		for dy in [-1, 0, 1]:
			for dx in [-1, 0, 1]:
				var c = w.building_at(main.hover_tile + Vector2i(dx, dy))
				if c != null and Data.is_pole(c.type) and c.center_px().distance_to(p * T) / T < bd:
					bd = c.center_px().distance_to(p * T) / T
					_ziel = c
	var a = _anfang()
	if a == null:
		return
	if _ziel != null:
		if _ziel.pos == _von:
			return
		_laenge = Kabel.laenge_von(a, _ziel)
		_kosten = Kabel.kosten(_laenge)
		_fehler = Kabel.fehler(w, _von, _ziel.pos)
	else:
		_neu = true
		var s := Data.building_size(mast, main.rot)
		_platz = main.hover_tile - (s - Vector2i.ONE) / 2
		_laenge = Kabel.laenge(Rect2i(a.kachel(), a.size), a.fuss_y(), Rect2i(w.unten(_platz), s), w.stand_y(_platz, s))
		_kosten = Kabel.kosten(_laenge)
		var r := Kabel.reich(a.type, mast)
		if Kabel.belegt(w, _von) >= Kabel.anschluesse(a.type):
			_fehler = "%s: alle %d Anschlüsse belegt" % [Data.item_name(a.type), Kabel.anschluesse(a.type)]
		elif _laenge > r + 0.01:
			_fehler = "Zu weit: %s von höchstens %d Feldern" % [("%.1f" % _laenge).replace(".", ","), int(r)]
		elif w.inv_count(mast) <= 0:
			_fehler = "Kein %s im Inventar" % Data.item_name(mast)
		else:
			_fehler = main.placement_error(mast, _platz, main.rot)
	if _fehler == "" and w.inv_count("copper_cable") < _kosten:
		_fehler = "Es fehlt Kupferkabel (%d von %d)" % [w.inv_count("copper_cable"), _kosten]


func update(dt: float) -> void:
	if not _an:
		return
	var v = main.view
	if haelt() and _anfang() == null:
		_von_t -= dt
		if _von_t <= 0.0:
			_von = Vector2i(-9999, -9999)
	_pruefen()
	_kab = []
	var l := []
	var a = _anfang()
	var ueber: bool = Eingabe.ueber_ui(v.get_viewport()) and not v.fp
	if ueber:
		v.kv.vorschau([])
		return
	if a != null:
		var art := 2 if _fehler == "" else 3
		if _ziel != null and _ziel.pos != _von:
			l.append([v.kv.frei(a, _ort(_ziel), Data.is_pole(_ziel.type)), v.kv.frei(_ziel, _ort(a), Data.is_pole(a.type)), art])
		elif _ziel == null:
			var s := Data.building_size(mast, main.rot)
			var c := Vector2(main.world.unten(_platz)) + Vector2(s) * 0.5
			var m := Vector3(c.x, main.world.stand_y(_platz, s), c.y)
			var hin: Vector2 = a.center_px() / T - c
			var bl := wrapf(-hin.angle() - PI * 0.5, -PI * 0.5, PI * 0.5)
			var i: int = v.kv.platz(mast, main.rot, bl, Vector3(hin.x, 0, hin.y), Data.is_pole(a.type), {})
			l.append([v.kv.frei(a, m, true), m + v.kv.ort(mast, i, main.rot, bl, preload("res://scripts/view3d/models.gd").vis_scale(mast)), art])
	elif not haelt():
		var p: Vector2 = v.get_viewport().get_visible_rect().size * 0.5 if v.fp else (Eingabe.ziel if Eingabe.pad and Eingabe.ziel.x >= 0.0 else v.get_viewport().get_mouse_position())
		_kab = v.kv.treffer(p, main.player_pos / T, 26.0, 13.0 if _ziel == null else 8.0)      # vor einem Gebäude genauer zielen
		if not _kab.is_empty():
			l.append([_kab[1], _kab[2], 4])
	v.kv.vorschau(l)


static func _ort(b) -> Vector3:
	var c: Vector2 = b.center_px() / T
	return Vector3(c.x, 0, c.y)


## Rahmen um Anfang und Ziel, Umriss des nächsten Masts
func zeichne() -> void:
	var v = main.view
	var a = _anfang()
	if a != null:
		v.ov_geb(a, 2, Color(0.4, 1.0, 0.5, 0.95))
		var c: Vector2 = a.center_px()
		var r := Kabel.reich(a.type, _ziel.type if _ziel != null else mast)
		v.ov_ring(c, (r + maxf(a.size.x, a.size.y) * 0.5) * T, Color(0.4, 1.0, 0.5, 0.35))
	if _ziel != null and _ziel != a:
		v.ov_geb(_ziel, 2, Color(0.4, 1.0, 0.5, 0.95) if _fehler == "" else Color(1.0, 0.35, 0.25, 0.95))
	elif a != null and _neu and _fehler != "Kein %s im Inventar" % Data.item_name(mast):
		var s := Data.building_size(mast, main.rot)
		v.ov_y = main.world.et_y(_platz) if main.world.etage(_platz) != 0 else INF
		v.ov_ghost(mast, Rect2(Vector2(main.world.unten(_platz) * 32), Vector2(s * 32)), main.rot, _fehler == "", "", 0.0)
		v.ov_y = INF


func text() -> String:
	var a = _anfang()
	var s := "Kabel ziehen"
	if a == null:
		if _ziel != null:
			s = "%s\n%d von %d Anschlüssen belegt" % [Data.item_name(_ziel.type), Kabel.belegt(main.world, _ziel.pos), Kabel.anschluesse(_ziel.type)]
			return s + ("" if Eingabe.pad else "\nKlick: Kabel anschließen") + ("" if _kab.is_empty() else "\nRechtsklick: dieses Kabel abnehmen")
		if not _kab.is_empty():
			return "Stromkabel, %s Felder\nRechtsklick nimmt es ab" % ("%.1f" % (_kab[1] as Vector3).distance_to(_kab[2])).replace(".", ",")
		return s + "\nMast oder Gebäude anklicken"
	if _ziel != null and _ziel.pos == _von:
		return s + "\nJetzt das andere Ende anklicken"
	s = "%s → %s" % [Data.item_name(a.type), Data.item_name(_ziel.type) if _ziel != null else "neuer " + Data.item_name(mast) if mast != "substation" else "neues Umspannwerk"]
	s += "\n%s Felder · %d × Kupferkabel (%d dabei)" % [("%.1f" % _laenge).replace(".", ","), _kosten, main.world.inv_count("copper_cable")]
	if _fehler != "":
		s += "\n" + _fehler
	if _neu and not Eingabe.pad:
		s += "\n[R] andere Mastart"
	return s

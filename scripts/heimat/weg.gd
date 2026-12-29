extends RefCounted
## Wege der Bewohner: Netz aus begehbaren Kacheln rund um die Siedlung (AStar2D). Wird in kleinen Stücken gebaut,
## damit nichts ruckelt; bis das neue Netz fertig ist, gilt das alte. Türen und Tore sind offen, Wände dicht.

const WEITE := 30                # Kacheln um Häuser, Depot und Landeplatz
const MAX := 190

const STADTORT := preload("res://scripts/heimat/stadtort.gd")

var world = null
var netz: AStar2D = null
var feld := Rect2i()
var rev := -1
var _neu: AStar2D = null
var _nfeld := Rect2i()
var _nrev := -1
var _z := 0
var _wart := 0.0
var _teile = preload("res://scripts/bau/teile.gd")


func leeren() -> void:
	netz = null
	_neu = null
	rev = -1
	_wart = 0.0


func _nr(t: Vector2i, f: Rect2i) -> int:
	return (t.y - f.position.y) * f.size.x + t.x - f.position.x


## Kann man auf der Kachel stehen?
func frei(t: Vector2i) -> bool:
	if world.slots.get(world.chunk_of(t), 0) == 0 or world.is_rock(t):
		return false
	var boden: bool = world.bau.belegt(t)
	if world.water[world.ixt(t)] == 1 and not boden and not world.is_frozen(t):
		return false
	if Data.deco_fest(world.deco_at(t)):
		return false
	var b = world.building_at(t)
	return b == null or Data.is_flat_belt(b.type) or b.type in ["landing_site", "road", "bus_stop"] or (b.type in ["park", "market", "cafe"] and STADTORT.begehbar(b, t))


func _offen(a: Vector2i, b: Vector2i) -> bool:
	if world.bau.edges.is_empty():
		return true
	var w = world.bau.blocks(a, b)
	if w == null:
		return true
	var d: Dictionary = _teile.get_teil(w["k"])
	if not d.get("bau", "") in ["tuer", "tor"]:
		return false
	# nur dort, wo die Tür wirklich ist
	var m := _tuer_mitte(w, d)
	var auf: Array = d["auf"]
	var ab: float = absf(a.y + 0.5 - m.y) if a.x != b.x else absf(a.x + 0.5 - m.x)
	return ab < maxf(0.6, (float(auf[1]) - float(auf[0])) * 0.5)


## Mitte der Türöffnung in der Welt
func _tuer_mitte(p: Dictionary, d: Dictionary) -> Vector2:
	var auf: Array = d["auf"]
	var g := float(d["g"].x)
	var s := (float(auf[0]) + float(auf[1])) * 0.5
	if p.has("s"):
		s = g - s
	var l := s - g * 0.5
	return world.bau.center_of(p) + [Vector2(l, 0), Vector2(0, l), Vector2(-l, 0), Vector2(0, -l)][int(p["r"]) % 4]


func schritt(dt: float) -> void:
	if _neu == null:
		_wart -= dt
		if _wart > 0.0 or rev == world.rev_bau():
			return
		_beginnen()
		return
	var bis := Time.get_ticks_usec() + 1400
	while _z < _nfeld.size.y * 2 and Time.get_ticks_usec() < bis:
		if _z < _nfeld.size.y:
			_punkte(_nfeld.position.y + _z)
		else:
			_kanten(_nfeld.position.y + _z - _nfeld.size.y)
		_z += 1
	if _z >= _nfeld.size.y * 2:
		netz = _neu
		feld = _nfeld
		rev = _nrev
		_neu = null
		_wart = 2.5


func _beginnen() -> void:
	var r := Rect2()
	var da := false
	for b in world.buildings:
		if b.type in ["supply_depot", "landing_site", "ship", "bed", "greenhouse", "park", "market", "cafe", "bus_stop"] or world.heimat.D.BETTEN.has(b.type):
			var k := Rect2(b.center_px() / 32.0, Vector2.ZERO)
			r = k if not da else r.merge(k)
			da = true
	_nrev = world.rev_bau()
	if not da:
		rev = _nrev
		return
	r = r.grow(WEITE)
	var m := r.get_center()
	var g := r.size.min(Vector2(MAX, MAX))
	_nfeld = Rect2i(Vector2i((m - g * 0.5).floor()), Vector2i(g.ceil()))
	_neu = AStar2D.new()
	_neu.reserve_space(_nfeld.size.x * _nfeld.size.y)
	_z = 0


func _punkte(y: int) -> void:
	for x in range(_nfeld.position.x, _nfeld.end.x):
		var t := Vector2i(x, y)
		if frei(t):
			var b = world.building_at(t)
			_neu.add_point(_nr(t, _nfeld), Vector2(t) + Vector2(0.5, 0.5), 1.0 if b == null or b.type in ["park", "market", "cafe", "bus_stop"] else (1.3 if b.type == "road" else 2.5))      # über Bänder nur, wenn es sein muss


func _kanten(y: int) -> void:
	for x in range(_nfeld.position.x, _nfeld.end.x):
		var t := Vector2i(x, y)
		var a := _nr(t, _nfeld)
		if not _neu.has_point(a):
			continue
		var re := t + Vector2i(1, 0)
		var un := t + Vector2i(0, 1)
		var li := t + Vector2i(-1, 0)
		var r := x + 1 < _nfeld.end.x and _neu.has_point(a + 1) and _offen(t, re)
		var u := y + 1 < _nfeld.end.y and _neu.has_point(a + _nfeld.size.x) and _offen(t, un)
		if r:
			_neu.connect_points(a, a + 1)
		if u:
			_neu.connect_points(a, a + _nfeld.size.x)
			# schräg nur, wenn beide Ecken frei sind
			if r and _neu.has_point(a + _nfeld.size.x + 1) and _offen(re, re + Vector2i(0, 1)) and _offen(un, un + Vector2i(1, 0)):
				_neu.connect_points(a, a + _nfeld.size.x + 1)
			if x > _nfeld.position.x and _neu.has_point(a - 1) and _neu.has_point(a + _nfeld.size.x - 1) and _offen(li, t) and _offen(li, li + Vector2i(0, 1)) and _offen(un + Vector2i(-1, 0), un):
				_neu.connect_points(a, a + _nfeld.size.x - 1)


## Weg von a nach b (Kacheln mit Nachkommastellen), leer = kein Netz oder unerreichbar
func suchen(a: Vector2, b: Vector2) -> PackedVector2Array:
	if netz == null or netz.get_point_count() == 0:
		return PackedVector2Array()
	var von := netz.get_closest_point(a)
	var zu := netz.get_closest_point(b)
	if von < 0 or zu < 0:
		return PackedVector2Array()
	var w := netz.get_point_path(von, zu, true)
	if world.bau.edges.is_empty():
		return w
	# Türen mittig nehmen
	var out := PackedVector2Array()
	for i in w.size():
		if i > 0:
			var p = world.bau.blocks(Vector2i(w[i - 1].floor()), Vector2i(w[i].floor()))
			if p != null:
				var d: Dictionary = _teile.get_teil(p["k"])
				if d.has("auf"):
					out.append(_tuer_mitte(p, d))
		out.append(w[i])
	return out

extends RefCounted
## Netze der Hallenteile, im Code gebaut. Alle Teile teilen sich einen Shader; der Werkstoff steckt in der Vertexfarbe
## (r = Nummer * 16, g = Schattierung). Mitte des Teils = Ursprung, -z = vorne bzw. Außenseite, y = 0 ist die Höhe z des Teils.

const Teile := preload("res://scripts/bau/teile.gd")

enum { BETON, LACK, STAHL, ZINK, GUMMI, LICHT, WARN, INNEN, RIFFEL, ASPHALT, BITUMEN, ROST, CYAN, HOLZ }

static var _cache := {}

var v := PackedVector3Array()
var n := PackedVector3Array()
var c := PackedColorArray()
var gq := []                         # Glasscheiben als Vierecke (für die Lichtbündel)
var gv := PackedVector3Array()          # Glas
var gn := PackedVector3Array()
var shade := 1.0
var tf := Transform3D()


## key: Kennung | Werkstoff | Muster. Ergebnis {"o": Netz, "g": Glasnetz oder null}
static func holen(k: String, m: String, muster := "") -> Dictionary:
	var key := k + "|" + m + "|" + muster
	if not _cache.has(key):
		var b = new()
		b._bauen(Teile.get_teil(k), m, muster)
		_cache[key] = b._fertig()
	return _cache[key]


func _fertig() -> Dictionary:
	return {"o": _mesh(v, n, c), "g": _mesh(gv, gn, PackedColorArray()) if not gv.is_empty() else null, "s": gq}


static func _mesh(a: PackedVector3Array, nn: PackedVector3Array, cc: PackedColorArray) -> ArrayMesh:
	if a.is_empty():
		return null
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = a
	arr[Mesh.ARRAY_NORMAL] = nn
	if not cc.is_empty():
		arr[Mesh.ARRAY_COLOR] = cc
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return am


# ---------------------------------------------------------------- Grundformen
func col(m: int) -> Color:
	return Color8(m * 16, int(clampf(shade, 0.0, 1.0) * 255.0), 0)


func tri(a: Vector3, b: Vector3, d: Vector3, nrm: Vector3, m: int) -> void:
	a = tf * a
	b = tf * b
	d = tf * d
	nrm = (tf.basis * nrm).normalized()
	if (b - a).cross(d - a).dot(nrm) > 0.0:
		var t := b
		b = d
		d = t
	v.append_array(PackedVector3Array([a, b, d]))
	n.append_array(PackedVector3Array([nrm, nrm, nrm]))
	var q := col(m)
	c.append_array(PackedColorArray([q, q, q]))


func quad(a: Vector3, b: Vector3, d: Vector3, e: Vector3, nrm: Vector3, m: int) -> void:
	tri(a, b, d, nrm, m)
	tri(a, d, e, nrm, m)


## ebene Fläche; die Normale zeigt von "von" weg
func flaeche(p: Array, von: Vector3, m: int) -> void:
	var nrm: Vector3 = (p[1] - p[0]).cross(p[2] - p[0])
	if nrm.length() < 1e-9:
		return
	nrm = nrm.normalized()
	if nrm.dot(p[0] - von) < 0.0:
		nrm = -nrm
	for i in range(1, p.size() - 1):
		tri(p[0], p[i], p[i + 1], nrm, m)


## Quader, auf Wunsch mit gebrochenen Kanten
func box(a: Vector3, b: Vector3, m: int, f := 0.0) -> void:
	if b.x - a.x < 1e-4 or b.y - a.y < 1e-4 or b.z - a.z < 1e-4:
		return
	f = minf(f, minf(b.x - a.x, minf(b.y - a.y, b.z - a.z)) * 0.45)
	if f < 0.002:
		quad(Vector3(a.x, a.y, a.z), Vector3(a.x, b.y, a.z), Vector3(a.x, b.y, b.z), Vector3(a.x, a.y, b.z), Vector3.LEFT, m)
		quad(Vector3(b.x, a.y, a.z), Vector3(b.x, b.y, a.z), Vector3(b.x, b.y, b.z), Vector3(b.x, a.y, b.z), Vector3.RIGHT, m)
		quad(Vector3(a.x, a.y, a.z), Vector3(b.x, a.y, a.z), Vector3(b.x, a.y, b.z), Vector3(a.x, a.y, b.z), Vector3.DOWN, m)
		quad(Vector3(a.x, b.y, a.z), Vector3(b.x, b.y, a.z), Vector3(b.x, b.y, b.z), Vector3(a.x, b.y, b.z), Vector3.UP, m)
		quad(Vector3(a.x, a.y, a.z), Vector3(b.x, a.y, a.z), Vector3(b.x, b.y, a.z), Vector3(a.x, b.y, a.z), Vector3.FORWARD, m)
		quad(Vector3(a.x, a.y, b.z), Vector3(b.x, a.y, b.z), Vector3(b.x, b.y, b.z), Vector3(a.x, b.y, b.z), Vector3.BACK, m)
		return
	var i := a + Vector3(f, f, f)
	var o := b - Vector3(f, f, f)
	quad(Vector3(a.x, i.y, i.z), Vector3(a.x, o.y, i.z), Vector3(a.x, o.y, o.z), Vector3(a.x, i.y, o.z), Vector3.LEFT, m)
	quad(Vector3(b.x, i.y, i.z), Vector3(b.x, o.y, i.z), Vector3(b.x, o.y, o.z), Vector3(b.x, i.y, o.z), Vector3.RIGHT, m)
	quad(Vector3(i.x, a.y, i.z), Vector3(o.x, a.y, i.z), Vector3(o.x, a.y, o.z), Vector3(i.x, a.y, o.z), Vector3.DOWN, m)
	quad(Vector3(i.x, b.y, i.z), Vector3(o.x, b.y, i.z), Vector3(o.x, b.y, o.z), Vector3(i.x, b.y, o.z), Vector3.UP, m)
	quad(Vector3(i.x, i.y, a.z), Vector3(o.x, i.y, a.z), Vector3(o.x, o.y, a.z), Vector3(i.x, o.y, a.z), Vector3.FORWARD, m)
	quad(Vector3(i.x, i.y, b.z), Vector3(o.x, i.y, b.z), Vector3(o.x, o.y, b.z), Vector3(i.x, o.y, b.z), Vector3.BACK, m)
	for sy in 2:
		var y0 := a.y if sy == 0 else b.y
		var y1 := i.y if sy == 0 else o.y
		var ny := -1.0 if sy == 0 else 1.0
		for s in 2:
			var z0 := a.z if s == 0 else b.z
			var z1 := i.z if s == 0 else o.z
			quad(Vector3(i.x, y0, z1), Vector3(o.x, y0, z1), Vector3(o.x, y1, z0), Vector3(i.x, y1, z0), Vector3(0, ny, -1.0 if s == 0 else 1.0), m)
			var x0 := a.x if s == 0 else b.x
			var x1 := i.x if s == 0 else o.x
			quad(Vector3(x1, y0, i.z), Vector3(x1, y0, o.z), Vector3(x0, y1, o.z), Vector3(x0, y1, i.z), Vector3(-1.0 if s == 0 else 1.0, ny, 0), m)
			for t in 2:
				var zz0 := a.z if t == 0 else b.z
				var zz1 := i.z if t == 0 else o.z
				tri(Vector3(x1, y0, zz1), Vector3(x0, y1, zz1), Vector3(x1, y1, zz0), Vector3(-1.0 if s == 0 else 1.0, ny, -1.0 if t == 0 else 1.0), m)
	for s in 2:
		for t in 2:
			var x0 := a.x if s == 0 else b.x
			var x1 := i.x if s == 0 else o.x
			var z0 := a.z if t == 0 else b.z
			var z1 := i.z if t == 0 else o.z
			quad(Vector3(x0, i.y, z1), Vector3(x0, o.y, z1), Vector3(x1, o.y, z0), Vector3(x1, i.y, z0), Vector3(-1.0 if s == 0 else 1.0, 0, -1.0 if t == 0 else 1.0), m)


## konvexes Vieleck (x, y) zwischen z0 und z1
func prisma(p: Array, z0: float, z1: float, m: int) -> void:
	var mid := Vector2.ZERO
	for q: Vector2 in p:
		mid += q / p.size()
	var ce := Vector3(mid.x, mid.y, (z0 + z1) * 0.5)
	for z in [z0, z1]:
		flaeche(p.map(func(q): return Vector3(q.x, q.y, z)), ce, m)
	for i in p.size():
		var a: Vector2 = p[i]
		var b: Vector2 = p[(i + 1) % p.size()]
		if a.distance_to(b) > 1e-4:
			flaeche([Vector3(a.x, a.y, z0), Vector3(b.x, b.y, z0), Vector3(b.x, b.y, z1), Vector3(a.x, a.y, z1)], ce, m)


## Stange zwischen zwei Punkten (rund bei seg > 4, sonst kantig)
func stab(a: Vector3, b: Vector3, r: float, m: int, seg := 8) -> void:
	var d := (b - a).normalized()
	var u := d.cross(Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT).normalized()
	var w := d.cross(u).normalized()
	var off := PI / 4.0 if seg == 4 else 0.0
	for i in seg:
		var a0 := i * TAU / seg + off
		var a1 := (i + 1) * TAU / seg + off
		var n0 := u * cos(a0) + w * sin(a0)
		var n1 := u * cos(a1) + w * sin(a1)
		if seg == 4:
			quad(a + n0 * r, a + n1 * r, b + n1 * r, b + n0 * r, n0 + n1, m)
		else:
			_rund(a + n0 * r, a + n1 * r, b + n1 * r, b + n0 * r, n0, n1, m)
		tri(a, a + n0 * r, a + n1 * r, -d, m)
		tri(b, b + n0 * r, b + n1 * r, d, m)


func _rund(a: Vector3, b: Vector3, d: Vector3, e: Vector3, n0: Vector3, n1: Vector3, m: int) -> void:
	var s := v.size()
	quad(a, b, d, e, (n0 + n1).normalized(), m)
	for i in range(s, v.size()):
		var p := v[i]
		n[i] = (tf.basis * (n0 if p.is_equal_approx(tf * a) or p.is_equal_approx(tf * e) else n1)).normalized()


func scheibe(p: Vector3, nrm: Vector3, r: float, m: int, seg := 10) -> void:
	var u := nrm.cross(Vector3.UP if absf(nrm.y) < 0.95 else Vector3.RIGHT).normalized()
	var w := nrm.cross(u).normalized()
	for i in seg:
		tri(p, p + (u * cos(i * TAU / seg) + w * sin(i * TAU / seg)) * r, p + (u * cos((i + 1) * TAU / seg) + w * sin((i + 1) * TAU / seg)) * r, nrm, m)


func glas(a: Vector3, b: Vector3, d: Vector3, e: Vector3) -> void:
	gq.append([tf * a, tf * b, tf * d, tf * e])
	var nrm := (b - a).cross(d - a).normalized()
	for q in [a, b, d, a, d, e]:
		gv.append(tf * q)
		gn.append((tf.basis * nrm).normalized())


# ---------------------------------------------------------------- Verteiler
func rahmen_m(m: String) -> int:
	return {"stahl": STAHL, "hell": ZINK, "lack": LACK}.get(m, STAHL)


func _bauen(d: Dictionary, m: String, muster: String) -> void:
	if d.is_empty():
		return
	var g: Vector2i = d["g"]
	var h: float = d["h"]
	if muster == "s":
		# gespiegelt (Giebel, der zur anderen Seite steigt)
		tf = Transform3D(Basis().scaled(Vector3(-1, 1, 1)), Vector3.ZERO)
	match str(d.get("bau", "boden")):
		"boden": _boden(g, m, muster, d.get("loch", Rect2i()))
		"gitter": _gitter(g, rahmen_m(m))
		"glas": _glasboden(g, rahmen_m(m))
		"rahmen": _rahmenboden(g, rahmen_m(m))
		"steg": _steg(g, rahmen_m(m), muster)
		"dach": _dach(g, d.get("steig", 0.0), d.get("form", ""), m)
		"glasdach": _glasdach(g, d.get("steig", 0.0), rahmen_m(m))
		"rampe": _rampe(g, d["steig"], d.get("form", ""), m)
		"treppe": _treppe(g, d["steig"], m)
		"stahltreppe": _stahltreppe(g, d["steig"], rahmen_m(m))
		"stegrampe": _stegrampe(g, d["steig"], rahmen_m(m))
		"wand": _wand(g.x, h, m, _durch(muster, g.x, 0.72))
		"band":
			var s := ""
			for i in g.x:
				s += "1" if (i == 1 if int(d["n"]) == 1 else i in [1, 2] if int(d["n"]) == 2 else i < 3) or (i < muster.length() and muster[i] == "1") else "0"
			_wand(g.x, h, m, _durch(s, g.x, 0.72))
		"giebel": _giebel(g.x, h, m, false)
		"giebel_um": _giebel(g.x, h, m, true)
		"fenster": _fenster(g.x, h, m, int(d["f"]), muster)
		"fassade": _fassade(g.x, h, rahmen_m(m), int(d["f"]), muster)
		"glasgiebel": _glasgiebel(g.x, h, rahmen_m(m))
		"tuer": _tuer(g.x, h, m, d["auf"], muster)
		"tor": _tor(g.x, h, m, d["auf"], muster)
		"oeffnung": _oeffnung(g.x, h, m, d["auf"])
		"leiter": _leiter(h, rahmen_m(m))
		"gelaender": _gelaender(float(g.x), h, rahmen_m(m), int(d["f"]))
		"barriere": _barriere(float(g.x))
		"zaun": _zaun(float(g.x), h)
		"saeule": _saeule(h, rahmen_m(m), int(d["f"]))
		"traeger": _traeger(float(g.x), h, rahmen_m(m), int(d["f"]))
		"strebe": _strebe(float(g.x), h, rahmen_m(m))
		"deckenlampe": _deckenlampe(h)
		"wandlampe": _wandlampe(h)
		"mastlampe": _mastlampe(h, rahmen_m(m))
		"flutlicht": _flutlicht(h, rahmen_m(m))
		"schild": _schild(float(g.x), h)
		"haengeschild": _haengeschild(float(g.x), h)
		"luefter": _luefter(rahmen_m(m))
		"regal": _regal(h, rahmen_m(m))
		"kisten": _kisten()


## Türblätter, Lüfterrad: bewegliche Teile als eigenes Netz
static func beweglich(k: String, m: String) -> Mesh:
	var key := k + "|" + m + "|beweglich"
	if not _cache.has(key):
		var b = new()
		var d := Teile.get_teil(k)
		match str(d.get("bau", "")):
			"tuer": b._blatt(d["auf"])
			"tor": b._rolltor(d["auf"])
			"luefter": b._rad()
		_cache[key] = b._fertig()["o"]
	return _cache[key]


# ---------------------------------------------------------------- Wände
## Rechteck minus Öffnungen in Rechtecke zerlegen: [x0, x1, y0, y1]
static func reste(x0: float, x1: float, y0: float, y1: float, holes: Array) -> Array:
	var ys := [y0, y1]
	for o in holes:
		for y in [o[2], o[3]]:
			if y > y0 + 1e-3 and y < y1 - 1e-3 and not ys.has(y):
				ys.append(y)
	ys.sort()
	var out := []
	for i in ys.size() - 1:
		var ya: float = ys[i]
		var yb: float = ys[i + 1]
		var cut := []
		for o in holes:
			if o[2] < yb - 1e-3 and o[3] > ya + 1e-3:
				cut.append([o[0], o[1]])
		cut.sort_custom(func(p, q): return p[0] < q[0])
		var x := x0
		for q in cut:
			if q[0] > x + 1e-3:
				out.append([x, q[0], ya, yb])
			x = maxf(x, q[1])
		if x < x1 - 1e-3:
			out.append([x, x1, ya, yb])
	# gleiche Spalten übereinander wieder verbinden
	var i := 0
	while i < out.size():
		for j in range(i + 1, out.size()):
			if absf(out[i][0] - out[j][0]) < 1e-3 and absf(out[i][1] - out[j][1]) < 1e-3 and absf(out[i][3] - out[j][2]) < 1e-3:
				out[i][3] = out[j][3]
				out.remove_at(j)
				i -= 1
				break
		i += 1
	return out


## Durchlässe für Bänder und Rohre aus dem Muster ("0120": je Kachel 0 zu, 1 Band, 2 Rohr)
func _durch(muster: String, len: int, top: float) -> Array:
	var out := []
	for i in mini(len, muster.length()):
		var x := -len * 0.5 + i
		if muster[i] == "1":
			out.append([x + 0.06, x + 0.94, 0.0, top, 1])
		elif muster[i] == "2":
			out.append([x + 0.26, x + 0.74, 0.0, minf(top, 0.56), 2])
	return out


func _wand(len: int, h: float, m: String, holes: Array, frames := true) -> void:
	var L := len * 0.5
	for r in reste(-L, L, 0.0, h, holes):
		_fuell(r[0], r[1], r[2], r[3], m, -L, L, h)
	# Sockel und Kopfleiste
	for r in reste(-L, L, 0.0, minf(0.13, h * 0.3), holes):
		box(Vector3(r[0], -0.12, -0.135), Vector3(r[1], r[3], 0.13), BETON if m == "beton" else STAHL, 0.012)
	box(Vector3(-L, h - 0.075, -0.13), Vector3(L, h, 0.125), BETON if m == "beton" else STAHL, 0.012)
	if frames:
		for o in holes:
			if o.size() > 4:
				_durchlass(o)


## Wandfüllung eines Rechtecks: Kern, Außenhaut, Innenhaut
func _fuell(x0: float, x1: float, y0: float, y1: float, m: String, wl: float, wr: float, _h: float) -> void:
	if x1 - x0 < 0.01 or y1 - y0 < 0.01:
		return
	if m == "beton":
		var xs := _teilung(x0, x1, wl, 2.0)
		var ys := _teilung(y0, y1, 0.0, 1.0) if y1 - y0 > 1.2 else [y0, y1]
		for i in xs.size() - 1:
			for j in ys.size() - 1:
				box(Vector3(xs[i], ys[j], -0.115), Vector3(xs[i + 1], ys[j + 1], 0.115), BETON, 0.014)
				if xs[i + 1] - xs[i] > 1.4 and ys[j + 1] - ys[j] > 0.7:
					for sx in [0.32, xs[i + 1] - xs[i] - 0.32]:
						for sz in [-0.1165, 0.1165]:
							shade = 0.35
							scheibe(Vector3(xs[i] + sx, (ys[j] + ys[j + 1]) * 0.5, sz), Vector3(0, 0, signf(sz)), 0.028, BETON)
							shade = 1.0
		return
	box(Vector3(x0, y0, -0.066), Vector3(x1, y1, 0.066), STAHL)
	# innen: glatte helle Kassetten
	_kassetten(x0, x1, y0, y1, 0.066, 0.098, INNEN, wl, 2.0, 2.0)
	if m == "blech":
		_trapez(x0, x1, func(_x): return y0, func(_x): return y1, -0.118, -0.072, LACK)
	else:
		_kassetten(x0, x1, y0, y1, -0.112, -0.062, LACK, wl, 1.0 if wr - wl < 1.5 else 2.0, 1.0)


static func _teilung(a: float, b: float, von: float, schritt: float) -> Array:
	var out := [a]
	var x := von + schritt * floorf((a - von) / schritt + 1.001)
	while x < b - 0.12:
		if x > a + 0.12:
			out.append(x)
		x += schritt
	out.append(b)
	return out


func _kassetten(x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, m: int, wl: float, sx: float, sy: float) -> void:
	var xs := _teilung(x0, x1, wl, sx)
	var ys := _teilung(y0, y1, 0.0, sy)
	for i in xs.size() - 1:
		for j in ys.size() - 1:
			box(Vector3(xs[i] + 0.008, ys[j] + 0.008, z0), Vector3(xs[i + 1] - 0.008, ys[j + 1] - 0.008, z1), m, 0.016)


## Trapezblech zwischen den Höhenlinien lo(x) und hi(x); za = außen, zi = Tal
func _trapez(x0: float, x1: float, lo: Callable, hi: Callable, za: float, zi: float, m: int) -> void:
	var pts := []
	var x := floorf(x0 * 4.0) / 4.0
	while x < x1 + 0.25:
		for q in [[0.0, za], [0.11, za], [0.14, zi], [0.22, zi]]:
			pts.append([x + q[0], q[1]])
		x += 0.25
	var prev = null
	for q in pts:
		if prev != null and q[0] > x0 and prev[0] < x1:
			var a: float = maxf(prev[0], x0)
			var b: float = minf(q[0], x1)
			if b - a > 1e-4:
				var w: float = q[0] - prev[0]
				var zz0: float = lerpf(prev[1], q[1], (a - prev[0]) / w)
				var zz1: float = lerpf(prev[1], q[1], (b - prev[0]) / w)
				var nrm := Vector3(zz1 - zz0, 0, -(b - a)) * (1.0 if za < zi else -1.0)
				shade = 0.8 if absf(zz0 - zi) < 0.001 and absf(zz1 - zi) < 0.001 else 1.0
				quad(Vector3(a, lo.call(a), zz0), Vector3(b, lo.call(b), zz1), Vector3(b, hi.call(b), zz1), Vector3(a, hi.call(a), zz0), nrm, m)
		prev = q
	shade = 1.0


## Rahmen um eine Öffnung
func _zarge(x0: float, x1: float, y0: float, y1: float, m: int, w := 0.06, t := 0.145, unten := true) -> void:
	box(Vector3(x0 - 0.01, y0, -t), Vector3(x0 + w, y1, t), m, 0.012)
	box(Vector3(x1 - w, y0, -t), Vector3(x1 + 0.01, y1, t), m, 0.012)
	box(Vector3(x0 - 0.01, y1 - w, -t), Vector3(x1 + 0.01, y1 + 0.01, t), m, 0.012)
	if unten:
		box(Vector3(x0 - 0.01, y0 - 0.01, -t - 0.02), Vector3(x1 + 0.01, y0 + w * 0.7, t + 0.01), m, 0.012)


func _durchlass(o: Array) -> void:
	_zarge(o[0], o[1], 0.0, o[3], WARN if int(o[4]) == 1 else ZINK, 0.055, 0.15, false)
	if int(o[4]) == 1:
		# Gummilamellen
		var k := 7
		var w: float = (o[1] - o[0] - 0.12) / k
		for i in k:
			var x: float = o[0] + 0.06 + i * w
			box(Vector3(x + 0.004, o[3] - 0.24 - 0.02 * (i % 2), -0.012), Vector3(x + w - 0.004, o[3] - 0.05, 0.012), GUMMI)
	else:
		var y: float = 0.22
		for i in 12:
			var a0 := i * TAU / 12
			var a1 := (i + 1) * TAU / 12
			var mx: float = (o[0] + o[1]) * 0.5
			for z in [-0.11, 0.11]:
				var p0 := Vector3(mx + cos(a0) * 0.17, y + sin(a0) * 0.17, z)
				var p1 := Vector3(mx + cos(a1) * 0.17, y + sin(a1) * 0.17, z)
				quad(p0, p1, p1 + (p1 - Vector3(mx, y, z)) * 0.55, p0 + (p0 - Vector3(mx, y, z)) * 0.55, Vector3(0, 0, signf(z)), GUMMI)


func _giebel(len: int, h: float, m: String, um: bool) -> void:
	var L := len * 0.5
	var hy := func(x: float) -> float: return h * clampf((x + L) / len, 0.0, 1.0)
	var k := 1.0 if h > 0.6 else 2.0
	var x := -L
	while x < L - 0.01:
		var a := x + 0.008
		var b := x + k - 0.008
		var ha: float = hy.call(x)
		var hb: float = hy.call(x + k)
		var poly := [Vector2(a, 0.0), Vector2(b, 0.0), Vector2(b, hb), Vector2(a, ha)] if not um else [Vector2(a, ha), Vector2(b, hb), Vector2(b, h), Vector2(a, h)]
		if m == "beton":
			prisma(poly, -0.115, 0.115, BETON)
		else:
			var voll := [Vector2(x, 0.0), Vector2(x + k, 0.0), Vector2(x + k, hb), Vector2(x, ha)] if not um else [Vector2(x, ha), Vector2(x + k, hb), Vector2(x + k, h), Vector2(x, h)]
			prisma(voll, -0.066, 0.066, STAHL)
			prisma(poly, 0.066, 0.098, INNEN)
			if m != "blech":
				prisma(poly, -0.112, -0.062, LACK)
		x += k
	if m == "blech":
		if um:
			_trapez(-L, L, hy, func(_x): return h, -0.118, -0.072, LACK)
		else:
			_trapez(-L, L, func(_x): return 0.0, hy, -0.118, -0.072, LACK)
	# Randprofil an der Schräge
	var rm := BETON if m == "beton" else STAHL
	var o := 0.07 if not um else -0.07
	prisma([Vector2(-L, 0.0), Vector2(L, h), Vector2(L, h - o), Vector2(-L, -o)] if um else [Vector2(-L, 0.0), Vector2(L, h), Vector2(L, h - o), Vector2(-L + o * len / h, 0.0)], -0.13, 0.125, rm)


# ---------------------------------------------------------------- Fenster
func _scheibe(x0: float, x1: float, y0: float, y1: float) -> void:
	glas(Vector3(x0, y0, 0), Vector3(x1, y0, 0), Vector3(x1, y1, 0), Vector3(x0, y1, 0))


func _fenster(len: int, h: float, m: String, f: int, muster: String) -> void:
	var fl := []
	match f:
		1: fl = [[-1.1, 1.1, 0.55, 1.65]]
		2, 3: fl = [[-1.72, 1.72, 0.55, 1.70]]
		4: fl = [[-1.55, -0.25, 0.80, 1.45], [0.25, 1.55, 0.80, 1.45]]
		5: fl = [[-0.68, 0.68, 0.55, 1.65]]
	var holes := _durch(muster, len, 0.47)
	var alle := holes.duplicate()
	alle.append_array(fl)
	_wand(len, h, m, alle, false)
	for o in holes:
		_durchlass(o)
	var rm := STAHL
	for q in fl:
		var w := 0.10 if f == 4 else 0.055
		_zarge(q[0], q[1], q[2], q[3], rm, w, 0.16 if f == 4 else 0.145)
		_scheibe(q[0] + w, q[1] - w, q[2] + w * 0.6, q[3] - w)
		if f == 2:
			for i in [1, 2]:
				var x := lerpf(q[0], q[1], i / 3.0)
				box(Vector3(x - 0.028, q[2], -0.07), Vector3(x + 0.028, q[3], 0.07), rm, 0.008)
		if f == 3:
			for i in range(1, 6):
				var x := lerpf(q[0], q[1], i / 6.0)
				box(Vector3(x - 0.016, q[2], -0.045), Vector3(x + 0.016, q[3], 0.045), rm)
			for i in [1, 2]:
				var y := lerpf(q[2], q[3], i / 3.0)
				box(Vector3(q[0], y - 0.016, -0.04), Vector3(q[1], y + 0.016, 0.04), rm)
		if f == 4:
			for i in range(1, 5):
				var x := lerpf(q[0], q[1], i / 5.0)
				stab(Vector3(x, q[2], -0.10), Vector3(x, q[3], -0.10), 0.018, ZINK, 6)
			for sx in [q[0] + 0.05, q[1] - 0.05]:
				for sy in [q[2] + 0.05, q[3] - 0.05]:
					scheibe(Vector3(sx, sy, -0.1615), Vector3.FORWARD, 0.018, ZINK, 6)
		if f == 1 or f == 5:
			box(Vector3((q[0] + q[1]) * 0.5 - 0.02, q[2], -0.05), Vector3((q[0] + q[1]) * 0.5 + 0.02, q[3], 0.05), rm)


func _fassade(len: int, h: float, rm: int, f: int, muster: String) -> void:
	var L := len * 0.5
	var holes := _durch(muster, len, 0.72)
	box(Vector3(-L, h - 0.08, -0.10), Vector3(L, h, 0.10), rm, 0.012)
	for r in reste(-L, L, 0.0, 0.10, holes):
		box(Vector3(r[0], -0.12, -0.12), Vector3(r[1], 0.10, 0.12), rm, 0.012)
	for s in [-1.0, 1.0]:
		box(Vector3(-0.045 + s * (L - 0.045), 0.0, -0.10), Vector3(0.045 + s * (L - 0.045), h, 0.10), rm, 0.012)
	var k := {1: 1, 3: 3, 4: 1}.get(f, 1) as int
	for i in range(1, k):
		var x := lerpf(-L, L, float(i) / k)
		box(Vector3(x - 0.03, 0.0, -0.085), Vector3(x + 0.03, h, 0.085), rm, 0.01)
	if f == 1:
		box(Vector3(-L, 1.12, -0.05), Vector3(L, 1.16, 0.05), rm, 0.008)
		if len > 2:
			box(Vector3(-0.022, 0.0, -0.06), Vector3(0.022, h, 0.06), rm, 0.008)
	if f == 4:
		for s in [-1.0, 1.0]:
			stab(Vector3(-L * s, 0.1, 0.045), Vector3(L * s, h - 0.08, 0.045), 0.035, rm, 8)
		stab(Vector3(0, h * 0.5, -0.06), Vector3(0, h * 0.5, 0.11), 0.11, rm, 12)
	for r in reste(-L + 0.05, L - 0.05, 0.08, h - 0.06, holes):
		_scheibe(r[0], r[1], r[2], r[3])
	for o in holes:
		_durchlass(o)


func _glasgiebel(len: int, h: float, rm: int) -> void:
	var L := len * 0.5
	prisma([Vector2(-L, 0.0), Vector2(L, h), Vector2(L, h - 0.09), Vector2(-L + 0.09 * len / h, 0.0)], -0.10, 0.10, rm)
	box(Vector3(-L + 0.2, 0.0, -0.10), Vector3(L, 0.07, 0.10), rm, 0.01)
	for i in [1, 2, 3, 4]:
		var x: float = -L + i
		var w := 0.045 if i == 4 else 0.025
		box(Vector3(x - w * (2.0 if i == 4 else 1.0), 0.0, -0.08), Vector3(x + (0.0 if i == 4 else w), h * (x + L) / len - 0.03, 0.08), rm)
	glas(Vector3(-L + 0.3, 0.05, 0), Vector3(L - 0.03, 0.05, 0), Vector3(L - 0.03, h - 0.05, 0), Vector3(-L + 0.3, h * 0.3 / len, 0))


# ---------------------------------------------------------------- Türen
func _tuer(len: int, h: float, m: String, auf: Array, muster: String) -> void:
	var a: float = auf[0] - len * 0.5
	var b: float = auf[1] - len * 0.5
	var t: float = auf[2]
	var durch := _durch(muster, len, 0.72).filter(func(o): return o[1] <= a or o[0] >= b)
	var holes := durch.duplicate()
	holes.append([a, b, 0.0, t])
	_wand(len, h, m, holes, false)
	for o in durch:
		_durchlass(o)
	_zarge(a, b, 0.0, t, STAHL, 0.06, 0.16, false)
	box(Vector3(a, -0.02, -0.16), Vector3(b, 0.012, 0.16), WARN)
	# Leuchtband über der Tür, auf beiden Seiten
	for s in [-1.0, 1.0]:
		box(Vector3(a + 0.18, t + 0.035, s * 0.135 - 0.02), Vector3(b - 0.18, t + 0.075, s * 0.135 + 0.02), CYAN, 0.006)
		box(Vector3(b + 0.10, 0.62, s * 0.125 - 0.02), Vector3(b + 0.20, 0.78, s * 0.125 + 0.02), STAHL, 0.01)
		box(Vector3(b + 0.125, 0.70, s * 0.148 - 0.003), Vector3(b + 0.175, 0.75, s * 0.148 + 0.003), CYAN)


## ein Türflügel (halbe Breite), Ursprung = innere Kante unten in der Öffnungsmitte
func _blatt(auf: Array) -> void:
	var w: float = (auf[1] - auf[0]) * 0.5
	var t: float = auf[2]
	box(Vector3(0.004, 0.012, -0.045), Vector3(w, t - 0.04, 0.045), LACK, 0.012)
	for s in [-1.0, 1.0]:
		box(Vector3(0.09, 0.16, s * 0.045 - 0.006), Vector3(w - 0.09, 0.50, s * 0.045 + 0.006), STAHL, 0.006)
		box(Vector3(0.12, 0.72, s * 0.045 - 0.006), Vector3(w - 0.12, 1.10, s * 0.045 + 0.006), GUMMI, 0.006)
		box(Vector3(0.015, 0.55, s * 0.045 - 0.008), Vector3(w - 0.02, 0.62, s * 0.045 + 0.008), WARN)
	box(Vector3(0.0, 0.012, -0.05), Vector3(0.02, t - 0.04, 0.05), GUMMI)


func _tor(len: int, h: float, m: String, auf: Array, muster: String) -> void:
	var a: float = auf[0] - len * 0.5
	var b: float = auf[1] - len * 0.5
	var t: float = auf[2]
	_wand(len, h, m, [[a, b, 0.0, t]], false)
	_zarge(a, b, 0.0, t, WARN, 0.07, 0.165, false)
	box(Vector3(a, -0.02, -0.16), Vector3(b, 0.012, 0.16), WARN)
	# Kasten für die Rolle
	box(Vector3(a - 0.05, t - 0.02, 0.10), Vector3(b + 0.05, minf(t + 0.24, h - 0.03), 0.34), STAHL, 0.03)
	for x in [a + 0.35, b - 0.35]:
		stab(Vector3(x, t + 0.12, -0.13), Vector3(x, t + 0.12, -0.20), 0.05, CYAN, 10)


## Lamellen des Rolltors; Ursprung = Oberkante der Öffnung, hängt nach unten
func _rolltor(auf: Array) -> void:
	var w: float = (auf[1] - auf[0]) * 0.5
	var t: float = auf[2]
	var k := int(t / 0.17)
	for i in k:
		var y0 := -t + 0.012 + i * (t - 0.02) / k
		box(Vector3(-w + 0.03, y0, 0.045), Vector3(w - 0.03, y0 + (t - 0.02) / k - 0.008, 0.095), WARN if i == 0 else LACK, 0.014)


func _oeffnung(len: int, h: float, m: String, auf: Array) -> void:
	var a: float = auf[0] - len * 0.5
	var b: float = auf[1] - len * 0.5
	_wand(len, h, m, [[a, b, 0.0, auf[2]]], false)
	_zarge(a, b, 0.0, auf[2], WARN if len > 2 else STAHL, 0.07, 0.15, false)


# ---------------------------------------------------------------- Böden
func boden_m(m: String) -> int:
	return {"beton": BETON, "riffel": RIFFEL, "lack": LACK, "asphalt": ASPHALT}.get(m, BETON)


## muster "u" = am Boden (dick, ohne Unterseite), sonst Zwischendecke mit Trägern
func _boden(g: Vector2i, m: String, muster: String, loch: Rect2i) -> void:
	var w := g.x * 0.5
	var d := g.y * 0.5
	var bm := boden_m(m)
	var dick := 0.5 if muster == "u" else 0.14
	var holes := []
	if loch.has_area():
		holes.append([loch.position.x - w, loch.end.x - w, loch.position.y - d, loch.end.y - d])
	var schritt := 2.0 if m in ["beton", "lack", "asphalt"] else 1.0
	for r in reste(-w, w, -d, d, holes):
		var xs := _teilung(r[0], r[1], -w, schritt)
		var zs := _teilung(r[2], r[3], -d, schritt)
		for i in xs.size() - 1:
			for j in zs.size() - 1:
				var a := Vector3(xs[i], -0.09, zs[j])
				var b := Vector3(xs[i + 1], 0.0, zs[j + 1])
				if m == "lack":
					# beschichtete Fläche mit schmaler Betonfuge am Plattenrand
					box(a, b, BETON, 0.01)
					quad(Vector3(a.x + 0.03, 0.002, a.z + 0.03), Vector3(b.x - 0.03, 0.002, a.z + 0.03), Vector3(b.x - 0.03, 0.002, b.z - 0.03), Vector3(a.x + 0.03, 0.002, b.z - 0.03), Vector3.UP, LACK)
				else:
					box(a, b, bm, 0.006 if m == "asphalt" else 0.012)
		box(Vector3(r[0], -dick, r[2]), Vector3(r[1], -0.085, r[3]), BETON if muster == "u" else STAHL)
	if muster != "u":
		# Unterseite: Trapezblech mit Trägern
		for r in reste(-w, w, -d, d, holes):
			var alt := tf
			tf = tf * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, -0.14, 0))
			_trapez(r[0], r[1], func(_x): return r[2], func(_x): return r[3], 0.03, 0.0, ZINK)
			tf = alt
		for x in [-w + 0.06, w - 0.06]:
			box(Vector3(x - 0.06, -0.26, -d), Vector3(x + 0.06, -0.10, d), STAHL, 0.01)
		for z in [-d + 0.06, d - 0.06]:
			box(Vector3(-w, -0.26, z - 0.06), Vector3(w, -0.10, z + 0.06), STAHL, 0.01)
	if loch.has_area():
		var q: Array = holes[0]
		for s in [[q[0], q[1], q[2] - 0.07, q[2]], [q[0], q[1], q[3], q[3] + 0.07], [q[0] - 0.07, q[0], q[2] - 0.07, q[3] + 0.07], [q[1], q[1] + 0.07, q[2] - 0.07, q[3] + 0.07]]:
			box(Vector3(s[0], -0.27, s[2]), Vector3(s[1], 0.006, s[3]), WARN)


func _rost(x0: float, x1: float, z0: float, z1: float, y: float) -> void:
	quad(Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1), Vector3.UP, ROST)
	quad(Vector3(x0, y - 0.03, z0), Vector3(x1, y - 0.03, z0), Vector3(x1, y - 0.03, z1), Vector3(x0, y - 0.03, z1), Vector3.DOWN, ROST)


func _gitter(g: Vector2i, rm: int) -> void:
	var w := g.x * 0.5
	var d := g.y * 0.5
	_rost(-w, w, -d, d, 0.0)
	for x in g.x / 2 + 1:
		var xx := clampf(-w + x * 2.0, -w + 0.045, w - 0.045)
		box(Vector3(xx - 0.045, -0.20, -d), Vector3(xx + 0.045, -0.032, d), rm, 0.01)
	for z in g.y / 2 + 1:
		var zz := clampf(-d + z * 2.0, -d + 0.045, d - 0.045)
		box(Vector3(-w, -0.18, zz - 0.045), Vector3(w, -0.034, zz + 0.045), rm, 0.01)


func _glasboden(g: Vector2i, rm: int) -> void:
	var w := g.x * 0.5
	var d := g.y * 0.5
	for x in g.x / 2 + 1:
		var xx := clampf(-w + x * 2.0, -w + 0.05, w - 0.05)
		box(Vector3(xx - 0.05, -0.20, -d), Vector3(xx + 0.05, 0.004, d), rm, 0.01)
	for z in g.y / 2 + 1:
		var zz := clampf(-d + z * 2.0, -d + 0.05, d - 0.05)
		box(Vector3(-w, -0.20, zz - 0.05), Vector3(w, 0.003, zz + 0.05), rm, 0.01)
	glas(Vector3(-w, -0.01, -d), Vector3(w, -0.01, -d), Vector3(w, -0.01, d), Vector3(-w, -0.01, d))


func _rahmenboden(g: Vector2i, rm: int) -> void:
	var w := g.x * 0.5
	var d := g.y * 0.5
	_rost(-w, w, -d, d, 0.0)
	for y in [-0.035, -0.47]:
		for x in [-w + 0.05, 0.0, w - 0.05]:
			box(Vector3(x - 0.04, y - 0.05, -d), Vector3(x + 0.04, y, d), rm, 0.01)
		for z in [-d + 0.05, 0.0, d - 0.05]:
			box(Vector3(-w, y - 0.05, z - 0.04), Vector3(w, y, z + 0.04), rm, 0.01)
	for s in [-1.0, 0.0, 1.0]:
		for i in 4:
			var a := -2.0 + i
			var y0 := -0.08 if i % 2 == 0 else -0.48
			var y1 := -0.48 if i % 2 == 0 else -0.08
			stab(Vector3(a, y0, s * (d - 0.05)), Vector3(a + 1.0, y1, s * (d - 0.05)), 0.028, rm, 6)
			stab(Vector3(s * (w - 0.05), y0, a), Vector3(s * (w - 0.05), y1, a + 1.0), 0.028, rm, 6)


# ---------------------------------------------------------------- Geländer und Stege
## Geländer entlang x von a nach b (dürfen verschieden hoch sein), z = Lage
func _reling(a: Vector3, b: Vector3, h: float, m: int, f := 1, enden := true) -> void:
	var L := a.distance_to(b)
	var k := maxi(1, int(round(L / (1.0 if f == 1 else 0.8))))
	for i in k + 1:
		if not enden and (i == 0 or i == k):
			continue
		var p := a.lerp(b, float(i) / k)
		stab(p, p + Vector3(0, h - 0.02, 0), 0.022 if f == 1 else 0.032, m, 4 if f == 1 else 8)
	stab(a + Vector3(0, h - 0.02, 0), b + Vector3(0, h - 0.02, 0), 0.028 if f == 1 else 0.038, m, 8)
	for y in ([0.34, 0.68] if f == 1 else [0.50]):
		stab(a + Vector3(0, h * y, 0), b + Vector3(0, h * y, 0), 0.012 if f == 1 else 0.026, m, 6)
	# Fußleiste
	var d := (b - a).normalized() * 0.0
	var u := Vector3(0, 0.07, 0)
	var s := (b - a).cross(Vector3.UP).normalized() * 0.01
	for q in [1.0, -1.0]:
		quad(a + s * q + d, b + s * q, b + s * q + u, a + s * q + u, s * q, m)


func _gelaender(len: float, h: float, m: int, f: int) -> void:
	var L := len * 0.5
	if f == 3:
		var k := int(len)
		for i in k + 1:
			var x := clampf(-L + i, -L + 0.03, L - 0.03)
			box(Vector3(x - 0.022, 0, -0.022), Vector3(x + 0.022, h - 0.02, 0.022), m, 0.006)
		stab(Vector3(-L, h - 0.02, 0), Vector3(L, h - 0.02, 0), 0.026, m, 8)
		glas(Vector3(-L, 0.05, 0), Vector3(L, 0.05, 0), Vector3(L, h - 0.05, 0), Vector3(-L, h - 0.05, 0))
		return
	_reling(Vector3(-L + 0.03, 0, 0), Vector3(L - 0.03, 0, 0), h, m, f)


## muster: Geländer je Seite (vorne, rechts, hinten, links), Ziffern wie bei Bauwerk.steg_seiten
func _steg(g: Vector2i, m: int, muster: String) -> void:
	var w := g.x * 0.5
	var d := g.y * 0.5
	_rost(-w, w, -d, d, 0.0)
	for s in [-1.0, 1.0]:
		box(Vector3(s * (w - 0.03) - 0.03, -0.16, -d), Vector3(s * (w - 0.03) + 0.03, 0.005, d), m, 0.008)
		box(Vector3(-w, -0.16, s * (d - 0.03) - 0.03), Vector3(w, 0.004, s * (d - 0.03) + 0.03), m, 0.008)
	box(Vector3(-w, -0.14, -0.03), Vector3(w, -0.034, 0.03), m)
	var i := 0.035
	var ecke := [Vector3(-w + i, 0, -d + i), Vector3(w - i, 0, -d + i), Vector3(w - i, 0, d - i), Vector3(-w + i, 0, d - i)]
	for q in 4:
		if q >= muster.length() or muster[q] == "0":
			continue
		var von: Vector3 = ecke[q]
		var bis: Vector3 = ecke[(q + 1) % 4]
		var halb := (von + bis) * 0.5
		_reling(halb if muster[q] == "3" else von, halb if muster[q] == "2" else bis, 0.55, m)


# ---------------------------------------------------------------- Dächer, Rampen
## Punkt auf der (geneigten) Fläche: u, v = 0..1
func _pt(g: Vector2i, steig: float, form: String, u: float, w: float, y: float) -> Vector3:
	return Vector3((u - 0.5) * g.x, y + steig * preload("res://scripts/bau/bauwerk.gd").slope_f(form, u, w), (0.5 - w) * g.y)


## Hälften der Fläche mit einheitlicher Neigung: [Ecken in (u, v), Rippen quer?]
static func _teile_uv(form: String) -> Array:
	match form:
		"aussen": return [[[Vector2(0, 0), Vector2(1, 0), Vector2(1, 1)], false], [[Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)], true]]
		"innen": return [[[Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)], false], [[Vector2(0, 0), Vector2(1, 0), Vector2(1, 1)], true]]
		"doppelt": return [[[Vector2(0, 0), Vector2(1, 0), Vector2(1, 0.5), Vector2(0, 0.5)], false], [[Vector2(0, 0.5), Vector2(1, 0.5), Vector2(1, 1), Vector2(0, 1)], false]]
	return [[[Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)], false]]


func _dach(g: Vector2i, steig: float, form: String, m: String) -> void:
	var dick := Teile.DACH
	var top := {"blech": LACK, "bitumen": BITUMEN, "beton": BETON}.get(m, LACK) as int
	var tief := 0.045 if m == "blech" else 0.0
	for q in _teile_uv(form):
		var p: Array = q[0]
		var o := p.map(func(e): return _pt(g, steig, form, e.x, e.y, dick - tief))
		var u := p.map(func(e): return _pt(g, steig, form, e.x, e.y, 0.0))
		var ce := Vector3(0, -50, 0)
		if m == "blech":
			shade = 0.82
		flaeche(o, ce, top)
		shade = 1.0
		flaeche(u, Vector3(0, 50, 0), INNEN)
		if m == "blech":
			_rippen(g, steig, form, p, q[1], dick)
	# Stirnflächen und Randprofil
	for s in [[Vector2(0, 0), Vector2(1, 0), Vector3(0, 0, 1)], [Vector2(1, 0), Vector2(1, 1), Vector3(1, 0, 0)], [Vector2(1, 1), Vector2(0, 1), Vector3(0, 0, -1)], [Vector2(0, 1), Vector2(0, 0), Vector3(-1, 0, 0)]]:
		var k := 1
		for i in k:
			var a: Vector2 = s[0]
			var b: Vector2 = s[1]
			quad(_pt(g, steig, form, a.x, a.y, 0.0), _pt(g, steig, form, b.x, b.y, 0.0), _pt(g, steig, form, b.x, b.y, dick), _pt(g, steig, form, a.x, a.y, dick), s[2], STAHL if m != "beton" else BETON)
	# Pfetten auf der Unterseite
	if form == "":
		for w in [0.03, 0.5, 0.97]:
			var a := _pt(g, steig, form, 0.0, w, 0.0)
			var b := _pt(g, steig, form, 1.0, w, 0.0)
			box(Vector3(a.x, a.y - 0.12, a.z - 0.035), Vector3(b.x, a.y + 0.01, a.z + 0.035), STAHL)
	if m == "bitumen" and form == "":
		for i in range(1, 4):
			var w := i / 4.0
			var a := _pt(g, steig, form, 0.0, w, dick)
			var b := _pt(g, steig, form, 1.0, w, dick)
			var e := (_pt(g, steig, form, 0.0, w + 0.01, dick) - a)
			var nn := e.cross(b - a).normalized()
			nn = nn if nn.y > 0.0 else -nn
			shade = 0.7
			quad(a - e + nn * 0.006, b - e + nn * 0.006, b + e + nn * 0.006, a + e + nn * 0.006, nn, BITUMEN)
			shade = 1.0


## Rippen des Trapezblechs den Hang hinauf, an der Diagonale abgeschnitten
func _rippen(g: Vector2i, steig: float, form: String, p: Array, quer: bool, dick: float) -> void:
	var br := g.x if not quer else g.y
	var k := br * 4
	for i in k:
		var s0 := (i + 0.06) / k
		var s1 := (i + 0.56) / k
		var f := 0.10 / k
		var bahn := []
		for s: float in [s0, s0 + f, s1 - f, s1]:
			# Bereich entlang des Hangs, der bei s zur Hälfte gehört
			var lo := 0.0
			var hi := 1.0
			if form == "aussen":
				hi = s
			elif form == "innen":
				lo = s
			elif form == "doppelt":
				lo = p[0].y
				hi = p[2].y
			bahn.append([s, lo, hi])
		var y := [dick - 0.045, dick, dick, dick - 0.045]
		var P := func(s: float, t: float, yy: float) -> Vector3:
			return _pt(g, steig, form, s, t, yy) if not quer else _pt(g, steig, form, t, s, yy)
		for j in 3:
			var a: Vector3 = P.call(bahn[j][0], bahn[j][1], y[j])
			var b: Vector3 = P.call(bahn[j + 1][0], bahn[j + 1][1], y[j + 1])
			var d: Vector3 = P.call(bahn[j + 1][0], bahn[j + 1][2], y[j + 1])
			var e: Vector3 = P.call(bahn[j][0], bahn[j][2], y[j])
			flaeche([a, b, d, e], (a + b + d + e) * 0.25 + Vector3(0, -5, 0) + (Vector3.ZERO if j == 1 else (P.call((s0 + s1) * 0.5, 0.5, 0.0) - P.call(bahn[j][0], 0.5, 0.0)) * 0.5), LACK)


func _glasdach(g: Vector2i, steig: float, m: int) -> void:
	var dick := Teile.DACH
	var P := func(u: float, w: float, y: float) -> Vector3: return _pt(g, steig, "", u, w, y)
	glas(P.call(0.0, 0.0, dick * 0.7), P.call(1.0, 0.0, dick * 0.7), P.call(1.0, 1.0, dick * 0.7), P.call(0.0, 1.0, dick * 0.7))
	for i in 5:
		var u := clampf(i / 4.0, 0.012, 0.988)
		var a: Vector3 = P.call(u, 0.0, dick * 0.5)
		var b: Vector3 = P.call(u, 1.0, dick * 0.5)
		var hh := Vector3(0, dick * 0.55, 0)
		var s := Vector3(0.045 if i in [0, 4] else 0.028, 0, 0)
		for q in [[-s, Vector3.LEFT], [s, Vector3.RIGHT]]:
			quad(a + q[0] - hh, b + q[0] - hh, b + q[0] + hh, a + q[0] + hh, q[1], m)
		flaeche([a - s + hh, a + s + hh, b + s + hh, b - s + hh], a - Vector3(0, 9, 0), m)
		flaeche([a - s - hh, a + s - hh, b + s - hh, b - s - hh], a + Vector3(0, 9, 0), m)
		quad(a - s - hh, a + s - hh, a + s + hh, a - s + hh, Vector3.BACK, m)
		quad(b - s - hh, b + s - hh, b + s + hh, b - s + hh, Vector3.FORWARD, m)
	for w in [0.012, 0.5, 0.988]:
		var a: Vector3 = P.call(0.0, w, 0.0)
		var b: Vector3 = P.call(1.0, w, 0.0)
		box(Vector3(a.x, a.y - 0.02, a.z - 0.045), Vector3(b.x, a.y + dick * 0.9, a.z + 0.045), m, 0.008)


func _rampe(g: Vector2i, steig: float, form: String, m: String) -> void:
	var top := boden_m(m)
	for q in _teile_uv(form):
		flaeche(q[0].map(func(e): return _pt(g, steig, form, e.x, e.y, 0.003)), Vector3(0, -90, 0), top)
	var w := g.x * 0.5
	var d := g.y * 0.5
	quad(Vector3(-w, 0, -d), Vector3(w, 0, -d), Vector3(w, 0, d), Vector3(-w, 0, d), Vector3.DOWN, BETON)
	var ecken := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	var nn := [Vector3.BACK, Vector3.RIGHT, Vector3.FORWARD, Vector3.LEFT]
	for i in 4:
		var a: Vector2 = ecken[i]
		var b: Vector2 = ecken[(i + 1) % 4]
		var k := 2 if form == "doppelt" else 1
		for j in k:
			var p0 := a.lerp(b, float(j) / k)
			var p1 := a.lerp(b, float(j + 1) / k)
			var u0 := _pt(g, 0.0, "", p0.x, p0.y, 0.0)
			var u1 := _pt(g, 0.0, "", p1.x, p1.y, 0.0)
			flaeche([u0, u1, _pt(g, steig, form, p1.x, p1.y, 0.003), _pt(g, steig, form, p0.x, p0.y, 0.003)], (u0 + u1) * 0.5 - nn[i], BETON) if (_pt(g, steig, form, p1.x, p1.y, 0.0).y > 0.001) else flaeche([u0, u1, _pt(g, steig, form, p0.x, p0.y, 0.003)], (u0 + u1) * 0.5 - nn[i], BETON)
	if form == "":
		# Randmarkierung
		for s in [0.012, 0.988]:
			flaeche([_pt(g, steig, form, s - 0.012, 0.0, 0.006), _pt(g, steig, form, s + 0.012, 0.0, 0.006), _pt(g, steig, form, s + 0.012, 1.0, 0.006), _pt(g, steig, form, s - 0.012, 1.0, 0.006)], Vector3(0, -90, 0), WARN)


func _treppe(g: Vector2i, steig: float, m: String) -> void:
	var k := int(round(steig / 0.095))
	var w := g.x * 0.5
	var d := g.y * 0.5
	var top := boden_m(m)
	for i in k:
		var z0 := d - float(i) / k * g.y
		var z1 := d - float(i + 1) / k * g.y
		var y := float(i + 1) / k * steig
		box(Vector3(-w, maxf(0.0, y - 0.35), z1 - 0.02), Vector3(w, y, z0), top, 0.008)
	flaeche([Vector3(-w, 0, d), Vector3(-w, 0, -d), Vector3(-w, steig - 0.12, -d)], Vector3(5, 0, 0), BETON)
	flaeche([Vector3(w, 0, d), Vector3(w, 0, -d), Vector3(w, steig - 0.12, -d)], Vector3(-5, 0, 0), BETON)
	quad(Vector3(-w, 0, -d), Vector3(w, 0, -d), Vector3(w, steig - 0.02, -d), Vector3(-w, steig - 0.02, -d), Vector3.FORWARD, BETON)


func _stahltreppe(g: Vector2i, steig: float, m: int) -> void:
	var w := g.x * 0.5
	var d := g.y * 0.5
	var k := int(round(steig / 0.095))
	for i in k:
		var z := d - (i + 0.5) / k * g.y
		var y := (i + 1.0) / k * steig
		box(Vector3(-w + 0.09, y - 0.03, z - 0.115), Vector3(w - 0.09, y, z + 0.095), RIFFEL, 0.006)
	for s in [-1.0, 1.0]:
		var x: float = s * (w - 0.06)
		prisma_x([Vector2(d, 0.0), Vector2(d - 0.30, 0.0), Vector2(-d, steig - 0.30 * steig / g.y - 0.02), Vector2(-d, steig + 0.02), Vector2(-d + 0.02, steig + 0.03), Vector2(d, 0.10)], x - 0.03, x + 0.03, m)
		_reling(Vector3(x, 0.06, d - 0.06), Vector3(x, steig, -d + 0.04), 0.55, m)


func _stegrampe(g: Vector2i, steig: float, m: int) -> void:
	var w := g.x * 0.5
	var d := g.y * 0.5
	var a := [_pt(g, steig, "", 0, 0, 0.004), _pt(g, steig, "", 1, 0, 0.004), _pt(g, steig, "", 1, 1, 0.004), _pt(g, steig, "", 0, 1, 0.004)]
	flaeche(a, Vector3(0, -90, 0), ROST)
	flaeche(a.map(func(p): return p - Vector3(0, 0.03, 0)), Vector3(0, 90, 0), ROST)
	for s in [-1.0, 1.0]:
		var x: float = s * (w - 0.04)
		prisma_x([Vector2(d, 0.0), Vector2(d, 0.02), Vector2(-d, steig + 0.01), Vector2(-d, steig - 0.16), Vector2(d - 0.6, 0.0)], x - 0.03, x + 0.03, m)
		_reling(Vector3(x, 0.02, d - 0.05), Vector3(x, steig, -d + 0.04), 0.55, m)
	for i in 5:
		var z := d - (i + 0.5) / 5.0 * g.y
		var y := (i + 0.5) / 5.0 * steig
		box(Vector3(-w, y - 0.10, z - 0.03), Vector3(w, y - 0.035, z + 0.03), m)


## konvexes Vieleck (z, y) zwischen x0 und x1
func prisma_x(p: Array, x0: float, x1: float, m: int) -> void:
	var mid := Vector2.ZERO
	for q: Vector2 in p:
		mid += q / p.size()
	var ce := Vector3((x0 + x1) * 0.5, mid.y, mid.x)
	for x in [x0, x1]:
		var f := p.map(func(q): return Vector3(x, q.y, q.x))
		var nrm := Vector3(signf(x - ce.x), 0, 0)
		for i in range(1, f.size() - 1):
			tri(f[0], f[i], f[i + 1], nrm, m)
	for i in p.size():
		var a: Vector2 = p[i]
		var b: Vector2 = p[(i + 1) % p.size()]
		if a.distance_to(b) > 1e-4:
			flaeche([Vector3(x0, a.y, a.x), Vector3(x0, b.y, b.x), Vector3(x1, b.y, b.x), Vector3(x1, a.y, a.x)], ce, m)


func _leiter(h: float, m: int) -> void:
	for s in [-1.0, 1.0]:
		box(Vector3(s * 0.21 - 0.02, 0, 0.145), Vector3(s * 0.21 + 0.02, h, 0.20), m, 0.006)
		box(Vector3(s * 0.21 - 0.02, h * 0.25, 0.0), Vector3(s * 0.21 + 0.02, h * 0.25 + 0.04, 0.15), m)
		box(Vector3(s * 0.21 - 0.02, h * 0.75, 0.0), Vector3(s * 0.21 + 0.02, h * 0.75 + 0.04, 0.15), m)
	var k := int(h / 0.16)
	for i in k:
		stab(Vector3(-0.2, (i + 0.5) * h / k, 0.172), Vector3(0.2, (i + 0.5) * h / k, 0.172), 0.014, ZINK, 6)


func _barriere(len: float) -> void:
	var L := len * 0.5
	var pr := [Vector2(0.17, 0.0), Vector2(0.17, 0.05), Vector2(0.10, 0.17), Vector2(0.06, 0.45), Vector2(-0.06, 0.45), Vector2(-0.10, 0.17), Vector2(-0.17, 0.05), Vector2(-0.17, 0.0)]
	# Profil entlang x, an den Enden gefast
	for i in pr.size():
		var a: Vector2 = pr[i]
		var b: Vector2 = pr[(i + 1) % pr.size()]
		flaeche([Vector3(-L + 0.02, a.y, a.x), Vector3(L - 0.02, a.y, a.x), Vector3(L - 0.02, b.y, b.x), Vector3(-L + 0.02, b.y, b.x)], Vector3(0, 0.2, 0), WARN if i in [2, 4] else BETON)
	for s in [-1.0, 1.0]:
		var x: float = s * (L - 0.02)
		for q in [[0, 1, 6, 7], [1, 2, 5, 6], [2, 3, 4, 5]]:
			var f: Array = q.map(func(j): return Vector3(x, pr[j].y, pr[j].x))
			quad(f[0], f[1], f[2], f[3], Vector3(s, 0, 0), BETON)


func _zaun(len: float, h: float) -> void:
	var L := len * 0.5
	for x in [-L + 0.05, L - 0.05]:
		stab(Vector3(x, 0.02, 0), Vector3(x, h, 0), 0.022, ZINK, 8)
		box(Vector3(x - 0.10, 0, -0.22), Vector3(x + 0.10, 0.09, 0.22), GUMMI, 0.02)
	for y in [0.12, h - 0.02]:
		stab(Vector3(-L + 0.05, y, 0), Vector3(L - 0.05, y, 0), 0.018, ZINK, 8)
	for s in [-1.0, 1.0]:
		quad(Vector3(-L + 0.05, 0.12, s * 0.003), Vector3(L - 0.05, 0.12, s * 0.003), Vector3(L - 0.05, h - 0.02, s * 0.003), Vector3(-L + 0.05, h - 0.02, s * 0.003), Vector3(0, 0, s), ROST)
		box(Vector3(-L + 0.10, h * 0.55, s * 0.012 - 0.004), Vector3(L - 0.10, h * 0.70, s * 0.012 + 0.004), WARN)


# ---------------------------------------------------------------- Säulen und Träger
func _saeule(h: float, m: int, f: int) -> void:
	match f:
		1:
			box(Vector3(-0.22, 0.0, -0.22), Vector3(0.22, h, 0.22), BETON, 0.03)
			box(Vector3(-0.28, 0.0, -0.28), Vector3(0.28, 0.12, 0.28), BETON, 0.02)
			box(Vector3(-0.28, h - 0.12, -0.28), Vector3(0.28, h, 0.28), BETON, 0.02)
			for s in [Vector3(-0.22, 0, -0.22), Vector3(0.18, 0, -0.22), Vector3(-0.22, 0, 0.18), Vector3(0.18, 0, 0.18)]:
				box(s + Vector3(-0.006, 0.12, -0.006), s + Vector3(0.046, 0.62, 0.046), WARN)
		2:
			for s in [-1.0, 1.0]:
				box(Vector3(-0.14, 0.0, s * 0.125 - 0.018), Vector3(0.14, h, s * 0.125 + 0.018), m, 0.006)
			box(Vector3(-0.014, 0.0, -0.12), Vector3(0.014, h, 0.12), m)
			for y in [0.0, h - 0.035]:
				box(Vector3(-0.21, y, -0.21), Vector3(0.21, y + 0.035, 0.21), m, 0.008)
			for sx in [-0.17, 0.17]:
				for sz in [-0.17, 0.17]:
					stab(Vector3(sx, 0.03, sz), Vector3(sx, 0.065, sz), 0.022, ZINK, 6)
		3:
			var r := 0.19
			for sx in [-r, r]:
				for sz in [-r, r]:
					box(Vector3(sx - 0.028, 0.0, sz - 0.028), Vector3(sx + 0.028, h, sz + 0.028), m, 0.006)
			var k := int(round(h / 0.4))
			for i in k:
				var y0 := i * h / k
				var y1 := (i + 1) * h / k
				for s in [-r, r]:
					var q := 1.0 if i % 2 == 0 else -1.0
					stab(Vector3(-r * q, y0, s), Vector3(r * q, y1, s), 0.016, m, 6)
					stab(Vector3(s, y0, -r * q), Vector3(s, y1, r * q), 0.016, m, 6)
			for y in [0.0, h - 0.04]:
				box(Vector3(-r - 0.03, y, -r - 0.03), Vector3(r + 0.03, y + 0.04, r + 0.03), m, 0.008)


func _traeger(len: float, h: float, m: int, f: int) -> void:
	var L := len * 0.5
	if f == 1:
		for y in [0.0, h - 0.045]:
			box(Vector3(-L, y, -0.13), Vector3(L, y + 0.045, 0.13), m, 0.008)
		box(Vector3(-L, 0.04, -0.016), Vector3(L, h - 0.04, 0.016), m)
		for i in 5:
			var x := clampf(-L + i, -L + 0.012, L - 0.012)
			box(Vector3(x - 0.012, 0.04, -0.12), Vector3(x + 0.012, h - 0.04, 0.12), m)
		return
	for y in [0.0, h - 0.06]:
		for s in [-0.09, 0.09]:
			box(Vector3(-L, y, s - 0.028), Vector3(L, y + 0.06, s + 0.028), m, 0.006)
	var k := 8
	for i in k:
		var x0 := -L + i * len / k
		var x1 := x0 + len / k
		stab(Vector3(x0, 0.04 if i % 2 == 0 else h - 0.04, 0), Vector3(x1, h - 0.04 if i % 2 == 0 else 0.04, 0), 0.026, m, 6)


func _strebe(len: float, h: float, m: int) -> void:
	var L := len * 0.5
	stab(Vector3(-L + 0.05, 0.05, 0), Vector3(L - 0.05, h - 0.05, 0), 0.045, m, 8)
	for s in [-1.0, 1.0]:
		var y := 0.0 if s < 0 else h - 0.2
		box(Vector3(s * (L - 0.1) - 0.1, y, -0.02), Vector3(s * (L - 0.1) + 0.1, y + 0.2, 0.02), m, 0.006)


# ---------------------------------------------------------------- Licht, Schilder, Zubehör
func _deckenlampe(h: float) -> void:
	for s in [-0.3, 0.3]:
		stab(Vector3(s, 0.12, 0), Vector3(s, h, 0), 0.008, STAHL, 6)
	box(Vector3(-0.46, 0.04, -0.12), Vector3(0.46, 0.13, 0.12), STAHL, 0.025)
	box(Vector3(-0.42, 0.018, -0.09), Vector3(0.42, 0.05, 0.09), LICHT, 0.012)


func _wandlampe(h: float) -> void:
	box(Vector3(-0.10, 0.0, -0.16), Vector3(0.10, h, -0.115), STAHL, 0.012)
	box(Vector3(-0.16, h * 0.55, -0.36), Vector3(0.16, h * 0.78, -0.13), STAHL, 0.03)
	box(Vector3(-0.13, h * 0.49, -0.34), Vector3(0.13, h * 0.58, -0.16), LICHT, 0.012)


func _mastlampe(h: float, m: int) -> void:
	box(Vector3(-0.16, 0, -0.16), Vector3(0.16, 0.05, 0.16), m, 0.01)
	stab(Vector3(0, 0.04, 0), Vector3(0, h - 0.12, 0), 0.05, m, 12)
	stab(Vector3(0, h - 0.14, 0), Vector3(0, h - 0.02, -0.72), 0.036, m, 10)
	box(Vector3(-0.13, h - 0.075, -1.16), Vector3(0.13, h + 0.02, -0.56), m, 0.03)
	box(Vector3(-0.10, h - 0.095, -1.12), Vector3(0.10, h - 0.06, -0.66), LICHT, 0.01)


func _flutlicht(h: float, m: int) -> void:
	tf = Transform3D()
	_saeule(h - 0.45, m, 3)
	stab(Vector3(-0.62, h - 0.32, 0), Vector3(0.62, h - 0.32, 0), 0.04, m, 8)
	stab(Vector3(0, h - 0.45, 0), Vector3(0, h - 0.30, 0), 0.06, m, 8)
	for x in [-0.42, 0.42]:
		tf = Transform3D(Basis(Vector3.RIGHT, 0.75), Vector3(x, h - 0.10, -0.06))
		box(Vector3(-0.30, -0.20, -0.09), Vector3(0.30, 0.20, 0.07), STAHL, 0.03)
		box(Vector3(-0.26, -0.16, -0.105), Vector3(0.26, 0.16, -0.08), LICHT, 0.01)
	tf = Transform3D()


func _schild(len: float, h: float) -> void:
	var L := len * 0.5 - 0.06
	box(Vector3(-L, 0, -0.185), Vector3(L, h, -0.12), STAHL, 0.018)
	box(Vector3(-L + 0.03, 0.03, -0.196), Vector3(L - 0.03, h - 0.03, -0.18), LACK, 0.006)


func _haengeschild(len: float, h: float) -> void:
	var L := len * 0.5 - 0.06
	for s in [-1.0, 1.0]:
		stab(Vector3(s * (L - 0.2), 0.4, 0), Vector3(s * (L - 0.2), h, 0), 0.01, STAHL, 6)
	box(Vector3(-L, 0, -0.04), Vector3(L, 0.42, 0.04), STAHL, 0.018)
	for s in [-1.0, 1.0]:
		box(Vector3(-L + 0.03, 0.03, s * 0.044 - 0.006), Vector3(L - 0.03, 0.39, s * 0.044 + 0.006), LACK, 0.004)


func _luefter(m: int) -> void:
	box(Vector3(-0.95, 0.0, -0.95), Vector3(0.95, 0.14, 0.95), m, 0.03)
	var k := 24
	for i in k:
		var a0 := i * TAU / k
		var a1 := (i + 1) * TAU / k
		var p0 := Vector3(cos(a0), 0, sin(a0))
		var p1 := Vector3(cos(a1), 0, sin(a1))
		quad(p0 * 0.86 + Vector3(0, 0.12, 0), p1 * 0.86 + Vector3(0, 0.12, 0), p1 * 0.86 + Vector3(0, 0.46, 0), p0 * 0.86 + Vector3(0, 0.46, 0), p0 + p1, LACK)
		quad(p0 * 0.80 + Vector3(0, 0.12, 0), p1 * 0.80 + Vector3(0, 0.12, 0), p1 * 0.80 + Vector3(0, 0.46, 0), p0 * 0.80 + Vector3(0, 0.46, 0), -p0 - p1, STAHL)
		quad(p0 * 0.80 + Vector3(0, 0.46, 0), p1 * 0.80 + Vector3(0, 0.46, 0), p1 * 0.86 + Vector3(0, 0.46, 0), p0 * 0.86 + Vector3(0, 0.46, 0), Vector3.UP, STAHL)
		shade = 0.25
		tri(Vector3(0, 0.145, 0), p0 * 0.8 + Vector3(0, 0.145, 0), p1 * 0.8 + Vector3(0, 0.145, 0), Vector3.UP, GUMMI)
		shade = 1.0
	for i in 3:
		var a := i * PI / 3.0
		var p := Vector3(cos(a), 0, sin(a)) * 0.82
		stab(p + Vector3(0, 0.44, 0), -p + Vector3(0, 0.44, 0), 0.014, m, 6)


func _rad() -> void:
	stab(Vector3(0, -0.06, 0), Vector3(0, 0.07, 0), 0.13, STAHL, 14)
	for i in 6:
		tf = Transform3D(Basis(Vector3.UP, i * TAU / 6) * Basis(Vector3.RIGHT, 0.42), Vector3.ZERO)
		box(Vector3(0.10, -0.012, -0.13), Vector3(0.76, 0.012, 0.13), ZINK, 0.01)
	tf = Transform3D()


func _regal(h: float, m: int) -> void:
	for x in [-0.95, 0.95]:
		for z in [-0.40, 0.40]:
			box(Vector3(x - 0.03, 0, z - 0.03), Vector3(x + 0.03, h, z + 0.03), m, 0.006)
		stab(Vector3(x, 0.1, -0.4), Vector3(x, h * 0.5, 0.4), 0.012, m, 6)
		stab(Vector3(x, h * 0.5, 0.4), Vector3(x, h - 0.05, -0.4), 0.012, m, 6)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 3:
		var y := 0.10 + i * (h - 0.12) / 3.0
		for z in [-0.40, 0.40]:
			box(Vector3(-0.95, y - 0.035, z - 0.03), Vector3(0.95, y + 0.035, z + 0.03), WARN if i == 2 else m, 0.006)
		box(Vector3(-0.93, y + 0.02, -0.40), Vector3(0.93, y + 0.045, 0.40), HOLZ)
		var x := -0.86
		while x < 0.7:
			var w := rng.randf_range(0.22, 0.42)
			var hh := rng.randf_range(0.16, 0.34)
			var t := rng.randf_range(0.24, 0.35)
			if x + w > 0.9:
				break
			box(Vector3(x, y + 0.045, -t), Vector3(x + w, y + 0.045 + hh, t), [HOLZ, STAHL, LACK, ZINK][rng.randi() % 4], 0.015)
			x += w + rng.randf_range(0.03, 0.12)


func _kisten() -> void:
	var q := [[Vector3(-0.42, 0, -0.40), 0.46, 0.05], [Vector3(0.02, 0, -0.34), 0.40, -0.08], [Vector3(-0.30, 0, 0.06), 0.36, 0.12], [Vector3(-0.30, 0.46, -0.32), 0.40, 0.2]]
	for e in q:
		var s: float = e[1]
		tf = Transform3D(Basis(Vector3.UP, e[2]), e[0])
		box(Vector3(0.02, 0.02, 0.02), Vector3(s - 0.02, s - 0.02, s - 0.02), HOLZ)
		for a in [0.0, s - 0.05]:
			for b in [0.0, s - 0.05]:
				box(Vector3(a, 0, b), Vector3(a + 0.05, s, b + 0.05), HOLZ, 0.006)
				box(Vector3(0, a, b), Vector3(s, a + 0.05, b + 0.05), HOLZ, 0.006)
				box(Vector3(a, b, 0), Vector3(a + 0.05, b + 0.05, s), HOLZ, 0.006)
	tf = Transform3D()


# ---------------------------------------------------------------- Einfassung der Bodenplatten zum Gelände
## Wände vom Plattenrand hinunter ins Gelände. kanten: [[a, b (Vector2, Weltkacheln), oben, unten a, unten b, Normale]]
static func einfassung(kanten: Array, o: Vector3) -> ArrayMesh:
	var b = new()
	for k in kanten:
		var a := Vector3(k[0].x, 0, k[0].y) - o
		var e := Vector3(k[1].x, 0, k[1].y) - o
		var nn := Vector3(k[5].x, 0, k[5].y)
		b.quad(a + Vector3(0, k[3], 0), e + Vector3(0, k[4], 0), e + Vector3(0, k[2], 0), a + Vector3(0, k[2], 0), nn, BETON)
	return b._fertig()["o"]

extends RefCounted
## Baut die Netze der Straßenstücke (3 × 3 Kacheln): Fahrbahn, Gehwege mit Bordstein, Seitenflächen am Hang.
## Die Form ergibt sich aus den Anschlüssen (Bits: 1 Ost, 2 Süd, 4 West, 8 Nord), die Höhe liefert der Aufrufer.

const B := 1.12                  # halbe Breite der Fahrbahn
const AUF := 0.045               # Fahrbahn über dem Boden
const BORD := 0.055              # Bordstein über der Fahrbahn

static var _mat: ShaderMaterial


static func stoff() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = preload("res://scripts/view3d/strasse.gdshader")
		for n in ["asphalt", "gehweg"]:
			_mat.set_shader_parameter(n, load("res://assets/echt/%s_a.webp" % n))
			_mat.set_shader_parameter(n + "_n", load("res://assets/echt/%s_n.webp" % n))
		_mat.set_shader_parameter("macro", Gfx.terrain("macro"))
	return _mat


class Netz:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var t := PackedFloat32Array()
	var uv := PackedVector2Array()
	var u2 := PackedVector2Array()
	var c := PackedColorArray()
	var ix := PackedInt32Array()

	func punkt(p: Vector3, nn: Vector3, lokal: Vector2, col: Color) -> int:
		v.append(p)
		n.append(nn)
		var tg := Vector3(1, 0, 0) if absf(nn.x) < 0.7 else Vector3(0, 0, -1)
		t.append_array(PackedFloat32Array([tg.x, tg.y, tg.z, 1.0]))
		uv.append(Vector2(p.x, p.z) if absf(nn.y) > 0.5 else Vector2(p.x + p.z, p.y))
		u2.append(lokal)
		c.append(col)
		return v.size() - 1

	func fertig() -> ArrayMesh:
		var m := ArrayMesh.new()
		if ix.is_empty():
			return m
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = n
		a[Mesh.ARRAY_TANGENT] = t
		a[Mesh.ARRAY_TEX_UV] = uv
		a[Mesh.ARRAY_TEX_UV2] = u2
		a[Mesh.ARRAY_COLOR] = c
		a[Mesh.ARRAY_INDEX] = ix
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		return m


## Ränder der Fahrbahn: je Rand eine Folge [innen (Bordstein), außen (Rand des Stücks)]
static func raender(maske: int) -> Array:
	var out := []
	var n := 0
	for d in 4:
		n += (maske >> d) & 1
	if n == 0:
		out.append(_kranz(0.0, TAU, 24))
		return out
	if n == 1:
		# Sackgasse: U um die Mitte, offen in Richtung des Anschlusses
		var d := [1, 2, 4, 8].find(maske)
		var a := Vector2(Data.DIRS[d])
		var q := a.orthogonal()
		var l := [[a * 1.5 + q * B, a * 1.5 + q * 1.5], [a * 0.75 + q * B, a * 0.75 + q * 1.5]]
		var w0 := q.angle()
		var hin := signf(angle_difference(w0, (-a).angle()))
		for k in 13:
			var r := Vector2.from_angle(w0 + hin * k * PI / 12.0)
			l.append([r * B, r * (1.5 / maxf(absf(r.x), absf(r.y)))])
		l.append([a * 0.75 - q * B, a * 0.75 - q * 1.5])
		l.append([a * 1.5 - q * B, a * 1.5 - q * 1.5])
		out.append(l)
		return out
	for d in 4:
		if (maske >> d) & 1:
			continue
		if n == 2 and maske != 5 and maske != 10:
			break
		# gerader Rand auf der geschlossenen Seite
		var s := Vector2(Data.DIRS[d])
		var q := s.orthogonal()
		var l := []
		for k in 7:
			var u := -1.5 + k * 0.5
			l.append([s * B + q * u, s * 1.5 + q * u])
		out.append(l)
	for d in 4:
		var e := (d + 1) % 4
		if (maske >> d) & 1 and (maske >> e) & 1:
			var ecke := Vector2(Data.DIRS[d]) * 1.5 + Vector2(Data.DIRS[e]) * 1.5
			out.append(_bogen(ecke, 1.5 - B, false))
			if n == 2:
				out.append(_bogen(ecke, 1.5 + B, true))
	return out


## Liegt eine Stelle des Stücks auf dem Gehweg?
static func ist_gehweg(l: Vector2, maske: int) -> bool:
	var n := 0
	var arm := false                 # in der Zufahrt eines Anschlusses
	for d in 4:
		if (maske >> d) & 1:
			n += 1
			var a := Vector2(Data.DIRS[d])
			arm = arm or l.dot(a) > 0.0 and absf(l.dot(a.orthogonal())) < B
	if n <= 1:
		return not arm and l.length() > B
	for d in 4:
		var e := (d + 1) % 4
		if (maske >> d) & 1 and (maske >> e) & 1:
			var r := l.distance_to(Vector2(Data.DIRS[d]) * 1.5 + Vector2(Data.DIRS[e]) * 1.5)
			if r < 1.5 - B or n == 2 and r > 1.5 + B:
				return true
	if n == 2 and maske != 5 and maske != 10:
		return false
	return not arm and maxf(absf(l.x), absf(l.y)) > B


static func _kranz(von: float, bis: float, n: int) -> Array:
	var l := []
	for k in n + 1:
		var r := Vector2.from_angle(lerpf(von, bis, k / float(n)))
		l.append([r * B, r * (1.5 / maxf(absf(r.x), absf(r.y)))])
	return l


## Bogen um eine Ecke des Stücks. aussen: Rand auf der fernen Seite der Kurve
static func _bogen(ecke: Vector2, r: float, aussen: bool) -> Array:
	var l := []
	var a0 := Vector2(-signf(ecke.x), 0)
	var a1 := Vector2(0, -signf(ecke.y))
	var n := 12 if aussen else 6
	for k in n + 1:
		var w := a0.slerp(a1, k / float(n))
		if aussen:
			l.append([ecke + w * r, ecke + w * (3.0 / maxf(absf(w.x), absf(w.y)))])
		else:
			l.append([ecke + w * r, ecke])
	return l


## Ein Stück anhängen. m = Mitte (Kacheln), h = Höhe an einer Stelle der Welt: func(Vector2) -> float
static func stueck(z: Netz, m: Vector2, maske: int, h: Callable, tief := 0.7) -> void:
	var mk := maske / 15.0
	# Fahrbahn: Raster aus 6 × 6 Feldern
	var i0 := z.v.size()
	for j in 7:
		for i in 7:
			var l := Vector2(-1.5 + i * 0.5, -1.5 + j * 0.5)
			z.punkt(Vector3(m.x + l.x, float(h.call(m + l)) + AUF, m.y + l.y), _normale(m + l, h), l, Color(mk, 0.0, 0.0, 0.0))
	for j in 6:
		for i in 6:
			var a := i0 + j * 7 + i
			z.ix.append_array(PackedInt32Array([a, a + 1, a + 7, a + 1, a + 8, a + 7]))
	# Gehwege
	for rand: Array in raender(maske):
		var top := AUF + BORD
		for k in rand.size() - 1:
			var ia: Vector2 = rand[k][0]
			var ib: Vector2 = rand[k + 1][0]
			var aa: Vector2 = rand[k][1]
			var ab: Vector2 = rand[k + 1][1]
			# Umlaufsinn, damit die Fläche nach oben zeigt
			if (ib - ia).cross((aa + ab) * 0.5 - (ia + ib) * 0.5) < 0.0:
				var q := ia
				ia = ib
				ib = q
				q = aa
				aa = ab
				ab = q
			var ya := float(h.call(m + ia)) + top
			var yb := float(h.call(m + ib)) + top
			var ca := Color(mk, 0.5, 0.0, 0.0)
			var e0 := z.punkt(_p(m + ia, ya), _normale(m + ia, h), ia, ca)
			z.punkt(_p(m + ib, yb), _normale(m + ib, h), ib, ca)
			z.punkt(_p(m + aa, float(h.call(m + aa)) + top), _normale(m + aa, h), aa, Color(mk, 0.5, 0.0, ia.distance_to(aa) / 4.0))
			z.punkt(_p(m + ab, float(h.call(m + ab)) + top), _normale(m + ab, h), ab, Color(mk, 0.5, 0.0, ib.distance_to(ab) / 4.0))
			z.ix.append_array(PackedInt32Array([e0, e0 + 1, e0 + 2, e0 + 1, e0 + 3, e0 + 2]))
			# Bordstein: senkrecht zur Fahrbahn
			var nn2 := (ia - aa).normalized() if ia.distance_to(aa) > 0.01 else Vector2.UP
			_wand(z, m, ia, ib, ya, yb, ya - BORD - 0.02, yb - BORD - 0.02, nn2, mk)
	# Seitenflächen, wo nichts anschließt: Am Hang sieht man nicht unter die Straße
	for d in 4:
		if (maske >> d) & 1:
			continue
		var s := Vector2(Data.DIRS[d])
		var q := s.orthogonal()
		for k in 4:
			var a := s * 1.5 + q * (-1.5 + k * 0.75)
			var b := s * 1.5 + q * (-0.75 + k * 0.75)
			var ya := float(h.call(m + a)) + AUF + BORD
			var yb := float(h.call(m + b)) + AUF + BORD
			_wand(z, m, a, b, ya, yb, ya - tief, yb - tief, s, mk)


static func _p(q: Vector2, y: float) -> Vector3:
	return Vector3(q.x, y, q.y)


static func _normale(q: Vector2, h: Callable) -> Vector3:
	var e := 0.25
	return Vector3(float(h.call(q - Vector2(e, 0))) - float(h.call(q + Vector2(e, 0))), 2.0 * e, float(h.call(q - Vector2(0, e))) - float(h.call(q + Vector2(0, e)))).normalized()


static func _wand(z: Netz, m: Vector2, a: Vector2, b: Vector2, ya: float, yb: float, ua: float, ub: float, nn: Vector2, mk: float) -> void:
	var n3 := Vector3(nn.x, 0, nn.y)
	var col := Color(mk, 1.0, 0.0, 0.0)
	var e := z.punkt(_p(m + a, ya), n3, a, col)
	z.punkt(_p(m + b, yb), n3, b, col)
	z.punkt(_p(m + a, ua), n3, a, col)
	z.punkt(_p(m + b, ub), n3, b, col)
	# Vorderseite nach außen
	if (b - a).cross(nn) < 0.0:
		z.ix.append_array(PackedInt32Array([e, e + 1, e + 2, e + 1, e + 3, e + 2]))
	else:
		z.ix.append_array(PackedInt32Array([e, e + 2, e + 1, e + 1, e + 2, e + 3]))


## Ein einzelnes gerades Stück in der Ebene (Symbol, Bauvorschau)
static func muster(maske := 5) -> ArrayMesh:
	var z := Netz.new()
	stueck(z, Vector2.ZERO, maske, func(_q): return 0.0, 0.11)
	return z.fertig()

extends RefCounted
## Glatte, prozedurale Meshes (Lofts, Röhren, abgerundete Kästen, Kugelsegmente)
## für Spielfigur und Raumschiff. Normalen werden analytisch geglättet, Tangenten
## für Normal-Maps erzeugt. Fertige Meshes werden unter einem Schlüssel gecacht.

static var _cache := {}


static func cached(key: String, maker: Callable) -> Mesh:
	if not _cache.has(key):
		_cache[key] = maker.call()
	return _cache[key]


## Allgemeiner Loft. rings: Array aus [Mittelpunkt, u, v] (optional 4. Wert: Superellipsen-Exponent).
## Punkt = c + u·cos(a) + v·sin(a). Höhere Exponenten (3–6) ergeben eckig-runde Querschnitte.
static func loft(rings: Array, segs := 28, cap0 := true, cap1 := true, uv_scale := 1.0, colfn := Callable()) -> ArrayMesh:
	var nr := rings.size()
	var grid := []          # [ring][seg] Positionen (seg = 0..segs, letzte = erste)
	var cent: Array[Vector3] = []
	for i in nr:
		var rg: Array = rings[i]
		var c: Vector3 = rg[0]
		var u: Vector3 = rg[1]
		var v: Vector3 = rg[2]
		var ex: float = rg[3] if rg.size() > 3 else 2.0
		cent.append(c)
		var row: Array[Vector3] = []
		for j in segs + 1:
			var a := TAU * float(j % segs) / float(segs)
			var ca := cos(a)
			var sa := sin(a)
			if ex != 2.0:
				ca = signf(ca) * pow(absf(ca), 2.0 / ex)
				sa = signf(sa) * pow(absf(sa), 2.0 / ex)
			row.append(c + u * ca + v * sa)
		grid.append(row)
	return loft_grid(grid, cent, segs, cap0, cap1, uv_scale, colfn)


## Loft aus fertigem Punktgitter: grid[ring][0..segs] (letzter Punkt = erster), cent = Ringmitten.
## colfn(pos, normal) -> Color setzt optional Vertexfarben.
static func loft_grid(grid: Array, cent: Array[Vector3], segs: int, cap0 := true, cap1 := true, uv_scale := 1.0, colfn := Callable()) -> ArrayMesh:
	var nr := grid.size()
	# Bogenlänge entlang des Lofts für UVs
	var vlen: Array[float] = [0.0]
	for i in range(1, nr):
		vlen.append(vlen[i - 1] + cent[i].distance_to(cent[i - 1]) + 0.0001)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var idx := 0
	var vid := []
	for i in nr:
		var row_ids: Array[int] = []
		for j in segs + 1:
			var p: Vector3 = grid[i][j]
			var jp: int = (j + 1) % segs
			var jm: int = (j - 1 + segs) % segs
			var du: Vector3 = grid[i][jp] - grid[i][jm]
			var dv: Vector3 = grid[mini(i + 1, nr - 1)][j] - grid[maxi(i - 1, 0)][j]
			var n := du.cross(dv)
			if n.length_squared() < 1e-12:
				n = p - cent[i]
			n = n.normalized()
			if n.dot(p - cent[i]) < 0.0:
				n = -n
			st.set_normal(n)
			if colfn.is_valid():
				st.set_color(colfn.call(p, n))
			st.set_uv(Vector2(float(j) / float(segs), vlen[i] * uv_scale))
			st.add_vertex(p)
			row_ids.append(idx)
			idx += 1
		vid.append(row_ids)
	for i in nr - 1:
		for j in segs:
			_quad(st, grid, vid, i, j, cent)
	if cap0:
		idx = _cap(st, grid[0], cent[0], (cent[0] - cent[mini(1, nr - 1)]).normalized(), idx, segs, colfn)
	if cap1:
		idx = _cap(st, grid[nr - 1], cent[nr - 1], (cent[nr - 1] - cent[maxi(nr - 2, 0)]).normalized(), idx, segs, colfn)
	st.generate_tangents()
	return st.commit()


## Dünne, gewölbte Schale (Flügel, Schaufel): grid[ring][0..segs] umläuft den flachen Querschnitt.
## Anders als loft_grid darf der Querschnitt sichelförmig sein. Punkt j und segs - j liegen sich gegenüber.
static func shell(grid: Array, segs: int, cap0 := true, cap1 := true) -> ArrayMesh:
	var nr := grid.size()
	# Umlaufsinn aus der Fläche des mittleren Rings
	var mi := clampi(nr / 2, 0, nr - 2)
	var c := Vector3.ZERO
	for j in segs:
		c += grid[mi][j]
	c /= segs
	var fl := Vector3.ZERO
	var ax := Vector3.ZERO
	for j in segs:
		fl += (grid[mi][j] - c).cross(grid[mi][j + 1] - c)
		ax += grid[mi + 1][j] - grid[mi][j]
	var sg := 1.0 if fl.dot(ax) > 0.0 else -1.0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in nr:
		for j in segs + 1:
			var du: Vector3 = grid[i][(j + 1) % segs] - grid[i][(j - 1 + segs) % segs]
			var dv: Vector3 = grid[mini(i + 1, nr - 1)][j] - grid[maxi(i - 1, 0)][j]
			st.set_normal((du.cross(dv) * sg).normalized())
			st.set_uv(Vector2(float(j) / segs, float(i) / (nr - 1)))
			st.add_vertex(grid[i][j])
	var w := segs + 1
	for i in nr - 1:
		for j in segs:
			var a := i * w + j
			for t in ([[a, a + w + 1, a + 1], [a, a + w, a + w + 1]] if sg > 0.0 else [[a, a + 1, a + w + 1], [a, a + w + 1, a + w]]):
				for k in t:
					st.add_index(k)
	var idx := nr * w
	for e in [[cap0, 0, 1], [cap1, nr - 1, nr - 2]]:
		if not e[0]:
			continue
		var row: Array = grid[e[1]]
		var nrm := Vector3.ZERO
		for j in segs:
			nrm += row[j] - grid[e[2]][j]
		nrm = nrm.normalized()
		for j in segs:
			st.set_normal(nrm)
			st.set_uv(Vector2.ZERO)
			st.add_vertex(row[j])
		for j in segs / 2:
			var q := [j, j + 1, (segs - j - 1) % segs, (segs - j) % segs]
			for t in [[q[0], q[1], q[2]], [q[0], q[2], q[3]]]:
				var cr: Vector3 = (row[t[1]] - row[t[0]]).cross(row[t[2]] - row[t[0]])
				if cr.length_squared() < 1e-14:
					continue
				st.add_index(idx + t[0])
				st.add_index(idx + (t[2] if cr.dot(nrm) > 0.0 else t[1]))
				st.add_index(idx + (t[1] if cr.dot(nrm) > 0.0 else t[2]))
		idx += segs
	st.generate_tangents()
	return st.commit()


static func _quad(st: SurfaceTool, grid: Array, vid: Array, i: int, j: int, cent: Array[Vector3]) -> void:
	var a: int = vid[i][j]
	var b: int = vid[i][j + 1]
	var c: int = vid[i + 1][j + 1]
	var d: int = vid[i + 1][j]
	var pa: Vector3 = grid[i][j]
	var pb: Vector3 = grid[i][j + 1]
	var pc: Vector3 = grid[i + 1][j + 1]
	var outward: Vector3 = (pa + pc) * 0.5 - (cent[i] + cent[i + 1]) * 0.5
	# Godot: Vorderseite im Uhrzeigersinn
	if (pb - pa).cross(pc - pa).dot(outward) > 0.0:
		st.add_index(a); st.add_index(c); st.add_index(b)
		st.add_index(a); st.add_index(d); st.add_index(c)
	else:
		st.add_index(a); st.add_index(b); st.add_index(c)
		st.add_index(a); st.add_index(c); st.add_index(d)


static func _cap(st: SurfaceTool, row: Array, c: Vector3, nrm: Vector3, idx: int, segs: int, colfn := Callable()) -> int:
	if (row[0] - c).length() < 0.0005:
		return idx
	var base := idx
	var col := Color.WHITE
	var use_col := colfn.is_valid()
	if use_col:
		col = colfn.call(c, nrm)
		st.set_color(col)
	st.set_normal(nrm)
	st.set_uv(Vector2(0.5, 0.5))
	st.add_vertex(c)
	idx += 1
	for j in segs:
		if use_col:
			st.set_color(col)
		st.set_normal(nrm)
		st.set_uv(Vector2(0.5, 0.5) + Vector2(cos(TAU * j / segs), sin(TAU * j / segs)) * 0.5)
		st.add_vertex(row[j])
		idx += 1
	for j in segs:
		var a := base + 1 + j
		var b := base + 1 + (j + 1) % segs
		if (row[(j + 1) % segs] - row[j]).cross(c - row[j]).dot(nrm) > 0.0:
			st.add_index(base); st.add_index(b); st.add_index(a)
		else:
			st.add_index(base); st.add_index(a); st.add_index(b)
	return idx


## Körper entlang der Y-Achse. profile: [y, rx, rz, dx := 0, ex := 2, dz := 0]
static func tube_y(profile: Array, segs := 28, cap0 := true, cap1 := true) -> ArrayMesh:
	var rings := []
	for pr in profile:
		var dx: float = pr[3] if pr.size() > 3 else 0.0
		var ex: float = pr[4] if pr.size() > 4 else 2.0
		var dz: float = pr[5] if pr.size() > 5 else 0.0
		rings.append([Vector3(dx, pr[0], dz), Vector3(pr[1], 0, 0), Vector3(0, 0, pr[2]), ex])
	return loft(rings, segs, cap0, cap1, 2.0)


## Körper entlang der X-Achse. profile: [x, ry, rz, dy := 0, ex := 2, dz := 0]
static func tube_x(profile: Array, segs := 28, cap0 := true, cap1 := true) -> ArrayMesh:
	var rings := []
	for pr in profile:
		var dy: float = pr[3] if pr.size() > 3 else 0.0
		var ex: float = pr[4] if pr.size() > 4 else 2.0
		var dz: float = pr[5] if pr.size() > 5 else 0.0
		rings.append([Vector3(pr[0], dy, dz), Vector3(0, pr[1], 0), Vector3(0, 0, pr[2]), ex])
	return loft(rings, segs, cap0, cap1, 1.0)


## Abgerundeter Kasten (Superellipsen-Querschnitt, gerundete Ober-/Unterkante)
static func rounded_box(size: Vector3, r: float, ex := 5.0, segs := 32) -> ArrayMesh:
	var h := size.y * 0.5
	r = minf(r, minf(h, minf(size.x, size.z) * 0.5))
	var prof := []
	var k := 5
	for i in k + 1:
		var a := PI * 0.5 * (1.0 - float(i) / k)
		prof.append([-h + r - sin(a) * r, size.x * 0.5 - r + cos(a) * r, size.z * 0.5 - r + cos(a) * r, 0.0, ex])
	for i in k + 1:
		var a := PI * 0.5 * float(i) / k
		prof.append([h - r + sin(a) * r, size.x * 0.5 - r + cos(a) * r, size.z * 0.5 - r + cos(a) * r, 0.0, ex])
	return tube_y(prof, segs, true, true)


# ======================================================================
# Grundkörper 2.0: überall echte Rundungen statt scharfer Kanten.
# Vertexfarbe = leichte Kantenabnutzung (Flächen 0.88, Kanten 1.0).
# ======================================================================
const FACE := Color(0.88, 0.88, 0.88)
## Detailstufe: 1.0 = voll, 0.5 = Grafik „Niedrig“
static var detail := 1.0


## Segmentzahl passend zum Radius (glatt aus der Nähe, sparsam bei Kleinteilen)
static func segs_for(r: float) -> int:
	var s := 64 if r > 0.9 else (48 if r > 0.45 else (36 if r > 0.2 else (24 if r > 0.08 else (14 if r > 0.03 else 8))))
	return maxi(8, int(s * detail))


static func _commit(v: PackedVector3Array, n: PackedVector3Array, uv: PackedVector2Array, c: PackedColorArray, ix: PackedInt32Array) -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


## Kasten mit echten Rundkanten; Flächennormalen bleiben plan („weighted normals“)
static func rbox(size: Vector3, r: float) -> ArrayMesh:
	var h := size * 0.5
	r = clampf(r, 0.0005, minf(h.x, minf(h.y, h.z)) * 0.98)
	var n2 := 2 if r > 0.028 and detail > 0.6 else 1
	if r > 0.09 and detail > 0.6:
		n2 = 4
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var col := PackedColorArray()
	var ix := PackedInt32Array()
	var off: Array[float] = []       # Lage der Stützpunkte in der Rundung (0..r)
	for i in n2 + 1:
		off.append(r * (1.0 - tan(PI * 0.25 * (1.0 - float(i) / n2))))
	var inner := h - Vector3(r, r, r)
	for f in 6:
		var ax := f / 2
		var sg := 1.0 if f % 2 == 0 else -1.0
		var ua := (ax + 1) % 3
		var va := (ax + 2) % 3
		var us: Array[float] = []
		var vs: Array[float] = []
		for o in off:
			us.append(-h[ua] + o)
			vs.append(-h[va] + o)
		for i in range(off.size() - 1, -1, -1):
			us.append(h[ua] - off[i])
			vs.append(h[va] - off[i])
		var w := us.size()
		var base := v.size()
		for b in vs:
			for a in us:
				var p := Vector3.ZERO
				p[ax] = sg * h[ax]
				p[ua] = a
				p[va] = b
				var c := p.clamp(-inner, inner)
				var d := (p - c).normalized()
				v.append(c + d * r)
				n.append(d)
				var e := 1.0 - d[ax] * sg
				col.append(FACE.lerp(Color.WHITE, clampf(e * 5.0, 0.0, 1.0)))
				var t := Vector2.ZERO
				if ax == 0:
					t = Vector2(0.5 - sg * p.z / size.z, 0.5 - p.y / size.y)
				elif ax == 1:
					t = Vector2(0.5 + p.x / size.x, 0.5 + sg * p.z / size.z)
				else:
					t = Vector2(0.5 + sg * p.x / size.x, 0.5 - p.y / size.y)
				uv.append(t)
		for j in w - 1:
			for i in w - 1:
				var q0 := base + j * w + i
				if sg > 0.0:
					ix.append_array([q0, q0 + w, q0 + w + 1, q0, q0 + w + 1, q0 + 1])
				else:
					ix.append_array([q0, q0 + w + 1, q0 + w, q0, q0 + 1, q0 + w + 1])
	return _commit(v, n, uv, col, ix)


## Drehkörper um Y. pts: [Radius, y, Normale(radial), Normale(y), Kante 0..1]
static func lathe(pts: Array, seg: int) -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var col := PackedColorArray()
	var ix := PackedInt32Array()
	var m := pts.size()
	# UV.y nach Bogenlänge, damit Texturen gleichmäßig laufen
	var ln := [0.0]
	for i in range(1, m):
		ln.append(ln[i - 1] + Vector2(float(pts[i][0]) - float(pts[i - 1][0]), float(pts[i][1]) - float(pts[i - 1][1])).length())
	for i in m:
		var q: Array = pts[i]
		var nn := Vector2(q[2], q[3]).normalized()
		for j in seg + 1:
			var a := TAU * float(j % seg) / seg
			var ca := cos(a)
			var sa := sin(a)
			v.append(Vector3(ca * q[0], q[1], sa * q[0]))
			n.append(Vector3(ca * nn.x, nn.y, sa * nn.x))
			uv.append(Vector2(float(j) / seg, 1.0 - ln[i] / maxf(ln[m - 1], 0.0001)))
			col.append(FACE.lerp(Color.WHITE, float(q[4]) if q.size() > 4 else 0.0))
	var w := seg + 1
	for i in m - 1:
		for j in seg:
			var q0 := i * w + j
			if float(pts[i + 1][0]) > 1e-5:
				ix.append_array([q0, q0 + w + 1, q0 + w])
			if float(pts[i][0]) > 1e-5:
				ix.append_array([q0, q0 + 1, q0 + w + 1])
	return _commit(v, n, uv, col, ix)


## Zylinder/Kegelstumpf mit gerundeten Rändern
static func rcyl(rt: float, rb: float, h: float, seg := 0) -> ArrayMesh:
	if seg <= 0:
		seg = segs_for(maxf(rt, rb))
	var hh := h * 0.5
	var sl := Vector2(h, rb - rt).normalized()      # Normale der Mantelfläche
	var pts := []
	var bb := minf(0.03, minf(rb * 0.3, h * 0.3))
	var bt := minf(0.03, minf(rt * 0.3, h * 0.3))
	pts.append([0.0, -hh, 0.0, -1.0])
	if rb > 0.004:
		pts.append([rb - bb, -hh, 0.0, -1.0, 0.0])
		pts.append([rb - bb * 0.29, -hh + bb * 0.29, 0.7, -0.7, 1.0])
		pts.append([rb, -hh + bb, sl.x, sl.y, 0.0])
	else:
		pts.append([0.0, -hh, sl.x, sl.y])
	if rt > 0.004:
		pts.append([rt, hh - bt, sl.x, sl.y, 0.0])
		pts.append([rt - bt * 0.29, hh - bt * 0.29, 0.7, 0.7, 1.0])
		pts.append([rt - bt, hh, 0.0, 1.0, 0.0])
	else:
		pts.append([0.0, hh, sl.x, sl.y])
	pts.append([0.0, hh, 0.0, 1.0])
	return lathe(pts, seg)


## Freies Drehprofil: prof = [[r, y], ...] von unten nach oben, Normalen geglättet
static func turned(prof: Array, seg := 0) -> ArrayMesh:
	var mr := 0.0
	for q in prof:
		mr = maxf(mr, q[0])
	var pts := []
	for i in prof.size():
		var a: Array = prof[maxi(i - 1, 0)]
		var b: Array = prof[mini(i + 1, prof.size() - 1)]
		var t := Vector2(float(b[0]) - float(a[0]), float(b[1]) - float(a[1]))
		pts.append([prof[i][0], prof[i][1], t.y, -t.x, 0.0])
	return lathe(pts, seg if seg > 0 else segs_for(mr))


## Ecken eines Linienzugs ausrunden
static func fillet(pts: Array, rad: float) -> Array:
	var out: Array = [pts[0]]
	for i in range(1, pts.size() - 1):
		var p: Vector3 = pts[i]
		var da: Vector3 = pts[i - 1] - p
		var db: Vector3 = pts[i + 1] - p
		var k := minf(rad, minf(da.length(), db.length()) * 0.48)
		if da.normalized().dot(db.normalized()) < -0.995 or k < 0.002:
			out.append(p)
			continue
		var a: Vector3 = p + da.normalized() * k
		var b: Vector3 = p + db.normalized() * k
		var st := 7 if detail > 0.6 else 4
		for j in st + 1:
			var t := float(j) / st
			out.append(a.lerp(p, t).lerp(p.lerp(b, t), t))
	out.append(pts[pts.size() - 1])
	return out


## Rohr entlang eines Linienzugs, verdrehungsfrei; radii = Faktor je Punkt (optional)
static func sweep(pts: Array, r: float, seg := 0, radii := []) -> ArrayMesh:
	if seg <= 0:
		seg = segs_for(r)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var col := PackedColorArray()
	var ix := PackedInt32Array()
	var m := pts.size()
	var t0: Vector3 = (pts[1] - pts[0]).normalized()
	var u := t0.cross(Vector3.UP if absf(t0.y) < 0.9 else Vector3.RIGHT).normalized()
	var ln := 0.0
	for i in m:
		var t: Vector3 = ((pts[mini(i + 1, m - 1)] as Vector3) - (pts[maxi(i - 1, 0)] as Vector3)).normalized()
		u = (u - t * u.dot(t)).normalized()
		var w := t.cross(u)
		var rr: float = r * (float(radii[i]) if i < radii.size() else 1.0)
		if i > 0:
			ln += (pts[i] as Vector3).distance_to(pts[i - 1])
		for j in seg + 1:
			var a := TAU * float(j % seg) / seg
			var d := u * cos(a) + w * sin(a)
			v.append(pts[i] + d * rr)
			n.append(d)
			uv.append(Vector2(float(j) / seg, ln))
			col.append(FACE)
	for i in m - 1:
		for j in seg:
			var q := i * (seg + 1) + j
			ix.append_array([q, q + seg + 2, q + 1, q, q + seg + 1, q + seg + 2])
	for e in 2:
		var pi := 0 if e == 0 else m - 1
		var nr: Vector3 = -t0 if e == 0 else (pts[m - 1] - pts[m - 2]).normalized()
		var b := v.size()
		v.append(pts[pi]); n.append(nr); uv.append(Vector2(0.5, 0.5)); col.append(FACE)
		for j in seg:
			v.append(v[pi * (seg + 1) + j]); n.append(nr); uv.append(Vector2(0.5, 0.5)); col.append(Color.WHITE)
		for j in seg:
			var j1 := b + 1 + j
			var j2 := b + 1 + (j + 1) % seg
			ix.append_array([b, j1, j2] if e == 0 else [b, j2, j1])
	return _commit(v, n, uv, col, ix)


## Platte/Gehäuse mit rundem Grundriss (Eckradius rp) und gerundeter Ober-/Unterkante (re).
## top_in > 0: Oberseite springt um diesen Betrag nach innen (konisches Gehäuse).
static func slab(size: Vector3, rp: float, re: float, top_in := 0.0) -> ArrayMesh:
	var hx := size.x * 0.5
	var hz := size.z * 0.5
	var hh := size.y * 0.5
	rp = clampf(rp, 0.002, minf(hx, hz))
	re = clampf(re, 0.001, minf(hh * 0.95, rp * 0.95))
	var k := maxi(3, int((9 if rp > 0.25 else (6 if rp > 0.08 else 4)) * detail))
	var ke := 4 if re > 0.05 and detail > 0.6 else 2
	var rows := []          # [Einzug, y, Normale radial, Normale y, Farbe]
	for i in ke + 1:
		var a := PI * 0.5 * i / ke
		rows.append([re * (1.0 - sin(a)), -hh + re * (1.0 - cos(a)), sin(a), -cos(a), 0.0 if i in [0, ke] else 1.0])
	for i in ke + 1:
		var a := PI * 0.5 * i / ke
		rows.append([top_in + re * (1.0 - cos(a)), hh - re * (1.0 - sin(a)), cos(a), sin(a), 0.0 if i in [0, ke] else 1.0])
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var col := PackedColorArray()
	var ix := PackedInt32Array()
	var w := (k + 1) * 4 + 1
	var per := 2.0 * (size.x + size.z)
	for q in rows:
		var ins: float = q[0]
		var r2 := maxf(rp - ins, 0.0008)
		for j in w:
			var jj := j % (w - 1)
			var c := jj / (k + 1)
			var a := PI * 0.5 * (c + float(jj % (k + 1)) / k)
			var d := Vector2(cos(a), sin(a))
			var cx := (hx - maxf(rp, ins)) * (1.0 if c in [0, 3] else -1.0)
			var cz := (hz - maxf(rp, ins)) * (1.0 if c in [0, 1] else -1.0)
			var p := Vector3(cx + d.x * r2, q[1], cz + d.y * r2)
			v.append(p)
			n.append(Vector3(d.x * q[2], q[3], d.y * q[2]).normalized())
			uv.append(Vector2((p.x + p.z) / per, -p.y / size.y + 0.5))
			var sh := FACE.lerp(Color.WHITE, q[4])
			# leichte Verschattung zum Boden hin
			col.append(sh * (0.82 + 0.18 * clampf((float(q[1]) + hh) / minf(size.y, 0.25), 0.0, 1.0)))
	for i in rows.size() - 1:
		for j in w - 1:
			var q0 := i * w + j
			ix.append_array([q0, q0 + w + 1, q0 + w, q0, q0 + 1, q0 + w + 1])
	for e in 2:
		var row := 0 if e == 0 else rows.size() - 1
		var b := v.size()
		v.append(Vector3(0, rows[row][1], 0))
		n.append(Vector3(0, -1.0 if e == 0 else 1.0, 0))
		uv.append(Vector2(0.5, 0.5))
		col.append(FACE)
		for j in w:
			v.append(v[row * w + j])
			n.append(Vector3(0, -1.0 if e == 0 else 1.0, 0))
			uv.append(Vector2(0.5 + v[row * w + j].x / size.x, 0.5 + v[row * w + j].z / size.z))
			col.append(FACE)
		for j in w - 1:
			ix.append_array([b, b + 1 + j, b + 2 + j] if e == 1 else [b, b + 2 + j, b + 1 + j])
	return _commit(v, n, uv, col, ix)


## Platte mit runden Ecken (Radius rp), Fase re und einer Aussparung an der Seite +X: Tiefe kt, halbe Breite kb, Mitte bei kz.
## seiten: welche Seiten eine Aussparung haben (1 = +X, 2 = +Z, 4 = −X, 8 = −Z), auf den drei hinteren sitzt sie mittig.
## Mitte im Ursprung wie bei slab(). Durch die Aussparung läuft das Auslaufband auf Höhe der Förderbänder.
static func platte(size: Vector3, rp: float, re: float, kt: float, kb: float, kz := 0.0, seiten := 1) -> ArrayMesh:
	var hx := size.x * 0.5
	var hz := size.z * 0.5
	var hy := size.y * 0.5
	var um := PackedVector2Array()          # Umriss, in der Ansicht von oben rechtsherum (x nach rechts, z nach unten)
	var bogen := func(c: Vector2, a0: float):
		for i in 7:
			um.append(c + Vector2.from_angle(a0 + PI * 0.5 * i / 6.0) * rp)
	bogen.call(Vector2(-hx + rp, -hz + rp), PI)
	if seiten & 8:
		um.append_array(PackedVector2Array([Vector2(-kb, -hz), Vector2(-kb, -hz + kt), Vector2(kb, -hz + kt), Vector2(kb, -hz)]))
	if kz - kb > -hz + rp:
		bogen.call(Vector2(hx - rp, -hz + rp), -PI * 0.5)
		um.append_array(PackedVector2Array([Vector2(hx, kz - kb), Vector2(hx - kt, kz - kb)]))
	else:
		um.append(Vector2(hx - kt, -hz))     # Ausgang an der Ecke
	um.append_array(PackedVector2Array([Vector2(hx - kt, kz + kb), Vector2(hx, kz + kb)]))
	bogen.call(Vector2(hx - rp, hz - rp), 0.0)
	if seiten & 2:
		um.append_array(PackedVector2Array([Vector2(kb, hz), Vector2(kb, hz - kt), Vector2(-kb, hz - kt), Vector2(-kb, hz)]))
	bogen.call(Vector2(-hx + rp, hz - rp), PI * 0.5)
	if seiten & 4:
		um.append_array(PackedVector2Array([Vector2(-hx, kb), Vector2(-hx + kt, kb), Vector2(-hx + kt, -kb), Vector2(-hx, -kb)]))
	var m := um.size()
	var kn := []                             # Außennormale je Kante
	for i in m:
		var d := (um[(i + 1) % m] - um[i]).normalized()
		kn.append(Vector2(d.y, -d.x))
	var innen := PackedVector2Array()        # um die Fase eingerückt
	for i in m:
		var a: Vector2 = kn[(i + m - 1) % m]
		var b: Vector2 = kn[i]
		var h := (a + b).normalized()
		innen.append(um[i] - h * re / maxf(h.dot(b), 0.4))
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var col := PackedColorArray()
	var ix := PackedInt32Array()
	var per := 2.0 * (size.x + size.z)
	for i in m:
		var j := (i + 1) % m
		var na: Vector2 = kn[i]
		var nb: Vector2 = kn[i]
		if kn[(i + m - 1) % m].dot(kn[i]) > 0.8:
			na = (kn[(i + m - 1) % m] + kn[i]).normalized()
		if kn[j].dot(kn[i]) > 0.8:
			nb = (kn[j] + kn[i]).normalized()
		for q in [[um[i], um[j], um[i], um[j], -hy, hy - re, 0.0], [um[i], um[j], innen[i], innen[j], hy - re, hy, 1.0]]:
			var o := v.size()
			for e in [[q[0], q[4], na], [q[1], q[4], nb], [q[3], q[5], nb], [q[2], q[5], na]]:
				v.append(Vector3(e[0].x, e[1], e[0].y))
				n.append(Vector3(e[2].x, q[6], e[2].y).normalized())
				uv.append(Vector2((e[0].x + e[0].y) / per, -e[1] / size.y + 0.5))
				col.append(Color.WHITE if q[6] > 0.5 else FACE * (0.82 if e[1] < 0.0 else 1.0))
			ix.append_array([o, o + 2, o + 1, o, o + 3, o + 2])
	var o2 := v.size()
	for p in innen:
		v.append(Vector3(p.x, hy, p.y))
		n.append(Vector3.UP)
		uv.append(Vector2(0.5 + p.x / size.x, 0.5 + p.y / size.z))
		col.append(FACE)
	for i in Geometry2D.triangulate_polygon(innen):
		ix.append(i + o2)
	# Drehsinn aus der Normalen ableiten
	for i in range(0, ix.size(), 3):
		if (v[ix[i + 1]] - v[ix[i]]).cross(v[ix[i + 2]] - v[ix[i]]).dot(n[ix[i]]) > 0.0:
			var x := ix[i + 1]
			ix[i + 1] = ix[i + 2]
			ix[i + 2] = x
	return _commit(v, n, uv, col, ix)


## Förderschnecke um Y (0..h); r0 unten, r1 oben
static func auger(r_in: float, r0: float, r1: float, h: float, turns: float, th := 0.025) -> ArrayMesh:
	var st := int(turns * 22 * maxf(detail, 0.6))
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var col := PackedColorArray()
	var ix := PackedInt32Array()
	for i in st + 1:
		var t := float(i) / st
		var a := t * turns * TAU
		var d := Vector3(cos(a), 0, sin(a))
		var rr := lerpf(r0, r1, t)
		var y := t * h
		var slope := h / (turns * TAU * maxf(rr, 0.05))
		var up := (Vector3.UP - Vector3(-sin(a), 0, cos(a)) * slope).normalized()
		for q in [[r_in, th * 0.8, up], [rr - th * 0.4, th * 0.5, up], [rr, th * 0.25, d], [rr, -th * 0.25, d], [rr - th * 0.4, -th * 0.5, -up], [r_in, -th * 0.8, -up]]:
			v.append(d * float(q[0]) + Vector3(0, y + float(q[1]), 0))
			n.append(q[2])
			uv.append(Vector2(t * turns, float(q[0])))
			col.append(Color.WHITE if float(q[0]) >= rr - 0.001 else FACE)
	for i in st:
		for j in 5:
			var q0 := i * 6 + j
			ix.append_array([q0, q0 + 1, q0 + 7, q0, q0 + 7, q0 + 6])
	return _commit(v, n, uv, col, ix)


## Gebrochener Felsblock: Schnitt zufälliger Ebenen mit leicht gerundeten Kanten und rauen Bruchflächen.
## radius = Halbachsen, planes = Zahl der Bruchflächen, bevel = Rundung der Kanten (0.02 scharf .. 0.2 weich)
static func boulder(radius: Vector3, sub: int, planes: int, bevel: float, amp: float, sd: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var ns := FastNoiseLite.new()
	ns.seed = sd
	ns.frequency = 1.6
	ns.fractal_octaves = 3
	var pn: Array[Vector3] = []
	var pd := PackedFloat32Array()
	for i in planes:
		# gleichmäßig verteilte Richtungen (Fibonacci), leicht verrückt
		var y := 1.0 - 2.0 * (i + 0.5) / planes
		var a := i * 2.399963 + rng.randf() * 0.7
		var q := sqrt(1.0 - y * y)
		pn.append((Vector3(cos(a) * q, y, sin(a) * q) + Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * 0.16).normalized())
		pd.append(rng.randf_range(0.66, 0.98))
	var v := PackedVector3Array()
	var ix := PackedInt32Array()
	var ids := {}
	for f in 6:
		var ax := f / 2
		var sg := 1.0 if f % 2 == 0 else -1.0
		var grid := []
		for j in sub + 1:
			for i in sub + 1:
				var c := Vector3.ZERO
				c[ax] = sg
				c[(ax + 1) % 3] = tan((float(i) / sub * 2.0 - 1.0) * PI * 0.25)
				c[(ax + 2) % 3] = tan((float(j) / sub * 2.0 - 1.0) * PI * 0.25)
				var d := c.normalized()
				var key := Vector3i((d * 5000.0).round())
				if not ids.has(key):
					ids[key] = v.size()
					var r := 1.15
					for k in planes:
						var dt := d.dot(pn[k])
						if dt > 0.05:
							var t := pd[k] / dt
							var h := maxf(bevel - absf(r - t), 0.0) / bevel
							r = minf(r, t) - h * h * bevel * 0.25
					r *= 1.0 + ns.get_noise_3dv(d * 2.0) * amp
					v.append(d * r * radius)
				grid.append(ids[key])
		for j in sub:
			for i in sub:
				var a: int = grid[j * (sub + 1) + i]
				var b: int = grid[j * (sub + 1) + i + 1]
				var c2: int = grid[(j + 1) * (sub + 1) + i + 1]
				var e: int = grid[(j + 1) * (sub + 1) + i]
				ix.append_array([a, c2, b, a, e, c2] if sg > 0.0 else [a, b, c2, a, c2, e])
	var n := PackedVector3Array()
	n.resize(v.size())
	for i in range(0, ix.size(), 3):
		var fn := (v[ix[i + 2]] - v[ix[i]]).cross(v[ix[i + 1]] - v[ix[i]])
		for q in 3:
			n[ix[i + q]] += fn
	var uv := PackedVector2Array()
	var col := PackedColorArray()
	for i in v.size():
		n[i] = n[i].normalized()
		uv.append(Vector2(v[i].x, v[i].z))
		var up := clampf(0.62 + n[i].y * 0.3 + 0.12 * ns.get_noise_3dv(v[i] * 6.0 / radius.x), 0.35, 1.0)
		col.append(Color(up, up, up))
	return _commit(v, n, uv, col, ix)


## Organische Kugel mit mehrstufigem Rauschen. ridge > 0 erzeugt Kanten und Klüfte (Fels).
## shape(dir) -> Vector3 kann die Grundform verändern.
static func blob(radius: Vector3, sub: int, amp: float, freq: float, sd: int, ridge := 0.0, flat_y := -9.0, col_fn := Callable()) -> ArrayMesh:
	var ns := FastNoiseLite.new()
	ns.seed = sd
	ns.frequency = freq
	ns.fractal_octaves = 4
	var nr := FastNoiseLite.new()
	nr.seed = sd + 9
	nr.noise_type = FastNoiseLite.TYPE_CELLULAR
	nr.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
	nr.frequency = freq * 0.8
	nr.fractal_type = FastNoiseLite.FRACTAL_NONE
	# Würfelkugel: gleichmäßige Dreiecke ohne Pole
	var v := PackedVector3Array()
	var ix := PackedInt32Array()
	var ids := {}
	for f in 6:
		var ax := f / 2
		var sg := 1.0 if f % 2 == 0 else -1.0
		var grid := []
		for j in sub + 1:
			for i in sub + 1:
				var c := Vector3.ZERO
				c[ax] = sg
				c[(ax + 1) % 3] = tan((float(i) / sub * 2.0 - 1.0) * PI * 0.25)
				c[(ax + 2) % 3] = tan((float(j) / sub * 2.0 - 1.0) * PI * 0.25)
				var d := c.normalized()
				var key := Vector3i((d * 5000.0).round())
				if not ids.has(key):
					ids[key] = v.size()
					var h := ns.get_noise_3dv(d * 2.0) * amp
					if ridge > 0.0:
						# Zellgrenzen werden zu Klüften, Zellen zu leicht gewölbten Bruchflächen
						var cd := nr.get_noise_3dv(d * 2.0) + 1.0
						h += (0.3 - cd * cd) * ridge
					var p := d * (1.0 + h) * radius
					p.y = maxf(p.y, flat_y)
					v.append(p)
				grid.append(ids[key])
		for j in sub:
			for i in sub:
				var a: int = grid[j * (sub + 1) + i]
				var b: int = grid[j * (sub + 1) + i + 1]
				var c2: int = grid[(j + 1) * (sub + 1) + i + 1]
				var e: int = grid[(j + 1) * (sub + 1) + i]
				ix.append_array([a, c2, b, a, e, c2] if sg > 0.0 else [a, b, c2, a, c2, e])
	var n := PackedVector3Array()
	n.resize(v.size())
	for i in range(0, ix.size(), 3):
		var fn := (v[ix[i + 2]] - v[ix[i]]).cross(v[ix[i + 1]] - v[ix[i]])
		for q in 3:
			n[ix[i + q]] += fn
	var uv := PackedVector2Array()
	var col := PackedColorArray()
	for i in v.size():
		n[i] = n[i].normalized()
		uv.append(Vector2(v[i].x, v[i].z))
		var up := clampf(0.62 + n[i].y * 0.3 + 0.12 * ns.get_noise_3dv(v[i] * 6.0 / radius.x), 0.35, 1.0)
		col.append(col_fn.call(v[i], n[i]) if col_fn.is_valid() else Color(up, up, up))
	return _commit(v, n, uv, col, ix)


## Kristall: sechskantiges Prisma mit Spitze (flache Facetten)
static func crystal(r: float, h: float, sd: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var tip := Vector3(rng.randf_range(-0.3, 0.3) * r, h, rng.randf_range(-0.3, 0.3) * r)
	var lo := []
	var mid := []
	for i in 6:
		var a := TAU * i / 6.0 + rng.randf_range(-0.16, 0.16)
		var q := Vector3(cos(a), 0, sin(a)) * r * rng.randf_range(0.85, 1.1)
		lo.append(q * 0.8)
		mid.append(q + Vector3(0, h * rng.randf_range(0.62, 0.78), 0))
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var col := PackedColorArray()
	var ix := PackedInt32Array()
	for i in 6:
		var j := (i + 1) % 6
		for poly in [[lo[i], mid[i], mid[j], lo[j]], [mid[i], tip, mid[j]]]:
			var fn: Vector3 = (poly[2] - poly[0]).cross(poly[1] - poly[0]).normalized()
			if fn.dot((poly[0] + poly[1]) * Vector3(1, 0, 1)) < 0.0:
				fn = -fn
			var b := v.size()
			for p in poly:
				v.append(p)
				n.append(fn)
				uv.append(Vector2(p.x, p.y))
				var g := lerpf(0.45, 1.0, clampf(p.y / h, 0.0, 1.0))
				col.append(Color(g, g, g))
			for t in range(1, poly.size() - 1):
				var cr: Vector3 = (poly[t] - poly[0]).cross(poly[t + 1] - poly[0])
				ix.append_array([b, b + t + 1, b + t] if cr.dot(fn) > 0.0 else [b, b + t, b + t + 1])
	return _commit(v, n, uv, col, ix)


## Profil [(Querversatz, Höhe), …] entlang eines Bandstücks (gerade oder Viertelkurve um (+0.5,+0.5)).
## UV.x läuft entlang des Bandes (0..1), UV.y quer. links: Kurve gespiegelt (als eigenes Netz: ein gespiegeltes MultiMesh
## zeigt seine Rückseiten)
static func belt_extrude(prof: Array, curve: bool, shade := [], links := false) -> ArrayMesh:
	var st := (24 if detail > 0.6 else 12) if curve else 1
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var col := PackedColorArray()
	var ix := PackedInt32Array()
	var m := prof.size()
	for i in st + 1:
		var t := float(i) / st
		for j in m - 1:
			var a: Vector2 = prof[j]
			var b: Vector2 = prof[j + 1]
			var nn := Vector2(-(b.y - a.y), b.x - a.x).normalized()
			for q in [a, b]:
				var side: Vector3
				var base: Vector3
				if curve:
					# Laufrichtung wie beim Kurven-Gegenstandspfad: Winkel PI -> 3/2 PI
					var th := PI + t * PI * 0.5
					var d := Vector3(cos(th), 0, sin(th))
					base = Vector3(0.5, 0, 0.5) + d * 0.5
					side = -d
				else:
					base = Vector3(t - 0.5, 0, 0)
					side = Vector3(0, 0, 1)
				v.append(base + side * q.x + Vector3(0, q.y, 0))
				n.append(side * nn.x + Vector3(0, nn.y, 0))
				uv.append(Vector2(t, q.x + 0.5))
				col.append(shade[j] if j < shade.size() else Color.WHITE)
	var w := (m - 1) * 2
	for i in st:
		for j in m - 1:
			var q0 := i * w + j * 2
			ix.append_array([q0, q0 + w + 1, q0 + 1, q0, q0 + w, q0 + w + 1])
	if links:
		for i in v.size():
			v[i].z = -v[i].z
			n[i].z = -n[i].z
	# Drehsinn aus der Normalen ableiten
	for i in range(0, ix.size(), 3):
		if (v[ix[i + 1]] - v[ix[i]]).cross(v[ix[i + 2]] - v[ix[i]]).dot(n[ix[i]]) > 0.0:
			var x := ix[i + 1]
			ix[i + 1] = ix[i + 2]
			ix[i + 2] = x
	return _commit(v, n, uv, col, ix)


## Punkte und Werte weich interpolieren (Catmull-Rom); vals = Zahlen je Punkt
static func smooth(pts: Array, vals: Array, sub := 5) -> Array:
	if detail < 0.6:
		sub = 2
	var op := []
	var ov := []
	var n := pts.size()
	for i in n - 1:
		var a = pts[maxi(i - 1, 0)]
		var b = pts[i]
		var c = pts[i + 1]
		var d = pts[mini(i + 2, n - 1)]
		for k in sub:
			var t := float(k) / sub
			op.append(0.5 * (b * 2.0 + (c - a) * t + (a * 2.0 - b * 5.0 + c * 4.0 - d) * t * t + (b * 3.0 - a - c * 3.0 + d) * t * t * t))
			ov.append(lerpf(float(vals[i]) if i < vals.size() else 1.0, float(vals[i + 1]) if i + 1 < vals.size() else 1.0, smoothstep(0.0, 1.0, t)))
	op.append(pts[n - 1])
	ov.append(float(vals[n - 1]) if vals.size() >= n else 1.0)
	return [op, ov]


## Mesh mit Tangenten (nötig für Normal-Maps ohne Triplanar-Projektion)
static func with_tangents(m: ArrayMesh) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.create_from(m, 0)
	st.generate_tangents()
	return st.commit()

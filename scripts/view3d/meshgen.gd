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


## Kugelsegment um die +X-Achse: Polarwinkel th0..th1 (0 = vorn)
static func sphere_x(radius: float, th0: float, th1: float, rings := 16, segs := 36, scale := Vector3.ONE) -> ArrayMesh:
	var rg := []
	for i in rings + 1:
		var th := lerpf(th0, th1, float(i) / rings)
		var rr := sin(th) * radius
		rg.append([Vector3(cos(th) * radius * scale.x, 0, 0), Vector3(0, rr * scale.y, 0), Vector3(0, 0, rr * scale.z), 2.0])
	return loft(rg, segs, th0 > 0.01, th1 < PI - 0.01, 1.0)


## Röhre entlang einer Punktfolge (Schläuche, Kabel)
static func tube_path(points: Array, radius: float, segs := 10, radii := []) -> ArrayMesh:
	var rings := []
	var n := points.size()
	var prev_u := Vector3.ZERO
	for i in n:
		var p: Vector3 = points[i]
		var t: Vector3 = ((points[mini(i + 1, n - 1)] as Vector3) - (points[maxi(i - 1, 0)] as Vector3)).normalized()
		var u := t.cross(Vector3.UP)
		if u.length() < 0.1:
			u = t.cross(Vector3.RIGHT)
		u = u.normalized()
		if prev_u != Vector3.ZERO and u.dot(prev_u) < 0.0:
			u = -u
		prev_u = u
		var v := t.cross(u).normalized()
		var rr: float = radius * (float(radii[i]) if i < radii.size() else 1.0)
		rings.append([p, u * rr, v * rr, 2.0])
	return loft(rings, segs, true, true, 4.0)


## Glatte Bézier-Punkte für tube_path
static func bezier(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n := 12) -> Array:
	var out := []
	for i in n + 1:
		var t := float(i) / n
		var it := 1.0 - t
		out.append(a * it * it * it + b * 3.0 * it * it * t + c * 3.0 * it * t * t + d * t * t * t)
	return out


## Flügel/Leitwerk: Profil (Tropfenform) entlang Z extrudiert, mit Zuspitzung
## root/tip: [x_vorne, x_hinten, dicke, y, z]
static func wing(root: Array, tip: Array, steps := 6, segs := 24) -> ArrayMesh:
	var rings := []
	for i in steps + 1:
		var t := float(i) / steps
		var xf: float = lerpf(root[0], tip[0], t)
		var xb: float = lerpf(root[1], tip[1], t)
		var th: float = lerpf(root[2], tip[2], t)
		var y: float = lerpf(root[3], tip[3], t)
		var z: float = lerpf(root[4], tip[4], t)
		var c := Vector3((xf + xb) * 0.5, y, z)
		rings.append([c, Vector3((xf - xb) * 0.5, 0, 0), Vector3(0, th * 0.5, 0), 2.0])
	return loft(rings, segs, true, true, 1.0)

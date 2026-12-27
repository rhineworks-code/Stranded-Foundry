extends RefCounted
## Generator 3: Höhenebenen und Landschaften. Alles entsteht allein aus dem Seed,
## Server und Mitspieler rechnen deshalb dieselbe Welt aus.
##
## Höhe: Ein Rauschfeld wird an drei Schwellen in Ebenen geschnitten (je STEP hoch).
## Meist fällt der Rand als Klippe ab, an manchen Stellen läuft er als Rampe aus.
## Ufer, Berge und die Absturzstelle liegen immer auf Ebene 0.
##
## Generator 4 (neue Welten): weite Wiesen mit langen, sanften Hängen, dazwischen nur noch stellenweise
## Klippen. Zu den Bergen steigt das Land als Vorgebirge an. Alles unterhalb der Bezeichnung „parts“.

const STEP := 1.3                        # Höhe einer Ebene in Kacheln (≈ 2,6 m)
const LV := [-0.07, 0.14, 0.32]           # Schwellen
const CLIFF_W := 0.27                    # halbe Breite einer Klippe
const RAMP_W := 3.8                      # halbe Länge einer Rampe
const CELL := 270.0                      # Abstand der Landschaften

const NORMAL := 0
const RUST := 1
const ICE := 2
const VOLC := 3
const SHROOM := 4
const NAMES := ["Grasland", "Rostwüste", "Eisregion", "Vulkangebiet", "Pilzwald"]

var world = null
var _n: FastNoiseLite
var _r: FastNoiseLite
var _b: FastNoiseLite
var _w: FastNoiseLite                    # Generator 4: Großformen
var _k: FastNoiseLite                    #   wo Klippen stehen
var _u: FastNoiseLite                    #   sanfte Bodenwellen
var _sites := {}
var _lock := Mutex.new()                 # die Zwischenspeicher füllen auch Hintergrundaufgaben
var _ring := {}


func _mk(s: int, f: float, o: int) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = s
	n.frequency = f
	n.fractal_octaves = o
	if o == 1:
		n.fractal_type = FastNoiseLite.FRACTAL_NONE
	return n


func setup(p_seed: int) -> void:
	_n = _mk(p_seed + 301, 0.0105, 2)
	_r = _mk(p_seed + 302, 0.032, 1)
	_b = _mk(p_seed + 303, 0.021, 2)
	_w = _mk(p_seed + 304, 0.0056, 2)
	_w.fractal_gain = 0.42
	_k = _mk(p_seed + 305, 0.0105, 1)
	_u = _mk(p_seed + 306, 0.026, 1)
	_sites = {}
	_ring = {}
	# Rund um das Startgebiet liegt jede der vier Landschaften einmal direkt daneben
	var rng := RandomNumberGenerator.new()
	rng.seed = p_seed * 7 + 5
	var order := [RUST, ICE, VOLC, SHROOM]
	for i in range(3, 0, -1):
		var j := rng.randi() % (i + 1)
		var tmp = order[i]
		order[i] = order[j]
		order[j] = tmp
	var dirs := [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]
	for i in 4:
		_ring[dirs[i]] = order[i]
	_ring[Vector2i.ZERO] = NORMAL


# ---------------------------------------------------------------- Landschaften
func _site(c: Vector2i) -> Vector3:      # Mitte (rel. zur Kartenmitte) und Art
	_lock.lock()
	var da = _sites.get(c)
	_lock.unlock()
	if da != null:
		return da
	var s: int = world.seed_value % 9973
	var hx: int = world._hash(c.x + 500, c.y + 500, 311 + s) % 1000
	var hy: int = world._hash(c.x + 500, c.y + 500, 312 + s) % 1000
	var jit := 0.0 if c == Vector2i.ZERO else (40.0 if _ring.has(c) else 75.0)
	var p := Vector2(c) * CELL + Vector2(hx / 500.0 - 1.0, hy / 500.0 - 1.0) * jit
	var k: int
	if _ring.has(c):
		k = _ring[c]
	else:
		var r: int = world._hash(c.x + 500, c.y + 500, 313 + s) % 100
		k = NORMAL if r < 28 else 1 + (r - 28) / 18
	return Vector3(p.x, p.y, float(k))


## Zwischenspeicher vorab füllen (danach nur noch gelesen – sicher für Hintergrundaufgaben)
func warm(x: float, y: float) -> void:
	var q: Vector2 = (Vector2(x, y) - world.center()) / CELL
	var c := Vector2i(roundi(q.x), roundi(q.y))
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			var k := c + Vector2i(dx, dy)
			if not _sites.has(k):
				var st := _site(k)
				_lock.lock()
				_sites[k] = st
				_lock.unlock()


## Anteile (Rostwüste, Eis, Vulkan, Pilzwald); Grasland ist der Rest
func biome(x: float, y: float) -> Vector4:
	var c0: Vector2 = world.center()
	var p := Vector2(x, y) - c0 + Vector2(_b.get_noise_2d(x, y), _b.get_noise_2d(x + 731.0, y - 512.0)) * 46.0
	var c := Vector2i(roundi(p.x / CELL), roundi(p.y / CELL))
	var d1 := INF
	var d2 := INF
	var k1 := 0
	var k2 := 0
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var s := _site(c + Vector2i(dx, dy))
			var d := Vector2(s.x, s.y).distance_to(p)
			var k := int(s.z)
			if d < d1:
				if k != k1:
					d2 = d1
					k2 = k1
				d1 = d
				k1 = k
			elif d < d2 and k != k1:
				d2 = d
				k2 = k
	var w := 0.5 + 0.5 * smoothstep(0.0, 14.0, d2 - d1)
	var v := Vector4.ZERO
	if k1 > 0:
		v[k1 - 1] += w
	if k2 > 0:
		v[k2 - 1] += 1.0 - w
	return v


## Womit sich ein See hier füllt: 0 Wasser, 1 Eis, 2 Lava
static func _nass(k: int) -> int:
	return 1 if k == ICE else (2 if k == VOLC else 0)


## Generator 5: Zwischen Wasser, Eis und Lava bleibt immer ein Streifen Land, damit jeder See ganz zu einer Landschaft
## gehört. 1 = mitten auf der Grenze, 0 = weit genug weg
func trennung(x: float, y: float) -> float:
	var c0: Vector2 = world.center()
	var p := Vector2(x, y) - c0 + Vector2(_b.get_noise_2d(x, y), _b.get_noise_2d(x + 731.0, y - 512.0)) * 46.0
	var c := Vector2i(roundi(p.x / CELL), roundi(p.y / CELL))
	var d := [INF, INF, INF]
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var s := _site(c + Vector2i(dx, dy))
			var n := _nass(int(s.z))
			d[n] = minf(d[n], Vector2(s.x, s.y).distance_to(p))
	d.sort()
	return smoothstep(19.0, 9.0, d[1] - d[0])


static func main_of(v: Vector4) -> int:
	var b := 1.0 - v.x - v.y - v.z - v.w
	var k := 0
	for i in 4:
		if v[i] > b:
			b = v[i]
			k = i + 1
	return k


func biome_at(x: float, y: float) -> int:
	return main_of(biome(x, y))


# ---------------------------------------------------------------- Höhe
## Rohwert vor dem Schneiden; mts = Berge in der Nähe (mountains.around)
func raw(x: float, y: float, mts: Array) -> float:
	var v := _n.get_noise_2d(x, y)
	if v < LV[0] - 0.25:
		return v
	var c: Vector2 = world.center()
	var dx := x - c.x
	var dy := y - c.y
	v -= smoothstep(0.21, 0.34, world._wn.get_noise_2d(x, y)) * 1.3
	var d2 := dx * dx + dy * dy
	if d2 < 2700.0:
		# rund um das Wrack und an den ersten Erzfeldern ist Platz zum Bauen
		v -= (1.0 - smoothstep(20.0, 33.0, sqrt(d2) + _r.get_noise_2d(x, y) * 4.0)) * 1.4
		for q in world._start_patches:
			var pc: Vector2 = q["c"]
			var pd := pc.distance_to(Vector2(x, y))
			if pd < 15.0:
				v -= (1.0 - smoothstep(8.5, 15.0, pd)) * 1.4
	var e: float = world.map_limit() - maxf(absf(dx), absf(dy))
	if e < 60.0:
		v -= (1.0 - smoothstep(24.0, 60.0, e)) * 1.4
	for q in mts:
		var m: Dictionary = q["m"]
		var mx: float = x - m["c"].x
		var my: float = y - m["c"].y
		var u: float = (mx * m["cs"] + my * m["sn"]) / m["a"]
		var w: float = (my * m["cs"] - mx * m["sn"]) / m["b"]
		var r := sqrt(u * u + w * w)
		if r < 1.8:
			v -= (1.0 - smoothstep(1.42, 1.8, r)) * 1.4
	return v


func mts_for(rect: Rect2) -> Array:
	return world.mountains.around(rect.grow(26.0 if world.gen < 4 else 48.0))


# ---------------------------------------------------------------- Generator 4
const STEP4 := 1.75                      # Höhe einer Stufe (Hang oder Klippe)
const LV4 := [-0.17, 0.05, 0.27]         # Schwellen der Großform
const DV4 := 0.062                       # halbe Breite eines sanften Hangs im Rauschfeld
const FOOT := 4.6                        # so hoch steigt das Vorgebirge bis zum Fels
const EVEN4 := 0.10                      # bis zu diesem Höhenunterschied gilt eine Kachel als eben


static func _rise(s: float, k: float, soft: float) -> float:
	return k * s * s / (s + soft) if s > 0.0 else 0.0


## So viel trockener ist es auf den Höhen
static func _dry(v: float) -> float:
	return 0.86 * smoothstep(-0.26, 0.10, v) - 0.06


func dry(x: float, y: float) -> float:
	return _dry(_w.get_noise_2d(x, y))


## Zutaten der Höhe: x = Großform (Rauschwert), y = Deckel (so hoch darf es hier höchstens werden),
## z = Bodenwellen und Vorgebirge, w = Klippenanteil (0 sanfter Hang, 1 Klippe)
func parts(x: float, y: float, mts: Array) -> Vector4:
	var c: Vector2 = world.center()
	var dx := x - c.x
	var dy := y - c.y
	# Ufer laufen flach aus: je weiter weg vom Wasser, desto höher darf es werden
	var v := _w.get_noise_2d(x, y)
	var cap := _rise(0.335 - world._wn.get_noise_2d(x, y) + _dry(v), 8.0, 0.22)
	var d2 := dx * dx + dy * dy
	if d2 < 8100.0:
		# rund um das Wrack und an den ersten Erzfeldern ist Platz zum Bauen
		var d := sqrt(d2)
		cap = minf(cap, _rise(d - 21.0 - _r.get_noise_2d(x, y) * 4.0, 0.16, 9.0))
		for q in world._start_patches:
			var pd: float = (q["c"] as Vector2).distance_to(Vector2(x, y))
			if pd < 34.0:
				cap = minf(cap, _rise(pd - 8.5, 0.20, 6.0))
	var e: float = world.map_limit() - maxf(absf(dx), absf(dy))
	if e < 80.0:
		cap = minf(cap, _rise(e - 24.0, 0.20, 8.0))
	var z := 0.34 + 0.34 * _u.get_noise_2d(x, y)
	var cl := smoothstep(0.04, 0.24, _k.get_noise_2d(x, y))
	if not mts.is_empty():
		var sn: float = world.mountains._shape.get_noise_2d(x, y) * 0.34
		var fu := -9.0
		for q in mts:
			var m: Dictionary = q["m"]
			var mx: float = x - m["c"].x
			var my: float = y - m["c"].y
			var u: float = (mx * m["cs"] + my * m["sn"]) / m["a"]
			var w: float = (my * m["cs"] - mx * m["sn"]) / m["b"]
			var r2 := u * u + w * w
			if r2 > 5.3:
				continue
			fu = maxf(fu, 1.0 - sqrt(r2))
			for g: Vector2 in m["gates"]:
				# vor den Höhleneingängen bleibt es eben
				var gd := g.distance_to(Vector2(x, y))
				if gd < 40.0:
					cap = minf(cap, _rise(gd - 5.0, 0.22, 6.0))
		if fu > -1.2:
			fu += sn * smoothstep(-1.2, -0.4, fu)
			var t := smoothstep(-1.2, 0.02, fu)
			z += FOOT * t * (0.35 + 0.65 * t)
			cl *= 1.0 - smoothstep(-0.75, -0.38, fu)
	return Vector4(v, cap, z, cl)


## Höhe a unter dem Deckel b, weich begrenzt
static func _under(a: float, b: float) -> float:
	if b <= 0.0 or a <= 0.0:
		return 0.0
	var r := a / b
	r *= r
	return a / sqrt(sqrt(1.0 + r * r))


## Höhe aus den Zutaten; g = Gefälle der Großform je Kachel.
## Rückgabe: x = Höhe, y = Abstand zur nächsten Klippenkante (Kacheln), z = deren Nummer oder -1
func shape4(p: Vector4, g: float, snap := -1.0) -> Vector3:
	var a := p.z
	var bd := -99.0
	var bi := -1.0
	g = maxf(g, 0.0018)
	for i in LV4.size():
		var dv: float = p.x - LV4[i]
		var soft := smoothstep(-DV4, DV4, dv)
		if p.w > 0.0:
			var d := dv / g
			if absf(d) < absf(bd):
				bd = d
				bi = i
			var hard := smoothstep(-CLIFF_W, CLIFF_W, d)
			if snap >= 0.0 and absf(d) < 1.0:
				hard = snap
			a += STEP4 * lerpf(soft, hard, p.w)
		else:
			a += STEP4 * soft
	return Vector3(_under(a, p.y), bd, bi)


## Bodenhöhe am und unter dem Fels (dort gibt es keine Klippen): darauf sitzt der Berg
func sockel(x: float, y: float, mts: Array) -> float:
	return shape4(parts(x, y, mts), 1.0).x


## Im Fels senkt sich der Boden auf 0, dort liegen die Höhlen
func _in_rock(x: float, y: float, mts: Array) -> float:
	var f := -1.0
	for q in mts:
		f = maxf(f, world.mountains.field(q["m"], x, y))
	return 1.0 - smoothstep(0.02, 0.09, f)


func _fill4(c: Vector2i, mts: Array) -> Array:
	var CH: int = world.CHUNK
	var x0 := c.x * CH
	var y0 := c.y * CH
	var S := CH + 3
	var v := PackedFloat32Array()
	v.resize(S * S)
	for j in S:
		for i in S:
			v[j * S + i] = _w.get_noise_2d(x0 + i - 1, y0 + j - 1)
	var hh := PackedFloat32Array()
	hh.resize((CH + 1) * (CH + 1))
	for j in CH + 1:
		for i in CH + 1:
			var k := (j + 1) * S + i + 1
			var g := Vector2(v[k + 1] - v[k - 1], v[k + S] - v[k - S]).length() * 0.5
			var h := shape4(parts(x0 + i, y0 + j, mts), g).x
			if h > 0.0 and not mts.is_empty():
				h *= _in_rock(x0 + i, y0 + j, mts)
			hh[j * (CH + 1) + i] = h
	var sl := PackedByteArray()
	sl.resize(CH * CH)
	for j in CH:
		for i in CH:
			var k := j * (CH + 1) + i
			var a := hh[k]
			var b := hh[k + 1]
			var d := hh[k + CH + 1]
			var e := hh[k + CH + 2]
			var df := maxf(maxf(a, b), maxf(d, e)) - minf(minf(a, b), minf(d, e))
			sl[j * CH + i] = 0 if df < EVEN4 else (1 if df < 0.62 else 2)
	return [hh, sl]


func _build4(x0: int, y0: int, CH: int) -> Array:
	var mts := mts_for(Rect2(x0, y0, CH, CH))
	var N := CH * 2 + 1
	var S := N + 4                  # zwei Punkte Rand: Gefälle und Normalen passen über Chunkgrenzen
	var v := PackedFloat32Array()
	v.resize(S * S)
	for j in S:
		for i in S:
			v[j * S + i] = _w.get_noise_2d(x0 + (i - 2) * 0.5, y0 + (j - 2) * 0.5)
	var pt := PackedVector3Array()
	pt.resize(S * S)
	var hi := 0.0
	for j in range(1, S - 1):
		for i in range(1, S - 1):
			var k := j * S + i
			var x := x0 + (i - 2) * 0.5
			var y := y0 + (j - 2) * 0.5
			var p := parts(x, y, mts)
			var g := Vector2(v[k + 1] - v[k - 1], v[k + S] - v[k - S])      # je Kachel
			var gl := g.length()
			var s := shape4(p, gl)
			var o := Vector3(x, s.x, y)
			if p.w > 0.12 and gl > 0.0018 and absf(s.y) < CLIFF_W + 0.36:
				# auf Ober- bzw. Unterkante schieben: klare Kante statt Sägezahn
				var top := s.y >= 0.0
				var q := g / gl
				var mv := clampf((CLIFF_W if top else -CLIFF_W) - s.y, -0.40, 0.40)
				var rk := _r.get_noise_2d(x * 17.0, y * 17.0)
				mv += rk * (0.16 if top else 0.22)
				var h := shape4(p, gl, 1.0 if top else 0.0).x
				o = Vector3(x + q.x * mv, h + (rk * 0.10 - 0.02 if top else 0.0) * p.w, y + q.y * mv)
			if o.y > 0.0 and not mts.is_empty():
				o.y *= _in_rock(x, y, mts)
			hi = maxf(hi, o.y)
			pt[k] = o
	if hi < 0.004:
		return []
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	vs.resize(N * N)
	ns.resize(N * N)
	for j in N:
		for i in N:
			var k := (j + 2) * S + i + 2
			vs[j * N + i] = pt[k]
			var n := (pt[k + S] - pt[k - S]).cross(pt[k + 1] - pt[k - 1])
			ns[j * N + i] = n.normalized() if n.length() > 1e-6 else Vector3.UP
	return [_rel(vs, x0, y0), ns, _indices(vs, N)]


## Punkte ab der Chunkecke: genau bleibt es so auch weit weg vom Nullpunkt
static func _rel(vs: PackedVector3Array, x0: int, y0: int) -> PackedVector3Array:
	var o := Vector3(x0, 0, y0)
	for i in vs.size():
		vs[i] -= o
	return vs


## Dreiecke; die Diagonale folgt der Kante
func _indices(vs: PackedVector3Array, N: int) -> PackedInt32Array:
	var ix := PackedInt32Array()
	ix.resize((N - 1) * (N - 1) * 6)
	var o := 0
	for j in N - 1:
		for i in N - 1:
			var a := j * N + i
			var b := a + 1
			var c := a + N
			var d := c + 1
			if absf(vs[a].y - vs[d].y) < absf(vs[b].y - vs[c].y):
				ix[o] = a; ix[o + 1] = b; ix[o + 2] = d; ix[o + 3] = a; ix[o + 4] = d; ix[o + 5] = c
			else:
				ix[o] = a; ix[o + 1] = b; ix[o + 2] = c; ix[o + 3] = b; ix[o + 4] = d; ix[o + 5] = c
			o += 6
	return ix


# ---------------------------------------------------------------- Generator 3


## Höhe und vorzeichenbehafteter Abstand zur nächsten Kante aus Rohwert und Gefälle.
## Rückgabe: x = Höhe, y = Abstand zur nächsten Stufe (Kacheln), z = halbe Breite dort
func shape(v: float, g: float, x: float, y: float) -> Vector3:
	if v < LV[0] - 0.2:
		return Vector3(0.0, -99.0, CLIFF_W)
	g = maxf(g, 0.0035)
	var ramp := smoothstep(0.36, 0.50, _r.get_noise_2d(x, y))
	var w := lerpf(CLIFF_W, RAMP_W, ramp)
	var h := 0.0
	var bd := -99.0
	for t in LV:
		var d: float = (v - t) / g
		h += STEP * smoothstep(-w, w, d)
		if absf(d) < absf(bd):
			bd = d
	return Vector3(h, bd, w)


## Eckhöhen (17 x 17) und Hangneigung (16 x 16) eines Chunks; mts = mts_for(Chunk)
func fill_chunk(c: Vector2i, mts: Array) -> Array:
	if world.gen >= 4:
		return _fill4(c, mts)
	var CH: int = world.CHUNK
	var x0 := c.x * CH
	var y0 := c.y * CH
	var S := CH + 3                 # Ecken von -1 bis CH + 1
	var r := PackedFloat32Array()
	r.resize(S * S)
	var hi := -9.0
	for j in S:
		for i in S:
			var v := raw(x0 + i - 1, y0 + j - 1, mts)
			r[j * S + i] = v
			hi = maxf(hi, v)
	var hh := PackedFloat32Array()
	hh.resize((CH + 1) * (CH + 1))
	hh.fill(0.0)
	if hi < LV[0] - 0.2:
		return [hh, world._block(CH * CH, 0)]      # ganz eben
	for j in CH + 1:
		for i in CH + 1:
			var k := (j + 1) * S + i + 1
			var g := Vector2(r[k + 1] - r[k - 1], r[k + S] - r[k - S]).length() * 0.5
			var h := shape(r[k], g, x0 + i, y0 + j).x
			hh[j * (CH + 1) + i] = h
	var sl := PackedByteArray()
	sl.resize(CH * CH)
	for j in CH:
		for i in CH:
			var k := j * (CH + 1) + i
			var a := hh[k]
			var b := hh[k + 1]
			var d := hh[k + CH + 1]
			var e := hh[k + CH + 2]
			var df := maxf(maxf(a, b), maxf(d, e)) - minf(minf(a, b), minf(d, e))
			sl[j * CH + i] = 0 if df < 0.06 else (1 if df < 0.62 else 2)
	return [hh, sl]


## Netz eines Chunks für die 3D-Ansicht: [Punkte, Normalen, Indizes]. Halbe Kacheln,
## Klippenkanten werden auf die Kante gezogen und bekommen Felsstruktur.
func build_chunk(x0: int, y0: int, CH: int) -> Array:
	if world.gen >= 4:
		return _build4(x0, y0, CH)
	var mts := mts_for(Rect2(x0, y0, CH, CH))
	var N := CH * 2 + 1
	var S := N + 2
	var r := PackedFloat32Array()
	r.resize(S * S)
	var hi := -9.0
	for j in S:
		for i in S:
			var v := raw(x0 + (i - 1) * 0.5, y0 + (j - 1) * 0.5, mts)
			r[j * S + i] = v
			hi = maxf(hi, v)
	if hi < LV[0] - 0.2:
		return []
	var pt := PackedVector3Array()
	pt.resize(S * S)
	for j in range(1, S - 1):
		for i in range(1, S - 1):
			var k := j * S + i
			var x := x0 + (i - 1) * 0.5
			var y := y0 + (j - 1) * 0.5
			var g := Vector2(r[k + 1] - r[k - 1], r[k + S] - r[k - S])      # je Kachel
			var gl := g.length()
			var s := shape(r[k], gl, x, y)
			var p := Vector3(x, s.x, y)
			if s.z < 0.9 and absf(s.y) < s.z + 0.36 and gl > 0.0035:
				# auf Ober- bzw. Unterkante schieben: klare Kante statt Sägezahn
				var want := s.z if s.y >= 0.0 else -s.z
				var q := g / gl
				var mv := clampf(want - s.y, -0.40, 0.40)
				var base := floorf(s.x / STEP + 0.5) * STEP
				var top: bool = s.y >= 0.0
				# Fels ausgewaschen: Kante springt vor und zurück, oben leicht gebrochen
				var rk := _r.get_noise_2d(x * 17.0, y * 17.0)
				mv += rk * (0.16 if top else 0.22)
				p = Vector3(x + q.x * mv, base + (rk * 0.10 - 0.02 if top else 0.0), y + q.y * mv)
			pt[k] = p
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	vs.resize(N * N)
	ns.resize(N * N)
	for j in N:
		for i in N:
			var k := (j + 1) * S + i + 1
			vs[j * N + i] = pt[k]
	# Normalen aus den Flächen; am Chunkrand aus dem Höhenfeld (gleich in beiden Nachbarn)
	for j in N:
		for i in N:
			var k := j * N + i
			var n := Vector3.ZERO
			if i > 0 and j > 0 and i < N - 1 and j < N - 1:
				n = (vs[k + N] - vs[k - N]).cross(vs[k + 1] - vs[k - 1])
			else:
				var q := (j + 1) * S + i + 1
				var g := Vector2(r[q + 1] - r[q - 1], r[q + S] - r[q - S])
				var gl := g.length()
				var s := shape(r[q], gl, vs[k].x, vs[k].z)
				var t := clampf(s.y / s.z, -1.0, 1.0)
				var sl := STEP * 0.75 * (1.0 - t * t) / s.z       # Ableitung von smoothstep(-w, w, d)
				if absf(s.y) < s.z + 0.05 and gl > 0.0035:
					n = Vector3(-g.x / gl * sl, 1.0, -g.y / gl * sl)
				else:
					n = Vector3.UP
			ns[k] = n.normalized() if n.length() > 1e-6 else Vector3.UP
	return [_rel(vs, x0, y0), ns, _indices(vs, N)]

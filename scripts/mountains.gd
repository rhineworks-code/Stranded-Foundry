extends RefCounted
## Gebirge mit Höhlen (Weltgenerator 2). Alles entsteht deterministisch aus dem Seed:
## Lage und Form der Berge, Kammern, Gänge und Eingänge. Ein Höhlennetz ist immer zusammenhängend
## (Spannbaum über alle Kammern) und hat mindestens zwei Eingänge.

const REGION := 208              # höchstens ein Berg je Region
const CELL_ROCK := 1
const CELL_CAVE := 2
const CEIL_H := 3.5              # größte Deckenhöhe

var world = null
var _cache := {}                 # Region -> Berg oder null
var _shape: FastNoiseLite
var _ridge: FastNoiseLite
var _rough: FastNoiseLite
var _starter = null
var _lock := Mutex.new()         # around() rufen auch Hintergrundaufgaben auf


func setup(seed_value: int) -> void:
	_cache = {}
	_starter = null
	_shape = _mk(seed_value + 301, 0.028, 4)
	_ridge = _mk(seed_value + 302, 0.045, 4)
	_rough = _mk(seed_value + 303, 0.17, 2)


func _mk(s: int, f: float, o: int) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = s
	n.frequency = f
	n.fractal_octaves = o
	return n


## Berg in der Nähe des Starts, damit man früh einen findet
func _start_mountain() -> Dictionary:
	if _starter == null:
		var rng := RandomNumberGenerator.new()
		rng.seed = world.seed_value + 5151
		var a := rng.randf() * TAU
		_starter = _make(world.center() + Vector2(cos(a), sin(a)) * 104.0, 34.0, 27.0, rng.randf() * PI, world.seed_value + 77)
	return _starter


## Eingang des ersten Berges, der dem Schiff am nächsten liegt
func start_gate() -> Vector2:
	var best: Vector2 = _start_mountain()["c"]
	var bd := INF
	for q in _start_mountain()["gates"]:
		var d: float = q.distance_to(world.center())
		if d < bd:
			bd = d
			best = q
	return best


func _region(r: Vector2i):
	_lock.lock()
	var have := _cache.has(r)
	var out = _cache.get(r)
	_lock.unlock()
	if have:
		return out
	out = null
	var h: int = world._hash(r.x + 300, r.y + 300, 611 + world.seed_value % 971)
	if h % 100 < 86:
		var rng := RandomNumberGenerator.new()
		rng.seed = h * 7919 + world.seed_value
		var a := rng.randf_range(30.0, 58.0)
		var b := a * rng.randf_range(0.62, 0.95)
		var m := a * 1.25
		var c := Vector2(r * REGION) + Vector2(rng.randf_range(m, REGION - m), rng.randf_range(m, REGION - m))
		var d: float = c.distance_to(world.center())
		var st := _start_mountain()
		var mid: Vector2 = world.center()
		var edge: float = maxf(absf(c.x - mid.x), absf(c.y - mid.y))
		if d > 120.0 + a and edge < world.map_limit() - a - 24.0 and c.distance_to(st["c"]) > a + 70.0:
			out = _make(c, a, b, rng.randf() * PI, h)
	_lock.lock()
	_cache[r] = out
	_lock.unlock()
	return out


func _make(c: Vector2, a: float, b: float, rot: float, sd: int) -> Dictionary:
	var m := {"c": c, "a": a, "b": b, "cs": cos(rot), "sn": sin(rot), "h": 8.0 + a * 0.26 if world.gen < 4 else 11.0 + a * 0.46, "seed": sd, "r": maxf(a, b) * 1.4, "segs": [], "nodes": []}
	_carve(m)
	return m


## Bergfeld: > 0 im Berg, 1 in der Mitte
func field(m: Dictionary, x: float, y: float) -> float:
	var dx: float = x - m["c"].x
	var dy: float = y - m["c"].y
	var u: float = (dx * m["cs"] + dy * m["sn"]) / m["a"]
	var v: float = (dy * m["cs"] - dx * m["sn"]) / m["b"]
	var q := sqrt(u * u + v * v)
	if q > 1.45:
		return -1.0
	return 1.0 - q + 0.34 * _shape.get_noise_2d(x, y)


## Kammern, Gänge und Eingänge festlegen
func _carve(m: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(m["seed"]) * 31 + 7
	var want := clampi(int(m["a"] / 5.5), 5, 11)
	var nodes: Array = []
	for i in 400:
		if nodes.size() >= want:
			break
		var an := rng.randf() * TAU
		var p: Vector2 = m["c"] + Vector2(cos(an), sin(an)) * sqrt(rng.randf()) * m["a"]
		if field(m, p.x, p.y) < 0.34:
			continue
		var ok := true
		for n in nodes:
			if n["p"].distance_to(p) < 10.5:
				ok = false
				break
		if ok:
			nodes.append({"p": p, "r": rng.randf_range(3.6, 6.2)})
	if nodes.is_empty():
		nodes.append({"p": m["c"], "r": 5.0})
	var segs: Array = []
	for n in nodes:
		segs.append([n["p"], n["p"] + Vector2(rng.randf_range(-2, 2), rng.randf_range(-2, 2)), n["r"]])
	# Spannbaum: jede Kammer ist erreichbar
	var inside := [0]
	var links := {}
	while inside.size() < nodes.size():
		var best := [INF, 0, 0]
		for i in inside:
			for j in nodes.size():
				if j in inside:
					continue
				var d: float = nodes[i]["p"].distance_to(nodes[j]["p"])
				if d < best[0]:
					best = [d, i, j]
		inside.append(best[2])
		links[Vector2i(mini(best[1], best[2]), maxi(best[1], best[2]))] = true
	for k in maxi(1, nodes.size() / 4):       # ein paar Rundwege
		var i := rng.randi() % nodes.size()
		var j := rng.randi() % nodes.size()
		if i != j and nodes[i]["p"].distance_to(nodes[j]["p"]) < 26.0:
			links[Vector2i(mini(i, j), maxi(i, j))] = true
	for l in links:
		_corridor(segs, nodes[l.x]["p"], nodes[l.y]["p"], rng.randf_range(1.95, 2.6), rng)
	# Eingänge: von der äußersten Kammer je Richtung nach draußen
	var gates: Array = []
	var a0 := rng.randf() * TAU
	var ng := 2 if nodes.size() < 7 else 3
	for g in ng:
		var dir := Vector2.from_angle(a0 + g * TAU / ng + rng.randf_range(-0.3, 0.3))
		var bi := 0
		for i in nodes.size():
			if (nodes[i]["p"] - m["c"]).dot(dir) > (nodes[bi]["p"] - m["c"]).dot(dir):
				bi = i
		var p: Vector2 = nodes[bi]["p"]
		var q := p
		for s in 160:
			q += dir * 0.75
			if field(m, q.x, q.y) < -0.05:
				break
		_corridor(segs, p, q + dir * 2.0, rng.randf_range(2.3, 2.9), rng)
		gates.append(q)
		nodes[bi]["gate"] = true
	# tiefste Kammer: am weitesten von allen Eingängen
	var deep := 0
	var dd := -1.0
	for i in nodes.size():
		var d := INF
		for q in gates:
			d = minf(d, nodes[i]["p"].distance_to(q))
		nodes[i]["depth"] = d
		if d > dd:
			dd = d
			deep = i
	nodes[deep]["deep"] = true
	# Bodenschätze der Kammern
	for i in nodes.size():
		var n: Dictionary = nodes[i]
		var roll := rng.randf()
		var t := Data.RES_IRON
		if n.has("deep"):
			t = Data.RES_CRYSTAL if roll < 0.6 else Data.RES_URANIUM
		elif roll < 0.26:
			t = Data.RES_IRON
		elif roll < 0.48:
			t = Data.RES_COPPER
		elif roll < 0.64:
			t = Data.RES_COAL
		elif roll < 0.82:
			t = Data.RES_CRYSTAL
		else:
			t = Data.RES_URANIUM
		n["t"] = t
		n["rich"] = 2.2 + minf(float(n["depth"]) / 30.0, 1.5)
	m["nodes"] = nodes
	m["segs"] = segs
	m["gates"] = gates


func _corridor(segs: Array, a: Vector2, b: Vector2, r: float, rng: RandomNumberGenerator) -> void:
	var d := b - a
	var side := d.orthogonal().normalized() * minf(d.length() * 0.18, 4.0)
	var p1 := a.lerp(b, 0.35) + side * rng.randf_range(-1, 1)
	var p2 := a.lerp(b, 0.7) + side * rng.randf_range(-1, 1)
	segs.append([a, p1, r])
	segs.append([p1, p2, r])
	segs.append([p2, b, r])


## alle Berge, die einen Kachelbereich berühren (mit vorgefilterten Gangstücken)
func around(rect: Rect2) -> Array:
	var out := []
	if world.gen < 2:
		return out
	var r0 := Vector2i(floori((rect.position.x - 90.0) / REGION), floori((rect.position.y - 90.0) / REGION))
	var r1 := Vector2i(floori((rect.end.x + 90.0) / REGION), floori((rect.end.y + 90.0) / REGION))
	var cand := [_start_mountain()]
	for y in range(r0.y, r1.y + 1):
		for x in range(r0.x, r1.x + 1):
			var m = _region(Vector2i(x, y))
			if m != null:
				cand.append(m)
	for m in cand:
		if not rect.grow(m["r"]).has_point(m["c"]):
			continue
		var sg := []
		for s in m["segs"]:
			var bb := Rect2(s[0], Vector2.ZERO).expand(s[1]).grow(float(s[2]) + 1.5)
			if bb.intersects(rect.grow(1.0)):
				sg.append(s)
		out.append({"m": m, "segs": sg})
	return out


## Bergfeld und Höhlenfeld (Abstand zur Wand, > 0 im Hohlraum) an einem Punkt
func sample(list: Array, x: float, y: float) -> Vector2:
	var best := -1.0
	var cv := -9.0
	var p := Vector2(x, y)
	for e in list:
		var f := field(e["m"], x, y)
		if f > best:
			best = f
		if f > -0.2:
			for s in e["segs"]:
				var a: Vector2 = s[0]
				var ab: Vector2 = s[1] - a
				var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
				cv = maxf(cv, float(s[2]) - (a + ab * t).distance_to(p))
	if cv > -3.0:
		cv += _rough.get_noise_2d(x, y) * 0.55
	return Vector2(best, cv)


## freie 2x2-Fläche in einer Kammer, ganz innerhalb eines Chunks
func loot_spot(m: Dictionary, nd: Dictionary):
	var list := [{"m": m, "segs": m["segs"]}]
	for k in 24:
		var o := Vector2.from_angle(k * 2.4) * (0.6 + k * 0.13)
		var lp := Vector2i((nd["p"] + o).floor())
		if (lp.x & 15) > 14 or (lp.y & 15) > 14:
			continue
		var ok := true
		for q in 4:
			if sample(list, lp.x + q % 2 + 0.5, lp.y + q / 2 + 0.5).y <= 0.4:
				ok = false
		if ok:
			return lp
	return null


## Geländehöhe des Berges (0 = Ebene)
func height(list: Array, x: float, y: float, f: float) -> float:
	if f <= 0.0:
		return 0.0
	var top := 14.0
	var bf := -1.0
	for e in list:
		var q := field(e["m"], x, y)
		if q > bf:
			bf = q
			top = e["m"]["h"]
	var rg := 1.0 - absf(_ridge.get_noise_2d(x, y)) * 2.0
	if world.gen >= 4:
		# Hochgebirge: große Grate und Täler, darüber feinere Rippen; der Hang wird nach oben steiler
		var big := 1.0 - absf(_ridge.get_noise_2d(x * 0.42 + 300.0, y * 0.42)) * 2.2
		var t := smoothstep(0.0, 0.92, f)
		var hoch := top * t * (0.62 + 0.38 * t) * (0.34 + 0.52 * maxf(big, 0.0) * big + 0.30 * rg * rg)
		return 2.2 * smoothstep(0.0, 0.055, f) + hoch + _rough.get_noise_2d(x * 1.7, y * 1.7) * 0.6 * smoothstep(0.0, 0.05, f)
	var cliff := 2.6 * smoothstep(0.0, 0.055, f)                 # Felswand am Fuß
	var body := top * pow(smoothstep(0.0, 0.95, f), 0.85) * (0.52 + 0.62 * rg * rg)
	return cliff + body + _rough.get_noise_2d(x * 1.7, y * 1.7) * 0.55 * smoothstep(0.0, 0.05, f)


## Deckenhöhe der Höhle: steile Wände, runde Decke (0 = Fels)
func ceiling(cv: float, x: float, y: float) -> float:
	if cv <= 0.0:
		return 0.0
	var k := clampf(cv / 1.4, 0.0, 1.0)
	return CEIL_H * (1.0 - pow(1.0 - k, 3.0)) * (0.92 + 0.16 * _rough.get_noise_2d(x * 1.3 + 90.0, y * 1.3)) + maxf(cv - 2.5, 0.0) * 0.25


const MOUTH := 0.075             # Bergfeld, ab dem der Höhlengang überdacht ist
const VIS := 0.75                # sichtbare Wände stehen etwas hinter der begehbaren Grenze

## Gitter eines Chunks berechnen (läuft im Hintergrund): Außenhaut, Höhlendecke, Schnittfläche
func build_chunk(x0: int, y0: int, list: Array) -> Dictionary:
	const N := 33
	const S := N + 2
	var ef := PackedFloat32Array()
	var eh := PackedFloat32Array()
	var ch := PackedFloat32Array()
	for a in [ef, eh, ch]:
		a.resize(S * S)
	var any_cave := false
	var any_rock := false
	# Generator 4: der Berg steht auf dem Vorgebirge
	var hill: bool = world.gen >= 4
	var gd := PackedFloat32Array()
	gd.resize(S * S)
	var wide: Array = world.land.mts_for(Rect2(x0, y0, 16, 16)) if hill else []
	for j in S:
		for i in S:
			var x := x0 + (i - 1) * 0.5
			var y := y0 + (j - 1) * 0.5
			var s := sample(list, x, y)
			var k := j * S + i
			ef[k] = s.x
			eh[k] = height(list, x, y, s.x)
			if hill and s.x > -0.12:
				gd[k] = world.land.sockel(x, y, wide)
				eh[k] += gd[k]
			ch[k] = ceiling(s.y + VIS, x, y)
			if ch[k] > 0.0 and s.x > MOUTH:
				eh[k] = maxf(eh[k], ch[k] + 0.9)      # Decke bleibt überall geschlossen, offen ist nur der Eingang
			any_cave = any_cave or ch[k] > 0.0
			any_rock = any_rock or s.x > 0.0
	var out := {}
	if not any_rock:
		return out
	# offen = kein Fels darüber (Ebene oder Höhlenmund)
	var op := PackedByteArray()
	op.resize(S * S)
	for k in S * S:
		op[k] = 1 if ef[k] <= 0.0 or (ch[k] > 0.0 and ef[k] <= MOUTH) else 0
	var ev := PackedVector3Array()
	var en := PackedVector3Array()
	var cv := PackedVector3Array()
	var cn := PackedVector3Array()
	var kv := PackedVector3Array()
	var ku := PackedVector2Array()
	ev.resize(N * N); en.resize(N * N); cv.resize(N * N); cn.resize(N * N); kv.resize(N * N); ku.resize(N * N)
	for j in N:
		for i in N:
			var k := (j + 1) * S + i + 1
			var x := x0 + i * 0.5
			var y := y0 + j * 0.5
			var q := j * N + i
			var lip := op[k] == 1
			var h := eh[k]
			var cy := ch[k] if ch[k] > 0.0 else -0.2
			var unten := gd[k] - 0.2
			if lip:
				# Nur vor dem überdachten Teil bleibt die Decke oben; an den Seiten
				# des Eingangs läuft die Wand bis auf den Boden
				var roof := false
				if ch[k] > 0.0 and ef[k] > 0.0:
					for u in [k - 1, k + 1, k - S, k + S, k - S - 1, k - S + 1, k + S - 1, k + S + 1]:
						if op[u] == 0 and ch[u] > 0.0:
							roof = true
							break
				if roof:
					cy = maxf(ch[k], 2.3 * smoothstep(0.1, 0.9, ch[k]))
					# Rand auf die Linie des Eingangs ziehen, sonst entsteht ein Sägezahn
					var g := Vector2(ef[k + 1] - ef[k - 1], ef[k + S] - ef[k - S])      # je 1 Kachel
					if g.length() > 0.004:
						var mv := g.normalized() * minf((MOUTH - ef[k]) / g.length(), 0.42)
						x += mv.x
						y += mv.y
					h = cy
				else:
					cy = -0.2
					h = unten
			ev[q] = Vector3(x, h, y)
			en[q] = Vector3(eh[k - 1] - eh[k + 1], 1.0, eh[k - S] - eh[k + S]).normalized()
			cv[q] = Vector3(x, cy, y)
			cn[q] = Vector3(ch[k + 1] - ch[k - 1], -1.0, ch[k + S] - ch[k - S]).normalized()
			kv[q] = Vector3(x, 0, y)
			ku[q] = Vector2(-1.0 if ef[k] <= 0.0 else eh[k], ch[k])
	var ei := PackedInt32Array()
	var ci := PackedInt32Array()
	var ki := PackedInt32Array()
	for j in N - 1:
		for i in N - 1:
			var a := (j + 1) * S + i + 1
			var o: int = op[a] + op[a + 1] + op[a + S] + op[a + S + 1]
			if o == 4:
				continue
			var v := j * N + i
			var tri := [v, v + 1, v + N + 1, v, v + N + 1, v + N]
			ei.append_array(tri)
			ki.append_array(tri)
			if any_cave and (ch[a] > 0.0 or ch[a + 1] > 0.0 or ch[a + S] > 0.0 or ch[a + S + 1] > 0.0):
				ci.append_array([v, v + N + 1, v + 1, v, v + N, v + N + 1])
	if hill:
		var gu := PackedVector2Array()
		gu.resize(N * N)
		for j in N:
			for i in N:
				gu[j * N + i] = Vector2(0.0, gd[(j + 1) * S + i + 1])
		out["gnd"] = gu
	# Punkte ab der Chunkecke: genau bleibt es so auch weit weg vom Nullpunkt
	var o := Vector3(x0, 0, y0)
	for a in [ev, cv, kv]:
		for i in a.size():
			a[i] -= o
	out["ext"] = [ev, en, ei]
	out["cave"] = [cv, cn, ci]
	out["cap"] = [kv, ku, ki]
	return out


## grobe Fernansicht eines ganzen Berges
func build_far(m: Dictionary) -> Dictionary:
	var list := [{"m": m, "segs": []}]
	var st := 2.5
	var n := int(float(m["r"]) * 2.0 / st) + 2
	var o: Vector2 = m["c"] - Vector2(m["r"], m["r"])
	var v := PackedVector3Array()
	var hs := PackedFloat32Array()
	var fs := PackedFloat32Array()
	var wide: Array = world.land.mts_for(Rect2(o, Vector2(n, n) * st)) if world.gen >= 4 else []
	for j in n:
		for i in n:
			var x := o.x + i * st
			var y := o.y + j * st
			var f := field(m, x, y)
			var h := height(list, x, y, f)
			var g: float = world.land.sockel(x, y, wide) if world.gen >= 4 and f > -0.25 else 0.0
			fs.append(f)
			hs.append(h + g)
			v.append(Vector3(i * st, h + g if f > 0.0 else g - 0.5, j * st))
	var nn := PackedVector3Array()
	for j in n:
		for i in n:
			var l := hs[j * n + maxi(0, i - 1)]
			var r := hs[j * n + mini(n - 1, i + 1)]
			var u := hs[maxi(0, j - 1) * n + i]
			var d := hs[mini(n - 1, j + 1) * n + i]
			nn.append(Vector3(l - r, st * 2.0, u - d).normalized())
	var ix := PackedInt32Array()
	for j in n - 1:
		for i in n - 1:
			var a := j * n + i
			if fs[a] > 0.0 or fs[a + 1] > 0.0 or fs[a + n] > 0.0 or fs[a + n + 1] > 0.0:
				ix.append_array([a, a + 1, a + n + 1, a, a + n + 1, a + n])
	return {"ext": [v, nn, ix], "at": o}

extends RefCounted
## Sichtbarer Boden unter den Figuren. Gerechnet wird mit genau den Netzen, die auch gezeichnet werden:
## Gelände mit Klippen, Felsblöcke am Fuß der Klippen, lose Felsen, aufgeworfene Erde und das Wrack.
## So steht jede Figur auf dem, was man sieht, und verschwindet nicht darin.

const Aurora := preload("res://scripts/view3d/aurora.gd")
const R := 0.22                  # Schulterbreite: Abstand zu Wänden (Kacheln)
const GIVE := 0.12               # so viel darf der Boden am Rand der Figur höher sein (sanfte Hänge)
const WALL := 0.34               # höher als das: Hindernis bzw. Kletterstelle
const T := 32.0

var world = null
var _land := {}                  # Chunk -> [Punkte, Indizes] oder TriangleMesh
var _rocks := {}                 # Kachel -> [[Umkehrung, TriangleMesh, Mitte, Reichweite, kletterbar], ...]
var _rock_tiles := {}            # Chunk -> [Kachel, ...]
var _tm := {}                    # Mesh -> TriangleMesh
var _wreck := Transform3D()      # Welt -> Wrack
var _wreck_on := false
var _mt_c := Vector2i(-9999, -9999)
var _mt: Array = []


func setup(w) -> void:
	world = w


func clear() -> void:
	_land = {}
	_rocks = {}
	_rock_tiles = {}
	_wreck_on = false
	_geb = {}
	_mt_c = Vector2i(-9999, -9999)


# ---------------------------------------------------------------- Bestand
func add_land(c: Vector2i, m: Array) -> void:
	if m.is_empty():
		_land.erase(c)
	else:
		_land[c] = [m[0], m[2]]


func drop_land(c: Vector2i) -> void:
	_land.erase(c)


## Felsblöcke eines Chunks anmelden; climb: darf erklettert werden (Klippenfuß), sonst Hindernis
func add_rocks(c: Vector2i, mesh: Mesh, tfs: Array, climb: bool) -> void:
	if tfs.is_empty():
		return
	if not _tm.has(mesh):
		_tm[mesh] = [mesh.generate_triangle_mesh(), mesh.get_aabb()]
	var tm: TriangleMesh = _tm[mesh][0]
	if tm == null:
		return
	var bb: AABB = _tm[mesh][1]
	var rad := maxf(maxf(-bb.position.x, bb.end.x), maxf(-bb.position.z, bb.end.z))
	if not _rock_tiles.has(c):
		_rock_tiles[c] = []
	for tf: Transform3D in tfs:
		var t := Vector2i(floori(tf.origin.x), floori(tf.origin.z))
		if not _rocks.has(t):
			_rocks[t] = []
		_rock_tiles[c].append(t)
		_rocks[t].append([tf.affine_inverse(), tm, Vector2(tf.origin.x, tf.origin.z), rad * tf.basis.get_scale().x * 1.06, climb, tf, c])


func drop_rocks(c: Vector2i) -> void:
	for t in _rock_tiles.get(c, []):
		if _rocks.has(t):
			var rest: Array = _rocks[t].filter(func(e): return e[6] != c)      # Blöcke können in den Nachbar-Chunk ragen
			if rest.is_empty():
				_rocks.erase(t)
			else:
				_rocks[t] = rest
	_rock_tiles.erase(c)


## Felsen auf einer Kachel wurde abgebaut
func remove_rock(t: Vector2i) -> void:
	if _rocks.has(t):
		_rocks[t] = _rocks[t].filter(func(e): return e[4])


func set_wreck(on: bool, tf := Transform3D()) -> void:
	_wreck_on = on
	if on:
		_wreck = tf.affine_inverse()


func wreck_on() -> bool:
	return _wreck_on


# ---------------------------------------------------------------- Abfragen
static func _down(tm: TriangleMesh, inv: Transform3D, tf: Transform3D, x: float, z: float) -> float:
	var hit := tm.intersect_ray(inv * Vector3(x, 40.0, z), (inv.basis * Vector3.DOWN).normalized())
	return -99.0 if hit.is_empty() else (tf * (hit["position"] as Vector3)).y


func _land_tm(c: Vector2i) -> TriangleMesh:
	var e = _land.get(c)
	if e == null or e is TriangleMesh:
		return e
	var vs: PackedVector3Array = e[0]
	var ix: PackedInt32Array = e[1]
	var f := PackedVector3Array()
	f.resize(ix.size())
	for i in ix.size():
		f[i] = vs[ix[i]]
	var tm := TriangleMesh.new()
	tm.create_from_faces(f)
	_land[c] = tm
	return tm


## Gelände allein
func land(x: float, z: float) -> float:
	if not world.bau.list.is_empty():
		var h = world.bau.boden(x, z)
		if h != null:
			return h
	if world.gen < 3:
		return 0.0
	var t := Vector2i(floori(x), floori(z))
	var steep := false
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			steep = steep or world.slope_at(t + Vector2i(dx, dy)) > 0
	var h: float = world.height_at(Vector2(x, z))
	if not steep:
		return h
	# Kanten sind im Netz verschoben und können in den Nachbar-Chunk ragen
	var best := -99.0
	var c0 := Vector2i(floori((x - 0.7) / 16.0), floori((z - 0.7) / 16.0))
	var c1 := Vector2i(floori((x + 0.7) / 16.0), floori((z + 0.7) / 16.0))
	for cy in range(c0.y, c1.y + 1):
		for cx in range(c0.x, c1.x + 1):
			var tm := _land_tm(Vector2i(cx, cy))
			if tm != null:
				best = maxf(best, _down(tm, Transform3D.IDENTITY, Transform3D.IDENTITY, x - cx * 16.0, z - cy * 16.0))
	return h if best < -50.0 else best


func _near_rocks(x: float, z: float, r: float) -> Array:
	var out := []
	var t := Vector2i(floori(x), floori(z))
	var p := Vector2(x, z)
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			for e in _rocks.get(t + Vector2i(dx, dy), []):
				if p.distance_to(e[2]) < float(e[3]) + r:
					out.append(e)
	return out


# ---------------------------------------------------------------- Gebäude, auf denen man landen kann
var view = null                  # view3d.gd: dort stehen die Modelle
var _geb := {}                   # Gebäude -> {"rev", "teile": [[Umkehrung, TriangleMesh, Lage, Grundriss], ...]}


## Oberkante eines Gebäudes an einem Punkt, gerechnet mit seinem Modell (-99 = hier ist nichts)
func gebaeude(b, x: float, z: float) -> float:
	var id: int = b.get_instance_id()
	var rev: int = int(b.get("rev")) if "rev" in b else 0
	var g: Dictionary = _geb.get(id, {})
	if g.is_empty() or g["rev"] != rev:
		if _geb.size() > 160:
			_geb = {}
		g = {"rev": rev, "teile": _teile(b)}
		_geb[id] = g
	if g["teile"].is_empty():
		return world.stand_y(b.pos, b.size) + (0.9 if b.type in ["wall", "pipe"] else 1.0)
	var best := -99.0
	var p := Vector2(x, z)
	for e in g["teile"]:
		if (e[3] as Rect2).has_point(p):
			best = maxf(best, _down(e[1], e[0], e[2], x, z))
	return best


func _teile(b) -> Array:
	var out := []
	var n: Dictionary = view.bnodes.get(b.get_instance_id(), {}) if view != null else {}
	if not n.has("root") or not is_instance_valid(n["root"]):
		return out
	var welt: Transform3D = view.global_transform.affine_inverse()
	for mi: MeshInstance3D in n["root"].find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or not mi.is_visible_in_tree() or mi.mesh is ImmediateMesh:
			continue
		if not _tm.has(mi.mesh):
			_tm[mi.mesh] = [mi.mesh.generate_triangle_mesh(), mi.mesh.get_aabb()]
		var tm: TriangleMesh = _tm[mi.mesh][0]
		if tm == null:
			continue
		var tf: Transform3D = welt * mi.global_transform
		if absf(tf.basis.determinant()) < 1e-7:
			continue
		var bb: AABB = tf * (_tm[mi.mesh][1] as AABB)
		out.append([tf.affine_inverse(), tm, tf, Rect2(bb.position.x, bb.position.z, bb.size.x, bb.size.z).grow(0.01)])
	return out


## Höchste Fläche unter den Füßen, auf der man nur von oben landen kann: Gebäude, lose Felsen, das Wrack (-99 = keine)
func oben(x: float, z: float, von: float, stufe := 0.19) -> float:
	var best := -99.0
	var grenze := von + stufe
	var rocks := _near_rocks(x, z, 0.16).filter(func(e): return not e[4])
	for i in 7:
		var px: float = x if i == 6 else x + RING[i].x * 0.15
		var pz: float = z if i == 6 else z + RING[i].y * 0.15
		var b = world.building_at(Vector2i(floori(px), floori(pz)))
		if b != null and (b.type != "ship" or not _wreck_on) and (not Data.is_belt(b.type) or Data.is_vertical(b.type)):
			var h := gebaeude(b, px, pz)
			if h <= grenze:
				best = maxf(best, h)
		for e in rocks:
			var h := _down(e[1], e[0], e[5], px, pz)
			if h <= grenze:
				best = maxf(best, h)
		if _wreck_on:
			var q := _wreck * Vector3(px, 0, pz)
			var h := Aurora.wreck_height(q.x, q.z) / _wreck.basis.get_scale().y
			if h > 0.05 and h <= grenze:
				best = maxf(best, h)
	return best


## Oberkante von allem, worauf man stehen oder klettern kann
func surf(x: float, z: float) -> float:
	return _surf(x, z, _near_rocks(x, z, 0.0))


func _surf(x: float, z: float, rocks: Array) -> float:
	var h := land(x, z)
	for e in rocks:
		if e[4]:
			h = maxf(h, _down(e[1], e[0], e[5], x, z))
	if _wreck_on:
		var q := _wreck * Vector3(x, 0, z)
		h = maxf(h, Aurora.mound_height(q.x, q.z) / _wreck.basis.get_scale().y)
	return h


const RING := [Vector2(1, 0), Vector2(0.5, 0.866), Vector2(-0.5, 0.866), Vector2(-1, 0), Vector2(-0.5, -0.866), Vector2(0.5, -0.866)]

const TIEF := 0.62               # so tief taucht eine schwimmende Figur ein (Kacheln)


## 0..1: wie weit die Figur hier im Wasser ist (am Ufer flach, eine halbe Kachel weiter voll)
func swim(x: float, z: float) -> float:
	if not world.is_swim(Vector2i(floori(x), floori(z))):
		return 0.0
	var n := 1.0
	for o in RING:
		n += 1.0 if world.is_swim(Vector2i(floori(x + o.x * 0.45), floori(z + o.y * 0.45))) else 0.0
	return smoothstep(0.15, 1.0, n / 7.0)


## Standhöhe einer Figur: höchster Boden unter Mitte und Schultern, im Wasser entsprechend tiefer
## von: bisherige Standhöhe – dann zählen auch Decken, Treppen und Dächer, die von dort erreichbar sind
func feet(x: float, z: float, r := R, von := -INF) -> float:
	var h := _feet(x, z, r) - TIEF * swim(x, z)
	if von > -INF and not world.bau.tiles.is_empty():
		h = maxf(h, world.bau.surf(x, z, von))
		for o in RING:
			h = maxf(h, world.bau.surf(x + o.x * r, z + o.y * r, von) - GIVE)
	return h


func _feet(x: float, z: float, r: float) -> float:
	var rocks := _near_rocks(x, z, r)
	var h := _surf(x, z, rocks)
	if rocks.is_empty() and not _wreck_on and not _steep_near(x, z):
		return h
	for o in RING:
		h = maxf(h, _surf(x + o.x * r, z + o.y * r, rocks) - GIVE)
	return h


func _steep_near(x: float, z: float) -> bool:
	if world.gen < 3:
		return false
	var t := Vector2i(floori(x), floori(z))
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if world.slope_at(t + Vector2i(dx, dy)) > 0:
				return true
	return false


## Steht an dieser Stelle ein Hindernis, das man nicht erklettern kann? (Wrack, lose Felsen, Bergwand)
func wall(x: float, z: float, foot: float, r := R) -> bool:
	var rocks := []
	for e in _near_rocks(x, z, r):
		if not e[4]:
			rocks.append(e)
	for i in 7:
		var px: float = x if i == 6 else x + RING[i].x * r
		var pz: float = z if i == 6 else z + RING[i].y * r
		if world.bau.solid(px, pz, foot):
			return true
		if _wreck_on:
			var q := _wreck * Vector3(px, 0, pz)
			if Aurora.wreck_height(q.x, q.z) / _wreck.basis.get_scale().y > foot + WALL:
				return true
		for e in rocks:
			if _down(e[1], e[0], e[5], px, pz) > foot + WALL:
				return true
		if _mountain(px, pz):
			return true
	return false


## Bergwand: der Fels beginnt mitten in der Kachel, nicht erst an ihrem Rand
func _mountain(x: float, z: float) -> bool:
	if world.gen < 2:
		return false
	var c := Vector2i(floori(x / 8.0), floori(z / 8.0))
	if c != _mt_c:
		_mt_c = c
		_mt = world.mountains.around(Rect2(Vector2(c) * 8.0, Vector2(8, 8)).grow(1.5))
	if _mt.is_empty():
		return false
	var s: Vector2 = world.mountains.sample(_mt, x, z)
	return s.x > 0.012 and s.y < -0.35


## Abstand zur nächsten Felsoberfläche in Blickrichtung (Kacheln), höchstens weit
func front(from: Vector3, dir: Vector3, weit: float) -> float:
	var best := weit
	for e in _near_rocks(from.x, from.z, weit):
		var inv: Transform3D = e[0]
		# etwas weiter hinten anfangen, damit auch ein Stein zählt, in dem man schon halb steht
		var hit: Dictionary = e[1].intersect_ray(inv * (from - dir * 0.6), (inv.basis * dir).normalized())
		if not hit.is_empty():
			best = minf(best, ((e[5] as Transform3D) * (hit["position"] as Vector3) - from).dot(dir))
	return best

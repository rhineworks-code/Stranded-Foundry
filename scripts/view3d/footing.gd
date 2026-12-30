extends RefCounted
## Sichtbarer Boden unter den Figuren. Gerechnet wird mit genau den Netzen, die auch gezeichnet werden:
## Gelände mit Klippen, Felsblöcke am Fuß der Klippen, lose Felsen, aufgeworfene Erde und das Wrack.
## So steht jede Figur auf dem, was man sieht, und verschwindet nicht darin.

const Aurora := preload("res://scripts/view3d/aurora.gd")
const R := 0.22                  # Schulterbreite: Abstand zu Wänden (Kacheln)
const GIVE := 0.12               # so viel darf der Boden am Rand der Figur höher sein (sanfte Hänge)
const WALL := 0.34               # höher als das: Hindernis bzw. Kletterstelle
const WAND := -0.5               # Höhlenfeld (mountains.sample), ab dem die Wand den Weg versperrt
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
		_land[c] = m[-1] if m[-1] is TriangleMesh else [m[0], m[2]]


func drop_land(c: Vector2i) -> void:
	_land.erase(c)


## Kollisionsnetz einer Form (entsteht einmal und liest dafür von der Grafikkarte zurück)
func netz(mesh: Mesh) -> TriangleMesh:
	if not _tm.has(mesh):
		_tm[mesh] = [mesh.generate_triangle_mesh(), mesh.get_aabb()]
	return _tm[mesh][0]


## Kollisionsnetze eines Modells vorab anlegen
func vorrat(root: Node3D) -> void:
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh != null and not mi.mesh is ImmediateMesh and not _nur_schein(mi):
			if netz(mi.mesh) != null and _tm[mi.mesh].size() < 3:
				_tm[mi.mesh].append(_tm[mi.mesh][0].get_faces())


## Felsblöcke eines Chunks anmelden; climb: darf erklettert werden (Klippenfuß), sonst Hindernis
func add_rocks(c: Vector2i, mesh: Mesh, tfs: Array, climb: bool) -> void:
	if tfs.is_empty():
		return
	var tm: TriangleMesh = netz(mesh)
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


static func dreiecke(vs: PackedVector3Array, ix: PackedInt32Array) -> TriangleMesh:
	var f := PackedVector3Array()
	f.resize(ix.size())
	for i in ix.size():
		f[i] = vs[ix[i]]
	var tm := TriangleMesh.new()
	tm.create_from_faces(f)
	return tm


func _land_tm(c: Vector2i) -> TriangleMesh:
	var e = _land.get(c)
	if e == null or e is TriangleMesh:
		return e
	var tm := dreiecke(e[0], e[1])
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


# ---------------------------------------------------------------- Gebäude: ihre sichtbare Form versperrt den Weg und trägt
const FEIN := 0.1                # Rasterweite, mit der die Form abgetastet wird
const STUFE := 0.24              # so hohe Sockel und Fundamente nimmt die Figur im Gehen
const STUFE_PLATZ := 0.95        # der Landeplatz steht am Hang höher; dort steigt man trotzdem hinauf
const KOPF := 0.92               # Körpergröße: was darüber hängt, stört nicht
const SCHMAL := 0.61             # zwischen Maschinen macht sich die Figur schmal (gut 50 cm breit)
const RINGE := [Vector2.ZERO, Vector2(0.5, 0.0), Vector2(0.0, 0.5), Vector2(-0.5, 0.0), Vector2(0.0, -0.5),
	Vector2(1, 0), Vector2(0.707, 0.707), Vector2(0, 1), Vector2(-0.707, 0.707), Vector2(-1, 0), Vector2(-0.707, -0.707), Vector2(0, -1), Vector2(0.707, -0.707)]
## Stammdicke der Bäume und Riesenpilze (Kacheln, bei Größe 1), über die Wurzeln steigt man hinweg
const STAMM := {0: 0.21, 1: 0.20, 2: 0.27, 3: 0.19, 6: 0.19, 7: 0.19, 9: 0.17, 12: 0.20, 14: 0.50, 15: 0.42, 16: 0.24}

var view = null                  # view3d.gd: dort stehen die Modelle
var _geb := {}                   # Gebäude -> {"rev", "root", "teile", "zellen"}


## Das Modell sieht anders aus als eben: beim nächsten Mal neu ansehen
func vergiss(b) -> void:
	_geb.erase(b.get_instance_id())


func _gebaut(b) -> Dictionary:
	var id: int = b.get_instance_id()
	var rev: int = int(b.get("rev")) if "rev" in b else 0
	var n: Dictionary = view.bnodes.get(id, {}) if view != null else {}
	var root: int = n["root"].get_instance_id() if n.has("root") and is_instance_valid(n["root"]) else 0
	var g: Dictionary = _geb.get(id, {})
	var jetzt := Time.get_ticks_msec()
	# nach einer Weile neu ansehen: Solarmodule, Türme und Rotoren drehen sich
	var da: bool = root == 0 or n["root"].visible
	if g.is_empty() or g["rev"] != rev or g["root"] != root or g["dir"] != b.dir or g["da"] != da or jetzt - int(g["seit"]) > 20000:
		if _geb.size() > 160:
			_geb = {}
		g = {"rev": rev, "root": root, "dir": b.dir, "da": da, "teile": _teile(n) if root != 0 else [], "zellen": {}, "seit": jetzt}
		_geb[id] = g
	return g


## Dreiecksnetze eines Gebäudes: [[Umkehrung, TriangleMesh, Lage, Grundriss, unten, oben, Dreiecke, Vorzeichen], ...]
func _teile(n: Dictionary) -> Array:
	var out := []
	var welt: Transform3D = view.global_transform.affine_inverse()
	var netze: Array = n["root"].find_children("*", "MeshInstance3D", true, false)
	if n.get("fund") != null:
		netze.append(n["fund"])
	for mi: MeshInstance3D in netze:
		if mi.mesh == null or not mi.is_visible_in_tree() or mi.mesh is ImmediateMesh or _nur_schein(mi):
			continue
		var tm: TriangleMesh = netz(mi.mesh)
		if tm == null:
			continue
		if _tm[mi.mesh].size() < 3:
			_tm[mi.mesh].append(tm.get_faces())
		var tf: Transform3D = welt * mi.global_transform
		var det := tf.basis.determinant()
		if absf(det) < 1e-7:
			continue
		var bb: AABB = tf * (_tm[mi.mesh][1] as AABB)
		out.append([tf.affine_inverse(), tm, tf, Rect2(bb.position.x, bb.position.z, bb.size.x, bb.size.z).grow(0.01), bb.position.y, bb.end.y, _tm[mi.mesh][2], signf(det)])
	return out


## Lichtkegel, Leuchtscheine und Flammenflächen sind keine Hindernisse
static func _nur_schein(mi: MeshInstance3D) -> bool:
	var m: Material = mi.material_override if mi.material_override != null else mi.mesh.surface_get_material(0) if mi.mesh.get_surface_count() > 0 else null
	return m is BaseMaterial3D and (m.blend_mode == BaseMaterial3D.BLEND_MODE_ADD or m.billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED)


## Erster Treffer eines senkrechten Strahls: [Höhe, zeigt die Fläche nach oben?] oder []
static func _lot(e: Array, x: float, y: float, z: float, runter: bool) -> Array:
	var inv: Transform3D = e[0]
	var hit: Dictionary = (e[1] as TriangleMesh).intersect_ray(inv * Vector3(x, y, z), (inv.basis * (Vector3.DOWN if runter else Vector3.UP)).normalized())
	if hit.is_empty():
		return []
	var fs: PackedVector3Array = e[6]
	var i := int(hit["face_index"]) * 3
	var n := (fs[i] - fs[i + 2]).cross(fs[i] - fs[i + 1])
	return [((e[2] as Transform3D) * (hit["position"] as Vector3)).y, n.dot(inv.basis * Vector3.UP) * float(e[7]) > 0.0]


## Ist an diesem Punkt zwischen den Höhen lo und hi etwas im Weg?
static func _belegt(teile: Array, x: float, z: float, lo: float, hi: float) -> bool:
	var p := Vector2(x, z)
	for e in teile:
		if float(e[5]) < lo or float(e[4]) > hi or not (e[3] as Rect2).has_point(p):
			continue
		var h := _lot(e, x, hi, z, true)
		if not h.is_empty() and float(h[0]) > lo:
			return true
		if float(e[5]) > hi:
			h = _lot(e, x, hi, z, false)
			if not h.is_empty() and h[1]:
				return true                # mitten in einem Körper: darüber kommt gleich seine Oberseite
	return false


## Dünne senkrechte Bleche rutschen zwischen den Lotstrahlen hindurch: quer durch die Rasterzelle nachsehen
static func _blech(teile: Array, x: float, z: float, lo: float, hi: float) -> bool:
	var feld := Rect2(x - FEIN * 0.5, z - FEIN * 0.5, FEIN, FEIN)
	for e in teile:
		if float(e[5]) < lo or float(e[4]) > hi or not (e[3] as Rect2).intersects(feld):
			continue
		var inv: Transform3D = e[0]
		for f: float in [0.08, 0.4, 0.75]:
			var y := lerpf(lo, hi, f)
			if y < float(e[4]) or y > float(e[5]):
				continue
			for q: Vector3 in [Vector3(FEIN * 0.62, 0, 0), Vector3(0, 0, FEIN * 0.62)]:
				var m := Vector3(x, y, z)
				if not (e[1] as TriangleMesh).intersect_segment(inv * (m - q), inv * (m + q)).is_empty():
					return true
	return false


## Höchste Fläche eines Gebäudes unterhalb von y (-99 = keine)
static func _flaeche(teile: Array, x: float, z: float, y: float) -> float:
	var p := Vector2(x, z)
	var best := -99.0
	for e in teile:
		if float(e[4]) > y or not (e[3] as Rect2).has_point(p):
			continue
		var h := _lot(e, x, y, z, true)
		if not h.is_empty() and h[1]:
			best = maxf(best, h[0])
	return best


## Steht das Gebäude einer Figur mit den Füßen auf Höhe fuss hier im Weg? Am Boden zählt dessen Höhe.
func versperrt(b, x: float, z: float, fuss: float) -> bool:
	return _zelle(b, x, z, fuss)[0]


func _zelle(b, x: float, z: float, fuss: float) -> Array:
	var g := _gebaut(b)
	if g["teile"].is_empty():
		var y0: float = b.fuss_y()
		return [fuss < y0 + 0.95 and fuss > y0 - 0.9, -99.0]
	var c := Vector2i(floori(x / FEIN), floori(z / FEIN))
	var cx := (c.x + 0.5) * FEIN
	var cz := (c.y + 0.5) * FEIN
	var grund := land(cx, cz)
	var stock := 0
	if absf(fuss - grund) > (0.3 if b.type != "ark" else 0.05):      # die lange Rampe der Arche steigt langsam an
		stock = roundi(fuss * 20.0)
		grund = stock / 20.0
	var stufe := STUFE_PLATZ if b.type == "landing_site" else STUFE
	var kopf := maxf(KOPF, stufe + 0.35)
	var key := Vector3i(c.x, c.y, stock)
	var zs: Dictionary = g["zellen"]
	if not zs.has(key):
		if zs.size() > 6000:
			zs.clear()
		var zu := false
		var tritt := -99.0
		for i in 4:
			var px := cx + (0.025 if i % 2 == 0 else -0.025)
			var pz := cz + (0.025 if i < 2 else -0.025)
			if _belegt(g["teile"], px, pz, grund + stufe, grund + kopf):
				zu = true
				break
			tritt = maxf(tritt, _flaeche(g["teile"], px, pz, grund + stufe))
		zs[key] = [zu or _blech(g["teile"], cx, cz, grund + stufe, grund + kopf), tritt]
	return zs[key]


## Hindernis für eine Figur mit Schulterbreite r: Gebäude nach ihrer Form, Bäume nach ihrem Stamm
func im_weg(x: float, z: float, r: float, fuss: float) -> bool:
	r *= SCHMAL
	var da := false
	for o: Vector2i in [Vector2i(floori(x - r), floori(z - r)), Vector2i(floori(x + r), floori(z - r)), Vector2i(floori(x - r), floori(z + r)), Vector2i(floori(x + r), floori(z + r))]:
		da = da or world.building_at(o) != null or world.oben_an.has(o)
	if da:
		for o: Vector2 in RINGE:
			var px := x + o.x * r
			var pz := z + o.y * r
			for b in world.alle_an(Vector2i(floori(px), floori(pz))):
				if _fest(b) and versperrt(b, px, pz, fuss):
					return true
				if b.type == "landing_site" and view.hmv.im_weg(px, pz):
					return true
	var t := Vector2i(floori(x), floori(z))
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var q := t + Vector2i(dx, dy)
			var v: int = world.deco_at(q)
			if Data.deco_is_tree(v):
				var st: Vector3 = view.baum_stamm(q, v)
				if fuss < world.height_at(Vector2(st.x, st.z)) + 4.0 and Vector2(st.x - x, st.z - z).length() < st.y + r:
					return true
	return false


func _fest(b) -> bool:
	return (b.type != "ship" or not _wreck_on) and b.type != "road" and (not Data.is_belt(b.type) or Data.is_vertical(b.type))


## Sockel oder Fundament, auf das man im Gehen tritt (-99 = keins)
func sockel(x: float, z: float, fuss: float) -> float:
	var h := -99.0
	for i in 5:
		var px: float = x + RINGE[i].x * 0.2
		var pz: float = z + RINGE[i].y * 0.2
		for b in world.alle_an(Vector2i(floori(px), floori(pz))):
			if b.type == "road" and view.hmv != null:
				h = maxf(h, view.hmv.strv.oberkante(Vector2(px, pz)))
			elif _fest(b):
				var c := _zelle(b, px, pz, fuss)
				if not c[0]:
					h = maxf(h, c[1])
	return h


## In der Luft: Ist zwischen Füßen und Kopf ein Gebäudeteil im Weg?
func luft_zu(b, x: float, z: float, lo: float, hi: float) -> bool:
	var g := _gebaut(b)
	if g["teile"].is_empty():
		return lo < b.fuss_y() + 0.95 and hi > b.fuss_y()
	return _belegt(g["teile"], x, z, lo, hi)


## Oberkante eines Gebäudes an einem Punkt, höchstens y (-99 = hier ist nichts)
func gebaeude(b, x: float, z: float, y := 60.0) -> float:
	var g := _gebaut(b)
	if g["teile"].is_empty():
		var h: float = b.fuss_y() + (0.9 if b.type in ["wall", "pipe", "pipe_tunnel"] else 1.0)
		return h if h <= y else -99.0
	return _flaeche(g["teile"], x, z, y)


## Höchste Fläche unter den Füßen, auf der man nur von oben landen kann: Gebäude, lose Felsen, das Wrack (-99 = keine)
func oben(x: float, z: float, von: float, stufe := 0.19) -> float:
	var best := -99.0
	var grenze := von + stufe
	var rocks := _near_rocks(x, z, 0.16).filter(func(e): return not e[4])
	for i in 7:
		var px: float = x if i == 6 else x + RING[i].x * 0.15
		var pz: float = z if i == 6 else z + RING[i].y * 0.15
		for b in world.alle_an(Vector2i(floori(px), floori(pz))):
			if _fest(b):
				best = maxf(best, gebaeude(b, px, pz, grenze))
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
		if berg(px, pz):
			return true
	return false


## Steht die Figur dicht vor einer Fels- oder Höhlenwand?
func am_berg(x: float, z: float) -> bool:
	for o in RING:
		if berg(x + o.x * 0.5, z + o.y * 0.5):
			return true
	return false


## Bergwand: der Fels beginnt mitten in der Kachel, nicht erst an ihrem Rand. In Höhlen steht die sichtbare Wand
## etwas hinter dieser Grenze (mountains.VIS), so bleibt für Kopf und Schultern Luft
func berg(x: float, z: float) -> bool:
	if world.gen < 2:
		return false
	var c := Vector2i(floori(x / 8.0), floori(z / 8.0))
	if c != _mt_c:
		_mt_c = c
		_mt = world.mountains.around(Rect2(Vector2(c) * 8.0, Vector2(8, 8)).grow(1.5))
	if _mt.is_empty():
		return false
	var s: Vector2 = world.mountains.sample(_mt, x, z)
	return s.x > 0.012 and s.y < WAND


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

extends Node3D
## Durchscheinende Vorschau vieler Gebäude auf einmal: Einfügen von Bauplänen und vorgemerkte Baugeister.
## Jedes Modell wird einmal zu einem einzigen Netz zusammengefasst und dann je Art in einem MultiMesh gezeigt.

const Models := preload("res://scripts/view3d/models.gd")
const P4 := preload("res://scripts/view3d/pack4.gd")
const BM := preload("res://scripts/view3d/bau_mesh.gd")
const Bauwerk := preload("res://scripts/bau/bauwerk.gd")
const Teile := preload("res://scripts/bau/teile.gd")
const GUT := Color(0.30, 1.0, 0.50, 0.42)
const FEHLT := Color(0.35, 0.72, 1.0, 0.36)
const SCHLECHT := Color(1.0, 0.24, 0.16, 0.50)
const MERK := Color(0.42, 0.74, 1.0, 0.30)

var view = null
var world = null
var _netz := {}                    # Art -> [Mesh, Hilfsknoten für die Lage]
var _gruppen := {}                 # Name -> Array von MultiMeshInstance3D
var _mat := {}
var _rev := -1


func setup(v, w) -> void:
	view = v
	world = w


func _material(f: Color) -> StandardMaterial3D:
	if not _mat.has(f):
		var m := StandardMaterial3D.new()
		m.albedo_color = f
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.emission_enabled = true
		m.emission = Color(f, 1.0)
		m.emission_energy_multiplier = 0.35
		m.roughness = 0.4
		m.rim_enabled = true
		m.rim = 0.6
		m.disable_receive_shadows = true
		_mat[f] = m
	return _mat[f]


## Modell einer Bauart als ein Netz
func netz(type: String, form := "") -> Array:
	var key := type + ":" + form
	if _netz.has(key):
		return _netz[key]
	var root: Node3D
	if Data.is_flat_belt(type):
		root = Node3D.new()
		var mi := MeshInstance3D.new()
		mi.mesh = P4.belt_mesh(Data.tier(type), false, false)
		root.add_child(mi)
	else:
		root = Models.build(type, null, form)["root"]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_sammle(root, Transform3D(), st)
	var me := st.commit()
	var hilf := Node3D.new()
	hilf.scale = root.scale
	hilf.visible = false
	add_child(hilf)
	root.free()
	_netz[key] = [me, hilf]
	return _netz[key]


func _sammle(n: Node, x: Transform3D, st: SurfaceTool) -> void:
	for c in n.get_children():
		if not c is Node3D or not c.visible or c is CPUParticles3D or c is Light3D:
			continue
		var y: Transform3D = x * c.transform
		if c is MeshInstance3D and c.mesh != null:
			_dazu(c.mesh, y, st)
		elif c is MultiMeshInstance3D and c.multimesh != null and c.multimesh.mesh != null:
			var mm: MultiMesh = c.multimesh
			for i in mini(mm.instance_count, 40):
				_dazu(mm.mesh, y * mm.get_instance_transform(i), st)
		_sammle(c, y, st)


func _dazu(m: Mesh, x: Transform3D, st: SurfaceTool) -> void:
	for s in m.get_surface_count():
		if m is ArrayMesh and m.surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
			continue
		var mat: Material = m.surface_get_material(s)
		if mat is BaseMaterial3D and mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED and mat.albedo_color.a < 0.3:
			continue                               # Lichtkegel und Schein
		st.append_from(m, s, x)


func weg(name_: String) -> void:
	for mi in _gruppen.get(name_, []):
		mi.queue_free()
	_gruppen.erase(name_)


func _neu(name_: String, me: Mesh, lage: Array, f: Color) -> void:
	if lage.is_empty() or me == null or me.get_surface_count() == 0:
		return
	var mi := MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = me
	mm.instance_count = lage.size()
	var o: Vector3 = lage[0].origin
	for i in lage.size():
		var l: Transform3D = lage[i]
		l.origin -= o
		mm.set_instance_transform(i, l)
	mi.multimesh = mm
	mi.position = o
	mi.material_override = _material(f)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	if not _gruppen.has(name_):
		_gruppen[name_] = []
	_gruppen[name_].append(mi)


## l: [[Art, x, y, Richtung, Einstellungen, Ebene?], …]
func gebaeude(name_: String, l: Array, f: Color, heb := 0.0) -> void:
	var g := {}
	for e in l:
		var ne := netz(e[0])
		var s := Vector2(Data.building_size(e[0], int(e[3])))
		var u: Vector2i = world.unten(Vector2i(e[1], e[2]))
		view._stand(ne[1], e[0], Vector2(u) + s * 0.5, s, int(e[3]), INF if u.x == int(e[1]) else world.et_y(Vector2i(e[1], e[2])))
		var x: Transform3D = ne[1].transform
		x.origin.y += 0.012 + heb + (int(e[5]) * Data.CONT_H if e.size() > 5 else 0.0)
		if not g.has(e[0]):
			g[e[0]] = []
		g[e[0]].append(x)
	for t in g:
		_neu(name_, netz(t)[0], g[t], f)


func teile(name_: String, ps: Array, f: Color) -> void:
	var g := {}
	for p in ps:
		var key: String = p["k"] + "|" + p.get("m", "") + "|" + ("s" if p.has("s") else "")
		if not g.has(key):
			g[key] = []
		g[key].append(view.bv.lage(p))
	for key in g:
		var s: PackedStringArray = key.split("|")
		var ne := BM.holen(s[0], s[1], s[2])
		for q in ["o", "g"]:
			if ne[q] != null:
				_neu(name_, ne[q], g[key], f)


## Vorschau beim Einfügen
func zeige_plan(e: Dictionary) -> void:
	weg("plan")
	# bringt der Plan eigene Bodenplatten mit, stehen die Maschinen auf deren Höhe
	var heb := {}
	for p in e["tgut"] + e["tgeist"]:
		if p.get("b", false) and Teile.get_teil(p["k"])["art"] == "platte":
			for t in Bauwerk.cells(p):
				heb[t] = float(p["z"])
	for q in [["gut", GUT], ["geist", FEHLT], ["schlecht", SCHLECHT]]:
		var h := {}
		for b in e[q[0]]:
			var t := Vector2i(b[1], b[2])
			var y := 0.0
			if heb.has(t):
				y = snappedf(maxf(0.0, float(heb[t]) - view.gy(b[1] + 0.5, b[2] + 0.5)), 0.05)
			if not h.has(y):
				h[y] = []
			h[y].append(b)
		for y in h:
			gebaeude("plan", h[y], q[1], y)
	for q in [["tgut", GUT], ["tgeist", FEHLT], ["tschlecht", SCHLECHT]]:
		if not e[q[0]].is_empty():
			teile("plan", e[q[0]], q[1])


## Vorgemerkte Teile der Welt
func update() -> void:
	if _rev == world.geist_rev:
		return
	_rev = world.geist_rev
	weg("merk")
	var l := []
	for p in world.geister:
		var e: Array = world.geister[p]
		l.append([e[0], p.x, p.y, e[1], e[2]])
	gebaeude("merk", l, MERK)
	var t := []
	for k in world.geister_t:
		t.append(Bauwerk.unpack(world.geister_t[k]))
	teile("merk", t, MERK)

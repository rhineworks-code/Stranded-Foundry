extends RefCounted
## Fasst die vielen Einzelteile eines Modells zu wenigen Meshes zusammen (eines je Material und
## beweglicher Gruppe) und vervielfältigt fertige Modelle. Dadurch dürfen die Modelle sehr
## detailliert sein, ohne dass die Zahl der Zeichenaufrufe explodiert.


## p: Modell-Wörterbuch ("root" + bewegliche Knoten). Knoten aus p bleiben eigenständig.
static func bake(p: Dictionary) -> void:
	var root: Node3D = p["root"]
	var anchors := {}
	for k in p:
		_collect(p[k], anchors)
	anchors[root] = true
	for a in anchors.keys():
		if a is Node3D and not (a is VisualInstance3D):
			_merge(a, anchors)


static func _collect(v, anchors: Dictionary) -> void:
	if v is Node:
		anchors[v] = true
	elif v is Array:
		for e in v:
			_collect(e, anchors)


static func _gather(n: Node, xf: Transform3D, anchors: Dictionary, out: Array) -> void:
	for c in n.get_children():
		if anchors.has(c) or not (c is Node3D):
			continue
		var t: Transform3D = xf * c.transform
		if c is MeshInstance3D and c.mesh != null and c.visible and c.material_override != null and c.mesh.get_surface_count() == 1 \
				and not (c.material_override is BaseMaterial3D and c.material_override.normal_enabled and not c.material_override.uv1_triplanar):
			out.append([c, t])
		_gather(c, t, anchors, out)


static func _merge(a: Node3D, anchors: Dictionary) -> void:
	var list := []
	_gather(a, Transform3D(), anchors, list)
	var groups := {}
	for e in list:
		var mi: MeshInstance3D = e[0]
		var key := "%d_%d" % [mi.material_override.get_instance_id(), mi.cast_shadow]
		if not groups.has(key):
			groups[key] = []
		groups[key].append(e)
	for key in groups:
		var g: Array = groups[key]
		if g.size() < 2:
			continue
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		var uv := PackedVector2Array()
		var col := PackedColorArray()
		var ix := PackedInt32Array()
		for e in g:
			var mi: MeshInstance3D = e[0]
			var t: Transform3D = e[1]
			var arr: Array = mi.mesh.surface_get_arrays(0)
			var base := v.size()
			var vs: PackedVector3Array = t * (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array)
			v.append_array(vs)
			var nb: Basis = t.basis.inverse().transposed()
			for q in arr[Mesh.ARRAY_NORMAL]:
				n.append((nb * q).normalized())
			if arr[Mesh.ARRAY_TEX_UV] != null:
				uv.append_array(arr[Mesh.ARRAY_TEX_UV])
			else:
				uv.resize(v.size())
			if arr[Mesh.ARRAY_COLOR] != null:
				col.append_array(arr[Mesh.ARRAY_COLOR])
			else:
				for i in vs.size():
					col.append(Color.WHITE)
			var ii: PackedInt32Array
			if arr[Mesh.ARRAY_INDEX] != null:
				ii = arr[Mesh.ARRAY_INDEX]
			else:
				ii = PackedInt32Array(range(vs.size()))
			var flip := t.basis.determinant() < 0.0
			for i in range(0, ii.size(), 3):
				ix.append(ii[i] + base)
				ix.append(ii[i + (2 if flip else 1)] + base)
				ix.append(ii[i + (1 if flip else 2)] + base)
		var a2 := []
		a2.resize(Mesh.ARRAY_MAX)
		a2[Mesh.ARRAY_VERTEX] = v
		a2[Mesh.ARRAY_NORMAL] = n
		a2[Mesh.ARRAY_TEX_UV] = uv
		a2[Mesh.ARRAY_COLOR] = col
		a2[Mesh.ARRAY_INDEX] = ix
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a2)
		var first: MeshInstance3D = g[0][0]
		var nmi := MeshInstance3D.new()
		nmi.mesh = am
		nmi.material_override = first.material_override
		nmi.cast_shadow = first.cast_shadow
		a.add_child(nmi)
		for e in g:
			var mi: MeshInstance3D = e[0]
			if mi.get_child_count() > 0:
				mi.mesh = null
			else:
				mi.get_parent().remove_child(mi)
				mi.free()
	_prune(a, anchors)


## leere Hilfsknoten entfernen
static func _prune(n: Node, anchors: Dictionary) -> void:
	for c in n.get_children():
		_prune(c, anchors)
		if c.get_class() == "Node3D" and c.get_child_count() == 0 and not anchors.has(c):
			n.remove_child(c)
			c.free()


# ---------------------------------------------------------------- Vorlagen
static var _tpl := {}


static func has(key: String) -> bool:
	return _tpl.has(key)


static func store(key: String, p: Dictionary) -> void:
	bake(p)
	grobe_stufen(p["root"])
	_tpl[key] = p


# ---------------------------------------------------------------- Gröbere Netze für die Ferne
## Im Hintergrund werden zu jedem Netz gröbere Stufen gerechnet. Godot nimmt sie erst, wenn der Unterschied kleiner
## als ein Bildpunkt ist: gleiches Bild, aber ein Bruchteil der Dreiecke (auch in den Schatten).
const AB_DREIECKE := 200
static var _aufgaben := {}              # Netz -> laufende Rechnung


static func grobe_stufen(root: Node) -> void:
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var m := mi.mesh
		if m == null or m.get_surface_count() != 1 or mi.skin != null:
			continue
		if m.has_meta("stufen"):             # hat seine Stufen schon (oder bekommt sie gerade)
			if m is PrimitiveMesh:
				mi.mesh = m.get_meta("stufen")
			continue
		var a: Array = m.surface_get_arrays(0)
		if a[Mesh.ARRAY_INDEX] == null or a[Mesh.ARRAY_INDEX].size() < AB_DREIECKE * 3 or a[Mesh.ARRAY_CUSTOM0] != null or a[Mesh.ARRAY_BONES] != null:
			continue
		var z: ArrayMesh
		if m is ArrayMesh:
			if m.surface_get_primitive_type(0) != Mesh.PRIMITIVE_TRIANGLES or m.get_blend_shape_count() > 0 or RenderingServer.mesh_get_surface(m.get_rid(), 0).has("lods"):
				continue
			z = m
		else:
			z = ArrayMesh.new()
			z.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
			z.surface_set_material(0, m.surface_get_material(0))
			mi.mesh = z
			z.set_meta("stufen", true)
		m.set_meta("stufen", true if m is ArrayMesh else z)
		_aufgaben[z] = WorkerThreadPool.add_task(_rechnen.bind(z, a), false, "Netzstufen")


static func _rechnen(m: ArrayMesh, a: Array) -> void:
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a)
	im.generate_lods(60.0, 60.0, [])
	var st := {}
	for i in im.get_surface_lod_count(0):
		st[im.get_surface_lod_size(0, i)] = im.get_surface_lod_indices(0, i)
	_eintragen.bind(m, a, st).call_deferred()


static func _eintragen(m: ArrayMesh, a: Array, st: Dictionary) -> void:
	WorkerThreadPool.wait_for_task_completion(_aufgaben[m])
	_aufgaben.erase(m)
	if st.is_empty():
		return
	var mat := m.surface_get_material(0)
	m.clear_surfaces()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], st)
	m.surface_set_material(0, mat)


## Kopie der Vorlage: Knoten werden übertragen, in p genannte Materialien sind je Kopie eigen
static func instance(key: String) -> Dictionary:
	var src: Dictionary = _tpl[key]
	var root: Node3D = src["root"]
	var nr: Node3D = root.duplicate()
	var mats := {}
	var out := {}
	for k in src:
		out[k] = _remap(src[k], root, nr, mats)
	if not mats.is_empty():
		_swap(nr, mats)
	return out


static func _remap(v, root: Node, nr: Node, mats: Dictionary):
	if v is Node:
		# über die Kindreihenfolge suchen (automatisch vergebene Namen ändern sich beim Kopieren)
		var idx := []
		var q: Node = v
		while q != root:
			idx.push_front(q.get_index())
			q = q.get_parent()
		var r: Node = nr
		for i in idx:
			r = r.get_child(i)
		return r
	if v is Material:
		if not mats.has(v):
			mats[v] = v.duplicate()
		return mats[v]
	if v is Array:
		var o := []
		for e in v:
			o.append(_remap(e, root, nr, mats))
		return o
	return v


static func _swap(n: Node, mats: Dictionary) -> void:
	if n is GeometryInstance3D and mats.has(n.material_override):
		n.material_override = mats[n.material_override]
	for c in n.get_children():
		_swap(c, mats)


## Vorlagen freigeben (beim Verlassen der Welt)
static func clear() -> void:
	for k in _tpl:
		_tpl[k]["root"].free()
	_tpl.clear()

extends Node3D
## Röhren der Hypertube: je Abschnitt ein Glasrohr mit Trageschiene, dazu Ringe und Klemmen an den Stützen.

const Path := preload("res://scripts/hypertube_path.gd")
const G := preload("res://scripts/view3d/meshgen.gd")
const M := preload("res://scripts/view3d/mat.gd")
const SEG := 18

var world = null
var glass: ShaderMaterial
var _rev := -1
var _parts: Array = []


func setup(w) -> void:
	world = w
	glass = ShaderMaterial.new()
	glass.shader = preload("res://scripts/view3d/tube.gdshader")


func on_new_world() -> void:
	_rev = -1


func update(inside: bool) -> void:
	glass.set_shader_parameter("innen", 1.0 if inside else 0.0)
	if _rev == world.tube_rev:
		return
	_rev = world.tube_rev
	for n in _parts:
		n.queue_free()
	_parts = []
	var done := {}
	# Strecken von ihren Enden aus aufrollen, Stationen zuerst
	var ends: Array = world.tubes.filter(func(b): return b.mates().size() <= 1)
	ends.sort_custom(func(a, b): return a.station() and not b.station())
	for b in ends:
		if done.has(b):
			continue
		var r: Array = b.route()
		for q in r:
			done[q] = true
		if r.size() > 1:
			_line(r)


func _line(nodes: Array) -> void:
	var cv := Path.curve(world, nodes)
	var lng := cv.get_baked_length()
	# in Stücke zerlegen, damit nur gezeichnet wird, was im Bild ist
	var n := maxi(1, int(ceil(lng / 12.0)))
	var step := lng / n
	for k in n:
		_piece(cv, k * step, (k + 1) * step, k)
	# Ringe: dunkles Metall, jeder dritte leuchtet
	var dark := []
	var lit := []
	var m := maxi(2, int(round(lng / 1.7)))
	for i in m + 1:
		var tf := _frame(cv, lng * i / m)
		(lit if i % 3 == 0 else dark).append(tf)
	_rings(dark, G.cached("tube_ring", func(): return _torus(Path.radius() + 0.02, 0.035)), M.metal(Color(0.20, 0.22, 0.25), 0.35))
	_rings(lit, G.cached("tube_ring_l", func(): return _torus(Path.radius() + 0.03, 0.045)), M.emissive(Color(0.25, 0.85, 1.0), 1.6))
	# breite Klemmen an den Stützen
	var hold := []
	for b in nodes:
		if not b.station():
			var c: Vector2 = b.center()
			hold.append(_frame(cv, cv.get_closest_offset(Vector3(c.x, Path.ground(world, b) + Path.H, c.y))))
	if not hold.is_empty():
		_rings(hold, G.cached("tube_hold", func(): return _torus(Path.radius() + 0.07, 0.10)), M.paint(Color(0.93, 0.93, 0.92), 0.35))


static func _torus(big: float, t: float) -> Mesh:
	var m := TorusMesh.new()
	m.inner_radius = big - t
	m.outer_radius = big + t
	m.rings = 48
	m.ring_segments = 8
	return m


## Lage auf der Kurve; Y zeigt in Fahrtrichtung (Achse der Ringe)
func _frame(cv: Curve3D, s: float) -> Transform3D:
	var l := cv.get_baked_length()
	s = clampf(s, 0.0, l)
	var p := cv.sample_baked(s, true)
	var t := (cv.sample_baked(minf(s + 0.15, l), true) - cv.sample_baked(maxf(s - 0.15, 0.0), true)).normalized()
	var side := t.cross(Vector3.UP).normalized()
	return Transform3D(Basis(side, t, side.cross(t)), p)


func _rings(l: Array, mesh: Mesh, mat: Material) -> void:
	if l.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = l.size()
	for i in l.size():
		mm.set_instance_transform(i, l[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	add_child(mi)
	_parts.append(mi)


func _piece(cv: Curve3D, s0: float, s1: float, k: int) -> void:
	var n := maxi(2, int(ceil((s1 - s0) / 0.45)))
	var v := PackedVector3Array()
	var nn := PackedVector3Array()
	var uv := PackedVector2Array()
	var ix := PackedInt32Array()
	var rail := []
	for i in n + 1:
		var s := lerpf(s0, s1, float(i) / n)
		var f := _frame(cv, s)
		rail.append(f.origin - f.basis.z * (Path.radius() + 0.05) * signf(f.basis.z.y if absf(f.basis.z.y) > 0.01 else 1.0))
		for j in SEG + 1:
			var a := j * TAU / SEG
			var d := f.basis.x * cos(a) + f.basis.z * sin(a)
			v.append(f.origin + d * Path.radius())
			nn.append(d)
			uv.append(Vector2(s, float(j) / SEG))
	for i in n:
		for j in SEG:
			var a := i * (SEG + 1) + j
			ix.append_array([a, a + 1, a + SEG + 2, a, a + SEG + 2, a + SEG + 1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nn
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = ix
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.mesh = am
	mi.material_override = glass
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_parts.append(mi)
	# Trageschiene unter der Röhre: gibt Halt und wirft den Schatten
	var rl := MeshInstance3D.new()
	rl.mesh = G.sweep(rail, 0.055, 8)
	rl.material_override = M.metal(Color(0.24, 0.26, 0.29), 0.4)
	add_child(rl)
	_parts.append(rl)

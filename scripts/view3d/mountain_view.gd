extends Node3D
## Gebirge und Höhlen in 3D. Die Netze entstehen chunkweise im Hintergrund (WorkerThreadPool).
## Blick von oben: Steht die Figur in einer Höhle, wird der Berg auf Wandhöhe aufgeschnitten;
## verdeckt ein Berg die Figur, wird er flach geschnitten, ohne die Höhlen zu verraten.

const M := preload("res://scripts/view3d/mat.gd")
const CHUNK := 16
const CUT_CAVE := 1.75
const CUT_LOW := 1.6

var world = null
var view = null
var chunks := {}                  # Vector2i -> {nodes} (leer = kein Berg hier)
var far := {}                     # Berg-Mitte -> MeshInstance3D
var _jobs := {}                   # laufende Aufgaben
var _done: Array = []
var _lock := Mutex.new()
var _gen := 0
var mats := {}
var cut := 1000.0
var cave_k := 0.0                 # 1 = Figur ist in einer Höhle
var occl := false
var _occ_t := 0.0
var _far_t := 0.0
var stal_mesh: ArrayMesh
var shroom_mesh: ArrayMesh
var lamp: OmniLight3D


func setup(v, w) -> void:
	view = v
	world = w
	world.vor_neu.connect(_abwarten)
	for k in 5:
		var m := ShaderMaterial.new()
		m.shader = preload("res://scripts/view3d/mountain.gdshader")
		m.set_shader_parameter("ground_a", load("res://assets/terrain/ground_a.res"))
		m.set_shader_parameter("ground_n", load("res://assets/terrain/ground_n.res"))
		m.set_shader_parameter("rock_a", M.tex("res://assets/echt/wand_a.webp"))
		m.set_shader_parameter("rock_n", M.tex("res://assets/echt/wand_n.webp"))
		m.set_shader_parameter("macro", Gfx.terrain("macro"))
		m.set_shader_parameter("kind", k)
		mats[k] = m
	stal_mesh = _stalagmite()
	shroom_mesh = _shroom()
	lamp = OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.93, 0.82)
	lamp.omni_range = 17.0
	lamp.omni_attenuation = 0.9
	lamp.light_specular = 0.3
	lamp.visible = false
	add_child(lamp)


# ---------------------------------------------------------------- Horizont
const RING := 0.5                 # Maßstab des Bergkranzes aus dem Intro
var ring: Node3D = null

## Hochgebirge in der Ferne, nur in der Ich-Ansicht: wandert mit und bleibt so immer am Horizont
func _horizont(p: Vector2, on: bool) -> void:
	if ring == null:
		if not on:
			return
		var m := ShaderMaterial.new()
		m.shader = preload("res://scripts/view3d/fernberge.gdshader")
		m.set_shader_parameter("macro", Gfx.terrain("macro"))
		m.set_shader_parameter("rock_a", M.tex("res://assets/echt/wand_a.webp"))
		m.set_shader_parameter("berge_n", load("res://assets/terrain/berge_normal.png"))
		m.set_shader_parameter("berge_m", load("res://assets/terrain/berge_maske.png"))
		ring = Node3D.new()
		ring.scale = Vector3.ONE * RING
		for q in load("res://assets/terrain/berge.res").get_meta("teile"):
			var g := MeshInstance3D.new()
			g.mesh = q
			g.material_override = m
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			ring.add_child(g)
		add_child(ring)
	ring.visible = on
	if on:
		ring.position = Vector3(p.x, 0.0, p.y)


func on_new_world() -> void:
	_gen += 1
	for c in chunks:
		for n in chunks[c]:
			n.queue_free()
	chunks = {}
	for k in far:
		if far[k] != null:
			far[k].queue_free()
	far = {}
	_jobs = {}
	for k in mats:
		mats[k].set_shader_parameter("lift", 2.0 if world.gen >= 4 else 1.0)
		mats[k].set_shader_parameter("fog_tex", world.fog_tex)
		mats[k].set_shader_parameter("bio_tex", world.bio_tex)
		mats[k].set_shader_parameter("land", 1.0 if world.gen >= 3 else 0.0)


func _exit_tree() -> void:
	_abwarten()


## Aufgaben lesen Startwert, Erzfelder und Berge der Welt. Die dürfen sich erst ändern, wenn keine mehr rechnet.
func _abwarten() -> void:
	for id in _tasks:
		WorkerThreadPool.wait_for_task_completion(id)
	_tasks = []


var _tasks: Array = []

func _run(key, fn: Callable) -> void:
	_jobs[key] = true
	var g := _gen
	_tasks.append(WorkerThreadPool.add_task(func():
		var r = fn.call()
		_lock.lock()
		_done.append([g, key, r])
		_lock.unlock()))


## Chunks rund um die Kamera anfordern bzw. freigeben
func stream(ctr: Vector2, rad: float) -> void:
	if world.gen < 2:
		return
	var r := int(ceil(rad)) + 1
	var base := Vector2i(ctr.floor())
	var cand := []
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var c := base + Vector2i(dx, dy)
			if chunks.has(c) or _jobs.has(c) or not world.chunk_charted(c):
				continue
			var d := (Vector2(c) + Vector2(0.5, 0.5)).distance_to(ctr)
			if d <= rad:
				cand.append([d, c])
	cand.sort_custom(func(a, b): return a[0] < b[0])
	for e in cand:
		if _jobs.size() >= 6:
			break
		var c: Vector2i = e[1]
		var list: Array = world.mountains.around(Rect2(c * CHUNK, Vector2(CHUNK, CHUNK)).grow(1.0))
		if list.is_empty():
			chunks[c] = []
			continue
		_run(c, world.mountains.build_chunk.bind(c.x * CHUNK, c.y * CHUNK, list))
	for c in chunks.keys():
		if (Vector2(c) + Vector2(0.5, 0.5)).distance_to(ctr) > rad + 2.5:
			for n in chunks[c]:
				n.queue_free()
			chunks.erase(c)


func _mesh(a: Array, cap := false, gnd := PackedVector2Array()) -> ArrayMesh:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = a[0]
	if cap:
		var up := PackedVector3Array()
		up.resize(a[0].size())
		up.fill(Vector3.UP)
		var u2 := PackedVector2Array()
		u2.resize(a[0].size())
		for i in u2.size():
			u2[i] = Vector2(a[1][i].y, gnd[i].y if not gnd.is_empty() else 0.0)
		arr[Mesh.ARRAY_NORMAL] = up
		arr[Mesh.ARRAY_TEX_UV] = a[1]
		arr[Mesh.ARRAY_TEX_UV2] = u2
	else:
		arr[Mesh.ARRAY_NORMAL] = a[1]
		if not gnd.is_empty():
			arr[Mesh.ARRAY_TEX_UV2] = gnd
	arr[Mesh.ARRAY_INDEX] = a[2]
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


func _collect(budget: int) -> void:
	for i in range(_tasks.size() - 1, -1, -1):
		if WorkerThreadPool.is_task_completed(_tasks[i]):
			WorkerThreadPool.wait_for_task_completion(_tasks[i])
			_tasks.remove_at(i)
	while budget > 0:
		_lock.lock()
		var e = _done.pop_front()
		_lock.unlock()
		if e == null:
			return
		if e[0] != _gen:
			continue
		_jobs.erase(e[1])
		if e[1] is Vector2i:
			chunks[e[1]] = _instance(e[1], e[2])
		else:
			var mi := MeshInstance3D.new()
			mi.mesh = _mesh(e[2]["ext"])
			mi.material_override = mats[3]
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.position = Vector3(e[2]["at"].x, 0, e[2]["at"].y)
			add_child(mi)
			far[e[1]] = mi
		budget -= 1


func _instance(c: Vector2i, d: Dictionary) -> Array:
	var out := []
	if d.is_empty():
		return out
	for k in ["ext", "cave", "cap"]:
		if d[k][2].is_empty():
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = _mesh(d[k], k == "cap", d.get("gnd", PackedVector2Array()) if k != "cave" else PackedVector2Array())
		mi.material_override = mats[{"ext": 0, "cave": 1, "cap": 2}[k]]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED if k == "ext" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if k == "cap":
			mi.custom_aabb = AABB(Vector3.ZERO, Vector3(CHUNK, 48, CHUNK))
			mi.visible = cut < 50.0
			mi.set_meta("cap", true)
		mi.position = Vector3(c.x * CHUNK, 0, c.y * CHUNK)
		add_child(mi)
		out.append(mi)
	_decorate(c, out)
	return out


# ---------------------------------------------------------------- Tropfsteine, Leuchtpilze, Lichter
func _stalagmite() -> ArrayMesh:
	var prof := [Vector2(0.24, -0.05), Vector2(0.19, 0.05), Vector2(0.13, 0.20), Vector2(0.10, 0.36), Vector2(0.065, 0.58), Vector2(0.035, 0.80), Vector2(0.004, 1.0)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 9
	for j in prof.size():
		for i in seg + 1:
			var a := i * TAU / seg
			var r: float = prof[j].x * (1.0 + 0.16 * sin(a * 3.0 + j * 1.3) + 0.10 * sin(a * 5.0 - j))
			st.add_vertex(Vector3(cos(a) * r, prof[j].y, sin(a) * r))
	for j in prof.size() - 1:
		for i in seg:
			var a := j * (seg + 1) + i
			for q in [a, a + 1, a + seg + 2, a, a + seg + 2, a + seg + 1]:
				st.add_index(q)
	st.generate_normals()
	return st.commit()


func _shroom() -> ArrayMesh:
	return preload("res://scripts/view3d/flora.gd").shroom_small()


func _decorate(c: Vector2i, out: Array) -> void:
	var list: Array = world.mountains.around(Rect2(c * CHUNK, Vector2(CHUNK, CHUNK)))
	var up := []
	var down := []
	var sh := []
	var lights := 0
	var glow_at := {}
	for y in range(c.y * CHUNK, c.y * CHUNK + CHUNK):
		for x in range(c.x * CHUNK, c.x * CHUNK + CHUNK):
			var t := Vector2i(x, y)
			if not world.is_cave(t):
				continue
			var rt: int = world.raw_resource_type(t)
			if rt in [Data.RES_URANIUM, Data.RES_CRYSTAL] and not glow_at.has(rt):
				glow_at[rt] = Vector3(x + 0.5, 1.0, y + 0.5)
			var h: float = view._h(x, y, 701)
			var p := Vector2(x + 0.2 + view._h(x, y, 702) * 0.6, y + 0.2 + view._h(x, y, 703) * 0.6)
			var smp: Vector2 = world.mountains.sample(list, p.x, p.y)
			var cv: float = smp.y
			if smp.x < 0.13:
				continue
			if h < 0.10 and cv < 1.3 and cv > 0.0 and rt == 0 and not world.grid.has(t):
				var s: float = 0.35 + view._h(x, y, 704) * 0.75
				up.append(Transform3D(Basis(Vector3.UP, h * 60.0).scaled(Vector3(s, s * (0.8 + view._h(x, y, 705) * 1.1), s)), Vector3(p.x, 0, p.y)))
			elif h > 0.80:
				var top: float = world.mountains.ceiling(cv + world.mountains.VIS, p.x, p.y)
				var s: float = 0.30 + view._h(x, y, 706) * 0.7
				if top > 2.3:
					down.append(Transform3D(Basis(Vector3.RIGHT, PI).scaled(Vector3(s, s * (0.7 + view._h(x, y, 707) * 0.9), s)), Vector3(p.x, top + 0.04, p.y)))
			elif h > 0.76 and cv < 1.7 and rt == 0:
				var s: float = 0.7 + view._h(x, y, 708) * 0.9
				sh.append(Transform3D(Basis(Vector3.UP, h * 90.0).scaled(Vector3(s, s, s)), Vector3(p.x, 0, p.y)))
				if lights < 2 and (sh.size() % 3) == 1:
					lights += 1
					out.append(_light(Vector3(p.x, 0.7, p.y), Color(0.25, 1.0, 0.8), 5.0, 0.5))
	for rt in glow_at:
		out.append(_light(glow_at[rt], Color(0.62, 0.30, 1.0) if rt == Data.RES_CRYSTAL else Color(0.35, 1.0, 0.25), 8.0, 0.85))
	for e in [[stal_mesh, up], [stal_mesh, down], [shroom_mesh, sh]]:
		if e[1].is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = e[0]
		mm.instance_count = e[1].size()
		for i in e[1].size():
			mm.set_instance_transform(i, e[1][i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		if e[0] == stal_mesh:
			mi.material_override = mats[4]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 55.0
		add_child(mi)
		out.append(mi)


func _light(p: Vector3, col: Color, rng: float, e: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = p
	l.light_color = col
	l.omni_range = rng
	l.light_energy = e
	l.light_specular = 0.2
	l.distance_fade_enabled = true
	l.distance_fade_begin = 26.0
	l.distance_fade_length = 8.0
	add_child(l)
	return l


# ---------------------------------------------------------------- Laufend
var look_out := 0.0        # Ich-Sicht: Anteil des Blickfelds, in dem der Ausgang zu sehen ist

func _look(p: Vector2, cam: Camera3D) -> float:
	var f := -cam.global_transform.basis.z
	var d0 := Vector2(f.x, f.z).normalized()
	var n := 0.0
	for a in [-0.45, -0.22, 0.0, 0.22, 0.45]:
		var d := d0.rotated(a)
		for s in range(1, 60):
			var t := Vector2i((p + d * float(s)).floor())
			if s > 2 and world.is_rock(t):       # dicht an der Wand steht man selbst auf einer Felskachel
				break
			if not world.is_cave(t):
				n += 1.0
				break
	return clampf(n / 2.0, 0.0, 1.0)


func update(dt: float, player: Vector2, cam: Camera3D, fp: bool) -> void:
	_collect(2)
	_horizont(player, fp and cave_k < 0.6)
	if world.gen < 2:
		cave_k = 0.0
		return
	var inside: bool = world.in_hoehle(player)
	# weicher Übergang: am Eingang noch hell, weiter drinnen dunkel
	var deep := 0.0
	if inside:
		var open := 0
		for d in [Vector2i(5, 0), Vector2i(-5, 0), Vector2i(0, 5), Vector2i(0, -5), Vector2i(3, 3), Vector2i(-3, 3), Vector2i(3, -3), Vector2i(-3, -3)]:
			var t: Vector2i = Vector2i(player.floor()) + d
			if not world.is_rock(t) and not world.is_cave(t):
				open += 1
		deep = clampf(1.0 - open * 0.22, 0.15, 1.0)
	cave_k = move_toward(cave_k, deep, dt * 1.3)
	look_out = move_toward(look_out, _look(player, cam) if fp and inside else 0.0, dt * 2.0)
	_occ_t -= dt
	if _occ_t <= 0.0:
		_occ_t = 0.15
		occl = not fp and not inside and _occluded(player, cam.position)
	var goal := 1000.0
	if not fp and inside:
		goal = CUT_CAVE
	elif occl:
		goal = CUT_LOW
	if goal > 50.0:
		cut = 1000.0 if cut > 46.0 else cut + dt * 70.0
	else:
		cut = goal if cut < goal + 0.2 else maxf(goal, minf(cut, 46.0) - dt * 100.0)
	for k in mats:
		mats[k].set_shader_parameter("cut", cut)
		mats[k].set_shader_parameter("show_caves", 1.0 if inside else 0.0)
		mats[k].set_shader_parameter("cut_rel", 0.0 if inside else 1.0)
	var caps := cut < 50.0
	for c in chunks:
		for n in chunks[c]:
			if n.has_meta("cap"):
				n.visible = caps
	lamp.visible = cave_k > 0.02
	if lamp.visible:
		lamp.position = Vector3(player.x, 1.55, player.y)
		lamp.light_energy = cave_k * ((2.6 if Settings.is_compat() else 1.7) if not fp else 0.8)
	# Fernansicht nur in der Ich-Perspektive
	_far_t -= dt
	if _far_t <= 0.0:
		_far_t = 0.7
		for e in world.mountains.around(Rect2(player - Vector2(210, 210), Vector2(420, 420))):
			var key: Vector2 = e["m"]["c"]
			if fp and not far.has(key) and not _jobs.has(key):
				_run(key, world.mountains.build_far.bind(e["m"]))
		for k: Vector2 in far.keys():
			if k.distance_to(player) > 900.0:
				far[k].queue_free()
				far.erase(k)
	for k in far:
		far[k].visible = fp


func _occluded(p: Vector2, cp: Vector3) -> bool:
	var a := Vector3(p.x, 1.0 + world.height_at(p), p.y)
	var bb := Rect2(p, Vector2.ZERO).expand(Vector2(cp.x, cp.z)).grow(1.0)
	var list: Array = world.mountains.around(bb)
	if list.is_empty():
		return false
	var wide: Array = world.land.mts_for(bb) if world.gen >= 4 else []
	for i in range(1, 15):
		var q := a.lerp(cp, i / 14.0)
		var best := -1.0
		for e in list:
			best = maxf(best, world.mountains.field(e["m"], q.x, q.z))
		if best > 0.0 and world.mountains.height(list, q.x, q.z, best) + (world.land.sockel(q.x, q.z, wide) if not wide.is_empty() else 0.0) > q.y:
			return true
	return false

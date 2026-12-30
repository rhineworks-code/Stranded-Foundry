extends Node3D
## Boden der Generator-3-Welten: je Chunk ein Netz mit Höhenebenen, Klippen und Rampen
## (im Hintergrund berechnet) oder ein einfaches Quadrat, wo alles eben ist.

const CHUNK := 16

const FOOTING := preload("res://scripts/view3d/footing.gd")
var world = null
var view = null
var chunks := {}            # Vector2i -> MeshInstance3D
var _jobs := {}
var _done: Array = []
var _lock := Mutex.new()
var _gen := 0
var _tasks: Array = []
var _flat: PlaneMesh


func setup(v, w) -> void:
	view = v
	world = w
	world.vor_neu.connect(_abwarten)
	_flat = PlaneMesh.new()
	_flat.size = Vector2(CHUNK, CHUNK)


func active() -> bool:
	return world.gen >= 3


func on_new_world() -> void:
	_gen += 1
	for c in chunks:
		chunks[c].queue_free()
	chunks = {}
	_jobs = {}
	_neu = {}


func _exit_tree() -> void:
	_abwarten()


## Aufgaben lesen Startwert, Erzfelder und Berge der Welt. Die dürfen sich erst ändern, wenn keine mehr rechnet.
func _abwarten() -> void:
	for id in _tasks:
		WorkerThreadPool.wait_for_task_completion(id)
	_tasks = []


func stream(ctr: Vector2, rad: float, all_now := false) -> void:
	if not active():
		return
	var r := int(ceil(rad)) + 1
	var base := Vector2i(ctr.floor())
	var cand := []
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var c := base + Vector2i(dx, dy)
			if chunks.has(c) or _jobs.has(c) or not world.chunk_in_range(c):
				continue
			var d := (Vector2(c) + Vector2(0.5, 0.5)).distance_to(ctr)
			if d <= rad:
				cand.append([d, c])
	cand.sort_custom(func(a, b): return a[0] < b[0])
	for e in cand:
		if _jobs.size() >= 8 and not all_now:
			break
		var c: Vector2i = e[1]
		if all_now and e[0] < 3.0:
			_add(c, world.land.build_chunk(c.x * CHUNK, c.y * CHUNK, CHUNK))
			continue
		_jobs[c] = true
		# laufende Aufgaben behalten ihre eigene Fassung des Generators
		var g := _gen
		var land = world.land
		_tasks.append(WorkerThreadPool.add_task(func():
			var m: Array = land.build_chunk(c.x * CHUNK, c.y * CHUNK, CHUNK)
			if not m.is_empty():
				m.append(FOOTING.dreiecke(m[0], m[2]))
			_lock.lock()
			_done.append([g, c, m])
			_lock.unlock()))
	for c in chunks.keys():
		if (Vector2(c) + Vector2(0.5, 0.5)).distance_to(ctr) > rad + 2.5:
			chunks[c].queue_free()
			chunks.erase(c)
			view.foot.drop_land(c)


func collect(budget: int) -> void:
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
		if _neu.has(e[1]) and chunks.has(e[1]):
			chunks[e[1]].queue_free()
			chunks.erase(e[1])
		_neu.erase(e[1])
		if not chunks.has(e[1]):
			_add(e[1], e[2])
		budget -= 1


## Chunk neu berechnen, weil sich dort eine Bodenplatte geändert hat; der alte bleibt so lange stehen
var _neu := {}

func redo(c: Vector2i) -> void:
	if _neu.has(c):
		return
	_neu[c] = true
	_jobs[c] = true
	var g := _gen
	var land = world.land
	_tasks.append(WorkerThreadPool.add_task(func():
		var m: Array = land.build_chunk(c.x * CHUNK, c.y * CHUNK, CHUNK)
		if not m.is_empty():
			m.append(FOOTING.dreiecke(m[0], m[2]))          # Kollisionsnetz gleich hier im Hintergrund
		_lock.lock()
		_done.append([g, c, m])
		_lock.unlock()))


func _add(c: Vector2i, m: Array) -> void:
	m = view.bv.aushub(c, m)
	view.foot.add_land(c, m)
	var mi := MeshInstance3D.new()
	if m.is_empty():
		mi.mesh = _flat
		mi.position = Vector3(c.x * CHUNK + CHUNK * 0.5, 0, c.y * CHUNK + CHUNK * 0.5)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	else:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = m[0]
		arr[Mesh.ARRAY_NORMAL] = m[1]
		arr[Mesh.ARRAY_INDEX] = m[2]
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		mi.mesh = am
		mi.position = Vector3(c.x * CHUNK, 0, c.y * CHUNK)
	mi.material_override = view.terrain_mat
	add_child(mi)
	chunks[c] = mi

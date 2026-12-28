extends SceneTree
## Misst an den fertigen Modellen, wo Statuslampe und Stromkabel sitzen, und schreibt scripts/view3d/anschluss_orte.gd.
## Aufruf (mit Grafik): godot --path . -s tools/anschluesse.gd

const ST := 0.1          # Raster in Kacheln
var B
var out := {}


func _initialize() -> void:
	await process_frame
	var S = get_root().get_node("Settings")
	S.launch_mode = "new"
	S.show_intro = false
	S.new_opts["seed"] = 4711
	S.set_quality(0)
	change_scene_to_file("res://main.tscn")
	for i in 12:
		await process_frame
	var w = current_scene.world
	var D = get_root().get_node("Data")
	var Models = load("res://scripts/view3d/models.gd")
	var MFX = load("res://scripts/view3d/machine_fx.gd")
	var Kabel = load("res://scripts/kabel.gd")
	Models.OHNE_LAMPE = true
	for t in D.buildings:
		if not w.SCRIPTS.has(t) or D.is_pole(t) or t in ["ship", "rover"]:
			continue
		var b = w.SCRIPTS[t].new()
		b.setup(t, Vector2i(w.center()) + Vector2i(40, 40), 0, w)
		if not Kabel.strom(b):
			continue
		var p: Dictionary = Models.build(t, b)
		get_root().add_child(p["root"])
		await process_frame
		messen(t, b, p, MFX.LAMPS.get(t, []))
		p["root"].free()
	var s := "extends RefCounted\n## Von tools/anschluesse.gd gemessen: Orte an den Modellen in Kacheln ab der Mitte, Blick nach Osten (dir 0).\n\n"
	s += "## Fuß der Statuslampe\nconst LAMPE := {\n"
	for t in out:
		s += "\t\"%s\": Vector3(%.2f, %.2f, %.2f),\n" % [t, out[t][0].x, out[t][0].y, out[t][0].z]
	s += "}\n\n## Kabelbuchsen am Rand, je Seite (Ost, Süd, West, Nord) und Feld: Vector3\nconst RAND := {\n"
	for t in out:
		var l := []
		for q in 4:
			l.append("[" + ", ".join(out[t][1][q].map(func(v): return "Vector3(%.2f, %.2f, %.2f)" % [v.x, v.y, v.z])) + "]")
		s += "\t\"%s\": [%s],\n" % [t, ", ".join(l)]
	s += "}\n"
	var f := FileAccess.open("res://scripts/view3d/anschluss_orte.gd", FileAccess.WRITE)
	f.store_string(s)
	f.close()
	print("BILD ", out.size(), " Arten gemessen")
	quit()


func messen(t: String, b, p: Dictionary, lampe: Array) -> void:
	var sx: float = b.size.x
	var sz: float = b.size.y
	var nx := int(sx / ST)
	var nz := int(sz / ST)
	var fest := PackedFloat32Array()
	fest.resize(nx * nz)
	fest.fill(-1.0)
	var bew := fest.duplicate()
	var beweglich := {}
	for k in p:
		if k != "root":
			_sammeln(p[k], beweglich)
	_netze(p["root"], p["root"].transform, beweglich, false, fest, bew, nx, nz, sx, sz)
	# Lampe: hoch und außen, auf ebener Fläche
	var best := Vector3(sx * 0.5 - 0.2, 0.2, sz * 0.5 - 0.2)
	var bs := -INF
	for j in range(1, nz - 1):
		for i in range(1, nx - 1):
			var y := fest[j * nx + i]
			if y < 0.12 or y > 3.6 or bew[j * nx + i] >= 0.0:
				continue
			var lo := INF
			var hi := -INF
			for dj in [-1, 0, 1]:
				for di in [-1, 0, 1]:
					var q := fest[(j + dj) * nx + i + di]
					lo = minf(lo, q)
					hi = maxf(hi, q)
			if hi - lo > 0.07:
				continue
			var x := (i + 0.5) * ST - sx * 0.5
			var z := (j + 0.5) * ST - sz * 0.5
			if not lampe.is_empty() and Vector2(x, z).distance_to(Vector2(lampe[0].x, lampe[0].z) * p["root"].scale.x) < 0.45:
				continue
			var s := minf(y, 2.6) * 0.8 + 1.2 * maxf(absf(x) / sx, absf(z) / sz) * 2.0 + 0.3 * minf(absf(x) / sx, absf(z) / sz) * 2.0 + (0.15 if z > 0.0 else 0.0)
			if s > bs:
				bs = s
				best = Vector3(x, y, z)
	var rand := []
	for q in 4:
		var l := []
		for k in (b.size.y if q % 2 == 0 else b.size.x):
			var bk := Vector3.ZERO
			var bbs := -INF
			for tief in range(1, 9):
				for quer in range(-3, 4):
					var a: float = k + 0.5 + quer * ST
					var d: float = tief * ST + 0.02
					var x: float = [sx - d, a, d, a][q]
					var z: float = [a, sz - d, a, d][q]
					var i := clampi(int(x / ST), 1, nx - 2)
					var j := clampi(int(z / ST), 1, nz - 2)
					var y := fest[j * nx + i]
					if y < 0.08 or bew[j * nx + i] >= 0.0 or (q == 0 and p.has("auslauf") and d < 0.34 and absf(a - sz * 0.5) < 0.6):
						continue                  # auf dem Auslaufband sitzt keine Buchse
					var lo := INF
					var hi := -INF
					for e in [[0, 0], [1, 0], [-1, 0], [0, 1], [0, -1]]:
						var h := fest[(j + e[1]) * nx + i + e[0]]
						lo = minf(lo, h)
						hi = maxf(hi, h)
					var s := minf(y, 2.2) * 0.42 - d * 1.1 - absf(quer) * 0.03 - (0.7 if hi - lo > 0.12 else 0.0)
					if s > bbs:
						bbs = s
						bk = Vector3(x - sx * 0.5, y, z - sz * 0.5)
			if bbs == -INF:
				bk = Vector3([sx - 0.3, k + 0.5, 0.3, k + 0.5][q] - sx * 0.5, 0.15, [k + 0.5, sz - 0.3, k + 0.5, 0.3][q] - sz * 0.5)
			l.append(bk)
		rand.append(l)
	out[t] = [best, rand]


func _sammeln(v, d: Dictionary) -> void:
	if v is Node:
		d[v] = true
	elif v is Array:
		for e in v:
			_sammeln(e, d)


func _netze(n: Node, xf: Transform3D, beweglich: Dictionary, bew_an: bool, fest: PackedFloat32Array, bew: PackedFloat32Array, nx: int, nz: int, sx: float, sz: float) -> void:
	if n is MeshInstance3D and n.mesh != null and n.visible:
		for s in n.mesh.get_surface_count():
			var a: Array = n.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = xf * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array)
			var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
			for q in range(0, ix.size() - 2, 3):
				_dreieck(v[ix[q]], v[ix[q + 1]], v[ix[q + 2]], bew if bew_an else fest, nx, nz, sx, sz)
	for c in n.get_children():
		if c is Node3D and c.visible:
			_netze(c, xf * c.transform, beweglich, bew_an or (beweglich.has(c) and not c is MeshInstance3D), fest, bew, nx, nz, sx, sz)


func _dreieck(a: Vector3, b: Vector3, c: Vector3, h: PackedFloat32Array, nx: int, nz: int, sx: float, sz: float) -> void:
	var o := Vector3(sx * 0.5, 0, sz * 0.5)
	a = (a + o)
	b = (b + o)
	c = (c + o)
	var i0 := maxi(0, ceili(minf(a.x, minf(b.x, c.x)) / ST - 0.5))
	var i1 := mini(nx - 1, floori(maxf(a.x, maxf(b.x, c.x)) / ST - 0.5))
	var j0 := maxi(0, ceili(minf(a.z, minf(b.z, c.z)) / ST - 0.5))
	var j1 := mini(nz - 1, floori(maxf(a.z, maxf(b.z, c.z)) / ST - 0.5))
	var det := (b.z - c.z) * (a.x - c.x) + (c.x - b.x) * (a.z - c.z)
	if absf(det) < 1e-9:
		return
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var x := (i + 0.5) * ST
			var z := (j + 0.5) * ST
			var u := ((b.z - c.z) * (x - c.x) + (c.x - b.x) * (z - c.z)) / det
			var v := ((c.z - a.z) * (x - c.x) + (a.x - c.x) * (z - c.z)) / det
			if u < -0.001 or v < -0.001 or u + v > 1.001:
				continue
			var y := u * a.y + v * b.y + (1.0 - u - v) * c.y
			if y > h[j * nx + i]:
				h[j * nx + i] = y

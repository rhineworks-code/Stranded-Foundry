extends RefCounted
## 3D-Modelle für Wrackteile, Alien-Nester, Kreaturen und Sonar-Drohnen (organische Formen aus meshgen.gd).

const M := preload("res://scripts/view3d/mat.gd")
const G := preload("res://scripts/view3d/meshgen.gd")
const Bake := preload("res://scripts/view3d/bake.gd")
const X90 := Vector3(PI * 0.5, 0, 0)
const Z90 := Vector3(0, 0, PI * 0.5)


static func _off(mi: MeshInstance3D) -> MeshInstance3D:
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Rettungskapsel der AURORA, schräg in den Boden gerammt (2×2 Felder)
static func wreck(variant: int) -> Node3D:
	var r := Node3D.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = variant
	var hull := M.paint(Color(0.8, 0.8, 0.79), 0.45)
	var dark := M.paint(Color(0.07, 0.065, 0.06), 0.85)
	var steel := M.chrome(Color(0.5, 0.51, 0.54), 0.4)
	var soil := M.stone(Color(0.42, 0.33, 0.25), 1.6)
	# Aufgeworfener Krater
	M.turned(r, "wr_c", [[1.35, 0.0], [1.2, 0.04], [1.02, 0.13], [0.9, 0.16], [0.75, 0.08], [0.55, 0.02], [0.0, 0.01]], soil, Vector3.ZERO)
	for i in 9:
		var a := i * TAU / 9 + rng.randf() * 0.5
		var d := rng.randf_range(0.8, 1.15)
		var s := rng.randf_range(0.6, 1.4)
		M.add(r, G.cached("wr_s%d" % (i % 3), func(): return G.blob(Vector3(0.11, 0.08, 0.1), 5, 0.4, 0.9, 90 + i % 3, 0.35)), soil, Vector3(cos(a) * d, 0.1, sin(a) * d), Vector3(0, a, 0)).scale = Vector3.ONE * s
	var pod := Node3D.new()
	pod.rotation = Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * TAU, 0.55)
	pod.position = Vector3(0, 0.35, 0)
	r.add_child(pod)
	M.turned(pod, "wr_p", [[0.0, -0.62], [0.6, -0.6], [0.64, -0.52], [0.6, -0.3], [0.5, 0.2], [0.42, 0.52], [0.34, 0.66], [0.32, 0.78], [0.2, 0.86], [0.0, 0.88]], hull, Vector3.ZERO)
	M.turned(pod, "wr_h", [[0.0, -0.84], [0.3, -0.82], [0.52, -0.74], [0.655, -0.6], [0.655, -0.5], [0.63, -0.46]], dark, Vector3.ZERO)
	M.ring(pod, 0.625, 0.02, steel, Vector3(0, -0.42, 0))
	M.ring(pod, 0.445, 0.016, M.paint(Color(0.88, 0.4, 0.05), 0.4), Vector3(0, 0.42, 0))
	M.ring(pod, 0.33, 0.022, steel, Vector3(0, 0.74, 0))
	# Bullaugen
	for a in [0.0, 2.1, 4.2]:
		var d := Vector3(cos(a), 0.0, sin(a))
		var o := Node3D.new()
		o.position = d * 0.5 + Vector3(0, 0.12, 0)
		o.rotation = Vector3(0, -a, 0.2)
		pod.add_child(o)
		M.ring(o, 0.12, 0.024, steel, Vector3.ZERO, Z90)
		M.cyl(o, 0.115, 0.115, 0.02, M.glass(Color(0.03, 0.07, 0.1), 0.95), Vector3.ZERO, Z90)
	# aufgesprengte Luke
	var hatch := Node3D.new()
	hatch.position = Vector3(0.36, -0.12, 0.42)
	hatch.rotation = Vector3(0.2, -0.95, 0.15)
	pod.add_child(hatch)
	M.slab(hatch, Vector3(0.36, 0.05, 0.46), hull, Vector3(0.2, 0, 0.06), 0.12, 0.02, Vector3(0, 0, 0.3))
	M.slab(pod, Vector3(0.34, 0.44, 0.1), dark, Vector3(0.36, -0.1, 0.42), 0.04, 0.03, Vector3(0, 0.72, 0))
	# Fallschirmleinen
	for i in 3:
		M.taper(pod, [Vector3(0, 0.86, 0), Vector3(0.15 + i * 0.12, 1.02, 0.2 - i * 0.2), Vector3(0.5 + i * 0.1, 0.7, 0.5 - i * 0.35), Vector3(0.75 + i * 0.05, 0.25, 0.55 - i * 0.4)], 0.009, [1, 1, 1, 1], M.paint(Color(0.75, 0.7, 0.6), 0.8))
	for i in 5:
		var a := rng.randf() * TAU
		var d := rng.randf_range(0.95, 1.2)
		M.slab(r, Vector3(rng.randf_range(0.14, 0.28), 0.025, rng.randf_range(0.1, 0.2)), hull if i % 2 == 0 else dark, Vector3(cos(a) * d, 0.09, sin(a) * d), 0.03, 0.008, Vector3(rng.randf_range(-0.4, 0.4), rng.randf() * TAU, rng.randf_range(-0.3, 0.3)))
	var lamp := M.emissive_unique(Color(1.0, 0.6, 0.1), 3.0)
	_off(M.sphere(pod, 0.05, lamp, Vector3(0, 0.92, 0)))
	Bake.bake({"root": r})
	Bake.grobe_stufen(r)
	r.set_meta("lamp", lamp)
	var sm := M.particles(r, Vector3(0.2, 0.4, 0), "smoke")
	sm.amount = 6
	r.set_meta("smoke", sm)
	return r


## Alien-Nest: gewachsener Bau mit Schloten, Ranken und leuchtenden Eiern (3×3 Felder)
static func nest(variant: int) -> Node3D:
	var key := "nest%d" % (variant % 4)
	if not Bake.has(key):
		Bake.store(key, _nest(variant % 4))
	var p := Bake.instance(key)
	var r: Node3D = p["root"]
	r.set_meta("glow", p["glow"])
	var l := M.light(r, Vector3(0, 1.6, 0), Color(1.0, 0.35, 0.18), 4.5)
	l.light_energy = 0.9
	return r


static func _nest(variant: int) -> Dictionary:
	var r := Node3D.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = variant * 13 + 5
	var flesh := M.chitin(Color(0.38, 0.2, 0.27), 0.38, 0.8)
	var crust := M.chitin(Color(0.2, 0.13, 0.16), 0.55, 0.9)
	var glow := M.emissive_unique(Color(0.95, 0.25, 0.08), 1.6)
	# Schleimteppich mit unregelmäßigem Rand
	M.add(r, G.cached("ne_floor", func(): return G.blob(Vector3(1.55, 0.09, 1.55), 18, 0.16, 1.0, 5, 0.0, -0.02)), M.chitin(Color(0.16, 0.08, 0.12), 0.22, 0.7), Vector3(0, 0.02, 0))
	# Hauptschlot und Nebenschlote
	for i in 5:
		var a := i * TAU / 4.0 + rng.randf_range(-0.3, 0.3)
		var d := 0.0 if i == 0 else rng.randf_range(0.72, 0.95)
		var h := 1.55 if i == 0 else rng.randf_range(0.65, 1.05)
		var w := 0.72 if i == 0 else rng.randf_range(0.36, 0.48)
		var o := Node3D.new()
		o.position = Vector3(cos(a) * d, 0, sin(a) * d)
		o.rotation = Vector3(rng.randf_range(-0.12, 0.12), rng.randf() * TAU, rng.randf_range(-0.12, 0.12))
		r.add_child(o)
		var m := M.add(o, G.cached("ne_v%d" % (i % 3), func(): return _vent_mesh(i % 3)), flesh if i % 2 == 0 else crust, Vector3.ZERO)
		m.scale = Vector3(w, h, w)
		_off(M.sphere(o, 0.3 * w, glow, Vector3(0, h * 0.9, 0), Vector3(1, 0.35, 1)))
	# Ranken
	for i in 9:
		var a := i * TAU / 9 + rng.randf_range(-0.2, 0.2)
		var d := Vector3(cos(a), 0, sin(a))
		var s := Vector3(-d.z, 0, d.x) * rng.randf_range(-0.35, 0.35)
		M.taper(r, [d * 0.35 + Vector3(0, 0.45, 0), d * 0.75 + s * 0.4 + Vector3(0, 0.26, 0), d * 1.1 + s + Vector3(0, 0.1, 0), d * 1.5 + s * 0.6 + Vector3(0, 0.02, 0)], 0.085, [1.3, 1.0, 0.65, 0.2], crust)
	# gebogene Stacheln
	for i in 12:
		var a := rng.randf() * TAU
		var d := Vector3(cos(a), 0, sin(a))
		var q := d * rng.randf_range(0.95, 1.4)
		var h := rng.randf_range(0.35, 0.75)
		M.taper(r, [q, q + d * 0.05 + Vector3(0, h * 0.5, 0), q - d * 0.12 + Vector3(0, h, 0)], 0.05, [1.2, 0.8, 0.05], M.chitin(Color(0.62, 0.5, 0.42), 0.35, 2.0))
	# Eier
	for i in 7:
		var a := rng.randf() * TAU
		var q := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.55, 1.2)
		var s := rng.randf_range(0.08, 0.14)
		_off(M.sphere(r, s, glow, q + Vector3(0, s * 0.9, 0), Vector3(0.8, 1.15, 0.8)))
		M.turned(r, "ne_cup", [[0.0, 0.0], [1.1, 0.0], [1.15, 0.3], [0.95, 0.75], [0.85, 0.8], [0.9, 0.4], [0.0, 0.2]], crust, q).scale = Vector3.ONE * s
	return {"root": r, "glow": glow}


## Schlot: bauchiger Kegel mit Wulstlippe, durch Rauschen verformt (Einheitsgröße)
static func _vent_mesh(sd: int) -> ArrayMesh:
	var ns := FastNoiseLite.new()
	ns.seed = 40 + sd
	ns.frequency = 1.1
	var prof := [[1.0, 0.0], [0.96, 0.1], [0.82, 0.3], [0.62, 0.52], [0.46, 0.72], [0.4, 0.86], [0.43, 0.95], [0.4, 1.0], [0.32, 0.98], [0.28, 0.9], [0.24, 0.8]]
	var grid := []
	var cent: Array[Vector3] = []
	var segs := 40
	var q: Array = G.smooth(range(prof.size()).map(func(i): return Vector2(prof[i][0], prof[i][1])), [], 3)
	for pt in q[0]:
		var row: Array[Vector3] = []
		for j in segs + 1:
			var a := TAU * (j % segs) / segs
			var d := Vector3(cos(a), 0, sin(a))
			var rr: float = pt.x * (1.0 + ns.get_noise_3d(d.x * 1.2, pt.y * 1.4, d.z * 1.2) * 0.4 + 0.07 * sin(a * 7.0 + sd) * (1.0 - pt.y * 0.6))
			row.append(d * rr + Vector3(0, pt.y, 0))
		grid.append(row)
		cent.append(Vector3(0, pt.y, 0))
	return G.loft_grid(grid, cent, segs, false, true, 1.0)


# ======================================================================
# Kreaturen: „crawler“ (flinker Krabbler) und „brute“ (gepanzerter Koloss)
# ======================================================================
static func creature(kind: String) -> Dictionary:
	if not Bake.has("cr_" + kind):
		Bake.store("cr_" + kind, _creature(kind))
	return Bake.instance("cr_" + kind)


## Panzerplatte: gewölbte Schale (Halbkugel, gestaucht)
static func _shell(p: Node3D, m: Material, pos: Vector3, scl: Vector3, rot := Vector3.ZERO) -> void:
	var mi := M.add(p, G.cached("cr_shell", func(): return G.turned([[1.0, -0.12], [1.04, -0.04], [1.0, 0.05], [0.93, 0.36], [0.78, 0.63], [0.55, 0.84], [0.28, 0.96], [0.0, 1.0]], 36)), m, pos, rot)
	mi.scale = scl


## Rakete für Werfer und Turm, Spitze nach -Z
static func rakete() -> Node3D:
	if not Bake.has("hm_rakete"):
		var r := Node3D.new()
		var k := Node3D.new()
		k.rotation.x = -PI * 0.5
		r.add_child(k)
		M.turned(k, "hm_ra", [[0.0, -0.20], [0.040, -0.20], [0.046, -0.16], [0.046, 0.10], [0.034, 0.18], [0.0, 0.25]], M.paint(Color(0.24, 0.29, 0.18), 0.45))
		M.turned(k, "hm_rs", [[0.0, 0.10], [0.048, 0.10], [0.035, 0.185], [0.0, 0.255]], M.paint(Color(0.85, 0.16, 0.06), 0.4))
		for i in 4:
			var n := Node3D.new()
			n.rotation.y = i * PI * 0.5
			k.add_child(n)
			M.rbox(n, Vector3(0.075, 0.09, 0.008), M.paint(Color(0.16, 0.17, 0.19), 0.5), Vector3(0.07, -0.15, 0), 0.003)
		Bake.store("hm_rakete", {"root": r})
	return Bake.instance("hm_rakete")["root"]


static func _creature(kind: String) -> Dictionary:
	var brute := kind in ["brute", "titan"]
	var root := Node3D.new()
	var body := Node3D.new()
	body.scale = Vector3.ONE * float({"brute": 1.0, "titan": 2.5, "spitter": 0.78, "wasp": 0.62}.get(kind, 0.55))
	root.add_child(body)
	var shell := M.chitin(Color(0.42, 0.1, 0.07) if brute else Color(0.3, 0.17, 0.4), 0.3, 1.3)
	var skin := M.chitin(Color(0.17, 0.09, 0.09) if brute else Color(0.15, 0.1, 0.17), 0.5, 1.6)
	var horn := M.chitin(Color(0.72, 0.58, 0.42) if brute else Color(0.5, 0.4, 0.55), 0.28, 2.2)
	var eye := M.emissive(Color(1.0, 0.35, 0.05) if brute else Color(0.5, 1.0, 0.15), 2.4)
	match kind:
		"spitter":
			shell = M.chitin(Color(0.16, 0.30, 0.10), 0.3, 1.3)
			skin = M.chitin(Color(0.10, 0.13, 0.08), 0.5, 1.6)
			horn = M.chitin(Color(0.62, 0.66, 0.38), 0.28, 2.2)
			eye = M.emissive(Color(0.75, 1.0, 0.1), 2.6)
		"wasp":
			shell = M.chitin(Color(0.52, 0.30, 0.04), 0.25, 1.3)
			skin = M.chitin(Color(0.07, 0.07, 0.09), 0.35, 1.6)
			horn = M.chitin(Color(0.75, 0.55, 0.20), 0.28, 2.2)
			eye = M.emissive(Color(1.0, 0.15, 0.05), 2.8)
		"titan":
			shell = M.chitin(Color(0.13, 0.12, 0.15), 0.28, 1.1)
			skin = M.chitin(Color(0.20, 0.06, 0.04), 0.45, 1.3)
			horn = M.chitin(Color(0.80, 0.74, 0.62), 0.24, 2.0)
			eye = M.emissive(Color(1.0, 0.25, 0.02), 4.0)
	# Rumpf als durchgehender Loft: [x, halbe Höhe, halbe Breite, Mitte y]
	var prof := [[-0.78, 0.0, 0.0, 0.4], [-0.72, 0.1, 0.1, 0.41], [-0.55, 0.22, 0.25, 0.44], [-0.3, 0.27, 0.32, 0.47], [-0.08, 0.2, 0.23, 0.46], [0.02, 0.17, 0.19, 0.46], [0.18, 0.2, 0.24, 0.47], [0.34, 0.16, 0.18, 0.46], [0.42, 0.115, 0.12, 0.45], [0.52, 0.13, 0.15, 0.44], [0.64, 0.1, 0.125, 0.42], [0.72, 0.04, 0.06, 0.4], [0.74, 0.0, 0.0, 0.4]]
	if not brute:
		prof = [[-0.95, 0.0, 0.0, 0.55], [-0.9, 0.05, 0.05, 0.54], [-0.7, 0.15, 0.17, 0.5], [-0.42, 0.21, 0.23, 0.47], [-0.15, 0.13, 0.14, 0.45], [-0.05, 0.1, 0.1, 0.45], [0.12, 0.14, 0.16, 0.45], [0.3, 0.11, 0.12, 0.44], [0.38, 0.08, 0.08, 0.43], [0.5, 0.1, 0.13, 0.42], [0.64, 0.07, 0.1, 0.4], [0.72, 0.0, 0.0, 0.39]]
	M.add(body, G.cached("cr_body" + kind, func():
		var a: Array = G.smooth(prof.map(func(q): return Vector4(q[0], q[1], q[2], q[3])), [], 4)[0]
		return G.tube_x(a.map(func(q): return [q.x, maxf(q.y, 0.0), maxf(q.z, 0.0), q.w]), 32)), skin)
	# überlappende Rückenpanzer
	if brute:
		for q in [[-0.6, 0.45, 0.2, 0.2, 0.24, 0.35], [-0.42, 0.48, 0.25, 0.27, 0.33, 0.18], [-0.2, 0.49, 0.24, 0.27, 0.33, 0.0], [0.14, 0.48, 0.24, 0.24, 0.3, -0.1]]:
			_shell(body, shell, Vector3(q[0], q[1], 0), Vector3(q[2], q[3], q[4]), Vector3(0, 0, q[5]))
		# Rückenstacheln
		for i in 6:
			var x := -0.62 + i * 0.15
			for z in [-1, 1]:
				M.taper(body, [Vector3(x, 0.66, z * 0.1), Vector3(x - 0.05, 0.8, z * 0.13), Vector3(x - 0.15, 0.9 - absf(i - 2.5) * 0.02, z * 0.15)], 0.032, [1.2, 0.8, 0.05], horn)
	else:
		for q in [[-0.62, 0.52, 0.16, 0.13, 0.15, 0.3], [-0.42, 0.5, 0.2, 0.18, 0.2, 0.05], [0.1, 0.47, 0.18, 0.13, 0.15, -0.1]]:
			_shell(body, shell, Vector3(q[0], q[1], 0), Vector3(q[2], q[3], q[4]), Vector3(0, 0, q[5]))
		# aufgebogener Schwanzstachel
		M.taper(body, [Vector3(-0.85, 0.55, 0), Vector3(-1.05, 0.7, 0), Vector3(-1.02, 0.92, 0), Vector3(-0.82, 1.04, 0)], 0.045, [1.2, 1.0, 0.7, 0.05], horn)
	# Kopfschild und Augen
	_shell(body, shell, Vector3(0.5, 0.47, 0), Vector3(0.17, 0.12, 0.17) if brute else Vector3(0.13, 0.08, 0.13), Vector3(0, 0, -0.25))
	for z in [-1, 1]:
		for k in 3:
			_off(M.sphere(body, [0.034, 0.024, 0.018][k], eye, Vector3(0.665 - k * 0.035, 0.475 + k * 0.025, z * (0.06 + k * 0.032))))
		if brute:
			M.taper(body, [Vector3(0.52, 0.52, z * 0.1), Vector3(0.64, 0.68, z * 0.2), Vector3(0.84, 0.74, z * 0.2)], 0.04, [1.3, 0.9, 0.05], horn)
		else:
			M.taper(body, [Vector3(0.6, 0.48, z * 0.05), Vector3(0.78, 0.66, z * 0.13), Vector3(0.98, 0.66, z * 0.2)], 0.01, [1.2, 0.8, 0.3], horn)
	var jaws := []
	for z in [-1.0, 1.0]:
		var j := Node3D.new()
		j.position = Vector3(0.62, 0.38, 0.07 * z)
		body.add_child(j)
		M.taper(j, [Vector3(0, 0, 0), Vector3(0.1, -0.01, 0.07 * z), Vector3(0.2, -0.02, 0.05 * z), Vector3(0.27, -0.02, -0.02 * z)], 0.032 if brute else 0.024, [1.2, 1.1, 0.7, 0.05], horn)
		jaws.append(j)
	var legs := []
	var k1 := 0.38 if brute else 0.44
	var k2 := 0.44 if brute else 0.52
	var lw := 0.055 if brute else 0.034
	for i in 3:
		for side in [-1.0, 1.0]:
			var hip := Node3D.new()
			hip.position = Vector3(0.28 - i * 0.22, 0.42, 0.14 * side)
			body.add_child(hip)
			var upper := Node3D.new()
			upper.rotation = Vector3(-0.9 * side, (i - 1) * 0.45 * side, 0)
			hip.add_child(upper)
			M.sphere(upper, lw * 1.35, shell)
			M.taper(upper, [Vector3(0, 0, 0), Vector3(0, 0.012, k1 * 0.45 * side), Vector3(0, 0, k1 * side)], lw, [0.9, 1.25, 0.75], shell)
			var knee := Node3D.new()
			knee.position = Vector3(0, 0, k1 * side)
			knee.rotation = Vector3(1.6 * side, 0, 0)
			upper.add_child(knee)
			M.sphere(knee, lw * 0.95, skin)
			M.taper(knee, [Vector3(0, 0, 0), Vector3(0, 0.03, k2 * 0.35 * side), Vector3(0, 0.015, k2 * 0.75 * side), Vector3(0, -0.02, k2 * side)], lw * 0.8, [1.0, 1.05, 0.55, 0.08], skin)
			M.taper(knee, [Vector3(0, 0.02, 0.02 * side), Vector3(0, 0.1, -0.05 * side)], lw * 0.5, [1.0, 0.1], horn)
			legs.append([hip, i, side])
	var out := {"root": root, "body": body, "legs": legs, "jaws": jaws, "kind": kind}
	match kind:
		"spitter":
			# aufgeblähter Säuresack auf dem Rücken, Blasen, Spuckrohr
			var sack := M.emissive(Color(0.45, 0.95, 0.10), 0.7)
			M.sphere(body, 0.25, sack, Vector3(-0.44, 0.66, 0), Vector3(1.25, 0.95, 1.05))
			for q in [[-0.72, 0.62, 0.14, 0.11], [-0.70, 0.60, -0.15, 0.10], [-0.16, 0.62, 0.12, 0.09], [-0.18, 0.61, -0.13, 0.08]]:
				M.sphere(body, q[3], sack, Vector3(q[0], q[1], q[2]))
			for i in 5:
				var x := -0.72 + i * 0.14
				M.taper(body, [Vector3(x, 0.46, 0.26), Vector3(x, 0.78, 0.22), Vector3(x - 0.02, 0.92, 0.0), Vector3(x, 0.78, -0.22), Vector3(x, 0.46, -0.26)], 0.022, [0.8, 1.0, 1.1, 1.0, 0.8], shell)
			M.taper(body, [Vector3(0.62, 0.44, 0), Vector3(0.82, 0.50, 0), Vector3(0.98, 0.58, 0)], 0.075, [1.2, 0.9, 1.15], skin)
			_off(M.sphere(body, 0.05, M.emissive(Color(0.6, 1.0, 0.15), 3.0), Vector3(0.99, 0.585, 0)))
		"wasp":
			# zwei Flügelpaare und Stachel
			var haut := StandardMaterial3D.new()
			haut.albedo_color = Color(0.85, 0.75, 0.5, 0.34)
			haut.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			haut.cull_mode = BaseMaterial3D.CULL_DISABLED
			haut.roughness = 0.2
			haut.metallic = 0.3
			var fl := []
			for i in 2:
				for s in [-1.0, 1.0]:
					var n := Node3D.new()
					n.position = Vector3(0.10 - i * 0.18, 0.60, 0.07 * s)
					body.add_child(n)
					var mi := M.sphere(n, 0.5, haut, Vector3(-0.10, 0.02, (0.58 - i * 0.12) * s), Vector3(0.42 - i * 0.06, 0.012, 1.12 - i * 0.22))
					_off(mi)
					M.taper(n, [Vector3(0, 0, 0), Vector3(0.04, 0.02, 0.5 * s), Vector3(-0.08, 0.02, (1.05 - i * 0.2) * s)], 0.018, [1.4, 0.9, 0.3], shell)
					fl.append([n, s, i])
			out["fluegel"] = fl
			for i in 4:
				M.ring(body, 0.205 - absf(i - 1.4) * 0.035, 0.022, shell, Vector3(-0.60 + i * 0.12, 0.485, 0), Vector3(0, 0, PI * 0.5))
		"titan":
			# Kragen aus Hörnern, glühende Risse
			for i in 7:
				var a := (i - 3) * 0.42
				M.taper(body, [Vector3(0.40, 0.50 + cos(a) * 0.16, sin(a) * 0.22), Vector3(0.46, 0.62 + cos(a) * 0.30, sin(a) * 0.42), Vector3(0.70, 0.66 + cos(a) * 0.40, sin(a) * 0.50)], 0.045, [1.3, 0.9, 0.05], horn)
			var glut := M.emissive(Color(1.0, 0.30, 0.04), 3.2)
			for i in 4:
				for z in [-1, 1]:
					_off(M.tube(body, [Vector3(-0.66 + i * 0.22, 0.44, z * 0.30), Vector3(-0.60 + i * 0.22, 0.56, z * 0.29), Vector3(-0.66 + i * 0.22, 0.66, z * 0.20)], 0.011, glut, 0.03))
			for z in [-1, 1]:
				M.taper(body, [Vector3(-0.20, 0.66, z * 0.22), Vector3(-0.30, 1.00, z * 0.36), Vector3(-0.60, 1.18, z * 0.34)], 0.07, [1.3, 0.9, 0.05], horn)
	return out


static func update_creature(p: Dictionary, moving: bool, attacking: bool, t: float) -> void:
	var sp: float = {"crawler": 14.0, "titan": 4.5, "spitter": 11.0}.get(p["kind"], 9.0)
	if p.has("fluegel"):
		for f in p["fluegel"]:
			(f[0] as Node3D).rotation.x = f[1] * (0.25 + sin(t * 46.0 + f[2] * 0.9) * 0.75)
		moving = false
	for l in p["legs"]:
		var hip: Node3D = l[0]
		var ph: float = t * sp + l[1] * 2.1 + (PI if l[2] > 0 else 0.0)
		hip.rotation.y = sin(ph) * 0.35 if moving else 0.0
		hip.rotation.x = maxf(0.0, cos(ph)) * 0.25 * l[2] if moving else 0.0
	var body: Node3D = p["body"]
	body.position.y = absf(sin(t * sp)) * 0.03 if moving else 0.0
	var jaw_a := sin(t * 18.0) * 0.4 if attacking else 0.1 + sin(t * 2.0) * 0.06
	for j in p["jaws"]:
		j.rotation.y = jaw_a * (1.0 if j.position.z > 0 else -1.0)
	body.rotation.z = sin(t * 18.0) * 0.12 if attacking else 0.0


# ======================================================================
# Sonar-Drohne (Vorderseite +Z wie bisher, schwebt)
# ======================================================================
static func bot(mk2: bool) -> Dictionary:
	var key := "bot%s" % mk2
	if not Bake.has(key):
		Bake.store(key, _bot(mk2))
	return Bake.instance(key)


static func _bot(mk2: bool) -> Dictionary:
	var root := Node3D.new()
	root.scale = Vector3.ONE * 0.6
	var body := Node3D.new()
	body.position = Vector3(0, 1.1, 0)
	root.add_child(body)
	var s := 1.0 if mk2 else 0.88
	var hull := M.paint(Color(0.16, 0.19, 0.23) if mk2 else Color(0.82, 0.82, 0.8), 0.32)
	var dark := M.paint(Color(0.06, 0.065, 0.075), 0.45)
	var acc := M.paint(Color(0.05, 0.5, 0.85) if mk2 else Color(0.9, 0.45, 0.05), 0.32)
	var ac := Color(0.2, 0.75, 1.0) if mk2 else Color(1.0, 0.5, 0.1)
	var steel := M.chrome()
	var b := Node3D.new()
	b.scale = Vector3.ONE * s
	body.add_child(b)
	M.turned(b, "bt_b", [[0.0, -0.2], [0.14, -0.19], [0.27, -0.12], [0.33, -0.02], [0.33, 0.03], [0.27, 0.13], [0.16, 0.2], [0.0, 0.22]], hull, Vector3.ZERO)
	M.ring(b, 0.332, 0.018, acc, Vector3.ZERO)
	_off(M.ring(b, 0.29, 0.01, M.emissive(ac, 2.0), Vector3(0, 0.1, 0)))
	# Kameraauge vorn
	M.cyl(b, 0.09, 0.11, 0.08, dark, Vector3(0, 0.02, 0.32), X90)
	_off(M.sphere(b, 0.062, M.emissive(ac, 2.0), Vector3(0, 0.02, 0.35), Vector3(1, 1, 0.5)))
	M.ring(b, 0.07, 0.014, steel, Vector3(0, 0.02, 0.365), X90)
	# vier Mantelrotoren an geschwungenen Auslegern
	for a in 4:
		var ang := a * PI * 0.5 + PI * 0.25
		var d := Vector3(cos(ang), 0, sin(ang))
		M.taper(b, [d * 0.26, d * 0.38 + Vector3(0, 0.05, 0), d * 0.5 + Vector3(0, 0.05, 0)], 0.034, [1.3, 0.9, 1.0], dark)
		var c := d * 0.62 + Vector3(0, 0.05, 0)
		M.turned(b, "bt_d", [[0.145, -0.045], [0.165, -0.05], [0.18, -0.02], [0.178, 0.035], [0.16, 0.05], [0.142, 0.04], [0.145, -0.045]], hull, c)
		M.cyl(b, 0.03, 0.035, 0.07, dark, c)
		for k in 3:
			M.rbox(b, Vector3(0.12, 0.006, 0.032), steel, c + Vector3(cos(k * TAU / 3 + a) * 0.08, 0.02, sin(k * TAU / 3 + a) * 0.08), 0.002, Vector3(0.3, -k * TAU / 3 - a, 0))
		_off(M.ring(b, 0.155, 0.008, M.emissive(Color(0.3, 0.8, 1.0), 1.8), c + Vector3(0, -0.048, 0)))
	# Sonar-Schüssel unten, Antenne oben
	M.turned(b, "bt_s", [[0.0, 0.0], [0.05, 0.0], [0.06, -0.06], [0.12, -0.1], [0.2, -0.17], [0.215, -0.17], [0.13, -0.075], [0.0, -0.05]].map(func(q): return [q[0], q[1]]), steel, Vector3(0, -0.17, 0))
	M.taper(b, [Vector3(0, 0.2, -0.06), Vector3(0, 0.4, -0.08), Vector3(0, 0.6, -0.12)], 0.012, [1.4, 0.9, 0.5], dark)
	var lm := M.emissive_unique(Color(1.0, 0.18, 0.08), 4.0)
	_off(M.sphere(b, 0.035, lm, Vector3(0, 0.62, -0.12)))
	return {"root": root, "body": body, "lamp": lm}

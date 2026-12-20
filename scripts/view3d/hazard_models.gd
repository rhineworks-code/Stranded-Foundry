extends RefCounted
## 3D-Modelle für Wrackteile, Alien-Nester und Kreaturen.

const M := preload("res://scripts/view3d/mat.gd")


## Rettungskapsel der AURORA, schräg in den Boden gerammt (2×2 Felder)
static func wreck(variant: int) -> Node3D:
	var r := Node3D.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = variant
	var hull := M.metal(Color(0.82, 0.83, 0.85), 0.35, 0.5)
	var dark := M.metal(Color(0.12, 0.12, 0.13), 0.3, 0.7)
	var scorch := M.paint(Color(0.08, 0.07, 0.06), 0.95)
	# Krater
	M.cyl(r, 1.05, 1.25, 0.06, M.paint(Color(0.22, 0.18, 0.14), 0.95), Vector3(0, 0.01, 0), Vector3.ZERO, 20)
	var pod := Node3D.new()
	pod.rotation = Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * TAU, 0.55)
	pod.position = Vector3(0, 0.35, 0)
	r.add_child(pod)
	M.cyl(pod, 0.42, 0.55, 1.3, hull, Vector3(0, 0, 0), Vector3.ZERO, 18)
	M.sphere(pod, 0.42, hull, Vector3(0, 0.65, 0), Vector3(1, 0.7, 1), true)
	M.cyl(pod, 0.58, 0.5, 0.25, dark, Vector3(0, -0.72, 0), Vector3.ZERO, 18)   # Hitzeschild
	M.cyl(pod, 0.565, 0.565, 0.4, scorch, Vector3(0, -0.4, 0), Vector3.ZERO, 18)
	# Fenster & Logo-Streifen
	M.box(pod, Vector3(0.05, 0.22, 0.3), M.glass(Color(0.2, 0.35, 0.5), 0.8), Vector3(0.47, 0.15, 0))
	M.box(pod, Vector3(0.02, 0.08, 0.5), M.paint(Color(0.15, 0.3, 0.75)), Vector3(0.5, -0.15, 0), Vector3(0, 0, 0.1))
	# offene Luke
	var hatch := Node3D.new()
	hatch.position = Vector3(0.35, 0.35, 0.25)
	hatch.rotation = Vector3(0, -0.9, 0)
	pod.add_child(hatch)
	M.box(hatch, Vector3(0.04, 0.4, 0.32), hull, Vector3(0, 0, 0.16))
	# Trümmer & Warnlicht
	for i in 5:
		var a := rng.randf() * TAU
		var d := rng.randf_range(0.7, 1.0)
		M.box(r, Vector3(rng.randf_range(0.1, 0.25), 0.03, rng.randf_range(0.08, 0.2)), hull if i % 2 == 0 else dark,
			Vector3(cos(a) * d, 0.03, sin(a) * d), Vector3(0, rng.randf() * TAU, 0))
	var lamp := M.emissive_unique(Color(1.0, 0.75, 0.2), 3.0)
	M.sphere(pod, 0.06, lamp, Vector3(0, 0.95, 0))
	r.set_meta("lamp", lamp)
	var sm := M.particles(r, Vector3(0.2, 0.4, 0), "smoke")
	sm.amount = 6
	r.set_meta("smoke", sm)
	return r


## Alien-Nest: organische Hügel mit leuchtenden Öffnungen (3×3 Felder)
static func nest(variant: int) -> Node3D:
	var r := Node3D.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = variant * 13 + 5
	var flesh := StandardMaterial3D.new()
	flesh.albedo_color = Color(0.32, 0.2, 0.28)
	flesh.roughness = 0.35
	flesh.clearcoat_enabled = true
	flesh.clearcoat_roughness = 0.2
	flesh.albedo_texture = M.tex("res://assets/tex3d/rock.png")
	flesh.uv1_triplanar = true
	var crust := M.paint(Color(0.18, 0.12, 0.15), 0.8)
	var glow := M.emissive_unique(Color(0.95, 0.35, 0.2), 1.6)
	# Schleimteppich
	M.cyl(r, 1.6, 1.7, 0.05, M.paint(Color(0.25, 0.14, 0.2), 0.2), Vector3(0, 0.02, 0), Vector3.ZERO, 24)
	for i in 6:
		var a := i * TAU / 6.0 + rng.randf_range(-0.3, 0.3)
		var d := 0.4 + rng.randf() * 0.7 if i > 0 else 0.0
		var p := Vector3(cos(a) * d, 0, sin(a) * d)
		var h := rng.randf_range(0.6, 1.3) * (1.5 if i == 0 else 1.0)
		var rad := rng.randf_range(0.35, 0.55)
		M.sphere(r, rad, flesh if i % 2 == 0 else crust, p + Vector3(0, h * 0.35, 0), Vector3(1, h, 1))
		M.sphere(r, rad * 0.35, glow, p + Vector3(0, h * 0.35 + h * rad * 0.85, 0), Vector3(1, 0.5, 1))
	# Stacheln
	for i in 10:
		var a := rng.randf() * TAU
		var d := rng.randf_range(0.8, 1.4)
		M.cyl(r, 0.0, 0.06, rng.randf_range(0.3, 0.7), crust, Vector3(cos(a) * d, 0.2, sin(a) * d),
			Vector3(rng.randf_range(-0.4, 0.4), 0, rng.randf_range(-0.4, 0.4)), 6)
	r.set_meta("glow", glow)
	var l := M.light(r, Vector3(0, 1.2, 0), Color(1.0, 0.4, 0.25), 4.0)
	l.light_energy = 0.8
	return r


## Kreatur: insektenartig, 6 Beine
static func creature(kind: String) -> Dictionary:
	var root := Node3D.new()
	var s := 0.55 if kind == "crawler" else 1.0
	var body := Node3D.new()
	body.scale = Vector3(s, s, s)
	root.add_child(body)
	var shell := StandardMaterial3D.new()
	shell.albedo_color = Color(0.35, 0.22, 0.3) if kind == "crawler" else Color(0.45, 0.18, 0.15)
	shell.roughness = 0.3
	shell.clearcoat_enabled = true
	shell.metallic_specular = 0.8
	var under := M.paint(Color(0.12, 0.08, 0.1), 0.6)
	var eye := M.emissive(Color(1.0, 0.5, 0.15), 3.0)
	M.sphere(body, 0.32, shell, Vector3(-0.2, 0.42, 0), Vector3(1.4, 0.8, 1.0))        # Hinterleib
	M.sphere(body, 0.22, shell, Vector3(0.22, 0.45, 0), Vector3(1.0, 0.85, 0.95))      # Brust
	M.sphere(body, 0.15, under, Vector3(0.45, 0.42, 0), Vector3(1.1, 0.9, 1.0))        # Kopf
	for z in [-0.07, 0.07]:
		M.sphere(body, 0.04, eye, Vector3(0.57, 0.47, z))
	# Mandibeln
	var jaws := []
	for z in [-1.0, 1.0]:
		var j := Node3D.new()
		j.position = Vector3(0.55, 0.38, 0.06 * z)
		body.add_child(j)
		M.box(j, Vector3(0.16, 0.03, 0.03), under, Vector3(0.08, 0, 0), Vector3(0, -0.4 * z, 0))
		jaws.append(j)
	# Rückenplatten
	for i in 3:
		M.box(body, Vector3(0.12, 0.05, 0.36), under, Vector3(-0.35 + i * 0.16, 0.66 - i * 0.02, 0), Vector3(0, 0, 0.15))
	var legs := []
	for i in 3:
		for side in [-1.0, 1.0]:
			var hip := Node3D.new()
			hip.position = Vector3(0.28 - i * 0.22, 0.42, 0.12 * side)
			body.add_child(hip)
			var upper := Node3D.new()
			upper.rotation = Vector3(-0.9 * side, (i - 1) * 0.45 * side, 0)
			hip.add_child(upper)
			M.cyl(upper, 0.025, 0.035, 0.38, under, Vector3(0, 0, 0.19 * side), Vector3(PI * 0.5, 0, 0), 5)
			var knee := Node3D.new()
			knee.position = Vector3(0, 0, 0.38 * side)
			knee.rotation = Vector3(1.6 * side, 0, 0)
			upper.add_child(knee)
			M.cyl(knee, 0.01, 0.025, 0.42, shell, Vector3(0, 0, 0.21 * side), Vector3(PI * 0.5, 0, 0), 5)
			legs.append([hip, i, side])
	return {"root": root, "body": body, "legs": legs, "jaws": jaws, "kind": kind}


static func update_creature(p: Dictionary, moving: bool, attacking: bool, t: float) -> void:
	var sp := 14.0 if p["kind"] == "crawler" else 9.0
	for l in p["legs"]:
		var hip: Node3D = l[0]
		var ph: float = t * sp + l[1] * 2.1 + (PI if l[2] > 0 else 0.0)
		hip.rotation.y = sin(ph) * 0.35 if moving else 0.0
		hip.rotation.x = maxf(0.0, cos(ph)) * 0.25 * l[2] if moving else 0.0
	var body: Node3D = p["body"]
	body.position.y = absf(sin(t * sp)) * 0.03 if moving else 0.0
	var jaw_a := sin(t * 18.0) * 0.4 if attacking else 0.1
	for j in p["jaws"]:
		j.rotation.y = jaw_a * (1.0 if j.position.z > 0 else -1.0)
	body.rotation.z = sin(t * 18.0) * 0.12 if attacking else 0.0

extends RefCounted
## „Neue Heimat“, dritter Satz: was den Planeten verändert – Acker, Baumschule, Klärwerk, Luftwerk, Wetterturm, Futterstelle.
## Vorderseite nach +X, 1 Einheit = 1 Kachel.

const M := preload("res://scripts/view3d/mat.gd")
const G := preload("res://scripts/view3d/meshgen.gd")
const SF := preload("res://scripts/view3d/scifi.gd")
const F := preload("res://scripts/view3d/f2100.gd")
const P4 := preload("res://scripts/view3d/pack4.gd")
const P5 := preload("res://scripts/view3d/pack5.gd")
const P8 := preload("res://scripts/view3d/pack8.gd")
const P9 := preload("res://scripts/view3d/pack9.gd")
const Echt := preload("res://scripts/view3d/echt.gd")
const X90 := P4.X90
const Z90 := P4.Z90

const TYPES := ["field", "nursery", "water_works", "air_works", "weather_tower", "feeder"]
const HOCH := {"field": 1.9, "nursery": 2.3, "water_works": 2.6, "air_works": 5.0, "weather_tower": 7.9, "feeder": 2.7}
const STREIFEN := 5
const S_X0 := -2.16                # hinterer Rand des ersten Saatstreifens
const S_B := 0.80                  # Breite eines Streifens
const VIOLETT := Color(0.46, 0.52, 1.0)


static func build(type: String, r: Node3D, p: Dictionary) -> void:
	match type:
		"field": acker(r, p)
		"nursery": baumschule(r, p)
		"water_works": klaerwerk(r, p)
		"air_works": luftwerk(r, p)
		"weather_tower": wetterturm(r, p)
		"feeder": futterstelle(r, p)
	p["status"] = M.at(r, HOCH[type])


static func erde() -> Material: return M.paint(Color(0.270, 0.180, 0.115), 0.97)
static func balken() -> Material: return M.paint(Color(0.30, 0.185, 0.105), 0.8)


## vier Einwürfe mit einem Stück Förderband, wie am Depot
static func einwuerfe(r: Node3D, p: Dictionary, m: Material, rand: Material, h := 0.60, tief := 0.40) -> void:
	p["einwurf"] = []
	for k in 4:
		var q := Node3D.new()
		q.rotation.y = k * PI * 0.5
		r.add_child(q)
		P4.sl(q, tief, h, 1.00, m, Vector3(1.40 - tief * 0.5, 0.16 + h * 0.5, 0), 0.06, 0.03)
		P4.off(M.rbox(q, Vector3(0.02, h - 0.04, 0.74), P4.black(), Vector3(1.396, h * 0.5, 0), 0.004))
		for i in 6:
			M.rbox(q, Vector3(0.016, h * 0.47, 0.100), P4.hose(), Vector3(1.412, h * 0.73, -0.30 + i * 0.12), 0.004)
		P4.sl(q, 0.10, 0.05, 1.04, rand, Vector3(1.38, 0.17 + h, 0), 0.02, 0.012)
		P5.band_ein(q, p)


# ---------------------------------------------------------------- Acker
## fünf Saatstreifen, darüber fährt eine Beregnungsbrücke auf zwei Schienen; vorn sammelt eine Rinne die Ernte
static func acker(r: Node3D, p: Dictionary) -> void:
	P4.platte(r, 4.94, 0.10, 4.94, M.concrete(), 0.05, 0.10, 0.02)
	# Einfassung aus Balken, Erde mit Furchen
	for s in [-1, 1]:
		P4.sl(r, 4.16, 0.17, 0.10, balken(), Vector3(-0.12, 0.135, s * 2.16), 0.02, 0.015)
	for x in [-2.20, 1.90]:
		P4.sl(r, 0.10, 0.17, 4.22, balken(), Vector3(x, 0.135, 0), 0.02, 0.015)
	M.rbox(r, Vector3(4.02, 0.10, 4.24), erde(), Vector3(-0.15, 0.13, 0), 0.01)
	M.add(r, G.cached("p10_furchen", func(): return _furchen()), erde(), Vector3(0, 0.175, 0), Vector3.ZERO, false)
	p["halme"] = []
	p["korn"] = []
	for i in STREIFEN:
		var m := ShaderMaterial.new()
		m.shader = preload("res://scripts/view3d/acker.gdshader")
		m.set_shader_parameter("wuchs", 0.25 + 0.18 * i)
		var mi := M.add(r, G.cached("p10_halme%d" % i, func(): return _halme(i)), m, Vector3(0, 0.18, 0))
		mi.set_meta("nowear", true)
		p["halme"].append(m)
		p["korn"].append(mi)
	# Schienen und Brücke
	for s in [-1, 1]:
		M.rbox(r, Vector3(4.10, 0.05, 0.05), P4.steel(), Vector3(-0.15, 0.245, s * 2.30), 0.008)
		for i in 6:
			P4.sl(r, 0.14, 0.12, 0.14, P4.dk(), Vector3(-2.10 + i * 0.78, 0.16, s * 2.30), 0.02, 0.01)
	var br := Node3D.new()
	r.add_child(br)
	p["bruecke"] = br
	for s in [-1, 1]:
		P4.sl(br, 0.52, 0.17, 0.15, P4.yel(), Vector3(0, 0.36, s * 2.30), 0.05, 0.03)
		for x in [-0.17, 0.17]:
			P4.cy(br, 0.062, 0.062, 0.05, P4.hose(), Vector3(x, 0.315, s * 2.30), X90)
		M.tube(br, [Vector3(-0.16, 0.42, s * 2.30), Vector3(-0.05, 1.18, s * 2.24)], 0.022, P4.light_hull())
		M.tube(br, [Vector3(0.16, 0.42, s * 2.30), Vector3(0.05, 1.18, s * 2.24)], 0.022, P4.light_hull())
	for x in [-0.05, 0.05]:
		M.tube(br, [Vector3(x, 1.20, -2.28), Vector3(x, 1.20, 2.28)], 0.020, P4.light_hull())
	M.tube(br, [Vector3(0, 1.31, -2.24), Vector3(0, 1.31, 2.24)], 0.018, P4.light_hull())
	for i in 12:
		var z := -2.2 + i * 0.4
		M.tube(br, [Vector3(0, 1.31, z - 0.18), Vector3(0.05, 1.20, z), Vector3(0, 1.31, z + 0.18)], 0.008, P4.steel())
	M.tube(br, [Vector3(0, 1.13, -2.10), Vector3(0, 1.13, 2.10)], 0.018, P8.blau())
	for i in 9:
		var z := -1.92 + i * 0.48
		M.tube(br, [Vector3(0, 1.13, z), Vector3(0, 0.98, z)], 0.008, P4.hose())
		P4.cy(br, 0.012, 0.026, 0.04, P4.brass(), Vector3(0, 0.96, z))
	P4.sl(br, 0.22, 0.17, 0.30, P8.weiss(), Vector3(0, 1.37, 1.35), 0.04, 0.025)
	var la := M.emissive_unique(P4.CYAN, 1.2)
	P4.off(M.rbox(br, Vector3(0.225, 0.022, 0.18), la, Vector3(0, 1.40, 1.35), 0.004))
	p["lampen"] = la
	var regen := CPUParticles3D.new()
	regen.amount = 46
	regen.lifetime = 0.62
	regen.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	regen.emission_box_extents = Vector3(0.02, 0.0, 1.95)
	regen.position = Vector3(0, 0.94, 0)
	regen.direction = Vector3.DOWN
	regen.spread = 24.0
	regen.initial_velocity_min = 0.5
	regen.initial_velocity_max = 0.9
	regen.gravity = Vector3(0, -2.6, 0)
	var tq := QuadMesh.new()
	tq.size = Vector2(0.012, 0.10)
	regen.mesh = tq
	var tm := StandardMaterial3D.new()
	tm.albedo_color = Color(0.80, 0.90, 0.96, 0.42)
	tm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tm.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	regen.material_override = tm
	regen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	regen.emitting = false
	br.add_child(regen)
	p["regen"] = regen
	# Sammelrinne und Ausgabe vorn
	P4.sl(r, 0.30, 0.22, 3.9, P4.hull(), Vector3(2.10, 0.23, 0), 0.04, 0.02)
	M.rbox(r, Vector3(0.20, 0.03, 3.7), P4.black(), Vector3(2.10, 0.335, 0), 0.004)
	P4.sl(r, 0.46, 0.52, 1.06, P8.weiss(), Vector3(2.05, 0.40, 0), 0.07, 0.035)
	P4.sl(r, 0.47, 0.06, 1.08, M.paint(Color(0.30, 0.52, 0.16), 0.45), Vector3(2.05, 0.60, 0), 0.07, 0.015)
	SF.display(r, Vector3(2.285, 0.52, 0.0), PI * 0.5, 0.30, 0.12)
	P4.sl(r, 0.26, 0.52, 0.40, P4.dk(), Vector3(2.18, 0.38, -1.75), 0.05, 0.03)
	P4.gauge(r, Vector3(2.32, 0.50, -1.75), PI * 0.5, 0.05)
	M.tube(r, [Vector3(2.18, 0.60, -1.75), Vector3(2.18, 0.78, -1.75), Vector3(2.18, 0.78, -2.30), Vector3(1.70, 0.28, -2.30)], 0.024, P8.blau(), 0.06)


static func _furchen() -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var ix := PackedInt32Array()
	var rn := RandomNumberGenerator.new()
	rn.seed = 4
	var nx := 97
	var nz := 22
	for j in nz:
		for i in nx:
			var x := -2.14 + 3.98 * i / (nx - 1.0)
			var y := 0.022 * cos(x * TAU / 0.16) + rn.randf_range(-0.008, 0.008)
			v.append(Vector3(x, y, -2.10 + 4.20 * j / (nz - 1.0)))
			n.append(Vector3(0.022 * TAU / 0.16 * sin(x * TAU / 0.16), 1, rn.randf_range(-0.15, 0.15)).normalized())
			uv.append(Vector2(x, float(j)))
	for j in nz - 1:
		for i in nx - 1:
			var a := j * nx + i
			ix.append_array([a, a + 1, a + nx, a + 1, a + nx + 1, a + nx])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


## Halme eines Streifens: schmale gebogene Blätter und oben eine Ähre
static func _halme(streifen: int) -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var f := PackedVector2Array()
	var ix := PackedInt32Array()
	var rn := RandomNumberGenerator.new()
	rn.seed = 90 + streifen
	var x0 := S_X0 + streifen * S_B
	for zeile in 5:
		for k in 100:
			var fx := x0 + 0.08 + zeile * 0.16 + rn.randf_range(-0.025, 0.025)
			var fz := -2.06 + 4.12 * (k + rn.randf()) / 100.0
			var h := rn.randf_range(0.46, 0.60)
			var zu := rn.randf()
			for q in 2:
				var w := rn.randf() * TAU
				var d := Vector3(cos(w), 0, sin(w))
				var quer := Vector3(-d.z, 0, d.x) * 0.0105
				var bieg := rn.randf_range(0.03, 0.09)
				var b0 := v.size()
				var hh := h * (1.0 if q == 0 else rn.randf_range(0.55, 0.8))
				for s in 3:
					var t := s / 2.0
					var o := Vector3(fx, hh * t, fz) + d * bieg * t * t
					var br := 1.0 - 0.75 * t
					for e in [-1.0, 1.0]:
						v.append(o + quer * e * br)
						n.append((d * 0.6 + Vector3.UP * 0.5).normalized())
						c.append(Color(zu, t, 0.0))
						f.append(Vector2(fx, fz))
				ix.append_array([b0, b0 + 1, b0 + 2, b0 + 1, b0 + 3, b0 + 2, b0 + 2, b0 + 3, b0 + 4, b0 + 3, b0 + 5, b0 + 4])
				if q == 0:
					# Ähre: zwei gekreuzte Rauten
					var o := Vector3(fx, hh, fz) + d * bieg
					for a in 2:
						var qu := (quer if a == 0 else d * 0.0105) * 1.25
						var e0 := v.size()
						for u in [Vector3.ZERO, qu + Vector3(0, 0.045, 0), -qu + Vector3(0, 0.045, 0), Vector3(0, 0.120, 0) + d * 0.03]:
							v.append(o + u - Vector3(0, 0.03, 0))
							n.append((d * 0.5 + Vector3.UP * 0.6).normalized())
							c.append(Color(zu, 1.0, 1.0))
							f.append(Vector2(o.x, o.z))
						ix.append_array([e0, e0 + 1, e0 + 2, e0 + 1, e0 + 3, e0 + 2])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_TEX_UV2] = f
	arr[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.set_meta("stufen", true)
	return m


# ---------------------------------------------------------------- Baumschule
static func baumschule(r: Node3D, p: Dictionary) -> void:
	P4.base(r, 2.94, 2.94, 0.12)
	var gr := M.paint(Color(0.20, 0.46, 0.20), 0.42)
	P4.sl(r, 2.06, 0.46, 2.06, P8.weiss(), Vector3(0, 0.36, 0), 0.10, 0.03)
	P4.sl(r, 2.12, 0.07, 2.12, gr, Vector3(0, 0.55, 0), 0.11, 0.02)
	M.rbox(r, Vector3(1.94, 0.05, 1.94), erde(), Vector3(0, 0.585, 0), 0.01)
	einwuerfe(r, p, P4.dk(), gr, 0.42, 0.42)
	# Setzlinge: echte Bäume in klein, in drei Reihen
	for a in [["oliv", 0], ["weide", 1], ["tanne", 2]]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = Echt.klein(a[0])
		mm.instance_count = 4
		var hoch: float = maxf(0.5, mm.mesh.get_aabb().size.y)
		for i in 4:
			var s := (0.44 + 0.10 * ((i * 7 + int(a[1])) % 3)) / hoch
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, i * 1.9 + int(a[1])).scaled(Vector3.ONE * s), Vector3(-0.72 + i * 0.48, 0.61, (int(a[1]) - 1) * 0.60)))
			mm.set_instance_color(i, Color(1, 1, 1))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.custom_aabb = AABB(Vector3(-1.4, 0.4, -1.4), Vector3(2.8, 1.8, 2.8))
		r.add_child(mi)
	for i in 4:
		for z in [-0.60, 0.0, 0.60]:
			P4.cy(r, 0.085, 0.065, 0.10, M.paint(Color(0.42, 0.19, 0.10), 0.8), Vector3(-0.72 + i * 0.48, 0.62, z))
	# Gerüst mit Schattengewebe und Pflanzenlampen
	for x in [-0.98, 0.98]:
		for z in [-0.98, 0.98]:
			M.tube(r, [Vector3(x, 0.55, z), Vector3(x, 1.86, z)], 0.024, P4.light_hull())
	for z in [-0.98, 0.98]:
		M.tube(r, [Vector3(-0.98, 1.86, z), Vector3(0.98, 1.86, z)], 0.024, P4.light_hull())
	for i in 5:
		var x := -0.98 + i * 0.49
		M.tube(r, [Vector3(x, 1.86, -0.98), Vector3(x, 2.02, -0.5), Vector3(x, 2.07, 0), Vector3(x, 2.02, 0.5), Vector3(x, 1.86, 0.98)], 0.016, P4.light_hull(), 0.2)
	var la := M.emissive_unique(Color(1.0, 0.62, 0.86), 0.0)
	p["lampen"] = la
	for z in [-0.52, 0.52]:
		P4.sl(r, 1.80, 0.04, 0.09, P4.dk(), Vector3(0, 1.80, z), 0.02, 0.01)
		P4.off(M.rbox(r, Vector3(1.70, 0.012, 0.055), la, Vector3(0, 1.775, z), 0.004))
	p["light"] = M.light(r, Vector3(0, 1.5, 0), Color(1.0, 0.64, 0.86), 4.0)
	# Pflanzdrohne auf ihrem Landeteller
	P4.cy(r, 0.20, 0.22, 0.05, P4.dk(), Vector3(-1.18, 0.16, -1.18))
	M.turned(r, "p10_btank", [[0.0, 0.0], [0.15, 0.0], [0.17, 0.03], [0.17, 0.62], [0.13, 0.68], [0.0, 0.70]], P8.blau(), Vector3(1.20, 0.12, -1.20))
	var d := Node3D.new()
	d.position = Vector3(-1.18, 0.27, -1.18)
	r.add_child(d)
	p["drohne"] = d
	P4.sl(d, 0.22, 0.08, 0.16, P8.weiss(), Vector3.ZERO, 0.05, 0.03)
	P4.off(M.rbox(d, Vector3(0.012, 0.02, 0.08), M.emissive(Color(0.45, 1.0, 0.45), 2.0), Vector3(0.112, 0, 0), 0.003))
	p["rotoren"] = []
	for x in [-0.13, 0.13]:
		for z in [-0.12, 0.12]:
			M.tube(d, [Vector3(x * 0.5, 0.02, z * 0.5), Vector3(x, 0.05, z)], 0.008, P4.dk())
			var ro := Node3D.new()
			ro.position = Vector3(x, 0.065, z)
			d.add_child(ro)
			M.rbox(ro, Vector3(0.15, 0.004, 0.016), P4.black(), Vector3.ZERO, 0.001)
			p["rotoren"].append(ro)


# ---------------------------------------------------------------- Klärwerk
static func wasser(k: float) -> Color:
	return Color(0.16, 0.13, 0.055).lerp(Color(0.03, 0.30, 0.42), k)


static func klaerwerk(r: Node3D, p: Dictionary) -> void:
	P4.base(r, 2.94, 2.94, 0.12)
	einwuerfe(r, p, P4.hull(), P8.blau(), 0.46, 0.36)
	# rundes Becken mit Überlaufrinne
	var c := Vector3(0.0, 0.12, 0.0)
	M.turned(r, "p10_becken", [[0.0, 0.0], [1.06, 0.0], [1.10, 0.04], [1.10, 0.78], [1.06, 0.82], [0.98, 0.82], [0.95, 0.78], [0.95, 0.44], [0.0, 0.40]], P8.weiss(), c)
	M.ring(r, 1.105, 0.026, P8.blau(), c + Vector3(0, 0.58, 0))
	M.ring(r, 0.84, 0.016, P4.steel(), c + Vector3(0, 0.70, 0))
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.03, 0.30, 0.42)
	wm.roughness = 0.06
	wm.metallic_specular = 0.8
	p["wasser"] = wm
	P4.off(P4.cy(r, 0.955, 0.955, 0.02, wm, c + Vector3(0, 0.67, 0)))
	# Mittelsäule und umlaufende Räumerbrücke
	M.turned(r, "p10_saeule", [[0.0, 0.0], [0.17, 0.0], [0.15, 0.20], [0.13, 0.66], [0.20, 0.72], [0.20, 0.86], [0.10, 0.94], [0.0, 0.95]], P4.hull(), c + Vector3(0, 0.40, 0))
	var br := Node3D.new()
	br.position = c + Vector3(0, 0.98, 0)
	r.add_child(br)
	p["arm"] = br
	P4.sl(br, 1.08, 0.04, 0.24, P4.dk(), Vector3(0.52, 0, 0), 0.03, 0.01)
	SF.railing(br, Vector3(0.10, 0.02, 0.11), Vector3(1.02, 0.02, 0.11), 0.24)
	SF.railing(br, Vector3(0.10, 0.02, -0.11), Vector3(1.02, 0.02, -0.11), 0.24)
	P4.cy(br, 0.05, 0.05, 0.06, P4.hose(), Vector3(1.03, -0.09, 0), X90)
	for i in 4:
		M.rbox(br, Vector3(0.012, 0.26, 0.03), P4.steel(), Vector3(0.28 + i * 0.20, -0.14, 0), 0.003)
		M.rbox(br, Vector3(0.15, 0.10, 0.012), P8.blau(), Vector3(0.28 + i * 0.20, -0.30, 0), 0.003, Vector3(0, 0.5, 0))
	# Filterturm hinten links, Rohre, Schaltschrank
	for e in [[-1.12, -1.12, 1.62], [-1.12, 1.12, 1.26]]:
		var q := Vector3(e[0], 0.12, e[1])
		var h: float = e[2]
		M.turned(r, "p10_filter%.2f" % h, [[0.0, 0.0], [0.24, 0.0], [0.26, 0.04], [0.26, 0.20], [0.23, 0.24], [0.23, h - 0.22], [0.26, h - 0.18], [0.24, h - 0.06], [0.12, h], [0.0, h]], P8.weiss(), q)
		P4.off(P4.cy(r, 0.236, 0.236, 0.40, M.emissive(Color(0.20, 0.62, 0.95), 0.7), q + Vector3(0, h * 0.52, 0)))
		for k in 5:
			var a := k * TAU / 5.0
			M.rbox(r, Vector3(0.03, 0.46, 0.03), P4.dk(), q + Vector3(cos(a) * 0.238, h * 0.52, sin(a) * 0.238), 0.006)
		M.tube(r, [q + Vector3(0, h, 0), q + Vector3(0, h + 0.14, 0), q + Vector3(0.62, h + 0.14, -signf(e[1]) * 0.62), Vector3(-0.42, 0.86, signf(e[1]) * 0.42)], 0.040, P4.steel(), 0.12)
	P4.sl(r, 0.30, 0.70, 0.30, P4.dk(), Vector3(1.18, 0.47, 1.18), 0.05, 0.03)
	SF.display(r, Vector3(1.335, 0.62, 1.18), PI * 0.5, 0.22, 0.16)
	P4.sl(r, 0.34, 0.34, 0.34, P4.yel(), Vector3(1.16, 0.30, -1.16), 0.06, 0.04)
	P4.gauge(r, Vector3(1.335, 0.32, -1.16), PI * 0.5, 0.07)
	var gm := M.emissive_unique(Color(0.30, 0.80, 1.0), 1.0)
	P4.off(P4.cy(r, 0.045, 0.045, 0.09, gm, Vector3(1.18, 0.87, 1.18)))
	p["glow_mat"] = gm
	p["light"] = M.light(r, Vector3(0, 1.6, 0), Color(0.6, 0.88, 1.0), 4.0)


# ---------------------------------------------------------------- Luftwerk
static func luftwerk(r: Node3D, p: Dictionary) -> void:
	P4.base(r, 2.94, 2.94, 0.14)
	var tk := M.paint(Color(0.24, 0.62, 0.66), 0.38)
	P4.sl(r, 2.20, 0.74, 2.20, P8.weiss(), Vector3(0, 0.51, 0), 0.26, 0.05)
	P4.sl(r, 2.26, 0.08, 2.26, tk, Vector3(0, 0.90, 0), 0.27, 0.03)
	einwuerfe(r, p, P4.dk(), tk, 0.56, 0.36)
	# Säule, die nach oben schmaler wird; auf vier Seiten Ansaugkörbe mit Lüftern
	M.turned(r, "p10_luft", [[0.0, 0.0], [0.86, 0.0], [0.88, 0.05], [0.80, 0.30], [0.66, 0.70], [0.56, 1.30], [0.52, 2.10], [0.56, 2.70], [0.66, 3.05], [0.66, 3.16], [0.58, 3.20], [0.46, 3.05], [0.0, 2.9]], P8.weiss(), Vector3(0, 0.94, 0))
	for y in [2.02, 3.26]:
		M.ring(r, 0.555 if y < 3.0 else 0.545, 0.030, tk, Vector3(0, y, 0))
	p["luefter"] = []
	for k in 4:
		var q := Node3D.new()
		q.rotation.y = k * PI * 0.5 + PI * 0.25
		r.add_child(q)
		# Ansaugtrichter schräg an der Säule
		M.turned(q, "p10_trichter", [[0.30, 0.0], [0.40, 0.02], [0.44, 0.10], [0.44, 0.30], [0.40, 0.34], [0.36, 0.30], [0.34, 0.10], [0.30, 0.06]], P4.hull(), Vector3(0.68, 1.62, 0), Vector3(0, 0, -PI * 0.5 + 0.25))
		var n := Node3D.new()
		n.position = Vector3(0.88, 1.67, 0)
		n.rotation.z = -PI * 0.5 + 0.25
		q.add_child(n)
		for i in 6:
			M.rbox(n, Vector3(0.30, 0.012, 0.075), P4.dk(), Vector3(cos(i * TAU / 6.0), 0, -sin(i * TAU / 6.0)) * 0.17, 0.004, Vector3(0.5, i * TAU / 6.0, 0))
		P4.cy(n, 0.06, 0.06, 0.06, tk, Vector3.ZERO)
		p["luefter"].append(n)
		P4.sl(q, 0.70, 0.30, 0.16, P4.hull(), Vector3(0.62, 1.12, 0), 0.05, 0.03, Vector3(0, 0, 0.5))
	# Glasröhren, in denen das Wasser gespalten wird
	var gm := M.emissive_unique(Color(0.42, 0.95, 1.0), 1.4)
	p["glow_mat"] = gm
	for k in 4:
		var a := k * PI * 0.5
		var o := Vector3(cos(a) * 0.70, 2.72, sin(a) * 0.70)
		P4.off(P4.cy(r, 0.062, 0.062, 1.10, gm, o))
		P4.off(P4.cy(r, 0.095, 0.095, 1.14, M.glass(Color(0.70, 0.95, 1.0), 0.20), o))
		for y in [-0.60, 0.60]:
			P4.cy(r, 0.12, 0.12, 0.10, P4.steel(), o + Vector3(0, y, 0))
		M.tube(r, [o + Vector3(0, -0.62, 0), o + Vector3(0, -0.90, 0), Vector3(cos(a) * 0.50, 1.62, sin(a) * 0.50)], 0.030, P4.steel(), 0.08)
		M.tube(r, [o + Vector3(0, 0.62, 0), o + Vector3(0, 0.80, 0), Vector3(cos(a) * 0.55, 3.62, sin(a) * 0.55)], 0.030, P4.steel(), 0.08)
	# Krone mit Leitblechen und Wartungsring
	for k in 12:
		var a := k * TAU / 12.0
		M.rbox(r, Vector3(0.04, 0.34, 0.012), tk, Vector3(cos(a) * 0.62, 4.24, sin(a) * 0.62), 0.004, Vector3(0, -a, 0))
	M.ring(r, 0.62, 0.022, P8.weiss(), Vector3(0, 4.42, 0))
	P4.off(M.ring(r, 0.665, 0.014, gm, Vector3(0, 4.05, 0)))
	p["steam"] = M.particles(r, Vector3(0, 4.35, 0), "steam")
	SF.display(r, Vector3(1.115, 0.62, 0.78), PI * 0.5, 0.34, 0.20)
	P4.gauge(r, Vector3(1.115, 0.62, -0.78), PI * 0.5, 0.07)
	p["light"] = M.light(r, Vector3(0, 2.8, 1.1), Color(0.6, 0.96, 1.0), 5.0)


# ---------------------------------------------------------------- Wetterturm
static func wetterturm(r: Node3D, p: Dictionary) -> void:
	P4.base(r, 2.94, 2.94, 0.14)
	var bl := M.paint(Color(0.20, 0.24, 0.58), 0.36)
	P4.sl(r, 1.70, 0.62, 1.70, P8.weiss(), Vector3(0, 0.45, 0), 0.40, 0.05)
	P4.sl(r, 1.76, 0.08, 1.76, bl, Vector3(0, 0.78, 0), 0.41, 0.03)
	# drei Strebepfeiler, dazwischen Kondensatoren
	for k in 3:
		var a := k * TAU / 3.0 + PI
		var d := Vector3(cos(a), 0, sin(a))
		M.taper(r, [d * 1.20 + Vector3(0, 0.14, 0), d * 0.86 + Vector3(0, 0.95, 0), d * 0.34 + Vector3(0, 2.50, 0), d * 0.16 + Vector3(0, 4.20, 0)], 0.12, [1.2, 1.0, 0.7, 0.45], P8.weiss())
		P4.sl(r, 0.34, 0.10, 0.34, P4.dk(), d * 1.20 + Vector3(0, 0.18, 0), 0.05, 0.02, Vector3(0, -a, 0))
	var gm := M.emissive_unique(VIOLETT, 1.4)
	p["glow_mat"] = gm
	for k in 3:
		var a := k * TAU / 3.0
		var o := Vector3(cos(a) * 1.05, 0.14, sin(a) * 1.05)
		P4.cy(r, 0.21, 0.23, 0.52, P4.hull(), o + Vector3(0, 0.26, 0))
		for y in [0.62, 0.74, 0.86]:
			P4.cy(r, 0.15, 0.15, 0.05, M.paint(Color(0.52, 0.22, 0.12), 0.35), o + Vector3(0, y, 0))
		P4.off(P4.cy(r, 0.10, 0.10, 0.40, gm, o + Vector3(0, 0.74, 0)))
		P4.cy(r, 0.09, 0.09, 0.08, P4.steel(), o + Vector3(0, 0.98, 0))
		M.tube(r, [o + Vector3(0, 1.0, 0), o + Vector3(0, 1.20, 0), Vector3(cos(a) * 0.30, 1.55, sin(a) * 0.30)], 0.026, P4.copper(), 0.1)
	# Mast
	M.turned(r, "p10_mast", [[0.0, 0.0], [0.30, 0.0], [0.27, 0.6], [0.17, 2.6], [0.11, 5.2], [0.0, 5.2]], P4.light_hull(), Vector3(0, 0.80, 0))
	for y in [2.35, 3.55, 4.75]:
		P4.cy(r, 0.26 - 0.022 * y, 0.28 - 0.022 * y, 0.10, P4.dk(), Vector3(0, y, 0))
	# drei schwebende Ringe, deren Licht nach oben läuft
	p["ringe"] = []
	p["licht_ringe"] = []
	for i in 3:
		var n := Node3D.new()
		n.position = Vector3(0, 2.95 + i * 1.20, 0)
		r.add_child(n)
		p["ringe"].append(n)
		var rad := 0.95 - 0.20 * i
		M.ring(n, rad, 0.050, P8.weiss(), Vector3.ZERO)
		var m := M.emissive_unique(VIOLETT, 1.0)
		p["licht_ringe"].append(m)
		P4.off(M.ring(n, rad - 0.045, 0.020, m, Vector3.ZERO))
		for k in 3:
			var a := k * TAU / 3.0
			M.tube(n, [Vector3(cos(a) * 0.12, 0, sin(a) * 0.12), Vector3(cos(a) * rad, 0, sin(a) * rad)], 0.016, P4.steel())
			P4.sl(n, 0.16, 0.14, 0.16, bl, Vector3(cos(a) * rad, 0, sin(a) * rad), 0.04, 0.025, Vector3(0, -a, 0))
	# Spitze: Kugel im Käfig
	var kg := M.emissive_unique(Color(0.72, 0.78, 1.0), 2.0)
	p["kugel"] = kg
	P4.off(M.sphere(r, 0.20, kg, Vector3(0, 6.42, 0)))
	for k in 6:
		var a := k * TAU / 6.0
		M.tube(r, [Vector3(0, 6.02, 0), Vector3(cos(a) * 0.30, 6.24, sin(a) * 0.30), Vector3(cos(a) * 0.30, 6.60, sin(a) * 0.30), Vector3(0, 6.84, 0)], 0.012, P4.steel(), 0.12)
	M.tube(r, [Vector3(0, 6.82, 0), Vector3(0, 7.30, 0)], 0.012, P4.steel())
	P4.console(r, Vector3(1.10, 0.14, 0.95), PI * 0.5, 0.8)
	p["light"] = M.light(r, Vector3(0, 6.4, 0), VIOLETT.lerp(Color.WHITE, 0.4), 9.0)


# ---------------------------------------------------------------- Futterstelle
static func futterstelle(r: Node3D, p: Dictionary) -> void:
	P4.platte(r, 2.90, 0.10, 2.90, M.concrete(), 0.05, 0.14, 0.03)
	var hz := balken()
	var hell := M.paint(Color(0.46, 0.31, 0.18), 0.8)
	p["einwurf"] = []
	for k in 4:
		var q := Node3D.new()
		q.rotation.y = k * PI * 0.5
		r.add_child(q)
		P5.band_ein(q, p)
		# hölzerner Trichter hinter jedem Band
		P4.sl(q, 0.34, 0.34, 0.92, hell, Vector3(1.12, 0.30, 0), 0.03, 0.02)
		P4.off(M.rbox(q, Vector3(0.02, 0.24, 0.66), P4.black(), Vector3(1.292, 0.26, 0), 0.004))
		P4.sl(q, 0.40, 0.05, 1.00, hz, Vector3(1.12, 0.49, 0), 0.02, 0.012)
	# Trog in der Mitte
	for s in [-1, 1]:
		P4.sl(r, 1.70, 0.34, 0.07, hell, Vector3(0, 0.44, s * 0.52), 0.02, 0.015, Vector3(s * 0.28, 0, 0))
		P4.sl(r, 0.07, 0.36, 1.10, hell, Vector3(s * 0.85, 0.44, 0), 0.02, 0.015)
	M.rbox(r, Vector3(1.66, 0.05, 0.86), hz, Vector3(0, 0.29, 0), 0.01)
	var fu := Node3D.new()
	fu.position = Vector3(0, 0.33, 0)
	r.add_child(fu)
	p["futter"] = fu
	P4.streu(fu, "p10_futter", Vector3(0, 0.05, 0), Vector3(0.78, 0.17, 0.42), 110, 0.055, [Color(0.86, 0.30, 0.08), Color(0.24, 0.46, 0.12), Color(0.78, 0.62, 0.22), Color(0.62, 0.14, 0.12)], 12)
	# vier Rundholzstützen mit Satteldach
	for x in [-1.12, 1.12]:
		for z in [-1.12, 1.12]:
			M.taper(r, [Vector3(x, 0.08, z), Vector3(x * 0.99, 1.0, z * 0.99), Vector3(x * 0.97, 1.92, z * 0.97)], 0.065, [1.15, 1.0, 0.9], hz)
			M.tube(r, [Vector3(x * 0.98, 1.50, z * 0.98), Vector3(x * 0.60, 1.86, z * 0.97)], 0.030, hz)
	for z in [-1.09, 1.09]:
		M.tube(r, [Vector3(-1.34, 1.93, z), Vector3(1.34, 1.93, z)], 0.055, hz)
	M.tube(r, [Vector3(-1.40, 2.52, 0), Vector3(1.40, 2.52, 0)], 0.050, hz)
	for x in [-1.18, 0.0, 1.18]:
		for s in [-1, 1]:
			M.tube(r, [Vector3(x, 2.50, 0), Vector3(x, 1.84, s * 1.34)], 0.036, hz)
	for s in [-1, 1]:
		for i in 7:
			var t := (i + 0.5) / 7.0
			P4.sl(r, 2.84, 0.030, 0.235, hell if i % 2 == 0 else M.paint(Color(0.40, 0.265, 0.15), 0.8), Vector3(0, lerpf(2.575, 1.90, t) + (0.006 if i % 2 == 0 else 0.0), s * lerpf(0.06, 1.40, t)), 0.01, 0.008, Vector3(s * atan2(0.675, 1.34), 0, 0))
	# Heuraufe und Wasserschale
	for i in 9:
		M.tube(r, [Vector3(-0.72 + i * 0.18, 0.98, 0.16), Vector3(-0.72 + i * 0.18, 1.42, 0.34)], 0.012, hz)
		M.tube(r, [Vector3(-0.72 + i * 0.18, 0.98, -0.16), Vector3(-0.72 + i * 0.18, 1.42, -0.34)], 0.012, hz)
	P4.streu(r, "p10_heu", Vector3(0, 1.26, 0), Vector3(0.74, 0.28, 0.24), 120, 0.07, [Color(0.62, 0.52, 0.22), Color(0.50, 0.46, 0.18), Color(0.72, 0.60, 0.30)], 9)
	for x in [-0.86, 0.86]:
		M.tube(r, [Vector3(x, 1.20, 0), Vector3(x, 2.50, 0)], 0.022, hz)
	P4.cy(r, 0.24, 0.20, 0.12, M.stone(), Vector3(1.12, 0.16, 1.12) * Vector3(0.62, 1, 1.0))
	P4.off(P4.cy(r, 0.20, 0.20, 0.01, M.paint(Color(0.05, 0.22, 0.30), 0.08), Vector3(0.69, 0.222, 1.12)))
	# Laterne
	var la := M.emissive_unique(Color(1.0, 0.72, 0.36), 0.0)
	p["lampen"] = la
	P4.off(M.sphere(r, 0.055, la, Vector3(0, 2.16, 0)))
	M.tube(r, [Vector3(0, 2.50, 0), Vector3(0, 2.21, 0)], 0.008, P4.dk())
	p["light"] = M.light(r, Vector3(0, 2.0, 0), Color(1.0, 0.74, 0.42), 4.5)


# ---------------------------------------------------------------- Bewegung
static func update(p: Dictionary, b, dt: float, night: float) -> void:
	var an: float = 1.0 if b.working else 0.0
	var strom: float = 1.0 if b.power_sat > 0.3 else 0.0
	p["lauf"] = move_toward(float(p.get("lauf", 0.0)), an, dt * 0.7)
	var l: float = p["lauf"]
	var t := Time.get_ticks_msec() * 0.001 + float(b.pos.x * 7 + b.pos.y * 3)
	match b.type:
		"field":
			var k: float = b.progress
			if k < float(p.get("alt", 0.0)) - 0.3:
				p["n"] = int(p.get("n", 0)) + 1
			p["alt"] = k
			var dran: int = int(p.get("n", 0)) % STREIFEN           # dieser Streifen ist als Nächstes reif
			for i in STREIFEN:
				var w := fposmod(float(int(p.get("n", 0)) - i - 1) + k, float(STREIFEN)) / STREIFEN
				var m: ShaderMaterial = p["halme"][i]
				var alt: float = p.get("w%d" % i, -1.0)
				if absf(alt - w) > 0.004:
					p["w%d" % i] = w
					m.set_shader_parameter("wuchs", w)
			# die Brücke fährt langsam übers Feld und steht zur Ernte über dem reifen Streifen
			var reif := S_X0 + (dran + 0.5) * S_B
			var ziel: float = reif if k > 0.82 else -0.15 + sin(t * 0.16) * 1.75
			var br: Node3D = p["bruecke"]
			br.position.x = move_toward(br.position.x, ziel, dt * 0.55 * l)
			p["regen"].emitting = l > 0.5 and k < 0.80
			p["lampen"].emission_energy_multiplier = strom * (0.8 + 1.4 * night)
		"nursery":
			p["lampen"].emission_energy_multiplier = strom * (1.0 + 1.6 * night)
			p["light"].light_energy = strom * (0.15 + 1.4 * night)
			var k: float = clampf(b.zeit / float(b.ART["nursery"]["dauer"]), 0.0, 1.0)
			var d: Node3D = p["drohne"]
			var heim := Vector3(-1.18, 0.27, -1.18)
			# kurz vor dem Setzen holt die Drohne einen Setzling
			var h := smoothstep(0.55, 0.70, k) * (1.0 - smoothstep(0.93, 1.0, k)) * l
			d.position = heim.lerp(Vector3(sin(t * 0.9) * 0.55, 1.36 + sin(t * 2.3) * 0.03, cos(t * 0.7) * 0.45), h)
			d.rotation.y = t * 0.4 * minf(1.0, h * 4.0)
			for ro in p["rotoren"]:
				ro.rotation.y += dt * 40.0 * minf(1.0, h * 6.0)
		"water_works":
			p["arm"].rotation.y += dt * 0.35 * l
			var q: float = b.world.heimat.werte["wasser"] if b.world.heimat != null else 1.0
			p["wasser"].albedo_color = wasser(0.25 + 0.75 * q)
			p["glow_mat"].emission_energy_multiplier = strom * (0.6 + 1.6 * l)
			p["light"].light_energy = strom * night * 1.3
		"air_works":
			for n in p["luefter"]:
				n.rotate_object_local(Vector3.UP, dt * 9.0 * l)
			p["glow_mat"].emission_energy_multiplier = strom * (0.35 + l * (1.6 + 0.5 * sin(t * 3.0)))
			p["light"].light_energy = strom * l * (0.3 + 1.6 * night)
			p["steam"].emitting = l > 0.6
		"weather_tower":
			for i in 3:
				p["ringe"][i].rotation.y += dt * (0.55 - 0.95 * (i % 2)) * l
				var w := fposmod(t * 0.7 - i * 0.22, 1.0)
				p["licht_ringe"][i].emission_energy_multiplier = strom * (0.4 + l * 4.2 * exp(-w * 4.5))
			p["glow_mat"].emission_energy_multiplier = strom * (0.4 + 1.6 * l)
			p["kugel"].emission_energy_multiplier = strom * (0.5 + l * (2.6 + 1.2 * sin(t * 4.4)))
			p["light"].light_energy = strom * l * (0.3 + 2.2 * night)
		"feeder":
			var voll := clampf((b.menge() + (1.0 if b.rest > 0.0 else 0.0)) / 24.0, 0.0, 1.0)
			p["futter"].visible = voll > 0.0
			p["futter"].scale.y = 0.4 + 0.8 * voll
			p["lampen"].emission_energy_multiplier = 3.0 * night
			p["light"].light_energy = 1.2 * night

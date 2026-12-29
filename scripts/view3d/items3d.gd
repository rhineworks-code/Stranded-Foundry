extends RefCounted
## Echte 3D-Gegenstände für Förderbänder und Greifer. Jeder Gegenstand ist EIN Mesh mit EINEM
## Material (item3d.gdshader); die Eckpunktfarbe trägt Farbe und Materialart (Alpha).
## Größe: rund 0,3 Kacheln, Standfläche bei y = 0.

const G := preload("res://scripts/view3d/meshgen.gd")
const Sh := preload("res://scripts/view3d/item3d.gdshader")

const ICON := 0.0
const GLOW := 0.25
const MATT := 0.5
const GLOSS := 0.75
const METAL := 1.0

static var _meshes := {}
static var _mats := {}


## Sammelt Teile zu einem Mesh
class B:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var c := PackedColorArray()
	var ix := PackedInt32Array()

	func put(m: Mesh, col: Color, kind: float, pos := Vector3.ZERO, rot := Vector3.ZERO, scl := Vector3.ONE) -> void:
		var t := Transform3D(Basis.from_euler(rot) * Basis.from_scale(scl), pos)
		var a: Array = m.surface_get_arrays(0)
		var base := v.size()
		var vs: PackedVector3Array = t * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array)
		var nb: Basis = t.basis.inverse().transposed()
		v.append_array(vs)
		for q in a[Mesh.ARRAY_NORMAL]:
			n.append((nb * q).normalized())
		uv.append_array(a[Mesh.ARRAY_TEX_UV])
		var sh = a[Mesh.ARRAY_COLOR]
		# OpenGL-Modus erwartet Eckpunktfarben in sRGB, Vulkan linear
		var l := col if RenderingServer.get_current_rendering_method() == "gl_compatibility" else col.srgb_to_linear()
		for i in vs.size():
			var s: float = sh[i].r if sh != null else 1.0
			c.append(Color(l.r * s, l.g * s, l.b * s, kind))
		var ii = a[Mesh.ARRAY_INDEX]
		for i in ii:
			ix.append(i + base)

	func mesh() -> ArrayMesh:
		return G._commit(v, n, uv, c, ix)


static func mat(id: String) -> ShaderMaterial:
	if not _mats.has(id):
		var m := ShaderMaterial.new()
		m.shader = Sh
		var t: Texture2D = Gfx.icon(id)
		if t != null:
			var img: Image = t.get_image()
			if img.is_compressed():
				img.decompress()
			img.generate_mipmaps()
			m.set_shader_parameter("icon", ImageTexture.create_from_image(img))
		_mats[id] = m
	return _mats[id]


static func mesh(id: String) -> ArrayMesh:
	if not _meshes.has(id):
		var b := B.new()
		_make(b, id)
		var m := _mit_stufen(b.mesh())
		m.surface_set_material(0, mat(id))
		_meshes[id] = m
	return _meshes[id]


## Netz mit gröberen Stufen, die Godot in der Ferne selbst wählt (Unterschied unter einem Bildpunkt)
static func _mit_stufen(m: ArrayMesh) -> ArrayMesh:
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, m.surface_get_arrays(0))
	im.generate_lods(60.0, 60.0, [])
	return im.get_mesh()


## Dieselben Stufen als einzelne Netze: [[Netz, Abweichung in Kacheln], …], feinste zuerst.
## Für Haufen gleicher Teile (MultiMesh), bei denen Godot nur eine Stufe für alle zusammen wählen könnte
static func stufen(id: String) -> Array:
	var m := mesh(id)
	var r := [[m, 0.0]]
	var im := ImporterMesh.new()
	var a := m.surface_get_arrays(0)
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a)
	im.generate_lods(60.0, 60.0, [])
	for i in mini(4, im.get_surface_lod_count(0)):
		var ix := im.get_surface_lod_indices(0, i)
		if ix.size() < 90:
			break
		var g := _nur_benutzt(a, ix)
		g.surface_set_material(0, m.surface_get_material(0))
		r.append([g, im.get_surface_lod_size(0, i)])
	return r


## Netz aus einer Auswahl der Dreiecke, ohne die übrigen Ecken
static func _nur_benutzt(a: Array, ix: PackedInt32Array) -> ArrayMesh:
	var platz := {}
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var c := PackedColorArray()
	var neu := PackedInt32Array()
	for i in ix:
		if not platz.has(i):
			platz[i] = v.size()
			v.append(a[Mesh.ARRAY_VERTEX][i])
			n.append(a[Mesh.ARRAY_NORMAL][i])
			uv.append(a[Mesh.ARRAY_TEX_UV][i])
			c.append(a[Mesh.ARRAY_COLOR][i])
		neu.append(platz[i])
	return G._commit(v, n, uv, c, neu)


static func _rbox(x: float, y: float, z: float, r := 0.012) -> Mesh:
	return G.cached("i_rb%.3f_%.3f_%.3f_%.3f" % [x, y, z, r], func(): return G.rbox(Vector3(x, y, z), r))


static func _slab(x: float, y: float, z: float, rp: float, re: float, ti := 0.0) -> Mesh:
	return G.cached("i_sl%.3f_%.3f_%.3f_%.3f_%.3f_%.3f" % [x, y, z, rp, re, ti], func(): return G.slab(Vector3(x, y, z), rp, re, ti))


static func _cyl(a: float, b: float, h: float) -> Mesh:
	return G.cached("i_cy%.3f_%.3f_%.3f" % [a, b, h], func(): return G.rcyl(a, b, h, 20))


static func _tor(r: float, t: float) -> Mesh:
	return G.cached("i_to%.3f_%.3f" % [r, t], func():
		var m := TorusMesh.new()
		m.inner_radius = r - t
		m.outer_radius = r + t
		m.rings = 20
		m.ring_segments = 8
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, m.get_mesh_arrays())
		return am)


static func _ore(b: B, rock: Color, nug: Color, kind: float, sd: int) -> void:
	b.put(G.blob(Vector3(0.12, 0.1, 0.11), 8, 0.35, 0.9, sd, 0.3), rock, MATT, Vector3(0, 0.075, 0))
	for i in 7:
		var a := i * 2.4 + sd
		var el := 0.15 + 0.17 * i
		var d := Vector3(cos(a) * cos(el), sin(el), sin(a) * cos(el))
		b.put(G.blob(Vector3.ONE * (0.034 + 0.008 * (i % 3)), 4, 0.4, 1.1, sd + i, 0.3), nug, kind, Vector3(0, 0.075, 0) + d * Vector3(0.105, 0.085, 0.1))


static func _plate(b: B, col: Color) -> void:
	for i in 3:
		b.put(_slab(0.27, 0.03, 0.19, 0.022, 0.008), col.darkened(0.08 * (2 - i)), METAL, Vector3(0.008 * (i - 1), 0.02 + i * 0.034, 0.006 * (1 - i)), Vector3(0, 0.06 * (i - 1), 0))


static func _flask(b: B, col: Color) -> void:
	b.put(G.cached("i_flask", func(): return G.turned([[0.0, 0.0], [0.085, 0.0], [0.1, 0.012], [0.1, 0.05], [0.075, 0.11], [0.036, 0.165], [0.032, 0.2], [0.0, 0.2]], 24)), col, GLOW, Vector3(0, 0.012, 0))
	b.put(G.cached("i_flaskc", func(): return G.turned([[0.0, 0.0], [0.108, 0.0], [0.112, 0.01], [0.112, 0.03], [0.104, 0.036], [0.0, 0.036]], 24)), Color(0.55, 0.57, 0.6), METAL)
	b.put(_cyl(0.042, 0.042, 0.035), Color(0.3, 0.31, 0.34), METAL, Vector3(0, 0.225, 0))
	b.put(_tor(0.034, 0.008), Color(0.7, 0.72, 0.75), METAL, Vector3(0, 0.2, 0))


static func _board(b: B, pcb: Color, chip: Color, n: int) -> void:
	b.put(_slab(0.27, 0.02, 0.21, 0.02, 0.006), pcb, GLOSS, Vector3(0, 0.02, 0))
	b.put(_rbox(0.09, 0.022, 0.09, 0.006), chip, MATT, Vector3(-0.03, 0.04, 0.0))
	for i in n:
		b.put(_rbox(0.03, 0.02, 0.045, 0.004), Color(0.08, 0.08, 0.09), MATT, Vector3(0.05 + (i % 2) * 0.045, 0.038, -0.065 + (i / 2) * 0.062))
	for i in 3:
		b.put(_cyl(0.013, 0.013, 0.035), Color(0.75, 0.77, 0.8), METAL, Vector3(-0.1, 0.045, -0.065 + i * 0.065))
	for i in 7:
		b.put(_rbox(0.014, 0.006, 0.024, 0.002), Color(0.95, 0.7, 0.25), METAL, Vector3(-0.09 + i * 0.03, 0.032, 0.095))


## Transportkiste mit aufgedrucktem Symbol (Gebäude und Geräte)
static func _crate(b: B, col: Color) -> void:
	b.put(_slab(0.25, 0.2, 0.25, 0.035, 0.018), Color(0.2, 0.21, 0.23), GLOSS, Vector3(0, 0.105, 0))
	for y in [0.022, 0.188]:
		b.put(_slab(0.264, 0.026, 0.264, 0.04, 0.008), col, GLOSS, Vector3(0, y, 0))
	b.put(_rbox(0.19, 0.012, 0.19, 0.004), Color(0.1, 0.105, 0.115), ICON, Vector3(0, 0.203, 0))
	for q in [[Vector3(0, 0.105, 0.124), 0.0], [Vector3(0, 0.105, -0.124), PI], [Vector3(0.124, 0.105, 0), PI * 0.5], [Vector3(-0.124, 0.105, 0), -PI * 0.5]]:
		b.put(_rbox(0.12, 0.12, 0.01, 0.003), Color(0.1, 0.105, 0.115), ICON, q[0], Vector3(0, q[1], 0))


static func _make(b: B, id: String) -> void:
	var st := Color(0.72, 0.75, 0.79)
	var dk := Color(0.2, 0.21, 0.23)
	match id:
		"iron_ore": _ore(b, Color(0.36, 0.33, 0.32), Color(0.56, 0.64, 0.75), METAL, 1)
		"copper_ore": _ore(b, Color(0.38, 0.32, 0.28), Color(0.9, 0.47, 0.24), METAL, 5)
		"uranium_ore": _ore(b, Color(0.3, 0.33, 0.27), Color(0.35, 0.95, 0.2), GLOW, 9)
		"titanium_ore": _ore(b, Color(0.40, 0.36, 0.38), Color(0.86, 0.84, 0.95), METAL, 13)
		"cryo_ice":
			for i in 6:
				b.put(G.crystal([0.052, 0.040, 0.036, 0.034, 0.030, 0.026][i], [0.19, 0.14, 0.12, 0.13, 0.10, 0.09][i], 80 + i), Color(0.50, 0.86, 0.98), GLOW if i % 2 == 1 else GLOSS, Vector3(cos(i * 1.26), 0, sin(i * 1.26)) * (0.0 if i == 0 else 0.06) + Vector3(0, 0.01, 0), Vector3(sin(i * 1.26) * 0.55, 0, -cos(i * 1.26) * 0.55) * (0.0 if i == 0 else 1.0))
		"glow_spore":
			for i in 7:
				var a := i * 2.4
				var r := 0.0 if i == 0 else 0.075
				b.put(G.blob(Vector3.ONE * (0.062 - 0.005 * i), 8, 0.06, 1.0, 90 + i), Color(0.08, 0.85, 0.62) if i % 3 != 1 else Color(0.12, 0.45, 0.42), GLOW if i % 3 != 1 else MATT, Vector3(cos(a) * r, 0.055 + (0.05 if i == 0 else 0.0), sin(a) * r))
		"berry":
			for i in 7:
				var a := i * 2.4
				var r := 0.0 if i == 0 else 0.062
				b.put(G.blob(Vector3.ONE * (0.050 - 0.003 * (i % 3)), 12, 0.02, 1.0, 120 + i), Color(0.52, 0.05, 0.24) if i % 3 != 1 else Color(0.70, 0.12, 0.36), GLOSS, Vector3(cos(a) * r, 0.048 + (0.062 if i == 0 else 0.0), sin(a) * r))
			for q in [-1.0, 1.0]:
				b.put(G.blob(Vector3(0.060, 0.008, 0.028), 8, 0.0, 1.0, 1), Color(0.16, 0.42, 0.20), MATT, Vector3(0.05 * q, 0.145, 0.01), Vector3(0, 0.5 * q, -0.45 * q))
		"thorn_fruit":
			b.put(G.blob(Vector3(0.088, 0.105, 0.088), 14, 0.03, 1.0, 131), Color(0.86, 0.32, 0.07), GLOSS, Vector3(0, 0.105, 0))
			for i in 16:
				var a := i * 2.4
				var h := 0.035 + 0.14 * (i / 15.0)
				var r := sqrt(maxf(0.0, 1.0 - pow((h - 0.105) / 0.105, 2.0))) * 0.088
				b.put(G.crystal(0.009, 0.040, 140 + i), Color(0.98, 0.82, 0.45), MATT, Vector3(cos(a) * r, h, sin(a) * r), Vector3(sin(a) * 1.35, 0, -cos(a) * 1.35))
			b.put(_cyl(0.010, 0.014, 0.045), Color(0.35, 0.24, 0.14), MATT, Vector3(0, 0.222, 0))
		"frost_berry":
			for i in 6:
				var a := i * 2.4
				var r := 0.0 if i == 0 else 0.060
				b.put(G.blob(Vector3.ONE * (0.050 - 0.003 * (i % 3)), 12, 0.02, 1.0, 150 + i), Color(0.50, 0.76, 0.98) if i % 2 == 0 else Color(0.80, 0.92, 1.0), GLOW if i % 3 == 0 else GLOSS, Vector3(cos(a) * r, 0.048 + (0.060 if i == 0 else 0.0), sin(a) * r))
			for i in 3:
				b.put(G.crystal(0.012, 0.085, 160 + i), Color(0.85, 0.96, 1.0), GLOSS, Vector3(cos(i * 2.1) * 0.03, 0.13, sin(i * 2.1) * 0.03), Vector3(sin(i * 2.1) * 0.5, 0, -cos(i * 2.1) * 0.5))
		"ration":
			# versiegelte Schale mit Banderole und zwei Riegeln obenauf
			b.put(_slab(0.27, 0.075, 0.20, 0.035, 0.012, 0.012), Color(0.80, 0.82, 0.83), GLOSS, Vector3(0, 0.040, 0), Vector3(PI, 0, 0))
			b.put(_slab(0.285, 0.012, 0.215, 0.038, 0.005), Color(0.90, 0.92, 0.92), GLOSS, Vector3(0, 0.080, 0))
			b.put(_slab(0.105, 0.100, 0.222, 0.010, 0.006), Color(0.93, 0.50, 0.10), MATT, Vector3(-0.055, 0.044, 0))
			b.put(G.blob(Vector3(0.028, 0.006, 0.050), 10, 0.0, 1.0, 1), Color(0.16, 0.50, 0.14), MATT, Vector3(-0.055, 0.096, 0), Vector3(0, 0.5, 0))
			for q in [0, 1]:
				b.put(_slab(0.050, 0.030, 0.165, 0.012, 0.010), Color(0.20, 0.46, 0.24) if q == 0 else Color(0.62, 0.14, 0.24), GLOSS, Vector3(0.040 + q * 0.058, 0.101, 0.004), Vector3(0, 0.10 - q * 0.16, 0))
		"vegetable":
			# Bund Möhren mit Grün und eine Tomate
			for i in 4:
				var q := i - 1.5
				b.put(G.cached("i_moehre", func(): return G.tube_x([[-0.115, 0.002, 0.002], [-0.10, 0.008, 0.008], [-0.03, 0.021, 0.021], [0.05, 0.029, 0.029], [0.068, 0.026, 0.026], [0.074, 0.010, 0.010]], 14)), Color(0.93, 0.42, 0.08) if i % 2 == 0 else Color(0.86, 0.34, 0.06), GLOSS, Vector3(-0.015, 0.032 + (0.034 if i in [1, 2] else 0.0), q * 0.052), Vector3(0, q * 0.10, 0))
				for k in 3:
					b.put(G.blob(Vector3(0.050, 0.008, 0.016), 6, 0.3, 1.0, i + k), Color(0.18, 0.50, 0.14), MATT, Vector3(0.105, 0.040 + 0.018 * k + (0.030 if i in [1, 2] else 0.0), q * 0.052 + (k - 1) * 0.014), Vector3(0, q * 0.2 + (k - 1) * 0.3, 0.15 * k))
			b.put(G.blob(Vector3(0.052, 0.046, 0.052), 12, 0.03, 1.0, 3), Color(0.82, 0.12, 0.07), GLOSS, Vector3(-0.065, 0.120, 0.012))
			b.put(G.blob(Vector3(0.020, 0.005, 0.020), 6, 0.5, 2.0, 4), Color(0.16, 0.42, 0.12), MATT, Vector3(-0.065, 0.166, 0.012))
		"fiber":
			# drei gebundene Faserstränge
			for i in 3:
				var o := Vector3(0, 0.042 + (0.066 if i == 2 else 0.0), (i - 0.5) * 0.090 if i < 2 else 0.0)
				b.put(G.cached("i_strang", func(): return G.tube_x([[-0.135, 0.030, 0.026], [-0.10, 0.044, 0.038], [-0.03, 0.036, 0.033], [0.0, 0.031, 0.029], [0.03, 0.036, 0.033], [0.10, 0.044, 0.038], [0.135, 0.030, 0.026]], 16)), Color(0.86, 0.80, 0.62).darkened(0.06 * i), MATT, o)
				b.put(_tor(0.034, 0.007), Color(0.30, 0.46, 0.22), MATT, o, Vector3(0, 0, PI * 0.5))
		"herb":
			# Kräuterstrauß mit Blüten, unten gebunden
			for i in 11:
				var a := i * 2.4
				var r := 0.012 + 0.0075 * i
				var o := Vector3(cos(a) * r, 0.155 + 0.05 * cos(i * 1.7), sin(a) * r)
				b.put(_cyl(0.004, 0.005, 0.15), Color(0.26, 0.48, 0.22), MATT, Vector3(cos(a) * r * 0.6, 0.085, sin(a) * r * 0.6), Vector3(sin(a) * 0.35, 0, -cos(a) * 0.35))
				b.put(G.blob(Vector3(0.026, 0.042, 0.026), 7, 0.35, 1.8, 40 + i), Color(0.24, 0.52, 0.30) if i % 3 != 0 else Color(0.54, 0.36, 0.84), MATT, o)
			b.put(_tor(0.030, 0.009), Color(0.76, 0.62, 0.38), MATT, Vector3(0, 0.060, 0))
		"fertilizer":
			# offener Sack mit Granulat, daneben eine kleine Schaufel
			b.put(_slab(0.20, 0.15, 0.17, 0.055, 0.035), Color(0.78, 0.70, 0.52), MATT, Vector3(-0.02, 0.078, 0))
			b.put(_tor(0.070, 0.016), Color(0.70, 0.62, 0.45), MATT, Vector3(-0.02, 0.160, 0))
			b.put(G.blob(Vector3(0.066, 0.030, 0.066), 12, 0.35, 5.0, 8), Color(0.20, 0.13, 0.08), MATT, Vector3(-0.02, 0.160, 0))
			b.put(_slab(0.10, 0.006, 0.09, 0.012, 0.002), Color(0.22, 0.52, 0.20), MATT, Vector3(-0.02, 0.080, 0.086), Vector3(PI * 0.5, 0, 0))
			b.put(G.blob(Vector3(0.024, 0.007, 0.013), 8, 0.0, 1.0, 1), Color(0.80, 0.90, 0.52), MATT, Vector3(-0.02, 0.082, 0.091), Vector3(PI * 0.5, 0, 0.6))
			for i in 9:
				b.put(G.blob(Vector3.ONE * 0.011, 5, 0.3, 2.0, 60 + i), Color(0.24, 0.16, 0.10), MATT, Vector3(0.105 + 0.028 * cos(i * 2.4), 0.010, 0.05 + 0.030 * sin(i * 2.4)))
		"grain":
			# Garbe: goldene Halme, in der Mitte gebunden, oben die Ähren
			for i in 17:
				var a := i * 2.4
				var r := 0.0085 * sqrt(float(i)) * 2.0
				var d := Vector3(cos(a), 0, sin(a))
				b.put(_cyl(0.0042, 0.0048, 0.20), Color(0.80, 0.62, 0.26), MATT, d * r * 0.75 + Vector3(0, 0.10, 0), Vector3(d.z * 0.22, 0, -d.x * 0.22) * r * 22.0)
				b.put(G.blob(Vector3(0.012, 0.036, 0.012), 7, 0.35, 3.0, 70 + i), Color(0.92, 0.72, 0.28) if i % 3 != 0 else Color(0.84, 0.60, 0.20), MATT, d * (r * 0.75 + 0.126 * sin(r * 4.84)) + Vector3(0, 0.10 + 0.126 * cos(r * 4.84), 0), Vector3(d.z, 0, -d.x) * r * 4.84)
			b.put(_tor(0.040, 0.010), Color(0.62, 0.34, 0.16), MATT, Vector3(0, 0.092, 0))
		"air_filter":
			# Patrone: Faltenfilter zwischen zwei Deckeln
			b.put(_cyl(0.078, 0.078, 0.150), Color(0.90, 0.88, 0.80), MATT, Vector3(0, 0.105, 0))
			for i in 18:
				var a := i * TAU / 18.0
				b.put(_rbox(0.012, 0.146, 0.008, 0.002), Color(0.74, 0.72, 0.64), MATT, Vector3(cos(a) * 0.080, 0.105, sin(a) * 0.080), Vector3(0, -a, 0))
			b.put(_cyl(0.092, 0.092, 0.030), Color(0.16, 0.48, 0.72), GLOSS, Vector3(0, 0.022, 0))
			b.put(_cyl(0.092, 0.092, 0.030), Color(0.16, 0.48, 0.72), GLOSS, Vector3(0, 0.188, 0))
			b.put(_cyl(0.040, 0.044, 0.034), dk, GLOSS, Vector3(0, 0.215, 0))
			b.put(_tor(0.040, 0.006), Color(0.80, 0.82, 0.84), METAL, Vector3(0, 0.232, 0))
		"glass":
			# aufrecht stehende Scheiben in einem Holzgestell
			b.put(_slab(0.24, 0.022, 0.20, 0.010, 0.005), Color(0.42, 0.28, 0.16), MATT, Vector3(0, 0.012, 0))
			for i in 4:
				b.put(_slab(0.215, 0.190, 0.010, 0.006, 0.003), Color(0.52, 0.80, 0.84) if i % 2 == 0 else Color(0.66, 0.90, 0.92), GLOSS, Vector3(0, 0.115, -0.060 + i * 0.040), Vector3(0.10, 0, 0))
			for q in [-1.0, 1.0]:
				b.put(_rbox(0.014, 0.10, 0.19, 0.004), Color(0.42, 0.28, 0.16), MATT, Vector3(0.115 * q, 0.060, 0))
		"clothes":
			# gefalteter Stapel: Hose, Pullover, Mütze
			b.put(_slab(0.24, 0.045, 0.19, 0.040, 0.018), Color(0.14, 0.20, 0.32), MATT, Vector3(0, 0.024, 0))
			b.put(_slab(0.235, 0.050, 0.185, 0.045, 0.020), Color(0.24, 0.46, 0.74), MATT, Vector3(0.003, 0.070, 0), Vector3(0, 0.05, 0))
			b.put(_slab(0.225, 0.050, 0.180, 0.045, 0.020), Color(0.86, 0.82, 0.72), MATT, Vector3(-0.003, 0.118, 0.002), Vector3(0, -0.06, 0))
			b.put(_tor(0.036, 0.008), Color(0.70, 0.64, 0.54), MATT, Vector3(-0.02, 0.144, 0.045))
			b.put(G.blob(Vector3(0.062, 0.036, 0.062), 12, 0.02, 1.0, 5), Color(0.80, 0.26, 0.14), MATT, Vector3(0.045, 0.165, -0.025))
			b.put(G.blob(Vector3(0.018, 0.016, 0.018), 8, 0.2, 2.0, 6), Color(0.92, 0.90, 0.84), MATT, Vector3(0.045, 0.206, -0.025))
		"medicine":
			# Koffer mit rotem Kreuz und zwei Fläschchen
			b.put(_slab(0.25, 0.15, 0.13, 0.030, 0.014), Color(0.90, 0.91, 0.91), GLOSS, Vector3(-0.005, 0.078, -0.035))
			b.put(_rbox(0.076, 0.024, 0.006, 0.002), Color(0.84, 0.10, 0.10), MATT, Vector3(-0.005, 0.082, 0.031))
			b.put(_rbox(0.024, 0.076, 0.006, 0.002), Color(0.84, 0.10, 0.10), MATT, Vector3(-0.005, 0.082, 0.031))
			b.put(_tor(0.034, 0.007), dk, GLOSS, Vector3(-0.005, 0.160, -0.035), Vector3(PI * 0.5, 0, 0))
			for q in [0, 1]:
				b.put(_cyl(0.026, 0.026, 0.070), Color(0.62, 0.32, 0.08) if q == 0 else Color(0.16, 0.46, 0.50), GLOSS, Vector3(0.055 + q * 0.058, 0.036, 0.075))
				b.put(_cyl(0.017, 0.017, 0.022), Color(0.92, 0.92, 0.90), MATT, Vector3(0.055 + q * 0.058, 0.082, 0.075))
		"furniture":
			# Stuhl auf zwei Brettern
			var ho := Color(0.62, 0.40, 0.20)
			b.put(_rbox(0.15, 0.018, 0.15, 0.006), ho, MATT, Vector3(0, 0.125, 0))
			b.put(_slab(0.135, 0.022, 0.135, 0.020, 0.008), Color(0.18, 0.40, 0.46), MATT, Vector3(0, 0.143, 0))
			for q in [-1.0, 1.0]:
				b.put(_rbox(0.016, 0.125, 0.016, 0.004), ho.darkened(0.2), MATT, Vector3(0.062, 0.062, 0.062 * q))
				b.put(_rbox(0.016, 0.290, 0.016, 0.004), ho.darkened(0.2), MATT, Vector3(-0.066, 0.145, 0.062 * q))
			for i in 3:
				b.put(_rbox(0.012, 0.024, 0.13, 0.004), ho, MATT, Vector3(-0.066, 0.185 + i * 0.042, 0))
		"titanium_plate": _plate(b, Color(0.80, 0.80, 0.92))
		"titanium_armor":
			# Brustpanzer aus gewölbten Platten
			for i in 4:
				b.put(G.cached("i_ta%d" % i, func():
					var rg := []
					for k in 13:
						var a := lerpf(-0.95, 0.95, k / 12.0)
						var rr := 0.135 - i * 0.012
						rg.append([Vector3(sin(a) * rr, cos(a) * rr * 0.62, 0), Vector3(sin(a), cos(a), 0) * 0.011, Vector3(0, 0, 0.034), 5.0])
					return G.loft(rg, 20)), Color(0.78, 0.79, 0.90) if i % 2 == 0 else Color(0.62, 0.64, 0.74), METAL, Vector3(0, 0.27 - i * 0.066, -0.02), Vector3(PI * 0.5, 0, 0))
			b.put(_cyl(0.026, 0.026, 0.02), Color(0.25, 0.75, 1.0), GLOW, Vector3(0, 0.24, 0.068), Vector3(PI * 0.5, 0, 0))
			for q in [-1.0, 1.0]:
				b.put(G.blob(Vector3(0.052, 0.036, 0.055), 8, 0.0, 1.0, 1), Color(0.86, 0.87, 0.95), METAL, Vector3(0.135 * q, 0.31, -0.01), Vector3(0, 0, -0.35 * q))
				b.put(_rbox(0.022, 0.10, 0.022, 0.006), dk, MATT, Vector3(0.07 * q, 0.33, 0.0), Vector3(0.0, 0, 0.3 * q))
		"stone":
			b.put(G.blob(Vector3(0.12, 0.09, 0.1), 8, 0.4, 0.9, 13, 0.4), Color(0.66, 0.62, 0.54), MATT, Vector3(-0.02, 0.07, 0))
			b.put(G.blob(Vector3(0.06, 0.05, 0.06), 5, 0.4, 0.9, 14, 0.4), Color(0.6, 0.56, 0.49), MATT, Vector3(0.1, 0.04, 0.07))
		"coal":
			for i in 5:
				b.put(G.blob(Vector3(0.07, 0.055, 0.065), 5, 0.4, 1.1, 20 + i, 0.55), Color(0.075, 0.075, 0.08), GLOSS, [Vector3(-0.06, 0.05, 0.03), Vector3(0.07, 0.045, 0.04), Vector3(0.0, 0.045, -0.07), Vector3(0.02, 0.11, 0.0), Vector3(-0.09, 0.04, -0.06)][i])
		"sulfur":
			for i in 4:
				b.put(G.blob(Vector3(0.075, 0.055, 0.07), 5, 0.5, 1.2, 30 + i, 0.4), Color(0.93, 0.8, 0.16), MATT, [Vector3(-0.06, 0.05, 0.03), Vector3(0.07, 0.045, 0.02), Vector3(0.0, 0.045, -0.07), Vector3(0.01, 0.11, 0.0)][i])
		"xeno_crystal":
			b.put(G.blob(Vector3(0.11, 0.045, 0.1), 5, 0.4, 0.9, 40, 0.4), Color(0.25, 0.22, 0.3), MATT, Vector3(0, 0.035, 0))
			for i in 5:
				b.put(G.crystal(0.032, [0.2, 0.15, 0.13, 0.11, 0.1][i], 60 + i), Color(0.62, 0.25, 0.95), GLOW, Vector3(cos(i * 1.4), 0, sin(i * 1.4)) * (0.0 if i == 0 else 0.055) + Vector3(0, 0.035, 0), Vector3(sin(i * 1.4) * 0.4, 0, -cos(i * 1.4) * 0.4) * (0.0 if i == 0 else 1.0))
		"wood":
			for q in [Vector3(0, 0.05, -0.05), Vector3(0, 0.05, 0.05), Vector3(0, 0.13, 0)]:
				b.put(_cyl(0.045, 0.048, 0.29), Color(0.4, 0.26, 0.15), MATT, q, Vector3(0, 0, PI * 0.5))
				b.put(_cyl(0.036, 0.036, 0.296), Color(0.8, 0.62, 0.4), MATT, q, Vector3(0, 0, PI * 0.5))
		"leaves":
			# Fächer frischer Blätter mit heller Mittelrippe
			var lf: Mesh = G.cached("i_blatt", func():
				var sf := SurfaceTool.new()
				sf.begin(Mesh.PRIMITIVE_TRIANGLES)
				var n := 9
				for k in n:
					for s in [-1.0, 1.0]:
						var q := []
						for u in [k / float(n), (k + 1) / float(n)]:
							var w: float = 0.040 * pow(sin(PI * pow(u, 0.78)), 0.85)
							var h: float = 0.030 * sin(u * PI * 0.9) - 0.012 * u
							q.append(Vector3(0.17 * u, h, 0))
							q.append(Vector3(0.17 * u - w * 0.18, h + w * 0.30, s * w))
						for t in [[0, 2, 3], [0, 3, 1], [3, 2, 0], [1, 3, 0]]:
							for j in t:
								sf.set_normal(Vector3(-0.10, 0.93, -s * 0.36).normalized())
								sf.set_uv(Vector2.ZERO)
								sf.add_vertex(q[j])
				sf.index()
				return sf.commit())
			for i in 8:
				var a := i * 2.4 + 0.5
				var lp := Vector3(cos(a) * 0.012, 0.018 + 0.011 * i, sin(a) * 0.012)
				var lr := Vector3(0, -a, 0.10 + 0.085 * i)
				b.put(lf, [Color(0.13, 0.38, 0.07), Color(0.22, 0.50, 0.10), Color(0.38, 0.52, 0.14)][i % 3], MATT, lp, lr)
				b.put(G.cached("i_rippe", func(): return G.sweep([Vector3(0.0, 0.001, 0), Vector3(0.04, 0.018, 0), Vector3(0.085, 0.026, 0), Vector3(0.15, 0.010, 0)], 0.0028, 6)), Color(0.62, 0.74, 0.36), MATT, lp, lr)
		"mulch":
			b.put(G.blob(Vector3(0.115, 0.075, 0.105), 10, 0.25, 1.2, 171), Color(0.20, 0.32, 0.08), MATT, Vector3(0, 0.055, 0))
			for i in 46:
				var a := i * 2.4
				var r := 0.115 * sqrt(i / 46.0)
				b.put(_rbox(0.046, 0.007, 0.016, 0.002), [Color(0.26, 0.48, 0.10), Color(0.42, 0.56, 0.18), Color(0.58, 0.50, 0.26)][i % 3], MATT, Vector3(cos(a) * r, 0.034 + 0.10 * (1.0 - pow(r / 0.13, 2.0)), sin(a) * r), Vector3(sin(i * 1.7) * 0.6, i * 1.3, cos(i * 2.1) * 0.6))
		"bio_brick":
			var hx: Mesh = G.cached("i_brk", func(): return G.turned([[0.0, -0.125], [0.052, -0.125], [0.060, -0.115], [0.060, 0.115], [0.052, 0.125], [0.0, 0.125]], 6))
			for q in [Vector3(0, 0.055, -0.056), Vector3(0, 0.055, 0.056), Vector3(0, 0.150, 0)]:
				b.put(hx, Color(0.26, 0.33, 0.10), MATT, q, Vector3(0, 0, PI * 0.5))
				b.put(_cyl(0.017, 0.017, 0.254), Color(0.07, 0.08, 0.03), MATT, q, Vector3(0, 0, PI * 0.5))
				for x in [-0.06, 0.06]:
					b.put(G.cached("i_brb", func(): return G.turned([[0.0, -0.008], [0.0625, -0.008], [0.0625, 0.008], [0.0, 0.008]], 6)), Color(0.46, 0.55, 0.18), MATT, q + Vector3(x, 0, 0), Vector3(0, 0, PI * 0.5))
		"brush_cutter":
			# Motor hinten, langes Rohr mit Bügelgriff, unten die Messerscheibe
			var og := Color(0.95, 0.42, 0.06)
			b.put(_slab(0.15, 0.13, 0.12, 0.04, 0.03), og, GLOSS, Vector3(-0.27, 0.31, 0), Vector3(0, 0, -0.62))
			b.put(_slab(0.09, 0.07, 0.10, 0.03, 0.02), dk, MATT, Vector3(-0.31, 0.24, 0), Vector3(0, 0, -0.62))
			b.put(_cyl(0.030, 0.030, 0.02), st, METAL, Vector3(-0.27, 0.31, 0.066), Vector3(PI * 0.5, 0, 0))
			b.put(G.cached("i_bcr", func(): return G.sweep([Vector3(-0.24, 0.29, 0), Vector3(0.0, 0.165, 0), Vector3(0.24, 0.045, 0)], 0.012, 10)), st, METAL)
			b.put(G.cached("i_bcg", func(): return G.sweep(G.smooth([Vector3(-0.09, 0.30, -0.10), Vector3(-0.07, 0.215, -0.07), Vector3(-0.06, 0.20, 0), Vector3(-0.07, 0.215, 0.07), Vector3(-0.09, 0.30, 0.10)], [], 5)[0], 0.009, 8)), dk, MATT)
			for q in [-1.0, 1.0]:
				b.put(_cyl(0.016, 0.016, 0.06), dk, MATT, Vector3(-0.094, 0.305, 0.10 * q), Vector3(0, 0, 0.2))
			b.put(_cyl(0.034, 0.040, 0.05), dk, METAL, Vector3(0.25, 0.045, 0))
			b.put(_cyl(0.105, 0.105, 0.006), st, METAL, Vector3(0.25, 0.018, 0))
			for i in 14:
				var a := i * TAU / 14
				b.put(_rbox(0.034, 0.006, 0.014, 0.002), st, METAL, Vector3(0.25 + cos(a) * 0.112, 0.018, sin(a) * 0.112), Vector3(0, -a + 0.7, 0))
			b.put(G.cached("i_bcs", func(): return G.turned([[0.0, 0.03], [0.05, 0.028], [0.115, 0.0], [0.112, 0.008], [0.05, 0.036], [0.0, 0.038]], 20)), og, GLOSS, Vector3(0.235, 0.032, 0), Vector3.ZERO, Vector3(0.9, 1.0, 0.8))
		"iron_plate": _plate(b, Color(0.76, 0.8, 0.85))
		"copper_plate": _plate(b, Color(0.93, 0.5, 0.27))
		"steel_plate": _plate(b, Color(0.48, 0.53, 0.61))
		"hull_plate":
			# gewölbtes weißes Rumpfsegment der AURORA mit Goldstreifen und Nieten
			var hp := func(y: float, r0: float) -> Mesh:
				return G.cached("i_hp%.3f" % r0, func():
					var rg := []
					for i in 15:
						var a := lerpf(-0.62, 0.62, i / 14.0)
						rg.append([Vector3(sin(a) * r0, cos(a) * r0 - r0 * 0.815 + y, 0), Vector3(sin(a), cos(a), 0) * 0.014, Vector3(0, 0, 0.115), 5.0])
					return G.loft(rg, 28))
			b.put(hp.call(0.0, 0.24), Color(0.93, 0.93, 0.92), GLOSS, Vector3(0, 0.03, 0))
			b.put(hp.call(0.0, 0.243), Color(0.95, 0.66, 0.22), METAL, Vector3(0, 0.032, 0.05), Vector3.ZERO, Vector3(1, 1, 0.1))
			for i in 5:
				var a := lerpf(-0.5, 0.5, i / 4.0)
				for z in [-0.09, 0.09]:
					b.put(_cyl(0.008, 0.008, 0.01), Color(0.5, 0.52, 0.56), METAL, Vector3(sin(a) * 0.254, cos(a) * 0.254 - 0.1956 + 0.03, z), Vector3(0, 0, -a))
		"stone_brick":
			for q in [Vector3(-0.065, 0.045, 0), Vector3(0.065, 0.045, 0), Vector3(0, 0.12, 0)]:
				b.put(_rbox(0.12, 0.07, 0.2, 0.012), Color(0.66, 0.38, 0.28), MATT, q)
		"heat_shield":
			b.put(_slab(0.26, 0.055, 0.26, 0.05, 0.016), Color(0.09, 0.09, 0.1), MATT, Vector3(0, 0.03, 0))
			b.put(_slab(0.2, 0.03, 0.2, 0.04, 0.01), Color(0.15, 0.15, 0.16), MATT, Vector3(0, 0.06, 0))
		"iron_gear":
			var gc := Color(0.7, 0.73, 0.77)
			b.put(_tor(0.09, 0.028), gc, METAL, Vector3(0, 0.045, 0), Vector3.ZERO, Vector3(1, 1.2, 1))
			b.put(_cyl(0.04, 0.04, 0.075), gc, METAL, Vector3(0, 0.045, 0))
			b.put(_cyl(0.02, 0.02, 0.08), dk, MATT, Vector3(0, 0.045, 0))
			for i in 10:
				b.put(_rbox(0.036, 0.055, 0.034, 0.008), gc, METAL, Vector3(cos(i * TAU / 10), 0, sin(i * TAU / 10)) * 0.127 + Vector3(0, 0.045, 0), Vector3(0, -i * TAU / 10, 0))
			for i in 3:
				b.put(_rbox(0.15, 0.03, 0.026, 0.008), gc, METAL, Vector3(0, 0.045, 0), Vector3(0, i * PI / 3, 0))
		"copper_cable":
			for i in 5:
				b.put(_tor(0.088, 0.015), Color(0.95, 0.5, 0.22), METAL, Vector3(0, 0.05 + i * 0.025, 0))
			for y in [0.02, 0.18]:
				b.put(_cyl(0.12, 0.12, 0.02), dk, GLOSS, Vector3(0, y, 0))
		"circuit": _board(b, Color(0.05, 0.42, 0.16), Color(0.09, 0.09, 0.1), 4)
		"advanced_circuit": _board(b, Color(0.6, 0.07, 0.07), Color(0.12, 0.12, 0.14), 6)
		"processing_unit":
			_board(b, Color(0.05, 0.16, 0.5), st, 6)
			b.put(_rbox(0.05, 0.008, 0.05, 0.003), Color(0.2, 0.7, 1.0), GLOW, Vector3(-0.03, 0.054, 0))
		"plastic_bar":
			for q in [Vector3(-0.06, 0.04, 0), Vector3(0.06, 0.04, 0), Vector3(0, 0.1, 0)]:
				b.put(_slab(0.1, 0.055, 0.25, 0.018, 0.016), Color(0.93, 0.93, 0.96), GLOSS, q)
		"battery", "power_cell":
			var pc: bool = id == "power_cell"
			b.put(_cyl(0.075, 0.075, 0.17), Color(0.12, 0.3, 0.75) if pc else Color(0.72, 0.12, 0.1), GLOSS, Vector3(0, 0.1, 0))
			for y in [0.02, 0.185]:
				b.put(_cyl(0.082, 0.082, 0.03), st, METAL, Vector3(0, y, 0))
			b.put(_cyl(0.03, 0.03, 0.03), st, METAL, Vector3(0, 0.21, 0))
			b.put(_tor(0.076, 0.007), Color(0.3, 0.8, 1.0) if pc else Color(1.0, 0.75, 0.2), GLOW, Vector3(0, 0.12, 0))
			b.put(_tor(0.076, 0.007), Color(0.3, 0.8, 1.0) if pc else Color(1.0, 0.75, 0.2), GLOW, Vector3(0, 0.08, 0))
		"rocket_fuel", "solid_fuel":
			var rc := Color(0.86, 0.3, 0.08) if id == "rocket_fuel" else Color(0.22, 0.2, 0.18)
			b.put(_cyl(0.085, 0.085, 0.2), rc, GLOSS, Vector3(0, 0.11, 0))
			for y in [0.02, 0.11, 0.2]:
				b.put(_tor(0.084, 0.01), dk, METAL, Vector3(0, y, 0))
			b.put(_cyl(0.035, 0.045, 0.035), st, METAL, Vector3(0, 0.225, 0))
		"fuel_rod", "spent_rod":
			# Bündel aus Brennstoffstäben zwischen zwei Haltern
			var neu: bool = id == "fuel_rod"
			for k in 7:
				var a := k * TAU / 6.0
				var q := Vector3.ZERO if k == 6 else Vector3(cos(a), 0, sin(a)) * 0.046
				b.put(_cyl(0.017, 0.017, 0.27), Color(0.25, 1.0, 0.25) if neu else Color(0.30, 0.31, 0.25), GLOW if neu else MATT, q + Vector3(0, 0.165, 0))
			for y in [0.03, 0.165, 0.30]:
				b.put(_cyl(0.078, 0.078, 0.022 if y > 0.1 and y < 0.2 else 0.034), st if neu else Color(0.42, 0.38, 0.33), METAL, Vector3(0, y, 0))
			b.put(_tor(0.034, 0.009), Color(0.95, 0.66, 0.12) if neu else Color(0.45, 0.30, 0.16), METAL, Vector3(0, 0.345, 0), Vector3(PI * 0.5, 0, 0))
		"voucher":
			b.put(_cyl(0.125, 0.125, 0.034), Color(0.95, 0.66, 0.18), METAL, Vector3(0, 0.135, 0), Vector3(PI * 0.5 - 0.25, 0, 0))
			for q in [0.115, 0.060]:
				b.put(_tor(q, 0.011), Color(1.0, 0.82, 0.38), METAL, Vector3(0, 0.140, 0.017), Vector3(PI * 0.5 - 0.25, 0, 0))
			for i in 12:
				var a := i * TAU / 12.0
				b.put(_rbox(0.010, 0.030, 0.010, 0.003), Color(1.0, 0.82, 0.38), METAL, Vector3(sin(a) * 0.088, 0.139 + cos(a) * 0.088 * cos(0.25), 0.019 - cos(a) * 0.088 * sin(0.25)), Vector3(-0.25, 0, -a))
			b.put(G.cached("i_vou", func(): return G.crystal(0.030, 0.07, 7)), Color(0.25, 0.8, 1.0), GLOW, Vector3(0, 0.108, 0.026), Vector3(-0.25, 0, 0))
		"enriched_uranium":
			b.put(_cyl(0.07, 0.07, 0.17), Color(0.2, 1.0, 0.25), GLOW, Vector3(0, 0.1, 0))
			for y in [0.02, 0.19]:
				b.put(_cyl(0.09, 0.09, 0.035), dk, METAL, Vector3(0, y, 0))
			for i in 4:
				b.put(_cyl(0.009, 0.009, 0.17), st, METAL, Vector3(cos(i * PI * 0.5), 0, sin(i * PI * 0.5)) * 0.082 + Vector3(0, 0.1, 0))
		"engine_unit":
			b.put(_slab(0.2, 0.12, 0.14, 0.03, 0.02), Color(0.42, 0.44, 0.48), METAL, Vector3(0, 0.075, 0))
			for i in 3:
				b.put(_cyl(0.03, 0.034, 0.07), st, METAL, Vector3(-0.06 + i * 0.06, 0.16, 0))
			b.put(_cyl(0.05, 0.05, 0.03), Color(0.95, 0.6, 0.12), GLOSS, Vector3(0.112, 0.08, 0), Vector3(0, 0, PI * 0.5))
		"thruster":
			b.put(G.cached("i_thr", func(): return G.turned([[0.0, 0.0], [0.095, 0.0], [0.085, 0.05], [0.055, 0.1], [0.04, 0.13], [0.065, 0.15], [0.065, 0.21], [0.0, 0.21]], 24)), Color(0.5, 0.5, 0.54), METAL)
			b.put(_cyl(0.078, 0.078, 0.012), Color(0.5, 0.35, 1.0), GLOW, Vector3(0, 0.0, 0))
			b.put(_tor(0.066, 0.01), Color(0.95, 0.65, 0.2), METAL, Vector3(0, 0.18, 0))
		"nav_computer":
			b.put(_slab(0.27, 0.09, 0.2, 0.03, 0.018), Color(0.3, 0.32, 0.35), GLOSS, Vector3(0, 0.05, 0))
			b.put(_slab(0.26, 0.17, 0.03, 0.012, 0.01), dk, GLOSS, Vector3(0, 0.17, -0.06), Vector3(-0.3, 0, 0))
			b.put(_rbox(0.22, 0.13, 0.01, 0.003), Color(0.05, 0.4, 0.2), GLOW, Vector3(0, 0.173, -0.043), Vector3(-0.3, 0, 0))
			for q in [[-0.07, 0.03], [-0.035, 0.055], [0.0, 0.04], [0.035, 0.08], [0.07, 0.065]]:
				b.put(_rbox(0.018, q[1], 0.012, 0.002), Color(0.4, 1.0, 0.6), GLOW, Vector3(q[0], 0.125 + q[1] * 0.5, -0.029 - (0.125 + q[1] * 0.5 - 0.173) * 0.31), Vector3(-0.3, 0, 0))
			for i in 8:
				b.put(_rbox(0.03, 0.014, 0.026, 0.004), Color(0.75, 0.77, 0.8) if i != 5 else Color(1.0, 0.5, 0.1), GLOSS, Vector3(-0.075 + (i % 4) * 0.05, 0.1, 0.02 + (i / 4) * 0.042))
		"jetpack", "jetpack_2", "jetpack_3":
			var n := 1 if id == "jetpack" else 2 if id == "jetpack_2" else 3
			var la: Color = [Color(0.95, 0.62, 0.1), Color(0.86, 0.87, 0.88), Color(0.84, 0.86, 0.90)][n - 1]
			var ba: Color = [dk, Color(0.80, 0.09, 0.06), Color(0.06, 0.14, 0.32)][n - 1]
			b.put(_slab(0.13, 0.20, 0.06, 0.02, 0.016), ba if n > 1 else la, GLOSS, Vector3(0, 0.18, 0))
			b.put(_rbox(0.07, 0.014, 0.01, 0.003), [Color(1.0, 0.5, 0.14), Color(1.0, 0.42, 0.2), Color(0.35, 0.75, 1.0)][n - 1], GLOW, Vector3(0, 0.21, 0.033))
			for q in [-1.0, 1.0]:
				b.put(_cyl(0.040, 0.044, 0.20 + n * 0.012), la, GLOSS, Vector3(0.088 * q, 0.175, 0.01))
				b.put(_cyl(0.024, 0.034, 0.03), dk, METAL, Vector3(0.088 * q, 0.285 + n * 0.006, 0.01))
				b.put(_tor(0.044, 0.006), ba, METAL, Vector3(0.088 * q, 0.235, 0.01))
				b.put(_cyl(0.022, 0.042, 0.05), st, METAL, Vector3(0.088 * q, 0.045, 0.01))
				if n == 3:
					b.put(_rbox(0.07, 0.045, 0.02, 0.006), ba, GLOSS, Vector3(0.145 * q, 0.19, 0.0))
					b.put(_cyl(0.022, 0.025, 0.11), la, GLOSS, Vector3(0.18 * q, 0.18, 0.0))
					b.put(_cyl(0.012, 0.022, 0.026), st, METAL, Vector3(0.18 * q, 0.112, 0.0))
		"exoskeleton":
			var yl := Color(0.95, 0.62, 0.1)
			b.put(_tor(0.075, 0.018), dk, METAL, Vector3(0, 0.3, 0), Vector3.ZERO, Vector3(1.15, 1.6, 0.8))
			for q in [-1.0, 1.0]:
				b.put(G.cached("i_exo%d" % q, func(): return G.sweep(G.smooth([Vector3(0.088 * q, 0.3, 0), Vector3(0.1 * q, 0.22, 0.02), Vector3(0.092 * q, 0.16, 0.035)], [], 4)[0], 0.016, 10)), yl, GLOSS)
				b.put(G.cached("i_exu%d" % q, func(): return G.sweep(G.smooth([Vector3(0.092 * q, 0.16, 0.035), Vector3(0.095 * q, 0.09, 0.0), Vector3(0.085 * q, 0.03, -0.005)], [], 4)[0], 0.014, 10)), st, METAL)
				for y in [Vector3(0.088 * q, 0.3, 0), Vector3(0.092 * q, 0.16, 0.035), Vector3(0.085 * q, 0.035, -0.005)]:
					b.put(_cyl(0.026, 0.026, 0.034), dk, METAL, y, Vector3(0, 0, PI * 0.5))
					b.put(_cyl(0.013, 0.013, 0.04), Color(0.2, 0.75, 1.0), GLOW, y, Vector3(0, 0, PI * 0.5))
				b.put(_slab(0.065, 0.024, 0.13, 0.025, 0.009), dk, GLOSS, Vector3(0.08 * q, 0.014, 0.02))
				b.put(_tor(0.042, 0.009), dk, MATT, Vector3(0.05 * q, 0.22, 0.02))
			b.put(_slab(0.1, 0.09, 0.05, 0.015, 0.012), yl, GLOSS, Vector3(0, 0.31, -0.075))
		"shield_module":
			b.put(G.cached("i_shb", func(): return G.turned([[0.0, 0.0], [0.125, 0.0], [0.13, 0.012], [0.12, 0.04], [0.09, 0.06], [0.0, 0.065]], 32)), Color(0.4, 0.42, 0.46), METAL)
			b.put(_tor(0.105, 0.009), Color(0.2, 0.6, 1.0), GLOW, Vector3(0, 0.052, 0))
			b.put(G.cached("i_shd", func(): return G.blob(Vector3.ONE * 0.062, 6, 0.0, 1.0, 1)), Color(0.25, 0.6, 1.0), GLOW, Vector3(0, 0.15, 0))
			for i in 3:
				var a := i * TAU / 3 + 0.5
				var d := Vector3(cos(a), 0, sin(a))
				b.put(G.cached("i_shp%d" % i, func(): return G.sweep(G.smooth([d * 0.1 + Vector3(0, 0.04, 0), d * 0.112 + Vector3(0, 0.14, 0), d * 0.06 + Vector3(0, 0.235, 0)], [1.3, 1.0, 0.5], 5)[0], 0.013, 10, G.smooth([Vector3.ZERO, Vector3.ONE, Vector3.ZERO], [1.3, 1.0, 0.5], 5)[1])), st, METAL)
		"night_vision":
			for q in [-1.0, 1.0]:
				b.put(_cyl(0.052, 0.046, 0.12), Color(0.2, 0.22, 0.21), GLOSS, Vector3(0.062 * q, 0.12, 0.05), Vector3(PI * 0.5, 0, 0))
				b.put(_tor(0.049, 0.009), st, METAL, Vector3(0.062 * q, 0.12, 0.11), Vector3(PI * 0.5, 0, 0))
				b.put(_cyl(0.041, 0.041, 0.012), Color(0.2, 1.0, 0.35), GLOW, Vector3(0.062 * q, 0.12, 0.112), Vector3(PI * 0.5, 0, 0))
			b.put(_slab(0.2, 0.075, 0.06, 0.02, 0.018), dk, GLOSS, Vector3(0, 0.125, -0.02))
			b.put(_rbox(0.04, 0.05, 0.03, 0.01), Color(0.95, 0.62, 0.1), GLOSS, Vector3(0, 0.18, 0.0))
			var sp := []
			for i in 13:
				var a := PI * i / 12.0
				sp.append(Vector3(cos(a) * 0.11, 0.125, -0.03 - sin(a) * 0.13))
			b.put(G.cached("i_nvs", func(): return G.sweep(sp, 0.012, 8)), Color(0.12, 0.12, 0.13), MATT)
		"reach_module":
			b.put(_cyl(0.055, 0.065, 0.11), Color(0.95, 0.66, 0.12), GLOSS, Vector3(0, 0.06, 0))
			b.put(_tor(0.064, 0.012), dk, METAL, Vector3(0, 0.02, 0))
			b.put(_tor(0.056, 0.007), Color(0.2, 0.75, 1.0), GLOW, Vector3(0, 0.1, 0))
			b.put(_cyl(0.045, 0.05, 0.045), dk, METAL, Vector3(0, 0.135, 0))
			for i in 3:
				var a := i * TAU / 3 + 0.4
				var d := Vector3(cos(a), 0, sin(a))
				var fq: Array = G.smooth([d * 0.03 + Vector3(0, 0.14, 0), d * 0.1 + Vector3(0, 0.2, 0), d * 0.095 + Vector3(0, 0.27, 0), d * 0.035 + Vector3(0, 0.32, 0)], [1.2, 1.1, 0.9, 0.4], 5)
				b.put(G.cached("i_rm%d" % i, func(): return G.sweep(fq[0], 0.018, 10, fq[1])), st, METAL)
				b.put(_cyl(0.022, 0.022, 0.034), dk, METAL, d * 0.1 + Vector3(0, 0.2, 0), Vector3(PI * 0.5, -a, 0))
		"speed_module", "speed_module_2", "speed_module_3", "efficiency_module", "efficiency_module_2", "efficiency_module_3", "productivity_module", "productivity_module_2", "productivity_module_3":
			# Steckmodul: Rahmen je Stufe dunkel, silbern oder golden, Leuchtzeichen und Balken in der Farbe der Art
			var mo: Dictionary = Data.MODULE[id]
			var n: int = mo["stufe"]
			var fa: Color = Data.MODUL_FARBE[mo["art"]]
			var ra: Color = [Color(0.22, 0.23, 0.26), Color(0.80, 0.82, 0.86), Color(0.95, 0.70, 0.22)][n - 1]
			b.put(_slab(0.25, 0.045, 0.25, 0.035, 0.012), ra, METAL if n > 1 else GLOSS, Vector3(0, 0.03, 0))
			b.put(_slab(0.205, 0.022, 0.205, 0.024, 0.006), fa.darkened(0.55), GLOSS, Vector3(0, 0.056, 0))
			b.put(_slab(0.125, 0.012, 0.125, 0.016, 0.004), dk, GLOSS, Vector3(0, 0.070, -0.022))
			var zg := fa.lightened(0.12)
			match mo["art"]:
				"tempo":
					for i in 2:
						var ch := [Vector3(-0.040 + i * 0.042, 0.082, -0.062), Vector3(-0.002 + i * 0.042, 0.082, -0.022), Vector3(-0.040 + i * 0.042, 0.082, 0.018)]
						b.put(G.cached("i_mt%d" % i, func(): return G.sweep(ch, 0.0105, 8)), zg, GLOW)
				"effizienz":
					# Blatt mit Stiel, schräg gestellt
					var bl := []
					for i in 25:
						var a := i / 24.0
						var k := a * 2.0 if a <= 0.5 else 2.0 - a * 2.0
						bl.append(Vector3(-0.034 + 0.080 * k, 0, (1.0 if a <= 0.5 else -1.0) * sin(pow(k, 0.72) * PI) * 0.030))
					b.put(G.cached("i_me", func(): return G.sweep(bl, 0.0072, 8)), zg, GLOW, Vector3(0, 0.082, -0.022), Vector3(0, PI * 0.25, 0))
					b.put(G.cached("i_me2", func(): return G.sweep([Vector3(-0.056, 0, 0), Vector3(0.020, 0, 0)], 0.0058, 8)), zg, GLOW, Vector3(0, 0.082, -0.022), Vector3(0, PI * 0.25, 0))
				_:
					b.put(_rbox(0.080, 0.014, 0.022, 0.004), zg, GLOW, Vector3(0, 0.080, -0.022))
					b.put(_rbox(0.022, 0.014, 0.080, 0.004), zg, GLOW, Vector3(0, 0.080, -0.022))
			for i in n:
				b.put(_rbox(0.044, 0.010, 0.014, 0.003), zg, GLOW, Vector3((i - (n - 1) * 0.5) * 0.056, 0.070, 0.074))
			for i in 5:
				for q in [-1.0, 1.0]:
					b.put(_rbox(0.022, 0.014, 0.035, 0.004), Color(0.95, 0.7, 0.25), METAL, Vector3(-0.08 + i * 0.04, 0.022, q * 0.135))
		"water", "crude_oil", "petroleum", "bio_spirit":
			var fc: Color = {"bio_spirit": Color(0.55, 0.88, 0.10), "water": Color(0.12, 0.5, 1.0), "crude_oil": Color(0.05, 0.04, 0.05), "petroleum": Color(0.72, 0.28, 0.8)}[id]
			var dp := []
			for i in 25:
				var t := i / 24.0
				var a := PI * t
				dp.append([0.1 * sin(a) * pow(cos(t * PI * 0.5) if t > 0.5 else 0.7071, 0.9) * 1.45, 0.1 - cos(a) * 0.1 + pow(t, 3.0) * 0.1])
			b.put(G.cached("i_drop", func(): return G.turned(dp, 36)), fc, GLOSS)
		"steam", "hot_steam":
			for q in [[Vector3(-0.075, 0.07, 0), 0.065], [Vector3(0.075, 0.065, 0.01), 0.06], [Vector3(0.0, 0.08, 0.03), 0.075], [Vector3(-0.025, 0.145, -0.01), 0.075], [Vector3(0.055, 0.13, -0.01), 0.055]]:
				b.put(G.cached("i_st%.3f" % q[1], func(): return G.blob(Vector3.ONE * float(q[1]), 8, 0.12, 0.8, 3)), Color(0.9, 0.93, 0.97) if id == "steam" else Color(1.0, 0.56, 0.34), MATT, q[0])
		"red_science": _flask(b, Color(0.95, 0.08, 0.05))
		"green_science": _flask(b, Color(0.1, 0.8, 0.15))
		"blue_science": _flask(b, Color(0.08, 0.35, 1.0))
		"star_science": _flask(b, Color(1.0, 0.68, 0.10))
		"titan_ammo":
			b.put(_slab(0.16, 0.2, 0.09, 0.02, 0.012), Color(0.10, 0.22, 0.38), GLOSS, Vector3(0, 0.105, 0), Vector3(0, 0, 0.12))
			for i in 3:
				b.put(G.cached("i_bul", func(): return G.turned([[0.0, 0.0], [0.016, 0.0], [0.016, 0.045], [0.011, 0.065], [0.0, 0.078]], 12)), Color(0.72, 0.86, 1.0), METAL, Vector3(-0.055 + i * 0.04, 0.2, 0))
		"rocket":
			for i in 2:
				var z := (i - 0.5) * 0.11
				b.put(_cyl(0.032, 0.032, 0.20), Color(0.24, 0.30, 0.17), GLOSS, Vector3(-0.02, 0.045, z), Vector3(0, 0, PI * 0.5))
				b.put(G.cached("i_rks", func(): return G.turned([[0.0, 0.0], [0.034, 0.0], [0.030, 0.03], [0.014, 0.07], [0.0, 0.08]], 18)), Color(0.88, 0.18, 0.06), GLOSS, Vector3(0.08, 0.045, z), Vector3(0, 0, -PI * 0.5))
				for q in [Vector3(0, 0.035, 0), Vector3(0, -0.035, 0)]:
					b.put(_rbox(0.045, 0.045, 0.006, 0.002), Color(0.35, 0.37, 0.40), METAL, Vector3(-0.10, 0.045, z) + q)
				b.put(_rbox(0.045, 0.006, 0.105, 0.002), Color(0.35, 0.37, 0.40), METAL, Vector3(-0.10, 0.045, z))
		"data_core":
			b.put(_slab(0.20, 0.05, 0.20, 0.03, 0.012), Color(0.16, 0.17, 0.20), METAL, Vector3(0, 0.025, 0))
			b.put(_slab(0.20, 0.05, 0.20, 0.03, 0.012), Color(0.16, 0.17, 0.20), METAL, Vector3(0, 0.225, 0))
			b.put(_cyl(0.058, 0.058, 0.15), Color(0.10, 0.75, 1.0), GLOW, Vector3(0, 0.125, 0))
			for i in 4:
				b.put(_rbox(0.022, 0.17, 0.022, 0.005), Color(0.62, 0.64, 0.68), METAL, Vector3((i % 2) * 0.144 - 0.072, 0.125, (i / 2) * 0.144 - 0.072))
			b.put(_rbox(0.10, 0.012, 0.03, 0.003), Color(1.0, 0.6, 0.12), GLOW, Vector3(0, 0.252, 0))
		"probe":
			b.put(G.cached("i_prb", func(): return G.turned([[0.0, 0.0], [0.050, 0.0], [0.072, 0.02], [0.072, 0.13], [0.050, 0.17], [0.020, 0.20], [0.0, 0.205]], 28)), Color(0.88, 0.89, 0.91), GLOSS, Vector3(0, 0.03, 0))
			b.put(_cyl(0.074, 0.074, 0.018), Color(0.90, 0.32, 0.06), GLOSS, Vector3(0, 0.125, 0))
			for s in [-1.0, 1.0]:
				b.put(_rbox(0.13, 0.008, 0.10, 0.003), Color(0.06, 0.12, 0.36), GLOSS, Vector3(s * 0.15, 0.09, 0), Vector3(PI * 0.5, 0, 0))
				b.put(_cyl(0.006, 0.006, 0.05), Color(0.6, 0.62, 0.66), METAL, Vector3(s * 0.085, 0.09, 0), Vector3(0, 0, PI * 0.5))
			b.put(_cyl(0.030, 0.045, 0.03), Color(0.2, 0.21, 0.24), METAL, Vector3(0, 0.015, 0))
		"ammo":
			b.put(_slab(0.16, 0.2, 0.09, 0.02, 0.012), Color(0.25, 0.27, 0.24), GLOSS, Vector3(0, 0.105, 0), Vector3(0, 0, 0.12))
			for i in 3:
				b.put(G.cached("i_bul", func(): return G.turned([[0.0, 0.0], [0.016, 0.0], [0.016, 0.045], [0.011, 0.065], [0.0, 0.078]], 12)), Color(0.95, 0.66, 0.22), METAL, Vector3(-0.055 + i * 0.04, 0.2, 0))
		_:
			_crate(b, (Data.items[id]["color"] as Color) if Data.items.has(id) else Color(0.8, 0.6, 0.2))

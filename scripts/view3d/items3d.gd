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
		var m := b.mesh()
		m.surface_set_material(0, mat(id))
		_meshes[id] = m
	return _meshes[id]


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
		"iron_plate": _plate(b, Color(0.76, 0.8, 0.85))
		"copper_plate": _plate(b, Color(0.93, 0.5, 0.27))
		"steel_plate": _plate(b, Color(0.48, 0.53, 0.61))
		"hull_plate": _plate(b, Color(0.88, 0.89, 0.92))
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
		"red_science": _flask(b, Color(0.95, 0.08, 0.05))
		"green_science": _flask(b, Color(0.1, 0.8, 0.15))
		"blue_science": _flask(b, Color(0.08, 0.35, 1.0))
		"ammo":
			b.put(_slab(0.16, 0.2, 0.09, 0.02, 0.012), Color(0.25, 0.27, 0.24), GLOSS, Vector3(0, 0.105, 0), Vector3(0, 0, 0.12))
			for i in 3:
				b.put(G.cached("i_bul", func(): return G.turned([[0.0, 0.0], [0.016, 0.0], [0.016, 0.045], [0.011, 0.065], [0.0, 0.078]], 12)), Color(0.95, 0.66, 0.22), METAL, Vector3(-0.055 + i * 0.04, 0.2, 0))
		_:
			_crate(b, (Data.items[id]["color"] as Color) if Data.items.has(id) else Color(0.8, 0.6, 0.2))

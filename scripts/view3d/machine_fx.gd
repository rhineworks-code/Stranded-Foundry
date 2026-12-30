extends RefCounted
## Leben in den Maschinen: Funken, glühendes Metall, Dampfstöße, Strahler mit Lichtkegel
## in der Nacht und Alterung (Staub, Rost). Wird beim Aufstellen an das Modell gehängt.

const M := preload("res://scripts/view3d/mat.gd")
const WearShader := preload("res://scripts/view3d/wear.gdshader")
const ConeShader := preload("res://scripts/view3d/cone.gdshader")
const WARM := Vector3(1.0, 0.78, 0.48)
const COOL := Vector3(0.70, 0.86, 1.0)

# Strahler: [Mastfuß, Lampenhöhe, Blickpunkt am Boden, Farbe]
const LAMPS := {
	"electric_drill": [Vector3(-1.32, 0.0, -1.32), 3.1, Vector3(0.1, 0, 0.1), WARM],
	"burner_drill": [Vector3(-0.86, 0.0, -0.86), 2.5, Vector3(0.25, 0, 0.25), WARM],
	"assembler": [Vector3(-1.34, 0.0, 1.34), 3.2, Vector3(0.5, 0, 0.0), COOL],
	"assembler_2": [Vector3(-1.34, 0.0, 1.34), 3.2, Vector3(0.5, 0, 0.0), COOL],
	"assembler_3": [Vector3(-1.34, 0.0, 1.34), 3.0, Vector3(0.5, 0, 0.0), COOL],
	"drone_hub": [Vector3(-1.36, 0.0, 1.36), 3.0, Vector3(0.5, 0, 0.0), WARM],
	"chemical_plant": [Vector3(-1.34, 0.0, 1.34), 3.3, Vector3(0.5, 0, 0.0), COOL],
	"oil_refinery": [Vector3(-2.3, 0.0, 2.3), 4.6, Vector3(-0.2, 0, 0.6), WARM],
	"electric_furnace": [Vector3(-0.84, 0.0, -0.84), 2.5, Vector3(0.2, 0, 0.2), COOL],
	"lab": [Vector3(1.34, 0.0, 1.34), 2.9, Vector3(0.2, 0, 0.4), COOL],
	"generator": [Vector3(-0.86, 0.0, 1.36), 2.7, Vector3(0.3, 0, 0.0), WARM],
	"steam_engine": [Vector3(-1.36, 0.0, 0.86), 2.6, Vector3(0.0, 0, 0.0), WARM],
	"boiler": [Vector3(-0.86, 0.0, -0.86), 2.7, Vector3(0.2, 0, 0.3), WARM],
	"shredder": [Vector3(0.86, 0.0, -0.86), 2.7, Vector3(-0.1, 0, 0.2), WARM],
	"bale_press": [Vector3(0.86, 0.0, -0.86), 2.8, Vector3(-0.1, 0, 0.2), WARM],
	"fermenter": [Vector3(1.34, 0.0, -1.34), 3.2, Vector3(-0.2, 0, 0.3), COOL],
	"bio_plant": [Vector3(0.86, 0.0, -1.36), 2.8, Vector3(0.1, 0, 0.3), WARM],
	"pumpjack": [Vector3(1.32, 0.0, -1.32), 3.0, Vector3(0.0, 0, 0.0), WARM],
	"centrifuge": [Vector3(-1.34, 0.0, 1.34), 3.0, Vector3(0.3, 0, 0.0), COOL],
	"fluid_tank": [Vector3(1.36, 0.0, -1.36), 3.0, Vector3(0.3, 0, 0.0), WARM],
	"steam_turbine": [Vector3(-1.84, 0.0, 0.84), 2.6, Vector3(0.0, 0, 0.0), WARM],
	"recycler": [Vector3(-1.36, 0.0, 1.36), 3.0, Vector3(0.2, 0, -0.2), WARM],
	"nuclear_reactor": [Vector3(1.84, 0.0, 1.84), 3.6, Vector3(0.6, 0, 0.6), COOL],
}
# Funken: [Ort, Menge, Dauer s, Pause s]
const SPARKS := {
	"electric_drill": [Vector3(0, 0.30, 0), 16, 0.35, 1.3], "burner_drill": [Vector3(0.1, 0.25, 0.1), 12, 0.3, 1.6],
	"assembler": [Vector3(0.0, 1.72, 0.55), 22, 0.5, 1.1], "assembler_2": [Vector3(0.0, 1.72, 0.55), 26, 0.5, 0.6], "electric_drill_2": [Vector3(0, 0.32, -0.15), 24, 0.4, 0.7], "furnace": [Vector3(-0.08, 0.5, 0.9), 8, 0.6, 1.8], "electric_furnace_2": [Vector3(-0.06, 0.95, 0.0), 14, 0.4, 0.9], "generator": [Vector3(0.0, 0.55, 0.9), 6, 0.4, 2.6],
}
# Dampfstöße: [Orte]
const STEAM := {
	"assembler": [Vector3(0.92, 1.62, 0.92), Vector3(-0.92, 1.62, -0.92)], "chemical_plant": [Vector3(-0.9, 2.0, -0.6)], "steam_engine": [Vector3(0.9, 1.0, 0.5)],
	"oil_refinery": [Vector3(1.0, 2.6, 1.4), Vector3(-1.6, 3.0, -1.2)], "pumpjack": [Vector3(-0.8, 0.9, 0.7)], "centrifuge": [Vector3(0.8, 1.4, -0.8)],
}
const NO_WEAR := ["belt", "fast_belt", "express_belt", "hyper_belt", "teleport_belt", "ship", "rover", "wall"]

static var _wear_mats := {}
static var _cone_mats := {}
static var _cone_mesh: ArrayMesh
static var _head_mats := {}


static func attach(p: Dictionary, type: String) -> void:
	var root: Node3D = p["root"]
	var fx := {"t": randf() * 3.0, "wear": -1}
	if SPARKS.has(type) and Settings.stufe() >= 1:
		var c: Array = SPARKS[type]
		fx["sparks"] = _sparks(root, c[0], c[1])
	if STEAM.has(type):
		var list := []
		for q in STEAM[type]:
			list.append(_steam(root, q))
		fx["steam"] = list
	if type in ["assembler", "assembler_2"]:
		var l := M.light(root, Vector3(0, 1.8, 0.55), Color(0.62, 0.82, 1.0), 3.2)
		fx["weld"] = l
	if LAMPS.has(type):
		_lamp(root, LAMPS[type], fx)
	elif type in ["pole", "medium_pole"]:
		_pole_lamp(root, fx)
	fx["lebt"] = fx.size() > 2           # Funken, Dampf, Licht … (sonst nur Staub und Abnutzung)
	p["fx"] = fx


static func _lamp(root: Node3D, c: Array, fx: Dictionary) -> void:
	var foot: Vector3 = c[0]
	var top: Vector3 = foot + Vector3(0, c[1], 0)
	var aim: Vector3 = c[2]
	var d := (aim - top).normalized()
	var dk := M.paint(Color(0.13, 0.135, 0.15), 0.5)
	M.cyl(root, 0.022, 0.032, c[1], dk, foot + Vector3(0, c[1] * 0.5, 0), Vector3.ZERO, 8)
	M.cyl(root, 0.075, 0.085, 0.06, dk, foot + Vector3(0, 0.17, 0), Vector3.ZERO, 10)
	var h := Node3D.new()
	root.add_child(h)
	h.position = top
	h.basis = Basis(Vector3.UP, atan2(-d.z, d.x)) * Basis(Vector3.BACK, asin(d.y))
	M.rbox(h, Vector3(0.14, 0.13, 0.26), dk, Vector3(0.02, 0, 0), 0.03)
	var key := "warm" if c[3] == WARM else "cool"
	if not _head_mats.has(key):
		_head_mats[key] = M.emissive_unique(Color(c[3].x, c[3].y, c[3].z), 0.0)
	M.rbox(h, Vector3(0.02, 0.09, 0.21), _head_mats[key], Vector3(0.10, 0, 0), 0.008).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cone(root, top + d * 0.12, aim, 1.25, c[3], fx)
	if Settings.stufe() >= 1:
		var s := SpotLight3D.new()
		s.position = top + d * 0.15
		s.basis = Basis.looking_at(d, Vector3.FORWARD if absf(d.y) > 0.98 else Vector3.UP)
		s.spot_angle = 38.0
		s.spot_range = c[1] * 2.4
		s.spot_attenuation = 0.8
		s.light_color = Color(c[3].x, c[3].y, c[3].z)
		s.light_energy = 0.0
		s.light_specular = 0.4
		s.distance_fade_enabled = true
		s.distance_fade_begin = 42.0
		s.distance_fade_length = 12.0
		root.add_child(s)
		fx["spot"] = s


## Leuchte am Strommast: Ausleger mit flachem Leuchtenkopf, die Scheibe unten glüht nachts
static func _pole_lamp(root: Node3D, fx: Dictionary) -> void:
	var dk := M.paint(Color(0.13, 0.135, 0.15), 0.5)
	var al := M.paint(Color(0.42, 0.44, 0.47), 0.4)
	var yel := M.paint(Color(0.86, 0.52, 0.04), 0.45)
	M.cyl(root, 0.074, 0.076, 0.07, dk, Vector3(0, 1.84, 0), Vector3.ZERO, 16)              # Schelle
	M.taper(root, [Vector3(0, 1.84, -0.05), Vector3(0, 1.90, -0.16), Vector3(0, 1.945, -0.29), Vector3(0, 1.955, -0.40)], 0.021, [1.25, 1.0, 0.9, 0.9], dk)
	M.rbox(root, Vector3(0.17, 0.045, 0.34), al, Vector3(0, 1.955, -0.52), 0.018)
	for k in 5:
		M.rbox(root, Vector3(0.012, 0.022, 0.20), dk, Vector3(-0.05 + k * 0.025, 1.985, -0.50), 0.003)
	M.rbox(root, Vector3(0.176, 0.016, 0.022), yel, Vector3(0, 1.958, -0.375), 0.004)
	M.rbox(root, Vector3(0.15, 0.018, 0.31), dk, Vector3(0, 1.930, -0.525), 0.006)
	if not _head_mats.has("mast"):
		_head_mats["mast"] = M.emissive_unique(Color(WARM.x, WARM.y, WARM.z), 0.0)
	M.rbox(root, Vector3(0.12, 0.012, 0.27), _head_mats["mast"], Vector3(0, 1.921, -0.525), 0.004).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var top := Vector3(0, 1.91, -0.525)
	_cone(root, top, Vector3(0, 0, -0.72), 0.95, WARM, fx)
	if Settings.stufe() >= 1 and not Settings.is_compat():
		var s := SpotLight3D.new()
		s.position = top
		s.basis = Basis.looking_at(Vector3(0, -1.0, -0.10).normalized(), Vector3.FORWARD)
		s.spot_angle = 40.0
		s.spot_range = 4.6
		s.spot_attenuation = 0.7
		s.light_color = Color(WARM.x, WARM.y, WARM.z)
		s.light_energy = 0.0
		s.light_specular = 0.3
		s.distance_fade_enabled = true
		s.distance_fade_begin = 24.0
		s.distance_fade_length = 8.0
		root.add_child(s)
		fx["spot"] = s


static func _cone(root: Node3D, from: Vector3, to: Vector3, r: float, col: Vector3, fx: Dictionary) -> void:
	if _cone_mesh == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var n := 28
		for i in n:
			for q in [[i, 0], [i + 1, 1], [i + 1, 0], [i, 0], [i, 1], [i + 1, 1]]:
				var a: float = q[0] * TAU / n
				var rr: float = 0.06 if q[1] == 0 else 1.0
				st.set_uv(Vector2(float(q[0]) / n, q[1]))
				st.set_normal(Vector3(cos(a), 0.25, sin(a)).normalized())
				st.add_vertex(Vector3(cos(a) * rr, -float(q[1]), sin(a) * rr))
		_cone_mesh = st.commit()
	var key := str(col)
	if not _cone_mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = ConeShader
		m.set_shader_parameter("col", col)
		m.set_shader_parameter("macro", Gfx.terrain("macro"))
		_cone_mats[key] = m
	var mi := MeshInstance3D.new()
	mi.mesh = _cone_mesh
	mi.material_override = _cone_mats[key]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var d := to - from
	var y := -d.normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	mi.transform = Transform3D(Basis(x, y, x.cross(y)).scaled_local(Vector3(r, d.length(), r)), from)
	mi.visibility_range_end = 70.0
	mi.set_meta("nowear", true)
	root.add_child(mi)
	fx["cone"] = mi


static func _sparks(root: Node3D, pos: Vector3, n: int) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.014, 0.10)
	p.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	p.material_override = m
	p.position = pos
	p.amount = n
	p.lifetime = 0.65
	p.explosiveness = 0.35
	p.local_coords = false
	p.particle_flag_align_y = true
	p.direction = Vector3(0, 1, 0)
	p.spread = 75.0
	p.initial_velocity_min = 1.4
	p.initial_velocity_max = 4.2
	p.gravity = Vector3(0, -7.5, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	var g := Gradient.new()
	g.set_color(0, Color(4.0, 2.6, 1.1))
	g.set_color(1, Color(0.6, 0.06, 0.0, 0.0))
	g.add_point(0.45, Color(3.2, 1.0, 0.15))
	p.color_ramp = g
	p.emitting = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(p)
	return p


static func _steam(root: Node3D, pos: Vector3) -> CPUParticles3D:
	var p := M.particles(root, pos, "steam")
	return p


static func _overlay(level: int, dust: Vector3, fest := false) -> ShaderMaterial:
	var key := "%d_%s_%s" % [level, dust, fest]
	if not _wear_mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = WearShader
		m.set_shader_parameter("macro", Gfx.terrain("macro"))
		m.set_shader_parameter("k", level / 6.0)
		m.set_shader_parameter("dust", dust)
		m.set_shader_parameter("fest", fest)
		_wear_mats[key] = m
	return _wear_mats[key]


static var luftlicht := false        # echte Lichtkegel in der Luft (strahlen.gd): die gemalten treten zurück


static func night(n: float) -> void:
	M.puff_night(n)
	var on := smoothstep(0.35, 0.8, n)
	for k in _cone_mats:
		_cone_mats[k].set_shader_parameter("power", on * (0.17 if luftlicht else 0.20))
	for k in _head_mats:
		_head_mats[k].emission_energy_multiplier = on * 7.0


const DUST := [Vector3(0.17, 0.13, 0.09), Vector3(0.40, 0.17, 0.08), Vector3(0.55, 0.62, 0.70), Vector3(0.06, 0.055, 0.055), Vector3(0.10, 0.15, 0.17)]

static func update(p: Dictionary, b, dt: float, n: float, near: bool) -> void:
	var fx: Dictionary = p["fx"]
	if not fx["lebt"]:
		return
	fx["t"] -= dt
	var t: float = fx["t"]
	var on := smoothstep(0.35, 0.8, n)
	if fx.has("spot"):
		fx["spot"].light_energy = on * 3.2
		fx["spot"].light_volumetric_fog_energy = 5.0
		fx["spot"].visible = on > 0.02
	if fx.has("cone"):
		fx["cone"].visible = on > 0.02
	if fx.has("sparks"):
		var c: Array = SPARKS[b.type]
		var run: bool = b.working and near
		if t <= -float(c[2]):
			fx["t"] = float(c[3]) * randf_range(0.5, 1.5)
		fx["sparks"].emitting = run and t <= 0.0
		if fx.has("weld"):
			fx["weld"].light_energy = randf_range(0.4, 3.4) if run and t <= 0.0 else 0.0
			fx["weld"].visible = run and t <= 0.0
	if fx.has("steam"):
		var k: int = int(b.anim * 0.45 + b.pos.x * 0.37) % (fx["steam"].size() * 2)
		for i in fx["steam"].size():
			fx["steam"][i].emitting = b.working and near and k == i * 2 and fposmod(b.anim * 0.45 + b.pos.x * 0.37, 1.0) < 0.45


## Rost und Staub gehören nur auf feste Flächen. Auf Glas, Lichtscheinen und Hologrammen schwebten sie sonst in der Luft
static func _rostet(mi: MeshInstance3D) -> bool:
	if mi.has_meta("nowear") or mi.mesh == null:
		return false
	for i in mi.mesh.get_surface_count():
		var m: Material = mi.get_active_material(i)
		if m == null:
			return false
		if m is BaseMaterial3D and (m.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA or m.blend_mode != BaseMaterial3D.BLEND_MODE_MIX or m.billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED):
			return false
		if m is ShaderMaterial and m.shader != null:
			var sh: Shader = m.shader
			if not _durchsichtig.has(sh):
				_durchsichtig[sh] = "ALPHA" in sh.code or "blend_add" in sh.code
			if _durchsichtig[sh]:
				return false
	return true


static var _durchsichtig := {}


## Staub und Abnutzung: ändert sich langsam, ab und zu nachsehen genügt
static func abnutzung(p: Dictionary, b, near: bool) -> void:
	var fx: Dictionary = p["fx"]
	if near and Settings.stufe() >= 1 and not b.type in NO_WEAR:
		var lv := clampi(int(b.wear * 6.0 + 0.2), 0, 6)
		if lv != fx["wear"]:
			fx["wear"] = lv
			var staub: Vector3 = DUST[b.world.biome_at(b.pos)]
			var alle: Array = p["root"].find_children("*", "MeshInstance3D", true, false)
			for i in alle.size():
				if _rostet(alle[i]):
					alle[i].material_overlay = _overlay(lv, staub, _bewegt.get(b.type, {}).has(i)) if lv > 0 else null
		if lv > 0:
			_lernen(p, fx, b, lv)


# Welche Teile einer Bauart sich bewegen, merkt sich das Spiel beim Zusehen: Bauart -> {Nummer des Teils: true}
static var _bewegt := {}
static var _gesehen := {}           # Bauart -> so oft hat jemand hingesehen, während sie lief

static func _lernen(p: Dictionary, fx: Dictionary, b, lv: int) -> void:
	if not (b.working or "aim" in b) or int(_gesehen.get(b.type, 0)) > 400:
		return
	_gesehen[b.type] = int(_gesehen.get(b.type, 0)) + 1
	var root: Node3D = p["root"]
	var zu := root.global_transform.affine_inverse()
	var alle := root.find_children("*", "MeshInstance3D", true, false)
	var lage := alle.map(func(n): return zu * n.global_transform)
	var alt: Array = fx.get("lage", [])
	fx["lage"] = lage
	if alt.size() != lage.size():
		return
	var neu := false
	for i in lage.size():
		if not (lage[i] as Transform3D).is_equal_approx(alt[i]) and not _bewegt.get(b.type, {}).has(i):
			if not _bewegt.has(b.type):
				_bewegt[b.type] = {}
			_bewegt[b.type][i] = true
			neu = true
	if neu:
		fx["wear"] = -1            # gleich noch einmal mit haftendem Muster belegen

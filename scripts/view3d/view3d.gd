extends Node3D
## 3D-Darstellung der Spielwelt. Die Simulation (world.gd) bleibt 2D-Logik in Pixeln (32 px = 1 Kachel);
## hier wird alles als 3D-Szene gezeigt (1 Einheit = 1 Kachel, x → X, y → Z).

const MeshGen := preload("res://scripts/view3d/meshgen.gd")
const M := preload("res://scripts/view3d/mat.gd")
const Models := preload("res://scripts/view3d/models.gd")
const S3 := preload("res://scripts/view3d/strom3d.gd")
const TREFFER := preload("res://scripts/view3d/treffer.gd")
const Nature := preload("res://scripts/view3d/nature.gd")
const TerrainShader := preload("res://scripts/view3d/terrain3d.gdshader")
const P4 := preload("res://scripts/view3d/pack4.gd")
const LAGER := preload("res://scripts/view3d/lager3d.gd")
const P5 := preload("res://scripts/view3d/pack5.gd")
const Items3D := preload("res://scripts/view3d/items3d.gd")
const Bake := preload("res://scripts/view3d/bake.gd")
const GroundA := preload("res://assets/terrain/ground_a.res")
const GroundN := preload("res://assets/terrain/ground_n.res")
const Flora := preload("res://scripts/view3d/flora.gd")
const MFX := preload("res://scripts/view3d/machine_fx.gd")
const CloudShader := preload("res://scripts/view3d/clouds.gdshader")
const HazardView := preload("res://scripts/view3d/hazard_view.gd")
const HazardModels := preload("res://scripts/view3d/hazard_models.gd")
const T := 32.0
const CHUNK := 16

var main = null
var world = null
var mv = null            # Gebirge und Höhlen
var lv = null            # Boden mit Höhenebenen
var bv = null            # Hallenteile
var gv = null            # Baupläne und Baugeister
var tt                       # Tiere (tiere/ansicht.gd)
var foot = preload("res://scripts/view3d/footing.gd").new()      # sichtbarer Boden unter den Figuren
var hv = null            # Wracks, Nester, Kreaturen, Wetter, Effekte

# Kamera
var cam: Camera3D
var target := Vector3.ZERO
var yaw := 0.0
var yaw_target := 0.0          # Kartendrehung in 90°-Schritten (N-W-S-O)
var tilt := 45.0
var tilt_target := 45.0
var dist := 30.0
const FOV := 40.0
const FP_FOV := 72.0
const PLAYER_SCALE := 0.5      # Maßstab: 1 Kachel ≈ 2 m, Figur ≈ 1,85 m
const EYE_H := 0.86
var fp := false                # Ego-Ansicht
var fp_pitch := -0.15
var fp_bob := 0.0
var fp_ground := 0.0           # geglättete Bodenhöhe unter den Füßen
var atm = null                 # Himmel, Nebel, Nässe, Luft der Landschaften

var sun: DirectionalLight3D
var strahlen                   # Licht in der Luft (strahlen.gd)
var grading                    # Farbstimmung und Leuchthöfe (grading.gd)
var env: Environment
var terrain: MeshInstance3D
var terrain_mat: ShaderMaterial

var stv = null                 # Raumstation am Himmel
var drv = null                 # Baudrohnen
var wav = null                 # Pflegedrohnen der Wartungsstationen
var hmv = null                 # Fähren und Bewohner im Modus „Neue Heimat“
var fernv = null               # Magnetbahn, Transporter, Drohnen
var tv = null                  # Röhren der Hypertube
var bnodes := {}               # Gebäude -> Teile-Dictionary
var deco_inst := {}            # Kachel -> [MultiMeshes, Index, Zahl, Abstand]
var ore_inst := {}             # Kachel -> [[MultiMesh, Index], ...]
var vchunks := {}              # Chunk -> {"nodes", "tiles"} (Bäume, Felsen, Erz)
var cchunks := {}              # Chunk -> [Nodes] (Bodenbewuchs)
var ore_meshes := {}           # Vector2i(Erzart, Variante) -> Mesh
var cover_meshes := []
var clouds: MeshInstance3D
var cloud_mat: ShaderMaterial
var _stream_t := 0.0
var tree_meshes := []
var belt_mm := {}              # "belt_straight" ... -> MultiMeshInstance3D
var sorten := {}               # Gegenstand -> [Haufen je Netzstufe, Abweichung je Stufe]
var kv = null                  # Stromkabel (kabel_view.gd)
var player_p: Dictionary

# Overlay-Pools
var ov_rects: Array = []
var ov_lines: Array = []
var ov_rings: Array = []
var ov_ri := 0
var ov_li := 0
var ov_gi := 0
var ghost_cache := {}
var ghost_type := ""
var ov_ghost_used := false
var ghost_tint_ok: StandardMaterial3D
var ghost_tint_bad: StandardMaterial3D


## Modell-Vorlagen gehören zu keiner Szene und müssen selbst freigegeben werden
func _exit_tree() -> void:
	Bake.clear()


func setup(p_main) -> void:
	# Detailstufe der Modelle: „Niedrig“ spart Dreiecke bei Rundungen
	M.G.detail = 0.5 if Settings.stufe() == 0 else 1.0
	main = p_main
	world = main.world
	foot.setup(world)
	foot.view = self
	# Umgebung
	env = Environment.new()
	var sky := Sky.new()
	atm = preload("res://scripts/view3d/atmosphere.gd").new()
	add_child(atm)
	atm.setup(self, world)
	sky.sky_material = atm.sky_mat
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.75
	env.ambient_light_color = Color(0.55, 0.6, 0.7)
	env.ambient_light_energy = 0.6
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.95
	env.tonemap_white = 6.0
	env.glow_enabled = true
	grading = preload("res://scripts/view3d/grading.gd").new(self)
	strahlen = preload("res://scripts/view3d/strahlen.gd").new(self)
	env.fog_enabled = true
	env.fog_light_color = Color(0.6, 0.7, 0.8)
	env.fog_density = 0.0018
	env.fog_aerial_perspective = 0.35
	env.fog_sky_affect = 0.25
	env.ssao_enabled = true
	env.ssao_radius = 1.2
	env.ssao_intensity = 1.5
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 90.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.shadow_blur = 1.5
	sun.light_energy = 1.2
	sun.light_angular_distance = 0.0     # weiches PCF statt körniger Halbschatten
	sun.light_specular = 0.45
	add_child(sun)
	cam = Camera3D.new()
	cam.fov = FOV
	cam.near = 0.3
	cam.far = 600.0
	add_child(cam)
	cam.make_current()
	Settings.graphics_changed.connect(apply_graphics)
	# Gelände
	terrain = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(PLANE, PLANE)
	terrain.mesh = pm
	terrain_mat = ShaderMaterial.new()
	terrain_mat.shader = TerrainShader
	terrain_mat.set_shader_parameter("ground_a", GroundA)
	terrain_mat.set_shader_parameter("ground_n", GroundN)
	terrain_mat.set_shader_parameter("water_n", Gfx.terrain("water_n"))
	terrain_mat.set_shader_parameter("rock_a", M.tex("res://assets/echt/wand_a.webp"))
	terrain_mat.set_shader_parameter("macro", Gfx.terrain("macro"))
	terrain.material_override = terrain_mat
	terrain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(terrain)
	# Wolkendecke über unerforschtem Gebiet
	clouds = MeshInstance3D.new()
	var cpm := PlaneMesh.new()
	cpm.size = Vector2(PLANE, PLANE)
	clouds.mesh = cpm
	cloud_mat = ShaderMaterial.new()
	cloud_mat.shader = CloudShader
	cloud_mat.set_shader_parameter("noise", Gfx.terrain("macro"))
	clouds.material_override = cloud_mat
	clouds.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(clouds)
	await Lade.atem()
	tree_meshes = []
	for i in Flora.ZAHL:
		tree_meshes.append(Echt.stufen(Echt.ART[i][0])[1] if Echt.hat(i) else Flora.eins(i))
		Lade.teil(i / 40.0, 0.24, 0.38)
		await Lade.atem()
	cover_meshes = []
	for i in 13:
		cover_meshes.append(Echt.boden(i))
		await Lade.atem()
	_setup_belts()
	await Lade.atem()
	kv = preload("res://scripts/view3d/kabel_view.gd").new()
	add_child(kv)
	kv.setup(self, world)
	player_p = Models.player()
	player_p["root"].scale = Vector3.ONE * PLAYER_SCALE
	add_child(player_p["root"])
	await Lade.atem()
	ghost_tint_ok = _tint_mat(Color(0.3, 1.0, 0.4, 0.35))
	ghost_tint_bad = _tint_mat(Color(1.0, 0.25, 0.2, 0.45))
	world.deco_removed.connect(_on_deco_removed)
	world.deco_added.connect(_on_deco_added)
	world.ore_depleted.connect(_on_ore_depleted)
	world.ore_changed.connect(_on_ore_changed)
	hv = HazardView.new()
	add_child(hv)
	hv.setup(self, world)
	await Lade.atem()
	fernv = preload("res://scripts/view3d/fern_view.gd").new()
	add_child(fernv)
	fernv.setup(self, world, main)
	hmv = preload("res://scripts/heimat/heimat_view.gd").new()
	add_child(hmv)
	hmv.setup(self, world, main)
	drv = preload("res://scripts/view3d/drohnen_view.gd").new()
	add_child(drv)
	drv.setup(self, world)
	wav = preload("res://scripts/view3d/wartung_view.gd").new()
	add_child(wav)
	wav.setup(self, world)
	stv = preload("res://scripts/view3d/station_view.gd").new()
	add_child(stv)
	stv.setup(self, world)
	tv = preload("res://scripts/view3d/tube_view.gd").new()
	add_child(tv)
	tv.setup(world)
	bv = preload("res://scripts/view3d/bau_view.gd").new()
	add_child(bv)
	bv.setup(self, world)
	gv = preload("res://scripts/view3d/geister_view.gd").new()
	add_child(gv)
	gv.setup(self, world)
	await Lade.atem()
	tt = preload("res://scripts/tiere/ansicht.gd").new()
	add_child(tt)
	tt.setup(self, world)
	mv = preload("res://scripts/view3d/mountain_view.gd").new()
	add_child(mv)
	mv.setup(self, world)
	await Lade.atem()
	lv = preload("res://scripts/view3d/land_view.gd").new()
	add_child(lv)
	lv.setup(self, world)
	world.tiles_changed.connect(_on_tiles_changed)
	world.surveyed_area.connect(_on_surveyed)
	world.floor_changed.connect(_on_floor)


func _tint_mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.no_depth_test = false
	return m


# ======================================================================
# Welt (neu) aufbauen
# ======================================================================
func _on_ore_changed(t: Vector2i) -> void:
	var c: Vector2i = world.chunk_of(t)
	if vchunks.has(c):
		_neu_v(c)


func fx_shot(from_px: Vector2, to_px: Vector2, laser: bool, y0 := 0.9) -> void:
	hv.shot(from_px, to_px, laser, y0)


func fx_hurt() -> void:
	hv.fx_hurt()


func on_new_world() -> void:
	apply_graphics()
	if hv != null:
		hv.clear_all()
	terrain_mat.set_shader_parameter("rust", 1.0 if world.gen >= 2 else 0.0)
	position = Vector3.ZERO
	_win_at = Vector2.INF
	world.focus_window(main.player_pos / T)
	foot.clear()
	mv.on_new_world()
	lv.on_new_world()
	tv.on_new_world()
	fernv.on_new_world()
	hmv.on_new_world()
	drv.on_new_world()
	wav.on_new_world()
	stv.on_new_world()
	bv.on_new_world()
	tt.on_new_world()
	atm.on_new_world()
	_follow_window()
	terrain_mat.set_shader_parameter("land", 1.0 if lv.active() else 0.0)
	terrain_mat.set_shader_parameter("bio_tex", world.bio_tex)
	while cover_meshes.size() < 13:
		cover_meshes.append(cover_meshes[-1])
	if cover_meshes.size() == 13:
		cover_meshes.append(mv.shroom_mesh)
		cover_meshes.append(tree_meshes[11])
	for cm in cover_meshes:
		var gm := cm.surface_get_material(0) as ShaderMaterial
		if gm != null:
			gm.set_shader_parameter("bio_tex", world.bio_tex)
			gm.set_shader_parameter("land", 1.0 if lv.active() else 0.0)
	terrain_mat.set_shader_parameter("map_tex", world.map_tex)
	terrain_mat.set_shader_parameter("water_mask", world.water_tex)
	terrain_mat.set_shader_parameter("ground_tex", world.ground_tex)
	terrain_mat.set_shader_parameter("fog_tex", world.fog_tex)
	cloud_mat.set_shader_parameter("fog_tex", world.fog_tex)
	for k in bnodes:
		bnodes[k]["root"].queue_free()
		if bnodes[k].get("fund") != null:
			bnodes[k]["fund"].queue_free()
	bnodes = {}
	_hb_rev = -1
	_bl_rev = []
	_bl_lage = {}
	kv.neu()
	for c in vchunks.keys():
		_free_vchunk(c)
	for c in cchunks.keys():
		_free_cchunk(c)
	for c in _alt_v.keys():
		foot.drop_rocks(c)
		_alt_v_weg(c)
	for c in _alt_c.keys():
		_alt_c_weg(c)
	deco_inst = {}
	ore_inst = {}
	_stream_t = 0.0
	_update_camera(0.0)
	_follow_window()
	if Lade.aktiv:
		return                         # kommt gleich in Etappen: sanft_aufbauen()
	_stream_chunks(100000)
	_warmup()


## Umgebung und Gebäude hinter dem Ladebildschirm aufbauen und jedes einmal zeichnen:
## Die Grafikkarte übersetzt dabei ihre Shader, statt später im Spiel zu haken.
func sanft_aufbauen() -> void:
	await Lade.schritt("Wälder, Felsen und Gewässer", 0.70)
	var t0 := Time.get_ticks_msec()
	var n0 := -1
	while Time.get_ticks_msec() - t0 < 20000:
		var offen := _stream_chunks(900, 11000)
		lv.collect(6)
		mv._collect(4)
		offen += lv._jobs.size() + mv._jobs.size()
		n0 = maxi(n0, offen)
		if offen == 0:
			break
		Lade.teil(1.0 - offen / float(maxi(1, n0)), 0.70, 0.82)
		await get_tree().process_frame
	await Lade.schritt("Maschinen", 0.83)
	var i := 0
	for b in world.buildings:
		i += 1
		if not Data.is_flat_belt(b.type) and b.type != "road" and not bnodes.has(b.get_instance_id()):
			_knoten(b)
			Lade.teil(i / float(world.buildings.size()), 0.83, 0.90)
			await Lade.atem()
	await _maschinen_vorwaermen()
	await Lade.schritt("Licht und Farben", 0.91)
	_warmup()
	update(0.016)
	# nach und nach einblenden, damit nicht alle Shader in einem einzigen Bild anfallen
	var kinder := get_children().filter(func(k): return k is Node3D and k.visible and not k is Camera3D and not k is DirectionalLight3D)
	for k in kinder:
		k.visible = false
	Lade._dreid(true)
	await get_tree().process_frame
	var etappen := 10
	for e in etappen:
		for j in range(e, kinder.size(), etappen):
			if is_instance_valid(kinder[j]):
				kinder[j].visible = true
		Lade.teil((e + 1) / float(etappen), 0.91, 0.97)
		await get_tree().process_frame
	await _ich_vorwaermen()


## Jede Maschine einmal bauen und winzig unter dem Boden zeichnen: normal, abgenutzt und als Bauvorschau, dazu je ein
## Hallenteil. Formen und Shader liegen danach bereit, und das erste Aufstellen hakt nicht mehr.
var _vorrat: Node3D = null
static var _gehalten := {}          # Materialien und Shader, die nie frei werden

## Wird das letzte Material eines Shaders frei, wirft Godot auch dessen fertige Übersetzung weg, und beim nächsten Mal hakt
## es wieder. Diese Materialien bleiben deshalb im Speicher (es sind wenige, die Maschinen teilen sie sich).
static func _halten(n: Node) -> void:
	if _gehalten.is_empty():
		for f in ResourceLoader.list_directory("res://scripts/view3d"):
			if f.ends_with(".gdshader"):
				_gehalten[load("res://scripts/view3d/" + f)] = true
	for g in n.find_children("*", "GeometryInstance3D", true, false):
		for m in [g.material_override, g.material_overlay]:
			if m != null:
				_gehalten[m] = true
		var me: Mesh = g.mesh if g is MeshInstance3D else g.multimesh.mesh if g is MultiMeshInstance3D and g.multimesh != null else null
		if me != null:
			for i in me.get_surface_count():
				var m2: Material = me.surface_get_material(i)
				if m2 != null:
					_gehalten[m2] = true
				if g is MeshInstance3D and g.get_surface_override_material(i) != null:
					_gehalten[g.get_surface_override_material(i)] = true


func _maschinen_vorwaermen() -> void:
	_vorrat = Node3D.new()
	_vorrat.position = Vector3(target.x, gy(target.x, target.z) - 6.0, target.z)
	_vorrat.scale = Vector3.ONE * 0.05
	add_child(_vorrat)
	var arten: Array = world.SCRIPTS.keys()
	var da := {}
	for ty in ["burner_drill", "furnace", "chest", "assembler", "burner_inserter", "inserter", "pole", "lab", "generator", "electric_drill"]:
		da[ty] = true
	for b in world.buildings:
		da[b.type] = true
	for i in arten.size():
		var ty: String = arten[i]
		# nur was schon steht oder gebaut werden kann: alle Modelle zusammen brauchen über 300 MB
		if ty in ["ship", "ark", "monument", "road"] or not (da.has(ty) or world.is_unlocked(ty)):
			continue
		var b = world.SCRIPTS[ty].new()
		b.setup(ty, Vector2i(floori(target.x), floori(target.z)), 0, world, Vector2i.ZERO)
		for geist in 2:
			var p = Models.build(ty, b if geist == 0 else null)
			if not p is Dictionary or not p.has("root"):
				break
			_vorrat.add_child(p["root"])
			if geist == 0 and da.has(ty):              # für alle wäre das zu viel Arbeitsspeicher
				# beides liest Formen von der Grafikkarte zurück; mitten im Spiel müsste sie dafür jedes Mal anhalten
				TREFFER.form(b, p["root"])
				foot.vorrat(p["root"])
			if geist == 1:
				_apply_ghost(p["root"], ghost_tint_ok)
			elif i % 2 == 0:
				for mi in p["root"].find_children("*", "MeshInstance3D", true, false):
					if MFX._rostet(mi):
						mi.material_overlay = MFX._overlay(3, Vector3(0.3, 0.25, 0.2))
		Lade.teil(i / float(arten.size()), 0.90, 0.91)
		await Lade.atem()
	for i in 4:
		_vorrat.add_child(HazardModels.nest(i))
		_vorrat.add_child(HazardModels.wreck(i))
	await Lade.atem()
	bv.vorwaermen(_vorrat)


## Die Ich-Ansicht einmal hinter dem Ladebildschirm zeichnen: Arme, Werkzeug, Waffen und alles, was nur dort zu sehen ist.
## Sonst übersetzt die Grafikkarte das alles beim ersten [V], und das Bild steht mehrere Sekunden.
func _ich_vorwaermen() -> void:
	if vm == null:
		_build_viewmodel()
	var gier := yaw
	set_fp(true)
	for i in 4:
		yaw = gier + i * PI * 0.5
		update(0.016)
		vm.visible = true
		for k in vm_arms:
			if k == "pick" or str(k).begins_with("gun_"):
				var n: Node3D = vm_arms[k] if vm_arms[k] is Node3D else vm_arms[k]["root"]
				n.visible = true
				if vm_arms[k] is Dictionary:
					vm_arms[k]["flash"].visible = true
		Lade.teil((i + 1) / 4.0, 0.97, 0.99)
		await get_tree().process_frame
	yaw = gier
	set_fp(false)
	PILOT.arms_pose(vm_arms, "fp_mine", 0.0)
	update(0.016)
	await get_tree().process_frame
	if _vorrat != null:
		_halten(_vorrat)
		_vorrat.queue_free()
		_vorrat = null


# ---------------- Ursprung der Ansicht ----------------
# Grafikkarten rechnen mit einfacher Genauigkeit: Weit weg vom Nullpunkt fingen Bild und Figur an zu zittern.
# Deshalb rückt die ganze Ansicht in großen Schritten mit. Alle Orte hier bleiben Kacheln der Welt (lokale
# Koordinaten); nur was Godot in Weltkoordinaten will, läuft über to_view, unproject und behind.
# Die Schrittweite ist ein Vielfaches des Texturfensters, dadurch bleiben dessen Koordinaten gleich.
const STEP := 6144.0
const PLANE := 1536.0
var _win_at := Vector2.INF


func _follow_window() -> void:
	var o := Vector2(-position.x, -position.z)
	var p := Vector2(target.x, target.z)
	if absf(p.x - o.x) > STEP or absf(p.y - o.y) > STEP:
		o = (p / STEP).round() * STEP
		position = Vector3(-o.x, 0.0, -o.y)
		_win_at = Vector2.INF
	var c: Vector2 = world.window_center()
	if c == _win_at:
		return
	_win_at = c
	terrain.position = Vector3(c.x, -0.35 if lv.active() else 0.0, c.y)
	clouds.position = Vector3(c.x, 10.5 if lv.active() else 6.5, c.y)
	for m in [terrain_mat, cloud_mat] + mv.mats.values():
		m.set_shader_parameter("win_c", c - o)
		m.set_shader_parameter("win_r", 376.0 if world.CW > world.WINC else 384.0)
	terrain_mat.set_shader_parameter("ship_c", world.center() - o)


func unproject(p: Vector3) -> Vector2:
	return cam.unproject_position(p + position)


func behind(p: Vector3) -> bool:
	return cam.is_position_behind(p + position)


func _h(x: int, y: int, k: int) -> float:
	# dieselbe Rechnung wie World._hash, hier ohne den Umweg (läuft beim Aufbau der Umgebung tausendfach)
	var h := (x * 374761393 + y * 668265263 + k * 1442695041) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	return float((h ^ (h >> 16)) % 10000) / 10000.0


# ======================================================================
# Chunk-Streaming: Bäume, Felsen, Erz und Bodenbewuchs nur rund um die Kamera
# ======================================================================
func _stream_chunks(budget: int, us := 3000) -> int:
	var ctr := Vector2(target.x, target.z) / CHUNK
	var rad: float = clampf(dist * 1.7 + 26.0, 40.0, 150.0) / CHUNK
	var crad: float = minf(rad, 4.3)
	mv.stream(ctr, minf(rad, 6.5))
	lv.stream(ctr, maxf(rad, 8.0) if fp else rad + 1.0, budget > 1000)
	var cand := []
	var r := int(ceil(rad)) + 1
	var base := Vector2i(ctr.floor())
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var c := base + Vector2i(dx, dy)
			if not world.chunk_charted(c):
				continue
			var d := (Vector2(c) + Vector2(0.5, 0.5)).distance_to(ctr)
			if d <= rad and not vchunks.has(c):
				cand.append([d, c, 0])
			if d <= crad and not cchunks.has(c):
				cand.append([d + 0.3, c, 1])
	cand.sort_custom(func(a, b): return a[0] < b[0])
	var t0 := Time.get_ticks_usec()
	var timed := budget < 1000
	var rest := cand.size() + _v_rest.size()
	if timed and not _v_rest.is_empty():
		_v_weiter(us)
		if not _v_rest.is_empty():
			cand.clear()                       # erst die angefangenen, dann neue
	if timed and not _c_lauf.is_empty():
		for i in cand.size():
			if cand[i][2] == 1 and cand[i][1] == _c_lauf["c"]:
				cand.push_front(cand.pop_at(i))      # erst den angefangenen zu Ende bringen
				break
	for e in cand:
		if budget <= 0 or (timed and Time.get_ticks_usec() - t0 > us):
			break
		var c: Vector2i = e[1]
		if e[2] == 0:
			if _alt_v.has(c):
				foot.drop_rocks(c)
				for k in _alt_v[c]["tiles"]:
					deco_inst.erase(k)
					ore_inst.erase(k)
			_build_vchunk(c, not timed or _alt_v.has(c))
			if _alt_v.has(c):
				_alt_v_weg(c)
		else:
			if timed:
				var fertig := false
				while not fertig and Time.get_ticks_usec() - t0 <= us:
					fertig = _c_weiter(c, 2)
				if not fertig:
					break
			else:
				_build_cchunk(c)
			if _alt_c.has(c):
				_alt_c_weg(c)
		budget -= 1
		rest -= 1
	for c in vchunks.keys():
		if (Vector2(c) + Vector2(0.5, 0.5)).distance_to(ctr) > rad + 2.0:
			_free_vchunk(c)
	for c in cchunks.keys():
		if (Vector2(c) + Vector2(0.5, 0.5)).distance_to(ctr) > crad + 1.5:
			_free_cchunk(c)
	for c in _alt_v.keys():
		if (Vector2(c) + Vector2(0.5, 0.5)).distance_to(ctr) > rad + 2.0:
			vchunks[c] = _alt_v[c]
			_alt_v.erase(c)
			_free_vchunk(c)
	for c in _alt_c.keys():
		if (Vector2(c) + Vector2(0.5, 0.5)).distance_to(ctr) > crad + 1.5:
			_alt_c_weg(c)
	return rest


## Beim Weltstart alle Materialien, die erst später auftauchen (Berge, Höhlen, Erze),
## einmal winzig unter dem Boden zeichnen: die Grafikkarte übersetzt ihre Shader dann
## hier und nicht mitten im Spiel (das hatte kurz gehakt).
func _warmup() -> void:
	var root := Node3D.new()
	root.position = Vector3(target.x, -0.4, target.z)
	root.scale = Vector3.ONE * 0.05
	add_child(root)
	var tri: ArrayMesh = mv._mesh([PackedVector3Array([Vector3.ZERO, Vector3.RIGHT, Vector3.BACK]), PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP]), PackedInt32Array([0, 1, 2])])
	for k in 4:
		var mi := MeshInstance3D.new()
		mi.mesh = tri
		mi.material_override = mv.mats[k]
		root.add_child(mi)
	var list := [[mv.stal_mesh, mv.mats[4], false], [mv.shroom_mesh, null, false]]
	for rt in [Data.RES_IRON, Data.RES_COPPER, Data.RES_COAL, Data.RES_STONE, Data.RES_OIL, Data.RES_URANIUM, Data.RES_CRYSTAL,
			Data.RES_TITANIUM, Data.RES_CRYO, Data.RES_SULFUR, Data.RES_SPORE]:
		var key := Vector2i(rt, 2)
		if not ore_meshes.has(key):
			ore_meshes[key] = Nature.oil_seep(key.y) if rt == Data.RES_OIL else Nature.ore_deposit(rt, 0, true)
			_ore_glow(ore_meshes[key])
		list.append([ore_meshes[key], null, true])
	for tm in tree_meshes:
		list.append([tm, null, true])
	for e in list:
		var mm: MultiMesh
		if e[2]:
			mm = _mm(e[0], 1)
			mm.set_instance_color(0, Color.WHITE)
		else:
			mm = MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = e[0]
			mm.instance_count = 1
		mm.set_instance_transform(0, Transform3D.IDENTITY)
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		if e[1] != null:
			mi.material_override = e[1]
		root.add_child(mi)
	# Tiere, Wracks, Nester, Kreaturen und die Pflanzen der übrigen Landschaften einmal bauen: später hakt es sonst
	# kurz, wenn die erste Art ihrer Sorte auftaucht
	tt.vorrat(root)
	root.add_child(HazardModels.wreck(1))
	for i in 4:
		root.add_child(HazardModels.nest(i))
	for k in world.hz.ARTEN:
		root.add_child(HazardModels.creature(k)["root"])
	busch_meshes[33] = busch_meshes.get(33, [Flora.shroom_small()])
	for v in Echt.ART:
		for bio in 5:
			for h in [0.0, 0.999]:
				var st: Array = Echt.stufen(Echt.art(v, h, bio))
				var mi := MeshInstance3D.new()
				mi.mesh = st[1]
				root.add_child(mi)
				if v in Data.DECO_ROCKS:
					foot.netz(st[1])
	_halten(root)
	get_tree().create_timer(1.5).timeout.connect(root.queue_free)


func _mm(mesh: Mesh, n: int) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = n
	return mm


func _mmi(mm: MultiMesh, vis: float, shadows: bool) -> MultiMeshInstance3D:
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.set_meta("vis", vis)
	mi.visibility_range_end = vis * Settings.view_dist
	if not shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


## Farbe der Bruchstücke rund um die Vorkommen (rostig, kupfrig, schwarz ...)
const ORE_PEB := {1: Color(0.60, 0.74, 0.95), 2: Color(1.15, 0.52, 0.24), 3: Color(0.10, 0.10, 0.11), 4: Color(1.25, 1.14, 0.92),
	5: Color(0.10, 0.09, 0.09), 6: Color(0.48, 0.90, 0.30), 7: Color(0.70, 0.44, 1.05),
	8: Color(0.88, 0.84, 1.0), 9: Color(0.55, 1.0, 1.2), 10: Color(1.25, 1.02, 0.18), 11: Color(0.18, 0.80, 0.62)}


const TREES := [0, 1, 2, 3, 6, 7, 9, 12, 14, 15, 16]     # Bäume und Riesenpilze (keine Felsen und Kristalle)
const TREE_H := 2.0
const TREE_W := 1.45

## Stamm eines Baums: x, z = Fußpunkt, y = Halbmesser
func baum_stamm(t: Vector2i, v: int) -> Vector3:
	var s := (0.8 + _h(t.x, t.y, 9) * 0.55) * (TREE_W if v in TREES else 1.0)
	var r := float(foot.STAMM.get(v, 0.2)) * s
	if Echt.hat(v):
		r = float(Echt.STAMM.get(Echt.art(v, _h(t.x, t.y, 12)), 0.2)) * (0.78 + _h(t.x, t.y, 9) * 0.50)
	return Vector3(t.x + 0.5 + (_h(t.x, t.y, 7) - 0.5) * 0.3, minf(0.42, r), t.y + 0.5 + (_h(t.x, t.y, 8) - 0.5) * 0.3)


func _build_vchunk(c: Vector2i, sofort := true) -> void:
	var e := {"nodes": [], "tiles": []}
	vchunks[c] = e
	# Bäume & Felsen
	var by_v := {}
	for t in world.deco_chunks.get(c, []):
		var v: int = world.deco_at(t)
		if v == world.NO_DECO or v >= Data.BUSCH:
			continue
		var art = Echt.art(v, _h(t.x, t.y, 12), world.biome_at(t)) if Echt.hat(v) else v
		if not by_v.has(art):
			by_v[art] = [v, []]
		by_v[art][1].append(t)
	for art in by_v:
		var v: int = by_v[art][0]
		var tiles: Array = by_v[art][1]
		var echt: bool = Echt.hat(v)
		var st: Array = Echt.stufen(art) if echt else []
		var buf := PackedFloat32Array()        # je Pflanze 12 Werte Lage und 4 Werte Farbe
		buf.resize(tiles.size() * 16)
		var tfs := []
		for i in tiles.size():
			var t: Vector2i = tiles[i]
			var s := 0.8 + _h(t.x, t.y, 9) * 0.55
			if v in Data.DECO_ROCKS:
				s = 0.9 + _h(t.x, t.y, 9) * 0.7
			var sw := s
			if v in TREES:
				# Bäume: doppelte Höhe, die Krone wächst etwas weniger in die Breite
				sw = s * TREE_W
				s *= TREE_H
				if echt:                 # gescannte Bäume sind schon im richtigen Maß
					s = 0.78 + _h(t.x, t.y, 9) * 0.50
					sw = s
			var basis := Basis(Vector3.UP, _h(t.x, t.y, 6) * TAU).scaled(Vector3(sw, s * (0.9 + _h(t.x, t.y, 4) * 0.25), sw))
			var pos := Vector3(t.x + 0.5 + (_h(t.x, t.y, 7) - 0.5) * 0.3, 0, t.y + 0.5 + (_h(t.x, t.y, 8) - 0.5) * 0.3)
			pos.y = gy(pos.x, pos.z)
			tfs.append(Transform3D(basis, pos))
			var cv := 0.85 + _h(t.x, t.y, 5) * 0.3
			var rc := Color(cv, cv, cv * 0.95)
			if not v in Data.DECO_ROCKS:
				rc = Color(1.0, 1.0, _h(t.x, t.y, 5))
			var o := i * 16
			for a in 3:                        # zeilenweise, wie MultiMesh den Puffer erwartet
				buf[o + a * 4] = basis.x[a]
				buf[o + a * 4 + 1] = basis.y[a]
				buf[o + a * 4 + 2] = basis.z[a]
				buf[o + a * 4 + 3] = pos[a]
				buf[o + 12 + a] = rc[a]
			buf[o + 15] = 1.0
			e["tiles"].append(t)
		var satz := []
		for netz in (st if echt else [tree_meshes[v]]):
			var mm := _mm(netz, tiles.size())
			mm.buffer = buf
			satz.append(mm)
		for i in tiles.size():
			deco_inst[tiles[i]] = [satz, i, 1, 0]
		if echt:
			_stufen(e, satz, Echt.WEIT_BAUM, 160.0, true)
		else:
			e["nodes"].append(_mmi(satz[0], 160.0, true))
		if v in Data.DECO_ROCKS:
			foot.add_rocks(c, st[1] if echt else tree_meshes[v], tfs, false)
	# der Rest folgt in den nächsten Bildern, damit kein einzelnes zu lang wird
	_v_rest.append([c, e, _erze])
	_v_rest.append([c, e, _unterholz])
	_v_rest.append([c, e, _cliff_rocks])
	if sofort:
		_v_weiter(1 << 30)


var _v_rest := []

## Angefangene Chunks fertig bauen; höchstens us Mikrosekunden, mindestens einen Schritt
func _v_weiter(us: int) -> void:
	var t0 := Time.get_ticks_usec()
	while not _v_rest.is_empty():
		var r: Array = _v_rest.pop_front()
		if is_same(vchunks.get(r[0]), r[1]):          # inzwischen verworfen oder neu gebaut?
			r[2].call(r[0], r[1])
			if Time.get_ticks_usec() - t0 > us:
				return


## Erzvorkommen eines Chunks
func _erze(c: Vector2i, e: Dictionary) -> void:
	var by_k := {}
	for y in range(c.y * CHUNK, c.y * CHUNK + CHUNK):
		for x in range(c.x * CHUNK, c.x * CHUNK + CHUNK):
			var ti: int = world.ix(x, y)
			var rt: int = world.res_type[ti]
			if rt == 0 or world.res_amount[ti] <= 0 or world.surveyed[ti] == 0:
				continue
			var amt := clampf(float(world.res_amount[ti]) / 1600.0, 0.2, 1.25)
			for k in (1 if rt == Data.RES_OIL else 3):
				# Variante 0/1 = Hauptbrocken, 2/3 = kleine Nebenbrocken
				var key := Vector2i(rt, world._hash(x, y, 80 + k) % 2 + (2 if k > 0 else 0))
				var s: float
				var pos: Vector3
				# Hauptbrocken stark unterschiedlich groß, Nebenbrocken lehnen sich daran an
				var hp := Vector2(x + 0.5 + (_h(x, y, 50) - 0.5) * 0.8, y + 0.5 + (_h(x, y, 60) - 0.5) * 0.8)
				if rt == Data.RES_OIL:
					s = (0.8 + _h(x, y, 30) * 0.45) * (0.5 + amt * 0.5) * 0.75
					pos = Vector3(x + 0.5, 0.0, y + 0.5)
				elif k == 0:
					s = (0.62 + pow(_h(x, y, 30), 1.8) * 0.78) * (0.55 + amt * 0.45)
					pos = Vector3(hp.x, -0.05 * s, hp.y)
				else:
					var dir := _h(x, y, 50 + k) * TAU
					var dd := 0.18 + _h(x, y, 60 + k) * 0.42
					s = (0.26 + pow(_h(x, y, 30 + k), 1.5) * 0.50) * (0.6 + amt * 0.4)
					pos = Vector3(hp.x + cos(dir) * dd, -0.03 * s, hp.y + sin(dir) * dd)
				pos.y += gy(pos.x, pos.z)
				var tilt := Basis(Vector3(_h(x, y, 90 + k) - 0.5, 0, _h(x, y, 95 + k) - 0.5).normalized() if k > 0 else Vector3.UP, 0.15 if k > 0 else 0.0)
				var basis := (tilt * Basis(Vector3.UP, _h(x, y, 40 + k) * TAU)).scaled(Vector3(s, s * (0.85 + _h(x, y, 70 + k) * 0.35), s))
				var cv := 0.85 + _h(x, y, 75 + k) * 0.3
				if not by_k.has(key):
					by_k[key] = []
				by_k[key].append([Transform3D(basis, pos), Color(cv, cv, cv), Vector2i(x, y)])
	for key in by_k:
		if not ore_meshes.has(key):
			ore_meshes[key] = Nature.oil_seep(key.y) if key.x == Data.RES_OIL else Nature.ore_deposit(key.x, key.y % 2, key.y >= 2)
			_ore_glow(ore_meshes[key])
		var list: Array = by_k[key]
		var mm := _mm(ore_meshes[key], list.size())
		for i in list.size():
			mm.set_instance_transform(i, list[i][0])
			mm.set_instance_color(i, list[i][1])
			var ti: Vector2i = list[i][2]
			if not ore_inst.has(ti):
				ore_inst[ti] = []
				e["tiles"].append(ti)
			ore_inst[ti].append([mm, i])
		e["nodes"].append(_mmi(mm, 140.0 if key.y < 2 else 70.0, key.y < 2))


## Drei oder vier Stufen eines Satzes: nah, mittel, fern, sehr fern. Auf niedrigen Grafikstufen entfällt das feinste.
func _stufen(e: Dictionary, mms: Array, weit: Array, ende: float, schatten: bool, box := AABB()) -> void:
	var fein: bool = Settings.stufe() >= 1
	var ab := 0.0
	var letzte := mms.size() - 1
	for k in letzte + 1:
		if k == 0 and not fein:
			continue
		var bis: float = weit[k] if k < letzte else ende
		var mi := _mmi(mms[k], bis, schatten and k == letzte)
		if ab > 0.0:
			mi.visibility_range_begin = ab * Settings.view_dist
			mi.set_meta("ab", ab)
		if box.size != Vector3.ZERO:
			mi.custom_aabb = box
		e["nodes"].append(mi)
		if k < letzte and schatten:         # Schatten wirft immer eine gröbere Stufe
			var ms := _mmi(mms[letzte if box.size != Vector3.ZERO else k + 1], bis, true)
			ms.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			if ab > 0.0:
				ms.visibility_range_begin = ab * Settings.view_dist
				ms.set_meta("ab", ab)
			if box.size != Vector3.ZERO:
				ms.custom_aabb = box
			e["nodes"].append(ms)
		ab = bis


## Unterholz eines Chunks: je Art ein Satz nah und einer fern, auf jeder Kachel eine große und einige kleine Pflanzen
const BUSCH_FERN := [38.0, 52.0, 74.0, 100.0]        # Reichweite nach Einstellung „Gras und Kleinpflanzen“
const BUSCH_ZAHL := [1, 1, 2, 3]
var busch_meshes := {}

func _unterholz(c: Vector2i, e: Dictionary) -> void:
	var by_v := {}
	for t in world.deco_chunks.get(c, []):
		var v: int = world.deco_at(t)
		if Data.deco_is_busch(v):
			var art = Echt.art(v, _h(t.x, t.y, 12)) if Echt.hat(v) else v
			if not by_v.has(art):
				by_v[art] = [v, []]
			by_v[art][1].append(t)
	if by_v.is_empty():
		return
	var st: int = clampi(Settings.vegetation, 0, 3)
	var zahl: int = BUSCH_ZAHL[st]
	for art in by_v:
		var v: int = by_v[art][0]
		if not busch_meshes.has(art):
			busch_meshes[art] = Echt.stufen(art) if Echt.hat(v) else [Flora.shroom_small()]
		var tiles: Array = by_v[art][1]
		var pilz: bool = v == 33
		var buf := PackedFloat32Array()
		buf.resize(tiles.size() * zahl * 16)
		var o := 0
		var lo := INF
		var hi := -INF
		for k in zahl:                 # erst alle großen Pflanzen, dann die kleinen: die Ferne kommt mit den ersten aus
			for t: Vector2i in tiles:
				var s := (0.78 + _h(t.x, t.y, 509) * 0.55) * (1.0 if k == 0 else 0.42 + _h(t.x, t.y, 520 + k) * 0.30)
				if pilz:
					s *= 1.9
				var a := _h(t.x, t.y, 511 + k) * TAU
				var px := t.x + 0.5 + (_h(t.x, t.y, 531 + k) - 0.5) * (0.50 if k == 0 else 1.05)
				var pz := t.y + 0.5 + (_h(t.x, t.y, 541 + k) - 0.5) * (0.50 if k == 0 else 1.05)
				var y := gy(px, pz)
				lo = minf(lo, y)
				hi = maxf(hi, y)
				var cs := cos(a) * s
				var sn := sin(a) * s
				var sy := s * (0.88 + _h(t.x, t.y, 551 + k) * 0.30)
				buf[o] = cs; buf[o + 2] = sn; buf[o + 3] = px
				buf[o + 5] = sy; buf[o + 7] = y - 0.01
				buf[o + 8] = -sn; buf[o + 10] = cs; buf[o + 11] = pz
				buf[o + 12] = 1.0; buf[o + 13] = 1.0; buf[o + 14] = _h(t.x, t.y, 561 + k); buf[o + 15] = 1.0
				o += 16
		var box := AABB(Vector3(c.x * CHUNK - 0.8, lo - 0.2, c.y * CHUNK - 0.8), Vector3(CHUNK + 1.6, hi - lo + 2.4, CHUNK + 1.6))
		var satz := []
		if Echt.hat(v):
			for k in 3:
				var az := tiles.size() * (zahl if k < 2 else mini(zahl, 2))
				var mm := _mm(busch_meshes[art][k], az)
				mm.buffer = buf if az == tiles.size() * zahl else buf.slice(0, az * 16)
				satz.append(mm)
			var sch: MultiMesh = null
			if Settings.shadows >= 2:
				sch = _mm(busch_meshes[art][2], tiles.size())
				sch.buffer = buf if zahl == 1 else buf.slice(0, tiles.size() * 16)
				satz.append(sch)
			_stufen(e, satz.slice(0, 3), Echt.WEIT_BUSCH, BUSCH_FERN[st], false, box)
			if sch != null:                # Schatten werfen nur die großen, mit dem einfachsten Modell
				var ms := _mmi(sch, minf(BUSCH_FERN[st], 52.0), true)
				ms.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
				ms.custom_aabb = box
				e["nodes"].append(ms)
		else:                              # Büschel kleiner Leuchtpilze
			var mm := _mm(busch_meshes[art][0], tiles.size() * zahl)
			mm.buffer = buf
			var mi := _mmi(mm, BUSCH_FERN[st], false)
			mi.custom_aabb = box
			satz.append(mm)
			e["nodes"].append(mi)
		for i in tiles.size():
			deco_inst[tiles[i]] = [satz, i, zahl, tiles.size()]
			e["tiles"].append(tiles[i])


## Gesteinston der Klippen je Landschaft (a: 0 kahl, 0.5 bewachsen, 1 verschneit)
const CLIFF_TINT := [Color(1.22, 1.10, 0.98, 0.5), Color(2.10, 0.92, 0.50, 0.0), Color(0.95, 1.12, 1.32, 1.0), Color(0.21, 0.19, 0.19, 0.0), Color(0.50, 0.55, 0.82, 0.5)]
var cliff_meshes: Array = []

func _cliff_rocks(c: Vector2i, e: Dictionary) -> void:
	if world.gen < 3:
		return
	if cliff_meshes.is_empty():
		for v in 3:
			cliff_meshes.append(Echt.stufen("klippe%d" % (v + 1)))
	var lists := [[], [], []]
	for y in range(c.y * CHUNK, c.y * CHUNK + CHUNK):
		for x in range(c.x * CHUNK, c.x * CHUNK + CHUNK):
			var t := Vector2i(x, y)
			if world.slope_at(t) != 2 or world.bau.belegt(t):
				continue
			var gx: float = gy(x + 1.0, y + 0.5) - gy(x, y + 0.5)
			var gz: float = gy(x + 0.5, y + 1.0) - gy(x + 0.5, y)
			var g := Vector2(gx, gz)
			if g.length() < 0.35:
				continue
			var up := g.normalized()                     # bergauf
			var col: Color = CLIFF_TINT[world.biome_at(t)]
			for k in 2:
				if _h(x, y, 401 + k) > (0.80 if k == 0 else 0.42):
					continue
				var along := (_h(x, y, 405 + k) - 0.5) * 1.0
				var p := Vector2(x + 0.5, y + 0.5) + up.orthogonal() * along + up * (0.10 + (_h(x, y, 409 + k) - 0.5) * 0.24)
				# bergab bis zum Fuß der Wand gehen: Blöcke stehen unten, nichts schwebt
				var low: float = gy(p.x, p.y)
				var at := p
				for st in range(1, 9):
					var q := p - up * st * 0.4
					var hq := gy(q.x, q.y)
					if hq < low - (0.02 if world.gen < 4 else 0.13):
						low = hq
						at = q
					elif st > 2:
						break
				p = at + up * 0.42
				var s := (0.72 + _h(x, y, 413 + k) * 0.50) * (1.0 if k == 0 else 0.62)
				var ang := atan2(up.x, up.y) + PI + (_h(x, y, 417 + k) - 0.5) * 0.9      # Vorderseite zeigt bergab
				var b := Basis(Vector3.UP, ang) * Basis(Vector3.RIGHT, -0.10 - _h(x, y, 421 + k) * 0.22)
				var v := (0 if _h(x, y, 425 + k) < 0.45 else (1 if _h(x, y, 425 + k) < 0.75 else 2)) if k == 0 else 1 + int(_h(x, y, 425 + k) * 2.0)
				var cv := 0.82 + _h(x, y, 429 + k) * 0.34
				lists[mini(v, 2)].append([Transform3D(b.scaled(Vector3(s, s * (0.85 + _h(x, y, 433 + k) * 0.35), s)), Vector3(p.x, low - 0.06, p.y)), Color(col.r * cv, col.g * cv, col.b * cv, col.a)])
	for v in 3:
		if lists[v].is_empty():
			continue
		var satz := []
		for netz in cliff_meshes[v]:
			var mm := _mm(netz, lists[v].size())
			for i in lists[v].size():
				mm.set_instance_transform(i, lists[v][i][0])
				mm.set_instance_color(i, lists[v][i][1])
			satz.append(mm)
		foot.add_rocks(c, cliff_meshes[v][1], lists[v].map(func(q): return q[0]), true)
		_stufen(e, satz, Echt.WEIT_BAUM, 150.0, true, satz[0].get_aabb())


func _free_vchunk(c: Vector2i) -> void:
	var e: Dictionary = vchunks[c]
	foot.drop_rocks(c)
	for n in e["nodes"]:
		n.queue_free()
	for k in e["tiles"]:
		deco_inst.erase(k)
		ore_inst.erase(k)
	vchunks.erase(c)


const BUSCH_SPLITTER := [Color(0.20, 0.34, 0.10), Color(0.60, 0.34, 0.14), Color(0.75, 0.86, 0.95), Color(0.20, 0.10, 0.08), Color(0.16, 0.40, 0.48)]
const Echt := preload("res://scripts/view3d/echt.gd")
const BIO_GRASS := [1.0, 0.34, 0.16, 0.0, 0.95]
const PEB_TINT := [Color.WHITE, Color(1.45, 0.72, 0.45), Color(1.15, 1.3, 1.5), Color(0.38, 0.35, 0.36), Color(0.62, 0.72, 0.95)]
const HERB0 := 4
const PEB0 := 9

func _build_cchunk(c: Vector2i) -> void:
	while not _c_weiter(c, CHUNK):
		pass


var _c_lauf := {}                # angefangener Chunk: {"c", "y", "turf", "lists"}

## Bodenbewuchs eines Chunks zeilenweise aufbauen; true, sobald er steht
func _c_weiter(c: Vector2i, zeilen: int) -> bool:
	if _c_lauf.get("c") != c or _c_lauf["rev"] != world.rev_bau():
		_c_lauf = {"c": c, "y": 0, "turf": [PackedFloat32Array(), PackedFloat32Array()], "lists": {}, "rev": world.rev_bau()}
	var y0: int = _c_lauf["y"]
	_c_lauf["y"] = mini(CHUNK, y0 + zeilen)
	_c_zeilen(c, y0, _c_lauf["y"], _c_lauf["turf"], _c_lauf["lists"])
	if _c_lauf["y"] < CHUNK:
		return false
	_c_fertig(c, _c_lauf["turf"], _c_lauf["lists"])
	_c_lauf = {}
	return true


## lists: Mesh-Nummer -> Puffer, je Teil 12 Werte Lage und 4 Werte Farbe
func _c_zeilen(c: Vector2i, von: int, bis: int, turf: Array, lists: Dictionary) -> void:
	var kreis: Array = world.heimat.gruen_kreis() if world.heimat != null else []
	for y in range(c.y * CHUNK + von, c.y * CHUNK + bis):
		for x in range(c.x * CHUNK, c.x * CHUNK + CHUNK):
			var ti: int = world.ix(x, y)
			if world.water[ti] == 1 or world.grid.has(Vector2i(x, y)) or world.bau.belegt(Vector2i(x, y)):
				continue
			var g: Vector4 = world.ground_at(x, y)
			var gr: float = world.heimat.gruen(Vector2(x, y), kreis) if not kreis.is_empty() else 0.0
			if gr > 0.0:
				# besserer Boden: Sand, Kies und kahle Stellen wachsen zu
				g = Vector4(g.x * (1.0 - 0.75 * gr), g.y * (1.0 - 0.85 * gr), g.z * (1.0 - 0.90 * gr), g.w * (1.0 - 0.78 * gr))
			var shore: float = smoothstep(0.2, 0.3, world.wet(x, y))
			var ore: bool = world.res_type[ti] != 0 and world.res_amount[ti] > 0 and world.surveyed[ti] == 1
			var open_g := (1.0 - g.y * 0.92) * (1.0 - g.z * 0.96) * (1.0 - g.w * 0.94) * (1.0 - shore * 0.9)
			if ore:
				open_g *= 0.10
			if world.relief[ti] != 0:
				open_g = 0.0
				if world.relief[ti] == 1:
					continue
			var bio: int = world.biome_at(Vector2i(x, y))
			if world.slope_at(Vector2i(x, y)) == 2:
				continue
			if not bio in [0, 1]:
				gr = 0.0
			open_g *= lerpf(BIO_GRASS[bio], 1.0, gr)
			if gr > 0.5:
				bio = 0
			if bio == 4 and world.relief[ti] == 0 and _h(x, y, 371) < 0.16 * minf(1.0, _veg + 0.3):
				var s := 0.5 + _h(x, y, 372) * 0.9
				_put(lists, 13, Vector3(x + _h(x, y, 373), 0, y + _h(x, y, 374)), _h(x, y, 375) * TAU, Vector3(s, s, s), Color.WHITE)
			elif bio == 2 and world.relief[ti] == 0 and _h(x, y, 371) < 0.045:
				var s := 0.18 + _h(x, y, 372) * 0.28
				_put(lists, 14, Vector3(x + _h(x, y, 373), 0, y + _h(x, y, 374)), _h(x, y, 375) * TAU, Vector3(s, s, s), Color.WHITE)
			var patchy: float = clampf(0.80 + world._wn.get_noise_2d(x * 3.1 + 400.0, y * 3.1) * 1.4, 0.35, 1.30)
			var dens := clampf(open_g * patchy, 0.0, 1.0)
			if _veg > 0.0 and dens > 0.03:
				# Rasenstück: eine Instanz je Kachel, Dichte und Trockenheit stehen in der Farbe
				var rot := int(_h(x, y, 240) * 4.0) * PI * 0.5
				var mir := -1.0 if _h(x, y, 241) < 0.5 else 1.0
				var hs := (0.85 + _h(x, y, 242) * 0.55) * (0.72 + patchy * 0.5)
				var cs := cos(rot)
				var sn := sin(rot)
				var ty := gy(x + 0.5, y + 0.5)
				var tx := 0.0
				var tz := 0.0
				if world.slope_at(Vector2i(x, y)) == 1:
					tx = gy(x + 1.0, y + 0.5) - gy(x, y + 0.5)
					tz = gy(x + 0.5, y + 1.0) - gy(x + 0.5, y)
				turf[int(_h(x, y, 243) * 2.0)].append_array(PackedFloat32Array([
					cs * mir, 0.0, sn, x + 0.5, tx * cs * mir - tz * sn * mir, 1.0, tx * sn + tz * cs, ty, -sn * mir, 0.0, cs, y + 0.5,
					clampf(g.x + g.y * 0.35, 0.0, 1.0), 0.86 + _h(x, y, 244) * 0.28, hs, dens * minf(_veg, 1.0)]))
				# Kräuter und Blumen in Gruppen
				var fl: float = world._wn.get_noise_2d(x * 2.3 - 900.0, y * 2.3 + 300.0)
				for k in (2 if bio == 0 else 0):
					var r := _h(x, y, 270 + k)
					if r > (0.36 + 0.30 * gr) * dens * minf(_veg, 1.2):
						continue
					var kind := 0
					var q := _h(x, y, 280 + k)
					if gr > 0.0 and _h(x, y, 283 + k) < gr * 0.6:
						kind = 1 if fl > 0.0 else 2             # auf gutem Boden blüht es überall
					elif g.x > 0.45:
						kind = 3 if q < 0.8 else 0
					elif fl > 0.08:
						kind = 1 if q < 0.6 else 0
					elif fl < -0.12:
						kind = 2 if q < 0.45 else 4
					else:
						kind = 0 if q < 0.6 else (3 if q < 0.8 else 4)
					var s := 0.75 + _h(x, y, 285 + k) * 0.6
					var cv := 0.85 + _h(x, y, 288 + k) * 0.3
					_put(lists, HERB0 + kind, Vector3(x + _h(x, y, 290 + k), 0, y + _h(x, y, 295 + k)), _h(x, y, 298 + k) * TAU, Vector3(s, s, s), Color(cv, cv, cv))
			# Steine: Dichte in Nestern, viele kleine und wenige große
			var nest: float = clampf(0.75 + world._wn.get_noise_2d(x * 4.0 + 77.0, y * 4.0 - 50.0) * 2.4, 0.1, 2.0)
			var np := int((g.w * 5.0 + g.y * 1.1 + g.z * 0.7 + shore * 0.9 + 0.12 + (0.0 if not ore else (0.8 if world.res_type[ti] == Data.RES_OIL else 3.2))) * nest * minf(1.0, _veg + 0.35) + _h(x, y, 300))
			var hub := Vector2(_h(x, y, 301), _h(x, y, 302))
			for k in np:
				var p := Vector2(_h(x, y, 310 + k), _h(x, y, 320 + k))
				if k % 3 != 0:
					p = p.lerp(hub, 0.55)
				var q := _h(x, y, 330 + k)
				var v := (2 if q < 0.6 else (0 if q < 0.8 else 3)) if ore else (0 if q < 0.62 else (1 if q < 0.86 else (3 if q < 0.95 else 2)))
				var sz := 0.45 + pow(_h(x, y, 340 + k), 2.5) * 1.35
				var cv := 0.62 + _h(x, y, 360 + k) * 0.5
				var col := Color(cv, cv * 0.97, cv * 0.92)
				if ore:
					col = col.lerp(ORE_PEB[world.res_type[ti]], 0.65 + _h(x, y, 365 + k) * 0.35)
				elif bio != 0:
					col = Color(col.r * PEB_TINT[bio].r, col.g * PEB_TINT[bio].g, col.b * PEB_TINT[bio].b)
				elif g.z > 0.4 or shore > 0.4:
					col = col.lerp(Color(0.95, 0.86, 0.70), 0.4)
				_put(lists, PEB0 + v, Vector3(x + p.x, -0.006 * sz, y + p.y), _h(x, y, 350 + k) * TAU, Vector3(sz, sz * (0.75 + _h(x, y, 355 + k) * 0.4), sz), col)


func _c_fertig(c: Vector2i, turf: Array, lists: Dictionary) -> void:
	var nodes := []
	for v in 2:
		var n: int = turf[v].size() / 16
		if n == 0:
			continue
		for far in 2:
			var mm := _mm(cover_meshes[far * 2 + v], n)
			mm.buffer = turf[v]
			var mi := _mmi(mm, 82.0 if far == 1 else 32.0, false)
			mi.custom_aabb = AABB(Vector3(c.x * CHUNK - 0.3, -0.1, c.y * CHUNK - 0.3), Vector3(CHUNK + 0.6, 5.5, CHUNK + 0.6))
			nodes.append(mi)
	for li in lists:
		var puffer: PackedFloat32Array = lists[li]
		var mm := _mm(cover_meshes[li], puffer.size() / 16)
		mm.buffer = puffer
		nodes.append(_mmi(mm, 60.0 if li < PEB0 else (90.0 if li == PEB0 + 3 or li == PEB0 + 1 else 42.0), li == PEB0 + 3))
	cchunks[c] = nodes


func _put(lists: Dictionary, li: int, pos: Vector3, rot: float, scl: Vector3, col: Color) -> void:
	if not lists.has(li):
		lists[li] = PackedFloat32Array()
	var c := cos(rot)
	var s := sin(rot)
	lists[li].append_array(PackedFloat32Array([c * scl.x, 0.0, s * scl.x, pos.x, 0.0, scl.y, 0.0, pos.y + gy(pos.x, pos.z), -s * scl.z, 0.0, c * scl.z, pos.z, col.r, col.g, col.b, col.a]))


# ======================================================================
# Grafikoptionen (Settings → Grafik)
# ======================================================================
const VEG_FACTOR := [0.0, 0.4, 1.0, 1.6]
var _veg := 1.0
var _view_dist := 1.0


func apply_graphics() -> void:
	if sun == null:
		return
	# Schatten
	var sh: int = Settings.shadows
	sun.shadow_enabled = sh > 0
	match sh:
		1:
			sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
			sun.directional_shadow_max_distance = 55.0
			RenderingServer.directional_shadow_atlas_set_size(1024, true)
			RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_HARD)
		2:
			sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
			sun.directional_shadow_max_distance = 90.0
			RenderingServer.directional_shadow_atlas_set_size(2048, true)
			RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW)
		3:
			sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
			sun.directional_shadow_max_distance = 130.0
			RenderingServer.directional_shadow_atlas_set_size(4096, true)
			RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM)
	# Effekte
	env.ssao_enabled = Settings.ssao
	env.glow_enabled = Settings.glow
	# Zusatz-Effekte nur mit Vulkan (Forward+): indirektes Licht, Spiegelungen, Lichtstrahlen
	var fwd: bool = not Settings.is_compat()
	env.ssil_enabled = fwd and Settings.ssao and sh >= 2
	env.ssil_radius = 3.0
	env.ssil_intensity = 0.7
	env.ssil_sharpness = 0.98
	env.ssr_enabled = fwd and sh >= 3
	env.ssr_max_steps = 48
	env.ssr_fade_in = 0.2
	env.ssr_fade_out = 2.0
	env.ssr_depth_tolerance = 0.3
	strahlen.anwenden()
	preload("res://scripts/view3d/pack4.gd").band_fsr(Settings.fsr2 > 0 and not Settings.is_compat())
	if sh >= 3:
		RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH)
	if clouds != null:
		clouds.visible = Settings.clouds
	# Gras & Sichtweite (Bodenbewuchs wird bei Bedarf neu aufgebaut)
	var vf: float = VEG_FACTOR[clampi(Settings.vegetation, 0, 3)]
	if not is_equal_approx(vf, _veg):
		_veg = vf
		for c in cchunks.keys():
			_free_cchunk(c)
		for c in vchunks.keys():
			_free_vchunk(c)
	if not is_equal_approx(Settings.view_dist, _view_dist):
		_view_dist = Settings.view_dist
		for n in get_children():
			if n is MultiMeshInstance3D and n.has_meta("vis"):
				n.visibility_range_end = float(n.get_meta("vis")) * _view_dist
				if n.has_meta("ab"):
					n.visibility_range_begin = float(n.get_meta("ab")) * _view_dist


func _free_cchunk(c: Vector2i) -> void:
	for n in cchunks[c]:
		n.queue_free()
	cchunks.erase(c)


## Bewuchs eines Chunks erneuern: Der alte bleibt stehen, bis der neue fertig ist. Sonst wäre die Wiese beim Bauen kurz kahl.
var _alt_v := {}               # Chunk -> bisheriger Eintrag aus vchunks
var _alt_c := {}               # Chunk -> bisherige Knoten aus cchunks

func _neu_v(c: Vector2i) -> void:
	_alt_v[c] = vchunks[c]
	vchunks.erase(c)


func _neu_c(c: Vector2i) -> void:
	_alt_c[c] = cchunks[c]
	cchunks.erase(c)


func _alt_v_weg(c: Vector2i) -> void:
	var e: Dictionary = _alt_v[c]
	_alt_v.erase(c)
	for n in e["nodes"]:
		n.queue_free()


func _alt_c_weg(c: Vector2i) -> void:
	for n in _alt_c[c]:
		n.queue_free()
	_alt_c.erase(c)


## Sonar hat Erz aufgedeckt: Erzbrocken und Bodenbewuchs dort neu aufbauen
func _on_surveyed(r: Rect2i) -> void:
	for y in range(r.position.y >> 4, ((r.end.y - 1) >> 4) + 1):
		for x in range(r.position.x >> 4, ((r.end.x - 1) >> 4) + 1):
			var c := Vector2i(x, y)
			if vchunks.has(c):
				_neu_v(c)
			if cchunks.has(c):
				_neu_c(c)


## Bodenplatte gelegt oder entfernt: Bewuchs, Klippensteine und die Maschinen darauf neu setzen
func _on_floor(r: Rect2i) -> void:
	for y in range(r.position.y >> 4, ((r.end.y - 1) >> 4) + 1):
		for x in range(r.position.x >> 4, ((r.end.x - 1) >> 4) + 1):
			var c := Vector2i(x, y)
			if vchunks.has(c):
				_neu_v(c)
			if cchunks.has(c):
				_neu_c(c)
	var a := Rect2(r).grow(0.6)
	for k in bnodes.keys():
		var b = bnodes[k]["b"]
		if b.type != "ship" and a.intersects(Rect2(b.kachel(), b.size)):
			_knoten_weg(k)
	_hb_rev = -1
	_bl_rev = []
	kv.neu()


func _on_tiles_changed(r: Rect2i) -> void:
	for y in range(r.position.y >> 4, ((r.end.y - 1) >> 4) + 1):
		for x in range(r.position.x >> 4, ((r.end.x - 1) >> 4) + 1):
			var c := Vector2i(x, y)
			if cchunks.has(c):
				_neu_c(c)


func _on_deco_added(t: Vector2i) -> void:
	var c := Vector2i(t.x >> 4, t.y >> 4)
	if vchunks.has(c):
		_neu_v(c)


func _on_deco_removed(t: Vector2i) -> void:
	var k := t
	if deco_inst.has(k):
		var e: Array = deco_inst[k]
		var weg := Transform3D(Basis().scaled(Vector3.ZERO), Vector3(t.x, -10, t.y))
		for mm: MultiMesh in e[0]:             # alle Stufen, beim Unterholz mehrere Pflanzen je Kachel
			for i in e[2]:
				if e[1] + i * e[3] < mm.instance_count:
					mm.set_instance_transform(e[1] + i * e[3], weg)
		deco_inst.erase(k)
	foot.remove_rock(t)


func _on_ore_depleted(t: Vector2i) -> void:
	var k := t
	if ore_inst.has(k):
		for e in ore_inst[k]:
			e[0].set_instance_transform(e[1], Transform3D(Basis().scaled(Vector3.ZERO), Vector3(t.x, -10, t.y)))
		ore_inst.erase(k)


# ======================================================================
# Förderbänder & Gegenstände
# ======================================================================
func _setup_belts() -> void:
	for bt in Data.FLAT_BELTS:
		for kind in ["straight", "curve", "links"]:
			var key: String = bt + "_" + kind
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = P4.belt_mesh(Data.tier(bt), kind != "straight", true, kind == "links")
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
			belt_mm[key] = mi


# ---------------------------------------------------------------- Bauen am Hang
## Diese Teile folgen der Neigung des Bodens, alles andere steht waagerecht auf einem Betonsockel
func _tilts(type: String) -> bool:
	if Data.is_vertical(type):
		return false
	return Data.is_flat_belt(type) or Data.is_belt(type) or Data.is_splitter(type) or Data.is_tunnel(type) or type in ["teleport_belt", "pipe", "pipe_tunnel", "rover"]


## tiefster (x) und höchster Punkt (y) des Bodens unter einer Fläche; c = Mitte, sz = Größe in Kacheln
func _ground_span(c: Vector2, sz: Vector2) -> Vector2:
	var lo := INF
	var hi := -INF
	for j in int(sz.y) + 1:
		for i in int(sz.x) + 1:
			var h := gy(c.x + clampf(i - sz.x * 0.5, -sz.x * 0.5 + 0.02, sz.x * 0.5 - 0.02), c.y + clampf(j - sz.y * 0.5, -sz.y * 0.5 + 0.02, sz.y * 0.5 - 0.02))
			lo = minf(lo, h)
			hi = maxf(hi, h)
	return Vector2(lo, hi)


func _tilt_basis(c: Vector2) -> Basis:
	return Basis(Vector3(1, gy(c.x + 0.45, c.y) - gy(c.x - 0.45, c.y), 0), Vector3(0, 1, 0), Vector3(0, gy(c.x, c.y + 0.45) - gy(c.x, c.y - 0.45), 1))


## Gebäude auf den Boden stellen
func _stand(root: Node3D, type: String, c: Vector2, sz: Vector2, dir: int, fuss := INF) -> void:
	var y := gy(c.x, c.y) if fuss == INF else fuss
	# Grundgröße nur einmal lesen: am Hang streckt _tilt_basis das Modell, sonst wüchse es bei jedem Aufruf weiter
	if not root.has_meta("grund"):
		root.set_meta("grund", root.scale)
	var sc: Vector3 = root.get_meta("grund")
	var b := Basis(Vector3.UP, -dir * PI * 0.5).scaled_local(sc)
	if world.gen >= 3 and type != "ship" and fuss == INF:
		if _tilts(type):
			b = _tilt_basis(c) * b
		elif not type in ["pole", "medium_pole", "lightning_rod"]:
			var sp := _ground_span(c, sz)
			y = sp.y + (0.015 if sp.y - sp.x > 0.05 else 0.0)
	root.transform = Transform3D(b, Vector3(c.x, y, c.y))


const AN_MAUER := ["wall", "gun_turret", "laser_turret", "missile_turret"]

func _an_mauer(t: Vector2i) -> bool:
	var n = world.building_at(t)
	return n != null and n.type in AN_MAUER


## Mauerstück an seine Nachbarn anpassen: gerade durch, Ecke, Abzweig, Kreuzung, Ende oder Teil einer breiten Mauer.
## Jeder Arm läuft von der Bodenhöhe der Mitte zu der an der Kante; dort setzt der Nachbar genauso hoch an.
## Liefert, ob sich etwas geändert hat.
func _mauer(p: Dictionary, t: Vector2i, dir: int, fuss: float) -> bool:
	var an := 0
	for k in 4:
		if _an_mauer(t + Data.DIRS[k]):
			an |= 1 << k
	var eck := 0
	for k in 4:
		var l := (k + 1) % 4
		if an & (1 << k) and an & (1 << l) and _an_mauer(t + Data.DIRS[k] + Data.DIRS[l]) and world.building_at(t + Data.DIRS[k]).type == "wall" and world.building_at(t + Data.DIRS[l]).type == "wall":
			eck |= 1 << k
	var arme := an if an != 0 else (5 << (dir % 2))         # allein: gerades Stück in Blickrichtung
	var voll := arme in [5, 10] or eck != 0                 # gerade durch oder Teil einer breiten Mauer: kein Pfeiler
	var u := Vector2(world.unten(t)) + Vector2(0.5, 0.5)
	var root: Node3D = p["root"]
	if not root.has_meta("grund"):
		root.set_meta("grund", root.scale)
	var sc: Vector3 = root.get_meta("grund")
	var y := gy(u.x, u.y) if fuss == INF else fuss
	root.transform = Transform3D(Basis.from_scale(sc), Vector3(u.x, y, u.y))
	var steig := []
	for k in 4:
		var d := Vector2(Data.DIRS[k]) * 0.5
		steig.append(clampf((gy(u.x + d.x, u.y + d.y) - y) * 2.0 / sc.y, -1.6, 1.6) if fuss == INF else 0.0)
	for k in 4:
		var a: Node3D = p["arme"][k]
		a.visible = arme & (1 << k) != 0
		var dr := Basis(Vector3.UP, -k * PI * 0.5)
		a.transform.basis = Basis(dr.x + Vector3(0, steig[k], 0), dr.y, dr.z)
		var f: Node3D = p["fuell"][k]
		f.visible = eck & (1 << k) != 0
		f.transform.basis = Basis(dr.x + Vector3(0, steig[k], 0), dr.y, dr.z + Vector3(0, steig[(k + 1) % 4], 0))
	p["pfeiler"].visible = not voll
	var form := arme | (eck << 4)
	var neu := int(root.get_meta("form", -1)) != form
	root.set_meta("form", form)
	return neu


## Auslaufband einer Maschine an das Förderband davor anpassen: Am Hang liegt es tiefer als die Maschine, und es hat
## dieselbe Stufe wie dieses Band. Container haben gegenüber noch einen Einlauf, Verwerter an jeder Seite einen.
## b: das Gebäude (null in der Bauvorschau)
func _auslauf(p: Dictionary, type: String, c: Vector2, sz: Vector2i, dir: int, fuss := INF, b = null) -> void:
	if p.has("auslauf"):
		if type == "container" and b != null:
			dir = b.aus_dir(0)
		_anschluss(p["auslauf"], p["root"].position.y, Data.front(Vector2i((c - Vector2(sz) * 0.5).round()), sz, dir), dir, fuss, b, false)
	if p.has("einlauf"):
		_anschluss(p["einlauf"], p["root"].position.y, Data.front(Vector2i((c - Vector2(sz) * 0.5).round()), sz, (dir + 2) % 4), dir, fuss, b, true)
	for k in p.get("einwurf", []).size():
		var seite := posmod(dir - k, 4)
		_anschluss(p["einwurf"][k], p["root"].position.y, Data.front(Vector2i((c - Vector2(sz) * 0.5).round()), sz, seite), (seite + 2) % 4, fuss, b, true)


## y: Höhe des Gebäudes, t: Kachel mit dem Förderband davor, dir: Laufrichtung
func _anschluss(mi: MeshInstance3D, y: float, t: Vector2i, dir: int, fuss: float, b, ein: bool) -> void:
	var m := Vector2(t) + Vector2(0.5, 0.5)
	var d := Vector2(Data.DIRS[dir]) * 0.5
	var sd := Vector2(-d.y, d.x)
	var dy := fuss - y
	var quer := 0.0
	if fuss == INF:
		dy = gy(m.x, m.y) + (gy(m.x + d.x, m.y + d.y) - gy(m.x - d.x, m.y - d.y)) * (0.5 if ein else -0.5) - y
		quer = gy(m.x + sd.x, m.y + sd.y) - gy(m.x - sd.x, m.y - sd.y)
	if dy > 0.3 or dy < -2.0:          # Rampe, Klippe oder Dach davor: kein Band kann dort anschließen
		dy = 0.0
		quer = 0.0
	var band = null
	if b != null:
		band = world.building_at(b.pos + t - b.kachel())
		band = band if band != null and Data.is_belt(band.type) else null
	var lang: float = mi.get_meta("lang", P4.AUS_LANG)
	P4.auslauf_lage(mi, dy, quer, Data.tier(band.type) if band != null else 0, lang, ein)
	if band != null and not ein:
		band.zulauf = -dy / lang


## Betonsockel bis hinunter zum tiefsten Punkt (null, wenn der Boden eben ist)
func _fundament(type: String, c: Vector2, sz: Vector2, dir := 0) -> Node3D:
	if world.gen < 3 or type in ["ship", "ark", "pole", "medium_pole", "lightning_rod", "wall"] or _tilts(type):
		return null
	var sp := _ground_span(c, sz)
	if sp.y - sp.x <= 0.05:
		return null
	var h := snappedf(sp.y - sp.x + 0.14, 0.05)
	var mi := MeshInstance3D.new()
	var laenge := sz if dir % 2 == 0 else Vector2(sz.y, sz.x)
	if type in Data.AUSLAUF or type in Data.EINWURF or (type == "container" and int(laenge.y) == 3):      # mit Aussparungen für die Bänder
		var kz := 0.0 if int(laenge.y) % 2 == 1 else -0.5
		var art: Array = [LAGER.BAND, 5] if type == "container" else ([P5.EINLAUF, 15] if type in Data.EINWURF else [P4.AUS_LANG, 1])
		mi.mesh = MeshGen.cached("fund_%d_%d_%.2f" % [art[1], int(laenge.x), h], func(): return MeshGen.platte(Vector3(laenge.x - 0.03, h, laenge.y - 0.03), 0.04, 0.03, art[0] - 0.015, 0.505, kz, art[1]))
		mi.rotation.y = -dir * PI * 0.5
	else:
		mi.mesh = MeshGen.cached("fund_%d_%d_%.2f" % [int(sz.x), int(sz.y), h], func(): return MeshGen.rbox(Vector3(sz.x - 0.03, h, sz.y - 0.03), 0.035))
	mi.material_override = M.concrete()
	mi.position = Vector3(c.x, sp.y + 0.012 - h * 0.5, c.y)
	add_child(mi)
	return mi


## Je Gegenstandsart ein MultiMesh mit echtem 3D-Modell (wird erst bei Bedarf angelegt)
## Ein Haufen: alle Teile einer Sorte, die gerade mit derselben Netzstufe gezeichnet werden
class Haufen:
	var netz: MultiMesh
	var puffer := PackedFloat32Array()     # je Teil 12 Werte (Drehung und Ort, zeilenweise)
	var n := 0


## Netzstufen einer Sorte: [Haufen, Haufen, …]; fehler[i]: Abweichung der Stufe i in Kacheln
func _sorte(id: String) -> Array:
	var st: Array = Items3D.stufen(id) if id != TABLETT else [[preload("res://scripts/view3d/lager3d.gd").tablett(), 0.0]]
	var l := []
	var fehler := PackedFloat32Array()
	for q in st:
		var h := Haufen.new()
		h.netz = MultiMesh.new()
		h.netz.transform_format = MultiMesh.TRANSFORM_3D
		h.netz.mesh = q[0]
		_platz(h, 32)
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = h.netz
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if Settings.shadows >= 2 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		l.append(h)
		fehler.append(q[1])
	sorten[id] = [l, fehler]
	return sorten[id]


func _platz(h: Haufen, n: int) -> void:
	h.netz.instance_count = n
	h.netz.visible_instance_count = 0
	var p := h.puffer
	var da := p.size() / 12
	p.resize(n * 12)
	for i in range(da, n):
		p[i * 12 + 5] = 1.0             # Teile stehen immer aufrecht: die Hochachse bleibt
	h.puffer = p


## Haufen für diese Sorte im Abstand d: die gröbste Stufe, deren Abweichung kleiner als ein Bildpunkt ist
func _haufen(id: String, d: float) -> Haufen:
	var s: Array = sorten[id] if sorten.has(id) else _sorte(id)
	var f: PackedFloat32Array = s[1]
	var i := f.size() - 1
	var grenze := d * _pixel
	while i > 0 and f[i] > grenze:
		i -= 1
	return s[0][i]


## ein einzelnes Teil hinlegen (Drehung w um die Hochachse)
func _lege(id: String, ort: Vector3, w: float) -> void:
	var h := _haufen(id, ort.distance_to(_auge))
	if (h.n + 1) * 12 > h.puffer.size():
		_platz(h, h.n * 2)
	var p := h.puffer
	var i := h.n * 12
	var c := cos(w)
	var s := sin(w)
	p[i] = c
	p[i + 2] = s
	p[i + 3] = ort.x
	p[i + 7] = ort.y
	p[i + 8] = -s
	p[i + 10] = c
	p[i + 11] = ort.z
	h.puffer = p
	h.n += 1


## Höhe einer Lage im Stapel auf dem Band
var _pile_h := {}


func _pile(id: String) -> float:
	if not _pile_h.has(id):
		_pile_h[id] = clampf(Items3D.mesh(id).get_aabb().end.y * 0.62, 0.05, 0.13)
	return _pile_h[id]


## Teile und Tragbleche in den Vertikalbändern
const TABLETT := "_tablett"
func _vertikal_teile(center: Vector2, r2: float) -> void:
	for b in world.tuerme:
		if not Data.is_vertical(b.type) or Vector2(b.kachel()).distance_squared_to(center) > r2 or (b.oben() and verdeckt(b)):
			continue
		var n: Dictionary = bnodes.get(b.get_instance_id(), {})
		var c := Vector2(b.kachel()) + Vector2(0.5, 0.5)
		var fuss: float = n["root"].position.y if n.has("root") else gy(c.x, c.y)
		var w: float = -b.dir * PI * 0.5
		var schacht: float = b.lang - 1.0
		var oben := 0.5 + schacht
		var da := []
		for it in b.items:
			var p := float(it["p"])
			if p < 0.02:
				continue
			var o: Vector3 = b.ort(it)
			var q := Vector3(c.x + o.x, fuss + o.y + 0.12, c.y + o.z)
			if p > 0.5 and p < oben:
				_lege(TABLETT, q - Vector3(0, 0.012, 0), w)
				da.append(p)
			var id: String = it["item"]
			for k in int(it["n"]):
				_lege(id, q + Vector3(0, k * _pile(id), 0), w + (0.0 if k == 0 else 0.35 * (1 - 2 * (k % 2))))
		# leere Bleche laufen in den Lücken mit
		if schacht > 0.1:
			var p := 0.5 + fposmod(b.lauf, 0.5)
			while p < oben:
				var frei := true
				for d in da:
					if absf(d - p) < 0.26:
						frei = false
						break
				if frei:
					_lege(TABLETT, Vector3(c.x, fuss + b.hoehe_bei(p) + 0.108, c.y), w)
				p += 0.5


const BandS := preload("res://scripts/buildings/belt.gd")
const BW := 13                      # Werte je Band in _bl
var _bl: Array = []                 # Bänder in Blöcken von 8 × 8 Kacheln: [Mitte, halbe Größe, [Band, …], Werte, Block]
var _bl_lage := {}                  # Band -> fertig gerechnete Lage, siehe _band()
var _bl_einzeln: Array = []         # Bänder auf Decken und Eckrampen
var _bl_rev := []
var _bl_offen := false              # ein Band steht auf noch nicht erzeugtem Gelände
var _teile_tick := -1
var _teile_auge := Vector3.INF
var _teile_basis := Basis()


## Lage eines Bandes: [Richtung, Kurve, Werte für die Teile (BW Zahlen), Lage des Bandes selbst (12 Zahlen), einzeln?]
func _band(b) -> Array:
	var t: Vector2i = b.kachel()
	var bau = world.bau
	var h00 := 0.0
	var h10 := 0.0
	var h01 := 0.0
	var h11 := 0.0
	var r = bau.rampen.get(t)
	var pl = bau.pad.get(t)
	if b.oben():
		pass                           # Teile auf Decken legt _teile_einzeln()
	elif r != null:
		h00 = bau.top_at(r, t.x, t.y)
		h10 = bau.top_at(r, t.x + 1.0, t.y)
		h01 = bau.top_at(r, t.x, t.y + 1.0)
		h11 = bau.top_at(r, t.x + 1.0, t.y + 1.0)
	elif pl != null:
		h00 = pl
		h10 = pl
		h01 = pl
		h11 = pl
	elif world.gen >= 3:
		var s: int = world.slots.get(Vector2i(t.x >> 4, t.y >> 4), 0)
		if s == 0:
			_bl_offen = true
		else:
			var hs: int = world.HS
			var i := s * hs * hs + (t.y & 15) * hs + (t.x & 15)
			h00 = world.hc[i]
			h10 = world.hc[i + 1]
			h01 = world.hc[i + hs]
			h11 = world.hc[i + hs + 1]
	var dv: Vector2i = b.dir_vec()
	var w: float = -b.dir * PI * 0.5
	var werte := PackedFloat32Array([t.x, t.y, dv.x, dv.y, roundf(cos(w)), roundf(sin(w)), b.curve, h00, h10 - h00, h01 - h00, h11 - h10 - h01 + h00, 1.0 if Data.is_tunnel(b.type) else 0.0, w])
	# das Band selbst
	var basis := Basis(Vector3.UP, w)
	var bp := Vector2(t) + Vector2(0.5, 0.5)
	var y: float
	if b.oben():
		y = b.fuss_y()
	else:
		y = gy(bp.x, bp.y)
		if world.slope_at(b.pos) == 1 or (world.gen >= 4 and world.slope_at(b.pos) == 0):
			# auf der Rampe liegt das Band schräg
			var d := Vector2(dv) * 0.5
			var sd := Vector2(-d.y, d.x)
			basis.x.y = gy(bp.x + d.x, bp.y + d.y) - gy(bp.x - d.x, bp.y - d.y)
			basis.z.y = (gy(bp.x + sd.x, bp.y + sd.y) - gy(bp.x - sd.x, bp.y - sd.y))
	return [b.dir, b.curve, werte, PackedFloat32Array([basis.x.x, basis.y.x, basis.z.x, bp.x, basis.x.y, basis.y.y, basis.z.y, y, basis.x.z, basis.y.z, basis.z.z, bp.y]),
		b.oben() or (r != null and bau.def(r).get("form", "") in ["aussen", "innen"])]          # Eckrampen sind in sich geknickt


## Alle Förderbänder neu aufstellen: nur nötig, wenn sich an ihnen, am Hallenboden oder am Blick auf eine Decke etwas ändert.
## Bänder, an denen sich nichts geändert hat, behalten ihre schon gerechnete Lage
func _baender_neu() -> void:
	if _bl_rev.is_empty() or _bl_rev[1] != world.bau.rev or _bl_offen:
		_bl_lage = {}
	_bl_offen = false
	_bl = []
	_bl_einzeln = []
	_hoch = []
	var lage := {}
	var block := {}
	var puffer := {}
	for k in belt_mm:
		puffer[k] = PackedFloat32Array()
	for b in world.buildings:
		var typ: String = b.type
		if not Data.is_belt(typ):
			continue
		var flach := Data.is_flat_belt(typ)
		if not flach and Data.is_vertical(typ):
			continue
		var l: Array = _bl_lage.get(b, [])
		if l.is_empty() or l[0] != b.dir or l[1] != b.curve:
			l = _band(b)
		lage[b] = l
		if flach:
			if b.oben():
				_hoch.append(b)
			if not b.oben() or not verdeckt(b):
				puffer[typ + ("_straight" if b.curve == 0 else ("_links" if b.curve == -1 else "_curve"))].append_array(l[3])
		if l[4]:
			_bl_einzeln.append(b)
			continue
		var w: PackedFloat32Array = l[2]
		var k := Vector2i(int(w[0]) >> 3, int(w[1]) >> 3)
		if not block.has(k):
			block[k] = _bl.size()
			_bl.append([INF, -INF, [], PackedFloat32Array(), k])
		var bl: Array = _bl[block[k]]
		bl[0] = minf(bl[0], w[7] + minf(0.0, minf(w[8], w[9])))
		bl[1] = maxf(bl[1], w[7] + maxf(0.0, maxf(w[8], w[9])))
		bl[2].append(b)
		bl[3].append_array(w)
	_bl_lage = lage
	for bl in _bl:                 # Kasten um den Block: Mitte und halbe Größe
		var u: float = bl[0] - 0.5
		var o: float = bl[1] + 1.5
		var k: Vector2i = bl[4]
		bl[0] = Vector3(k.x * 8 + 4, (u + o) * 0.5, k.y * 8 + 4)
		bl[1] = Vector3(4, (o - u) * 0.5, 4)
	for k in puffer:
		var mm: MultiMesh = belt_mm[k].multimesh
		var p: PackedFloat32Array = puffer[k]
		mm.instance_count = p.size() / 12
		if not p.is_empty():
			mm.buffer = p


## Alle Teile auf den Förderbändern an ihren Platz legen. Gezeichnet wird, was im Bild liegt (mit Rand für die Schatten),
## in der Ferne mit gröberen Netzen, deren Unterschied kleiner als ein Bildpunkt ist
func _teile_auf_baendern(center: Vector2, radius: float) -> void:
	# ohne neuen Simulationsschritt und ohne neue Blickrichtung liegt alles noch richtig
	if world.tick_no == _teile_tick and not main.paused and _auge.distance_squared_to(_teile_auge) < 0.25 and _auge_b.z.dot(_teile_basis.z) > 0.9996:
		return
	_teile_tick = world.tick_no
	_teile_auge = _auge
	_teile_basis = _auge_b
	for id in sorten:
		for h: Haufen in sorten[id][0]:
			h.n = 0
	var r2 := radius * radius
	_vertikal_teile(center, r2)
	for b in _bl_einzeln:
		_teile_einzeln(b, center, r2)
	for bl in _bl:
		var mitte: Vector3 = bl[0]
		var halb: Vector3 = bl[1]
		var weg := Vector2(maxf(0.0, absf(mitte.x - center.x) - halb.x), maxf(0.0, absf(mitte.z - center.y) - halb.z))
		if weg.length_squared() > r2 or not im_bild(mitte, halb, 5.0):
			continue
		var ganz := Vector2(absf(mitte.x - center.x) + halb.x, absf(mitte.z - center.y) + halb.z).length_squared() <= r2
		var ab := ((_auge - mitte).abs() - halb).max(Vector3.ZERO).length()
		var baender: Array = bl[2]
		var w: PackedFloat32Array = bl[3]
		# zuletzt benutzter Haufen: auf Bändern liegt meist dieselbe Sorte hintereinander
		var id := ""
		var h: Haufen = null
		var p := PackedFloat32Array()
		var n := 0
		for i in baender.size():
			var b: BandS = baender[i]
			var teile: Array = b.items
			if teile.is_empty():
				continue
			var j := i * BW
			var x := w[j]
			var z := w[j + 1]
			if not ganz and (x - center.x) * (x - center.x) + (z - center.y) * (z - center.y) > r2:
				continue
			var kurve := w[j + 6]
			var tunnel := 0.0 if w[j + 11] == 0.0 else (1.0 if b.get("mode") == "in" else -1.0)
			for it: Dictionary in teile:
				var lauf: float = it["p"]
				# im Tunnel verschwinden die Teile unter der Haube
				if tunnel != 0.0 and (lauf - 0.5) * tunnel > 0.06:
					continue
				var sorte: String = it["item"]
				if sorte != id:
					if h != null:
						h.puffer = p
						h.n = n
					id = sorte
					h = _haufen(id, ab)
					p = h.puffer
					n = h.n
				var c := w[j + 4]
				var s := w[j + 5]
				var u: float               # Ort in der Kachel, 0 … 1
				var v: float
				if kurve == 0.0:
					u = 0.5 + w[j + 2] * (lauf - 0.5)
					v = 0.5 + w[j + 3] * (lauf - 0.5)
				else:
					# in der Kurve mitdrehen
					var th := PI + lauf * PI * 0.5
					var a := 0.5 + cos(th) * 0.5
					var q := (0.5 + sin(th) * 0.5) * (-1.0 if kurve < 0.0 else 1.0)
					u = 0.5 + a * w[j + 2] - q * w[j + 3]
					v = 0.5 + a * w[j + 3] + q * w[j + 2]
					var wi := w[j + 12] - kurve * (lauf - 1.0) * PI * 0.5
					c = cos(wi)
					s = sin(wi)
				var y := 0.12
				if it.size() > 4:
					# kommt gerade aus einer Maschine: Weg über deren Auslaufband (building.gd, auslauf_weg)
					var von: Vector3 = it["v"]
					var rest := 1.0 - (lauf - von.z) * 2.0
					if rest > 0.0:
						u -= von.x * rest
						v -= von.y * rest
						y += maxf(maxf(-u, u - 1.0), maxf(-v, v - 1.0)) * b.zulauf if u < 0.0 or u > 1.0 or v < 0.0 or v > 1.0 else 0.0
				y += w[j + 7] + w[j + 8] * clampf(u, 0.0, 1.0) + w[j + 9] * clampf(v, 0.0, 1.0) + w[j + 10] * u * v
				var stapel: int = it["n"]
				if (n + stapel) * 12 > p.size():
					h.puffer = p
					_platz(h, maxi((n + stapel) * 2, 64))
					p = h.puffer
				var o := n * 12
				p[o] = c
				p[o + 2] = s
				p[o + 3] = x + u
				p[o + 7] = y
				p[o + 8] = -s
				p[o + 10] = c
				p[o + 11] = z + v
				n += 1
				if stapel > 1:
					# Stapel: Teile liegen leicht verdreht übereinander
					var hoch := _pile(id)
					var wb := atan2(s, c)
					for k in range(1, stapel):
						var wk := wb + 0.35 * (1 - 2 * (k % 2))
						o = n * 12
						p[o] = cos(wk)
						p[o + 2] = sin(wk)
						p[o + 3] = x + u
						p[o + 7] = y + k * hoch
						p[o + 8] = -sin(wk)
						p[o + 10] = cos(wk)
						p[o + 11] = z + v
						n += 1
		if h != null:
			h.puffer = p
			h.n = n
	for id in sorten:
		for h: Haufen in sorten[id][0]:
			if h.n > 0:
				h.netz.buffer = h.puffer
			if h.netz.visible_instance_count != h.n:
				h.netz.visible_instance_count = h.n


## Band auf einer Decke oder Eckrampe
func _teile_einzeln(b, center: Vector2, r2: float) -> void:
	if b.items.is_empty() or Vector2(b.kachel()).distance_squared_to(center) > r2 or (b.oben() and verdeckt(b)):
		return
	var fuss: float = b.fuss_y() if b.oben() else INF
	var tunnel: int = 0 if not Data.is_tunnel(b.type) else (1 if b.mode == "in" else -1)
	for it in b.items:
		if tunnel != 0 and (float(it["p"]) - 0.5) * tunnel > 0.06:
			continue
		var id: String = it["item"]
		var p: Vector2 = b.item_pos(float(it["p"])) / T
		if it.has("v"):
			var weg: Vector3 = it["v"]
			p -= Vector2(weg.x, weg.y) * maxf(0.0, 1.0 - (float(it["p"]) - weg.z) * 2.0)
		var w: float = -b.dir * PI * 0.5
		if b.curve != 0:
			w += -b.curve * (float(it["p"]) - 1.0) * PI * 0.5
		for k in int(it["n"]):
			_lege(id, Vector3(p.x, 0.12 + (gy(p.x, p.y) if fuss == INF else fuss) + k * _pile(id), p.y), w + (0.0 if k == 0 else 0.35 * (1 - 2 * (k % 2))))


## Schildchen über Gebäuden mit Filter: welcher Gegenstand hier durch darf
var _marken_n := 0
static var _scheibe: Texture2D


func _marken(p: Dictionary, b) -> void:
	if p.has("marken_n"):
		p["marken_n"].queue_free()
		p.erase("marken_n")
	if p["marken"].is_empty():
		return
	if _scheibe == null:
		var im := Image.create(64, 64, true, Image.FORMAT_RGBA8)
		for y in 64:
			for x in 64:
				var r := Vector2(x - 31.5, y - 31.5).length()
				var rand := clampf(1.0 - absf(r - 28.5) / 2.2, 0.0, 1.0)
				im.set_pixel(x, y, Color(0.06, 0.07, 0.09).lerp(Color(1.0, 0.72, 0.25), rand) * Color(1, 1, 1, clampf(31.0 - r, 0.0, 1.0) * 0.92))
		im.generate_mipmaps()
		_scheibe = ImageTexture.create_from_image(im)
	var n := Node3D.new()
	(p["root"] as Node3D).add_child(n)
	p["marken_n"] = n
	var sc: Vector3 = (p["root"] as Node3D).transform.basis.get_scale()
	var hoch: float = {"chest": 1.35}.get(b.type, 1.55 if Data.is_inserter(b.type) else 1.15)
	for e in p["marken"]:
		var q := Vector3(0, hoch, e[1])
		if e.size() > 3:
			q = Vector3((b.size.x if b.dir % 2 == 0 else b.size.y) * (0.5 if b.um[e[3]] else -0.5), (e[3] + 0.55) * Data.CONT_H, 0)
			q.x *= 1.06
		q /= sc
		var gr := 0.34 if e.size() < 4 else 0.52
		for k in 3 if e[2] else 2:
			var s := Sprite3D.new()
			s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			s.shaded = false
			s.render_priority = 2 + k
			s.texture = _scheibe if k == 0 else (Gfx.icon(e[0]) if k == 1 and not str(e[0]).begins_with("#") else null)
			s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
			if s.texture == null:
				var l := Label3D.new()
				l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
				l.text = "»" if e[0] == "#ueber" else "✕"
				l.modulate = Color(1.0, 0.8, 0.3) if e[0] == "#ueber" else Color(1.0, 0.3, 0.22, 0.95)
				l.outline_size = 0
				l.font_size = 96
				l.pixel_size = gr / 96.0 * (1.0 if k == 1 else 1.3) / sc.x
				l.render_priority = 2 + k
				l.position = q
				n.add_child(l)
				s.free()
				continue
			s.pixel_size = gr * (1.0 if k == 0 else 0.74) / s.texture.get_width() / sc.x
			s.position = q
			n.add_child(s)


# ======================================================================
# Laufende Aktualisierung
# ======================================================================
func update(dt: float) -> void:
	_follow_window()
	_update_camera(dt)
	_blick()
	var night: float = 1.0 - world.daylight()
	_update_light(night)
	hv.update(dt, night, Vector2(target.x, target.z), dist * 2.2 + 30.0)
	atm.update(dt, world.daylight(), fp, Vector3(main.player_vis().x / T, 0, main.player_vis().y / T) if fp else target)
	lv.collect(3)
	bv.update(dt, night)
	gv.update()
	tt.update(dt, night, Vector2(target.x, target.z), dist * 2.2 + 30.0)
	mv.update(dt, main.player_vis() / T, cam, fp)
	var ck: float = mv.cave_k
	if ck > 0.001:
		# unter Tage: kaum Tageslicht, Helmlampe an
		# Augen gewöhnen sich ans Licht: beim Blick zum Ausgang bleibt es draußen hell
		var out: float = mv.look_out
		ck *= 1.0 - 0.72 * out
		env.ambient_light_energy *= lerpf(1.0, 0.42 if fp else (1.5 if Settings.is_compat() else 0.62), ck)
		env.ambient_light_sky_contribution = lerpf(env.ambient_light_sky_contribution, 0.0, ck)
		env.ambient_light_color = env.ambient_light_color.lerp(Color(0.45, 0.50, 0.62), ck)
		sun.light_energy *= lerpf(1.0, 0.0 if not fp or Settings.shadows == 0 else 0.55, ck)
		env.fog_light_color = env.fog_light_color.lerp(Color(0.02, 0.02, 0.03), ck)
		night = maxf(night, ck)
	if main.has_method("has_module") and main.has_module("night_vision") and night > 0.05:
		env.ambient_light_color = env.ambient_light_color.lerp(Color(0.55, 0.85, 0.6), night * 0.7)
		env.ambient_light_energy += night * 1.1
	strahlen.update(dt, world.daylight())
	grading.update(dt, world.daylight())
	cloud_mat.set_shader_parameter("light", lerpf(1.0, 0.15, night))
	var pv3: Vector2 = main.player_vis() / T
	var gust: float = {"storm": 2.6, "sandstorm": 3.2}.get(world.hz.weather, 1.0)
	_wind = lerpf(_wind, lerpf(1.0, gust, world.hz.weather_k), minf(1.0, dt * 0.6))
	var pp := Vector3(pv3.x, gy(pv3.x, pv3.y), pv3.y)
	for fm in Flora.mats:
		fm.set_shader_parameter("player_pos", pp + position)
		fm.set_shader_parameter("cam_pos", cam.global_position)
		fm.set_shader_parameter("fade_r", 0.0 if fp else 3.3)
		fm.set_shader_parameter("wind", _wind)
	_stream_t -= dt
	if _stream_t <= 0.0:
		_stream_t = 0.03
		_stream_chunks(5)
	MFX.night(night)
	var center := Vector2(target.x, target.z)
	var vr := dist * 2.2 + 30.0
	_marken_n += 1
	_knoten_abgleich()
	for p in _hb_immer:
		_haus(p, dt, night, center, vr)
	for i in _hb.size():
		var bl: Array = _hb[i]
		if im_bild(bl[0], bl[1], 6.0):
			for p in bl[2]:
				_haus(p, dt, night, center, vr)
		elif (i + _marken_n) % ABSEITS == 0:
			# außerhalb des Bildes genügt es, den Stand ab und zu nachzuführen
			for p in bl[2]:
				_haus(p, dt * ABSEITS, night, center, vr)
	if _bl_rev.is_empty() or _bl_rev[0] != world.belt_version or _bl_rev[1] != world.bau.rev or (_bl_offen and _bl_rev[2] != world.slots.size()) or _hoch_anders():
		_baender_neu()
		_bl_rev = [world.belt_version, world.bau.rev, world.slots.size()]
		_teile_tick = -1
	_teile_auf_baendern(center, vr)
	kv.update(dt)
	S3.puls(night)
	tv.update(fp and not main.tube.is_empty())
	fernv.update(dt, night)
	hmv.update(dt, night)
	if not world.zentralen.is_empty():
		drv.update(dt, center, vr)
	if not world.wartungen.is_empty():
		wav.update(dt, center, vr)
	# Spielfigur
	var pr: Node3D = player_p["root"]
	var pv: Vector2 = main.player_vis()
	pr.position = Vector3(pv.x / T, main.foot_vis(), pv.y / T)
	pr.rotation.y = -main.facing
	pr.visible = not (main.outro and main.ship != null and main.ship.launch_t > 1.0) and not main.landet_noch()
	_update_rover_vis(player_p, main.fahr_art(), pr, dt, night)
	_update_remote_players(dt, night)
	Models.update_player(player_p, {"moving": main.moving, "mining": main.is_mining, "mine": main.mining_anim, "night": night, "wpn": "" if main.riding or main._swimming or not main.tube.is_empty() else main.weapon,
		"kick": main.weapon_kick, "sit": main.riding, "phase": main.walk_vis() / TAU, "climb": main.climb, "weg": _hieb_abstand(player_p, pr, main.is_mining, dt), "swim": main.swim,
		"tube": main.tube_pitch if not main.tube.is_empty() else INF, "jet": main.jet_code(), "vy": main.vy, "land": main.landung}, dt)
	_jet_fx(player_p, dt)
	_swim_fx(player_p, pr, main.swim, main.moving, dt)
	fp_bob = main.walk_vis()
	if player_p.get("jet_neu", false):
		player_p["jet_neu"] = false
		_shadow_only_state.erase(pr.get_instance_id())
	_set_shadow_only(pr, fp and foto == null)
	PILOT.xray(player_p, not fp)
	for k in ["rover", "auto"]:
		if player_p.has(k):
			_set_shadow_only(player_p[k]["root"], fp and foto == null)
	clouds.visible = not fp
	stv.update(fp)


# ---------------------------------------------------------------- Was liegt im Bild?
var _kegel: Array[Plane] = []       # Seiten des Sichtkegels, Außenseite positiv (in Koordinaten dieser Ansicht)
var _auge := Vector3.ZERO           # Kamera
var _auge_b := Basis()
var _pixel := 0.001                 # Größe eines Bildpunkts je Kachel Abstand


func _blick() -> void:
	var k := get_viewport().get_camera_3d()
	if k == null:
		k = cam
	var o := global_position
	_auge = k.global_position - o
	_auge_b = k.global_basis
	_pixel = 2.0 * tan(deg_to_rad(k.fov) * 0.5) / maxf(200.0, get_window().size.y)
	_kegel.clear()
	for e in k.get_frustum():
		_kegel.append(Plane(e.normal, e.d - e.normal.dot(o)))


## Liegt der Kasten (Mitte, halbe Größe) im Bild? rand: so weit darf er daneben liegen (Schatten)
func im_bild(m: Vector3, h: Vector3, rand: float) -> bool:
	for e in _kegel:
		if e.distance_to(m) > e.normal.abs().dot(h) + rand:
			return false
	return true


# ---------------------------------------------------------------- Gebäude
const HB := 3                       # Gebäude in Blöcken von 8 × 8 Kacheln
const ABSEITS := 8                  # Blöcke außerhalb des Bildes: nur jedes achte Mal
var _hb: Array = []                 # [Mitte, halbe Größe, [Teile-Dictionary, …]]
var _hb_immer: Array = []           # Schiff und Geschütze
var _hb_rev := -1
var _mit_rev: Array = []            # Gebäude, deren Modell sich ändern kann (Stapel, Vertikalbänder)


## Knoten anlegen und entfernen, sobald sich am Gebäudebestand etwas geändert hat
func _knoten_abgleich() -> void:
	for b in _mit_rev:
		var id: int = b.get_instance_id()
		if bnodes.has(id) and int(bnodes[id]["rev"]) != b.rev:
			# gestapelt oder Ebene gewechselt: Modell neu aufstellen
			_knoten_weg(id)
			_hb_rev = -1
	if _hb_rev == world.haus_n:
		return
	_hb_rev = world.haus_n
	_mit_rev = []
	_hb = []
	_hb_immer = []
	var seen := {}
	var block := {}
	for b in world.buildings:
		if Data.is_flat_belt(b.type) or b.type == "road":
			continue
		var id: int = b.get_instance_id()
		seen[id] = true
		if not bnodes.has(id):
			_knoten(b)
		var p: Dictionary = bnodes[id]
		if p.has("rev"):
			_mit_rev.append(b)
		if b.type in ["ship", "gun_turret", "laser_turret", "missile_turret"]:
			_hb_immer.append(p)
			continue
		var q: Vector2i = b.kachel()
		var k := Vector2i(q.x >> HB, q.y >> HB)
		if not block.has(k):
			block[k] = _hb.size()
			_hb.append([Vector3(INF, INF, INF), Vector3(-INF, -INF, -INF), []])
		var bl: Array = _hb[block[k]]
		var y: float = p["base"].y
		bl[0] = (bl[0] as Vector3).min(Vector3(q.x - 1.0, y - 1.0, q.y - 1.0))
		bl[1] = (bl[1] as Vector3).max(Vector3(q.x + b.size.x + 1.0, y + 7.0, q.y + b.size.y + 1.0))
		bl[2].append(p)
	for bl in _hb:
		var mn: Vector3 = bl[0]
		var mx: Vector3 = bl[1]
		bl[0] = (mn + mx) * 0.5
		bl[1] = (mx - mn) * 0.5
	for id in bnodes.keys():
		if not seen.has(id):
			_knoten_weg(id)


## Dunkle Leuchten ganz aus der Szene nehmen, sonst rechnet die Grafikkarte sie in jedem Bildpunkt mit
func _licht_an(l: Light3D) -> void:
	var an := l.light_energy > 0.0
	if l.visible != an:
		l.visible = an


func _knoten_weg(id: int) -> void:
	bnodes[id]["root"].queue_free()
	if bnodes[id].get("fund") != null:
		bnodes[id]["fund"].queue_free()
	bnodes.erase(id)


## Bauarten, die ohne Arbeit ganz stillstehen (geprüft, siehe _haus)
static func _ruhig(b) -> bool:
	return b.nutzt and b.type != "recycler" or b.type in ["chest", "container"] or Data.is_pole(b.type)


## ein Gebäude bewegen und beleuchten
func _haus(p: Dictionary, dt: float, night: float, center: Vector2, vr: float) -> void:
	var b = p["b"]
	var schiff: bool = b.type == "ship"
	if schiff and not b.launching:
		p["root"].position = p["base"]
	if b.oben():
		var frei := not verdeckt(b)
		if p["root"].visible != frei:
			p["root"].visible = frei
		if not frei:
			return
	var weit: float = (p["kachel"] as Vector2).distance_to(center)
	if not schiff and weit >= vr:
		return
	# Maschinen, die seit einer Weile stillstehen, führt die Ansicht nur jedes sechste Bild nach. Das gilt nur für Bauarten,
	# an denen sich im Stillstand nichts bewegt: Windräder, Pumpen und Fahnen ruckeln sonst
	if p.has("fx") and p.get("dir", b.dir) == b.dir and _ruhig(b):
		p["ruhe"] = 0 if b.working or b.hit_t > 0.0 else int(p.get("ruhe", 0)) + 1
		if p["ruhe"] > 60:
			p["dt"] = float(p.get("dt", 0.0)) + dt
			if (_marken_n + int(p["kachel"].x) * 7 + int(p["kachel"].y) * 3) % 6 != 0:
				return
			dt = p["dt"]
		p["dt"] = 0.0
	if b.type == "bed":
		p["wer"] = hmv.schlaeft
	Models.update(p, b, dt, night)
	S3.update(p, b)
	if int(p.get("dir", b.dir)) != b.dir and (b.type == "hypertube" or Data.is_inserter(b.type)):
		_stand(p["root"], b.type, b.center_px() / T, Vector2(b.size), b.dir, b.fuss_y() if b.oben() else INF)
	p["dir"] = b.dir
	if b.type == "wind_turbine":
		_kamera_frei(p, dt)
	if schiff:
		foot.set_wreck(p["wreck"]["root"].visible, transform.affine_inverse() * p["wreck"]["root"].global_transform)
	p["marken_t"] -= 1
	if p["marken_t"] <= 0:
		p["marken_t"] = 12
		if (p.has("auslauf") or p.has("einwurf")) and p.get("an_rev") != world.rev_bau():
			p["an_rev"] = world.rev_bau()          # nur wenn irgendwo gebaut wurde
			_auslauf(p, b.type, b.center_px() / T, b.size, b.dir, b.fuss_y() if b.oben() else INF, b)
		if p.has("pfeiler") and p.get("an_rev") != world.rev_bau():
			p["an_rev"] = world.rev_bau()
			if _mauer(p, b.pos, b.dir, b.fuss_y() if b.oben() else INF):
				foot.vergiss(b)
		var mk: Array = b.marken()
		if p.get("marken", []) != mk:
			p["marken"] = mk
			_marken(p, b)
		if p.has("fx"):
			MFX.abnutzung(p, b, weit * weit < 1900.0)
	if not b.mods.is_empty() and p.get("mods") != b.mods:
		_modulkasten(p, b)
	if p.has("fx"):
		MFX.update(p, b, dt, night, weit * weit < 1900.0)
	if p.has("light"):
		_licht_an(p["light"])
	if b.type in ["gun_turret", "laser_turret", "missile_turret"] and int(p.get("shots", 0)) != b.shots:
		p["shots"] = b.shots
		if not b.target.is_empty():
			var dirv: Vector2 = Vector2.from_angle(b.aim)
			var hoch: float = 0.0 if not b.oben() else b.fuss_y() - gy(b.center_px().x / T, b.center_px().y / T)
			if b.type == "missile_turret":
				hv.rakete(b.center_px() + dirv * 30.0, b.target["pos"], 1.7 + hoch)
				Sfx.play_at("rakete", b.center_px(), 0.85, 0.12)
				return
			hv.shot(b.center_px() + dirv * (39.0 if Data.big else 26.0), b.target["pos"], b.laser, (1.55 if Data.big else 1.05) + hoch)
			Sfx.play_at("laser" if b.laser else "shot", b.center_px(), 0.6, 0.15)


## Kasten an der Ecke eines Produktionsgebäudes: zeigt die eingesetzten Module als Leuchtstäbe in ihrer Farbe
func _modulkasten(p: Dictionary, b) -> void:
	p["mods"] = b.mods.duplicate()
	if p.has("kasten"):
		p["kasten"].queue_free()
		p.erase("kasten")
	var drin: Array = b.mods.filter(func(m): return m != "")
	if drin.is_empty():
		return
	var root: Node3D = p["root"]
	var n := Node3D.new()
	var br: float = 0.10 + 0.085 * b.mods.size()
	M.rbox(n, Vector3(br, 0.46, 0.20), P4.dk(), Vector3(0, 0.23, 0), 0.03)
	M.rbox(n, Vector3(br + 0.03, 0.05, 0.23), P4.hull(), Vector3(0, 0.045, 0), 0.016)
	for i in b.mods.size():
		var x: float = (i - (b.mods.size() - 1) * 0.5) * 0.085
		var id: String = b.mods[i]
		var m := P4.black()
		var st := 0
		if id != "":
			m = M.emissive(Data.MODUL_FARBE[Data.MODULE[id]["art"]], 2.0)
			st = Data.MODULE[id]["stufe"]
		for z in [-1, 1]:
			M.rbox(n, Vector3(0.060, 0.30, 0.012), P4.black(), Vector3(x, 0.265, z * 0.099), 0.006)
			for k in st:
				P4.off(M.rbox(n, Vector3(0.036, 0.070, 0.012), m, Vector3(x, 0.170 + k * 0.095, z * 0.106), 0.005))
		P4.off(M.rbox(n, Vector3(0.044, 0.014, 0.13), m, Vector3(x, 0.462, 0), 0.005))
	var g := Vector2(b.size if b.dir % 2 == 0 else Vector2i(b.size.y, b.size.x)) * 0.5
	var sk: Vector3 = root.basis.get_scale()
	n.position = Vector3((g.x - br * 0.68 - 0.04) / sk.x, 0.0, (g.y - 0.18) / sk.z)
	n.scale = Vector3.ONE * 1.35 / sk
	root.add_child(n)
	p["kasten"] = n


## 3D-Modell eines Gebäudes aufstellen
func _knoten(b) -> void:
	var p := Models.build(b.type, b)
	var root: Node3D = p["root"]
	var c: Vector2 = b.center_px() / T
	_stand(root, b.type, c, Vector2(b.size), b.dir, b.fuss_y() if b.oben() else INF)
	if b.type == "wall":
		_mauer(p, b.pos, b.dir, b.fuss_y() if b.oben() else INF)
		p["an_rev"] = world.rev_bau()
	p["base"] = root.position
	p["b"] = b
	add_child(root)
	p["fund"] = _fundament(b.type, c, Vector2(b.size), b.dir) if not b.oben() else null
	_auslauf(p, b.type, c, b.size, b.dir, b.fuss_y() if b.oben() else INF, b)
	if b.type != "ship":
		MFX.attach(p, b.type)
	if "rev" in b:
		p["rev"] = b.rev
	p["kachel"] = Vector2(b.kachel())
	p["marken_t"] = bnodes.size() % 12
	bnodes[b.get_instance_id()] = p


## Aufprall der Spitzhacke auf Kachel t: Splitter dort, wo die Spitze trifft
func mine_hit(t: Vector2i) -> void:
	var w = main.world
	var dv: int = w.deco_at(t)
	var ziel := Vector2(t.x + 0.5, t.y + 0.5)
	var root: Node3D = player_p["root"]
	var von := Vector2(root.position.x, root.position.z)
	var r2 := (ziel - von).normalized()
	var dir := Vector3(r2.x, 0, r2.y)
	var pos := Vector3(ziel.x, 0, ziel.y)
	var art := "erz"
	var col := Color(0.42, 0.40, 0.37)
	if Data.deco_is_busch(dv):
		art = "holz"
		col = Color(0.20, 0.34, 0.10) if w.biome_at(t) == 0 else (BUSCH_SPLITTER[w.biome_at(t)] as Color)
		pos.y = foot.land(pos.x, pos.z) + 0.20
	elif dv != w.NO_DECO and Data.deco_is_tree(dv):
		art = "holz"
		col = Color(0.50, 0.36, 0.22)
		pos -= dir * minf(0.14, von.distance_to(ziel) * 0.5)
		pos.y = foot.land(pos.x, pos.z) + 0.24
	elif dv != w.NO_DECO:
		art = "stein"
		var a := root.position + Vector3(0, PILOT.HIEB_HOCH * PLAYER_SCALE, 0)
		var blick := dir
		if fp:
			a = cam.position
			blick = (-cam.global_transform.basis.z).rotated(cam.global_transform.basis.x, -0.16)      # die Hacke trifft etwas unter dem Fadenkreuz
		var nah := foot.front(a, blick, 1.2)
		if nah >= 1.19:
			nah = maxf(von.distance_to(ziel) - 0.35, 0.2)
		pos = a + blick * maxf(nah - 0.02, 0.12)
	else:
		var rt: int = w.resource_type(t)
		col = (Data.RES_COLOR.get(rt, col) as Color).darkened(0.35)
		if rt == Data.RES_STONE or rt == Data.RES_COAL:
			art = "stein"
		if not fp:      # vor den Füßen, wo die Spitze aufkommt; in der Ego-Ansicht auf der angepeilten Kachel
			pos = Vector3(von.x, 0, von.y) + dir * minf(von.distance_to(ziel), 0.62)
		pos.y = foot.land(pos.x, pos.z) + 0.10
	hv.chips(pos, -dir * 0.8, col, art)


## Wie weit die Figur beim Schlagen zurücktritt (Meter im Figurenmaßstab), damit die Spitze den Stein trifft.
## Nur die Darstellung rückt, die Spielerposition bleibt.
func _hieb_abstand(p: Dictionary, root: Node3D, an: bool, dt: float) -> float:
	if not an:
		p["weg_t"] = 0.0
		return 0.0
	p["weg_t"] = float(p.get("weg_t", 0.0)) - dt
	if p["weg_t"] <= 0.0:
		p["weg_t"] = 0.12
		var dir := Vector3(cos(root.rotation.y), 0, -sin(root.rotation.y))
		var weit := PILOT.HIEB_WEIT * PLAYER_SCALE
		var weg := clampf(weit - foot.front(root.position + Vector3(0, PILOT.HIEB_HOCH * PLAYER_SCALE, 0), dir, weit), 0.0, 0.48)
		while weg > 0.02:      # hinter der Figur muss Platz sein
			var q := root.position - dir * weg
			if not main._voll(Vector2i(floori(q.x), floori(q.z))) and not foot.im_weg(q.x, q.z, 0.15, root.position.y) and not foot.wall(q.x, q.z, root.position.y) and absf(foot.feet(q.x, q.z) - root.position.y) < 0.12:
				break
			weg -= 0.1
		p["weg_v"] = maxf(weg, 0.0) / PLAYER_SCALE
	return p["weg_v"]


var _shadow_only_state := {}


## In der Ego-Sicht: eigene Figur unsichtbar, wirft aber weiter Schatten
func _set_shadow_only(n: Node, on: bool) -> void:
	var id := n.get_instance_id()
	if _shadow_only_state.get(id, false) == on:
		return
	_shadow_only_state[id] = on
	for c in n.find_children("*", "GeometryInstance3D", true, false):
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if on else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for c in n.find_children("*", "Label3D", true, false):
		c.visible = not on


# ======================================================================
# Mitspieler
# ======================================================================
var remote := {}     # Peer-ID -> Modell-Dictionary


func _update_remote_players(dt: float, night: float) -> void:
	var me: int = Net.my_id()
	for id in remote.keys():
		if not Net.players.has(id) or id == me or not Net.is_multi():
			remote[id]["root"].queue_free()
			remote.erase(id)
	if not Net.is_multi():
		return
	for id in Net.players:
		if id == me:
			continue
		var pl: Dictionary = Net.players[id]
		if not remote.has(id):
			var col: Color = pl["color"]
			var p := Models.player(col)
			p["root"].scale = Vector3.ONE * PLAYER_SCALE
			add_child(p["root"])
			var lb := Label3D.new()
			lb.text = pl["name"]
			lb.font_size = 40
			lb.outline_size = 10
			lb.pixel_size = 0.006
			lb.modulate = col.lightened(0.3)
			lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			lb.no_depth_test = true
			lb.position = Vector3(0, 2.4, 0)
			p["root"].add_child(lb)
			p["label"] = lb
			p["vis_pos"] = pl["pos"]
			remote[id] = p
		var rp: Dictionary = remote[id]
		rp["label"].text = pl["name"]
		var target: Vector2 = pl["pos"]
		var vp: Vector2 = rp["vis_pos"]
		if vp.distance_to(target) > T * 8.0:
			vp = target
		vp = vp.lerp(target, minf(1.0, dt * 12.0))
		rp["vis_pos"] = vp
		var root: Node3D = rp["root"]
		var fly: Vector2 = pl.get("fly", Vector2.ZERO)
		if fly != Vector2.ZERO:
			vp = (rp["vis_pos"] as Vector2).lerp(target, minf(1.0, dt * 10.0)) if vp != target else target
		var fy: float = foot.feet(vp.x / T, vp.y / T) if fly == Vector2.ZERO else fly.x
		var fo: float = rp.get("foot", fy)
		var fn: float = fy if absf(fy - fo) > 3.0 else (move_toward(fo, fy, dt * (3.2 if fy > fo else 6.0)) if fly == Vector2.ZERO else lerpf(fo, fy, minf(1.0, dt * 12.0)))
		rp["foot"] = fn
		# Springen und Jetpack der Mitspieler: Steigtempo und Aufkommen aus der Höhe ablesen
		var jc: int = pl.get("jet", 0)
		var flog: bool = rp.get("flog", false)
		rp["vy"] = lerpf(float(rp.get("vy", 0.0)), (fn - fo) / maxf(dt, 0.001), minf(1.0, dt * 14.0)) if jc & 4 else 0.0
		rp["land"] = 0.7 if flog and not jc & 4 else maxf(0.0, float(rp.get("land", 0.0)) - dt * 3.2)
		rp["flog"] = jc & 4 != 0
		rp["climb"] = move_toward(float(rp.get("climb", 0.0)), 1.0 if fn - fo > dt * 0.8 and fly == Vector2.ZERO else 0.0, dt * 5.0)
		root.position = Vector3(vp.x / T, fn, vp.y / T)
		root.rotation.y = lerp_angle(root.rotation.y, -float(pl["facing"]), minf(1.0, dt * 12.0))
		if pl["mining"]:
			if float(rp.get("mine_pause", 9.0)) > 0.3:
				rp["mine_vis"] = main.MINE_START
			rp["mine_vis"] = float(rp.get("mine_vis", 0.0)) + dt * main.MINE_RATE
			rp["mine_pause"] = 0.0
		else:
			rp["mine_pause"] = float(rp.get("mine_pause", 9.0)) + dt
		_update_rover_vis(rp, int(pl.get("riding", 0)), root, dt, night)
		var ride: bool = int(pl.get("riding", 0)) > 0
		var sw: float = 0.0 if ride or fly != Vector2.ZERO else foot.swim(vp.x / T, vp.y / T)
		_swim_fx(rp, root, sw, pl["moving"], dt)
		Models.update_player(rp, {"moving": pl["moving"], "mining": pl["mining"], "mine": rp.get("mine_vis", 0.0), "night": night, "wpn": "" if ride or sw > 0.5 else str(pl.get("weapon", "")),
			"kick": 0.0, "sit": ride, "phase": -1.0, "climb": rp["climb"], "weg": _hieb_abstand(rp, root, pl["mining"], dt), "swim": sw,
			"tube": fly.y if fly != Vector2.ZERO and fly.y < 50.0 else INF, "jet": jc, "vy": rp["vy"], "land": rp["land"]}, dt)
		_jet_fx(rp, dt)
		PILOT.xray(rp, not fp, (pl["color"] as Color).lightened(0.35))


## Staubring beim Aufkommen; hart = 0..1
func landestaub(p: Vector2, y: float, hart: float) -> void:
	hv.staubring(Vector3(p.x, y + 0.04, p.y), hart)


## Strahl der Düsen: wirbelt dicht über dem Boden Staub auf
func _jet_fx(p: Dictionary, dt: float) -> void:
	var c: int = int(p.get("jet_c", 0))
	if not c & 8:
		return
	p["wirbel"] = float(p.get("wirbel", 0.0)) - dt
	var pr: Vector3 = p["root"].position
	var hoch := pr.y - foot.feet(pr.x, pr.z, 0.1)
	if hoch < 1.6 and p["wirbel"] <= 0.0:
		p["wirbel"] = 0.11
		hv.staubring(Vector3(pr.x, pr.y - hoch + 0.04, pr.z), 0.42 * (1.0 - hoch / 1.6))


## Kringel und Spritzer um eine schwimmende Figur
func _swim_fx(p: Dictionary, root: Node3D, sw: float, moving: bool, dt: float) -> void:
	if sw < 0.2 and not p.has("ringe"):
		return
	if not p.has("ringe"):
		var l := []
		for i in 5:
			var mi := MeshInstance3D.new()
			var pm := PlaneMesh.new()
			pm.size = Vector2.ONE
			mi.mesh = pm
			var m := _unshaded(Color(0.85, 0.95, 1.0, 0.0))
			m.albedo_texture = M.tex("res://assets/fx/ring.png")
			mi.material_override = m
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visible = false
			add_child(mi)
			l.append([mi, 9.0])
		p["ringe"] = l
		p["ring_t"] = 0.0
		p["ring_i"] = 0
	p["ring_t"] = float(p["ring_t"]) - dt * (2.2 if moving else 0.8)
	var hoch: float = root.position.y + foot.TIEF * sw + 0.025
	if sw > 0.25 and p["ring_t"] <= 0.0 and not (fp and is_same(p, player_p)):
		p["ring_t"] = 1.0
		var q: Array = p["ringe"][p["ring_i"]]
		p["ring_i"] = (int(p["ring_i"]) + 1) % 5
		q[1] = 0.0
		q[0].position = Vector3(root.position.x, hoch, root.position.z)
		if moving and sw > 0.5 and root.visible:
			var vorn := Vector3(cos(root.rotation.y), 0, -sin(root.rotation.y))
			hv.spritzer(Vector3(root.position.x, hoch, root.position.z) + vorn * 0.42, vorn)
	for q in p["ringe"]:
		q[1] += dt / 1.9
		q[0].visible = q[1] < 1.0
		if q[0].visible:
			var s: float = 0.5 + 1.1 * sqrt(q[1])
			q[0].scale = Vector3(s, 1, s)
			q[0].material_override.albedo_color.a = 0.17 * (1.0 - q[1]) * minf(1.0, q[1] * 8.0)


## Rover unter der Spielfigur einblenden (eigene Figur und Mitspieler)
func _update_rover_vis(p: Dictionary, art: int, root: Node3D, dt: float, night: float) -> void:
	var name: String = ["", "rover", "auto"][art]
	if art > 0 and not p.has(name):
		var neu := Models.build("rover" if art == 1 else "car")
		if neu.has("status"):
			neu["status"].queue_free()
		add_child(neu["root"])
		p[name] = neu
		p["rover_last"] = root.position
	for k in ["rover", "auto"]:
		if p.has(k):
			p[k]["root"].visible = k == name and root.visible
	# im Auto sitzt man hinter dunklem Glas
	if p.has("meshes") and bool(p.get("im_auto", false)) != (art == 2):
		p["im_auto"] = art == 2
		for mi: MeshInstance3D in p["meshes"]:
			mi.visible = art != 2
	if art == 0:
		return
	var rv: Dictionary = p[name]
	var spd: float = root.position.distance_to(p["rover_last"]) / maxf(dt, 0.001)
	p["rover_last"] = root.position
	var yaw_r: float = lerp_angle(float(p.get("rover_yaw", root.rotation.y)), root.rotation.y, minf(1.0, dt * 10.0))
	p["rover_yaw"] = yaw_r
	root.rotation.y = yaw_r
	# am Hang neigt sich der Rover mit
	var nb := Basis(Vector3.UP, yaw_r).scaled_local(Models.vis_scale("rover" if art == 1 else "car"))
	if world.gen >= 3:
		var tb := _tilt_basis(Vector2(root.position.x, root.position.z))
		var alt: Vector2 = p.get("rover_tilt", Vector2.ZERO)
		alt = alt.lerp(Vector2(clampf(tb.x.y, -0.7, 0.7), clampf(tb.z.y, -0.7, 0.7)), minf(1.0, dt * 8.0))
		p["rover_tilt"] = alt
		nb = Basis(Vector3(1, alt.x, 0), Vector3(0, 1, 0), Vector3(0, alt.y, 1)) * nb
	rv["root"].transform = Transform3D(nb, root.position)
	if art == 2:
		Models.P11.fahren(rv, spd, dt, night, spd < float(p.get("auto_v", 0.0)) - 0.05)
		p["auto_v"] = spd
	else:
		Models.update_rover(rv, spd, dt, night, world.time)


var _ore_night := -1.0
var _wind := 1.0

## schwaches Eigenlicht der Erzbrocken in der Nacht
func _ore_glow(m: Mesh) -> void:
	var mt := m.surface_get_material(0) as ShaderMaterial
	if mt != null:
		mt.set_shader_parameter("night", maxf(_ore_night, 0.0))


func _update_light(night: float) -> void:
	var day: float = 1.0 - night
	var ph: float = fmod(world.time, world.DAY_LENGTH) / world.DAY_LENGTH
	# Sonne wandert, nachts schwaches bläuliches Mondlicht
	var elev := lerpf(0.35, 0.85, day)
	sun.rotation = Vector3(-elev, ph * TAU * 0.5 + 0.6, 0)
	sun.light_energy = lerpf(0.62, 0.95, day)
	sun.light_color = Color(0.66, 0.76, 1.0).lerp(Color(1.0, 0.96, 0.88), day)
	env.ambient_light_color = Color(0.46, 0.54, 0.72).lerp(Color(0.6, 0.65, 0.72), day)
	env.ambient_light_energy = lerpf(1.35, 1.08, day)
	env.background_color = Color(0.03, 0.04, 0.08).lerp(Color(0.55, 0.68, 0.8), day)
	env.fog_light_color = Color(0.05, 0.06, 0.12).lerp(Color(0.55, 0.62, 0.7), day)
	# nachts kommt das Umgebungslicht aus der (bläulichen) Grundfarbe, nicht vom dunklen Himmel
	env.ambient_light_sky_contribution = lerpf(0.0, 0.75, day)
	night = maxf(night, mv.cave_k if mv != null else 0.0)
	if absf(night - _ore_night) > 0.01:
		if mv != null:
			(mv.shroom_mesh.surface_get_material(0) as ShaderMaterial).set_shader_parameter("night", lerpf(0.45, 1.0, night))
		_ore_night = night
		terrain_mat.set_shader_parameter("night", night)
		for fm in Flora.mats:
			fm.set_shader_parameter("night", night)
		for m in ore_meshes.values():
			_ore_glow(m)
	if fp:
		env.fog_density = 0.0075
		env.fog_aerial_perspective = 0.6
	else:
		env.fog_density = 0.0018
		env.fog_aerial_perspective = 0.35


var fp_leer := false           # Das Fadenkreuz trifft nichts (Himmel, Ferne)
var foto = null                # Fotomodus steuert die Kamera (foto.gd)


func _update_camera(dt: float) -> void:
	if foto != null:
		foto.kamera(dt)
		return
	if fp:
		_update_fp_camera(dt)
		return
	cam.fov = FOV
	cam.near = 0.3
	tilt = lerpf(tilt, tilt_target, minf(1.0, dt * 8.0))
	yaw = lerp_angle(yaw, yaw_target, minf(1.0, dt * 7.0))
	var th := deg_to_rad(tilt)
	var off := Vector3(sin(yaw) * sin(th), cos(th), cos(yaw) * sin(th)) * dist
	cam.position = target + off
	cam.basis = Basis.looking_at(-off, Vector3(-sin(yaw), 0, -cos(yaw)) if tilt < 1.0 else Vector3.UP)
	# Sichtbereich für die Minikarte
	var vs := get_viewport().get_visible_rect().size
	var mn := Vector2(INF, INF)
	var mx := Vector2(-INF, -INF)
	for c in [Vector2.ZERO, Vector2(vs.x, 0), Vector2(0, vs.y), vs]:
		var p := ground_hit(c)
		mn = mn.min(p)
		mx = mx.max(p)
	world.view_rect = Rect2(mn * T, (mx - mn) * T)


# ---------------------------------------------------------------- Ego-Ansicht
func set_fp(on: bool) -> void:
	fp = on
	if on:
		yaw_target = yaw
		fp_pitch = -0.12
	else:
		yaw_target = roundf(yaw / (PI * 0.5)) * PI * 0.5
		_set_shadow_only(player_p["root"], false)
		for k in ["rover", "auto"]:
			if player_p.has(k):
				_set_shadow_only(player_p[k]["root"], false)
		if vm != null:
			vm.visible = false


func fp_look(rel: Vector2) -> void:
	var sens: float = 0.0025 * Settings.mouse_sens
	yaw = wrapf(yaw - rel.x * sens, 0.0, TAU)
	yaw_target = yaw
	fp_pitch = clampf(fp_pitch - rel.y * sens * (-1.0 if Settings.invert_y else 1.0), -1.45, 1.3)


# ---------------------------------------------------------------- Arme, Spitzhacke und Waffen (Ego-Ansicht)
const PILOT := preload("res://scripts/view3d/pilot.gd")
var vm: Node3D = null            # Halter an der Kamera
var vm_arms: Dictionary
var vm_clip := ""
var vm_show := 0.0
var vm_t := 0.0
var _vm_yaw := 0.0
var _vm_pitch := 0.0
var _vm_sway := Vector2.ZERO


func _build_viewmodel() -> void:
	vm = Node3D.new()
	cam.add_child(vm)
	vm_arms = PILOT.arms(Models.gun)
	vm_arms["root"].scale = Vector3.ONE * PLAYER_SCALE
	vm.add_child(vm_arms["root"])
	vm.visible = false


func _update_viewmodel(dt: float) -> void:
	if vm == null:
		_build_viewmodel()
	var want := ""
	if not main.riding and not main._swimming and main.tube.is_empty():
		if main.is_mining:
			want = "fp_mine"
		elif main.weapon == "pistol":
			want = "fp_pistol"
		elif main.weapon != "":
			want = "fp_mg"
			if vm_clip != "fp_mg" or vm_arms.get("gun", "") == main.weapon or vm_show <= 0.02:
				vm_arms["gun"] = main.weapon
			else:
				want = ""                            # andere Langwaffe: erst senken, dann wieder heben
	# Wechsel: Arme senken, dann mit dem neuen Werkzeug wieder heben
	if want != vm_clip:
		vm_show = move_toward(vm_show, 0.0, dt * 7.0)
		if vm_show <= 0.0:
			vm_clip = want
	else:
		vm_show = move_toward(vm_show, 1.0 if want != "" else 0.0, dt * 5.0)
	vm.visible = fp and vm_clip != "" and vm_show > 0.01
	# Nachziehen beim Umsehen
	var dy := wrapf(yaw - _vm_yaw, -PI, PI)
	var dp := fp_pitch - _vm_pitch
	_vm_yaw = yaw
	_vm_pitch = fp_pitch
	_vm_sway = _vm_sway.lerp(Vector2(clampf(dy / maxf(dt, 0.001) * 0.006, -0.05, 0.05), clampf(dp / maxf(dt, 0.001) * 0.006, -0.04, 0.04)), 1.0 - exp(-dt * 10.0))
	if not vm.visible:
		return
	var kick: float = main.weapon_kick if vm_clip != "fp_mine" else 0.0
	vm_t = fposmod(vm_t + dt * 0.4, 1.0)
	var t := vm_t
	if vm_clip == "fp_mine":
		t = fposmod(main.mining_anim * 1.6 / TAU, 1.0)
	PILOT.arms_pose(vm_arms, vm_clip, t, clampf(kick, 0.0, 1.0))
	PILOT.arms_inside(mv.cave_k if mv != null else 0.0)
	var walk := 1.0 if main.moving else 0.0
	var down := 1.0 - smoothstep(0.0, 1.0, vm_show)
	vm.position = Vector3(sin(fp_bob) * 0.0045 * walk, -absf(cos(fp_bob)) * 0.004 * walk - 0.20 * down, 0.05 * down)
	vm.rotation = Vector3(-_vm_sway.y - 0.55 * down, -_vm_sway.x, sin(fp_bob) * 0.006 * walk)
	# kleiner Ruck beim Aufschlag
	if vm_clip == "fp_mine":
		var hit := fposmod(t - 0.75, 1.0)
		cam.position.y -= 0.014 * exp(-hit * 16.0)


func _update_fp_camera(_dt: float) -> void:
	var ziel_fov: float = FP_FOV + (14.0 * float(main.tube["v"]) / main.TUBE_V if not main.tube.is_empty() else 0.0)
	cam.fov = lerpf(cam.fov, ziel_fov, minf(1.0, _dt * 5.0)) if absf(cam.fov - ziel_fov) < 30.0 else ziel_fov
	cam.near = 0.04
	var pv: Vector2 = main.player_vis() / T
	var eye := EYE_H + (0.3 if main.riding else 0.0)
	var bob := 0.0
	if not main.tube.is_empty():
		eye = main.TUBE_LOW + 0.10
	elif main._swimming:
		# knapp über dem Wasserspiegel, mit den Wellen auf und ab
		eye = foot.TIEF + 0.17
		bob = sin(Time.get_ticks_msec() * 0.0021) * 0.018 + (sin(fp_bob) * 0.02 if main.moving else 0.0)
	elif main.moving and not main.riding:
		bob = absf(sin(fp_bob)) * 0.022
	var gh: float = main.foot_vis()
	fp_ground = gh if absf(gh - fp_ground) > 2.0 else lerpf(fp_ground, gh, minf(1.0, _dt * 18.0))
	cam.position = Vector3(pv.x, fp_ground + eye + bob, pv.y)
	cam.rotation = Vector3(fp_pitch, yaw, 0.0)
	_update_viewmodel(_dt)
	world.view_rect = Rect2((pv - Vector2(48, 48)) * T, Vector2(96, 96) * T)


## Fadenkreuz-Ziel in der Ego-Sicht: Strahl gegen Gebäude, Bäume, Felsen und Boden
func fp_hit(strahl: Array = []) -> Vector2:
	var vs := get_viewport().get_visible_rect().size
	var ro: Vector3 = cam.project_ray_origin(vs * 0.5) - position if strahl.is_empty() else strahl[0]
	var rn: Vector3 = cam.project_ray_normal(vs * 0.5) if strahl.is_empty() else strahl[1]
	var t := 0.0
	fp_leer = false
	ziel_etage = 0
	var decke: Array = bv.decke_hit(ro, rn, 40.0) if not world.bau.list.is_empty() else [INF, 0.0]
	while t < 40.0:
		var p := ro + rn * t
		var gh := gy(p.x, p.z)
		if t >= float(decke[0]):
			if rn.y > 0.0:
				break                              # Blick an die Unterseite einer Decke
			p = ro + rn * float(decke[0])
			ziel_etage = world.et_von(decke[1])
			return Vector2(p.x, p.z)
		if not world.oben_an.is_empty():
			var hoch = _hoch_hit(p)
			if hoch != null:
				ziel_etage = world.etage(hoch.pos)
				if hoch.type == "container":
					ziel_ebene = clampi(int((p.y - hoch.fuss_y()) / Data.CONT_H), 0, Data.CONT_MAX - 1)
				return Vector2(p.x, p.z)
		if p.y <= gh:
			return Vector2(p.x, p.z)
		p.y -= gh
		var tile := Vector2i(floori(p.x), floori(p.z))
		var b = world.building_at(tile)
		if b != null and "rev" in b:
			if p.y < b.hoehe():
				ziel_ebene = clampi(int(p.y / Data.CONT_H), 0, Data.CONT_MAX - 1)
				return Vector2(p.x, p.z)
		elif b != null and not Data.is_belt(b.type) and p.y < _bheight(b.type):
			return Vector2(p.x, p.z)
		if world.is_rock(tile) and p.y < 2.0 and foot.berg(p.x, p.z):
			return Vector2(p.x, p.z)
		if world.in_bounds(tile) and Data.deco_fest(world.deco_at(tile)):
			var dv: int = world.deco_at(tile)
			var dc := Vector2(tile) + Vector2(0.5, 0.5)
			var tree := Data.deco_is_tree(dv)
			if Vector2(p.x, p.z).distance_to(dc) < (0.4 if tree else 0.45) and p.y < (11.0 if tree else 0.8):
				return Vector2(p.x, p.z)
		t += 0.08
	fp_leer = strahl.is_empty()
	if rn.y > -1e-4 or lv.active():
		return Vector2(ro.x, ro.z) + Vector2(rn.x, rn.z).normalized() * 30.0
	t = -ro.y / rn.y
	var g := ro + rn * minf(t, 60.0)
	return Vector2(g.x, g.z)


## Hohe Bauteile (Windrad) blenden sich in der Ansicht von oben aus, sobald sie dicht vor der Kamera stehen.
## Der Schatten am Boden bleibt
func _kamera_frei(p: Dictionary, dt: float) -> void:
	var a := target + position
	var d := cam.global_position - a
	for k in ["oben", "kopf"]:
		var n: Node3D = p[k]
		var hoch := n.global_position + Vector3(0, 1.5 if k == "oben" else 2.1, 0)
		var t := (hoch - a).dot(d) / maxf(d.length_squared(), 0.01)
		var weg := 0.0 if fp else smoothstep(0.62, 0.74, t)
		var alt: float = p.get("weg_" + k, 0.0)
		var neu := move_toward(alt, weg, dt * 4.0)
		if neu == alt:
			continue
		p["weg_" + k] = neu
		for g: GeometryInstance3D in n.find_children("*", "GeometryInstance3D", true, false):
			g.transparency = minf(neu, 0.98)
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if neu > 0.6 else GeometryInstance3D.SHADOW_CASTING_SETTING_ON


## Höhe, in der das Störungszeichen eines Gebäudes schwebt
func status_y(b) -> float:
	var p: Dictionary = bnodes.get(b.get_instance_id(), {})
	if p.has("status"):
		return (p["status"] as Node3D).global_position.y + 0.25
	var c: Vector2 = b.center_px() / T
	return (gy(c.x, c.y) if not b.oben() else b.fuss_y()) + (b.hoehe() if "rev" in b else _bheight(b.type)) + 0.3


func _bheight(type: String) -> float:
	match type:
		"pole", "burner_inserter", "inserter", "long_inserter", "fast_inserter", "bulk_inserter", "stack_inserter", "teleport_belt", "pipe", "pipe_tunnel", "wall", "solar_panel":
			return 1.0
		"burner_drill", "electric_drill", "electric_drill_2":
			return 2.5
		"ship":
			return 2.85 * Data.schiff_k() if Data.big else 3.0
	return 3.6 if Data.big else 2.5


## Bildschirm -> Bodenpunkt (in Kacheln)
func ground_hit(screen: Vector2) -> Vector2:
	return ground_ray(cam.project_ray_origin(screen) - position, cam.project_ray_normal(screen))


func ground_ray(ro: Vector3, rn: Vector3) -> Vector2:
	if rn.y > -1e-4:
		rn.y = -1e-4
	var t := minf(-ro.y / rn.y, 400.0)
	var p := ro + rn * t
	if lv.active() and ro.y > 0.0:
		# von oben an das Höhenfeld herantasten
		var top := 4.2 if world.bau.pad.is_empty() else 14.0
		var ta := minf(maxf(0.0, (top - ro.y) / rn.y), t)
		var n := clampi(int((t - ta) * 3.0), 6, 90)
		var prev := ta
		for i in range(1, n + 1):
			var q := lerpf(ta, t, float(i) / n)
			var h := ro + rn * q
			if h.y <= gy(h.x, h.z):
				for k in 5:
					var m := (prev + q) * 0.5
					var hm := ro + rn * m
					if hm.y <= gy(hm.x, hm.z):
						q = m
					else:
						prev = m
				p = ro + rn * q
				break
			prev = q
	return Vector2(p.x, p.z)


## Bodenhöhe an einem Punkt der 3D-Welt (glatt gerechnet; für Figuren siehe footing.gd)
func gy(x: float, z: float) -> float:
	return world.height_at(Vector2(x, z))


## Ebene des Containerstapels, auf die gerade gezeigt wird (0 = unterste)
var ziel_ebene := 0


## Stockwerk (Streifen aus world.gd), auf das gerade gezeigt wird
var ziel_etage := 0
## von Hand gewählte Höhe (Bild auf / Bild ab); INF: das Stockwerk, auf dem die Figur steht
var ebene_hand := INF
var _ebene_fuss := 0.0
var _hand_von := 0.0
var _hoch: Array = []          # Bänder auf Decken
var _hoch_sig := 0
## Höhe, auf der Markierungen gezeichnet werden (INF = am Boden)
var ov_y := INF


## Bezugshöhe in der Ansicht von oben: gebaut und gezeigt wird auf diesem Stockwerk
func ebene_y() -> float:
	if not main.luft:
		_ebene_fuss = main.foot_vis()
		if ebene_hand < INF and absf(_ebene_fuss - _hand_von) > 0.9:
			ebene_hand = INF                       # die Figur hat selbst das Stockwerk gewechselt
	return ebene_hand if ebene_hand < INF else _ebene_fuss


## Höchste Decke dieser Kachel, die nicht über dem gewählten Stockwerk liegt (0 = Boden)
func ebene_an(t: Vector2i) -> int:
	var y := ebene_y() + 0.35
	var best := -INF
	for p in world.bau.tiles.get(t, []):
		if bv.ist_decke(p):
			var h: float = world.bau.top_at(p, 0, 0)
			if h <= y and h > best:
				best = h
	return 0 if best <= gy(t.x + 0.5, t.y + 0.5) + 0.06 else world.et_von(best)


## Höhen aller Stockwerke rund um eine Kachel, der Boden zuerst
func stockwerke(t: Vector2i) -> Array:
	var da := {}
	for y in range(t.y - 6, t.y + 7):
		for x in range(t.x - 6, t.x + 7):
			for p in world.bau.tiles.get(Vector2i(x, y), []):
				if bv.ist_decke(p):
					da[snappedf(world.bau.top_at(p, 0, 0), 0.01)] = true
	var g := gy(t.x + 0.5, t.y + 0.5)
	var out := [g]
	var l: Array = da.keys()
	l.sort()
	for h in l:
		if h > out[-1] + 0.7:
			out.append(h)
	return out


## Stockwerk höher oder tiefer; gibt [Nummer, Zahl der Stockwerke] zurück
func ebene_wechsel(um: int, t: Vector2i) -> Array:
	var l := stockwerke(t)
	var i := 0
	for k in l.size():
		if l[k] <= ebene_y() + 0.35:
			i = k
	i = clampi(i + um, 0, l.size() - 1)
	ebene_hand = l[i]
	_hand_von = main.foot_vis()
	if absf(ebene_hand - main.foot_vis()) < 0.4:
		ebene_hand = INF
	return [i, l.size()]


## „Stockwerk 2 von 3“ zur angepeilten Kachel, leer ohne Decken in der Nähe
var _et_merk := []
func ebene_text(t: Vector2i) -> String:
	if world.bau.list.is_empty():
		return ""
	var y: float = world.et_y(t) if world.etage(t) != 0 else -INF
	var sig := [t, world.bau.rev]
	if _et_merk.is_empty() or _et_merk[0] != sig:
		var l := stockwerke(world.unten(t))
		var i := 0
		for k in l.size():
			if k > 0 and y >= l[k] - 0.35:
				i = k
		_et_merk = [sig, "" if l.size() < 2 else ("Erdgeschoss, darüber %d %s" % [l.size() - 1, "Stockwerk" if l.size() == 2 else "Stockwerke"] if i == 0 else "Stockwerk %d von %d" % [i, l.size() - 1])]
	return _et_merk[1]


## Steht dieses Gebäude in einem Stockwerk, das gerade weggeschnitten ist?
func verdeckt(b) -> bool:
	if fp:
		return false
	var c: Vector2 = b.center_px() / T
	return bv.offen(Vector3(c.x, b.fuss_y() + 0.12, c.y))


func _hoch_anders() -> bool:
	if _hoch.is_empty():
		return false
	var s := 0
	for i in _hoch.size():
		if verdeckt(_hoch[i]):
			s += (i + 1) * 7919
	if s == _hoch_sig:
		return false
	_hoch_sig = s
	return true


## Gebäude auf einer Decke, in dem dieser Punkt liegt
func _hoch_hit(p: Vector3):
	for b in world.oben_an.get(Vector2i(floori(p.x), floori(p.z)), []):
		var y: float = p.y - b.fuss_y()
		if y > 0.0 and y < (b.hoehe() if "rev" in b else (0.2 if Data.is_belt(b.type) else _bheight(b.type))):
			return b
	return null


func mouse_world() -> Vector2:
	ziel_ebene = 0
	if fp:
		return fp_hit() * T
	var m := get_viewport().get_mouse_position()
	var g := ground_hit(m)
	ziel_etage = 0
	var ro := cam.project_ray_origin(m) - position
	var rn := cam.project_ray_normal(m)
	var weit := ro.distance_to(Vector3(g.x, gy(g.x, g.y), g.y))
	if not world.bau.list.is_empty():
		var d: Array = bv.decke_hit(ro, rn, weit, ebene_y() + 0.35)
		if float(d[0]) < weit:
			weit = d[0]
			var q := ro + rn * weit
			g = Vector2(q.x, q.z)
			ziel_etage = world.et_von(d[1])
	if not world.tuerme.is_empty():
		var t := _turm_hit(ro, rn, weit)
		if t.x > -1e6:
			g = t
	return g * T


## Trifft der Mausstrahl einen Containerstapel oder ein Vertikalband, bevor er den Boden erreicht?
## Dann zählt dessen Kachel, sonst (-1e7, 0). weit = Abstand bis zum Boden
func _turm_hit(ro: Vector3, rn: Vector3, weit: float) -> Vector2:
	var best := weit
	var out := Vector2(-1e7, 0)
	for b in world.tuerme:
		var n: Dictionary = bnodes.get(b.get_instance_id(), {})
		if not n.has("root"):
			continue
		var y: float = n["root"].position.y
		if b.oben() and verdeckt(b):
			continue
		var u: Vector2i = b.kachel()
		var box := AABB(Vector3(u.x, y, u.y), Vector3(b.size.x, b.hoehe(), b.size.y))
		var h = box.intersects_ray(ro, rn)
		if h == null or ro.distance_to(h) >= best:
			continue
		best = ro.distance_to(h)
		var q: Vector3 = h + rn * 0.02
		out = Vector2(clampf(q.x, u.x + 0.02, u.x + b.size.x - 0.02), clampf(q.z, u.y + 0.02, u.y + b.size.y - 0.02))
		ziel_etage = world.etage(b.pos)
		ziel_ebene = clampi(int((q.y - y) / Data.CONT_H), 0, b.ebenen() - 1) if b.type == "container" else 0
	return out


## Gebäude unter dem Mauszeiger oder Fadenkreuz, auch wenn nur Dach, Turm oder Schornstein getroffen ist.
## mp: schon ermittelter Punkt in der Welt (Pixel). Liefert die Kachel oder null
func gebaeude_an(mp: Vector2, t: Vector2i) -> Variant:
	var m := get_viewport().get_visible_rect().size * 0.5 if fp else get_viewport().get_mouse_position()
	var ro := cam.project_ray_origin(m) - position
	var rn := cam.project_ray_normal(m)
	var g := mp / T
	var unten = world.building_at(t)
	if unten != null and ("rev" in unten or fp):
		return null                      # Stapel und die Ich-Ansicht sind schon genau
	var weit := 40.0 if fp and fp_leer else ro.distance_to(Vector3(g.x, world.et_y(t) if world.etage(t) != 0 else gy(g.x, g.y), g.y))
	# Alle Gebäude gegen den Strahl zu prüfen ist teuer. Hat sich nichts bewegt, gilt das letzte Ergebnis weiter
	# (alle paar Bilder wird trotzdem nachgesehen), in Bewegung genügt jedes zweite Bild
	var lage := [ro, rn, unten, world.rev_bau()]
	_an_alt += 1
	if (lage == _an_lage and _an_alt < 10) or (_an_alt < 2 and unten == _an_lage[2] and _an_lage[3] == lage[3]):
		if _an_h.is_empty() or is_instance_valid(_an_h[0]) and world.buildings.has(_an_h[0]):
			if _an_h.is_empty():
				return null
			fp_leer = false
			return TREFFER.kachel(_an_h[0], _an_h[1])
	_an_alt = 0
	_an_lage = lage
	_an_h = TREFFER.strahl(self, ro, rn, weit, unten)
	if _an_h.is_empty():
		return null
	fp_leer = false
	return TREFFER.kachel(_an_h[0], _an_h[1])


var _an_lage := [null, null, null, -1]
var _an_h := []
var _an_alt := 99


func screen_pos(world_px: Vector2, h := 0.0) -> Vector2:
	return unproject(Vector3(world_px.x / T, h + _oy(world_px.x / T, world_px.y / T), world_px.y / T))


## Karte um 90° weiterdrehen: step +1 = N → W → S → O, -1 rückwärts
func rotate_view(step: int) -> void:
	var q := PI * 0.5
	yaw_target = wrapf(roundf(yaw_target / q) * q + step * q, 0.0, TAU)


## Welche Himmelsrichtung gerade oben ist
func heading() -> String:
	var i := posmod(int(roundf(wrapf(yaw_target, 0.0, TAU) / (PI * 0.5))), 4)
	return ["N", "W", "S", "O"][i]


## Eingaberichtung relativ zur Kameradrehung
func rotate_input(mv: Vector2) -> Vector2:
	var fwd := Vector2(-sin(yaw), -cos(yaw))
	var right := Vector2(cos(yaw), -sin(yaw))
	return right * mv.x + fwd * (-mv.y)


# ======================================================================
# Overlay (Vorschau, Markierungen)
# ======================================================================
func _oy(x: float, z: float) -> float:
	return gy(x, z) if ov_y == INF else ov_y


## Rahmen um ein Gebäude, auf dessen Stockwerk
func ov_geb(b, rand: float, col: Color, w := 0.07, h := 0.06) -> void:
	var alt := ov_y
	ov_y = b.fuss_y() if b.oben() else INF
	var r: Rect2 = b.rect_px()
	if b.type == "ship" and Data.schiff_gross():
		var f := Data.schiff_feld(b.center_px() / T)
		r = Rect2(Vector2(f.position) * T, Vector2(f.size) * T)
	ov_frame(r.grow(rand), col, w, h)
	ov_y = alt


## Energiebogen zwischen zwei Gebäuden
func ov_bogen(a, b, col: Color) -> void:
	ov_beam(a.center_px(), b.center_px(), col, a.fuss_y() if a.oben() else INF, b.fuss_y() if b.oben() else INF)


func overlay_begin() -> void:
	ov_y = INF
	ov_ri = 0
	ov_li = 0
	ov_gi = 0
	ov_ghost_used = false


func overlay_end() -> void:
	for i in range(ov_ri, ov_rects.size()):
		ov_rects[i].visible = false
	for i in range(ov_li, ov_lines.size()):
		ov_lines[i].visible = false
	for i in range(ov_gi, ov_rings.size()):
		ov_rings[i].visible = false
	if not ov_ghost_used and ghost_type != "":
		ghost_cache[ghost_type]["root"].visible = false
		ghost_type = ""


func _unshaded(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = c
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


## Gefülltes Rechteck auf dem Boden (Pixelkoordinaten)
func ov_rect(r: Rect2, col: Color, h := 0.03) -> void:
	if ov_ri >= ov_rects.size():
		var mi := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2.ONE
		mi.mesh = pm
		mi.material_override = _unshaded(col)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		ov_rects.append(mi)
	var m: MeshInstance3D = ov_rects[ov_ri]
	ov_ri += 1
	m.visible = true
	m.material_override.albedo_color = col
	var c := r.get_center() / T
	var hs := r.size / T * 0.5
	var y := _oy(c.x, c.y)
	if world.gen >= 3 and ov_y == INF:
		for o in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			y = maxf(y, gy(c.x + o.x * hs.x, c.y + o.y * hs.y))
	m.position = Vector3(c.x, h + y, c.y)
	m.scale = Vector3(r.size.x / T, 1, r.size.y / T)


## Markierung: nur die vier Ecken als L-Winkel (immer sichtbar, auch über Felsen)
func ov_frame(r: Rect2, col: Color, w := 0.07, h := 0.06) -> void:
	var a := r.position / T
	var b := r.end / T
	var ln := clampf(minf(b.x - a.x, b.y - a.y) * 0.28, 0.12, 0.6)
	h = maxf(h, 0.06)
	for c in [[a.x, a.y, 1.0, 1.0], [b.x, a.y, -1.0, 1.0], [a.x, b.y, 1.0, -1.0], [b.x, b.y, -1.0, -1.0]]:
		var o := Vector3(c[0], h + _oy(c[0] + c[2] * 0.3, c[1] + c[3] * 0.3), c[1])
		_bar(o, o + Vector3(c[2] * ln, 0, 0), col, w)
		_bar(o, o + Vector3(0, 0, c[3] * ln), col, w)


## Richtungspfeil (immer sichtbar), z. B. für Förderbänder beim Platzieren
func ov_arrow(center_px: Vector2, dir: Vector2, len_tiles: float, col: Color, h := 0.12) -> void:
	var c := Vector3(center_px.x / T, h + _oy(center_px.x / T, center_px.y / T), center_px.y / T)
	var d := Vector3(dir.x, 0, dir.y).normalized()
	var tail := c - d * len_tiles * 0.5
	var tip := c + d * len_tiles * 0.5
	var head := len_tiles * 0.42
	var w := clampf(len_tiles * 0.16, 0.07, 0.2)
	_bar(tail, tip, col, w)
	_bar(tip, tip - d.rotated(Vector3.UP, 0.7) * head, col, w)
	_bar(tip, tip - d.rotated(Vector3.UP, -0.7) * head, col, w)


func _bar(a: Vector3, b: Vector3, col: Color, w: float) -> void:
	if ov_li >= ov_lines.size():
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3.ONE
		mi.mesh = bm
		var lm := _unshaded(col)
		lm.no_depth_test = true
		lm.render_priority = 10
		mi.material_override = lm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		ov_lines.append(mi)
	var m: MeshInstance3D = ov_lines[ov_li]
	ov_li += 1
	m.visible = true
	m.material_override.albedo_color = col
	var d := b - a
	m.position = (a + b) * 0.5
	m.basis = Basis(Vector3.UP, atan2(-d.z, d.x)).scaled_local(Vector3(maxf(d.length() + w * 0.55, w), w * 0.2, w * 0.55))


## Energiebogen zwischen zwei Teleportbändern; wandernde Lichtpunkte zeigen die Richtung
func ov_beam(a_px: Vector2, b_px: Vector2, col: Color, ya := INF, yb := INF) -> void:
	var a := Vector3(a_px.x / T, 0.5 + (_oy(a_px.x / T, a_px.y / T) if ya == INF else ya), a_px.y / T)
	var b := Vector3(b_px.x / T, 0.5 + (_oy(b_px.x / T, b_px.y / T) if yb == INF else yb), b_px.y / T)
	var ln := a.distance_to(b)
	var hub := clampf(ln * 0.16, 0.6, 4.0)
	var n := clampi(int(ln * 1.2), 8, 40)
	var t0 := fmod(Time.get_ticks_msec() * 0.0009, 1.0)
	var prev := a
	for i in range(1, n + 1):
		var t := float(i) / n
		var p := a.lerp(b, t) + Vector3(0, hub * 4.0 * t * (1.0 - t), 0)
		var puls := pow(1.0 - fposmod(t0 - t * 2.0, 1.0), 5.0)
		_bar(prev, p, Color(col.lerp(Color.WHITE, puls * 0.8), col.a * (0.35 + 0.65 * puls)), 0.05 + 0.07 * puls)
		prev = p


func ov_ring(center_px: Vector2, radius_px: float, col: Color) -> void:
	if ov_gi >= ov_rings.size():
		var mi := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(2, 2)
		mi.mesh = pm
		var m := _unshaded(col)
		m.albedo_texture = M.tex("res://assets/fx/ring.png")
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		ov_rings.append(mi)
	var mi: MeshInstance3D = ov_rings[ov_gi]
	ov_gi += 1
	mi.visible = true
	mi.material_override.albedo_color = col
	var c := center_px / T
	var r := radius_px / T * (128.0 / 120.0)
	mi.position = Vector3(c.x, 0.06 + _oy(c.x, c.y), c.y)
	mi.scale = Vector3(r, 1, r)


func _apply_ghost(n: Node, tint: Material) -> void:
	if n is GeometryInstance3D:
		n.transparency = 0.35
		n.material_overlay = tint
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if n is CPUParticles3D:
		n.emitting = false
	for ch in n.get_children():
		_apply_ghost(ch, tint)


## form: Bauform (Vertikalband), hoch: um so viel höher (Container auf einem Stapel)
func ov_ghost(type: String, r: Rect2, dir: int, ok: bool, form := "", hoch := 0.0) -> void:
	ov_ghost_used = true
	var art := type
	if form != "":
		type += ":" + form
	if ghost_type != type and ghost_type != "":
		ghost_cache[ghost_type]["root"].visible = false
	if Data.is_flat_belt(type):
		type = "_belt_" + type
	if not ghost_cache.has(type):
		var p: Dictionary
		if type.begins_with("_belt_"):
			var root := Node3D.new()
			var mi := MeshInstance3D.new()
			mi.mesh = P4.belt_mesh(Data.tier(type.substr(6)), false, false)
			root.add_child(mi)
			p = {"root": root}
		else:
			p = Models.build(art, null, form)
			if p.has("status"):
				p["status"].queue_free()
				p.erase("status")
		add_child(p["root"])
		ghost_cache[type] = p
	ghost_type = type
	var p: Dictionary = ghost_cache[type]
	_apply_ghost(p["root"], ghost_tint_ok if ok else ghost_tint_bad)
	var c := r.get_center() / T
	_stand(p["root"], art, c, r.size / T, dir, ov_y)
	if art == "wall" and ov_y == INF:
		_mauer(p, Vector2i(c.floor()), dir, INF)
	_auslauf(p, art, c, Vector2i(r.size / T), dir, ov_y if hoch == 0.0 else p["root"].position.y)
	p["root"].position.y += 0.01 + hoch
	p["root"].visible = true

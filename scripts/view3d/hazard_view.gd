extends Node3D
## Darstellung von Wrackteilen, Nestern, Kreaturen, Wetter und Effekten (Schüsse, Blitze, Meteoriten).

const M := preload("res://scripts/view3d/mat.gd")
const HM := preload("res://scripts/view3d/hazard_models.gd")
const Markers := preload("res://scripts/markers.gd")
const T := 32.0

var view = null
var world = null

var wreck_nodes := {}
var marker_nodes := {}    # "x,y" -> Node3D
var nest_nodes := {}
var cr_nodes := {}        # id -> {model..., "vis": Vector3}
var bot_nodes := {}       # Sonar-Roboter: id -> {root, body, light, vis}
var fx: Array = []        # [{node, life, max, kind, ...}]
var rain                          # regen.gd
var sand                          # sandsturm.gd
var _oben := false             # Explosion auf dem Dach statt am Boden
var flash := 0.0
var hurt_rect: ColorRect
var hurt_a := 0.0
var _t := 0.0
var _tracer_mat: StandardMaterial3D
var _laser_mat: StandardMaterial3D
var _bolt_mat: StandardMaterial3D


func setup(p_view, p_world) -> void:
	view = p_view
	world = p_world
	world.hz.fx.connect(_on_fx)
	_tracer_mat = M.emissive(Color(1.0, 0.85, 0.4), 4.0)
	_laser_mat = M.emissive(Color(1.0, 0.15, 0.1), 6.0)
	_bolt_mat = M.emissive(Color(0.75, 0.85, 1.0), 8.0)
	rain = preload("res://scripts/view3d/regen.gd").new()
	add_child(rain)
	rain.setup(view, world)
	sand = preload("res://scripts/view3d/sandsturm.gd").new()
	add_child(sand)
	sand.setup(view, world, rain)
	var cl := CanvasLayer.new()
	cl.layer = 5
	add_child(cl)
	hurt_rect = ColorRect.new()
	hurt_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	hurt_rect.color = Color(0.8, 0.05, 0.0, 0.0)
	hurt_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cl.add_child(hurt_rect)


func clear_all() -> void:
	for d in [wreck_nodes, nest_nodes]:
		for k in d:
			d[k].queue_free()
		d.clear()
	for k in cr_nodes:
		cr_nodes[k]["root"].queue_free()
	cr_nodes.clear()
	for k in marker_nodes:
		marker_nodes[k].queue_free()
	marker_nodes.clear()
	for k in bot_nodes:
		bot_nodes[k]["root"].queue_free()
	bot_nodes.clear()


# ======================================================================
# Laufende Aktualisierung
# ======================================================================
func update(dt: float, night: float, center: Vector2, vr: float) -> void:
	_t += dt
	var hz = world.hz
	# Wrackteile & Nester in Sichtweite
	_sync_features(hz.wrecks, wreck_nodes, center, vr, true)
	_sync_features(hz.nests, nest_nodes, center, vr, false)
	for p in nest_nodes:
		var g: StandardMaterial3D = nest_nodes[p].get_meta("glow")
		var nd: Dictionary = hz.nests[p]
		_nest_balken(p, nd, dt)
		g.emission_energy_multiplier = 1.2 + 0.8 * sin(_t * 2.0 + p.x) + clampf(float(nd["anger"]) / 40.0, 0.0, 1.0) * 2.0
	for p in wreck_nodes:
		var lm: StandardMaterial3D = wreck_nodes[p].get_meta("lamp")
		lm.emission_energy_multiplier = 4.0 if int(_t * 2.0) % 2 == 0 else 0.3
	# Kreaturen
	var seen := {}
	_schwirr = 0.0
	for cr in hz.creatures:
		var id: int = int(cr["id"])
		seen[id] = true
		var pos: Vector2 = cr["pos"]
		var tp := Vector3(pos.x / T, view.foot.surf(pos.x / T, pos.y / T), pos.y / T)
		if cr["kind"] == "wasp":
			tp.y += 1.35 + sin(_t * 3.1 + id) * 0.18
		if not cr_nodes.has(id):
			var m: Dictionary = HM.creature(str(cr["kind"]))
			m["sp"] = int(cr.get("sp", 0))
			m["vis"] = tp
			add_child(m["root"])
			cr_nodes[id] = m
		var n: Dictionary = cr_nodes[id]
		var prev: Vector3 = n["vis"]
		var nv: Vector3 = prev.lerp(tp, minf(1.0, dt * 10.0))
		if prev.distance_to(tp) > 6.0:
			nv = tp
		var moving := nv.distance_to(prev) > dt * 0.25
		if int(cr.get("sp", 0)) != int(n.get("sp", 0)):
			n["sp"] = int(cr.get("sp", 0))
			if cr.has("zp") and Vector2(nv.x, nv.z).distance_to(center) < vr:
				saeure(nv + Vector3(cos(float(cr["face"])) * 0.45, 0.55, sin(float(cr["face"])) * 0.45), cr["zp"])
		n["vis"] = nv
		var root: Node3D = n["root"]
		root.position = nv
		root.rotation.y = lerp_angle(root.rotation.y, -float(cr["face"]), minf(1.0, dt * 10.0))
		root.visible = Vector2(nv.x, nv.z).distance_to(center) < vr
		_stimme(n, cr, pos, moving, dt)
		HM.update_creature(n, moving, bool(cr.get("atk", false)) or (not moving and _near_target(cr)), _t + id)
	for id in cr_nodes.keys():
		if not seen.has(id):
			# Mitspieler bekommen den Tod einer Kreatur nicht gemeldet, sie verschwindet einfach
			if Net.is_client() and cr_nodes[id].has("px") and cr_nodes[id]["root"].visible:
				_on_fx("creature_die", cr_nodes[id]["px"], cr_nodes[id]["art"])
			cr_nodes[id]["root"].queue_free()
			cr_nodes.erase(id)
	Sfx.set_loop("loop_schwirrer", minf(1.0, _schwirr))
	_update_bots(dt, center, vr)
	_update_markers()
	_update_fx(dt)
	_update_weather(dt, night, center)
	hurt_a = maxf(0.0, hurt_a - dt * 1.5)
	var low: float = 0.0
	if view.main != null and "player_hp" in view.main:
		low = clampf(0.6 - view.main.player_hp / 100.0, 0.0, 1.0) * 0.15
	hurt_rect.color.a = maxf(hurt_a, low)


var _schwirr := 0.0            # wie laut die Schwirrer in der Nähe sind


## Laute der Kreaturen: Schwirrer brummen, Titanen stampfen und brüllen, die übrigen melden sich ab und zu
func _stimme(n: Dictionary, cr: Dictionary, px: Vector2, geht: bool, dt: float) -> void:
	var art: String = cr["kind"]
	n["px"] = px
	n["art"] = art
	var weit: float = px.distance_to(Sfx.listener) / Sfx.hear_range
	if weit > 1.0:
		return
	if art == "wasp":
		_schwirr += (1.0 - weit) * (1.0 - weit) * 0.55
	n["laut"] = float(n.get("laut", 0.4 if art == "titan" else randf_range(0.5, 6.0))) - dt
	if n["laut"] <= 0.0:
		match art:
			"titan":
				n["laut"] = randf_range(11.0, 18.0)
				Sfx.play_at("titan_ruf", px, 1.0, 0.05)
			"spitter":
				n["laut"] = randf_range(4.0, 10.0)
				Sfx.play_at("speier", px, 0.45, 0.12)
			"wasp":
				n["laut"] = 99.0
			_:
				n["laut"] = randf_range(5.0, 13.0)
				Sfx.play_at("creature_hiss", px, 0.5 if art == "brute" else 0.35, 0.12)
	if art == "titan" and geht:
		n["tritt"] = float(n.get("tritt", 0.0)) - dt
		if n["tritt"] <= 0.0:
			n["tritt"] = 0.82
			Sfx.play_at("titan_schritt", px, 0.95, 0.1)
	var greift: bool = bool(cr.get("atk", false))
	if greift and not n.get("griff", false) and art == "wasp":
		Sfx.play_at("schwirrer_stich", px, 0.6, 0.12)
	n["griff"] = greift


# ---------------------------------------------------------------- Sonar-Roboter
func _bot_model(mk2: bool) -> Dictionary:
	return HM.bot(mk2)


func _update_bots(dt: float, center: Vector2, vr: float) -> void:
	var seen := {}
	for b in world.sv.bots:
		var id: int = int(b["id"])
		seen[id] = true
		var pos: Vector2 = b["pos"]
		var tp := Vector3(pos.x / T, view.foot.surf(pos.x / T, pos.y / T), pos.y / T)
		if not bot_nodes.has(id):
			var m := _bot_model(b["kind"] == "mk2")
			m["vis"] = tp
			add_child(m["root"])
			bot_nodes[id] = m
		var n: Dictionary = bot_nodes[id]
		var prev: Vector3 = n["vis"]
		var nv: Vector3 = prev.lerp(tp, minf(1.0, dt * 4.0))
		if prev.distance_to(tp) > 30.0:
			nv = tp
		var vel := (nv - prev) / maxf(dt, 0.001)
		n["vis"] = nv
		var root: Node3D = n["root"]
		root.position = nv
		if vel.length() > 0.3:
			root.rotation.y = lerp_angle(root.rotation.y, atan2(-vel.z, vel.x) - PI * 0.5, minf(1.0, dt * 6.0))
		var body: Node3D = n["body"]
		var scanning: bool = b["state"] == "scan"
		body.position.y = 1.1 + sin(_t * 2.6 + id) * 0.08 + (0.0 if b["state"] != "idle" else -0.35)
		body.rotation.z = clampf(vel.length() * 0.04, 0.0, 0.3)
		n["lamp"].emission_energy_multiplier = (6.0 if int(_t * (6.0 if scanning else 1.5)) % 2 == 0 else 0.4)
		root.visible = Vector2(nv.x, nv.z).distance_to(center) < vr + 20.0 and not view.main.landet_noch()
	for id in bot_nodes.keys():
		if not seen.has(id):
			bot_nodes[id]["root"].queue_free()
			bot_nodes.erase(id)


## Sonar-Welle: Ring breitet sich über dem Boden bis zum Suchradius aus
func _sonar(pos: Vector2, r: float) -> void:
	var n := Node3D.new()
	n.position = _v3(pos, 0.12)
	var tm := TorusMesh.new()
	tm.inner_radius = 0.96
	tm.outer_radius = 1.0
	tm.rings = 48
	var mi := MeshInstance3D.new()
	mi.mesh = tm
	var mat := M.emissive_unique(Color(0.35, 0.85, 1.0), 3.0)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(mi)
	add_child(n)
	fx.append({"node": n, "life": 1.6, "max": 1.6, "kind": "sonar", "ring": mi, "mat": mat, "r": r})
	Sfx.play_at("research_done", pos, 0.35, 0.05)


func _update_markers() -> void:
	var seen := {}
	for e in view.main.all_markers():
		var m: Dictionary = e[0]
		var k := "%s,%d,%d,%d,%d" % [e[1], m["id"], m["x"], m["y"], m["col"]]
		seen[k] = true
		if marker_nodes.has(k):
			continue
		var r := Node3D.new()
		r.position = Vector3(m["x"] + 0.5, view.gy(m["x"] + 0.5, m["y"] + 0.5), m["y"] + 0.5)
		# Stab mit Leuchtkopf und feiner Lichtsäule; Name und Entfernung zeichnet marker_hud.gd
		var col := Markers.color(m)
		M.cyl(r, 0.022, 0.034, 1.9, M.metal(Color(0.55, 0.57, 0.60)), Vector3(0, 0.95, 0), Vector3.ZERO, 10)
		M.cyl(r, 0.10, 0.13, 0.06, M.metal(Color(0.30, 0.31, 0.33)), Vector3(0, 0.03, 0), Vector3.ZERO, 14)
		var head := M.sphere(r, 0.075, M.emissive_unique(col, 2.2), Vector3(0, 1.98, 0))
		head.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var beam := MeshInstance3D.new()
		var cy := CylinderMesh.new()
		cy.top_radius = 0.05
		cy.bottom_radius = 0.05
		cy.height = 16.0
		cy.radial_segments = 10
		cy.rings = 1
		cy.cap_top = false
		cy.cap_bottom = false
		beam.mesh = cy
		var bm := ShaderMaterial.new()
		bm.shader = preload("res://scripts/view3d/strahl.gdshader")
		bm.set_shader_parameter("ton", Vector3(col.r, col.g, col.b))
		beam.material_override = bm
		beam.position = Vector3(0, 10.0, 0)
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		r.add_child(beam)
		add_child(r)
		marker_nodes[k] = r
	for k in marker_nodes.keys():
		if not seen.has(k):
			marker_nodes[k].queue_free()
			marker_nodes.erase(k)


func ping(pos: Vector2, col: Color) -> void:
	var r := Node3D.new()
	r.position = _v3(pos, 0.05)
	var tm := TorusMesh.new()
	tm.inner_radius = 0.9
	tm.outer_radius = 1.05
	var mi := MeshInstance3D.new()
	mi.mesh = tm
	mi.material_override = M.emissive_unique(col, 4.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	r.add_child(mi)
	var beam := M.cyl(r, 0.06, 0.06, 14.0, M.emissive_unique(col, 3.0), Vector3(0, 7.0, 0), Vector3.ZERO, 8)
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(r)
	fx.append({"node": r, "life": 6.0, "max": 6.0, "kind": "ping", "ring": mi})


func _near_target(cr: Dictionary) -> bool:
	return false


func _sync_features(src: Dictionary, nodes: Dictionary, center: Vector2, vr: float, is_wreck: bool) -> void:
	var neu := false
	for p in src:
		var c := Vector2(p) + (Vector2(1, 1) if is_wreck else Vector2(1.5, 1.5))
		var near: bool = c.distance_to(center) < vr and world.is_charted(p)
		if near and not nodes.has(p) and not neu:
			neu = true                                # höchstens eins je Bild
			var n: Node3D = HM.wreck(p.x * 7 + p.y) if is_wreck else HM.nest(p.x + p.y * 3)
			n.position = Vector3(c.x, view.gy(c.x, c.y), c.y)
			add_child(n)
			if n.has_meta("smoke"):
				n.get_meta("smoke").emitting = true
			nodes[p] = n
		elif not near and nodes.has(p):
			nodes[p].queue_free()
			nodes.erase(p)
	for p in nodes.keys():
		if not src.has(p):
			nodes[p].queue_free()
			nodes.erase(p)


# ======================================================================
# Wetter
# ======================================================================
func _update_weather(dt: float, night: float, center: Vector2) -> void:
	var hz = world.hz
	var k: float = hz.weather_k
	flash = maxf(0.0, flash - dt * 3.5)
	var env: Environment = view.env
	var sun: DirectionalLight3D = view.sun
	match hz.weather:
		"sandstorm":
			env.fog_light_color = env.fog_light_color.lerp(Color(0.70, 0.50, 0.29) * lerpf(1.0, 0.12, night), k)
			env.fog_density = lerpf(env.fog_density, 0.016 if view.fp else 0.004, k)        # den Rest macht sandsturm.gd
			sun.light_energy *= lerpf(1.0, 0.45, k)
			sun.light_color = sun.light_color.lerp(Color(1.0, 0.8, 0.55), k * 0.6)
		"storm":
			env.fog_density = lerpf(0.0018, 0.01, k)
			env.fog_light_color = env.fog_light_color.lerp(Color(0.25, 0.28, 0.33) * lerpf(1.0, 0.3, night), k)
			sun.light_energy *= lerpf(1.0, 0.4, k)
			env.ambient_light_energy *= lerpf(1.0, 0.75, k)
			env.background_color = env.background_color.lerp(Color(0.2, 0.22, 0.26) * lerpf(1.0, 0.3, night), k)
		"rain":
			env.fog_density = lerpf(0.0018, 0.007, k)
			env.fog_light_color = env.fog_light_color.lerp(Color(0.42, 0.47, 0.53) * lerpf(1.0, 0.3, night), k)
			sun.light_energy *= lerpf(1.0, 0.55, k)
			env.ambient_light_energy *= lerpf(1.0, 0.9, k)
		"meteors":
			env.fog_light_color = env.fog_light_color.lerp(Color(0.6, 0.45, 0.4) * lerpf(1.0, 0.3, night), k * 0.5)
			env.fog_density = lerpf(0.0018, 0.005, k)
		_:
			env.fog_density = lerpf(0.0018, env.fog_density, 0.0)
	if flash > 0.0:
		env.ambient_light_energy += flash * 2.5
		env.background_color = env.background_color.lerp(Color(0.85, 0.9, 1.0), flash * 0.6)


# ======================================================================
# Effekte
# ======================================================================
func fx_hurt() -> void:
	hurt_a = 0.22


func _v3(px: Vector2, y := 0.6) -> Vector3:
	return Vector3(px.x / T, y + view.gy(px.x / T, px.y / T), px.y / T)


func shot(from_px: Vector2, to_px: Vector2, laser: bool, y0 := 0.9) -> void:
	var a := _v3(from_px, y0)
	var b := _v3(to_px, 0.45)
	var mi := MeshInstance3D.new()
	var bx := BoxMesh.new()
	var l := a.distance_to(b)
	bx.size = Vector3(0.04 if not laser else 0.07, 0.04 if not laser else 0.07, l)
	mi.mesh = bx
	mi.material_override = _laser_mat if laser else _tracer_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.look_at_from_position((a + b) * 0.5, b, Vector3.UP if absf((b - a).normalized().y) < 0.99 else Vector3.RIGHT)
	fx.append({"node": mi, "life": 0.18 if laser else 0.07, "kind": "shot"})
	# Treffer-Funke
	var sp := _burst(b, Color(1.0, 0.7, 0.3) if not laser else Color(1.0, 0.3, 0.2), 6, 0.25, 1.5)
	fx.append({"node": sp, "life": 0.5, "kind": "burst"})


func _burst(pos: Vector3, col: Color, n: int, size: float, speed: float, grav := -4.0) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	p.mesh = q
	p.material_override = M.billboard(Gfx.glow, true)
	p.amount = n
	p.one_shot = true
	p.explosiveness = 1.0
	p.lifetime = 0.6
	p.direction = Vector3(0, 1, 0)
	p.spread = 80.0
	p.initial_velocity_min = speed * 0.5
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, grav, 0)
	var g := Gradient.new()
	g.set_color(0, col)
	g.set_color(1, Color(col.r, col.g * 0.4, col.b * 0.2, 0.0))
	p.color_ramp = g
	p.position = pos
	p.local_coords = false
	add_child(p)
	p.emitting = true
	return p


## Wasserspritzer beim Armzug
## Staub, der flach nach außen treibt (Landung, Düsenstrahl)
func staubring(pos: Vector3, k: float) -> void:
	if k < 0.05:
		return
	var p := CPUParticles3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.5, 0.5)
	p.mesh = q
	p.material_override = M.puff()
	p.amount = int(lerpf(5.0, 14.0, k))
	p.one_shot = true
	p.explosiveness = 0.95
	p.lifetime = lerpf(0.45, 0.9, k)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	p.emission_ring_axis = Vector3.UP
	p.emission_ring_radius = 0.16
	p.emission_ring_inner_radius = 0.06
	p.emission_ring_height = 0.02
	p.direction = Vector3(0, 0.25, 0)
	p.spread = 180.0
	p.flatness = 0.92
	p.initial_velocity_min = 0.5 + k
	p.initial_velocity_max = 0.9 + 1.9 * k
	p.damping_min = 1.8
	p.damping_max = 3.0
	p.gravity = Vector3(0, 0.10, 0)
	p.scale_amount_min = 0.35 + 0.3 * k
	p.scale_amount_max = 0.7 + 0.5 * k
	p.angle_min = -180.0
	p.angle_max = 180.0
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.15, 1.0])
	var c := Color(0.52, 0.45, 0.36)
	g.colors = PackedColorArray([Color(c, 0.0), Color(c, 0.30 * k + 0.10), Color(c.lightened(0.15), 0.0)])
	p.color_ramp = g
	p.local_coords = false
	p.position = pos
	add_child(p)
	p.emitting = true
	fx.append({"node": p, "life": 1.1, "kind": "burst"})


func spritzer(pos: Vector3, vorn: Vector3) -> void:
	var p := CPUParticles3D.new()
	var k := SphereMesh.new()
	k.radius = 0.012
	k.height = 0.024
	k.radial_segments = 6
	k.rings = 3
	p.mesh = k
	var mt := StandardMaterial3D.new()
	mt.albedo_color = Color(0.86, 0.94, 0.98)
	mt.roughness = 0.1
	p.material_override = mt
	p.amount = 14
	p.one_shot = true
	p.explosiveness = 0.9
	p.lifetime = 0.45
	p.direction = (vorn + Vector3(0, 1.3, 0)).normalized()
	p.spread = 45.0
	p.initial_velocity_min = 0.5
	p.initial_velocity_max = 1.2
	p.gravity = Vector3(0, -5.0, 0)
	p.scale_amount_min = 0.4
	p.scale_amount_max = 1.3
	p.local_coords = false
	p.position = pos
	add_child(p)
	p.emitting = true
	fx.append({"node": p, "life": 0.6, "kind": "burst"})


## Splitter und Staub, wenn die Spitzhacke trifft; art: "stein", "erz" oder "holz"
func chips(pos: Vector3, weg: Vector3, col: Color, art: String) -> void:
	var holz := art == "holz"
	for k in 2:      # grobe Brocken und feiner Grus
		var p := CPUParticles3D.new()
		var g := 0.025 if k == 0 else 0.011
		if holz:
			var span := BoxMesh.new()
			span.size = Vector3(g * 2.0, g * 0.35, g * 0.8)
			p.mesh = span
		else:
			var stein := PrismMesh.new()
			stein.size = Vector3(g, g * 0.62, g * 1.15)
			stein.left_to_right = 0.22
			p.mesh = stein
		var mt := StandardMaterial3D.new()
		mt.albedo_color = col
		mt.roughness = 0.95
		p.material_override = mt
		p.amount = 7 if k == 0 else 16
		p.one_shot = true
		p.explosiveness = 1.0
		p.lifetime = 0.62
		p.direction = (weg + Vector3(0, 0.9, 0)).normalized()
		p.spread = 48.0
		p.initial_velocity_min = 0.7
		p.initial_velocity_max = 1.9
		p.gravity = Vector3(0, -5.2, 0)
		p.angle_min = -180.0
		p.angle_max = 180.0
		p.particle_flag_rotate_y = true
		p.scale_amount_min = 0.35
		p.scale_amount_max = 1.3
		p.local_coords = false
		p.position = pos
		add_child(p)
		p.emitting = true
		fx.append({"node": p, "life": 0.7, "kind": "burst"})
	var d := M.particles(self, pos, "smoke")
	d.one_shot = true
	d.explosiveness = 0.95
	d.amount = 4
	d.lifetime = 0.9
	d.direction = (weg + Vector3(0, 0.7, 0)).normalized()
	d.spread = 40.0
	d.initial_velocity_min = 0.10
	d.initial_velocity_max = 0.32
	d.gravity = Vector3(0.05, 0.02, 0)
	d.scale_amount_min = 0.10
	d.scale_amount_max = 0.17
	var gr := Gradient.new()
	var dc := col.lerp(Color(0.56, 0.52, 0.47), 0.5)
	gr.offsets = PackedFloat32Array([0.0, 0.1, 1.0])
	gr.colors = PackedColorArray([Color(dc, 0.0), Color(dc, 0.34 if not holz else 0.16), Color(dc, 0.0)])
	d.color_ramp = gr
	d.emitting = true
	fx.append({"node": d, "life": 1.3, "kind": "burst"})
	if art == "erz":
		fx.append({"node": _burst(pos, Color(1.0, 0.78, 0.42), 9, 0.018, 2.2, -5.0), "life": 0.6, "kind": "burst"})


# ---------------------------------------------------------------- Treffer an Nestern
const BALKEN := preload("res://scripts/view3d/balken.gdshader")
var _nest_laut := 0.0


## Schleim spritzt, das Nest zuckt und glüht auf, dazu ein nasses Geräusch
func _nest_treffer(p: Vector2i) -> void:
	if not nest_nodes.has(p):
		return
	var n: Node3D = nest_nodes[p]
	if float(n.get_meta("zuck", 0.0)) > 0.8:
		return                         # mehrere Kugeln auf einmal: ein Spritzer reicht
	n.set_meta("zuck", 1.0)
	n.set_meta("balken_t", 6.0)
	var w := randf() * TAU
	var o := n.position + Vector3(cos(w) * 0.6, randf_range(0.7, 1.4), sin(w) * 0.6)
	fx.append({"node": _burst(o, Color(0.75, 0.95, 0.25), 16, 0.16, 3.6, -9.0), "life": 0.8, "kind": "burst"})
	fx.append({"node": _burst(o, Color(1.0, 0.35, 0.12), 8, 0.3, 1.6), "life": 0.8, "kind": "burst"})
	if _t - _nest_laut > 0.22:
		_nest_laut = _t
		Sfx.play_at("speier_spuck", Vector2(n.position.x, n.position.z) * T, 0.6, 0.2)


## Lebensbalken über dem Nest, solange es beschossen wird, und das Zucken nach einem Treffer
func _nest_balken(p: Vector2i, nd: Dictionary, dt: float) -> void:
	var n: Node3D = nest_nodes[p]
	var z := float(n.get_meta("zuck", 0.0))
	if z > 0.0:
		z = maxf(0.0, z - dt * 5.0)
		n.set_meta("zuck", z)
		n.scale = Vector3(1.0 + 0.07 * z, 1.0 - 0.10 * z, 1.0 + 0.07 * z)
	var t := float(n.get_meta("balken_t", 0.0))
	if t <= 0.0:
		return
	t -= dt
	n.set_meta("balken_t", t)
	var b: MeshInstance3D = n.get_meta("balken") if n.has_meta("balken") else null
	if b == null:
		b = MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(2.6, 0.24)
		b.mesh = q
		var m := ShaderMaterial.new()
		m.shader = BALKEN
		m.render_priority = 20
		b.material_override = m
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b.position = Vector3(0, 2.9, 0)
		n.add_child(b)
		n.set_meta("balken", b)
	b.visible = t > 0.0
	b.material_override.set_shader_parameter("anteil", clampf(float(nd["hp"]) / float(nd["max"]), 0.0, 1.0))
	b.material_override.set_shader_parameter("deck", clampf(t, 0.0, 1.0))


func _smoke_burst(pos: Vector3, n: int, scale: float) -> CPUParticles3D:
	var p := M.particles(self, pos, "smoke")
	p.one_shot = true
	p.explosiveness = 0.9
	p.amount = n
	p.scale_amount_min = scale
	p.scale_amount_max = scale * 1.6
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 2.2
	p.spread = 60.0
	p.emitting = true
	return p


func _on_fx(kind: String, pos: Vector2, extra) -> void:
	var p3 := _v3(pos, 0.3)
	match kind:
		"krater":
			for q: Vector2i in extra:
				staubring(Vector3(q.x + 0.5, view.gy(q.x + 0.5, q.y + 0.5), q.y + 0.5), 0.75)
			Sfx.play_at("rock_break", pos, 0.45, 0.15)
		"explosion", "nest_die":
			if _oben:
				p3.y = maxf(p3.y, _dach(pos) + 0.3)
			var big: float = 1.6 if kind == "nest_die" else clampf(float(extra if extra != null else 1) * 0.7, 0.8, 2.0)
			fx.append({"node": _burst(p3 + Vector3(0, 0.3, 0), Color(1.0, 0.75, 0.3), int(30 * big), 0.6 * big, 5.0 * big), "life": 1.0, "kind": "burst"})
			fx.append({"node": _smoke_burst(p3 + Vector3(0, 0.5, 0), int(10 * big), 1.6 * big), "life": 3.5, "kind": "burst"})
			var l := M.light(self, p3 + Vector3(0, 1.2, 0), Color(1.0, 0.55, 0.2), 8.0 * big)
			fx.append({"node": l, "life": 0.6, "max": 0.6, "kind": "light", "e": 5.0})
			Sfx.play_at("blast", pos, 1.0, 0.1)
		"nest_hit":
			_nest_treffer(extra)
		"sonar":
			_sonar(pos, float(extra))
		"creature_die":
			fx.append({"node": _burst(p3 + Vector3(0, 0.3, 0), Color(0.6, 0.9, 0.3), 14, 0.25, 3.0), "life": 0.8, "kind": "burst"})
			Sfx.play_at({"spitter": "speier_stirbt", "wasp": "schwirrer_stirbt", "titan": "titan_stirbt"}.get(str(extra), "creature_die"), pos, 1.0 if str(extra) == "titan" else 0.8, 0.0 if str(extra) == "titan" else 0.15)
		"lightning":
			p3.y = maxf(p3.y, _dach(pos))
			_bolt(p3, bool(extra))
			Sfx.play_at("thunder", pos, 1.0, 0.1)
		"meteor":
			p3.y = maxf(p3.y, _dach(pos) + 0.3)
			var start := p3 + Vector3(14.0, 32.0, -6.0)
			var mi := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.35
			sm.height = 0.7
			mi.mesh = sm
			mi.material_override = M.emissive(Color(1.0, 0.55, 0.2), 6.0)
			mi.position = start
			add_child(mi)
			var trail := M.particles(mi, Vector3.ZERO, "fire")
			trail.local_coords = false
			trail.amount = 40
			trail.lifetime = 0.9
			trail.scale_amount_min = 2.5
			trail.scale_amount_max = 4.0
			trail.emitting = true
			var ml := M.light(mi, Vector3.ZERO, Color(1.0, 0.6, 0.3), 10.0)
			ml.light_energy = 3.0
			fx.append({"node": mi, "life": 1.1, "max": 1.1, "kind": "meteor", "from": start, "to": p3, "px": pos})
			Sfx.play_at("meteor", pos, 1.0, 0.1)


## Höhe des Hallendachs über einer Stelle (Pixel), -INF im Freien
func _dach(px: Vector2) -> float:
	return world.bau.dach(Vector2i((px / 32.0).floor()))


func _bolt(at: Vector3, rod: bool) -> void:
	var im := ImmediateMesh.new()
	var mi := MeshInstance3D.new()
	mi.mesh = im
	mi.material_override = _bolt_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var top := at + Vector3(randf_range(-3, 3), 26.0, randf_range(-3, 3))
	var end := at + Vector3(0, 1.6 if rod else 0.2, 0)
	var pts := [top]
	var n := 12
	for i in range(1, n):
		var f := float(i) / n
		pts.append(top.lerp(end, f) + Vector3(randf_range(-0.9, 0.9), 0, randf_range(-0.9, 0.9)) * (1.0 - f * 0.7))
	pts.append(end)
	# dicke Linie aus Quads (zwei gekreuzte Bänder)
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		for off in [Vector3(0.09, 0, 0), Vector3(0, 0, 0.09)]:
			im.surface_add_vertex(a - off)
			im.surface_add_vertex(a + off)
			im.surface_add_vertex(b + off)
			im.surface_add_vertex(a - off)
			im.surface_add_vertex(b + off)
			im.surface_add_vertex(b - off)
	im.surface_end()
	add_child(mi)
	fx.append({"node": mi, "life": 0.35, "kind": "bolt"})
	var l := M.light(self, end + Vector3(0, 3, 0), Color(0.7, 0.8, 1.0), 25.0)
	fx.append({"node": l, "life": 0.4, "max": 0.4, "kind": "light", "e": 12.0})
	fx.append({"node": _burst(end, Color(0.8, 0.9, 1.0), 20, 0.3, 4.0), "life": 0.8, "kind": "burst"})
	flash = 1.0


## Rakete mit Feuerschweif; am Ziel zündet sie
func rakete(from_px: Vector2, to_px: Vector2, y0 := 0.9) -> void:
	var a := _v3(from_px, y0)
	var b := _v3(to_px, 0.4)
	var n := Node3D.new()
	add_child(n)
	n.add_child(HM.rakete())
	n.position = a
	var trail := M.particles(n, Vector3.ZERO, "fire")
	trail.local_coords = false
	trail.amount = 24
	trail.lifetime = 0.45
	trail.emitting = true
	var sm := M.particles(n, Vector3.ZERO, "smoke")
	sm.local_coords = false
	sm.lifetime = 1.2
	sm.emitting = true
	var l := M.light(n, Vector3.ZERO, Color(1.0, 0.6, 0.3), 5.0)
	l.light_energy = 2.0
	var t := maxf(0.05, from_px.distance_to(to_px) / T / world.hz.RAKETE_V)
	fx.append({"node": n, "life": t, "max": t, "kind": "rakete", "from": a, "to": b, "px": to_px, "hub": minf(a.distance_to(b) * 0.05, 0.9)})


## Säureklumpen eines Speiers
func saeure(a: Vector3, to_px: Vector2) -> void:
	var b := _v3(to_px, 0.15)
	var mi := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.14
	s.height = 0.28
	mi.mesh = s
	mi.material_override = M.emissive(Color(0.55, 1.0, 0.12), 2.2)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = a
	add_child(mi)
	var t: float = maxf(0.1, Vector2(a.x, a.z).distance_to(to_px / T) / world.hz.SAEURE_V)
	fx.append({"node": mi, "life": t, "max": t, "kind": "saeure", "from": a, "to": b, "px": to_px, "hub": 0.4 + t * 0.7})
	Sfx.play_at("speier_spuck", Vector2(a.x, a.z) * T, 0.75, 0.12)


func _update_fx(dt: float) -> void:
	for e in fx.duplicate():
		e["life"] = float(e["life"]) - dt
		var n: Node3D = e["node"]
		match e["kind"]:
			"light":
				(n as OmniLight3D).light_energy = float(e["e"]) * maxf(0.0, float(e["life"]) / float(e["max"]))
			"sonar":
				var f: float = 1.0 - maxf(0.0, float(e["life"])) / float(e["max"])
				var rr: float = maxf(0.2, float(e["r"]) * (1.0 - pow(1.0 - f, 2.0)))
				e["ring"].scale = Vector3(rr, 1.0, rr)
				e["mat"].albedo_color.a = 1.0 - f
				e["mat"].emission_energy_multiplier = 3.0 * (1.0 - f)
			"ping":
				var ph: float = fmod(float(e["life"]), 1.0)
				e["ring"].scale = Vector3.ONE * (0.4 + (1.0 - ph) * 1.6)
			"rakete", "saeure":
				var f: float = 1.0 - maxf(0.0, float(e["life"])) / float(e["max"])
				var p0: Vector3 = n.position
				n.position = (e["from"] as Vector3).lerp(e["to"], f) + Vector3(0, float(e["hub"]) * 4.0 * f * (1.0 - f), 0)
				if e["kind"] == "rakete" and n.position.distance_to(p0) > 0.001:
					n.look_at_from_position(n.position, n.position + (n.position - p0), Vector3.UP if absf((n.position - p0).normalized().y) < 0.99 else Vector3.RIGHT)
				if e["life"] <= 0.0:
					if e["kind"] == "rakete":
						_on_fx("explosion", e["px"], 2)
					else:
						fx.append({"node": _burst((e["to"] as Vector3) + Vector3(0, 0.1, 0), Color(0.55, 1.0, 0.15), 16, 0.22, 2.6), "life": 0.8, "kind": "burst"})
						Sfx.play_at("saeure", e["px"], 0.7, 0.12)
			"meteor":
				var f: float = 1.0 - maxf(0.0, float(e["life"])) / float(e["max"])
				n.position = (e["from"] as Vector3).lerp(e["to"], f * f)
				if e["life"] <= 0.0:
					_oben = true
					_on_fx("explosion", e["px"], 2)
					_oben = false          # auf einem Hallendach zerplatzt er dort oben
		if e["life"] <= 0.0:
			n.queue_free()
			fx.erase(e)

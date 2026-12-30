extends RefCounted
## Spielfigur „Pilot“: Raumfahrer mit Skelett (58 Knochen) und echten Bewegungsaufnahmen.
## Das Modell entsteht außerhalb (siehe tools/pilot/README.md); hier werden die Bewegungen gemischt:
## Stehen, Gehen, Laufen, Rückwärts, Hacken, Zielen, Sitzen – mit Schräglage, Hüftdrehung und Rückstoß.
## Blickrichtung des Wurzelknotens: +X, oben +Y, Maße in Metern (Figur ≈ 1,87 m).

const BODY := "res://assets/pilot/pilot.glb"
const ARMS := "res://assets/pilot/pilot_arme.glb"
const M := preload("res://scripts/view3d/mat.gd")
const G := preload("res://scripts/view3d/meshgen.gd")
const JET := preload("res://scripts/view3d/jetpack3d.gd")

const EYE := Vector3(0.0, 1.70, 0.10)      # Auge im Modellraum (Blick +Z)
const STEPS_MAX := 2.05                    # höchstens so viele Doppelschritte je Sekunde

static var _mats := {}
static var _clips := {}                    # Szene -> Name -> {anim, rot, pos, len}


# ---------------------------------------------------------------- Werkstoffe
static func suit(tint := Color(0, 0, 0, 0), arm := false, stoff := 0.0) -> ShaderMaterial:
	var key := ("arm" if arm else "suit") + tint.to_html() + str(stoff)
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://scripts/view3d/pilot_arm.gdshader" if arm else "res://scripts/view3d/pilot.gdshader")
		m.set_shader_parameter("hell", 1.9 if arm else 1.7)
		m.set_shader_parameter("farbe", load("res://assets/pilot/pilot_farbe.png"))
		m.set_shader_parameter("normale", load("res://assets/pilot/pilot_normal.png"))
		m.set_shader_parameter("orm", load("res://assets/pilot/pilot_orm.png"))
		if tint.a > 0.0:
			var l := tint.srgb_to_linear()
			m.set_shader_parameter("tint", Vector3(l.r, l.g, l.b))
			m.set_shader_parameter("tint_on", 1.0)
			m.set_shader_parameter("stoff", stoff)
		_mats[key] = m
	return _mats[key]


static func _special(n: String) -> Material:
	if not _mats.has(n):
		var m := StandardMaterial3D.new()
		match n:
			"Visier":
				m.albedo_color = Color(0.16, 0.20, 0.28)
				m.metallic = 0.92
				m.roughness = 0.07
				m.clearcoat_enabled = true
				m.clearcoat = 1.0
				m.clearcoat_roughness = 0.03
			"Licht":
				m.albedo_color = Color(0.9, 0.9, 0.88)
				m.emission_enabled = true
				m.emission = Color(1.0, 0.96, 0.88)
				m.emission_energy_multiplier = 0.8
			"Licht_blau":
				m.albedo_color = Color(0.05, 0.12, 0.16)
				m.emission_enabled = true
				m.emission = Color(0.25, 0.78, 1.0)
				m.emission_energy_multiplier = 2.2
			"Anzeige":
				m.albedo_color = Color(0.02, 0.02, 0.03)
				m.emission_enabled = true
				m.emission_texture = load("res://assets/pilot/pilot_anzeige.png")
				m.emission_energy_multiplier = 1.3
				m.uv1_scale = Vector3(-1, 1, 1)      # Anzeige liegt spiegelbildlich im Blatt
				m.uv1_offset = Vector3(1, 0, 0)
				m.roughness = 0.12
				m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mats[n] = m
	return _mats[n]


## Umriss der Figur, wo sie von Gelände oder Gebäuden verdeckt wird (nur Draufsicht)
static func xray(p: Dictionary, on: bool, col := Color(0.45, 0.90, 1.0)) -> void:
	if p.get("xray", false) == on:
		return
	p["xray"] = on
	# Das Material bleibt für immer im Speicher: Würde es beim Umschalten frei, wartete das Spiel erst auf die
	# Übersetzung seines Shaders (mehrere Sekunden Stillstand) und müsste sie beim nächsten Mal wiederholen
	var key := "umriss" + col.to_html()
	if on and not _mats.has(key):
		var u := ShaderMaterial.new()
		u.shader = preload("res://scripts/view3d/umriss.gdshader")
		u.set_shader_parameter("ton", col)
		_mats[key] = u
	var m: Material = _mats[key] if on else null
	for mi: MeshInstance3D in p["meshes"]:
		mi.material_overlay = m


static func _dress(n: Node3D, tint: Color, arm := false, stoff := 0.0) -> Array:
	var out := []
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		out.append(mi)
		for i in mi.mesh.get_surface_count():
			var sm := mi.mesh.surface_get_material(i)
			var nm: String = sm.resource_name.trim_prefix("P_") if sm != null else "Pilot"
			mi.set_surface_override_material(i, suit(tint, arm, stoff) if nm == "Pilot" else _special(nm))
	return out


# ---------------------------------------------------------------- Bewegungen
static func _load_clips(scene: String, inst: Node, sk: Skeleton3D) -> Dictionary:
	if _clips.has(scene):
		return _clips[scene]
	var out := {}
	var ap: AnimationPlayer = inst.find_children("*", "AnimationPlayer", true, false)[0]
	for an in ap.get_animation_list():
		var a := ap.get_animation(an)
		var rot := PackedInt32Array()
		var pos := PackedInt32Array()
		rot.resize(sk.get_bone_count())
		pos.resize(sk.get_bone_count())
		rot.fill(-1)
		pos.fill(-1)
		for t in a.get_track_count():
			var b := sk.find_bone(a.track_get_path(t).get_concatenated_subnames())
			if b < 0:
				continue
			if a.track_get_type(t) == Animation.TYPE_ROTATION_3D:
				rot[b] = t
			elif a.track_get_type(t) == Animation.TYPE_POSITION_3D:
				pos[b] = t
		out[String(an)] = {"a": a, "rot": rot, "pos": pos, "len": a.length}
	_clips[scene] = out
	return out


## Mischer für ein Skelett
class Rig:
	var sk: Skeleton3D
	var clips: Dictionary
	var n := 0
	var q: Array[Quaternion] = []          # Ergebnis: Drehung je Knochen
	var rest_q: Array[Quaternion] = []
	var pp := Vector3.ZERO                 # Becken
	var tp := Vector3.ZERO                 # Werkzeug
	var pel := -1
	var tool := -1
	var sp := PackedInt32Array()
	var up_w := PackedFloat32Array()       # Anteil Oberkörper
	var up_root := Vector3.UP              # „oben“ im Raum des Wurzelknochens

	func _init(s: Skeleton3D, c: Dictionary) -> void:
		sk = s
		clips = c
		n = sk.get_bone_count()
		q.resize(n)
		rest_q.resize(n)
		up_w.resize(n)
		pel = sk.find_bone("pelvis")
		tool = sk.find_bone("tool")
		sp = PackedInt32Array([sk.find_bone("spine_01"), sk.find_bone("spine_02"), sk.find_bone("spine_03")])
		for b in n:
			rest_q[b] = sk.get_bone_rest(b).basis.get_rotation_quaternion()
			q[b] = rest_q[b]
			var x := b
			while x >= 0 and x != sp[0]:
				x = sk.get_bone_parent(x)
			up_w[b] = 1.0 if x == sp[0] else 0.0
		pp = sk.get_bone_rest(pel).origin
		up_root = sk.get_bone_global_rest(sk.get_bone_parent(pel)).basis.inverse() * Vector3.UP

	## Pose einer Bewegung bei Anteil t (0..1) mit Gewicht w einmischen; upper: nur Oberkörper
	func mix(clip: String, t: float, w: float, upper := false) -> void:
		if w <= 0.001:
			return
		var c: Dictionary = clips[clip]
		var a: Animation = c["a"]
		var tm: float = clampf(t, 0.0, 1.0) * c["len"]
		var rot: PackedInt32Array = c["rot"]
		var full := w >= 0.999
		for b in n:
			if upper and up_w[b] <= 0.0:
				continue
			var v := rest_q[b] if rot[b] < 0 else a.rotation_track_interpolate(rot[b], tm)
			if rot[b] < 0 and b == tool:
				continue
			q[b] = v if full else q[b].slerp(v, w)
		var pt: PackedInt32Array = c["pos"]
		if not upper and pt[pel] >= 0:
			var v := a.position_track_interpolate(pt[pel], tm)
			pp = v if full else pp.lerp(v, w)
		if pt[tool] >= 0:
			var v := a.position_track_interpolate(pt[tool], tm)
			tp = v if full else tp.lerp(v, w)

	## Drehung des Brustkorbs einer Bewegung im Wurzelraum (Becken · Wirbel)
	func chest_of(clip: String, t: float) -> Array:
		var c: Dictionary = clips[clip]
		var a: Animation = c["a"]
		var tm: float = clampf(t, 0.0, 1.0) * c["len"]
		var r: PackedInt32Array = c["rot"]
		var g := a.rotation_track_interpolate(r[pel], tm)
		var out := []
		for s in sp:
			g = g * a.rotation_track_interpolate(r[s], tm)
			out.append(g)
		return out

	## Knochen im Raum des Skeletts zusätzlich drehen (nach dem Mischen)
	func turn(bone: String, axis: Vector3, ang: float) -> void:
		var b := sk.find_bone(bone)
		if b < 0:
			return
		var g := Quaternion.IDENTITY
		var x := sk.get_bone_parent(b)
		while x >= 0:
			g = q[x] * g
			x = sk.get_bone_parent(x)
		q[b] = g.inverse() * Quaternion(axis, ang) * g * q[b]

	func apply() -> void:
		for b in n:
			sk.set_bone_pose_rotation(b, q[b])
		sk.set_bone_pose_position(pel, pp)
		if tool >= 0:
			sk.set_bone_pose_position(tool, tp)


# ---------------------------------------------------------------- Werkzeuge
## Spitzhacke: Stiel entlang +X (Fuß im Ursprung), Schlagspitze nach +Y
static func pickaxe() -> Node3D:
	var r := Node3D.new()
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.075, 0.08, 0.09)
	wood.roughness = 0.5
	wood.metallic = 0.1
	var grip := M.rubber(Color(0.045, 0.047, 0.05))
	var org := M.paint(Color(0.86, 0.36, 0.05), 0.4)
	var steel := M.metal(Color(0.62, 0.64, 0.67), 0.95, 0.24)
	var dark := M.metal(Color(0.20, 0.21, 0.23), 0.8, 0.4)
	M.add(r, G.cached("pp_shaft", func(): return G.tube_x([[-0.015, 0.010, 0.010], [-0.010, 0.019, 0.017], [0.02, 0.0195, 0.0165], [0.40, 0.0175, 0.0145], [0.70, 0.0185, 0.0150], [0.80, 0.019, 0.0155]], 20)), wood)
	for g in [[-0.004, 0.13], [0.22, 0.17]]:
		var x0: float = g[0]
		var ln: float = g[1]
		M.add(r, G.cached("pp_grip%.2f" % x0, func():
			var rings := []
			var k := int(ln / 0.011)
			for i in k + 1:
				var x := x0 + ln * i / k
				rings.append([x, 0.0205 + 0.0012 * (i % 2), 0.0180 + 0.0012 * (i % 2)])
			return G.tube_x(rings, 20)), grip)
	for x in [0.135, 0.205, 0.405]:
		M.add(r, G.cached("pp_ring%.2f" % x, func(): return G.tube_x([[x - 0.006, 0.0185, 0.016], [x - 0.004, 0.0222, 0.0195], [x + 0.004, 0.0222, 0.0195], [x + 0.006, 0.0185, 0.016]], 20)), org)
	# Kopf: vorn Spitze, hinten breite Schneide
	M.add(r, G.cached("pp_tip", func():
		var rings := []
		for i in 15:
			var t := i / 14.0
			var c := Vector3(0.752 - 0.075 * t * t, 0.02 + 0.285 * t, 0)
			var d := Vector3(-0.15 * t, 0.285, 0).normalized()
			var s := lerpf(0.026, 0.0035, pow(t, 1.15))
			rings.append([c, Vector3(d.y, -d.x, 0) * s, Vector3(0, 0, s * 0.82), 3.2])
		return G.loft(rings, 20)), steel)
	M.add(r, G.cached("pp_blade", func():
		var rings := []
		for i in 13:
			var t := i / 12.0
			var c := Vector3(0.752 - 0.055 * t * t, -0.02 - 0.215 * t, 0)
			var d := Vector3(-0.11 * t, -0.215, 0).normalized()
			rings.append([c, Vector3(-d.y, d.x, 0) * lerpf(0.026, 0.0035, pow(t, 0.8)), Vector3(0, 0, lerpf(0.021, 0.043, pow(t, 1.6))), 3.6])
		return G.loft(rings, 20)), steel)
	M.add(r, G.cached("pp_socket", func(): return G.rounded_box(Vector3(0.082, 0.088, 0.060), 0.012)), dark, Vector3(0.752, 0, 0))
	M.add(r, G.cached("pp_socket2", func(): return G.rounded_box(Vector3(0.050, 0.052, 0.066), 0.008)), org, Vector3(0.752, 0, 0))
	M.add(r, G.cached("pp_cap", func(): return G.tube_x([[0.79, 0.023, 0.020], [0.803, 0.022, 0.019], [0.812, 0.014, 0.012], [0.814, 0.002, 0.002]], 20)), dark)
	return r


const WAFFEN := ["pistol", "machine_gun", "shotgun", "laser_rifle", "rocket_launcher"]


static func _tools(att: Node3D, p: Dictionary, gun: Callable) -> void:
	var pick := pickaxe()
	att.add_child(pick)
	pick.visible = false
	p["pick"] = pick
	for gk in WAFFEN:
		var g: Dictionary = gun.call(gk)
		g["root"].visible = false
		att.add_child(g["root"])
		p["gun_" + gk] = g


static func _attach(sk: Skeleton3D, bone: String) -> BoneAttachment3D:
	var a := BoneAttachment3D.new()
	a.bone_name = bone
	sk.add_child(a)
	return a


# ---------------------------------------------------------------- Ganze Figur
static func body(gun: Callable, tint := Color(0, 0, 0, 0)) -> Dictionary:
	var p := {}
	var root := Node3D.new()
	var lean := Node3D.new()
	root.add_child(lean)
	var inst: Node3D = load(BODY).instantiate()
	inst.rotation.y = PI * 0.5
	lean.add_child(inst)
	var sk: Skeleton3D = inst.find_children("*", "Skeleton3D", true, false)[0]
	p["meshes"] = _dress(inst, tint)
	p["rig"] = Rig.new(sk, _load_clips(BODY, inst, sk))
	for ap in inst.find_children("*", "AnimationPlayer", true, false):
		ap.queue_free()
	p["root"] = root
	p["lean"] = lean
	p["chest"] = _attach(sk, "spine_03")
	p["head"] = _attach(sk, "head")
	var att := _attach(sk, "tool")
	_tools(att, p, gun)
	# Helmlampen
	var lamp := SpotLight3D.new()
	lamp.light_color = Color(1.0, 0.95, 0.86)
	lamp.light_energy = 0.0
	lamp.spot_range = 13.0
	lamp.spot_angle = 38.0
	lamp.spot_attenuation = 0.55         # flacher Abfall: Büsche und Stämme direkt vor dem Helm überstrahlen nicht
	lamp.shadow_enabled = false
	lamp.position = Vector3(0.24, 1.80, 0)
	lamp.rotation = Vector3(-0.38, -PI * 0.5, 0)
	lean.add_child(lamp)
	p["lamp"] = lamp
	for k in ["mv", "run", "back", "mine", "aim", "sit", "hip", "pitch", "roll", "weg", "swim", "kraul", "tube", "luft", "schub"]:
		p["w_" + k] = 0.0
	p["ph"] = 0.0
	p["idle_t"] = randf()
	p["gun"] = "pistol"
	return p


## Reichweite der Spitzhacke beim Aufprall und Höhe, in der sie trifft (Meter im Figurenmaßstab)
const HIEB_WEIT := 1.34
const HIEB_HOCH := 0.42


const SWIM_RATE := 0.62          # Armzüge (links und rechts zusammen) je Sekunde
const SWIM_NEIG := 1.22          # Neigung des Körpers beim Kraulen


## Doppelschritte je Sekunde bei Geschwindigkeit v (m/s im Figurenmaßstab)
static func cadence(v: float) -> float:
	return clampf(lerpf(v / 1.52, v / 3.2, smoothstep(1.2, 3.6, v)), 0.45, STEPS_MAX)


## st: moving, mining, mine, night, wpn, kick, sit, phase (< 0: selbst zählen), scale
static func update(p: Dictionary, st: Dictionary, dt: float) -> void:
	var rig: Rig = p["rig"]
	var root: Node3D = p["root"]
	var sc: float = maxf(root.scale.x, 0.01)
	dt = clampf(dt, 0.0001, 0.1)
	# Geschwindigkeit aus der tatsächlichen Bewegung
	var pos := root.position
	var d := pos - (p.get("last", pos) as Vector3)
	p["last"] = pos
	d.y = 0.0
	if d.length() > 4.0 * sc:
		d = Vector3.ZERO
	var vel: Vector3 = (p.get("vel", Vector3.ZERO) as Vector3).lerp(d / dt / sc, 1.0 - exp(-dt * 16.0))
	p["vel"] = vel
	var v := vel.length()
	var moving: bool = st["moving"] and not st["sit"]
	var face := root.rotation.y
	var mine: bool = st["mining"]
	var wpn: String = "" if mine else st["wpn"]
	# Anteile weich nachführen
	var go := func(k: String, to: float, r: float) -> float:
		p["w_" + k] = lerpf(p["w_" + k], to, 1.0 - exp(-dt * r))
		return p["w_" + k]
	var sw: float = go.call("swim", smoothstep(0.3, 0.9, float(st.get("swim", 0.0))), 7.0)
	var kr: float = go.call("kraul", sw if moving and not mine else 0.0, 5.0)
	var jc: int = int(st.get("jet", 0))
	var lu: float = go.call("luft", 1.0 if jc & 4 else 0.0, 16.0 if jc & 4 else 12.0)
	var schub: float = go.call("schub", 1.0 if jc & 8 else 0.0, 11.0)
	var mv: float = go.call("mv", smoothstep(0.05, 0.9, v) * (1.0 - sw) * (0.0 if jc & 4 else 1.0) if moving else 0.0, 13.0)
	_jetpack(p, jc & 3)
	if p["jet"] != null:
		JET.update(p["jet"], schub)
	p["jet_c"] = jc
	var run: float = go.call("run", smoothstep(1.6, 3.6, v), 9.0)
	var aim: float = go.call("aim", 1.0 if wpn != "" else 0.0, 14.0)
	var mw: float = go.call("mine", 1.0 if mine else 0.0, 11.0)
	var sit: float = 1.0 if st["sit"] else 0.0
	if wpn != "":
		p["gun"] = wpn if wpn in WAFFEN else "machine_gun"
	# Laufrichtung gegenüber Blickrichtung: Hüfte dreht mit, ab 100° rückwärts
	var rel := 0.0
	var back := false
	if moving and v > 0.3:
		rel = wrapf(atan2(-vel.z, vel.x) - face, -PI, PI)
		back = absf(rel) > 1.75
		if back:
			rel = wrapf(rel + PI, -PI, PI)
	var hip: float = go.call("hip", clampf(rel, -1.25, 1.25) * mv, 12.0)
	var bw: float = go.call("back", 1.0 if back else 0.0, 12.0)
	# Schritttakt
	var ph: float = p["ph"]
	if st["phase"] >= 0.0:
		ph = fposmod(st["phase"], 1.0)
	elif moving:
		ph = fposmod(ph + dt * (SWIM_RATE if sw > 0.5 else cadence(v)), 1.0)
	p["ph"] = ph
	p["idle_t"] = fposmod(p["idle_t"] + dt / (rig.clips["idle"]["len"] as float), 1.0)
	var it: float = p["idle_t"]
	if sit > 0.5:
		rig.mix("sit", fposmod(Time.get_ticks_msec() * 0.0005, 1.0), 1.0)
	else:
		rig.mix("idle", it, 1.0)
		if mv > 0.002:
			# erst Gang mischen, dann gegen das Stehen
			var iq := rig.q.duplicate()
			var ip := rig.pp
			rig.mix("walk", ph, 1.0)
			rig.mix("run", ph, run)
			if bw > 0.002:
				rig.mix("back", fposmod(ph, 1.0), bw)
			if mv < 0.998:
				for b in rig.n:
					rig.q[b] = iq[b].slerp(rig.q[b], mv)
				rig.pp = ip.lerp(rig.pp, mv)
		if mw > 0.002:
			rig.mix("mine", fposmod(st["mine"] * 1.6 / TAU, 1.0), mw * (1.0 - 0.0 * mv), mv > 0.5)
	var p0: Quaternion = rig.q[rig.pel]
	var s0: Quaternion = rig.q[rig.sp[0]]
	if absf(hip) > 0.004 and sit < 0.5:
		# Becken dreht zur Laufrichtung, Wirbel drehen stufenweise zurück
		var u := rig.up_root
		var g1 := p0 * s0
		var g2: Quaternion = g1 * rig.q[rig.sp[1]]
		var g3: Quaternion = g2 * rig.q[rig.sp[2]]
		var np := Quaternion(u, hip) * p0
		var h1 := Quaternion(u, hip * 0.62) * g1
		var h2 := Quaternion(u, hip * 0.30) * g2
		rig.q[rig.pel] = np
		rig.q[rig.sp[0]] = np.inverse() * h1
		rig.q[rig.sp[1]] = h1.inverse() * h2
		rig.q[rig.sp[2]] = h2.inverse() * g3
		rig.pp = rig.pp.rotated(u, hip)
	if aim > 0.002 and sit < 0.5:
		var clip: String = "pistol" if p["gun"] == "pistol" else "mg"
		var kick: float = clampf(st["kick"], 0.0, 1.0) if wpn != "" else 0.0
		var at := fposmod(it * 2.0, 1.0)
		var pel: Quaternion = rig.q[rig.pel]
		var own: Quaternion = pel * rig.q[rig.sp[0]]
		rig.mix(clip, at, aim, true)
		rig.mix(clip + "_kick", at, aim * kick, true)
		# Brustkorb bleibt ruhig auf das Ziel gerichtet, auch wenn das Becken beim Laufen schwingt
		var ch: Array = rig.chest_of(clip, at)
		rig.q[rig.sp[0]] = pel.inverse() * own.slerp(ch[0], aim)
	var cl: float = float(st.get("climb", 0.0)) * (1.0 - sit)
	if cl > 0.01:
		# Klettern: Hände greifen abwechselnd nach oben, Beine drücken nach
		p["cl_t"] = float(p.get("cl_t", 0.0)) + dt * 7.5
		for sd in [["l", 1.0], ["r", -1.0]]:
			var w: float = sin(p["cl_t"]) * float(sd[1])
			rig.turn("upperarm_" + sd[0], Vector3.RIGHT, -(2.30 + 0.42 * w) * cl)
			rig.turn("lowerarm_" + sd[0], Vector3.RIGHT, -(0.35 - 0.30 * w) * cl)
			rig.turn("thigh_" + sd[0], Vector3.RIGHT, -(0.62 - 0.55 * w) * cl)
			rig.turn("calf_" + sd[0], Vector3.RIGHT, (1.00 - 0.75 * w) * cl)
	if sw > 0.01 and sit < 0.5:
		_schwimmen(rig, sw, kr, ph)
	var rohr: float = float(st.get("tube", INF))
	var tb: float = go.call("tube", 0.0 if is_inf(rohr) else 1.0, 9.0)
	if tb > 0.01:
		_flug(rig, tb)
	var ld: float = float(st.get("land", 0.0)) * (1.0 - lu) * (1.0 - sit)
	if lu > 0.01 and sit < 0.5:
		_sprung(rig, lu, float(st.get("vy", 0.0)), schub, aim)
	if ld > 0.01:
		_federn(rig, ld)
	rig.apply()
	# Schräglage: Beschleunigen, Bremsen, Kurven
	var acc: Vector3 = (vel - (p.get("vel2", vel) as Vector3))
	p["vel2"] = (p.get("vel2", vel) as Vector3).lerp(vel, 1.0 - exp(-dt * 5.0))
	var f := Vector3(cos(face), 0, -sin(face))
	var s := Vector3(sin(face), 0, cos(face))
	var pitch: float = go.call("pitch", clampf(acc.dot(f) * 0.030, -0.16, 0.20) + (0.05 * run * mv if not back else 0.0) + cl * 0.10, 9.0)
	var roll: float = go.call("roll", clampf(acc.dot(s) * 0.030, -0.16, 0.16), 9.0)
	(p["lean"] as Node3D).rotation = Vector3(roll, 0, -pitch) * (1.0 - sit)
	# Beim Schlagen so weit zurücktreten, dass die Spitze die Oberfläche trifft und nicht im Stein steckt
	(p["lean"] as Node3D).position.x = -float(go.call("weg", float(st.get("weg", 0.0)) if mine else 0.0, 9.0)) * (1.0 - sit)
	(p["lean"] as Node3D).position.y = -0.20 * sin(minf(ld, 1.0) * PI * 0.5) * ld
	if lu > 0.01 and sit < 0.5:
		# beim Fliegen legt sich der Körper in die Flugrichtung
		var ln: Node3D = p["lean"]
		var k := clampf(v / 6.0, 0.0, 1.0) * (0.12 + 0.42 * schub)
		ln.rotation += Vector3(vel.normalized().dot(s) * k * 0.6, 0, -vel.normalized().dot(f) * k) * lu
		if schub > 0.01:
			ln.position += Vector3(sin(Time.get_ticks_msec() * 0.0031) * 0.02, sin(Time.get_ticks_msec() * 0.0043) * 0.025, 0) * schub
	if sw > 0.01 and sit < 0.5:
		# Kraulen: Körper liegt fast waagerecht, Schultern am Wasserspiegel; im Stand aufrecht mit leichtem Auf und Ab
		var ln: Node3D = p["lean"]
		var neig := lerpf(0.14, SWIM_NEIG, kr)
		ln.rotation = ln.rotation.lerp(Vector3(sin(ph * TAU) * 0.30 * kr, 0, -neig), sw)
		ln.position.x = lerpf(ln.position.x, -sin(neig) * 0.80, sw)
		ln.position.y = sw * (lerpf(0.0, 1.24 - 1.46 * cos(neig) + 0.02, kr) + sin(Time.get_ticks_msec() * 0.0021) * 0.03)
	if tb > 0.01:
		# in der Röhre: waagerecht mit dem Kopf voran, Körpermitte auf der Achse (0,45 Kacheln über der Standhöhe)
		var ln: Node3D = p["lean"]
		var pit := 0.0 if is_inf(rohr) else rohr
		var wz := -(PI * 0.5 - pit)
		var soll := Vector3(0, 0.45 / sc, 0) - Vector3(sin(-wz) * 0.95, cos(wz) * 0.95, 0)
		ln.rotation = ln.rotation.lerp(Vector3(sin(Time.get_ticks_msec() * 0.0017) * 0.12, 0, wz), tb)
		ln.position = ln.position.lerp(soll, tb)
	# Ausrüstung
	p["pick"].visible = mw > 0.35 and sit < 0.5
	for gk in WAFFEN:
		var g: Dictionary = p["gun_" + gk]
		g["root"].visible = aim > 0.45 and sit < 0.5 and mw < 0.35 and p["gun"] == gk
		g["flash"].visible = g["root"].visible and st["kick"] > 0.55
	var night: float = st["night"]
	p["lamp"].light_energy = night * 2.1


# ---------------------------------------------------------------- Arme für die Ego-Ansicht
static func arms(gun: Callable) -> Dictionary:
	var p := {}
	var root := Node3D.new()                 # hängt an der Kamera; Blick -Z
	var inst: Node3D = load(ARMS).instantiate()
	root.add_child(inst)
	inst.basis = Basis(Vector3.UP, PI)
	inst.position = -(inst.basis * EYE)
	var sk: Skeleton3D = inst.find_children("*", "Skeleton3D", true, false)[0]
	p["meshes"] = _dress(inst, Color(0, 0, 0, 0), true)
	p["rig"] = Rig.new(sk, _load_clips(ARMS, inst, sk))
	for ap in inst.find_children("*", "AnimationPlayer", true, false):
		ap.queue_free()
	_tools(_attach(sk, "tool"), p, gun)
	_vorn(root)
	p["root"] = root
	p["skel"] = sk
	for c: GeometryInstance3D in root.find_children("*", "GeometryInstance3D", true, false):
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		c.extra_cull_margin = 2.0
	return p


## Werkzeug und Waffen der Ego-Ansicht in der Tiefe nach vorn holen (wie die Arme, siehe pilot_arm.gdshader)
static func _vorn(root: Node3D) -> void:
	var neu := {}
	var um := func(m: Material) -> Material:
		if not (m is BaseMaterial3D):
			return m
		if not neu.has(m):
			neu[m] = m.duplicate()
			neu[m].use_z_clip_scale = true
			neu[m].z_clip_scale = 0.3
		return neu[m]
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if mi.material_override != null:
			mi.material_override = um.call(mi.material_override)
		elif mi.mesh != null:
			for i in mi.mesh.get_surface_count():
				mi.set_surface_override_material(i, um.call(mi.get_active_material(i)))


## Höhlenanteil an die Arme weitergeben (dort gibt es kein Sonnenlicht)
static func arms_inside(k: float) -> void:
	suit(Color(0, 0, 0, 0), true).set_shader_parameter("innen", k)


static func arms_pose(p: Dictionary, clip: String, t: float, kick := 0.0) -> void:
	var rig: Rig = p["rig"]
	rig.mix(clip, t, 1.0)
	if kick > 0.0 and rig.clips.has(clip + "_kick"):
		rig.mix(clip + "_kick", t, kick)
	rig.apply()
	p["pick"].visible = clip == "fp_mine"
	for gk in WAFFEN:
		var g: Dictionary = p["gun_" + gk]
		g["root"].visible = clip == ("fp_pistol" if gk == "pistol" else "fp_mg") and (gk == "pistol" or gk == p.get("gun", "machine_gun"))
		g["flash"].visible = g["root"].visible and kick > 0.55


## Jetpack anlegen, wechseln oder ablegen
static func _jetpack(p: Dictionary, stufe: int) -> void:
	if int(p.get("jet_stufe", 0)) == stufe and p.has("jet"):
		return
	p["jet_stufe"] = stufe
	if p.get("jet") != null:
		for m in p["jet"]["meshes"]:
			(p["meshes"] as Array).erase(m)
		p["jet"]["root"].queue_free()
	p["jet"] = null
	if stufe == 0:
		return
	var j := JET.build(stufe)
	var rig: Rig = p["rig"]
	j["root"].transform = rig.sk.get_bone_global_rest(rig.sk.find_bone("spine_03")).affine_inverse()
	p["chest"].add_child(j["root"])
	j["meshes"] = []
	var ov: Material = (p["meshes"][0] as MeshInstance3D).material_overlay
	for mi: MeshInstance3D in j["root"].find_children("*", "MeshInstance3D", true, false):
		if not mi.material_override is ShaderMaterial or mi.visible:
			mi.material_overlay = ov
			j["meshes"].append(mi)
			p["meshes"].append(mi)
	p["jet"] = j
	p["jet_neu"] = true


## In der Luft: beim Steigen ein Knie angezogen, im Fallen breite Haltung, mit Schub hängen die Beine leicht nach hinten
static func _sprung(rig: Rig, k: float, vy: float, schub: float, aim: float) -> void:
	var auf := smoothstep(-0.6, 1.4, vy) * (1.0 - schub)
	var ab := (1.0 - smoothstep(-0.6, 1.4, vy)) * (1.0 - schub)
	var t := Time.get_ticks_msec() * 0.001
	var w := sin(t * 5.2) * 0.05
	rig.turn("thigh_r", Vector3.RIGHT, (-0.95 * auf - 0.52 * ab + (0.10 + w) * schub) * k)
	rig.turn("calf_r", Vector3.RIGHT, (1.25 * auf + 0.70 * ab + (0.42 - w) * schub) * k)
	rig.turn("thigh_l", Vector3.RIGHT, (0.16 * auf - 0.22 * ab + (0.24 - w) * schub) * k)
	rig.turn("calf_l", Vector3.RIGHT, (0.42 * auf + 0.48 * ab + (0.60 + w) * schub) * k)
	for sd in ["l", "r"]:
		rig.turn("foot_" + sd, Vector3.RIGHT, (0.45 * auf + 0.10 * ab + 0.50 * schub) * k)
	var a := k * (1.0 - aim)
	for sd in [["l", 1.0], ["r", -1.0]]:
		var s: float = sd[1]
		var vor := 0.75 * s
		rig.turn("upperarm_" + sd[0], Vector3.RIGHT, (vor * 0.8 * auf - 0.35 * ab - 0.30 * schub) * a)
		rig.turn("upperarm_" + sd[0], Vector3.BACK, s * (0.22 * auf + (0.62 + w) * ab + 0.30 * schub) * a)
		rig.turn("lowerarm_" + sd[0], Vector3.RIGHT, -(0.95 * auf + 0.45 * ab + 0.95 * schub) * a)


## Aufkommen: in die Knie federn
static func _federn(rig: Rig, k: float) -> void:
	for sd in ["l", "r"]:
		rig.turn("thigh_" + sd, Vector3.RIGHT, -0.72 * k)
		rig.turn("calf_" + sd, Vector3.RIGHT, 1.30 * k)
		rig.turn("foot_" + sd, Vector3.RIGHT, -0.55 * k)
	rig.turn("spine_01", Vector3.RIGHT, 0.26 * k)


## Hypertube: gestreckt, Arme am Körper, Kopf im Nacken
static func _flug(rig: Rig, k: float) -> void:
	var t := Time.get_ticks_msec() * 0.001
	for sd in [["l", 0.0, 1.0], ["r", 1.7, -1.0]]:
		var w := sin(t * 9.0 + float(sd[1])) * 0.035
		rig.turn("upperarm_" + sd[0], Vector3.BACK, float(sd[2]) * (0.16 + w) * k)
		rig.turn("upperarm_" + sd[0], Vector3.RIGHT, 0.22 * k)
		rig.turn("lowerarm_" + sd[0], Vector3.RIGHT, -0.18 * k)
		rig.turn("thigh_" + sd[0], Vector3.RIGHT, (0.06 + w * 1.4) * k)
		rig.turn("calf_" + sd[0], Vector3.RIGHT, (0.16 - w) * k)
		rig.turn("foot_" + sd[0], Vector3.RIGHT, 0.75 * k)
	rig.turn("neck", Vector3.RIGHT, -0.40 * k)
	rig.turn("head", Vector3.RIGHT, -0.45 * k)


## Armzüge und Beinschlag, auf die Ruhehaltung aufgesetzt. kr: 0 Wassertreten, 1 Kraulen
static func _schwimmen(rig: Rig, sw: float, kr: float, ph: float) -> void:
	var t := Time.get_ticks_msec() * 0.001
	for sd in [["l", 0.0, 1.0], ["r", 0.5, -1.0]]:
		var a := fposmod(ph + float(sd[1]), 1.0)
		# Kraulen: Arm kommt hinten aus dem Wasser, schwingt über den Kopf nach vorn und zieht unten durch
		var w := a * TAU
		var beug := maxf(0.0, sin(w)) * 1.25 + 0.12
		# Wassertreten: Hände schieben seitlich hin und her
		var tr := sin(t * 2.6 + float(sd[1]) * TAU)
		rig.turn("upperarm_" + sd[0], Vector3.BACK, float(sd[2]) * (0.55 + 0.18 * tr) * sw * (1.0 - kr))
		rig.turn("upperarm_" + sd[0], Vector3.RIGHT, (lerpf(-0.35, w if w < PI else w - TAU, kr) if kr < 0.98 else w) * sw)
		rig.turn("lowerarm_" + sd[0], Vector3.RIGHT, -(lerpf(0.55 + 0.25 * tr, beug, kr)) * sw)
		var k := sin((ph * 3.0 + float(sd[1])) * TAU)
		var tw := sin(t * 3.2 + float(sd[1]) * TAU)
		rig.turn("thigh_" + sd[0], Vector3.RIGHT, lerpf(-0.25 + 0.30 * tw, -0.05 + 0.24 * k, kr) * sw)
		rig.turn("calf_" + sd[0], Vector3.RIGHT, lerpf(0.45 - 0.25 * tw, 0.16 + 0.14 * k, kr) * sw)
		rig.turn("foot_" + sd[0], Vector3.RIGHT, 0.7 * kr * sw)
	rig.turn("neck", Vector3.RIGHT, -0.42 * kr * sw)
	rig.turn("head", Vector3.RIGHT, -0.48 * kr * sw)

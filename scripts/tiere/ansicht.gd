extends Node3D
## Stellt die Tiere dar: Modelle, Bewegung, Fell in der Nähe, Schwärme, Licht des Glutmolchs, Kampfeffekte und Stimmen.

const Modell := preload("res://scripts/tiere/modell.gd")
const Tiere := preload("res://scripts/tiere/tiere.gd")
const M := preload("res://scripts/view3d/mat.gd")
const T := 32.0

var view
var world
var knoten := {}             # Tiernummer -> Modell (siehe modell.gd) mit Zusatzdaten
var _t := 0.0
var _fx := []


func setup(p_view, p_world) -> void:
	view = p_view
	world = p_world
	world.hz.fx.connect(_auf_fx)


func on_new_world() -> void:
	for id in knoten:
		knoten[id]["root"].queue_free()
	knoten = {}
	for f in _fx:
		if is_instance_valid(f["n"]):
			f["n"].queue_free()
	_fx = []


func lagen() -> int:
	return [0, 7, 11, 15][Settings.stufe()]


func update(dt: float, night: float, mitte: Vector2, vr: float) -> void:
	_t += dt
	_lichter = 0
	var da := {}
	var kam: Vector3 = view.cam.global_position - view.position
	for a in world.tiere.liste:
		var id := int(a["id"])
		var p: Vector2 = a["pos"]
		if p.distance_to(mitte) > maxf(vr, 55.0) + 6.0 and not a.has("p"):
			continue
		da[id] = true
		if not knoten.has(id):
			knoten[id] = _neu(a)
		_stellen(knoten[id], a, dt, night, kam)
	for id in knoten.keys():
		if not da.has(id):
			knoten[id]["root"].queue_free()
			knoten.erase(id)
	for f in _fx.duplicate():
		f["t"] = float(f["t"]) + dt
		if not _fx_schritt(f, dt):
			f["n"].queue_free()
			_fx.erase(f)


func _neu(a: Dictionary) -> Dictionary:
	var look: String = Tiere.bio_von(a["art"], a["bio"])
	var n: Dictionary
	if Tiere.ARTEN[a["art"]].get("schwarm", false):
		n = _schwarm(look, int(a["id"]))
	else:
		n = Modell.bauen(look)
		n["glatt"] = n["mi"].material_override
	n["vis"] = Vector3(a["pos"].x, _boden(a, a["pos"]), a["pos"].y)
	n["face"] = float(a["face"])
	n["hoch"] = float(a["hoch"])
	n["root"].position = n["vis"]
	n["stimme"] = randf_range(4.0, 18.0)
	add_child(n["root"])
	return n


## Jede Art einmal bauen (hinter dem Ladebildschirm), damit später nichts hakt
func vorrat(unter: Node3D) -> void:
	var da := {}
	for art in Tiere.ARTEN:
		for bio in 5:
			var look: String = Tiere.bio_von(art, bio)
			if da.has(look):
				continue
			da[look] = true
			if Tiere.ARTEN[art].get("schwarm", false):
				unter.add_child(_schwarm(look, 0)["root"])
				continue
			var n := Modell.bauen(look)
			if lagen() > 0 and float(n["l"].get("fell", 0.0)) > 0.0:
				n["mi"].material_override = _pelz(look, lagen())
			unter.add_child(n["root"])


## Schwarm aus kleinen Käfern: eine MultiMesh, jeder zieht seine eigene Schleife
func _schwarm(look: String, id: int) -> Dictionary:
	var root := Node3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = Modell.netz("glimmkaefer")
	mm.instance_count = 11
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = Modell._mat(look)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-3, -2, -3), Vector3(6, 4, 6))
	root.add_child(mi)
	var l := OmniLight3D.new()
	l.light_color = Color(Modell.look(look)["glut"])
	l.omni_range = 3.0
	l.light_energy = 0.0
	l.shadow_enabled = false
	root.add_child(l)
	return {"root": root, "mm": mm, "licht": l, "saat": id * 7.31, "art": look, "l": Modell.look(look), "t": 0.0}


## Bodenhöhe: Partner folgen auch auf Rampen, Treppen und Zwischendecken
func _boden(a: Dictionary, p: Vector2) -> float:
	var h: float = view.foot.surf(p.x, p.y)
	if world.is_water(Vector2i(p.floor())) and not world.bau.belegt(Vector2i(p.floor())):
		h = maxf(h, -0.02)
	if a.has("p") and a["wer"] == Net.wer() and not world.bau.list.is_empty():
		var f: float = view.main.foot_y
		if f > h + 0.6 and p.distance_to(view.main.player_pos / T) < 9.0:
			var s: float = world.bau.surf(p.x, p.y, f + 0.6)
			if s > h:
				h = s
	return h


func _stellen(n: Dictionary, a: Dictionary, dt: float, night: float, kam: Vector3) -> void:
	var root: Node3D = n["root"]
	var d: Dictionary = Tiere.ARTEN[a["art"]]
	var alt: Vector3 = n["vis"]
	var p: Vector2 = Vector2(alt.x, alt.z)
	if p.distance_to(a["pos"]) > 6.0:
		p = a["pos"]
		alt = Vector3(p.x, _boden(a, p), p.y)
	else:
		p = p.lerp(a["pos"], minf(1.0, dt * 12.0))
	var fern := kam.distance_to(alt)
	root.visible = fern < 95.0
	n["hoch"] = lerpf(n["hoch"], a["hoch"], minf(1.0, dt * 6.0))
	var h := _boden(a, p)
	var y := lerpf(alt.y - n["hoch"] if n.has("hy") else h, h, minf(1.0, dt * (9.0 if h < alt.y else 14.0)))
	if d.get("segelt", false):
		# weit oben: Unebenheiten nur ganz sanft folgen
		n["hy"] = lerpf(n.get("hy", h), h, minf(1.0, dt * 0.6))
	else:
		n["hy"] = lerpf(n.get("hy", h), h, minf(1.0, dt * 12.0))
	y = n["hy"] + n["hoch"]
	var neu := Vector3(p.x, y, p.y)
	var steig := (neu.y - alt.y) / maxf(dt, 0.001)
	n["vis"] = neu
	root.position = neu
	if n.has("mm"):
		_schwirren(n, dt, night, fern)
		return
	var w: float = n["face"]
	var df := angle_difference(w, a["face"])
	n["face"] = w + df * minf(1.0, dt * 10.0)
	root.rotation.y = -n["face"]
	if not root.visible:
		return
	# Fell nur in der Nähe
	var war: int = n.get("lagen", 0)
	var will := 0
	if fern < (17.0 if a.has("p") else 14.0) and not (a.has("p") and view.fp and fern < 0.5):
		# nah dicht, weiter weg weniger Schalen (Grenzen mit Spiel, damit nichts flackert)
		var f1 := fern - (0.5 if war == lagen() else 0.0)
		will = lagen() if f1 < 3.5 else ceili(lagen() * (0.6 if fern - (0.7 if war > lagen() * 0.5 else 0.0) < 7.0 else 0.35))
	if war != will:
		n["lagen"] = will
		if will > 0 and float(n["l"].get("fell", 0.0)) > 0.0:
			n["mi"].material_override = _pelz(n["art"], will)
		else:
			n["mi"].material_override = n["glatt"]
	# weit weg und außerhalb des Bildes genügt jedes dritte Bild
	n["rest"] = float(n.get("rest", 0.0)) + dt
	if (fern > 40.0 or not view.im_bild(neu, Vector3.ONE, 4.0)) and (Engine.get_process_frames() + int(a["id"])) % 3 != 0:
		return
	var st := {"tempo": a["v"], "dreh": -df / 0.25, "tun": a["tun"], "flug": a["flug"], "steigt": clampf(steig * 0.35, -1.0, 1.0), "orts": true}
	if fern < 22.0 and not a["flug"]:
		st["boden"] = _fuss.bind(root, h)
	st["blick"] = _blick(a, neu, n["face"])
	n["hieb"] = maxf(0.0, float(n.get("hieb", 0.0)) - dt * 4.0)
	n["mi"].set_instance_shader_parameter("treffer", n["hieb"])
	Modell.bewegen(n, st, n["rest"])
	n["rest"] = 0.0
	_laute(n, a, fern)
	_schein(n, a, dt)
	_leuchten(n, a, night, fern)
	n["stimme"] = float(n["stimme"]) - dt
	if n["stimme"] <= 0.0:
		n["stimme"] = randf_range(9.0, 26.0)
		if fern < 24.0 and not a["tun"] in ["schlaf", "aus"]:
			stimme(a, 0.35, "froh" if a["tun"] == "freude" or (a.has("p") and randf() < 0.4) else "")


static var _pelze := {}
func _pelz(art: String, n: int) -> ShaderMaterial:
	var k := "%s%d" % [art, n]
	if not _pelze.has(k):
		var m: ShaderMaterial = Modell._mat(art).duplicate()
		m.next_pass = Modell._pelz(art, n)
		_pelze[k] = m
	return _pelze[k]


## laune: "" Ruf, "froh", "aua", "warn"
func stimme(a: Dictionary, laut := 0.7, laune := "") -> void:
	var n: String = "tier_" + a["art"]
	if laune != "" and Sfx._pick(n + "_" + laune) != null:
		n += "_" + laune
	Sfx.play_at(n, a["pos"] * T, laut, 0.07)


## Geräusche zu dem, was das Tier gerade tut
func _laute(n: Dictionary, a: Dictionary, fern: float) -> void:
	var tun: String = a["tun"]
	if tun != n.get("tun_alt", ""):
		n["tun_alt"] = tun
		if tun == "angriff" and fern < 30.0:
			stimme(a, 0.7, "warn")
	if fern > 12.0:
		return
	var r: Dictionary = n.get("ruhe", {})
	var was: String = r.get("was", "")
	if was != n.get("ruhe_alt", ""):
		n["ruhe_alt"] = was
		var name_ := ""
		match was:
			"schnuppern": name_ = "tier_schnauben" if a["art"] == "dornruecken" else "tier_schnuppern"
			"schuetteln": name_ = "tier_schuetteln"
			"gaehnen": name_ = "tier_gaehnen" if a["art"] == "rako" else "tier_schnauben"
		if name_ != "" and a["art"] != "glutmolch":
			Sfx.play_at(name_, a["pos"] * T, 0.45, 0.08)
	if n["l"]["gang"] == "vogel" and a["flug"]:
		var z := floorf(float(n.get("fl", 0.0)) / TAU + 0.25)
		if z != n.get("fl_alt", z) and float(n.get("k_schl", 0.0)) > 0.3:
			Sfx.play_at("tier_fluegel", a["pos"] * T, 0.30, 0.12)
		n["fl_alt"] = z


## Bodenhöhe unter einem Fuß, gemessen an der Höhe unter dem Körper
func _fuss(z: Vector3, root: Node3D, h: float) -> float:
	var c := cos(root.rotation.y)
	var s := sin(root.rotation.y)
	var x := root.position.x + z.x * c + z.z * s
	var q := root.position.z - z.x * s + z.z * c
	var f: float = view.foot.surf(x, q)
	return f - h if absf(f - h) < 0.5 else 0.0


## Wohin schaut das Tier? Zum Gegner, zum Partner oder zum Spieler, der es füttert
func _blick(a: Dictionary, ort: Vector3, face: float) -> Variant:
	var zu: Variant = null
	if a["tun"] == "angriff" or int(a.get("feind", -1)) >= 0:
		for cr in world.hz.creatures:
			if int(cr["id"]) == int(a.get("feind", -1)):
				zu = Vector3(cr["pos"].x / T, ort.y + 0.3, cr["pos"].y / T)
	if zu == null:
		var me: Vector2 = view.main.player_vis() / T
		var nd := me.distance_to(a["pos"])
		if nd < 7.0 and a["v"] < 1.5 and (a.has("p") or a["tun"] == "" or a["tun"] == "freude") and a["tun"] != "schlaf":
			zu = Vector3(me.x, view.main.foot_vis() + 0.75, me.y)
	if zu == null:
		return null
	var d: Vector3 = zu - ort
	if absf(angle_difference(face, atan2(d.z, d.x))) > 2.2:
		return null
	return Basis(Vector3.UP, face) * d


## Leuchtzeichnung: im Schlaf gedämpft, bei Freude und Gefahr heller
func _schein(n: Dictionary, a: Dictionary, dt: float) -> void:
	var ziel := 1.0
	match str(a["tun"]):
		"schlaf": ziel = 0.40
		"aus": ziel = 0.12
		"freude": ziel = 1.9
		"angriff": ziel = 1.6
	if a.has("p"):
		ziel *= 1.15
	var war: float = n.get("wach", -1.0)
	var w := lerpf(war, ziel, minf(1.0, dt * 2.5)) if war >= 0.0 else ziel
	if absf(w - war) > 0.004:
		n["wach"] = w
		n["mi"].set_instance_shader_parameter("wach", w)
	if not n.has("saat_"):
		n["saat_"] = true
		n["mi"].set_instance_shader_parameter("saat", fposmod(int(a["id"]) * 0.377, 1.0))


var _lichter := 0                # wie viele Tiere in diesem Bild schon Licht geben

func _leuchten(n: Dictionary, a: Dictionary, night: float, fern: float) -> void:
	if a["art"] != "glutmolch":
		# die übrigen werfen nachts einen schwachen Schein auf den Boden ringsum (nur die nächsten paar)
		var an: bool = night > 0.25 and fern < 15.0 and Settings.stufe() > 0 and _lichter < 5 and int(n["l"].get("muster", 0)) > 0
		if an:
			_lichter += 1
			if not n.has("licht"):
				var s := OmniLight3D.new()
				s.light_color = Color(n["l"]["glut"])
				var m: Vector3 = n["l"].get("mitte", Vector3(0, 0.4, 0))
				s.position = Vector3(m.x, m.y * 1.7 + 0.2, 0)
				s.shadow_enabled = false
				s.omni_range = 1.6 + m.y * 1.6
				n["root"].add_child(s)
				n["licht"] = s
			n["licht"].light_energy = clampf((night - 0.25) * 1.6, 0.0, 1.0) * clampf(float(n["l"].get("mitte", Vector3(0, 0.4, 0)).y) * 1.1, 0.2, 0.5) * float(n.get("wach", 1.0))
		if n.has("licht"):
			n["licht"].visible = an
		return
	if not n.has("licht"):
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.52, 0.20)
		l.position = Vector3(0, 0.55, 0)
		l.shadow_enabled = false
		n["root"].add_child(l)
		n["licht"] = l
	var k := clampf(night * 1.4, 0.0, 1.0)
	n["licht"].omni_range = 11.0 if a.has("p") else 5.0
	n["licht"].light_energy = k * (2.6 if a.has("p") else 1.1) * (0.92 + 0.08 * sin(_t * 7.0 + a["id"])) * (0.2 if a["tun"] == "aus" else 1.0)
	n["licht"].visible = k > 0.03


func _schwirren(n: Dictionary, dt: float, night: float, fern: float) -> void:
	n["t"] = float(n["t"]) + dt
	var k := clampf(night * 1.6, 0.15, 1.0)
	n["licht"].light_energy = k * 0.9 if fern < 30.0 else 0.0
	n["licht"].visible = fern < 30.0 and night > 0.1
	if fern > 45.0:
		n["root"].visible = false
		return
	var t: float = n["t"]
	for i in n["mm"].instance_count:
		var s: float = n["saat"] + i * 2.399
		var o := Vector3(sin(t * (0.5 + 0.05 * i) + s) * 1.3 + sin(t * 1.7 + s * 3.0) * 0.25, sin(t * 0.9 + s * 2.0) * 0.45 + 0.1 * sin(t * 3.1 + s), cos(t * (0.43 + 0.06 * i) + s * 1.3) * 1.3 + cos(t * 1.9 + s) * 0.25)
		var v := Vector3(cos(t * (0.5 + 0.05 * i) + s), 0, -sin(t * (0.43 + 0.06 * i) + s * 1.3))
		var b := Basis(Vector3.UP, atan2(-v.z, v.x)) * Basis(Vector3.RIGHT, sin(t * 60.0 + s) * 0.25)
		n["mm"].set_instance_transform(i, Transform3D(b.scaled(Vector3.ONE * (1.15 + 0.25 * sin(s))), o))


# ---------------------------------------------------------------- Effekte
func _auf_fx(kind: String, pos: Vector2, extra) -> void:
	if not kind.begins_with("tier_"):
		return
	var p := Vector3(pos.x / T, view.gy(pos.x / T, pos.y / T) + 0.35, pos.y / T)
	match kind:
		"tier_biss":
			_wolke(p, Color(0.75, 0.95, 0.35), 10, 0.16, 2.6, 0.5)
			Sfx.play_at("tier_biss", pos, 0.8, 0.15)
		"tier_frost":
			_wolke(p, Color(0.65, 0.92, 1.0), 26, 0.14, 3.2, 0.9)
			Sfx.play_at("tier_frost", pos, 0.8, 0.12)
		"tier_erde":
			_wolke(p - Vector3(0, 0.25, 0), Color(0.42, 0.30, 0.20), 18, 0.16, 2.4, 0.8)
			Sfx.play_at("mine_stone", pos, 0.6, 0.1)
		"tier_aua":
			var n: Dictionary = knoten.get(int(extra.x), {})
			if not n.is_empty():
				n["hieb"] = 1.0
			var a: Variant = world.tiere.nach_id(int(extra.x))
			if a != null and randf() < 0.5:
				stimme(a, 0.6, "aua")
		"tier_glut":
			var z := Vector3(extra.x, view.gy(extra.x, extra.y) + 0.4, extra.y)
			var mi := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.11
			sm.height = 0.22
			mi.mesh = sm
			mi.material_override = M.emissive(Color(1.0, 0.42, 0.10), 5.0)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
			var tr: CPUParticles3D = M.particles(mi, Vector3.ZERO, "fire")
			tr.local_coords = false
			tr.amount = 22
			tr.lifetime = 0.35
			tr.scale_amount_min = 0.8
			tr.scale_amount_max = 1.5
			tr.emitting = true
			var l: OmniLight3D = M.light(mi, Vector3.ZERO, Color(1.0, 0.5, 0.2), 5.0)
			l.light_energy = 2.0
			_fx.append({"n": mi, "t": 0.0, "art": "glut", "von": p, "zu": z, "px": Vector2(extra.x, extra.y) * T})
			Sfx.play_at("tier_glut", pos, 0.8, 0.1)
		"tier_sporen":
			_wolke(p + Vector3(0, 0.2, 0), Color(0.35, 0.95, 0.82), 60, 0.22, 3.4, 1.9)
			_wolke(p + Vector3(0, 0.2, 0), Color(0.75, 0.45, 0.95), 30, 0.30, 2.6, 2.2)
			Sfx.play_at("tier_sporen", pos, 0.8, 0.1)


func _wolke(p: Vector3, col: Color, n: int, gr: float, v: float, dauer: float) -> void:
	var b: CPUParticles3D = view.hv._burst(p, col, n, gr, v)
	b.lifetime = dauer
	var g := Gradient.new()
	g.set_color(0, col)
	g.set_color(1, Color(col, 0.0))
	b.color_ramp = g
	if dauer > 1.5:
		b.gravity = Vector3(0, 0.15, 0)          # Sporen schweben
		b.damping_min = 2.0
		b.damping_max = 3.0
	_fx.append({"n": b, "t": 0.0, "art": "wolke", "ende": dauer + 0.4})


func _fx_schritt(f: Dictionary, _dt: float) -> bool:
	if not is_instance_valid(f["n"]):
		return false
	if f["art"] == "wolke":
		return f["t"] < f["ende"]
	var k: float = f["t"] / 0.38
	if k >= 1.0:
		_wolke(f["zu"], Color(1.0, 0.5, 0.15), 22, 0.18, 3.0, 0.6)
		return false
	f["n"].position = f["von"].lerp(f["zu"], k) + Vector3(0, sin(k * PI) * 0.7, 0)
	return true

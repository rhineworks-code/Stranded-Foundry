extends RefCounted
## Fliegende Schiffe im Modus „Neue Heimat“: die HELIOS und die Fähren von der Erde. Beide sind Schwesterschiffe der
## AURORA in Weiß und Blau und landen senkrecht auf vier Hubdüsen. Nase nach +X, Boden bei y = 0.

const AUR := preload("res://scripts/view3d/aurora.gd")
const JET := preload("res://scripts/view3d/jetpack3d.gd")
const M := preload("res://scripts/view3d/mat.gd")
const DUESEN := [Vector3(1.05, -0.30, 0.26), Vector3(1.05, -0.30, -0.26), Vector3(-1.35, -0.30, 0.42), Vector3(-1.35, -0.30, -0.42)]
const DAUER := 11.0                              # Sekunden vom Auftauchen bis zum Aufsetzen


static func bauen(r: Node3D, p: Dictionary) -> void:
	AUR.build(r, p, "helios")
	p["hull_mat"].set_shader_parameter("damage", 0.0)
	p["glut"] = r.find_children("glut*", "", true, false)
	for g in p["glut"]:
		g.visible = false
	var body: Node3D = p["body"]
	var strahlen := []
	for i in DUESEN.size():
		var mi := MeshInstance3D.new()
		mi.mesh = _netz()
		var m := ShaderMaterial.new()
		m.shader = preload("res://scripts/intro/plume.gdshader")
		m.set_shader_parameter("tone", Vector3(0.45, 0.68, 1.0) * 1.6)
		m.set_shader_parameter("seed", i * 1.7)
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = DUESEN[i]
		mi.rotation.z = -PI * 0.5
		mi.visible = false
		body.add_child(mi)
		strahlen.append([mi, m])
	p["strahlen"] = strahlen
	p["licht"] = M.light(body, Vector3(0, -0.9, 0), Color(0.62, 0.78, 1.0), 9.0)
	p["licht"].light_energy = 0.0
	p["licht"].visible = false
	p["staub_t"] = 0.0


static var _n: ArrayMesh

static func _netz() -> ArrayMesh:
	if _n == null:
		_n = JET._strahl()
	return _n


## Lage im Flug. h: Höhe über dem Boden (Kacheln), schub 0 … 1, nick: Nase hoch (Bogenmaß), rad: Fahrwerk 0 = draußen
static func flug(p: Dictionary, h: float, schub: float, nick := 0.0, rad := 0.0) -> void:
	var body: Node3D = p["body"]
	var sc: float = maxf(p["root"].scale.y, 0.01)
	var t := Time.get_ticks_msec() * 0.001
	var wackel := clampf(h / 6.0, 0.0, 1.0)
	body.position.y = 0.85 + h / sc + sin(t * 1.7) * 0.03 * wackel
	body.rotation = Vector3(sin(t * 1.1) * 0.02 * wackel, 0, nick)
	AUR.gear_fold(p["gear"], rad)
	for i in p["strahlen"].size():
		var mi: MeshInstance3D = p["strahlen"][i][0]
		mi.visible = schub > 0.03
		if mi.visible:
			var fl := 0.92 + 0.08 * sin(t * 47.0 + i * 2.1) + 0.05 * sin(t * 29.0 + i)
			var l := 1.5 * fl * (0.35 + 0.65 * schub)
			mi.scale = Vector3(minf(l, maxf(0.25, h / sc + 0.55)), 0.15, 0.15)
			(p["strahlen"][i][1] as ShaderMaterial).set_shader_parameter("power", schub)
	p["licht"].visible = schub > 0.03
	p["licht"].light_energy = schub * (2.4 + 0.3 * sin(t * 41.0))


## Landung: Höhe und Schub, k = 0 (weit oben) … 1 (steht)
static func anflug(p: Dictionary, k: float) -> float:
	var r := 1.0 - k
	var b := bahn(k)
	flug(p, b[0], b[1], 0.10 * clampf(r * 3.0, 0.0, 1.0), clampf((r - 0.30) / 0.22, 0.0, 1.0))
	return b[0]


## Höhe und Schub bei der Landung
static func bahn(k: float) -> Array:
	return [70.0 * pow(1.0 - k, 2.4), clampf(minf((k - 0.05) * 6.0, (1.0 - k) * 26.0), 0.0, 1.0)]

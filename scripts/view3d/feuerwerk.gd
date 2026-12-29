extends Node3D
## Feuerwerk über der Siedlung: ein paar Raketen, jede ein Netz aus Funken, das der Shader bewegt.

const T := 32.0
const FARBEN := [[Color(1.0, 0.22, 0.16), Color(1.0, 0.80, 0.42)], [Color(0.24, 0.56, 1.0), Color(0.86, 0.92, 1.0)], [Color(0.30, 1.0, 0.42), Color(1.0, 0.95, 0.60)],
	[Color(1.0, 0.66, 0.20), Color(1.0, 0.84, 0.46)], [Color(0.86, 0.34, 1.0), Color(0.40, 0.86, 1.0)], [Color(1.0, 0.40, 0.66), Color(1.0, 0.92, 0.86)]]
const VIELE := 8                 # gleichzeitig
const FUNKEN := 130
const SCHWEIF := 6

static var _netz: ArrayMesh
var _l: Array = []               # {"mi", "m", "t", "ende", "ort", "laut", "licht"}
var _bis := 0.0


static func netz() -> ArrayMesh:
	if _netz != null:
		return _netz
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var c := PackedColorArray()
	var ix := PackedInt32Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in FUNKEN:
		# gleichmäßig auf der Kugel, ein wenig gestört
		var y := 1.0 - 2.0 * (i + 0.5) / FUNKEN
		var w := i * 2.39996
		var r := sqrt(1.0 - y * y)
		var d := (Vector3(cos(w) * r, y, sin(w) * r) + Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * 0.05).normalized()
		var q := Vector2(rng.randf_range(0.86, 1.0) if i % 3 > 0 else rng.randf_range(0.45, 0.6), rng.randf())
		for s in SCHWEIF:
			var b := v.size()
			for e in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				v.append(d)
				uv.append(e)
				uv2.append(q)
				c.append(Color(s * 0.035, 0, 0))
			for k in [0, 1, 2, 0, 2, 3]:
				ix.append(b + k)
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = uv2
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_INDEX] = ix
	_netz = ArrayMesh.new()
	_netz.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return _netz


## o: Startpunkt am Boden (lokal)
func rakete(o: Vector3, farbe := -1) -> void:
	if _l.size() >= VIELE:
		return
	var mi := MeshInstance3D.new()
	mi.mesh = netz()
	var m := ShaderMaterial.new()
	m.shader = preload("res://scripts/view3d/feuerwerk.gdshader")
	var f: Array = FARBEN[randi() % FARBEN.size() if farbe < 0 else farbe]
	# einige zerplatzen tief genug, dass man sie auch aus der Vogelansicht sieht
	var h := randf_range(9.0, 13.0) if randf() < 0.55 else randf_range(16.0, 24.0)
	var weide := randf() < 0.28
	if weide:
		f = FARBEN[3]
	m.set_shader_parameter("farbe", Vector3(f[0].r, f[0].g, f[0].b))
	m.set_shader_parameter("farbe2", Vector3(f[1].r, f[1].g, f[1].b))
	m.set_shader_parameter("rad", randf_range(4.0, 5.5) if h < 14.0 else randf_range(5.5, 8.5))
	m.set_shader_parameter("hoehe", h)
	m.set_shader_parameter("weide", float(weide))
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-10, -26, -10), Vector3(20, 38, 20))
	mi.position = o + Vector3(randf_range(-2.0, 2.0), h, randf_range(-2.0, 2.0))
	mi.rotation.y = randf() * TAU
	add_child(mi)
	var li := OmniLight3D.new()
	li.light_color = f[0].lerp(Color.WHITE, 0.35)
	li.omni_range = 46.0
	li.omni_attenuation = 0.7
	li.light_energy = 0.0
	li.shadow_enabled = false
	mi.add_child(li)
	_l.append({"mi": mi, "m": m, "t": -1.25, "ende": 3.7 if weide else 2.2, "laut": 0, "licht": li, "weide": weide})
	m.set_shader_parameter("t", -1.25)


## an: es wird geschossen; c: Mitte der Siedlung, ohr: Hörer (Weltpixel)
func update(dt: float, an: bool, c: Vector3, ohr: Vector2, dicht := 1.0) -> void:
	if an:
		_bis -= dt * dicht
		if _bis <= 0.0:
			_bis = randf_range(0.5, 2.2)
			for i in (1 if randf() < 0.7 else 3):
				rakete(c + Vector3(randf_range(-9.0, 9.0), 0, randf_range(-9.0, 9.0)))
	for e in _l.duplicate():
		e["t"] += dt
		var t: float = e["t"]
		e["m"].set_shader_parameter("t", t)
		var k: float = exp(-t * (1.6 if e["weide"] else 3.2)) if t >= 0.0 else 0.0
		e["licht"].light_energy = k * 3.2
		# Der Knall kommt mit der Entfernung später an (1 Kachel = 2 m)
		var ort := Vector2(e["mi"].position.x, e["mi"].position.z) * T
		var weit := ort.distance_to(ohr) / T
		var spaet := t - minf(weit / 170.0, 1.5)
		if e["laut"] == 0 and spaet >= 0.0:
			e["laut"] = 1
			var v := clampf(1.0 - weit / 150.0, 0.0, 1.0)
			if v > 0.02:
				Sfx.play("feuerwerk", 0.9 * v * v, 0.10, 0.02)
		if e["laut"] == 1 and spaet >= 0.45:
			e["laut"] = 2
			var v := clampf(1.0 - weit / 90.0, 0.0, 1.0)
			if v > 0.05 and randf() < 0.6:
				Sfx.play("feuerwerk_knistern", 0.7 * v, 0.12, 0.3)
		if t >= e["ende"]:
			e["mi"].queue_free()
			_l.erase(e)


func leeren() -> void:
	for e in _l:
		e["mi"].queue_free()
	_l = []


func ruhig() -> bool:
	return _l.is_empty()

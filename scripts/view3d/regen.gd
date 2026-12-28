extends Node3D
## Regen: Tropfen als Streifen in Fallrichtung (regen.gdshader), Aufschläge am Boden (spritzer.gdshader).
## Der Quader mit den Tropfen folgt der Kamera und wächst beim Herauszoomen mit, damit es überall im Bild regnet.
## Unter Hallendächern bleibt es trocken: Eine kleine Karte mit den Dachhöhen blendet dort die Tropfen aus.

const N := 2600                   # Tropfen je Schicht
const KARTE := 96                 # Kantenlänge der Dachkarte (Kacheln)
const SPRITZ := 1100

var view = null
var world = null
var an := 0.0                     # 0..1, blendet weich ein und aus
var _schicht := []                # [{"mi", "mat", "lauf", "fall"}]
var _netz: ArrayMesh
var _mm: MultiMesh
var _smat: ShaderMaterial
var _smi: MultiMeshInstance3D
var _zeit := 0.0
var _boe := 0.0
var _si := 0
var _srest := 0.0
var _alt := Vector3.INF
var _dach_tex: ImageTexture
var _dach_rev := -1
var _dach_c := Vector2i(-99999, 0)


func setup(v, w) -> void:
	view = v
	world = w
	_netz = _tropfen()
	for i in 4:
		var m := ShaderMaterial.new()
		m.shader = preload("res://scripts/view3d/regen.gdshader")
		var mi := MeshInstance3D.new()
		mi.mesh = _netz
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.custom_aabb = AABB(Vector3(-4000, -200, -4000), Vector3(8000, 600, 8000))
		mi.visible = false
		add_child(mi)
		_schicht.append({"mi": mi, "mat": m, "lauf": Vector3(i * 0.37, i * 0.61, i * 0.23), "kasten": Vector3.ONE, "c": Vector3.ZERO})
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_custom_data = true
	_mm.mesh = _spritz_netz()
	_mm.instance_count = SPRITZ
	for i in SPRITZ:
		_mm.set_instance_custom_data(i, Color(-100, 1, 0, 0))
	_smat = ShaderMaterial.new()
	_smat.shader = preload("res://scripts/view3d/spritzer.gdshader")
	_smi = MultiMeshInstance3D.new()
	_smi.multimesh = _mm
	_smi.material_override = _smat
	_smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_smi.custom_aabb = AABB(Vector3(-4000, -200, -4000), Vector3(8000, 600, 8000))
	_smi.visible = false
	add_child(_smi)


static func _tropfen() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var c := PackedFloat32Array()
	var ix := PackedInt32Array()
	for i in N:
		var s := [rng.randf(), rng.randf(), rng.randf(), rng.randf()]
		for q in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)]:
			v.append(Vector3(q.x, q.y, 0))
			uv.append(q + Vector2(0.5, 0.5))
			c.append_array(PackedFloat32Array(s))
		for k in [0, 1, 2, 0, 2, 3]:
			ix.append(i * 4 + k)
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_CUSTOM0] = c
	a[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return m


## liegender Ring (Farbe 0) und aufrechtes Krönchen (Farbe 1)
static func _spritz_netz() -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-1, 0, -1), Vector3(1, 0, -1), Vector3(1, 0, 1), Vector3(-1, 0, 1), Vector3(-1, 0, 0), Vector3(1, 0, 0), Vector3(1, 1, 0), Vector3(-1, 1, 0)])
	a[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)])
	var f := PackedColorArray()
	for i in 8:
		f.append(Color(0, 0, 0) if i < 4 else Color(1, 0, 0))
	a[Mesh.ARRAY_COLOR] = f
	a[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3, 4, 5, 6, 4, 6, 7])
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


## staerke 0..1 (Regen 0,6, Sturm 1), hell = Helligkeit der Umgebung 0..1, blitz = Aufleuchten bei einem Blitz
func update(dt: float, staerke: float, hell: float, blitz: float) -> void:
	an = move_toward(an, staerke, dt * 0.5)
	var da := an > 0.01
	_smi.visible = da
	for s in _schicht:
		s["mi"].visible = da
	if not da:
		_alt = Vector3.INF
		return
	_zeit += dt
	if _zeit > 3600.0:
		_zeit = 0.0
		for i in SPRITZ:
			_mm.set_instance_custom_data(i, Color(-100, 1, 0, 0))
	var cam: Camera3D = view.cam
	var c: Vector3 = cam.global_position - view.global_position
	if _alt == Vector3.INF or c.distance_to(_alt) > 60.0:
		_alt = c
	_dachkarte(c)
	# Wind: ein wenig schräg, mit Böen; im Sturm deutlich
	_boe = lerpf(_boe, sin(_zeit * 0.43) * 0.5 + sin(_zeit * 1.13 + 1.7) * 0.3 + sin(_zeit * 2.9) * 0.12, minf(1.0, dt * 2.0))
	var sturm := smoothstep(0.65, 1.0, an)
	var schraeg := lerpf(0.07, 0.42, sturm) * (1.0 + _boe * 0.6)
	var hoehe := get_viewport().get_visible_rect().size.y * get_viewport().get_screen_transform().get_scale().y
	var pixel := 2.0 * tan(deg_to_rad(cam.fov) * 0.5) / maxf(hoehe, 200.0)
	var licht := Color(0.62, 0.70, 0.80).lerp(Color(0.85, 0.90, 0.97), 0.4) * lerpf(0.26, 1.0, hell)
	licht = licht.lerp(Color(1.1, 1.15, 1.25), clampf(blitz, 0.0, 1.0) * 0.8)
	var fp: bool = view.fp
	var feld := _feld(cam, c)
	for i in 4:
		var s: Dictionary = _schicht[i]
		var m: ShaderMaterial = s["mat"]
		var fall := Vector3(schraeg * (0.85 + 0.1 * i), -1.0, schraeg * 0.35).normalized()
		var box: Vector3
		var mitte: Vector3
		var v := lerpf(9.5, 13.0, sturm) * (0.9 + 0.08 * i)
		var heller := licht
		if fp:
			# vier ineinander liegende Räume: nahe, große Tropfen und ferne, dichte Schleier
			var g: float = [5.0, 12.0, 26.0, 52.0][i]
			box = Vector3(g, minf(g, 26.0), g)
			var vor := -cam.global_transform.basis.z
			mitte = c + Vector3(vor.x, 0, vor.z).normalized() * g * 0.32
			m.set_shader_parameter("laenge", [0.34, 0.46, 0.62, 0.9][i])
			m.set_shader_parameter("breite", [0.0045, 0.006, 0.009, 0.014][i])
			m.set_shader_parameter("nah", [0.7, 2.0, 5.0, 10.0][i])
			m.set_shader_parameter("fern", g * 0.8)
			m.set_shader_parameter("staerke", an * [0.42, 0.40, 0.34, 0.26][i])
			if i < 2:
				heller = licht.lerp(Color(0.62, 0.68, 0.76), 0.55 * (1.0 - hell))        # Helmlampe
		else:
			# von oben: der ganze sichtbare Ausschnitt vom Boden bis unter die Kamera
			var r: Rect2 = feld[0]
			var hoch: float = feld[1]
			var gr := maxf(1.0, hoch / 26.0)
			box = Vector3(r.size.x, hoch, r.size.y)
			mitte = Vector3(r.get_center().x, feld[2] + hoch * 0.5, r.get_center().y)
			v *= lerpf(1.0, gr, 0.55)
			m.set_shader_parameter("laenge", (0.42 + 0.10 * i) * lerpf(1.0, gr, 0.75))
			m.set_shader_parameter("breite", 0.0075 * lerpf(1.0, gr, 0.75))
			m.set_shader_parameter("nah", hoch * 0.30)
			m.set_shader_parameter("fern", 400.0)
			m.set_shader_parameter("staerke", an * lerpf(0.36, 0.95, smoothstep(14.0, 85.0, hoch)))
		# In der Welt verankert: Was sich die Kamera bewegt, zieht der Lauf wieder ab
		var l: Vector3 = s["lauf"]
		var alt_box: Vector3 = s["kasten"]
		l += (fall * v * dt - (mitte - s["c"])) / box if s["c"] != Vector3.ZERO and mitte.distance_to(s["c"]) < 40.0 and absf(alt_box.x / box.x - 1.0) < 0.2 else fall * v * dt / box
		s["lauf"] = Vector3(fposmod(l.x, 1.0), fposmod(l.y, 1.0), fposmod(l.z, 1.0))
		s["kasten"] = box
		s["c"] = mitte
		m.set_shader_parameter("kasten", box)
		m.set_shader_parameter("mitte", mitte)
		m.set_shader_parameter("cam", c)
		m.set_shader_parameter("lauf", s["lauf"])
		m.set_shader_parameter("fall", fall)
		m.set_shader_parameter("pixel", pixel)
		m.set_shader_parameter("licht", Vector3(heller.r, heller.g, heller.b))
		m.set_shader_parameter("boden", (feld[2] as float) - 3.0)
	_spritzer(dt, c, feld, licht)
	_alt = c


## Sichtbarer Ausschnitt am Boden: [Rechteck, Höhe des Regenraums, Bodenhöhe]
func _feld(cam: Camera3D, c: Vector3) -> Array:
	var p: Vector2 = view.main.player_vis() / 32.0
	var y: float = view.gy(p.x, p.y)
	if view.fp:
		return [Rect2(p - Vector2(9, 9), Vector2(18, 18)), 26.0, y]
	var gr := cam.get_viewport().get_visible_rect().size
	var r := Rect2(Vector2(c.x, c.z), Vector2.ZERO)
	var weit: float = maxf(view.dist, 8.0) * 2.6
	for e in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), Vector2(0.5, 0.5)]:
		var o: Vector3 = cam.project_ray_origin(gr * e) - view.position
		var d := cam.project_ray_normal(gr * e)
		var t: float = (y - o.y) / d.y if d.y < -0.02 else 1e6
		var flach := Vector2(d.x, d.z)
		t = minf(t, weit / maxf(flach.length(), 0.05))
		r = r.expand(Vector2(o.x, o.z) + flach * t)
	return [r.grow(2.0), maxf(6.0, (c.y - y) * 0.86), y]


## Aufschläge rund um die Figur; bei weit herausgezoomter Karte sind sie zu klein, da übernimmt der nasse Boden
func _spritzer(dt: float, c: Vector3, feld: Array, licht: Color) -> void:
	_smat.set_shader_parameter("zeit", _zeit)
	_smat.set_shader_parameter("licht", Vector3(licht.r, licht.g, licht.b))
	var hoch: float = c.y - float(feld[2])
	var klein := 1.0 if view.fp else 1.0 - smoothstep(26.0, 46.0, hoch)
	_smat.set_shader_parameter("staerke", an * 0.75 * klein)
	_smat.set_shader_parameter("groesse", 1.0 if view.fp else lerpf(1.4, 2.6, smoothstep(8.0, 30.0, hoch)))
	if klein <= 0.01:
		return
	_srest += dt * SPRITZ / 0.40 * an
	var n := mini(int(_srest), 90)
	_srest = minf(_srest - n, 2.0)
	var r: Rect2 = feld[0]
	var vor: Vector3 = -view.cam.global_transform.basis.z
	for i in n:
		var p: Vector2
		if view.fp:
			var w := atan2(vor.z, vor.x) + randf_range(-0.9, 0.9)
			p = Vector2(c.x, c.z) + Vector2.from_angle(w) * (0.4 + 7.0 * pow(randf(), 0.85))
		else:
			p = r.position + Vector2(randf(), randf()) * r.size
		var t := Vector2i(p.floor())
		var y: float = world.height_at(p)
		if not world.bau.tiles.is_empty() and world.bau.tiles.has(t):
			y = maxf(y, world.bau.surf(p.x, p.y, 90.0))          # oben auf Dächern und Decken
		var b = world.building_at(t)
		if b != null and not Data.is_flat_belt(b.type):
			continue
		_mm.set_instance_transform(_si, Transform3D(Basis(), Vector3(p.x, y, p.y)))
		_mm.set_instance_custom_data(_si, Color(_zeit + randf() * dt, randf_range(0.7, 1.35), 1.0 if world.is_water(t) else 0.0, 0))
		_si = (_si + 1) % SPRITZ


func _dachkarte(c: Vector3) -> void:
	var leer: bool = world.bau.tiles.is_empty()
	var m := Vector2i(floori(c.x / 16.0), floori(c.z / 16.0))
	if not leer and (_dach_rev != world.bau.rev or m != _dach_c):
		_dach_rev = world.bau.rev
		_dach_c = m
		var o := m * 16 + Vector2i(8, 8) - Vector2i(KARTE, KARTE) / 2
		var im := Image.create_empty(KARTE, KARTE, false, Image.FORMAT_RF)
		var tiles: Dictionary = world.bau.tiles
		for y in KARTE:
			for x in KARTE:
				var t := o + Vector2i(x, y)
				if not tiles.has(t):
					continue
				var h := -INF
				for p in tiles[t]:
					var d: Dictionary = world.bau.def(p)
					if d["art"] == "pfosten" or p.get("b", false) or d.get("bau", "") in ["gitter", "steg", "rahmen", "stegrampe", "stahltreppe"]:
						continue
					h = maxf(h, float(p["z"]) + float(d["steig"]))
				if h > -INF:
					im.set_pixel(x, y, Color(h + 0.5, 0, 0))
		if _dach_tex == null:
			_dach_tex = ImageTexture.create_from_image(im)
		else:
			_dach_tex.update(im)
		for s in _schicht:
			s["mat"].set_shader_parameter("dach", _dach_tex)
			s["mat"].set_shader_parameter("dach_lage", Vector4(o.x, o.y, KARTE, 1.0))
	elif leer and _dach_rev != -1:
		_dach_rev = -1
		for s in _schicht:
			s["mat"].set_shader_parameter("dach_lage", Vector4(0, 0, KARTE, 0.0))

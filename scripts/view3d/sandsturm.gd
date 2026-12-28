extends Node3D
## Sandsturm: ziehende Staubschwaden und Treibsand über das ganze Bild (sandsturm.gdshader), dazu feine Sandkörner,
## die am Auge vorbeischießen (regen.gdshader, waagerecht). Unter Hallendächern und in Höhlen bleibt die Luft klar.

const WIND := Vector2(0.94, 0.342)

var view = null
var world = null
var _regen = null                 # liefert die Karte der Dächer und den sichtbaren Ausschnitt
var an := 0.0                     # 0..1, blendet weich ein und aus
var _mi: MeshInstance3D
var _mat: ShaderMaterial
var _korn := []                   # [{"mi", "mat", "lauf", "kasten", "c"}]
var _weg := 0.0
var _zeit := 0.0


func setup(v, w, regen) -> void:
	view = v
	_regen = regen
	world = w
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://scripts/view3d/sandsturm.gdshader")
	_mat.render_priority = 90
	_mat.set_shader_parameter("staub", _staub())
	_mat.set_shader_parameter("rausch", Gfx.terrain("macro"))
	_mat.set_shader_parameter("wind", WIND)
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	_mi = _knoten(q, _mat)
	for i in 3:
		var m := ShaderMaterial.new()
		m.shader = preload("res://scripts/view3d/regen.gdshader")
		m.render_priority = 95
		_korn.append({"mi": _knoten(regen._netz, m), "mat": m, "lauf": Vector3(i * 0.31, i * 0.57, i * 0.83), "kasten": Vector3.ONE, "c": Vector3.ZERO})


## 64 Scheiben aus dem Bild zur 3D-Textur stapeln
static func _staub() -> ImageTexture3D:
	var im: Image = (load("res://assets/terrain/staub.png") as Texture2D).get_image()
	im.decompress()
	im.clear_mipmaps()
	im.convert(Image.FORMAT_RG8)
	var l: Array[Image] = []
	for z in 64:
		l.append(im.get_region(Rect2i((z % 8) * 64, (z / 8) * 64, 64, 64)))
	var t := ImageTexture3D.new()
	t.create(Image.FORMAT_RG8, 64, 64, 64, false, l)
	return t


func _knoten(netz: Mesh, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = netz
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-4000, -200, -4000), Vector3(8000, 600, 8000))
	mi.visible = false
	add_child(mi)
	return mi


## staerke 0..1, tag = Tageslicht 0..1
func update(dt: float, staerke: float, tag: float) -> void:
	an = move_toward(an, staerke, dt * 0.35)
	var da := an > 0.01
	_mi.visible = da
	for s in _korn:
		s["mi"].visible = da
	if not da:
		return
	# Böen: mal schiebt der Wind kräftig, mal lässt er kurz nach
	_zeit += dt
	var boe := 1.0 + 0.28 * sin(_zeit * 0.37) + 0.16 * sin(_zeit * 0.91 + 1.3)
	var v := 9.5 * boe
	_weg = fmod(_weg + v * dt, 58.0 * 19.0 * 62.0 * 34.0)
	var cam: Camera3D = view.cam
	var c: Vector3 = cam.global_position - view.global_position
	var fp: bool = view.fp
	var feld: Array = _regen._feld(cam, c)
	var y: float = feld[2]
	var stufe: int = Settings.stufe()
	var sonne: Vector3 = view.sun.global_transform.basis.z
	var hell := Color(0.115, 0.105, 0.110).lerp(Color(0.68, 0.455, 0.235), tag)
	var dunkel := Color(0.040, 0.038, 0.046).lerp(Color(0.29, 0.172, 0.086), tag)
	_regen._dachkarte(c)
	var rm: ShaderMaterial = _regen._schicht[0]["mat"]
	for m: ShaderMaterial in [_mat, _korn[0]["mat"], _korn[1]["mat"], _korn[2]["mat"]]:
		m.set_shader_parameter("dach", rm.get_shader_parameter("dach"))
		m.set_shader_parameter("dach_lage", rm.get_shader_parameter("dach_lage") if rm.get_shader_parameter("dach_lage") != null else Vector4(0, 0, 64, 0))
	_mat.set_shader_parameter("versatz", view.global_position)
	_mat.set_shader_parameter("an", an)
	_mat.set_shader_parameter("weg", _weg)
	_mat.set_shader_parameter("zeit", _zeit)
	_mat.set_shader_parameter("boden", y - 0.5)
	_mat.set_shader_parameter("decke", 20.0 if fp else 15.0)
	_mat.set_shader_parameter("dichte", 0.15 if fp else 0.095)
	_mat.set_shader_parameter("grob", 1.0 if fp else clampf(float(feld[1]) / 22.0, 1.0, 3.0))
	_mat.set_shader_parameter("schritte", [6, 9, 12, 16][stufe])
	_mat.set_shader_parameter("schatten", stufe >= 1)
	_mat.set_shader_parameter("hell", Vector3(hell.r, hell.g, hell.b))
	_mat.set_shader_parameter("dunkel", Vector3(dunkel.r, dunkel.g, dunkel.b))
	_mat.set_shader_parameter("lampe", Vector3(0.20, 0.16, 0.11) * (1.0 - tag) if fp else Vector3.ZERO)
	_mat.set_shader_parameter("sonne", sonne)
	_koerner(dt, v, cam, c, feld, hell.lerp(Color(1.0, 0.86, 0.62) * lerpf(0.10, 1.0, tag), 0.45), fp)


func _koerner(dt: float, v: float, cam: Camera3D, c: Vector3, feld: Array, licht: Color, fp: bool) -> void:
	var hoehe := get_viewport().get_visible_rect().size.y * get_viewport().get_screen_transform().get_scale().y
	var pixel := 2.0 * tan(deg_to_rad(cam.fov) * 0.5) / maxf(hoehe, 200.0)
	for i in 3:
		var s: Dictionary = _korn[i]
		var m: ShaderMaterial = s["mat"]
		var fall := Vector3(WIND.x, -0.05 + 0.06 * sin(_zeit * 0.8 + i * 2.0), WIND.y).normalized()
		var box: Vector3
		var mitte: Vector3
		var tempo := v * (1.25 + 0.15 * i)
		if fp:
			var g: float = [4.0, 10.0, 24.0][i]
			box = Vector3(g, minf(g, 9.0), g)
			var vor := -cam.global_transform.basis.z
			mitte = c + Vector3(vor.x, 0, vor.z).normalized() * g * 0.3
			m.set_shader_parameter("laenge", [0.10, 0.20, 0.42][i])
			m.set_shader_parameter("breite", [0.0016, 0.0028, 0.006][i])
			m.set_shader_parameter("nah", [0.5, 1.4, 3.5][i])
			m.set_shader_parameter("fern", g * 0.8)
			m.set_shader_parameter("staerke", an * [0.34, 0.30, 0.24][i])
		else:
			var r: Rect2 = feld[0]
			var hoch: float = feld[1]
			box = Vector3(r.size.x, 5.0, r.size.y)
			mitte = Vector3(r.get_center().x, float(feld[2]) + 2.4, r.get_center().y)
			m.set_shader_parameter("laenge", 0.45 + 0.25 * i)
			m.set_shader_parameter("breite", 0.006)
			m.set_shader_parameter("nah", 2.0)
			m.set_shader_parameter("fern", 400.0)
			m.set_shader_parameter("staerke", an * 0.26 * (1.0 - smoothstep(18.0, 40.0, hoch)))
		var l: Vector3 = s["lauf"]
		var alt: Vector3 = s["kasten"]
		if s["c"] != Vector3.ZERO and mitte.distance_to(s["c"]) < 40.0 and absf(alt.x / box.x - 1.0) < 0.2:
			l += (fall * tempo * dt - (mitte - s["c"])) / box
		else:
			l += fall * tempo * dt / box
		s["lauf"] = Vector3(fposmod(l.x, 1.0), fposmod(l.y, 1.0), fposmod(l.z, 1.0))
		s["kasten"] = box
		s["c"] = mitte
		m.set_shader_parameter("kasten", box)
		m.set_shader_parameter("mitte", mitte)
		m.set_shader_parameter("cam", c)
		m.set_shader_parameter("lauf", s["lauf"])
		m.set_shader_parameter("fall", fall)
		m.set_shader_parameter("pixel", pixel)
		m.set_shader_parameter("licht", Vector3(licht.r, licht.g, licht.b))
		m.set_shader_parameter("boden", float(feld[2]) - 2.0)

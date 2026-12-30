extends RefCounted
## Sichtbares Licht in der Luft (Volumetric Fog, nur Vulkan): Strahlen durch Laub und Fenster, Lichtkegel an Lampen,
## Dunst in Höhlen. Wie dicht die Luft ist, hängt von Ansicht, Tageszeit, Landschaft und Wetter ab.
## view3d ruft update() nach allen anderen Lichtänderungen auf.

const MFX := preload("res://scripts/view3d/machine_fx.gd")

var view
var env: Environment
var an := false
var _d := 0.0
# Lichtbündel hinter Fenstern und Glasdächern
const BM := preload("res://scripts/view3d/bau_mesh.gd")
const BV := preload("res://scripts/view3d/bau_view.gd")
const BUENDEL := 48              # höchstens so viele Scheiben zugleich
const WEIT := 34.0
var _mmi: MultiMeshInstance3D
var _mat: ShaderMaterial
var _bt := 0.0
var _bs := []


func _init(p_view) -> void:
	view = p_view
	env = view.env


## Einstellungen übernehmen
func anwenden() -> void:
	an = Settings.strahlen and not Settings.is_compat()
	env.volumetric_fog_enabled = an
	MFX.luftlicht = an
	if not an:
		if _mmi != null:
			_mmi.visible = false
		return
	var fein: bool = Settings.shadows >= 3
	RenderingServer.environment_set_volumetric_fog_volume_size(96 if fein else 64, 96 if fein else 64)
	RenderingServer.environment_set_volumetric_fog_filter_active(true)
	env.volumetric_fog_gi_inject = 0.0
	env.volumetric_fog_detail_spread = 2.0
	env.volumetric_fog_temporal_reprojection_enabled = true
	env.volumetric_fog_temporal_reprojection_amount = 0.88
	env.volumetric_fog_sky_affect = 0.15


func update(dt: float, day: float) -> void:
	if not an:
		return
	var hz = view.world.hz
	var atm = view.atm
	var cave: float = view.mv.cave_k
	var bio: Vector4 = atm.bio
	var wk: float = hz.weather_k * (1.0 - cave)
	var fp: bool = view.fp
	var sun: DirectionalLight3D = view.sun
	# ---- Dichte in der Ich-Ansicht; von oben ist der Weg durch die Luft viel länger, also viel dünner
	var d: float = lerpf(0.010, 0.0095, day) + 0.010 * atm.dusk + 0.017 * atm.nebel
	d += 0.004 * bio.x + 0.003 * bio.y + 0.012 * bio.z + 0.010 * bio.w
	d += {"rain": 0.006, "storm": 0.010, "sandstorm": 0.012}.get(hz.weather, 0.0) * wk
	d = lerpf(d, 0.030, cave)
	if atm.drin:
		d = lerpf(d, 0.010, 0.8)                 # Staub in der Hallenluft
	if not fp:
		d *= 0.09
	_d = d if _d <= 0.0 else lerpf(_d, d, minf(1.0, dt * 2.0))
	env.volumetric_fog_density = _d
	env.volumetric_fog_length = (34.0 if atm.drin else 72.0) if fp else clampf(view.dist * 1.7 + 12.0, 40.0, 140.0)
	env.volumetric_fog_anisotropy = (0.12 if atm.drin else 0.5) if fp else 0.3      # in Hallen sieht man die Strahlen auch von der Seite
	env.volumetric_fog_ambient_inject = lerpf(0.05, 0.02, cave) if not atm.drin else 0.0
	env.volumetric_fog_albedo = Color(0.95, 0.95, 0.95).lerp(env.fog_light_color.lightened(0.45), 0.4)
	# ---- Sonne: abends stehen die Strahlen am schönsten, unter Tage gibt es keine
	sun.light_volumetric_fog_energy = (lerpf(1.2, 2.4, day) + 3.0 * atm.dusk) * (1.0 - cave) * lerpf(1.0, 0.5, wk)
	_buendel(dt, day * (1.0 - cave) * (1.0 - 0.75 * wk), sun)


## Jede Glasscheibe im Umkreis, auf die die Sonne scheint, wirft ein Lichtbündel in die Halle
func _buendel(dt: float, kraft: float, sun: DirectionalLight3D) -> void:
	var bau = view.world.bau
	if not view.fp or bau.list.is_empty() or kraft < 0.02:
		if _mmi != null:
			_mmi.visible = false
		return
	var z: Vector3 = sun.global_transform.basis.z
	if _mmi == null:
		_mat = ShaderMaterial.new()
		_mat.shader = preload("res://scripts/view3d/bau_strahl.gdshader")
		_mat.set_shader_parameter("macro", Gfx.terrain("macro"))
		_mat.render_priority = 2
		var w := BoxMesh.new()
		var st := SurfaceTool.new()
		st.create_from(w, 0)
		var am := ArrayMesh.new()
		var arr := st.commit_to_arrays()
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		for i in v.size():
			v[i] += Vector3(0.5, 0.5, 0.5)
		arr[Mesh.ARRAY_VERTEX] = v
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		_mmi = MultiMeshInstance3D.new()
		_mmi.multimesh = MultiMesh.new()
		_mmi.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		_mmi.multimesh.use_custom_data = true
		_mmi.multimesh.mesh = am
		_mmi.material_override = _mat
		_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		view.add_child(_mmi)
	_mmi.visible = true
	_mat.set_shader_parameter("sonne", z)
	_mat.set_shader_parameter("farbe", Vector3(sun.light_color.r, sun.light_color.g, sun.light_color.b))
	_mat.set_shader_parameter("kraft", kraft * (0.75 + 0.5 * view.atm.dusk))
	_bt -= dt
	var ort: Vector3 = view.cam.global_position
	if _bt > 0.0 and not _bs.is_empty() and _bs[0] == bau.rev and (_bs[1] as Vector3).distance_to(ort) < 4.0 and (_bs[2] as Vector3).distance_to(z) < 0.02:
		return
	_bt = 3.0
	_bs = [bau.rev, ort, z]
	var l := []
	for u in bau.list:
		var p: Dictionary = bau.list[u]
		if absf(float(p["x"]) - ort.x) > WEIT or absf(float(p["y"]) - ort.z) > WEIT:
			continue
		var d: Dictionary = bau.def(p)
		if not d.get("bau", "") in ["fenster", "fassade", "glasdach"]:
			continue
		var tr: Transform3D = BV.lage(p)
		for q in BM.holen(p["k"], str(p.get("m", "")), view.bv.muster(p))["s"]:
			_scheibe(l, tr, q, d, z, bau, ort)
	l.sort_custom(func(a, b): return a[0] < b[0])
	var n := mini(l.size(), BUENDEL)
	var mm := _mmi.multimesh
	if mm.instance_count != BUENDEL:
		mm.instance_count = BUENDEL
		mm.custom_aabb = AABB(Vector3(-1e5, -100, -1e5), Vector3(2e5, 300, 2e5))
	mm.visible_instance_count = n
	for i in n:
		mm.set_instance_transform(i, l[i][1])
		mm.set_instance_custom_data(i, l[i][2])


func _scheibe(l: Array, tr: Transform3D, q: Array, d: Dictionary, z: Vector3, bau, ort: Vector3) -> void:
	var a: Vector3 = tr * (q[0] as Vector3)
	var u: Vector3 = tr * (q[1] as Vector3) - a
	var v: Vector3 = tr * (q[3] as Vector3) - a
	var nrm := u.cross(v).normalized()
	var schein := absf(nrm.dot(z))
	var mitte := a + (u + v) * 0.5
	if schein < 0.08 or u.length() < 0.3 or v.length() < 0.3 or mitte.distance_to(ort) > WEIT:
		return
	var w = view.world
	if d["bau"] != "glasdach":
		# scheint die Sonne von draußen herein? Vor der Scheibe muss freier Himmel sein, dahinter ein Dach
		var k := Vector3(z.x, 0, z.z).normalized() * 0.6
		var vor := mitte + k
		if bau.roof_over(Vector2i(floori(vor.x), floori(vor.z)), vor.y - 0.9) < INF:
			return
	# so weit reicht das Licht: bis zum Boden oder bis zum Rand des Dachs
	var lang := 0.0
	while lang < 16.0:
		lang += 0.5
		var o := mitte - z * lang
		if o.y < w.height_at(Vector2(o.x, o.z)) or (lang > 1.0 and bau.roof_over(Vector2i(floori(o.x), floori(o.z)), o.y - 0.9) == INF):
			break
	if lang < 1.5:
		return
	lang += 0.8
	var b := Basis(u, v, -z * lang)
	if b.determinant() < 0.0:
		a += v
		b = Basis(u, -v, -z * lang)
	var sprossen: float = 4.0 if d["bau"] == "glasdach" else [1.0, 1.0, 3.0, 6.0, 1.0, 1.0][clampi(int(d.get("f", 1)), 0, 5)]
	l.append([mitte.distance_to(ort), Transform3D(b, a), Color(sprossen, lang, clampf(schein * 1.4, 0.35, 1.0), fposmod(a.x * 0.37 + a.z * 0.61, 1.0))])

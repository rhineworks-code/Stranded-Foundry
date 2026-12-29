extends Node3D
## Zeichnet das Straßennetz: Netze je Block, Laternen am Gehweg und nachts Licht unter den nächsten Laternen.

const S3D := preload("res://scripts/view3d/strasse3d.gd")
const M := preload("res://scripts/view3d/mat.gd")
const P4 := preload("res://scripts/view3d/pack4.gd")
const P8 := preload("res://scripts/view3d/pack8.gd")
const BK := preload("res://scripts/view3d/bake.gd")
const BLOCK := 18                # Kacheln je Block
const LICHTER := 7
const T := 32.0

var view = null
var world = null
var bloecke := {}                # Block -> [MeshInstance3D, Kennung]
var laternen: PackedVector3Array = []
var _lat: Array = []             # MultiMeshInstance3D je Material
var _kopf: StandardMaterial3D
var _licht: Array = []
var _rev := -1
var _st = null
var _hoehe := {}                 # Stück -> mittlere Höhe
var _t := 0.0


func setup(v, w) -> void:
	view = v
	world = w


func leeren() -> void:
	for k in bloecke:
		bloecke[k][0].queue_free()
	bloecke = {}
	laternen = PackedVector3Array()
	_hoehe = {}
	_rev = -1
	for mi: MultiMeshInstance3D in _lat:
		mi.multimesh.instance_count = 0


func update(dt: float, night: float) -> void:
	_st = world.heimat.strassen if world.heimat != null else null
	if _st == null:
		if not bloecke.is_empty():
			leeren()
		visible = false
		return
	visible = true
	_st.pruefen()
	if _rev != _st.rev:
		_rev = _st.rev
		_neu()
	if bloecke.is_empty():
		return
	_t -= dt
	if _t <= 0.0:
		_t = 0.4
		S3D.stoff().set_shader_parameter("rain_wet", view.atm.wet)
		_leuchten(night)


# ---------------------------------------------------------------- Höhe
## Fahrbahnhöhe ohne Aufbau an einer Stelle (Kacheln)
func hoehe(q: Vector2) -> float:
	var p = _stueck(q)
	return view.gy(q.x, q.y) if p == null else _h(q, p)


func _stueck(q: Vector2):
	for e: Vector2 in [Vector2.ZERO, Vector2(-0.01, 0), Vector2(0, -0.01), Vector2(-0.01, -0.01)]:
		var p = _st.bei(q + e) if _st != null else null
		if p != null:
			return p
	return null


func _mittel(p: Vector2i) -> float:
	if not _hoehe.has(p):
		var m := Vector2(p) + Vector2(1.5, 1.5)
		var s := 0.0
		for y in 3:
			for x in 3:
				s += view.gy(m.x + (x - 1) * 1.3, m.y + (y - 1) * 1.3)
		_hoehe[p] = s / 9.0
	return _hoehe[p]


## Bilinear zwischen Mitte, Kanten und Ecke des Viertels: So passen benachbarte Stücke lückenlos aneinander. Nirgends
## schaut der Boden heraus.
func _h(q: Vector2, p: Vector2i) -> float:
	var l := (q - Vector2(p) - Vector2(1.5, 1.5)) / 1.5
	var m := _mittel(p)
	var a := minf(absf(l.x), 1.0)
	var b := minf(absf(l.y), 1.0)
	var ox := Vector2i(3 if l.x > 0.0 else -3, 0)
	var oy := Vector2i(0, 3 if l.y > 0.0 else -3)
	var gx: bool = _st.stuecke.has(p + ox)
	var gy: bool = _st.stuecke.has(p + oy)
	var ex := (m + _mittel(p + ox)) * 0.5 if gx else m
	var ey := (m + _mittel(p + oy)) * 0.5 if gy else m
	var ec := m
	if gx or gy:
		var n := 1
		for e in [[p + ox, gx], [p + oy, gy], [p + ox + oy, _st.stuecke.has(p + ox + oy)]]:
			if e[1]:
				ec += _mittel(e[0])
				n += 1
		ec /= n
	return maxf(lerpf(lerpf(m, ex, a), lerpf(ey, ec, a), b), view.gy(q.x, q.y) + 0.005)


## Worauf man an dieser Stelle steht: Fahrbahn oder Gehweg
func oberkante(q: Vector2) -> float:
	var p = _stueck(q)
	if p == null:
		return view.gy(q.x, q.y)
	return _h(q, p) + S3D.AUF + (S3D.BORD if S3D.ist_gehweg(q - Vector2(p) - Vector2(1.5, 1.5), _st.maske(p)) else 0.0)


## Oberkante des Gehwegs
func gehweg(q: Vector2) -> float:
	return hoehe(q) + S3D.AUF + S3D.BORD


# ---------------------------------------------------------------- Netze
func _neu() -> void:
	_hoehe = {}
	var soll := {}
	for p: Vector2i in _st.stuecke:
		var k := Vector2i(floori(p.x / float(BLOCK)), floori(p.y / float(BLOCK)))
		if not soll.has(k):
			soll[k] = []
		soll[k].append(p)
	for k in bloecke.keys():
		if not soll.has(k):
			bloecke[k][0].queue_free()
			bloecke.erase(k)
	for k in soll:
		var kenn := hash(soll[k].map(func(p): return [p, _st.maske(p), [0, 1, 2, 3].map(func(d): return _st.maske(p + Data.DIRS[d] * 3))]))
		if bloecke.has(k) and bloecke[k][1] == kenn:
			continue
		var z := S3D.Netz.new()
		for p in soll[k]:
			S3D.stueck(z, Vector2(p) + Vector2(1.5, 1.5), _st.maske(p), func(q): return _h(q, p))
		var mi: MeshInstance3D = bloecke[k][0] if bloecke.has(k) else MeshInstance3D.new()
		if not bloecke.has(k):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.material_override = S3D.stoff()
			add_child(mi)
		mi.mesh = z.fertig()
		bloecke[k] = [mi, kenn]
	_laternen_neu()


# ---------------------------------------------------------------- Laternen
static func laterne() -> Dictionary:
	var r := Node3D.new()
	var p := {"root": r}
	P4.cy(r, 0.055, 0.065, 0.10, P4.dk(), Vector3(0, 0.05, 0))
	M.taper(r, [Vector3(0, 0.08, 0), Vector3(0, 1.45, 0), Vector3(0.05, 1.90, 0), Vector3(0.24, 2.10, 0), Vector3(0.50, 2.13, 0)], 0.030, [1.1, 0.85, 0.75, 0.65, 0.6], P4.light_hull())
	P4.sl(r, 0.36, 0.035, 0.13, P8.weiss(), Vector3(0.56, 2.13, 0), 0.05, 0.015)
	var la := M.emissive_unique(Color(1.0, 0.86, 0.64), 0.0)
	P4.off(M.rbox(r, Vector3(0.28, 0.012, 0.085), la, Vector3(0.57, 2.110, 0), 0.004))
	p["licht"] = la
	return p


func _laternen_neu() -> void:
	laternen = PackedVector3Array()
	var lagen := []
	for p: Vector2i in _st.stuecke:
		var m: int = _st.maske(p)
		# an jedem zweiten geraden Stück, abwechselnd links und rechts; an Kreuzungen und Enden eine an der Ecke
		var nr := floori(p.x / 3.0) + floori(p.y / 3.0)
		var c := Vector2(p) + Vector2(1.5, 1.5)
		var seite := Vector2.ZERO
		if m == 5 or m == 10:
			if posmod(nr, 2) != 0:
				continue
			seite = (Vector2(0, 1) if m == 5 else Vector2(1, 0)) * (1.0 if posmod(nr / 2, 2) == 0 else -1.0)
			c += seite * 1.34
		elif m in [1, 2, 4, 8, 0]:
			seite = -Vector2(Data.DIRS[maxi(0, [1, 2, 4, 8].find(m))])
			c += seite * 1.34
		elif m in [7, 11, 13, 14]:
			seite = Vector2(Data.DIRS[[14, 13, 11, 7].find(m)])
			c += seite * 1.34
		elif m == 15:
			seite = Vector2(0.7071, 0.7071)
			c += Vector2(1.34, 1.34)
		else:
			# außen in der Kurve
			for d in 4:
				if (m >> d) & 1:
					seite -= Vector2(Data.DIRS[d])
			seite = seite.normalized()
			c += seite * 1.50
		var y := gehweg(c)
		lagen.append(Transform3D(Basis(Vector3.UP, PI - seite.angle()), Vector3(c.x, y, c.y)))
		laternen.append(Vector3(c.x - seite.x * 0.57, y + 2.05, c.y - seite.y * 0.57))
	if _lat.is_empty():
		var l := laterne()
		_kopf = l["licht"]
		BK.bake(l)
		for mi in l["root"].find_children("*", "MeshInstance3D", true, false):
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = mi.mesh
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			mmi.material_override = mi.material_override
			mmi.cast_shadow = mi.cast_shadow
			mmi.visibility_range_end = 130.0
			mmi.set_meta("lage", mi.transform)
			add_child(mmi)
			_lat.append(mmi)
		l["root"].free()
		for i in LICHTER:
			var sp := SpotLight3D.new()
			sp.light_color = Color(1.0, 0.84, 0.60)
			sp.spot_range = 5.0
			sp.spot_angle = 62.0
			sp.spot_attenuation = 0.9
			sp.rotation.x = -PI * 0.5
			sp.shadow_enabled = false
			sp.visible = false
			add_child(sp)
			_licht.append(sp)
	for mmi: MultiMeshInstance3D in _lat:
		mmi.multimesh.instance_count = lagen.size()
		for i in lagen.size():
			mmi.multimesh.set_instance_transform(i, lagen[i] * (mmi.get_meta("lage") as Transform3D))


func _leuchten(night: float) -> void:
	var an := clampf((night - 0.25) * 3.0, 0.0, 1.0)
	_kopf.emission_energy_multiplier = 3.4 * an
	if an <= 0.0 or laternen.is_empty():
		for l: SpotLight3D in _licht:
			l.visible = false
		return
	var z: Vector3 = view.target
	var l := range(laternen.size())
	l.sort_custom(func(a, b): return laternen[a].distance_squared_to(z) < laternen[b].distance_squared_to(z))
	for i in LICHTER:
		var sp: SpotLight3D = _licht[i]
		sp.visible = i < l.size()
		if sp.visible:
			sp.position = laternen[l[i]]
			sp.light_energy = 3.2 * an

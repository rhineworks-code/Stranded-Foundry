extends Node3D
## Alle Stromkabel: von Hand gezogene Leitungen, grün leuchtende Kabel zwischen Gebäuden Wand an Wand und die Vorschau beim Verlegen.
## Ein Kabel ist eine Instanz im MultiMesh, der Durchhang entsteht im Shader.

const S3 := preload("res://scripts/view3d/strom3d.gd")
const M := preload("res://scripts/view3d/mat.gd")
const G := preload("res://scripts/view3d/meshgen.gd")
const Models := preload("res://scripts/view3d/models.gd")

var view = null
var world = null
var linien: Array = []            # [Kabel (Vector4i), Anfang, Ende, Durchhang] je verlegtem Kabel
var _leitung: MultiMesh
var _kontakt: MultiMesh
var _dose: MultiMesh
var _vor: MultiMesh
var _sig := []
var _k_netz := {}                 # Netz -> Nummern seiner Kontaktkabel
var _k_hell := {}                 # Netz -> Helligkeit
var _t := 0.0


func setup(v, w) -> void:
	view = v
	world = w
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scripts/view3d/kabel.gdshader")
	var mesh := _rohr(14, 7)
	_leitung = _neu(mesh, mat, true)
	_kontakt = _neu(mesh, mat, false)
	_vor = _neu(mesh, mat, false)
	_dose = MultiMesh.new()
	_dose.transform_format = MultiMesh.TRANSFORM_3D
	_dose.mesh = G.cached("strombuchse", func(): return G.rcyl(0.055, 0.075, 0.13))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = _dose
	mi.material_override = M.paint(Color(0.12, 0.125, 0.14), 0.45)
	mi.custom_aabb = AABB(Vector3.ONE * -1e5, Vector3.ONE * 2e5)
	add_child(mi)


func _neu(mesh: Mesh, mat: Material, schatten: bool) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.custom_aabb = AABB(Vector3.ONE * -1e5, Vector3.ONE * 2e5)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if schatten and Settings.shadows >= 2 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mm


## gerades Rohr der Länge 1 mit Halbmesser 1
static func _rohr(ab: int, ecken: int) -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var ix := PackedInt32Array()
	for i in ab + 1:
		for k in ecken:
			var a := TAU * k / ecken
			v.append(Vector3(float(i) / ab, cos(a), sin(a)))
			n.append(Vector3(0, cos(a), sin(a)))
	for i in ab:
		for k in ecken:
			var a := i * ecken + k
			var b := i * ecken + (k + 1) % ecken
			ix.append_array([a, a + ecken, b, b, a + ecken, b + ecken])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


static func lage(a: Vector3, b: Vector3) -> Transform3D:
	var x := b - a
	if x.length_squared() < 0.0001:
		x = Vector3(0.01, 0, 0)
	var z := x.cross(Vector3.UP)
	z = z.normalized() if z.length_squared() > 0.0001 else Vector3(0, 0, 1)
	return Transform3D(Basis(x, z.cross(x).normalized(), z), a)


func neu() -> void:
	_sig = []
	for l in world.power.kontakte:
		l.resize(3)                       # Boden geändert: Lage neu berechnen


## Bodenhöhe, auf der ein Gebäude steht
func boden(b) -> float:
	if b.oben():
		return b.fuss_y()
	var c: Vector2 = Vector2(b.kachel()) + Vector2(b.size) * 0.5
	return view._ground_span(c, Vector2(b.size)).y if b.size != Vector2i.ONE and world.gen >= 3 else view.gy(c.x, c.y)


func _weg(b) -> bool:
	return b.oben() and view.verdeckt(b)


func update(dt: float) -> void:
	var p = world.power
	var sig := [p.rev, world.bau.rev]
	if not world.oben_an.is_empty():
		var h := 0
		for l in p.links:
			h = h * 31 + (1 if _weg(l[0]) or _weg(l[1]) else 0)
		for l in p.kontakte:
			h = h * 31 + (1 if _weg(l[0]) else 0)
		sig.append(h)
	if sig != _sig and not p.dirty:
		_sig = sig
		_bauen()
	_t -= dt
	if _t <= 0.0:
		_t = 0.2
		for nw: int in _k_netz:
			var w := 0.0
			if nw >= 0 and nw < p.networks.size():
				var net: Dictionary = p.networks[nw]
				w = sqrt(float(net["sat"])) if float(net["demand"]) > 0.0 else float(float(net["supply"]) + float(net["bat"]) > 0.0)
			if absf(w - float(_k_hell.get(nw, -1.0))) > 0.08:
				_k_hell[nw] = w
				for i in _k_netz[nw]:
					var c := _kontakt.get_instance_custom_data(i)
					c.b = w
					_kontakt.set_instance_custom_data(i, c)


func _bauen() -> void:
	linien = []
	_besetzt = {}
	var teile := []                 # [Transform, Daten]
	for l in world.power.links:
		if _weg(l[0]) or _weg(l[1]):
			continue
		var enden := []
		for i in 2:
			enden.append(_nimm(l[i], l[1 - i]))
		var pa: Vector3 = enden[0]
		var pb: Vector3 = enden[1]
		var d := pa.distance_to(pb)
		var dick := 0.042 if l[0].type == "big_pole" and l[1].type == "big_pole" else 0.032
		teile.append([lage(pa, pb), Color(d * (0.06 if d < 14.0 else 0.035), dick, 0.0, 0.0)])
		linien.append([world.Kabel.schl(l[0].pos, l[1].pos), pa, pb, d * 0.05])
	_leitung.instance_count = teile.size()
	for i in teile.size():
		_leitung.set_instance_transform(i, teile[i][0])
		_leitung.set_instance_custom_data(i, teile[i][1])
	# ---- Wand an Wand: Lage je Berührung nur einmal berechnen, sie hängt am Eintrag aus power.gd
	_k_netz = {}
	var l_k := []
	for l in world.power.kontakte:
		if _weg(l[0]):
			continue
		if l.size() < 4:
			l.append(_kontakt_lage(l))
		var nw: int = l[0].network if l[0].network >= 0 else l[1].network
		if not _k_netz.has(nw):
			_k_netz[nw] = PackedInt32Array()
		_k_netz[nw].append(l_k.size())
		l_k.append(l[3])
	_kontakt.instance_count = l_k.size()
	_dose.instance_count = l_k.size() * 2
	_k_hell = {}
	for i in l_k.size():
		var e: Array = l_k[i]
		_kontakt.set_instance_transform(i, e[0])
		_kontakt.set_instance_custom_data(i, e[1])
		_dose.set_instance_transform(i * 2, e[2])
		_dose.set_instance_transform(i * 2 + 1, e[3])
	_t = 0.0


## [Lage des Kabels, Daten für den Shader, Buchse, Buchse]
func _kontakt_lage(l: Array) -> Array:
	var a = l[0]
	var b = l[1]
	var ra := Rect2i(a.kachel(), a.size)
	var rb := Rect2i(b.kachel(), b.size)
	var m: Vector2                         # Mitte der gemeinsamen Kante, auf ein Feld gerundet
	if int(l[2]) == 0:
		m = Vector2(ra.end.x, (maxi(ra.position.y, rb.position.y) + mini(ra.end.y, rb.end.y) - 1) / 2 + 0.5)
	else:
		m = Vector2((maxi(ra.position.x, rb.position.x) + mini(ra.end.x, rb.end.x) - 1) / 2 + 0.5, ra.end.y)
	var ca := Vector2(ra.position) + Vector2(ra.size) * 0.5
	var cb := Vector2(rb.position) + Vector2(rb.size) * 0.5
	var pa := Vector3(ca.x, boden(a), ca.y) + S3.rand(a, int(l[2]), m - ca)
	var pb := Vector3(cb.x, boden(b), cb.y) + S3.rand(b, int(l[2]) + 2, m - cb)
	var klein: bool = a.s_art == 1 or b.s_art == 1
	var hub := Vector3(0, 0.05 if klein else 0.09, 0)
	var d := pa.distance_to(pb)
	var g := Basis().scaled(Vector3.ONE * (0.6 if klein else 1.0))
	return [lage(pa + hub, pb + hub), Color(minf(0.10 + d * 0.10, 0.3) * (0.4 if klein else 1.0), 0.030 if klein else 0.058, 0.0, 1.0),
		Transform3D(g, pa + Vector3(0, 0.03, 0)), Transform3D(g, pb + Vector3(0, 0.03, 0))]


## Isolatoren je Mast: x quer (in Richtung des Auslegers), y Höhe, z nach vorn. So viele wie Anschlüsse in Data.POLES
const PLATZ := {
	"pole": [Vector3(-0.22, 2.335, 0), Vector3(0.22, 2.335, 0), Vector3(-0.50, 2.335, 0), Vector3(0.50, 2.335, 0)],
	"medium_pole": [Vector3(-0.24, 3.105, 0), Vector3(0.24, 3.105, 0), Vector3(-0.56, 3.105, 0), Vector3(0.56, 3.105, 0),
		Vector3(-0.24, 2.665, 0), Vector3(0.24, 2.665, 0), Vector3(-0.50, 2.665, 0), Vector3(0.50, 2.665, 0)],
	"big_pole": [Vector3(-0.62, 4.44, 0), Vector3(0.62, 4.44, 0), Vector3(-0.86, 3.79, 0), Vector3(0.86, 3.79, 0), Vector3(-0.473, 3.74, 0), Vector3(0.473, 3.74, 0),
		Vector3(-1.10, 3.09, 0), Vector3(1.10, 3.09, 0), Vector3(-0.605, 3.04, 0), Vector3(0.605, 3.04, 0)],
	"substation": [Vector3(-0.75, 2.375, 0.70), Vector3(-0.45, 2.375, 0.70), Vector3(-0.15, 2.375, 0.70), Vector3(0.15, 2.375, 0.70), Vector3(0.45, 2.375, 0.70), Vector3(0.75, 2.375, 0.70),
		Vector3(-0.75, 2.375, 0.34), Vector3(-0.45, 2.375, 0.34), Vector3(-0.15, 2.375, 0.34), Vector3(0.15, 2.375, 0.34), Vector3(0.45, 2.375, 0.34), Vector3(0.75, 2.375, 0.34)],
	"power_switch": [Vector3(-0.28, 1.0, 0), Vector3(0.28, 1.0, 0)],
}
var _besetzt := {}                # Mast -> {Nummer des Isolators: true}


func _mitte(p) -> Vector3:
	var c: Vector2 = Vector2(p.kachel()) + Vector2(p.size) * 0.5
	return Vector3(c.x, boden(p), c.y)


## Isolator für ein Kabel belegen; Gebäude haben nur ihre eine Dose
func _nimm(p, nach) -> Vector3:
	var m := _mitte(p)
	if not Data.is_pole(p.type):
		return m + S3.punkt(p)
	if not _besetzt.has(p):
		_besetzt[p] = {}
	var i := platz(p.type, p.dir, p.blick, _mitte(nach) - m, Data.is_pole(nach.type), _besetzt[p])
	_besetzt[p][i] = true
	return m + ort(p.type, i, p.dir, p.blick, Models.vis_scale(p.type, p))


## Wo ein neues Kabel hinge (Vorschau); hin = Lage des anderen Endes
func frei(p, hin: Vector3, zu_mast: bool) -> Vector3:
	var m := _mitte(p)
	if not Data.is_pole(p.type):
		return m + S3.punkt(p)
	return m + ort(p.type, platz(p.type, p.dir, p.blick, hin - m, zu_mast, _besetzt.get(p, {})), p.dir, p.blick, Models.vis_scale(p.type, p))


## Achse, an der die Isolatoren aufgereiht sind
static func _quer(type: String, dir: int, blick: float) -> Vector3:
	match type:
		"substation":
			return Vector3(0, 0, 1).rotated(Vector3.UP, -dir * PI * 0.5)
		"power_switch":
			return Vector3(1, 0, 0).rotated(Vector3.UP, -dir * PI * 0.5)
	return Vector3(cos(blick), 0, -sin(blick))


static func ort(type: String, i: int, dir: int, blick: float, k: Vector3) -> Vector3:
	var s: Vector3 = PLATZ[type][i]
	var o := _quer(type, dir, blick) * s.x * k.x + Vector3(0, s.y * k.y, 0)
	return o if s.z == 0.0 else o + Vector3(1, 0, 0).rotated(Vector3.UP, -dir * PI * 0.5) * s.z * k.x


## Bester freier Isolator: auf der Seite, auf die das Kabel zeigt; Leitungen zu Masten oben, Kabel zu Maschinen unten
static func platz(type: String, dir: int, blick: float, hin: Vector3, zu_mast: bool, belegt: Dictionary) -> int:
	var l: Array = PLATZ[type]
	var q := _quer(type, dir, blick)
	hin.y = 0.0
	hin = hin.normalized()
	var weit: float = 0.0
	var hoch := -INF
	var tief := INF
	for s: Vector3 in l:
		weit = maxf(weit, absf(s.x))
		hoch = maxf(hoch, s.y)
		tief = minf(tief, s.y)
	var vorn := q.cross(Vector3.UP).dot(hin)
	var soll := (hin.dot(q) + 0.12 * signf(vorn)) * weit        # geradeaus: ein Kabel links, das andere rechts der Mitte
	var best := 0
	var bk := INF
	for i in l.size():
		if belegt.has(i):
			continue
		var s: Vector3 = l[i]
		var kost := absf(s.x - soll) + 0.55 * absf(s.y - (hoch if zu_mast else tief))
		if s.z != 0.0:
			kost += 0.5 * absf(s.z - (0.70 if Vector3(1, 0, 0).rotated(Vector3.UP, -dir * PI * 0.5).dot(hin) > 0.0 else 0.34))
		if kost < bk:
			bk = kost
			best = i
	return best


# ---------------------------------------------------------------- Vorschau
## l: [[Anfang, Ende, Art], …] (Art wie im Shader); leer = nichts zeigen
func vorschau(l: Array) -> void:
	if _vor.instance_count < l.size():
		_vor.instance_count = l.size()
	_vor.visible_instance_count = l.size()
	for i in l.size():
		var d: float = (l[i][0] as Vector3).distance_to(l[i][1])
		_vor.set_instance_transform(i, lage(l[i][0], l[i][1]))
		_vor.set_instance_custom_data(i, Color(d * 0.06, 0.05, 0.0, float(l[i][2])))


## Kabel, das dem Punkt auf dem Bildschirm am nächsten liegt; {} wenn keins nah genug ist
func treffer(p: Vector2, um: Vector2, weit := 26.0, nah := 13.0) -> Array:
	var best := []
	var bd := nah
	for l in linien:
		var a: Vector3 = l[1]
		var b: Vector3 = l[2]
		if Geometry2D.get_closest_point_to_segment(um, Vector2(a.x, a.z), Vector2(b.x, b.z)).distance_to(um) > weit:
			continue
		var vor := Vector2.INF
		for i in 13:
			var t := i / 12.0
			var q := a.lerp(b, t) - Vector3(0, float(l[3]) * 4.0 * t * (1.0 - t), 0)
			if view.behind(q):
				vor = Vector2.INF
				continue
			var s: Vector2 = view.unproject(q)
			if vor != Vector2.INF:
				var d := Geometry2D.get_closest_point_to_segment(p, vor, s).distance_to(p)
				if d < bd:
					bd = d
					best = l
			vor = s
	return best

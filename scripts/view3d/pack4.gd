extends RefCounted
## Gebäude 2.0: weiche Gehäuse, Rohrbögen, Drehteile und feine Details statt Kästen.
## Kanonisch: Ausgang/Vorderseite = +X, 1 Einheit = 1 Kachel ≈ 2 m. Knoten-Schlüssel in p wie in
## models.update() erwartet (spin, wheel, head, glow_mat, lamp, …).

const M := preload("res://scripts/view3d/mat.gd")
const G := preload("res://scripts/view3d/meshgen.gd")
const SF := preload("res://scripts/view3d/scifi.gd")
const F := preload("res://scripts/view3d/f2100.gd")

const CYAN := Color(0.2, 0.8, 1.0)
const ORANGE := Color(1.0, 0.42, 0.08)
const GREEN := Color(0.3, 1.0, 0.25)
const PURPLE := Color(0.62, 0.35, 1.0)
const X90 := Vector3(PI * 0.5, 0, 0)
const Z90 := Vector3(0, 0, PI * 0.5)


static func hull() -> Material: return SF.hull(Color(0.55, 0.57, 0.6))
static func light_hull() -> Material: return SF.hull(Color(0.74, 0.75, 0.76))
static func dk() -> Material: return SF.hull(Color(0.17, 0.18, 0.2))
static func steel() -> Material: return M.chrome()
static func yel() -> Material: return M.paint(Color(0.9, 0.58, 0.06), 0.42)
static func copper() -> Material: return M.chrome(Color(0.85, 0.48, 0.28), 0.3)
static func brass() -> Material: return M.chrome(Color(0.85, 0.63, 0.28), 0.3)
static func black() -> Material: return M.rubber(Color(0.02, 0.02, 0.022))
static func hose() -> Material: return M.rubber(Color(0.06, 0.06, 0.065))


static func fire_mat() -> StandardMaterial3D:
	var m := M.emissive_unique(Color(1.0, 0.3, 0.04), 0.0)
	m.albedo_color = Color(0.12, 0.04, 0.015)
	return m


# ------------------------------------------------------------------ Bausteine
static func sl(p: Node3D, sx: float, sy: float, sz: float, m: Material, pos: Vector3, rp := 0.12, re := 0.03, rot := Vector3.ZERO, ti := 0.0) -> MeshInstance3D:
	return M.slab(p, Vector3(sx, sy, sz), m, pos, rp, re, rot, ti)


static func cy(p: Node3D, a: float, b: float, h: float, m: Material, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	return M.cyl(p, a, b, h, m, pos, rot)


static func off(mi: MeshInstance3D) -> MeshInstance3D:
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Schraubenkranz auf einem Flansch
static func bolts(p: Node3D, r: float, n: int, pos: Vector3, rot := Vector3.ZERO, s := 0.018) -> void:
	var b := Node3D.new()
	b.position = pos
	b.rotation = rot
	p.add_child(b)
	# Sechskantschrauben (sehr sparsames Mesh)
	var m: Mesh = G.cached("bolt%.3f" % s, func(): return G.lathe([[s, -s * 0.3, 1, 0], [s, s * 0.8, 1, 0.3], [s * 0.7, s * 1.1, 0.3, 1], [0.0, s * 1.15, 0, 1]], 6))
	for i in n:
		var a := i * TAU / n
		M.add(b, m, steel(), Vector3(cos(a) * r, 0, sin(a) * r))


## Fundamentplatte mit runden Ecken, Riffelblech-Deck, Warnecken und Ankerschrauben
static func base(p: Node3D, sx: float, sz: float, h := 0.14) -> void:
	platte(p, sx, h, sz, dk(), h * 0.5, 0.16, 0.035)
	platte(p, sx - 0.16, 0.03, sz - 0.16, M.deck(), h + 0.004, 0.12, 0.01)
	for x in [-1, 1]:
		for z in [-1, 1]:
			var c := Vector3(x * (sx * 0.5 - 0.13), h + 0.022, z * (sz * 0.5 - 0.13))
			cy(p, 0.045, 0.045, 0.012, dk(), c)
			cy(p, 0.022, 0.026, 0.035, steel(), c + Vector3(0, 0.015, 0))
	for z in [-1, 1]:
		sl(p, minf(0.8, sx * 0.3), 0.008, 0.055, SF.hazard(), Vector3(0, h + 0.022, z * (sz * 0.5 - 0.115)), 0.02, 0.003)


# ------------------------------------------------------------------ Ausgang zum Förderband
## Alle Maschinen mit Bandausgang haben vorne (+X) dasselbe Auslaufband: gleiche Höhe, Breite und Laufrichtung wie ein
## Förderband. Es kommt aus einer Haube und endet genau an der Kachelkante, dort schließt das nächste Band an.
const AUS_VOR := 0.30            # so viel Band ist vor der Haube zu sehen (Kacheln)
const AUS_LANG := 0.72           # Länge des ganzen Auslaufbands

## Aussparung für das Auslaufband in den Bodenplatten des Modells, das gerade gebaut wird (Modellmaß); leer = keine
static var kerbe := {}


## Maße für ein Modell setzen: lang = halbe Länge der Stellfläche in Kacheln, k = Maßstab des Modells, z = seitlicher
## Versatz (Kacheln), tief = Länge des Bands in der Platte, seiten wie in meshgen.gd, platte()
static func kerbe_an(lang: float, k: float, z := 0.0, tief := AUS_LANG, seiten := 1) -> void:
	kerbe = {"x": (lang - tief) / k, "b": 0.505 / k, "k": k, "kante": lang / k, "z": z / k, "seiten": seiten}


## Bodenplatte; läuft vorne ein Auslaufband hinaus, ist dort ausgespart. dreh: Drehung des Elternknotens
static func platte(p: Node3D, sx: float, h: float, sz: float, m: Material, y: float, rp: float, re: float, dreh := 0.0) -> MeshInstance3D:
	if kerbe.is_empty() or sx * 0.5 <= float(kerbe["x"]):
		return M.slab(p, Vector3(sx, h, sz), m, Vector3(0, y, 0), rp, re)
	var kt: float = sx * 0.5 - float(kerbe["x"])
	var kb: float = kerbe["b"]
	var kz: float = kerbe["z"]
	var se: int = kerbe["seiten"]
	return M.add(p, G.cached("pl%.2f_%.3f_%.2f_%.2f_%.3f_%.3f_%.2f_%d" % [sx, h, sz, rp, kt, kb, kz, se], func(): return G.platte(Vector3(sx, h, sz), rp, re, kt, kb, kz, se)), m, Vector3(0, y, 0), Vector3(0, -dreh, 0))


## Bandstück für den Auslauf: reicht von -lang bis 0, die Pfeile laufen nahtlos im nächsten Band weiter (ein: im Band davor)
static func auslauf_mesh(tier: int, lang := AUS_LANG, ein := false) -> ArrayMesh:
	return G.cached("auslauf%d_%.2f_%d" % [tier, lang, int(ein)], func():
		var alt := belt_mesh(tier, false)
		var m := ArrayMesh.new()
		for i in alt.get_surface_count():
			var a := alt.surface_get_arrays(i)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
			for j in v.size():
				v[j].x = (v[j].x - 0.5) * lang
				uv[j].x = v[j].x + (lang if ein else 1.0)
			a[Mesh.ARRAY_VERTEX] = v
			a[Mesh.ARRAY_TEX_UV] = uv
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
			m.surface_set_material(i, alt.surface_get_material(i))
		return m)


## Alles aus dem Modell schneiden, was in den Schacht des Auslaufbands ragt (nach kerbe_an, vor auslauf). Die Schnittkanten
## liegen hinter den schwarzen Wänden der Haube. Bewegliche Teile bleiben, wie sie sind
static func freischneiden(p: Dictionary) -> void:
	var k: float = kerbe["k"]
	var a := Vector3(float(kerbe["kante"]) - (AUS_LANG - 0.035) / k, 0.0, float(kerbe["z"]) - 0.50 / k)
	var b := Vector3(float(kerbe["kante"]) + 0.02 / k, 0.52 / k, float(kerbe["z"]) + 0.50 / k)
	var fest := {}
	for n in p:
		if n != "root" and p[n] is Node3D and not p[n] is GeometryInstance3D:
			fest[p[n]] = true
	_schneiden(p["root"], Transform3D(), AABB(a, b - a), fest)


static func _schneiden(n: Node, xf: Transform3D, box: AABB, fest: Dictionary) -> void:
	for c in n.get_children():
		if not c is Node3D or fest.has(c):
			continue
		var t: Transform3D = xf * c.transform
		if c is MeshInstance3D and c.mesh != null and box.intersects(t * c.get_aabb()):
			var neu := _ausgeschnitten(c.mesh, t, box)
			if neu != null:
				c.mesh = neu
		_schneiden(c, t, box, fest)


static func _ausgeschnitten(m: Mesh, xf: Transform3D, box: AABB) -> ArrayMesh:
	var out := ArrayMesh.new()
	var etwas := false
	var e := box.end
	for s in m.get_surface_count():
		var a: Array = m.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var w: PackedVector3Array = xf * v
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
		var nor: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV] if a[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
		var col: PackedColorArray = a[Mesh.ARRAY_COLOR] if a[Mesh.ARRAY_COLOR] != null else PackedColorArray()
		var neu := PackedInt32Array()
		for i in range(0, ix.size() - 2, 3):
			var q := [w[ix[i]], w[ix[i + 1]], w[ix[i + 2]]]
			var lo: Vector3 = q[0].min(q[1]).min(q[2])
			var hi: Vector3 = q[0].max(q[1]).max(q[2])
			if lo.x >= e.x or lo.y >= e.y or lo.z >= e.z or hi.x <= box.position.x or hi.y <= box.position.y or hi.z <= box.position.z:
				neu.append_array(PackedInt32Array([ix[i], ix[i + 1], ix[i + 2]]))
				continue
			etwas = true
			# Ebene für Ebene: was außen liegt, bleibt; der Rest wandert weiter
			var rest := [Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1)]      # Anteile an den drei Ecken
			for eb in 6:
				var ach := eb / 2
				var gr: float = box.position[ach] if eb % 2 == 0 else e[ach]
				var vz := 1.0 if eb % 2 == 0 else -1.0
				var innen := []
				var aussen := []
				for j in rest.size():
					var u: Vector3 = rest[j]
					var u2: Vector3 = rest[(j + 1) % rest.size()]
					var d: float = ((q[0] * u.x + q[1] * u.y + q[2] * u.z)[ach] - gr) * vz
					var d2: float = ((q[0] * u2.x + q[1] * u2.y + q[2] * u2.z)[ach] - gr) * vz
					(innen if d >= 0.0 else aussen).append(u)
					if (d >= 0.0) != (d2 >= 0.0):
						var sch := u.lerp(u2, d / (d - d2))
						innen.append(sch)
						aussen.append(sch)
				if aussen.size() >= 3:
					var basis := v.size()
					for u: Vector3 in aussen:
						v.append(v[ix[i]] * u.x + v[ix[i + 1]] * u.y + v[ix[i + 2]] * u.z)
						nor.append((nor[ix[i]] * u.x + nor[ix[i + 1]] * u.y + nor[ix[i + 2]] * u.z).normalized())
						if not uv.is_empty():
							uv.append(uv[ix[i]] * u.x + uv[ix[i + 1]] * u.y + uv[ix[i + 2]] * u.z)
						if not col.is_empty():
							col.append(col[ix[i]] * u.x + col[ix[i + 1]] * u.y + col[ix[i + 2]] * u.z)
					for j in range(1, aussen.size() - 1):
						neu.append_array(PackedInt32Array([basis, basis + j, basis + j + 1]))
				rest = innen
				if rest.size() < 3:
					break
		if neu.is_empty():
			neu = PackedInt32Array([0, 0, 0])
		var r := []
		r.resize(Mesh.ARRAY_MAX)
		r[Mesh.ARRAY_VERTEX] = v
		r[Mesh.ARRAY_NORMAL] = nor
		if not uv.is_empty():
			r[Mesh.ARRAY_TEX_UV] = uv
		if not col.is_empty():
			r[Mesh.ARRAY_COLOR] = col
		r[Mesh.ARRAY_INDEX] = neu
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, r)
		out.surface_set_material(s, m.surface_get_material(s))
	return out if etwas else null


## Auslaufband mit Haube anbauen (nach kerbe_an). vor: sichtbares Bandstück vor der Haube
static func auslauf(r: Node3D, p: Dictionary, vor := AUS_VOR) -> void:
	var o := Node3D.new()
	o.position = Vector3(kerbe["kante"], 0, kerbe["z"])
	o.scale = Vector3.ONE / float(kerbe["k"])
	r.add_child(o)
	var mi := MeshInstance3D.new()
	mi.mesh = auslauf_mesh(0)
	mi.position.y = 0.004
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("nowear", true)
	o.add_child(mi)
	p["auslauf"] = mi
	var t := AUS_LANG - vor - 0.06          # Tiefe der Haube
	var m := -vor - t * 0.5
	# Wanne unter dem Band, Rückwand und Innenseiten schwarz
	M.rbox(mi, Vector3(AUS_LANG - 0.02, 0.02, 0.98), black(), Vector3(-AUS_LANG * 0.5 - 0.005, 0.002, 0), 0.004)
	M.rbox(o, Vector3(0.03, 0.52, 1.0), black(), Vector3(-AUS_LANG + 0.05, 0.27, 0), 0.006)
	for s in [-1, 1]:
		M.rbox(o, Vector3(t - 0.02, 0.50, 0.02), black(), Vector3(m, 0.26, s * 0.497), 0.004)
		sl(o, t, 0.56, 0.12, hull(), Vector3(m, 0.28, s * 0.565), 0.05, 0.03)
	M.rbox(o, Vector3(t - 0.02, 0.02, 0.98), black(), Vector3(m, 0.515, 0), 0.004)
	sl(o, t + 0.05, 0.13, 1.28, light_hull(), Vector3(m + 0.015, 0.585, 0), 0.07, 0.04)
	# Gummilamellen, unten frei für die Teile
	for k in 8:
		M.rbox(o, Vector3(0.012, 0.20, 0.116), M.rubber(Color(0.05, 0.052, 0.058)), Vector3(-vor - 0.07 - 0.012 * (k % 2), 0.415, (k - 3.5) * 0.121), 0.004)
	# Leuchtrahmen und Pfeile auf dem Dach
	var licht := M.emissive(ORANGE, 2.0)
	off(M.tube(o, [Vector3(-vor + 0.006, 0.17, -0.515), Vector3(-vor + 0.006, 0.515, -0.515), Vector3(-vor + 0.006, 0.515, 0.515), Vector3(-vor + 0.006, 0.17, 0.515)], 0.012, licht, 0.05))
	for k in 2:
		off(M.tube(o, [Vector3(m - 0.10 + k * 0.12, 0.655, -0.13), Vector3(m - 0.02 + k * 0.12, 0.655, 0), Vector3(m - 0.10 + k * 0.12, 0.655, 0.13)], 0.014, licht, 0.02))


## Auslaufband auf das anschließende Band ausrichten. dy: dessen Höhe an der Kachelkante über dem Boden der Maschine,
## quer: Gefälle quer zur Laufrichtung, tier: Stufe des Bands, ein: Einlauf eines Containers, dort liegt die Kante hinten
static func auslauf_lage(mi: MeshInstance3D, dy: float, quer: float, tier := 0, lang := AUS_LANG, ein := false) -> void:
	var netz := auslauf_mesh(tier, lang, ein)
	if mi.mesh != netz:
		mi.mesh = netz
	mi.transform = Transform3D(Basis(Vector3(1, dy / lang * (-1.0 if ein else 1.0), 0), Vector3.UP, Vector3(0, quer, 1)), Vector3(mi.position.x, 0.004 + (0.0 if ein else dy), 0))


## Lüftungsgitter: versenktes Feld mit schrägen Lamellen (Normale +Z des Knotens)
static func vent(p: Node3D, pos: Vector3, rot_y: float, w := 0.4, h := 0.26, n := 6) -> void:
	var v := Node3D.new()
	v.position = pos
	v.rotation.y = rot_y
	p.add_child(v)
	sl(v, w + 0.05, h + 0.05, 0.02, dk(), Vector3.ZERO, 0.03, 0.008)
	M.rbox(v, Vector3(w, h, 0.012), black(), Vector3(0, 0, 0.008), 0.004)
	for i in n:
		M.rbox(v, Vector3(w, 0.012, 0.03), hull(), Vector3(0, -h * 0.5 + (i + 0.5) * h / n, 0.014), 0.004, Vector3(-0.6, 0, 0))


## Rundes Messgerät (Normale +Z)
static func gauge(p: Node3D, pos: Vector3, rot_y: float, r := 0.06, col := CYAN) -> void:
	var v := Node3D.new()
	v.position = pos
	v.rotation.y = rot_y
	p.add_child(v)
	cy(v, r, r, 0.04, brass(), Vector3.ZERO, X90)
	off(cy(v, r * 0.78, r * 0.78, 0.012, M.emissive(col, 1.6), Vector3(0, 0, 0.018), X90))
	M.rbox(v, Vector3(0.008, r * 0.7, 0.006), black(), Vector3(r * 0.15, r * 0.15, 0.027), 0.002, Vector3(0, 0, -0.7))


## Pult mit geneigtem Bildschirm
static func console(p: Node3D, pos: Vector3, rot_y: float, s := 1.0) -> void:
	var v := Node3D.new()
	v.position = pos
	v.rotation.y = rot_y
	v.scale = Vector3.ONE * s
	p.add_child(v)
	sl(v, 0.42, 0.36, 0.3, light_hull(), Vector3(0, 0.18, 0), 0.07, 0.03, Vector3.ZERO, 0.02)
	sl(v, 0.38, 0.05, 0.3, dk(), Vector3(0, 0.4, 0.02), 0.05, 0.02, Vector3(0.6, 0, 0))
	off(M.rbox(v, Vector3(0.3, 0.012, 0.2), SF.screen(), Vector3(0, 0.427, 0.036), 0.004, Vector3(0.6, 0, 0)))
	vent(v, Vector3(0, 0.15, 0.148), 0, 0.22, 0.12, 4)
	for i in 3:
		off(cy(v, 0.012, 0.012, 0.012, M.emissive([GREEN, ORANGE, CYAN][i], 2.0), Vector3(-0.05 + i * 0.05, 0.27, 0.145), X90))


static func lampe(p: Node3D, pos: Vector3, d: Dictionary) -> void:
	cy(p, 0.05, 0.06, 0.05, dk(), pos)
	var l := M.emissive_unique(Color(0.3, 1.0, 0.4), 2.0)
	off(M.sphere(p, 0.045, l, pos + Vector3(0, 0.05, 0), Vector3(1, 1.15, 1)))
	d["lamp"] = l


static func icon(p: Node3D, y: float, d: Dictionary, px := 0.006) -> void:
	var i := Sprite3D.new()
	i.pixel_size = px
	i.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	i.position = Vector3(0, y, 0)
	p.add_child(i)
	d["icon"] = i


static func flange(p: Node3D, pos: Vector3, along_x: bool, col := Color(0.6, 0.62, 0.65)) -> void:
	var rot := Z90 if along_x else X90
	var d := Vector3(signf(pos.x), 0, 0) if along_x else Vector3(0, 0, signf(pos.z))
	cy(p, 0.095, 0.095, 0.26, M.paint(col, 0.35), pos, rot)
	cy(p, 0.15, 0.15, 0.045, steel(), pos + d * 0.1, rot)
	var b := Node3D.new()
	b.position = pos + d * 0.075
	b.rotation = rot
	p.add_child(b)
	bolts(b, 0.122, 8, Vector3.ZERO, Vector3.ZERO, 0.013)


# ================================================================== Gebäude
static func chest(r: Node3D, _p: Dictionary) -> void:
	sl(r, 0.84, 0.44, 0.7, hull(), Vector3(0, 0.29, 0), 0.1, 0.03)
	sl(r, 0.88, 0.13, 0.74, light_hull(), Vector3(0, 0.575, 0), 0.12, 0.055)
	sl(r, 0.87, 0.03, 0.73, black(), Vector3(0, 0.507, 0), 0.115, 0.01)
	for x in [-1, 1]:
		for z in [-1, 1]:
			cy(r, 0.055, 0.055, 0.5, dk(), Vector3(x * 0.375, 0.27, z * 0.305))
			cy(r, 0.065, 0.075, 0.06, M.rubber(), Vector3(x * 0.375, 0.03, z * 0.305))
	# Spannbänder über Deckel und Korpus
	for x in [-0.2, 0.2]:
		sl(r, 0.06, 0.6, 0.775, dk(), Vector3(x, 0.35, 0), 0.025, 0.02)
	# Verschluss mit Statusleuchte, Griffe
	for z in [-1, 1]:
		sl(r, 0.16, 0.14, 0.05, yel(), Vector3(0, 0.5, z * 0.365), 0.025, 0.012)
		off(sl(r, 0.08, 0.025, 0.05, M.emissive(CYAN, 2.0), Vector3(0, 0.52, z * 0.372), 0.01, 0.005))
	for s in [-1, 1]:
		M.tube(r, [Vector3(s * 0.42, 0.36, -0.13), Vector3(s * 0.48, 0.36, -0.13), Vector3(s * 0.48, 0.36, 0.13), Vector3(s * 0.42, 0.36, 0.13)], 0.016, steel(), 0.04)
	bolts(r, 0.3, 8, Vector3(0, 0.635, 0), Vector3.ZERO, 0.012)


static func burner_drill(r: Node3D, p: Dictionary) -> void:
	platte(r, 1.90, 0.1, 1.90, dk(), 0.05, 0.20, 0.04)
	# Bohrkranz am Boden mit Aushub
	var c := Vector3(-0.02, 0, 0.0)
	M.turned(r, "bd_ring", [[0.0, 0.0], [0.62, 0.0], [0.6, 0.1], [0.52, 0.17], [0.44, 0.17], [0.4, 0.1], [0.0, 0.08]], hull(), c + Vector3(0, 0.06, 0))
	bolts(r, 0.52, 12, c + Vector3(0, 0.23, 0))
	M.add(r, G.cached("bd_dirt", func(): return G.blob(Vector3(0.4, 0.13, 0.4), 9, 0.35, 1.2, 4, 0.15)), M.stone(Color(0.5, 0.38, 0.27), 2.0), c + Vector3(0, 0.14, 0))
	# Bohrturm: vier geschwungene Beine, Ringe, Kopf
	for a in 4:
		var d := Vector3(cos(a * PI * 0.5 + PI * 0.25), 0, sin(a * PI * 0.5 + PI * 0.25))
		M.taper(r, [c + d * 0.66 + Vector3(0, 0.1, 0), c + d * 0.6 + Vector3(0, 0.55, 0), c + d * 0.42 + Vector3(0, 1.1, 0), c + d * 0.3 + Vector3(0, 1.6, 0), c + d * 0.26 + Vector3(0, 1.95, 0)], 0.055, [1.15, 1.0, 0.9, 0.8, 0.75], yel())
		cy(r, 0.1, 0.12, 0.05, dk(), c + d * 0.66 + Vector3(0, 0.12, 0))
	for q in [[0.75, 0.545], [1.3, 0.375]]:
		M.ring(r, q[1], 0.022, steel(), c + Vector3(0, q[0], 0))
	M.turned(r, "bd_head", [[0.0, 0.0], [0.3, 0.0], [0.34, 0.05], [0.34, 0.26], [0.28, 0.34], [0.14, 0.38], [0.12, 0.5], [0.0, 0.52]], hull(), c + Vector3(0, 1.85, 0))
	M.ring(r, 0.342, 0.014, yel(), c + Vector3(0, 2.02, 0))
	for k in 8:
		M.rbox(r, Vector3(0.02, 0.14, 0.05), dk(), c + Vector3(cos(k * TAU / 8) * 0.345, 2.01, sin(k * TAU / 8) * 0.345), 0.006, Vector3(0, -k * TAU / 8, 0))
	# Schnecke (dreht sich)
	var spin := Node3D.new()
	spin.position = c
	r.add_child(spin)
	cy(spin, 0.05, 0.05, 1.7, steel(), Vector3(0, 1.05, 0))
	M.add(spin, G.cached("bd_aug", func(): return G.auger(0.045, 0.16, 0.27, 0.95, 4.0, 0.035)), M.chrome(Color(0.5, 0.5, 0.52), 0.38), Vector3(0, 0.16, 0))
	cy(spin, 0.13, 0.11, 0.16, dk(), Vector3(0, 1.3, 0))
	p["spin"] = spin
	# Brennkammer mit Ofentür und Schornstein
	var b := Vector3(-0.62, 0.1, 0.64)
	sl(r, 0.62, 0.5, 0.56, M.paint(Color(0.23, 0.22, 0.21), 0.7), b + Vector3(0, 0.25, 0), 0.14, 0.06)
	var fire := fire_mat()
	M.ring(r, 0.13, 0.03, brass(), b + Vector3(0.0, 0.25, 0.285), X90)
	off(cy(r, 0.12, 0.12, 0.03, fire, b + Vector3(0.0, 0.25, 0.28), X90))
	for k in 3:
		cy(r, 0.012, 0.012, 0.24, dk(), b + Vector3(-0.06 + k * 0.06, 0.25, 0.3))
	M.turned(r, "bd_ch", [[0.0, 0.0], [0.13, 0.0], [0.1, 0.06], [0.07, 0.12], [0.065, 0.72], [0.09, 0.76], [0.09, 0.84], [0.055, 0.84], [0.05, 0.7], [0.0, 0.7]], M.paint(Color(0.16, 0.15, 0.15), 0.6), b + Vector3(-0.12, 0.48, -0.06))
	M.tube(r, [b + Vector3(0.2, 0.38, -0.05), b + Vector3(0.5, 0.38, -0.05), c + Vector3(-0.10, 0.9, 0.36), c + Vector3(-0.02, 1.92, 0.3)], 0.032, hose(), 0.14)
	p["glow_mat"] = fire
	p["smoke"] = M.particles(r, b + Vector3(-0.12, 1.4, -0.06), "smoke")
	p["light"] = M.light(r, b + Vector3(0.1, 0.4, 0.5), ORANGE, 3.0)
	# Brennstoffbehälter
	M.turned(r, "bd_hop", [[0.0, 0.0], [0.09, 0.0], [0.09, 0.1], [0.22, 0.32], [0.235, 0.34], [0.215, 0.345], [0.08, 0.16], [0.0, 0.16]], hull(), Vector3(-0.66, 0.1, -0.6))
	for k in 6:
		M.add(r, G.cached("bd_coal%d" % (k % 3), func(): return G.blob(Vector3(0.06, 0.05, 0.055), 4, 0.4, 1.1, 60 + k % 3, 0.5)), M.paint(Color(0.05, 0.05, 0.055), 0.45), Vector3(-0.66 + cos(k * 1.05) * 0.1, 0.4, -0.6 + sin(k * 1.05) * 0.1))


static func electric_drill(r: Node3D, p: Dictionary) -> void:
	base(r, 2.9, 2.9, 0.14)
	M.turned(r, "ed_ring", [[0.45, 0.0], [1.12, 0.0], [1.12, 0.06], [1.02, 0.18], [0.78, 0.2], [0.66, 0.12], [0.6, 0.02], [0.45, 0.0]], hull(), Vector3(0, 0.15, 0))
	cy(r, 0.62, 0.62, 0.02, black(), Vector3(0, 0.165, 0))
	off(M.ring(r, 0.7, 0.018, M.emissive(CYAN, 1.8), Vector3(0, 0.33, 0)))
	bolts(r, 0.93, 16, Vector3(0, 0.34, 0), Vector3.ZERO, 0.022)
	# vier Bogenbeine mit Hydraulik
	for a in 4:
		var d := Vector3(cos(a * PI * 0.5 + PI * 0.25), 0, sin(a * PI * 0.5 + PI * 0.25))
		M.taper(r, [d * 1.62 + Vector3(0, 0.14, 0), d * 1.6 + Vector3(0, 0.6, 0), d * 1.46 + Vector3(0, 1.1, 0), d * 1.18 + Vector3(0, 1.55, 0), d * 0.8 + Vector3(0, 1.85, 0), d * 0.4 + Vector3(0, 1.98, 0)], 0.115, [1.25, 1.1, 1.0, 0.95, 0.9, 0.85], light_hull())
		M.turned(r, "ed_foot", [[0.0, 0.0], [0.27, 0.0], [0.27, 0.04], [0.2, 0.09], [0.17, 0.3], [0.0, 0.3]], yel(), d * 1.62 + Vector3(0, 0.14, 0))
		bolts(r, 0.23, 6, d * 1.62 + Vector3(0, 0.185, 0))
		var h0: Vector3 = d * 1.05 + Vector3(0, 0.3, 0)
		var h1: Vector3 = d * 1.05 + Vector3(0, 1.5, 0)
		cy(r, 0.055, 0.055, 0.7, dk(), h0.lerp(h1, 0.28))
		cy(r, 0.032, 0.032, 1.2, steel(), h0.lerp(h1, 0.5))
		off(M.tube(r, [d * 1.725 + Vector3(0, 0.55, 0), d * 1.585 + Vector3(0, 1.13, 0), d * 1.27 + Vector3(0, 1.63, 0)], 0.014, M.emissive(CYAN, 1.7), 0.3))
	# Motorhaube mit Kühlrippen
	M.turned(r, "ed_motor", [[0.0, 0.0], [0.34, 0.0], [0.5, 0.08], [0.54, 0.16], [0.54, 0.46], [0.46, 0.58], [0.3, 0.66], [0.0, 0.7]], hull(), Vector3(0, 1.7, 0))
	for k in 5:
		M.ring(r, 0.54, 0.022, dk(), Vector3(0, 1.9 + k * 0.06, 0))
	SF.fan(r, Vector3(0, 2.38, 0), 0.2)
	# Bohrer (dreht sich)
	var spin := Node3D.new()
	r.add_child(spin)
	cy(spin, 0.17, 0.2, 0.3, dk(), Vector3(0, 1.6, 0))
	cy(spin, 0.075, 0.075, 1.4, steel(), Vector3(0, 0.9, 0))
	M.add(spin, G.cached("ed_aug", func(): return G.auger(0.07, 0.24, 0.34, 1.15, 4.5, 0.04)), M.chrome(Color(0.62, 0.64, 0.67), 0.3), Vector3(0, 0.28, 0))
	off(M.add(spin, G.cached("ed_aug2", func(): return G.auger(0.2, 0.25, 0.35, 1.15, 4.5, 0.016)), M.emissive(CYAN, 2.0), Vector3(0, 0.31, 0)))
	p["spin"] = spin
	console(r, Vector3(-0.95, 0.15, 1.12), 0.0)
	sl(r, 0.5, 0.55, 0.36, light_hull(), Vector3(0.75, 0.43, -1.18), 0.08, 0.04)
	vent(r, Vector3(0.75, 0.45, -1.365), PI, 0.32, 0.3)
	M.tube(r, [Vector3(0.75, 0.68, -1.18), Vector3(0.75, 1.1, -1.18), Vector3(0.45, 2.05, -0.35)], 0.04, hose(), 0.3)
	M.tube(r, [Vector3(0.6, 0.68, -1.18), Vector3(0.6, 1.0, -1.18), Vector3(0.3, 2.0, -0.4)], 0.028, copper(), 0.3)
	lampe(r, Vector3(0.0, 2.4, 0.3), p)


static func assembler(r: Node3D, p: Dictionary) -> void:
	base(r, 2.92, 2.92, 0.14)
	sl(r, 2.5, 0.95, 2.5, light_hull(), Vector3(0, 0.63, 0), 0.5, 0.09)
	sl(r, 2.53, 0.07, 2.53, dk(), Vector3(0, 0.98, 0), 0.51, 0.02)
	off(sl(r, 2.54, 0.022, 2.54, M.emissive(CYAN, 1.8), Vector3(0, 0.98, 0), 0.515, 0.006))
	sl(r, 2.1, 0.34, 2.1, hull(), Vector3(0, 1.24, 0), 0.45, 0.1, Vector3.ZERO, 0.05)
	# Tore an drei Seiten, vorne kommt das Auslaufband heraus
	for k in range(1, 4):
		var s := Node3D.new()
		s.rotation.y = k * PI * 0.5
		r.add_child(s)
		sl(s, 0.2, 0.66, 1.02, dk(), Vector3(1.23, 0.47, 0), 0.06, 0.05)
		sl(s, 0.06, 0.46, 0.76, black(), Vector3(1.32, 0.42, 0), 0.02, 0.01)
		off(M.tube(s, [Vector3(1.345, 0.2, -0.41), Vector3(1.345, 0.68, -0.41), Vector3(1.345, 0.68, 0.41), Vector3(1.345, 0.2, 0.41)], 0.013, M.emissive(ORANGE, 1.8), 0.09))
		sl(s, 0.1, 0.05, 0.7, SF.hazard(), Vector3(1.32, 0.755, 0), 0.02, 0.012)
		# Rollengang
		for i in 4:
			cy(s, 0.03, 0.03, 0.6, steel(), Vector3(1.2 + i * 0.075, 0.2, 0), X90)
		for z in [-0.33, 0.33]:
			sl(s, 0.32, 0.08, 0.045, hull(), Vector3(1.29, 0.2, z), 0.015, 0.012)
		vent(s, Vector3(1.253, 0.55, 0.83 if k % 2 == 0 else -0.83), PI * 0.5, 0.26, 0.4, 7)
	# Abluftstutzen in den Ecken
	for x in [-1, 1]:
		for z in [-1, 1]:
			M.turned(r, "as_st", [[0.0, 0.0], [0.17, 0.0], [0.17, 0.05], [0.13, 0.09], [0.13, 0.4], [0.16, 0.43], [0.16, 0.5], [0.11, 0.5], [0.1, 0.4], [0.0, 0.4]], hull(), Vector3(x * 0.92, 1.08, z * 0.92))
			M.ring(r, 0.133, 0.014, brass(), Vector3(x * 0.92, 1.33, z * 0.92))
	# Drehtisch mit Roboterarmen
	M.turned(r, "as_tb", [[0.0, 0.0], [0.78, 0.0], [0.78, 0.05], [0.72, 0.1], [0.0, 0.1]], dk(), Vector3(0, 1.4, 0))
	off(M.ring(r, 0.75, 0.012, M.emissive(CYAN, 1.8), Vector3(0, 1.48, 0)))
	var spin := Node3D.new()
	spin.position = Vector3(0, 1.5, 0)
	r.add_child(spin)
	M.turned(spin, "as_hub", [[0.0, 0.0], [0.2, 0.0], [0.2, 0.08], [0.13, 0.14], [0.13, 0.22], [0.0, 0.25]], hull(), Vector3.ZERO)
	off(M.ring(spin, 0.135, 0.014, M.emissive(CYAN, 2.0), Vector3(0, 0.18, 0)))
	for k in 2:
		arm(spin, Vector3(cos(k * PI) * 0.46, 0, 0), k * PI + PI, 0.62)
	p["spin"] = spin
	icon(r, 2.55, p)
	lampe(r, Vector3(0.0, 1.41, -0.92), p)


## Industrieroboter-Arm: verjüngte Glieder, runde Gelenke, Kabel
static func arm(p: Node3D, pos: Vector3, rot_y: float, reach := 0.7) -> void:
	var a := Node3D.new()
	a.position = pos
	a.rotation.y = rot_y
	p.add_child(a)
	M.turned(a, "arm_b", [[0.0, 0.0], [0.14, 0.0], [0.14, 0.04], [0.1, 0.09], [0.09, 0.16], [0.0, 0.16]], dk(), Vector3.ZERO)
	var j0 := Vector3(0, 0.17, 0)
	var j1 := j0 + Vector3(0.2, 0.56, 0) * reach
	var j2 := j1 + Vector3(0.5, -0.1, 0) * reach
	M.taper(a, [j0, j0.lerp(j1, 0.5) + Vector3(-0.02, 0, 0), j1], 0.058, [1.15, 0.95, 0.85], yel())
	M.taper(a, [j1, j1.lerp(j2, 0.5) + Vector3(0, 0.015, 0), j2], 0.046, [1.1, 0.95, 0.75], yel())
	for q in [[j0, 0.075], [j1, 0.064], [j2, 0.045]]:
		cy(a, q[1], q[1], 0.15, dk(), q[0], X90)
		cy(a, q[1] * 0.6, q[1] * 0.6, 0.17, steel(), q[0], X90)
	M.tube(a, [j0 + Vector3(-0.06, 0.02, 0.05), j0.lerp(j1, 0.6) + Vector3(-0.1, 0, 0.05), j1 + Vector3(-0.02, 0.09, 0.05), j1.lerp(j2, 0.5) + Vector3(0, 0.08, 0.05)], 0.014, hose(), 0.1)
	cy(a, 0.022, 0.034, 0.12, dk(), j2 + Vector3(0, -0.08, 0))
	off(M.sphere(a, 0.02, M.emissive(ORANGE, 2.2), j2 + Vector3(0, -0.15, 0)))


static func boiler(r: Node3D, p: Dictionary) -> void:
	base(r, 1.9, 1.9, 0.12)
	# stehender Kessel mit Bändern und Dom
	M.turned(r, "bo_t", [[0.0, 0.0], [0.56, 0.0], [0.6, 0.05], [0.6, 1.0], [0.56, 1.16], [0.42, 1.3], [0.2, 1.38], [0.0, 1.4]], hull(), Vector3(0.05, 0.16, -0.12))
	for y in [0.3, 0.72, 1.12]:
		M.ring(r, 0.605, 0.022, copper(), Vector3(0.05, 0.16 + y, -0.12))
	bolts(r, 0.5, 14, Vector3(0.05, 1.4, -0.12), Vector3.ZERO, 0.02)
	M.turned(r, "bo_v", [[0.0, 0.0], [0.16, 0.0], [0.16, 0.04], [0.1, 0.07], [0.09, 0.2], [0.13, 0.24], [0.13, 0.28], [0.0, 0.3]], brass(), Vector3(0.05, 1.52, -0.12))
	# Steigrohre
	for k in 5:
		var a := -0.5 + k * 0.42 + PI
		var d := Vector3(cos(a), 0, sin(a))
		M.tube(r, [Vector3(0.05, 0.3, -0.12) + d * 0.6, Vector3(0.05, 0.3, -0.12) + d * 0.73, Vector3(0.05, 1.3, -0.12) + d * 0.73, Vector3(0.05, 1.42, -0.12) + d * 0.35], 0.038, copper(), 0.12)
	# Feuerung vorne
	var fire := fire_mat()
	sl(r, 0.72, 0.5, 0.42, M.paint(Color(0.2, 0.19, 0.19), 0.65), Vector3(0.05, 0.38, 0.56), 0.12, 0.05)
	M.ring(r, 0.155, 0.032, brass(), Vector3(0.05, 0.4, 0.775), X90)
	off(cy(r, 0.145, 0.145, 0.03, fire, Vector3(0.05, 0.4, 0.768), X90))
	for k in 4:
		cy(r, 0.012, 0.012, 0.28, dk(), Vector3(-0.04 + k * 0.06, 0.4, 0.79))
	# Schornstein
	M.tube(r, [Vector3(-0.25, 0.5, 0.55), Vector3(-0.68, 0.5, 0.62), Vector3(-0.68, 1.75, 0.62)], 0.085, dk(), 0.18)
	M.turned(r, "bo_c", [[0.0, 0.0], [0.09, 0.0], [0.13, 0.05], [0.13, 0.12], [0.08, 0.12], [0.0, 0.08]], dk(), Vector3(-0.68, 1.72, 0.62))
	gauge(r, Vector3(0.42, 0.95, 0.38), 0.65, 0.075)
	gauge(r, Vector3(0.28, 1.13, 0.44), 0.45, 0.055, ORANGE)
	p["glow_mat"] = fire
	p["smoke"] = M.particles(r, Vector3(-0.68, 1.9, 0.62), "smoke")
	p["light"] = M.light(r, Vector3(0.05, 0.5, 1.2), ORANGE, 3.0)
	p["steam"] = M.particles(r, Vector3(0.05, 1.85, -0.12), "steam")
	var oz := -0.5
	flange(r, Vector3(0.88, 0.4, oz), true, Color(0.85, 0.85, 0.88))
	flange(r, Vector3(-0.88, 0.3, oz), true, Color(0.16, 0.34, 0.7))
	for side in [-1.0, 1.0]:
		flange(r, Vector3(-0.5, 0.3, 0.88 * side), false, Color(0.16, 0.34, 0.7))


static func steam_engine(r: Node3D, p: Dictionary) -> void:
	base(r, 2.9, 1.9, 0.14)
	var c := Vector3(0, 0.88, -0.12)
	# Turbinengehäuse als Drehteil entlang X
	M.turned(r, "se_h", [[0.0, -1.0], [0.3, -1.0], [0.46, -0.94], [0.5, -0.8], [0.4, -0.62], [0.36, -0.5], [0.42, -0.36], [0.56, -0.2], [0.58, 0.3], [0.56, 0.62], [0.44, 0.8], [0.26, 0.9], [0.0, 0.92]], light_hull(), c, Vector3(0, 0, -PI * 0.5))
	for x in [-0.2, 0.06, 0.32, 0.58]:
		M.ring(r, 0.575, 0.03, dk(), c + Vector3(x, 0, 0), Z90)
	for x in [-0.07, 0.19, 0.45]:
		off(M.ring(r, 0.578, 0.014, M.emissive(CYAN, 1.8), c + Vector3(x, 0, 0), Z90))
	for x in [-0.72, 0.2, 0.75]:
		sl(r, 0.22, 0.5, 0.82, dk(), Vector3(x, 0.36, -0.12), 0.08, 0.04, Vector3.ZERO, 0.03)
	# Einlaufrad
	M.ring(r, 0.4, 0.05, steel(), c + Vector3(-1.02, 0, 0), Z90)
	cy(r, 0.38, 0.38, 0.04, black(), c + Vector3(-0.98, 0, 0), Z90)
	var wheel := Node3D.new()
	wheel.position = c + Vector3(-1.05, 0, 0)
	wheel.rotation.y = PI * 0.5
	r.add_child(wheel)
	for k in 12:
		var a := k * TAU / 12
		M.rbox(wheel, Vector3(0.3, 0.075, 0.016), steel(), Vector3(cos(a), sin(a), 0) * 0.2, 0.005, Vector3(0.55, 0, a))
	M.turned(wheel, "se_n", [[0.0, 0.0], [0.09, 0.0], [0.09, 0.03], [0.06, 0.09], [0.0, 0.12]], brass(), Vector3.ZERO, Vector3(-PI * 0.5, 0, 0))
	p["wheel"] = wheel
	var rod := Node3D.new()
	rod.position = Vector3(0.6, 0.36, 0.55)
	r.add_child(rod)
	cy(rod, 0.035, 0.035, 0.7, steel(), Vector3.ZERO, Z90)
	p["rod"] = rod
	cy(r, 0.075, 0.075, 0.45, hull(), Vector3(0.35, 0.36, 0.55), Z90)
	sl(r, 0.5, 0.2, 0.22, dk(), Vector3(0.35, 0.24, 0.55), 0.05, 0.03)
	# Dampfleitungen
	M.tube(r, [c + Vector3(-0.45, 0.3, 0), c + Vector3(-0.45, 0.78, 0), c + Vector3(0.55, 0.78, 0), c + Vector3(0.55, 0.45, 0)], 0.085, copper(), 0.2)
	for x in [-0.45, 0.55]:
		cy(r, 0.13, 0.13, 0.05, steel(), c + Vector3(x, 0.6, 0))
	M.ring(r, 0.11, 0.016, M.paint(Color(0.75, 0.08, 0.06), 0.4), c + Vector3(0.05, 0.94, 0))
	cy(r, 0.018, 0.018, 0.14, steel(), c + Vector3(0.05, 0.88, 0))
	console(r, Vector3(-0.55, 0.15, 0.62), 0.0)
	gauge(r, c + Vector3(-0.3, 0.2, 0.56), 0.0, 0.07)
	p["steam"] = M.particles(r, Vector3(-0.3, 1.3, -0.35), "steam")
	p["light"] = M.light(r, Vector3(0, 1.5, 0), Color(0.6, 0.8, 1.0), 3.0)
	flange(r, Vector3(1.38, 0.5, -0.5), true, Color(0.85, 0.85, 0.88))
	flange(r, Vector3(-1.38, 0.5, -0.5), true, Color(0.85, 0.85, 0.88))


static func solar(r: Node3D, _p: Dictionary) -> void:
	M.turned(r, "so_b", [[0.0, 0.0], [0.62, 0.0], [0.62, 0.06], [0.5, 0.13], [0.2, 0.2], [0.15, 0.4], [0.13, 1.0], [0.0, 1.0]], hull(), Vector3(-0.05, 0, 0))
	bolts(r, 0.54, 10, Vector3(-0.05, 0.1, 0), Vector3.ZERO, 0.025)
	cy(r, 0.12, 0.12, 0.5, dk(), Vector3(-0.05, 1.08, 0), X90)
	for z in [-0.27, 0.27]:
		cy(r, 0.15, 0.15, 0.06, yel(), Vector3(-0.05, 1.08, z), X90)
	# Stellzylinder
	cy(r, 0.05, 0.05, 0.4, dk(), Vector3(0.27, 0.58, 0), Vector3(0, 0, -0.5))
	cy(r, 0.03, 0.03, 0.4, steel(), Vector3(0.33, 0.7, 0), Vector3(0, 0, -0.5))
	var t := Node3D.new()
	t.position = Vector3(-0.05, 1.22, 0)
	t.rotation.z = -0.5
	r.add_child(t)
	for z in [-0.75, 0.0, 0.75]:
		M.tube(t, [Vector3(-1.1, -0.05, z), Vector3(1.1, -0.05, z)], 0.035, steel())
	M.tube(t, [Vector3(0, -0.09, -1.3), Vector3(0, -0.09, 1.3)], 0.06, dk())
	sl(t, 2.5, 0.05, 2.84, M.chrome(Color(0.7, 0.72, 0.75), 0.35), Vector3.ZERO, 0.05, 0.012)
	var cell := StandardMaterial3D.new()
	cell.albedo_color = Color(0.012, 0.028, 0.085)
	cell.metallic = 0.55
	cell.roughness = 0.16
	cell.metallic_specular = 0.8
	cell.clearcoat_enabled = true
	cell.clearcoat_roughness = 0.04
	var grid := M.chrome(Color(0.42, 0.46, 0.55), 0.4)
	for i in 6:
		for j in 7:
			off(sl(t, 0.385, 0.012, 0.375, cell, Vector3(-1.0 + i * 0.4, 0.026, -1.17 + j * 0.39), 0.035, 0.004))
	for i in 6:
		for g in [-0.09, 0.09]:
			off(M.rbox(t, Vector3(0.007, 0.006, 2.7), grid, Vector3(-1.0 + i * 0.4 + g, 0.032, 0), 0.002))
	console(r, Vector3(0.95, 0.0, 0.8), PI * 0.5, 0.9)
	M.tube(r, [Vector3(0.95, 0.06, 0.65), Vector3(0.6, 0.05, 0.3), Vector3(0.1, 0.12, 0.08)], 0.025, hose(), 0.2)


## Strommast mit vier Isolatoren auf einem Ausleger; er dreht sich quer zu den Leitungen
static func pole(w: Node3D, p: Dictionary) -> void:
	var r := Node3D.new()
	w.add_child(r)
	p["mast"] = r
	M.turned(r, "po", [[0.0, 0.0], [0.23, 0.0], [0.23, 0.04], [0.17, 0.08], [0.12, 0.12], [0.1, 0.3], [0.085, 0.9], [0.065, 1.7], [0.055, 2.2], [0.07, 2.24], [0.05, 2.32], [0.0, 2.34]], hull(), Vector3.ZERO)
	bolts(r, 0.19, 6, Vector3(0, 0.05, 0), Vector3.ZERO, 0.02)
	for y in [0.42, 0.56]:
		cy(r, 0.104, 0.106, 0.06, yel(), Vector3(0, y, 0))
	# geschwungener Ausleger
	M.taper(r, [Vector3(-0.56, 2.17, 0), Vector3(-0.32, 2.14, 0), Vector3(0, 2.1, 0), Vector3(0.32, 2.14, 0), Vector3(0.56, 2.17, 0)], 0.036, [0.75, 1.0, 1.25, 1.0, 0.75], dk())
	for s in [-1, 1]:
		M.tube(r, [Vector3(0.0, 1.66, 0), Vector3(s * 0.38, 2.13, 0)], 0.016, steel())
		for x in [0.22, 0.50]:
			for k in 3:
				M.turned(r, "po_i", [[0.0, 0.0], [0.03, 0.0], [0.058, 0.012], [0.05, 0.026], [0.024, 0.034], [0.0, 0.034]], M.paint(Color(0.36, 0.16, 0.09), 0.2), Vector3(s * x, 2.18 + k * 0.042, 0))
			cy(r, 0.018, 0.018, 0.05, steel(), Vector3(s * x, 2.32, 0))
	# Trafo mit Kühlrippen und Status
	cy(r, 0.11, 0.11, 0.32, light_hull(), Vector3(0, 1.42, 0.17))
	cy(r, 0.08, 0.11, 0.05, dk(), Vector3(0, 1.6, 0.17))
	for y in [1.3, 1.36, 1.42, 1.48, 1.54]:
		M.ring(r, 0.112, 0.008, dk(), Vector3(0, y, 0.17))
	off(M.sphere(r, 0.018, M.emissive(CYAN, 2.2), Vector3(0, 1.24, 0.27)))
	M.tube(r, [Vector3(0, 1.62, 0.17), Vector3(0, 1.8, 0.17), Vector3(0.0, 2.0, 0.07)], 0.012, hose(), 0.08)


static func radar(r: Node3D, p: Dictionary) -> void:
	M.turned(r, "ra_b", [[0.0, 0.0], [0.92, 0.0], [0.94, 0.05], [0.88, 0.16], [0.7, 0.24], [0.5, 0.28], [0.36, 0.4], [0.32, 0.62], [0.36, 0.68], [0.0, 0.7]], hull(), Vector3.ZERO)
	M.ring(r, 0.905, 0.02, yel(), Vector3(0, 0.1, 0))
	bolts(r, 0.8, 16, Vector3(0, 0.19, 0), Vector3.ZERO, 0.022)
	off(M.ring(r, 0.34, 0.013, M.emissive(CYAN, 1.8), Vector3(0, 0.55, 0)))
	console(r, Vector3(0.6, 0.12, 0.6), PI * 0.25, 0.8)
	var head := Node3D.new()
	head.position = Vector3(0, 0.7, 0)
	r.add_child(head)
	M.turned(head, "ra_t", [[0.0, 0.0], [0.33, 0.0], [0.33, 0.08], [0.24, 0.13], [0.0, 0.14]], dk(), Vector3.ZERO)
	for z in [-1, 1]:
		M.taper(head, [Vector3(-0.05, 0.08, z * 0.2), Vector3(-0.1, 0.4, z * 0.27), Vector3(0.0, 0.78, z * 0.27)], 0.065, [1.3, 1.0, 0.9], light_hull())
		cy(head, 0.1, 0.1, 0.08, dk(), Vector3(0, 0.78, z * 0.28), X90)
	cy(head, 0.05, 0.05, 0.6, steel(), Vector3(0, 0.78, 0), X90)
	sl(head, 0.3, 0.26, 0.3, dk(), Vector3(-0.16, 0.78, 0), 0.08, 0.05)
	var dish := Node3D.new()
	dish.position = Vector3(0.02, 0.8, 0)
	dish.rotation.z = -PI * 0.5 + 0.5
	head.add_child(dish)
	var prof := []
	for i in 9:
		var t := i / 8.0
		prof.append([0.04 + t * 0.78, 0.06 + t * t * 0.27])
	prof.append([0.84, 0.345])
	for i in 9:
		var t := 1.0 - i / 8.0
		prof.append([t * 0.8, 0.09 + t * t * 0.27])
	M.turned(dish, "ra_d", prof, light_hull(), Vector3.ZERO)
	for k in 12:
		var a := k * TAU / 12
		var d := Vector3(cos(a), 0, sin(a))
		M.taper(dish, [d * 0.1 + Vector3(0, 0.035, 0), d * 0.42 + Vector3(0, 0.09, 0), d * 0.8 + Vector3(0, 0.29, 0)], 0.018, [1.4, 1.0, 0.7], dk())
	for q in [[0.3, 0.135], [0.55, 0.23]]:
		off(M.ring(dish, q[0], 0.008, M.emissive(CYAN, 1.7), Vector3(0, q[1], 0)))
	for k in 3:
		var a := k * TAU / 3
		M.tube(dish, [Vector3(cos(a) * 0.62, 0.27, sin(a) * 0.62), Vector3(cos(a) * 0.05, 0.74, sin(a) * 0.05)], 0.013, steel())
	M.turned(dish, "ra_f", [[0.0, 0.0], [0.05, 0.0], [0.08, 0.05], [0.07, 0.12], [0.0, 0.14]], dk(), Vector3(0, 0.68, 0))
	off(M.sphere(dish, 0.035, M.emissive(CYAN, 2.2), Vector3(0, 0.67, 0)))
	p["head"] = head


static func offshore_pump(r: Node3D, p: Dictionary) -> void:
	sl(r, 0.92, 0.12, 0.92, dk(), Vector3(-0.03, 0.06, 0), 0.14, 0.03)
	bolts(r, 0.52, 4, Vector3(-0.03, 0.12, 0), Vector3(0, PI * 0.25, 0), 0.022)
	# Schneckengehäuse und Motor
	M.turned(r, "op_v", [[0.0, -0.17], [0.2, -0.17], [0.27, -0.12], [0.29, 0.0], [0.27, 0.12], [0.2, 0.17], [0.0, 0.17]], M.paint(Color(0.1, 0.27, 0.55), 0.38), Vector3(0.08, 0.42, 0), Z90)
	M.turned(r, "op_m", [[0.0, 0.0], [0.17, 0.0], [0.19, 0.03], [0.19, 0.3], [0.0, 0.3]], light_hull(), Vector3(-0.1, 0.42, 0), Z90)
	for k in 6:
		M.ring(r, 0.19, 0.012, dk(), Vector3(-0.15 - k * 0.04, 0.42, 0), Z90)
	bolts(r, 0.23, 8, Vector3(-0.08, 0.42, 0), Z90, 0.014)
	var rotor := Node3D.new()
	rotor.position = Vector3(-0.43, 0.42, 0)
	rotor.rotation.z = PI * 0.5
	r.add_child(rotor)
	for k in 7:
		M.rbox(rotor, Vector3(0.13, 0.012, 0.05), steel(), Vector3(cos(k * TAU / 7), 0, sin(k * TAU / 7)) * 0.085, 0.004, Vector3(0.5, -k * TAU / 7, 0))
	cy(rotor, 0.035, 0.035, 0.03, brass(), Vector3.ZERO)
	p["spin"] = rotor
	M.ring(r, 0.17, 0.02, dk(), Vector3(-0.43, 0.42, 0), Z90)
	# Ansaugrohr ins Wasser
	var pm := M.paint(Color(0.1, 0.27, 0.55), 0.38)
	M.tube(r, [Vector3(0.1, 0.42, 0), Vector3(0.1, 0.72, 0), Vector3(0.82, 0.72, 0), Vector3(0.82, -0.3, 0)], 0.095, pm, 0.2)
	for q in [Vector3(0.38, 0.72, 0)]:
		cy(r, 0.14, 0.14, 0.05, steel(), q, Z90)
	cy(r, 0.14, 0.14, 0.05, steel(), Vector3(0.82, 0.3, 0))
	M.turned(r, "op_s", [[0.0, 0.0], [0.16, 0.0], [0.17, 0.08], [0.1, 0.16], [0.0, 0.16]], dk(), Vector3(0.82, -0.38, 0))
	gauge(r, Vector3(0.1, 0.6, 0.11), 0.0, 0.055)
	p["water_fx"] = M.particles(r, Vector3(0.82, 0.05, 0), "smoke")
	for side in [-1.0, 1.0]:
		flange(r, Vector3(-0.15, 0.3, 0.42 * side), false)
	flange(r, Vector3(-0.5, 0.2, 0), true)


static func pumpjack(r: Node3D, p: Dictionary) -> void:
	base(r, 2.7, 1.5, 0.13)
	# A-Bock
	for z in [-1, 1]:
		for x in [-0.45, 0.4]:
			M.taper(r, [Vector3(x, 0.14, z * 0.34), Vector3(x * 0.5, 1.0, z * 0.24), Vector3(0, 1.78, z * 0.14)], 0.055, [1.2, 1.0, 0.9], yel())
			cy(r, 0.1, 0.12, 0.05, dk(), Vector3(x, 0.17, z * 0.34))
		M.tube(r, [Vector3(-0.29, 0.7, z * 0.275), Vector3(0.26, 0.7, z * 0.275)], 0.022, steel())
	for x in [-0.29, 0.26]:
		M.tube(r, [Vector3(x, 0.7, -0.275), Vector3(x, 0.7, 0.275)], 0.022, steel())
	cy(r, 0.12, 0.12, 0.34, dk(), Vector3(0, 1.8, 0), X90)
	# Balancier mit Pferdekopf
	var beam := Node3D.new()
	beam.position = Vector3(0, 1.8, 0)
	r.add_child(beam)
	M.taper(beam, [Vector3(-1.05, 0.02, 0), Vector3(-0.5, 0.06, 0), Vector3(0, 0.1, 0), Vector3(0.5, 0.08, 0), Vector3(1.0, 0.04, 0)], 0.1, [0.8, 1.0, 1.2, 1.05, 0.85], light_hull())
	var hd := []
	for i in 9:
		var a := lerpf(1.05, -1.05, i / 8.0)
		hd.append(Vector3(0.88 + cos(a) * 0.42, sin(a) * 0.52, 0))
	M.taper(beam, hd, 0.09, [0.7, 0.95, 1.1, 1.2, 1.25, 1.2, 1.1, 0.95, 0.7], yel())
	for a in [0.6, 0.0, -0.6]:
		M.tube(beam, [Vector3(0.9, 0.04, 0), Vector3(0.88 + cos(a) * 0.4, sin(a) * 0.5, 0)], 0.035, light_hull())
	cy(beam, 0.09, 0.09, 0.46, steel(), Vector3(0, 0.02, 0), X90)
	for z in [-0.03, 0.03]:
		M.tube(beam, [Vector3(1.39, 0.0, z), Vector3(1.3, -1.3, z)], 0.011, hose())
	cy(beam, 0.03, 0.03, 0.5, steel(), Vector3(1.3, -1.35, 0))
	M.turned(beam, "pj_w", [[0.0, -0.1], [0.2, -0.1], [0.23, -0.06], [0.23, 0.06], [0.2, 0.1], [0.0, 0.1]], dk(), Vector3(-1.02, 0.0, 0), X90)
	p["beam"] = beam
	# Getriebe, Motor, Kurbel
	sl(r, 0.6, 0.5, 0.42, hull(), Vector3(-0.88, 0.4, 0.05), 0.12, 0.06)
	M.turned(r, "pj_m", [[0.0, 0.0], [0.15, 0.0], [0.17, 0.03], [0.17, 0.32], [0.13, 0.36], [0.0, 0.36]], M.paint(Color(0.1, 0.27, 0.55), 0.38), Vector3(-0.88, 0.36, -0.2), Vector3(-PI * 0.5, 0, 0))
	for k in 5:
		M.ring(r, 0.172, 0.01, dk(), Vector3(-0.88, 0.36, -0.27 - k * 0.055), X90)
	var crank := Node3D.new()
	crank.position = Vector3(-0.88, 0.62, 0.34)
	r.add_child(crank)
	M.taper(crank, [Vector3(-0.12, 0, 0), Vector3(0.1, 0, 0), Vector3(0.4, 0, 0)], 0.055, [1.2, 1.0, 0.8], yel())
	cy(crank, 0.17, 0.17, 0.08, dk(), Vector3(-0.2, 0, 0), X90)
	cy(crank, 0.04, 0.04, 0.16, steel(), Vector3(0.4, 0, 0.02), X90)
	p["crank"] = crank
	# Bohrlochkopf
	M.turned(r, "pj_b", [[0.0, 0.0], [0.17, 0.0], [0.17, 0.05], [0.09, 0.08], [0.09, 0.2], [0.14, 0.22], [0.14, 0.27], [0.07, 0.3], [0.07, 0.4], [0.0, 0.4]], M.paint(Color(0.65, 0.09, 0.07), 0.4), Vector3(1.28, 0.1, 0))
	M.ring(r, 0.09, 0.013, steel(), Vector3(1.28, 0.32, 0.17), X90)
	M.tube(r, [Vector3(1.28, 0.28, 0), Vector3(1.28, 0.28, 0.5), Vector3(1.42, 0.28, 0.5)], 0.055, hull(), 0.12)
	console(r, Vector3(-0.2, 0.14, 0.52), 0.0, 0.7)


static func centrifuge(r: Node3D, p: Dictionary) -> void:
	base(r, 2.92, 2.92, 0.15)
	M.turned(r, "ce_b", [[0.0, 0.0], [1.15, 0.0], [1.15, 0.08], [1.0, 0.2], [0.82, 0.3], [0.78, 0.42], [0.0, 0.42]], hull(), Vector3(0, 0.15, 0))
	M.ring(r, 1.1, 0.024, yel(), Vector3(0, 0.27, 0))
	bolts(r, 0.93, 20, Vector3(0, 0.4, 0), Vector3.ZERO, 0.022)
	# Schutzkäfig aus geschwungenen Rippen
	for k in 6:
		var a := k * TAU / 6 + PI / 6
		var d := Vector3(cos(a), 0, sin(a))
		M.taper(r, [d * 1.05 + Vector3(0, 0.35, 0), d * 1.08 + Vector3(0, 0.9, 0), d * 1.03 + Vector3(0, 1.6, 0), d * 0.85 + Vector3(0, 2.15, 0), d * 0.45 + Vector3(0, 2.42, 0)], 0.055, [1.2, 1.0, 1.0, 0.95, 0.9], light_hull())
	for q in [[0.9, 1.085], [1.6, 1.035]]:
		M.ring(r, q[1], 0.028, steel(), Vector3(0, q[0], 0))
	M.turned(r, "ce_c", [[0.0, 0.0], [0.5, 0.0], [0.52, 0.05], [0.4, 0.14], [0.16, 0.2], [0.14, 0.32], [0.0, 0.33]], dk(), Vector3(0, 2.36, 0))
	var glow_m := M.emissive_unique(GREEN, 1.6)
	glow_m.albedo_color = Color(0.03, 0.12, 0.02)
	var spin := Node3D.new()
	r.add_child(spin)
	M.turned(spin, "ce_d", [[0.0, 0.0], [0.5, 0.0], [0.64, 0.06], [0.68, 0.18], [0.68, 1.32], [0.62, 1.46], [0.42, 1.58], [0.18, 1.62], [0.16, 1.8], [0.0, 1.8]], steel(), Vector3(0, 0.56, 0))
	for k in 8:
		var a := k * TAU / 8
		off(sl(spin, 0.05, 0.85, 0.15, glow_m, Vector3(cos(a) * 0.672, 1.3, sin(a) * 0.672), 0.02, 0.012, Vector3(0, -a, 0)))
	for y in [0.82, 1.3, 1.78]:
		M.ring(spin, 0.69, 0.026, dk(), Vector3(0, y, 0))
	p["spin"] = spin
	p["glow_mat"] = glow_m
	for q in [Vector3(-1.15, 0.15, 1.15), Vector3(1.15, 0.15, -1.15)]:
		cy(r, 0.14, 0.14, 0.05, dk(), q + Vector3(0, 0.03, 0))
		off(cy(r, 0.1, 0.1, 0.5, M.emissive(GREEN, 1.2), q + Vector3(0, 0.3, 0)))
		cy(r, 0.13, 0.13, 0.55, F.glass(Color(0.5, 1.0, 0.5), 0.2), q + Vector3(0, 0.3, 0))
		M.turned(r, "ce_k", [[0.0, 0.0], [0.15, 0.0], [0.15, 0.05], [0.1, 0.1], [0.04, 0.13], [0.0, 0.13]], dk(), q + Vector3(0, 0.56, 0))
		M.tube(r, [q + Vector3(0, 0.68, 0), q + Vector3(0, 0.95, 0), q * Vector3(0.75, 0, 0.75) + Vector3(0, 0.95, 0), q * Vector3(0.62, 0, 0.62) + Vector3(0, 0.45, 0)], 0.03, copper(), 0.14)
	console(r, Vector3(1.12, 0.16, 1.12), PI * 0.25)
	p["light"] = M.light(r, Vector3(0, 1.3, 0), GREEN, 4.0)
	icon(r, 3.0, p)
	lampe(r, Vector3(0, 2.7, 0), p)


## Mauer aus Einzelteilen, die view3d je nach Nachbarn zeigt: vier Arme von der Mitte zur Kachelkante, Pfeiler für Ecken,
## Abzweige und Enden, dazu vier Füllstücke für breite Mauern. Die Arme enden glatt an der Kante: So läuft die Mauer ohne Fuge weiter.
const MAUER_TIEF := -0.45           # so weit reicht sie in den Boden, damit am Hang nichts frei hängt

static func wall(r: Node3D, p: Dictionary) -> void:
	var arme := []
	var fuell := []
	for k in 4:
		var n := Node3D.new()
		n.rotation.y = -k * PI * 0.5
		n.visible = k % 2 == 0
		r.add_child(n)
		_strang(n, "sockel", [Vector2(0.27, MAUER_TIEF), Vector2(0.27, 0.10), Vector2(0.215, 0.16)], false, M.concrete())
		_strang(n, "mauer", [Vector2(0.205, 0.10), Vector2(0.205, 0.80)], false, M.masonry())
		_strang(n, "krone", [Vector2(0.20, 0.77), Vector2(0.265, 0.80), Vector2(0.265, 0.88), Vector2(0.215, 0.93)], true, M.concrete())
		arme.append(n)
		var q := Node3D.new()
		q.rotation.y = -k * PI * 0.5
		q.visible = false
		r.add_child(q)
		M.box(q, Vector3(0.5, 0.80 - MAUER_TIEF, 0.5), M.masonry(), Vector3(0.25, (0.80 + MAUER_TIEF) * 0.5, 0.25))
		M.box(q, Vector3(0.5, 0.13, 0.5), M.concrete(), Vector3(0.25, 0.865, 0.25))
		fuell.append(q)
	var pf := Node3D.new()
	pf.visible = false
	r.add_child(pf)
	M.rbox(pf, Vector3(0.66, 0.16 - MAUER_TIEF, 0.66), M.concrete(), Vector3(0, (0.16 + MAUER_TIEF) * 0.5, 0), 0.03)
	M.rbox(pf, Vector3(0.54, 0.92, 0.54), M.masonry(), Vector3(0, 0.52, 0), 0.015)
	M.rbox(pf, Vector3(0.66, 0.11, 0.66), M.concrete(), Vector3(0, 1.005, 0), 0.03)
	off(M.rbox(pf, Vector3(0.52, 0.03, 0.52), M.emissive(CYAN, 1.2), Vector3(0, 1.072, 0), 0.01))
	M.rbox(pf, Vector3(0.50, 0.07, 0.50), M.concrete(), Vector3(0, 1.115, 0), 0.03)
	p["arme"] = arme
	p["fuell"] = fuell
	p["pfeiler"] = pf


## Querschnitt (halbe Breite, Höhe) von der Kachelmitte bis zur Kante gezogen, scharfkantig
static func _strang(n: Node3D, name: String, pr: Array, deckel: bool, mat: Material) -> void:
	M.add(n, G.cached("mauer_" + name, func():
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var viereck := func(a: Vector3, b: Vector3, c: Vector3, d: Vector3):
			st.set_normal((c - a).cross(b - a).normalized())
			for v in [a, b, c, a, c, d]:
				st.set_uv(Vector2(v.x, v.y))
				st.add_vertex(v)
		for i in pr.size() - 1:
			var u: Vector2 = pr[i]
			var o: Vector2 = pr[i + 1]
			viereck.call(Vector3(0, u.y, u.x), Vector3(0, o.y, o.x), Vector3(0.5, o.y, o.x), Vector3(0.5, u.y, u.x))
			viereck.call(Vector3(0.5, u.y, -u.x), Vector3(0.5, o.y, -o.x), Vector3(0, o.y, -o.x), Vector3(0, u.y, -u.x))
			viereck.call(Vector3(0.5, u.y, u.x), Vector3(0.5, o.y, o.x), Vector3(0.5, o.y, -o.x), Vector3(0.5, u.y, -u.x))
		if deckel:
			var t: Vector2 = pr.back()
			viereck.call(Vector3(0, t.y, t.x), Vector3(0, t.y, -t.x), Vector3(0.5, t.y, -t.x), Vector3(0.5, t.y, t.x))
		return st.commit()), mat)


static func turret(r: Node3D, p: Dictionary, laser: bool) -> void:
	M.turned(r, "tu_b", [[0.0, 0.0], [0.86, 0.0], [0.88, 0.05], [0.82, 0.14], [0.62, 0.22], [0.52, 0.34], [0.5, 0.48], [0.44, 0.54], [0.0, 0.55]], hull(), Vector3.ZERO)
	M.ring(r, 0.85, 0.02, yel(), Vector3(0, 0.09, 0))
	bolts(r, 0.72, 16, Vector3(0, 0.175, 0), Vector3.ZERO, 0.022)
	var ac := CYAN if laser else ORANGE
	off(M.ring(r, 0.508, 0.013, M.emissive(ac, 1.8), Vector3(0, 0.42, 0)))
	for a in 4:
		var d := Vector3(cos(a * PI * 0.5 + PI * 0.25), 0, sin(a * PI * 0.5 + PI * 0.25))
		M.taper(r, [d * 0.5 + Vector3(0, 0.26, 0), d * 0.78 + Vector3(0, 0.2, 0), d * 0.97 + Vector3(0, 0.04, 0)], 0.075, [1.0, 1.1, 0.9], light_hull())
		cy(r, 0.13, 0.15, 0.05, dk(), d * 0.98 + Vector3(0, 0.025, 0))
	var head := Node3D.new()
	head.position = Vector3(0, 0.55, 0)
	r.add_child(head)
	M.turned(head, "tu_t", [[0.0, 0.0], [0.4, 0.0], [0.42, 0.04], [0.38, 0.12], [0.2, 0.17], [0.0, 0.17]], dk(), Vector3.ZERO)
	for z in [-1, 1]:
		M.taper(head, [Vector3(-0.08, 0.1, z * 0.24), Vector3(-0.06, 0.32, z * 0.29), Vector3(0, 0.55, z * 0.29)], 0.07, [1.3, 1.05, 1.0], light_hull())
		cy(head, 0.12, 0.12, 0.07, dk(), Vector3(0, 0.56, z * 0.31), X90)
		cy(head, 0.05, 0.05, 0.09, steel(), Vector3(0, 0.56, z * 0.31), X90)
	var gun := Node3D.new()
	gun.position = Vector3(0, 0.57, 0)
	gun.rotation.z = 0.06
	head.add_child(gun)
	var flash := M.emissive_unique(ac, 1.5)
	# stromlinienförmiges Gehäuse (Drehteil, flach gedrückt)
	var hb := M.turned(gun, "tu_h", [[0.0, -0.46], [0.13, -0.45], [0.21, -0.38], [0.25, -0.2], [0.25, 0.08], [0.22, 0.24], [0.16, 0.34], [0.0, 0.36]], light_hull(), Vector3(-0.02, 0.0, 0), Vector3(0, 0, -PI * 0.5))
	hb.scale = Vector3(0.85, 1.0, 0.92)
	M.ring(gun, 0.245, 0.016, dk(), Vector3(0.05, 0, 0), Z90).scale = Vector3(0.88, 1, 0.95)
	# Optik obenauf
	sl(gun, 0.24, 0.09, 0.12, dk(), Vector3(0.02, 0.24, 0), 0.04, 0.03)
	cy(gun, 0.034, 0.034, 0.05, steel(), Vector3(0.14, 0.245, 0), Z90)
	off(cy(gun, 0.025, 0.025, 0.02, M.emissive(ac, 2.0), Vector3(0.165, 0.245, 0), Z90))
	if laser:
		cy(gun, 0.09, 0.12, 0.5, dk(), Vector3(0.5, 0, 0), Vector3(0, 0, -PI * 0.5))
		for k in 5:
			M.ring(gun, 0.125 - k * 0.006, 0.02, copper() if k % 2 == 0 else steel(), Vector3(0.36 + k * 0.075, 0, 0), Z90)
		for a in 3:
			var ang := a * TAU / 3 + PI * 0.5
			var o := Vector3(0, sin(ang), cos(ang)) * 0.12
			M.taper(gun, [Vector3(0.34, 0, 0) + o * 1.3, Vector3(0.7, 0, 0) + o * 1.15, Vector3(0.98, 0, 0) + o * 0.62], 0.024, [1.2, 1.0, 0.7], light_hull())
		off(M.sphere(gun, 0.075, flash, Vector3(0.82, 0, 0)))
	else:
		for z in [-0.085, 0.085]:
			M.turned(gun, "tu_g", [[0.0, 0.0], [0.062, 0.0], [0.062, 0.3], [0.04, 0.34], [0.034, 0.72], [0.05, 0.74], [0.05, 0.86], [0.03, 0.87], [0.0, 0.8]], M.chrome(Color(0.2, 0.21, 0.23), 0.35), Vector3(0.28, 0.0, z), Vector3(0, 0, -PI * 0.5))
			for k in 5:
				M.ring(gun, 0.062, 0.009, steel(), Vector3(0.34 + k * 0.045, 0.0, z), Z90)
			off(cy(gun, 0.028, 0.028, 0.02, flash, Vector3(1.145, 0.0, z), Z90))
		M.turned(gun, "tu_m", [[0.0, 0.0], [0.17, 0.0], [0.19, 0.03], [0.19, 0.13], [0.17, 0.16], [0.0, 0.16]], yel(), Vector3(-0.1, -0.05, 0.2), X90)
		cy(gun, 0.05, 0.05, 0.18, steel(), Vector3(-0.1, -0.05, 0.3), X90)
	M.tube(head, [Vector3(-0.3, 0.1, 0.1), Vector3(-0.42, 0.3, 0.1), Vector3(-0.4, 0.52, 0.06)], 0.025, hose(), 0.12)
	M.tube(head, [Vector3(-0.3, 0.1, -0.1), Vector3(-0.42, 0.3, -0.1), Vector3(-0.4, 0.52, -0.06)], 0.025, hose(), 0.12)
	p["turret_head"] = head
	p["flash"] = flash


# ================================================================== Logistik
const BeltShader := preload("res://scripts/view3d/belt3d.gdshader")
const PortalShader := preload("res://scripts/view3d/portal.gdshader")
static var _belt_mats := {}


## Lackfarbe der Bandstufen (Rahmen, Hauben)
const TIER_PAINT := [Color(0.92, 0.58, 0.05), Color(0.85, 0.10, 0.06), Color(0.07, 0.28, 0.78), Color(0.40, 0.12, 0.72)]


static var _band_leucht := 1.0

## Pfeile auf den Bändern im Dunkeln kräftiger
static func band_leuchten(f: float) -> void:
	if absf(f - _band_leucht) < 0.02:
		return
	_band_leucht = f
	for m in _belt_mats.values():
		m.set_shader_parameter("leucht", f)
		if m.next_pass != null:
			m.next_pass.set_shader_parameter("leucht", f)


static var _band_fsr := false
static var _pfeil_shader: Shader

## FSR 2 mischt mehrere Bilder und verwischt dabei Muster, die nur im Shader wandern. Die Pfeile liegen dann zusätzlich als
## durchsichtige Schicht auf dem Band: Solche Bildpunkte nimmt FSR 2 immer aus dem neuesten Bild.
static func band_fsr(an: bool) -> void:
	_band_fsr = an
	for m in _belt_mats.values():
		_pfeilschicht(m)


static func _pfeilschicht(m: ShaderMaterial) -> void:
	if not _band_fsr:
		m.next_pass = null
		return
	if m.next_pass != null:
		return
	if _pfeil_shader == null:
		var c: String = BeltShader.code.replace("render_mode cull_disabled;", "render_mode cull_disabled, blend_mix, depth_draw_never;")
		_pfeil_shader = Shader.new()
		_pfeil_shader.code = c.substr(0, c.rfind("}")) + "\tALPHA = clamp(chev, 0.0, 1.0);\n}\n"
	var p := ShaderMaterial.new()
	p.shader = _pfeil_shader
	for k in ["speed", "arrow", "leucht", "moving", "magnet"]:
		var w = m.get_shader_parameter(k)
		if w != null:
			p.set_shader_parameter(k, w)
	m.next_pass = p


static func belt_mat(tier: int, moving := true) -> ShaderMaterial:
	var k := "%d%s" % [tier, moving]
	if not _belt_mats.has(k):
		var m := ShaderMaterial.new()
		m.shader = BeltShader
		m.set_shader_parameter("speed", Data.BELT_SPEED[tier])
		m.set_shader_parameter("moving", 1.0 if moving else 0.0)
		m.set_shader_parameter("arrow", Data.BELT_COL[tier])
		m.set_shader_parameter("magnet", 1.0 if tier == 3 else 0.0)
		m.set_shader_parameter("leucht", _band_leucht)
		_belt_mats[k] = m
		_pfeilschicht(m)
	return _belt_mats[k]


## Lauffläche [0], Rahmen [1] und Zierlinie [2] eines Bandstücks; Oberkante Gurt y = 0.12
static func belt_parts(curve: bool, links := false) -> Array:
	var art := "%s%s" % [curve, "l" if links else ""]
	return [G.cached("belt_s" + art, func():
			var pr := [Vector2(-0.38, 0.1), Vector2(-0.34, 0.118), Vector2(0.34, 0.118), Vector2(0.38, 0.1)]
			var farbe := []
			if curve:
				# fein unterteilt, sonst verzerren die Pfeile; die Farbe sagt dem Shader, dass es eine Kurve ist
				pr = [Vector2(-0.38, 0.1)]
				for i in 13:
					pr.append(Vector2(lerpf(-0.34, 0.34, i / 12.0), 0.118))
				pr.append(Vector2(0.38, 0.1))
				farbe.resize(pr.size())
				farbe.fill(Color(1, 1, 0))
			return G.belt_extrude(pr, curve, farbe, links)),
		G.cached("belt_f" + art, func():
			var half := [Vector2(-0.485, 0.0), Vector2(-0.485, 0.11), Vector2(-0.478, 0.135), Vector2(-0.46, 0.15), Vector2(-0.435, 0.156), Vector2(-0.41, 0.15), Vector2(-0.395, 0.135), Vector2(-0.388, 0.09)]
			var prof := half.duplicate()
			for i in range(half.size() - 1, -1, -1):
				prof.append(Vector2(-half[i].x, half[i].y))
			return G.belt_extrude(prof, curve, [], links)),
		G.cached("belt_l" + art, func():
			# farbige Zierlinie auf beiden Rahmen
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			st.append_from(G.belt_extrude([Vector2(-0.4865, 0.05), Vector2(-0.4865, 0.085)], curve, [], links), 0, Transform3D())
			st.append_from(G.belt_extrude([Vector2(0.4865, 0.085), Vector2(0.4865, 0.05)], curve, [], links), 0, Transform3D())
			return st.commit())]


static func belt_mesh(tier: int, curve: bool, moving := true, links := false) -> ArrayMesh:
	var parts := belt_parts(curve, links)
	var m := ArrayMesh.new()
	var frame := M.chrome(Color(0.36, 0.37, 0.4), 0.42) if tier < 3 else M.chrome(Color(0.16, 0.16, 0.20), 0.3)
	var mats := [belt_mat(tier, moving), frame, M.paint(TIER_PAINT[tier], 0.4) if tier < 2 else M.emissive(Data.BELT_COL[tier], 1.1 if tier == 2 else 2.4)]
	for i in 3:
		var st := SurfaceTool.new()
		st.create_from(parts[i], 0)
		if i == 0:
			st.generate_tangents()
		st.commit(m)
		m.surface_set_material(i, mats[i])
	return m


static func belt_piece(r: Node3D, pos: Vector3, len := 1.0, tier := 0) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = belt_mesh(tier, false)
	mi.position = pos
	mi.scale.x = len
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	r.add_child(mi)


## flacher Richtungspfeil aus zwei runden Strichen
static func arrow(p: Node3D, pos: Vector3, dir: float, m: Material, s := 1.0) -> void:
	off(M.tube(p, [pos + Vector3(-0.06 * dir, 0, -0.09) * s, pos + Vector3(0.05 * dir, 0, 0) * s, pos + Vector3(-0.06 * dir, 0, 0.09) * s], 0.014 * s, m, 0.02))


static func splitter(r: Node3D, p: Dictionary, tier := 0) -> void:
	var col: Color = Data.BELT_COL[tier]
	for z in [-0.5, 0.5]:
		belt_piece(r, Vector3(0, 0, z), 1.0, tier)
	# Brückengehäuse: gewölbte Haube auf drei Stützen
	for z in [-0.96, 0.0, 0.96]:
		sl(r, 0.46, 0.34, 0.09, dk(), Vector3(0, 0.2, z), 0.035, 0.03)
	sl(r, 0.54, 0.15, 1.98, yel() if tier == 0 else M.paint(TIER_PAINT[tier], 0.38), Vector3(0, 0.45, 0), 0.16, 0.06)
	sl(r, 0.36, 0.03, 1.74, dk(), Vector3(0, 0.525, 0), 0.12, 0.012)
	for z in [-0.5, 0.5]:
		if tier < 2:
			arrow(r, Vector3(0.0, 0.545, z), 1.0, M.emissive(ORANGE, 1.8))
		else:
			for k in tier:      # schnellere Stufen: mehrere Pfeile hintereinander
				arrow(r, Vector3((k - (tier - 1) * 0.5) * 0.11, 0.545, z), 1.0, M.emissive(col.lightened(0.3), 2.0))
		for x in [-0.24, 0.24]:
			off(M.tube(r, [Vector3(x, 0.375, z - 0.36), Vector3(x, 0.375, z + 0.36)], 0.012, M.emissive(CYAN if tier < 2 else col, 1.6)))
	var flap := Node3D.new()
	flap.position = Vector3(0.0, 0.55, 0)
	r.add_child(flap)
	cy(flap, 0.07, 0.08, 0.04, steel(), Vector3.ZERO)
	M.taper(flap, [Vector3(0, 0.015, 0), Vector3(0, 0.015, 0.22)], 0.024, [1.2, 0.6], steel())
	p["flap"] = flap


static func underground(r: Node3D, _p: Dictionary, mode: String, tier := 0) -> void:
	var s := 1.0 if mode == "in" else -1.0
	belt_piece(r, Vector3(-0.22 * s, 0, 0), 0.56, tier)
	# Tunnelhaube: sinkt von der Mündung bis zum Boden ab
	var hood := G.cached("ug_hood", func():
		var rings := []
		rings.append([Vector3(-0.135, 0, 0), Vector3(0, 0.455, 0), Vector3(0, 0, 0.465), 3.6])
		for i in 21:
			var t := i / 20.0
			var a := t * PI * 0.5
			var hh := 0.03 + 0.46 * pow(cos(a), 0.75) if t < 1.0 else 0.03
			rings.append([Vector3(-0.11 + 0.6 * sin(a), 0, 0), Vector3(0, hh, 0), Vector3(0, 0, 0.492 - 0.09 * pow(t, 4.0)), 3.6])
		return G.loft(rings, 56, true, true, 1.0))
	var h := M.add(r, hood, yel() if tier == 0 else M.paint(TIER_PAINT[tier], 0.38), Vector3.ZERO)
	h.rotation.y = 0.0 if s > 0 else PI
	var n := Node3D.new()
	n.rotation.y = h.rotation.y
	r.add_child(n)
	# Mündung: dunkler Tunnel mit Rahmen und Lichtbogen
	var arc := []
	var arc2 := []
	for i in 13:
		var a := PI * i / 12.0
		var ca := cos(a)
		var sa := sin(a)
		var e := 2.0 / 3.6
		arc.append(Vector3(-0.135, 0.03 + pow(absf(sa), e) * 0.42, signf(ca) * pow(absf(ca), e) * 0.43))
		arc2.append(Vector3(-0.15, 0.03 + pow(absf(sa), e) * 0.375, signf(ca) * pow(absf(ca), e) * 0.385))
	M.add(n, G.cached("ug_frame", func(): return G.sweep(arc, 0.038)), dk())
	off(M.add(n, G.cached("ug_light", func(): return G.sweep(arc2, 0.012)), M.emissive(CYAN if tier < 2 else Data.BELT_COL[tier], 1.8)))
	M.add(n, G.cached("ug_dark", func(): return G.loft([[Vector3(-0.138, 0.02, 0), Vector3(0, 0.4, 0), Vector3(0, 0, 0.41), 3.6], [Vector3(-0.134, 0.02, 0), Vector3(0, 0.4, 0), Vector3(0, 0, 0.41), 3.6]], 32)), black())
	for k in maxi(1, tier):
		arrow(n, Vector3(0.02 + (k - (maxi(1, tier) - 1) * 0.5) * 0.12, 0.487 - k * 0.012, 0), s, M.emissive(ORANGE if tier < 2 else Data.BELT_COL[tier].lightened(0.3), 1.8), 1.1)


## Teleportband: kurzes Band durch einen stehenden Portalring; dahinter Energiekerne und Spulen
static func teleport(r: Node3D, p: Dictionary) -> void:
	belt_piece(r, Vector3.ZERO, 1.0, 3)
	var g := M.emissive_unique(CYAN, 1.0)
	p["glow_mat"] = g
	# zwei Sockel mit Spulen links und rechts des Bands
	for z in [-1, 1]:
		sl(r, 0.46, 0.16, 0.16, dk(), Vector3(0, 0.08, z * 0.46), 0.05, 0.02)
		M.turned(r, "tp_s", [[0.0, 0.0], [0.10, 0.0], [0.10, 0.03], [0.07, 0.05], [0.07, 0.20], [0.10, 0.22], [0.09, 0.27], [0.0, 0.28]], light_hull(), Vector3(0, 0.14, z * 0.455))
		for k in 3:
			M.ring(r, 0.082, 0.013, copper(), Vector3(0, 0.21 + k * 0.045, z * 0.455))
		for x in [-0.17, 0.17]:
			off(cy(r, 0.022, 0.022, 0.02, g, Vector3(x, 0.165, z * 0.46)))
	# Portalring (steht quer zur Laufrichtung)
	var c := Vector3(0, 0.50, 0)
	M.ring(r, 0.43, 0.055, light_hull(), c, Z90)
	M.ring(r, 0.43, 0.030, dk(), c + Vector3(0.045, 0, 0), Z90)
	M.ring(r, 0.43, 0.030, dk(), c + Vector3(-0.045, 0, 0), Z90)
	off(M.ring(r, 0.385, 0.014, g, c, Z90))
	for k in 8:
		var a := k * TAU / 8 + PI / 8
		M.rbox(r, Vector3(0.15, 0.07, 0.10), dk(), c + Vector3(0, sin(a) * 0.45, cos(a) * 0.45), 0.018, Vector3(-a, 0, 0))
		off(M.rbox(r, Vector3(0.155, 0.018, 0.05), g, c + Vector3(0, sin(a) * 0.478, cos(a) * 0.478), 0.006, Vector3(-a + PI * 0.5, 0, 0)))
	# Energiefeld im Ring
	var disc := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.80, 0.80)
	disc.mesh = q
	disc.position = c
	disc.rotation.y = PI * 0.5
	var m := ShaderMaterial.new()
	m.shader = PortalShader
	disc.material_override = m
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	r.add_child(disc)
	p["disc"] = disc
	p["disc_mat"] = m
	p["light"] = M.light(r, c, CYAN, 2.2)
	M.tube(r, [Vector3(0.2, 0.05, 0.46), Vector3(0.40, 0.05, 0.46), Vector3(0.40, 0.05, 0.34)], 0.018, hose(), 0.05)


# ---- Windkraftrad mit senkrechter Achse
const WT_R := 1.36            # Abstand der Flügel von der Achse
const WT_H := 4.05            # Höhe des Rotors
const WT_W := 0.90            # Flügeltiefe
const WT_TWIST := 1.45        # so weit dreht sich ein Flügel von unten nach oben um die Achse
const WT_Y := 3.42            # Unterkante des Rotors


static func _wt_phi(s: float) -> float:
	return WT_TWIST * (s - 0.5)


## Punkt auf einem Flügel: s 0..1 von unten nach oben, u -0.5..0.5 über die Tiefe, d = Abstand von der Mittelfläche
static func _wt_pt(s: float, u: float, d: float) -> Vector3:
	var ph := _wt_phi(s)
	var er := Vector3(cos(ph), 0, sin(ph))
	var et := Vector3(-sin(ph), 0, cos(ph))
	var w := WT_W * (1.0 - 0.16 * pow(absf(2.0 * s - 1.0), 3.0))
	# gewölbte Schale, leicht angestellt; die Enden sind schräg geschnitten
	var tief := u * w
	var rad := WT_R + 0.13 * (1.0 - 4.0 * u * u) + tief * 0.36 + d
	return er * rad + et * tief * 0.93 + Vector3(0, s * WT_H + u * 0.52, 0)


static func _wt_blade(s0: float, s1: float) -> Mesh:
	return G.cached("wt_h_%.3f_%.3f" % [s0, s1], func() -> Mesh:
		var grid := []
		var n := maxi(3, int(ceil((s1 - s0) * 44.0)))
		var seg := 32
		for i in n + 1:
			var s := lerpf(s0, s1, float(i) / n)
			var row: Array[Vector3] = []
			for j in seg + 1:
				var a := TAU * float(j % seg) / seg
				var u := 0.5 * cos(a)
				# vorne kräftige runde Nase, hinten dünn auslaufend
				var dick := 0.034 + 0.020 * cos(a)
				row.append(_wt_pt(s, u, -sin(a) * dick))
			grid.append(row)
		return G.shell(grid, seg, s0 <= 0.0, s1 >= 1.0))


## Schaufel der Anlauftrommel: halbe Röhre um (cx, cz), offen nach Winkel a0
static func _wt_scoop(h: float, rad: float, cx: float, a0: float) -> Mesh:
	return G.cached("wt_sc_%.2f_%.2f_%.2f_%.2f" % [h, rad, cx, a0], func() -> Mesh:
		var grid := []
		var seg := 48
		for y in [0.0, 0.02, h * 0.5, h - 0.02, h]:
			var row: Array[Vector3] = []
			for j in seg + 1:
				var q := TAU * float(j % seg) / seg
				var t := 0.5 + 0.5 * cos(q)
				var r2 := rad - sin(q) * 0.014
				var a := a0 + PI * 1.06 * t
				row.append(Vector3(cx + cos(a) * r2, y, sin(a) * r2))
			grid.append(row)
		return G.shell(grid, seg))


## Windkraftrad mit senkrechter Achse: drei verdrehte Flügel um eine Anlauftrommel, läuft bei jeder Windrichtung
static func wind_turbine(r: Node3D, p: Dictionary) -> void:
	var weiss := M.paint(Color(0.86, 0.865, 0.86), 0.32)
	var orange := M.paint(Color(0.90, 0.33, 0.08), 0.35)
	# Fundament
	M.turned(r, "wt_f", [[0.0, 0.0], [0.93, 0.0], [0.93, 0.07], [0.88, 0.11], [0.60, 0.15], [0.56, 0.18], [0.0, 0.18]], M.concrete(), Vector3.ZERO)
	cy(r, 0.40, 0.43, 0.07, dk(), Vector3(0, 0.20, 0))
	bolts(r, 0.355, 14, Vector3(0, 0.24, 0), Vector3.ZERO, 0.022)
	# Mast unten mit Versteifungen, Warnband und Wartungsklappe
	M.turned(r, "wt_m1", [[0.0, 0.0], [0.250, 0.0], [0.242, 0.10], [0.205, 0.42], [0.192, 0.80], [0.180, 1.70], [0.0, 1.70]], light_hull(), Vector3(0, 0.22, 0))
	for k in 6:
		var a := k * TAU / 6.0
		var d := Vector3(cos(a), 0, sin(a))
		M.taper(r, [d * 0.35 + Vector3(0, 0.24, 0), d * 0.26 + Vector3(0, 0.38, 0), d * 0.20 + Vector3(0, 0.66, 0)], 0.030, [1.2, 1.0, 0.5], dk())
	for y in [1.06, 1.20]:
		cy(r, 0.196, 0.198, 0.07, yel(), Vector3(0, y, 0))
	sl(r, 0.04, 0.34, 0.17, dk(), Vector3(0.200, 0.82, 0), 0.035, 0.010, Vector3(0, 0, 0.03))
	off(M.rbox(r, Vector3(0.010, 0.018, 0.10), M.emissive(CYAN, 1.8), Vector3(0.223, 0.92, 0), 0.003))
	cy(r, 0.192, 0.192, 0.05, dk(), Vector3(0, 1.92, 0))
	# Regler: schwarzer Kasten mit Kühlrippen, davor die Kabel
	var kasten := Node3D.new()
	kasten.position = Vector3(-0.58, 0.14, 0.36)
	kasten.rotation.y = 0.55
	r.add_child(kasten)
	sl(kasten, 0.50, 0.10, 0.44, dk(), Vector3(0, 0.05, 0), 0.05, 0.015)
	sl(kasten, 0.40, 0.42, 0.30, M.paint(Color(0.045, 0.047, 0.052), 0.45), Vector3(0, 0.31, 0), 0.03, 0.012)
	for k in 7:
		off(M.rbox(kasten, Vector3(0.018, 0.36, 0.035), dk(), Vector3(-0.15 + k * 0.05, 0.32, -0.165), 0.005))
	off(M.rbox(kasten, Vector3(0.12, 0.014, 0.008), M.emissive(CYAN, 1.8), Vector3(-0.08, 0.44, 0.152), 0.003))
	for k in 4:
		var kf := M.paint(Color(0.02, 0.36, 0.31) if k < 3 else Color(0.62, 0.05, 0.04), 0.45)
		M.tube(kasten, [Vector3(0.20, 0.17 + k * 0.055, 0.06 - k * 0.02), Vector3(0.32, 0.17 + k * 0.05, 0.05 - k * 0.015), Vector3(0.40, 0.10 + k * 0.03, -0.02 - k * 0.02), Vector3(0.47, 0.11 + k * 0.03, -0.12 - k * 0.01)], 0.017, kf, 0.07)
	console(r, Vector3(0.62, 0.10, 0.62), PI * 0.5, 0.8)
	# Mast oben (eigener Knoten: blendet sich aus, wenn er dicht vor der Kamera steht)
	var ob := Node3D.new()
	ob.position = Vector3(0, 1.94, 0)
	r.add_child(ob)
	p["oben"] = ob
	M.turned(ob, "wt_m2", [[0.0, 0.0], [0.180, 0.0], [0.155, 2.05], [0.0, 2.05]], light_hull(), Vector3.ZERO)
	cy(ob, 0.172, 0.174, 0.045, dk(), Vector3(0, 1.0, 0))
	off(M.ring(ob, 0.160, 0.009, M.emissive(CYAN, 1.8), Vector3(0, 1.86, 0)))
	# Generator unter dem Rotor: gestapelte Flansche
	var h := Node3D.new()
	h.position = Vector3(0, 3.98, 0)
	r.add_child(h)
	p["kopf"] = h
	cy(h, 0.262, 0.262, 0.065, steel(), Vector3(0, 0.03, 0))
	bolts(h, 0.218, 8, Vector3(0, 0.066, 0), Vector3.ZERO, 0.022)
	cy(h, 0.130, 0.130, 0.09, dk(), Vector3(0, 0.10, 0))
	M.turned(h, "wt_g", [[0.0, 0.0], [0.30, 0.0], [0.325, 0.018], [0.325, 0.095], [0.305, 0.112], [0.305, 0.128], [0.325, 0.145], [0.325, 0.215], [0.30, 0.235], [0.14, 0.250], [0.0, 0.250]], steel(), Vector3(0, 0.145, 0))
	off(M.ring(h, 0.307, 0.010, M.emissive(CYAN, 2.0), Vector3(0, 0.265, 0)))
	# ---- Rotor (dreht sich um die Hochachse)
	var ro := Node3D.new()
	ro.position = Vector3(0, WT_Y - 3.98, 0)
	h.add_child(ro)
	p["blatt"] = ro
	var su := 0.27                               # untere und obere Armreihe
	var so := 0.735
	var yu := su * WT_H
	var yo := so * WT_H
	cy(ro, 0.095, 0.095, 0.30, steel(), Vector3(0, yu - 0.10, 0))
	cy(ro, 0.075, 0.075, yo - yu + 0.42, steel(), Vector3(0, (yo + yu) * 0.5 + 0.10, 0))
	for y in [yu, yo]:
		cy(ro, 0.235, 0.235, 0.055, dk(), Vector3(0, y - 0.045, 0))
		cy(ro, 0.235, 0.235, 0.040, steel(), Vector3(0, y + 0.045, 0))
		cy(ro, 0.120, 0.135, 0.12, steel(), Vector3(0, y + 0.10, 0))
		bolts(ro, 0.185, 9, Vector3(0, y + 0.068, 0), Vector3.ZERO, 0.018)
	# Anlauftrommel zwischen den Armen: zwei versetzte Halbschalen mit Deckscheiben
	var t0 := yu + 0.20
	var t1 := yo - 0.13
	for y in [t0, t1]:
		M.turned(ro, "wt_d", [[0.0, 0.0], [0.46, 0.0], [0.475, 0.010], [0.475, 0.028], [0.46, 0.038], [0.0, 0.038]], weiss, Vector3(0, y - 0.019, 0))
	for k in 2:
		var sc := MeshInstance3D.new()
		sc.mesh = _wt_scoop(t1 - t0, 0.255, 0.185, -PI * 0.03)
		sc.material_override = weiss
		sc.position.y = t0
		sc.rotation.y = k * PI
		ro.add_child(sc)
	off(M.ring(ro, 0.482, 0.011, orange, Vector3(0, t1, 0)))
	# Flügel mit ihren Armen
	for k in 3:
		var fl := Node3D.new()
		fl.rotation.y = k * TAU / 3.0
		ro.add_child(fl)
		for q in [[0.0, 0.045, weiss], [0.045, 0.085, orange], [0.085, 0.915, weiss], [0.915, 0.955, orange], [0.955, 1.0, weiss]]:
			var mi := MeshInstance3D.new()
			mi.mesh = _wt_blade(q[0], q[1])
			mi.material_override = q[2]
			fl.add_child(mi)
		for s: float in [su, so]:
			var arm := Node3D.new()
			arm.rotation.y = -_wt_phi(s)
			arm.position.y = s * WT_H
			fl.add_child(arm)
			var aus := WT_R + 0.13                  # hier liegt die Flügelschale an
			M.taper(arm, [Vector3(0.16, 0, 0), Vector3(0.34, 0, 0), Vector3(aus - 0.30, 0, 0), Vector3(aus - 0.20, 0, 0)], 0.052, [1.15, 1.0, 0.80, 0.80], steel())
			cy(arm, 0.070, 0.070, 0.13, dk(), Vector3(0.31, 0, 0), Z90)
			cy(arm, 0.062, 0.062, 0.24, dk(), Vector3(aus - 0.21, 0, 0), Z90)
			# Schelle innen und zwei Schrauben außen, der Anstellung des Flügels folgend
			var pl := Node3D.new()
			pl.position = Vector3(aus, 0, 0)
			pl.rotation = Vector3(0, atan(0.36 / 0.93), 0)
			arm.add_child(pl)
			sl(pl, 0.05, 0.15, 0.30, dk(), Vector3(-0.072, 0, 0), 0.04, 0.012)
			for z in [-0.085, 0.085]:
				cy(pl, 0.030, 0.036, 0.022, dk(), Vector3(0.040, z * 0.5, z), Z90)
	# Spitze mit Blinklicht
	cy(ro, 0.105, 0.120, 0.05, dk(), Vector3(0, yo + 0.32, 0))
	var bl := M.emissive_unique(Color(1.0, 0.12, 0.08), 1.0)
	p["glow_mat"] = bl
	M.turned(ro, "wt_l", [[0.0, 0.0], [0.060, 0.0], [0.060, 0.07], [0.042, 0.105], [0.0, 0.115]], bl, Vector3(0, yo + 0.345, 0))


## Hypertube-Station: Einstieg vorne (+X), die Röhre führt hinten hinaus. Mitte der Öffnung auf Höhe 0.62
static func hypertube(r: Node3D, p: Dictionary) -> void:
	base(r, 1.92, 1.92, 0.12)
	var g := M.emissive_unique(CYAN, 1.2)
	p["glow_mat"] = g
	var c := Vector3(-0.78, 0.62, 0)
	var qx := Vector3(0, 0, -PI * 0.5)
	# Laufrohr mit weiter Einlauflippe
	M.turned(r, "ht_b", [[0.35, 0.0], [0.42, 0.0], [0.455, 0.12], [0.47, 0.30], [0.475, 1.05], [0.50, 1.26], [0.545, 1.42], [0.57, 1.52], [0.565, 1.59], [0.535, 1.63], [0.485, 1.62], [0.43, 1.55], [0.375, 1.42], [0.350, 1.28], [0.350, 0.0]], light_hull(), c, qx)
	M.turned(r, "ht_i", [[0.346, 1.27], [0.346, 0.02]], dk(), c, qx)
	for x in [-0.62, -0.10, 0.36]:
		M.ring(r, 0.482, 0.030, dk(), Vector3(x, 0.62, 0), Z90)
	off(M.ring(r, 0.545, 0.013, g, Vector3(0.80, 0.62, 0), Z90))
	for x in [0.52, 0.20, -0.12, -0.44]:
		off(M.ring(r, 0.350, 0.010, g, Vector3(x, 0.62, 0), Z90))
	# Kragen hinten, an dem die Glasröhre ansetzt
	cy(r, 0.40, 0.40, 0.08, dk(), Vector3(-0.80, 0.62, 0), Z90)
	bolts(r, 0.375, 12, Vector3(-0.845, 0.62, 0), Z90, 0.016)
	# Sättel
	for x in [-0.50, 0.22]:
		sl(r, 0.20, 0.30, 0.70, dk(), Vector3(x, 0.20, 0), 0.05, 0.03)
	# zwei Verdichter mit Spulen und Druckleitungen
	for z in [-1, 1]:
		var y := 0.36
		M.turned(r, "ht_v", [[0.0, 0.0], [0.09, 0.01], [0.15, 0.05], [0.17, 0.11], [0.17, 0.79], [0.15, 0.85], [0.09, 0.89], [0.0, 0.90]], hull(), Vector3(-0.62, y, z * 0.70), qx)
		for k in 6:
			M.ring(r, 0.174, 0.017, copper(), Vector3(-0.32 + k * 0.055, y, z * 0.70), Z90)
		cy(r, 0.182, 0.182, 0.05, dk(), Vector3(-0.42, y, z * 0.70), Z90)
		cy(r, 0.182, 0.182, 0.05, dk(), Vector3(0.06, y, z * 0.70), Z90)
		M.tube(r, [Vector3(0.14, y + 0.12, z * 0.70), Vector3(0.14, 0.72, z * 0.70), Vector3(0.14, 0.78, z * 0.42)], 0.035, hose(), 0.09)
		M.tube(r, [Vector3(-0.52, y + 0.12, z * 0.70), Vector3(-0.52, 0.72, z * 0.70), Vector3(-0.52, 0.78, z * 0.42)], 0.035, hose(), 0.09)
		sl(r, 0.66, 0.10, 0.22, dk(), Vector3(-0.18, 0.17, z * 0.70), 0.04, 0.02)
		# Leitlichter auf dem Boden vor dem Einstieg
		for k in 3:
			off(M.rbox(r, Vector3(0.10, 0.012, 0.035), g, Vector3(0.90 - k * 0.17, 0.128, z * (0.40 + k * 0.05)), 0.004, Vector3(0, z * 0.45, 0)))
	console(r, Vector3(0.70, 0.12, -0.74), PI * 0.5, 0.8)
	p["light"] = M.light(r, Vector3(0.75, 0.62, 0), CYAN, 2.6)


## Hypertube-Stütze: trägt die Röhre in 4,1 Kacheln Höhe (Klemme und Röhre zeichnet tube_view.gd)
static func hypertube_pylon(r: Node3D, _p: Dictionary) -> void:
	M.turned(r, "hp_f", [[0.0, 0.0], [0.36, 0.0], [0.36, 0.05], [0.29, 0.10], [0.20, 0.14], [0.15, 0.24], [0.14, 0.42], [0.0, 0.42]], dk(), Vector3.ZERO)
	bolts(r, 0.30, 8, Vector3(0, 0.075, 0), Vector3.ZERO, 0.024)
	M.turned(r, "hp_m", [[0.0, 0.0], [0.115, 0.0], [0.105, 0.6], [0.088, 1.9], [0.080, 2.7], [0.095, 2.82], [0.14, 2.95], [0.20, 3.05], [0.22, 3.12], [0.20, 3.16], [0.0, 3.16]], light_hull(), Vector3(0, 0.38, 0))
	for y in [0.62, 0.80]:
		cy(r, 0.119, 0.121, 0.07, yel(), Vector3(0, y, 0))
	for k in 4:
		var a := k * PI * 0.5 + PI * 0.25
		var d := Vector3(cos(a), 0, sin(a))
		M.taper(r, [d * 0.27 + Vector3(0, 0.07, 0), d * 0.19 + Vector3(0, 0.32, 0), d * 0.10 + Vector3(0, 0.62, 0)], 0.035, [1.2, 1.0, 0.7], dk())
	M.ring(r, 0.093, 0.016, dk(), Vector3(0, 2.0, 0))
	M.ring(r, 0.088, 0.016, dk(), Vector3(0, 2.6, 0))
	off(M.ring(r, 0.098, 0.010, M.emissive(CYAN, 1.8), Vector3(0, 1.4, 0)))
	M.tube(r, [Vector3(0.12, 0.40, 0), Vector3(0.13, 1.4, 0), Vector3(0.10, 2.9, 0)], 0.012, hose(), 0.2)


static func pipe(r: Node3D, p: Dictionary) -> void:
	var pm := M.paint(Color(0.5, 0.53, 0.57), 0.32)
	M.sphere(r, 0.185, pm, Vector3(0, 0.3, 0))
	var arms := []
	for k in 4:
		var arm := Node3D.new()
		arm.rotation.y = -k * PI * 0.5
		r.add_child(arm)
		cy(arm, 0.14, 0.14, 0.5, pm, Vector3(0.25, 0.3, 0), Z90)
		cy(arm, 0.19, 0.19, 0.05, steel(), Vector3(0.475, 0.3, 0), Z90)
		bolts(arm, 0.165, 6, Vector3(0.452, 0.3, 0), Z90, 0.014)
		# Rohrschelle auf Fuß
		M.ring(arm, 0.145, 0.016, dk(), Vector3(0.3, 0.3, 0), Z90)
		M.taper(arm, [Vector3(0.3, 0.0, 0), Vector3(0.3, 0.17, 0)], 0.05, [1.3, 0.8], dk())
		cy(arm, 0.09, 0.1, 0.03, dk(), Vector3(0.3, 0.015, 0))
		arms.append(arm)
	p["arms"] = arms
	var fm := M.emissive_unique(Color(0.3, 0.3, 0.3), 0.0)
	cy(r, 0.12, 0.13, 0.06, steel(), Vector3(0, 0.47, 0))
	bolts(r, 0.105, 6, Vector3(0, 0.495, 0), Vector3.ZERO, 0.011)
	off(M.sphere(r, 0.085, fm, Vector3(0, 0.49, 0), Vector3(1, 0.55, 1)))
	p["fluid_mat"] = fm


const ARM_PAINT := {"burner_inserter": Color(0.30, 0.17, 0.10), "inserter": Color(0.92, 0.58, 0.05), "long_inserter": Color(0.80, 0.08, 0.05),
	"fast_inserter": Color(0.06, 0.28, 0.80), "bulk_inserter": Color(0.16, 0.50, 0.10), "stack_inserter": Color(0.82, 0.84, 0.87)}


## l1, l2: Länge von Ober- und Unterarm. Massen- und Stapelgreifarm: kräftiger Arm, breiter Greifer mit vier Fingern
static func inserter(r: Node3D, p: Dictionary, type: String, l1: float, l2: float) -> void:
	var burner := type == "burner_inserter"
	var big := type in ["bulk_inserter", "stack_inserter"]
	var th := 1.35 if big else (1.12 if type == "long_inserter" else 1.0)      # Dicke der Armteile
	var paint := M.paint(ARM_PAINT[type], 0.38)
	var led := {"fast_inserter": Color(0.35, 0.65, 1.0), "bulk_inserter": GREEN, "stack_inserter": PURPLE}.get(type, CYAN) as Color
	M.turned(r, "in_b", [[0.0, 0.0], [0.38, 0.0], [0.39, 0.025], [0.34, 0.06], [0.27, 0.09], [0.25, 0.16], [0.0, 0.17]], dk(), Vector3.ZERO)
	bolts(r, 0.32, 8, Vector3(0, 0.055, 0), Vector3.ZERO, 0.02)
	off(M.ring(r, 0.262, 0.01, M.emissive(ORANGE if burner else led, 1.7), Vector3(0, 0.12, 0)))
	if burner:
		sl(r, 0.24, 0.24, 0.26, M.paint(Color(0.17, 0.16, 0.16), 0.65), Vector3(0, 0.14, 0.32), 0.07, 0.035)
		var glow := fire_mat()
		M.ring(r, 0.062, 0.015, brass(), Vector3(0, 0.15, 0.452), X90)
		off(cy(r, 0.06, 0.06, 0.02, glow, Vector3(0, 0.15, 0.448), X90))
		p["glow_mat"] = glow
		M.turned(r, "in_c", [[0.0, 0.0], [0.05, 0.0], [0.034, 0.04], [0.032, 0.24], [0.045, 0.26], [0.045, 0.3], [0.0, 0.3]], dk(), Vector3(0.06, 0.25, 0.36))
	var turret := Node3D.new()
	turret.position = Vector3(0, 0.18, 0)
	r.add_child(turret)
	M.turned(turret, "in_t", [[0.0, -0.02], [0.235, -0.02], [0.24, 0.02], [0.2, 0.08], [0.12, 0.12], [0.0, 0.12]], paint, Vector3.ZERO)
	for z in [-1, 1]:
		M.taper(turret, [Vector3(0, 0.06, z * 0.12 * th), Vector3(0, 0.26, z * 0.1 * th)], 0.055, [1.3, 1.05], paint)
	if type == "long_inserter":
		# Gegengewicht für den langen Arm
		sl(turret, 0.20, 0.13, 0.20, dk(), Vector3(-0.17, 0.10, 0), 0.05, 0.03)
	var shoulder := Node3D.new()
	shoulder.position = Vector3(0, 0.26, 0)
	turret.add_child(shoulder)
	cy(shoulder, 0.078, 0.078, 0.27 * th, dk(), Vector3.ZERO, X90)
	cy(shoulder, 0.045, 0.045, 0.29 * th, steel(), Vector3.ZERO, X90)
	M.taper(shoulder, [Vector3(0, 0, 0), Vector3(l1 * 0.35, 0.02, 0), Vector3(l1, 0, 0)], 0.055 * th, [1.2, 1.05, 0.8], paint)
	# Hydraulikzylinder oben auf dem Oberarm
	cy(shoulder, 0.024, 0.024, l1 * 0.45, dk(), Vector3(l1 * 0.3, 0.085, 0), Z90)
	cy(shoulder, 0.013, 0.013, l1 * 0.45, steel(), Vector3(l1 * 0.68, 0.08, 0), Z90)
	var elbow := Node3D.new()
	elbow.position = Vector3(l1, 0, 0)
	shoulder.add_child(elbow)
	cy(elbow, 0.062 * th, 0.062 * th, 0.15 * th, dk(), Vector3.ZERO, X90)
	cy(elbow, 0.036, 0.036, 0.165 * th, steel(), Vector3.ZERO, X90)
	M.taper(elbow, [Vector3(0, 0, 0), Vector3(l2 * 0.4, 0.012, 0), Vector3(l2, 0, 0)], 0.043 * th, [1.1, 1.0, 0.7], paint)
	if type in ["fast_inserter", "bulk_inserter", "stack_inserter"]:
		# Lichtstreifen auf dem Unterarm
		off(M.tube(elbow, [Vector3(l2 * 0.2, 0.05 * th, 0), Vector3(l2 * 0.75, 0.042 * th, 0)], 0.009, M.emissive(led, 2.2)))
	M.tube(elbow, [Vector3(-0.02, 0.06, 0.05), Vector3(l2 * 0.4, 0.075, 0.04), Vector3(l2 * 0.9, 0.03, 0.03)], 0.011, hose(), 0.1)
	var wrist := Node3D.new()
	wrist.position = Vector3(l2, 0, 0)
	elbow.add_child(wrist)
	cy(wrist, 0.042, 0.042, 0.1, dk(), Vector3.ZERO, X90)
	M.turned(wrist, "in_w", [[0.0, -0.085], [0.05, -0.085], [0.055, -0.07], [0.045, -0.045], [0.026, -0.03], [0.026, 0.0], [0.0, 0.0]], dk(), Vector3.ZERO)
	if big:
		sl(wrist, 0.24, 0.05, 0.16, dk(), Vector3(0, -0.075, 0), 0.04, 0.015)
	var fingers := []
	for side in [-1, 1]:
		var f := Node3D.new()
		f.position = Vector3(0, -0.07, side * 0.05)
		wrist.add_child(f)
		for x in ([-0.085, 0.085] if big else [0.0]):
			M.taper(f, [Vector3(x, 0, 0), Vector3(x, -0.045, side * 0.022), Vector3(x, -0.09, side * 0.014), Vector3(x, -0.12, -side * 0.012)], 0.014 * th, [1.1, 1.1, 1.0, 0.7], steel())
		fingers.append(f)
	# getragene Teile: bei den großen Greifern ein kleiner Stapel
	var items := []
	for k in (4 if big else 1):
		var item := MeshInstance3D.new()
		item.position = Vector3(0, -0.26 - 0.06 * k, 0)
		item.visible = false
		wrist.add_child(item)
		items.append(item)
	p["turret"] = turret
	p["shoulder"] = shoulder
	p["elbow"] = elbow
	p["wrist"] = wrist
	p["fingers"] = fingers
	p["items"] = items
	p["claw"] = 1.0
	p["l1"] = l1
	p["l2"] = l2


# ================================================================== Rover
static func rover(r: Node3D, p: Dictionary) -> void:
	var paint := M.paint(Color(0.88, 0.4, 0.05), 0.32)
	var body := Node3D.new()
	body.position = Vector3(0, 0.55, 0)
	r.add_child(body)
	# Wanne und Haube als weiche Lofts entlang X: [x, halbe Höhe, halbe Breite, Mitte y, Exponent]
	M.add(body, G.cached("rv_tub", func(): return G.tube_x([[-0.98, 0.02, 0.3, 0.02, 3.5], [-0.95, 0.12, 0.38, 0.02, 3.5], [-0.8, 0.16, 0.42, 0.02, 3.5], [0.0, 0.15, 0.43, 0.0, 3.5], [0.7, 0.15, 0.42, 0.01, 3.5], [0.93, 0.12, 0.36, 0.02, 3.5], [0.98, 0.04, 0.28, 0.02, 3.5]], 40)), dk())
	M.add(body, G.cached("rv_hood", func(): return G.tube_x([[0.24, 0.02, 0.38, 0.2, 3.6], [0.27, 0.13, 0.42, 0.2, 3.6], [0.45, 0.14, 0.43, 0.2, 3.6], [0.7, 0.12, 0.42, 0.175, 3.4], [0.88, 0.085, 0.38, 0.14, 3.2], [0.97, 0.04, 0.32, 0.12, 3.0], [0.985, 0.0, 0.26, 0.12, 3.0]], 44)), paint)
	M.add(body, G.cached("rv_rear", func(): return G.tube_x([[-1.0, 0.02, 0.34, 0.2, 3.6], [-0.97, 0.12, 0.4, 0.2, 3.6], [-0.8, 0.15, 0.43, 0.2, 3.6], [-0.42, 0.15, 0.43, 0.2, 3.6], [-0.36, 0.02, 0.4, 0.2, 3.6]], 44)), paint)
	sl(body, 0.5, 0.03, 0.66, M.rubber(), Vector3(-0.68, 0.35, 0), 0.06, 0.012)
	# Kotflügel über den Rädern
	for x in [-0.55, 0.55]:
		for z in [-1, 1]:
			var arc := []
			for i in 9:
				var a := lerpf(0.25, PI - 0.25, i / 8.0)
				arc.append(Vector3(x + cos(a) * 0.41, -0.23 + sin(a) * 0.41, z * 0.6))
			var fm: Mesh = G.cached("rv_f%.1f%d" % [x, z], func():
				var rings := []
				for i in 9:
					var a := lerpf(0.25, PI - 0.25, i / 8.0)
					rings.append([arc[i], Vector3(cos(a), sin(a), 0) * 0.018, Vector3(0, 0, 0.15), 4.0])
				return G.loft(rings, 24))
			M.add(body, fm, paint)
			# Querlenker und Federbein
			M.tube(body, [Vector3(x - 0.12, -0.08, z * 0.3), Vector3(x, -0.21, z * 0.5)], 0.025, steel())
			M.tube(body, [Vector3(x + 0.12, -0.08, z * 0.3), Vector3(x, -0.21, z * 0.5)], 0.025, steel())
			for k in 5:
				M.ring(body, 0.045, 0.011, yel(), Vector3(x, -0.12 + k * 0.045, z * (0.47 - k * 0.012)))
			cy(body, 0.02, 0.02, 0.3, steel(), Vector3(x, -0.04, z * 0.45))
	# Sitze
	for z in [-0.2, 0.2]:
		sl(body, 0.32, 0.1, 0.3, M.rubber(Color(0.08, 0.08, 0.09)), Vector3(-0.06, 0.2, z), 0.08, 0.045)
		sl(body, 0.12, 0.44, 0.3, M.rubber(Color(0.08, 0.08, 0.09)), Vector3(-0.24, 0.4, z), 0.055, 0.05, Vector3(0, 0, 0.18))
		sl(body, 0.09, 0.12, 0.18, M.rubber(Color(0.08, 0.08, 0.09)), Vector3(-0.3, 0.68, z), 0.04, 0.04, Vector3(0, 0, 0.18))
		sl(body, 0.02, 0.3, 0.05, yel(), Vector3(-0.18, 0.4, z), 0.008, 0.006, Vector3(0, 0, 0.18))
	# Überrollkäfig
	for z in [-0.4, 0.4]:
		M.tube(body, [Vector3(0.32, 0.28, z), Vector3(0.14, 0.86, z * 0.88), Vector3(-0.42, 0.9, z * 0.88), Vector3(-0.62, 0.3, z)], 0.026, M.chrome(Color(0.25, 0.26, 0.28), 0.4), 0.14)
	for q in [Vector3(0.14, 0.855, 0), Vector3(-0.42, 0.89, 0)]:
		M.tube(body, [q + Vector3(0, 0, -0.35), q + Vector3(0, 0, 0.35)], 0.022, M.chrome(Color(0.25, 0.26, 0.28), 0.4))
	# Lenkrad, Armaturen
	sl(body, 0.12, 0.12, 0.74, dk(), Vector3(0.24, 0.32, 0), 0.05, 0.04)
	M.ring(body, 0.09, 0.012, M.rubber(), Vector3(0.12, 0.42, 0.2), Vector3(0, 0, 1.0))
	off(sl(body, 0.012, 0.07, 0.18, SF.screen(), Vector3(0.178, 0.33, -0.1), 0.005, 0.004))
	# Scheinwerfer, Rücklichter, Dachbalken, Stoßfänger
	var lamp := M.emissive_unique(Color(1.0, 0.93, 0.75), 0.0)
	lamp.albedo_color = Color(0.85, 0.85, 0.82)
	for z in [-0.27, 0.27]:
		M.ring(body, 0.07, 0.016, steel(), Vector3(0.955, 0.13, z), Z90)
		off(M.sphere(body, 0.062, lamp, Vector3(0.945, 0.13, z), Vector3(0.5, 1, 1)))
		off(sl(body, 0.03, 0.05, 0.12, M.emissive(Color(1.0, 0.08, 0.05), 1.4), Vector3(-0.985, 0.2, z), 0.01, 0.01))
	for z in [-0.24, -0.08, 0.08, 0.24]:
		cy(body, 0.045, 0.035, 0.05, dk(), Vector3(0.17, 0.92, z), Vector3(0, 0, -PI * 0.5))
		off(cy(body, 0.036, 0.036, 0.012, lamp, Vector3(0.198, 0.92, z), Vector3(0, 0, -PI * 0.5)))
	M.tube(body, [Vector3(0.86, -0.06, -0.4), Vector3(1.05, -0.04, -0.32), Vector3(1.05, -0.04, 0.32), Vector3(0.86, -0.06, 0.4)], 0.032, dk(), 0.1)
	for k in 5:
		M.rbox(body, Vector3(0.012, 0.09, 0.03), black(), Vector3(0.965, 0.11, -0.12 + k * 0.06), 0.004)
	# Ladung und Antenne
	sl(body, 0.24, 0.18, 0.24, M.paint(Color(0.35, 0.38, 0.3), 0.6), Vector3(-0.78, 0.45, 0.18), 0.04, 0.025)
	cy(body, 0.07, 0.07, 0.42, light_hull(), Vector3(-0.72, 0.43, -0.12), X90)
	for z in [-0.24, 0.0]:
		M.ring(body, 0.072, 0.009, yel(), Vector3(-0.72, 0.43, z), X90)
	M.taper(body, [Vector3(-0.86, 0.34, -0.34), Vector3(-0.88, 0.85, -0.34), Vector3(-0.95, 1.3, -0.34)], 0.011, [1.2, 0.8, 0.4], dk())
	off(M.sphere(body, 0.025, M.emissive(Color(1.0, 0.2, 0.1), 2.2), Vector3(-0.95, 1.31, -0.34)))
	p["lamp"] = lamp
	var wheels := []
	for x in [-0.55, 0.55]:
		for z in [-0.6, 0.6]:
			var wn := Node3D.new()
			wn.position = Vector3(x, 0.32, z)
			r.add_child(wn)
			var sd := signf(z)
			# Reifenprofil als Drehkörper + Stollen
			M.turned(wn, "rv_tyre", [[0.19, -0.11], [0.24, -0.125], [0.285, -0.115], [0.305, -0.08], [0.31, 0.0], [0.305, 0.08], [0.285, 0.115], [0.24, 0.125], [0.19, 0.11]], M.rubber(), Vector3.ZERO, X90)
			for k in 18:
				var a := k * TAU / 18
				for s in [-1, 1]:
					M.rbox(wn, Vector3(0.045, 0.028, 0.115), M.rubber(), Vector3(cos(a + s * 0.09) * 0.308, sin(a + s * 0.09) * 0.308, s * 0.055), 0.009, Vector3(0, 0, a + s * 0.09 + PI * 0.5) + Vector3(0, s * 0.0, 0))
			M.turned(wn, "rv_rim", [[0.0, 0.02], [0.06, 0.02], [0.1, 0.0], [0.16, 0.03], [0.185, 0.1], [0.2, 0.112], [0.2, 0.06], [0.0, -0.02]], M.chrome(Color(0.75, 0.76, 0.78), 0.3), Vector3.ZERO, Vector3(PI * 0.5 * sd, 0, 0))
			for k in 6:
				var a := k * TAU / 6
				M.taper(wn, [Vector3(cos(a) * 0.05, sin(a) * 0.05, sd * 0.05), Vector3(cos(a) * 0.18, sin(a) * 0.18, sd * 0.075)], 0.02, [1.2, 0.8], M.chrome(Color(0.75, 0.76, 0.78), 0.3))
			cy(wn, 0.05, 0.055, 0.05, paint, Vector3(0, 0, sd * 0.07), X90)
			wheels.append(wn)
	p["wheels"] = wheels
	p["rover_body"] = body


# ================================================================== Ofen, Labor, Kraftwerk, Chemie
## Steinofen: runder Kuppelofen aus Bruchstein mit Eisenbändern, Feuerbogen und Schornstein
static func furnace(r: Node3D, p: Dictionary) -> void:
	var st := M.masonry()
	platte(r, 1.92, 0.12, 1.92, M.concrete(), 0.06, 0.22, 0.045)
	var c := Vector3(-0.08, 0.1, -0.06)
	M.add(r, G.cached("fu_b", func(): return G.with_tangents(G.turned([[0.8, 0.0], [0.83, 0.05], [0.83, 0.28], [0.82, 0.5], [0.78, 0.8], [0.69, 1.08], [0.54, 1.32], [0.36, 1.47], [0.25, 1.53]], 64))), M.masonry_uv(Vector2(3, 1.15)), c)
	for q in [[0.2, 0.835], [0.72, 0.8], [1.18, 0.635]]:
		M.ring(r, q[1], 0.022, dk(), c + Vector3(0, q[0], 0))
	M.turned(r, "fu_c", [[0.0, 0.0], [0.34, 0.0], [0.34, 0.06], [0.25, 0.1], [0.2, 0.16], [0.17, 0.75], [0.22, 0.79], [0.22, 0.88], [0.14, 0.88], [0.13, 0.7], [0.0, 0.7]], dk(), c + Vector3(0, 1.45, 0))
	bolts(r, 0.3, 8, c + Vector3(0, 1.51, 0), Vector3.ZERO, 0.02)
	# Feuerloch mit gemauertem Bogen
	var fire := fire_mat()
	var arc := [Vector3(-0.27, 0.02, 0.8)]
	for i in 11:
		var a := PI - PI * i / 10.0
		arc.append(Vector3(cos(a) * 0.27, 0.32 + sin(a) * 0.27, 0.8 - sin(a) * 0.03))
	arc.append(Vector3(0.27, 0.02, 0.8))
	M.add(r, G.cached("fu_a", func(): return G.sweep(arc, 0.085)), st, c + Vector3(0, 0.02, 0.0))
	sl(r, 0.52, 0.6, 0.1, black(), c + Vector3(0, 0.3, 0.76), 0.03, 0.02)
	off(M.add(r, G.cached("fu_f", func(): return G.blob(Vector3(0.24, 0.24, 0.07), 7, 0.25, 1.6, 3)), fire, c + Vector3(0, 0.28, 0.79)))
	for k in 5:
		cy(r, 0.014, 0.014, 0.52, dk(), c + Vector3(-0.18 + k * 0.09, 0.28, 0.885))
	sl(r, 0.6, 0.05, 0.3, dk(), c + Vector3(0, 0.05, 0.93), 0.06, 0.02)
	for k in 7:
		M.add(r, G.cached("fu_k%d" % (k % 3), func(): return G.blob(Vector3(0.055, 0.045, 0.05), 4, 0.4, 1.1, 70 + k % 3, 0.5)), M.paint(Color(0.05, 0.05, 0.055), 0.45), c + Vector3(-0.21 + k * 0.07, 0.1, 0.96 + (k % 2) * 0.06))
	p["glow_mat"] = fire
	p["fire"] = M.particles(r, c + Vector3(0, 2.32, 0), "fire")
	p["smoke"] = M.particles(r, c + Vector3(0, 2.42, 0), "smoke")
	p["light"] = M.light(r, c + Vector3(0, 0.45, 1.3), ORANGE, 4.0)


## Elektroofen Stufe 1: Induktionsofen – glühender Tiegel hinter Kupferspulen
static func electric_furnace(r: Node3D, p: Dictionary) -> void:
	base(r, 1.92, 1.92, 0.12)
	var c := Vector3(-0.06, 0.12, 0)
	var g := fire_mat()
	M.turned(r, "ef_b", [[0.0, 0.0], [0.70, 0.0], [0.73, 0.04], [0.73, 0.16], [0.66, 0.22], [0.0, 0.22]], dk(), c)
	bolts(r, 0.69, 14, c + Vector3(0, 0.19, 0), Vector3.ZERO, 0.018)
	off(cy(r, 0.48, 0.48, 0.78, g, c + Vector3(0, 0.58, 0)))
	for k in 6:
		M.ring(r, 0.575, 0.043, copper(), c + Vector3(0, 0.30 + k * 0.112, 0))
	for k in 6:
		var a := k * TAU / 6 + PI / 6
		var d := Vector3(cos(a), 0, sin(a))
		sl(r, 0.10, 0.80, 0.13, light_hull(), c + d * 0.66 + Vector3(0, 0.58, 0), 0.03, 0.025, Vector3(0, -a, 0))
	M.turned(r, "ef_t", [[0.0, 0.0], [0.72, 0.0], [0.75, 0.05], [0.73, 0.18], [0.60, 0.30], [0.36, 0.37], [0.34, 0.44], [0.0, 0.45]], light_hull(), c + Vector3(0, 0.96, 0))
	M.ring(r, 0.735, 0.018, M.paint(Color(0.92, 0.58, 0.05), 0.4), c + Vector3(0, 1.05, 0))
	off(M.ring(r, 0.61, 0.013, M.emissive(CYAN, 1.9), c + Vector3(0, 1.262, 0)))
	SF.fan(r, c + Vector3(0, 1.43, 0), 0.22)
	# Umrichterschrank mit Kabeln, Kühlleitung und Anzeige
	sl(r, 0.34, 0.92, 0.36, light_hull(), Vector3(-0.74, 0.58, 0.74), 0.06, 0.035)
	vent(r, Vector3(-0.74, 0.62, 0.925), 0.0, 0.22, 0.34, 6)
	off(sl(r, 0.18, 0.08, 0.02, M.emissive(CYAN, 1.7), Vector3(-0.74, 0.92, 0.92), 0.015, 0.006))
	for k in 3:
		M.tube(r, [Vector3(-0.80 + k * 0.07, 1.02, 0.70), Vector3(-0.78 + k * 0.07, 1.30, 0.62), Vector3(-0.45 + k * 0.05, 1.34, 0.42)], 0.024, hose(), 0.12)
	M.tube(r, [Vector3(-0.78, 0.16, -0.40), Vector3(-0.78, 0.16, -0.78), Vector3(-0.40, 0.16, -0.78), Vector3(-0.30, 0.80, -0.62)], 0.034, M.chrome(Color(0.35, 0.55, 0.75), 0.3), 0.1)
	console(r, Vector3(0.62, 0.12, 0.76), 0.0, 0.8)
	lampe(r, c + Vector3(0.44, 1.24, -0.32), p)
	p["glow_mat"] = g
	p["light"] = M.light(r, c + Vector3(0.3, 0.6, 0.9), ORANGE, 3.6)


## Elektroofen Stufe 2: Lichtbogenofen – drei Graphitelektroden tauchen in die offene Schmelze
static func electric_furnace_2(r: Node3D, p: Dictionary) -> void:
	base(r, 1.92, 1.92, 0.12)
	var c := Vector3(-0.06, 0.12, 0)
	var ice := Color(0.45, 0.75, 1.0)
	var g := fire_mat()
	var arc := M.emissive_unique(ice, 0.0)
	arc.albedo_color = Color(0.2, 0.25, 0.3)
	# Wanne auf Kippwiege
	for z in [-1, 1]:
		sl(r, 0.80, 0.34, 0.12, dk(), c + Vector3(0, 0.17, z * 0.56), 0.05, 0.03, Vector3.ZERO, 0.10)
	M.turned(r, "e2_b", [[0.0, 0.0], [0.42, 0.0], [0.62, 0.10], [0.74, 0.28], [0.77, 0.50], [0.77, 0.66], [0.70, 0.68], [0.68, 0.52], [0.0, 0.50]], light_hull(), c + Vector3(0, 0.10, 0))
	M.ring(r, 0.775, 0.022, dk(), c + Vector3(0, 0.46, 0))
	off(M.ring(r, 0.785, 0.014, M.emissive(ice, 2.0), c + Vector3(0, 0.58, 0)))
	off(cy(r, 0.68, 0.68, 0.03, g, c + Vector3(0, 0.68, 0)))
	for k in 10:
		var a := k * TAU / 10
		M.rbox(r, Vector3(0.05, 0.26, 0.12), dk(), c + Vector3(cos(a) * 0.765, 0.40, sin(a) * 0.765), 0.015, Vector3(0, -a, 0))
	# Deckelring mit Glutspalt
	M.turned(r, "e2_l", [[0.40, 0.0], [0.74, 0.0], [0.76, 0.05], [0.70, 0.17], [0.52, 0.26], [0.40, 0.26], [0.40, 0.0]], hull(), c + Vector3(0, 0.90, 0))
	for k in 5:
		var a := k * TAU / 5 + 0.3
		cy(r, 0.032, 0.032, 0.22, steel(), c + Vector3(cos(a) * 0.70, 0.84, sin(a) * 0.70))
	# drei Elektroden mit Haltern am Mast
	var mast := Vector3(-0.76, 0.12, -0.74)
	cy(r, 0.10, 0.13, 0.10, dk(), mast + Vector3(0, 0.05, 0))
	cy(r, 0.065, 0.075, 1.95, light_hull(), mast + Vector3(0, 0.98, 0))
	off(M.ring(r, 0.074, 0.012, M.emissive(ice, 2.0), mast + Vector3(0, 1.80, 0)))
	var rods := []
	for k in 3:
		var a := k * TAU / 3 + 0.5
		var q := c + Vector3(cos(a) * 0.20, 0, sin(a) * 0.20)
		var rod := Node3D.new()
		rod.position = q
		r.add_child(rod)
		cy(rod, 0.062, 0.062, 1.05, M.paint(Color(0.05, 0.05, 0.055), 0.6), Vector3(0, 1.32, 0))
		M.ring(rod, 0.075, 0.020, copper(), Vector3(0, 1.62, 0))
		off(M.sphere(rod, 0.075, arc, Vector3(0, 0.79, 0), Vector3(1, 0.9, 1)))
		rods.append(rod)
		var h := mast + Vector3(0, 1.45 + k * 0.17, 0)
		M.tube(r, [h, Vector3(q.x, h.y, q.z) + Vector3(-0.06, 0, -0.06)], 0.032, yel(), 0.05)
		M.tube(r, [mast + Vector3(0.05, 0.5, 0.08), mast + Vector3(0.12, 1.2 + k * 0.1, 0.16), h + Vector3(0.18, 0.05, 0.16), Vector3(q.x, 1.80, q.z)], 0.020, hose(), 0.2)
	p["rods"] = rods
	# Transformator und Leitstand
	sl(r, 0.36, 0.70, 0.42, dk(), Vector3(-0.73, 0.47, 0.70), 0.05, 0.03)
	for k in 5:
		sl(r, 0.40, 0.56, 0.025, hull(), Vector3(-0.73, 0.45, 0.54 + k * 0.08), 0.02, 0.008)
	for k in 3:
		M.turned(r, "e2_i", [[0.0, 0.0], [0.045, 0.0], [0.03, 0.03], [0.045, 0.06], [0.03, 0.09], [0.04, 0.12], [0.0, 0.14]], M.paint(Color(0.36, 0.16, 0.09), 0.2), Vector3(-0.73, 0.82, 0.58 + k * 0.12))
	console(r, Vector3(0.62, 0.12, 0.76), 0.0, 0.8)
	lampe(r, c + Vector3(0.50, 1.10, -0.30), p)
	p["glow_mat"] = g
	p["arc_mat"] = arc
	p["light"] = M.light(r, c + Vector3(0.0, 1.05, 0.0), ice, 4.6)


static func lab(r: Node3D, p: Dictionary) -> void:
	M.turned(r, "la_b", [[0.0, 0.0], [1.44, 0.0], [1.46, 0.06], [1.42, 0.3], [1.34, 0.4], [1.24, 0.46], [1.18, 0.52], [0.0, 0.52]], light_hull(), Vector3.ZERO)
	M.ring(r, 1.45, 0.028, dk(), Vector3(0, 0.08, 0))
	off(M.ring(r, 1.425, 0.014, M.emissive(CYAN, 1.8), Vector3(0, 0.27, 0)))
	bolts(r, 1.29, 24, Vector3(0, 0.43, 0), Vector3.ZERO, 0.02)
	cy(r, 1.12, 1.12, 0.02, dk(), Vector3(0, 0.525, 0))
	for k in 8:
		vent(r, Vector3(sin(k * TAU / 8 + 0.39), 0, cos(k * TAU / 8 + 0.39)) * 1.435 + Vector3(0, 0.17, 0), k * TAU / 8 + 0.39, 0.34, 0.12, 4)
	# Glaskuppel mit schlanken Rippen
	off(M.sphere(r, 1.14, F.glass(Color(0.6, 0.85, 1.0), 0.14), Vector3(0, 0.52, 0), Vector3.ONE, true))
	for k in 6:
		var arc := []
		for i in 17:
			var a := PI * i / 16.0
			arc.append(Vector3(cos(a) * 1.15, sin(a) * 1.15, 0).rotated(Vector3.UP, k * PI / 6))
		M.add(r, G.cached("la_r%d" % k, func(): return G.sweep(arc, 0.019)), M.chrome(Color(0.8, 0.82, 0.85), 0.3), Vector3(0, 0.52, 0))
	for y in [0.42, 0.8]:
		M.ring(r, sqrt(1.15 * 1.15 - y * y), 0.015, M.chrome(Color(0.8, 0.82, 0.85), 0.3), Vector3(0, 0.52 + y, 0))
	M.turned(r, "la_t", [[0.0, 0.0], [0.2, 0.0], [0.18, 0.05], [0.08, 0.09], [0.05, 0.2], [0.0, 0.21]], dk(), Vector3(0, 1.62, 0))
	# Innenleben: Laborbänke und Kern
	for k in 5:
		var a := k * TAU / 5 + 0.3
		var d := Vector3(cos(a), 0, sin(a))
		sl(r, 0.24, 0.24, 0.42, hull(), d * 0.8 + Vector3(0, 0.64, 0), 0.06, 0.03, Vector3(0, -a, 0))
		off(cy(r, 0.035, 0.05, 0.13, M.emissive([Color(1, 0.1, 0.08), GREEN, Color(0.1, 0.4, 1.0), PURPLE, ORANGE][k], 1.5), d * 0.8 + Vector3(0, 0.82, 0)))
	M.turned(r, "la_p", [[0.0, 0.0], [0.34, 0.0], [0.34, 0.05], [0.22, 0.12], [0.16, 0.3], [0.0, 0.32]], dk(), Vector3(0, 0.53, 0))
	var gm := M.emissive_unique(PURPLE, 1.0)
	var core := Node3D.new()
	core.position = Vector3(0, 1.08, 0)
	r.add_child(core)
	off(M.sphere(core, 0.13, gm))
	for k in 3:
		M.ring(core, 0.24 + k * 0.09, 0.016, steel() if k != 1 else brass(), Vector3.ZERO, Vector3(0.7 * (k - 1), k * 0.7, 0.4))
	p["spin"] = core
	p["glow_mat"] = gm
	# Schleuse vorne
	sl(r, 0.36, 0.72, 0.64, light_hull(), Vector3(1.24, 0.36, 0), 0.14, 0.09)
	sl(r, 0.05, 0.54, 0.42, dk(), Vector3(1.41, 0.32, 0), 0.02, 0.018)
	off(sl(r, 0.05, 0.14, 0.26, M.emissive(CYAN, 1.3), Vector3(1.418, 0.46, 0), 0.015, 0.015))
	p["light"] = M.light(r, Vector3(0, 1.2, 0), PURPLE, 4.0)


static func generator(r: Node3D, p: Dictionary) -> void:
	base(r, 1.92, 2.92, 0.14)
	var c := Vector3(0.05, 0.9, -0.05)
	var body := M.paint(Color(0.2, 0.23, 0.25), 0.4)
	M.turned(r, "ge_t", [[0.0, -1.22], [0.25, -1.2], [0.46, -1.1], [0.58, -0.95], [0.6, -0.8], [0.6, 0.8], [0.58, 0.95], [0.46, 1.1], [0.25, 1.2], [0.0, 1.22]], body, c, X90)
	for z in [-0.82, -0.28, 0.28, 0.82]:
		M.ring(r, 0.6, 0.028, copper(), c + Vector3(0, 0, z), X90)
	for z in [-1, 1]:
		bolts(r, 0.4, 10, c + Vector3(0, 0, z * 1.13), X90 * float(z), 0.022)
		sl(r, 0.98, 0.42, 0.24, dk(), Vector3(0.05, 0.33, z * 0.6 - 0.05), 0.09, 0.04)
	# Feuertür
	var fire := fire_mat()
	cy(r, 0.25, 0.27, 0.12, dk(), c + Vector3(0.58, 0.02, 0), Z90)
	M.ring(r, 0.2, 0.032, brass(), c + Vector3(0.645, 0.02, 0), Z90)
	off(cy(r, 0.185, 0.185, 0.03, fire, c + Vector3(0.636, 0.02, 0), Z90))
	for k in 4:
		cy(r, 0.013, 0.013, 0.36, dk(), c + Vector3(0.66, 0.02, -0.09 + k * 0.06))
	gauge(r, c + Vector3(0.52, 0.34, 0.55), PI * 0.5 , 0.075)
	gauge(r, c + Vector3(0.52, 0.34, -0.55), PI * 0.5, 0.06, ORANGE)
	p["glow_mat"] = fire
	M.turned(r, "ge_c", [[0.0, 0.0], [0.22, 0.0], [0.19, 0.06], [0.13, 0.12], [0.12, 0.62], [0.17, 0.67], [0.17, 0.76], [0.11, 0.76], [0.1, 0.6], [0.0, 0.6]], body, c + Vector3(0, 0.55, -0.55))
	M.ring(r, 0.13, 0.018, copper(), c + Vector3(0, 0.85, -0.55))
	p["smoke"] = M.particles(r, c + Vector3(0, 1.38, -0.55), "smoke")
	M.turned(r, "ge_d", [[0.0, 0.0], [0.2, 0.0], [0.2, 0.05], [0.16, 0.12], [0.09, 0.18], [0.0, 0.2]], brass(), c + Vector3(0, 0.56, 0.35))
	M.tube(r, [c + Vector3(0, 0.7, 0.35), c + Vector3(0, 1.0, 0.35), c + Vector3(-0.72, 1.0, 0.35), Vector3(-0.67, 0.2, 0.3)], 0.055, copper(), 0.2)
	# Schwungrad und Dynamo
	var wheel := Node3D.new()
	wheel.position = Vector3(-0.72, 0.72, 0.88)
	wheel.rotation.y = PI * 0.5
	r.add_child(wheel)
	M.ring(wheel, 0.4, 0.05, M.paint(Color(0.65, 0.07, 0.05), 0.35), Vector3.ZERO, X90)
	for k in 5:
		var a := k * TAU / 5
		M.taper(wheel, [Vector3(cos(a), sin(a), 0) * 0.05, Vector3(cos(a), sin(a), 0) * 0.38], 0.028, [1.3, 0.9], M.paint(Color(0.65, 0.07, 0.05), 0.35))
	cy(wheel, 0.075, 0.075, 0.16, steel(), Vector3.ZERO, X90)
	p["wheel"] = wheel
	sl(r, 0.3, 0.44, 0.36, dk(), Vector3(-0.5, 0.36, 0.88), 0.07, 0.04)
	p["light"] = M.light(r, Vector3(1.0, 0.9, 0), ORANGE, 3.0)


## Glastank 2.0 mit leuchtender Flüssigkeit
static func tank(r: Node3D, pos: Vector3, rad: float, h: float, c: Color) -> void:
	M.turned(r, "tk_b%.2f" % rad, [[0.0, 0.0], [rad * 1.35, 0.0], [rad * 1.35, 0.05], [rad * 1.18, 0.12], [rad * 1.1, 0.26], [0.0, 0.26]], hull(), pos)
	bolts(r, rad * 1.27, 10, pos + Vector3(0, 0.06, 0), Vector3.ZERO, 0.016)
	off(cy(r, rad * 0.86, rad * 0.86, h - 0.34, F.fluid(c), pos + Vector3(0, 0.1 + h * 0.5, 0)))
	off(cy(r, rad, rad, h - 0.3, F.glass(c.lerp(Color.WHITE, 0.4), 0.16), pos + Vector3(0, 0.1 + h * 0.5, 0)))
	for k in 6:
		var a := k * TAU / 6
		cy(r, 0.016, 0.016, h - 0.26, steel(), pos + Vector3(cos(a) * rad * 1.04, 0.1 + h * 0.5, sin(a) * rad * 1.04))
	M.ring(r, rad * 1.05, 0.02, steel(), pos + Vector3(0, 0.1 + h * 0.5, 0))
	M.turned(r, "tk_t%.2f" % rad, [[0.0, 0.0], [rad * 1.12, 0.0], [rad * 1.12, 0.1], [rad * 0.98, 0.2], [rad * 0.6, 0.31], [0.1, 0.36], [0.09, 0.45], [0.0, 0.45]], hull(), pos + Vector3(0, h - 0.1, 0))


## Druckkolonne mit Bändern
static func column(r: Node3D, pos: Vector3, rad: float, h: float, m: Material) -> void:
	M.turned(r, "co_b%.2f" % rad, [[0.0, 0.0], [rad * 1.35, 0.0], [rad * 1.35, 0.05], [rad * 1.15, 0.1], [rad * 1.05, 0.2], [0.0, 0.2]], dk(), pos)
	M.turned(r, "co_%.2f_%.2f" % [rad, h], [[0.0, 0.1], [rad, 0.1], [rad, h - rad * 0.55], [rad * 0.94, h - rad * 0.3], [rad * 0.72, h - rad * 0.1], [rad * 0.35, h], [0.0, h + 0.01]], m, pos)
	for y in [0.3, h * 0.55, h - rad * 0.6]:
		M.ring(r, rad, 0.02, steel(), pos + Vector3(0, y, 0))


static func refinery(r: Node3D, p: Dictionary) -> void:
	base(r, 4.9, 4.9, 0.18)
	var g := 0.2
	for q in [[Vector3(-0.8, g, -0.7), 0.5, 3.3], [Vector3(0.6, g, -1.3), 0.44, 3.7]]:
		var c: Vector3 = q[0]
		var rad: float = q[1]
		column(r, c, rad, q[2], light_hull())
		for y in [1.0, 1.95, 2.8]:
			# Laufsteg mit Geländer
			M.turned(r, "rf_w%.2f" % rad, [[rad, 0.0], [rad + 0.3, 0.0], [rad + 0.3, 0.04], [rad, 0.04]], dk(), c + Vector3(0, y, 0))
			for hh in [0.14, 0.27]:
				M.ring(r, rad + 0.285, 0.012, yel(), c + Vector3(0, y + hh, 0))
			for k in 10:
				var a := k * TAU / 10
				cy(r, 0.011, 0.011, 0.26, yel(), c + Vector3(cos(a) * (rad + 0.285), y + 0.14, sin(a) * (rad + 0.285)))
		# Leiter
		for z in [-0.09, 0.09]:
			cy(r, 0.014, 0.014, 2.6, yel(), c + Vector3(rad + 0.05, 1.45, z))
		for k in 13:
			cy(r, 0.01, 0.01, 0.18, yel(), c + Vector3(rad + 0.05, 0.3 + k * 0.2, 0), X90)
	# Kugeltank und Kolonnen
	M.sphere(r, 0.62, light_hull(), Vector3(-1.45, 1.05, 1.35))
	M.ring(r, 0.622, 0.022, M.paint(Color(0.88, 0.4, 0.05), 0.35), Vector3(-1.45, 1.05, 1.35))
	for k in 5:
		var a := k * TAU / 5
		M.taper(r, [Vector3(-1.45 + cos(a) * 0.62, g, 1.35 + sin(a) * 0.62), Vector3(-1.45 + cos(a) * 0.56, 1.0, 1.35 + sin(a) * 0.56)], 0.045, [1.2, 1.0], dk())
	column(r, Vector3(1.5, g, 0.55), 0.3, 1.7, hull())
	column(r, Vector3(0.45, g, 1.35), 0.27, 1.4, hull())
	column(r, Vector3(1.5, g, 1.6), 0.27, 1.2, hull())
	var om := M.paint(Color(0.88, 0.4, 0.05), 0.35)
	var bm := M.paint(Color(0.08, 0.3, 0.68), 0.35)
	M.tube(r, [Vector3(-0.8, 3.45, -0.7), Vector3(-0.8, 3.85, -0.7), Vector3(0.1, 3.85, -0.7), Vector3(0.1, 2.5, -0.7), Vector3(0.6, 2.5, -1.0)], 0.075, om, 0.2)
	M.tube(r, [Vector3(-2.3, 0.45, 0.2), Vector3(-0.8, 0.45, 0.2), Vector3(-0.8, 0.45, -0.3)], 0.095, om, 0.22)
	M.tube(r, [Vector3(2.3, 0.45, -1.0), Vector3(1.4, 0.45, -1.0), Vector3(1.4, 0.45, -1.3), Vector3(0.9, 0.45, -1.3)], 0.095, bm, 0.2)
	M.tube(r, [Vector3(1.5, 1.85, 0.55), Vector3(1.5, 2.2, 0.55), Vector3(1.5, 2.2, -0.5), Vector3(0.75, 2.2, -1.1)], 0.065, bm, 0.2)
	M.tube(r, [Vector3(-1.45, 1.65, 1.35), Vector3(-1.45, 2.0, 1.35), Vector3(-1.45, 2.0, -0.2), Vector3(-1.05, 2.0, -0.6)], 0.065, om, 0.2)
	M.tube(r, [Vector3(0.45, 1.55, 1.35), Vector3(0.45, 1.8, 1.35), Vector3(1.5, 1.8, 1.35), Vector3(1.5, 1.35, 1.6)], 0.05, copper(), 0.16)
	M.tube(r, [Vector3(-0.9, 0.42, 1.35), Vector3(0.2, 0.42, 1.35)], 0.08, steel())
	for q in [Vector3(-1.5, 0.45, 0.2), Vector3(1.9, 0.45, -1.0)]:
		cy(r, 0.14, 0.14, 0.05, steel(), q, Z90)
		M.ring(r, 0.1, 0.014, M.paint(Color(0.7, 0.07, 0.05), 0.35), q + Vector3(0.12, 0.2, 0))
		cy(r, 0.015, 0.015, 0.14, steel(), q + Vector3(0.12, 0.14, 0))
	# Fackel
	var fire := fire_mat()
	M.taper(r, [Vector3(1.85, g, -1.95), Vector3(1.85, 2.0, -1.95), Vector3(1.85, 4.0, -1.95)], 0.09, [1.4, 0.9, 0.7], dk())
	M.turned(r, "rf_f", [[0.0, 0.0], [0.07, 0.0], [0.14, 0.14], [0.14, 0.2], [0.1, 0.2], [0.0, 0.1]], steel(), Vector3(1.85, 3.98, -1.95))
	off(cy(r, 0.1, 0.1, 0.03, fire, Vector3(1.85, 4.14, -1.95)))
	p["glow_mat"] = fire
	p["fire"] = M.particles(r, Vector3(1.85, 4.25, -1.95), "fire")
	M.particles(r, Vector3(-0.8, 3.9, -0.7), "smoke")
	# Leitstand
	sl(r, 0.9, 0.85, 0.7, light_hull(), Vector3(-1.75, 0.62, -1.75), 0.16, 0.08)
	sl(r, 0.92, 0.26, 0.72, M.glass(Color(0.05, 0.12, 0.16), 0.95), Vector3(-1.75, 0.76, -1.75), 0.165, 0.03)
	SF.fan(r, Vector3(-1.75, 1.07, -1.75), 0.2)
	console(r, Vector3(-0.35, g, 2.0), 0.0, 1.1)
	p["light"] = M.light(r, Vector3(1.6, 3.8, -1.6), ORANGE, 5.0)
	icon(r, 4.4, p, 0.007)
	lampe(r, Vector3(-1.4, 1.08, -1.5), p)
	for k in [-1.0, 1.0]:
		flange(r, Vector3(2.38, 0.4, k * 2.0), true)
		flange(r, Vector3(-2.38, 0.4, k * 1.0), true)


static func chem_plant(r: Node3D, p: Dictionary) -> void:
	base(r, 2.92, 2.92, 0.15)
	tank(r, Vector3(-0.68, 0.15, -0.35), 0.4, 1.5, PURPLE)
	tank(r, Vector3(0.38, 0.15, -0.75), 0.36, 1.75, CYAN)
	column(r, Vector3(0.95, 0.15, 0.25), 0.3, 1.45, light_hull())
	# Rührkessel vorne
	var c := Vector3(-0.35, 0.15, 0.78)
	M.turned(r, "ch_k", [[0.0, 0.12], [0.2, 0.14], [0.36, 0.24], [0.42, 0.4], [0.42, 0.66], [0.36, 0.78], [0.2, 0.86], [0.0, 0.88]], copper(), c)
	for k in 4:
		var a := k * PI * 0.5 + PI * 0.25
		M.taper(r, [c + Vector3(cos(a) * 0.44, 0, sin(a) * 0.44), c + Vector3(cos(a) * 0.38, 0.4, sin(a) * 0.38)], 0.035, [1.3, 1.0], dk())
	cy(r, 0.09, 0.11, 0.22, dk(), c + Vector3(0, 0.98, 0))
	var vm := M.paint(Color(0.42, 0.22, 0.7), 0.35)
	M.tube(r, [Vector3(-0.68, 1.95, -0.35), Vector3(-0.68, 2.25, -0.35), Vector3(0.38, 2.25, -0.35), Vector3(0.38, 2.25, -0.75), Vector3(0.38, 2.2, -0.75)], 0.055, vm, 0.16)
	M.tube(r, [Vector3(0.95, 1.6, 0.25), Vector3(0.95, 1.95, 0.25), Vector3(0.95, 1.95, -0.75), Vector3(0.6, 1.95, -0.75)], 0.05, M.paint(Color(0.08, 0.3, 0.68), 0.35), 0.18)
	M.tube(r, [c + Vector3(0.38, 0.5, 0), Vector3(0.5, 0.65, 0.78), Vector3(0.5, 0.45, 0.4), Vector3(0.7, 0.45, 0.3)], 0.045, copper(), 0.12)
	M.tube(r, [Vector3(-1.25, 0.32, -1.42), Vector3(-1.25, 0.32, 1.42)], 0.08, steel())
	M.tube(r, [Vector3(1.28, 0.32, -1.42), Vector3(1.28, 0.32, -0.56), Vector3(1.28, 0.54, -0.42), Vector3(1.28, 0.54, 0.42), Vector3(1.28, 0.32, 0.56), Vector3(1.28, 0.32, 1.42)], 0.08, steel(), 0.1)
	for x in [-1.25, 1.28]:
		for z in [-1.32, -0.62, 0.62, 1.32]:
			cy(r, 0.125, 0.125, 0.045, dk(), Vector3(x, 0.32, z), X90)
	var gm := M.emissive_unique(PURPLE, 1.6)
	M.ring(r, 0.1, 0.02, brass(), c + Vector3(0.0, 0.52, 0.425), X90)
	off(M.sphere(r, 0.095, gm, c + Vector3(0, 0.52, 0.41), Vector3(1, 1, 0.4)))
	p["glow_mat"] = gm
	p["smoke"] = M.particles(r, Vector3(0.95, 2.1, 0.25), "smoke")
	gauge(r, Vector3(0.95, 0.95, 0.565), 0.0, 0.07)
	console(r, Vector3(0.7, 0.16, 1.05), 0.0)
	icon(r, 2.9, p)
	lampe(r, Vector3(-1.0, 0.17, 1.15), p)


static func rod(r: Node3D, p: Dictionary) -> void:
	M.turned(r, "ro_b", [[0.0, 0.0], [0.38, 0.0], [0.4, 0.04], [0.34, 0.12], [0.2, 0.18], [0.0, 0.19]], hull(), Vector3.ZERO)
	M.ring(r, 0.39, 0.016, yel(), Vector3(0, 0.05, 0))
	bolts(r, 0.31, 8, Vector3(0, 0.13, 0), Vector3.ZERO, 0.02)
	for a in 3:
		var d := Vector3(cos(a * TAU / 3), 0, sin(a * TAU / 3))
		M.taper(r, [d * 0.25 + Vector3(0, 0.12, 0), d * 0.17 + Vector3(0, 0.9, 0), d * 0.09 + Vector3(0, 1.7, 0), d * 0.035 + Vector3(0, 2.35, 0)], 0.024, [1.3, 1.0, 0.9, 0.8], steel())
	M.taper(r, [Vector3(0, 0.15, 0), Vector3(0, 1.5, 0), Vector3(0, 2.4, 0), Vector3(0, 2.85, 0)], 0.035, [1.2, 1.0, 0.7, 0.2], copper())
	var g := M.emissive_unique(CYAN, 1.0)
	for q in [[0.8, 0.27], [1.35, 0.22], [1.85, 0.17]]:
		M.turned(r, "ro_i%.2f" % q[1], [[0.0, -0.05], [q[1] * 0.6, -0.05], [q[1], -0.01], [q[1], 0.01], [q[1] * 0.6, 0.05], [0.0, 0.05]], M.paint(Color(0.36, 0.16, 0.09), 0.2), Vector3(0, q[0], 0))
		off(M.ring(r, q[1] + 0.005, 0.014, g, Vector3(0, q[0], 0)))
	off(M.sphere(r, 0.045, g, Vector3(0, 2.86, 0)))
	p["glow_mat"] = g


# ================================================================== Grünkraft
const LEAF := Color(0.45, 1.0, 0.18)


static func gruen() -> Material: return M.paint(Color(0.16, 0.34, 0.13), 0.42)


## Haufen aus Blättern oder Häcksel (kleine, zufällig liegende Karten)
static func streu(p: Node3D, key: String, pos: Vector3, ext: Vector3, n: int, s: float, cols: Array, sd := 5) -> void:
	for q in cols.size():
		var m: Mesh = G.cached("streu_%s_%d" % [key, q], func():
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			var rng := RandomNumberGenerator.new()
			rng.seed = sd + q * 31
			for i in n:
				var a := rng.randf() * TAU
				var rr := sqrt(rng.randf())
				var o := Vector3(cos(a) * rr * ext.x, ext.y * (1.0 - rr * rr) * rng.randf_range(0.55, 1.0), sin(a) * rr * ext.z)
				var b := Basis.from_euler(Vector3(rng.randf_range(-0.7, 0.7), rng.randf() * TAU, rng.randf_range(-0.7, 0.7)))
				var l := s * rng.randf_range(0.7, 1.3)
				var w := l * rng.randf_range(0.32, 0.5)
				var v := [o - b.x * l, o + b.z * w + b.y * w * 0.3, o + b.x * l, o - b.z * w + b.y * w * 0.3]
				for t in [[0, 1, 2], [0, 2, 3], [2, 1, 0], [3, 2, 0]]:
					var nn: Vector3 = (v[t[2]] - v[t[0]]).cross(v[t[1]] - v[t[0]]).normalized()
					for k in t:
						st.set_normal(nn if nn.y >= 0.0 else nn.lerp(-nn, 0.6).normalized())
						st.add_vertex(v[k])
			return st.commit())
		M.add(p, m, M.paint(cols[q], 0.75), pos)


## Häcksler: Trichter mit Blattwerk, zwei gegenläufige Messerwalzen hinter Glas, Auswurf nach vorn
static func shredder(r: Node3D, p: Dictionary) -> void:
	base(r, 1.92, 1.92, 0.12)
	# Gehäuse auf Füßen
	for x in [-0.62, 0.50]:
		for z in [-0.60, 0.60]:
			M.taper(r, [Vector3(x * 1.12, 0.12, z * 1.12), Vector3(x, 0.52, z)], 0.055, [1.25, 1.0], dk())
	sl(r, 1.36, 0.62, 1.40, light_hull(), Vector3(-0.06, 0.78, 0), 0.16, 0.06)
	sl(r, 1.40, 0.10, 1.44, gruen(), Vector3(-0.06, 0.56, 0), 0.17, 0.035)
	# Trichter: vier schräge Bleche mit Wulst
	var tr := Vector3(-0.06, 1.06, 0)
	M.add(r, G.cached("sh_tr", func(): return G.with_tangents(G.loft([
		[Vector3(0, 0.0, 0), Vector3(0.44, 0, 0), Vector3(0, 0, 0.46), 6.0],
		[Vector3(0, 0.16, 0), Vector3(0.50, 0, 0), Vector3(0, 0, 0.52), 6.0],
		[Vector3(0, 0.62, 0), Vector3(0.78, 0, 0), Vector3(0, 0, 0.82), 6.0],
		[Vector3(0, 0.66, 0), Vector3(0.80, 0, 0), Vector3(0, 0, 0.84), 6.0]], 40, true, false))), gruen(), tr)
	var innen: StandardMaterial3D = M.paint(Color(0.10, 0.20, 0.08), 0.6).duplicate()
	innen.cull_mode = BaseMaterial3D.CULL_DISABLED
	M.add(r, G.cached("sh_ti", func(): return G.with_tangents(G.loft([
		[Vector3(0, 0.20, 0), Vector3(0.48, 0, 0), Vector3(0, 0, 0.50), 6.0],
		[Vector3(0, 0.62, 0), Vector3(0.745, 0, 0), Vector3(0, 0, 0.785), 6.0],
		[Vector3(0, 0.665, 0), Vector3(0.795, 0, 0), Vector3(0, 0, 0.835), 6.0]], 40, true, false))), innen, tr)
	cy(r, 0.60, 0.60, 0.02, M.paint(Color(0.10, 0.22, 0.05), 0.8), tr + Vector3(0, 0.42, 0))
	for z in [-1.0, 1.0]:
		off(M.tube(r, [tr + Vector3(-0.66, 0.665, z * 0.80), tr + Vector3(0.66, 0.665, z * 0.80)], 0.014, M.emissive(LEAF, 1.7)))
	streu(r, "sh", tr + Vector3(0, 0.40, 0), Vector3(0.60, 0.34, 0.62), 90, 0.085, [Color(0.13, 0.36, 0.06), Color(0.22, 0.48, 0.10), Color(0.38, 0.46, 0.12)])
	for q in [[Vector3(-0.3, 0.45, 0.2), Vector3(0.25, 0.86, -0.28)], [Vector3(0.2, 0.42, 0.25), Vector3(-0.18, 0.92, 0.42)]]:
		M.taper(r, [tr + q[0], tr + (q[0] + q[1]) * 0.5 + Vector3(0.02, 0.02, 0), tr + q[1]], 0.035, [1.2, 1.0, 0.8], M.paint(Color(0.30, 0.19, 0.10), 0.8))
	# Messerwalzen im Schaufenster (vorne, +Z)
	sl(r, 1.0, 0.42, 0.06, black(), Vector3(-0.06, 0.80, 0.69), 0.08, 0.02)
	var walzen := []
	for k in 2:
		var w := Node3D.new()
		w.position = Vector3(-0.28 + k * 0.44, 0.80, 0.60)
		r.add_child(w)
		cy(w, 0.085, 0.085, 0.34, steel(), Vector3.ZERO, X90)
		for i in 9:
			var a := i * TAU / 9.0
			M.rbox(w, Vector3(0.09, 0.028, 0.30), steel(), Vector3(cos(a), sin(a), 0) * 0.125, 0.006, Vector3(0, 0, a + 0.5))
		walzen.append(w)
	p["walzen"] = walzen
	off(sl(r, 0.98, 0.40, 0.02, F.glass(Color(0.6, 0.95, 0.6), 0.14), Vector3(-0.06, 0.80, 0.745), 0.07, 0.008))
	M.tube(r, [Vector3(-0.56, 0.60, 0.75), Vector3(0.44, 0.60, 0.75), Vector3(0.44, 1.0, 0.75), Vector3(-0.56, 1.0, 0.75), Vector3(-0.56, 0.60, 0.75)], 0.022, yel(), 0.05)
	# Motor mit Riemenscheibe an der Rückseite
	cy(r, 0.21, 0.21, 0.52, dk(), Vector3(-0.35, 0.42, -0.62), Z90)
	for k in 7:
		M.ring(r, 0.212, 0.014, hull(), Vector3(-0.54 + k * 0.065, 0.42, -0.62), Z90)
	for q in [[Vector3(0.02, 0.42, -0.62), 0.12], [Vector3(0.02, 0.86, -0.74), 0.20]]:
		cy(r, q[1], q[1], 0.06, steel(), q[0], Z90)
		M.ring(r, q[1], 0.018, black(), q[0], Z90)
	console(r, Vector3(-0.74, 0.12, 0.74), 0.0, 0.72)
	lampe(r, Vector3(0.52, 1.09, 0.56), p)


## Brikettpresse: Säulenpresse, deren Stempel in eine Form fährt
static func bale_press(r: Node3D, p: Dictionary) -> void:
	base(r, 1.92, 1.92, 0.12)
	var c := Vector3(-0.08, 0.12, 0)
	sl(r, 1.30, 0.44, 1.30, gruen(), c + Vector3(0, 0.22, 0), 0.18, 0.06)
	sl(r, 1.34, 0.06, 1.34, dk(), c + Vector3(0, 0.44, 0), 0.19, 0.02)
	# vier Säulen, Kopfjoch
	for x in [-0.48, 0.48]:
		for z in [-0.48, 0.48]:
			cy(r, 0.062, 0.062, 1.36, steel(), c + Vector3(x, 1.12, z))
			for y in [0.52, 1.72]:
				M.turned(r, "bp_n", [[0.0, 0.0], [0.11, 0.0], [0.11, 0.05], [0.085, 0.09], [0.0, 0.09]], dk(), c + Vector3(x, y - 0.03, z))
	sl(r, 1.28, 0.30, 1.28, light_hull(), c + Vector3(0, 1.92, 0), 0.20, 0.08)
	off(M.ring(r, 0.33, 0.014, M.emissive(LEAF, 1.8), c + Vector3(0, 2.075, 0)))
	M.turned(r, "bp_z", [[0.0, 0.0], [0.30, 0.0], [0.30, 0.08], [0.24, 0.12], [0.24, 0.44], [0.20, 0.50], [0.0, 0.51]], hull(), c + Vector3(0, 2.05, 0))
	bolts(r, 0.27, 10, c + Vector3(0, 2.13, 0), Vector3.ZERO, 0.018)
	# Form mit Häcksel, warm glimmend
	M.turned(r, "bp_f", [[0.27, 0.0], [0.36, 0.0], [0.36, 0.26], [0.33, 0.30], [0.27, 0.30], [0.27, 0.0]], brass(), c + Vector3(0, 0.46, 0))
	var g := fire_mat()
	off(cy(r, 0.265, 0.265, 0.02, g, c + Vector3(0, 0.62, 0)))
	streu(r, "bp", c + Vector3(0, 0.62, 0), Vector3(0.25, 0.07, 0.25), 46, 0.04, [Color(0.24, 0.44, 0.10), Color(0.42, 0.52, 0.18)])
	# Stempel
	var st := Node3D.new()
	st.position = c + Vector3(0, 1.10, 0)
	r.add_child(st)
	sl(st, 1.14, 0.13, 1.14, yel(), Vector3(0, 0.14, 0), 0.14, 0.03)
	cy(st, 0.245, 0.245, 0.22, steel(), Vector3(0, 0.0, 0))
	cy(st, 0.10, 0.10, 0.90, steel(), Vector3(0, 0.62, 0))
	p["stempel"] = st
	# Hydraulik: Tank und Schläuche, fertige Briketts als Stapel
	cy(r, 0.17, 0.17, 0.62, dk(), Vector3(-0.78, 0.46, -0.68))
	M.ring(r, 0.172, 0.014, yel(), Vector3(-0.78, 0.62, -0.68))
	for k in 2:
		M.tube(r, [Vector3(-0.78 + k * 0.08, 0.78, -0.68), Vector3(-0.80 + k * 0.08, 1.6, -0.74), Vector3(-0.60 + k * 0.05, 2.30, -0.40), c + Vector3(-0.22, 2.40, -0.05 + k * 0.1)], 0.026, hose(), 0.2)
	for q in [Vector3(0, 0, 0), Vector3(0, 0, 0.17), Vector3(0, 0.085, 0.085)]:
		M.add(r, G.cached("bp_br", func(): return G.turned([[0.0, -0.12], [0.075, -0.12], [0.082, -0.11], [0.082, 0.11], [0.075, 0.12], [0.0, 0.12]], 6)), M.paint(Color(0.17, 0.20, 0.07), 0.7), Vector3(-0.76, 0.21, 0.42) + q, Z90)
	gauge(r, c + Vector3(0.30, 0.26, 0.665), 0.0, 0.085, LEAF)
	vent(r, c + Vector3(-0.25, 0.24, 0.66), 0.0, 0.34, 0.18, 5)
	lampe(r, c + Vector3(0.46, 2.08, 0.46), p)
	p["glow_mat"] = g
	p["light"] = M.light(r, c + Vector3(0.0, 0.8, 0.9), ORANGE, 2.6)


## Gärkessel: großer runder Bottich mit Sichtglas, in dem es brodelt, daneben Kupferkolonne und Wasseranschluss
static func fermenter(r: Node3D, p: Dictionary) -> void:
	base(r, 2.92, 2.92, 0.15)
	var c := Vector3(-0.30, 0.15, -0.18)
	for k in 6:
		var a := k * TAU / 6 + 0.25
		M.taper(r, [c + Vector3(cos(a) * 0.98, 0, sin(a) * 0.98), c + Vector3(cos(a) * 0.84, 0.36, sin(a) * 0.84)], 0.06, [1.3, 1.0], dk())
	M.turned(r, "fe_k", [[0.0, 0.10], [0.42, 0.13], [0.78, 0.26], [0.94, 0.46], [0.96, 0.62], [0.96, 0.66]], copper(), c)
	# Glasmantel mit gärender Flüssigkeit
	var fl := F.fluid(Color(0.55, 0.85, 0.12))
	off(cy(r, 0.86, 0.86, 0.84, fl, c + Vector3(0, 1.02, 0)))
	off(cy(r, 0.93, 0.93, 0.92, F.glass(Color(0.8, 1.0, 0.6), 0.15), c + Vector3(0, 1.10, 0)))
	streu(r, "fe", c + Vector3(0, 1.43, 0), Vector3(0.80, 0.05, 0.80), 70, 0.05, [Color(0.30, 0.46, 0.10), Color(0.50, 0.56, 0.20)])
	for k in 8:
		var a := k * TAU / 8
		cy(r, 0.028, 0.028, 0.94, steel(), c + Vector3(cos(a) * 0.955, 1.10, sin(a) * 0.955))
	for y in [0.64, 1.56]:
		M.ring(r, 0.965, 0.036, brass(), c + Vector3(0, y, 0))
	M.turned(r, "fe_d", [[0.98, 0.0], [0.99, 0.05], [0.88, 0.22], [0.62, 0.40], [0.30, 0.50], [0.22, 0.52], [0.20, 0.62], [0.0, 0.62]], copper(), c + Vector3(0, 1.56, 0))
	bolts(r, 0.90, 18, c + Vector3(0, 1.75, 0), Vector3.ZERO, 0.02)
	# Rührwerk
	cy(r, 0.16, 0.19, 0.30, dk(), c + Vector3(0, 2.30, 0))
	M.ring(r, 0.175, 0.014, yel(), c + Vector3(0, 2.36, 0))
	var sp := Node3D.new()
	sp.position = c + Vector3(0, 1.05, 0)
	r.add_child(sp)
	cy(sp, 0.035, 0.035, 1.3, steel(), Vector3(0, 0.1, 0))
	for k in 4:
		M.rbox(sp, Vector3(0.62, 0.10, 0.025), brass(), Vector3(cos(k * PI * 0.5) * 0.36, -0.26 + (k % 2) * 0.38, sin(k * PI * 0.5) * 0.36), 0.01, Vector3(0.5, -k * PI * 0.5, 0))
	p["spin"] = sp
	# Destillierkolonne vorn rechts, Geistrohr vom Deckel
	column(r, Vector3(0.98, 0.15, 0.72), 0.24, 1.95, copper())
	M.tube(r, [c + Vector3(0.45, 1.95, 0.25), c + Vector3(0.62, 2.45, 0.42), Vector3(0.98, 2.62, 0.72), Vector3(0.98, 2.05, 0.72)], 0.055, copper(), 0.25)
	tank(r, Vector3(1.02, 0.15, -0.28), 0.24, 1.0, Color(0.62, 0.90, 0.14))
	M.tube(r, [Vector3(0.98, 0.55, 0.46), Vector3(1.10, 0.50, 0.20), Vector3(1.04, 0.42, 0.02)], 0.035, brass(), 0.1)
	var gm := M.emissive_unique(LEAF, 0.6)
	off(M.ring(r, 0.255, 0.014, gm, Vector3(0.98, 1.2, 0.72)))
	p["glow_mat"] = gm
	p["fl_mat"] = fl
	p["blasen"] = M.particles(r, c + Vector3(0, 2.55, 0), "steam")
	p["light"] = M.light(r, c + Vector3(0, 1.1, 1.3), LEAF, 3.4)
	gauge(r, Vector3(0.98, 0.95, 0.965), 0.0, 0.07, LEAF)
	console(r, Vector3(0.28, 0.16, 1.12), 0.0)
	icon(r, 3.15, p)
	lampe(r, Vector3(-1.18, 0.17, 1.18), p)
	flange(r, Vector3(1.38, 0.4, 0.0), true, Color(0.55, 0.80, 0.12))
	flange(r, Vector3(-1.38, 0.4, 0.0), true, Color(0.16, 0.34, 0.7))
	for s in [-1.0, 1.0]:
		flange(r, Vector3(0.0, 0.4, 1.38 * s), false, Color(0.16, 0.34, 0.7))


## Grünmeiler: gedrungener Brennraum mit begrünter Haube, Filterkamin, Turbinenrad und Sprit-Anschluss
static func bio_plant(r: Node3D, p: Dictionary) -> void:
	base(r, 1.92, 2.92, 0.14)
	var c := Vector3(-0.04, 0.14, 0.42)
	# Brennraum: Kuppel aus grünem Blech mit Rippen
	M.turned(r, "gm_k", [[0.0, 0.0], [0.80, 0.0], [0.84, 0.06], [0.84, 0.62], [0.80, 0.84], [0.66, 1.08], [0.42, 1.24], [0.26, 1.29], [0.0, 1.30]], gruen(), c)
	for y in [0.14, 0.58]:
		M.ring(r, 0.845, 0.028, dk(), c + Vector3(0, y, 0))
	for k in 10:
		var a := k * TAU / 10 + 0.31
		var d := Vector3(cos(a), 0, sin(a))
		M.taper(r, [c + d * 0.85 + Vector3(0, 0.62, 0), c + d * 0.82 + Vector3(0, 0.86, 0), c + d * 0.68 + Vector3(0, 1.10, 0), c + d * 0.42 + Vector3(0, 1.27, 0)], 0.026, [1.0, 1.0, 1.0, 0.8], light_hull())
	# Feuertür vorne (+X), glüht grünlich-golden
	var fire := fire_mat()
	fire.emission = Color(1.0, 0.52, 0.06)
	cy(r, 0.30, 0.33, 0.14, dk(), c + Vector3(0.80, 0.44, 0), Z90)
	M.ring(r, 0.25, 0.036, brass(), c + Vector3(0.875, 0.44, 0), Z90)
	off(cy(r, 0.235, 0.235, 0.03, fire, c + Vector3(0.866, 0.44, 0), Z90))
	for k in 5:
		cy(r, 0.013, 0.013, 0.44, dk(), c + Vector3(0.892, 0.44, -0.12 + k * 0.06))
	p["glow_mat"] = fire
	# Filterkamin mit Moosmatte: kaum Rauch
	var ks := c + Vector3(0, 1.28, 0)
	M.turned(r, "gm_c", [[0.0, 0.0], [0.24, 0.0], [0.20, 0.06], [0.15, 0.12], [0.15, 0.30], [0.27, 0.36], [0.27, 0.72], [0.15, 0.78], [0.14, 1.05], [0.18, 1.09], [0.18, 1.16], [0.0, 1.10]], light_hull(), ks)
	for k in 12:
		var a := k * TAU / 12
		M.rbox(r, Vector3(0.02, 0.30, 0.05), gruen(), ks + Vector3(cos(a) * 0.272, 0.54, sin(a) * 0.272), 0.006, Vector3(0, -a, 0))
	off(M.ring(r, 0.19, 0.012, M.emissive(LEAF, 1.8), ks + Vector3(0, 1.10, 0)))
	p["smoke"] = M.particles(r, ks + Vector3(0, 1.22, 0), "steam")
	# Turbine und Dynamo hinten (-Z)
	var t := Vector3(-0.02, 0.70, -0.92)
	M.turned(r, "gm_t", [[0.0, -0.62], [0.22, -0.62], [0.38, -0.55], [0.42, -0.42], [0.42, 0.30], [0.36, 0.44], [0.20, 0.50], [0.0, 0.50]], light_hull(), t, Vector3(0, 0, -PI * 0.5))
	for x in [-0.30, -0.06, 0.18]:
		M.ring(r, 0.425, 0.022, dk(), t + Vector3(x, 0, 0), Z90)
	off(M.ring(r, 0.428, 0.012, M.emissive(LEAF, 1.6), t + Vector3(0.06, 0, 0), Z90))
	for x in [-0.32, 0.26]:
		sl(r, 0.18, 0.34, 0.70, dk(), Vector3(x, 0.30, t.z), 0.06, 0.03, Vector3.ZERO, 0.03)
	M.ring(r, 0.30, 0.04, steel(), t + Vector3(0.52, 0, 0), Z90)
	cy(r, 0.28, 0.28, 0.03, black(), t + Vector3(0.49, 0, 0), Z90)
	var wheel := Node3D.new()
	wheel.position = t + Vector3(0.54, 0, 0)
	wheel.rotation.y = PI * 0.5
	r.add_child(wheel)
	for k in 10:
		var a := k * TAU / 10
		M.rbox(wheel, Vector3(0.22, 0.07, 0.014), steel(), Vector3(cos(a), sin(a), 0) * 0.15, 0.005, Vector3(0.55, 0, a))
	M.turned(wheel, "se_n", [[0.0, 0.0], [0.09, 0.0], [0.09, 0.03], [0.06, 0.09], [0.0, 0.12]], brass(), Vector3.ZERO, Vector3(PI * 0.5, 0, 0))
	p["wheel"] = wheel
	M.tube(r, [c + Vector3(-0.45, 0.95, -0.52), Vector3(-0.55, 1.45, -0.45), Vector3(-0.30, 1.42, -0.92), Vector3(-0.30, 1.05, -0.92)], 0.065, copper(), 0.18)
	# Sprit-Zulauf mit Schauglas
	M.tube(r, [Vector3(-0.86, 0.34, -0.30), Vector3(-0.86, 0.34, 0.10), c + Vector3(-0.78, 0.24, 0.0)], 0.045, M.paint(Color(0.50, 0.75, 0.10), 0.35), 0.1)
	off(cy(r, 0.06, 0.06, 0.16, M.emissive(LEAF, 1.1), Vector3(-0.86, 0.34, -0.10), X90))
	flange(r, Vector3(-0.88, 0.34, -0.5), true, Color(0.55, 0.80, 0.12))
	gauge(r, c + Vector3(0.60, 0.82, 0.50), 0.85, 0.075, LEAF)
	# Blätter und Häcksel in der Beschickungsluke
	sl(r, 0.46, 0.16, 0.34, dk(), Vector3(0.62, 0.22, 1.26), 0.05, 0.03)
	streu(r, "gm", Vector3(0.62, 0.29, 1.26), Vector3(0.20, 0.10, 0.14), 50, 0.05, [Color(0.16, 0.40, 0.07), Color(0.40, 0.50, 0.15)])
	p["light"] = M.light(r, Vector3(1.05, 0.7, 0.42), ORANGE, 3.0)


const TYPES := ["chest", "burner_drill", "electric_drill", "assembler", "boiler", "steam_engine", "solar_panel", "pole",
	"radar", "offshore_pump", "pumpjack", "centrifuge", "wall", "gun_turret", "laser_turret",
	"splitter", "fast_splitter", "express_splitter", "hyper_splitter",
	"underground_belt", "fast_underground_belt", "express_underground_belt", "hyper_underground_belt", "teleport_belt",
	"pipe", "rover", "burner_inserter", "inserter", "long_inserter", "fast_inserter", "bulk_inserter", "stack_inserter",
	"furnace", "electric_furnace", "electric_furnace_2", "lab", "generator", "oil_refinery", "chemical_plant", "lightning_rod", "hypertube", "hypertube_pylon", "wind_turbine",
	"shredder", "bale_press", "fermenter", "bio_plant"]


static func build(type: String, r: Node3D, p: Dictionary, mode := "in", l1 := 0.46, l2 := 0.46) -> void:
	if Data.is_inserter(type):
		inserter(r, p, type, l1, l2)
		return
	if Data.is_splitter(type):
		splitter(r, p, Data.tier(type))
		return
	if Data.is_tunnel(type):
		underground(r, p, mode, Data.tier(type))
		return
	match type:
		"chest": chest(r, p)
		"burner_drill": burner_drill(r, p)
		"electric_drill": electric_drill(r, p)
		"assembler": assembler(r, p)
		"boiler": boiler(r, p)
		"steam_engine": steam_engine(r, p)
		"solar_panel": solar(r, p)
		"pole": pole(r, p)
		"radar": radar(r, p)
		"offshore_pump": offshore_pump(r, p)
		"pumpjack": pumpjack(r, p)
		"centrifuge": centrifuge(r, p)
		"wall": wall(r, p)
		"gun_turret": turret(r, p, false)
		"laser_turret": turret(r, p, true)
		"teleport_belt": teleport(r, p)
		"hypertube": hypertube(r, p)
		"wind_turbine": wind_turbine(r, p)
		"hypertube_pylon": hypertube_pylon(r, p)
		"pipe": pipe(r, p)
		"rover": rover(r, p)
		"furnace": furnace(r, p)
		"electric_furnace": electric_furnace(r, p)
		"electric_furnace_2": electric_furnace_2(r, p)
		"lab": lab(r, p)
		"generator": generator(r, p)
		"shredder": shredder(r, p)
		"bale_press": bale_press(r, p)
		"fermenter": fermenter(r, p)
		"bio_plant": bio_plant(r, p)
		"oil_refinery": refinery(r, p)
		"chemical_plant": chem_plant(r, p)
		"lightning_rod": rod(r, p)

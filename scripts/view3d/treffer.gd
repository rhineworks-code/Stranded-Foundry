extends RefCounted
## Welches Gebäude liegt unter dem Mauszeiger? Geprüft wird das sichtbare Modell, nicht nur die Stellfläche:
## zuerst die genauen Flächen, dann die Hülle, damit auch die Lücken eines Bohrturms oder Riesenrads zählen.

const RICHTUNG := [Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(1, 1, 0), Vector3(1, -1, 0), Vector3(1, 0, 1), Vector3(1, 0, -1),
	Vector3(0, 1, 1), Vector3(0, 1, -1), Vector3(1, 1, 1), Vector3(1, 1, -1), Vector3(1, -1, 1), Vector3(-1, 1, 1)]

const KLEIN := 0.0006              # doppelte Dreiecksfläche in Kacheln² (etwa 3 × 8 cm)
static var _form := {}              # Bauart -> {"box", "netz", "huelle"} im Maß der Welt, Blick nach Osten


## root: das Modell, wie es in der Welt steht
static func form(b, root: Node3D) -> Dictionary:
	var k := "%s_%d_%s" % [b.type, b.size.x if b.dir % 2 == 0 else b.size.y, b.form() if "rev" in b else str(root.get_meta("form", ""))]
	if _form.has(k):
		return _form[k]
	var v := PackedVector3Array()
	var ba := root.transform.basis
	_sammeln(root, Transform3D(ba.orthonormalized().inverse() * ba), v)
	# Netz und Hülle entstehen im Hintergrund; bis dahin zählt wie bisher die Stellfläche
	var e := {}
	_form[k] = e
	if v.size() >= 12:
		WorkerThreadPool.add_task(_rechnen.bind(e, v))
	return e


static func _rechnen(e: Dictionary, v: PackedVector3Array) -> void:
	# winzige Dreiecke (Schrauben, Fasen, Rundungen) braucht die Maus nicht, sie füllen aber den Speicher
	var grob := PackedVector3Array()
	for i in range(0, v.size() - 2, 3):
		if (v[i + 1] - v[i]).cross(v[i + 2] - v[i]).length_squared() > KLEIN * KLEIN:
			grob.append(v[i])
			grob.append(v[i + 1])
			grob.append(v[i + 2])
	var netz := TriangleMesh.new()
	netz.create_from_faces(grob if grob.size() >= 12 else v)
	# Hülle: das Modell zwischen Ebenen aus 13 Richtungen eingespannt
	var ebenen: Array[Plane] = []
	var schritt := maxi(1, v.size() / 9000)
	if schritt % 3 == 0:
		schritt += 1                       # sonst käme von jedem Dreieck immer dieselbe Ecke dran
	var lo := Vector3.INF
	var hi := -Vector3.INF
	for r in RICHTUNG:
		var d: Vector3 = r.normalized()
		var a := INF
		var b := -INF
		for i in range(0, v.size(), schritt):
			var w := d.dot(v[i])
			a = minf(a, w)
			b = maxf(b, w)
		ebenen.append(Plane(d, b + 0.03))
		ebenen.append(Plane(-d, 0.03 - a))
		for i in 3:
			if d[i] == 1.0:
				lo[i] = a
				hi[i] = b
	_fertig.call_deferred(e, {"box": AABB(lo, hi - lo).grow(0.15), "netz": netz, "huelle": ebenen})


static func _fertig(e: Dictionary, neu: Dictionary) -> void:
	e.merge(neu)


## Lichtkegel, Leuchtflecken und Laufflächen werfen keinen Schatten und zählen nicht mit
static func _sammeln(n: Node, xf: Transform3D, v: PackedVector3Array) -> void:
	for c in n.get_children():
		if not c is Node3D or not c.visible:
			continue
		var t: Transform3D = xf * c.transform
		if c is MeshInstance3D and c.mesh != null and c.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			v.append_array(t * (c.mesh.get_faces() as PackedVector3Array))
		_sammeln(c, t, v)


## Strahl gegen alle Gebäude im Bild. weit: Abstand bis zum Boden, unten: Gebäude auf der getroffenen Bodenkachel.
## Liefert [Gebäude, Trefferpunkt] oder []
static func strahl(view, ro: Vector3, rn: Vector3, weit: float, unten) -> Array:
	var genau := []
	var grob := []
	var g_weit := weit
	var h_weit := weit
	for id in view.bnodes:
		var p: Dictionary = view.bnodes[id]
		var b = p.get("b")
		if b == null or not p["root"].visible or b.type == "road" or Data.is_belt(b.type):
			continue
		var root: Node3D = p["root"]
		# grob vorsortieren: Abstand des Strahls zur Mitte
		var r: float = maxf(b.size.x, b.size.y) * 0.9 + 9.0
		var zu: Vector3 = root.position - ro
		if (zu - rn * zu.dot(rn)).length_squared() > r * r or (b.oben() and view.verdeckt(b)):
			continue
		var f := form(b, root)
		if f.is_empty():
			continue
		var inv := Transform3D(root.transform.basis.orthonormalized(), root.position).affine_inverse()
		var lo := inv * ro
		var ln := inv.basis * rn
		if (f["box"] as AABB).intersects_ray(lo, ln) == null:
			continue
		var h: Dictionary = (f["netz"] as TriangleMesh).intersect_ray(lo, ln)
		if not h.is_empty() and lo.distance_to(h["position"]) < g_weit:
			g_weit = lo.distance_to(h["position"])
			genau = [b, ro + rn * g_weit]
		if genau.is_empty() and b.type != "ship":        # um das Wrack liegen Trümmer, die Hülle wäre riesig
			var hp := Geometry3D.segment_intersects_convex(lo, lo + ln * 200.0, f["huelle"])
			if not hp.is_empty() and lo.distance_to(hp[0]) < h_weit:
				h_weit = lo.distance_to(hp[0])
				grob = [b, ro + rn * h_weit]
	if not genau.is_empty():
		return genau
	# durch die Lücken gesehen: Bänder und Straßen dahinter bleiben wählbar, die leere Ecke einer Stellfläche nicht
	return grob if unten == null or not (unten.type == "road" or Data.is_belt(unten.type)) else []


## Kachel des Gebäudes, die dem Trefferpunkt am nächsten liegt
static func kachel(b, p: Vector3) -> Vector2i:
	var u: Vector2i = b.kachel()
	return b.pos + Vector2i(clampi(floori(p.x), u.x, u.x + b.size.x - 1), clampi(floori(p.z), u.y, u.y + b.size.y - 1)) - u

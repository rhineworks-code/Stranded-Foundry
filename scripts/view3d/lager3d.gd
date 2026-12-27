extends RefCounted
## 3D-Modelle: Lagercontainer (einzeln und gestapelt) und Vertikalbänder.
## Vorderseite nach +X, Ursprung = Mitte der Grundfläche.

const M := preload("res://scripts/view3d/mat.gd")
const G := preload("res://scripts/view3d/meshgen.gd")
const P4 := preload("res://scripts/view3d/pack4.gd")
const LX := 2.90          # Außenmaße eines Containers
const LZ := 1.90
const LH := 1.40


# ================================================================== Lagercontainer
## Trapezblech: Länge l entlang X, Höhe h nach oben, Tiefe t nach +Z
static func _blech(l: float, h: float, t: float, teil: float) -> ArrayMesh:
	var n := maxi(1, int(round(l / teil)))
	var w := l / n
	var pts := []                    # Querschnitt (x, z)
	for i in n:
		var x := -l * 0.5 + i * w
		pts.append(Vector2(x, 0.0))
		pts.append(Vector2(x + w * 0.28, 0.0))
		pts.append(Vector2(x + w * 0.46, t))
		pts.append(Vector2(x + w * 0.82, t))
	pts.append(Vector2(l * 0.5, 0.0))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var nn := Vector3(-(b.y - a.y), 0.0, b.x - a.x).normalized()
		var q := [Vector3(a.x, 0, a.y), Vector3(b.x, 0, b.y), Vector3(b.x, h, b.y), Vector3(a.x, h, a.y)]
		for k in [0, 2, 1, 0, 3, 2]:
			st.set_normal(nn)
			st.set_uv(Vector2(q[k].x, q[k].y))
			st.add_vertex(q[k])
	st.index()
	return st.commit()


static func blech(p: Node3D, l: float, h: float, m: Material, pos: Vector3, ry := 0.0, t := 0.050, teil := 0.24) -> void:
	M.add(p, G.cached("cont_bl_%.2f_%.2f_%.3f" % [l, h, t], func(): return _blech(l, h, t, teil)), m, pos, Vector3(0, ry, 0))


## ein Container auf Höhe y; e = Ebene (0 = Boden: mit Einlaufschlitz für Förderbänder)
static func _container(r: Node3D, p: Dictionary, y: float, e: int) -> void:
	var c: Color = Data.CONT_COL[e % Data.CONT_COL.size()]
	var lack := M.paint(c, 0.42)
	var dunkel := P4.dk()
	var rahmen := M.paint(c.lerp(Color(0.05, 0.05, 0.06), 0.35), 0.4)
	var o := Vector3(0, y, 0)
	var hx := LX * 0.5
	var hz := LZ * 0.5
	# Bodenrahmen, Dachrahmen und Dach
	P4.sl(r, LX - 0.06, 0.13, LZ - 0.06, dunkel, o + Vector3(0, 0.075, 0), 0.03, 0.02)
	P4.sl(r, LX - 0.10, 0.05, LZ - 0.10, rahmen, o + Vector3(0, LH - 0.045, 0), 0.03, 0.02)
	for k in 7:
		M.rbox(r, Vector3(0.10, 0.03, LZ - 0.28), rahmen, o + Vector3(-1.14 + k * 0.38, LH - 0.018, 0), 0.012)
	for z in [-1, 1]:
		M.rbox(r, Vector3(LX - 0.22, 0.11, 0.10), rahmen, o + Vector3(0, LH - 0.075, z * (hz - 0.055)), 0.022)
		M.rbox(r, Vector3(LX - 0.22, 0.10, 0.08), rahmen, o + Vector3(0, 0.075, z * (hz - 0.045)), 0.02)
	for x in [-1, 1]:
		M.rbox(r, Vector3(0.10, 0.11, LZ - 0.22), rahmen, o + Vector3(x * (hx - 0.055), LH - 0.075, 0), 0.022)
		M.rbox(r, Vector3(0.08, 0.10, LZ - 0.22), rahmen, o + Vector3(x * (hx - 0.045), 0.075, 0), 0.02)
	# Ecksäulen mit Eckbeschlägen (an ihnen wird gestapelt)
	for x in [-1, 1]:
		for z in [-1, 1]:
			M.rbox(r, Vector3(0.13, LH - 0.16, 0.13), rahmen, o + Vector3(x * (hx - 0.065), LH * 0.5, z * (hz - 0.065)), 0.022)
			for yy in [0.07, LH - 0.07]:
				var eck := o + Vector3(x * (hx - 0.075), yy, z * (hz - 0.075))
				M.rbox(r, Vector3(0.17, 0.14, 0.17), dunkel, eck, 0.022)
				P4.cy(r, 0.035, 0.035, 0.012, P4.black(), eck + Vector3(0, 0, z * 0.083), P4.X90)
				P4.cy(r, 0.035, 0.035, 0.012, P4.black(), eck + Vector3(x * 0.083, 0, 0), P4.Z90)
			# Verriegelung zum Container darunter
			if e > 0:
				P4.cy(r, 0.045, 0.055, 0.05, P4.steel(), o + Vector3(x * (hx - 0.075), -0.015, z * (hz - 0.075)))
	# Wände
	var y0 := 0.13 if e > 0 else 0.526
	var h := LH - 0.12 - y0
	for z in [-1, 1]:
		blech(r, LX - 0.26, h, lack, o + Vector3(0, y0, z * (hz - 0.085)), 0.0 if z > 0 else PI)
	blech(r, LZ - 0.26, h, lack, o + Vector3(-(hx - 0.085), y0, 0), -PI * 0.5)
	# Türen an der Vorderseite: zwei Flügel, vier Stangen, Griffe, Scharniere
	for z in [-1, 1]:
		M.rbox(r, Vector3(0.05, h, (LZ - 0.28) * 0.5 - 0.012), lack, o + Vector3(hx - 0.075, y0 + h * 0.5, z * ((LZ - 0.28) * 0.25 + 0.004)), 0.014)
		for k in 2:
			var zs: float = z * (0.16 + k * 0.40)
			M.tube(r, [o + Vector3(hx - 0.028, y0 + 0.02, zs), o + Vector3(hx - 0.028, y0 + h - 0.02, zs)], 0.015, P4.steel())
			for yy in [0.12, 0.88]:
				M.rbox(r, Vector3(0.045, 0.05, 0.075), dunkel, o + Vector3(hx - 0.036, y0 + h * yy, zs), 0.01)
			M.tube(r, [o + Vector3(hx - 0.012, y0 + h * 0.42, zs), o + Vector3(hx - 0.004, y0 + h * 0.42, zs + z * 0.15)], 0.012, P4.steel())
		for yy in [0.16, 0.5, 0.84]:
			M.rbox(r, Vector3(0.06, 0.07, 0.05), dunkel, o + Vector3(hx - 0.045, y0 + h * yy, z * (hz - 0.125)), 0.012)
	M.rbox(r, Vector3(0.012, h, 0.03), P4.black(), o + Vector3(hx - 0.046, y0 + h * 0.5, 0), 0.004)
	if e == 0:
		# Einlaufschlitz rundum: dunkler Spalt mit Gummilamellen, dahinter laufen die Bänder hinein
		var gummi := P4.black()
		for z in [-1, 1]:
			M.rbox(r, Vector3(LX - 0.26, 0.36, 0.05), gummi, o + Vector3(0, 0.31, z * (hz - 0.10)), 0.01)
			for k in 19:
				M.rbox(r, Vector3(0.118, 0.34, 0.012), M.rubber(Color(0.05, 0.052, 0.058)), o + Vector3((k - 9) * 0.137, 0.305, z * (hz - 0.062 - 0.008 * (k % 2))), 0.004)
			M.rbox(r, Vector3(LX - 0.24, 0.045, 0.085), P4.yel(), o + Vector3(0, 0.505, z * (hz - 0.055)), 0.012)
		for x in [-1, 1]:
			M.rbox(r, Vector3(0.05, 0.36, LZ - 0.26), gummi, o + Vector3(x * (hx - 0.10), 0.31, 0), 0.01)
			for k in 11:
				M.rbox(r, Vector3(0.012, 0.34, 0.118), M.rubber(Color(0.05, 0.052, 0.058)), o + Vector3(x * (hx - 0.062 - 0.008 * (k % 2)), 0.305, (k - 5) * 0.137), 0.004)
			M.rbox(r, Vector3(0.085, 0.045, LZ - 0.24), P4.yel(), o + Vector3(x * (hx - 0.055), 0.505, 0), 0.012)
	# Anzeige auf beiden Längsseiten: was liegt drin, wie voll ist es
	var ym := (y0 + LH - 0.12) * 0.5
	var bilder := []
	var saeulen := []
	for z in [-1, 1]:
		var n := Node3D.new()
		n.position = o + Vector3(z * -0.92, ym, z * (hz - 0.012))
		n.rotation.y = 0.0 if z > 0 else PI
		r.add_child(n)
		M.rbox(n, Vector3(0.60, 0.50, 0.035), dunkel, Vector3.ZERO, 0.03)
		M.rbox(n, Vector3(0.40, 0.42, 0.012), P4.black(), Vector3(-0.065, 0, 0.018), 0.02)
		M.rbox(n, Vector3(0.075, 0.42, 0.012), P4.black(), Vector3(0.225, 0, 0.018), 0.012)
		P4.off(M.rbox(n, Vector3(0.56, 0.012, 0.01), M.emissive(P4.CYAN, 1.6), Vector3(0, 0.236, 0.017), 0.004))
		var s := Sprite3D.new()
		s.position = Vector3(-0.065, 0, 0.030)
		s.shaded = false
		s.double_sided = false
		s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		s.visible = false
		n.add_child(s)
		bilder.append(s)
		var f := Node3D.new()
		f.position = Vector3(0.225, -0.20, 0.026)
		n.add_child(f)
		var q := M.rbox(f, Vector3(0.052, 0.40, 0.008), M.emissive(P4.CYAN, 1.8), Vector3(0, 0.20, 0), 0.003)
		P4.off(q)
		f.visible = false
		saeulen.append(f)
	p["bild"].append(bilder)
	p["saeule"].append(saeulen)
	# Nummer der Ebene an der Tür und hinten
	for x in [-1, 1]:
		var l := Label3D.new()
		l.text = str(e + 1)
		l.font = load("res://assets/fonts/Michroma-Regular.ttf")
		l.font_size = 96
		l.pixel_size = 0.0034
		l.modulate = Color(0.95, 0.95, 0.93, 0.85)
		l.outline_size = 0
		l.shaded = true
		l.double_sided = false
		l.position = o + Vector3(x * (hx + (0.006 if x > 0 else -0.022)), ym, 0.0 if x < 0 else 0.62)
		l.rotation.y = PI * 0.5 * x
		if x > 0:
			l.pixel_size = 0.0022
			l.position.z = 0.36
			l.position.x = hx - 0.044
		r.add_child(l)


static func container(r: Node3D, p: Dictionary, form: String) -> void:
	p["bild"] = []
	p["saeule"] = []
	for e in maxi(1, int(form)):
		_container(r, p, e * Data.CONT_H, e)


## Anzeigetafeln nachführen (alle halbe Sekunde)
static func update_container(p: Dictionary, b, dt: float) -> void:
	p["uhr"] = float(p.get("uhr", 0.0)) - dt
	if p["uhr"] > 0.0:
		return
	p["uhr"] = 0.45 + randf() * 0.1
	for e in mini(b.ebenen(), p["bild"].size()):
		var k: String = b.haupt(e)
		var f := clampf(float(b.summe[e]) / Data.CONT_CAP, 0.0, 1.0)
		for s: Sprite3D in p["bild"][e]:
			if s.get_meta("k", "?") != k:
				s.set_meta("k", k)
				var t: Texture2D = Gfx.icon(k) if k != "" else null
				s.visible = t != null
				if t != null:
					s.texture = t
					s.pixel_size = 0.35 / maxf(t.get_width(), t.get_height())
		for n: Node3D in p["saeule"][e]:
			n.visible = f > 0.0
			n.scale.y = maxf(f, 0.02)
			var q := n.get_child(0) as MeshInstance3D
			q.material_override = M.emissive(P4.ORANGE, 2.0) if f > 0.97 else M.emissive(P4.CYAN, 1.8)


# ================================================================== Vertikalband
## form: "Höhe hinten_Höhe vorne_Container hinten_Container vorne" (vertical.gd)
static func vertikal(r: Node3D, p: Dictionary, form: String, tier: int) -> void:
	var f := form.split("_")
	var y0 := float(f[0]) if f.size() > 3 else 0.0
	var y1 := float(f[1]) if f.size() > 3 else Data.CONT_H
	var ca := f.size() > 3 and f[2] == "1"
	var cb := f.size() > 3 and f[3] == "1"
	var oben := maxf(y0, y1)
	var top := oben + 0.80
	var lack := P4.yel() if tier == 0 else M.paint(P4.TIER_PAINT[tier], 0.38)
	var licht: Color = P4.ORANGE if tier == 0 else Data.BELT_COL[tier]
	var dunkel := P4.dk()
	var hell := P4.hull()
	P4.sl(r, 0.96, 0.07, 0.98, dunkel, Vector3(0, 0.035, 0), 0.06, 0.02)
	# vier Säulen
	for x in [-1, 1]:
		for z in [-1, 1]:
			M.rbox(r, Vector3(0.075, top - 0.05, 0.075), hell, Vector3(x * 0.335, top * 0.5, z * 0.445), 0.018)
			M.rbox(r, Vector3(0.10, 0.10, 0.10), lack, Vector3(x * 0.335, 0.12, z * 0.445), 0.02)
	# Seiten: Querholme, Laufschienen mit Kette, Lichtlinie, Pfeile in Laufrichtung
	var n := maxi(1, int(round((top - 0.25) / 0.72)))
	var st := (top - 0.25) / n
	for z in [-1, 1]:
		for k in range(0, n + 1):
			M.rbox(r, Vector3(0.62, 0.055, 0.045), dunkel, Vector3(0, 0.16 + k * st, z * 0.452), 0.014)
		for k in n:
			# schräge Strebe je Feld, abwechselnd geneigt
			var a := Vector3(-0.29, 0.19 + k * st, z * 0.452)
			var b := Vector3(0.29, 0.13 + (k + 1) * st, z * 0.452)
			if k % 2 == 1:
				a.x = -a.x
				b.x = -b.x
			M.tube(r, [a, b], 0.014, P4.steel())
		for x in [-0.075, 0.075]:
			M.tube(r, [Vector3(x, 0.10, z * 0.405), Vector3(x, top - 0.12, z * 0.405)], 0.014, P4.steel())
		M.rbox(r, Vector3(0.05, top - 0.30, 0.022), P4.black(), Vector3(0, top * 0.5, z * 0.412), 0.006)
		P4.off(M.rbox(r, Vector3(0.014, top - 0.34, 0.012), M.emissive(licht, 1.7), Vector3(0.335, top * 0.5, z * 0.487), 0.004))
		if oben > 0.3:
			var auf := y1 > y0
			for k in n:
				var ym := 0.16 + (k + 0.5) * st
				for j in maxi(1, tier):
					var yy := ym + (j - (maxi(1, tier) - 1) * 0.5) * 0.11
					var d := 0.05 if auf else -0.05
					P4.off(M.tube(r, [Vector3(-0.09, yy - d, z * 0.480), Vector3(0, yy + d, z * 0.480), Vector3(0.09, yy - d, z * 0.480)], 0.013, M.emissive(licht, 2.0), 0.02))
	# Kopf mit Antrieb
	P4.sl(r, 0.82, 0.17, 1.0, lack, Vector3(0, top - 0.03, 0), 0.09, 0.05)
	P4.sl(r, 0.60, 0.03, 0.74, dunkel, Vector3(0, top + 0.06, 0), 0.06, 0.012)
	P4.cy(r, 0.10, 0.10, 0.30, hell, Vector3(-0.10, top + 0.155, 0.12), P4.X90)
	P4.cy(r, 0.075, 0.075, 0.05, dunkel, Vector3(-0.10, top + 0.155, 0.295), P4.X90)
	for k in 5:
		M.ring(r, 0.103, 0.008, dunkel, Vector3(-0.10, top + 0.155, 0.01 + k * 0.05), P4.X90)
	M.rbox(r, Vector3(0.20, 0.13, 0.22), dunkel, Vector3(-0.10, top + 0.13, -0.16), 0.03)
	P4.off(P4.cy(r, 0.022, 0.026, 0.05, M.emissive(licht, 2.6), Vector3(0.26, top + 0.10, -0.30)))
	# Bandstücke an beiden Enden, am Container in einer Schleuse
	if absf(y0 - y1) < 0.05:
		P4.belt_piece(r, Vector3(0, y0, 0), 1.0, tier)
	else:
		P4.belt_piece(r, Vector3(-0.29, y0, 0), 0.42, tier)
		P4.belt_piece(r, Vector3(0.29, y1, 0), 0.42, tier)
	for e in [[-1.0, y0, ca, y1], [1.0, y1, cb, y0]]:
		var s: float = e[0]
		var y: float = e[1]
		if y > 0.12:
			# Konsole unter dem Bandstück, darunter eine geschlossene Verkleidung am Fuß
			M.rbox(r, Vector3(0.36, 0.06, 0.90), dunkel, Vector3(s * 0.30, y - 0.015, 0), 0.02)
			for z in [-1, 1]:
				M.tube(r, [Vector3(s * 0.46, y - 0.03, z * 0.34), Vector3(s * 0.33, y - 0.24, z * 0.41)], 0.016, P4.steel())
			M.rbox(r, Vector3(0.035, 0.46, 0.80), lack, Vector3(s * 0.335, 0.33, 0), 0.016)
			M.rbox(r, Vector3(0.02, 0.05, 0.62), P4.black(), Vector3(s * 0.352, 0.40, 0), 0.006)
			M.rbox(r, Vector3(0.02, 0.05, 0.62), P4.black(), Vector3(s * 0.352, 0.27, 0), 0.006)
		if e[2]:
			M.rbox(r, Vector3(0.06, 0.40, 0.76), P4.black(), Vector3(s * 0.535, y + 0.30, 0), 0.01)
			for z in [-1, 1]:
				M.rbox(r, Vector3(0.15, 0.56, 0.075), lack, Vector3(s * 0.485, y + 0.26, z * 0.425), 0.02)
			M.rbox(r, Vector3(0.15, 0.085, 0.92), lack, Vector3(s * 0.485, y + 0.55, 0), 0.025)
			P4.off(M.rbox(r, Vector3(0.012, 0.018, 0.56), M.emissive(licht, 2.0), Vector3(s * 0.405, y + 0.545, 0), 0.004))
	p["top"] = top


## Tragblech, auf dem ein Teil im Schacht steht
static func tablett() -> ArrayMesh:
	var m := ArrayMesh.new()
	var a := SurfaceTool.new()
	a.begin(Mesh.PRIMITIVE_TRIANGLES)
	for e in [[Vector3(0.46, 0.022, 0.70), Vector3(0, 0, 0), 0.008], [Vector3(0.03, 0.045, 0.70), Vector3(0.225, 0.014, 0), 0.008], [Vector3(0.03, 0.045, 0.70), Vector3(-0.225, 0.014, 0), 0.008],
			[Vector3(0.12, 0.05, 0.07), Vector3(0, 0.005, 0.375), 0.012], [Vector3(0.12, 0.05, 0.07), Vector3(0, 0.005, -0.375), 0.012]]:
		a.append_from(G.rbox(e[0], e[2]), 0, Transform3D(Basis(), e[1]))
	a.commit(m)
	m.surface_set_material(0, M.chrome(Color(0.42, 0.43, 0.46), 0.4))
	return m

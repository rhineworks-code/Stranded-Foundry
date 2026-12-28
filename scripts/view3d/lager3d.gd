extends RefCounted
## 3D-Modelle: Lagercontainer (einzeln und gestapelt) und Vertikalbänder.
## Vorderseite nach +X, Ursprung = Mitte der Grundfläche.

const M := preload("res://scripts/view3d/mat.gd")
const G := preload("res://scripts/view3d/meshgen.gd")
const P4 := preload("res://scripts/view3d/pack4.gd")
const LH := 1.40          # Höhe eines Containers
const MASS := Vector2(3.80, 2.50)          # Länge und Breite (Stellfläche 4 × 3); die Bänder in den Öffnungen reichen bis zum Rand der Kachel
const MASS_SCHMAL := Vector2(2.70, 1.90)   # frühere Bauart (3 × 2)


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


const EIN_F := Color(0.25, 0.85, 1.0)      # Eingang: hellblau, Ausgang: orange
const AUS_F := Color(1.0, 0.55, 0.10)


const BAND := 0.62        # Länge der Bänder in den Öffnungen, gemessen von der Kachelkante


## Portale in einer Stirnseite: Band, Gehäuse, Lamellen, Leuchtrahmen, Schild. s = +1 vorne (Ausgang), -1 hinten (Eingang).
## Eines in der Mitte, so breit wie ein Förderband; an der schmalen Bauart zwei kleinere nebeneinander
static func _tor(r: Node3D, p: Dictionary, o: Vector3, s: float, lack: Material, rahmen: Material, g: Vector2, schmal: bool) -> void:
	var hx := g.x * 0.5
	var hz := g.y * 0.5
	var dunkel := P4.dk()
	var schwarz := P4.black()
	var licht := M.emissive(AUS_F if s > 0.0 else EIN_F, 2.2)
	var x0 := s * (hx - 0.055)              # Ebene der Stirnwand
	var hb := 0.365 if schmal else 0.51     # halbe Breite einer Öffnung
	# Schwelle, Holme und Sturz; oben schließt das Blech ab
	if schmal:
		M.rbox(r, Vector3(0.20, 0.07, g.y - 0.24), dunkel, o + Vector3(s * (hx + 0.045), 0.055, 0), 0.016)
		for z in [-1, 0, 1]:
			M.rbox(r, Vector3(0.14, 0.10, 0.07 if z != 0 else 0.13), rahmen, o + Vector3(s * (hx + 0.06), 0.115, z * (hz - 0.10)), 0.018)
		M.rbox(r, Vector3(0.13, 0.80, 0.13), rahmen, o + Vector3(x0, 0.50, 0), 0.03)
	else:
		for z in [-1, 1]:
			var b := hz - 0.19 - hb             # Wandfeld neben der Öffnung
			M.rbox(r, Vector3(0.17, 0.82, 0.12), rahmen, o + Vector3(s * (hx - 0.045), 0.50, z * (hb + 0.06)), 0.03)
			M.rbox(r, Vector3(0.05, 0.78, b + 0.06), lack, o + Vector3(s * (hx - 0.095), 0.50, z * (hb + 0.10 + b * 0.5)), 0.012)
			blech(r, b - 0.02, 0.76, lack, o + Vector3(s * (hx - 0.075), 0.12, z * (hb + 0.12 + b * 0.5)), PI * 0.5 * s, 0.045, 0.21)
			P4.sl(r, 0.15, 0.10, 0.12, P4.yel(), o + Vector3(s * (hx + 0.005), 0.085, z * (hb + 0.06)), 0.03, 0.02)
	M.rbox(r, Vector3(0.14, 0.11, g.y - 0.24), rahmen, o + Vector3(x0, 0.925, 0), 0.03)
	M.rbox(r, Vector3(0.05, LH - 1.09, g.y - 0.28), lack, o + Vector3(s * (hx - 0.075), 0.98 + (LH - 1.09) * 0.5, 0), 0.012)
	for z in [-0.443, 0.443] if schmal else [0.0]:
		var q := o + Vector3(0, 0, z)
		# Schacht: Seiten, Decke, Rückwand, darin das Band
		for zz in [-1, 1]:
			M.rbox(r, Vector3(0.46, 0.80, 0.02), schwarz, q + Vector3(s * (hx - 0.30), 0.49, zz * hb), 0.004)
		M.rbox(r, Vector3(0.46, 0.02, hb * 2.0 + 0.01), schwarz, q + Vector3(s * (hx - 0.30), 0.875, 0), 0.004)
		M.rbox(r, Vector3(0.02, 0.80, hb * 2.0 + 0.01), schwarz, q + Vector3(s * (hx - 0.53), 0.49, 0), 0.004)
		if schmal:
			P4.belt_piece(r, o + Vector3(s * (1.5 - 0.29), 0.0, z * 1.043), 0.58, 0)
			(r.get_child(-1) as Node3D).scale.z = 0.74
		else:
			# Band bis an die Kachelkante: am Ausgang endet dort die Kachel, am Eingang beginnt sie dort
			var mi := M.add(r, P4.auslauf_mesh(0, BAND, s < 0.0), null, o + Vector3(2.0 if s > 0.0 else BAND - 2.0, 0.004, 0), Vector3.ZERO, false)
			mi.set_meta("nowear", true)
			mi.set_meta("lang", BAND)
			M.rbox(mi, Vector3(BAND - 0.02, 0.02, 0.98), schwarz, Vector3(-BAND * 0.5, 0.002, 0), 0.004)
			if o.y == 0.0:                     # am Boden richtet view3d.gd es am Hang auf das Förderband davor aus
				p["auslauf" if s > 0.0 else "einlauf"] = mi
		# Gummilamellen hinter der Öffnung, unten frei für die Teile
		var n := 6 if schmal else 8
		for k in n:
			M.rbox(r, Vector3(0.012, 0.34, hb * 2.0 / n - 0.008), M.rubber(Color(0.05, 0.052, 0.058)), q + Vector3(s * (hx - 0.20 - 0.010 * (k % 2)), 0.70, (k - (n - 1) * 0.5) * (hb * 2.0 - 0.02) / n), 0.004)
		# Leuchtrahmen: oben und an beiden Seiten
		var v := 0.0 if schmal else 0.034
		P4.off(M.rbox(r, Vector3(0.012, 0.020, hb * 2.0 - 0.13), licht, q + Vector3(s * (hx + 0.016), 0.885, 0), 0.005))
		for zz in [-1, 1]:
			P4.off(M.rbox(r, Vector3(0.012, 0.46, 0.016), licht, q + Vector3(s * (hx + 0.013 + v), 0.62, zz * (hb + 0.021 + v)), 0.005))
	# Pfeile in Laufrichtung: am Ausgang nach unten heraus, am Eingang nach oben hinein
	for z in [0.0] if schmal else [-hb - 0.12 - (hz - 0.19 - hb) * 0.5, hb + 0.12 + (hz - 0.19 - hb) * 0.5]:
		for k in 3:
			var y := 0.34 + k * 0.17
			var d := -0.045 * s
			P4.off(M.tube(r, [o + Vector3(s * (hx + 0.014), y - d, z - 0.050), o + Vector3(s * (hx + 0.014), y + d, z), o + Vector3(s * (hx + 0.014), y - d, z + 0.050)], 0.011, licht, 0.02))
	# Schild über den Toren und Arbeitsleuchte
	M.rbox(r, Vector3(0.03, 0.20, 0.78), schwarz, o + Vector3(s * (hx - 0.036), 1.125, 0), 0.02)
	for z in [-1, 1]:
		P4.off(M.rbox(r, Vector3(0.02, 0.10, 0.20), M.emissive(Color(1.0, 0.95, 0.85), 1.6), o + Vector3(s * (hx - 0.032), 1.125, z * 0.60), 0.012))
	var l := Label3D.new()
	l.text = "AUSGANG" if s > 0.0 else "EINGANG"
	l.font = load("res://assets/fonts/Michroma-Regular.ttf")
	l.font_size = 64
	l.pixel_size = 0.00165
	l.modulate = (AUS_F if s > 0.0 else EIN_F).lightened(0.25)
	l.outline_size = 0
	l.shaded = false
	l.double_sided = false
	l.position = o + Vector3(s * (hx - 0.017), 1.125, 0)
	l.rotation.y = PI * 0.5 * s
	r.add_child(l)


## ein Container auf Höhe y; e = Ebene (0 = Boden). Eingang hinten (-X), Ausgang vorne (+X)
static func _container(r: Node3D, p: Dictionary, y: float, e: int, schmal: bool) -> void:
	var g := MASS_SCHMAL if schmal else MASS
	var c: Color = Data.CONT_COL[e % Data.CONT_COL.size()]
	var lack := M.paint(c, 0.42)
	var dunkel := P4.dk()
	var rahmen := M.paint(c.lerp(Color(0.05, 0.05, 0.06), 0.35), 0.4)
	var o := Vector3(0, y, 0)
	var hx := g.x * 0.5
	var hz := g.y * 0.5
	# Bodenrahmen, Dachrahmen und Dach
	if schmal:
		P4.sl(r, g.x - 0.06, 0.13, g.y - 0.06, dunkel, o + Vector3(0, 0.075, 0), 0.03, 0.02)
	else:
		M.add(r, G.cached("cont_boden", func(): return G.platte(Vector3(g.x - 0.06, 0.13, g.y - 0.06), 0.03, 0.02, g.x * 0.5 - 0.03 - 2.0 + BAND, 0.505, 0.0, true)), dunkel, o + Vector3(0, 0.075, 0))
	P4.sl(r, g.x - 0.10, 0.05, g.y - 0.10, rahmen, o + Vector3(0, LH - 0.045, 0), 0.03, 0.02)
	var rippen := 7 if schmal else 10
	for k in rippen:
		M.rbox(r, Vector3(0.10, 0.03, g.y - 0.28), rahmen, o + Vector3((k - (rippen - 1) * 0.5) * 0.38, LH - 0.018, 0), 0.012)
	# Pfeil auf dem Dach vom Eingang zum Ausgang
	var weiss := M.paint(Color(0.86, 0.86, 0.83), 0.5)
	for k in 3:
		var x := -0.38 + k * 0.38
		for z in [-1, 1]:
			M.rbox(r, Vector3(0.40, 0.012, 0.10), weiss, o + Vector3(x, LH + 0.002, z * 0.125), 0.005, Vector3(0, z * 0.75, 0))
	for z in [-1, 1]:
		M.rbox(r, Vector3(g.x - 0.22, 0.11, 0.10), rahmen, o + Vector3(0, LH - 0.075, z * (hz - 0.055)), 0.022)
		M.rbox(r, Vector3(g.x - 0.22, 0.10, 0.08), rahmen, o + Vector3(0, 0.075, z * (hz - 0.045)), 0.02)
	for x in [-1, 1]:
		M.rbox(r, Vector3(0.10, 0.11, g.y - 0.22), rahmen, o + Vector3(x * (hx - 0.055), LH - 0.075, 0), 0.022)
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
	# Längswände, unten ein Leuchtstreifen mit Pfeilen in Laufrichtung
	var y0 := 0.13
	var h := LH - 0.12 - y0
	for z in [-1, 1]:
		blech(r, g.x - 0.26, h, lack, o + Vector3(0, y0, z * (hz - 0.085)), 0.0 if z > 0 else PI)
		M.rbox(r, Vector3(1.05, 0.15, 0.03), dunkel, o + Vector3(0.62, 0.27, z * (hz - 0.022)), 0.02)
		for k in 5:
			var x := 0.24 + k * 0.19
			P4.off(M.tube(r, [o + Vector3(x - 0.035, 0.225, z * (hz - 0.004)), o + Vector3(x + 0.035, 0.27, z * (hz - 0.004)), o + Vector3(x - 0.035, 0.315, z * (hz - 0.004))], 0.010, M.emissive(EIN_F.lerp(AUS_F, k / 4.0), 1.8), 0.02))
	_tor(r, p, o, 1.0, lack, rahmen, g, schmal)
	_tor(r, p, o, -1.0, lack, rahmen, g, schmal)
	# Anzeige auf beiden Längsseiten: was liegt drin, wie voll ist es
	var ym := 0.80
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
	# Nummer der Ebene auf beiden Längsseiten
	for z in [-1, 1]:
		var l := Label3D.new()
		l.text = str(e + 1)
		l.font = load("res://assets/fonts/Michroma-Regular.ttf")
		l.font_size = 96
		l.pixel_size = 0.0040
		l.modulate = Color(0.95, 0.95, 0.93, 0.85)
		l.outline_size = 0
		l.shaded = true
		l.double_sided = false
		l.position = o + Vector3(z * 0.30, ym + 0.02, z * (hz - 0.030))
		l.rotation.y = 0.0 if z > 0 else PI
		r.add_child(l)


static func container(r: Node3D, p: Dictionary, form: String) -> void:
	p["bild"] = []
	p["saeule"] = []
	var schmal := form.begins_with("s")
	form = form.trim_prefix("s")
	for e in maxi(1, form.length()):
		var n := Node3D.new()
		if form.substr(e, 1) == "1":
			n.rotation.y = PI
		r.add_child(n)
		_container(n, p, e * Data.CONT_H, e, schmal)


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
## Eine Schachtwand: nach außen zeigt +Z, d = Abstand, w = halbe Breite. Auf Höhe der Anschlüsse (hoehen) sitzt eine
## geschlossene Haube mit Fenster, dazwischen ein Gitter; an den Höhen in frei dockt etwas an, dort bleibt sie offen.
static func _wand(r: Node3D, k: int, d: float, w: float, top: float, hoehen: Array, frei: Array, lack: Material, licht: Color, tier: int, pfeil: int) -> void:
	var f := Node3D.new()
	f.rotation.y = PI * 0.5 - k * PI * 0.5
	r.add_child(f)
	var dunkel := P4.dk()
	var ab := 0.07
	for i in hoehen.size():
		var y: float = hoehen[i]
		if y - ab > 0.10:
			_feld(f, d, w, ab, y - 0.02, dunkel, licht, tier, pfeil)
		ab = y + HAUBE
		if frei.any(func(h): return absf(h - y) < 0.05):
			continue
		# Haube: Rahmen im Lack der Stufe, dunkles Fenster, beleuchteter Pfeil
		var g := w * 2.0 + 0.10
		M.rbox(f, Vector3(g, 0.17, 0.075), lack, Vector3(0, y + HAUBE - 0.085, d), 0.03)
		M.rbox(f, Vector3(g, 0.15, 0.075), lack, Vector3(0, y + 0.06, d), 0.03)
		for x in [-1, 1]:
			M.rbox(f, Vector3(0.13, HAUBE - 0.10, 0.075), lack, Vector3(x * (w - 0.015), y + HAUBE * 0.5, d), 0.03)
			M.rbox(f, Vector3(0.17, 0.045, 0.03), dunkel, Vector3(x * (w - 0.13), y + (0.60 if x > 0 else 0.22), d + 0.012), 0.01, Vector3(0, 0, PI * 0.25))
		if pfeil == 0:
			# Seite ohne Anschluss: Blech mit Lüftungsschlitzen
			M.rbox(f, Vector3(w * 2.0 - 0.10, HAUBE - 0.26, 0.03), dunkel, Vector3(0, y + HAUBE * 0.5 - 0.01, d), 0.01)
			for j in 5:
				M.rbox(f, Vector3(w * 2.0 - 0.26, 0.022, 0.016), P4.black(), Vector3(0, y + 0.24 + j * 0.085, d + 0.016), 0.005)
		else:
			M.box(f, Vector3(w * 2.0 - 0.12, HAUBE - 0.28, 0.012), M.glass(Color(0.10, 0.13, 0.16), 0.42), Vector3(0, y + HAUBE * 0.5 - 0.01, d - 0.012))
			_pfeile(f, y + HAUBE * 0.5 - 0.01, d + 0.010, pfeil, licht, tier)
		for x in [-1, 1]:
			for v in [0.065, HAUBE - 0.085]:
				P4.cy(f, 0.016, 0.016, 0.012, P4.steel(), Vector3(x * (w - 0.015), y + v, d + 0.040), P4.X90)
	if top - ab > 0.12:
		_feld(f, d, w, ab, top - 0.08, dunkel, licht, tier, pfeil)


const HAUBE := 0.86


static func _pfeile(f: Node3D, y: float, d: float, pfeil: int, licht: Color, tier: int) -> void:
	for j in maxi(1, tier):
		var yy := y + (j - (maxi(1, tier) - 1) * 0.5) * 0.11
		var q := 0.05 * pfeil
		P4.off(M.tube(f, [Vector3(-0.09, yy - q, d), Vector3(0, yy + q, d), Vector3(0.09, yy - q, d)], 0.013, M.emissive(licht, 2.0), 0.02))


## Gitterfeld zwischen zwei Hauben
static func _feld(f: Node3D, d: float, w: float, a: float, b: float, dunkel: Material, licht: Color, tier: int, pfeil: int) -> void:
	var n := maxi(1, int(round((b - a) / 0.62)))
	var st := (b - a) / n
	for i in n:
		var ya := a + i * st
		var x := w if i % 2 == 1 else -w
		M.tube(f, [Vector3(x, ya + 0.02, d), Vector3(-x, ya + st - 0.02, d)], 0.014, P4.steel())
		if pfeil == 0:
			M.tube(f, [Vector3(-x, ya + 0.02, d), Vector3(x, ya + st - 0.02, d)], 0.014, P4.steel())
		elif st > 0.35:
			_pfeile(f, ya + st * 0.5, d + 0.028, pfeil, licht, tier)
		if i > 0:
			M.rbox(f, Vector3(w * 2.0 + 0.04, 0.05, 0.045), dunkel, Vector3(0, ya, d), 0.014)


## Faltenbalg zwischen Vertikalband und Containeröffnung: fünf Falten aus Gummi, außen +X
static func _balg(r: Node3D, y: float) -> void:
	var g := M.rubber(Color(0.17, 0.145, 0.125))
	for k in 5:
		var x := 0.462 + k * 0.040
		var b := 0.395 + 0.022 * k - 0.018 * (k % 2)          # weitet sich auf die Breite der Öffnung
		var h := 0.375 - 0.018 * (k % 2)
		for z in [-1, 1]:
			M.rbox(r, Vector3(0.040, h * 2.0, 0.045), g, Vector3(x, y + 0.43, z * b), 0.012)
		for v in [-1, 1]:
			M.rbox(r, Vector3(0.040, 0.045, b * 2.0 + 0.04), g, Vector3(x, y + 0.43 + v * h, 0), 0.012)


## form: Laufrichtung, dann je Anschluss „Seite,Höhe,Art,Container“ (vertical.gd, lage)
static func vertikal(r: Node3D, p: Dictionary, form: String, tier: int, lift := false) -> void:
	var teile := form.split(";", false)
	if teile.size() < 3:
		teile = PackedStringArray(["u", "2,0.00,e,0", "0,%.2f,a,1" % Data.CONT_H])
	var auf := teile[0] == "u"
	var docks := []                 # [Seite, Höhe, legt hinein?, Container?]
	var oben := 0.0
	var seiten := {0: [], 1: [], 2: [], 3: []}
	for i in range(1, teile.size()):
		var f := teile[i].split(",")
		docks.append([int(f[0]), float(f[1]), f[2] == "a", f[3] == "1"])
		oben = maxf(oben, float(f[1]))
		seiten[int(f[0])].append(float(f[1]))
	var hoehen := []
	for q in docks:
		if not hoehen.any(func(h): return absf(h - q[1]) < 0.05):
			hoehen.append(q[1])
	hoehen.sort()
	var top := oben + HAUBE + 0.03
	var lack := P4.yel() if tier == 0 else M.paint(P4.TIER_PAINT[tier], 0.38)
	var licht: Color = P4.ORANGE if tier == 0 else Data.BELT_COL[tier]
	if lift:
		# Förderlift: Petrol und Türkis, mit Rahmen an der Decke
		lack = M.paint(Color(0.03, 0.27, 0.32), 0.38)
		licht = Color(0.25, 0.95, 1.0)
		if oben > 0.5:
			P4.sl(r, 0.98, 0.05, 0.99, P4.dk(), Vector3(0, oben + 0.02, 0), 0.05, 0.015)
	var dunkel := P4.dk()
	var hell := P4.hull()
	P4.sl(r, 0.96, 0.07, 0.98, dunkel, Vector3(0, 0.035, 0), 0.06, 0.02)
	# vier Säulen
	for x in [-1, 1]:
		for z in [-1, 1]:
			M.rbox(r, Vector3(0.075, top - 0.05, 0.075), hell, Vector3(x * 0.335, top * 0.5, z * 0.445), 0.018)
			M.rbox(r, Vector3(0.10, 0.10, 0.10), lack, Vector3(x * 0.335, 0.12, z * 0.445), 0.02)
			P4.off(M.rbox(r, Vector3(0.012, top - 0.34, 0.012), M.emissive(licht, 1.7), Vector3(x * 0.335, top * 0.5, z * 0.487), 0.004))
	# Schachtwände
	for k in 4:
		var quer: bool = k % 2 == 0
		_wand(r, k, 0.352 if quer else 0.452, 0.38 if quer else 0.29, top, hoehen, seiten[k], lack, licht, tier, 0 if quer else (1 if auf else -1))
	# Laufschienen mit Kette
	for z in [-1, 1]:
		if not seiten[1 if z > 0 else 3].is_empty():
			continue
		for x in [-0.075, 0.075]:
			M.tube(r, [Vector3(x, 0.10, z * 0.405), Vector3(x, top - 0.12, z * 0.405)], 0.014, P4.steel())
		M.rbox(r, Vector3(0.05, top - 0.30, 0.022), P4.black(), Vector3(0, top * 0.5, z * 0.412), 0.006)
	# Kopf mit Antrieb
	P4.sl(r, 0.82, 0.17, 1.0, lack, Vector3(0, top - 0.03, 0), 0.09, 0.05)
	P4.sl(r, 0.60, 0.03, 0.74, dunkel, Vector3(0, top + 0.06, 0), 0.06, 0.012)
	P4.cy(r, 0.10, 0.10, 0.30, hell, Vector3(-0.10, top + 0.155, 0.12), P4.X90)
	P4.cy(r, 0.075, 0.075, 0.05, dunkel, Vector3(-0.10, top + 0.155, 0.295), P4.X90)
	for k in 5:
		M.ring(r, 0.103, 0.008, dunkel, Vector3(-0.10, top + 0.155, 0.01 + k * 0.05), P4.X90)
	M.rbox(r, Vector3(0.20, 0.13, 0.22), dunkel, Vector3(-0.10, top + 0.13, -0.16), 0.03)
	P4.off(P4.cy(r, 0.022, 0.026, 0.05, M.emissive(licht, 2.6), Vector3(0.26, top + 0.10, -0.30)))
	# Anschlüsse: Bandstück, am Container dazu Andockkopf mit Faltenbalg
	for q in docks:
		var y: float = q[1]
		var n := Node3D.new()
		n.rotation.y = -int(q[0]) * PI * 0.5
		r.add_child(n)
		P4.belt_piece(n, Vector3(0.27, y, 0), 0.46 if q[3] else 0.46, tier)
		var bp := n.get_child(-1) as Node3D
		if not q[2]:
			bp.rotation.y = PI
		if q[3]:
			bp.scale.z = 0.80
		if y > 0.12:
			# Konsole unter dem Bandstück
			M.rbox(n, Vector3(0.36, 0.06, 0.90), dunkel, Vector3(0.30, y - 0.015, 0), 0.02)
			for z in [-1, 1]:
				M.tube(n, [Vector3(0.46, y - 0.03, z * 0.34), Vector3(0.33, y - 0.24, z * 0.41)], 0.016, P4.steel())
		if not q[3]:
			continue
		var fl := M.emissive(EIN_F if q[2] else AUS_F, 2.2)
		# Andockrahmen: Lichtlinie in der Farbe der Öffnung
		for z in [-1, 1]:
			M.rbox(n, Vector3(0.10, HAUBE, 0.09), lack, Vector3(0.405, y + HAUBE * 0.5, z * 0.455), 0.028)
			P4.off(M.rbox(n, Vector3(0.018, 0.50, 0.012), fl, Vector3(0.405, y + HAUBE * 0.5, z * 0.503), 0.004))
		M.rbox(n, Vector3(0.12, 0.10, 1.00), lack, Vector3(0.405, y + HAUBE - 0.03, 0), 0.032)
		P4.off(M.rbox(n, Vector3(0.03, 0.012, 0.62), fl, Vector3(0.405, y + HAUBE + 0.022, 0), 0.005))
		_balg(n, y)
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

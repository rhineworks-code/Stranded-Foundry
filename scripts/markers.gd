extends RefCounted
## Kartenmarker: Daten, Symbole und Zeichnen. Ein Marker ist ein Dictionary
## {id, x, y, name, note, icon, col, by}. Gemeinsame Marker liegen in world.markers und laufen über den Server,
## eigene in world.my_markers – die sieht nur der Spieler selbst.

const ICONS := ["Fahne", "Rohstoff", "Basis", "Gefahr", "Wichtig", "Höhle"]
const COLORS := [Color(1.0, 0.72, 0.18), Color(0.30, 0.78, 1.0), Color(0.42, 0.90, 0.42), Color(1.0, 0.36, 0.30), Color(0.80, 0.52, 1.0), Color(0.94, 0.94, 0.92)]
const NAME_MAX := 40
const NOTE_MAX := 200


## Marker aus beliebigen Daten (Spielstand, Netz, alte Version) säubern
static func clean(m: Dictionary) -> Dictionary:
	return {"id": int(m.get("id", 0)), "x": int(m.get("x", 0)), "y": int(m.get("y", 0)), "name": str(m.get("name", "Marker")).left(NAME_MAX), "note": str(m.get("note", "")).left(NOTE_MAX),
		"icon": clampi(int(m.get("icon", 0)), 0, ICONS.size() - 1), "col": clampi(int(m.get("col", 0)), 0, COLORS.size() - 1), "by": str(m.get("by", "")).left(24)}


static func clean_all(a) -> Array:
	var out := []
	if typeof(a) != TYPE_ARRAY:
		return out
	var top := 0
	for m in a:
		if typeof(m) == TYPE_DICTIONARY and out.size() < 500:
			out.append(clean(m))
			top = maxi(top, int(out[-1]["id"]))
	for m in out:
		if int(m["id"]) <= 0:
			top += 1
			m["id"] = top
	return out


static func next_id(a: Array) -> int:
	var n := 0
	for m in a:
		n = maxi(n, int(m["id"]))
	return n + 1


static func color(m: Dictionary) -> Color:
	return COLORS[int(m["col"])]


# ---------------------------------------------------------------- Zeichnen
## Stecknadel mit Symbol; p ist die Spitze
static func draw_pin(c: CanvasItem, p: Vector2, m: Dictionary, s := 1.0, shared := false, hot := false) -> void:
	var col := color(m)
	var r := 12.0 * s
	var q := p - Vector2(0, 21.0 * s)
	var edge := Color(0.05, 0.05, 0.06, 0.95)
	c.draw_set_transform(p, 0.0, Vector2(1.0, 0.4))
	c.draw_circle(Vector2.ZERO, 6.0 * s, Color(0, 0, 0, 0.35))
	c.draw_set_transform(Vector2.ZERO)
	for e in [[2.0 * s, edge], [0.0, Color.WHITE if hot else col]]:
		var g: float = e[0]
		c.draw_colored_polygon(PackedVector2Array([q + Vector2(-(r + g) * 0.80, (r + g) * 0.55), p + Vector2(0, g * 1.2), q + Vector2((r + g) * 0.80, (r + g) * 0.55)]), e[1])
		c.draw_circle(q, r + g, e[1], true, -1.0, true)
	c.draw_circle(q, r * 0.80, Color(0.08, 0.085, 0.10), true, -1.0, true)
	draw_icon(c, q, int(m["icon"]), r * 0.56, col)
	if shared:
		# zwei Köpfe: Marker für alle
		var b := q + Vector2(r * 0.92, -r * 0.80)
		c.draw_circle(b, 5.4 * s, edge, true, -1.0, true)
		for x in [-1.8, 1.8]:
			c.draw_circle(b + Vector2(x, -1.0) * s, 1.5 * s, Color.WHITE, true, -1.0, true)
			c.draw_arc(b + Vector2(x, 3.0) * s, 1.9 * s, PI, TAU, 8, Color.WHITE, 1.4 * s, true)


static func draw_icon(c: CanvasItem, q: Vector2, icon: int, r: float, col: Color) -> void:
	var w := maxf(1.2, r * 0.26)
	match icon:
		0:      # Fahne
			c.draw_line(q + Vector2(-0.55, -0.95) * r, q + Vector2(-0.55, 1.0) * r, col, w, true)
			c.draw_colored_polygon(PackedVector2Array([q + Vector2(-0.5, -0.95) * r, q + Vector2(0.85, -0.42) * r, q + Vector2(-0.5, 0.15) * r]), col)
		1:      # Rohstoff: Kristall
			c.draw_colored_polygon(PackedVector2Array([q + Vector2(0, -1.0) * r, q + Vector2(0.75, -0.25) * r, q + Vector2(0, 1.0) * r, q + Vector2(-0.75, -0.25) * r]), col)
			c.draw_line(q + Vector2(-0.75, -0.25) * r, q + Vector2(0.75, -0.25) * r, Color(0.08, 0.085, 0.10), w * 0.6, true)
			c.draw_line(q + Vector2(0, -0.25) * r, q + Vector2(0, 1.0) * r, Color(0.08, 0.085, 0.10), w * 0.6, true)
		2:      # Basis: Haus
			c.draw_colored_polygon(PackedVector2Array([q + Vector2(0, -0.95) * r, q + Vector2(1.0, -0.05) * r, q + Vector2(-1.0, -0.05) * r]), col)
			c.draw_rect(Rect2(q + Vector2(-0.68, -0.05) * r, Vector2(1.36, 0.95) * r), col)
			c.draw_rect(Rect2(q + Vector2(-0.2, 0.30) * r, Vector2(0.4, 0.60) * r), Color(0.08, 0.085, 0.10))
		3:      # Gefahr
			c.draw_colored_polygon(PackedVector2Array([q + Vector2(0, -1.0) * r, q + Vector2(1.0, 0.80) * r, q + Vector2(-1.0, 0.80) * r]), col)
			c.draw_line(q + Vector2(0, -0.38) * r, q + Vector2(0, 0.24) * r, Color(0.08, 0.085, 0.10), w, true)
			c.draw_circle(q + Vector2(0, 0.54) * r, w * 0.55, Color(0.08, 0.085, 0.10))
		4:      # Stern
			var pts := PackedVector2Array()
			for i in 10:
				pts.append(q + Vector2.from_angle(-PI * 0.5 + i * TAU / 10.0) * r * (1.05 if i % 2 == 0 else 0.45))
			c.draw_colored_polygon(pts, col)
		_:      # Höhle
			var pts := PackedVector2Array([q + Vector2(-1.0, 0.85) * r])
			for i in 13:
				pts.append(q + Vector2(0, 0.10) * r + Vector2.from_angle(PI + i * PI / 12.0) * r * Vector2(1.0, 0.98))
			pts.append(q + Vector2(1.0, 0.85) * r)
			c.draw_colored_polygon(pts, col)
			var hole := PackedVector2Array([q + Vector2(-0.48, 0.85) * r])
			for i in 9:
				hole.append(q + Vector2(0, 0.30) * r + Vector2.from_angle(PI + i * PI / 8.0) * r * 0.48)
			hole.append(q + Vector2(0.48, 0.85) * r)
			c.draw_colored_polygon(hole, Color(0.08, 0.085, 0.10))

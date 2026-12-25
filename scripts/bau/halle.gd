extends RefCounted
## Stellt eine ganze Halle aus Einzelteilen zusammen (Rechteck aus 4x4-Feldern).

const Teile := preload("res://scripts/bau/teile.gd")
const L := 4


## o: Ecke in Kacheln, n: Felder in x und y, z: Bodenhöhe, r: Seite mit dem großen Tor (0 Norden … 3 Westen)
static func bauen(art: String, o: Vector2i, n: Vector2i, z: float, r: int, m: String, c: int, dach_m := "blech") -> Array:
	var out := []
	for y in n.y:
		for x in n.x:
			out.append(_t("fl4", "beton", 0, o + Vector2i(x, y) * L, z, 0, {"b": true}))
	if art == "halle_offen":
		_offen(out, o, n, z, m, c)
		return out
	var hoch := 2 if maxi(n.x, n.y) >= 3 else 1
	var top := z + hoch * Teile.STOCK
	# ---- Wände: [Seite, Zahl der Felder]
	for s in 4:
		var k: int = n.x if s % 2 == 0 else n.y
		for i in k:
			var p := o + (Vector2i(i * L, 0) if s == 0 else Vector2i(n.x * L, i * L) if s == 1 else Vector2i(i * L, n.y * L) if s == 2 else Vector2i(0, i * L))
			var mitte: bool = i == k / 2
			var ecke := i == 0 or i == k - 1
			if s == r and mitte:
				if hoch == 2:
					out.append(_t("to2", m, c, p, z, s))
					continue
				out.append(_t("to", m, c, p, z, s))
				continue
			if s == (r + 2) % 4 and mitte or (s == r and i == k / 2 - 1 and k > 2):
				out.append(_t("tu", m, c, p, z, s))
			else:
				out.append(_t("wa4" if ecke or i % 2 == 0 else "fe3", m, c, p, z, s))
			if hoch == 2:
				out.append(_t("fe2" if not ecke or k < 3 else "wa4", m, c, p, z + Teile.STOCK, s))
	# ---- Dach
	if art == "halle_flach":
		for y in n.y:
			for x in n.x:
				var licht: bool = x % 3 == 1 and y % 3 == 1 and n.x > 2 and n.y > 2
				out.append(_t("dg0" if licht else "da0", "stahl" if licht else dach_m, 0 if licht else c, o + Vector2i(x, y) * L, top, 0))
	else:
		_sattel(out, o, n, top, m, c, dach_m)
	# ---- Lampen unter dem Dach, versetzt zu den Oberlichtern
	for y in n.y:
		for x in n.x:
			if (x + y) % 2 == 0 and not (art == "halle_flach" and x % 3 == 1 and y % 3 == 1 and n.x > 2 and n.y > 2):
				var u := top - 0.36
				if art == "halle_sattel":
					var quer: int = mini(x, n.x - 1 - x) if n.x <= n.y else mini(y, n.y - 1 - y)
					u += quer * 1.0
				out.append(_t("ld", "", 0, o + Vector2i(x, y) * L + Vector2i(1, 1), u, 0))
	return out


static func _sattel(out: Array, o: Vector2i, n: Vector2i, top: float, m: String, c: int, dach_m: String) -> void:
	# der First läuft entlang der langen Seite; quer = Felder über die kurze Seite
	var laengs_y := n.x <= n.y
	var quer := n.x if laengs_y else n.y
	var lang := n.y if laengs_y else n.x
	for q in quer:
		var k := mini(q, quer - 1 - q)
		var mitte := quer % 2 == 1 and q == quer / 2
		for i in lang:
			var p := o + (Vector2i(q, i) if laengs_y else Vector2i(i, q)) * L
			if mitte:
				out.append(_t("dg0", "stahl", 0, p, top + k, 0))
				continue
			# steigt zur Mitte hin
			var hin: int = (1 if q < quer / 2 else 3) if laengs_y else (2 if q < quer / 2 else 0)
			var first: bool = quer > 3 and k == (quer - 1) / 2 and quer % 2 == 0
			out.append(_t("dg1" if first and i % 2 == 1 else "ds1", "stahl" if first and i % 2 == 1 else dach_m, 0 if first and i % 2 == 1 else c, p, top + k, hin))
		# Giebelseiten
		for e in 2:
			var s: int = (0 if e == 0 else 2) if laengs_y else (3 if e == 0 else 1)
			var p: Vector2i
			if laengs_y:
				p = o + Vector2i(q * L, 0 if e == 0 else n.y * L)
			else:
				p = o + Vector2i(0 if e == 0 else n.x * L, q * L)
			for h in k:
				out.append(_t("wa4h", m, c, p, top + h, s))
			if not mitte:
				# im Teil steigt der Giebel nach rechts; rechts ist je nach Seite eine andere Himmelsrichtung
				var zunehmend := q < quer / 2                  # Höhe wächst mit der Koordinate
				var rechts_plus := s in [0, 1]
				var t := _t("ws1", m, c, p, top + k, s)
				if zunehmend != rechts_plus:
					t["s"] = 1
				out.append(t)


static func _offen(out: Array, o: Vector2i, n: Vector2i, z: float, m: String, c: int) -> void:
	var top := z + 2.0 * Teile.STOCK
	for y in n.y + 1:
		for x in n.x + 1:
			if x > 0 and x < n.x and y > 0 and y < n.y:
				continue
			var p := o + Vector2i(x, y) * L - Vector2i(1 if x == n.x else 0, 1 if y == n.y else 0)
			for h in 2:
				out.append(_t("sm", "stahl", 0, p, z + h * Teile.STOCK, 0))
	for x in n.x:
		out.append(_t("tg", "stahl", 0, o + Vector2i(x * L, 0), top - 0.62, 0))
		out.append(_t("tg", "stahl", 0, o + Vector2i(x * L, n.y * L), top - 0.62, 2))
	for y in n.y:
		out.append(_t("tg", "stahl", 0, o + Vector2i(0, y * L), top - 0.62, 3))
		out.append(_t("tg", "stahl", 0, o + Vector2i(n.x * L, y * L), top - 0.62, 1))
	for y in n.y:
		for x in n.x:
			out.append(_t("da0", m, c, o + Vector2i(x, y) * L, top, 0))
			if (x + y) % 2 == 0:
				out.append(_t("ld", "", 0, o + Vector2i(x, y) * L + Vector2i(1, 1), top - 0.36, 0))


static func _t(k: String, m: String, c: int, p: Vector2i, z: float, r: int, mehr := {}) -> Dictionary:
	var d := {"k": k, "m": m, "c": c, "x": p.x, "y": p.y, "z": z, "r": r}
	d.merge(mehr)
	return d

extends Node3D
## Ansicht des Fernverkehrs: Fahrbalken der Magnetbahn, Züge, LKW und Drohnen.

const P6 := preload("res://scripts/view3d/pack6.gd")
const M := preload("res://scripts/view3d/mat.gd")
const SF := preload("res://scripts/view3d/scifi.gd")
const Fern := preload("res://scripts/fern/fern.gd")
const Gleis := preload("res://scripts/fern/gleis.gd")
const T := 32

var view = null
var world = null
var main = null
var _rev := -1
var _bahn: Array = []             # Netze der Fahrbalken
var _fz := {}                     # Nummer -> {"art", "teile": [...], …}


func setup(v, w, m) -> void:
	view = v
	world = w
	main = m


func on_new_world() -> void:
	_rev = -1
	for id in _fz:
		_weg(_fz[id])
	_fz = {}


func _weg(e: Dictionary) -> void:
	for p in e["teile"]:
		p["root"].queue_free()


func update(dt: float, night: float) -> void:
	if world.fern == null:
		return
	if _rev != world.rail_rev:
		_rev = world.rail_rev
		_balken_bauen()
	var da := {}
	for f in world.fern.fz:
		da[f["id"]] = true
		var n: int = 1 + int(f["wagen"]) if f["art"] == "zug" else 1
		var e: Dictionary = _fz.get(f["id"], {})
		if e.is_empty() or e["teile"].size() != n:
			if not e.is_empty():
				_weg(e)
			e = {"teile": [], "r": float(f.get("r", 0.0)), "farbe": ""}
			for k in n:
				var p := P6.fahrzeug("lkw" if f["art"] == "lkw" else "drohne" if f["art"] == "drohne" else ("lok" if k == 0 else "wagen"))
				add_child(p["root"])
				e["teile"].append(p)
			_fz[f["id"]] = e
		_laden(f, e)
		match f["art"]:
			"zug": _zug(f, e, night)
			"lkw": _lkw(f, e, dt, night)
			"drohne": _drohne(f, e, dt)
	for id in _fz.keys():
		if not da.has(id):
			_weg(_fz[id])
			_fz.erase(id)


## Farbe und Bild der Container nach der Ladung
func _laden(f: Dictionary, e: Dictionary) -> void:
	var best := ""
	for k in f["cargo"]:
		if best == "" or int(f["cargo"][k]) > int(f["cargo"][best]):
			best = k
	if best == e.get("ware", "-"):
		return
	e["ware"] = best
	for p in e["teile"]:
		if p.has("lack"):
			var c: Color = Data.items[best]["color"] if best != "" and Data.items.has(best) else Color(0.45, 0.47, 0.50)
			p["lack"].albedo_color = M.realistic(Color.from_hsv(c.h, minf(c.s, 0.85), clampf(c.v, 0.25, 0.85)))
		for s in p.get("bild", []):
			s.texture = Gfx.icon(best) if best != "" else null
			s.visible = best != ""
		if p.has("kiste"):
			p["kiste"].visible = best != ""


func _zug(f: Dictionary, e: Dictionary, night: float) -> void:
	var d := 0.0
	for k in e["teile"].size():
		var p: Dictionary = e["teile"][k]
		var l: float = Fern.LOK if k == 0 else Fern.WAGEN
		var a: Array = world.fern.zug_punkt(f, d + l * 0.22)
		var b: Array = world.fern.zug_punkt(f, d + l * 0.78)
		d += l
		var r: Node3D = p["root"]
		r.visible = a.size() == 2 and b.size() == 2 and f["z"] != "kaputt"
		if not r.visible:
			continue
		var x: Vector3 = a[0] - b[0]
		if x.length() < 0.05:
			x = a[1]
		x = x.normalized()
		var z := x.cross(Vector3.UP).normalized()
		# in Kurven legt sich der Zug leicht hinein
		var neig: float = (a[1] as Vector3).cross(b[1]).y * -0.35 * clampf(float(f["v"]) / 8.0, 0.0, 1.0)
		var bs := Basis(x, z.cross(x), z)
		r.transform = Transform3D(bs * Basis(Vector3.RIGHT, neig), (a[0] + b[0]) * 0.5 + Vector3(0, 0.10 + 0.012 * sin(Time.get_ticks_msec() * 0.003 + k), 0))
		if k == 0:
			p["lamp"].emission_energy_multiplier = 1.2 + 3.0 * night
			p["light"].light_energy = 1.6 * night


func _lkw(f: Dictionary, e: Dictionary, dt: float, night: float) -> void:
	var p: Dictionary = e["teile"][0]
	var q: Vector2 = f["p"]
	var v: float = float(f["v"]) if f["z"] == "faehrt" else 0.0
	# rechts fahren, an den Haltepunkten zur Mitte
	var s := float(f.get("s", 0.0))
	var rest: float = Fern.weg_laenge(f.get("w", [])) - s if f["z"] == "faehrt" else 0.0
	var seit := 0.6 * clampf(minf(s, rest) / 4.0, 0.0, 1.0)
	e["r"] = rotate_toward(float(e["r"]), float(f["r"]), dt * (3.0 if v > 0.5 else 2.2))
	var dir := Vector2.from_angle(e["r"])
	q += Vector2(-dir.y, dir.x) * seit
	var pos: Vector2 = e.get("p", q)
	pos = q if pos.distance_to(q) > 3.0 else pos.lerp(q, minf(1.0, dt * 12.0))
	e["p"] = pos
	var h := func(o: Vector2) -> float: return world.height_at(pos + o)
	var vo := dir * 1.1
	var se := Vector2(-dir.y, dir.x) * 0.55
	var hv: float = (h.call(vo + se) + h.call(vo - se)) * 0.5
	var hh: float = (h.call(-vo + se) + h.call(-vo - se)) * 0.5
	var hr: float = (h.call(vo + se) + h.call(-vo + se)) * 0.5
	var hl: float = (h.call(vo - se) + h.call(-vo - se)) * 0.5
	var y: float = maxf((hv + hh) * 0.5, h.call(Vector2.ZERO) - 0.05)
	e["y"] = lerpf(float(e.get("y", y)), y, minf(1.0, dt * 10.0))
	var x := Vector3(dir.x * 2.2, hv - hh, dir.y * 2.2).normalized()
	var z := Vector3(-dir.y * 1.1, hr - hl, dir.x * 1.1).normalized()
	var o := z.cross(x).normalized()
	p["root"].transform = Transform3D(Basis(x, o, x.cross(o)), Vector3(pos.x, float(e["y"]), pos.y))
	for w in p["rad"]:
		w.rotation.z -= v * dt / 0.34
	p["lamp"].emission_energy_multiplier = 1.0 + 3.0 * night
	p["light"].light_energy = 1.5 * night
	p["rund"].emission_energy_multiplier = 3.0 * maxf(0.0, sin(Time.get_ticks_msec() * 0.009 + float(f["id"]))) if v > 0.2 else 0.0


func _drohne(f: Dictionary, e: Dictionary, dt: float) -> void:
	var p: Dictionary = e["teile"][0]
	var q: Vector2 = f["p"]
	var h := float(f.get("h", 0.0))
	var k := 1.5 if Data.big else 1.0
	var g: float = world.height_at(q)
	e["g"] = lerpf(float(e.get("g", g)), g, minf(1.0, dt * 2.0))
	var y: float = maxf(float(e["g"]), g - 2.0) + P6.HAFEN_H * k + 0.02 + h
	var v := float(f["v"])
	e["r"] = rotate_toward(float(e["r"]), float(f["r"]), dt * 2.0)
	e["n"] = lerpf(float(e.get("n", 0.0)), clampf((v - float(e.get("v", v))) / maxf(dt, 0.001) * 0.05 + v * 0.012, -0.35, 0.35), minf(1.0, dt * 4.0))
	e["v"] = v
	e["dreh"] = move_toward(float(e.get("dreh", 0.0)), 1.0 if f["z"] == "faehrt" or h > 0.05 else 0.0, dt * 0.7)
	var t := Time.get_ticks_msec() * 0.001 + float(f["id"])
	var schweb: float = clampf(h / 3.0, 0.0, 1.0)
	p["root"].transform = Transform3D(Basis(Vector3.UP, -float(e["r"])) * Basis(Vector3.BACK, -float(e["n"])), Vector3(q.x + sin(t * 0.9) * 0.08 * schweb, y + sin(t * 1.7) * 0.07 * schweb, q.y))
	for i in p["rotor"].size():
		p["rotor"][i].rotation.y += dt * 42.0 * float(e["dreh"]) * (1.0 if i % 3 == 0 else -1.0)
	p["blink"].emission_energy_multiplier = 5.0 if fposmod(t, 1.2) < 0.12 else 0.3


# ---------------------------------------------------------------- Fahrbalken
func _balken_bauen() -> void:
	for n in _bahn:
		n.queue_free()
	_bahn = []
	var g = world.fern.gleis
	for a in world.rails:
		var l: Array = a.mates()
		for b in l:
			_stueck([g.strecke(a, b)["p"]], a.pos.x < b.pos.x or (a.pos.x == b.pos.x and a.pos.y < b.pos.y), g.strecke(b, a)["p"])
		if a.station():
			if l.size() == 1:
				_stueck([g.durch(l[0], a, l[0])["p"]], false, PackedVector3Array())
			elif l.size() == 2:
				_stueck([g.durch(l[0], a, l[1])["p"], g.durch(l[1], a, l[0])["p"]], false, PackedVector3Array())
			else:
				var ax := Vector3(a.dir_vec().x, 0, a.dir_vec().y)
				var k: Vector3 = g.knoten(a)
				var r := Gleis.rechts(ax) * Gleis.SPUR
				_stueck([PackedVector3Array([k - ax * Gleis.halb(a) + r, k + ax * Gleis.halb(a) + r]), PackedVector3Array([k - ax * Gleis.halb(a) - r, k + ax * Gleis.halb(a) - r])], false, PackedVector3Array())
		elif l.size() > 2:
			var s := []
			for x in l:
				for y in l:
					if x != y:
						s.append(g.durch(x, a, y)["p"])
			_stueck(s, false, PackedVector3Array())


## Fahrbalken entlang der Punktlisten; quer: Verbindungsstege hinüber zur Gegenspur
func _stueck(listen: Array, quer: bool, gegen: PackedVector3Array) -> void:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var ix := PackedInt32Array()
	var lv := PackedVector3Array()
	var ln := PackedVector3Array()
	var li := PackedInt32Array()
	var b := P6.BALKEN_B * 0.5
	var h := P6.BALKEN_H
	var eck := [Vector2(-b, -0.05), Vector2(-b + 0.06, 0.0), Vector2(b - 0.06, 0.0), Vector2(b, -0.05), Vector2(b, -h * 0.55), Vector2(b * 0.45, -h), Vector2(-b * 0.45, -h), Vector2(-b, -h * 0.55)]
	for p: PackedVector3Array in listen:
		var m := p.size()
		if m < 2:
			continue
		for j in eck.size():
			var e0: Vector2 = eck[j]
			var e1: Vector2 = eck[(j + 1) % eck.size()]
			var nn := Vector2(-(e1.y - e0.y), e1.x - e0.x).normalized()
			var base := v.size()
			for i in m:
				var d := (p[mini(i + 1, m - 1)] - p[maxi(i - 1, 0)]).normalized()
				var r := Gleis.rechts(Vector3(d.x, 0, d.z).normalized())
				v.append(p[i] + r * e0.x + Vector3(0, e0.y, 0))
				v.append(p[i] + r * e1.x + Vector3(0, e1.y, 0))
				var no := (r * nn.x + Vector3(0, nn.y, 0)).normalized()
				n.append(no)
				n.append(no)
			for i in m - 1:
				var a := base + i * 2
				ix.append_array([a, a + 2, a + 1, a + 1, a + 2, a + 3])
		# Leuchtlinien an beiden Flanken
		for s in [-1.0, 1.0]:
			var base := lv.size()
			for i in m:
				var d := (p[mini(i + 1, m - 1)] - p[maxi(i - 1, 0)]).normalized()
				var r := Gleis.rechts(Vector3(d.x, 0, d.z).normalized())
				for yy in [-0.085, -0.115]:
					lv.append(p[i] + r * s * (b + 0.004) + Vector3(0, yy, 0))
					ln.append(r * s)
			for i in m - 1:
				var a := base + i * 2
				li.append_array([a, a + 1, a + 2, a + 2, a + 1, a + 3] if s < 0.0 else [a, a + 2, a + 1, a + 2, a + 3, a + 1])
	if v.is_empty():
		return
	if quer and gegen.size() > 1:
		var p: PackedVector3Array = listen[0]
		var m := p.size()
		var nz := int(m / 5)
		for z in range(1, nz):
			var i := int(float(z) * m / nz)
			var a := p[i]
			var c := gegen[clampi(gegen.size() - 1 - int(float(i) / (m - 1) * (gegen.size() - 1)), 0, gegen.size() - 1)]
			_steg(v, n, ix, a + Vector3(0, -h * 0.78, 0), c + Vector3(0, -h * 0.78, 0), 0.07, 0.05)
	_netz(v, n, ix, SF.hull(Color(0.66, 0.68, 0.71)), true)
	_netz(lv, ln, li, M.emissive(Color(0.2, 0.8, 1.0), 1.5), false)


func _steg(v: PackedVector3Array, n: PackedVector3Array, ix: PackedInt32Array, a: Vector3, b: Vector3, br: float, ho: float) -> void:
	var d := (b - a).normalized()
	var s := d.cross(Vector3.UP).normalized()
	for q in [[Vector3.UP, s, ho, br], [-Vector3.UP, -s, ho, br], [s, -Vector3.UP, br, ho], [-s, Vector3.UP, br, ho]]:
		var o: Vector3 = q[0] * q[2]
		var w: Vector3 = q[1] * q[3]
		var i := v.size()
		v.append_array([a + o - w, a + o + w, b + o + w, b + o - w])
		n.append_array([q[0], q[0], q[0], q[0]])
		ix.append_array([i, i + 1, i + 2, i, i + 2, i + 3])


func _netz(v: PackedVector3Array, n: PackedVector3Array, ix: PackedInt32Array, mat: Material, schatten: bool) -> void:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	var uv := PackedVector2Array()
	uv.resize(v.size())
	a[Mesh.ARRAY_TEX_UV] = uv
	var col := PackedColorArray()
	col.resize(v.size())
	col.fill(Color.WHITE)
	a[Mesh.ARRAY_COLOR] = col
	a[Mesh.ARRAY_INDEX] = ix
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	var mi := MeshInstance3D.new()
	mi.mesh = am
	mi.material_override = mat
	if not schatten:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_bahn.append(mi)

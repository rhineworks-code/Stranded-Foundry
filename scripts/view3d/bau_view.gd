extends Node3D
## Zeichnet die Hallenteile: je Chunk zusammengefasst nach Netz (MultiMesh), dazu Türen, Lampen, Schilder und Lüfter.
## In der Ansicht von oben werden Hallen aufgeschnitten, in denen die Figur steht oder auf die die Maus zeigt.

const Bauwerk := preload("res://scripts/bau/bauwerk.gd")
const Teile := preload("res://scripts/bau/teile.gd")
const BM := preload("res://scripts/view3d/bau_mesh.gd")
const M := preload("res://scripts/view3d/mat.gd")
const T := 32.0

var view = null
var world = null
var mat: ShaderMaterial
var gmat: ShaderMaterial
var chunks := {}                 # Chunk -> {"n": [Knoten], "tuer": [...], "licht": [...], "schild": [...], "rad": [...], "muster": {u: Muster}}
var modus := 0                   # Dächer: 0 automatisch, 1 immer offen, 2 immer geschlossen
var nur_zu := false              # Bauwerkzeug setzt gerade ein Dach: nichts aufschneiden
var maus_zu := false             # Bauwerkzeug setzt gerade eine Decke: unter der Maus nichts aufschneiden
var _k := [0.0, 0.0, 0.0]        # Stärke der Schnitte (Figur, Maus, überall)
var _r := [Rect2(), Rect2()]
var _h := [1e6, 1e6]
var _maus_t := 0.0
var _haus := {}                  # Kachel -> Rechteck der Halle (Zwischenspeicher)
var _haus_rev := -1
var _lichter: Array = []
var _licht_t := 0.0
var _graben := {}                # Chunks, deren Gelände ausgehoben ist
const SCHNITT := 0.85            # so hoch bleiben die Wände einer offenen Halle stehen


func setup(v, w) -> void:
	view = v
	world = w
	mat = _material("res://scripts/view3d/bau.gdshader")
	gmat = _material("res://scripts/view3d/bau_glas.gdshader")
	gmat.render_priority = 1
	world.floor_changed.connect(_on_floor)


func _material(p: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(p)
	m.set_shader_parameter("beton_a", M.tex("res://assets/echt/beton_a.webp"))
	m.set_shader_parameter("beton_n", M.tex("res://assets/echt/beton_n.webp"))
	m.set_shader_parameter("schal_a", M.tex("res://assets/echt/schalbeton_a.webp"))
	m.set_shader_parameter("schal_n", M.tex("res://assets/echt/schalbeton_n.webp"))
	m.set_shader_parameter("lack_a", M.tex("res://assets/echt/lack_a.webp"))
	m.set_shader_parameter("metall_n", M.tex("res://assets/echt/lack_n.webp"))
	m.set_shader_parameter("macro", Gfx.terrain("macro"))
	return m


func on_new_world() -> void:
	for c in chunks.keys():
		_frei(c)
	chunks = {}
	_graben = {}
	_haus = {}
	_haus_rev = -1
	_k = [0.0, 0.0, 0.0]
	for c in world.bau.by_chunk:
		world.bau.chunks_dirty[c] = true


func _frei(c: Vector2i) -> void:
	for x in chunks[c]["n"]:
		x.queue_free()
	chunks.erase(c)


# ---------------------------------------------------------------- Lage und Aussehen
static func lage(p: Dictionary) -> Transform3D:
	var c := Bauwerk.center_of(p)
	return Transform3D(Basis(Vector3.UP, -int(p["r"]) * PI * 0.5), Vector3(c.x, p["z"], c.y))


func _daten(p: Dictionary) -> Color:
	var f: Color = Teile.FARBEN[clampi(int(p.get("c", 0)), 0, Teile.FARBEN.size() - 1)][1]
	var c := Bauwerk.center_of(p)
	return Color(f.r, f.g, f.b, world.bau.floor_at(Vector2i(floori(c.x), floori(c.y))) + SCHNITT)


## Zusatz zum Netz: Durchlässe, Geländerseiten, Bodenplatte oder Decke
func muster(p: Dictionary) -> String:
	var d := Bauwerk.def(p)
	match str(d.get("bau", "boden")):
		"boden":
			return "u" if p.get("b", false) else ""
		"steg":
			return world.bau.steg_seiten(p)
		"giebel", "giebel_um", "glasgiebel":
			return "s" if p.has("s") else ""
		"wand", "band", "fenster", "fassade", "tuer", "tor", "oeffnung":
			var s := ""
			var z: float = p["z"]
			var any := false
			var us := Bauwerk.units(p)
			for e: Vector3i in us:
				var k := 0
				var g: float = maxf(world.bau.floor_at(Vector2i(e.x, e.y)), world.bau.floor_at(Vector2i(e.x, e.y) - (Vector2i(0, 1) if e.z == 0 else Vector2i(1, 0))))
				if z < g + 0.4 and z > g - 0.7:
					k = world.bau.passage(e, float(p["z"]))
				any = any or k > 0
				s += str(k)
			if int(p["r"]) in [2, 3]:
				s = s.reverse()
			# Drehung 1 läuft im Teil von links nach rechts wie auf der Karte nach unten
			return s if any else ""
	return ""


func _bauen(c: Vector2i) -> void:
	if chunks.has(c):
		_frei(c)
	var ps: Dictionary = world.bau.by_chunk.get(c, {})
	var kanten := _einfassung(c)
	if ps.is_empty() and kanten.is_empty():
		return
	var e := {"n": [], "tuer": [], "licht": [], "schild": [], "rad": []}
	chunks[c] = e
	var o := Vector3(c.x * 16 + 8, 0, c.y * 16 + 8)
	var g := {}
	for u in ps:
		var p: Dictionary = ps[u]
		var key: String = p["k"] + "|" + p.get("m", "") + "|" + muster(p)
		if not g.has(key):
			g[key] = []
		g[key].append(p)
		_extra(p, e)
	for key in g:
		var s: PackedStringArray = key.split("|")
		var ne := BM.holen(s[0], s[1], s[2])
		for q in [["o", mat], ["g", gmat]]:
			if ne[q[0]] == null:
				continue
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true          # OpenGL liest sonst Schwarz als Farbe
			mm.use_custom_data = true
			mm.mesh = ne[q[0]]
			mm.instance_count = g[key].size()
			for i in g[key].size():
				var l := lage(g[key][i])
				l.origin -= o
				mm.set_instance_transform(i, l)
				mm.set_instance_color(i, Color.WHITE)
				mm.set_instance_custom_data(i, _daten(g[key][i]))
			_dazu(e, mm, q[1], o)
	if not kanten.is_empty():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true          # OpenGL liest sonst Schwarz als Farbe
		mm.use_custom_data = true
		mm.mesh = BM.einfassung(kanten, o)
		mm.instance_count = 1
		mm.set_instance_transform(0, Transform3D())
		mm.set_instance_color(0, Color.WHITE)
		mm.set_instance_custom_data(0, Color(1, 1, 1, 1e6))
		_dazu(e, mm, mat, o)


## Ein paar Hallenteile einmal zeichnen, damit ihre Shader übersetzt sind, bevor die erste Halle steht
func vorwaermen(wurzel: Node3D) -> void:
	for k in ["fl4", "wa4", "fe2", "da0", "dg0", "gitter4"]:
		var ne := BM.holen(k, "", "")
		for q in [["o", mat], ["g", gmat]]:
			if ne[q[0]] == null:
				continue
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.use_custom_data = true
			mm.mesh = ne[q[0]]
			mm.instance_count = 1
			mm.set_instance_transform(0, Transform3D())
			mm.set_instance_color(0, Color.WHITE)
			mm.set_instance_custom_data(0, Color(1, 1, 1, 1e6))
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			mi.material_override = q[1]
			wurzel.add_child(mi)


func _dazu(e: Dictionary, mm: MultiMesh, m: Material, o: Vector3) -> void:
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = m
	mi.position = o
	if m == gmat:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	e["n"].append(mi)


## Bewegliches und Leuchtendes einzeln
func _extra(p: Dictionary, e: Dictionary) -> void:
	var d := Bauwerk.def(p)
	var l := lage(p)
	match str(d.get("bau", "")):
		"tuer":
			var a: Array = d["auf"]
			var mid := (float(a[0]) + float(a[1])) * 0.5 - float(d["g"].x) * 0.5
			var f := []
			for s in [0.0, PI]:
				f.append(_teil(BM.beweglich(p["k"], p.get("m", "")), l * Transform3D(Basis(Vector3.UP, s), Vector3(mid, 0, 0)), p, e))
			e["tuer"].append({"p": p, "f": f, "b": f.map(func(x): return x.transform), "w": (float(a[1]) - float(a[0])) * 0.5 * 0.94, "k": 0.0, "at": l * Vector3(mid, 0, 0), "tor": false})
		"tor":
			var a: Array = d["auf"]
			var x := _teil(BM.beweglich(p["k"], p.get("m", "")), l * Transform3D(Basis(), Vector3((float(a[0]) + float(a[1])) * 0.5 - float(d["g"].x) * 0.5, a[2], 0)), p, e)
			e["tuer"].append({"p": p, "f": [x], "b": [x.transform], "w": 0.0, "k": 0.0, "at": l.origin, "tor": true})
		"luefter":
			e["rad"].append(_teil(BM.beweglich(p["k"], p.get("m", "")), l * Transform3D(Basis(), Vector3(0, 0.32, 0)), p, e))
		"schild", "haengeschild":
			for s in ([1.0] if d["bau"] == "schild" else [1.0, -1.0]):
				var t := Label3D.new()
				t.text = str(p.get("t", "")) if str(p.get("t", "")) != "" else "Schild"
				t.font = ThemeDB.fallback_font
				t.font_size = 96
				t.pixel_size = float(d["schrift"]) / 96.0
				t.outline_size = 0
				t.shaded = false
				t.double_sided = false
				var f: Color = Teile.FARBEN[clampi(int(p.get("c", 0)), 0, Teile.FARBEN.size() - 1)][1]
				t.modulate = Color(0.06, 0.07, 0.08) if f.get_luminance() > 0.42 else Color(0.95, 0.96, 0.97)
				var breit: float = float(d["g"].x) - 0.35
				var w := t.font.get_string_size(t.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 96).x * t.pixel_size
				if w > breit:
					t.pixel_size *= breit / w
				t.visibility_range_end = 90.0
				var tief := -0.200 if d["bau"] == "schild" else -0.053
				var hoch: float = float(d["h"]) * 0.5 if d["bau"] == "schild" else 0.21
				t.transform = l * Transform3D(Basis(Vector3.UP, PI if s > 0.0 else 0.0), Vector3(0, hoch, tief * s))
				add_child(t)
				e["n"].append(t)
				e["schild"].append(t)
	if d.has("licht"):
		var at := Vector3(0, -0.15, 0)
		match str(d["bau"]):
			"wandlampe": at = Vector3(0, 0.05, -0.5)
			"mastlampe": at = Vector3(0, float(d["h"]) - 0.35, -0.9)
			"flutlicht": at = Vector3(0, float(d["h"]) - 0.6, -1.2)
		e["licht"].append([l * at, float(d["licht"]), p])


func _teil(me: Mesh, l: Transform3D, p: Dictionary, e: Dictionary) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true          # OpenGL liest sonst Schwarz als Farbe
	mm.use_custom_data = true
	mm.mesh = me
	mm.instance_count = 1
	mm.set_instance_transform(0, Transform3D())
	mm.set_instance_color(0, Color.WHITE)
	mm.set_instance_custom_data(0, _daten(p))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.transform = l
	add_child(mi)
	e["n"].append(mi)
	return mi


# ---------------------------------------------------------------- Rand der Bodenplatten und Aushub
func _einfassung(c: Vector2i) -> Array:
	var out := []
	if world.bau.pad.is_empty() and world.bau.rampen.is_empty():
		return out
	for y in range(c.y * 16, c.y * 16 + 16):
		for x in range(c.x * 16, c.x * 16 + 16):
			var t := Vector2i(x, y)
			var z = _sockel(t)
			if z == null:
				continue
			for q in [[Vector2i(0, -1), Vector2(0, 0), Vector2(1, 0)], [Vector2i(1, 0), Vector2(1, 0), Vector2(1, 1)], [Vector2i(0, 1), Vector2(1, 1), Vector2(0, 1)], [Vector2i(-1, 0), Vector2(0, 1), Vector2(0, 0)]]:
				var nb = _sockel(t + q[0])
				if nb != null and nb >= z - 0.02:
					continue
				var a: Vector2 = Vector2(t) + q[1]
				var b: Vector2 = Vector2(t) + q[2]
				var ua: float
				var ub: float
				if nb != null:
					ua = nb - 0.2
					ub = ua
				else:
					var aus := Vector2(q[0]) * 0.35
					var nass: float = 0.6 if world.raw_water(t) or world.raw_water(t + q[0]) else 0.0
					ua = minf(world.terrain_height(a), world.terrain_height(a + aus)) - 0.35 - nass
					ub = minf(world.terrain_height(b), world.terrain_height(b + aus)) - 0.35 - nass
				if minf(ua, ub) < z - 0.45:
					out.append([a, b, z - 0.4, minf(ua, z - 0.4), minf(ub, z - 0.4), Vector2(q[0])])
	return out


## Höhe des massiven Teils von Platte oder Rampe (Rampen: Unterkante, ihr Keil ist schon im Netz)
func _sockel(t: Vector2i):
	var h = world.bau.pad.get(t)
	if h != null:
		return h
	var q = world.bau.rampen.get(t)
	return float(q["z"]) + 0.4 if q != null else null


## Gelände unter den Platten absenken (land_view ruft das vor dem Zeichnen eines Chunks auf)
func aushub(c: Vector2i, m: Array) -> Array:
	if (world.bau.pad.is_empty() and world.bau.rampen.is_empty()) or m.is_empty():
		return m
	var vs: PackedVector3Array = m[0]
	var hit := false
	for i in vs.size():
		var x := vs[i].x + c.x * 16
		var z := vs[i].z + c.y * 16
		for e in [Vector2(-0.01, -0.01), Vector2(0.01, -0.01), Vector2(-0.01, 0.01), Vector2(0.01, 0.01)]:
			var h = world.bau.boden(x + e.x, z + e.y)
			if h != null and vs[i].y > h - 0.05:
				vs[i].y = h - 0.2
				hit = true
	if not hit:
		_graben.erase(c)
		return m
	_graben[c] = true
	return [vs, m[1], m[2]]


func _on_floor(r: Rect2i) -> void:
	for y in range((r.position.y - 1) >> 4, (r.end.y >> 4) + 1):
		for x in range((r.position.x - 1) >> 4, (r.end.x >> 4) + 1):
			var c := Vector2i(x, y)
			if not view.lv.chunks.has(c):
				continue
			var need: bool = _graben.has(c)
			for ty in range(maxi(r.position.y - 1, y * 16), mini(r.end.y + 1, y * 16 + 16)):
				for tx in range(maxi(r.position.x - 1, x * 16), mini(r.end.x + 1, x * 16 + 16)):
					var h = world.bau.boden(tx + 0.5, ty + 0.5)
					need = need or (h != null and world.terrain_at(Vector2i(tx, ty)) > h - 0.3)
			if need:
				view.lv.redo(c)


# ---------------------------------------------------------------- Laufend
func update(dt: float, night: float) -> void:
	var b = world.bau
	if not b.chunks_dirty.is_empty():
		var t0 := Time.get_ticks_usec()
		var mid := Vector2(view.target.x, view.target.z) / 16.0 - Vector2(0.5, 0.5)
		var l: Array = b.chunks_dirty.keys()
		if l.size() > 1:
			l.sort_custom(func(u, v): return Vector2(u).distance_squared_to(mid) < Vector2(v).distance_squared_to(mid))
		for c in l:
			b.chunks_dirty.erase(c)
			_bauen(c)
			if Time.get_ticks_usec() - t0 > 6000:
				break
	_schnitt(dt)
	if chunks.is_empty():
		_licht_aus()
		return
	mat.set_shader_parameter("night", night)
	_tueren(dt)
	for c in chunks:
		for r in chunks[c]["rad"]:
			r.rotate_y(dt * 5.0)
	_licht_t -= dt
	if _licht_t <= 0.0:
		_licht_t = 0.25
		_licht(night)


func _leute() -> Array:
	var m = view.main
	var out := [[Vector3(m.player_vis().x / T, m.foot_vis(), m.player_vis().y / T), 2.6 if m.riding else 1.5]]
	if Net.is_multi():
		for id in Net.players:
			if id != Net.my_id():
				var q: Vector2 = Net.players[id]["pos"] / T
				out.append([Vector3(q.x, world.height_at(q), q.y), 2.6 if Net.players[id].get("riding", false) else 1.5])
	if view.hmv != null:
		for f in view.hmv.leute.values():
			if not f["drin"] and f["y"] != INF:
				out.append([Vector3(f["pos"].x, f["y"], f["pos"].y), 1.1])
	return out


func _tueren(dt: float) -> void:
	var leute := _leute()
	for c in chunks:
		for d in chunks[c]["tuer"]:
			var auf := false
			for q in leute:
				var o: Vector3 = d["at"] - q[0]
				if absf(o.y) < 1.6 and Vector2(o.x, o.z).length() < (float(q[1]) + (1.6 if d["tor"] else 0.0)):
					auf = true
			var k: float = d["k"]
			var n := move_toward(k, 1.0 if auf else 0.0, dt * (1.3 if d["tor"] else 3.2))
			if n == k:
				continue
			if (k == 0.0 or k == 1.0):
				Sfx.play_at("hatch" if not d["tor"] else "tube_in", Vector2(d["at"].x, d["at"].z) * T, 0.35, 0.08)
			d["k"] = n
			var s := smoothstep(0.0, 1.0, n)
			for i in d["f"].size():
				var l: Transform3D = d["b"][i]
				if d["tor"]:
					d["f"][i].transform = l * Transform3D(Basis().scaled(Vector3(1, lerpf(1.0, 0.05, s), 1)), Vector3.ZERO)
				else:
					d["f"][i].transform = l * Transform3D(Basis(), Vector3(float(d["w"]) * s, 0, 0))


func _licht_aus() -> void:
	for l in _lichter:
		l.visible = false


## Nur die nächsten Lampen werfen wirklich Licht
func _licht(night: float) -> void:
	var at: Vector3 = view.target
	var l := []
	for c in chunks:
		if Vector2(c * 16 + Vector2i(8, 8)).distance_to(Vector2(at.x, at.z)) > 70.0:
			continue
		for q in chunks[c]["licht"]:
			l.append([q[0].distance_squared_to(at), q])
	l.sort_custom(func(a, b): return a[0] < b[0])
	var n: int = mini(l.size(), [4, 8, 14, 20][clampi(Settings.shadows, 0, 3)])
	while _lichter.size() < n:
		var o := OmniLight3D.new()
		o.light_color = Color(1.0, 0.92, 0.78)
		o.light_specular = 0.35
		o.omni_attenuation = 1.1
		add_child(o)
		o.light_volumetric_fog_energy = 0.25          # Deckenlampen hellen die Luft nur leicht auf
		_lichter.append(o)
	for i in _lichter.size():
		var o: OmniLight3D = _lichter[i]
		o.visible = i < n
		if i >= n:
			continue
		var q: Array = l[i][1]
		var t := Vector2i(floori(q[0].x), floori(q[0].z))
		var innen: bool = world.bau.roof_over(t, q[0].y - 1.5) < INF
		o.position = q[0]
		o.omni_range = q[1]
		o.light_energy = lerpf(0.9 if innen else 0.0, 2.2, night)
		if o.light_energy < 0.02:
			o.visible = false


# ---------------------------------------------------------------- Hallen öffnen
## Rechteck der Halle, zu der eine überdachte Kachel gehört
func haus(t: Vector2i, y: float) -> Rect2:
	if _haus_rev != world.bau.rev:
		_haus = {}
		_haus_rev = world.bau.rev
	if _haus.has(t):
		return _haus[t]
	var seen := {t: true}
	var q := [t]
	var r := Rect2i(t, Vector2i.ONE)
	while not q.is_empty() and seen.size() < 9000:
		var c: Vector2i = q.pop_back()
		r = r.expand(c).expand(c + Vector2i.ONE)
		for d in Data.DIRS:
			var n: Vector2i = c + d
			if not seen.has(n) and world.bau.roof_over(n, y) < INF:
				seen[n] = true
				q.append(n)
	var out := Rect2(r).grow(0.35)
	for c in seen:
		_haus[c] = out
	return out


func _schnitt(dt: float) -> void:
	var m = view.main
	var an := [false, false, false]
	var fp: bool = view.fp
	if world.bau.list.is_empty():
		if _k[0] + _k[1] + _k[2] == 0.0:
			return
	elif not fp and modus != 2 and not nur_zu:
		var p: Vector2 = m.player_vis() / T
		var t := Vector2i(p.floor())
		var y: float = m.foot_vis()
		if view.ebene_hand < INF:
			y = view.ebene_hand
		if modus == 1 and y < world.bau.floor_at(t) + 0.8:
			an[2] = true
		if world.bau.roof_over(t, y) < INF:
			an[0] = true
			_r[0] = haus(t, y)
			_h[0] = y + SCHNITT
		var ht: Vector2i = world.unten(m.hover_tile)
		var hy: float = world.bau.floor_at(ht) if world.etage(m.hover_tile) == 0 else world.et_y(m.hover_tile)
		if not maus_zu and world.bau.roof_over(ht, hy) < INF and get_viewport().gui_get_hovered_control() == null:
			_maus_t = 0.6
			var r := haus(ht, hy)
			if r != _r[0] or not an[0]:
				if r != _r[1] and _k[1] > 0.0 and an[1] == false:
					_k[1] = 0.0
				_r[1] = r
				_h[1] = hy + SCHNITT
				an[1] = true
		elif _maus_t > 0.0:
			_maus_t -= dt
			an[1] = _k[1] > 0.0
	for i in 3:
		_k[i] = move_toward(_k[i], 1.0 if an[i] else 0.0, dt * 4.5)
	var o := Vector2(-view.position.x, -view.position.z)
	for sm in [mat, gmat]:
		for i in 2:
			var r: Rect2 = _r[i]
			sm.set_shader_parameter(["schnitt_a", "schnitt_b"][i], Vector4(r.position.x - o.x, r.position.y - o.y, r.end.x - o.x, r.end.y - o.y))
			sm.set_shader_parameter(["schnitt_ha", "schnitt_hb"][i], Vector2(_h[i], _k[i]))
		sm.set_shader_parameter("schnitt_alle", Vector2(1.0 if _k[2] > 0.0 else 0.0, _k[2]))
	for c in chunks:
		for s in chunks[c]["schild"]:
			s.visible = not offen(s.position)


## Ist diese Stelle gerade weggeschnitten?
func offen(p: Vector3) -> bool:
	for i in 2:
		if _k[i] > 0.5 and p.y > _h[i] and _r[i].has_point(Vector2(p.x, p.z)):
			return true
	return _k[2] > 0.5 and p.y > world.bau.floor_at(Vector2i(floori(p.x), floori(p.z))) + SCHNITT


func modus_text() -> String:
	return ["Dächer: öffnen sich von selbst", "Dächer: immer offen", "Dächer: immer geschlossen"][modus]


# ---------------------------------------------------------------- Zielen
## Erstes sichtbares Teil auf einem Strahl (lokale Koordinaten): {} oder {"p", "at", "d"}
func pick(o: Vector3, dir: Vector3, weit: float) -> Dictionary:
	var best := {}
	var bd := weit
	var bau = world.bau
	var e := o + dir * weit
	var c0 := Vector2i(floori(minf(o.x, e.x) / 16.0), floori(minf(o.z, e.z) / 16.0)) - Vector2i.ONE
	var c1 := Vector2i(floori(maxf(o.x, e.x) / 16.0), floori(maxf(o.z, e.z) / 16.0)) + Vector2i.ONE
	for c: Vector2i in bau.by_chunk:
		if c.x < c0.x or c.y < c0.y or c.x > c1.x or c.y > c1.y:
			continue
		if not AABB(Vector3(c.x * 16 - 4, -5, c.y * 16 - 4), Vector3(24, 80, 24)).intersects_segment(o, e):
			continue
		for u in bau.by_chunk[c]:
			var p: Dictionary = bau.by_chunk[c][u]
			var h := treffer(p, o, dir, bd)
			if h < bd:
				var at := o + dir * h
				if offen(at):
					# oberer Teil ist weggeschnitten: tiefer noch einmal versuchen
					var y: float = _schnitthoehe(at)
					if dir.y < -0.01:
						var t2 := (y - o.y) / dir.y
						var at2 := o + dir * (t2 + 0.001)
						if t2 < bd and _drin(p, at2):
							bd = t2
							best = {"p": p, "at": at2, "d": t2}
					continue
				bd = h
				best = {"p": p, "at": at, "d": h}
	return best


## Decke, auf der Maschinen stehen können (keine Bodenplatte)?
func ist_decke(p: Dictionary) -> bool:
	if p.get("b", false):
		return false
	var d := Bauwerk.def(p)
	return d["art"] == "platte" and not d.get("aufsatz", false)


## Erste Decke auf dem Strahl: [Abstand, Höhe]. Von oben zählt die Oberseite bis zur Höhe bis, von unten die Unterseite
func decke_hit(o: Vector3, dir: Vector3, weit: float, bis := INF) -> Array:
	var best := weit
	var top := 0.0
	if absf(dir.y) < 0.004:
		return [INF, 0.0]
	var bau = world.bau
	var e := o + dir * weit
	var r0 := Vector2(minf(o.x, e.x), minf(o.z, e.z))
	var feld := Rect2(r0, Vector2(maxf(o.x, e.x), maxf(o.z, e.z)) - r0).grow(5.0)
	for c: Vector2i in bau.by_chunk:
		if not feld.intersects(Rect2(Vector2(c * 16), Vector2(16, 16))):
			continue
		if not AABB(Vector3(c.x * 16 - 4, -20, c.y * 16 - 4), Vector3(24, 100, 24)).intersects_segment(o, e):
			continue
		for u in bau.by_chunk[c]:
			var p: Dictionary = bau.by_chunk[c][u]
			if not ist_decke(p):
				continue
			var y: float = bau.top_at(p, 0, 0)
			if y > bis:
				continue
			var t := (y - o.y) / dir.y
			if t <= 0.0 or t >= best:
				continue
			var q := o + dir * t
			var s := Bauwerk.size_of(p["k"], int(p["r"]))
			if q.x < p["x"] or q.z < p["y"] or q.x >= p["x"] + s.x or q.z >= p["y"] + s.y:
				continue
			if Bauwerk.def(p).has("loch") and not Vector2i(floori(q.x), floori(q.z)) in Bauwerk.cells(p):
				continue
			best = t
			top = y
	return [best, top] if best < weit else [INF, 0.0]


func _schnitthoehe(p: Vector3) -> float:
	var y := INF
	for i in 2:
		if _k[i] > 0.5 and _r[i].has_point(Vector2(p.x, p.z)):
			y = minf(y, _h[i])
	if _k[2] > 0.5:
		y = minf(y, world.bau.floor_at(Vector2i(floori(p.x), floori(p.z))) + SCHNITT)
	return y


static func kasten(p: Dictionary) -> AABB:
	var d := Bauwerk.def(p)
	var g: Vector2i = d["g"]
	var h := Bauwerk.height(p)
	if d["art"] == "platte" and not d.get("dach", false) and not d.get("aufsatz", false):
		return AABB(Vector3(-g.x * 0.5, -0.24, -g.y * 0.5), Vector3(g.x, 0.25, g.y))
	if d["art"] == "kante":
		return AABB(Vector3(-g.x * 0.5, 0, -0.13), Vector3(g.x, h, 0.26))
	return AABB(Vector3(-g.x * 0.5, 0, -g.y * 0.5), Vector3(g.x, maxf(h, 0.1), g.y))


func treffer(p: Dictionary, o: Vector3, dir: Vector3, weit: float) -> float:
	var i := lage(p).affine_inverse()
	var a := i * o
	var hit = kasten(p).intersects_segment(a, a + i.basis * dir * weit)
	if hit == null:
		return INF
	return a.distance_to(hit)


func _drin(p: Dictionary, at: Vector3) -> bool:
	return kasten(p).grow(0.02).has_point(lage(p).affine_inverse() * at)


# ---------------------------------------------------------------- Vorschau
var _geist: Array = []            # [MultiMeshInstance3D, ...]
var _gm := {}
var _g_n := 0

func geist_anfang() -> void:
	_g_n = 0


func geist_ende() -> void:
	for i in range(_g_n, _geist.size()):
		_geist[i].visible = false


func _gmat(f: Color, glas: bool) -> ShaderMaterial:
	var k := [f, glas]
	if not _gm.has(k):
		var m: ShaderMaterial = (gmat if glas else mat).duplicate()
		for q in ["schnitt_ha", "schnitt_hb", "schnitt_alle"]:
			m.set_shader_parameter(q, Vector2(1e6, 0.0) if q != "schnitt_alle" else Vector2.ZERO)
		m.set_shader_parameter("geist", Vector4(f.r, f.g, f.b, f.a))
		_gm[k] = m
	return _gm[k]


## Teile durchscheinend in einer Farbe zeigen
func geist(ps: Array, f: Color, gross := 1.0) -> void:
	var g := {}
	for p in ps:
		var key: String = p["k"] + "|" + p.get("m", "") + "|" + ("u" if p.get("b", false) and not Bauwerk.def(p).has("bau") else "s" if p.has("s") else "")
		if not g.has(key):
			g[key] = []
		g[key].append(p)
	for key in g:
		var s: PackedStringArray = key.split("|")
		var ne := BM.holen(s[0], s[1], s[2])
		for q in ["o", "g"]:
			if ne[q] == null:
				continue
			var mi: MultiMeshInstance3D
			if _g_n >= _geist.size():
				mi = MultiMeshInstance3D.new()
				mi.multimesh = MultiMesh.new()
				mi.multimesh.transform_format = MultiMesh.TRANSFORM_3D
				mi.multimesh.use_colors = true          # OpenGL liest sonst Schwarz als Farbe
				mi.multimesh.use_custom_data = true
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(mi)
				_geist.append(mi)
			mi = _geist[_g_n]
			_g_n += 1
			mi.visible = true
			mi.material_override = _gmat(f, q == "g")
			var mm := mi.multimesh
			mm.instance_count = 0
			mm.mesh = ne[q]
			var o := lage(g[key][0]).origin
			mi.position = o
			mm.instance_count = g[key].size()
			for i in g[key].size():
				var l := lage(g[key][i])
				l.origin -= o
				if gross != 1.0:
					l = l * Transform3D(Basis().scaled(Vector3.ONE * gross), Vector3(0, -0.01, 0))
				mm.set_instance_transform(i, l)
				mm.set_instance_color(i, Color.WHITE)
				mm.set_instance_custom_data(i, Color(Color(Teile.FARBEN[clampi(int(g[key][i].get("c", 0)), 0, 15)][1]), 1e6))

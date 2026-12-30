extends Node3D
## Pflegedrohnen der Wartungsstationen: starten vom Dach, kreisen über der Maschine und sprühen sie sauber.

const P7 := preload("res://scripts/view3d/pack7.gd")
const M := preload("res://scripts/view3d/mat.gd")
const BK := preload("res://scripts/view3d/bake.gd")
const T := 32.0
const HOCH := 3.0

var view = null
var world = null
var _dr := {}                  # "Station|Nummer" -> {root, rotor, nebel, licht, …}


func setup(v, w) -> void:
	view = v
	world = w


func on_new_world() -> void:
	for k in _dr:
		_dr[k]["root"].queue_free()
	_dr = {}


func _neu() -> Dictionary:
	if not BK.has("pflegedrohne"):
		var r := Node3D.new()
		var q := {"root": r}
		P7.pflegedrohne(r, q)
		BK.store("pflegedrohne", q)
	var p: Dictionary = BK.instance("pflegedrohne")
	var root := Node3D.new()
	add_child(root)
	root.add_child(p["root"])
	p["koerper"] = p["root"]
	p["root"] = root
	p["nebel"] = M.particles(root, Vector3(0.12, -0.02, 0), "spruehen")
	p["licht"] = M.light(root, Vector3(0, -0.2, 0), Color(0.55, 0.90, 1.0), 2.6)
	p["phase"] = randf() * TAU
	return p


func update(dt: float, mitte: Vector2, weit: float) -> void:
	var da := {}
	for s in world.wartungen:
		if (s.center_px() / T).distance_to(mitte) > weit + s.RADIUS:
			continue
		for i in s.drohnen.size():
			if not s.unterwegs(i):
				continue
			var d: Dictionary = s.drohnen[i]
			var q: Vector2 = d["p"]
			var key := "%s|%d" % [s.pos, i]
			if q.distance_to(mitte) > weit and not _dr.has(key):
				continue
			da[key] = true
			if not _dr.has(key):
				_dr[key] = _neu()
			var p: Dictionary = _dr[key]
			p["phase"] += dt * 1.6
			var ph: float = p["phase"]
			var z = d["z"]
			var arbeitet: bool = d["da"] and z != null and is_instance_valid(z)
			var dach: float = s.fuss_y() + P7.WART_Y
			var hoch := dach
			var ziel := Vector3(q.x, dach, q.y)
			if arbeitet:
				# langsam um die Maschine herum, Sprühkopf zur Mitte
				var r: float = maxf(z.size.x, z.size.y) * 0.34 + 0.25
				ziel = Vector3(q.x + cos(ph * 0.8) * r, view.status_y(z) - 0.75 + sin(ph * 2.1) * 0.08, q.y + sin(ph * 0.8) * r)
			else:
				var heim: float = q.distance_to(s.heim(i))
				var fern: float = heim if z == null else minf(heim, q.distance_to(z.center_px() / T) + 0.6)
				hoch = maxf(dach, view.gy(q.x, q.y) + 1.0) + HOCH * smoothstep(0.0, 4.0, fern) + sin(ph * 2.1) * 0.06 * minf(1.0, heim)
				ziel.y = hoch
			var root: Node3D = p["root"]
			if not p.has("war"):
				root.position = ziel
				p["war"] = true
			var alt: Vector3 = root.position
			root.position = alt.lerp(ziel, minf(1.0, dt * (4.0 if arbeitet else 9.0)))
			var v: Vector3 = (root.position - alt) / maxf(dt, 0.001)
			var blick := root.rotation.y
			if arbeitet:
				blick = atan2(root.position.z - q.y, q.x - root.position.x)
			elif Vector2(v.x, v.z).length() > 0.6:
				blick = atan2(-v.z, v.x)
			root.rotation.y = lerp_angle(root.rotation.y, blick, minf(1.0, dt * 6.0))
			var k: Node3D = p["koerper"]
			k.rotation.z = lerpf(k.rotation.z, -clampf(Vector2(v.x, v.z).length() * 0.035, 0.0, 0.42), minf(1.0, dt * 5.0))
			for n in p["rotor"]:
				n.rotation.y += dt * 42.0
			p["nebel"].emitting = arbeitet
			p["licht"].light_energy = 1.2 if arbeitet else 0.0
			p["licht"].visible = arbeitet
			root.visible = q.distance_to(mitte) < weit
	for k in _dr.keys():
		if not da.has(k):
			_dr[k]["root"].queue_free()
			_dr.erase(k)

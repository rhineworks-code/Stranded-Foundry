extends Node3D
## Baudrohnen in der Luft: fliegen zwischen Zentrale, Lager und Baustelle, tragen das Teil sichtbar unter sich und
## schweißen am Ziel.

const P7 := preload("res://scripts/view3d/pack7.gd")
const M := preload("res://scripts/view3d/mat.gd")
const Items3D := preload("res://scripts/view3d/items3d.gd")
const BK := preload("res://scripts/view3d/bake.gd")
const T := 32.0
const HOCH := 3.4

var view = null
var world = null
var _dr := {}                  # "Zentrale|Flug" -> {root, rotor, last, bogen, …}


func setup(v, w) -> void:
	view = v
	world = w


func on_new_world() -> void:
	for k in _dr:
		_dr[k]["root"].queue_free()
	_dr = {}


func _neu(f: Dictionary) -> Dictionary:
	if not BK.has("baudrohne"):
		var r := Node3D.new()
		var q := {"root": r}
		P7.baudrohne(r, q)
		BK.store("baudrohne", q)
	var p: Dictionary = BK.instance("baudrohne")
	var root := Node3D.new()
	add_child(root)
	var k: Node3D = p["root"]
	k.scale = Vector3.ONE * 1.25
	root.add_child(k)
	p["koerper"] = k
	p["root"] = root
	var it := ""
	for i in f["i"]:
		it = i
	if it != "":
		var mi := MeshInstance3D.new()
		mi.mesh = Items3D.mesh(it)
		mi.position = Vector3(0, -0.24, 0)
		mi.scale = Vector3.ONE * 1.25
		root.add_child(mi)
		p["last"] = mi
	var fu := M.emissive_unique(Color(0.55, 0.85, 1.0), 6.0)
	var s := M.sphere(root, 0.05, fu, Vector3(0.05, -0.12, 0))
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.visible = false
	p["funke"] = s
	p["licht"] = M.light(root, Vector3(0, -0.15, 0), Color(0.6, 0.85, 1.0), 3.0)
	p["phase"] = randf() * TAU
	return p


func update(dt: float, mitte: Vector2, weit: float) -> void:
	var da := {}
	for h in world.zentralen:
		if h.fluege.is_empty() or (h.center_px() / T).distance_to(mitte) > weit + 45.0:
			continue
		for f in h.fluege:
			var key := "%s|%d" % [h.pos, int(f["id"])]
			da[key] = true
			if not _dr.has(key):
				_dr[key] = _neu(f)
			var p: Dictionary = _dr[key]
			var o: Array = h.ort(f)
			var q: Vector2 = o[0]
			p["phase"] += dt * 2.4
			var y: float = view.gy(q.x, q.y)
			if o[3]:
				y = maxf(y, float(f["h"]))
			var hoch: float = maxf(y, lerpf(h.fuss_y(), float(f["h"]), 0.5)) + 0.5 + HOCH * float(o[1]) + sin(p["phase"]) * 0.06
			var root: Node3D = p["root"]
			var ziel := Vector3(q.x, hoch, q.y)
			if not p.has("war"):
				root.position = ziel
			var alt: Vector3 = root.position
			root.position = alt.lerp(ziel, minf(1.0, dt * 9.0))
			p["war"] = true
			var v: Vector3 = (root.position - alt) / maxf(dt, 0.001)
			if Vector2(v.x, v.z).length() > 0.6:
				root.rotation.y = lerp_angle(root.rotation.y, atan2(-v.z, v.x), minf(1.0, dt * 6.0))
			(p["koerper"] as Node3D).rotation.z = lerpf((p["koerper"] as Node3D).rotation.z, -clampf(Vector2(v.x, v.z).length() * 0.035, 0.0, 0.42), minf(1.0, dt * 5.0))
			for n in p["rotor"]:
				n.rotation.y += dt * 42.0
			if p.has("last"):
				p["last"].visible = o[2]
			var an: bool = o[3] and fmod(float(p["phase"]) * 5.0, 1.0) < 0.6
			p["funke"].visible = an
			p["funke"].scale = Vector3.ONE * randf_range(0.6, 1.5)
			p["licht"].light_energy = randf_range(1.5, 3.5) if an else 0.0
			root.visible = q.distance_to(mitte) < weit
	for k in _dr.keys():
		if not da.has(k):
			_dr[k]["root"].queue_free()
			_dr.erase(k)

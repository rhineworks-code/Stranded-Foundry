extends Node3D
## Die Raumstation MORGENROT am Himmel: zieht langsam über den Planeten und wächst mit jedem Modul.
## Sichtbar in der Ich-Ansicht und im Fotomodus.

const P7 := preload("res://scripts/view3d/pack7.gd")
const WEIT := 470.0
const GROSS := 9.0

var view = null
var world = null
var _n: Node3D = null
var _stufe := -1


func setup(v, w) -> void:
	view = v
	world = w


func on_new_world() -> void:
	_stufe = -1


func update(fp: bool) -> void:
	if world.station != _stufe:
		_stufe = world.station
		if _n != null:
			_n.queue_free()
			_n = null
		if _stufe > 0:
			_n = Node3D.new()
			add_child(_n)
			P7.station(_n, _stufe)
			var neu := {}
			for mi: MeshInstance3D in _n.find_children("*", "MeshInstance3D", true, false):
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				var m: Material = mi.material_override if mi.material_override != null else mi.get_active_material(0)
				if m is BaseMaterial3D:
					if not neu.has(m):
						neu[m] = m.duplicate()
						neu[m].disable_fog = true
					mi.material_override = neu[m]
	if _n == null:
		return
	_n.visible = fp
	if not fp:
		return
	# Bahn: in 20 Minuten einmal über den Himmel, nie unter 25° Höhe
	var a: float = world.time * TAU / 1200.0 + 0.6
	var h: float = 0.85 + 0.35 * sin(world.time * TAU / 1700.0)
	var d := Vector3(cos(a) * cos(h), sin(h), sin(a) * cos(h))
	_n.position = view.cam.position + d * WEIT
	_n.scale = Vector3.ONE * GROSS
	_n.rotation = Vector3(0.35 + 0.2 * sin(a), world.time * 0.03, 0.25)

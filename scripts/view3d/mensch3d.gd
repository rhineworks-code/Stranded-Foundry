extends RefCounted
## Bewohner ohne Raumanzug („Neue Heimat“, sobald die Luft gut genug ist): zehn Menschen in Alltagskleidung.
## Modelle entstehen außerhalb (tools/leute/leute.py); Skelett und Bewegungen sind die der Spielfigur (pilot.gd).

const FRAUEN := ["f1", "f2", "f3", "f4", "f5"]
const MAENNER := ["m1", "m2", "m3", "m4", "m5"]
const ARBEIT := {"bau": ["f5", "m4"], "technik": ["f5", "m4"]}        # tragen eine Latzhose
# Farbdrehung der Oberteile (Anteil des Farbkreises) und Tönung der Haare
const STOFF := [0.0, 0.12, 0.31, 0.45, 0.58, 0.76, 0.90]
const HAAR := [Color(1, 1, 1), Color(0.62, 0.56, 0.52), Color(1.15, 1.02, 0.86), Color(0.80, 0.62, 0.50)]

# Körpergröße in Metern / Größe des Modells (alle Modelle haben die Hüfthöhe der Spielfigur)
const MASS := {"f1": 0.893, "f2": 0.908, "f3": 0.861, "f4": 0.884, "f5": 0.893, "m1": 0.999, "m2": 1.010, "m3": 0.940, "m4": 0.971, "m5": 0.986}

static var _mats := {}


static func mass(p: String) -> float:
	return MASS[p]


static func person(id: int, frau: bool, beruf := "") -> String:
	var l: Array = FRAUEN if frau else MAENNER
	if ARBEIT.has(beruf):
		return ARBEIT[beruf][0 if frau else 1]
	return l[posmod(id * 7 + id / 5, l.size())]


static func _stoff(p: String, id: int, haar: bool) -> ShaderMaterial:
	var a := posmod(id * 5 + 1, STOFF.size())
	var b := posmod(id * 3, HAAR.size())
	var key := "%s%d_%d%s" % [p, a, b, haar]
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://scripts/view3d/mensch_haar.gdshader" if haar else "res://scripts/view3d/mensch.gdshader")
		m.set_shader_parameter("farbe", load("res://assets/leute/%s_farbe.webp" % p))
		if not haar:
			m.set_shader_parameter("normale", load("res://assets/leute/%s_normal.webp" % p))
			m.set_shader_parameter("dreh", STOFF[a])
			m.set_shader_parameter("dunkel", [1.0, 0.72, 0.86, 1.12][b])
		else:
			var c: Color = HAAR[b]
			m.set_shader_parameter("ton", Vector3(c.r, c.g, c.b))
		_mats[key] = m
	return _mats[key]


## [Knoten, Netze]
static func bauen(id: int, frau: bool, beruf := "", wer := "") -> Array:
	var p := person(id, frau, beruf) if wer == "" else wer
	var inst: Node3D = load("res://assets/leute/%s.glb" % p).instantiate()
	var netze := []
	for mi: MeshInstance3D in inst.find_children("*", "MeshInstance3D", true, false):
		netze.append(mi)
		for i in mi.mesh.get_surface_count():
			var sm := mi.mesh.surface_get_material(i)
			mi.set_surface_override_material(i, _stoff(p, id, sm != null and sm.resource_name.ends_with("Haar")))
	return [inst, netze]

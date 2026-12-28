extends RefCounted
## Gescannte Pflanzen und Felsen (Poly Haven, CC0; aufbereitet mit tools/echt). Je Art drei Stufen: ganz nah, mittel und Ferne.
## Alle Netze haben den Ursprung am Fuß und 1 Einheit = 2 m.

const DIR := "res://assets/echt/"
const Laub := preload("res://scripts/view3d/echt_laub.gdshader")
const Gras := preload("res://scripts/view3d/echt_gras.gdshader")
const Holz := preload("res://scripts/view3d/echt_holz.gdshader")

## Deko-Nummer -> Modell
const ART := {0: "schirm", 1: "oliv", 2: "weide", 3: "tanne", 4: "fels1", 5: "fels2", 8: "fels3",
	17: "farn", 18: "gross", 19: "strauch", 20: "bluete", 21: "beere", 22: "halm", 23: "schilf"}
const STAMM := {0: 0.30, 1: 0.42, 2: 0.20, 3: 0.16}
## Reichweite der Stufen in Kacheln: [Ende nah, Ende mittel]; dahinter die Ferne
const WEIT_BAUM := [15.0, 44.0]
const WEIT_BUSCH := [8.0, 24.0]

## manche Scans sind sehr dunkel aufgenommen
const HELL := {"schirm_stamm": Vector3(3.0, 3.0, 3.1), "schirm_ast": Vector3(2.7, 2.75, 2.8), "tanne_ast": Vector3(1.6, 1.5, 1.4), "oliv_stamm": Vector3(1.45, 1.4, 1.4), "fels": Vector3(1.9, 1.95, 2.1)}

static var an := true                  # false = frühere gemalte Pflanzen (nur zum Vergleichen)
static var _netz := {}
static var _mat := {}


static func hat(v: int) -> bool:
	return an and ART.has(v)


static func stufen(v: int) -> Array:
	if not _netz.has(v):
		var l := []
		for i in 3:
			var m: ArrayMesh = load("%s%s_%d.res" % [DIR, ART[v], i])
			for s in m.get_surface_count():
				m.surface_set_material(s, _material(ART[v], m.surface_get_name(s), i))
			l.append(m)
		_netz[v] = l
	return _netz[v]


## Bodenbewuchs: 0/1 Rasen nah, 2/3 Rasen fern, 4–8 Kräuter und Blumen, 9–12 Steinchen
static func boden(i: int) -> ArrayMesh:
	var m: ArrayMesh
	if i < 4:
		m = load("%srasen%d_%d.res" % [DIR, i % 2 + 1, i / 2])
		var g := ShaderMaterial.new()
		g.shader = Gras
		g.set_shader_parameter("farbe_t", _tex("gras_a"))
		g.set_shader_parameter("macro", Gfx.terrain("macro"))
		if i < 2:
			g.set_shader_parameter("far_fade", 24.0)
		else:
			g.set_shader_parameter("near_fade", 17.0)
			g.set_shader_parameter("far_fade", 78.0)
		m.surface_set_material(0, g)
	elif i < 9:
		m = load("%skraut%d_0.res" % [DIR, i - 3])
		m.surface_set_material(0, _material("kraut%d" % (i - 3), "laub", 0))
	else:
		m = load("%skiesel%d_0.res" % [DIR, i - 8])
		m.surface_set_material(0, _material("kiesel", "fels", 1))
	return m


static func _tex(n: String) -> Texture2D:
	return load(DIR + n + ".webp")


static func _material(art: String, teil: String, stufe: int) -> Material:
	var key := "%s/%s/%d" % [art, teil, mini(stufe, 1)]
	if _mat.has(key):
		return _mat[key]
	const F := preload("res://scripts/view3d/flora.gd")
	var m := ShaderMaterial.new()
	var t := art
	if teil == "laub":
		m.shader = Laub
		var p: Dictionary = {
			"schirm": {"ton": Vector3(1.0, 1.15, 0.9), "ton2": Vector3(1.20, 1.05, 0.80)},
			"oliv": {"umfaerben": Vector3(2.35, 0.30, 0.36), "umfaerben_k": 0.92, "ton2": Vector3(0.75, 0.9, 1.35), "durch": 0.7},
			"weide": {"umfaerben": Vector3(0.42, 1.30, 1.22), "umfaerben_k": 0.55, "ton2": Vector3(0.85, 1.0, 1.15), "flattern": 1.6},
			"tanne": {"ton": Vector3(1.15, 1.45, 1.35), "ton2": Vector3(0.85, 1.0, 1.1), "flattern": 0.35, "stiff": 1.8, "durch": 0.3},
			"farn": {"ton": Vector3(1.35, 1.45, 1.3), "druck": 0.24}, "gross": {"ton": Vector3(1.9, 2.15, 1.6), "druck": 0.24, "flattern": 0.6},
			"strauch": {"ton": Vector3(0.95, 1.12, 0.80), "ton2": Vector3(1.15, 1.05, 0.8), "druck": 0.24}, "bluete": {"druck": 0.24, "ton": Vector3(1.15, 1.2, 1.1), "gelb_weg": 0.88},
			"beere": {"druck": 0.24, "ton": Vector3(1.0, 1.05, 0.9)},
			"schilf": {"ton": Vector3(0.80, 1.05, 0.80), "ton2": Vector3(1.15, 1.0, 0.75), "druck": 0.24, "stiff": 0.7, "flattern": 1.4}, "halm": {"ton": Vector3(1.05, 1.12, 0.85), "druck": 0.24, "stiff": 0.6, "flattern": 1.6}}.get(art, {})
		for k in p:
			m.set_shader_parameter(k, p[k])
		m.set_shader_parameter("schwelle", 0.45 if stufe == 0 else 0.32)
	else:
		m.shader = Holz
		m.set_shader_parameter("macro", Gfx.terrain("macro"))
		if teil == "fels":
			t = "fels"
			m.set_shader_parameter("fels", true)
			m.set_shader_parameter("moos_h", 0.35)
			m.set_shader_parameter("moos_k", 0.8 if art != "kiesel" else 0.0)
		else:
			var stamm: bool = teil.ends_with("trunk") or teil == "island_tree_02"
			t = art + ("_stamm" if stamm else "_ast")
			m.set_shader_parameter("moos_h", 1.1 if stamm else 0.2)
			if art == "tanne":
				m.set_shader_parameter("stiff", 1.8)
	t = {"schilf": "halm", "kraut4": "gras", "kraut5": "kraut1"}.get(t, t)
	if HELL.has(t):
		m.set_shader_parameter("ton", HELL[t])
	m.set_shader_parameter("farbe_t", _tex(t + "_a"))
	m.set_shader_parameter("normal_t", _tex(t + "_n"))
	F.mats.append(m)
	_mat[key] = m
	return m

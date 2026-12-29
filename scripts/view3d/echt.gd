extends RefCounted
## Gescannte Pflanzen und Felsen (Poly Haven, CC0; aufbereitet mit tools/echt). Je Art drei Stufen: ganz nah, mittel und Ferne.
## Alle Netze haben den Ursprung am Fuß und 1 Einheit = 2 m.

const DIR := "res://assets/echt/"
const Laub := preload("res://scripts/view3d/echt_laub.gdshader")
const Gras := preload("res://scripts/view3d/echt_gras.gdshader")
const Holz := preload("res://scripts/view3d/echt_holz.gdshader")

## Deko-Nummer -> Arten; welche auf einer Kachel steht, entscheidet der Zufallswert der Kachel
const ART := {0: ["schirm"], 1: ["oliv"], 2: ["weide", "leucht"], 3: ["tanne", "tanne2"], 4: ["fels1"], 5: ["fels2"], 8: ["fels3"],
	6: ["koecher2"], 7: ["koecher", "koecher2"], 9: ["frost", "frost2"], 12: ["kohlebaum"],
	17: ["farn"], 18: ["gross"], 19: ["strauch"], 20: ["bluete"], 21: ["beere"], 22: ["halm"], 23: ["schilf"],
	24: ["steppe"], 25: ["dorn", "lila"], 26: ["sukkulente"], 27: ["reifgras"], 28: ["reif"], 29: ["glutzweig"], 30: ["farn_glut"], 31: ["farn_licht"], 32: ["ader"]}
## Anteil der ersten Art, wenn es zwei gibt (Leuchtbäume sind selten)
const ANTEIL := {2: 0.90, 3: 0.62, 7: 0.60, 9: 0.60, 25: 0.68}
## andere Haut auf einem vorhandenen Netz
const NETZ := {"frost": "tanne", "frost2": "tanne2", "steppe": "halm", "reifgras": "halm", "reif": "strauch", "glutzweig": "dorn",
	"farn_glut": "farn", "farn_licht": "farn", "ader": "gross"}
const STAMM := {"schirm": 0.30, "oliv": 0.40, "weide": 0.18, "leucht": 0.28, "tanne": 0.13, "tanne2": 0.12, "frost": 0.13, "frost2": 0.12, "koecher": 0.24, "koecher2": 0.24, "kohlebaum": 0.40}
## Reichweite der Stufen in Kacheln: [Ende nah, Ende mittel, …]; dahinter die letzte Stufe (Bäume haben vier, alles andere drei)
const WEIT_BAUM := [15.0, 44.0, 95.0]
const WEIT_BUSCH := [8.0, 24.0]

## manche Scans sind sehr dunkel aufgenommen
const HELL := {"schirm_stamm": Vector3(3.0, 3.0, 3.1), "schirm_ast": Vector3(2.7, 2.75, 2.8), "tanne_ast": Vector3(1.6, 1.5, 1.4), "oliv_stamm": Vector3(1.45, 1.4, 1.4),
	"koecher2": Vector3(1.25, 1.2, 1.1), "koecher_stamm": Vector3(1.3, 1.25, 1.15)}
## Haut je Art: Werte für den Laub-Shader
const HAUT := {
	"schirm": {"ton": Vector3(1.0, 1.15, 0.9), "ton2": Vector3(1.20, 1.05, 0.80)},
	"oliv": {"umfaerben": Vector3(2.35, 0.30, 0.36), "umfaerben_k": 0.92, "ton2": Vector3(0.75, 0.9, 1.35), "durch": 0.7},
	"weide": {"umfaerben": Vector3(0.42, 1.30, 1.22), "umfaerben_k": 0.55, "ton2": Vector3(0.85, 1.0, 1.15), "flattern": 1.6},
	"leucht": {"umfaerben": Vector3(0.30, 1.05, 1.10), "umfaerben_k": 0.85, "ton2": Vector3(0.8, 1.0, 1.2), "licht": 0.5, "licht_tag": 0.05, "licht_f": Vector3(0.10, 0.85, 0.95)},
	"ranke": {"umfaerben": Vector3(0.35, 1.45, 1.45), "umfaerben_k": 0.85, "ton2": Vector3(0.8, 1.0, 1.2), "licht": 1.7, "licht_tag": 0.10, "licht_art": 2, "licht_f": Vector3(0.18, 0.95, 1.0), "flattern": 5.0, "durch": 0.8},
	"tanne": {"ton": Vector3(1.15, 1.45, 1.35), "ton2": Vector3(0.85, 1.0, 1.1), "flattern": 0.35, "stiff": 1.8, "durch": 0.3},
	"frost": {"ton": Vector3(1.0, 1.25, 1.35), "ton2": Vector3(0.85, 1.0, 1.1), "flattern": 0.2, "stiff": 2.4, "durch": 0.2, "schnee": 0.95},
	"farn": {"ton": Vector3(1.35, 1.45, 1.3), "druck": 0.24}, "gross": {"ton": Vector3(1.9, 2.15, 1.6), "druck": 0.24, "flattern": 0.6},
	"strauch": {"ton": Vector3(0.95, 1.12, 0.80), "ton2": Vector3(1.15, 1.05, 0.8), "druck": 0.24},
	"bluete": {"druck": 0.24, "ton": Vector3(1.15, 1.2, 1.1), "gelb_weg": 0.88}, "beere": {"druck": 0.24, "ton": Vector3(1.0, 1.05, 0.9)},
	"schilf": {"umfaerben": Vector3(0.52, 0.92, 0.36), "umfaerben_k": 0.72, "ton2": Vector3(1.25, 1.0, 0.75), "druck": 0.24, "stiff": 0.7, "flattern": 1.4},
	"halm": {"ton": Vector3(0.82, 0.98, 0.66), "druck": 0.24, "stiff": 0.6, "flattern": 1.6},
	"steppe": {"ton": Vector3(1.25, 0.88, 0.55), "ton2": Vector3(1.0, 0.75, 0.6), "druck": 0.24, "stiff": 0.6, "flattern": 1.4},
	"dorn": {"ton": Vector3(1.25, 1.05, 0.85), "ton2": Vector3(1.1, 0.8, 0.7), "druck": 0.10, "stiff": 2.0, "flattern": 0.4},
	"lila": {"druck": 0.10, "stiff": 2.0, "flattern": 0.3, "durch": 0.3}, "sukkulente": {"ton": Vector3(0.95, 1.0, 1.0), "druck": 0.05, "stiff": 6.0, "flattern": 0.0, "durch": 0.25},
	"reifgras": {"ton": Vector3(0.85, 1.0, 1.15), "schnee": 0.75, "druck": 0.20, "stiff": 0.9, "flattern": 0.7},
	"reif": {"ton": Vector3(0.65, 0.80, 0.95), "schnee": 0.72, "druck": 0.05, "stiff": 2.0, "flattern": 0.2},
	"glutzweig": {"kohle": 1.0, "ton": Vector3(0.9, 0.85, 0.85), "licht": 2.6, "licht_tag": 0.50, "licht_art": 3, "licht_f": Vector3(2.4, 0.42, 0.04), "druck": 0.05, "stiff": 2.4, "flattern": 0.3},
	"farn_glut": {"kohle": 0.92, "ton": Vector3(1.35, 1.15, 1.1), "licht": 1.1, "licht_tag": 0.20, "licht_art": 3, "licht_f": Vector3(2.4, 0.42, 0.05), "druck": 0.24},
	"farn_licht": {"umfaerben": Vector3(0.55, 1.35, 1.55), "umfaerben_k": 0.85, "ton": Vector3(1.3, 1.3, 1.3), "licht": 1.7, "licht_art": 0, "licht_f": Vector3(0.05, 0.90, 0.80), "druck": 0.24},
	"ader": {"umfaerben": Vector3(1.55, 0.70, 1.75), "umfaerben_k": 0.85, "ton": Vector3(1.9, 1.9, 1.9), "licht": 0.9, "licht_art": 1, "licht_f": Vector3(0.85, 0.20, 0.95), "druck": 0.24, "flattern": 0.6},
}
## Textur, wenn sie anders heißt als die Art
const TEX := {"schilf": "halm", "steppe": "halm", "reifgras": "halm", "reif": "strauch", "glutzweig": "dorn", "farn_glut": "farn", "farn_licht": "farn", "ader": "gross",
	"frost": "tanne", "frost2": "tanne", "tanne2": "tanne", "leucht": "schirm", "ranke": "farn", "kraut4": "gras", "kraut5": "kraut1"}

## Felsblöcke nehmen das Gestein ihrer Landschaft an: Ton, Moos, Schnee
const FELS_BIO := [[Vector3(1.9, 1.95, 2.1), 0.8, 0.0], [Vector3(3.1, 1.55, 1.00), 0.0, 0.0], [Vector3(1.9, 2.15, 2.5), 0.0, 0.95], [Vector3(0.62, 0.56, 0.56), 0.0, 0.0], [Vector3(1.25, 1.35, 1.65), 0.9, 0.0]]

static var _netz := {}
static var _mat := {}


static func hat(v: int) -> bool:
	return ART.has(v)


## Name der Art auf einer Kachel; h = Zufallswert 0..1
static func art(v: int, h: float, bio := 0) -> String:
	var l: Array = ART[v]
	if bio > 0 and v in [4, 5, 8]:
		return l[0] + "@" + str(bio)
	return l[0] if l.size() < 2 or h < ANTEIL[v] else l[1]


static func stufen(name: String) -> Array:
	if not _netz.has(name):
		var l := []
		for i in 4:
			var pfad := "%s%s_%d.res" % [DIR, NETZ.get(name, name.get_slice("@", 0)), i]
			if i == 3 and not ResourceLoader.exists(pfad):
				break
			var m: ArrayMesh = load(pfad)
			if NETZ.has(name) or "@" in name:
				var neu := ArrayMesh.new()
				for s in m.get_surface_count():
					neu.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, m.surface_get_arrays(s), [], {}, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
					neu.surface_set_name(neu.get_surface_count() - 1, m.surface_get_name(s))
				m = neu
			for s in m.get_surface_count():
				m.surface_set_material(s, _material(name, m.surface_get_name(s), i))
			l.append(m)
		_netz[name] = l
	return _netz[name]


## Dasselbe Bäumchen für sehr kleine Größen (Setzlinge): Die Blätter bleiben auch stark verkleinert stehen
static func klein(name: String) -> ArrayMesh:
	var key := name + "/klein"
	if not _netz.has(key):
		var m: ArrayMesh = stufen(name)[2].duplicate()
		for s in m.get_surface_count():
			var mat: Material = m.surface_get_material(s)
			# eigene Kopie, die nicht in Flora.mats steht: So kleine Bäume verdecken niemanden und lösen sich nie auf
			mat = mat.duplicate()
			if mat is ShaderMaterial:
				mat.set_shader_parameter("fade_r", 0.0)
				mat.set_shader_parameter("cam_pos", Vector3(1.0e5, 0, 0))
			if mat is ShaderMaterial and mat.shader == Laub:
				mat.set_shader_parameter("schwelle", 0.07)
			m.surface_set_material(s, mat)
		_netz[key] = m
	return _netz[key]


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


## gescannte Fläche für gebaute Formen (Basaltsäulen): UV in Kacheln
static func flaeche(t: String, ton: Vector3, moos: float) -> ShaderMaterial:
	const F := preload("res://scripts/view3d/flora.gd")
	var m := ShaderMaterial.new()
	m.shader = Holz
	m.set_shader_parameter("fels", true)
	m.set_shader_parameter("macro", Gfx.terrain("macro"))
	m.set_shader_parameter("farbe_t", _tex(t + "_a"))
	m.set_shader_parameter("normal_t", _tex(t + "_n"))
	m.set_shader_parameter("ton", ton)
	m.set_shader_parameter("moos_k", moos)
	m.set_shader_parameter("ton_zufall", 0.35)
	F.mats.append(m)
	return m


static func _tex(n: String) -> Texture2D:
	return load(DIR + n + ".webp")


static func _material(name: String, teil: String, stufe: int) -> Material:
	var key := "%s/%s/%d" % [name, teil, mini(stufe, 1)]
	if _mat.has(key):
		return _mat[key]
	const F := preload("res://scripts/view3d/flora.gd")
	var m := ShaderMaterial.new()
	var t: String
	if teil == "laub" or teil == "ranke":
		var haut := "ranke" if teil == "ranke" else name
		m.shader = Laub
		t = TEX.get(haut, haut)
		var p: Dictionary = HAUT.get({"tanne2": "tanne", "frost2": "frost"}.get(haut, haut), {})
		for k in p:
			m.set_shader_parameter(k, p[k])
		m.set_shader_parameter("schwelle", 0.45 if stufe == 0 else 0.32)
	else:
		m.shader = Holz
		m.set_shader_parameter("macro", Gfx.terrain("macro"))
		if name.begins_with("klippe"):
			t = name
			m.set_shader_parameter("fels", true)
			m.set_shader_parameter("klippe", true)
			m.set_shader_parameter("moos_k", 0.0)
			m.set_shader_parameter("ton", {"klippe1": Vector3(1.75, 1.75, 1.75), "klippe2": Vector3(2.2, 2.2, 2.2), "klippe3": Vector3(1.7, 1.7, 1.7)}[name])
		elif teil == "fels":
			t = "fels"
			m.set_shader_parameter("fels", true)
			m.set_shader_parameter("moos_h", 0.35)
			var fb: Array = FELS_BIO[int(name.get_slice("@", 1)) if "@" in name else 0]
			m.set_shader_parameter("moos_k", fb[1] if name != "kiesel" else 0.0)
			m.set_shader_parameter("schnee", fb[2])
			m.set_shader_parameter("ton", fb[0])
			if name.ends_with("@4"):
				m.set_shader_parameter("moos", Vector3(0.020, 0.060, 0.062))
		elif name.begins_with("koecher"):
			t = "koecher2" if name == "koecher2" else ("koecher_stamm" if teil.ends_with("trunk") else "koecher_blatt")
			m.set_shader_parameter("moos_k", 0.0)
			m.set_shader_parameter("stiff", 4.0)
		else:
			var stamm: bool = teil.ends_with("trunk") or teil == "island_tree_02"
			t = {"tanne2": "tanne", "frost": "tanne", "frost2": "tanne", "kohlebaum": "oliv", "leucht": "schirm"}.get(name, name) + ("_stamm" if stamm else "_ast")
			m.set_shader_parameter("moos_h", 1.1 if stamm else 0.2)
			if t == "tanne_ast":
				m.set_shader_parameter("stiff", 1.8)
			if name.begins_with("frost"):
				m.set_shader_parameter("schnee", 0.9)
				m.set_shader_parameter("moos_k", 0.0)
			if name == "kohlebaum":
				m.set_shader_parameter("kohle", 1.0)
				m.set_shader_parameter("moos_k", 0.0)
				m.set_shader_parameter("stiff", 5.0)
	if HELL.has(t) and t != "fels":
		m.set_shader_parameter("ton", HELL[t])
	m.set_shader_parameter("farbe_t", _tex(t + "_a"))
	m.set_shader_parameter("normal_t", _tex(t + "_n"))
	F.mats.append(m)
	_mat[key] = m
	return m

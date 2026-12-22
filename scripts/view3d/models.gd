extends RefCounted
## 3D-Modelle der Gebäude, der Spielfigur und des Raumschiffs.
## Kanonische Ausrichtung: Vorderseite zeigt nach +X. Ursprung = Mitte der Grundfläche.

const M := preload("res://scripts/view3d/mat.gd")
const SF := preload("res://scripts/view3d/scifi.gd")
const PK := preload("res://scripts/view3d/pack3.gd")
## Gebäude, die im Stil „Fabrik 2100“ neu gebaut sind
const SCIFI := ["chest", "burner_drill", "electric_drill", "furnace", "assembler", "lab", "generator", "solar_panel"]

const DARK := Color(0.18, 0.18, 0.19)
const STEEL := Color(0.55, 0.56, 0.58)
const RUST := Color(0.48, 0.33, 0.22)
const BLUEGREY := Color(0.35, 0.41, 0.48)
const YELLOW := Color(0.9, 0.66, 0.12)
const ORANGE := Color(0.95, 0.5, 0.12)
const WHITE := Color(0.88, 0.89, 0.9)


static func build(type: String, b = null) -> Dictionary:
	var root := Node3D.new()
	var p := {"root": root}
	if PK.TYPES.has(type):
		PK.build(type, root, p)
		if not type in ["pole", "wall", "lightning_rod"]:
			var hs := {"chest": 1.1, "offshore_pump": 1.3, "oil_refinery": 4.2, "radar": 2.4}
			p["status"] = M.status_sprite(root, hs.get(type, 2.7))
		return p
	match type:
		"chest": _chest(root, p)
		"burner_drill": _burner_drill(root, p)
		"electric_drill": _electric_drill(root, p)
		"furnace": _furnace(root, p)
		"assembler": _assembler(root, p)
		"lab": _lab(root, p)
		"generator": _generator(root, p)
		"solar_panel": _solar(root, p)
		"pole": _pole(root, p)
		"inserter": _inserter(root, p)
		"burner_inserter": _inserter(root, p, true)
		"ship": _ship(root, p)
		"splitter": _splitter(root, p)
		"underground_belt": _underground(root, p, b.mode if b != null else "in")
		"radar": _radar(root, p)
		"pipe": _pipe(root, p)
		"offshore_pump": _offshore_pump(root, p)
		"boiler": _boiler(root, p)
		"steam_engine": _steam_engine(root, p)
		"pumpjack": _pumpjack(root, p)
		"oil_refinery": _refinery(root, p)
		"chemical_plant": _chem_plant(root, p)
		"centrifuge": _centrifuge(root, p)
		"wall": _wall(root, p)
		"gun_turret": _turret(root, p, false)
		"laser_turret": _turret(root, p, true)
		"lightning_rod": _rod(root, p)
		"rover": _rover(root, p)
		_:
			M.box(root, Vector3(0.9, 0.3, 0.9), M.paint(Color.MAGENTA))
	var k: float = VSCALE.get(type, 1.0)
	if k != 1.0:
		var body := Node3D.new()
		for c in root.get_children():
			root.remove_child(c)
			body.add_child(c)
		body.scale = Vector3(1.0, k, 1.0)
		root.add_child(body)
		p["body"] = body
	if FOUNDATION.has(type) and Data.buildings.has(type):
		_foundation(root, Data.buildings[type]["size"])
	if not type in ["ship", "pole", "underground_belt", "splitter", "pipe", "wall"]:
		p["status"] = M.status_sprite(root, 1.6 * k + 0.2)
	return p


## Höhen-Streckung je Gebäude (Maßstab 1 Kachel ≈ 2 m: Maschinen 3–5 m hoch)
const VSCALE := {
	"burner_drill": 1.35, "electric_drill": 1.4, "furnace": 1.45, "assembler": 1.6, "lab": 1.5,
	"generator": 1.25, "radar": 1.35, "pumpjack": 1.2, "oil_refinery": 1.45, "chemical_plant": 1.5,
	"centrifuge": 1.5, "gun_turret": 1.25, "laser_turret": 1.25, "wall": 1.5, "chest": 1.1,
}
## Gebäude mit Betonfundament
const FOUNDATION := ["burner_drill", "electric_drill", "furnace", "assembler", "lab", "generator", "radar",
	"boiler", "steam_engine", "oil_refinery", "chemical_plant", "centrifuge", "gun_turret", "laser_turret",
	"solar_panel", "pumpjack"]


static func _foundation(r: Node3D, size: Vector2i) -> void:
	var sx := size.x - 0.06
	var sz := size.y - 0.06
	var slab := M.box(r, Vector3(sx, 0.09, sz), M.concrete(), Vector3(0, 0.03, 0))
	slab.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# abgeschrägte Kante
	var edge := M.box(r, Vector3(sx + 0.06, 0.04, sz + 0.06), M.concrete(), Vector3(0, 0.0, 0))
	edge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Ankerbolzen an den Ecken
	var bolt := M.metal(Color(0.35, 0.34, 0.32), 0.8, 0.4)
	for cx in [-1, 1]:
		for cz in [-1, 1]:
			M.cyl(r, 0.025, 0.03, 0.05, bolt, Vector3(cx * (sx * 0.5 - 0.1), 0.095, cz * (sz * 0.5 - 0.1)), Vector3.ZERO, 6)


# ======================================================================
# Gebäude
# ======================================================================
## Bandoberfläche (animierbar über p["belt_mats"])
static func _belt_strip(r: Node3D, p: Dictionary, len: float, x: float, z: float, y := 0.083) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_texture = Gfx.b["belt_straight"]
	m.uv1_scale = Vector3(1.0 / 16.0, 1.0, 1.0)
	m.roughness = 0.85
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var q := PlaneMesh.new()
	q.size = Vector2(len, 0.92)
	M.add(r, q, m, Vector3(x, y, z), Vector3.ZERO, false)
	if not p.has("belt_mats"):
		p["belt_mats"] = []
	p["belt_mats"].append(m)
	M.box(r, Vector3(len, 0.07, 0.96), M.metal(DARK), Vector3(x, 0.035, z))


static func _splitter(r: Node3D, p: Dictionary) -> void:
	# zwei Bänder (z = -0.5 / +0.5) unter einem Gehäuse mit Weiche
	for z in [-0.5, 0.5]:
		_belt_strip(r, p, 1.0, 0.0, z)
	var yel := M.paint(YELLOW)
	M.box(r, Vector3(0.42, 0.34, 1.96), yel, Vector3(0.0, 0.26, 0))
	M.box(r, Vector3(0.36, 0.06, 1.9), M.metal(DARK), Vector3(0.0, 0.46, 0))
	for z in [-0.5, 0.5]:
		M.box(r, Vector3(0.46, 0.2, 0.62), M.metal(Color(0.08, 0.08, 0.09)), Vector3(0.0, 0.14, z))
	# Pfeile oben
	var ar := M.paint(Color(0.1, 0.1, 0.1))
	for z in [-0.5, 0.5]:
		M.box(r, Vector3(0.18, 0.02, 0.05), ar, Vector3(-0.02, 0.5, z))
		M.box(r, Vector3(0.12, 0.02, 0.05), ar, Vector3(0.05, 0.5, z - 0.04), Vector3(0, 0.75, 0))
		M.box(r, Vector3(0.12, 0.02, 0.05), ar, Vector3(0.05, 0.5, z + 0.04), Vector3(0, -0.75, 0))
	var flap := Node3D.new()
	flap.position = Vector3(0.0, 0.47, 0)
	r.add_child(flap)
	M.box(flap, Vector3(0.05, 0.05, 0.5), M.metal(STEEL), Vector3(0, 0, 0.25))
	p["flap"] = flap


static func _underground(r: Node3D, p: Dictionary, mode: String) -> void:
	var yel := M.paint(YELLOW)
	var sgn := 1.0 if mode == "in" else -1.0
	# offener Bandteil auf der Zuführseite, Haube auf der anderen
	_belt_strip(r, p, 0.55, -0.22 * sgn, 0.0)
	var hood := Node3D.new()
	hood.position = Vector3(0.2 * sgn, 0, 0)
	r.add_child(hood)
	M.box(hood, Vector3(0.6, 0.42, 1.0), yel, Vector3(0, 0.21, 0))
	M.box(hood, Vector3(0.05, 0.3, 0.8), M.paint(Color(0.04, 0.04, 0.045)), Vector3(-0.3 * sgn, 0.17, 0))
	M.box(hood, Vector3(0.62, 0.05, 1.02), M.metal(DARK), Vector3(0, 0.43, 0), Vector3(0, 0, -0.25 * sgn))
	for z in [-0.42, 0.42]:
		M.box(hood, Vector3(0.6, 0.04, 0.04), M.paint(Color(0.1, 0.1, 0.1)), Vector3(0, 0.3, z))
	# Pfeil nach unten bzw. oben
	var ar := M.paint(Color(0.1, 0.1, 0.1))
	M.box(hood, Vector3(0.22, 0.02, 0.06), ar, Vector3(0, 0.47, 0))
	M.box(hood, Vector3(0.14, 0.02, 0.05), ar, Vector3(0.06 * sgn, 0.47, -0.05), Vector3(0, 0.75 * sgn, 0))
	M.box(hood, Vector3(0.14, 0.02, 0.05), ar, Vector3(0.06 * sgn, 0.47, 0.05), Vector3(0, -0.75 * sgn, 0))


static func _radar(r: Node3D, p: Dictionary) -> void:
	var grey := M.metal(Color(0.45, 0.47, 0.5))
	M.box(r, Vector3(1.6, 0.25, 1.6), M.metal(Color(0.3, 0.31, 0.33)), Vector3(0, 0.125, 0))
	for x in [-0.6, 0.6]:
		for z in [-0.6, 0.6]:
			M.cyl(r, 0.05, 0.07, 0.9, grey, Vector3(x * 0.7, 0.6, z * 0.7))
	M.cyl(r, 0.18, 0.25, 1.0, grey, Vector3(0, 0.7, 0))
	var head := Node3D.new()
	head.position = Vector3(0, 1.25, 0)
	r.add_child(head)
	M.box(head, Vector3(0.3, 0.25, 0.3), M.paint(YELLOW), Vector3(0, 0, 0))
	# Schüssel (Gitterreflektor)
	var dish := Node3D.new()
	dish.position = Vector3(0.12, 0.35, 0)
	dish.rotation = Vector3(0, 0, 0.55)
	head.add_child(dish)
	var dm := M.metal(Color(0.78, 0.8, 0.83), 0.7, 0.35)
	dm.cull_mode = BaseMaterial3D.CULL_DISABLED
	var sph := SphereMesh.new()
	sph.radius = 0.75
	sph.height = 0.5
	sph.is_hemisphere = true
	sph.radial_segments = 24
	sph.rings = 6
	var dmi := M.add(dish, sph, dm, Vector3.ZERO, Vector3(0, 0, PI * 0.5))
	dmi.scale = Vector3(0.35, 1.0, 1.0)
	M.cyl(dish, 0.02, 0.02, 0.6, M.metal(DARK), Vector3(0.3, 0, 0), Vector3(0, 0, PI * 0.5), 6)
	M.sphere(dish, 0.05, M.emissive(Color(1.0, 0.3, 0.2), 3.0), Vector3(0.6, 0, 0))
	p["head"] = head


static func _chest(r: Node3D, p: Dictionary) -> void:
	M.box(r, Vector3(0.82, 0.5, 0.82), M.metal(Color(0.42, 0.4, 0.37)), Vector3(0, 0.25, 0))
	M.top(r, Gfx.b["chest"], Vector2(1, 1), 0.502)
	for x in [-0.25, 0.25]:
		M.box(r, Vector3(0.1, 0.52, 0.84), M.metal(DARK), Vector3(x, 0.25, 0))


static func _spout(r: Node3D, x: float) -> void:
	M.box(r, Vector3(0.5, 0.12, 0.34), M.metal(STEEL), Vector3(x, 0.32, 0), Vector3(0, 0, -0.35))
	M.box(r, Vector3(0.42, 0.04, 0.24), M.paint(DARK), Vector3(x + 0.02, 0.39, 0), Vector3(0, 0, -0.35))


## Ausgang zum Förderband: Rutsche an der Vorderseite (+X), Reihe des Ausgabefelds.
## size = Größe in Kacheln; bei gerader Größe liegt das Ausgabefeld eine halbe Kachel "links" (−Z).
static func out_z(size: int) -> float:
	return float((size - 1) / 2) + 0.5 - size * 0.5


static func _out_port(r: Node3D, size: int, edge: float, h := 0.3) -> void:
	var z := out_z(size)
	var frame := M.metal(Color(0.3, 0.31, 0.33), 0.6, 0.45)
	var port := Node3D.new()
	port.position = Vector3(edge, 0, z)
	r.add_child(port)
	# Gehäuse der Rutsche
	M.box(port, Vector3(0.34, h + 0.1, 0.56), frame, Vector3(0.05, (h + 0.1) * 0.5, 0))
	M.box(port, Vector3(0.05, h - 0.06, 0.4), M.paint(Color(0.03, 0.03, 0.035)), Vector3(0.22, h * 0.5, 0))
	# Ausgaberampe zum Band
	M.box(port, Vector3(0.34, 0.03, 0.42), M.metal(STEEL), Vector3(0.36, 0.1, 0), Vector3(0, 0, -0.3))
	for zz in [-0.22, 0.22]:
		M.box(port, Vector3(0.36, 0.1, 0.025), frame, Vector3(0.36, 0.14, zz), Vector3(0, 0, -0.3))
	# Warnstreifen + Pfeil oben
	M.box(port, Vector3(0.3, 0.02, 0.5), M.paint(YELLOW), Vector3(0.05, h + 0.11, 0))
	var arrow := M.paint(Color(0.08, 0.08, 0.08))
	M.box(port, Vector3(0.14, 0.025, 0.06), arrow, Vector3(0.0, h + 0.12, 0))
	M.box(port, Vector3(0.12, 0.025, 0.05), arrow, Vector3(0.1, h + 0.12, -0.05), Vector3(0, 0.75, 0))
	M.box(port, Vector3(0.12, 0.025, 0.05), arrow, Vector3(0.1, h + 0.12, 0.05), Vector3(0, -0.75, 0))


static func _burner_drill(r: Node3D, p: Dictionary) -> void:
	var iron := M.metal(Color(0.24, 0.23, 0.22), 0.75, 0.5)
	var rust := M.metal(RUST, 0.45, 0.7)
	var steel := M.metal(STEEL, 0.8, 0.35)
	# Grundrahmen aus Stahlträgern
	for z in [-0.75, 0.75]:
		M.box(r, Vector3(1.86, 0.16, 0.14), rust, Vector3(0, 0.08, z))
		M.box(r, Vector3(1.86, 0.03, 0.26), rust, Vector3(0, 0.16, z))
	for x in [-0.8, 0.0, 0.8]:
		M.box(r, Vector3(0.12, 0.12, 1.4), rust, Vector3(x, 0.1, 0))
	M.box(r, Vector3(1.7, 0.04, 1.2), M.metal(Color(0.35, 0.35, 0.36), 0.7, 0.4), Vector3(0, 0.18, 0.12))
	# Feuerkessel (hinten): stehender Zylinder mit Bändern, Feuertür, Schornstein
	var boiler := Vector3(0.35, 0, -0.55)
	M.cyl(r, 0.34, 0.36, 0.8, iron, boiler + Vector3(0, 0.6, 0), Vector3.ZERO, 16)
	for y in [0.3, 0.6, 0.92]:
		M.cyl(r, 0.37, 0.37, 0.04, rust, boiler + Vector3(0, y, 0), Vector3.ZERO, 16)
	M.cyl(r, 0.37, 0.3, 0.14, iron, boiler + Vector3(0, 1.07, 0), Vector3.ZERO, 16)
	var win := M.emissive_unique(Color(1.0, 0.45, 0.1), 0.0)
	M.box(r, Vector3(0.24, 0.2, 0.06), M.metal(Color(0.1, 0.1, 0.1)), boiler + Vector3(0, 0.45, 0.34))
	M.box(r, Vector3(0.16, 0.08, 0.02), win, boiler + Vector3(0, 0.48, 0.375))
	p["glow_mat"] = win
	M.cyl(r, 0.07, 0.08, 0.9, iron, boiler + Vector3(0.12, 1.55, 0), Vector3.ZERO, 10)
	M.cyl(r, 0.11, 0.08, 0.08, iron, boiler + Vector3(0.12, 2.02, 0), Vector3.ZERO, 10)
	p["smoke"] = M.particles(r, boiler + Vector3(0.12, 2.1, 0), "smoke")
	# Getriebe + Schwungrad
	M.box(r, Vector3(0.36, 0.3, 0.3), iron, Vector3(-0.35, 0.35, -0.55))
	M.cyl(r, 0.28, 0.28, 0.06, steel, Vector3(-0.35, 0.45, -0.75), Vector3(PI * 0.5, 0, 0), 18)
	M.cyl(r, 0.05, 0.05, 0.4, steel, Vector3(-0.35, 0.45, -0.6), Vector3(PI * 0.5, 0, 0), 8)
	# Bohrturm: vier schräge Beine mit Kreuzstreben, Kronenblock
	var tower := Node3D.new()
	tower.position = Vector3(0, 0.18, 0.35)
	r.add_child(tower)
	var leg_h := 1.5
	for cx in [-1, 1]:
		for cz in [-1, 1]:
			var a := Vector3(cx * 0.42, 0, cz * 0.32)
			var t := Vector3(cx * 0.12, leg_h, cz * 0.1)
			_beam(tower, a, t, 0.06, iron)
	for lv in [0.45, 0.95]:
		var w := lerpf(0.84, 0.24, lv / leg_h)
		var d := lerpf(0.64, 0.2, lv / leg_h)
		M.box(tower, Vector3(w, 0.04, 0.04), iron, Vector3(0, lv, d * 0.5))
		M.box(tower, Vector3(w, 0.04, 0.04), iron, Vector3(0, lv, -d * 0.5))
		M.box(tower, Vector3(0.04, 0.04, d), iron, Vector3(w * 0.5, lv, 0))
		M.box(tower, Vector3(0.04, 0.04, d), iron, Vector3(-w * 0.5, lv, 0))
	M.box(tower, Vector3(0.36, 0.1, 0.3), M.paint(YELLOW.darkened(0.2)), Vector3(0, leg_h + 0.04, 0))
	M.cyl(tower, 0.1, 0.1, 0.05, steel, Vector3(0, leg_h + 0.12, 0), Vector3(PI * 0.5, 0, 0), 12)
	# Bohrgestänge (dreht sich)
	var bit := Node3D.new()
	tower.add_child(bit)
	M.cyl(bit, 0.045, 0.045, leg_h, steel, Vector3(0, leg_h * 0.5, 0), Vector3.ZERO, 8)
	M.cyl(bit, 0.12, 0.12, 0.1, M.metal(DARK), Vector3(0, 0.55, 0), Vector3.ZERO, 6)
	for k in 3:
		M.box(bit, Vector3(0.36, 0.04, 0.06), steel, Vector3(0, 0.08 + k * 0.06, 0), Vector3(0, k * 1.05, 0))
	p["spin"] = bit
	_out_port(r, 2, 0.86, 0.36)
	p["light"] = M.light(r, Vector3(0.35, 0.6, -0.1), Color(1.0, 0.5, 0.15), 3.0)


static func _electric_drill(r: Node3D, p: Dictionary) -> void:
	M.box(r, Vector3(2.8, 0.3, 2.8), M.metal(BLUEGREY), Vector3(0, 0.15, 0))
	M.top(r, Gfx.b["electric_drill"], Vector2(3, 3), 0.302)
	for x in [-1.15, 1.15]:
		for z in [-1.15, 1.15]:
			M.box(r, Vector3(0.36, 1.5, 0.36), M.metal(BLUEGREY.darkened(0.2)), Vector3(x, 0.75, z))
	for z in [-1.15, 1.15]:
		M.box(r, Vector3(2.66, 0.18, 0.2), M.metal(BLUEGREY.darkened(0.3)), Vector3(0, 1.45, z))
	M.box(r, Vector3(0.2, 0.18, 2.5), M.metal(BLUEGREY.darkened(0.3)), Vector3(0, 1.45, 0))
	# Motor oben
	M.box(r, Vector3(0.9, 0.45, 0.8), M.metal(Color(0.25, 0.28, 0.32)), Vector3(0, 1.75, 0))
	M.box(r, Vector3(0.3, 0.2, 0.2), M.paint(YELLOW), Vector3(0.3, 2.0, 0.2))
	var bit := Node3D.new()
	bit.position = Vector3(0, 0.3, 0.0)
	r.add_child(bit)
	M.cyl(bit, 0.12, 0.12, 1.2, M.metal(STEEL), Vector3(0, 0.6, 0))
	for k in 4:
		M.box(bit, Vector3(1.4, 0.06, 0.14), M.metal(STEEL.lightened(0.1)), Vector3(0, 0.12 + k * 0.07, 0), Vector3(0, k * 0.8, 0))
	p["spin"] = bit
	var lamp := M.emissive_unique(Color(0.3, 1.0, 0.4), 0.0)
	M.sphere(r, 0.08, lamp, Vector3(1.15, 1.55, 1.15))
	p["lamp"] = lamp
	_out_port(r, 3, 1.36, 0.3)
	_cabinet(r, Vector3(-1.42, 0, 0.55), -PI * 0.5, p)


static func _furnace(r: Node3D, p: Dictionary) -> void:
	# Gemauerter Schmelzofen: Natursteinkörper, Stahlbänder, Eckwinkel, Schornstein, gusseiserne Tür
	var stone := M.masonry()
	var iron := M.metal(Color(0.2, 0.19, 0.18), 0.75, 0.5)
	var body := M.cyl(r, 0.66, 0.86, 1.05, stone, Vector3(0, 0.525, 0), Vector3(0, PI * 0.25, 0), 4)
	body.scale = Vector3(1.0, 1.0, 1.0)
	# Stahlbänder
	for y in [0.18, 0.62, 1.0]:
		var w := lerpf(0.86, 0.66, y / 1.05) * 1.414 + 0.03
		M.box(r, Vector3(w, 0.06, w), iron, Vector3(0, y, 0))
	# Eckwinkel
	for cx in [-1, 1]:
		for cz in [-1, 1]:
			var bar := M.box(r, Vector3(0.07, 1.08, 0.07), iron, Vector3(cx * 0.53, 0.53, cz * 0.53))
			bar.rotation = Vector3(-cz * 0.135, 0, cx * 0.135)
	# Abdeckplatte mit Gichtöffnung
	M.box(r, Vector3(0.98, 0.08, 0.98), iron, Vector3(0, 1.08, 0))
	M.cyl(r, 0.26, 0.28, 0.06, M.paint(Color(0.04, 0.035, 0.03)), Vector3(0, 1.13, 0), Vector3.ZERO, 14)
	var fire := M.emissive_unique(Color(1.0, 0.45, 0.1), 0.0)
	M.cyl(r, 0.22, 0.22, 0.02, fire, Vector3(0, 1.15, 0), Vector3.ZERO, 14)
	# Schornstein hinten links
	var chim := Vector3(-0.32, 0, -0.32)
	M.cyl(r, 0.13, 0.15, 1.0, stone, chim + Vector3(0, 1.55, 0), Vector3.ZERO, 8)
	M.cyl(r, 0.17, 0.17, 0.08, iron, chim + Vector3(0, 2.07, 0), Vector3.ZERO, 10)
	# Tür (Süden = +Z): Rahmen, Türblatt mit Sichtfenster, Scharniere, Griff
	M.box(r, Vector3(0.6, 0.55, 0.08), iron, Vector3(0, 0.36, 0.76))
	M.box(r, Vector3(0.48, 0.44, 0.04), M.metal(Color(0.12, 0.11, 0.1), 0.8, 0.55), Vector3(0, 0.36, 0.81))
	M.box(r, Vector3(0.3, 0.1, 0.02), fire, Vector3(0, 0.42, 0.835))
	for y in [0.22, 0.5]:
		M.box(r, Vector3(0.06, 0.05, 0.06), iron, Vector3(-0.26, y, 0.83))
	M.box(r, Vector3(0.12, 0.03, 0.04), M.metal(STEEL, 0.8, 0.3), Vector3(0.17, 0.3, 0.85))
	# Ascheklappe
	M.box(r, Vector3(0.4, 0.1, 0.05), iron, Vector3(0, 0.08, 0.82))
	p["glow_mat"] = fire
	p["fire"] = M.particles(r, chim + Vector3(0, 2.1, 0), "fire")
	p["smoke"] = M.particles(r, chim + Vector3(0, 2.2, 0), "smoke")
	p["light"] = M.light(r, Vector3(0, 0.6, 1.2), Color(1.0, 0.5, 0.15), 4.0)
	_out_port(r, 2, 0.78, 0.34)


## Träger von a nach b (quadratischer Querschnitt)
static func _beam(r: Node3D, a: Vector3, b: Vector3, th: float, mat: Material) -> MeshInstance3D:
	var mi := M.box(r, Vector3(th, a.distance_to(b), th), mat, (a + b) * 0.5)
	var y := (b - a).normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	mi.basis = Basis(x, y, x.cross(y).normalized())
	return mi


## Schaltschrank mit Display und Kabelkanal (Detail für Maschinen)
static func _cabinet(r: Node3D, pos: Vector3, rot_y: float, p: Dictionary) -> void:
	var cab := Node3D.new()
	cab.position = pos
	cab.rotation.y = rot_y
	r.add_child(cab)
	var body := M.metal(Color(0.62, 0.63, 0.6), 0.3, 0.5)
	M.box(cab, Vector3(0.36, 0.55, 0.16), body, Vector3(0, 0.3, 0))
	M.box(cab, Vector3(0.38, 0.03, 0.2), M.metal(DARK), Vector3(0, 0.59, 0))
	var scr := M.emissive_unique(Color(0.35, 0.85, 0.55), 0.0)
	M.box(cab, Vector3(0.18, 0.1, 0.01), scr, Vector3(0, 0.42, 0.085))
	for i in 3:
		M.cyl(cab, 0.015, 0.015, 0.02, M.emissive([Color(0.9, 0.2, 0.15), Color(0.95, 0.75, 0.2), Color(0.3, 0.9, 0.3)][i], 1.5), Vector3(-0.08 + i * 0.08, 0.26, 0.085), Vector3(PI * 0.5, 0, 0), 6)
	M.box(cab, Vector3(0.05, 0.05, 0.4), M.metal(DARK), Vector3(0.12, 0.05, -0.25))
	if not p.has("screens"):
		p["screens"] = []
	p["screens"].append(scr)


static func _assembler(r: Node3D, p: Dictionary) -> void:
	M.box(r, Vector3(2.85, 0.5, 2.85), M.metal(Color(0.42, 0.44, 0.46)), Vector3(0, 0.25, 0))
	M.top(r, Gfx.b["assembler"], Vector2(3, 3), 0.502)
	for x in [-1.18, 1.18]:
		for z in [-1.18, 1.18]:
			M.box(r, Vector3(0.42, 1.0, 0.42), M.metal(Color(0.36, 0.37, 0.39)), Vector3(x, 0.5, z))
			M.box(r, Vector3(0.44, 0.1, 0.44), M.paint(YELLOW), Vector3(x, 1.02, z))
	M.cyl(r, 0.95, 1.0, 0.6, M.metal(Color(0.5, 0.52, 0.55)), Vector3(0, 0.8, 0))
	_out_port(r, 3, 1.36, 0.42)
	M.cyl(r, 0.82, 0.82, 0.05, M.glass(Color(0.5, 0.75, 1.0), 0.35), Vector3(0, 1.12, 0))
	var arm := Node3D.new()
	arm.position = Vector3(0, 1.2, 0)
	r.add_child(arm)
	for a in [0.0, PI * 0.5]:
		M.box(arm, Vector3(1.5, 0.1, 0.16), M.metal(STEEL), Vector3.ZERO, Vector3(0, a, 0))
	M.cyl(arm, 0.18, 0.2, 0.16, M.paint(YELLOW), Vector3(0, 0.05, 0))
	p["spin"] = arm
	var icon := Sprite3D.new()
	icon.pixel_size = 0.012
	icon.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	icon.position = Vector3(0, 1.75, 0)
	r.add_child(icon)
	p["icon"] = icon
	var lamp := M.emissive_unique(Color(0.3, 1.0, 0.4), 0.0)
	M.sphere(r, 0.09, lamp, Vector3(1.18, 1.15, -1.18))
	p["lamp"] = lamp
	_cabinet(r, Vector3(-1.42, 0, 0.6), -PI * 0.5, p)
	# Rohr- und Kabelführung an der Rückseite
	var pipe := M.metal(PIPE_COL, 0.7, 0.35)
	M.cyl(r, 0.06, 0.06, 2.2, pipe, Vector3(0, 0.75, -1.42), Vector3(0, 0, PI * 0.5), 10)
	M.cyl(r, 0.04, 0.04, 2.2, M.paint(Color(0.55, 0.15, 0.1)), Vector3(0, 0.6, -1.42), Vector3(0, 0, PI * 0.5), 8)


static func _lab(r: Node3D, p: Dictionary) -> void:
	M.box(r, Vector3(2.8, 0.4, 2.8), M.metal(Color(0.36, 0.38, 0.42)), Vector3(0, 0.2, 0))
	M.top(r, Gfx.b["lab"], Vector2(3, 3), 0.402)
	for x in [-1.15, 1.15]:
		for z in [-1.15, 1.15]:
			M.cyl(r, 0.16, 0.2, 0.7, M.metal(Color(0.3, 0.32, 0.36)), Vector3(x, 0.55, z))
	M.cyl(r, 1.0, 1.05, 0.18, M.metal(STEEL), Vector3(0, 0.48, 0))
	var core := Node3D.new()
	core.position = Vector3(0, 0.9, 0)
	r.add_child(core)
	var glow := M.emissive_unique(Color(0.4, 0.8, 1.0), 0.5)
	for k in 3:
		var c := M.capsule(core, 0.08, 0.55, glow, Vector3(cos(k * TAU / 3) * 0.35, 0, sin(k * TAU / 3) * 0.35), Vector3(0, 0, 0.5))
		c.rotation.y = -k * TAU / 3
	M.sphere(core, 0.16, glow)
	p["spin"] = core
	p["glow_mat"] = glow
	M.sphere(r, 0.98, M.glass(Color(0.45, 0.75, 1.0), 0.28), Vector3(0, 0.55, 0), Vector3.ONE, true)
	p["light"] = M.light(r, Vector3(0, 1.4, 0), Color(0.4, 0.75, 1.0), 4.0)
	_cabinet(r, Vector3(-1.42, 0, 0.8), -PI * 0.5, p)


static func _generator(r: Node3D, p: Dictionary) -> void:
	# kanonisch 2 (x) × 3 (z)
	M.box(r, Vector3(1.9, 0.3, 2.9), M.metal(Color(0.32, 0.32, 0.34)), Vector3(0, 0.15, 0))
	M.cyl(r, 0.55, 0.55, 2.2, M.metal(RUST, 0.45, 0.55), Vector3(-0.35, 0.85, -0.1), Vector3(PI * 0.5, 0, 0), 24)
	for z in [-0.8, -0.1, 0.6]:
		M.cyl(r, 0.57, 0.57, 0.08, M.metal(DARK), Vector3(-0.35, 0.85, z), Vector3(PI * 0.5, 0, 0), 24)
	# Feuerbox
	M.box(r, Vector3(1.0, 0.6, 0.5), M.metal(Color(0.22, 0.22, 0.23)), Vector3(-0.35, 0.6, 1.15))
	var fire := M.emissive_unique(Color(1.0, 0.45, 0.1), 0.0)
	M.box(r, Vector3(0.6, 0.22, 0.02), fire, Vector3(-0.35, 0.55, 1.41))
	p["glow_mat"] = fire
	# Schornstein
	M.cyl(r, 0.16, 0.2, 1.9, M.metal(DARK), Vector3(0.5, 1.1, -1.0))
	p["smoke"] = M.particles(r, Vector3(0.5, 2.1, -1.0), "smoke")
	# Kolben & Schwungrad
	M.box(r, Vector3(0.6, 0.5, 0.7), M.metal(Color(0.3, 0.31, 0.33)), Vector3(0.55, 0.55, 0.0))
	var wheel := Node3D.new()
	wheel.position = Vector3(0.55, 0.75, 0.85)
	r.add_child(wheel)
	M.cyl(wheel, 0.5, 0.5, 0.1, M.metal(DARK), Vector3.ZERO, Vector3(0, 0, PI * 0.5), 24)
	M.box(wheel, Vector3(0.12, 0.9, 0.12), M.paint(YELLOW), Vector3.ZERO)
	p["wheel"] = wheel
	p["light"] = M.light(r, Vector3(-0.35, 0.7, 1.6), Color(1.0, 0.5, 0.15), 4.0)


static func _solar(r: Node3D, p: Dictionary) -> void:
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			M.box(r, Vector3(0.1, 0.5, 0.1), M.metal(STEEL), Vector3(x, 0.25, z))
	var panel := Node3D.new()
	panel.position = Vector3(0, 0.55, 0)
	panel.rotation = Vector3(-0.18, 0, 0)
	r.add_child(panel)
	M.box(panel, Vector3(2.9, 0.08, 2.9), M.metal(Color(0.6, 0.62, 0.65)), Vector3.ZERO)
	M.top(panel, Gfx.b["solar_panel"], Vector2(3, 3), 0.042)


static func _pole(r: Node3D, p: Dictionary) -> void:
	var wood := M.textured("res://assets/tex3d/bark.png", Color(0.9, 0.85, 0.8), 2.0)
	M.box(r, Vector3(0.35, 0.12, 0.35), M.paint(Color(0.5, 0.5, 0.48)), Vector3(0, 0.06, 0))
	M.cyl(r, 0.06, 0.08, 2.3, wood, Vector3(0, 1.15, 0), Vector3.ZERO, 10)
	M.box(r, Vector3(0.85, 0.08, 0.09), wood, Vector3(0, 2.2, 0))
	for x in [-0.36, 0.36]:
		M.cyl(r, 0.04, 0.06, 0.12, M.glass(Color(0.75, 0.95, 0.9), 0.9), Vector3(x, 2.3, 0))


static func _inserter(r: Node3D, p: Dictionary, burner := false) -> void:
	var body_col := Color(0.78, 0.2, 0.16) if burner else Color(0.9, 0.66, 0.16)
	var paint := M.paint(body_col, 0.45)
	var dark := M.metal(DARK)
	var steel := M.metal(STEEL)
	# Zahnrad-Sockel im Stil des 2100-Packs
	M.cyl(r, 0.3, 0.34, 0.08, paint, Vector3(0, 0.04, 0), Vector3.ZERO, 20)
	for k in 8:
		var a := k * TAU / 8
		M.box(r, Vector3(0.12, 0.07, 0.1), dark, Vector3(cos(a) * 0.36, 0.035, sin(a) * 0.36), Vector3(0, -a, 0))
	M.cyl(r, 0.25, 0.29, 0.1, dark, Vector3(0, 0.12, 0))
	if burner:
		# kleine Brennkammer mit Glut und Schornstein
		M.box(r, Vector3(0.22, 0.2, 0.3), M.metal(Color(0.2, 0.19, 0.18)), Vector3(0, 0.16, 0.3))
		var glow := M.emissive_unique(Color(1.0, 0.45, 0.1), 0.0)
		M.box(r, Vector3(0.14, 0.06, 0.02), glow, Vector3(0, 0.15, 0.455))
		p["glow_mat"] = glow
		M.cyl(r, 0.035, 0.04, 0.3, dark, Vector3(0.08, 0.38, 0.36))
	# Drehkranz
	var turret := Node3D.new()
	turret.position = Vector3(0, 0.18, 0)
	r.add_child(turret)
	M.cyl(turret, 0.2, 0.23, 0.12, paint, Vector3(0, 0.06, 0), Vector3.ZERO, 16)
	M.box(turret, Vector3(0.16, 0.18, 0.26), paint, Vector3(0, 0.2, 0))
	# Schulter (Achse quer)
	var shoulder := Node3D.new()
	shoulder.position = Vector3(0, 0.26, 0)
	turret.add_child(shoulder)
	M.cyl(shoulder, 0.07, 0.07, 0.3, dark, Vector3.ZERO, Vector3(PI * 0.5, 0, 0), 12)
	# Oberarm (zwei Wangen)
	for z in [-0.06, 0.06]:
		M.box(shoulder, Vector3(ARM_L1, 0.07, 0.035), paint, Vector3(ARM_L1 * 0.5, 0, z))
	M.cyl(shoulder, 0.02, 0.02, ARM_L1 * 0.9, steel, Vector3(ARM_L1 * 0.5, 0.05, 0), Vector3(0, 0, PI * 0.5), 6)
	var elbow := Node3D.new()
	elbow.position = Vector3(ARM_L1, 0, 0)
	shoulder.add_child(elbow)
	M.cyl(elbow, 0.055, 0.055, 0.2, dark, Vector3.ZERO, Vector3(PI * 0.5, 0, 0), 12)
	M.box(elbow, Vector3(ARM_L2, 0.055, 0.06), paint, Vector3(ARM_L2 * 0.5, 0, 0))
	var wrist := Node3D.new()
	wrist.position = Vector3(ARM_L2, 0, 0)
	elbow.add_child(wrist)
	M.sphere(wrist, 0.045, dark)
	# Greifer (zeigt nach unten)
	M.box(wrist, Vector3(0.1, 0.05, 0.16), dark, Vector3(0, -0.05, 0))
	var fingers := []
	for side in [-1, 1]:
		var f := Node3D.new()
		f.position = Vector3(0, -0.07, side * 0.05)
		wrist.add_child(f)
		M.box(f, Vector3(0.05, 0.11, 0.022), steel, Vector3(0, -0.055, 0))
		M.box(f, Vector3(0.05, 0.022, 0.035), steel, Vector3(0, -0.105, -side * 0.012))
		fingers.append(f)
	var item := Sprite3D.new()
	item.pixel_size = 0.0045
	item.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	item.position = Vector3(0, -0.15, 0)
	wrist.add_child(item)
	p["turret"] = turret
	p["shoulder"] = shoulder
	p["elbow"] = elbow
	p["wrist"] = wrist
	p["fingers"] = fingers
	p["item"] = item
	p["claw"] = 1.0


const ARM_L1 := 0.46
const ARM_L2 := 0.46
const ARM_SH := 0.44      # Schulterhöhe über dem Boden


## Greifarm bewegen: Drehen (Phase), Absenken an den Enden, Greifer auf/zu
static func update_inserter(p: Dictionary, b, dt: float) -> void:
	var ph: float = b.phase
	# zuerst anheben, dann drehen, dann absenken
	var rot := smoothstep(0.12, 0.88, ph)
	p["turret"].rotation.y = PI - PI * rot
	var up := sin(ph * PI)
	up = clampf(up * 1.6, 0.0, 1.0)
	var reach := lerpf(0.98, 0.58, up)
	var height := lerpf(0.32, 0.72, up)      # Handgelenk über dem Boden
	# 2-Gelenk-IK in der Armebene
	var dx := reach
	var dy := height - ARM_SH
	var d := clampf(sqrt(dx * dx + dy * dy), 0.05, ARM_L1 + ARM_L2 - 0.002)
	var c2 := clampf((d * d - ARM_L1 * ARM_L1 - ARM_L2 * ARM_L2) / (2.0 * ARM_L1 * ARM_L2), -1.0, 1.0)
	var a2 := acos(c2)
	var a1 := atan2(dy, dx) + atan2(ARM_L2 * sin(a2), ARM_L1 + ARM_L2 * cos(a2))
	p["shoulder"].rotation.z = a1
	p["elbow"].rotation.z = -a2
	p["wrist"].rotation.z = -(a1 - a2)
	# Greifer
	var target_open: float = b.claw_open()
	p["claw"] = move_toward(p["claw"], target_open, dt * 10.0)
	var o: float = p["claw"]
	var fs: Array = p["fingers"]
	fs[0].position.z = -0.035 - o * 0.04
	fs[1].position.z = 0.035 + o * 0.04
	fs[0].rotation.x = -o * 0.25
	fs[1].rotation.x = o * 0.25
	var it: Sprite3D = p["item"]
	if b.hand != "":
		it.texture = Gfx.icon(b.hand)
		it.visible = true
	else:
		it.visible = false
	if p.has("glow_mat"):
		p["glow_mat"].emission_energy_multiplier = (2.0 + sin(Time.get_ticks_msec() * 0.01)) if b.has_fuel() else 0.0


# ======================================================================
# Spielfigur: Astronaut im Raumanzug (Blickrichtung +X, Höhe ca. 1,5)
# ======================================================================
static func _suit_mat(col := Color(0.78, 0.78, 0.76)) -> StandardMaterial3D:
	var key := "suit_%s" % col.to_html()
	if not M._cache.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.albedo_texture = M.tex("res://assets/tex3d/fabric.png")
		m.normal_enabled = true
		m.normal_texture = M.tex("res://assets/tex3d/fabric_n.png")
		m.normal_scale = 0.8
		m.uv1_triplanar = true
		m.uv1_scale = Vector3(3.5, 3.5, 3.5)
		m.roughness = 0.82
		m.metallic = 0.0
		M._cache[key] = m
	return M._cache[key]


static func _hard_mat(col: Color, rough := 0.3, metal := 0.1) -> StandardMaterial3D:
	var key := "hard_%s_%f" % [col.to_html(), rough]
	if not M._cache.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.roughness = rough
		m.metallic = metal
		m.clearcoat_enabled = true
		m.clearcoat = 0.4
		M._cache[key] = m
	return M._cache[key]


## Verjüngtes Glied (Zylinder mit runden Enden) entlang -Y, Länge l
static func _limb(parent: Node3D, r_top: float, r_bot: float, l: float, mat: Material) -> void:
	M.cyl(parent, r_top, r_bot, l, mat, Vector3(0, -l * 0.5, 0), Vector3.ZERO, 14)
	M.sphere(parent, r_top, mat, Vector3.ZERO)
	M.sphere(parent, r_bot, mat, Vector3(0, -l, 0))


## Faltenbalg-Ringe an Gelenken
static func _bellows(parent: Node3D, r: float, n: int, y0: float, step: float, mat: Material) -> void:
	for i in n:
		var t := TorusMesh.new()
		t.inner_radius = r * 0.72
		t.outer_radius = r * 1.05
		t.rings = 14
		t.ring_segments = 6
		M.add(parent, t, mat, Vector3(0, y0 - i * step, 0))


static func player() -> Dictionary:
	var r := Node3D.new()
	var p := {"root": r}
	var suit := _suit_mat()
	var suit_dark := _suit_mat(Color(0.6, 0.6, 0.6))
	var hard := _hard_mat(Color(0.82, 0.82, 0.83), 0.3)
	var grey := M.metal(Color(0.5, 0.52, 0.55), 0.6, 0.35)
	var dark := _hard_mat(Color(0.12, 0.12, 0.13), 0.45)
	var orange := _hard_mat(Color(0.95, 0.45, 0.08), 0.5)
	var blue := _hard_mat(Color(0.15, 0.3, 0.65), 0.4)

	var pelvis := Node3D.new()
	pelvis.position = Vector3(0, 0.74, 0)
	r.add_child(pelvis)
	p["pelvis"] = pelvis
	# Hüfte / Gürtel
	M.sphere(pelvis, 0.17, suit, Vector3(0, 0.0, 0), Vector3(0.85, 0.75, 1.2))
	var belt := TorusMesh.new()
	belt.inner_radius = 0.13
	belt.outer_radius = 0.175
	M.add(pelvis, belt, grey, Vector3(0, 0.06, 0)).scale = Vector3(0.85, 1.0, 1.15)

	# ---------- Beine ----------
	for side in [-1, 1]:
		var hip := Node3D.new()
		hip.position = Vector3(0, -0.03, side * 0.115)
		pelvis.add_child(hip)
		_limb(hip, 0.105, 0.085, 0.34, suit)
		_bellows(hip, 0.088, 2, -0.3, 0.035, suit_dark)
		var knee := Node3D.new()
		knee.position = Vector3(0, -0.36, 0)
		hip.add_child(knee)
		M.sphere(knee, 0.088, suit_dark, Vector3(0.02, 0, 0), Vector3(1.1, 1.0, 1.0))
		_limb(knee, 0.085, 0.075, 0.3, suit)
		var ring := TorusMesh.new()
		ring.inner_radius = 0.065
		ring.outer_radius = 0.09
		M.add(knee, ring, grey, Vector3(0, -0.3, 0))
		var ankle := Node3D.new()
		ankle.position = Vector3(0, -0.33, 0)
		knee.add_child(ankle)
		# Stiefel
		var boot := _hard_mat(Color(0.55, 0.56, 0.58), 0.6)
		M.sphere(ankle, 0.095, boot, Vector3(0.0, 0.0, 0), Vector3(1.1, 0.95, 1.0))
		M.box(ankle, Vector3(0.26, 0.1, 0.16), boot, Vector3(0.05, -0.05, 0))
		M.box(ankle, Vector3(0.29, 0.04, 0.17), dark, Vector3(0.05, -0.11, 0))
		M.sphere(ankle, 0.08, boot, Vector3(0.16, -0.05, 0), Vector3(1.0, 0.65, 1.0))
		p["hip_%d" % side] = hip
		p["knee_%d" % side] = knee
		p["ankle_%d" % side] = ankle

	# ---------- Oberkörper ----------
	var torso := Node3D.new()
	torso.position = Vector3(0, 0.08, 0)
	pelvis.add_child(torso)
	p["torso"] = torso
	var chest := Node3D.new()
	torso.add_child(chest)
	p["chest"] = chest
	M.cyl(chest, 0.18, 0.15, 0.24, suit, Vector3(0, 0.1, 0), Vector3.ZERO, 16).scale = Vector3(0.9, 1, 1.25)
	# harter Oberkörperpanzer (HUT)
	M.sphere(chest, 0.23, hard, Vector3(0, 0.34, 0), Vector3(0.8, 0.85, 1.2))
	M.cyl(chest, 0.2, 0.17, 0.12, hard, Vector3(0, 0.22, 0), Vector3.ZERO, 16).scale = Vector3(0.85, 1, 1.2)
	# Brust-Kontrollpanel (DCM)
	M.box(chest, Vector3(0.09, 0.1, 0.2), dark, Vector3(0.2, 0.3, 0))
	M.box(chest, Vector3(0.02, 0.06, 0.14), grey, Vector3(0.245, 0.31, 0))
	for i in 3:
		M.sphere(chest, 0.012, M.emissive([Color(0.3, 1, 0.4), Color(1, 0.7, 0.1), Color(0.3, 0.6, 1)][i], 4.0), Vector3(0.26, 0.33, -0.04 + i * 0.04))
	M.cyl(chest, 0.018, 0.018, 0.05, orange, Vector3(0.26, 0.27, 0.05), Vector3(0, 0, PI * 0.5), 8)
	# Schläuche vom Panel zum Rucksack
	for side in [-1, 1]:
		M.cyl(chest, 0.015, 0.015, 0.36, _hard_mat(Color(0.2, 0.35, 0.7), 0.5), Vector3(0.02, 0.24, side * 0.17), Vector3(0, 0, 1.25), 8)
	# Lebenserhaltungs-Rucksack (PLSS)
	var pack := Node3D.new()
	pack.position = Vector3(-0.26, 0.32, 0)
	chest.add_child(pack)
	M.box(pack, Vector3(0.2, 0.5, 0.44), _hard_mat(Color(0.72, 0.73, 0.75), 0.4), Vector3.ZERO)
	M.box(pack, Vector3(0.22, 0.07, 0.46), grey, Vector3(0, 0.22, 0))
	M.box(pack, Vector3(0.22, 0.05, 0.46), grey, Vector3(0, -0.23, 0))
	M.box(pack, Vector3(0.012, 0.3, 0.36), _hard_mat(Color(0.62, 0.63, 0.66), 0.5), Vector3(-0.103, 0.0, 0))
	for z in [-0.12, 0.12]:
		M.cyl(pack, 0.035, 0.035, 0.36, grey, Vector3(-0.115, 0.0, z), Vector3.ZERO, 10)
	M.box(pack, Vector3(0.01, 0.06, 0.2), orange, Vector3(-0.112, 0.1, 0))
	M.box(pack, Vector3(0.012, 0.03, 0.06), M.emissive(Color(0.3, 1.0, 0.45), 3.0), Vector3(-0.112, -0.1, 0.1))
	M.cyl(pack, 0.012, 0.012, 0.16, grey, Vector3(-0.02, 0.32, 0.15), Vector3.ZERO, 6)
	# Schulterpads
	for side in [-1, 1]:
		M.sphere(chest, 0.095, hard, Vector3(0, 0.43, side * 0.23), Vector3(1.1, 0.75, 1.0))
		M.box(chest, Vector3(0.1, 0.025, 0.09), orange, Vector3(0, 0.49, side * 0.24))

	# ---------- Arme ----------
	for side in [-1, 1]:
		var sh := Node3D.new()
		sh.position = Vector3(0, 0.41, side * 0.29)
		chest.add_child(sh)
		_limb(sh, 0.082, 0.07, 0.25, suit)
		# Ärmelstreifen
		var band := TorusMesh.new()
		band.inner_radius = 0.07
		band.outer_radius = 0.085
		M.add(sh, band, orange if side > 0 else blue, Vector3(0, -0.08, 0))
		var el := Node3D.new()
		el.position = Vector3(0, -0.27, 0)
		sh.add_child(el)
		_bellows(el, 0.07, 2, 0.01, 0.03, suit_dark)
		_limb(el, 0.068, 0.058, 0.22, suit)
		var wr := TorusMesh.new()
		wr.inner_radius = 0.05
		wr.outer_radius = 0.075
		M.add(el, wr, grey, Vector3(0, -0.23, 0))
		var hand := Node3D.new()
		hand.position = Vector3(0, -0.27, 0)
		el.add_child(hand)
		# Handschuh
		var glove := _suit_mat(Color(0.7, 0.7, 0.7))
		M.sphere(hand, 0.062, glove, Vector3(0.01, -0.035, 0), Vector3(0.7, 1.15, 1.0))
		M.sphere(hand, 0.026, glove, Vector3(0.045, -0.015, side * 0.045), Vector3(1, 1.6, 1))
		M.sphere(hand, 0.05, dark, Vector3(-0.012, -0.04, 0), Vector3(0.45, 1.0, 0.9))
		p["sh_%d" % side] = sh
		p["el_%d" % side] = el
		p["hand_%d" % side] = hand

	# Spitzhacke in der rechten Hand
	var pick := Node3D.new()
	pick.position = Vector3(0.0, -0.06, 0)
	p["hand_1"].add_child(pick)
	M.cyl(pick, 0.018, 0.02, 0.62, M.textured("res://assets/tex3d/bark.png", Color(0.95, 0.85, 0.7), 4.0), Vector3(0.26, 0, 0), Vector3(0, 0, PI * 0.5), 8)
	var head := M.box(pick, Vector3(0.05, 0.36, 0.04), M.metal(Color(0.55, 0.57, 0.6), 0.8, 0.3), Vector3(0.54, 0, 0))
	head.rotation = Vector3(0, 0, 0.12)
	M.cyl(pick, 0.0, 0.025, 0.1, M.metal(Color(0.6, 0.62, 0.65), 0.8, 0.3), Vector3(0.56, 0.22, 0), Vector3(0, 0, -0.1), 6)
	pick.visible = false
	p["pick"] = pick
	# Handwaffen in der rechten Hand (Lauf entlang -Y der Hand, Oberseite +X)
	for gk in ["pistol", "machine_gun"]:
		var g := gun(gk)
		g["root"].transform = Transform3D(Basis(Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0)), Vector3(0.0, -0.05, 0.0))
		g["root"].visible = false
		p["hand_1"].add_child(g["root"])
		p["gun_" + gk] = g

	# ---------- Hals & Helm ----------
	var neck := TorusMesh.new()
	neck.inner_radius = 0.12
	neck.outer_radius = 0.165
	M.add(chest, neck, grey, Vector3(0.0, 0.52, 0))
	var helmet := Node3D.new()
	helmet.position = Vector3(0.02, 0.66, 0)
	chest.add_child(helmet)
	p["helmet"] = helmet
	M.sphere(helmet, 0.18, hard, Vector3.ZERO, Vector3(1.0, 1.02, 0.98))
	# Visier (gold, spiegelnd)
	var visor := StandardMaterial3D.new()
	visor.albedo_color = Color(0.62, 0.45, 0.16)
	visor.metallic = 0.55
	visor.roughness = 0.12
	visor.clearcoat_enabled = true
	visor.rim_enabled = true
	visor.rim = 0.6
	visor.emission_enabled = true
	visor.emission = Color(0.25, 0.17, 0.05)
	M.sphere(helmet, 0.165, visor, Vector3(0.05, -0.01, 0), Vector3(0.85, 0.8, 0.9))
	# Visierrahmen
	var frame := TorusMesh.new()
	frame.inner_radius = 0.135
	frame.outer_radius = 0.158
	M.add(helmet, frame, grey, Vector3(0.085, 0.0, 0), Vector3(0, 0, PI * 0.5)).scale = Vector3(1.0, 0.3, 1.0)
	# Helmlampen
	for side in [-1, 1]:
		M.box(helmet, Vector3(0.07, 0.05, 0.04), grey, Vector3(0.05, 0.09, side * 0.17))
		var lamp := M.emissive(Color(1.0, 0.95, 0.8), 2.5)
		M.sphere(helmet, 0.016, lamp, Vector3(0.09, 0.09, side * 0.17))
	M.cyl(helmet, 0.006, 0.006, 0.22, grey, Vector3(-0.08, 0.2, -0.1), Vector3(0, 0, 0.3), 5)
	var lamp_light := SpotLight3D.new()
	lamp_light.position = Vector3(0.12, 0.08, 0)
	lamp_light.rotation = Vector3(0, -PI * 0.5, -0.35)
	lamp_light.spot_range = 7.0
	lamp_light.spot_angle = 32.0
	lamp_light.light_energy = 0.0
	lamp_light.light_color = Color(1.0, 0.95, 0.85)
	helmet.add_child(lamp_light)
	p["lamp"] = lamp_light
	r.scale = Vector3(1.05, 1.05, 1.05)
	return p


static func update_player(p: Dictionary, moving: bool, walk: float, mining: bool, mine: float, night := 0.0, wpn := "", kick := 0.0) -> void:
	var t := Time.get_ticks_msec() * 0.001
	var w := walk * 0.85
	var pel: Node3D = p["pelvis"]
	var torso: Node3D = p["torso"]
	p["pick"].visible = mining
	for gk in ["pistol", "machine_gun"]:
		if p.has("gun_" + gk):
			var g: Dictionary = p["gun_" + gk]
			g["root"].visible = wpn == gk and not mining
			g["flash"].visible = g["root"].visible and kick > 0.55
	p["lamp"].light_energy = night * 2.5
	if moving:
		for side in [-1, 1]:
			var ph: float = w + (0.0 if side < 0 else PI)
			var thigh := sin(ph) * 0.55
			var knee := 0.1 + maxf(0.0, cos(ph)) * 0.95
			p["hip_%d" % side].rotation = Vector3(0, 0, thigh)
			p["knee_%d" % side].rotation = Vector3(0, 0, -knee)
			p["ankle_%d" % side].rotation = Vector3(0, 0, -(thigh - knee) * 0.7)
			# Arme gegengleich
			p["sh_%d" % side].rotation = Vector3(side * 0.08, 0, -sin(ph) * 0.45)
			p["el_%d" % side].rotation = Vector3(0, 0, 0.35 + maxf(0.0, -sin(ph)) * 0.35)
		pel.position.y = 0.74 + absf(cos(w)) * 0.035 - 0.02
		torso.rotation = Vector3(0, sin(w) * 0.1, -0.08)
		p["helmet"].rotation = Vector3(0, -sin(w) * 0.06, 0.05)
	else:
		var br := sin(t * 1.6)
		for side in [-1, 1]:
			p["hip_%d" % side].rotation = Vector3(side * -0.04, 0, 0.02)
			p["knee_%d" % side].rotation = Vector3(0, 0, -0.06)
			p["ankle_%d" % side].rotation = Vector3(0, 0, 0.03)
			p["sh_%d" % side].rotation = Vector3(side * 0.16, 0, 0.08 + br * 0.02)
			p["el_%d" % side].rotation = Vector3(0, 0, 0.25)
		pel.position.y = 0.74
		torso.rotation = Vector3(0, 0, 0.0)
		p["chest"].scale = Vector3(1.0 + br * 0.01, 1.0, 1.0 + br * 0.012)
		p["helmet"].rotation = Vector3(0, sin(t * 0.4) * 0.25, sin(t * 0.3) * 0.05)
	if mining:
		# Ausholen und zuschlagen mit beiden Händen
		var s := sin(mine * 1.6)
		var lift := (s + 1.0) * 0.5
		torso.rotation = Vector3(0, 0, -0.15 + lift * 0.3)
		for side in [-1, 1]:
			p["sh_%d" % side].rotation = Vector3(side * -0.35, 0, 0.6 + lift * 1.9)
			p["el_%d" % side].rotation = Vector3(0, 0, 0.9 - lift * 0.5)
			p["hip_%d" % side].rotation = Vector3(side * -0.08, 0, 0.12 * (1.0 if side < 0 else -1.0))
			p["knee_%d" % side].rotation = Vector3(0, 0, -0.25)
		p["pick"].rotation = Vector3(0, 0, -0.3 - lift * 0.6)
	elif wpn != "":
		# Anschlag: beide Arme nach vorn, Waffe auf Schulterhöhe; Rückstoß
		var mg := wpn == "machine_gun"
		torso.rotation = Vector3(0, -0.12 if mg else 0.0, -0.04)
		var conv := 0.0
		for side in [-1, 1]:
			var fwd: float = 1.44 - kick * 0.14
			var elb := 0.1
			var yaw_a: float = side * 0.36
			if mg and side > 0:
				fwd = 1.2 - kick * 0.1
				elb = 0.52
				yaw_a = 0.14
			elif mg:
				fwd = 1.22 - kick * 0.1
				elb = 0.3
				yaw_a = -0.55
			if side > 0:
				conv = yaw_a
			p["sh_%d" % side].rotation = Vector3(0, yaw_a, fwd)
			p["el_%d" % side].rotation = Vector3(0, 0, elb)
		var g2: Dictionary = p["gun_" + wpn]
		# Waffe wieder geradeaus richten (Arm ist nach innen gedreht)
		g2["root"].basis = Basis(Vector3(1, 0, 0), -conv) * Basis(Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0))
		g2["root"].position = Vector3(0.0, -0.05 + kick * 0.03, 0.0)


# ======================================================================
# Raumfähre „AURORA" (6 × 4) – im Stil eines Space-Shuttle-Orbiters
# ======================================================================
const SH_WHITE := Color(0.93, 0.93, 0.92)
const SH_BLACK := Color(0.07, 0.07, 0.08)
const SH_GREY := Color(0.55, 0.55, 0.56)


## Handwaffe: Griff im Ursprung, Lauf nach -Z, Oberseite +Y; {"root", "flash"}
static func gun(kind: String) -> Dictionary:
	var r := Node3D.new()
	var body := M.metal(Color(0.16, 0.17, 0.19), 0.75, 0.38)
	var dark := M.metal(Color(0.07, 0.07, 0.08), 0.5, 0.55)
	var grip := M.paint(Color(0.12, 0.12, 0.13), 0.85)
	var gold := _gold()
	var glow := M.emissive(Color(0.35, 0.85, 1.0), 0.9)
	var muzzle_z := -0.17
	var muzzle_y := 0.075
	if kind == "pistol":
		M.box(r, Vector3(0.032, 0.042, 0.21), body, Vector3(0, 0.075, -0.06))
		M.box(r, Vector3(0.028, 0.03, 0.17), dark, Vector3(0, 0.04, -0.045))
		M.box(r, Vector3(0.028, 0.11, 0.046), grip, Vector3(0, -0.005, 0.02), Vector3(-0.25, 0, 0))
		M.box(r, Vector3(0.012, 0.03, 0.04), dark, Vector3(0, 0.012, -0.03))
		M.box(r, Vector3(0.034, 0.008, 0.13), gold, Vector3(0, 0.098, -0.05))
		for z in [0.0, 0.015, 0.03]:
			M.box(r, Vector3(0.034, 0.03, 0.005), dark, Vector3(0, 0.075, z))
		M.cyl(r, 0.011, 0.011, 0.02, dark, Vector3(0, 0.075, -0.17), Vector3(PI * 0.5, 0, 0), 10)
		M.box(r, Vector3(0.01, 0.01, 0.012), glow, Vector3(0, 0.1, 0.035))
		M.box(r, Vector3(0.034, 0.006, 0.02), glow, Vector3(0, 0.06, -0.13))
	else:
		muzzle_z = -0.66
		muzzle_y = 0.08
		M.box(r, Vector3(0.05, 0.085, 0.36), body, Vector3(0, 0.07, -0.1))
		M.box(r, Vector3(0.052, 0.012, 0.3), gold, Vector3(0, 0.1, -0.1))
		M.box(r, Vector3(0.03, 0.02, 0.3), dark, Vector3(0, 0.122, -0.1))
		M.box(r, Vector3(0.026, 0.04, 0.05), dark, Vector3(0, 0.15, -0.02))
		M.box(r, Vector3(0.02, 0.022, 0.006), glow, Vector3(0, 0.155, 0.006))
		M.cyl(r, 0.03, 0.03, 0.26, body, Vector3(0, 0.08, -0.41), Vector3(PI * 0.5, 0, 0), 14)
		for i in 4:
			M.cyl(r, 0.033, 0.033, 0.018, dark, Vector3(0, 0.08, -0.32 - i * 0.06), Vector3(PI * 0.5, 0, 0), 14)
		M.cyl(r, 0.013, 0.013, 0.1, dark, Vector3(0, 0.08, -0.59), Vector3(PI * 0.5, 0, 0), 10)
		M.box(r, Vector3(0.036, 0.036, 0.05), dark, Vector3(0, 0.08, -0.64))
		M.box(r, Vector3(0.042, 0.075, 0.22), body, Vector3(0, 0.045, 0.17))
		M.box(r, Vector3(0.046, 0.1, 0.025), grip, Vector3(0, 0.04, 0.29))
		M.box(r, Vector3(0.03, 0.105, 0.046), grip, Vector3(0, -0.005, 0.02), Vector3(-0.25, 0, 0))
		M.box(r, Vector3(0.032, 0.14, 0.06), dark, Vector3(0, -0.02, -0.15), Vector3(0.22, 0, 0))
		M.box(r, Vector3(0.034, 0.03, 0.03), M.emissive(Color(1.0, 0.6, 0.15), 1.6), Vector3(0, 0.03, -0.235))
		M.box(r, Vector3(0.028, 0.08, 0.035), grip, Vector3(0, 0.0, -0.33))
		M.box(r, Vector3(0.052, 0.008, 0.08), glow, Vector3(0, 0.05, -0.06))
	# Mündungsfeuer
	var fl := Node3D.new()
	fl.position = Vector3(0, muzzle_y, muzzle_z - 0.03)
	r.add_child(fl)
	var fm := M.emissive(Color(1.0, 0.75, 0.3), 6.0)
	M.sphere(fl, 0.035 if kind == "pistol" else 0.05, fm, Vector3.ZERO, Vector3(1, 1, 2.2))
	M.box(fl, Vector3(0.12, 0.012, 0.012), fm, Vector3.ZERO, Vector3(0, 0, 0.5))
	M.box(fl, Vector3(0.12, 0.012, 0.012), fm, Vector3.ZERO, Vector3(0, 0, -0.5))
	var ol := OmniLight3D.new()
	ol.light_color = Color(1.0, 0.7, 0.35)
	ol.light_energy = 2.0
	ol.omni_range = 2.0
	ol.shadow_enabled = false
	fl.add_child(ol)
	fl.visible = false
	for c in r.find_children("*", "GeometryInstance3D", true, false):
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return {"root": r, "flash": fl}


static func _gold() -> StandardMaterial3D:
	if not _gold_mat:
		_gold_mat = StandardMaterial3D.new()
		_gold_mat.albedo_color = Color(0.8, 0.6, 0.32)
		_gold_mat.metallic = 0.9
		_gold_mat.roughness = 0.28
	return _gold_mat


static var _gold_mat: StandardMaterial3D = null


static func _sh_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = M.tex("res://assets/tex3d/shuttle_tiles.png")
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(1.6, 1.6, 1.6)
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.78
	m.metallic = 0.0
	return m


## Rumpf als Loft entlang +X. secs: [x, halbe Breite, Höhe oben, Höhe unten, Mitte y]
## Unterseite und alles ab nose_x schwarz (Hitzeschutzkacheln)
static func _loft(secs: Array, nose_x: float, seg := 32, black_belly := true) -> ArrayMesh:
	var rings := []
	for s in secs:
		var ring := []
		for k in seg + 1:
			var a := TAU * float(k) / seg
			var ca := cos(a)
			var sa := sin(a)
			var z: float = s[1] * signf(ca) * pow(absf(ca), 0.55)
			var y: float
			if sa >= 0.0:
				y = s[4] + s[2] * pow(sa, 0.75)
			else:
				y = s[4] - s[3] * pow(-sa, 0.3)
			ring.append([Vector3(s[0], y, z), sa])
		rings.append(ring)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var col := func(v: Array) -> Color:
		var p: Vector3 = v[0]
		if p.x >= nose_x or (black_belly and v[1] < -0.32):
			return SH_BLACK
		return SH_WHITE
	for i in rings.size() - 1:
		for k in seg:
			var a: Array = rings[i][k]
			var b: Array = rings[i][k + 1]
			var c: Array = rings[i + 1][k + 1]
			var d: Array = rings[i + 1][k]
			var cc: Color = col.call(a) if (col.call(a) == col.call(c)) else SH_BLACK
			for v in [a, b, c, a, c, d]:
				st.set_color(cc)
				st.add_vertex(v[0])
	# hinterer Abschluss
	var r0: Array = rings[0]
	var ctr := Vector3(secs[0][0], secs[0][4], 0)
	for k in seg:
		for v in [ctr, r0[k + 1][0], r0[k][0]]:
			st.set_color(SH_GREY.darkened(0.3))
			st.add_vertex(v)
	st.index()
	st.generate_normals()
	return st.commit()


## Platte (Flügel / Leitwerk) aus Umriss, extrudiert; top_col oben, sonst schwarz
static func _plate(outline: PackedVector2Array, thick: float, top_col: Color, bottom_col: Color, vertical := false) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tri := Geometry2D.triangulate_polygon(outline)
	var mk := func(p: Vector2, h: float) -> Vector3:
		return Vector3(p.x, p.y, h) if vertical else Vector3(p.x, h, p.y)
	var ht := thick * 0.5
	for i in range(0, tri.size(), 3):
		var ia: int = tri[i]
		var ib: int = tri[i + 1]
		var ic: int = tri[i + 2]
		for idx in [ia, ib, ic]:
			st.set_color(top_col)
			st.add_vertex(mk.call(outline[idx], ht if not vertical else ht))
		for idx in [ia, ic, ib]:
			st.set_color(bottom_col if not vertical else top_col)
			st.add_vertex(mk.call(outline[idx], -ht))
	var n := outline.size()
	for i in n:
		var p0: Vector2 = outline[i]
		var p1: Vector2 = outline[(i + 1) % n]
		var q := [mk.call(p0, ht), mk.call(p1, ht), mk.call(p1, -ht), mk.call(p0, -ht)]
		for v in [q[0], q[2], q[1], q[0], q[3], q[2]]:
			st.set_color(SH_BLACK if not vertical else top_col)
			st.add_vertex(v)
	st.generate_normals()
	var m := st.commit()
	return m


static func _fix_winding(mi: MeshInstance3D) -> void:
	# beidseitig rendern, falls Dreiecksreihenfolge gespiegelt ist
	var mat: StandardMaterial3D = mi.material_override
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED


static func _ship(r: Node3D, p: Dictionary) -> void:
	var hull := _sh_mat()
	p["hull_mat"] = hull
	var dark := M.metal(Color(0.16, 0.16, 0.17), 0.4, 0.5)
	var grey := M.metal(SH_GREY, 0.3, 0.55)
	var body := Node3D.new()
	body.position = Vector3(0, 0.85, 0)
	r.add_child(body)
	p["body"] = body
	# --- Rumpf ---
	var secs := [
		[-2.55, 0.40, 0.40, 0.30, 0.0], [-2.3, 0.43, 0.44, 0.32, 0.0], [-1.0, 0.45, 0.46, 0.33, 0.0],
		[0.9, 0.45, 0.46, 0.33, 0.0], [1.3, 0.44, 0.53, 0.33, 0.0], [1.65, 0.41, 0.52, 0.31, -0.01],
		[1.95, 0.36, 0.40, 0.29, -0.03], [2.2, 0.29, 0.28, 0.25, -0.06], [2.4, 0.20, 0.17, 0.19, -0.09],
		[2.53, 0.11, 0.09, 0.11, -0.11], [2.6, 0.03, 0.02, 0.03, -0.12]]
	var fus := M.add(body, _loft(secs, 2.32), hull)
	fus.material_override = hull
	# Cockpitfenster
	var win := M.glass(Color(0.04, 0.05, 0.07), 0.95)
	win.roughness = 0.05
	win.metallic = 0.6
	win.emission_enabled = true
	win.emission = Color(0.9, 0.6, 0.3)
	win.emission_energy_multiplier = 0.12
	for z in [-0.24, -0.08, 0.08, 0.24]:
		M.box(body, Vector3(0.23, 0.02, 0.155), _gold(), Vector3(1.82, 0.465 - absf(z) * 0.12, z), Vector3(absf(z) * 0.4 * signf(z), 0, -0.42))
		M.box(body, Vector3(0.2, 0.025, 0.13), win, Vector3(1.82, 0.47 - absf(z) * 0.12, z), Vector3(absf(z) * 0.4 * signf(z), 0, -0.42))
	for z in [-1, 1]:
		M.box(body, Vector3(0.18, 0.1, 0.02), win, Vector3(1.6, 0.36, z * 0.41), Vector3(0, z * 0.12, 0))
	# Ladebuchttore (Fugen)
	M.box(body, Vector3(2.6, 0.012, 0.012), dark, Vector3(-0.4, 0.465, 0))
	for z in [-0.34, 0.34]:
		M.box(body, Vector3(2.6, 0.012, 0.012), dark, Vector3(-0.4, 0.37, z), Vector3(z * 1.4, 0, 0))
	for x in [-1.65, -1.0, -0.35, 0.3, 0.9]:
		M.box(body, Vector3(0.012, 0.012, 0.78), dark, Vector3(x, 0.44, 0))
	# --- Deltaflügel ---
	var outline := PackedVector2Array([Vector2(1.3, 0.0), Vector2(0.2, 0.22), Vector2(-1.25, 1.36),
		Vector2(-1.62, 1.42), Vector2(-1.8, 1.36), Vector2(-1.95, 0.0)])
	for side in [-1, 1]:
		var wing := Node3D.new()
		wing.position = Vector3(0, -0.24, side * 0.38)
		body.add_child(wing)
		var ol := PackedVector2Array()
		for v in outline:
			ol.append(Vector2(v.x, v.y * side))
		if side < 0:
			ol.reverse()
		var wm := M.add(wing, _plate(ol, 0.07, SH_WHITE, SH_BLACK), hull)
		wm.material_override = hull
		# schwarze Vorderkanten (Kohlefaser)
		var le := [outline[0], outline[1], outline[2], outline[3]]
		for i in 3:
			var a: Vector2 = le[i]
			var b: Vector2 = le[i + 1]
			var mid := (a + b) * 0.5
			var ln := a.distance_to(b)
			var ang := atan2((b.y - a.y) * side, b.x - a.x)
			M.box(wing, Vector3(ln, 0.075, 0.09), dark, Vector3(mid.x, 0.0, mid.y * side - side * 0.03), Vector3(0, -ang, 0))
			M.box(wing, Vector3(ln, 0.078, 0.018), _gold(), Vector3(mid.x, 0.0, mid.y * side - side * 0.085), Vector3(0, -ang, 0))
		# Höhenruder
		M.box(wing, Vector3(0.22, 0.072, 1.2), grey, Vector3(-1.84, 0.0, side * 0.72))
		M.box(wing, Vector3(0.012, 0.075, 1.2), dark, Vector3(-1.72, 0.0, side * 0.72))
		var tip := M.emissive(Color(0.3, 1.0, 0.4) if side < 0 else Color(1.0, 0.25, 0.2), 4.0)
		M.sphere(wing, 0.035, tip, Vector3(-1.6, 0.04, side * 1.42))
		p["wing_%d" % side] = wing
		p["wing_y"] = wing.position.y
		if side < 0:
			# Emblem auf dem linken Flügel
			var q := QuadMesh.new()
			q.size = Vector2(0.62, 0.62)
			var lm := StandardMaterial3D.new()
			lm.albedo_texture = M.tex("res://assets/tex3d/aurora_logo.png")
			lm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			lm.alpha_scissor_threshold = 0.5
			lm.roughness = 0.7
			M.add(wing, q, lm, Vector3(-0.85, 0.037, -0.75), Vector3(-PI * 0.5, PI * 0.5, 0), false)
		else:
			var lb := Label3D.new()
			lb.text = "AURORA"
			lb.font_size = 72
			lb.outline_size = 0
			lb.pixel_size = 0.0034
			lb.modulate = Color(0.06, 0.06, 0.08)
			lb.shaded = true
			lb.double_sided = false
			lb.position = Vector3(-0.95, 0.037, 0.62)
			lb.rotation = Vector3(-PI * 0.5, PI * 0.5, 0)
			wing.add_child(lb)
	# Schriftzug an den Rumpfseiten: goldener Schwung + AURORA (neues Design)
	var dm := StandardMaterial3D.new()
	dm.albedo_texture = M.tex("res://assets/tex3d/aurora_side.png")
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.metallic = 0.8
	dm.roughness = 0.3
	for side in [-1, 1]:
		var q := QuadMesh.new()
		q.size = Vector2(1.5, 0.375)
		var dq := M.add(body, q, dm, Vector3(0.45, 0.1, side * 0.462), Vector3(0, 0.0 if side > 0 else PI, 0), false)
		dq.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var gold := _gold()
	# goldene Scharnierplättchen entlang der Ladebucht
	for side in [-1, 1]:
		for k in 11:
			M.box(body, Vector3(0.05, 0.025, 0.012), gold, Vector3(-1.75 + k * 0.27, 0.33 - k * 0.006, side * 0.452))
	# goldener Ring hinter dem Cockpit
	var ring := TorusMesh.new()
	ring.inner_radius = 0.96
	ring.outer_radius = 1.0
	ring.rings = 40
	var rg := M.add(body, ring, gold, Vector3(1.32, 0.04, 0), Vector3(0, 0, PI * 0.5), false)
	rg.scale = Vector3(0.46, 1.0, 0.535)
	# --- Seitenleitwerk ---
	var fin := PackedVector2Array([Vector2(-1.45, 0.38), Vector2(-2.3, 1.52), Vector2(-2.62, 1.52), Vector2(-2.52, 0.38)])
	var fm := M.add(body, _plate(fin, 0.07, SH_WHITE, SH_WHITE, true), hull)
	fm.material_override = hull
	var fa: Vector2 = fin[0]
	var fb: Vector2 = fin[1]
	M.box(body, Vector3(fa.distance_to(fb), 0.035, 0.072), dark, Vector3((fa.x + fb.x) * 0.5, (fa.y + fb.y) * 0.5, 0),
		Vector3(0, 0, atan2(fb.y - fa.y, fb.x - fa.x)))
	M.box(body, Vector3(0.012, 1.0, 0.075), dark, Vector3(-2.4, 0.95, 0), Vector3(0, 0, -0.12))
	M.box(body, Vector3(0.34, 0.03, 0.076), _gold(), Vector3(-2.46, 1.52, 0))
	# --- OMS-Triebwerksgondeln ---
	for side in [-1, 1]:
		var pod := [[-2.58, 0.13, 0.14, 0.05, 0.0], [-2.4, 0.15, 0.17, 0.06, 0.0], [-1.7, 0.15, 0.16, 0.06, 0.0], [-1.3, 0.08, 0.06, 0.04, -0.02], [-1.15, 0.02, 0.01, 0.01, -0.03]]
		var pm := M.add(body, _loft(pod, 99.0, 20, false), hull, Vector3(0, 0.32, side * 0.26))
		pm.material_override = hull
		M.cyl(body, 0.07, 0.04, 0.16, dark, Vector3(-2.66, 0.36, side * 0.26), Vector3(0, 0, PI * 0.5), 14)
		M.box(body, Vector3(0.03, 0.012, 0.3), _gold(), Vector3(-1.8, 0.47, side * 0.26))
	# --- Haupttriebwerke ---
	var bell := M.metal(Color(0.32, 0.31, 0.3), 0.75, 0.35)
	var exh := []
	for e in [Vector3(-2.74, 0.16, 0), Vector3(-2.74, -0.1, -0.19), Vector3(-2.74, -0.1, 0.19)]:
		M.cyl(body, 0.15, 0.07, 0.38, bell, e, Vector3(0, 0, PI * 0.5), 20)
		M.cyl(body, 0.12, 0.12, 0.02, M.emissive(Color(0.5, 0.35, 1.0), 0.7), e + Vector3(-0.18, 0, 0), Vector3(0, 0, PI * 0.5), 16)
		var er := TorusMesh.new()
		er.inner_radius = 0.12
		er.outer_radius = 0.15
		M.add(body, er, M.emissive(Color(0.55, 0.4, 1.0), 1.2), e + Vector3(-0.19, 0, 0), Vector3(0, 0, PI * 0.5), false)
		M.add(body, er, _gold(), e + Vector3(0.17, 0, 0), Vector3(0, 0, PI * 0.5), false).scale = Vector3(0.6, 0.7, 0.6)
		exh.append(M.particles(body, e + Vector3(-0.3, 0, 0), "exhaust"))
	# Rumpfklappe
	M.box(body, Vector3(0.34, 0.06, 0.68), dark, Vector3(-2.68, -0.3, 0))
	# --- Fahrwerk ---
	var tire := M.paint(Color(0.05, 0.05, 0.05), 0.9)
	for g in [Vector2(1.7, 0.0), Vector2(-0.7, -0.62), Vector2(-0.7, 0.62)]:
		var top_y := 0.85 - 0.33 if absf(g.y) < 0.1 else 0.85 - 0.28
		M.cyl(r, 0.035, 0.035, top_y - 0.11, grey, Vector3(g.x, (top_y + 0.11) * 0.5, g.y))
		for dz in [-0.06, 0.06]:
			M.cyl(r, 0.11, 0.11, 0.07, tire, Vector3(g.x, 0.11, g.y + dz), Vector3(PI * 0.5, 0, 0), 16)
	# Verbrannter Boden
	var sc := PlaneMesh.new()
	sc.size = Vector2(8.5, 6.5)
	var scm := StandardMaterial3D.new()
	scm.albedo_texture = Gfx.story["scorch"]
	scm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	scm.roughness = 1.0
	p["scorch"] = M.add(r, sc, scm, Vector3(0, 0.015, 0), Vector3.ZERO, false)
	p["scorch_mat"] = scm
	# Trümmerteile: weiße Paneele und schwarze Hitzeschutzkacheln
	var deb := []
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var white := M.paint(SH_WHITE, 0.8)
	var tiles := M.paint(SH_BLACK, 0.85)
	for i in 9:
		var a := rng.randf() * TAU
		var d := rng.randf_range(3.2, 4.4)
		var b := M.box(r, Vector3(rng.randf_range(0.15, 0.45), 0.05, rng.randf_range(0.15, 0.35)), white if i % 3 == 0 else tiles,
			Vector3(cos(a) * d, 0.04, sin(a) * d * 0.75), Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * TAU, rng.randf_range(-0.3, 0.3)))
		deb.append(b)
	p["debris"] = deb
	# Feuer & Rauch (Schaden)
	p["fires"] = [M.particles(body, Vector3(-0.8, 0.45, -0.25), "fire"), M.particles(body, Vector3(0.3, 0.2, 0.55), "fire")]
	p["smokes"] = [M.particles(body, Vector3(-0.8, 0.8, -0.25), "smoke"), M.particles(body, Vector3(0.3, 0.6, 0.55), "smoke"), M.particles(body, Vector3(-2.6, 0.4, 0.3), "smoke")]
	p["exhaust"] = exh
	p["light"] = M.light(r, Vector3(-0.2, 2.0, 0), Color(1.0, 0.45, 0.12), 7.0)


static func update_ship(p: Dictionary, s, dt: float, night: float) -> void:
	var f: float = s.progress_frac()
	var dmg := 1.0 - f
	var body: Node3D = p["body"]
	# Schräglage des Wracks, wird mit Reparatur gerader
	body.rotation = Vector3(-0.08 * dmg, 0, 0.06 * dmg)
	body.position.y = 0.85 - 0.22 * dmg
	var wd := clampf(dmg * 2.0, 0, 1)
	p["wing_1"].rotation = Vector3(0.3 * wd, 0, 0)
	p["wing_1"].position.y = p["wing_y"] - 0.12 * wd
	p["hull_mat"].albedo_color = Color(1, 1, 1).lerp(Color(0.4, 0.37, 0.35), dmg * 0.8)
	p["scorch_mat"].albedo_color = Color(1, 1, 1, 0.4 + 0.6 * dmg)
	var debs: Array = p["debris"]
	for i in debs.size():
		debs[i].visible = float(i) / debs.size() >= f
	for fp in p["fires"]:
		fp.emitting = dmg > 0.15 and not s.launching
	for sp in p["smokes"]:
		sp.emitting = dmg > 0.05 and not s.launching
	var l: OmniLight3D = p["light"]
	l.light_energy = (0.6 + 0.4 * sin(s.anim * 9.0)) * dmg * (0.6 + 2.0 * night)
	# Start
	for e in p["exhaust"]:
		e.emitting = s.launching and s.launch_t > 0.5
	if s.launching:
		var t := maxf(0.0, s.launch_t - 1.5)
		p["root"].position.y = t * t * 2.0
		p["root"].position.x += t * dt * 3.0
		body.rotation.z = minf(t * 0.25, 0.5)


# ======================================================================
# Laufende Animation der Gebäude
# ======================================================================
# ======================================================================
# Flüssigkeiten: Rohre, Pumpen, Dampf, Öl & Chemie
# ======================================================================
const PIPE_COL := Color(0.5, 0.52, 0.55)


## Flansch/Anschlussstutzen an einer Seite (lokal), für Rohrverbindungen
static func _flange(r: Node3D, pos: Vector3, along_x: bool, col := PIPE_COL) -> void:
	var rot := Vector3(0, 0, PI * 0.5) if along_x else Vector3(PI * 0.5, 0, 0)
	M.cyl(r, 0.13, 0.13, 0.3, M.metal(col, 0.6, 0.4), pos, rot, 12)
	var off := Vector3(0.12, 0, 0) if along_x else Vector3(0, 0, 0.12)
	M.cyl(r, 0.18, 0.18, 0.05, M.metal(DARK), pos + off * sign(pos.x if along_x else pos.z), rot, 12)


static func _pipe(r: Node3D, p: Dictionary) -> void:
	var pm := M.metal(PIPE_COL, 0.65, 0.38)
	M.sphere(r, 0.2, pm, Vector3(0, 0.3, 0))
	var arms := []
	for k in 4:
		var arm := Node3D.new()
		arm.rotation.y = -k * PI * 0.5
		r.add_child(arm)
		M.cyl(arm, 0.14, 0.14, 0.5, pm, Vector3(0.25, 0.3, 0), Vector3(0, 0, PI * 0.5), 12)
		M.cyl(arm, 0.18, 0.18, 0.05, M.metal(DARK), Vector3(0.45, 0.3, 0), Vector3(0, 0, PI * 0.5), 12)
		M.box(arm, Vector3(0.08, 0.3, 0.2), M.metal(DARK), Vector3(0.3, 0.12, 0))
		arms.append(arm)
	p["arms"] = arms
	# Sichtfenster mit Flüssigkeitsfarbe
	var fm := M.emissive_unique(Color(0.3, 0.3, 0.3), 0.0)
	M.box(r, Vector3(0.22, 0.06, 0.22), fm, Vector3(0, 0.5, 0))
	p["fluid_mat"] = fm


static func _offshore_pump(r: Node3D, p: Dictionary) -> void:
	var blue := M.paint(Color(0.22, 0.4, 0.7))
	M.box(r, Vector3(0.9, 0.18, 0.9), M.metal(Color(0.3, 0.31, 0.33)), Vector3(-0.05, 0.09, 0))
	M.box(r, Vector3(0.5, 0.45, 0.55), blue, Vector3(-0.15, 0.4, 0))
	M.box(r, Vector3(0.52, 0.06, 0.57), M.paint(YELLOW), Vector3(-0.15, 0.65, 0))
	# Ausleger über das Wasser mit Ansaugrohr
	M.box(r, Vector3(0.9, 0.12, 0.2), M.metal(STEEL), Vector3(0.45, 0.55, 0))
	M.cyl(r, 0.11, 0.11, 0.9, M.metal(PIPE_COL), Vector3(0.82, 0.1, 0))
	M.cyl(r, 0.16, 0.16, 0.08, M.metal(DARK), Vector3(0.82, -0.3, 0))
	var rotor := Node3D.new()
	rotor.position = Vector3(-0.15, 0.72, 0)
	r.add_child(rotor)
	M.cyl(rotor, 0.12, 0.12, 0.08, M.metal(DARK))
	M.box(rotor, Vector3(0.4, 0.04, 0.06), M.paint(YELLOW), Vector3(0, 0.03, 0))
	p["spin"] = rotor
	p["water_fx"] = M.particles(r, Vector3(0.82, 0.05, 0), "smoke")
	for side in [-1.0, 1.0]:
		_flange(r, Vector3(-0.15, 0.3, 0.42 * side), false)
	_flange(r, Vector3(-0.5, 0.3, 0), true)


static func _boiler(r: Node3D, p: Dictionary) -> void:
	# kanonisch 2 × 2, Dampfausgang vorne (+X)
	M.box(r, Vector3(1.9, 0.2, 1.9), M.metal(Color(0.3, 0.3, 0.32)), Vector3(0, 0.1, 0))
	var tank := M.metal(Color(0.58, 0.42, 0.32), 0.5, 0.5)
	M.cyl(r, 0.55, 0.55, 1.5, tank, Vector3(0, 0.78, -0.25), Vector3(0, 0, PI * 0.5), 24)
	for x in [-0.6, 0.0, 0.6]:
		M.cyl(r, 0.57, 0.57, 0.06, M.metal(DARK), Vector3(x, 0.78, -0.25), Vector3(0, 0, PI * 0.5), 24)
	# Feuerraum
	M.box(r, Vector3(1.1, 0.55, 0.6), M.metal(Color(0.22, 0.22, 0.23)), Vector3(-0.2, 0.47, 0.6))
	var fire := M.emissive_unique(Color(1.0, 0.45, 0.1), 0.0)
	M.box(r, Vector3(0.6, 0.22, 0.02), fire, Vector3(-0.2, 0.42, 0.91))
	p["glow_mat"] = fire
	M.cyl(r, 0.13, 0.16, 1.5, M.metal(DARK), Vector3(-0.7, 1.3, 0.55))
	p["smoke"] = M.particles(r, Vector3(-0.7, 2.1, 0.55), "smoke")
	p["light"] = M.light(r, Vector3(-0.2, 0.5, 1.3), Color(1.0, 0.5, 0.15), 4.0)
	# Dampfdom + Ausgang vorne
	M.cyl(r, 0.2, 0.22, 0.3, M.metal(STEEL), Vector3(0.4, 1.4, -0.25))
	p["steam"] = M.particles(r, Vector3(0.4, 1.6, -0.25), "smoke")
	_flange(r, Vector3(0.88, 0.4, out_z(2)), true, Color(0.85, 0.85, 0.88))
	# Wasser-Eingänge (hinten & seitlich)
	_flange(r, Vector3(-0.88, 0.3, out_z(2)), true, Color(0.3, 0.5, 0.85))
	for side in [-1.0, 1.0]:
		_flange(r, Vector3(-0.5, 0.3, 0.88 * side), false, Color(0.3, 0.5, 0.85))


static func _steam_engine(r: Node3D, p: Dictionary) -> void:
	# kanonisch 3 (x) × 2 (z)
	M.box(r, Vector3(2.9, 0.22, 1.9), M.metal(Color(0.3, 0.31, 0.33)), Vector3(0, 0.11, 0))
	var body := M.metal(Color(0.55, 0.56, 0.6), 0.55, 0.4)
	M.cyl(r, 0.42, 0.42, 2.0, body, Vector3(-0.3, 0.68, -0.35), Vector3(0, 0, PI * 0.5), 24)
	for x in [-1.25, 0.65]:
		M.cyl(r, 0.46, 0.46, 0.1, M.metal(DARK), Vector3(x, 0.68, -0.35), Vector3(0, 0, PI * 0.5), 24)
	M.box(r, Vector3(1.2, 0.08, 0.1), M.paint(YELLOW), Vector3(-0.3, 1.12, -0.35))
	# Schwungrad
	var wheel := Node3D.new()
	wheel.position = Vector3(0.95, 0.85, 0.45)
	r.add_child(wheel)
	M.cyl(wheel, 0.7, 0.7, 0.12, M.metal(DARK), Vector3.ZERO, Vector3(PI * 0.5, 0, 0), 28)
	M.cyl(wheel, 0.55, 0.55, 0.14, M.metal(Color(0.12, 0.12, 0.13)), Vector3.ZERO, Vector3(PI * 0.5, 0, 0), 28)
	for a in 3:
		M.box(wheel, Vector3(1.2, 0.09, 0.1), M.metal(STEEL), Vector3.ZERO, Vector3(0, 0, a * PI / 3.0))
	p["wheel"] = wheel
	# Kolbenstange
	var rod := Node3D.new()
	rod.position = Vector3(0.0, 0.85, 0.45)
	r.add_child(rod)
	M.box(rod, Vector3(0.9, 0.08, 0.08), M.metal(STEEL), Vector3(0.45, 0, 0))
	p["rod"] = rod
	p["steam"] = M.particles(r, Vector3(-0.3, 1.2, -0.35), "smoke")
	for x in [-1.45, 1.45]:
		_flange(r, Vector3(x, 0.4, -0.35), true, Color(0.85, 0.85, 0.88))
	p["light"] = M.light(r, Vector3(0, 1.4, 0), Color(0.6, 0.8, 1.0), 3.0)


static func _pumpjack(r: Node3D, p: Dictionary) -> void:
	M.box(r, Vector3(2.8, 0.2, 2.8), M.metal(Color(0.3, 0.3, 0.32)), Vector3(0, 0.1, 0))
	var red := M.paint(Color(0.62, 0.18, 0.15), 0.5)
	# Bohrloch
	M.cyl(r, 0.25, 0.3, 0.3, M.metal(DARK), Vector3(0.95, 0.3, 0))
	M.cyl(r, 0.05, 0.05, 1.2, M.metal(STEEL), Vector3(0.95, 0.9, 0))
	# A-Rahmen
	for z in [-0.3, 0.3]:
		M.box(r, Vector3(0.1, 1.7, 0.1), red, Vector3(-0.25, 0.95, z), Vector3(0, 0, 0.2))
		M.box(r, Vector3(0.1, 1.7, 0.1), red, Vector3(0.25, 0.95, z), Vector3(0, 0, -0.2))
	var beam := Node3D.new()
	beam.position = Vector3(0, 1.8, 0)
	r.add_child(beam)
	M.box(beam, Vector3(2.2, 0.18, 0.22), red, Vector3(0, 0, 0))
	M.box(beam, Vector3(0.3, 0.55, 0.26), red, Vector3(1.05, -0.15, 0))   # Pferdekopf
	M.box(beam, Vector3(0.36, 0.36, 0.3), M.metal(DARK), Vector3(-1.0, -0.1, 0))
	p["beam"] = beam
	# Getriebe/Motor hinten
	M.box(r, Vector3(0.7, 0.6, 0.8), M.metal(Color(0.35, 0.36, 0.38)), Vector3(-0.9, 0.5, 0))
	var crank := Node3D.new()
	crank.position = Vector3(-0.9, 0.6, 0.5)
	r.add_child(crank)
	M.box(crank, Vector3(0.6, 0.12, 0.08), M.paint(YELLOW), Vector3(0.15, 0, 0))
	p["crank"] = crank
	for side in [-1.0, 1.0]:
		_flange(r, Vector3(0.95, 0.25, 1.3 * side), false, Color(0.2, 0.18, 0.2))
	_flange(r, Vector3(1.3, 0.25, 0.0), true, Color(0.2, 0.18, 0.2))


static func _tank(r: Node3D, pos: Vector3, rad: float, h: float, col: Color) -> void:
	M.cyl(r, rad, rad, h, M.metal(col, 0.4, 0.5), pos + Vector3(0, h * 0.5, 0), Vector3.ZERO, 24)
	M.sphere(r, rad, M.metal(col, 0.4, 0.5), pos + Vector3(0, h, 0), Vector3(1, 0.35, 1), true)
	for k in 3:
		M.cyl(r, rad + 0.02, rad + 0.02, 0.04, M.metal(DARK), pos + Vector3(0, h * (0.25 + k * 0.3), 0), Vector3.ZERO, 24)


static func _refinery(r: Node3D, p: Dictionary) -> void:
	M.box(r, Vector3(4.8, 0.25, 4.8), M.metal(Color(0.32, 0.32, 0.34)), Vector3(0, 0.125, 0))
	var white := Color(0.75, 0.76, 0.78)
	_tank(r, Vector3(-1.3, 0.25, -1.3), 0.75, 1.4, white)
	_tank(r, Vector3(-1.3, 0.25, 1.3), 0.75, 1.4, white)
	# Destillationskolonne
	M.cyl(r, 0.45, 0.5, 3.6, M.metal(Color(0.6, 0.62, 0.65), 0.5, 0.4), Vector3(0.6, 2.05, -0.4), Vector3.ZERO, 20)
	for k in 6:
		M.cyl(r, 0.52, 0.52, 0.06, M.metal(DARK), Vector3(0.6, 0.6 + k * 0.6, -0.4), Vector3.ZERO, 20)
	M.box(r, Vector3(0.08, 3.5, 0.08), M.paint(YELLOW), Vector3(1.1, 2.0, -0.4))
	# Fackel
	M.cyl(r, 0.06, 0.08, 3.0, M.metal(DARK), Vector3(1.8, 1.75, 1.8))
	var flame := M.emissive_unique(Color(1.0, 0.55, 0.15), 0.0)
	M.sphere(r, 0.14, flame, Vector3(1.8, 3.35, 1.8), Vector3(1, 1.8, 1))
	p["glow_mat"] = flame
	p["fire"] = M.particles(r, Vector3(1.8, 3.4, 1.8), "fire")
	p["light"] = M.light(r, Vector3(1.8, 3.5, 1.8), Color(1.0, 0.55, 0.2), 6.0)
	# Rohrleitungen zwischen den Teilen
	var pm := M.metal(PIPE_COL)
	M.cyl(r, 0.09, 0.09, 2.2, pm, Vector3(-0.35, 1.3, -1.3), Vector3(0, 0, PI * 0.5), 10)
	M.cyl(r, 0.09, 0.09, 2.6, pm, Vector3(-1.3, 1.0, 0), Vector3(PI * 0.5, 0, 0), 10)
	M.cyl(r, 0.09, 0.09, 1.8, pm, Vector3(1.4, 0.5, 0.7), Vector3(PI * 0.5, 0, 0), 10)
	_flange(r, Vector3(2.3, 0.4, 0.0), true, Color(0.7, 0.35, 0.75))
	for z in [-2.3, 2.3]:
		_flange(r, Vector3(-0.5, 0.4, z), false, Color(0.2, 0.18, 0.2))
	_flange(r, Vector3(-2.3, 0.4, 0.0), true, Color(0.2, 0.18, 0.2))
	_machine_extras(r, p, 2.6, Vector3(2.0, 0.6, -2.0))


static func _chem_plant(r: Node3D, p: Dictionary) -> void:
	M.box(r, Vector3(2.85, 0.3, 2.85), M.metal(Color(0.32, 0.36, 0.34)), Vector3(0, 0.15, 0))
	var green := M.paint(Color(0.3, 0.52, 0.42))
	M.box(r, Vector3(2.4, 0.5, 2.4), green, Vector3(0, 0.55, 0))
	var liquid := M.emissive_unique(Color(0.6, 0.3, 0.7), 0.0)
	for z in [-0.6, 0.6]:
		M.cyl(r, 0.5, 0.5, 0.6, M.metal(Color(0.55, 0.57, 0.6)), Vector3(-0.3, 1.1, z), Vector3.ZERO, 20)
		M.cyl(r, 0.42, 0.42, 0.05, liquid, Vector3(-0.3, 1.41, z), Vector3.ZERO, 20)
		M.sphere(r, 0.45, M.glass(Color(0.7, 0.9, 1.0), 0.3), Vector3(-0.3, 1.42, z), Vector3(1, 0.7, 1), true)
	p["glow_mat"] = liquid
	var stir := Node3D.new()
	stir.position = Vector3(-0.3, 1.5, -0.6)
	r.add_child(stir)
	M.box(stir, Vector3(0.7, 0.04, 0.06), M.metal(STEEL))
	p["spin"] = stir
	M.cyl(r, 0.1, 0.12, 1.1, M.metal(DARK), Vector3(0.8, 1.3, 0.8))
	p["smoke"] = M.particles(r, Vector3(0.8, 1.9, 0.8), "smoke")
	_flange(r, Vector3(1.45, 0.4, 0.0), true, Color(0.85, 0.75, 0.3))
	for z in [-1.45, 1.45]:
		_flange(r, Vector3(-0.5, 0.4, z), false)
	_flange(r, Vector3(-1.45, 0.4, 0.0), true)
	_out_port(r, 3, 1.36, 0.42)
	_machine_extras(r, p, 2.0, Vector3(1.18, 0.85, -1.18))


static func _centrifuge(r: Node3D, p: Dictionary) -> void:
	M.box(r, Vector3(2.85, 0.3, 2.85), M.metal(Color(0.34, 0.36, 0.34)), Vector3(0, 0.15, 0))
	var glow := M.emissive_unique(Color(0.35, 1.0, 0.35), 0.3)
	var spin := Node3D.new()
	spin.position = Vector3(0, 0.3, 0)
	r.add_child(spin)
	for k in 3:
		var a := k * TAU / 3.0
		var pos := Vector3(cos(a) * 0.65, 0, sin(a) * 0.65)
		M.cyl(spin, 0.36, 0.38, 1.6, M.metal(Color(0.72, 0.74, 0.76), 0.6, 0.35), pos + Vector3(0, 0.8, 0), Vector3.ZERO, 20)
		M.cyl(spin, 0.37, 0.37, 0.12, glow, pos + Vector3(0, 1.2, 0), Vector3.ZERO, 20)
		M.sphere(spin, 0.36, M.metal(DARK), pos + Vector3(0, 1.6, 0), Vector3(1, 0.4, 1), true)
	p["spin"] = spin
	p["glow_mat"] = glow
	p["light"] = M.light(r, Vector3(0, 2.0, 0), Color(0.4, 1.0, 0.4), 4.0)
	_out_port(r, 3, 1.36, 0.42)
	_machine_extras(r, p, 2.4, Vector3(1.18, 0.5, -1.18))


## Rezept-Symbol und Statuslampe wie bei der Montagemaschine
static func _machine_extras(r: Node3D, p: Dictionary, icon_y: float, lamp_pos: Vector3) -> void:
	var icon := Sprite3D.new()
	icon.pixel_size = 0.012
	icon.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	icon.position = Vector3(0, icon_y, 0)
	r.add_child(icon)
	p["icon"] = icon
	var lamp := M.emissive_unique(Color(0.3, 1.0, 0.4), 0.0)
	M.sphere(r, 0.09, lamp, lamp_pos)
	p["lamp"] = lamp


# ======================================================================
# Verteidigung
# ======================================================================
static func _wall(r: Node3D, p: Dictionary) -> void:
	var stone := M.textured("res://assets/tex3d/stone_wall.png", Color(0.95, 0.93, 0.9), 1.0)
	M.box(r, Vector3(1.0, 0.9, 1.0), stone, Vector3(0, 0.45, 0))
	M.box(r, Vector3(1.04, 0.1, 1.04), M.paint(Color(0.45, 0.43, 0.4)), Vector3(0, 0.93, 0))
	for x in [-0.3, 0.3]:
		for z in [-0.3, 0.3]:
			M.box(r, Vector3(0.22, 0.14, 0.22), stone, Vector3(x, 1.05, z))


static func _turret(r: Node3D, p: Dictionary, laser: bool) -> void:
	var base_col := Color(0.42, 0.4, 0.34) if not laser else Color(0.32, 0.33, 0.36)
	M.box(r, Vector3(1.8, 0.3, 1.8), M.metal(base_col, 0.45, 0.6), Vector3(0, 0.15, 0))
	for x in [-0.7, 0.7]:
		for z in [-0.7, 0.7]:
			M.box(r, Vector3(0.3, 0.35, 0.3), M.paint(YELLOW if not laser else Color(0.7, 0.12, 0.1)), Vector3(x, 0.32, z))
	M.cyl(r, 0.55, 0.7, 0.5, M.metal(Color(0.35, 0.36, 0.38)), Vector3(0, 0.55, 0), Vector3.ZERO, 20)
	var head := Node3D.new()
	head.position = Vector3(0, 0.95, 0)
	r.add_child(head)
	if not laser:
		M.box(head, Vector3(0.75, 0.45, 0.7), M.metal(Color(0.55, 0.48, 0.3), 0.5, 0.5), Vector3(-0.05, 0, 0))
		for z in [-0.13, 0.13]:
			M.cyl(head, 0.06, 0.07, 0.8, M.metal(DARK), Vector3(0.65, 0.02, z), Vector3(0, 0, PI * 0.5), 10)
		M.box(head, Vector3(0.3, 0.3, 0.2), M.metal(DARK), Vector3(-0.2, 0, 0.42))   # Munitionskasten
		var flash := M.emissive_unique(Color(1.0, 0.75, 0.3), 0.0)
		M.sphere(head, 0.14, flash, Vector3(1.1, 0.02, 0))
		p["flash"] = flash
	else:
		M.sphere(head, 0.42, M.metal(Color(0.72, 0.74, 0.78), 0.6, 0.3), Vector3(0, 0, 0), Vector3(1.2, 0.8, 1.0))
		M.cyl(head, 0.1, 0.12, 0.9, M.metal(Color(0.6, 0.62, 0.66)), Vector3(0.6, 0.05, 0), Vector3(0, 0, PI * 0.5), 12)
		for k in 3:
			M.cyl(head, 0.13, 0.13, 0.05, M.metal(DARK), Vector3(0.35 + k * 0.2, 0.05, 0), Vector3(0, 0, PI * 0.5), 12)
		var lens := M.emissive_unique(Color(1.0, 0.2, 0.15), 1.0)
		M.sphere(head, 0.09, lens, Vector3(1.06, 0.05, 0))
		p["flash"] = lens
	p["turret_head"] = head


static func _rod(r: Node3D, p: Dictionary) -> void:
	var cu := M.metal(Color(0.85, 0.55, 0.3), 0.8, 0.3)
	M.box(r, Vector3(0.6, 0.15, 0.6), M.paint(Color(0.45, 0.45, 0.43)), Vector3(0, 0.075, 0))
	for a in 3:
		var ang := a * TAU / 3.0
		M.cyl(r, 0.02, 0.03, 1.6, M.metal(STEEL), Vector3(cos(ang) * 0.18, 0.75, sin(ang) * 0.18), Vector3(sin(ang) * 0.12, 0, -cos(ang) * 0.12), 6)
	M.cyl(r, 0.03, 0.05, 3.2, cu, Vector3(0, 1.6, 0), Vector3.ZERO, 8)
	M.cyl(r, 0.0, 0.05, 0.4, cu, Vector3(0, 3.4, 0), Vector3.ZERO, 8)
	for k in 3:
		M.cyl(r, 0.09, 0.09, 0.04, M.glass(Color(0.6, 0.9, 0.85), 0.9), Vector3(0, 1.2 + k * 0.5, 0), Vector3.ZERO, 10)
	var tip := M.emissive_unique(Color(0.6, 0.8, 1.0), 0.0)
	M.sphere(r, 0.08, tip, Vector3(0, 3.6, 0))
	p["glow_mat"] = tip


static func _rover(r: Node3D, p: Dictionary) -> void:
	# kanonisch: Fahrtrichtung +X, 2×2 Felder
	var orange := M.paint(Color(0.92, 0.55, 0.15), 0.45)
	var frame := M.metal(Color(0.3, 0.31, 0.33), 0.6, 0.45)
	var body := Node3D.new()
	body.position = Vector3(0, 0.55, 0)
	r.add_child(body)
	M.box(body, Vector3(1.6, 0.22, 1.0), frame, Vector3(0, 0, 0))
	M.box(body, Vector3(0.55, 0.28, 0.95), orange, Vector3(0.55, 0.22, 0), Vector3(0, 0, -0.12))   # Motorhaube
	M.box(body, Vector3(0.5, 0.3, 0.9), orange, Vector3(-0.55, 0.22, 0))                           # Ladefläche
	M.box(body, Vector3(0.4, 0.06, 0.8), M.paint(Color(0.15, 0.15, 0.16)), Vector3(-0.55, 0.38, 0))
	# Sitz & Überrollbügel
	M.box(body, Vector3(0.3, 0.12, 0.5), M.paint(Color(0.2, 0.2, 0.22)), Vector3(-0.05, 0.18, 0))
	M.box(body, Vector3(0.08, 0.45, 0.5), M.paint(Color(0.2, 0.2, 0.22)), Vector3(-0.2, 0.4, 0))
	for z in [-0.42, 0.42]:
		M.cyl(body, 0.03, 0.03, 0.75, frame, Vector3(-0.15, 0.5, z), Vector3(0, 0, 0.25), 6)
	M.cyl(body, 0.03, 0.03, 0.85, frame, Vector3(-0.06, 0.86, 0), Vector3(PI * 0.5, 0, 0), 6)
	# Scheinwerfer & Antenne
	var lamp := M.emissive_unique(Color(1.0, 0.95, 0.8), 0.0)
	for z in [-0.3, 0.3]:
		M.sphere(body, 0.07, lamp, Vector3(0.84, 0.2, z))
	M.cyl(body, 0.01, 0.015, 0.9, M.metal(DARK), Vector3(-0.7, 0.8, -0.35), Vector3.ZERO, 4)
	M.sphere(body, 0.035, M.emissive(Color(1.0, 0.3, 0.2), 3.0), Vector3(-0.7, 1.26, -0.35))
	p["lamp"] = lamp
	var wheels := []
	for x in [-0.55, 0.55]:
		for z in [-0.6, 0.6]:
			var wn := Node3D.new()
			wn.position = Vector3(x, 0.32, z)
			r.add_child(wn)
			M.cyl(wn, 0.32, 0.32, 0.24, M.paint(Color(0.1, 0.1, 0.11), 0.9), Vector3.ZERO, Vector3(PI * 0.5, 0, 0), 16)
			M.cyl(wn, 0.16, 0.16, 0.26, M.metal(Color(0.7, 0.7, 0.72)), Vector3.ZERO, Vector3(PI * 0.5, 0, 0), 10)
			for k in 3:
				M.box(wn, Vector3(0.62, 0.05, 0.2), M.paint(Color(0.14, 0.14, 0.15)), Vector3.ZERO, Vector3(0, 0, k * PI / 3.0))
			wheels.append(wn)
	p["wheels"] = wheels
	p["rover_body"] = body


static func update_rover(p: Dictionary, speed: float, dt: float, night: float, t: float) -> void:
	for w in p["wheels"]:
		w.rotation.z -= speed * dt / 0.32
	p["rover_body"].position.y = 0.55 + (sin(t * 23.0) * 0.015 if speed > 0.1 else 0.0)
	p["lamp"].emission_energy_multiplier = 3.0 * night


static func update(p: Dictionary, b, dt: float, night: float) -> void:
	var blink := int(Time.get_ticks_msec() / 450) % 2 == 0
	if p.has("belt_mats"):
		var fr := float(int(b.world.time * 32.0 * 2.0) % 16) / 16.0
		for m in p["belt_mats"]:
			m.uv1_offset = Vector3(-fr, 0, 0)
	if p.has("head"):
		p["head"].rotation.y = b.spin
	if p.has("flap"):
		p["flap"].rotation.y = lerp_angle(p["flap"].rotation.y, 0.5 if b.next_lane == 1 else -0.5 + PI, dt * 8.0)
	if p.has("status"):
		var st: Sprite3D = p["status"]
		var show := false
		if b.stun > 0.0 or (b.max_hp() > 0.0 and b.hp < b.max_hp() * 0.5):
			st.texture = M.tex("res://assets/fx/warn_damage.png")
			show = true
		elif b.type == "gun_turret" and b.ammo <= 0:
			st.texture = M.tex("res://assets/icons/ammo.png")
			show = true
		elif b.is_consumer() and b.wants_power() and b.power_sat < 0.05:
			st.texture = M.tex("res://assets/fx/warn_power.png")
			show = true
		elif b.type in ["burner_drill", "furnace", "generator", "burner_inserter", "boiler"] and not b.has_fuel():
			var needs: bool = b.type != "furnace" or b.src_count > 0
			if b.type == "burner_drill":
				needs = not b.exhausted
			if needs:
				st.texture = M.tex("res://assets/fx/warn_fuel.png")
				show = true
		st.visible = show and blink
	if p.has("screens"):
		for scr in p["screens"]:
			scr.emission_energy_multiplier = 1.8 if b.working else 0.5
	match b.type:
		"burner_drill", "electric_drill":
			if b.working:
				p["spin"].rotation.y += dt * 6.0
				p["spin"].position.y = sin(b.anim * 8.0) * 0.03
			if p.has("glow_mat"):
				p["glow_mat"].emission_energy_multiplier = (2.5 + sin(b.anim * 13.0)) if b.working else 0.0
				p["smoke"].emitting = b.working
				p["light"].light_energy = (0.8 + 1.5 * night) if b.working else 0.0
			if p.has("lamp"):
				p["lamp"].emission_energy_multiplier = 3.0 if b.working else 0.4
				p["lamp"].emission = Color(0.3, 1.0, 0.4) if b.working else Color(1.0, 0.5, 0.1)
		"furnace":
			var h: float = b.heat
			var fl := 0.8 + 0.2 * sin(Time.get_ticks_msec() * 0.011 + b.pos.x)
			p["glow_mat"].emission_energy_multiplier = h * 3.0 * fl
			p["fire"].emitting = h > 0.3
			p["smoke"].emitting = h > 0.3
			p["light"].light_energy = h * fl * (0.8 + 2.2 * night)
		"assembler":
			if b.working:
				p["spin"].rotation.y += dt * 2.0
			var lamp: StandardMaterial3D = p["lamp"]
			lamp.emission = Color(0.3, 1.0, 0.4) if b.working else (Color(1.0, 0.6, 0.15) if b.recipe != "" else Color(0.5, 0.5, 0.5))
			lamp.emission_energy_multiplier = 3.0
			var ic: Sprite3D = p["icon"]
			if b.recipe != "":
				ic.texture = Gfx.icon(b.recipe)
				ic.visible = true
			else:
				ic.visible = false
		"lab":
			if b.working:
				p["spin"].rotation.y += dt * 2.5
			p["glow_mat"].emission_energy_multiplier = 3.0 if b.working else 0.4
			p["light"].light_energy = (0.6 + 1.2 * night) if b.working else 0.0
		"generator":
			if b.working:
				p["wheel"].rotation.z -= dt * (2.0 + 6.0 * clampf(b.last_kj * 60.0 / b.supply_kw, 0, 1))
			p["glow_mat"].emission_energy_multiplier = (2.5 + sin(b.anim * 12.0)) if b.working else 0.0
			p["smoke"].emitting = b.working
			p["light"].light_energy = (0.8 + 1.6 * night) if b.working else 0.0
		"inserter", "burner_inserter":
			update_inserter(p, b, dt)
		"gun_turret", "laser_turret":
			p["turret_head"].rotation.y = -b.aim + b.dir * PI * 0.5
			var fm: StandardMaterial3D = p["flash"]
			if b.laser:
				fm.emission_energy_multiplier = 8.0 if b.shot_t > 0.0 else (1.5 if b.power_sat > 0.5 else 0.2)
			else:
				fm.emission_energy_multiplier = 9.0 if b.shot_t > 0.0 else 0.0
		"lightning_rod":
			p["glow_mat"].emission_energy_multiplier = 0.5 + (3.0 if b.world.hz.weather == "storm" and int(Time.get_ticks_msec() / 700) % 3 == 0 else 0.0)
		"pipe":
			var arms: Array = p["arms"]
			for k in 4:
				var wd: int = (k + b.dir) % 4
				var o = b.world.building_at(b.pos + Data.DIRS[wd])
				arms[k].visible = o != null and (o.type == "pipe" or o.has_fluids())
			var f: String = b.current_fluid()
			var fm: StandardMaterial3D = p["fluid_mat"]
			if f != "":
				fm.emission = Data.FLUIDS[f]["color"]
				fm.albedo_color = Data.FLUIDS[f]["color"]
				fm.emission_energy_multiplier = 0.3 + b.fill() * 1.2
			else:
				fm.albedo_color = Color(0.2, 0.2, 0.2)
				fm.emission_energy_multiplier = 0.0
		"offshore_pump":
			if b.working:
				p["spin"].rotation.y += dt * 8.0
			p["water_fx"].emitting = false
		"boiler":
			var fl := 0.8 + 0.2 * sin(Time.get_ticks_msec() * 0.011 + b.pos.x)
			p["glow_mat"].emission_energy_multiplier = 3.0 * fl if b.working else 0.0
			p["smoke"].emitting = b.working
			p["steam"].emitting = b.working
			p["light"].light_energy = (0.8 + 1.6 * night) * fl if b.working else 0.0
		"steam_engine":
			if b.working:
				p["wheel"].rotation.z -= dt * (1.5 + 6.0 * clampf(b.last_kj * 60.0 / b.supply_kw, 0, 1))
			p["rod"].position.x = 0.15 * sin(-p["wheel"].rotation.z)
			p["steam"].emitting = b.working
			p["light"].light_energy = 0.0
		"pumpjack":
			if b.working:
				p["crank"].rotation.z += dt * 2.5
			p["beam"].rotation.z = sin(p["crank"].rotation.z) * 0.22
		"oil_refinery", "chemical_plant", "centrifuge":
			if b.working and p.has("spin"):
				p["spin"].rotation.y += dt * (9.0 if b.type == "centrifuge" else 3.0)
			if b.type == "oil_refinery":
				var ff := 0.8 + 0.2 * sin(Time.get_ticks_msec() * 0.013 + b.pos.x)
				p["glow_mat"].emission_energy_multiplier = 3.5 * ff if b.working else 0.0
				p["fire"].emitting = b.working
				p["light"].light_energy = (0.8 + 2.0 * night) * ff if b.working else 0.0
			elif b.type == "chemical_plant":
				var lc: Color = Color(0.7, 0.35, 0.75)
				if b.recipe == "sulfur":
					lc = Color(0.95, 0.85, 0.2)
				elif b.recipe == "solid_fuel":
					lc = Color(0.5, 0.4, 0.3)
				p["glow_mat"].emission = lc
				p["glow_mat"].emission_energy_multiplier = 1.6 if b.working else 0.2
				p["smoke"].emitting = b.working
			else:
				p["glow_mat"].emission_energy_multiplier = 2.5 if b.working else 0.3
				p["light"].light_energy = (0.5 + 1.2 * night) if b.working else 0.0
			var lamp2: StandardMaterial3D = p["lamp"]
			lamp2.emission = Color(0.3, 1.0, 0.4) if b.working else (Color(1.0, 0.6, 0.15) if b.recipe != "" else Color(0.5, 0.5, 0.5))
			lamp2.emission_energy_multiplier = 3.0
			var ic2: Sprite3D = p["icon"]
			ic2.visible = b.recipe != ""
			if b.recipe != "":
				ic2.texture = Gfx.icon(Data.recipe_icon(b.recipe))
		"ship":
			update_ship(p, b, dt, night)

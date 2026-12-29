extends RefCounted
## Statuslampe mit Kabelanschluss an jeder Maschine: grün = genug Strom, gelb = etwa die Hälfte, rot = aus oder kaum Strom.
## Erzeuger und Speicher bekommen denselben Anschluss ohne Lampe.

const M := preload("res://scripts/view3d/mat.gd")
const Orte := preload("res://scripts/view3d/anschluss_orte.gd")
const FARBEN := [Color(1.0, 0.05, 0.02), Color(1.0, 0.62, 0.0), Color(0.02, 1.0, 0.14)]
const GROSS := 1.45                  # Maßstab an großen Maschinen
const KABEL_Y := 0.27                # hier sitzt das Kabel am Pfosten
const KLEIN := 0.8                  # Maßstab an Greifarmen und anderen 1×1-Teilen

## Erzeuger und Speicher: Anschluss ohne Lampe
const OHNE := ["generator", "wind_turbine", "solar_panel", "steam_engine", "steam_turbine", "bio_plant", "accumulator"]

static var _glas: Array = []
static var _schein: Array = []
static var _aus: StandardMaterial3D


static func hat(type: String) -> bool:
	return Orte.LAMPE.has(type)


static func mass(type: String) -> float:
	return KLEIN if Data.building_size(type, 0) == Vector2i.ONE else GROSS


## Die Orte sind an den Modellen in heutiger Größe gemessen. In Welten mit früheren Maßen (und bei alten Bohrern)
## sind die Modelle kleiner oder größer, dann wandern Lampe und Buchsen im selben Verhältnis mit
static func verhaeltnis(type: String, breite: int) -> float:
	if Data.orig_size(type) == Vector2i.ONE or type in Data.WIE_GEBAUT:
		return 1.0
	if Data.is_drill(type):
		return float(breite) / float(Data.gross_size(type).x)
	return 1.0 if Data.big else float(Data.orig_size(type).x) / float(Data.gross_size(type).x)


static func farbe(b) -> Color:
	return FARBEN[b.world.power.licht(b)]


static func _stoffe() -> void:
	if not _glas.is_empty():
		return
	for c: Color in FARBEN:
		var m := M.emissive_unique(c, 1.5)
		m.albedo_color = c.darkened(0.25)
		m.emission = c if c.r > 0.5 else Color(0.0, 0.72, 0.09)
		_glas.append(m)
		var s := StandardMaterial3D.new()
		s.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		s.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		s.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		s.billboard_keep_scale = true
		s.albedo_texture = Gfx.soft
		s.albedo_color = Color(c.r, c.g, c.b, 0.30)
		s.disable_receive_shadows = true
		s.disable_fog = true
		_schein.append(s)
	_aus = M.emissive_unique(Color(0.35, 0.36, 0.38), 0.0)


## An ein frisch gebautes Modell setzen; k = Maßstab des ganzen Modells
static func dran(p: Dictionary, type: String, k: Vector3, lampe: bool, breite: int) -> void:
	_stoffe()
	var v := verhaeltnis(type, breite)
	var o: Vector3 = Orte.LAMPE[type] * v
	var n := Node3D.new()
	var s := mass(type) * lerpf(v, 1.0, 0.35)
	n.position = o / k
	n.scale = Vector3.ONE * s / k
	p["root"].add_child(n)
	var dk := M.paint(Color(0.12, 0.125, 0.14), 0.45)
	var ker := M.paint(Color(0.62, 0.60, 0.55), 0.3)
	M.cyl(n, 0.10, 0.115, 0.05, dk, Vector3(0, 0.02, 0), Vector3.ZERO, 16)
	M.cyl(n, 0.030, 0.036, 0.40, dk, Vector3(0, 0.22, 0), Vector3.ZERO, 10)
	for i in 2:
		M.cyl(n, 0.062, 0.070, 0.035, ker, Vector3(0, 0.23 + i * 0.06, 0), Vector3.ZERO, 14)
	if not lampe:
		M.cyl(n, 0.045, 0.055, 0.05, dk, Vector3(0, 0.43, 0), Vector3.ZERO, 12)
		return
	M.cyl(n, 0.118, 0.100, 0.045, dk, Vector3(0, 0.415, 0), Vector3.ZERO, 18)
	var g := M.cyl(n, 0.082, 0.102, 0.15, _aus, Vector3(0, 0.51, 0), Vector3.ZERO, 18)
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	M.cyl(n, 0.030, 0.088, 0.035, dk, Vector3(0, 0.60, 0), Vector3.ZERO, 18)
	var h := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.72, 0.72)
	h.mesh = q
	h.position = Vector3(0, 0.51, 0)
	h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	h.visible = false
	n.add_child(h)
	p["s_glas"] = g
	p["s_schein"] = h


## je Bild für Gebäude in der Nähe
static func update(p: Dictionary, b) -> void:
	if not p.has("s_glas"):
		return
	var z: int = b.world.power.licht(b)
	if z == int(p.get("s_z", -1)):
		p["s_n"] = 0
		return
	# kurz abwarten, damit die Lampe an einer Grenze nicht flackert
	p["s_n"] = int(p.get("s_n", 0)) + 1
	if p.has("s_z") and int(p["s_n"]) < 14:
		return
	p["s_z"] = z
	p["s_n"] = 0
	(p["s_glas"] as MeshInstance3D).material_override = _glas[z]
	(p["s_schein"] as MeshInstance3D).material_override = _schein[z]
	(p["s_schein"] as MeshInstance3D).visible = true


## einmal je Bild: rote Lampen pulsieren
static func puls(nacht: float) -> void:
	if _glas.is_empty():
		return
	var t := Time.get_ticks_msec() * 0.001
	var a := 0.72 + 0.28 * sin(t * 5.0)
	_glas[0].emission_energy_multiplier = (1.5 + 0.4 * nacht) * a
	_schein[0].albedo_color.a = (0.32 + 0.12 * nacht) * a


## Kabelanschluss einer Maschine in Kacheln (ohne Bodenhöhe)
static func punkt(b) -> Vector3:
	var v := verhaeltnis(b.type, _breite(b))
	return dreh(Orte.LAMPE.get(b.type, Vector3(0, 0.5, 0)) * v, b.dir) + Vector3(0, KABEL_Y * mass(b.type) * lerpf(v, 1.0, 0.35), 0)


static func _breite(b) -> int:
	return b.size.x if b.dir % 2 == 0 else b.size.y


static func dreh(v: Vector3, d: int) -> Vector3:
	return v.rotated(Vector3.UP, -d * PI * 0.5)


## Buchse am Rand: seite 0 Ost, 1 Süd, 2 West, 3 Nord (in der Welt), ab = Ort der Berührung ab der Gebäudemitte
static func rand(b, seite: int, ab: Vector2) -> Vector3:
	if not Orte.RAND.has(b.type):
		return Vector3(ab.x, 0.3, ab.y)
	var l := dreh(Vector3(ab.x, 0, ab.y), -b.dir)
	var reihe: Array = Orte.RAND[b.type][posmod(seite - b.dir, 4)]
	var laengs: float = l.z if posmod(seite - b.dir, 4) % 2 == 0 else l.x
	var v := verhaeltnis(b.type, _breite(b))
	return dreh(reihe[clampi(floori(laengs / v + reihe.size() * 0.5), 0, reihe.size() - 1)] * v, b.dir)

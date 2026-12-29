extends Node3D
## Ansicht zum Modus „Neue Heimat“: die Fähren von der Erde und die Bewohner. Was jemand vorhat, sagt heimat.gd (plan);
## hier laufen die Figuren dorthin. Wer weit weg oder nicht im Bild ist, kostet fast nichts.

const D := preload("res://scripts/heimat/daten.gd")
const FA := preload("res://scripts/view3d/faehre3d.gd")
const PILOT := preload("res://scripts/view3d/pilot.gd")
const SCHIFF := preload("res://scripts/view3d/schiff3d.gd")
const WEG := preload("res://scripts/heimat/weg.gd")
const T := 32.0
const GROSS := 0.5               # Maßstab wie die Spielfigur
const FIGUREN := 36              # so viele Bewohner werden höchstens gezeichnet, die nächsten zuerst
const ANZUG := [Color(0.16, 0.36, 0.70), Color(0.12, 0.46, 0.34), Color(0.72, 0.42, 0.10), Color(0.52, 0.20, 0.44), Color(0.62, 0.16, 0.14), Color(0.10, 0.44, 0.56), Color(0.58, 0.56, 0.20)]
const P9 := preload("res://scripts/view3d/pack9.gd")
const MENSCH := preload("res://scripts/view3d/mensch3d.gd")
const Echt := preload("res://scripts/view3d/echt.gd")
const I3 := preload("res://scripts/view3d/items3d.gd")
const RAMPE_AUS := -3.75         # hier (Maß der Fähre) stehen alle wieder auf dem Boden

static var _lib: AnimationLibrary

var view = null
var world = null
var main = null
var weg = WEG.new()
var strv = null                  # Straßennetz (strassen_view.gd)
var verk = null                  # Autos und Busse (verkehr_view.gd)
var leute := {}                  # Kennung -> Figur
const ARCHE := preload("res://scripts/view3d/arche3d.gd")
var arche := {}                  # die Arche im Anflug
var fw = null                    # Feuerwerk
var faehre := {}
var _da := {}                    # Kennungen, die es beim Laden schon gab
var _staub := 0.0
var _laut := 0.0
var _schub := 0.0                # lautestes Triebwerk in diesem Bild
var _rampe := 0.0
var _z := ""
var _spricht := 0                # Kennung
var _sagt := 0.0
var _rufe := 0.0
var _jung := {}                  # Kachel -> [Knoten, Endgröße, gepflanzt]
var _pl_t := 0.0
var _gruen_n := -1               # zuletzt gebaute Stufe des grünen Landes
var _planet_an := false
var _blase: PanelContainer
var _blase_n: Label
var _blase_t: Label


func setup(v, w, m) -> void:
	view = v
	world = w
	main = m
	weg.world = w
	strv = preload("res://scripts/heimat/strassen_view.gd").new()
	add_child(strv)
	strv.setup(v, w)
	verk = preload("res://scripts/heimat/verkehr_view.gd").new()
	add_child(verk)
	verk.setup(v, w, self)


func on_new_world() -> void:
	for id in leute:
		_weg(leute[id])
	leute = {}
	if not faehre.is_empty():
		faehre["root"].queue_free()
	faehre = {}
	if not arche.is_empty():
		arche["root"].queue_free()
	arche = {}
	if fw != null:
		fw.queue_free()
		fw = null
	weg.leeren()
	strv.leeren()
	verk.leeren()
	_spricht = 0
	_sagt = 0.0
	if _blase != null:
		_blase.visible = false
	_da = {}
	for t in _jung:
		_jung[t][0].queue_free()
	_jung = {}
	_gruen_n = -1
	_pl_t = 0.0
	_planet_werte(world.heimat)
	if world.heimat != null:
		_gruen_n = int(world.heimat.werte["boden"] * 25.0)
		for s in world.heimat.siedler:
			_da[s["id"]] = true


func _weg(f: Dictionary) -> void:
	f["root"].queue_free()
	if f.has("karre"):
		f["karre"]["root"].queue_free()


func update(dt: float, night: float) -> void:
	var h = world.heimat
	strv.update(dt, night)
	if h == null:
		if not leute.is_empty() or not faehre.is_empty():
			on_new_world()
		return
	if main.paused and not Net.is_multi():
		dt = 0.0
	weg.schritt(dt)
	verk.update(dt, night)
	_schub = 0.0
	_faehre(h, dt, night)
	_fest(h, dt)
	_helios(dt)
	_laut = lerpf(_laut, _schub, minf(1.0, dt * 5.0))
	Sfx.set_loop("loop_schub", 0.0 if main.paused else _laut)
	_leute(h, dt, night)
	_reden(h, dt)
	_pl_t -= dt
	if _pl_t <= 0.0:
		_pl_t = 0.5
		_planet_werte(h)
		_jungwuchs(h)
		var st := int(h.werte["boden"] * 25.0)
		if st != _gruen_n:
			# Gras und Blumen passend zum besseren Boden neu setzen, nach und nach
			_gruen_n = st
			for c in view.cchunks.keys():
				view._neu_c(c)


# ---------------------------------------------------------------- Der Planet
## Werte für die Shader von Boden, Gras und Wasser (planet.gdshaderinc); null = klassischer Modus
func _planet_werte(h) -> void:
	if h == null:
		if _planet_an:
			_planet_an = false
			RenderingServer.global_shader_parameter_set("planet_gruen", Vector4(0, 0, 1, 0))
			RenderingServer.global_shader_parameter_set("planet_wasser", 0.0)
		return
	_planet_an = true
	var k: Array = h.gruen_kreis()
	RenderingServer.global_shader_parameter_set("planet_gruen", Vector4(k[0].x, k[0].y, k[1], k[2]))
	RenderingServer.global_shader_parameter_set("planet_wasser", lerpf(-0.9, 1.0, h.werte["wasser"]))


## Setzlinge wachsen; ausgewachsene Bäume übernimmt die Landschaft (gleiche Lage und Größe wie in view3d.gd)
func _jungwuchs(h) -> void:
	var da := {}
	for e in h.jung:
		var t: Vector2i = e[0]
		da[t] = true
		if not _jung.has(t):
			var art: String = Echt.art(int(e[1]), view._h(t.x, t.y, 12))
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.mesh = Echt.klein(art)
			mm.set_meta("art", art)
			mm.instance_count = 1
			mm.set_instance_transform(0, Transform3D())
			mm.set_instance_color(0, Color(1.0, 1.0, view._h(t.x, t.y, 5)))
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			mi.custom_aabb = AABB(Vector3(-6, -1, -6), Vector3(12, 14, 12))
			mi.visibility_range_end = 120.0
			mi.position = Vector3(t.x + 0.5 + (view._h(t.x, t.y, 7) - 0.5) * 0.3, 0, t.y + 0.5 + (view._h(t.x, t.y, 8) - 0.5) * 0.3)
			mi.position.y = view.gy(mi.position.x, mi.position.z)
			mi.rotation.y = view._h(t.x, t.y, 6) * TAU
			add_child(mi)
			var s: float = 0.78 + view._h(t.x, t.y, 9) * 0.50
			_jung[t] = [mi, Vector3(s, s * (0.9 + view._h(t.x, t.y, 4) * 0.25), s), float(e[2])]
		var k: float = clampf((world.time - _jung[t][2]) / D.WACHSEN, 0.0, 1.0)
		_jung[t][0].scale = _jung[t][1] * lerpf(0.07, 1.0, pow(k, 1.25))
		var netz: MultiMesh = _jung[t][0].multimesh
		if k > 0.4 and netz.has_meta("art"):
			netz.mesh = Echt.stufen(netz.get_meta("art"))[1]
			netz.remove_meta("art")
	for t in _jung.keys():
		if not da.has(t):
			# der fertige Baum erscheint erst mit dem neuen Bewuchs des Chunks
			_jung[t][0].queue_free() if not view._alt_v.has(Vector2i(t.x >> 4, t.y >> 4)) else null
			if not view._alt_v.has(Vector2i(t.x >> 4, t.y >> 4)):
				_jung.erase(t)


# ---------------------------------------------------------------- Fähre
func _faehre(h, dt: float, night: float) -> void:
	var s: Dictionary = h.schiff
	var platz = world.building_at(s["ort"]) if not s.is_empty() else null
	if not s.is_empty() and h.ist_arche():
		_arche(h, s, dt, night)
		return
	if not arche.is_empty():
		arche["root"].queue_free()
		arche = {}
	var rest: float = h.ANFLUG - float(s.get("t", 0.0))
	if platz == null or platz.type != "landing_site" or (s["z"] == "anflug" and rest > h.SICHTBAR):
		if not faehre.is_empty():
			faehre["root"].queue_free()
			faehre = {}
		_z = ""
		return
	if faehre.is_empty():
		var art: Dictionary = h.naechstes() if not h.naechstes().is_empty() else D.WEITERE
		var gross: bool = art.get("gross", false)
		faehre = FA.bauen(art.get("schrift", "PIONIER"), "gruen" if gross else "blau", gross)
		faehre["root"].scale = Vector3.ONE * (1.34 if gross else 1.0)
		add_child(faehre["root"])
		_rampe = 1.0 if s["z"] == "steht" else 0.0
	var c: Vector2 = platz.center_px() / T
	var boden: float = _platz_y(platz)
	var gier: float = -platz.dir * PI * 0.5 + PI
	var l := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	match s["z"]:
		"anflug":
			l = FA.anflug(clampf(1.0 - rest / h.SICHTBAR, 0.0, 1.0))
			_rampe = 0.0
		"steht":
			var ende: float = 4.0 + int(s["n"]) * h.raus_t() + h.WARTET
			var zu: bool = float(s["t"]) > ende - 3.0
			_rampe = move_toward(_rampe, 0.0 if zu else (1.0 if float(s["t"]) > 0.9 else 0.0), dt / 2.0)
			if _z == "anflug":
				Sfx.play_at("sonde_landet", c * T, 1.0, 0.0)
			l[3] = clampf((float(s["t"]) - ende + 1.6) / 1.6, 0.0, 1.0) * 0.25
		"abflug":
			l = FA.abflug(clampf(float(s["t"]) / h.ABFLUG, 0.0, 1.0))
			l[3] = maxf(l[3], 0.25)
			_rampe = 0.0
			if _z == "steht":
				Sfx.play_at("launch", c * T, 0.8, 0.0)
	_z = s["z"]
	var r: Node3D = faehre["root"]
	var nase := Vector3(cos(gier), 0, -sin(gier))
	r.position = Vector3(c.x, boden + l[1], c.y) + nase * (float(l[0]) if s["z"] == "abflug" else -float(l[0]))
	r.rotation.y = gier
	(faehre["rumpf"] as Node3D).rotation.z = l[2]
	FA.stellen(faehre, l[3], l[4], l[5], smoothstep(0.0, 1.0, _rampe), float(l[1]) / r.scale.x, night)
	# Staub über dem Platz und Triebwerkslärm
	var nah: float = clampf(1.0 - (float(l[1]) - 1.0) / 8.0, 0.0, 1.0) * clampf(float(l[3]) * 1.4, 0.0, 1.0) * (1.0 if l[0] < 3.0 else 0.0)
	_wirbel(c, nah, 3.4, 5.2, dt)
	var fern: float = (main.player_vis() / T).distance_to(Vector2(r.position.x, r.position.z))
	_schub = maxf(_schub, float(l[3]) * clampf(1.0 - fern / 90.0, 0.0, 1.0))


## Die Arche im Anflug; sobald sie steht, zeigt sie models.gd als Gebäude
func _arche(h, s: Dictionary, dt: float, night: float) -> void:
	if not faehre.is_empty():
		faehre["root"].queue_free()
		faehre = {}
	_z = ""
	var rest: float = h.anflug_t() - float(s["t"])
	if h.arche_ort.is_empty() or s["z"] != "anflug" or rest > h.sichtbar_t():
		if not arche.is_empty():
			arche["root"].queue_free()
			arche = {}
			if s["z"] == "steht":
				Sfx.play_at("sonde_landet", h.arche_ort[0] * 32.0, 1.0, 0.0)
		return
	if arche.is_empty():
		arche = ARCHE.fliegend()
		add_child(arche["root"])
	var sz := Vector2(Data.building_size("ark", h.arche_ort[1]))
	var c: Vector2 = Vector2(h.arche_ort[0]) + sz * 0.5
	var boden: float = view._ground_span(c, sz).y
	var gier: float = -int(h.arche_ort[1]) * PI * 0.5
	var l := ARCHE.anflug(clampf(1.0 - rest / h.sichtbar_t(), 0.0, 1.0))
	var nase := Vector3(cos(gier), 0, -sin(gier))
	var r: Node3D = arche["root"]
	r.position = Vector3(c.x, boden + l[1], c.y) - nase * float(l[0])
	r.rotation.y = gier
	(arche["rumpf"] as Node3D).rotation.z = l[2]
	ARCHE.stellen(arche, l[3], l[4], l[1], night)
	var nah: float = clampf(1.0 - (float(l[1]) - 1.0) / 16.0, 0.0, 1.0) * float(l[3])
	for i in 3:
		_wirbel(c + Vector2(nase.x, nase.z) * (i - 1) * 9.0, nah, 5.0, 11.0, dt * 1.4)
	var fern: float = (main.player_vis() / T).distance_to(Vector2(r.position.x, r.position.z))
	_schub = maxf(_schub, float(l[3]) * clampf(1.15 - fern / 240.0, 0.0, 1.0))


## Feste: Raketen über der Mitte der Siedlung
func _fest(h, dt: float) -> void:
	var an: bool = h.ereig.feuerwerk() and dt > 0.0
	if an and fw == null:
		fw = preload("res://scripts/view3d/feuerwerk.gd").new()
		add_child(fw)
	if fw == null:
		return
	var m: Vector2 = h.festplatz().center_px() / T if h.festplatz() != null else h.mitte()
	fw.update(dt, an, Vector3(m.x, view.gy(m.x, m.y) + 0.5, m.y), main.player_vis(), 2.2 if h.ereig.uhr() > h.ereig.BIS - 30.0 else 1.0)
	if not an and fw.ruhig():
		fw.queue_free()
		fw = null


func _wirbel(c: Vector2, k: float, von: float, bis: float, dt: float) -> void:
	_staub -= dt
	if k > 0.05 and _staub <= 0.0:
		_staub = 0.07
		var w := randf() * TAU
		var q := c + Vector2(cos(w), sin(w)) * randf_range(von, bis)
		view.hv.staubring(Vector3(q.x, view.foot.feet(q.x, q.y) + 0.05, q.y), k)


## Landung der HELIOS am Anfang: Staub und Triebwerke (das Schiff selbst bewegt models.gd, update_ship)
func _helios(dt: float) -> void:
	var s = main.ship
	if s == null or s.landet < 0.0:
		return
	var k: float = clampf(s.landet / SCHIFF.DAUER, 0.0, 1.0)
	var l := SCHIFF.bahn(k)
	_schub = maxf(_schub, l[1])
	_wirbel(s.center_px() / T, clampf(1.0 - (float(l[0]) - 1.0) / 9.0, 0.0, 1.0) * float(l[1]), 1.5, 6.0, dt)


## Steht hier gerade der Rumpf einer Fähre?
func im_weg(x: float, z: float) -> bool:
	if faehre.is_empty() or _z != "steht":
		return false
	var l: Vector3 = (faehre["root"] as Node3D).transform.affine_inverse() * Vector3(x, 0, z)
	return l.x > -1.75 and l.x < 3.1 and absf(l.z) < 1.15 or l.x > -2.4 and l.x < -1.6 and absf(l.z) > 0.82 and absf(l.z) < 1.1


func _platz_y(platz) -> float:
	var c: Vector2 = platz.center_px() / T
	return view.gy(c.x, c.y) + 0.155 * platz.size.x / 5.0


# ---------------------------------------------------------------- Figuren
static func bewegungen(inst: Node) -> AnimationPlayer:
	if _lib == null:
		_lib = AnimationLibrary.new()
		var vor: Node = load(PILOT.BODY).instantiate()
		var quelle: AnimationPlayer = vor.find_children("*", "AnimationPlayer", true, false)[0]
		for n in ["idle", "walk", "run", "mine", "sit"]:
			var a: Animation = quelle.get_animation(n).duplicate()
			a.loop_mode = Animation.LOOP_LINEAR
			# nur Drehungen übernehmen (Schultern und Arme sind je Mensch verschieden), Lage nur bei Becken und Werkzeug
			for t in range(a.get_track_count() - 1, -1, -1):
				if a.track_get_type(t) != Animation.TYPE_ROTATION_3D and not (a.track_get_type(t) == Animation.TYPE_POSITION_3D and a.track_get_path(t).get_concatenated_subnames() in ["pelvis", "tool"]):
					a.remove_track(t)
			if n == "sit":
				# die Sitzhaltung stammt aus dem Rover: Arme vom Lenkrad nehmen (Haltung wie im Stehen, siehe _haende)
				var steht: Animation = _lib.get_animation("idle")
				for t in a.get_track_count():
					var kn := a.track_get_path(t).get_concatenated_subnames()
					if a.track_get_type(t) == Animation.TYPE_ROTATION_3D and ["clavicle", "arm", "hand", "thumb", "index", "middle", "ring", "pinky"].any(func(q): return kn.contains(q)):
						var u := steht.find_track(a.track_get_path(t), Animation.TYPE_ROTATION_3D)
						if u >= 0:
							while a.track_get_key_count(t) > 0:
								a.track_remove_key(t, 0)
							a.rotation_track_insert_key(t, 0.0, steht.rotation_track_interpolate(u, 0.0))
			_lib.add_animation(n, a)
		vor.free()
	var ap: AnimationPlayer
	var da := inst.find_children("*", "AnimationPlayer", true, false)
	if da.is_empty():
		ap = AnimationPlayer.new()
		inst.add_child(ap)
	else:
		ap = da[0]
	ap.add_animation_library("s", _lib)
	ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	return ap


## Was jemand anhat: "" = Raumanzug, sonst der Name des Menschen (mensch3d.gd)
func _kleid(s: Dictionary) -> String:
	return MENSCH.person(int(s["id"]), bool(s["w"]), s["beruf"]) if world.heimat != null and world.heimat.ohne_helm() else ""


func _figur(s: Dictionary) -> Dictionary:
	var id: int = s["id"]
	var f := {"id": id}
	var root := Node3D.new()
	f["kleid"] = _kleid(s)
	var inst: Node3D
	if f["kleid"] == "":
		inst = load(PILOT.BODY).instantiate()
		f["meshes"] = PILOT._dress(inst, ANZUG[id % ANZUG.size()], false, 0.9)
	else:
		var m: Array = MENSCH.bauen(id, bool(s["w"]), s["beruf"])
		inst = m[0]
		f["meshes"] = m[1]
	inst.rotation.y = PI * 0.5
	root.add_child(inst)
	root.scale = Vector3.ONE * GROSS * ((0.95 if s["w"] else 1.0) if f["kleid"] == "" else MENSCH.mass(f["kleid"])) * (0.98 + 0.04 * fposmod(id * 0.37, 1.0))
	f["ap"] = bewegungen(inst)
	f["sk"] = inst.find_children("*", "Skeleton3D", true, false)[0]
	f["ap"].play("s/idle")
	f["ap"].seek(randf() * 2.0, true)
	f["clip"] = "idle"
	f["rest"] = 0.0
	add_child(root)
	f["root"] = root
	f["v"] = 0.0
	f["face"] = randf() * TAU
	f["weg"] = PackedVector2Array()
	f["ziel"] = Vector2.INF
	f["such"] = 0.0
	f["drin"] = false
	f["rampe"] = false
	f["y"] = INF
	f["wink"] = 0.0
	f["gruss"] = randf_range(0.0, 8.0)
	f["steht"] = 0.0
	f["beruf"] = s["beruf"]
	f["karre_an"] = false
	f["last"] = ""
	f["arbeit"] = false
	f["nah_dran"] = false
	return f


## Helm ab oder andere Arbeitskleidung: zieht sich um, sobald niemand hinsieht
func _umziehen(s: Dictionary, alt: Dictionary) -> Dictionary:
	var f := _figur(s)
	for k in ["pos", "y", "y_soll", "weg", "ziel", "such", "face", "v", "drin", "rampe", "ankunft", "steht", "netz", "bett", "karre", "plan", "plan_t", "gruss", "wink"]:
		if alt.has(k):
			f[k] = alt[k]
	alt["root"].queue_free()
	return f


## Liegt gerade jemand in diesem Bett? (pack9.gd zeigt dann die Decke mit einer Schlafenden)
func schlaeft(b) -> bool:
	for f in leute.values():
		if f["drin"] and f.get("bett") == b.pos:
			return true
	return false


## Neu aus der Fähre? Dann oben in der Schleuse beginnen
func _anfang(h, s: Dictionary, f: Dictionary) -> void:
	var pl: Dictionary = h.plan(s)
	if not _da.has(s["id"]) and h.schiff.get("z", "") == "steht" and h.arche() != null and h.ist_arche():
		# aus der Arche: oben an der Rampe unter dem Bug
		var tr := _arche_lage(h)
		var quer := 0.45 * (int(s["id"]) % 5 - 2)
		var a: Vector3 = tr * (ARCHE.TUER + Vector3(0, 0, quer))
		var b: Vector3 = tr * Vector3(14.1, 0, quer * 1.3)
		f["pos"] = Vector2(a.x, a.z)
		f["y"] = a.y
		f["rampe"] = true
		f["weg"] = PackedVector2Array([Vector2(b.x, b.z)])
		f["ankunft"] = true
		f["face"] = -tr.basis.get_euler().y
	elif not _da.has(s["id"]) and h.schiff.get("z", "") == "steht" and not faehre.is_empty():
		var r: Node3D = faehre["root"]
		var a: Vector3 = r.transform * (FA.INNEN + Vector3(0, 0, 0.32 * (int(s["id"]) % 3 - 1)))
		f["pos"] = Vector2(a.x, a.z)
		f["y"] = a.y
		f["rampe"] = true
		var b: Vector3 = r.transform * Vector3(RAMPE_AUS - 0.2, 0, 0.32 * (int(s["id"]) % 3 - 1))
		f["weg"] = PackedVector2Array([Vector2(b.x, b.z)])
		f["ankunft"] = true
		f["face"] = -r.rotation.y + PI
	else:
		f["pos"] = pl["ort"]
		f["drin"] = pl["haus"]
		if weg.netz != null and not pl["haus"]:
			var n: int = weg.netz.get_closest_point(pl["ort"])
			if n >= 0:
				f["pos"] = weg.netz.get_point_position(n)
	_da[s["id"]] = true


## Wo die Neuen warten, bis alle draußen sind: im Halbkreis vor der Rampe
func _arche_lage(h) -> Transform3D:
	var b = h.arche()
	var c: Vector2 = b.center_px() / T
	return Transform3D(Basis(Vector3.UP, -b.dir * PI * 0.5), Vector3(c.x, view._ground_span(c, Vector2(b.size)).y, c.y))


func _sammeln(h, id: int) -> Array:
	var p = world.building_at(h.schiff["ort"])
	if p.type == "ark":
		# sechzig Leute: ein weiter Halbkreis in drei Reihen
		var i2: int = (id * 7) % 20
		var d2 := Vector2(Data.DIRS[p.dir])
		var o2: Vector2 = h.davor(p, 1.0) + d2.rotated((i2 / 19.0 - 0.5) * 2.7) * (3.2 + 1.1 * (id % 3))
		return [o2, h.davor(p, 0.0)]
	var i: int = (id * 7) % 11
	var w := (i / 10.0 - 0.5) * 2.4
	var d := Vector2(Data.DIRS[p.dir])
	var o: Vector2 = h.davor(p, 0.2) + d.rotated(w) * (2.2 + 0.5 * (id % 2))
	return [o, main.player_vis() / T if (main.player_vis() / T).distance_to(o) < 14.0 else h.davor(p, -2.0)]


func _leute(h, dt: float, night: float) -> void:
	var ich: Vector2 = main.player_vis() / T
	var kam: Vector3 = view.cam.global_position - view.position
	var mitte := Vector2(view.target.x, view.target.z)
	var alle: Array = h.siedler
	if alle.size() > FIGUREN:
		# nur die nächsten bekommen eine Figur; alle paar Sekunden neu auswählen
		if Engine.get_process_frames() % 90 == 0 or not has_meta("wahl"):
			var l := alle.map(func(s): return [(leute[s["id"]]["pos"] if leute.has(s["id"]) else h.plan(s)["ort"]).distance_squared_to(mitte) * (0.8 if leute.has(s["id"]) else 1.0), s])
			l.sort_custom(func(a, b): return a[0] < b[0])
			set_meta("wahl", l.slice(0, FIGUREN).map(func(e): return e[1]["id"]))
		var w: Array = get_meta("wahl")
		alle = alle.filter(func(s): return w.has(s["id"]))
	var da := {}
	var gesucht := false
	for s in alle:
		var id: int = s["id"]
		da[id] = true
		if not leute.has(id):
			leute[id] = _figur(s)
			_anfang(h, s, leute[id])
		var f: Dictionary = leute[id]
		if (Engine.get_process_frames() + id) % 45 == 0 and f["kleid"] != _kleid(s) and (f["drin"] or not view.im_bild(f["root"].position, Vector3(1.0, 1.2, 1.0), 1.0)):
			f = _umziehen(s, f)
			leute[id] = f
		gesucht = _laufen(h, s, f, dt, ich, gesucht)
		_zeichnen(f, dt, kam, night)
	for id in leute.keys():
		if not da.has(id):
			_weg(leute[id])
			leute.erase(id)


func _laufen(h, s: Dictionary, f: Dictionary, dt: float, ich: Vector2, gesucht: bool) -> bool:
	var pl: Dictionary
	if f.get("ankunft", false):
		if h.schiff.get("z", "") == "steht" and float(h.schiff["t"]) < 4.0 + int(h.schiff["n"]) * h.raus_t() + 7.0:
			var sa := _sammeln(h, f["id"])
			pl = {"haus": false, "ort": sa[0], "blick": sa[1]}
		else:
			f["ankunft"] = false
	if pl.is_empty():
		# der Plan ändert sich selten; zweimal je Sekunde nachsehen genügt
		f["plan_t"] = float(f.get("plan_t", 0.0)) - dt
		if f["plan_t"] <= 0.0 or not f.has("plan"):
			f["plan"] = h.plan(s)
			f["plan_t"] = 0.2 if f["plan"].get("auftrag", false) else 0.4 + randf() * 0.2
		pl = f["plan"]
	var pos: Vector2 = f["pos"]
	f["bett"] = s["haus"]
	if f.has("bus"):
		var um = _im_bus(f, pl, dt)
		if um == null:
			return gesucht
		pl = um
		pos = f["pos"]
	if f["drin"]:
		if pl["haus"]:
			return gesucht
		f["drin"] = false                 # aus der Tür kommen oder aufstehen
		var haus = h.haus_von(s)
		if haus != null and haus.type == "bed":
			f["pos"] = weg.netz.get_point_position(weg.netz.get_closest_point(haus.center_px() / T)) if weg.netz != null else pl["ort"]
		else:
			f["pos"] = pl["ort"] if haus == null else h.davor(haus, 0.1)
		pos = f["pos"]
		f["y"] = INF
	if not f.has("netz") and weg.netz != null:
		# beim Laden gab es noch kein Wegenetz: wer in einer Wand stünde, rückt auf die nächste freie Stelle
		f["netz"] = true
		if not f["rampe"] and not _frei(pos):
			pos = weg.netz.get_point_position(weg.netz.get_closest_point(pos))
			f["pos"] = pos
			f["y"] = INF
	# neuer Weg?
	f["such"] -= dt
	if not f["rampe"] and not gesucht and f["such"] <= 0.0 and (f["ziel"] as Vector2).distance_to(pl["ort"]) > 0.3:
		if weg.netz != null:
			f["ziel"] = pl["ort"]
			if not f.has("bus") and _bus_nehmen(f, pl, pos):
				return gesucht
			var wg := weg.suchen(pos, pl["ort"])
			if pl.has("nah"):
				while wg.size() > 1 and wg[-2].distance_to(pl["ort"]) < float(pl["nah"]):
					wg.remove_at(wg.size() - 1)
			f["weg"] = _glatt(wg, pos, pl["ort"] if not pl.has("nah") else Vector2.INF, pl["haus"])
			f["such"] = 0.3 if pl.get("auftrag", false) else 1.0 + randf()
			f["steht"] = 0.0
			gesucht = true
	var tempo := 0.62 + 0.16 * fposmod(f["id"] * 0.618, 1.0)
	f["beruf"] = s["beruf"]
	f["karre_an"] = s["beruf"] == "fahrt" and h.arbeitszeit() and not f["rampe"] and not f.get("ankunft", false)
	f["last"] = str(pl.get("last", ""))
	f["arbeit"] = pl.get("arbeit", false)
	f["tanzt"] = pl.get("tanzt", false) and f["weg"].is_empty()
	if pl.get("verirrt", false) and ich.distance_to(pos) < 16.0 and f["wink"] <= 0.0:
		f["wink"] = 2.2                   # winkt, sobald jemand in Sicht ist
	f["sitzt"] = pl.get("sitzt", false) and f["weg"].is_empty() and pos.distance_to(pl["ort"]) < 0.55
	if f["sitzt"]:
		pos = pos.lerp(pl["ort"], minf(1.0, dt * 6.0))
		f["bank"] = pl.get("bank")
	f["nah_dran"] = f["weg"].is_empty() and pos.distance_to(pl["ort"]) < float(pl.get("nah", 0.9)) + 1.9
	if pl.get("auftrag", false):
		# im Auftrag: so schnell, dass die Zeit gerade reicht
		var rest := pos.distance_to(f["weg"][0]) if not f["weg"].is_empty() else 0.0
		for k in range(1, f["weg"].size()):
			rest += f["weg"][k].distance_to(f["weg"][k - 1])
		tempo = clampf(rest / maxf(0.4, float(pl["frist"])), 1.2, 3.2) if f["karre_an"] else clampf(rest / maxf(0.4, float(pl["frist"])), 0.8, 1.7)
	elif f["karre_an"]:
		tempo = 1.3
	var soll := 0.0
	var w: PackedVector2Array = f["weg"]
	var spricht: bool = _spricht == f["id"] and _sagt > 0.0
	if not w.is_empty() and not spricht:
		var d := w[0] - pos
		if d.length() < 0.22:
			w.remove_at(0)
			f["weg"] = w
			if f["rampe"] and w.is_empty():
				f["rampe"] = false
		else:
			f["face"] = rotate_toward(f["face"], d.angle(), dt * (3.6 if f["karre_an"] else 5.0))
			soll = tempo * clampf(1.1 - absf(angle_difference(f["face"], d.angle())) * 0.8, 0.12, 1.0)
			if d.length() < 0.6 and w.size() == 1:
				soll *= 0.7
			# nicht ineinander laufen
			if (Engine.get_process_frames() + int(f["id"])) % 4 == 0:
				for o in leute.values():
					if o["id"] < f["id"] and not o["drin"]:
						var ab: Vector2 = pos - o["pos"]
						var n := ab.length()
						if n < 0.42 and n > 0.001:
							var neu: Vector2 = pos + ab / n * (0.42 - n) * minf(1.0, dt * 16.0)
							if weg.netz != null and _frei(neu):
								pos = neu
	elif w.is_empty():
		# verbaute Haustür: nach kurzem Warten trotzdem hinein
		f["steht"] += dt
		if pl["haus"] and (pos.distance_to(pl["ort"]) < 1.2 or f["steht"] > 4.0 and f["ziel"] == pl["ort"]):
			f["drin"] = true
			return gesucht
	var blick := INF
	if spricht or (w.is_empty() and pos.distance_to(ich) < 3.2 and not f["arbeit"]):
		blick = (ich - pos).angle()
	elif w.is_empty():
		blick = ((pl["blick"] as Vector2) - pos).angle() if pos.distance_to(pl["blick"]) > 0.3 else f["face"]
	if blick != INF:
		f["face"] = rotate_toward(f["face"], blick, dt * 3.5)
	f["v"] = move_toward(f["v"], soll, dt * (2.8 if f["karre_an"] else 2.2))
	pos += Vector2.from_angle(f["face"]) * f["v"] * dt
	f["pos"] = pos
	return gesucht


# ---------------------------------------------------------------- Bus fahren
## Wo jemand an der Haltestelle wartet
func _warteplatz(hs, id: int) -> Vector2:
	var d := Vector2(Data.DIRS[hs.dir])
	return hs.center_px() / T + d * 0.12 + d.orthogonal() * ((id * 3) % 5 - 2) * 0.40


## Lohnt sich für diesen Weg der Bus?
func _bus_nehmen(f: Dictionary, pl: Dictionary, pos: Vector2) -> bool:
	if world.heimat.halte().size() < 2 or pl.get("auftrag", false) or f["karre_an"] or f["rampe"] or f.get("ankunft", false):
		return false
	var weit: float = pos.distance_to(pl["ort"])
	if weit < 17.0 or f.get("zu_fuss") == pl["ort"]:
		return false
	var a = verk.halt_bei(pos)
	var b = verk.halt_bei(pl["ort"])
	var st = world.heimat.strassen
	if a == null or b == null or a == b or st.netz_von(a) != st.netz_von(b) or pos.distance_to(a.center_px() / T) + pl["ort"].distance_to(b.center_px() / T) > weit * 0.75 or not verk.wagen.any(func(q): return q["art"] == "bus" and st.netz.get(q["stuecke"][0]) == st.netz_von(a)):
		return false
	f["bus"] = {"von": a, "nach": b, "z": "hin", "t": 0.0, "nr": 0}
	f["ziel"] = Vector2.INF
	f["such"] = 0.0
	return true


## Zur Haltestelle gehen, warten, mitfahren, aussteigen. Rückgabe: Plan für dieses Bild oder null (sitzt im Bus)
func _im_bus(f: Dictionary, pl: Dictionary, dt: float) -> Variant:
	var b: Dictionary = f["bus"]
	b["t"] = float(b["t"]) + dt
	var da: bool = is_instance_valid(b["von"]) and is_instance_valid(b["nach"]) and world.building_at(b["von"].pos) == b["von"] and world.building_at(b["nach"].pos) == b["nach"]
	if b["z"] == "drin":
		var w = verk.bus_nr(b["nr"])
		if w != null and da and verk.bus_an(b["nach"]) != w and b["t"] < 240.0:
			f["pos"] = w["pos"]
			f["im_bus"] = true
			return null
		# aussteigen
		f["im_bus"] = false
		f["pos"] = _warteplatz(b["nach"], f["id"]) if da and w != null and verk.bus_an(b["nach"]) == w else (weg.netz.get_point_position(weg.netz.get_closest_point(f["pos"])) if weg.netz != null else f["pos"])
		f["y"] = INF
		f["zu_fuss"] = pl["ort"]
		f["ziel"] = Vector2.INF
		f["weg"] = PackedVector2Array()
		f["such"] = 0.0
		f.erase("bus")
		return pl
	if not da or b["t"] > 130.0 or pl["ort"].distance_to(b["nach"].center_px() / T) > 16.0:
		f["zu_fuss"] = pl["ort"]
		f["ziel"] = Vector2.INF
		f["such"] = 0.0
		f.erase("bus")
		return pl
	var ort := _warteplatz(b["von"], f["id"])
	if b["z"] == "hin" and f["weg"].is_empty() and f["pos"].distance_to(ort) < 0.7:
		b["z"] = "wartet"
		b["t"] = 0.0
	if b["z"] == "wartet":
		var w = verk.bus_an(b["von"])
		if w != null and float(w["t"]) < 5.6 - 0.35 * (f["id"] % 6):
			b["z"] = "drin"
			b["t"] = 0.0
			b["nr"] = w["id"]
			f["im_bus"] = true
			return null
	return {"haus": false, "ort": ort, "blick": ort + Vector2(Data.DIRS[b["von"].dir]) * 3.0}


## Ecken abkürzen, solange die gerade Linie frei bleibt
func _glatt(w: PackedVector2Array, a: Vector2, b: Vector2, haus: bool) -> PackedVector2Array:
	if w.is_empty():
		return w
	var out := PackedVector2Array()
	var von := a
	var i := 0
	while i < w.size():
		var j := i
		if world.bau.edges.is_empty():
			for k in range(mini(i + 14, w.size() - 1), i, -1):
				if _linie(von, w[k]):
					j = k
					break
		von = w[j]
		out.append(von)
		i = j + 1
	# das letzte Stück bis zur genauen Stelle, wenn dort Platz ist (oder es die Haustür ist)
	if haus or _frei(b):
		if out[-1].distance_to(b) < 1.6:
			out.append(b)
	return out


func _frei(p: Vector2) -> bool:
	var t := Vector2i(p.floor())
	return weg.feld.has_point(t) and weg.netz.has_point(weg._nr(t, weg.feld))


func _linie(a: Vector2, b: Vector2) -> bool:
	var n := ceili(a.distance_to(b) * 2.5)
	var q := (b - a).normalized().orthogonal() * 0.3
	for i in range(1, n + 1):
		var p := a.lerp(b, float(i) / n)
		if not _frei(p + q) or not _frei(p - q):
			return false
	return true


func h_arche_da() -> bool:
	return world.heimat != null and world.heimat.schiff.get("z", "") == "steht" and world.heimat.ist_arche() and world.heimat.arche() != null


func _zeichnen(f: Dictionary, dt: float, kam: Vector3, _night: float) -> void:
	var root: Node3D = f["root"]
	var weg_da: bool = f["drin"] or f.get("im_bus", false)
	root.visible = not weg_da
	if f.has("karre"):
		f["karre"]["root"].visible = f["karre_an"] and not weg_da
	if weg_da:
		return
	var p: Vector2 = f["pos"]
	var fern := Vector2(kam.x, kam.z).distance_to(p)
	if fern > 95.0:
		root.visible = false
		if f.has("karre"):
			f["karre"]["root"].visible = false
		return
	var y: float
	if f["rampe"] and h_arche_da():
		var l: Vector3 = _arche_lage(world.heimat).affine_inverse() * Vector3(p.x, 0, p.y)
		var grund: float = _arche_lage(world.heimat).origin.y
		var unten: float = ARCHE.RAMPE.x + sqrt(ARCHE.RAMPE_LANG * ARCHE.RAMPE_LANG - ARCHE.RAMPE.y * ARCHE.RAMPE.y)
		y = grund + lerpf(ARCHE.TUER.y, 0.06, clampf((l.x - ARCHE.RAMPE.x) / (unten - ARCHE.RAMPE.x), 0.0, 1.0))
		if l.x > unten - 0.1:
			y = maxf(view.foot.feet(p.x, p.y), grund - 1.0)
	elif f["rampe"] and not faehre.is_empty():
		var l: Vector3 = (faehre["root"] as Node3D).transform.affine_inverse() * Vector3(p.x, 0, p.y)
		var platz_y: float = (faehre["root"] as Node3D).position.y
		var k := clampf((l.x - FA.RAMPE.x) / -(sqrt(FA.RAMPE_LANG * FA.RAMPE_LANG - FA.RAMPE.y * FA.RAMPE.y)), 0.0, 1.0)
		y = platz_y + lerpf(0.585, 0.02, k)
		if l.x < -3.55:
			y = minf(y, maxf(view.foot.feet(p.x, p.y), platz_y - 0.3))
	else:
		# wer steht, bleibt auf seiner Höhe
		if f["y"] == INF or f["v"] > 0.0 or (Engine.get_process_frames() + int(f["id"])) % 20 == 0:
			f["y_soll"] = _hoehe(p, f["y"], fern)
		y = f["y_soll"]
	f["y"] = y if f["y"] == INF else move_toward(f["y"], y, maxf(dt * 1.6, absf(y - f["y"]) * minf(1.0, dt * 9.0)))
	var v := Vector3(p.x, f["y"], p.y)
	root.position = v
	root.rotation.y = -f["face"]
	f["setzt"] = move_toward(float(f.get("setzt", 0.0)), 1.0 if f.get("sitzt", false) else 0.0, dt * 2.5)
	if f["setzt"] > 0.0:
		root.position += f.get("sitz", Vector3.ZERO)
	_karre(f, dt, v)
	# Bewegung: nah in jedem Bild, sonst seltener, außerhalb des Bildes gar nicht
	f["rest"] += dt
	if not view.im_bild(v, Vector3(0.5, 1.0, 0.5), 1.0):
		return
	if fern > 16.0 and (Engine.get_process_frames() + int(f["id"])) % (2 if fern < 34.0 else 4) != 0:
		return
	var ap: AnimationPlayer = f["ap"]
	var geht: bool = f["v"] > 0.06 and not f["karre_an"]
	var schafft: bool = f["arbeit"] and not geht and f["nah_dran"] and f["beruf"] in ["bau", "technik", "garten"]
	var clip := ("run" if f["v"] > 1.35 else "walk") if geht else ("mine" if schafft else ("sit" if f.get("sitzt", false) else "idle"))
	if f["clip"] != clip:
		f["clip"] = clip
		ap.play("s/" + clip, 0.28)
	ap.speed_scale = PILOT.cadence(f["v"] / GROSS) * _lib.get_animation(clip).length if geht else (0.8 if schafft else 1.0)
	ap.advance(f["rest"])
	_haende(f, schafft)
	if f.get("tanzt", false) and not geht:
		_tanzen(f)
	if f["wink"] > 0.0:
		f["wink"] -= f["rest"]
		_winken(f["sk"], clampf(minf(f["wink"], 2.2 - f["wink"]) * 3.5, 0.0, 1.0))
	f["rest"] = 0.0


## Standhöhe: Gelände, Hallenböden, und in der Nähe auch Sockel, Treppen und der Landeplatz
func _hoehe(p: Vector2, bisher: float, fern: float) -> float:
	var y: float = view.foot.feet(p.x, p.y, 0.16, bisher + 0.3 if bisher != INF else 0.5 + view.foot.land(p.x, p.y))
	if fern < 40.0 and world.building_at(Vector2i(p.floor())) != null:
		y = maxf(y, view.foot.sockel(p.x, p.y, bisher if bisher != INF else y))
	return y


## Lastkarren der Fahrer: rollt unter der Figur mit und zeigt die Ladung
func _karre(f: Dictionary, dt: float, v: Vector3) -> void:
	if not f["karre_an"]:
		return
	if not f.has("karre"):
		f["karre"] = P9.karre()
		add_child(f["karre"]["root"])
	var k: Dictionary = f["karre"]
	var kr: Node3D = k["root"]
	kr.visible = true
	var vor := Vector3(cos(f["face"]), 0, sin(f["face"]))
	kr.position = v + vor * 0.38
	kr.rotation.y = -f["face"]
	(f["root"] as Node3D).position = v + Vector3(0, 0.20, 0)
	for n in k["raeder"]:
		n.rotation.z -= f["v"] * dt / 0.095
	if k["ware"] != f["last"]:
		k["ware"] = f["last"]
		for c in k["last"].get_children():
			c.queue_free()
		if f["last"] != "":
			for i in 5:
				var mi := MeshInstance3D.new()
				mi.mesh = I3.mesh(f["last"])
				mi.scale = Vector3.ONE * 0.85
				mi.position = Vector3([-0.17, 0.12, -0.16, 0.13, -0.02][i], 0.0 if i < 4 else 0.13, [-0.11, -0.10, 0.11, 0.12, 0.0][i])
				mi.rotation.y = i * 1.3
				k["last"].add_child(mi)


## Was jemand in den Händen hält: Werkzeug bei der Arbeit, sonst die Last vor dem Bauch
func _haende(f: Dictionary, schafft: bool) -> void:
	var werkzeug: bool = schafft and f["beruf"] != "garten"
	if werkzeug and not f.has("hacke"):
		f["hacke"] = PILOT.pickaxe()
		PILOT._attach(f["sk"], "tool").add_child(f["hacke"])
	if f.has("hacke"):
		f["hacke"].visible = werkzeug
	if schafft and f["beruf"] == "technik" and view.hv != null:
		f["funke"] = float(f.get("funke", 0.0)) - f["rest"]
		if f["funke"] <= 0.0:
			f["funke"] = randf_range(0.35, 0.9)
			var vor := Vector3(cos(f["face"]), 0, sin(f["face"]))
			view.hv.chips((f["root"] as Node3D).position + vor * 0.45 + Vector3(0, 0.45, 0), -vor * 0.6, Color(1.0, 0.72, 0.25), "stein")
	if float(f.get("setzt", 0.0)) > 0.0:
		_setzen(f)
		for sd in ["l", "r"]:
			_dreh(f["sk"], "upperarm_" + sd, Vector3(1, 0, 0), -0.42 * f["setzt"])
			_dreh(f["sk"], "lowerarm_" + sd, Vector3(1, 0, 0), -0.80 * f["setzt"])
	var traegt: bool = f["last"] != "" and not f["karre_an"]
	if traegt or f["karre_an"]:
		for sd in ["l", "r"]:
			_dreh(f["sk"], "upperarm_" + sd, Vector3(1, 0, 0), -0.45 if traegt else -0.55)
			_dreh(f["sk"], "lowerarm_" + sd, Vector3(1, 0, 0), -0.90 if traegt else -0.70)
	if traegt and str(f.get("trage", "")) != f["last"]:
		if f.has("trage_n"):
			f["trage_n"].queue_free()
		var mi := MeshInstance3D.new()
		mi.mesh = I3.mesh(f["last"])
		mi.position = Vector3(0.40, 0.98, 0)
		mi.scale = Vector3.ONE * 1.7
		f["root"].add_child(mi)
		f["trage_n"] = mi
		f["trage"] = f["last"]
	if f.has("trage_n"):
		f["trage_n"].visible = traegt


## Hinsetzen: Becken genau auf die Sitzfläche (0,346 über dem Fuß des Gebäudes), Füße auf den Boden
func _setzen(f: Dictionary) -> void:
	var root: Node3D = f["root"]
	var sk: Skeleton3D = f["sk"]
	var k := smoothstep(0.0, 1.0, float(f["setzt"]))
	root.position -= f.get("sitz", Vector3.ZERO)
	var b = f.get("bank")
	if b == null or not is_instance_valid(b):
		f["sitz"] = Vector3.ZERO
		return
	var c: Vector2 = b.center_px() / 32.0
	var boden: float = (view._ground_span(c, Vector2(b.size)).y if world.gen >= 3 else view.gy(c.x, c.y)) + 0.10
	var gr: float = root.scale.x
	var tr := sk.global_transform
	var becken: Vector3 = tr * sk.get_bone_global_pose(sk.find_bone("pelvis")).origin
	var vor := Vector3(cos(f["face"]), 0, sin(f["face"]))
	var ziel := Vector3(f["pos"].x, boden + 0.246 + 0.066 * gr, f["pos"].y) - vor * 0.03
	var ab := ziel - becken
	for sd in ["l", "r"]:
		var knie: Vector3 = tr * sk.get_bone_global_pose(sk.find_bone("calf_" + sd)).origin
		var fuss: Vector3 = tr * sk.get_bone_global_pose(sk.find_bone("foot_" + sd)).origin
		var zuviel := fuss.y + ab.y - (boden + 0.074 * gr)
		_dreh(sk, "thigh_" + sd, Vector3(1, 0, 0), clampf(zuviel / maxf(0.05, becken.distance_to(knie)), -0.35, 0.45) * k)
	f["sitz"] = ab * k
	root.position += f["sitz"]


## Beim Fest: im Takt wippen, Arme und Hüfte mitnehmen
func _tanzen(f: Dictionary) -> void:
	var t := Time.get_ticks_msec() * 0.001 * 6.6 + int(f["id"]) * 0.7
	var root: Node3D = f["root"]
	root.position.y += 0.035 * absf(sin(t * 0.5))
	root.rotation.y += 0.34 * sin(t * 0.25)
	var sk: Skeleton3D = f["sk"]
	for e in [["l", 1.0], ["r", -1.0]]:
		_dreh(sk, "upperarm_" + e[0], Vector3(1, 0, 0), -0.75 - 0.35 * sin(t * 0.5 + e[1] * 1.2))
		_dreh(sk, "lowerarm_" + e[0], Vector3(1, 0, 0), -1.05 - 0.30 * sin(t + e[1]))


## rechten Arm heben und winken (dreht im Raum des Skeletts)
func _winken(sk: Skeleton3D, k: float) -> void:
	var t := Time.get_ticks_msec() * 0.001
	_dreh(sk, "upperarm_r", Vector3(0, 0, 1), -2.45 * k)
	_dreh(sk, "lowerarm_r", Vector3(0, 0, 1), (-0.45 + 0.42 * sin(t * 9.0)) * k)


func _dreh(sk: Skeleton3D, bone: String, achse: Vector3, w: float) -> void:
	var b := sk.find_bone(bone)
	var g := sk.get_bone_global_pose(sk.get_bone_parent(b)).basis.get_rotation_quaternion()
	sk.set_bone_pose_rotation(b, g.inverse() * Quaternion(achse, w) * g * sk.get_bone_pose_rotation(b))


# ---------------------------------------------------------------- Gespräche
func _blase_bauen() -> void:
	_blase = PanelContainer.new()
	_blase.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_blase.visible = false
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.055, 0.08, 0.86)
	sb.border_color = Color(0.42, 0.80, 1.0, 0.55)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 13
	sb.content_margin_right = 13
	sb.content_margin_top = 8
	sb.content_margin_bottom = 9
	_blase.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_blase.add_child(v)
	_blase_n = Label.new()
	_blase_n.add_theme_font_size_override("font_size", 13)
	_blase_n.add_theme_color_override("font_color", Color(0.55, 0.85, 1.0))
	v.add_child(_blase_n)
	_blase_t = Label.new()
	_blase_t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_blase_t.custom_minimum_size = Vector2(280, 0)
	_blase_t.add_theme_font_size_override("font_size", 16)
	v.add_child(_blase_t)
	main.ui.root.add_child(_blase)
	main.ui.root.move_child(_blase, 0)


## Eine Ärztin in der Nähe versorgt verletzte Spieler
func _heilen(dt: float) -> void:
	if main.player_hp <= 0.0 or main.player_hp >= main.MAX_HP:
		return
	var ich: Vector2 = main.player_vis() / T
	for f in leute.values():
		if f["beruf"] == "arzt" and not f["drin"] and (f["pos"] as Vector2).distance_to(ich) < 6.0:
			main.player_hp = minf(main.MAX_HP, main.player_hp + dt * 4.0)
			return


func _reden(h, dt: float) -> void:
	if _blase == null:
		_blase_bauen()
	_heilen(dt)
	_sagt -= dt
	_rufe -= dt
	var ich: Vector2 = main.player_vis() / T
	if _sagt <= 0.0:
		_spricht = 0
		_blase.visible = false
		if _rufe > 0.0 or main.riding:
			return
		var best := 3.0
		var wer: Dictionary = {}
		for s in h.siedler:
			var f: Dictionary = leute.get(s["id"], {})
			if f.is_empty() or f["drin"] or f["rampe"]:
				continue
			f["gruss"] -= dt
			var d: float = (f["pos"] as Vector2).distance_to(ich)
			if f["gruss"] <= 0.0 and d < best:
				best = d
				wer = s
		if wer.is_empty():
			return
		var f: Dictionary = leute[wer["id"]]
		f["gruss"] = 75.0 + randf() * 50.0
		f["wink"] = 2.2
		_spricht = wer["id"]
		var text: String = h.satz(wer, int(world.time / 60.0))
		if f.get("ankunft", false):
			text = D.ANKUNFT[int(wer["id"]) % D.ANKUNFT.size()]
		_blase_n.text = wer["name"]
		_blase_t.text = text
		_sagt = 3.0 + text.length() * 0.055
		_rufe = _sagt + 9.0
	var f: Dictionary = leute.get(_spricht, {})
	if f.is_empty() or f["drin"] or main.ui.blocks_input():
		_blase.visible = false
		return
	var o: Vector3 = f["root"].position + Vector3(0, 1.12, 0)
	if view.cam.is_position_behind(view.to_global(o)):
		_blase.visible = false
		return
	_blase.visible = true
	_blase.modulate.a = clampf(minf(_sagt * 3.0, 1.0), 0.0, 1.0)
	_blase.reset_size()
	var bs: Vector2 = main.ui.root.size
	var sc: Vector2 = view.cam.unproject_position(view.to_global(o)) * bs / Vector2(view.cam.get_viewport().get_visible_rect().size)
	_blase.position = (sc - Vector2(_blase.size.x * 0.5, _blase.size.y + 10.0)).clamp(Vector2(8, 130), (bs - _blase.size - Vector2(8, 120)).max(Vector2(8, 130)))

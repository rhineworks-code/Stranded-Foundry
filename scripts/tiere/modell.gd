extends RefCounted
## 3D-Modelle der Tiere: Netz mit Skelett, Farben je Art und berechnete Bewegungen (Beine setzen auf dem Boden auf).
## Vorn ist +X. Netze entstehen mit tools/tiere/ (Python), hier wird nur geladen, gefärbt und bewegt.

const HAUT := preload("res://scripts/tiere/tier.gdshader")
const FELL := preload("res://scripts/tiere/fell.gdshader")
const ORDNER := "res://assets/tiere/"

# Aussehen je Art. netz = Datei, gr = Größe, gang = Bewegungsart, fell = Haarlänge (0 = keine), beine = [[Name, Phase], ...]
const LOOK := {
	"rako": {"netz": "rako", "gr": 1.0, "gang": "bein", "fell": 0.017, "oben": "a35a2a", "unten": "e8dac2", "zeich": "2a1a15", "horn": "1c1614", "auge": "87501f", "pupille": 0.50, "iris": 0.84, "lid": "3a231a", "glut": "7fe8dc", "glutk": 0.5,
		"beine": [["v", 0.0], ["h", 0.5]], "schritt": 0.34, "hub": 0.06, "mitte": Vector3(-0.08, 0.36, 0)},
	"dornruecken": {"netz": "dornruecken", "gr": 1.0, "gang": "bein", "korn": 4.2, "oben": "a5734a", "unten": "d9b98c", "zeich": "5a3524", "horn": "d8c6a6", "panzer": "7d3d25", "auge": "6e4018", "pupille": 0.52, "iris": 0.90, "lid": "8a6242", "glut": "ffb050",
		"beine": [["v", 0.0], ["m", 0.5], ["h", 0.0]], "schritt": 0.30, "hub": 0.06, "mitte": Vector3(-0.1, 0.40, 0)},
	"glutmolch": {"netz": "glutmolch", "gr": 1.0, "gang": "bein", "korn": 6.0, "rau": 0.52, "oben": "2b2324", "unten": "c4602a", "zeich": "120e10", "horn": "3a2c28", "auge": "a05a18", "pupille": 0.56, "iris": 0.90, "lid": "2b2324", "glut": "ff4a0c", "glutk": 1.7,
		"beine": [["v", 0.0], ["h", 0.5]], "schritt": 0.30, "hub": 0.05, "mitte": Vector3(-0.2, 0.20, 0), "flach": true},
	"frostschwinge": {"netz": "frostschwinge", "gr": 1.0, "gang": "vogel", "fell": 0.013, "haarm": 0.62, "oben": "c4d0dc", "unten": "f0f3f6", "zeich": "47536a", "horn": "2a2d34", "panzer": "3a3d44", "feder": "c6d3e0", "auge": "c07f1c", "pupille": 0.62, "iris": 0.92, "lid": "8d97a5", "glut": "7fdcff", "glutk": 1.1,
		"beine": [["b", 0.0]], "schritt": 0.26, "hub": 0.06, "mitte": Vector3(-0.05, 0.38, 0)},
	"sporenling": {"netz": "sporenling", "gr": 1.0, "gang": "schwebt", "korn": 2.2, "rau": 0.45, "schleim": 1.0, "oben": "7b3fa8", "unten": "e9d6ee", "zeich": "3b1c66", "auge": "1f6f72", "pupille": 0.56, "iris": 0.90, "lid": "bfa6c8", "glut": "58f2e0", "glutk": 1.5, "mitte": Vector3(0, 0.5, 0)},
	"huepfling": {"netz": "huepfling", "gr": 1.0, "gang": "huepft", "fell": 0.0105, "haarm": 1.35, "oben": "93744f", "unten": "eadfca", "zeich": "3c2a1e", "auge": "4a2c18", "pupille": 0.58, "iris": 0.92, "lid": "4a3426", "glut": "9fe8ff", "beine": [["h", 0.0]], "mitte": Vector3(-0.05, 0.2, 0)},
	"huepfling_sand": {"wie": "huepfling", "oben": "d99a5a", "unten": "fff0d6", "zeich": "7a3b1e", "auge": "4a2410"},
	"huepfling_eis": {"wie": "huepfling", "gr": 1.1, "fell": 0.019, "oben": "e9f0f6", "unten": "ffffff", "zeich": "6f8fb0", "auge": "17324f"},
	"huepfling_pilz": {"wie": "huepfling", "oben": "5f4a78", "unten": "d3c3de", "zeich": "2a1d3e", "auge": "2a1a38", "lid": "3a2a50"},
	"stelzer": {"netz": "stelzer", "gr": 1.0, "gang": "bein", "korn": 3.0, "oben": "3f7d78", "unten": "dfe3c4", "zeich": "1e3a44", "horn": "3a4a44", "feder": "b9603a", "auge": "3a2314", "pupille": 0.58, "iris": 0.92, "lid": "234a4c", "glut": "ffd86a", "glutk": 1.8,
		"beine": [["v", 0.0], ["h", 0.5]], "schritt": 0.95, "hub": 0.16, "mitte": Vector3(0.05, 1.15, 0)},
	"stelzer_eis": {"wie": "stelzer", "oben": "b9cfdf", "unten": "ffffff", "zeich": "5c7fa3", "horn": "8fa6b8", "feder": "7fc4e8", "auge": "12263a", "glut": "8fe6ff"},
	"rollkaefer": {"netz": "rollkaefer", "gr": 1.0, "gang": "rollt", "korn": 9.0, "rau": 0.5, "oben": "5a3a28", "unten": "a5764a", "zeich": "2c1a12", "horn": "e0b070", "panzer": "a5592c", "auge": "120b07", "pupille": 0.80, "iris": 0.97, "glut": "ffc860", "glutk": 0.8,
		"beine": [["v", 0.0], ["m", 0.5], ["h", 0.0]], "schritt": 0.10, "hub": 0.02, "mitte": Vector3(0, 0.1, 0)},
	"rollkaefer_glut": {"wie": "rollkaefer", "gr": 1.15, "oben": "2a2020", "unten": "5a3020", "zeich": "120c0c", "horn": "7a4a34", "panzer": "2e2829", "glut": "ff5a14", "glutk": 2.2},
	"segler": {"netz": "segler", "gr": 1.0, "gang": "segelt", "korn": 1.6, "rau": 0.45, "oben": "3d6276", "unten": "dbe7e6", "zeich": "1d3340", "auge": "182630", "pupille": 0.58, "iris": 0.92, "lid": "2c4a5a", "glut": "5fe9ff", "glutk": 1.3, "mitte": Vector3(-0.2, 0, 0)},
	"segler_rost": {"wie": "segler", "oben": "a5532c", "unten": "f0d3a8", "zeich": "4a2014", "glut": "ffc04a"},
	"segler_pilz": {"wie": "segler", "oben": "4b2a78", "unten": "c9a6e8", "zeich": "20103c", "glut": "ff6ae0", "glutk": 1.8},
	"segler_glut": {"wie": "segler", "oben": "2a2426", "unten": "7a4030", "zeich": "0e0a0a", "glut": "ff6a1c", "glutk": 2.2},
	"glimmkaefer": {"netz": "glimmkaefer", "gr": 1.0, "gang": "schwarm", "oben": "2a2a20", "unten": "d8f0c8", "feder": "e6f4dc", "glut": "c6ff4a", "glutk": 4.0, "mitte": Vector3(0, 0, 0)},
	"glimmkaefer_pilz": {"wie": "glimmkaefer", "glut": "46f0e0", "oben": "1c1430"},
	"glimmkaefer_glut": {"wie": "glimmkaefer", "glut": "ff7a24", "oben": "1c1210"},
}

static var _netze := {}
static var _mats := {}


## Aussehen samt Vorgaben der Grundart
static var _look := {}
static func look(art: String) -> Dictionary:
	if not _look.has(art):
		var l: Dictionary = LOOK[art]
		if l.has("wie"):
			var g: Dictionary = LOOK[l["wie"]].duplicate()
			g.merge(l, true)
			l = g
		_look[art] = l
	return _look[art]


static func netz(n: String) -> Mesh:
	if not _netze.has(n):
		_netze[n] = load(ORDNER + n + ".res")
	return _netze[n]


static func _mat(art: String) -> ShaderMaterial:
	if _mats.has(art):
		return _mats[art]
	var l: Dictionary = look(art)
	var m := ShaderMaterial.new()
	m.shader = HAUT
	_toene(m, l)
	_mats[art] = m
	return m


static func _toene(m: ShaderMaterial, l: Dictionary) -> void:
	m.set_shader_parameter("haut_n", load(ORDNER + "haut_n.png"))
	m.set_shader_parameter("haar", load(ORDNER + "haar.png"))
	m.set_shader_parameter("macro", Gfx.terrain("macro"))
	for k in ["oben", "unten", "zeich", "horn", "panzer", "feder", "auge", "glut", "wange"]:
		if l.has(k):
			m.set_shader_parameter("ton_" + k, Color(l[k]))
	m.set_shader_parameter("pupille", float(l.get("pupille", 0.36)))
	m.set_shader_parameter("iris", float(l.get("iris", 0.74)))
	m.set_shader_parameter("haarm", float(l.get("haarm", 1.0)))
	m.set_shader_parameter("ton_lid", Color(l.get("lid", l["oben"])))
	m.set_shader_parameter("fell", 1.0 if float(l.get("fell", 0.0)) > 0.0 or l.get("strich", false) else 0.0)
	m.set_shader_parameter("korn", float(l.get("korn", 5.0)))
	m.set_shader_parameter("rau", float(l.get("rau", 0.82)))
	m.set_shader_parameter("glut", float(l.get("glutk", 1.5)))
	m.set_shader_parameter("zeich_glut", float(l.get("zeich_glut", 0.0)))
	m.set_shader_parameter("schleim", float(l.get("schleim", 0.0)))


## Fellschalen als Kette von next_pass
static func _pelz(art: String, n: int) -> ShaderMaterial:
	var l: Dictionary = look(art)
	var erstes: ShaderMaterial = null
	var vor: ShaderMaterial = null
	for i in n:
		var m := ShaderMaterial.new()
		m.shader = FELL
		_toene(m, l)
		m.set_shader_parameter("lage", (i + 1.0) / n)
		m.set_shader_parameter("laenge", float(l["fell"]))
		if vor == null:
			erstes = m
		else:
			vor.next_pass = m
		vor = m
	return erstes


static func bauen(art: String, lagen := 0) -> Dictionary:
	var l: Dictionary = look(art)
	var me := netz(l["netz"])
	var root := Node3D.new()
	var sk := Skeleton3D.new()
	sk.scale = Vector3.ONE * float(l["gr"])
	root.add_child(sk)
	var kn := {}
	var kopf := []
	var liste: Array = me.get_meta("knochen")
	for e in liste:
		var i := sk.add_bone(str(e["n"]))
		kn[str(e["n"])] = i
		var p := Vector3(e["p"][0], e["p"][1], e["p"][2])
		kopf.append(p)
		var el := int(e["e"])
		if el >= 0:
			sk.set_bone_parent(i, el)
			p -= kopf[el]
		sk.set_bone_rest(i, Transform3D(Basis.IDENTITY, p))
		sk.set_bone_pose_position(i, p)
	var mi := MeshInstance3D.new()
	mi.mesh = me
	mi.skin = sk.create_skin_from_rest_transforms()
	mi.material_override = _mat(art)
	mi.extra_cull_margin = 0.6
	sk.add_child(mi)
	mi.skeleton = NodePath("..")
	var out := {"art": art, "root": root, "sk": sk, "mi": mi, "kn": kn, "kopf": kopf, "l": l, "gr": float(l["gr"]), "beine": [], "ph": randf() * 10.0, "t": randf() * 50.0, "tempo": 0.0, "lid": 0.0}
	if lagen > 0 and float(l.get("fell", 0.0)) > 0.0:
		var m: ShaderMaterial = _mat(art).duplicate()
		m.next_pass = _pelz(art, lagen)
		mi.material_override = m
		out["pelz"] = true
	for b in l.get("beine", []):
		for s in ["_r", "_l"]:
			var n := str(b[0])
			var i0: int = kn[n + "ob" + s]
			var i1: int = kn[n + "un" + s]
			var i2: int = kn[n + "fu" + s]
			var fuss: Vector3 = kopf[i2]
			out["beine"].append({"ob": i0, "un": i1, "fu": i2, "a": kopf[i0], "b": kopf[i1], "c": kopf[i2], "ph": fposmod(float(b[1]) + (0.5 if s == "_l" else 0.0), 1.0), "e": int(liste[i0]["e"]), "y": 0.0, "f": fuss})
	if l["gang"] == "vogel":
		_schwingen(out, liste)
	return out


# ---------------------------------------------------------------- Bewegung
static func dreh(p: Dictionary, n: String, q: Quaternion) -> void:
	if p["kn"].has(n):
		p["sk"].set_bone_pose_rotation(p["kn"][n], q)


static func eul(x: float, y: float, z: float) -> Quaternion:
	return Quaternion.from_euler(Vector3(x, y, z))


## Bein auf ein Ziel stellen: a, b, c = Hüfte, Knie, Knöchel in Ruhe; ziel = Knöchelziel im Körperraum
static func bein(sk: Skeleton3D, b: Dictionary, ziel: Vector3, neig := 0.0) -> void:
	var eg := sk.get_bone_global_pose(b["e"])
	var er: Transform3D = sk.get_bone_global_rest(b["e"])
	var a: Vector3 = eg * (er.affine_inverse() * (b["a"] as Vector3))
	var ab: Vector3 = b["b"] - b["a"]
	var bc: Vector3 = b["c"] - b["b"]
	var l1 := ab.length()
	var l2 := bc.length()
	var az := ziel - a
	var d := clampf(az.length(), absf(l1 - l2) * 1.05 + 0.002, (l1 + l2) * 0.998)
	var dir := az.normalized()
	# Knierichtung wie in Ruhe
	var ac: Vector3 = b["c"] - b["a"]
	var pol := eg.basis * (ab - ac * (ab.dot(ac) / ac.length_squared()))
	pol = (pol - dir * pol.dot(dir)).normalized()
	var k := (l1 * l1 - l2 * l2 + d * d) / (2.0 * d)
	var h := sqrt(maxf(l1 * l1 - k * k, 0.0))
	var knie := a + dir * k + pol * h
	var fuss := a + dir * d
	var q1 := Quaternion(ab.normalized(), (knie - a).normalized())
	var q2 := Quaternion(bc.normalized(), (fuss - knie).normalized())
	var qe := eg.basis.get_rotation_quaternion()
	sk.set_bone_pose_rotation(b["ob"], qe.inverse() * q1)
	sk.set_bone_pose_rotation(b["un"], q1.inverse() * q2)
	sk.set_bone_pose_rotation(b["fu"], q2.inverse() * eul(0, 0, neig))


## st: tempo (Kacheln/s), dreh (rad/s), blick (Vector3 im Raum des Tiers oder null), tun ("", "fressen", "schlaf", "angriff", "freude", "aus"), boden (Callable) …
static func bewegen(p: Dictionary, st: Dictionary, dt: float) -> void:
	p["t"] += dt
	var l: Dictionary = p["l"]
	p["tempo"] = lerpf(p["tempo"], float(st.get("tempo", 0.0)), minf(1.0, dt * 8.0))
	match str(l["gang"]):
		"bein": vierbein(p, st, dt)
		"vogel": vogel(p, st, dt)
		"schwebt": schwebt(p, st, dt)
		"huepft": huepft(p, st, dt)
		"rollt": rollt(p, st, dt)
		"segelt": segelt(p, st, dt)


static func _hin(p: Dictionary, k: String, ziel: float, dt: float, tempo := 5.0) -> float:
	p[k] = lerpf(float(p.get(k, 0.0)), ziel, minf(1.0, dt * tempo))
	return p[k]


## Läufer mit vier oder sechs Beinen
static func vierbein(p: Dictionary, st: Dictionary, dt: float) -> void:
	var sk: Skeleton3D = p["sk"]
	var l: Dictionary = p["l"]
	var gr: float = p["gr"]
	var t: float = p["t"]
	var v: float = p["tempo"] / gr
	var tun: String = st.get("tun", "")
	var lauf := clampf(v / 0.5, 0.0, 1.0)
	var renn := clampf((v - 1.6) / 2.0, 0.0, 1.0)
	var schritt: float = float(l["schritt"]) * (1.0 + renn * 0.9)
	p["ph"] = fposmod(p["ph"] + v * dt / (schritt * 1.6), 1.0)
	var ph: float = p["ph"]
	var liegen := _hin(p, "k_lieg", 1.0 if tun in ["schlaf", "aus"] else 0.0, dt, 3.0)
	var frisst := _hin(p, "k_fress", 1.0 if tun == "fressen" else 0.0, dt, 4.0)
	var beisst := _hin(p, "k_biss", 1.0 if tun == "angriff" else 0.0, dt, 10.0)
	var froh := _hin(p, "k_froh", 1.0 if tun == "freude" else 0.0, dt, 6.0)
	var atem := sin(t * (1.6 + renn * 6.0)) * 0.5 + 0.5
	var auf := sin(ph * TAU * 2.0)
	var hoch: float = p["kopf"][0].y
	var y := auf * 0.010 * lauf * (1.0 + renn * 2.2) - liegen * hoch * 0.52 - beisst * 0.03 + absf(sin(t * 7.0)) * 0.10 * froh
	sk.set_bone_pose_position(0, Vector3(sin(t * 16.0) * 0.05 * beisst, hoch + y, 0))
	dreh(p, "wurzel", eul(sin(ph * TAU) * 0.03 * lauf, 0, cos(ph * TAU * 2.0 + 0.6) * (0.02 * lauf + 0.09 * renn) + 0.18 * beisst + float(st.get("neig", 0.0))))
	var biege := _hin(p, "k_bieg", clampf(float(st.get("dreh", 0.0)) * 0.16, -0.35, 0.35), dt, 6.0)
	var sch := sin(ph * TAU) * 0.10 * lauf * (1.0 - renn * 0.6)
	var buck := sin(ph * TAU * 2.0 + 0.4) * 0.16 * renn
	dreh(p, "huefte", eul(0, -sch * 0.8 - biege * 0.5, buck))
	dreh(p, "lende", eul(0, sch * 0.5 + biege * 0.5, -buck * 0.7 + atem * 0.008))
	dreh(p, "brust", eul(0, sch * 0.5 + biege * 0.6, -buck * 0.5))
	# Kopf: schaut zum Blickziel, frisst am Boden, hängt beim Schlafen
	var gier := 0.0
	var nick := 0.0
	if st.get("blick") != null:
		var b: Vector3 = st["blick"]
		gier = clampf(atan2(-b.z, b.x), -1.15, 1.15)
		nick = clampf(atan2(b.y - 0.6, Vector2(b.x, b.z).length()), -0.5, 0.7)
	else:
		gier = sin(t * 0.37) * sin(t * 0.23 + 1.0) * 0.55 * (1.0 - lauf * 0.7)
		nick = sin(t * 0.31 + 2.0) * 0.10
	gier = _hin(p, "k_gier", gier * (1.0 - liegen), dt, 4.0)
	nick = _hin(p, "k_nick", nick * (1.0 - liegen), dt, 4.0)
	var kau := sin(t * 9.0) * 0.5 + 0.5
	dreh(p, "hals", eul(0, gier * 0.45, nick * 0.4 - frisst * 1.25 - liegen * 0.95 - auf * 0.05 * lauf - renn * 0.12 + beisst * 0.15 + atem * 0.012))
	dreh(p, "kopf", eul(sin(t * 0.7) * 0.05, gier * 0.55, nick * 0.5 + frisst * 0.55 + liegen * 0.55 + auf * 0.04 * lauf - beisst * 0.2))
	dreh(p, "kiefer", eul(0, 0, -(0.03 + renn * 0.18 + frisst * kau * 0.22 + beisst * (0.25 + 0.35 * absf(sin(t * 12.0))) + froh * 0.2)))
	# Ohren zucken einzeln
	for s in [1.0, -1.0]:
		var z := pow(maxf(0.0, sin(t * 0.9 + s * 1.7)), 24.0) * sin(t * 30.0) * 0.25
		dreh(p, "ohr_r" if s > 0.0 else "ohr_l", eul(s * (z + 0.05 * sin(t * 0.8 + s)), 0, renn * 0.55 + liegen * 0.35 + beisst * 0.6 + sin(t * 0.5 + s) * 0.06))
	# Schwanz schwingt nach
	var wed := sin(t * (2.0 + froh * 11.0)) * (0.14 + froh * 0.40) * (1.0 - liegen * 0.7)
	for i in 4:
		var k := i + 1
		dreh(p, "schw%d" % k, eul(0, wed * (0.5 + i * 0.25) - sch * 0.8 - biege * 0.35 + sin(t * 2.0 - i * 0.7) * 0.05 + liegen * 0.62, (0.16 * renn if i < 2 else 0.05) + liegen * (0.42 if i < 2 else -0.05) + auf * 0.04 * lauf + sin(t * 1.3 - i * 0.6) * 0.03 + (-0.18 * renn if i > 1 else 0.0)))
	_beine(p, st, dt, ph, schritt, lauf, renn, liegen)
	_lid(p, tun, dt)


static func _beine(p: Dictionary, st: Dictionary, dt: float, ph: float, schritt: float, lauf: float, renn: float, liegen: float) -> void:
	var sk: Skeleton3D = p["sk"]
	var l: Dictionary = p["l"]
	var gr: float = p["gr"]
	var boden = st.get("boden")
	var stand := lerpf(0.62, 0.42, renn)                 # Anteil der Zeit am Boden
	for b in p["beine"]:
		var u: float = fposmod(ph + float(b["ph"]) + renn * (0.12 if b["ph"] >= 0.5 else 0.0), 1.0)
		var f: Vector3 = b["f"]
		var x := 0.0
		var h := 0.0
		var neig := 0.0
		if u < stand:
			x = lerpf(0.5, -0.5, u / stand)
			neig = -0.35 * smoothstep(0.75, 1.0, u / stand)
		else:
			var k := (u - stand) / (1.0 - stand)
			x = lerpf(-0.5, 0.5, k * k * (3.0 - 2.0 * k))
			h = sin(k * PI) * float(l["hub"]) * (1.0 + renn * 0.5)
			neig = -0.7 * (1.0 - k) + 0.2 * k
		var ziel := f + Vector3(x * schritt * lauf, h * lauf, 0)
		if boden != null:
			b["y"] = lerpf(b["y"], clampf(boden.call(ziel) / gr, -0.16, 0.16), minf(1.0, dt * 12.0))
			ziel.y += b["y"]
		if liegen > 0.01:
			ziel = ziel.lerp(Vector3(f.x + (0.10 if f.x > 0.05 else 0.05), f.y * 0.55, f.z * 1.55), liegen)
		bein(sk, b, ziel, neig * lauf + liegen * 0.4)


## Blinzeln, schlafen (zu) und vor Freude zukneifen (froh)
static func _lid(p: Dictionary, tun: String, dt: float) -> void:
	var ziel := 1.0 if tun in ["schlaf", "aus"] or fposmod(p["t"] * 0.21, 1.0) > 0.970 else 0.0
	var zu := move_toward(float(p["lid"]), ziel, dt * (14.0 if ziel > 0.5 else 8.0))
	if zu != p["lid"]:
		p["lid"] = zu
		p["mi"].set_instance_shader_parameter("zu", zu)
	var froh := move_toward(float(p.get("lach", 0.0)), 1.0 if tun == "freude" else 0.0, dt * 7.0)
	if froh != float(p.get("lach", 0.0)):
		p["lach"] = froh
		p["mi"].set_instance_shader_parameter("froh", froh)


# ---------------------------------------------------------------- Vogel
const FALT := {"ober": Vector3(-0.80, -0.30, 0.10), "unter": Vector3(0.93, 0.18, 0.10), "hand": Vector3(-0.80, -0.35, 0.02)}

static func _lage(r: Vector3, oben: Vector3) -> Quaternion:
	r = r.normalized()
	var y := (oben - r * oben.dot(r)).normalized()
	return Basis(r, y, r.cross(y)).get_rotation_quaternion()


## Für jede Schwungfeder die Lage am angelegten Flügel vorbereiten
static func _schwingen(p: Dictionary, liste: Array) -> void:
	var fe := []
	for e in liste:
		var n := str(e["n"])
		if not (n.length() >= 4 and n[0] in ["p", "s", "t"] and n[1].is_valid_int() and n[2] == "_"):
			continue
		var nr := int(n[1])
		var s := 1.0 if n.ends_with("_r") else -1.0
		var a := 0.0
		match n[0]:
			"p": a = deg_to_rad(8.0 + 74.0 * pow(nr / 8.0, 1.15))
			"s": a = deg_to_rad(-6.0 + 12.0 * (nr + 0.3) / 8.0)
		var r0 := Vector3(-cos(a), 0, sin(a) * s)
		if n[0] == "t":
			r0 = Vector3(-0.99, 0, (-0.10 + 0.08 * (nr + 0.4) / 4.0) * s).normalized()
		var r1 := Vector3(-1.0, -0.20 - (0.02 * nr if n[0] == "p" else 0.025 * (7 - nr)), -0.03 * s)
		if n[0] == "t":
			r1 = Vector3(-1.0, -0.12, -0.02 * s)
		var q := _lage(r1, Vector3(0, 0.45, s)) * _lage(r0, Vector3.UP).inverse()
		fe.append([p["kn"][n], int(e["e"]), q, s, n[0], nr])
	p["federn"] = fe


static func vogel(p: Dictionary, st: Dictionary, dt: float) -> void:
	var sk: Skeleton3D = p["sk"]
	var t: float = p["t"]
	var tun: String = st.get("tun", "")
	var v: float = p["tempo"]
	var flug := _hin(p, "k_flug", 1.0 if st.get("flug", false) else 0.0, dt, 5.0)
	var liegen := _hin(p, "k_lieg", 1.0 if tun in ["schlaf", "aus"] else 0.0, dt, 3.0)
	var frisst := _hin(p, "k_fress", 1.0 if tun == "fressen" else 0.0, dt, 4.0)
	var stoss := _hin(p, "k_biss", 1.0 if tun == "angriff" else 0.0, dt, 8.0)
	var froh := _hin(p, "k_froh", 1.0 if tun == "freude" else 0.0, dt, 6.0)
	var steig := _hin(p, "k_steig", clampf(float(st.get("steigt", 0.0)), -1.0, 1.0), dt, 3.0)
	# Schlagen und Gleiten wechseln sich ab; langsam und im Steigflug wird mehr geschlagen
	var schlagen := clampf(0.35 + steig * 0.8 + (1.0 - clampf(v / 4.0, 0.0, 1.0)) * 0.7 + 0.45 * signf(sin(t * 0.8)), 0.0, 1.0) * (1.0 - stoss)
	schlagen = _hin(p, "k_schl", schlagen, dt, 2.5)
	p["fl"] = float(p.get("fl", 0.0)) + dt * (9.0 + steig * 2.0 + (4.0 if v < 1.0 else 0.0))
	var f: float = p["fl"]
	var lauf := clampf(v / 0.4, 0.0, 1.0) * (1.0 - flug)
	p["ph"] = fposmod(p["ph"] + v * dt / (float(p["l"]["schritt"]) * 1.6) * (1.0 - flug), 1.0)
	var ph: float = p["ph"]
	var hoch: float = p["kopf"][0].y
	sk.set_bone_pose_position(0, Vector3(0, hoch + absf(sin(ph * TAU)) * 0.014 * lauf - sin(f) * 0.035 * schlagen * flug - liegen * 0.17 + absf(sin(t * 8.0)) * 0.05 * froh * (1.0 - flug), 0))
	dreh(p, "wurzel", eul(-float(st.get("dreh", 0.0)) * 0.22 * flug + sin(ph * TAU) * 0.05 * lauf, 0, lerpf(0.42 + sin(t * 1.3) * 0.02 - frisst * 0.55 - liegen * 0.30, steig * 0.35 - stoss * 0.85, flug)))
	var gier := 0.0
	var nick := 0.0
	if st.get("blick") != null:
		var b: Vector3 = st["blick"]
		gier = clampf(atan2(-b.z, b.x), -1.5, 1.5)
		nick = clampf(atan2(b.y - 0.5, Vector2(b.x, b.z).length()), -0.6, 0.6)
	else:
		# ruckartige Kopfbewegungen
		var z := floorf(t * 1.1)
		gier = (fposmod(sin(z * 12.9898) * 43758.5, 1.0) - 0.5) * 2.0 * (1.0 - flug)
		nick = (fposmod(sin(z * 78.233) * 12543.3, 1.0) - 0.5) * 0.4
	gier = _hin(p, "k_gier", gier * (1.0 - liegen), dt, 14.0)
	nick = _hin(p, "k_nick", nick * (1.0 - liegen), dt, 14.0)
	dreh(p, "hals", eul(0, gier * 0.4, lerpf(-0.22 - frisst * 1.0 - liegen * 0.5, -0.45 + stoss * 0.25, flug)))
	dreh(p, "kopf", eul(sin(t * 0.6) * 0.06, gier * 0.6, nick + lerpf(-0.16 - frisst * 0.35 + liegen * 0.3, 0.12 - steig * 0.2 + stoss * 0.45, flug)))
	dreh(p, "kiefer", eul(0, 0, -(0.02 + 0.35 * maxf(stoss, froh) * absf(sin(t * 9.0)) + frisst * 0.2 * absf(sin(t * 8.0)))))
	dreh(p, "schw", eul(-float(st.get("dreh", 0.0)) * 0.10 * flug, 0, lerpf(0.12, -steig * 0.3 + sin(f + 0.8) * 0.08 * schlagen, flug)))
	var auf := lerpf(0.35, 1.15 - stoss * 0.6, flug)
	for i in 5:
		for s in [1.0, -1.0]:
			dreh(p, "sf%d%s" % [i, "_r" if s > 0.0 else "_l"], eul(0, -s * deg_to_rad(3.0 + 7.5 * i) * (auf - 1.0) * 0.9, 0))
	# Flügel: Schlag läuft vom Oberarm zur Hand
	var zit := sin(t * 20.0) * 0.10 * froh
	for s in [1.0, -1.0]:
		var e := "_r" if s > 0.0 else "_l"
		var a1 := (sin(f) * 0.62 + 0.10) * schlagen + 0.10 * (1.0 - schlagen)
		var a2 := sin(f - 0.75) * 0.42 * schlagen + 0.04
		var a3 := sin(f - 1.35) * 0.50 * schlagen - 0.05
		var k_ein := stoss * 0.75
		var offen := [eul(-s * a1, s * (0.10 - k_ein * 0.7), 0.05 - cos(f) * 0.22 * schlagen), eul(-s * a2, s * k_ein * 1.1, 0), eul(-s * a3, -s * k_ein * 0.9, 0)]
		var namen := ["ober", "unter", "hand"]
		var gg := Quaternion.IDENTITY
		for i in 3:
			var n: String = namen[i] + e
			var ru: Vector3 = (p["kopf"][p["kn"][namen[i + 1] + e]] - p["kopf"][p["kn"][n]]) if i < 2 else Vector3(-0.045, 0, 0.19 * s)
			var zi: Vector3 = FALT[namen[i]]
			var qz := Quaternion(ru.normalized(), Vector3(zi.x, zi.y, zi.z * s).normalized())
			var lok := gg.inverse() * qz
			gg = qz
			dreh(p, n, lok.slerp(offen[i], flug) * eul(zit * s, 0, 0))
	var bk := sk.get_bone_global_pose(p["kn"]["rumpf"]).basis.get_rotation_quaternion()
	for q in p["federn"]:
		var eg := sk.get_bone_global_pose(q[1]).basis.get_rotation_quaternion()
		var spreiz := 0.0
		if q[4] == "p":
			spreiz = q[3] * (0.10 * cos(f) * schlagen - 0.35 * stoss) * (q[5] / 8.0)
		var gz: Quaternion = (bk * (q[2] as Quaternion)).slerp(eg * eul(0, spreiz, 0), flug)
		sk.set_bone_pose_rotation(q[0], eg.inverse() * gz)
	# Beine: im Flug angelegt, beim Stoß nach vorn
	if flug > 0.5:
		for b in p["beine"]:
			sk.set_bone_pose_rotation(b["ob"], eul(0, 0, lerpf(-1.25, 1.0, stoss)))
			sk.set_bone_pose_rotation(b["un"], eul(0, 0, lerpf(0.55, 0.9, stoss)))
			sk.set_bone_pose_rotation(b["fu"], eul(0, 0, lerpf(-2.3, 0.5, stoss)))
	else:
		_beine(p, st, dt, ph, float(p["l"]["schritt"]), lauf, 0.0, liegen)
	_lid(p, tun, dt)


# ---------------------------------------------------------------- Schwebend
static func schwebt(p: Dictionary, st: Dictionary, dt: float) -> void:
	var sk: Skeleton3D = p["sk"]
	var t: float = p["t"]
	var tun: String = st.get("tun", "")
	var v: float = p["tempo"]
	var liegen := _hin(p, "k_lieg", 1.0 if tun in ["schlaf", "aus"] else 0.0, dt, 2.0)
	var stoss := _hin(p, "k_biss", 1.0 if tun == "angriff" else 0.0, dt, 8.0)
	var froh := _hin(p, "k_froh", 1.0 if tun == "freude" else 0.0, dt, 6.0)
	p["fl"] = float(p.get("fl", 0.0)) + dt * (2.1 + v * 1.1 + froh * 4.0 + stoss * 6.0)
	var f: float = p["fl"]
	var puls := sin(f)
	var hoch: float = p["kopf"][0].y
	sk.set_bone_pose_position(0, Vector3(0, hoch + sin(f - 0.9) * 0.045 + sin(t * 0.6) * 0.03 + froh * absf(sin(t * 5.0)) * 0.12 - liegen * 0.42, 0))
	var lehn := clampf(v * 0.10, 0.0, 0.42)
	dreh(p, "wurzel", eul(sin(t * 0.8) * 0.05 + float(st.get("dreh", 0.0)) * -0.12, froh * sin(t * 4.0) * 0.5, -lehn + sin(t * 0.7 + 1.0) * 0.04))
	var gr := 1.0 + puls * 0.055 + stoss * 0.10
	sk.set_bone_pose_scale(p["kn"]["hut"], Vector3(gr, 1.0 - puls * 0.10 - stoss * 0.12, gr))
	dreh(p, "hut", eul(sin(t * 0.9) * 0.05, 0, sin(t * 0.55) * 0.06 + lehn * 0.25))
	var blick := 0.0
	if st.get("blick") != null:
		blick = clampf(atan2(-st["blick"].z, st["blick"].x), -0.9, 0.9)
	dreh(p, "koerper", eul(0, _hin(p, "k_gier", blick, dt, 4.0) * 0.8, 0.10 * froh))
	for i in 8:
		var a := deg_to_rad(i * 45.0 + 22.5)
		var aus := Vector3(cos(a), 0, sin(a))
		var achse := Vector3.UP.cross(aus).normalized()
		for k in 4:
			var w := sin(f - 0.8 - k * 0.75 + i * 0.4) * (0.10 + k * 0.035) - 0.06 * puls + 0.05 + stoss * 0.28 - liegen * 0.35 * (1.0 if k == 0 else 0.2)
			# im Flug wehen die Fäden nach hinten
			dreh(p, "te%d%d" % [i, k], eul(sin(t * 1.3 + i + k * 0.6) * 0.05, 0, -lehn * 0.45) * Quaternion(achse, -w))
	for s in [1.0, -1.0]:
		var e := "_r" if s > 0.0 else "_l"
		var win := froh * (1.6 + 0.5 * sin(t * 12.0)) + stoss * 1.2
		dreh(p, "arm0" + e, eul(-s * (0.15 * sin(t * 1.6 + s) + win), 0, 0.2 * sin(t * 1.1)))
		dreh(p, "arm1" + e, eul(-s * (0.2 * sin(t * 1.6 + s - 0.8) + win * 0.4), 0, 0))
	_lid(p, tun, dt)


# ---------------------------------------------------------------- Hüpfer
static func huepft(p: Dictionary, st: Dictionary, dt: float) -> void:
	var sk: Skeleton3D = p["sk"]
	var t: float = p["t"]
	var tun: String = st.get("tun", "")
	var v: float = p["tempo"] / float(p["gr"])
	var liegen := _hin(p, "k_lieg", 1.0 if tun in ["schlaf", "aus"] else 0.0, dt, 3.0)
	var frisst := _hin(p, "k_fress", 1.0 if tun == "fressen" else 0.0, dt, 5.0)
	var froh := _hin(p, "k_froh", 1.0 if tun == "freude" else 0.0, dt, 6.0)
	var lauf := clampf(v / 0.35, 0.0, 1.0)
	if lauf < 0.05 and froh < 0.1:
		p["ph"] = lerpf(p["ph"], 0.0 if p["ph"] < 0.5 else 1.0, minf(1.0, dt * 8.0))
	else:
		p["ph"] = fposmod(p["ph"] + dt * (1.9 + v * 0.55 + froh * 0.6), 1.0)
	var ph: float = p["ph"]
	lauf = maxf(lauf, froh)
	# 0 bis 0.32 am Boden (abdrücken), danach in der Luft
	var luft := clampf((ph - 0.32) / 0.60, 0.0, 1.0)
	var hoch := 4.0 * luft * (1.0 - luft) * (0.10 + minf(v, 4.0) * 0.055 + froh * 0.10) * lauf
	var duck := (sin(clampf(ph / 0.32, 0.0, 1.0) * PI) * 0.032 + maxf(0.0, ph - 0.94) * 0.35) * lauf
	var y0: float = p["kopf"][0].y
	sk.set_bone_pose_position(0, Vector3(0, y0 + hoch - duck - liegen * 0.05 + sin(t * 4.0) * 0.002, 0))
	var kipp := (luft - 0.45) * -0.75 * lauf if luft > 0.0 and luft < 1.0 else -0.05 * lauf
	dreh(p, "wurzel", eul(0, 0, 0.12 * (1.0 - lauf) - frisst * 0.45 + kipp))
	var gier := sin(t * 0.7) * sin(t * 0.43 + 1.0) * 0.6
	if st.get("blick") != null:
		gier = clampf(atan2(-st["blick"].z, st["blick"].x), -1.2, 1.2)
	dreh(p, "kopf", eul(0, _hin(p, "k_gier", gier * (1.0 - liegen), dt, 6.0), frisst * (-0.35 + 0.08 * sin(t * 14.0)) - kipp * 0.7 - liegen * 0.4))
	for s in [1.0, -1.0]:
		var e := "_r" if s > 0.0 else "_l"
		var z := pow(maxf(0.0, sin(t * 0.8 + s * 2.0)), 20.0) * sin(t * 26.0) * 0.3
		dreh(p, "ohr" + e, eul(s * (z + 0.08 + liegen * 0.4), 0, 0.15 + luft * (1.0 - luft) * 2.6 * lauf + liegen * 0.9 + 0.05 * sin(t + s)))
		dreh(p, "ohrs" + e, eul(s * 0.1, 0, luft * (1.0 - luft) * 2.0 * lauf - 0.08 + liegen * 0.3))
		dreh(p, "pfote" + e, eul(0, 0, 0.35 * sin(t * 10.0 + s) * frisst + 0.5 * luft * lauf))
	var sw := sin(t * 1.7) * 0.10
	dreh(p, "schw1", eul(0, sw, -0.15 + hoch * 2.2 + liegen * 0.2))
	dreh(p, "schw2", eul(0, sw, -0.10 - hoch * 3.0))
	dreh(p, "schw3", eul(0, sw * 1.5, 0.2 * sin(t * 2.1) - hoch * 3.0))
	for b in p["beine"]:
		var fz: Vector3 = b["f"]
		if luft > 0.0 and luft < 1.0 and lauf > 0.2:
			var hinten := smoothstep(0.55, 0.0, luft)
			fz += Vector3(lerpf(0.075, -0.10, hinten), hoch * lerpf(0.75, 0.88, 1.0 - hinten) + 0.012, 0)
		bein(sk, b, fz.lerp(fz + Vector3(0.02, 0.0, 0.012), liegen), -0.9 * smoothstep(0.35, 0.0, luft) * smoothstep(0.0, 0.05, luft) * lauf)
	_lid(p, tun, dt)


# ---------------------------------------------------------------- Rollkäfer
static func rollt(p: Dictionary, st: Dictionary, dt: float) -> void:
	var sk: Skeleton3D = p["sk"]
	var t: float = p["t"]
	var v: float = p["tempo"] / float(p["gr"])
	var tun: String = st.get("tun", "")
	var ein := _hin(p, "k_ein", 1.0 if v > 0.9 or tun in ["schlaf", "kugel", "aus"] else 0.0, dt, 9.0)
	var bieg := ein * 0.86
	for i in [2, 1, 0]:
		dreh(p, "r%d" % i, eul(0, 0, -bieg - (1.0 - ein) * 0.03 * sin(t * 3.0 + i)))
	for i in [4, 5, 6]:
		dreh(p, "r%d" % i, eul(0, 0, bieg + (1.0 - ein) * 0.03 * sin(t * 3.0 - i)))
	dreh(p, "kopf", eul(0, sin(t * 0.8) * 0.3 * (1.0 - ein), -ein + (0.15 * sin(t * 9.0) - 0.2 if tun == "fressen" else 0.0)))
	for s in [1.0, -1.0]:
		dreh(p, "fuehl_r" if s > 0.0 else "fuehl_l", eul(s * 0.3 * sin(t * 5.0 + s), 0, 0.3 * sin(t * 4.0 + s * 2.0) + ein * 1.2))
	var hoch: float = p["kopf"][0].y
	# eingerollt dreht sich die Kugel um ihre Mitte
	var rad := 0.155
	if ein > 0.6:
		p["roll"] = float(p.get("roll", 0.0)) + v * dt / rad
	else:
		p["roll"] = lerp_angle(float(p.get("roll", 0.0)), 0.0, minf(1.0, dt * 12.0))
	var q := eul(0, 0, -float(p["roll"]))
	var mitte: Vector3 = p["kopf"][p["kn"]["r3"]] + Vector3(0, 0.015, 0) - p["kopf"][0]
	sk.set_bone_pose_rotation(0, q)
	sk.set_bone_pose_position(0, Vector3(0, hoch + ein * ((rad - hoch) * 0.9 + 0.035), 0) + mitte - q * mitte)
	p["ph"] = fposmod(p["ph"] + v * dt / 0.16, 1.0)
	if ein < 0.5:
		_beine(p, st, dt, p["ph"], 0.10, clampf(v / 0.15, 0.0, 1.0), 0.0, 0.0)
	else:
		for b in p["beine"]:
			var s := 1.0 if b["c"].z > 0.0 else -1.0
			sk.set_bone_pose_rotation(b["ob"], eul(s * 1.5, 0, 0))
			sk.set_bone_pose_rotation(b["un"], eul(s * 1.3, 0, 0))
	for b in p["beine"]:
		sk.set_bone_pose_scale(b["ob"], Vector3.ONE * lerpf(1.0, 0.05, clampf(ein * 2.0 - 0.6, 0.0, 1.0)))
	_lid(p, tun, dt)


# ---------------------------------------------------------------- Segler
static func segelt(p: Dictionary, st: Dictionary, dt: float) -> void:
	var t: float = p["t"]
	var schl := 0.45 + 0.55 * (sin(t * 0.45) * 0.5 + 0.5)
	p["fl"] = float(p.get("fl", 0.0)) + dt * (2.2 + float(p["tempo"]) * 0.35)
	var f: float = p["fl"]
	var kurve := _hin(p, "k_bieg", clampf(float(st.get("dreh", 0.0)), -1.0, 1.0), dt, 2.0)
	p["sk"].set_bone_pose_position(0, Vector3(0, -sin(f) * 0.06 * schl, 0))
	dreh(p, "wurzel", eul(-kurve * 0.55, 0, cos(f) * 0.05 * schl + float(st.get("steigt", 0.0)) * 0.3))
	dreh(p, "kopf", eul(0, kurve * 0.25, -cos(f) * 0.05))
	for s in [1.0, -1.0]:
		var e := "_r" if s > 0.0 else "_l"
		for i in 3:
			dreh(p, "fl%d%s" % [i + 1, e], eul(-s * (sin(f - i * 0.75) * (0.24 + i * 0.12) * schl + 0.05), 0, cos(f - i * 0.75) * 0.10 * schl))
	for i in 3:
		dreh(p, "schw%d" % (i + 1), eul(0, sin(t * 1.6 - i * 0.9) * 0.10 - kurve * 0.3, sin(f - 1.0 - i * 0.8) * 0.10))
	_lid(p, st.get("tun", ""), dt)

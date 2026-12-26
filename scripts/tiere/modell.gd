extends RefCounted
## 3D-Modelle der Tiere: Netz mit Skelett, Farben je Art und berechnete Bewegungen (Beine setzen auf dem Boden auf).
## Vorn ist +X. Netze entstehen mit tools/tiere/ (Python), hier wird nur geladen, gefärbt und bewegt.

const HAUT := preload("res://scripts/tiere/tier.gdshader")
const FELL := preload("res://scripts/tiere/fell.gdshader")
const ORDNER := "res://assets/tiere/"

# Aussehen je Art. netz = Datei, gr = Größe, gang = Bewegungsart, fell = Haarlänge (0 = keine), beine = [[Name, Phase], ...]
const LOOK := {
	"rako": {"netz": "rako", "gr": 1.0, "gang": "bein", "fell": 0.0165, "oben": "a85c28", "unten": "ece0cc", "zeich": "241712", "horn": "1c1614", "auge": "8c5418", "pupille": 0.50, "iris": 0.98, "schlitz": 1.22, "lid": "2a1a13", "glut": "10dcc0", "glutk": 2.1, "muster": 1,
		"beine": [["v", 0.0], ["h", 0.5]], "schritt": 0.34, "hub": 0.06, "mitte": Vector3(-0.08, 0.36, 0)},
	"dornruecken": {"netz": "dornruecken", "gr": 1.0, "gang": "bein", "korn": 4.6, "oben": "8f6a48", "unten": "c9ab80", "zeich": "4a3022", "horn": "b8a487", "panzer": "5e3422", "auge": "6a3f16", "pupille": 0.55, "iris": 0.97, "lid": "6d4f36", "glut": "ff8a1e", "glutk": 2.6, "muster": 2, "schwer": true,
		"beine": [["v", 0.0], ["m", 0.5], ["h", 0.0]], "schritt": 0.30, "hub": 0.06, "mitte": Vector3(-0.1, 0.40, 0)},
	"glutmolch": {"netz": "glutmolch", "gr": 1.0, "gang": "bein", "korn": 7.5, "rau": 0.50, "oben": "2c2526", "unten": "a5542a", "zeich": "141012", "horn": "3a2c28", "auge": "a0480e", "pupille": 0.52, "iris": 0.97, "schlitz": 0.75, "lid": "2b2324", "glut": "ff4a0a", "glutk": 3.0, "muster": 4,
		"beine": [["v", 0.0], ["h", 0.5]], "schritt": 0.30, "hub": 0.05, "mitte": Vector3(-0.2, 0.20, 0), "flach": true},
	"frostschwinge": {"netz": "frostschwinge", "gr": 1.0, "gang": "vogel", "fell": 0.0125, "haarm": 0.80, "oben": "d3dbe4", "unten": "f4f5f6", "zeich": "4a5265", "horn": "24262c", "panzer": "3a3d44", "feder": "cfd9e4", "auge": "c98a12", "pupille": 0.56, "iris": 0.99, "lid": "9aa3b0", "glut": "28b4ff", "glutk": 2.4, "muster": 3, "schein": 0.0055,
		"beine": [["b", 0.0]], "schritt": 0.26, "hub": 0.06, "mitte": Vector3(-0.05, 0.38, 0)},
	"sporenling": {"netz": "sporenling", "gr": 1.0, "gang": "schwebt", "korn": 2.2, "rau": 0.45, "schleim": 1.0, "oben": "7b3fa8", "unten": "e9d6ee", "zeich": "3b1c66", "auge": "1a5a60", "pupille": 0.62, "iris": 0.99, "lid": "8d6aa0", "glut": "22ead0", "glutk": 2.4, "muster": 5, "schlitz": 0.70, "mitte": Vector3(0, 0.5, 0)},
	"huepfling": {"netz": "huepfling", "gr": 1.0, "gang": "huepft", "fell": 0.0100, "haarm": 1.35, "oben": "8f7048", "unten": "eadfca", "zeich": "3c2a1e", "auge": "3c2212", "pupille": 0.62, "iris": 0.99, "lid": "3a281c", "glut": "8dff3a", "glutk": 2.2, "muster": 6, "schein": 0.0032, "beine": [["h", 0.0]], "mitte": Vector3(-0.05, 0.2, 0)},
	"huepfling_sand": {"wie": "huepfling", "oben": "c48c54", "unten": "f6e6cc", "zeich": "7a3b1e", "auge": "4a2410", "glut": "ffb020"},
	"huepfling_eis": {"wie": "huepfling", "gr": 1.1, "fell": 0.019, "oben": "e9f0f6", "unten": "ffffff", "zeich": "7f97b0", "auge": "17324f", "glut": "2ec4ff"},
	"huepfling_pilz": {"wie": "huepfling", "oben": "5f4a78", "unten": "d3c3de", "zeich": "2a1d3e", "auge": "2a1a38", "lid": "3a2a50", "glut": "ff4ad0"},
	"stelzer": {"netz": "stelzer", "gr": 1.0, "gang": "bein", "korn": 5.2, "rau": 0.78, "oben": "5d7a72", "unten": "d9dcc6", "zeich": "2a3f42", "horn": "2e3633", "feder": "8a5236", "auge": "3a2010", "pupille": 0.62, "iris": 0.99, "schlitz": 0.72, "lid": "26403f", "glut": "ffa61e", "glutk": 2.3, "muster": 7, "zeich_glut": 1.0, "laub": true,
		"beine": [["v", 0.0], ["h", 0.5]], "schritt": 0.95, "hub": 0.16, "mitte": Vector3(0.05, 1.15, 0)},
	"stelzer_eis": {"wie": "stelzer", "oben": "a9bccb", "unten": "f3f6f8", "zeich": "5d7690", "horn": "6d8090", "feder": "5f8fae", "auge": "12263a", "lid": "5d7690", "glut": "2ec0ff"},
	"rollkaefer": {"netz": "rollkaefer", "gr": 1.0, "gang": "rollt", "korn": 9.0, "rau": 0.5, "oben": "5a3a28", "unten": "a5764a", "zeich": "2c1a12", "horn": "e0b070", "panzer": "a5592c", "auge": "120b07", "pupille": 0.80, "iris": 0.97, "glut": "ffae22", "glutk": 2.4, "muster": 8,
		"beine": [["v", 0.0], ["m", 0.5], ["h", 0.0]], "schritt": 0.10, "hub": 0.02, "mitte": Vector3(0, 0.1, 0)},
	"rollkaefer_glut": {"wie": "rollkaefer", "gr": 1.15, "oben": "2a2020", "unten": "5a3020", "zeich": "120c0c", "horn": "7a4a34", "panzer": "2e2829", "glut": "ff4a0a", "glutk": 3.0},
	"segler": {"netz": "segler", "gr": 1.0, "gang": "segelt", "korn": 1.6, "rau": 0.45, "oben": "3d6276", "unten": "dbe7e6", "zeich": "1d3340", "auge": "182630", "pupille": 0.62, "iris": 0.99, "lid": "2c4a5a", "glut": "20d8ff", "glutk": 2.6, "muster": 9, "mitte": Vector3(-0.2, 0, 0)},
	"segler_rost": {"wie": "segler", "oben": "a5532c", "unten": "f0d3a8", "zeich": "4a2014", "glut": "ffc04a"},
	"segler_pilz": {"wie": "segler", "oben": "4b2a78", "unten": "c9a6e8", "zeich": "20103c", "glut": "ff3ad0", "glutk": 2.6},
	"segler_glut": {"wie": "segler", "oben": "2a2426", "unten": "7a4030", "zeich": "0e0a0a", "glut": "ff5a10", "glutk": 3.0},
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
	for k in ["oben", "unten", "zeich", "horn", "panzer", "feder", "auge", "glut"]:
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
	m.set_shader_parameter("schlitz", float(l.get("schlitz", 1.0)))
	m.set_shader_parameter("muster", int(l.get("muster", 0)))
	m.set_shader_parameter("schein", float(l.get("schein", 0.011)))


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
			out["beine"].append({"ob": i0, "un": i1, "fu": i2, "a": kopf[i0], "b": kopf[i1], "c": kopf[i2], "ph": fposmod(float(b[1]) + (0.5 if s == "_l" else 0.0), 1.0), "e": int(liste[i0]["e"]), "y": 0.0, "f": fuss, "n": str(b[0]) + s, "pf": _pfote(l["netz"], n + "fu" + s, i2, fuss), "lang": 0.0})
			out["beine"][-1]["lang"] = (kopf[i0] as Vector3).y - out["beine"][-1]["pf"].y
	out["blickhoch"] = (kopf[kn["kopf"]] as Vector3).y if kn.has("kopf") else 0.5
	if out["beine"].size() >= 4:
		out["spur"] = out["beine"][0]["pf"].x - out["beine"][-1]["pf"].x
	if l["gang"] == "vogel":
		_schwingen(out, liste)
	return out


static var _pfoten := {}

## Auftrittspunkt eines Fußes: Mitte der untersten Netzpunkte, die am Fußknochen hängen
static func _pfote(n: String, name_: String, knochen: int, ersatz: Vector3) -> Vector3:
	var k := n + name_
	if not _pfoten.has(k):
		var arr := netz(n).surface_get_arrays(0)
		var vv: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var bb: PackedInt32Array = arr[Mesh.ARRAY_BONES]
		var ww: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
		var je := bb.size() / vv.size()
		var tief := INF
		var punkte := []
		for i in vv.size():
			for j in je:
				if bb[i * je + j] == knochen and ww[i * je + j] > 0.5:
					punkte.append(vv[i])
					tief = minf(tief, vv[i].y)
		var m := Vector3.ZERO
		var z := 0
		for q in punkte:
			if q.y < tief + 0.012:
				m += q
				z += 1
		_pfoten[k] = Vector3(m.x / z, tief, m.z / z) if z > 0 else Vector3(ersatz.x, 0, ersatz.z)
	var o: Vector3 = _pfoten[k]
	return Vector3(o.x, 0.0, o.z)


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


## gedämpfte Feder: läuft dem Ziel weich nach und schwingt leicht über. haerte in 1/s, daempf 1 = ohne Überschwingen
static func _feder(p: Dictionary, k: String, ziel: float, dt: float, haerte := 9.0, daempf := 0.8) -> float:
	var z: Array = p.get(k, [ziel, 0.0])
	var n := ceili(dt / 0.02)
	var h := dt / n
	for i in n:
		z[1] += ((ziel - z[0]) * haerte * haerte - z[1] * 2.0 * daempf * haerte) * h
		z[0] += z[1] * h
	p[k] = z
	return z[0]


# Taktversatz der Beine je Gangart: Schritt (Kreuzgang), Trab (diagonal), Galopp; r = rechts, l = links
const TAKT := {"h_r": [0.0, 0.0, 0.0], "v_r": [0.25, 0.50, 0.48], "h_l": [0.50, 0.50, 0.13], "v_l": [0.75, 1.0, 0.62]}
const TAKT6 := {"h_r": [0.0, 0.0, 0.0], "m_r": [0.33, 0.5, 0.5], "v_r": [0.66, 1.0, 1.0], "h_l": [0.5, 0.5, 0.5], "m_l": [0.83, 1.0, 1.0], "v_l": [1.16, 1.5, 1.5]}

## Was ein Tier von sich aus tut, wenn es steht: [Name, Dauer, Häufigkeit]
const RUHE := {
	"rako": [["umsehen", 2.6, 3.0], ["schnuppern", 3.2, 3.0], ["schuetteln", 1.1, 1.2], ["strecken", 3.0, 0.8], ["sitzen", 9.0, 2.2], ["gaehnen", 2.0, 0.8], ["lauschen", 2.4, 2.0]],
	"dornruecken": [["umsehen", 3.6, 2.0], ["schnuppern", 4.0, 3.0], ["schuetteln", 1.6, 1.0], ["gaehnen", 2.6, 0.8]],
	"glutmolch": [["umsehen", 3.0, 3.0], ["schnuppern", 2.6, 1.0], ["gaehnen", 2.4, 1.0]],
	"stelzer": [["umsehen", 3.6, 3.0], ["schuetteln", 1.4, 0.6], ["lauschen", 3.0, 2.0], ["schnuppern", 3.0, 0.6]],
}


## Hüllkurve 0 → 1 → 0 über die Dauer des laufenden Ruheverhaltens
static func _ruhe(p: Dictionary, darf: bool, dt: float) -> void:
	var r: Dictionary = p.get("ruhe", {})
	if r.is_empty():
		p["ruhe_in"] = float(p.get("ruhe_in", randf_range(1.5, 5.0))) - dt
		if darf and p["ruhe_in"] <= 0.0:
			var l: Array = RUHE.get(p["l"]["netz"], [])
			var sum := 0.0
			for e in l:
				sum += e[2]
			var z := randf() * sum
			for e in l:
				z -= e[2]
				if z <= 0.0:
					p["ruhe"] = {"was": e[0], "t": 0.0, "d": e[1] * randf_range(0.85, 1.25), "s": 1.0 if randf() < 0.5 else -1.0}
					break
			p["ruhe_in"] = randf_range(1.5, 6.0)
		return
	r["t"] += dt * (1.0 if darf else 6.0)
	if r["t"] >= r["d"]:
		p["ruhe"] = {}


static func _tut(p: Dictionary, was: String, ein := 0.35, aus := 0.4) -> float:
	var r: Dictionary = p.get("ruhe", {})
	if r.is_empty() or r["was"] != was:
		return 0.0
	return smoothstep(0.0, ein, r["t"]) * (1.0 - smoothstep(r["d"] - aus, r["d"], r["t"]))


## Läufer mit vier oder sechs Beinen
static func vierbein(p: Dictionary, st: Dictionary, dt: float) -> void:
	var sk: Skeleton3D = p["sk"]
	var l: Dictionary = p["l"]
	var gr: float = p["gr"]
	var t: float = p["t"]
	var v: float = p["tempo"] / gr
	var tun: String = st.get("tun", "")
	var flach: bool = l.get("flach", false)
	var hoch: float = p["kopf"][0].y
	var bl: float = p["beine"][0]["lang"]                  # Beinlänge
	var lauf := smoothstep(0.03, 0.35, v)
	# Gangart nach der Froude-Zahl: kleine und große Tiere wechseln so von selbst zur passenden Geschwindigkeit
	var fr := v * v / (4.9 * maxf(bl, 0.05))
	var trab := smoothstep(0.35, 0.75, fr) if not flach else 1.0
	var gal := smoothstep(2.0, 3.4, fr) if not flach and not l.get("schwer", false) else 0.0      # Schwere und Molche galoppieren nicht
	var weit := bl * 2.3 * pow(maxf(fr, 0.02), 0.30) * (1.25 if flach else 1.0)      # Länge eines ganzen Schrittzyklus
	var stand := lerpf(lerpf(0.64, 0.50, trab), 0.34, gal)
	stand = minf(stand, 1.30 * bl / weit)
	p["ph"] = fposmod(p["ph"] + v * dt / weit, 1.0)
	var ph: float = p["ph"]
	var w := ph * TAU
	var liegen := _hin(p, "k_lieg", 1.0 if tun in ["schlaf", "aus"] else 0.0, dt, 2.2)
	var frisst := _hin(p, "k_fress", 1.0 if tun == "fressen" else 0.0, dt, 3.0)
	var bodennah := 0.0 if flach or l.get("laub", false) else 1.0          # Stelzer äsen im Laub, die anderen am Boden
	var rund := liegen if float(l.get("fell", 0.0)) > 0.0 else 0.0         # Felltiere rollen sich zum Schlafen ein
	var beisst := _hin(p, "k_biss", 1.0 if tun == "angriff" else 0.0, dt, 10.0)
	var froh := _hin(p, "k_froh", 1.0 if tun == "freude" else 0.0, dt, 5.0)
	_ruhe(p, tun == "" and v < 0.08 and st.get("blick") == null, dt)
	var sitzt := _hin(p, "k_sitz", _tut(p, "sitzen", 0.1, 0.1), dt, 3.2)
	var streckt := _tut(p, "strecken", 0.9, 0.7)
	var schuett := _tut(p, "schuetteln", 0.12, 0.25)
	var gaehnt := _tut(p, "gaehnen", 0.8, 0.5)
	var riecht := maxf(_tut(p, "schnuppern", 0.7, 0.6), 0.0)
	var lauscht := _tut(p, "lauschen", 0.25, 0.4)
	# Atem: im Stehen ruhig, nach dem Rennen eine Weile schnell
	p["puste"] = clampf(float(p.get("puste", 0.0)) + (gal * 0.35 + trab * 0.05 - 0.14) * dt, 0.0, 1.0)
	var puste: float = p["puste"]
	p["at"] = float(p.get("at", 0.0)) + dt * (1.7 + puste * 9.0)
	var atem := sin(p["at"])
	# Beschleunigen, Bremsen und Kurven gehen durch den ganzen Körper
	var bes := clampf((v - float(p.get("v0", v))) / maxf(dt, 0.004), -12.0, 12.0)
	p["v0"] = v
	var schub := _feder(p, "f_schub", clampf(bes * 0.022, -0.16, 0.16), dt, 8.0, 0.65)
	var kurve := clampf(float(st.get("dreh", 0.0)), -3.0, 3.0)
	var biege := _feder(p, "f_bieg", kurve * 0.11, dt, 7.0, 0.8)
	var lehnt := _feder(p, "f_lehn", kurve * minf(v, 5.0) * 0.022, dt, 6.0, 0.7)
	# Rumpf je Gangart: Schritt wiegt, Trab federt, Galopp streckt und beugt den Rücken
	var schritt := lauf * (1.0 - trab)
	var trabt := lauf * trab * (1.0 - gal)
	var galopp := lauf * gal
	var y := bl * (0.018 * cos(w * 2.0 + 0.6) * schritt - 0.045 * cos((ph - stand * 0.5) * TAU * 2.0) * trabt * (0.3 if flach else 1.0) + 0.13 * sin(w - 2.2) * galopp)
	y -= hoch * ((0.60 if not flach else 0.42) * liegen) + bl * 0.10 * frisst * bodennah + bl * (0.05 * gal + 0.10 * beisst + 0.10 * riecht * (0.0 if flach else 1.0)) - absf(sin(t * 7.0)) * 0.16 * bl * froh * (1.0 - lauf)
	y += atem * 0.0025 * hoch / 0.34
	var sink := 0.40 * bl * sitzt
	var buck := cos((ph - 0.93) * TAU) * galopp           # 1 = Hinterbeine weit untergeschoben
	var nick_k := 0.075 * sin(w - 0.7) * galopp + 0.012 * cos(w * 2.0) * trabt + schub + 0.12 * beisst - 0.20 * streckt + 0.62 * sitzt - 0.24 * frisst * bodennah
	var roll := 0.035 * sin(w + 0.5) * schritt + 0.020 * sin(w) * trabt - lehnt
	# Schütteln läuft von der Nase bis zur Schwanzspitze
	var sch_t: float = p["ruhe"]["t"] if schuett > 0.0 else 0.0
	var sch := func(o: float) -> float: return sin((sch_t - o) * 38.0) * schuett * smoothstep(0.0, 0.10, sch_t - o)
	# Gelände: Körper neigt sich mit dem Hang
	var hang := 0.0
	if st.get("boden") != null and p["beine"].size() >= 4:
		var vo := 0.0
		var hi := 0.0
		for b in p["beine"]:
			if b["n"][0] == "v": vo += b["y"] * 0.5
			elif b["n"][0] == "h": hi += b["y"] * 0.5
		hang = _hin(p, "k_hang", clampf(atan2(vo - hi, float(p["spur"])), -0.45, 0.45), dt, 7.0)
		y += _hin(p, "k_hy", clampf((vo + hi) * 0.5, -0.12, 0.12), dt, 8.0)
	sk.set_bone_pose_position(0, Vector3(sin(t * 15.0) * 0.04 * beisst - 0.05 * streckt * bl / 0.3 - 0.06 * sitzt * bl / 0.3, hoch + y - sink, 0))
	dreh(p, "wurzel", eul(roll + sch.call(0.12) * 0.16, 0.0, nick_k + hang))
	var wellen := 0.20 if flach else 0.0                    # Molche schlängeln
	var hueft := (sin(w + 0.3) * 0.055 * schritt + sin(w) * 0.035 * trabt) * (1.0 - wellen)
	dreh(p, "huefte", eul(sch.call(0.20) * 0.10, -hueft - biege * 0.45 + sin(w + 0.4) * wellen * lauf, buck * 0.24 + 0.06 * streckt - 0.30 * sitzt * 0.0))
	dreh(p, "lende", eul(0, hueft * 0.7 + biege * 0.5 - sin(w + 1.2) * wellen * 0.6 * lauf, -buck * 0.20 + atem * 0.006 - 0.06 * streckt) * eul(0, rund * 0.22, 0))
	dreh(p, "brust", eul(sch.call(0.06) * 0.10, hueft * 0.6 + biege * 0.55 - sin(w + 1.9) * wellen * 0.7 * lauf, -buck * 0.14 - 0.10 * streckt + 0.05 * sitzt - 0.20 * frisst * bodennah) * eul(0, rund * 0.30, 0))
	# Blick: schnelle Kopfwendung, dann ruhig halten
	var gier := 0.0
	var nick := 0.0
	var r: Dictionary = p.get("ruhe", {})
	if st.get("blick") != null:
		var b: Vector3 = st["blick"]
		gier = clampf(atan2(-b.z, b.x), -1.25, 1.25)
		nick = clampf(atan2(b.y - float(p["blickhoch"]), Vector2(b.x, b.z).length()), -0.5, 0.7)
	else:
		p["b_in"] = float(p.get("b_in", 0.0)) - dt
		if p["b_in"] <= 0.0:
			p["b_in"] = randf_range(0.9, 3.8)
			p["b_ziel"] = Vector2(randf_range(-0.75, 0.75) * (0.35 if v > 0.3 else 1.0), randf_range(-0.12, 0.16))
			if randf() < 0.5:
				p["blinz"] = 0.0
		gier = p["b_ziel"].x
		nick = p["b_ziel"].y
		if not r.is_empty() and r["was"] == "umsehen":
			gier = r["s"] * (0.95 if r["t"] < r["d"] * 0.5 else -0.8)
			nick = 0.10
		elif lauscht > 0.0:
			gier = r["s"] * 0.45
			nick = 0.12
	gier = _feder(p, "f_gier", gier * (1.0 - liegen) * (1.0 - frisst * 0.7) * (1.0 - riecht * 0.6), dt, 9.0, 0.85)
	nick = _feder(p, "f_nick", nick * (1.0 - liegen), dt, 8.0, 0.85)
	var kau := maxf(0.0, sin(t * 8.5)) * (0.6 + 0.4 * sin(t * 1.9))
	# der Kopf gleicht das Wippen des Körpers aus, im Schritt nickt er leicht mit
	var halt_ := -nick_k * 0.85 - hang * 0.7
	var schnupp := sin(t * 23.0) * 0.025 * riecht
	var tief := frisst * (0.35 if flach else (1.35 if bodennah > 0.5 else -0.22)) + riecht * (0.95 if not flach else 0.25)
	dreh(p, "hals", eul(sch.call(0.0) * 0.20 - roll * 0.5, gier * 0.45 + rund * 0.75, halt_ * 0.6 + nick * 0.4 - tief - liegen * (1.05 if not flach else 0.20) + sin(w * 2.0 + 1.4) * 0.035 * schritt - galopp * (0.22 + 0.05 * sin(w + 0.6)) - trabt * 0.06 + beisst * 0.15 + gaehnt * 0.18 + streckt * 0.30 + lauscht * 0.10 + sitzt * 0.10))
	if p["kn"].has("hals2"):
		dreh(p, "hals2", eul(0, gier * 0.25, nick * 0.2 - tief * 0.35 + sin(w * 2.0 + 1.0) * 0.03 * schritt))
	dreh(p, "kopf", eul(sin(t * 0.7) * 0.03 + sch.call(-0.03) * 0.32 + lauscht * 0.22 * float(r.get("s", 0.0)) - roll * 0.5 + froh * 0.10 * sin(t * 3.0), gier * (0.55 if not p["kn"].has("hals2") else 0.35), halt_ * 0.4 + nick * 0.5 + tief * 0.30 + schnupp + liegen * (0.62 if not flach else 0.12) + galopp * 0.02 - beisst * 0.2 + gaehnt * 0.16))
	var hechel := clampf(puste * 1.6 - 0.3, 0.0, 1.0) * (1.0 - frisst)
	dreh(p, "kiefer", eul(0, 0, -(0.015 + hechel * (0.17 + 0.05 * atem) + frisst * kau * 0.20 + beisst * (0.22 + 0.32 * absf(sin(t * 12.0))) + froh * 0.12 + gaehnt * 0.62 + galopp * 0.06)))
	# Ohren: richten sich einzeln aus, zucken, legen sich beim Rennen an, federn nach
	for s in [1.0, -1.0]:
		var e := "ohr_r" if s > 0.0 else "ohr_l"
		if not p["kn"].has(e):
			continue
		var kk := "o_in" + e
		p[kk] = float(p.get(kk, randf() * 3.0)) - dt
		if p[kk] <= 0.0:
			p[kk] = randf_range(0.7, 4.0)
			p["oz" + e] = randf_range(-0.35, 0.55)
			if randf() < 0.35:
				p["f_ohr" + e] = [float(p.get("f_ohr" + e, [0.0])[0]), 9.0 * signf(randf() - 0.5)]          # Zucken
		var zz: float = p.get("oz" + e, 0.0) * (1.0 - galopp) * (1.0 - lauscht)
		var dr := _feder(p, "f_ohr" + e, zz, dt, 16.0, 0.35)
		var an := _feder(p, "f_ohk" + e, gal * 0.55 * lauf + liegen * 0.30 + beisst * 0.65 + froh * 0.35 - lauscht * 0.15 + riecht * 0.1 - absf(float(p.get("f_nick", [0, 0])[1])) * 0.02, dt, 13.0, 0.4)
		dreh(p, e, eul(s * dr * 0.22 + sch.call(0.02) * 0.4, s * dr * 0.7, an))
	# Schwanz als Kette: jedes Glied folgt dem vorigen verzögert
	var wed: float = sin(t * (6.0 + froh * 6.0)) * froh * 0.55 + sin(t * 1.1) * 0.07 * (1.0 - lauf) + sch.call(0.28) * 0.5
	var hub := lerpf(-0.04, 0.20, gal) * lauf + froh * 0.22 - beisst * 0.05 + streckt * 0.35 + float(l.get("schwhoch", 0.0))
	var vg: float = wed - kurve * 0.10 - hueft * 1.4 - biege * 0.5 - sin(w - 0.4) * wellen * 1.3 * lauf
	var vn := hub + liegen * 0.16 - sitzt * 0.45
	for i in 4:
		var n := "schw%d" % (i + 1)
		var ha := 9.0 - i * 1.4
		var g := _feder(p, "f_sg%d" % i, vg * (0.55 + i * 0.12) + sin(t * 1.7 - i * 0.8) * 0.04 + liegen * (0.75 if rund > 0.0 else 0.30) + sitzt * (0.30 + i * 0.22), dt, ha, 0.45)
		var h := _feder(p, "f_sn%d" % i, (vn * (1.0 if i == 0 else (0.35 if i == 1 else -0.12))) + cos(w * 2.0 - i * 0.9) * 0.05 * (trabt + schritt * 0.6) + sin(w - i * 0.8) * 0.10 * galopp, dt, ha, 0.5)
		dreh(p, n, eul(0, g, h))
		if flach:
			vg = -sin(w - 0.4 - (i + 1) * 0.95) * wellen * 1.5 * lauf - kurve * 0.10 + wed
	_beine(p, st, dt, ph, weit, stand, lauf, trab, gal, liegen, sitzt, streckt)
	_lid(p, tun, dt, gaehnt)


## Pfoten: am Boden bleiben sie an Ort und Stelle stehen (in der Welt), in der Luft schwingen sie zum nächsten Auftritt
static func _beine(p: Dictionary, st: Dictionary, dt: float, ph: float, weit: float, stand: float, lauf: float, trab: float, gal: float, liegen: float, sitzt := 0.0, streckt := 0.0) -> void:
	var sk: Skeleton3D = p["sk"]
	var l: Dictionary = p["l"]
	var gr: float = p["gr"]
	var boden = st.get("boden")
	var orts: bool = st.get("orts", false)
	var X: Transform3D = p["root"].global_transform if orts else Transform3D.IDENTITY
	var Xi := X.affine_inverse()
	var takt: Dictionary = TAKT6 if p["beine"].size() > 4 else TAKT
	var geht := lauf > 0.02
	var hub: float = float(l["hub"]) * (0.55 + 0.45 * trab + 0.55 * gal)
	p["b_frei"] = float(p.get("b_frei", 0.0)) - dt
	for b in p["beine"]:
		var ruhe: Vector3 = b["pf"]
		if sitzt > 0.0:
			ruhe += Vector3(0.115 if b["n"][0] == "h" else -0.030, 0, signf(ruhe.z) * (0.022 if b["n"][0] == "h" else -0.008)) * sitzt * float(b["lang"]) / 0.3
		if streckt > 0.0 and b["n"][0] == "v":
			ruhe.x += 0.12 * streckt * float(b["lang"]) / 0.3
		if not b.has("pos"):
			b["pos"] = ruhe
			b["schw"] = false
			b["fest"] = X * (ruhe * gr)
		var pos: Vector3 = b["pos"]
		var neig := 0.0
		var o: Array = takt.get(b["n"], [b["ph"], b["ph"], b["ph"]])
		if geht:
			var u := fposmod(ph + lerpf(lerpf(o[0], o[1], trab), o[2], gal), 1.0)
			if u < stand:
				if b["schw"]:
					b["schw"] = false
					b["fest"] = X * (Vector3(pos.x, 0, pos.z) * gr)
				var k := u / stand
				if orts:
					pos = Xi * (b["fest"] as Vector3) / gr
					pos.y = 0.0
					# zu weit gestreckt (Rucken, Drehen auf der Stelle): nachziehen statt überdehnen
					var ab := pos - ruhe
					var mx := weit * stand * 0.5 + float(b["lang"]) * 0.22
					if ab.length() > mx:
						pos = ruhe + ab.normalized() * mx
						b["fest"] = X * (pos * gr)
				else:
					pos = ruhe + Vector3(lerpf(0.5, -0.5, k) * weit * stand, 0, 0)
				neig = lerpf(0.14, 0.0, smoothstep(0.0, 0.18, k)) - lerpf(0.42, 0.75, gal) * smoothstep(0.62, 1.0, k)
			else:
				if not b["schw"]:
					b["schw"] = true
					b["ab"] = pos
				var k := (u - stand) / (1.0 - stand)
				var ziel := ruhe + Vector3(weit * stand * 0.5, 0, 0)
				var ku := clampf(float(st.get("dreh", 0.0)), -2.5, 2.5) * weit * stand / maxf(p["tempo"], 0.3) * 0.25
				ziel = Vector3(ziel.x * cos(ku) + ziel.z * sin(ku), 0, -ziel.x * sin(ku) + ziel.z * cos(ku))
				var a: Vector3 = b["ab"]
				pos = a.lerp(ziel, k * k * (3.0 - 2.0 * k))
				pos.y = sin(pow(k, 0.82) * PI) * hub
				neig = lerpf(-0.95, 0.22, smoothstep(0.05, 0.85, k)) * (0.75 + 0.35 * gal)
				if l.get("flach", false):
					neig *= 0.35
		else:
			if b["schw"]:
				b["tk"] = minf(1.0, float(b.get("tk", 0.0)) + dt / 0.24)
				var k: float = b["tk"]
				pos = (b["ab"] as Vector3).lerp(ruhe, k * k * (3.0 - 2.0 * k))
				pos.y = sin(k * PI) * hub * 0.7
				neig = -0.55 * sin(k * PI) * (1.0 - k)
				if k >= 1.0:
					b["schw"] = false
					b["fest"] = X * (ruhe * gr)
			else:
				pos = Xi * (b["fest"] as Vector3) / gr if orts else ruhe
				pos.y = 0.0
				# steht eine Pfote zu weit daneben (gedreht, angehalten), wird sie nachgesetzt – eine nach der anderen
				if pos.distance_to(ruhe) > float(b["lang"]) * 0.13 and p["b_frei"] <= 0.0:
					b["schw"] = true
					b["tk"] = 0.0
					b["ab"] = pos
					p["b_frei"] = 0.15
				elif pos.distance_to(ruhe) > float(b["lang"]) * 0.7:
					pos = ruhe
					b["fest"] = X * (ruhe * gr)
		if geht:
			b["tk"] = 0.0
		b["pos"] = pos
		var auf := pos
		if boden != null:
			b["y"] = lerpf(b["y"], clampf(boden.call(pos * gr) / gr, -0.20, 0.20), minf(1.0, dt * 14.0))
			auf.y += b["y"]
		if liegen > 0.01:
			auf = auf.lerp(Vector3(b["pf"].x + (0.30 if b["n"][0] == "v" else 0.16) * float(b["lang"]), float(b["lang"]) * 0.03, b["pf"].z * 1.35), liegen)
			neig = lerpf(neig, 0.0, liegen)
		if sitzt > 0.0 and b["n"][0] == "h":
			neig = lerpf(neig, 1.12, sitzt)          # im Sitzen liegt der ganze Mittelfuß auf
		# vom Ballen zum Gelenk zurückrechnen: die Pfote rollt über die Zehen ab
		var kn: Vector3 = auf + Basis(Vector3(0, 0, 1), neig) * (b["c"] - b["pf"])
		if liegen > 0.01:
			kn = kn.lerp(auf + Vector3((b["c"] - b["pf"]).x - (0.10 if b["n"][0] == "h" else -0.02) * float(b["lang"]), (b["c"] - b["pf"]).y * 0.45, 0), liegen)
		bein(sk, b, kn, neig)


## Blinzeln, schlafen (zu) und vor Freude zukneifen (froh)
static func _lid(p: Dictionary, tun: String, dt: float, halb := 0.0) -> void:
	# Blinzeln in unregelmäßigen Abständen, manchmal doppelt
	p["blinz"] = float(p.get("blinz", 2.0)) - dt
	if p["blinz"] < -0.13:
		p["blinz"] = randf_range(0.18, 0.3) if randf() < 0.18 else randf_range(1.8, 6.5)
	var ziel := 1.0 if tun in ["schlaf", "aus"] or p["blinz"] < 0.0 or halb > 0.6 else 0.0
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
	dreh(p, "wurzel", eul(-float(st.get("dreh", 0.0)) * 0.22 * flug + sin(ph * TAU) * 0.05 * lauf, 0, lerpf(0.66 + sin(t * 1.3) * 0.015 - frisst * 0.26 - liegen * 0.12 - lauf * 0.14, steig * 0.35 - stoss * 0.85, flug)))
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
	dreh(p, "hals", eul(0, gier * 0.4, lerpf(-0.34 - frisst * 1.05 - liegen * 0.10 + lauf * 0.08, -0.45 + stoss * 0.25, flug)))
	dreh(p, "kopf", eul(sin(t * 0.6) * 0.06, gier * 0.6, nick + lerpf(-0.28 - frisst * 0.45 - liegen * 0.10 + lauf * 0.06, 0.12 - steig * 0.2 + stoss * 0.45, flug)))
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
	# sitzend liegt der geformte Flügel an, beim Auffliegen gehen die Schwungfedern auf
	var auf_ := smoothstep(0.10, 0.45, flug)
	for e in ["_r", "_l"]:
		sk.set_bone_pose_scale(p["kn"]["zu" + e], Vector3.ONE * maxf(0.02, 1.0 - smoothstep(0.25, 0.60, flug)))
		sk.set_bone_pose_scale(p["kn"]["ober" + e], Vector3.ONE * maxf(0.02, auf_))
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
		_beine(p, st, dt, ph, float(p["l"]["schritt"]) * 1.6, 0.60, lauf, 0.0, 0.0, liegen)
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
		_beine(p, st, dt, p["ph"], 0.16, 0.60, clampf(v / 0.15, 0.0, 1.0), 1.0, 0.0, 0.0)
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

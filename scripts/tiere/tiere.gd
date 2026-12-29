extends RefCounted
## Freundliche Tiere: Vorkommen je Landschaft, Verhalten, Anfreunden und der eine Partner je Spieler.
## Gerechnet wird nur dort, wo auch die Kreaturen laufen (Einzelspiel, Host, Server). Mitspieler bekommen die Tiere
## über den Netz-Abgleich, Entscheidungen (füttern, Partner, Befehl) laufen als gespiegelte Aktionen bei allen.
## Wilde Tiere stehen nicht im Spielstand, sie finden sich überall neu ein. Partner werden gespeichert.

const T := 32.0
const REGION := ["Grasland", "Wüste", "Eisregion", "Vulkangebiet", "Pilzwald"]

# Orte: bio = Landschaft -> Aussehen (modell.gd), haeufig = Gewicht, gruppe = [min, max], tempo/flucht in Kacheln je Sekunde
const ARTEN := {
	# ---- mögliche Partner, je Region einer
	"rako": {"name": "Rako", "partner": true, "bio": {0: "rako"}, "haeufig": 0.9, "gruppe": [1, 2], "futter": "berry", "tempo": 1.0, "flucht": 5.6, "scheu": 5.0, "hp": 170.0, "dmg": 14.0, "rate": 0.75, "r": 0.4, "h": 0.85,
		"kurz": "Fängt Angreifer ab und findet Rohstoffe",
		"text": "Schnell und mutig. Der Rako stürzt sich auf Aliens und hält sie fest. Ist es ruhig, gräbt er ab und zu Rohstoffe aus und bringt sie dir."},
	"dornruecken": {"name": "Dornrücken", "partner": true, "bio": {1: "dornruecken"}, "haeufig": 0.8, "gruppe": [1, 2], "futter": "thorn_fruit", "tempo": 0.8, "flucht": 3.4, "scheu": 3.6, "hp": 460.0, "dmg": 22.0, "rate": 1.4, "r": 0.6, "h": 0.8,
		"kurz": "Zieht Angriffe auf sich und schützt dich",
		"text": "Eine Festung auf sechs Beinen. Der Dornrücken lenkt Aliens auf sich, und wer ihn beißt, verletzt sich an den Dornen. In seiner Nähe trifft dich ein Drittel weniger Schaden."},
	"frostschwinge": {"name": "Frostschwinge", "partner": true, "bio": {2: "frostschwinge"}, "haeufig": 0.9, "gruppe": [1, 2], "futter": "frost_berry", "tempo": 0.5, "flucht": 6.5, "scheu": 5.5, "hp": 130.0, "dmg": 42.0, "rate": 2.6, "r": 0.35, "h": 0.8, "vogel": true,
		"kurz": "Warnt vor Aliens, greift aus der Luft an",
		"text": "Kreist über dir und deckt dabei mehr von der Karte auf. Die Frostschwinge warnt früh vor Aliens, stößt auf sie herab und macht sie mit Frost langsam."},
	"glutmolch": {"name": "Glutmolch", "partner": true, "bio": {3: "glutmolch"}, "haeufig": 0.9, "gruppe": [1, 2], "futter": "coal", "tempo": 0.8, "flucht": 4.2, "scheu": 4.4, "hp": 210.0, "dmg": 17.0, "rate": 1.5, "r": 0.5, "h": 0.5, "lava": true,
		"kurz": "Spuckt Feuer und leuchtet im Dunkeln",
		"text": "Spuckt aus sicherer Entfernung Glutbälle, die nachbrennen. Nachts und in Höhlen leuchtet der Glutmolch dir den Weg. Lava macht ihm nichts aus."},
	"sporenling": {"name": "Sporenling", "partner": true, "bio": {4: "sporenling"}, "haeufig": 0.9, "gruppe": [1, 3], "futter": "glow_spore", "tempo": 0.7, "flucht": 3.6, "scheu": 4.0, "hp": 150.0, "dmg": 12.0, "rate": 4.5, "r": 0.4, "h": 1.0, "schwebt": true,
		"kurz": "Heilt dich und betäubt Angreifer",
		"text": "Schwebt still an deiner Seite und heilt dich nach und nach. Kommen Aliens zu nah, hüllt der Sporenling sie in Sporen, und sie stehen betäubt da."},
	# ---- friedliches Leben
	"huepfling": {"name": "Hüpfling", "bio": {0: "huepfling", 1: "huepfling_sand", 2: "huepfling_eis", 4: "huepfling_pilz"}, "haeufig": 3.0, "gruppe": [2, 5], "futter": {0: "berry", 1: "thorn_fruit", 2: "frost_berry", 4: "glow_spore"}, "tempo": 1.5, "flucht": 5.2, "scheu": 4.6, "hp": 30.0, "r": 0.15, "h": 0.45},
	"stelzer": {"name": "Stelzer", "bio": {0: "stelzer", 2: "stelzer_eis"}, "haeufig": 1.3, "gruppe": [2, 4], "futter": {0: "berry", 2: "frost_berry"}, "tempo": 0.9, "flucht": 4.4, "scheu": 3.2, "hp": 200.0, "r": 0.5, "h": 2.3, "traege": true},
	"rollkaefer": {"name": "Rollkäfer", "bio": {1: "rollkaefer", 3: "rollkaefer_glut"}, "haeufig": 2.6, "gruppe": [2, 4], "futter": {1: "thorn_fruit", 3: "coal"}, "tempo": 0.35, "flucht": 4.8, "scheu": 3.8, "hp": 60.0, "r": 0.2, "h": 0.3},
	"segler": {"name": "Segler", "bio": {0: "segler", 1: "segler_rost", 3: "segler_glut", 4: "segler_pilz"}, "haeufig": 1.2, "gruppe": [2, 5], "tempo": 2.6, "flucht": 3.4, "scheu": 0.0, "hp": 60.0, "r": 0.5, "h": 0.4, "segelt": true},
	"glimmkaefer": {"name": "Glimmkäfer", "bio": {0: "glimmkaefer", 3: "glimmkaefer_glut", 4: "glimmkaefer_pilz"}, "haeufig": 1.6, "gruppe": [1, 2], "tempo": 0.5, "flucht": 0.8, "scheu": 0.0, "hp": 10.0, "r": 0.4, "h": 0.8, "schwarm": true},
}
const TUN := ["", "fressen", "schlaf", "angriff", "freude", "aus", "kugel"]
const MODI := {"folgen": "Folgt dir", "warten": "Wartet hier", "wachen": "Bewacht diesen Ort"}
const VOLL := 100.0                 # Zutrauen, ab dem ein Tier Freundschaft schließt
const HAPPEN := 34.0                # Zutrauen je Futter
const NAH := 2.8                    # Reichweite zum Füttern und Streicheln (Kacheln)
const DECKEL := 13                  # wilde Tiere je Spieler
const FUNDE := {0: ["iron_ore", "copper_ore", "coal", "stone", "berry"], 1: ["titanium_ore", "stone", "copper_ore", "thorn_fruit"], 2: ["cryo_ice", "iron_ore", "frost_berry"], 3: ["sulfur", "coal", "iron_ore"], 4: ["glow_spore", "wood", "copper_ore"]}

var world = null
var liste: Array = []               # {id, art, bio, pos (Kacheln), face, v, hoch, flug, tun, t, ziel, zu, hp, max, heim, wer}
var partner := {}                   # Spielerschlüssel ("" = Einzelspieler/Host) -> {art, name, hp, xp, modus, x, y, aus}
var _next := 10                    # -Nummer dient Kreaturen als Ziel, -1 heißt dort „keins“
var _spawn_t := 1.0
var _sicht := {}                    # Spieler -> letzte Position (für das Tempo)
var _tempo := {}                    # Spieler -> geglättetes Tempo in Kacheln je Sekunde
var rng := RandomNumberGenerator.new()


func clear() -> void:
	liste = []
	partner = {}
	_next = 10
	_spawn_t = 1.0
	_sicht = {}
	_tempo = {}


static func bio_von(art: String, bio: int) -> String:
	return ARTEN[art]["bio"].get(bio, ARTEN[art]["bio"].values()[0])


## Lieblingsfutter (hängt bei manchen Arten von der Gegend ab)
static func futter(art: String, bio := 0) -> String:
	var f = ARTEN[art].get("futter", "")
	return f if f is String else str(f.get(bio, f.values()[0]))


static func hp_max(art: String, stufe: int) -> float:
	return float(ARTEN[art]["hp"]) * (1.0 + 0.15 * (stufe - 1))


## Bindung 1 bis 5: wächst mit gemeinsamer Zeit, Futter und Kämpfen
static func stufe(xp: float) -> int:
	return clampi(1 + int(sqrt(xp / 45.0)), 1, 5)


func partner_tier(wer: String) -> Variant:
	for a in liste:
		if a.get("wer") == wer and a.has("p"):
			return a
	return null


func nach_id(id: int) -> Variant:
	for a in liste:
		if int(a["id"]) == id:
			return a
	return null


# ======================================================================
# Ablauf
# ======================================================================
func simulate(dt: float) -> void:
	var sp := _spieler(dt)
	_spawn_t -= dt
	if _spawn_t <= 0.0:
		_spawn_t = 1.1
		_einwandern(sp)
		_partner_stellen(sp)
	var weg := []
	for a in liste:
		if a.has("p"):
			if not _partner_schritt(a, sp, dt):
				weg.append(a)
		elif not _wild_schritt(a, sp, dt):
			weg.append(a)
	for a in weg:
		liste.erase(a)


## [Schlüssel, Ort in Kacheln, Tempo, Peer]
func _spieler(dt: float) -> Array:
	var out := []
	for q in world.hz._players():
		var k: String = Net.wer(int(q[0]))
		var p: Vector2 = q[1] / T
		var alt: Vector2 = _sicht.get(k, p)
		var v := p.distance_to(alt) / maxf(dt, 0.001)
		_tempo[k] = lerpf(_tempo.get(k, 0.0), minf(v, 14.0), minf(1.0, dt * 5.0))
		_sicht[k] = p
		out.append([k, p, _tempo[k], int(q[0])])
	return out


func _einwandern(sp: Array) -> void:
	for q in sp:
		var p: Vector2 = q[1]
		var n := 0
		var gibt := {}
		for a in liste:
			if not a.has("p") and a["pos"].distance_to(p) < 62.0:
				n += 1
				gibt[a["art"]] = gibt.get(a["art"], 0) + 1
		if n >= DECKEL:
			continue
		var o: Vector2 = p + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(26.0, 52.0)
		var t := Vector2i(o.floor())
		if world.slots.get(world.chunk_of(t), 0) == 0 or not world.is_charted(t) or world.is_cave(t) or world.is_rock(t):
			continue
		var bio: int = world.biome_at(t)
		var nacht: bool = world.daylight() < 0.35
		var wahl := []
		var summe := 0.0
		for k in ARTEN:
			var d: Dictionary = ARTEN[k]
			if not d["bio"].has(bio):
				continue
			var g := float(d["haeufig"])
			if d.get("schwarm", false):
				g *= 2.2 if nacht else (0.5 if bio == 4 else 0.0)
			elif nacht and not bio in [4]:
				g *= 0.5
			if d.get("partner", false):
				g = 0.0 if gibt.get(k, 0) > 0 else g * 1.5
			elif gibt.get(k, 0) >= 5:
				g = 0.0
			if g > 0.0:
				wahl.append([k, g])
				summe += g
		if wahl.is_empty():
			continue
		var r := rng.randf() * summe
		var art: String = wahl[-1][0]
		for e in wahl:
			r -= e[1]
			if r <= 0.0:
				art = e[0]
				break
		var fliegt: bool = ARTEN[art].get("segelt", false)
		if not fliegt and (not _frei(art, t, t) or _bebaut(t, 5)):
			continue
		for i in rng.randi_range(ARTEN[art]["gruppe"][0], ARTEN[art]["gruppe"][1]):
			var z: Vector2 = o + Vector2(rng.randfn(), rng.randfn()) * 1.8
			if fliegt or _frei(art, Vector2i(z.floor()), Vector2i(z.floor())):
				neu(art, bio, z)


func _bebaut(t: Vector2i, r: int) -> bool:
	for y in range(-r, r + 1, 2):
		for x in range(-r, r + 1, 2):
			if world.grid.has(t + Vector2i(x, y)) or world.bau.belegt(t + Vector2i(x, y)):
				return true
	return false


func neu(art: String, bio: int, pos: Vector2) -> Dictionary:
	var d: Dictionary = ARTEN[art]
	var a := {"id": _next, "art": art, "bio": bio, "pos": pos, "face": rng.randf() * TAU, "v": 0.0, "hoch": rng.randf_range(4.5, 9.0) if d.get("segelt", false) else 0.0, "flug": false, "tun": "", "t": rng.randf_range(0.5, 4.0),
		"ziel": null, "zu": {}, "hp": float(d["hp"]), "max": float(d["hp"]), "heim": pos, "cd": 0.0, "eile": false}
	_next += 1
	liste.append(a)
	return a


# ======================================================================
# Bewegung
# ======================================================================
func _frei(art: String, von: Vector2i, t: Vector2i) -> bool:
	var d: Dictionary = ARTEN[art]
	if world.slots.get(world.chunk_of(t), 0) == 0 or world.is_rock(t):
		return false
	if world.water[world.ixt(t)] == 1 and not world.bau.belegt(t):
		if world.is_frozen(t) or d.get("schwebt", false):
			pass
		elif not (d.get("lava", false) and world.is_lava(t)):
			return false
	if Data.deco_fest(world.deco_at(t)) and von != t:
		return false
	var b = world.building_at(t)
	if b != null and not Data.is_flat_belt(b.type) and von != t:
		return false
	if von != t and not world.bau.edges.is_empty() and world.bau.blocks(von, t) != null and not _tuer(von, t):
		return false
	return true


## Partner dürfen mit durch Türen und Tore
func _tuer(von: Vector2i, t: Vector2i) -> bool:
	if not _darf_tuer:
		return false
	var w = world.bau.blocks(von, t)
	return w != null and preload("res://scripts/bau/teile.gd").get_teil(w["k"]).get("bau", "") in ["tuer", "tor"]

var _darf_tuer := false


## einen Schritt in Richtung ziel; Rückgabe: angekommen?
func _gehen(a: Dictionary, ziel: Vector2, tempo: float, dt: float, halt := 0.35, dreh := 5.0) -> bool:
	var pos: Vector2 = a["pos"]
	var hin := ziel - pos
	var d := hin.length()
	if d < halt:
		a["v"] = move_toward(a["v"], 0.0, dt * 9.0)
		return true
	var w := hin.angle()
	var t0 := Vector2i(pos.floor())
	if not a["flug"]:
		# Hindernisse umgehen: den ersten freien Winkel nehmen, dabei eine Weile auf einer Seite bleiben
		var s: float = a.get("seite", 1.0)
		var gut := false
		for q in [0.0, 0.5 * s, 1.0 * s, 1.5 * s, -0.6 * s, -1.2 * s, 2.1 * s, -1.8 * s, 2.8 * s]:
			var v := Vector2.from_angle(w + q)
			if _frei(a["art"], t0, Vector2i((pos + v * 0.65).floor())) and _frei(a["art"], t0, Vector2i((pos + v * 1.2).floor())):
				if signf(q) != 0.0 and signf(q) != s:
					a["seite"] = -s
				w += q
				gut = true
				break
		if not gut:
			a["v"] = 0.0
			a["fest"] = float(a.get("fest", 0.0)) + dt
			return false
	var df := angle_difference(a["face"], w)
	a["face"] = fposmod(float(a["face"]) + clampf(df, -dreh * dt, dreh * dt), TAU)
	var soll := tempo * clampf(1.15 - absf(df) * 0.55, 0.15, 1.0) * clampf(d / 0.8, 0.35, 1.0)
	a["v"] = move_toward(float(a["v"]), soll, dt * (6.0 + tempo * 2.0))
	var np := pos + Vector2.from_angle(a["face"]) * float(a["v"]) * dt
	if a["flug"] or _frei(a["art"], t0, Vector2i(np.floor())):
		if np.distance_to(pos) > dt * 0.2:
			a["fest"] = 0.0
		a["pos"] = np
	else:
		# Ecke gestreift: direkt in die freie Richtung schieben
		np = pos + Vector2.from_angle(w) * float(a["v"]) * dt
		if _frei(a["art"], t0, Vector2i(np.floor())):
			a["pos"] = np
		a["fest"] = float(a.get("fest", 0.0)) + dt
	return false


func _anhalten(a: Dictionary, dt: float) -> void:
	a["v"] = move_toward(float(a["v"]), 0.0, dt * 9.0)


func _drehen(a: Dictionary, zu: Vector2, dt: float, tempo := 4.0) -> void:
	var df := angle_difference(a["face"], (zu - a["pos"]).angle())
	if absf(df) > 0.35:
		a["face"] = fposmod(float(a["face"]) + clampf(df, -tempo * dt, tempo * dt), TAU)


# ======================================================================
# Wilde Tiere
# ======================================================================
func _wild_schritt(a: Dictionary, sp: Array, dt: float) -> bool:
	var d: Dictionary = ARTEN[a["art"]]
	var pos: Vector2 = a["pos"]
	var nah: Variant = null
	var nd := INF
	for q in sp:
		var e: float = q[1].distance_to(pos)
		if e < nd:
			nd = e
			nah = q
	if nd > 88.0:
		return false
	a["t"] = float(a["t"]) - dt
	if d.get("segelt", false):
		_segeln(a, dt)
		return true
	if d.get("schwarm", false):
		a["hoch"] = 0.55 + 0.25 * sin(world.time * 0.7 + a["id"])
		if a["ziel"] == null or _gehen(a, a["ziel"], d["tempo"], dt, 0.5, 1.5):
			a["ziel"] = a["heim"] + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(1.0, 7.0)
		return world.daylight() < 0.5 or a["bio"] == 4 or nd < 30.0
	var zu: float = a["zu"].get(nah[0], 0.0) if nah != null else 0.0
	var freund := zu >= VOLL
	# ---- Angst: wer angerannt kommt, verscheucht sie. Vertrauen und langsames Gehen helfen
	if nah != null and not freund:
		var hast: float = clampf((nah[2] - 2.6) / 2.5, 0.0, 1.0)
		# wer schon einmal gefüttert hat, darf sich normal bewegen
		var grenze: float = float(d["scheu"]) * clampf(1.0 - zu / 45.0, 0.0, 1.0) * (0.35 + 1.1 * hast)
		if world.heimat != null:
			grenze *= 1.0 - 0.85 * float(world.heimat.werte["leben"])      # sie kennen die Menschen
		if nd < grenze and hast > 0.05 and a["tun"] != "freude":
			var weg := (pos - nah[1] as Vector2).normalized().rotated(rng.randf_range(-0.5, 0.5))
			a["ziel"] = pos + weg * rng.randf_range(8.0, 13.0)
			a["eile"] = true
			a["tun"] = ""
			a["t"] = 3.5
			if d.get("vogel", false):
				a["flug"] = true
			a["zu"][nah[0]] = maxf(0.0, zu - dt * 8.0)
		elif nd < 6.5 and nah[2] < 2.8 and zu < 40.0:
			a["zu"][nah[0]] = zu + dt * 3.0           # sie gewöhnen sich an dich
	if a["eile"]:
		if _gehen(a, a["ziel"], d["flucht"], dt, 0.8, 7.0) or a["t"] <= 0.0 or float(a.get("fest", 0.0)) > 1.0:
			a["eile"] = false
			a["ziel"] = null
			a["t"] = rng.randf_range(1.5, 3.0)
			a["fest"] = 0.0
		_hoehe(a, dt)
		return true
	_hoehe(a, dt)
	# ---- Neugier: wer still dasteht, bekommt Besuch
	if nah != null and nd < 9.0 and nah[2] < 2.8 and (zu > 18.0 or freund) and a["tun"] != "freude":
		# ganz herankommen: Das Tier muss in Reichweite der Hand stehen bleiben, sonst lässt es sich nicht füttern
		var abst := reichweite(a["art"]) - (1.1 if freund or zu > 30.0 else 0.8)
		a["tun"] = ""
		if a["flug"] and nd < 5.0 and _frei(a["art"], Vector2i(pos.floor()), Vector2i(pos.floor())) and not Data.deco_fest(world.deco_at(Vector2i(pos.floor()))):
			a["flug"] = false                 # Vögel landen neben dir, in der Luft kann man sie nicht füttern
		a["umweg_t"] = float(a.get("umweg_t", 0.0)) - dt
		if nd > abst + 0.45:
			a["kommt"] = true
		if a["umweg_t"] > 0.0:
			_gehen(a, a["umweg"], float(d["tempo"]) * 1.8, dt, 0.4, 5.0)
		elif a.get("kommt", false):
			if _gehen(a, nah[1], float(d["tempo"]) * 1.5, dt, abst, 4.0):
				a["kommt"] = false
			elif float(a.get("fest", 0.0)) > 0.8:
				# Baum, Fels oder Maschine im Weg: seitlich ausweichen und neu ansetzen
				a["fest"] = 0.0
				a["seite"] = -float(a.get("seite", 1.0))
				a["umweg_t"] = 1.8
				a["umweg"] = _ausweg(a, nah[1])
		else:
			_anhalten(a, dt)
			_drehen(a, nah[1], dt)
		a["heim"] = a["pos"]
		return true
	# ---- Alltag
	if a["tun"] == "freude" and a["t"] > 0.0:
		_anhalten(a, dt)
		return true
	if a["ziel"] != null:
		if _gehen(a, a["ziel"], d["tempo"], dt, 0.4, 2.2 if d.get("traege", false) else 4.5) or a["t"] < -9.0 or float(a.get("fest", 0.0)) > 1.2:
			a["ziel"] = null
			a["fest"] = 0.0
			a["t"] = rng.randf_range(1.0, 3.0)
			a["flug"] = false
	else:
		_anhalten(a, dt)
		if a["t"] <= 0.0:
			var fu: Variant = world.heimat.futter_bei(pos) if world.heimat != null and not world.heimat.futter.is_empty() else null
			if fu != null and rng.randf() < 0.6:
				# zur Futterstelle ziehen und dort fressen
				if pos.distance_to(fu) < 4.6 and not d.get("schwebt", false):
					a["tun"] = "fressen"
					a["t"] = rng.randf_range(5.0, 12.0)
				else:
					a["heim"] = (fu as Vector2) + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(2.3, 4.2)
					a["tun"] = ""
					a["ziel"] = a["heim"]
					a["t"] = 26.0
				return true
			var r := rng.randf()
			if world.daylight() < 0.22 and not a["bio"] in [4] and r < 0.75:
				a["tun"] = "schlaf"
				a["t"] = rng.randf_range(12.0, 30.0)
			elif r < 0.42 and not d.get("schwebt", false):
				a["tun"] = "fressen"
				a["t"] = rng.randf_range(3.0, 7.0)
			elif r < 0.88:
				a["tun"] = ""
				a["ziel"] = a["heim"] + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(2.0, 9.0)
				a["flug"] = d.get("vogel", false) and rng.randf() < 0.45
				a["t"] = 0.0
			else:
				a["tun"] = ""
				a["t"] = rng.randf_range(1.5, 4.0)
	return true


## So nah muss man an ein Tier heran, um es zu füttern oder zu streicheln (Kacheln bis zur Körpermitte)
static func reichweite(art: String) -> float:
	return NAH + maxf(0.0, float(ARTEN[art]["r"]) - 0.4)


## freie Stelle in der Nähe, von der aus es weitergeht; möglichst eine, die näher am Ziel liegt
func _ausweg(a: Dictionary, hin: Vector2) -> Vector2:
	var pos: Vector2 = a["pos"]
	var t0 := Vector2i(pos.floor())
	var best := pos
	var bw := INF
	for r in [1.4, 2.4, 3.4]:
		for i in 12:
			var z: Vector2 = pos + Vector2.from_angle(i * TAU / 12.0) * r
			var t := Vector2i(z.floor())
			if not _frei(a["art"], t, t) or not _frei(a["art"], t0, t) or not _frei(a["art"], t0, Vector2i((pos + (z - pos) * 0.5).floor())):
				continue
			var w: float = z.distance_to(hin) + rng.randf() * 2.5
			if w < bw:
				bw = w
				best = z
	return best


func _hoehe(a: Dictionary, dt: float) -> void:
	if ARTEN[a["art"]].get("vogel", false):
		a["hoch"] = move_toward(float(a["hoch"]), (3.4 if not a.has("p") else 2.4) if a["flug"] else 0.0, dt * 3.2)


func _segeln(a: Dictionary, dt: float) -> void:
	a["flug"] = true
	if a["ziel"] == null or a["pos"].distance_to(a["ziel"]) < 4.0 or a["t"] < -25.0:
		a["ziel"] = a["heim"] + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(10.0, 32.0)
		a["t"] = 0.0
	_gehen(a, a["ziel"], ARTEN[a["art"]]["tempo"], dt, 0.5, 0.7)


# ======================================================================
# Partner
# ======================================================================
## fehlende Partner neben ihre Spieler stellen
func _partner_stellen(sp: Array) -> void:
	for q in sp:
		if partner.has(q[0]) and partner_tier(q[0]) == null:
			var p: Dictionary = partner[q[0]]
			var a := neu(p["art"], int(p.get("bio", 0)), _platz(q[1], p["art"]) if p["modus"] == "folgen" else Vector2(p["x"], p["y"]))
			a["wer"] = q[0]
			a["p"] = p
			a["max"] = hp_max(p["art"], stufe(p["xp"]))
			a["hp"] = minf(float(p["hp"]), a["max"])


## freie Stelle nahe einem Punkt
func _platz(o: Vector2, art: String) -> Vector2:
	for r in [1.6, 2.4, 3.2, 1.0]:
		for i in 8:
			var z: Vector2 = o + Vector2.from_angle(i * TAU / 8.0 + 2.2) * r
			var t := Vector2i(z.floor())
			if _frei(art, t, t) and not Data.deco_fest(world.deco_at(t)) and world.building_at(t) == null and world.bau.blocks(Vector2i(o.floor()), t) == null:
				return z
	return o


func _partner_schritt(a: Dictionary, sp: Array, dt: float) -> bool:
	var p: Dictionary = a["p"]
	var d: Dictionary = ARTEN[a["art"]]
	var ich: Variant = null
	for q in sp:
		if q[0] == a["wer"]:
			ich = q
	if ich == null or partner.get(a["wer"]) != p:
		return false
	_darf_tuer = true
	var ok := _partner_tut(a, p, d, ich, dt)
	_darf_tuer = false
	p["x"] = a["pos"].x
	p["y"] = a["pos"].y
	p["hp"] = a["hp"]
	return ok


func _partner_tut(a: Dictionary, p: Dictionary, d: Dictionary, ich: Array, dt: float) -> bool:
	var st := stufe(p["xp"])
	var wo: Vector2 = ich[1]
	var pos: Vector2 = a["pos"]
	var nd := pos.distance_to(wo)
	a["max"] = hp_max(a["art"], st)
	a["cd"] = maxf(0.0, float(a["cd"]) - dt)
	a["ruhe"] = float(a.get("ruhe", 9.0)) + dt
	p["xp"] = minf(float(p["xp"]) + dt * 0.05, 760.0)
	_hoehe(a, dt)
	# ---- außer Gefecht: erholt sich von selbst
	if float(p.get("aus", 0.0)) > 0.0:
		p["aus"] = float(p["aus"]) - dt
		a["tun"] = "aus"
		a["flug"] = false
		_anhalten(a, dt)
		if p["aus"] <= 0.0 or nd > 45.0:
			p["aus"] = 0.0
			a["hp"] = a["max"] * 0.5
			a["tun"] = ""
			_ruf(a["wer"], "%s ist wieder auf den Beinen" % p["name"], true)
		return true
	if a["ruhe"] > 5.0 and a["hp"] < a["max"]:
		a["hp"] = minf(a["max"], a["hp"] + dt * (4.0 + st))
	# ---- Fähigkeiten im Hintergrund
	if a["art"] == "sporenling" and nd < 8.0:
		a["heil"] = float(a.get("heil", 0.0)) + dt
		if a["heil"] > 1.0:
			a["heil"] = 0.0
			Net.heile(ich[3], 2.0 + 0.6 * st)
	if a["art"] == "frostschwinge":
		_ausschau(a, p, wo, dt)
	# ---- Kampf
	var mitte := wo if p["modus"] == "folgen" else Vector2(p.get("wx", pos.x), p.get("wy", pos.y))
	var feind := _feind(mitte, pos, 10.0 if p["modus"] == "folgen" else (15.0 if p["modus"] == "wachen" else 7.0), nd, a.get("meide", {}))
	if not feind.is_empty() and not _unerreichbar(a, feind, dt):
		_kampf(a, p, d, st, feind, dt)
		return true
	a["feind"] = -1
	if a["tun"] == "angriff":
		a["tun"] = ""
	if a["tun"] == "freude":
		a["t"] = float(a["t"]) - dt
		_anhalten(a, dt)
		if a["t"] <= 0.0:
			a["tun"] = ""
		return true
	# ---- Ort halten
	if p["modus"] != "folgen":
		if pos.distance_to(mitte) > 1.2:
			a["flug"] = d.get("vogel", false) and pos.distance_to(mitte) > 6.0
			a["tun"] = ""
			_gehen(a, mitte, float(d["tempo"]) * 2.5, dt)
		else:
			a["flug"] = false
			_anhalten(a, dt)
			a["still"] = float(a.get("still", 0.0)) + dt
			a["tun"] = "schlaf" if p["modus"] == "warten" and a["still"] > 25.0 else ""
		return true
	# ---- Rohstoffe suchen (Rako)
	if a["art"] == "rako" and _graben(a, p, st, wo, nd, dt):
		return true
	# ---- folgen
	# kommt er nicht näher (Wand, Klippe, Wasser), taucht er neben dem Spieler auf
	var fort := clampf((float(a.get("nd", nd)) - nd) / maxf(dt, 0.001), -12.0, 12.0)
	a["nd"] = nd
	a["fort"] = lerpf(float(a.get("fort", 1.0)), fort, minf(1.0, dt * 1.6))
	if nd < 3.6 or a["fort"] > 0.35:
		a["dauer"] = 0.0
	else:
		a["dauer"] = float(a.get("dauer", 0.0)) + dt
	if nd > 26.0 or (nd > 3.6 and float(a["dauer"]) > 2.5 and ich[2] < 1.0) or float(a["dauer"]) > 6.0:
		a["pos"] = _platz(wo, a["art"])
		a["fest"] = 0.0
		a["v"] = 0.0
		a["dauer"] = 0.0
		a["fort"] = 1.0
		return true
	var lauf: float = ich[2]
	if d.get("vogel", false):
		if lauf > 2.0 or nd > 7.0:
			a["still"] = 0.0
			a["flug"] = true
		else:
			a["still"] = float(a.get("still", 0.0)) + dt
		if a["flug"]:
			if a["still"] > 3.0 and _gehen(a, _platz(wo, a["art"]), 3.0, dt, 0.5, 5.0):
				a["flug"] = false
			elif a["still"] <= 3.0:
				var w: float = world.time * 1.1 + float(a["id"])
				_gehen(a, wo + Vector2.from_angle(w) * 3.4, maxf(4.2, lauf * 1.35), dt, 0.1, 4.5)
			return true
	var abst := 1.9 + float(d["r"])
	if nd > abst + (0.9 if a["v"] < 0.1 else 0.0):
		a["still"] = 0.0
		a["tun"] = ""
		_gehen(a, wo, clampf((nd - abst) * 2.2 + 0.6, float(d["tempo"]), maxf(float(d["flucht"]), lauf * 1.3)), dt, abst, 7.0)
	else:
		_anhalten(a, dt)
		a["fest"] = 0.0
		a["still"] = float(a.get("still", 0.0)) + dt
		if lauf < 0.3 and a["still"] > 2.0 and a["still"] < 40.0:
			_drehen(a, wo, dt, 2.0)
		a["tun"] = "schlaf" if a["still"] > 45.0 else ""
	return true


## nächstes Alien im Revier
func _feind(mitte: Vector2, pos: Vector2, r: float, vom_spieler: float, meide := {}) -> Dictionary:
	var best := {}
	var bd := INF
	if vom_spieler > 24.0:
		return best
	for cr in world.hz.creatures:
		var c: Vector2 = cr["pos"] / T
		if c.distance_to(mitte) > r or float(meide.get(int(cr["id"]), 0.0)) > world.time:
			continue
		var d := c.distance_to(pos)
		if d < bd:
			bd = d
			best = cr
	return best


## Kommt der Partner an ein Alien nicht heran (Mauer, Wasser, Felsen), lässt er es eine Weile links liegen,
## statt davor stehen zu bleiben
const REICHT := {"rako": 1.6, "dornruecken": 1.9, "glutmolch": 6.7, "sporenling": 2.6}
func _unerreichbar(a: Dictionary, cr: Dictionary, dt: float) -> bool:
	var id := int(cr["id"])
	var nd: float = a["pos"].distance_to(cr["pos"] / T)
	if int(a.get("feind", -1)) != id or nd < float(a.get("nah_d", INF)) - 0.25 or nd <= float(REICHT.get(a["art"], 99.0)):
		a["nah_d"] = nd
		a["nah_t"] = 0.0
		return false
	a["nah_t"] = float(a.get("nah_t", 0.0)) + dt
	if a["nah_t"] < 3.0:
		return false
	if not a.has("meide"):
		a["meide"] = {}
	a["meide"][id] = world.time + 12.0
	a["feind"] = -1
	return true


func _kampf(a: Dictionary, p: Dictionary, d: Dictionary, st: int, cr: Dictionary, dt: float) -> void:
	var c: Vector2 = cr["pos"] / T
	var nd: float = a["pos"].distance_to(c)
	var dmg := float(d["dmg"]) * (1.0 + 0.14 * (st - 1))
	a["still"] = 0.0
	a["ruhe"] = minf(a["ruhe"], 2.0)
	a["tun"] = ""
	a["feind"] = int(cr["id"])
	match str(a["art"]):
		"rako", "dornruecken":
			var dick: bool = a["art"] == "dornruecken"
			if dick:
				# zieht alles in der Nähe auf sich
				for q in world.hz.creatures:
					if (q["pos"] / T).distance_to(a["pos"]) < 8.0:
						q["lock"] = a["id"]
			if nd > 0.75 + float(d["r"]):
				_gehen(a, c, float(d["flucht"]) * (1.25 if dick else 1.1), dt, 0.6 + float(d["r"]), 9.0)
			else:
				_anhalten(a, dt)
				_drehen(a, c, dt, 9.0)
				a["tun"] = "angriff"
				if a["cd"] <= 0.0:
					a["cd"] = d["rate"]
					cr["halt"] = 0.35 if dick else 1.1
					_treffen(a, p, cr, dmg, "tier_biss")
		"frostschwinge":
			a["flug"] = true
			if a["cd"] > 0.7:
				# neuen Anlauf nehmen
				_gehen(a, c + Vector2.from_angle(world.time * 1.4 + a["id"]) * 4.2, 6.0, dt, 0.1, 5.0)
			else:
				a["tun"] = "angriff"
				a["hoch"] = move_toward(a["hoch"], 0.35, dt * 9.0)
				_gehen(a, c, 9.0, dt, 0.1, 10.0)
				if nd < 0.9 and a["cd"] <= 0.0:
					a["cd"] = d["rate"]
					cr["lahm"] = 4.0
					_treffen(a, p, cr, dmg, "tier_frost")
				elif a["cd"] <= 0.0 and nd < 1.4:
					a["cd"] = 0.05
		"glutmolch":
			if nd > 6.5:
				_gehen(a, c, float(d["flucht"]), dt, 6.0, 7.0)
			else:
				if nd < 2.6:
					_gehen(a, a["pos"] * 2.0 - c, float(d["tempo"]) * 2.4, dt, 0.1, 7.0)
				else:
					_anhalten(a, dt)
					_drehen(a, c, dt, 8.0)
				if a["cd"] <= 0.0:
					a["cd"] = d["rate"]
					cr["brand"] = 3.0
					cr["brand_d"] = 3.0 + st
					Net.server_event("tier_fx", ["tier_glut", a["pos"].x, a["pos"].y, c.x, c.y])
					_treffen(a, p, cr, dmg, "")
				if a["cd"] > float(d["rate"]) - 0.4:
					a["tun"] = "angriff"
		"sporenling":
			if nd > 2.4:
				_gehen(a, c, float(d["flucht"]) * 1.2, dt, 2.0, 7.0)
			else:
				_anhalten(a, dt)
				if a["cd"] <= 0.0:
					a["cd"] = d["rate"]
					Net.server_event("tier_fx", ["tier_sporen", a["pos"].x, a["pos"].y, 3.4, 0.0])
					for q in world.hz.creatures.duplicate():
						if (q["pos"] / T).distance_to(a["pos"]) < 3.4:
							q["halt"] = 2.6 + 0.2 * st
							_treffen(a, p, q, dmg, "")
				if a["cd"] > float(d["rate"]) - 0.8:
					a["tun"] = "angriff"


func _treffen(_a: Dictionary, p: Dictionary, cr: Dictionary, dmg: float, fx: String) -> void:
	if fx != "":
		Net.server_event("tier_fx", [fx, cr["pos"].x / T, cr["pos"].y / T, 0.0, 0.0])
	var tot: bool = float(cr["hp"]) <= dmg
	world.hz.damage_enemy({"kind": "creature", "id": int(cr["id"])}, dmg)
	if tot:
		p["xp"] = minf(float(p["xp"]) + (14.0 if cr["kind"] == "brute" else 5.0), 760.0)


## Partner, die ein Alien angreifen kann: [negative Tiernummer, Ort in Pixeln]
func ziele() -> Array:
	var out := []
	for a in liste:
		if a.has("p") and float(a["p"].get("aus", 0.0)) <= 0.0 and a["hoch"] < 1.2:
			out.append([-int(a["id"]), a["pos"] * T])
	return out


func getroffen(id: int, dmg: float, cr: Dictionary) -> void:
	var a: Variant = nach_id(id)
	if a == null or not a.has("p"):
		return
	a["hp"] = float(a["hp"]) - dmg * (0.55 if a["art"] == "dornruecken" else 1.0)
	a["ruhe"] = 0.0
	Net.server_event("tier_fx", ["tier_aua", a["pos"].x, a["pos"].y, float(a["id"]), 0.0])
	if a["art"] == "dornruecken":
		_treffen(a, a["p"], cr, 9.0 + 3.0 * stufe(a["p"]["xp"]), "")
	if a["hp"] <= 0.0:
		a["hp"] = 1.0
		a["p"]["aus"] = 40.0
		_ruf(a["wer"], "%s ist erschöpft und muss sich ausruhen. Lieblingsfutter hilft sofort." % a["p"]["name"], false)


## Schaden am Spieler mildern, wenn ein Dornrücken bei ihm steht
func schutz(wer: String, wo: Vector2) -> float:
	var a: Variant = partner_tier(wer)
	return 0.67 if a != null and a["art"] == "dornruecken" and float(a["p"].get("aus", 0.0)) <= 0.0 and a["pos"].distance_to(wo) < 6.0 else 1.0


## Frostschwinge: mehr Karte aufdecken und früh warnen
func _ausschau(a: Dictionary, p: Dictionary, wo: Vector2, dt: float) -> void:
	a["warn"] = float(a.get("warn", 4.0)) - dt
	if a["warn"] > 0.0:
		return
	a["warn"] = 3.0
	var n := 0
	var m := Vector2.ZERO
	for cr in world.hz.creatures:
		var c: Vector2 = cr["pos"] / T
		if c.distance_to(wo) < 42.0 and c.distance_to(wo) > 11.0:
			n += 1
			m += c
	if n > 0:
		m /= n
		a["warn"] = 22.0
		var ri: String = ["Osten", "Südosten", "Süden", "Südwesten", "Westen", "Nordwesten", "Norden", "Nordosten"][int(roundf(fposmod((m - wo).angle(), TAU) / (TAU / 8.0))) % 8]
		Net.server_event("tier_ruf", [a["wer"], "%s warnt: %s im %s, %d m" % [p["name"], "Alien" if n == 1 else "%d Aliens" % n, ri, int(m.distance_to(wo) * 2.0)], 2, m.x, m.y])


## Rako: läuft los, gräbt und bringt etwas mit. Rückgabe: ist beschäftigt
func _graben(a: Dictionary, p: Dictionary, st: int, wo: Vector2, nd: float, dt: float) -> bool:
	var g: String = a.get("grab", "")
	if g == "":
		a["grab_t"] = float(a.get("grab_t", rng.randf_range(70.0, 140.0))) - dt
		if a["grab_t"] > 0.0 or nd > 7.0 or world.in_hoehle(wo):
			return false
		var z := wo + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(5.0, 8.5)
		var t := Vector2i(z.floor())
		if not _frei("rako", t, t) or world.building_at(t) != null or world.bau.belegt(t) or world.is_frozen(t):
			a["grab_t"] = 3.0
			return false
		a["grab"] = "hin"
		a["grab_z"] = z
		a["grab_t"] = 9.0
		return true
	a["grab_t"] = float(a["grab_t"]) - dt
	if nd > 18.0 or a["grab_t"] < -6.0:
		a["grab"] = ""
		a["grab_t"] = 60.0
		return false
	if g == "hin":
		a["tun"] = ""
		if _gehen(a, a["grab_z"], 3.6, dt, 0.4, 7.0) or a["grab_t"] < 0.0:
			a["grab"] = "graben"
			a["grab_t"] = 2.6
		return true
	if g == "graben":
		_anhalten(a, dt)
		a["tun"] = "fressen"
		if a["grab_t"] <= 0.0:
			var bio: int = world.biome_at(Vector2i(a["pos"].floor()))
			var fl: Array = FUNDE[bio]
			a["fund"] = [fl[rng.randi() % fl.size()], rng.randi_range(4, 8) + st * 2]
			a["grab"] = "her"
			a["grab_t"] = 9.0
			a["tun"] = ""
			Net.server_event("tier_fx", ["tier_erde", a["pos"].x, a["pos"].y, 0.0, 0.0])
		return true
	if _gehen(a, wo, 4.6, dt, 1.7, 8.0) or a["grab_t"] < 0.0:
		var f: Array = a["fund"]
		Net.server_event("tier_fund", [a["wer"], f[0], f[1], p["name"]])
		p["xp"] = minf(float(p["xp"]) + 3.0, 760.0)
		a["grab"] = ""
		a["grab_t"] = rng.randf_range(150.0, 260.0) * (1.0 - 0.08 * st)
		a["tun"] = "freude"
		a["t"] = 1.6
	return true


func _ruf(wer: String, text: String, gut: bool) -> void:
	Net.server_event("tier_ruf", [wer, text, 1 if gut else 0, 0.0, 0.0])


# ======================================================================
# Aktionen der Spieler (laufen bei allen)
# ======================================================================
## Füttern oder streicheln (item leer). Rückgabe wie Actions.exec
func versorgen(id: int, wer: String, item: String) -> Dictionary:
	var a: Variant = nach_id(id)
	if a == null:
		return {"inv": {item: 1}} if item != "" else {}
	var d: Dictionary = ARTEN[a["art"]]
	if item != "" and item != futter(a["art"], a["bio"]):
		return {"inv": {item: 1}}
	a["tun"] = "freude"
	a["t"] = 1.8
	a["ziel"] = null
	a["eile"] = false
	if a.has("p"):
		var p: Dictionary = a["p"]
		if item != "":
			p["aus"] = 0.0
			a["hp"] = minf(a["max"], maxf(float(a["hp"]), 0.0) + a["max"] * 0.5)
			p["xp"] = minf(float(p["xp"]) + 6.0, 760.0)
		return {"n": 1}
	var zu: float = a["zu"].get(wer, 0.0)
	if item == "":
		if world.time - float(a.get("gestreichelt", -99.0)) > 4.0:
			zu = maxf(zu, minf(60.0, zu + 7.0))
		a["gestreichelt"] = world.time
	else:
		zu += HAPPEN
	a["zu"][wer] = minf(zu, VOLL)
	var out := {"n": 1, "zu": a["zu"][wer], "art": a["art"], "id": id}
	if zu >= VOLL and not d.get("partner", false) and not a.get("dank", false):
		# kleine Freunde bedanken sich
		a["dank"] = true
		var fl: Array = FUNDE[a["bio"]]
		out["inv"] = {fl[a["id"] % fl.size()]: 6}
	return out


## Tier wird Partner; der bisherige Partner kehrt in die Wildnis zurück
func annehmen(id: int, wer: String, name: String, art: String, bio: int) -> void:
	loslassen(wer)
	if not ARTEN.has(art) or not ARTEN[art].get("partner", false):
		return
	partner[wer] = {"art": art, "bio": bio, "name": name.strip_edges().left(18), "hp": float(ARTEN[art]["hp"]), "xp": 0.0, "modus": "folgen", "x": 0.0, "y": 0.0, "aus": 0.0}
	if partner[wer]["name"] == "":
		partner[wer]["name"] = ARTEN[art]["name"]
	var a: Variant = nach_id(id)
	if a != null and not a.has("p"):
		a["wer"] = wer
		a["p"] = partner[wer]
		a["tun"] = "freude"
		a["t"] = 2.5
		a["ziel"] = null
		a["eile"] = false


func loslassen(wer: String) -> void:
	var a: Variant = partner_tier(wer)
	partner.erase(wer)
	if a != null:
		a.erase("p")
		a.erase("wer")
		a["heim"] = a["pos"]
		a["ziel"] = null
		a["tun"] = ""
		a["t"] = 2.0
		a["flug"] = false
		a["zu"] = {wer: VOLL}


func befehl(wer: String, modus: String) -> void:
	if not partner.has(wer) or not MODI.has(modus):
		return
	var p: Dictionary = partner[wer]
	p["modus"] = modus
	var a: Variant = partner_tier(wer)
	if a != null:
		p["wx"] = a["pos"].x
		p["wy"] = a["pos"].y
		a["still"] = 0.0
		a["tun"] = ""
		a["grab"] = ""


func taufen(wer: String, name: String) -> void:
	name = name.strip_edges().left(18)
	if partner.has(wer) and name != "":
		partner[wer]["name"] = name


# ======================================================================
# Netz und Spielstand
# ======================================================================
func packen(p: Vector2, weit := 75.0) -> Array:
	var out := []
	var arten := ARTEN.keys()
	for a in liste:
		if a["pos"].distance_to(p) > weit:
			continue
		var fl := (1 if a["flug"] else 0) + (2 if a.has("p") else 0)
		out.append([a["id"], arten.find(a["art"]), a["bio"], a["pos"], snappedf(a["face"], 0.01), snappedf(a["v"], 0.05), snappedf(a["hoch"], 0.05), TUN.find(a["tun"]), fl, snappedf(float(a["hp"]) / float(a["max"]), 0.01),
			a["wer"] if a.has("p") else a["zu"], snappedf(a["p"]["xp"], 1.0) if a.has("p") else 0])
	return out


func entpacken(l: Array) -> void:
	var alt := {}
	for a in liste:
		alt[int(a["id"])] = a
	var arten := ARTEN.keys()
	var neue := []
	for e in l:
		var a: Dictionary = alt.get(int(e[0]), {"id": int(e[0]), "zu": {}, "cd": 0.0, "t": 0.0, "ziel": null, "eile": false, "heim": e[3]})
		a["art"] = arten[int(e[1])]
		a["bio"] = int(e[2])
		a["pos"] = e[3]
		a["face"] = e[4]
		a["v"] = e[5]
		a["hoch"] = e[6]
		a["tun"] = TUN[int(e[7])]
		a["flug"] = int(e[8]) & 1 == 1
		if int(e[8]) & 2 and partner.has(e[10]):
			a["wer"] = e[10]
			a["p"] = partner[e[10]]
			a["p"]["xp"] = float(e[11])
			a["max"] = hp_max(a["art"], stufe(a["p"]["xp"]))
			a["hp"] = float(e[9]) * a["max"]
			a["p"]["hp"] = a["hp"]
			a["p"]["aus"] = 1.0 if a["tun"] == "aus" else 0.0
		else:
			a.erase("p")
			a.erase("wer")
			a["zu"] = e[10] if e[10] is Dictionary else {}
			a["max"] = float(ARTEN[a["art"]]["hp"])
			a["hp"] = float(e[9]) * a["max"]
		neue.append(a)
	liste = neue


func to_dict() -> Dictionary:
	var out := {}
	for k in partner:
		var p: Dictionary = partner[k].duplicate()
		for q in ["hp", "xp", "x", "y", "aus", "wx", "wy"]:
			if p.has(q):
				p[q] = snappedf(float(p[q]), 0.1)
		out[k] = p
	return out


func from_dict(d: Dictionary) -> void:
	clear()
	for k in d:
		var p: Dictionary = d[k]
		if ARTEN.has(str(p.get("art", ""))):
			partner[str(k)] = {"art": str(p["art"]), "bio": int(p.get("bio", 0)), "name": str(p.get("name", "")), "hp": float(p.get("hp", 100)), "xp": float(p.get("xp", 0)), "modus": str(p.get("modus", "folgen")), "x": float(p.get("x", 0)), "y": float(p.get("y", 0)),
				"aus": float(p.get("aus", 0)), "wx": float(p.get("wx", p.get("x", 0))), "wy": float(p.get("wy", p.get("y", 0)))}

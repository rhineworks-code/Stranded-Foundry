extends RefCounted
## Gefahren & Entdeckungen: Wrackteile der AURORA, Smog, Alien-Nester, Kreaturen und Wetter.
## Der Server (bzw. das Einzelspiel) simuliert Kreaturen und löst Wetter-Ereignisse aus;
## Clients bekommen Kreaturen per Net-Abgleich und Ereignisse als gespiegelte Aktionen.

const T := 32
const REGION := 32

var world = null

# ---------------- Wrackteile ----------------
var wrecks := {}          # Vector2i (oben links, 2×2) -> {"k": Art}
var wrecks_opened := {}   # "x,y" -> true
var tile_owner := {}      # Kachel -> ["wreck"/"nest", Schlüssel]

# ---------------- Smog & Nester ----------------
var pollution := {}         # Chunk -> Smog
var _nest_saved := {}       # Nester aus dem Spielstand, deren Chunk noch nicht wieder erzeugt ist
var krater := {}             # Einschlagfelder: Mitte -> {"art": Rohstoff, "f": {Kachel: Rohstoff darunter}, "z": Restzeit}
var _krater_an := {}         # Kachel -> Mitte
var _krater_ch := {}         # Chunk -> {Kachel: true}
var _krater_t := 0.0
var nests := {}           # Vector2i (oben links, 3×3) -> {"hp", "anger"}
var nests_dead := {}      # "x,y" -> true
var evolution := 0.0
var _pol_t := 0.0

# ---------------- Kreaturen ----------------
var creatures: Array = []   # {id, kind, pos: Vector2 (px), hp, max, target: Vector2i, cd, face, home: Vector2i, life}
var _next_id := 1

# ---------------- Wetter ----------------
var weather := "clear"      # clear, sandstorm, storm, meteors
var weather_t := 0.0        # verbleibende Dauer
var weather_k := 0.0        # Stärke 0..1 (für weiches Ein-/Ausblenden)
var _next_weather := 420.0
var _event_t := 0.0

signal player_hit(peer: int, dmg: float)
signal fx(kind: String, pos: Vector2, extra)

const WEATHER_NAMES := {"clear": "Klar", "sandstorm": "Sandsturm", "storm": "Gewitter", "rain": "Regen", "meteors": "Meteoritenschauer"}

const Logbuch := preload("res://scripts/logbuch.gd")
const LOOT := [
	{"iron_plate": 40, "copper_plate": 30},
	{"circuit": 15, "iron_gear": 20},
	{"steel_plate": 15, "pipe": 20},
	{"coal": 50, "stone_brick": 30},
	{"battery": 5, "copper_cable": 40},
	{"ammo": 40, "wall": 10},
]

const CREATURE := {
	"crawler": {"hp": 40.0, "speed": 2.3, "dmg": 8.0, "rate": 1.0, "size": 0.55},
	"brute": {"hp": 220.0, "speed": 1.5, "dmg": 30.0, "rate": 1.3, "size": 1.0},
	# Speier: bleibt auf Abstand und spuckt Säure; Schwirrer: fliegt über Mauern und Wasser; Titan: selten, riesig
	"spitter": {"hp": 70.0, "speed": 1.8, "dmg": 16.0, "rate": 2.4, "size": 0.7, "weit": 7.0},
	"wasp": {"hp": 45.0, "speed": 4.0, "dmg": 9.0, "rate": 0.8, "size": 0.5, "fliegt": true},
	"titan": {"hp": 2600.0, "speed": 1.05, "dmg": 130.0, "rate": 2.2, "size": 2.2, "dick": 1.9},
}
const ARTEN := ["crawler", "brute", "spitter", "wasp", "titan"]
const SAEURE_V := 9.0            # Kacheln je Sekunde
const RAKETE_V := 20.0
var geschosse: Array = []        # unterwegs: Säure der Speier und Raketen (nur beim Server bzw. im Einzelspiel)

const EMISSION := {     # Smog je Sekunde bei Betrieb
	"burner_drill": 0.25, "furnace": 0.12, "generator": 0.6, "boiler": 0.6, "electric_drill": 0.15,
	"pumpjack": 0.12, "oil_refinery": 0.35, "chemical_plant": 0.2, "assembler": 0.04, "assembler_2": 0.05, "assembler_3": 0.06, "electric_drill_2": 0.12, "launch_pad": 1.5, "centrifuge": 0.05,
	"shredder": 0.02, "recycler": 0.10, "bale_press": 0.02, "fermenter": 0.03, "bio_plant": 0.08,
}


func setup() -> void:
	wrecks = {}
	wrecks_opened = {}
	tile_owner = {}
	nests = {}
	nests_dead = {}
	krater = {}
	_krater_an = {}
	_krater_ch = {}
	_nest_saved = {}
	pollution = {}
	hot = []
	evolution = 0.0
	creatures = []
	geschosse = []
	_next_id = 1
	weather = "clear"
	weather_t = 0.0
	weather_k = 0.0
	_next_weather = 420.0


func hostile() -> bool:
	return world.mode() != "peaceful"


func mode_mult() -> float:
	return 1.8 if world.mode() == "survival" else 1.0


static func key(p: Vector2i) -> String:
	return "%d,%d" % [p.x, p.y]


# ======================================================================
# Erzeugung (deterministisch aus dem Seed, beim Erzeugen eines Chunks)
# ======================================================================
func gen_chunk(c: Vector2i) -> void:
	var x0: int = c.x * world.CHUNK
	var y0: int = c.y * world.CHUNK
	var center: Vector2 = world.center()
	# Kandidaten: je 16er-Chunk höchstens ein Wrack und ein Nest
	var hw: int = world._hash(c.x + 500, c.y + 500, 301 + world.seed_value % 911)
	var p := Vector2i(x0 + 2 + hw % 11, y0 + 2 + (hw / 13) % 11)
	var d := Vector2(p).distance_to(center)
	if d > 28.0 and hw % 100 < 9:
		_try_feature("wreck", p, Vector2i(2, 2), {"k": hw % 1000})
	if hostile():
		var hn: int = world._hash(c.x + 700, c.y + 700, 411 + world.seed_value % 907)
		var pn := Vector2i(x0 + 2 + hn % 11, y0 + 2 + (hn / 17) % 11)
		var dn := Vector2(pn).distance_to(center)
		var min_d := 48.0 if world.mode() == "survival" else 62.0
		var chance := 14 if world.mode() == "survival" else 9
		chance += int(clampf((dn - min_d) / 40.0, 0.0, 3.0) * 4.0)
		if dn > min_d and hn % 100 < chance:
			# weiter draußen sind die Nester größer und zäher
			var lv: float = minf(world.far_level(Vector2(pn)), 12.0)
			var full := 300.0 * (1.0 + 0.3 * lv)
			_try_feature("nest", pn, Vector2i(3, 3), {"hp": full, "max": full, "lvl": lv, "anger": 0.0})
			var old = _nest_saved.get(pn)
			if old != null and nests.has(pn):
				nests[pn]["hp"] = minf(full, old[0])
				nests[pn]["anger"] = old[1]
				_nest_saved.erase(pn)


func _try_feature(kind: String, p: Vector2i, s: Vector2i, data: Dictionary) -> void:
	var k := key(p)
	if kind == "wreck" and wrecks_opened.has(k):
		return
	if kind == "nest" and nests_dead.has(k):
		return
	for y in range(p.y - 1, p.y + s.y + 1):
		for x in range(p.x - 1, p.x + s.x + 1):
			var t := Vector2i(x, y)
			if world.is_water(t) or world.raw_resource_type(t) != 0 or tile_owner.has(t) or world.relief[world.ixt(t)] != 0:
				return
	for y in range(p.y, p.y + s.y):
		for x in range(p.x, p.x + s.x):
			var t := Vector2i(x, y)
			if world.deco_at(t) != world.NO_DECO:
				world.deco[world.ixt(t)] = world.NO_DECO
				var ck: Vector2i = world.chunk_of(t)
				if world.deco_chunks.has(ck):
					world.deco_chunks[ck].erase(t)
			tile_owner[t] = [kind, p]
	if kind == "wreck":
		wrecks[p] = data
	else:
		nests[p] = data


## Wrackteil in der tiefsten Kammer einer Höhle
func cave_loot(p: Vector2i, k: int) -> void:
	if wrecks_opened.has(key(p)):
		return
	for y in 2:
		for x in 2:
			var t := p + Vector2i(x, y)
			if not world.is_cave(t) or tile_owner.has(t):
				return
	for y in 2:
		for x in 2:
			var t := p + Vector2i(x, y)
			var i: int = world.ixt(t)
			world.res_type[i] = 0
			world.res_amount[i] = 0
			tile_owner[t] = ["wreck", p]
	wrecks[p] = {"k": k * 3, "cave": true}


func start_scrap(p: Vector2i) -> void:
	if wrecks_opened.has(key(p)):
		return
	for y in 2:
		for x in 2:
			var t := p + Vector2i(x, y)
			if world.is_water(t) or tile_owner.has(t):
				return
	for y in 2:
		for x in 2:
			var t := p + Vector2i(x, y)
			var i: int = world.ixt(t)
			world.res_type[i] = 0
			world.res_amount[i] = 0
			world.deco[i] = world.NO_DECO
			tile_owner[t] = ["wreck", p]
	wrecks[p] = {"k": 1, "start": true}


func feature_at(t: Vector2i) -> Array:
	return tile_owner.get(t, [])


func blocked_text(t: Vector2i) -> String:
	var f := feature_at(t)
	if f.is_empty():
		return ""
	return "Wrackteil im Weg – anklicken zum Durchsuchen" if f[0] == "wreck" else "Alien-Nest im Weg"


func _free_tiles(p: Vector2i, s: Vector2i) -> void:
	for y in range(p.y, p.y + s.y):
		for x in range(p.x, p.x + s.x):
			tile_owner.erase(Vector2i(x, y))


# ======================================================================
# Wrackteile durchsuchen (Aktion "loot")
# ======================================================================
func loot(p: Vector2i) -> Dictionary:
	if not wrecks.has(p):
		return {}
	world.touch(p)
	var w: Dictionary = wrecks[p]
	wrecks.erase(p)
	wrecks_opened[key(p)] = true
	_free_tiles(p, Vector2i(2, 2))
	var h: int = int(w["k"])
	var inv: Dictionary = LOOT[h % LOOT.size()].duplicate()
	# jedes zweite Wrackteil enthält einen Datenkern, solange es noch Rezepte freizuschalten gibt
	if h % 2 == 1 or wrecks_opened.size() == 2:
		inv["data_core"] = 1
	var out := {"inv": inv}
	# Bauplan: eine noch nicht erforschte Technologie der Stufe 1–2
	if h % 3 == 0:
		var cand := []
		for id in Data.TECHS:
			if int(Data.TECHS[id]["tier"]) <= 2 and not world.researched.has(id) and world.tech_available(id):
				cand.append(id)
		cand.sort()
		if not cand.is_empty():
			var tid: String = cand[h % cand.size()]
			world._complete(tid)
			out["tech"] = tid
	var n: int = wrecks_opened.size()
	out["log"] = Logbuch.EINTRAEGE[n - 1][3] if n <= Logbuch.EINTRAEGE.size() else ""
	out["log_n"] = n
	return out


# ======================================================================
# Simulation
# ======================================================================
func simulate(dt: float, authority: bool) -> void:
	_pollution_step(dt, authority)
	_krater_takt(dt, authority)
	if authority:
		_weather_step(dt)
		_creature_step(dt)
	else:
		weather_k = move_toward(weather_k, 1.0 if weather != "clear" else 0.0, dt * 0.2)


func _pollution_step(dt: float, authority: bool) -> void:
	_pol_t += dt
	if _pol_t < 1.0:
		return
	var step := _pol_t
	_pol_t = 0.0
	for b in world.buildings:
		if b.working and EMISSION.has(b.type):
			var c: Vector2i = world.chunk_of(b.pos)
			pollution[c] = pollution.get(c, 0.0) + EMISSION[b.type] * step
		elif b.type == "air_works" and b.working:
			# Luftwerke saugen den Smog ringsum an
			for d in [Vector2i.ZERO] + Data.DIRS:
				var q: Vector2i = world.chunk_of(b.pos) + d
				if pollution.has(q):
					pollution[q] = maxf(0.0, float(pollution[q]) - 0.35 * step)
	# Ausbreitung & Abbau (nur Chunks mit Smog)
	var nxt := pollution.duplicate()
	for c: Vector2i in pollution:
		var v: float = pollution[c]
		if v < 0.01:
			if v < 0.0005:
				nxt.erase(c)
			continue
		var spread := v * 0.025 * step
		var n := 0
		for d in Data.DIRS:
			var q: Vector2i = c + d
			if world.state_of(q) == 0:
				continue
			nxt[q] = nxt.get(q, 0.0) + spread
			n += 1
		var trees: int = world.deco_chunks.get(c, []).size()
		var absorb := (0.012 + trees * 0.0009) * step
		nxt[c] = maxf(0.0, nxt.get(c, 0.0) - spread * n - absorb - v * 0.002 * step)
	pollution = nxt
	refresh_hot()
	# Nester erholen sich erst, wenn eine Weile niemand mehr auf sie schießt (auch bei Mitspielern, für die Anzeige)
	for p in nests:
		var ne: Dictionary = nests[p]
		if float(ne.get("ruhe", 0.0)) > 0.0:
			ne["ruhe"] = float(ne["ruhe"]) - step
		elif ne["hp"] < ne["max"]:
			ne["hp"] = minf(ne["max"], float(ne["hp"]) + step * 2.0)
	if not authority or not hostile():
		return
	# Evolution & Nester
	var total := smog()
	evolution = minf(1.0, evolution + (0.000012 + total * 0.0000004) * step * mode_mult())
	for p in nests:
		var nd: Dictionary = nests[p]
		var c: Vector2i = world.chunk_of(p)
		var pv: float = pollution.get(c, 0.0)
		if pv > 0.05:
			nd["anger"] = float(nd["anger"]) + pv * 0.6 * step * mode_mult() * (1.0 - _ruhe("leben"))
			pollution[c] = pv * 0.9
		if float(nd["anger"]) > 40.0:
			nd["anger"] = 0.0
			_spawn_group(p)


func smog() -> float:
	var total := 0.0
	for c in pollution:
		total += pollution[c]
	return total


## Smog zum Verschicken und Speichern: [Chunk x, Chunk y, ...] und Werte
func pack_smog() -> Array:
	var k := PackedInt32Array()
	var v := PackedFloat32Array()
	for c in pollution:
		if pollution[c] >= 0.001:
			k.append(c.x)
			k.append(c.y)
			v.append(pollution[c])
	return [k, v]


func unpack_smog(k: PackedInt32Array, v: PackedFloat32Array) -> void:
	pollution = {}
	for i in mini(v.size(), k.size() / 2):
		pollution[Vector2i(k[i * 2], k[i * 2 + 1])] = v[i]
	refresh_hot()


## Chunks mit sichtbarem Smog (für die Karten)
var hot: Array[Vector2i] = []

func refresh_hot() -> void:
	hot = []
	for c in pollution:
		if pollution[c] >= 0.5:
			hot.append(c)


func _spawn_group(nest: Vector2i) -> void:
	var target = _find_target(Vector2(nest) + Vector2(1.5, 1.5), 90.0)
	if target == null:
		return
	var lv: float = nests[nest]["lvl"] if nests.has(nest) else 0.0
	var n := 2 + int(evolution * 8.0 * mode_mult() + lv * 0.7)
	for i in n:
		var kind := "crawler"
		if evolution + lv * 0.08 > 0.35 and randf() < minf(0.8, evolution * 0.6 + lv * 0.05):
			kind = "brute"
		var reif := evolution + lv * 0.06
		if reif > 0.18 and randf() < 0.22:
			kind = "spitter"
		elif reif > 0.40 and randf() < 0.22:
			kind = "wasp"
		elif reif > 0.75 and i == 0 and randf() < 0.30:
			kind = "titan"
		spawn(kind, Vector2(nest) * T + Vector2(48, 48) + Vector2(randf_range(-40, 40), randf_range(-40, 40)), target.pos, nest)
		if lv > 0.0:
			creatures[-1]["max"] *= 1.0 + 0.12 * lv
			creatures[-1]["hp"] = creatures[-1]["max"]


func spawn(kind: String, pos: Vector2, target: Vector2i, home: Vector2i) -> void:
	var c: Dictionary = CREATURE[kind]
	var hp: float = float(c["hp"]) * (1.0 + evolution * 0.8)
	creatures.append({"id": _next_id, "kind": kind, "pos": pos, "hp": hp, "max": hp, "target": target,
		"cd": 0.0, "face": 0.0, "home": home, "life": 0.0, "atk": false})
	_next_id += 1


## Ziel: nächstes Gebäude mit Smog-Ausstoß, sonst irgendein Gebäude
func _find_target(from_tiles: Vector2, max_d: float):
	var best = null
	var bd := max_d * max_d
	for b in world.buildings:
		if b.type in Data.UNANTASTBAR or b.oben():
			continue
		var d2: float = Vector2(b.pos).distance_squared_to(from_tiles)
		if not EMISSION.has(b.type):
			d2 *= 1.6
		if d2 < bd:
			bd = d2
			best = b
	return best


func _players() -> Array:
	var out := []
	if Net.is_multi():
		for id in Net.players:
			if id == 1 and Net.mode == Net.DEDICATED:
				continue
			out.append([id, Net.players[id]["pos"], _hoch(Net.players[id]["pos"], Net.players[id].get("fly", Vector2.ZERO))])
	elif world.game_ref != null and "player_pos" in world.game_ref:
		out.append([1, world.game_ref.player_pos, _hoch(world.game_ref.player_pos, world.game_ref.fly())])
	return out


## Höhe eines Spielers über dem Boden (Springen, Jetpack, Dächer)
func _hoch(p: Vector2, fly: Vector2) -> float:
	return fly.x - world.height_at(p / T) if fly != Vector2.ZERO else 0.0


func _creature_step(dt: float) -> void:
	_geschosse_step(dt)
	if creatures.is_empty():
		return
	var pls: Array = _players() + world.tiere.ziele()
	var dead := []
	for cr in creatures.duplicate():
		var def: Dictionary = CREATURE[cr["kind"]]
		# von einem Partner festgehalten, betäubt, verlangsamt oder in Brand gesteckt
		if float(cr.get("brand", 0.0)) > 0.0:
			cr["brand"] = float(cr["brand"]) - dt
			hit_creature(int(cr["id"]), float(cr["brand_d"]) * dt)
			if not creatures.has(cr):
				continue
		if float(cr.get("halt", 0.0)) > 0.0:
			cr["halt"] = float(cr["halt"]) - dt
			cr["atk"] = false
			continue
		cr["lahm"] = maxf(0.0, float(cr.get("lahm", 0.0)) - dt)
		cr["life"] = float(cr["life"]) + dt
		cr["cd"] = maxf(0.0, float(cr["cd"]) - dt)
		cr["atk"] = false
		var pos: Vector2 = cr["pos"]
		# Spieler in der Nähe?
		var goal := Vector2(cr["target"]) * T + Vector2(16, 16)
		var hit_player := -1
		var lock := -int(cr.get("lock", 0))
		if lock != 0 and not pls.any(func(q): return q[0] == lock and q[1].distance_to(pos) < 10.0 * T):
			cr.erase("lock")
			lock = 0
		var nah := 7.0 * T
		for pl in pls:
			var pp: Vector2 = pl[1]
			var dd: float = pp.distance_to(pos)
			if dd < nah and (lock == 0 or pl[0] == lock):
				nah = dd
				goal = pp
				# durch eine Hallenwand hindurch trifft niemand
				hit_player = pl[0] if dd < (1.1 + float(def.get("dick", 0.0)) * 0.5) * T and (pl.size() < 3 or pl[2] < 1.3 or def.has("fliegt")) and world.bau.blocks(Vector2i((pos / T).floor()), Vector2i((pp / T).floor())) == null else -1
		var tb = world.building_at(cr["target"])
		var jagt := nah < 7.0 * T and float(cr["life"]) < 300.0       # jemand ist in der Nähe: dranbleiben, auch ohne Fabrik als Ziel
		if hit_player == -1 and not jagt and (tb == null or tb.type == "ship"):
			# Ziel weg: neues suchen oder heimkehren
			var nt = _find_target(pos / T, 25.0)
			if nt != null:
				cr["target"] = nt.pos
				goal = Vector2(nt.pos) * T + Vector2(16, 16)
			else:
				cr["target"] = cr["home"]
				goal = Vector2(cr["home"]) * T + Vector2(48, 48)
				if pos.distance_to(goal) < 2.0 * T or float(cr["life"]) > 240.0:
					dead.append(cr)
					continue
		if hit_player != -1:
			cr["face"] = (goal - pos).angle()
			if cr["cd"] <= 0.0:
				cr["cd"] = def["rate"]
				cr["atk"] = true
				var dm := float(def["dmg"]) * 0.5 * (1.0 + evolution * 0.5) * mode_mult()
				if hit_player < -1:
					world.tiere.getroffen(-hit_player, dm, cr)
				else:
					player_hit.emit(hit_player, dm * world.tiere.schutz(Net.wer(hit_player), goal / T))
			continue
		var dir := (goal - pos).normalized()
		if def.has("weit") and pos.distance_to(goal) < float(def["weit"]) * T:
			# Speier: stehen bleiben und zielen, mit etwas Vorhalt daneben
			cr["face"] = dir.angle()
			if cr["cd"] <= 0.0:
				cr["cd"] = def["rate"]
				cr["atk"] = true
				var zp := goal + Vector2(randf_range(-0.5, 0.5), randf_range(-0.5, 0.5)) * T
				cr["zp"] = zp
				cr["sp"] = int(cr.get("sp", 0)) + 1
				geschosse.append({"art": "saeure", "nach": zp, "t": pos.distance_to(zp) / T / SAEURE_V, "dmg": float(def["dmg"]) * (1.0 + evolution * 0.5)})
			continue
		# Ziel erreicht? (Nachbar-Kachel eines Gebäudes)
		var near = _building_near(pos, dir)
		if near != null and def.has("fliegt") and near != tb:
			near = null                      # Schwirrer fliegen über Mauern und alles andere hinweg zum Ziel
		if near != null and not near.type in Data.UNANTASTBAR:
			cr["face"] = dir.angle()
			if cr["cd"] <= 0.0:
				cr["cd"] = def["rate"]
				cr["atk"] = true
				damage_building(near, float(def["dmg"]) * (1.0 + evolution * 0.5))
			continue
		# Bewegen, Wasser umgehen
		var sp: float = float(def["speed"]) * T * dt * (0.45 if cr["lahm"] > 0.0 else 1.0)
		var moved := false
		for a in [0.0, 0.6, -0.6, 1.2, -1.2, 1.9, -1.9]:
			var dv := dir.rotated(a)
			var np := pos + dv * sp
			var nt := Vector2i(floori(np.x / T), floori(np.y / T))
			if def.has("fliegt") or (not world.is_water(nt) and not world.is_rock(nt)):
				var wand = null if def.has("fliegt") else world.bau.blocks(Vector2i(floori(pos.x / T), floori(pos.y / T)), nt)
				if wand != null:
					# Hallenwand: daran arbeiten sie sich ab
					cr["face"] = dir.angle()
					if cr["cd"] <= 0.0:
						cr["cd"] = def["rate"]
						cr["atk"] = true
						damage_wall(wand, float(def["dmg"]) * (1.0 + evolution * 0.5))
					moved = true
					break
				cr["pos"] = np
				cr["face"] = lerp_angle(float(cr["face"]), dv.angle(), minf(1.0, dt * 8.0))
				moved = true
				break
		if not moved:
			cr["life"] = float(cr["life"]) + dt * 5.0
	for cr in dead:
		creatures.erase(cr)


## Säure und Raketen unterwegs; am Ziel wirkt der Schaden
func _geschosse_step(dt: float) -> void:
	for g in geschosse.duplicate():
		g["t"] = float(g["t"]) - dt
		if float(g["t"]) > 0.0:
			continue
		geschosse.erase(g)
		var at: Vector2 = g["nach"]
		if g["art"] == "rakete":
			explosion(at, float(g["r"]), float(g["dmg"]))
			continue
		for pl in _players() + world.tiere.ziele():
			if (pl[1] as Vector2).distance_to(at) < 1.3 * T and (pl.size() < 3 or pl[2] < 1.6):
				var dm: float = float(g["dmg"]) * 0.5 * mode_mult()
				if int(pl[0]) < -1:
					world.tiere.getroffen(-int(pl[0]), dm, {})
				else:
					player_hit.emit(pl[0], dm * world.tiere.schutz(Net.wer(pl[0]), at / T))
		var b = world.building_at(Vector2i((at / T).floor()))
		if b != null and not b.type in Data.UNANTASTBAR and world.bau.roof_over(Vector2i((at / T).floor()), world.height_at(at / T)) == INF:
			damage_building(b, float(g["dmg"]))


## Schaden im Umkreis r (Kacheln): in der Mitte voll, am Rand die Hälfte
func explosion(at: Vector2, r: float, dmg: float) -> void:
	if Net.is_client():
		return
	for cr in creatures.duplicate():
		var d: float = (cr["pos"] as Vector2).distance_to(at) / T - float(CREATURE[cr["kind"]].get("dick", 0.0)) * 0.6
		if d < r:
			hit_creature(int(cr["id"]), dmg * lerpf(1.0, 0.5, clampf(d / r, 0.0, 1.0)))
	for p in nests.keys():
		var dn: float = (Vector2(p) * T + Vector2(48, 48)).distance_to(at) / T - 1.5
		if dn < r:
			hit_nest(p, dmg * lerpf(1.0, 0.5, clampf(dn / r, 0.0, 1.0)))


## Rakete abfeuern: Schaden erst bei der Ankunft
func rakete(von: Vector2, nach: Vector2, r: float, dmg: float) -> void:
	if not Net.is_client():
		geschosse.append({"art": "rakete", "nach": nach, "t": von.distance_to(nach) / T / RAKETE_V, "r": r, "dmg": dmg})


func damage_wall(p: Dictionary, dmg: float) -> void:
	var hp: float = float(p.get("hp", world.bau.full_hp(p))) - dmg * mode_mult()
	p["hp"] = hp
	if hp <= 0.0:
		Net.server_event("bau_kaputt", [int(p["u"])])


## Gebäude direkt vor der Kreatur (blockiert den Weg oder ist das Ziel)
func _building_near(pos: Vector2, dir: Vector2):
	var ahead := pos + dir * T * 0.6
	var t := Vector2i(floori(ahead.x / T), floori(ahead.y / T))
	var b = world.building_at(t)
	if b != null:
		return b
	return null


func damage_building(b, dmg: float) -> void:
	if b.max_hp() <= 0.0:
		return
	b.hp -= dmg / b.armor()
	b.hit_t = 3.0
	if b.hp <= 0.0:
		Net.server_event("destroy", [b.pos.x, b.pos.y])


func hit_creature(id: int, dmg: float) -> bool:
	for cr in creatures:
		if int(cr["id"]) == id:
			cr["hp"] = float(cr["hp"]) - dmg
			if float(cr["hp"]) <= 0.0:
				creatures.erase(cr)
				world.on_produced("alien_" + str(cr["kind"]), 1)
				world.on_produced("alien", 1)
				fx.emit("creature_die", cr["pos"], cr["kind"])
			return true
	return false


const NEST_RUHE := 15.0         # so lange nach dem letzten Treffer wächst nichts nach

func hit_nest(p: Vector2i, dmg: float) -> void:
	if not nests.has(p):
		return
	var nd: Dictionary = nests[p]
	nd["hp"] = float(nd["hp"]) - dmg
	nd["ruhe"] = NEST_RUHE
	fx.emit("nest_hit", Vector2(p) * T + Vector2(48, 48), p)
	if Net.is_client():
		nd["hp"] = maxf(1.0, nd["hp"])         # wann es zerstört ist, sagt der Server
		return
	nd["anger"] = float(nd["anger"]) + dmg * 0.05
	if float(nd["hp"]) <= 0.0:
		Net.server_event("nest_dead", [p.x, p.y])


func kill_nest(p: Vector2i) -> void:
	if not nests.has(p):
		return
	nests.erase(p)
	nests_dead[key(p)] = true
	world.touch(p)
	_free_tiles(p, Vector2i(3, 3))
	evolution = minf(1.0, evolution + 0.004)
	fx.emit("nest_die", Vector2(p) * T + Vector2(48, 48), null)


## Nächste Kreatur oder nächstes Nest in Reichweite (für Geschütze & Spieler)
func nearest_enemy(from: Vector2, range_px: float, with_nests := true) -> Dictionary:
	var best := {}
	var bd := range_px * range_px
	for cr in creatures:
		var d2: float = (cr["pos"] as Vector2).distance_squared_to(from)
		if d2 < bd:
			bd = d2
			best = {"kind": "creature", "id": cr["id"], "pos": cr["pos"]}
	if best.is_empty() and with_nests:
		for p in nests:
			var np := Vector2(p) * T + Vector2(48, 48)
			var d2 := np.distance_squared_to(from)
			if d2 < bd:
				bd = d2
				best = {"kind": "nest", "id": p, "pos": np}
	return best


## Schaden an einem Gegner (nur auf dem Server bzw. im Einzelspiel wirksam)
func damage_enemy(e: Dictionary, dmg: float) -> void:
	if e.is_empty() or (Net.is_client() and e["kind"] == "creature"):
		return
	if e["kind"] == "creature":
		hit_creature(int(e["id"]), dmg)
	else:
		hit_nest(e["id"], dmg)


# ======================================================================
# Wetter
# ======================================================================
func _weather_step(dt: float) -> void:
	weather_k = move_toward(weather_k, 1.0 if weather != "clear" else 0.0, dt * 0.2)
	if weather == "clear":
		_next_weather -= dt
		if _next_weather <= 0.0:
			var r := randf()
			var w := "sandstorm"
			var ruhe := _ruhe("wetter")
			if ruhe > 0.0:
				# Wettertürme: Sandstürme, Gewitter und Meteoriten werden seltener, Regen bleibt
				var g := [0.20 * (1.0 - 0.95 * ruhe), 0.38, 0.20 * (1.0 - 0.75 * ruhe), 0.22 * (1.0 - ruhe)]
				var z: float = r * (g[0] + g[1] + g[2] + g[3])
				w = "sandstorm" if z < g[0] else ("rain" if z < g[0] + g[1] else ("storm" if z < g[0] + g[1] + g[2] else "meteors"))
			elif r > 0.78:
				w = "meteors"
			elif r > 0.58:
				w = "storm"
			elif r > 0.20:
				w = "rain"
			Net.server_event("weather", [w, randf_range(70.0, 130.0)])
		return
	weather_t -= dt
	if weather_t <= 0.0:
		Net.server_event("weather", ["clear", 0.0])
		return
	if weather_k < 0.5:
		return
	_event_t -= dt
	if _event_t > 0.0:
		return
	var pls := _players()
	if pls.is_empty():
		return
	var pp: Vector2 = pls[randi() % pls.size()][1]
	match weather:
		"storm":
			_event_t = randf_range(5.0, 10.0) / mode_mult()
			# Blitz schlägt bevorzugt in Gebäude ein
			var cand := []
			for b in world.buildings:
				if not b.type in Data.UNANTASTBAR and b.center_px().distance_to(pp) < 30.0 * T and not _geschuetzt(b, b.kachel()):
					cand.append(b)
			var at := pp + Vector2(randf_range(-20, 20), randf_range(-20, 20)) * T
			if not cand.is_empty() and randf() < 0.75:
				at = cand[randi() % cand.size()].center_px()
			Net.server_event("strike", [int(at.x), int(at.y)])
		"meteors":
			_event_t = randf_range(4.0, 9.0) / mode_mult()
			var t := Vector2i.ZERO
			var gut := false
			for v in 12:
				var at2 := pp + Vector2(randf_range(-22, 22), randf_range(-16, 16)) * T
				t = Vector2i(floori(at2.x / T), floori(at2.y / T))
				if _himmel_frei(t):
					gut = true
					break
			if not gut or world.is_water(t) or not world.is_charted(t):
				return
			var kind := Data.RES_CRYSTAL if randf() < 0.18 else Data.RES_IRON
			Net.server_event("meteor", [t.x, t.y, kind])


## Wie weit ein Wert in „Neue Heimat“ schon ist, 0 … 1 (sonst immer 0)
func _ruhe(wert: String) -> float:
	return float(world.heimat.werte[wert]) if world.heimat != null else 0.0


## Schützt ein Dach dieses Gebäude? Es genügt, dass die getroffene Kachel oder die Mitte darunter liegt
func _geschuetzt(b, t: Vector2i) -> bool:
	return world.bau.gedeckt(t, b.fuss_y()) or world.bau.gedeckt(b.pos + b.size / 2, b.fuss_y())


## Kommt ein Meteorit hier herunter, ohne ein Dach zu streifen? Er fliegt schräg an (hazard_view.gd), darum zählt der Umkreis
func _himmel_frei(t: Vector2i) -> bool:
	if world.bau.list.is_empty():
		return true
	for y in range(-5, 6):
		for x in range(-3, 8):
			var q := t + Vector2i(x, y)
			if world.bau.tiles.has(q) and world.bau.gedeckt(q, world.height_at(Vector2(q) + Vector2(0.5, 0.5))):
				return false
	return true


func set_weather(w: String, dur: float) -> void:
	weather = w
	weather_t = dur
	_event_t = 6.0
	if w == "clear":
		_next_weather = randf_range(360.0, 720.0) / mode_mult() * (1.0 + 0.6 * _ruhe("wetter"))


## Faktor für Solarmodule
func solar_factor() -> float:
	if weather == "sandstorm":
		return lerpf(1.0, 0.3, weather_k)
	if weather == "storm" or weather == "rain":
		return lerpf(1.0, 0.6 if weather == "storm" else 0.75, weather_k)
	return 1.0


func lightning(at: Vector2) -> Dictionary:
	# Blitzableiter in der Nähe fängt den Einschlag
	var rod = null
	var bd := INF
	for b in world.buildings:
		if b.type == "lightning_rod":
			var d: float = b.center_px().distance_to(at)
			if d < 10.0 * T and d < bd:
				bd = d
				rod = b
	if rod != null:
		return {"pos": rod.center_px() + Vector2(0, 0), "rod": true}
	var t := Vector2i(floori(at.x / T), floori(at.y / T))
	var dort: Array = world.alle_an(t)
	dort.sort_custom(func(a, b): return a.fuss_y() < b.fuss_y())
	var b2 = dort.back() if not dort.is_empty() else null          # der Blitz trifft das oberste
	if b2 != null and not b2.type in Data.UNANTASTBAR and hostile() and not _geschuetzt(b2, t):
		b2.stun = 25.0
		if world.mode() == "survival":
			b2.hp -= 120.0
			if b2.hp <= 0.0 and not Net.is_client():
				Net.server_event("destroy", [b2.pos.x, b2.pos.y])
	return {"pos": at, "rod": false, "hit": b2 != null}


func meteor(t: Vector2i, kind: int) -> void:
	# kleiner Krater mit Erz; Gebäude im Umkreis werden beschädigt
	var dach: float = world.bau.dach(t)
	for y in range(t.y - 1, t.y + 2):
		for x in range(t.x - 1, t.x + 2):
			var q := Vector2i(x, y)
			if not world.in_bounds(q) or world.is_water(q) or world.relief[world.ixt(q)] != 0 or not world.slots.has(world.chunk_of(q)):
				continue
			var b = world.building_at(q)
			if hostile():
				for g in world.alle_an(q).duplicate():
					if g.type == "ship" or g.fuss_y() < dach - 0.5 or _geschuetzt(g, q):
						continue                   # der Brocken zerplatzt am Hallendach, darunter bleibt alles heil
					g.hp -= 90.0 * mode_mult()
					g.hit_t = 3.0
					if g.hp <= 0.0 and not Net.is_client():
						Net.server_event("destroy", [g.pos.x, g.pos.y])
			if b == null and feature_at(q).is_empty() and (abs(x - t.x) + abs(y - t.y) <= 1):
				var i: int = world.ixt(q)
				if dach > -INF or world.bau.belegt(q) or world.bau.roof_over(q, world.height_at(Vector2(q) + Vector2(0.5, 0.5))) < INF:
					continue                   # auf Beton und unter Dächern bleibt nichts liegen
				world.touch(q)
				if world.res_type[i] != 0 and world.res_amount[i] > 0 and not _krater_an.has(q):
					if world.surveyed[i] == 0:         # hier lag schon etwas: Der Einschlag legt es frei
						world.surveyed[i] = 1
						world._update_map_pixel(x, y)
						world.ore_changed.emit(q)
					continue
				_krater_feld(q, t, kind, world.res_type[i])
				world.res_type[i] = kind
				world.surveyed[i] = 1      # Einschlag gesehen – Erz liegt offen
				world.res_amount[i] = maxi(world.res_amount[i], 260 if kind == Data.RES_CRYSTAL else 400)
				world.remove_deco(q)
				world._update_map_pixel(x, y)
				world.ore_changed.emit(q)
	world.map_dirty = true


# ======================================================================
# Speichern / Abgleich
# ======================================================================
func to_dict() -> Dictionary:
	var nl := []
	for p in nests:
		if nests[p]["hp"] < nests[p]["max"] or nests[p]["anger"] > 0.0:      # unberührte Nester entstehen von selbst wieder
			nl.append([p.x, p.y, nests[p]["hp"], nests[p]["anger"]])
	var cl := []
	for cr in creatures:
		cl.append([cr["kind"], cr["pos"].x, cr["pos"].y, cr["hp"], cr["target"].x, cr["target"].y, cr["home"].x, cr["home"].y])
	for p in _nest_saved:
		nl.append([p.x, p.y, _nest_saved[p][0], _nest_saved[p][1]])
	var sm := pack_smog()
	return {"opened": wrecks_opened.keys(), "dead": nests_dead.keys(), "nests": nl, "evo": evolution,
		"smog": [Array(sm[0]), Array(sm[1])], "cr": cl,
		"weather": weather, "weather_t": weather_t, "next_weather": _next_weather, "kr": _krater_liste()}


## Vor dem Erzeugen der Chunks: welche Wracks/Nester gibt es nicht mehr
func from_dict_pre(d: Dictionary) -> void:
	setup()
	for k in d.get("opened", []):
		wrecks_opened[str(k)] = true
	for k in d.get("dead", []):
		nests_dead[str(k)] = true
	for e in d.get("nests", []):
		_nest_saved[Vector2i(int(e[0]), int(e[1]))] = [float(e[2]), float(e[3])]
	for e in d.get("kr", []):
		var m := Vector2i(int(e[0]), int(e[1]))
		for k in range(4, e.size() - 1, 2):
			_krater_feld(Vector2i(int(e[k]), int(e[k + 1])), m, int(e[2]), 0)
		if krater.has(m):
			krater[m]["z"] = float(e[3])
	# ältere Spielstände kennen nur einzelne Kacheln: Was zusammenhängt, ist ein Feld
	var alt := {}
	for e in d.get("mo", []):
		alt[Vector2i(int(e[0]), int(e[1]))] = int(e[2])
	while not alt.is_empty():
		var m: Vector2i = alt.keys()[0]
		var art: int = alt[m]
		var offen := [m]
		alt.erase(m)
		while not offen.is_empty():
			var q: Vector2i = offen.pop_back()
			_krater_feld(q, m, art, 0)
			for n in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
				if alt.get(q + n, -1) == art:
					alt.erase(q + n)
					offen.append(q + n)


## Einschläge eines gerade erzeugten Chunks: dort liegt jetzt ein anderer Rohstoff
func apply_meteors(c: Vector2i) -> void:
	for q: Vector2i in _krater_ch.get(c, {}):
		var i: int = world.ixt(q)
		var k: Dictionary = krater[_krater_an[q]]
		k["f"][q] = world.res_type[i]
		world.res_type[i] = k["art"]
		world.surveyed[i] = 1


# ---------------------------------------------------------------- Einschlagfelder
const KRATER_ZEIT := 300.0       # so lange bleibt ein Meteoritenfeld liegen, wenn es niemand nutzt …
const KRATER_KRISTALL := 600.0   # … eines mit Alien-Kristall länger


static func krater_zeit(art: int) -> float:
	return KRATER_KRISTALL if art == Data.RES_CRYSTAL else KRATER_ZEIT


## Kachel zum Feld mit dieser Mitte nehmen (und einem älteren Feld wegnehmen); unter = Rohstoff, der vorher dort lag
func _krater_feld(q: Vector2i, m: Vector2i, art: int, unter: int) -> void:
	if _krater_an.has(q):
		var a: Vector2i = _krater_an[q]
		unter = krater[a]["f"][q]
		krater[a]["f"].erase(q)
		if krater[a]["f"].is_empty():
			krater.erase(a)
	if krater.has(m) and krater[m]["art"] != art:
		krater[m]["art"] = art
		for r in krater[m]["f"]:
			if world.slots.has(world.chunk_of(r)):
				world.res_type[world.ixt(r)] = art
	if not krater.has(m):
		krater[m] = {"art": art, "f": {}, "z": 0.0}
	krater[m]["z"] = krater_zeit(art)
	krater[m]["f"][q] = unter
	_krater_an[q] = m
	var c: Vector2i = world.chunk_of(q)
	if not _krater_ch.has(c):
		_krater_ch[c] = {}
	_krater_ch[c][q] = true


func _krater_liste() -> Array:
	var l := []
	for m: Vector2i in krater:
		var e := [m.x, m.y, krater[m]["art"], snappedf(krater[m]["z"], 0.1)]
		for q: Vector2i in krater[m]["f"]:
			e.append(q.x)
			e.append(q.y)
		l.append(e)
	return l


## Dort wurde gerade etwas abgebaut: Das Feld bleibt
func krater_benutzt(t: Vector2i) -> void:
	if _krater_an.has(t):
		var k: Dictionary = krater[_krater_an[t]]
		k["z"] = krater_zeit(k["art"])


## Mitte des Meteoritenfelds auf dieser Kachel, sonst null
func krater_bei(t: Vector2i):
	return _krater_an.get(t)


func krater_in(r: Rect2i) -> Array:
	var l := []
	for m in krater:
		for q in krater[m]["f"]:
			if r.has_point(q):
				l.append(m)
				break
	return l


## Steht ein Bohrer so, dass er dieses Feld abbaut?
func krater_bohrer(m: Vector2i) -> bool:
	var weg := {}
	for q: Vector2i in krater[m]["f"]:
		for y in range(-4, 5):
			for x in range(-4, 5):
				var t := q + Vector2i(x, y)
				if weg.has(t):
					continue
				weg[t] = true
				var b = world.building_at(t)
				if b != null and "area" in b and b.area.has(q):
					return true
	return false


func _krater_takt(dt: float, authority: bool) -> void:
	_krater_t += dt
	if _krater_t < 1.0:
		return
	var um := _krater_t
	_krater_t = 0.0
	var fertig := []
	for m: Vector2i in krater:
		var k: Dictionary = krater[m]
		k["z"] = maxf(0.0, k["z"] - um)
		if k["z"] > 0.0 or not world.slots.has(world.chunk_of(m)):
			continue
		if krater_bohrer(m):
			k["z"] = krater_zeit(k["art"])
		else:
			fertig.append([m.x, m.y])
	if authority and not fertig.is_empty():
		Net.server_event("krater_weg", [fertig.slice(0, 3)])      # nicht alle auf einen Schlag


## Feld verschwindet: Darunter kommt zum Vorschein, was vorher da war
func krater_weg(m: Vector2i) -> void:
	if not krater.has(m):
		return
	var f: Dictionary = krater[m]["f"]
	var da := []
	for q: Vector2i in f:
		_krater_an.erase(q)
		_krater_ch.get(world.chunk_of(q), {}).erase(q)
		if not world.slots.has(world.chunk_of(q)):
			continue
		var i: int = world.ixt(q)
		if world.res_amount[i] > 0:
			da.append(q)
		world.touch(q)
		world.res_type[i] = f[q]
		if f[q] == 0:
			world.res_amount[i] = 0
		world._update_map_pixel(q.x, q.y)
		world.ore_changed.emit(q)
	krater.erase(m)
	world.map_dirty = true
	if not da.is_empty():
		fx.emit("krater", Vector2(m * 32) + Vector2(16, 16), da)


func from_dict_post(d: Dictionary) -> void:
	evolution = float(d.get("evo", 0.0))
	pollution = {}
	if d.has("smog"):
		unpack_smog(PackedInt32Array(d["smog"][0]), PackedFloat32Array(d["smog"][1]))
	else:
		# bis Fassung 3: ein Wert je Chunk der festen Karte
		var pa := Marshalls.base64_to_raw(str(d.get("pol", ""))).to_float32_array()
		var n := int(round(sqrt(pa.size())))
		for i in pa.size():
			if pa[i] >= 0.01:
				pollution[Vector2i(i % n, i / n)] = pa[i]
		refresh_hot()
	creatures = []
	for e in d.get("cr", []):
		spawn(str(e[0]), Vector2(float(e[1]), float(e[2])), Vector2i(int(e[4]), int(e[5])), Vector2i(int(e[6]), int(e[7])))
		creatures[-1]["hp"] = float(e[3])
		creatures[-1]["max"] = maxf(creatures[-1]["max"], float(e[3]))
	weather = str(d.get("weather", "clear"))
	weather_t = float(d.get("weather_t", 0.0))
	weather_k = 1.0 if weather != "clear" else 0.0
	_next_weather = float(d.get("next_weather", 420.0))


## Kompakter Kreaturen-Abgleich (Server -> Clients, 10 Hz)
func pack_creatures() -> Array:
	var out := []
	for cr in creatures:
		var e := [cr["id"], ARTEN.find(cr["kind"]), cr["pos"], cr["face"], float(cr["hp"]) / float(cr["max"]), cr["atk"]]
		if cr.has("zp"):
			e.append_array([cr["sp"], cr["zp"]])
		out.append(e)
	return out


func unpack_creatures(a: Array) -> void:
	var by := {}
	for cr in creatures:
		by[int(cr["id"])] = cr
	var out := []
	for e in a:
		var id := int(e[0])
		var cr: Dictionary = by.get(id, {"id": id, "kind": ARTEN[clampi(int(e[1]), 0, ARTEN.size() - 1)], "hp": 1.0, "max": 1.0,
			"target": Vector2i.ZERO, "home": Vector2i.ZERO, "cd": 0.0, "life": 0.0})
		cr["pos"] = e[2]
		cr["face"] = e[3]
		cr["hp"] = float(e[4])
		cr["max"] = 1.0
		cr["atk"] = e[5]
		if e.size() > 7:
			cr["sp"] = e[6]
			cr["zp"] = e[7]
		out.append(cr)
	creatures = out

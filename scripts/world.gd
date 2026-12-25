extends Node2D
## Spielwelt: Karte, Ressourcen, Bäume, Gebäude, Simulation, Zeichnen, Speichern.

var W := 768                   # Kartengröße des Spielstands (wächst chunkweise bis hierhin)
var H := 768
const T := 32
const CHUNK := 16
var CW := 48                   # Chunks pro Achse
const WIN := 768               # Kantenlänge der Kartentexturen: Fenster, das mit der Spielfigur wandert
const WINC := WIN / CHUNK
const START_SIZE := 16         # Startgebiet in Chunks (256 x 256 Kacheln)
const CHART_R := 2.7           # Aufdeck-Radius um die Spielfigur (Chunks)
const GEN_R := 4.6             # Vorausgenerierung (Chunks)
const REGION := 32
const DAY_LENGTH := 480.0
const NO_DECO := 255

const SCRIPTS := {
	"belt": preload("res://scripts/buildings/belt.gd"),
	"fast_belt": preload("res://scripts/buildings/belt.gd"),
	"express_belt": preload("res://scripts/buildings/belt.gd"),
	"hyper_belt": preload("res://scripts/buildings/belt.gd"),
	"underground_belt": preload("res://scripts/buildings/underground.gd"),
	"fast_underground_belt": preload("res://scripts/buildings/underground.gd"),
	"express_underground_belt": preload("res://scripts/buildings/underground.gd"),
	"hyper_underground_belt": preload("res://scripts/buildings/underground.gd"),
	"splitter": preload("res://scripts/buildings/splitter.gd"),
	"fast_splitter": preload("res://scripts/buildings/splitter.gd"),
	"express_splitter": preload("res://scripts/buildings/splitter.gd"),
	"hyper_splitter": preload("res://scripts/buildings/splitter.gd"),
	"teleport_belt": preload("res://scripts/buildings/teleport.gd"),
	"hypertube": preload("res://scripts/buildings/hypertube.gd"),
	"hypertube_pylon": preload("res://scripts/buildings/hypertube.gd"),
	"radar": preload("res://scripts/buildings/radar.gd"),
	"lab": preload("res://scripts/buildings/lab.gd"),
	"inserter": preload("res://scripts/buildings/inserter.gd"),
	"burner_inserter": preload("res://scripts/buildings/inserter.gd"),
	"long_inserter": preload("res://scripts/buildings/inserter.gd"),
	"fast_inserter": preload("res://scripts/buildings/inserter.gd"),
	"bulk_inserter": preload("res://scripts/buildings/inserter.gd"),
	"stack_inserter": preload("res://scripts/buildings/inserter.gd"),
	"burner_drill": preload("res://scripts/buildings/drill.gd"),
	"electric_drill": preload("res://scripts/buildings/drill.gd"),
	"furnace": preload("res://scripts/buildings/furnace.gd"),
	"electric_furnace": preload("res://scripts/buildings/furnace.gd"),
	"electric_furnace_2": preload("res://scripts/buildings/furnace.gd"),
	"assembler": preload("res://scripts/buildings/assembler.gd"),
	"chest": preload("res://scripts/buildings/chest.gd"),
	"pole": preload("res://scripts/buildings/pole.gd"),
	"generator": preload("res://scripts/buildings/generator.gd"),
	"solar_panel": preload("res://scripts/buildings/solar.gd"),
	"wind_turbine": preload("res://scripts/buildings/wind.gd"),
	"ship": preload("res://scripts/buildings/ship.gd"),
	"pipe": preload("res://scripts/buildings/pipe.gd"),
	"offshore_pump": preload("res://scripts/buildings/offshore_pump.gd"),
	"boiler": preload("res://scripts/buildings/boiler.gd"),
	"steam_engine": preload("res://scripts/buildings/steam_engine.gd"),
	"pumpjack": preload("res://scripts/buildings/pumpjack.gd"),
	"oil_refinery": preload("res://scripts/buildings/assembler.gd"),
	"chemical_plant": preload("res://scripts/buildings/assembler.gd"),
	"centrifuge": preload("res://scripts/buildings/assembler.gd"),
	"wall": preload("res://scripts/buildings/wall.gd"),
	"gun_turret": preload("res://scripts/buildings/turret.gd"),
	"laser_turret": preload("res://scripts/buildings/turret.gd"),
	"lightning_rod": preload("res://scripts/buildings/lightning_rod.gd"),
	"rover": preload("res://scripts/buildings/rover.gd"),
}
const FluidScript := preload("res://scripts/fluids.gd")
const HazardScript := preload("res://scripts/hazards.gd")
var fluids = null
var hz = null           # Wracks, Smog, Nester, Kreaturen, Wetter
var game_ref = null     # main.gd bzw. server.gd
const PowerScript := preload("res://scripts/power.gd")
const TerrainShader := preload("res://scripts/terrain.gdshader")

signal goal_reached(text: String)
signal message(text: String)
signal deco_removed(t: Vector2i)
signal ore_depleted(t: Vector2i)
signal chunk_generated(c: Vector2i)
signal chunk_revealed(c: Vector2i)
signal tiles_changed(r: Rect2i)
signal ore_changed(t: Vector2i)
signal map_seen(r: Rect2i)            # Minikarte in diesem Bereich auffrischen
signal surveyed_area(r: Rect2i)       # Sonar hat Bodenschätze in diesem Bereich aufgedeckt

var belt_version := 0
var tick_no := 0               # Nummer des Simulationsschritts

var seed_value := 0
# Spieleinstellungen (beim Start gewählt, im Spielstand gespeichert)
## gen = Fassung des Weltgenerators: 1 = kleine Karte, 2 = große Karte mit Gebirgen, 3 = dazu Höhenebenen und Landschaften
var opts := {"mode": "normal", "map": "large", "res": "normal", "gen": 3}
var gen := 3
const MAP_LIMIT := {"small": 176, "medium": 272, "large": 372}       # Kacheln ab Mitte (gen 1)
const MAP_LIMIT2 := {"small": 556, "medium": 860, "large": 1176}     # zehnfache Fläche (gen 2)
const MAP_SIZE2 := {"small": 1216, "medium": 1824, "large": 2432}
var relief := PackedByteArray()         # je Kachel: 0 Ebene, 1 Fels, 2 Höhle
var mountains = null                    # mountains.gd
var land = null                         # terrain.gd (Höhenebenen, Landschaften)
var hc := PackedFloat32Array()          # Höhe der Kachelecke (x, y) in Kacheln
var slope := PackedByteArray()          # je Kachel: 0 eben, 1 Rampe, 2 Klippe
var bmask := PackedByteArray()          # je Kachel: Landschaft (terrain.gd)
const RES_MULT := {"low": 0.6, "normal": 1.0, "high": 1.6}
const MODE_NAMES := {"peaceful": "Friedlich", "normal": "Normal", "survival": "Überleben"}


func mode() -> String:
	return str(opts.get("mode", "normal"))


func map_limit() -> float:
	return float((MAP_LIMIT if gen < 2 else MAP_LIMIT2).get(opts.get("map", "large"), 372 if gen < 2 else 1176))


func center() -> Vector2:
	return Vector2(W / 2.0, H / 2.0)


## abgebrochenes Metall neben der Absturzstelle: erstes Ziel von AURA
func scrap_pos() -> Vector2i:
	return Vector2i(W / 2 - 8, H / 2 + 6) if gen < 3 else Vector2i(W / 2 - 9, H / 2 + 8)


func ship_pos() -> Vector2i:
	return Vector2i(W / 2 - 3, H / 2 - 2) if gen < 3 else Vector2i(W / 2 - 5, H / 2 - 3)


func res_mult() -> float:
	return float(RES_MULT.get(opts.get("res", "normal"), 1.0))
var time := 0.0
var res_type := PackedByteArray()
var res_amount := PackedInt32Array()
var water := PackedByteArray()
var deco := PackedByteArray()        # 0-3 Bäume, 4-5 Felsen, 255 nichts
var deco_chunks := {}                # Vector2i -> Array[Vector2i]

var buildings: Array = []
var tubes: Array = []            # Stationen und Stützen der Hypertube
var tube_rev := 0                # zählt hoch, wenn sich an den Röhren etwas ändert
var grid := {}
var inventory := {}
var produced := {}
var goals_done := 0

var power = null
var belts_dirty := true
var order_dirty := true
var tick_order: Array = []

# Forschung
var unlocked := {}
var researched := {}
var hotbar: Array = []        # Schnellleiste (Gegenstands-IDs, "" = leer)
var suit: Array = ["", "", "", ""]   # Raumanzug-Module (lokaler Spieler)
const Markers := preload("res://scripts/markers.gd")
var markers: Array = []       # gemeinsame Kartenmarker (markers.gd), für alle Spieler gleich
var my_markers: Array = []    # eigene Marker, nur für diesen Spieler
var tasks: Array = []         # gemeinsame Aufgabenliste {id, text, done, by}
var _task_id := 1
var research_units := {}       # tech -> erledigte Einheiten
var current_research := ""
var bonuses := {}              # "research", "mining", "inserter"
var _research_speed := 1.0
var ship_ref = null

var map_img: Image
var map_tex: ImageTexture
var map_dirty := false
var water_tex: ImageTexture
var water_img: Image
var ground_img: Image
var ground_tex: ImageTexture
var bio_img: Image                      # Anteile Rostwüste, Eis, Vulkan, Pilzwald
var bio_tex: ImageTexture
var fog_img: Image
var fog_tex: ImageTexture
var tex_dirty := false
var gmask := PackedByteArray()          # je Kachel 4 Byte Bodenanteile
var surveyed := PackedByteArray()       # je Kachel 1 = per Sonar erkundet (Bodenschätze sichtbar)
const START_SURVEY_R := 26.0            # Bordscanner der AURORA: Umkreis der Absturzstelle
var sv = null                           # Sonar-Roboter (survey.gd)
var chunk_state := PackedByteArray()    # 0 = nicht erzeugt, 1 = erzeugt (verdeckt), 2 = aufgedeckt
var fog := PackedFloat32Array()
var _fading := []
var _region_cache := {}
var _start_patches := []
var _chart_t := 0.0
var _wn: FastNoiseLite
var _on: FastNoiseLite
var _fn: FastNoiseLite
var _pn: FastNoiseLite
var _gn: FastNoiseLite
var _gn2: FastNoiseLite
var _rn: FastNoiseLite
var terrain_rect: ColorRect
var terrain_mat: ShaderMaterial
var entity_layer: Node2D
var overlay_layer: Node2D
var glow_layer: Node2D

var view_rect := Rect2()
var overlay_cb: Callable
var player_cb: Callable


func _ready() -> void:
	power = PowerScript.new()
	power.world = self
	fluids = FluidScript.new()
	fluids.world = self
	hz = HazardScript.new()
	hz.world = self
	hz.setup()
	mountains = preload("res://scripts/mountains.gd").new()
	mountains.world = self
	sv = preload("res://scripts/survey.gd").new()
	sv.world = self


# ================= Kartengenerierung (chunkweise, unendlich wachsend bis W x H) =================
func generate(p_seed: int, _build_tex := true) -> void:
	seed_value = p_seed
	gen = int(opts.get("gen", 2))
	W = 768 if gen < 2 else int(MAP_SIZE2.get(opts.get("map", "large"), 2432))
	H = W
	CW = W / CHUNK
	var n := W * H
	relief.resize(n)
	relief.fill(0)
	win_owner.resize(WINC * WINC)
	win_owner.fill(-1)
	_win_c = Vector2i(CW / 2, CW / 2)
	_win_queue = []
	_cb_min = Vector2i(CW, CW)
	_cb_max = Vector2i(-1, -1)
	mountains = preload("res://scripts/mountains.gd").new()     # neu: laufende Hintergrundaufgaben behalten die alte Fassung
	mountains.world = self
	mountains.setup(p_seed)
	Data.set_scale(gen)
	land = preload("res://scripts/terrain.gd").new()
	land.world = self
	hc.resize(n if gen >= 3 else 0)
	hc.fill(0.0)
	slope.resize(n if gen >= 3 else 0)
	slope.fill(0)
	bmask.resize(n if gen >= 3 else 0)
	bmask.fill(0)
	res_type.resize(n)
	res_type.fill(0)
	res_amount.resize(n)
	res_amount.fill(0)
	water.resize(n)
	water.fill(0)
	deco.resize(n)
	deco.fill(NO_DECO)
	gmask.resize(n * 4)
	gmask.fill(0)
	surveyed.resize(n)
	surveyed.fill(0)
	deco_chunks = {}
	default_hotbar()
	chunk_state.resize(CW * CW)
	chunk_state.fill(0)
	fog.resize(CW * CW)
	fog.fill(0.0)
	_fading = []
	_region_cache = {}
	_chart_t = 0.0
	_mk_noise(p_seed)
	land.setup(p_seed)
	if not _keep_hz:
		hz.setup()
	hz.fit_map()
	_keep_hz = false
	var rng := RandomNumberGenerator.new()
	rng.seed = p_seed
	var center := Vector2(W / 2.0, H / 2.0)
	var types := [Data.RES_IRON, Data.RES_COPPER, Data.RES_COAL, Data.RES_STONE]
	_start_patches = []
	var base_angle := rng.randf() * TAU
	for i in types.size():
		var a := base_angle + i * TAU / 4.0 + rng.randf_range(-0.3, 0.3)
		var dist := rng.randf_range(13.0, 20.0) if gen < 2 else rng.randf_range(25.0, 38.0)
		var c := center + Vector2(cos(a), sin(a)) * dist
		_start_patches.append({"c": c, "r": (6.5 if types[i] != Data.RES_STONE else 5.0) * (1.0 if gen < 2 else 1.15), "t": types[i], "rich": res_mult()})
	if gen >= 2:
		# kleiner Eisenfels gleich neben dem Wrack: das Erste, was der Scanner meldet
		_start_patches.append({"c": center + (Vector2(6.5, 7.5) if gen < 3 else Vector2(8.5, 9.5)), "r": 2.4, "t": Data.RES_IRON, "rich": 0.6 * res_mult()})
	map_img = Image.create_empty(WIN, WIN, false, Image.FORMAT_RGBA8)
	water_img = Image.create_empty(WIN, WIN, false, Image.FORMAT_L8)
	ground_img = Image.create_empty(WIN, WIN, false, Image.FORMAT_RGBA8)
	bio_img = Image.create_empty(WIN, WIN, false, Image.FORMAT_RGBA8)
	fog_img = Image.create_empty(CW, CW, false, Image.FORMAT_L8)
	# Startgebiet in der Größe der bisherigen Karte, aber noch verdeckt
	var s0 := (CW - START_SIZE) / 2
	for cy in range(s0, s0 + START_SIZE):
		for cx in range(s0, s0 + START_SIZE):
			_gen_chunk(Vector2i(cx, cy), false)
	map_tex = ImageTexture.create_from_image(map_img)
	water_tex = ImageTexture.create_from_image(water_img)
	ground_tex = ImageTexture.create_from_image(ground_img)
	bio_tex = ImageTexture.create_from_image(bio_img)
	fog_tex = ImageTexture.create_from_image(fog_img)
	survey_circle(center, START_SURVEY_R if gen < 2 else 46.0, false)
	map_tex.update(map_img)
	if sv != null:
		sv.reset(center * float(T))


var _keep_hz := false


func _mk_noise(p_seed: int) -> void:
	_wn = FastNoiseLite.new()
	_wn.seed = p_seed
	_wn.frequency = 0.025
	_wn.fractal_octaves = 3
	_on = FastNoiseLite.new()
	_on.seed = p_seed + 7
	_on.frequency = 0.15
	_fn = FastNoiseLite.new()
	_fn.seed = p_seed + 11
	_fn.frequency = 0.035
	_pn = FastNoiseLite.new()
	_pn.seed = p_seed + 12
	_pn.frequency = 0.02
	_gn = FastNoiseLite.new()
	_gn.seed = p_seed + 21
	_gn.frequency = 0.011
	_gn.fractal_octaves = 3
	_gn2 = FastNoiseLite.new()
	_gn2.seed = p_seed + 22
	_gn2.frequency = 0.05
	_rn = FastNoiseLite.new()
	_rn.seed = p_seed + 23
	_rn.frequency = 0.018
	_rn.fractal_octaves = 2


func _calc_water(x: int, y: int) -> bool:
	if x < 2 or y < 2 or x >= W - 2 or y >= H - 2:
		return true
	var lim := map_limit()
	if maxf(absf(x - W / 2.0), absf(y - H / 2.0)) + _wn.get_noise_2d(x * 0.5, y * 0.5) * 14.0 > lim:
		return true
	var dx := x - W / 2.0
	var dy := y - H / 2.0
	if dx * dx + dy * dy < 196.0:
		return false
	return wet(x, y) > (0.32 if gen < 3 else 0.36)


## Nässe eines Ortes (ab 0.36 ist Wasser). Generator 4: Seen liegen in den Senken, nicht auf den Höhen
func wet(x: float, y: float) -> float:
	return _wn.get_noise_2d(x, y) - (land.dry(x, y) if gen >= 4 else 0.0)


## Generator 2: je 72er-Region höchstens ein Feld, dafür größer und ergiebiger. Zwischen den Feldern liegt viel Land.
const REGION2 := 72

func _region_patches2(r: Vector2i) -> Array:
	if _region_cache.has(r):
		return _region_cache[r]
	var arr := []
	var s := seed_value % 9973
	var h0 := _hash(r.x + 1000, r.y + 1000, 91 + s)
	if h0 % 100 < int(clampf(74.0 * res_mult(), 45.0, 95.0)):
		var hx := _hash(r.x + 1000, r.y + 1000, 92 + s)
		var hy := _hash(r.x + 1000, r.y + 1000, 93 + s)
		var c := Vector2(r.x * REGION2 + 15 + hx % (REGION2 - 30), r.y * REGION2 + 15 + hy % (REGION2 - 30))
		var d := c.distance_to(center())
		if d >= 62.0:
			var ht := _hash(r.x + 1000, r.y + 1000, 94 + s) % 100
			var t := Data.RES_IRON
			if ht >= 30:
				t = Data.RES_COPPER
			if ht >= 56:
				t = Data.RES_COAL
			if ht >= 80:
				t = Data.RES_STONE
			var h2 := _hash(r.x + 1000, r.y + 1000, 96 + s) % 100
			if d > 330.0 and h2 < 9:
				t = Data.RES_CRYSTAL
			elif d > 230.0 and h2 >= 14 and h2 < 23:
				t = Data.RES_URANIUM
			elif d > 90.0 and h2 >= 28 and h2 < 42:
				t = Data.RES_OIL
			var rad := 7.5 + float(hx % 700) / 100.0 + minf(d / 160.0, 4.0)
			if t == Data.RES_OIL:
				rad = 6.0 + float(hx % 400) / 100.0
			elif t >= Data.RES_URANIUM:
				rad *= 0.65
			var rich := 1.5 + minf(d / 90.0, 9.0)
			if gen >= 3:
				# jede Landschaft hat einen eigenen Rohstoff und eine Vorliebe
				var bk: int = land.biome_at(c.x, c.y)
				var hb := _hash(r.x + 1000, r.y + 1000, 98 + s) % 100
				if bk != 0 and hb < 38:
					t = [0, Data.RES_TITANIUM, Data.RES_CRYO, Data.RES_SULFUR, Data.RES_SPORE][bk]
					rad = minf(rad, 11.0)
				elif bk == 1 and hb < 70:
					t = Data.RES_IRON
					rich *= 1.6
				elif bk == 3 and hb < 62:
					t = Data.RES_COAL
				elif bk == 4 and hb < 58:
					t = Data.RES_COPPER
			arr.append({"c": c, "r": rad, "t": t, "rich": rich * res_mult()})
	_region_cache[r] = arr
	return arr


## Erzfelder einer 32er-Region (deterministisch aus dem Seed)
func _region_patches(r: Vector2i) -> Array:
	if gen >= 2:
		return _region_patches2(r)
	if _region_cache.has(r):
		return _region_cache[r]
	var arr := []
	var center := Vector2(W / 2.0, H / 2.0)
	var cnt := 0
	var h0 := _hash(r.x + 1000, r.y + 1000, 91 + seed_value % 997)
	if h0 % 100 < int(62.0 * clampf(res_mult(), 0.5, 1.5)):
		cnt = 1
		if h0 % 1000 < 110:
			cnt = 2
	for k in cnt:
		var hx := _hash(r.x + 1000, r.y + 1000, 92 + k * 5 + seed_value % 991)
		var hy := _hash(r.x + 1000, r.y + 1000, 93 + k * 5 + seed_value % 983)
		var c := Vector2(r.x * REGION + 4 + hx % (REGION - 8), r.y * REGION + 4 + hy % (REGION - 8))
		var d := c.distance_to(center)
		if d < 35.0:
			continue
		var ht := _hash(r.x + 1000, r.y + 1000, 94 + k * 5) % 100
		var t := Data.RES_IRON
		if ht >= 30:
			t = Data.RES_COPPER
		if ht >= 57:
			t = Data.RES_COAL
		if ht >= 82:
			t = Data.RES_STONE
		var lim := map_limit()
		var h2 := _hash(r.x + 1000, r.y + 1000, 96 + k * 7 + seed_value % 977) % 100
		if d > lim * 0.6 and h2 < 24:
			t = Data.RES_CRYSTAL
		elif d > lim * 0.4 and h2 >= 24 and h2 < 44:
			t = Data.RES_URANIUM
		elif d > 55.0 and h2 >= 44 and h2 < 62:
			t = Data.RES_OIL
		var rad := 5.0 + float(hx % 600) / 100.0 + minf(d / 120.0, 3.0)
		if t == Data.RES_OIL:
			rad = 4.0 + float(hx % 300) / 100.0
		elif t >= Data.RES_URANIUM:
			rad *= 0.7
		arr.append({"c": c, "r": rad, "t": t, "rich": (1.0 + d / 60.0) * res_mult()})
	_region_cache[r] = arr
	return arr


func _patches_for(c: Vector2i) -> Array:
	var x0 := c.x * CHUNK
	var y0 := c.y * CHUNK
	var rs := REGION if gen < 2 else REGION2
	var mg := 20.0 if gen < 2 else 34.0
	var r0 := Vector2i(floori((x0 - mg) / rs), floori((y0 - mg) / rs))
	var r1 := Vector2i(floori((x0 + CHUNK + mg) / rs), floori((y0 + CHUNK + mg) / rs))
	var res := []
	for p in _start_patches:
		res.append(p)
	for ry in range(r0.y, r1.y + 1):
		for rx in range(r0.x, r1.x + 1):
			for p in _region_patches(Vector2i(rx, ry)):
				var pc: Vector2 = p["c"]
				var pr: float = p["r"] * 1.6 + 2.0
				if pc.x + pr >= x0 and pc.x - pr <= x0 + CHUNK and pc.y + pr >= y0 and pc.y - pr <= y0 + CHUNK:
					res.append(p)
	return res


func _gen_chunk(c: Vector2i, emit := true) -> void:
	var ci := c.y * CW + c.x
	if chunk_state[ci] != 0:
		return
	var x0 := c.x * CHUNK
	var y0 := c.y * CHUNK
	var center := Vector2(W / 2.0, H / 2.0)
	for y in range(y0, y0 + CHUNK):
		for x in range(x0, x0 + CHUNK):
			water[y * W + x] = 1 if _calc_water(x, y) else 0
	# Gebirge und Höhlen
	var mts: Array = mountains.around(Rect2(x0, y0, CHUNK, CHUNK))
	var mf := PackedFloat32Array()
	var cave_pats := []
	if not mts.is_empty():
		mf.resize(CHUNK * CHUNK)
		for y in range(y0, y0 + CHUNK):
			for x in range(x0, x0 + CHUNK):
				var sm: Vector2 = mountains.sample(mts, x + 0.5, y + 0.5)
				mf[(y - y0) * CHUNK + x - x0] = sm.x
				var i := y * W + x
				if sm.x > -0.12:
					water[i] = 0
				if sm.x > 0.0:
					relief[i] = 2 if sm.y > 0.35 else 1
		for e in mts:
			for nd in e["m"]["nodes"]:
				var np: Vector2 = nd["p"]
				if np.x > x0 - 9 and np.x < x0 + CHUNK + 9 and np.y > y0 - 9 and np.y < y0 + CHUNK + 9:
					cave_pats.append({"c": np + Vector2(1.2, 0.8), "r": float(nd["r"]) * 0.62, "t": nd["t"], "rich": float(nd["rich"]) * res_mult(), "cave": true})
	# Höhenebenen und Landschaft
	var bw: Array = []
	var bio := 0
	if gen >= 3:
		land.fill_chunk(c)
		land.warm(x0 + 8, y0 + 8)
		bw.resize(CHUNK * CHUNK)
		# auf 4er-Raster rechnen und dazwischen mitteln (Ränder sind ohnehin weich)
		var cg := []
		for gy in 5:
			for gx in 5:
				cg.append(land.biome(x0 + gx * 4, y0 + gy * 4))
		for y in CHUNK:
			for x in CHUNK:
				var gx := x / 4
				var gy := y / 4
				var fx := (x % 4 + 0.5) / 4.0
				var fy := (y % 4 + 0.5) / 4.0
				var q: int = gy * 5 + gx
				var v: Vector4 = (cg[q] as Vector4).lerp(cg[q + 1], fx).lerp((cg[q + 5] as Vector4).lerp(cg[q + 6], fx), fy)
				bw[y * CHUNK + x] = v
				bmask[(y0 + y) * W + x0 + x] = land.main_of(v)
				if v.x > 0.5 and water[(y0 + y) * W + x0 + x] == 1:
					# in der Rostwüste gibt es nur wenige, kleine Wasserstellen
					if wet(x0 + x, y0 + y) < 0.50 and maxf(absf(x0 + x - center.x), absf(y0 + y - center.y)) < map_limit() - 20.0:
						water[(y0 + y) * W + x0 + x] = 0
	var pats := _patches_for(c)
	pats.append_array(cave_pats)
	var list := []
	for y in range(y0, y0 + CHUNK):
		for x in range(x0, x0 + CHUNK):
			var i := y * W + x
			var wet := water[i] == 1
			# Erz + Geröll-Rand um die Erzfelder
			var rubble := 0.0
			for p in pats:
				var pc: Vector2 = p["c"]
				var d := Vector2(x - pc.x, y - pc.y).length()
				var lim: float = float(p["r"]) * (0.85 + 0.35 * _on.get_noise_2d(x, y))
				var in_cave: bool = p.has("cave")
				if in_cave != (relief[i] == 2) or relief[i] == 1:
					continue
				if d < lim and not wet and res_type[i] == 0 and (gen < 3 or slope[i] != 2):
					if p["t"] == Data.RES_OIL:
						# Öl: einzelne Quellen statt geschlossener Felder
						if _hash(x, y, 17) % 7 == 0:
							res_type[i] = p["t"]
							res_amount[i] = int(lerpf(3000.0, 1200.0, d / maxf(lim, 0.01)) * float(p["rich"]))
						continue
					res_type[i] = p["t"]
					res_amount[i] = int(lerpf(1800.0, 350.0, d / maxf(lim, 0.01)) * float(p["rich"]))
				rubble = maxf(rubble, 1.0 - smoothstep(0.85, 1.45, d / maxf(lim, 0.01)))
			# Bodenarten
			var g1 := _gn.get_noise_2d(x, y)
			var g2 := _gn2.get_noise_2d(x, y)
			var rk := _rn.get_noise_2d(x, y)
			var dry := smoothstep(0.02, 0.3, g1 + g2 * 0.25)
			var dirt := smoothstep(0.38, 0.62, g2 * 0.8 - g1 * 0.3)
			var sand := smoothstep(-0.42, -0.6, g1 + g2 * 0.15)
			var grav := smoothstep(0.32, 0.5, rk + g2 * 0.12)
			grav = maxf(grav, rubble * 0.95)
			dirt = maxf(dirt, rubble * 0.55)
			var dc := Vector2(x, y).distance_to(center)
			if dc < 11.0:
				dirt = maxf(dirt, (1.0 - dc / 11.0) * 0.8)
			if gen >= 2:
				# rostrote, aufgewühlte Erde rund um die Absturzstelle
				dirt = maxf(dirt, smoothstep(21.0, 12.0, dc + g2 * 20.0) * 0.92)
			if not mf.is_empty():
				var f1 := mf[(y - y0) * CHUNK + x - x0]
				if f1 > -0.25:
					var scree := smoothstep(-0.22 if gen < 4 else -0.09, -0.02 if gen < 4 else 0.0, f1 + g2 * 0.08)
					grav = maxf(grav, scree)
					sand *= 1.0 - scree
					if relief[i] == 2:
						dirt = maxf(dirt, 0.35 + g2 * 0.6)
						grav = 0.75
			if gen >= 3:
				bio = bmask[i]
				var bv: Vector4 = bw[(y - y0) * CHUNK + x - x0]
				# Rostwüste: Sand und Geröll statt Wiese; Vulkan: Asche und Schlacke
				if bv.x > 0.01:
					sand = maxf(sand, bv.x * smoothstep(-0.35, 0.15, g1 + g2 * 0.5))
					dirt = maxf(dirt, bv.x)
					grav = maxf(grav, bv.x * smoothstep(0.05, 0.4, rk + g2 * 0.4))
				if bv.z > 0.01:
					dirt = maxf(dirt, bv.z)
					sand *= 1.0 - bv.z
					grav = maxf(grav, bv.z * smoothstep(-0.25, 0.25, rk + g2 * 0.5))
				if bv.w > 0.01:
					sand *= 1.0 - bv.w
					dirt = maxf(dirt, bv.w * 0.5)
				if bv.y > 0.01:
					sand *= 1.0 - bv.y * 0.6
				if slope[i] == 2:
					grav = maxf(grav, 0.75)
			var gi := i * 4
			gmask[gi] = int(dry * 255.0)
			gmask[gi + 1] = int(dirt * 255.0)
			gmask[gi + 2] = int(sand * 255.0)
			gmask[gi + 3] = int(grav * 255.0)
			# Bäume & Felsen
			if wet or res_type[i] != 0 or dc < (9.0 if gen < 2 else 13.0) or relief[i] != 0:
				continue
			var near_water := false
			for dv in Data.DIRS:
				if _calc_water(x + dv.x, y + dv.y):
					near_water = true
					break
			if near_water:
				continue
			var h := float(_hash(x, y, 3) % 10000) / 10000.0
			if gen >= 3:
				if slope[i] == 2:
					continue
				if bio != 0:
					var bd := _biome_deco(bio, h, x, y)
					if bd != NO_DECO:
						deco[i] = bd
						list.append(Vector2i(x, y))
					continue
			if grav > 0.55:
				if h > 0.965:
					deco[i] = 4 + _hash(x, y, 5) % 2
					list.append(Vector2i(x, y))
				continue
			if sand > 0.55:
				if h > 0.993:
					deco[i] = 4 + _hash(x, y, 5) % 2
					list.append(Vector2i(x, y))
				continue
			var f := _fn.get_noise_2d(x, y)
			var dens := 0.012
			if gen >= 4:
				# große Bäume: lichte Wälder, dazwischen weite Wiesen mit einzelnen Bäumen
				dens = 0.0035 + clampf((f - 0.24) * 0.62, 0.0, 0.15)
			elif f > 0.2:
				dens = clampf((f - 0.2) * 2.2, 0.0, 0.62)
			if dirt > 0.6:
				dens *= 0.3
			if h < dens:
				var v := _hash(x, y, 4) % 3
				if _pn.get_noise_2d(x, y) > 0.25:
					v = 3
				deco[i] = v
			elif h > 0.996:
				deco[i] = 4 + _hash(x, y, 5) % 2
			if deco[i] != NO_DECO:
				list.append(Vector2i(x, y))
	deco_chunks[c] = list
	hz.gen_chunk(c)
	for e in mts:
		# verschollene Ausrüstung in der tiefsten Kammer
		for nd in e["m"]["nodes"]:
			if nd.has("deep"):
				var lp: Vector2i = mountains.loot_spot(e["m"], nd)
				if lp.x >= 0 and chunk_of(lp) == c:
					hz.cave_loot(lp, _hash(lp.x, lp.y, 71) % 1000)
	if gen >= 2:
		var sw := scrap_pos()
		if chunk_of(sw) == c:
			hz.start_scrap(sw)
	chunk_state[ci] = 1
	_write_chunk_pixels(c)
	if emit:
		chunk_generated.emit(c)


# ---------------- Kartenfenster ----------------
# Die Texturen für den Boden decken nur WIN x WIN Kacheln rund um die Spielfigur ab und wiederholen sich:
# Kachel (x, y) liegt bei (x mod WIN, y mod WIN). So bleibt der Aufwand bei jeder Kartengröße gleich.
var win_owner := PackedInt32Array()      # Fensterplatz -> Nummer des Chunks, der dort liegt
var _win_c := Vector2i.ZERO
var _win_queue: Array = []
var _cb_min := Vector2i.ZERO             # erkundeter Bereich in Chunks
var _cb_max := Vector2i.ZERO


func _in_window(c: Vector2i) -> bool:
	return absi(c.x - _win_c.x) < WINC / 2 and absi(c.y - _win_c.y) < WINC / 2 or CW <= WINC


func focus_window(pos_tiles: Vector2) -> void:
	if CW <= WINC:
		return
	var c := Vector2i(int(pos_tiles.x) / CHUNK, int(pos_tiles.y) / CHUNK)
	if c != _win_c:
		var jump := maxi(absi(c.x - _win_c.x), absi(c.y - _win_c.y)) > 6
		_win_c = c
		_win_queue = []
		for y in range(maxi(0, c.y - WINC / 2 + 1), mini(CW, c.y + WINC / 2)):
			for x in range(maxi(0, c.x - WINC / 2 + 1), mini(CW, c.x + WINC / 2)):
				var ci := y * CW + x
				if chunk_state[ci] != 0 and win_owner[(y % WINC) * WINC + x % WINC] != ci:
					_win_queue.append(Vector2i(x, y))
		if jump:
			for q in _win_queue:
				_write_chunk_pixels(q)
			_win_queue = []
	for i in mini(6, _win_queue.size()):
		_write_chunk_pixels(_win_queue.pop_back())


## Pflanzen und Felsen der Landschaften
func _biome_deco(b: int, h: float, x: int, y: int) -> int:
	var f := _fn.get_noise_2d(x, y)
	var r := _hash(x, y, 5) % 100
	if gen >= 4 and h < 0.5:
		h *= 2.1                 # große Bäume stehen lichter
	match b:
		1:      # Rostwüste: vereinzelte Dornenbäume, viele Felsen
			if h < 0.012 + clampf((f - 0.30) * 0.35, 0.0, 0.10):
				return 6 if r < 60 else 7
			if h > 0.978:
				return 8
		2:      # Eis: gefrorene Haine, Eiskristalle
			if h < 0.010 + clampf((f - 0.18) * 0.9, 0.0, 0.30):
				return 9 if r < 65 else 10
			if h > 0.982:
				return 11
		3:      # Vulkan: verkohlte Stämme, Basaltsäulen
			if h < 0.008 + clampf((f - 0.32) * 0.4, 0.0, 0.10):
				return 12
			if h > 0.972:
				return 13
		4:      # Pilzwald: dicht
			if h < 0.030 + clampf((f + 0.05) * 0.85, 0.0, 0.34):
				return 14 if r < 45 else (15 if r < 78 else 16)
			if h > 0.994:
				return 4
	return NO_DECO


## Bodenhöhe an einem Punkt (Kacheln)
func height_at(p: Vector2) -> float:
	if gen < 3:
		return 0.0
	var x := clampi(floori(p.x), 0, W - 2)
	var y := clampi(floori(p.y), 0, H - 2)
	var i := y * W + x
	var a := hc[i]
	var b := hc[i + 1]
	var c := hc[i + W]
	var d := hc[i + W + 1]
	if a == b and a == c and a == d:
		return a
	var fx := p.x - x
	var fy := p.y - y
	return lerpf(lerpf(a, b, fx), lerpf(c, d, fx), fy)


func slope_at(t: Vector2i) -> int:
	return slope[t.y * W + t.x] if gen >= 3 and in_bounds(t) else 0


## Landschaft einer Kachel (terrain.gd: 0 Grasland, 1 Rost, 2 Eis, 3 Vulkan, 4 Pilze)
func biome_at(t: Vector2i) -> int:
	return bmask[t.y * W + t.x] if gen >= 3 and in_bounds(t) else 0


## Zugefrorener See der Eisregion: trägt Figur und Rover
func is_frozen(t: Vector2i) -> bool:
	return gen >= 3 and in_bounds(t) and water[t.y * W + t.x] == 1 and bmask[t.y * W + t.x] == 2


## Wasser, in dem man schwimmt (keine Lava, kein Eis)
func is_swim(t: Vector2i) -> bool:
	return in_bounds(t) and water[t.y * W + t.x] == 1 and (gen < 3 or not bmask[t.y * W + t.x] in [2, 3])


func is_lava(t: Vector2i) -> bool:
	return gen >= 3 and in_bounds(t) and water[t.y * W + t.x] == 1 and bmask[t.y * W + t.x] == 3


func _write_chunk_pixels(c: Vector2i) -> void:
	if not _in_window(c):
		return
	win_owner[(c.y % WINC) * WINC + c.x % WINC] = c.y * CW + c.x
	for y in range(c.y * CHUNK, c.y * CHUNK + CHUNK):
		for x in range(c.x * CHUNK, c.x * CHUNK + CHUNK):
			var i := y * W + x
			_update_map_pixel(x, y)
			water_img.set_pixel(x % WIN, y % WIN, Color(1, 1, 1) if water[i] == 1 else Color(0, 0, 0))
			var gi := i * 4
			ground_img.set_pixel(x % WIN, y % WIN, Color8(gmask[gi], gmask[gi + 1], gmask[gi + 2], gmask[gi + 3]))
			if gen >= 3:
				var bk := bmask[i]
				bio_img.set_pixel(x % WIN, y % WIN, Color(1.0 if bk == 1 else 0.0, 1.0 if bk == 2 else 0.0, 1.0 if bk == 3 else 0.0, 1.0 if bk == 4 else 0.0))
	tex_dirty = true


func _hash(x: int, y: int, k: int) -> int:
	var h := (x * 374761393 + y * 668265263 + k * 1442695041) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	return h ^ (h >> 16)


func _rebuild_deco_chunks() -> void:
	deco_chunks = {}
	for cy in CW:
		for cx in CW:
			if chunk_state[cy * CW + cx] == 0:
				continue
			var list := []
			for y in range(cy * CHUNK, cy * CHUNK + CHUNK):
				for x in range(cx * CHUNK, cx * CHUNK + CHUNK):
					if deco[y * W + x] != NO_DECO:
						list.append(Vector2i(x, y))
			deco_chunks[Vector2i(cx, cy)] = list


func _update_map_pixel(x: int, y: int) -> void:
	var i := y * W + x
	var t := res_type[i] if res_amount[i] > 0 and surveyed[i] == 1 else 0
	var lvl := clampf(float(res_amount[i]) / 1600.0, 0.0, 1.0)
	if win_owner[(y / CHUNK % WINC) * WINC + x / CHUNK % WINC] == (y / CHUNK) * CW + x / CHUNK:
		map_img.set_pixel(x % WIN, y % WIN, Color(t / 255.0, lvl, 0, 1))


## Bodenanteile einer Kachel: x = trockenes Gras, y = Erde, z = Sand, w = Geröll (0..1)
func ground_at(x: int, y: int) -> Vector4:
	var gi := (y * W + x) * 4
	return Vector4(gmask[gi], gmask[gi + 1], gmask[gi + 2], gmask[gi + 3]) / 255.0


# ================= Erkundung (Nebel des Krieges) =================
func chunk_of(t: Vector2i) -> Vector2i:
	return Vector2i(t.x / CHUNK, t.y / CHUNK)


func chunk_in_range(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < CW and c.y < CW


func is_charted(t: Vector2i) -> bool:
	if not in_bounds(t):
		return false
	return chunk_state[(t.y / CHUNK) * CW + t.x / CHUNK] == 2


func chunk_charted(c: Vector2i) -> bool:
	return chunk_in_range(c) and chunk_state[c.y * CW + c.x] == 2


func chart(c: Vector2i, instant := false) -> void:
	if not chunk_in_range(c):
		return
	var ci := c.y * CW + c.x
	if chunk_state[ci] == 0:
		_gen_chunk(c)
	if chunk_state[ci] == 2:
		return
	chunk_state[ci] = 2
	_cb_min = _cb_min.min(c)
	_cb_max = _cb_max.max(c)
	if instant:
		fog[ci] = 1.0
		fog_img.set_pixel(c.x, c.y, Color(1, 1, 1))
		tex_dirty = true
	else:
		_fading.append(ci)
	chunk_revealed.emit(c)


func chart_around(pos_tiles: Vector2, radius: float, instant := false) -> void:
	var pc := Vector2(pos_tiles.x / CHUNK, pos_tiles.y / CHUNK)
	var r := int(ceil(radius))
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var c := Vector2i(int(pc.x) + dx, int(pc.y) + dy)
			if (Vector2(c) + Vector2(0.5, 0.5)).distance_to(pc) <= radius:
				chart(c, instant)


## Jedes Frame mit der Position der Spielfigur (in Kacheln): Gelände vorausgenerieren,
## Chunks nacheinander aufdecken.
func update_exploration(pos_tiles: Vector2, dt: float) -> void:
	# In Höhlen deckt die Helmlampe Erz in der Nähe auf
	if is_cave(Vector2i(pos_tiles)):
		_cave_t -= dt
		if _cave_t <= 0.0:
			_cave_t = 0.35
			survey_circle(pos_tiles, 8.5)
	var pc := Vector2(pos_tiles.x / CHUNK, pos_tiles.y / CHUNK)
	var r := int(ceil(GEN_R))
	var budget := 2
	var best := Vector2i(-1, -1)
	var best_d := INF
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var c := Vector2i(int(pc.x) + dx, int(pc.y) + dy)
			if not chunk_in_range(c):
				continue
			var d := (Vector2(c) + Vector2(0.5, 0.5)).distance_to(pc)
			var st := chunk_state[c.y * CW + c.x]
			if st == 0 and d <= GEN_R and budget > 0:
				_gen_chunk(c)
				budget -= 1
				st = 1
			if st == 1 and d <= CHART_R and d < best_d:
				best_d = d
				best = c
	_chart_t -= dt
	if best.x >= 0 and _chart_t <= 0.0:
		chart(best)
		_chart_t = 0.07


func _update_fog(dt: float) -> void:
	if _fading.is_empty():
		return
	var keep := []
	for ci in _fading:
		fog[ci] = minf(1.0, fog[ci] + dt * 1.2)
		var v := fog[ci]
		fog_img.set_pixel(ci % CW, ci / CW, Color(v, v, v))
		if v < 1.0:
			keep.append(ci)
	_fading = keep
	tex_dirty = true


## Bereich (in Chunks), der bisher erkundet ist – für die Minikarte
func charted_bounds() -> Rect2i:
	var mn := _cb_min
	var mx := _cb_max
	if mx.x < 0:
		return Rect2i(CW / 2, CW / 2, 1, 1)
	return Rect2i(mn, mx - mn + Vector2i.ONE)


# ================= Abfragen =================
func in_bounds(t: Vector2i) -> bool:
	return t.x >= 0 and t.y >= 0 and t.x < W and t.y < H


var _cave_t := 0.0


## massiver Fels eines Berges
func is_rock(t: Vector2i) -> bool:
	return in_bounds(t) and relief[t.y * W + t.x] == 1


## begehbarer Höhlenboden unter einem Berg
func is_cave(t: Vector2i) -> bool:
	return in_bounds(t) and relief[t.y * W + t.x] == 2


func is_water(t: Vector2i) -> bool:
	return not in_bounds(t) or water[t.y * W + t.x] == 1


## Sichtbarer (per Sonar entdeckter) Rohstoff – alles, was Spieler und Maschinen nutzen
func resource_type(t: Vector2i) -> int:
	if not in_bounds(t):
		return 0
	var i := t.y * W + t.x
	return res_type[i] if res_amount[i] > 0 and surveyed[i] == 1 else 0


## Rohstoff unabhängig davon, ob er schon entdeckt wurde
func raw_resource_type(t: Vector2i) -> int:
	if not in_bounds(t):
		return 0
	var i := t.y * W + t.x
	return res_type[i] if res_amount[i] > 0 else 0


func is_surveyed(t: Vector2i) -> bool:
	return in_bounds(t) and surveyed[t.y * W + t.x] == 1


## Bodenschätze im Kreis aufdecken (Sonar). Gibt neu entdeckte Felder je Rohstoff zurück.
func survey_circle(c_tiles: Vector2, r: float, notify := true) -> Dictionary:
	var found := {}
	var seen_cave := false
	var x0 := maxi(0, int(floor(c_tiles.x - r)))
	var x1 := mini(W - 1, int(ceil(c_tiles.x + r)))
	var y0 := maxi(0, int(floor(c_tiles.y - r)))
	var y1 := mini(H - 1, int(ceil(c_tiles.y + r)))
	var r2 := r * r
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var dx := x + 0.5 - c_tiles.x
			var dy := y + 0.5 - c_tiles.y
			if dx * dx + dy * dy > r2:
				continue
			var i := y * W + x
			if surveyed[i] == 1:
				continue
			# nur erzeugte Chunks (sonst sind die Bodenschätze noch nicht bekannt)
			if chunk_state[(y / CHUNK) * CW + (x / CHUNK)] == 0:
				continue
			surveyed[i] = 1
			if gen >= 2 and relief[i] == 2:
				seen_cave = true
			if res_type[i] != 0 and res_amount[i] > 0:
				found[res_type[i]] = found.get(res_type[i], 0) + 1
				_update_map_pixel(x, y)
	if seen_cave or not found.is_empty():
		map_seen.emit(Rect2i(x0, y0, x1 - x0 + 1, y1 - y0 + 1))
	if not found.is_empty():
		map_dirty = true
		if notify:
			surveyed_area.emit(Rect2i(x0, y0, x1 - x0 + 1, y1 - y0 + 1))
	return found


func resource_amount(t: Vector2i) -> int:
	if not in_bounds(t):
		return 0
	return res_amount[t.y * W + t.x]


func deplete(t: Vector2i, n: int) -> void:
	var i := t.y * W + t.x
	var before := res_amount[i]
	res_amount[i] = maxi(0, res_amount[i] - n)
	if res_amount[i] == 0 or int(before / 400) != int(res_amount[i] / 400):
		_update_map_pixel(t.x, t.y)
		map_dirty = true
	if res_amount[i] == 0 and before > 0:
		ore_depleted.emit(t)


func deco_at(t: Vector2i) -> int:
	if not in_bounds(t):
		return NO_DECO
	return deco[t.y * W + t.x]


func remove_deco(t: Vector2i) -> void:
	if deco_at(t) == NO_DECO:
		return
	deco[t.y * W + t.x] = NO_DECO
	var ck := Vector2i(t.x / CHUNK, t.y / CHUNK)
	if deco_chunks.has(ck):
		deco_chunks[ck].erase(t)
	deco_removed.emit(t)


## Fläche freiräumen (Erz, Bäume, Wasser) – z. B. für das Raumschiff
func clear_area(p: Vector2i, s: Vector2i) -> void:
	for y in range(p.y, p.y + s.y):
		for x in range(p.x, p.x + s.x):
			var t := Vector2i(x, y)
			if not in_bounds(t):
				continue
			var i := y * W + x
			if res_amount[i] > 0:
				res_amount[i] = 0
				ore_depleted.emit(t)
			res_type[i] = 0
			remove_deco(t)
			if map_img:
				_update_map_pixel(x, y)
	map_dirty = map_img != null


func building_at(t: Vector2i):
	return grid.get(t, null)


## Windstärke: 1 = kräftiger Wind. Schwankt langsam, frischt bei Regen auf, bei Gewitter und Sandsturm stark.
## Hängt nur an der Spielzeit und am Wetter, ist also bei allen Mitspielern gleich
func wind() -> float:
	var s := float(seed_value % 997)
	var w := 0.62 + 0.24 * sin(time * 0.0105 + s) + 0.14 * sin(time * 0.031 + s * 1.7)
	var auf: float = {"rain": 0.85, "storm": 1.35, "sandstorm": 1.45}.get(hz.weather, 0.0)
	return lerpf(w, maxf(w, auf), hz.weather_k)


## Richtung, aus der der Wind kommt (Winkel in der Ebene); im Mittel dieselbe, in die sich die Bäume neigen
func wind_from() -> float:
	return PI + 0.40 + 0.38 * sin(time * 0.0072 + float(seed_value % 31))


func daylight() -> float:
	if not Settings.day_night:
		return 1.0
	var ph := fmod(time, DAY_LENGTH) / DAY_LENGTH
	return clampf(cos(ph * TAU) * 2.0 + 1.2, 0.0, 1.0)


# ================= Bauen =================
func footprint(type: String, p: Vector2i, d: int) -> Array:
	var s := Data.building_size(type, d)
	var r := []
	for x in s.x:
		for y in s.y:
			r.append(p + Vector2i(x, y))
	return r


func can_place(type: String, p: Vector2i, d: int) -> String:
	var fp := footprint(type, p, d)
	if gen >= 3:
		# am Hang steht ein Gebäude auf einem Betonsockel, solange der Boden darunter nicht zu ungleich ist
		var lo := INF
		var hi := -INF
		for t in fp:
			if not in_bounds(t):
				continue
			if slope[t.y * W + t.x] == 2:
				return "Zu steil – hier ist eine Klippe"
			for o in [Vector2(0.02, 0.02), Vector2(0.98, 0.02), Vector2(0.02, 0.98), Vector2(0.98, 0.98)]:
				var h := height_at(Vector2(t) + o)
				lo = minf(lo, h)
				hi = maxf(hi, h)
		if hi - lo > 1.8:
			return "Der Boden ist hier zu uneben"
	for t in fp:
		if not is_charted(t):
			return "Unerforschtes Gebiet"
		if is_water(t):
			return "Hier ist Lava" if is_lava(t) else ("Hier ist ein zugefrorener See" if is_frozen(t) else "Hier ist Wasser")
		if is_rock(t):
			return "Hier ist massiver Fels"
		if grid.has(t):
			return "Platz belegt"
		if deco_at(t) != NO_DECO:
			return "Baum oder Fels im Weg – mit Rechtsklick entfernen"
		var ft: String = hz.blocked_text(t)
		if ft != "":
			return ft
	if type == "offshore_pump":
		var front: Vector2i = p + Data.DIRS[d]
		if not is_water(front) or not in_bounds(front):
			return "Muss mit der Vorderseite am Wasser stehen"
		if is_lava(front):
			return "Das ist Lava, kein Wasser"
	if type == "pumpjack":
		var oil := false
		for t in fp:
			if resource_type(t) == Data.RES_OIL:
				oil = true
		if not oil:
			return "Keine Ölquelle unter der Ölpumpe"
	if Data.is_drill(type):
		var a := Rect2i(p, Data.building_size(type, d)).grow(Data.drill_ring(type))
		var ok := false
		for y in range(a.position.y, a.end.y):
			for x in range(a.position.x, a.end.x):
				ok = ok or Data.res_minable(resource_type(Vector2i(x, y)), "electric" if type == "electric_drill" else "burner")
		if not ok:
			return "Keine Ressourcen unter dem Bohrer"
	return ""


## Gebäude, das durch Darüberbauen von type an p ersetzt würde (gleiche Bauart, gleiche Fläche), sonst null
func upgradable(type: String, p: Vector2i, d: int):
	var b = building_at(p)
	if b == null or b.type == type or b.pos != p or not Data.same_kind(b.type, type):
		return null
	return b


## Aufrüsten: ersetzt b durch type und übernimmt Richtung und Inhalt. Gibt zurück, was der Bauende erhält.
func upgrade(b, type: String, d: int) -> Dictionary:
	var st: Dictionary = b.save_state()
	var had: Dictionary = b.contents()
	var hurt: float = b.hp / maxf(1.0, b.max_hp())
	var refund := {b.type: 1}
	var dir: int = d if Data.is_flat_belt(type) else b.dir
	_unplace(b)
	var n = place(type, b.pos, dir)
	n.load_state(st)
	n.hp = n.max_hp() * hurt
	# was im neuen Gebäude keinen Platz hat (z. B. Kohle aus dem Steinofen), geht zurück
	var now: Dictionary = n.contents()
	for k in had:
		var rest: int = int(had[k]) - int(now.get(k, 0))
		if rest > 0:
			refund[k] = int(refund.get(k, 0)) + rest
	return refund


func place(type: String, p: Vector2i, d: int, p_size := Vector2i.ZERO):
	var b = SCRIPTS[type].new()
	b.setup(type, p, d, self, p_size)
	buildings.append(b)
	if type.begins_with("hypertube"):
		tubes.append(b)
		tube_rev += 1
	order_dirty = true
	for t in b.tiles():
		grid[t] = b
	if b.is_consumer() or b.is_generator() or type == "pole":
		power.dirty = true
	if type == "pipe" or b.has_fluids():
		fluids.dirty = true
	fluids.dirty = true
	if Data.is_belt(type):
		belts_dirty = true
	tiles_changed.emit(Rect2i(b.pos, b.size))
	return b


func remove(b) -> Dictionary:
	var refund: Dictionary = b.contents()
	refund[b.type] = refund.get(b.type, 0) + 1
	if b.type == "teleport_belt" or b.type.begins_with("hypertube"):
		b.unlink()
	_unplace(b)
	return refund


func _unplace(b) -> void:
	for t in b.tiles():
		grid.erase(t)
	buildings.erase(b)
	if b.type.begins_with("hypertube"):
		b.unlink()
		tubes.erase(b)
		tube_rev += 1
	order_dirty = true
	power.dirty = true
	fluids.dirty = true
	belts_dirty = true
	tiles_changed.emit(Rect2i(b.pos, b.size))


func inv_count(item: String) -> int:
	return inventory.get(item, 0)


func inv_add(item: String, n: int) -> void:
	inventory[item] = inventory.get(item, 0) + n
	if inventory[item] <= 0:
		inventory.erase(item)


func on_produced(item: String, n: int) -> void:
	produced[item] = produced.get(item, 0) + n
	if item != "power":
		stat_add(item, n)
	_check_goals()


# ================= Statistik (Produktion pro Minute, Strom) =================
const STAT_BUCKET := 5.0        # Sekunden je Messfenster
const STAT_N := 720             # = 1 Stunde
var stats := {}                 # Gegenstand -> PackedInt32Array(STAT_N)
var stat_supply := PackedFloat32Array()
var stat_demand := PackedFloat32Array()
var _stat_cur := -1
var _stat_acc := Vector3.ZERO   # Summe Angebot, Bedarf, Anzahl Proben


func _stat_advance() -> void:
	var cur := int(time / STAT_BUCKET)
	if stat_supply.size() != STAT_N:
		stat_supply.resize(STAT_N)
		stat_demand.resize(STAT_N)
	if _stat_cur < 0:
		_stat_cur = cur
	if cur == _stat_cur:
		return
	# abgeschlossenes Fenster: Strom-Mittelwert eintragen
	var i_old := _stat_cur % STAT_N
	if _stat_acc.z > 0.0:
		stat_supply[i_old] = _stat_acc.x / _stat_acc.z
		stat_demand[i_old] = _stat_acc.y / _stat_acc.z
	_stat_acc = Vector3.ZERO
	var steps := mini(cur - _stat_cur, STAT_N)
	for k in range(1, steps + 1):
		var i := (_stat_cur + k) % STAT_N
		for item in stats:
			stats[item][i] = 0
		stat_supply[i] = 0.0
		stat_demand[i] = 0.0
	_stat_cur = cur


func stat_add(item: String, n: int) -> void:
	if not stats.has(item):
		var a := PackedInt32Array()
		a.resize(STAT_N)
		stats[item] = a
	if _stat_cur < 0:
		_stat_advance()
	stats[item][_stat_cur % STAT_N] += n


## Menge der letzten `window` Sekunden, hochgerechnet auf pro Minute
func stat_rate(item: String, window: float) -> float:
	if not stats.has(item) or _stat_cur < 0:
		return 0.0
	var k := clampi(int(window / STAT_BUCKET), 1, STAT_N)
	var a: PackedInt32Array = stats[item]
	var sum := 0
	for j in k:
		sum += a[(_stat_cur - j + STAT_N * 4) % STAT_N]
	var span := (k - 1) * STAT_BUCKET + fmod(time, STAT_BUCKET)
	return float(sum) / maxf(span, STAT_BUCKET) * 60.0


## Verlauf: n Werte (älteste zuerst), je Wert über `per` Messfenster summiert
func stat_series(item: String, n: int, per: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(n)
	if _stat_cur < 0:
		return out
	for i in n:
		var v := 0.0
		for j in per:
			var idx := (_stat_cur - ((n - 1 - i) * per + j) + STAT_N * 8) % STAT_N
			if item == "#supply":
				v += stat_supply[idx]
			elif item == "#demand":
				v += stat_demand[idx]
			elif stats.has(item):
				v += stats[item][idx]
		out[i] = v / float(per) if item.begins_with("#") else v
	return out


func _check_goals() -> void:
	while goals_done < Data.GOALS.size():
		var g: Dictionary = Data.GOALS[goals_done]
		if produced.get(g["item"], 0) >= int(g["count"]):
			goals_done += 1
			goal_reached.emit(g["text"])
			Sfx.play("goal_done", 0.8, 0.0, 0.5)
		else:
			break


# ================= Forschung =================
func reset_research() -> void:
	unlocked = {}
	for r in Data.START_UNLOCKED:
		unlocked[r] = true
	researched = {}
	research_units = {}
	current_research = ""
	_recalc_bonuses()


func is_unlocked(recipe: String) -> bool:
	return unlocked.has(recipe) or not Data.tech_of.has(recipe)


func bonus(kind: String) -> float:
	return bonuses.get(kind, 0.0)


func _recalc_bonuses() -> void:
	bonuses = {}
	for t in researched:
		var b: Dictionary = Data.TECHS[t].get("bonus", {})
		for k in b:
			bonuses[k] = bonuses.get(k, 0.0) + b[k]


func ship_bonus() -> float:
	if ship_ref != null and ship_ref.progress_frac() >= 0.5:
		return 0.2
	return 0.0


## Forschungstempo-Faktor (ohne Module)
func research_speed() -> float:
	return _research_speed


func tech_available(id: String) -> bool:
	if researched.has(id):
		return false
	for p in Data.TECHS[id]["pre"]:
		if not researched.has(p):
			return false
	return true


func start_research(id: String) -> bool:
	if not tech_available(id):
		return false
	current_research = id
	return true


func research_progress(id: String) -> float:
	return float(research_units.get(id, 0)) / float(Data.TECHS[id]["cost"])


func research_unit_done() -> void:
	var cur := current_research
	if cur == "":
		return
	research_units[cur] = research_units.get(cur, 0) + 1
	if research_units[cur] >= int(Data.TECHS[cur]["cost"]):
		_complete(cur)


func _complete(id: String) -> void:
	var before := hotbar_size()
	Sfx.play("research_done", 0.8, 0.0, 0.5)
	researched[id] = true
	for r in Data.TECHS[id]["unlocks"]:
		unlocked[r] = true
	if current_research == id:
		current_research = ""
	_recalc_bonuses()
	on_produced("research_" + id, 1)
	message.emit("Forschung abgeschlossen: " + Data.TECHS[id]["name"])
	if hotbar_size() > before:
		message.emit("Schnellleiste: neuer Platz freigeschaltet!")


# ================= Schnellleiste =================
## Freie Plätze: 6 zu Beginn, +1 je 3 abgeschlossene Forschungen (max. 12)
func hotbar_size() -> int:
	return mini(Data.HOTBAR_MAX, Data.HOTBAR_BASE + researched.size() / Data.HOTBAR_PER_TECHS)


func default_hotbar() -> void:
	hotbar = []
	for i in Data.HOTBAR_MAX:
		hotbar.append(Data.HOTBAR[i] if i < Data.HOTBAR_BASE else "")


## Gegenstand in Platz i legen (steht er schon woanders, tauschen die Plätze)
func hotbar_set(i: int, id: String) -> void:
	var old: String = hotbar[i]
	var j := hotbar.find(id)
	hotbar[i] = id
	if j >= 0 and j != i:
		hotbar[j] = old


# ================= Simulation =================
func simulate(dt: float) -> void:
	time += dt
	tick_no += 1
	_research_speed = 1.0 + bonus("research") + ship_bonus()
	if belts_dirty:
		belts_dirty = false
		for b in buildings:
			if Data.is_belt(b.type):
				b.update_curve()
		belt_version += 1
		order_dirty = true
	if order_dirty:
		_order_buildings()
	power.update(dt)
	fluids.update(dt)
	_stat_advance()
	var sup := 0.0
	var dem := 0.0
	for n in power.networks:
		sup += minf(n["supply"], n["demand"])
		dem += n["demand"]
	_stat_acc += Vector3(sup, dem, 1.0)
	for b in tick_order:
		if b.stun > 0.0:
			b.stun -= dt
			b.working = false
			continue
		if b.hit_t > 0.0:
			b.hit_t -= dt
		elif b.hp < b.full_hp and b.hp > 0.0:
			b.hp = minf(b.full_hp, b.hp + dt * 2.0)
		b.tick(dt)
		if b.wear < 1.0:
			b.wear += dt * (0.00037 if b.working else 0.0000555)
	hz.simulate(dt, not Net.is_client())


## Reihenfolge der Simulation: Bänder vom Ziel zum Anfang, damit vor jedem Teil schon Platz gemacht ist
## (sonst fließt auf langen Strecken weniger, als das Band schafft), danach alle übrigen Gebäude.
func _order_buildings() -> void:
	order_dirty = false
	tick_order = []
	var rest := []
	var done := {}
	for b in buildings:
		if not Data.is_belt(b.type):
			rest.append(b)
			continue
		var chain := []
		var c = b
		while c != null and not done.has(c):
			done[c] = true
			chain.append(c)
			c = c.next_belt()
		chain.reverse()
		tick_order.append_array(chain)
	tick_order.append_array(rest)


func _process(delta: float) -> void:
	if fog_img != null:
		_update_fog(delta)
	if sv != null and map_img != null:
		sv.tick(delta)
	if map_dirty or tex_dirty:
		map_dirty = false
		map_tex.update(map_img)
	if tex_dirty:
		tex_dirty = false
		water_tex.update(water_img)
		ground_tex.update(ground_img)
		bio_tex.update(bio_img)
		fog_tex.update(fog_img)


# ================= Zeichnen =================
func _visible_buildings() -> Array:
	var vis := []
	for b in buildings:
		if view_rect.intersects(b.rect_px()):
			vis.append(b)
	return vis


func _visible_deco() -> Array:
	var r := []
	var c0 := Vector2i(floori(view_rect.position.x / (T * CHUNK)), floori(view_rect.position.y / (T * CHUNK)))
	var c1 := Vector2i(floori(view_rect.end.x / (T * CHUNK)), floori(view_rect.end.y / (T * CHUNK)))
	for cy in range(c0.y, c1.y + 1):
		for cx in range(c0.x, c1.x + 1):
			var ck := Vector2i(cx, cy)
			if deco_chunks.has(ck):
				r.append_array(deco_chunks[ck])
	return r


func _deco_rect(t: Vector2i, v: int) -> Rect2:
	var s := 0.85 + float(_hash(t.x, t.y, 9) % 100) / 330.0
	var sz := (86.0 if v < 4 else 50.0) * s
	var jitter := Vector2(float(_hash(t.x, t.y, 7) % 9) - 4.0, float(_hash(t.x, t.y, 8) % 9) - 4.0)
	var ctr := Vector2(t * T) + Vector2(16, 12 if v < 4 else 16) + jitter
	return Rect2(ctr - Vector2(sz, sz) * 0.5, Vector2(sz, sz))


func _draw_deco(c: CanvasItem, t: Vector2i, v: int, shadow: bool) -> void:
	var r := _deco_rect(t, v)
	var ang := float(_hash(t.x, t.y, 6) % 628) / 100.0 if v == 3 else (float(_hash(t.x, t.y, 6) % 60) - 30.0) / 100.0
	var ctr := r.get_center() + (Vector2(9, 7) if shadow else Vector2.ZERO)
	c.draw_set_transform(ctr, ang, Vector2.ONE)
	c.draw_texture_rect(Gfx.nature[v], Rect2(-r.size * 0.5, r.size), false, Color(0, 0, 0, 0.32) if shadow else Color.WHITE)
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_entities() -> void:
	var c := entity_layer
	var vis := _visible_buildings()
	var dvis := _visible_deco()
	# 1. Bänder & Gegenstände
	for b in vis:
		if Data.is_belt(b.type):
			b.draw(c)
	for b in vis:
		if Data.is_belt(b.type):
			b.draw_items(c)
	# 2. Schatten
	for t in dvis:
		var v := deco[t.y * W + t.x]
		_draw_deco(c, t, v, true)
	for b in vis:
		if not Data.is_belt(b.type):
			b.draw_shadow(c)
	# 3. Gebäude
	for b in vis:
		if not Data.is_belt(b.type) and b.type != "inserter" and b.type != "pole":
			b.draw(c)
	for b in vis:
		if b.type == "inserter":
			b.draw(c)
	# Spielfigur
	if player_cb.is_valid():
		player_cb.call(c)
	# 4. Bäume & Felsen
	for t in dvis:
		_draw_deco(c, t, deco[t.y * W + t.x], false)
	# 5. Masten & Leitungen
	for b in vis:
		if b.type == "pole":
			b.draw(c)
	_draw_wires(c)
	# 6. Rauch
	for b in vis:
		b.draw_fx(c)


func _draw_wires(c: CanvasItem) -> void:
	for link in power.links:
		var p = link[0]
		var q = link[1]
		var a: Array = p.anchors()
		var b: Array = q.anchors()
		var mid: Vector2 = (a[0] + b[0]) * 0.5
		if not view_rect.grow(200).has_point(mid):
			continue
		for k in 2:
			_catenary(c, a[k], b[k])


func _catenary(c: CanvasItem, a: Vector2, b: Vector2) -> void:
	var pts := PackedVector2Array()
	var shadow := PackedVector2Array()
	var sag := a.distance_to(b) * 0.08
	for i in 11:
		var t := i / 10.0
		var p := a.lerp(b, t) + Vector2(0, sag * 4.0 * t * (1.0 - t))
		pts.append(p)
		shadow.append(p + Vector2(10, 12) + Vector2(4, 6) * 4.0 * t * (1.0 - t))
	c.draw_polyline(shadow, Color(0, 0, 0, 0.13), 1.5, true)
	c.draw_polyline(pts, Color(0.35, 0.2, 0.1, 0.95), 1.3, true)


func _draw_glow() -> void:
	var night := 1.0 - daylight()
	for b in _visible_buildings():
		b.draw_glow(glow_layer, night)


func _draw_overlay() -> void:
	if overlay_cb.is_valid():
		overlay_cb.call(overlay_layer)


# ================= Speichern / Laden =================
func to_dict() -> Dictionary:
	var bl := []
	for b in buildings:
		var sd: Dictionary = b.save_state()
		if b.hp < b.max_hp():
			sd["_hp"] = b.hp
		if b.wear > 0.01:
			sd["_wear"] = snappedf(b.wear, 0.001)
		bl.append({"type": b.type, "x": b.pos.x, "y": b.pos.y, "dir": b.dir, "s": sd})
	return {
		"version": 3,
		"small_drills": true,
		"seed": seed_value,
		"opts": opts,
		"time": time,
		"chunks": Marshalls.raw_to_base64(chunk_state),
		"amounts": Marshalls.raw_to_base64(_chunk_data(true)),
		"deco": Marshalls.raw_to_base64(_chunk_data(false)),
		"inventory": inventory,
		"produced": produced,
		"goals_done": goals_done,
		"buildings": bl,
		"researched": researched.keys(),
		"hotbar": hotbar,
		"research_units": research_units,
		"current_research": current_research,
		"hazards": hz.to_dict(),
		"suit": suit,
		"markers": markers,
		"my_markers": my_markers,
		"tasks": tasks,
		"surveyed": Marshalls.raw_to_base64(surveyed.compress(FileAccess.COMPRESSION_DEFLATE)),
		"bots": sv.to_array(),
	}


func clear_buildings() -> void:
	suit = ["", "", "", ""]
	markers = []
	my_markers = []
	tasks = []
	buildings = []
	tubes = []
	tube_rev += 1
	order_dirty = true
	grid = {}
	power.dirty = true
	fluids.dirty = true
	belts_dirty = true


## Ressourcen bzw. Bäume aller erzeugten Chunks hintereinander (Chunk-Reihenfolge)
func _chunk_data(amounts: bool) -> PackedByteArray:
	var out := PackedByteArray()
	var ia := PackedInt32Array()
	for ci in CW * CW:
		if chunk_state[ci] == 0:
			continue
		var cx := ci % CW
		var cy := ci / CW
		for y in range(cy * CHUNK, cy * CHUNK + CHUNK):
			for x in range(cx * CHUNK, cx * CHUNK + CHUNK):
				if amounts:
					ia.append(res_amount[y * W + x])
				else:
					out.append(deco[y * W + x])
	return ia.to_byte_array() if amounts else out


func from_dict(d: Dictionary) -> bool:
	if int(d.get("version", 1)) < 3 or not d.has("chunks"):
		return false
	clear_buildings()
	var o: Dictionary = d.get("opts", {})
	opts = {"mode": str(o.get("mode", "normal")), "map": str(o.get("map", "large")), "res": str(o.get("res", "normal")), "gen": int(o.get("gen", 1)), "aura": int(o.get("aura", 99)), "seen_bio": int(o.get("seen_bio", 0))}
	hz.from_dict_pre(d.get("hazards", {}))
	_keep_hz = true
	generate(int(d["seed"]), false)
	time = float(d.get("time", 0.0))
	if d.has("surveyed"):
		var sb := Marshalls.base64_to_raw(str(d["surveyed"])).decompress(W * H, FileAccess.COMPRESSION_DEFLATE)
		if sb.size() == W * H:
			surveyed = sb
	else:
		surveyed.fill(1)     # Spielstand von vor dem Sonar: alles bleibt sichtbar
	sv.from_array(d.get("bots", []))
	var cs := Marshalls.base64_to_raw(str(d["chunks"]))
	var amts := Marshalls.base64_to_raw(str(d["amounts"])).to_int32_array()
	var dd := Marshalls.base64_to_raw(str(d["deco"]))
	if cs.size() != CW * CW:
		return false
	var kk := 0
	for ci in CW * CW:
		if cs[ci] == 0:
			continue
		var c := Vector2i(ci % CW, ci / CW)
		_gen_chunk(c, false)
		for y in range(c.y * CHUNK, c.y * CHUNK + CHUNK):
			for x in range(c.x * CHUNK, c.x * CHUNK + CHUNK):
				if kk < amts.size():
					res_amount[y * W + x] = amts[kk]
				if kk < dd.size():
					deco[y * W + x] = dd[kk]
				kk += 1
		if cs[ci] == 2:
			chunk_state[ci] = 2
			_cb_min = _cb_min.min(c)
			_cb_max = _cb_max.max(c)
			fog[ci] = 1.0
			fog_img.set_pixel(c.x, c.y, Color(1, 1, 1))
		_write_chunk_pixels(c)
	_rebuild_deco_chunks()
	map_tex.update(map_img)
	water_tex.update(water_img)
	ground_tex.update(ground_img)
	bio_tex.update(bio_img)
	fog_tex.update(fog_img)
	inventory = {}
	for k in d.get("inventory", {}):
		inventory[str(k)] = int(d["inventory"][k])
	produced = {}
	for k in d.get("produced", {}):
		produced[str(k)] = int(d["produced"][k])
	goals_done = int(d.get("goals_done", 0))
	reset_research()
	if d.has("hotbar"):
		var hb: Array = d["hotbar"]
		for i in mini(hb.size(), Data.HOTBAR_MAX):
			hotbar[i] = str(hb[i])
	for t in d.get("researched", []):
		if Data.TECHS.has(str(t)):
			researched[str(t)] = true
			for r in Data.TECHS[str(t)]["unlocks"]:
				unlocked[r] = true
	var ru: Dictionary = d.get("research_units", {})
	for k in ru:
		research_units[str(k)] = int(ru[k])
	current_research = str(d.get("current_research", ""))
	if current_research != "" and not Data.TECHS.has(current_research):
		current_research = ""
	_recalc_bonuses()
	if Data.big and not d.has("small_drills"):
		_shrink_drills(d.get("buildings", []))
	for bd in d.get("buildings", []):
		var type := str(bd["type"])
		if not SCRIPTS.has(type):
			continue
		var sd: Dictionary = bd.get("s", {})
		var sz: Array = sd.get("sz", [])
		var b = place(type, Vector2i(int(bd["x"]), int(bd["y"])), int(bd["dir"]), Vector2i(int(sz[0]), int(sz[1])) if sz.size() == 2 else Vector2i.ZERO)
		b.load_state(sd)
		if sd.has("_hp"):
			b.hp = float(sd["_hp"])
		if sd.has("_wear"):
			b.wear = float(sd["_wear"])
	hz.from_dict_post(d.get("hazards", {}))
	suit = ["", "", "", ""]
	var su: Array = d.get("suit", [])
	for i in mini(su.size(), 4):
		suit[i] = str(su[i])
	markers = Markers.clean_all(d.get("markers", []))
	my_markers = Markers.clean_all(d.get("my_markers", []))
	tasks = []
	_task_id = 1
	for t in d.get("tasks", []):
		tasks.append({"id": int(t["id"]), "text": str(t["text"]), "done": bool(t["done"]), "by": str(t.get("by", ""))})
		_task_id = maxi(_task_id, int(t["id"]) + 1)
	power.dirty = true
	fluids.dirty = true
	belts_dirty = true
	return true


## Spielstände mit den früheren großen Bohrern: verkleinern, ohne dass eine Fabrik stehen bleibt.
## Der kleine Bohrer rückt an die alte Ausgabekante, Ausgabefeld und Abbaubereich bleiben gleich.
## Würde er dabei den Strommast oder einen zuliefernden Greifarm verlieren, behält er seine alte Größe.
func _shrink_drills(list: Array) -> void:
	var poles := []
	var feeds := {}          # Felder, auf die Greifarme und andere Bohrer ablegen
	for bd in list:
		var t := str(bd["type"])
		var p := Vector2i(int(bd["x"]), int(bd["y"]))
		var dr: Vector2i = Data.DIRS[int(bd["dir"])]
		if t == "pole":
			poles.append(p)
		elif Data.is_inserter(t):
			feeds[p + dr] = true
		elif Data.is_drill(t):
			feeds[_front(p, Data.old_drill_size(t), int(bd["dir"]))] = true
	for bd in list:
		var t := str(bd["type"])
		if not Data.is_drill(t):
			continue
		var dir := int(bd["dir"])
		var old := Rect2i(Vector2i(int(bd["x"]), int(bd["y"])), Data.old_drill_size(t))
		var sz: Vector2i = Data.building_size(t, dir)
		# so verschieben, dass das Ausgabefeld dasselbe bleibt
		var neu := Rect2i(old.position + _front(old.position, old.size, dir) - _front(old.position, sz, dir), sz)
		var keep := false
		for f in feeds:
			keep = keep or (old.has_point(f) and not neu.has_point(f))
		if t == "electric_drill":
			var had := false
			var has := false
			for q in poles:
				var area := Rect2i(q - Vector2i(2, 2), Vector2i(5, 5))
				had = had or area.intersects(old)
				has = has or area.intersects(neu)
			keep = keep or (had and not has)
		if not bd.has("s"):
			bd["s"] = {}
		if keep:
			bd["s"]["sz"] = [old.size.x, old.size.y]
			continue
		var ar := old.grow(1) if t == "electric_drill" else old
		bd["s"]["area"] = [ar.position.x, ar.position.y, ar.size.x, ar.size.y]
		bd["x"] = neu.position.x
		bd["y"] = neu.position.y


## Ausgabefeld einer Maschine (wie building.gd front_tile)
static func _front(p: Vector2i, s: Vector2i, dir: int) -> Vector2i:
	match dir:
		0: return Vector2i(p.x + s.x, p.y + (s.y - 1) / 2)
		1: return Vector2i(p.x + s.x / 2, p.y + s.y)
		2: return Vector2i(p.x - 1, p.y + s.y / 2)
		_: return Vector2i(p.x + (s.x - 1) / 2, p.y - 1)

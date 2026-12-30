extends Node2D
## Spielwelt: Karte, Ressourcen, Bäume, Gebäude, Simulation, Zeichnen, Speichern.

## Die Welt entsteht wie in Factorio: Chunk für Chunk aus dem Startwert, sobald jemand in die Nähe kommt,
## und nur erzeugte Chunks liegen im Speicher. Neue Welten haben keinen Rand (endless); die alten Größen
## bleiben für Spielstände erhalten, die schon an ihrer Küste waren.
var W := 768                   # Nennmaß: legt die Absturzstelle fest, bei Welten mit Rand auch deren Größe
const T := 32
const CHUNK := 16
var CW := 48                   # Nennmaß in Chunks
var endless := false           # ohne Rand; LIMIT ist nur die Grenze der Rechengenauigkeit
const LIMIT := 65536           # Kacheln ab der Absturzstelle (rund 130 km in jede Richtung)
var lo := 0                    # gültige Kacheln: lo <= x, y < hi
var hi := 768
const WIN := 768               # Kantenlänge der Kartentexturen: Fenster, das mit der Spielfigur wandert
const WINC := WIN / CHUNK
const START_SIZE := 16         # Startgebiet in Chunks (256 x 256 Kacheln)
const CHART_R := 2.7           # Aufdeck-Radius um die Spielfigur (Chunks)
const GEN_R := 6.4             # Vorausgenerierung (Chunks)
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
	"vertical_belt": preload("res://scripts/buildings/vertical.gd"),
	"fast_vertical_belt": preload("res://scripts/buildings/vertical.gd"),
	"express_vertical_belt": preload("res://scripts/buildings/vertical.gd"),
	"hyper_vertical_belt": preload("res://scripts/buildings/vertical.gd"),
	"container": preload("res://scripts/buildings/container.gd"),
	"habitat": preload("res://scripts/buildings/wohnhaus.gd"),
	"greenhouse": preload("res://scripts/buildings/assembler.gd"),
	"field": preload("res://scripts/buildings/assembler.gd"),
	"nursery": preload("res://scripts/buildings/umwelt.gd"),
	"water_works": preload("res://scripts/buildings/umwelt.gd"),
	"air_works": preload("res://scripts/buildings/umwelt.gd"),
	"weather_tower": preload("res://scripts/buildings/umwelt.gd"),
	"feeder": preload("res://scripts/buildings/umwelt.gd"),
	"road": preload("res://scripts/buildings/stadt.gd"),
	"car": preload("res://scripts/buildings/stadt.gd"),
	"car_park": preload("res://scripts/buildings/stadt.gd"),
	"bus_stop": preload("res://scripts/buildings/stadt.gd"),
	"bus_depot": preload("res://scripts/buildings/stadt.gd"),
	"park": preload("res://scripts/buildings/stadt.gd"),
	"cafe": preload("res://scripts/buildings/stadt.gd"),
	"market": preload("res://scripts/buildings/stadt.gd"),
	"house": preload("res://scripts/buildings/wohnhaus.gd"),
	"bed": preload("res://scripts/buildings/moebel.gd"),
	"table": preload("res://scripts/buildings/moebel.gd"),
	"kitchen": preload("res://scripts/buildings/moebel.gd"),
	"house_plant": preload("res://scripts/buildings/moebel.gd"),
	"supply_depot": preload("res://scripts/buildings/versorgung.gd"),
	"landing_site": preload("res://scripts/buildings/landeplatz.gd"),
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
	"assembler_2": preload("res://scripts/buildings/assembler.gd"),
	"assembler_3": preload("res://scripts/buildings/assembler.gd"),
	"electric_drill_2": preload("res://scripts/buildings/drill.gd"),
	"launch_pad": preload("res://scripts/buildings/startrampe.gd"),
	"chest": preload("res://scripts/buildings/chest.gd"),
	"pole": preload("res://scripts/buildings/pole.gd"),
	"medium_pole": preload("res://scripts/buildings/pole.gd"),
	"big_pole": preload("res://scripts/buildings/pole.gd"),
	"substation": preload("res://scripts/buildings/pole.gd"),
	"power_switch": preload("res://scripts/buildings/schalter.gd"),
	"accumulator": preload("res://scripts/buildings/speicher.gd"),
	"fluid_tank": preload("res://scripts/buildings/tank.gd"),
	"pipe_tunnel": preload("res://scripts/buildings/rohrtunnel.gd"),
	"pipe_riser": preload("res://scripts/buildings/steigrohr.gd"),
	"belt_lift": preload("res://scripts/buildings/lift.gd"),
	"nuclear_reactor": preload("res://scripts/buildings/reaktor.gd"),
	"steam_turbine": preload("res://scripts/buildings/turbine.gd"),
	"rail_pylon": preload("res://scripts/buildings/rail.gd"),
	"rail_station": preload("res://scripts/buildings/fernlager.gd"),
	"truck_station": preload("res://scripts/buildings/fernlager.gd"),
	"drone_port": preload("res://scripts/buildings/fernlager.gd"),
	"recycler": preload("res://scripts/buildings/verwerter.gd"),
	"generator": preload("res://scripts/buildings/generator.gd"),
	"shredder": preload("res://scripts/buildings/furnace.gd"),
	"bale_press": preload("res://scripts/buildings/furnace.gd"),
	"fermenter": preload("res://scripts/buildings/assembler.gd"),
	"bio_plant": preload("res://scripts/buildings/bio_plant.gd"),
	"solar_panel": preload("res://scripts/buildings/solar.gd"),
	"wind_turbine": preload("res://scripts/buildings/wind.gd"),
	"freight_yard": preload("res://scripts/buildings/frachthof.gd"),
	"apartment": preload("res://scripts/buildings/wohnhaus.gd"),
	"ark": preload("res://scripts/buildings/wohnhaus.gd"),
	"monument": preload("res://scripts/buildings/stadt.gd"),
	"ferris_wheel": preload("res://scripts/buildings/stadt.gd"),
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
	"drone_hub": preload("res://scripts/buildings/drohnenzentrale.gd"),
	"service_station": preload("res://scripts/buildings/wartung.gd"),
	"sensor": preload("res://scripts/buildings/fuehler.gd"),
	"logic_unit": preload("res://scripts/buildings/logik.gd"),
	"signal_lamp": preload("res://scripts/buildings/signalleuchte.gd"),
	"missile_turret": preload("res://scripts/buildings/turret.gd"),
	"lightning_rod": preload("res://scripts/buildings/lightning_rod.gd"),
	"rover": preload("res://scripts/buildings/rover.gd"),
}
const FluidScript := preload("res://scripts/fluids.gd")
const HazardScript := preload("res://scripts/hazards.gd")
var fluids = null
var hz = null           # Wracks, Smog, Nester, Kreaturen, Wetter
var game_ref = null     # main.gd bzw. server.gd
const PowerScript := preload("res://scripts/power.gd")

signal vor_neu                       # gleich wird die Welt ausgetauscht: Hintergrundaufgaben erst zu Ende rechnen lassen
signal goal_reached(text: String)
signal message(text: String)
signal deco_removed(t: Vector2i)
signal deco_added(t: Vector2i)
signal ore_depleted(t: Vector2i)
signal chunk_revealed(c: Vector2i)
signal tiles_changed(r: Rect2i)
signal ore_changed(t: Vector2i)
signal floor_changed(r: Rect2i)       # Bodenplatte gelegt oder entfernt
signal map_seen(r: Rect2i)            # Minikarte in diesem Bereich auffrischen
signal surveyed_area(r: Rect2i)       # Sonar hat Bodenschätze in diesem Bereich aufgedeckt

var belt_version := 0
var tick_no := 0               # Nummer des Simulationsschritts

var seed_value := 0
# Spieleinstellungen (beim Start gewählt, im Spielstand gespeichert)
## gen = Fassung des Weltgenerators: 1 = kleine Karte, 2 = große Karte mit Gebirgen, 3 = dazu Höhenebenen und Landschaften,
## 4 = weite Hügel, 5 = Seen gehören ganz zu einer Landschaft
var opts := {"mode": "normal", "map": "large", "res": "normal", "gen": 3, "endless": false}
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


func mode() -> String:
	return str(opts.get("mode", "normal"))


func map_limit() -> float:
	if endless:
		return LIMIT - 40.0
	return float((MAP_LIMIT if gen < 2 else MAP_LIMIT2).get(opts.get("map", "large"), 372 if gen < 2 else 1176))


func center() -> Vector2:
	return Vector2(W / 2.0, W / 2.0)


## So viel stärker ist die Welt weit draußen: 0 im Umkreis von gut einem Kilometer, danach langsam steigend
func far_level(t: Vector2) -> float:
	return maxf(0.0, t.distance_to(center()) - 700.0) / 700.0 if endless else 0.0


## abgebrochenes Metall neben der Absturzstelle: erstes Ziel von AURA
func scrap_pos() -> Vector2i:
	return Vector2i(W / 2 - 8, W / 2 + 6) if gen < 3 else Vector2i(W / 2 - 9, W / 2 + 8)


func ship_pos() -> Vector2i:
	return Vector2i(W / 2 - 3, W / 2 - 2) if gen < 3 else Vector2i(W / 2 - 5, W / 2 - 3)


func res_mult() -> float:
	return float(RES_MULT.get(opts.get("res", "normal"), 1.0))
var time := 0.0
var res_type := PackedByteArray()
var res_amount := PackedInt32Array()
var water := PackedByteArray()
var deco := PackedByteArray()        # 0-3 Bäume, 4-5 Felsen, 255 nichts
var deco_chunks := {}                # Vector2i -> Array[Vector2i]

var buildings: Array = []
var tuerme: Array = []           # Containerstapel und Vertikalbänder: so hoch, dass die Maus sie selbst treffen muss
var tubes: Array = []            # Stationen und Stützen der Hypertube
var rails: Array = []            # Stützen und Bahnhöfe der Magnetbahn
var rail_rev := 0                # zählt hoch, wenn sich an den Gleisen etwas ändert
var fernorte: Array = []         # Bahnhöfe, LKW-Stationen, Drohnenhäfen
var fern = null                  # Züge, LKW, Drohnen (fern/fern.gd)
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
var bio_img: Image                      # Anteile Wüste, Eis, Vulkan, Pilzwald
var bio_tex: ImageTexture
var fog_img: Image
var fog_tex: ImageTexture
var tex_dirty := false
var gmask := PackedByteArray()          # je Kachel 4 Byte Bodenanteile
var surveyed := PackedByteArray()       # je Kachel 1 = per Sonar erkundet (Bodenschätze sichtbar)
const START_SURVEY_R := 26.0            # Bordscanner der AURORA: Umkreis der Absturzstelle
var sv = null                           # Sonar-Roboter (survey.gd)
var bau = null                          # Hallenteile (bau/bauwerk.gd)
var tiere = null                        # freundliche Tiere und Partner (tiere/tiere.gd)
var heimat = null                       # Bewohner und Schiffe im Modus „Neue Heimat“ (heimat/heimat.gd), sonst null
# Speicher: Jeder erzeugte Chunk bekommt einen Platz (slot); alle Felder je Kachel liegen dort als Block von
# 256 Werten hintereinander. Platz 0 ist der leere Chunk für alles, was es noch nicht gibt.
var slots := {}                         # Chunk -> Platz
var slot_c: Array[Vector2i] = []        # Platz -> Chunk
var cstate := PackedByteArray()         # je Platz: 0 = nicht erzeugt, 1 = erzeugt (verdeckt), 2 = aufgedeckt
var touched := PackedByteArray()        # je Platz: 1 = verändert (Abbau, Fällen, Sonar) – nur das wird gespeichert
var fog := PackedFloat32Array()         # je Platz: 0 verdeckt … 1 aufgedeckt
const HS := 17                          # Eckhöhen je Chunk und Achse (Ränder doppelt)
var stored := {}                        # geladene, aber noch nicht wieder erzeugte Chunks: [Zustand, Mengen, Pflanzen, Sonar]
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
var terrain_mat: ShaderMaterial

var view_rect := Rect2()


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
	bau = preload("res://scripts/bau/bauwerk.gd").new()
	fern = preload("res://scripts/fern/fern.gd").new()
	fern.setup(self)
	sig.world = self
	tiere = preload("res://scripts/tiere/tiere.gd").new()
	tiere.world = self
	bau.world = self
	tiles_changed.connect(bau.around_changed)
	floor_changed.connect(func(q: Rect2i): map_seen.emit(q))


# ================= Kartengenerierung (chunkweise, bei endless ohne Rand) =================
func _set_size() -> void:
	gen = int(opts.get("gen", 2))
	Data.heimat_setzen(opts.get("spiel", "") == "heimat")
	heimat = null
	if Data.heimat:
		heimat = preload("res://scripts/heimat/heimat.gd").new()
		heimat.setup(self)
	endless = bool(opts.get("endless", false)) and gen >= 2
	W = 768 if gen < 2 else int(MAP_SIZE2.get(opts.get("map", "large"), 2432))
	CW = W / CHUNK
	lo = W / 2 - LIMIT if endless else 0
	hi = W / 2 + LIMIT if endless else W


func generate(p_seed: int, _build_tex := true, p_stored := {}) -> void:
	_stop_jobs()
	vor_neu.emit()
	seed_value = p_seed
	_set_size()
	win_owner.resize(WINC * WINC)
	win_owner.fill(-1)
	_win_c = Vector2i(CW / 2, CW / 2)
	_win_queue = []
	_cb_min = Vector2i(1 << 30, 1 << 30)
	_cb_max = Vector2i(-(1 << 30), -(1 << 30))
	stored = p_stored
	if stored.is_empty():
		alt_chunks = {}
	for c in stored:
		if stored[c][0] == 2:
			_cb_min = _cb_min.min(c)
			_cb_max = _cb_max.max(c)
	# neue Objekte, erst fertig eingerichtet eingesetzt: Hintergrundaufgaben der Ansicht laufen noch mit den alten
	var mt := preload("res://scripts/mountains.gd").new()
	mt.world = self
	mt.setup(p_seed)
	mountains = mt
	Data.set_scale(gen)
	var ld := preload("res://scripts/terrain.gd").new()
	ld.world = self
	ld.setup(p_seed)
	land = ld
	_clear_slots()
	deco_chunks = {}
	default_hotbar()
	_fading = []
	_region_cache = {}
	_chart_t = 0.0
	_mk_noise(p_seed)
	if not _keep_hz:
		hz.setup()
	_keep_hz = false
	var rng := RandomNumberGenerator.new()
	rng.seed = p_seed
	var center: Vector2 = self.center()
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
	fog_img = Image.create_empty(WINC, WINC, false, Image.FORMAT_L8)
	# Startgebiet in der Größe der ersten Karte, aber noch verdeckt
	var s0 := (CW - START_SIZE) / 2
	var need := []
	for cy in range(s0, s0 + START_SIZE):
		for cx in range(s0, s0 + START_SIZE):
			need.append(Vector2i(cx, cy))
	await _ensure_sanft(need, 0.45, 0.60)
	map_tex = ImageTexture.create_from_image(map_img)
	water_tex = ImageTexture.create_from_image(water_img)
	ground_tex = ImageTexture.create_from_image(ground_img)
	bio_tex = ImageTexture.create_from_image(bio_img)
	fog_tex = ImageTexture.create_from_image(fog_img)
	survey_circle(center, START_SURVEY_R if gen < 2 else 46.0, false)
	map_tex.update(map_img)
	if sv != null:
		sv.reset(center * float(T))


# ---------------- Speicherplätze ----------------
static func _block(n: int, v: int) -> PackedByteArray:
	var a := PackedByteArray()
	a.resize(n)
	a.fill(v)
	return a


func _clear_slots() -> void:
	slots = {}
	slot_c = [Vector2i(1 << 30, 1 << 30)]
	cstate = PackedByteArray([0])
	touched = PackedByteArray([0])
	fog = PackedFloat32Array([0.0])
	relief = _block(256, 0)
	slope = _block(256, 0)
	bmask = _block(256, 0)
	res_type = _block(256, 0)
	water = _block(256, 0)
	surveyed = _block(256, 0)
	deco = _block(256, NO_DECO)
	gmask = _block(1024, 0)
	res_amount = PackedInt32Array()
	res_amount.resize(256)
	res_amount.fill(0)
	hc = PackedFloat32Array()
	hc.resize(HS * HS)
	hc.fill(0.0)


## Platz einer Kachel in den Feldern; Unbekanntes liegt im leeren Chunk (nur lesen!)
func ix(x: int, y: int) -> int:
	return (int(slots.get(Vector2i(x >> 4, y >> 4), 0)) << 8) | ((y & 15) << 4) | (x & 15)


# ---------------------------------------------------------------- Stockwerke
## Maschinen auf Decken und Dächern stehen im selben Kachelraster, nur um einen großen Betrag nach Osten verschoben:
## Jede Deckenhöhe hat ihren eigenen Streifen. So gelten alle Nachbarschaften (Bänder, Greifarme, Rohre) ohne Änderung
## auch oben. Streifen 0 ist der Boden. unten() rechnet auf die wirkliche Kachel zurück, oben() auf einen Streifen.
const Schacht := preload("res://scripts/bau/schacht.gd")
const ET_BIT := 18
const ET_HALB := 1 << 17
const ET_STUFE := 0.05           # Höhenraster der Streifen
const ET_NULL := 20.0            # Streifen 1 liegt knapp über dieser Tiefe


static func etage(t: Vector2i) -> int:
	return (t.x + ET_HALB) >> ET_BIT


static func unten(t: Vector2i) -> Vector2i:
	return Vector2i(t.x - (((t.x + ET_HALB) >> ET_BIT) << ET_BIT), t.y)


static func oben(t: Vector2i, e: int) -> Vector2i:
	return Vector2i(t.x - (((t.x + ET_HALB) >> ET_BIT) << ET_BIT) + (e << ET_BIT), t.y)


## Streifen für eine Deckenhöhe
static func et_von(y: float) -> int:
	return clampi(roundi((y + ET_NULL) / ET_STUFE), 1, 4000)


## Decke (Platte, Flachdach), auf der die Kachel t eines Streifens liegt; {} = hier ist keine
func decke(t: Vector2i) -> Dictionary:
	var e := etage(t)
	if e == 0:
		return {}
	for p in bau.tiles.get(unten(t), []):
		var d: Dictionary = bau.def(p)
		if d["art"] == "platte" and not d.get("aufsatz", false) and absf(bau.top_at(p, 0, 0) - e * ET_STUFE + ET_NULL) < 0.04:
			return p
	return {}


## Fußhöhe eines Streifens an dieser Kachel
func et_y(t: Vector2i) -> float:
	var p := decke(t)
	return bau.top_at(p, 0, 0) if not p.is_empty() else etage(t) * ET_STUFE - ET_NULL


var oben_an := {}                # wirkliche Kachel -> [Gebäude auf Decken darüber]


## Alle Gebäude über einer wirklichen Kachel, das am Boden zuerst
func alle_an(t: Vector2i) -> Array:
	var g = grid.get(t)
	if oben_an.is_empty() or not oben_an.has(t):
		return [g] if g != null else []
	return ([g] if g != null and not g in oben_an[t] else []) + oben_an[t]


## Das Wrack belegt den ganzen Platz, den es einnimmt. Was in älteren Spielständen schon dort steht, bleibt stehen: es
## wird nach dem Schiff geladen und nimmt sich seine Kacheln zurück.
func _schiff_platz(b) -> void:
	var f: Rect2i = Data.schiff_feld(b.center_px() / 32.0)
	for y in range(f.position.y, f.end.y):
		for x in range(f.position.x, f.end.x):
			var t := Vector2i(x, y)
			if in_bounds(t) and not grid.has(t) and not is_water(t):
				grid[t] = b
				remove_deco(t)


func _eintragen(b) -> void:
	for t in b.tiles():
		grid[t] = b
		if t.x >= ET_HALB:
			var u := unten(t)
			if not oben_an.has(u):
				oben_an[u] = []
			if not b in oben_an[u]:
				oben_an[u].append(b)
	if b.type in Data.SCHACHT:
		b._belegt = b.tiles()


func _austragen(b, l: Array) -> void:
	for t in l:
		if grid.get(t) == b:
			grid.erase(t)
		if t.x >= ET_HALB:
			var u := unten(t)
			if oben_an.has(u):
				oben_an[u].erase(b)
				if oben_an[u].is_empty():
					oben_an.erase(u)


## Förderlift oder Steigrohr reicht jetzt bis auf ein anderes Stockwerk
func umlegen(b, alt: Array) -> void:
	_austragen(b, alt)
	_eintragen(b)
	belts_dirty = true
	fluids.dirty = true


## Gebäude, auf dessen Höhe jemand steht (fuss = Höhe der Füße)
func gebaeude_bei(t: Vector2i, fuss: float):
	if not oben_an.is_empty() and oben_an.has(t):
		for b in oben_an[t]:
			if absf(fuss - b.fuss_y()) < 0.5:
				return b
		var g = grid.get(t)
		return g if g != null and fuss < g.fuss_y() + 1.5 else null
	return grid.get(t)


## Was eine Maschine auf einer Decke braucht: überall denselben Boden, freien Platz, keine Säulen oder Treppen
func _oben_error(type: String, p: Vector2i, d: int) -> String:
	if type in Data.NUR_BODEN:
		return "%s steht nur auf dem Boden" % Data.item_name(type)
	var fp := footprint(type, p, d)
	var fuss := et_y(p)
	var in_r := Rect2i(p, Data.building_size(type, d))
	for t: Vector2i in fp:
		if decke(t).is_empty():
			return "Hier fehlt die Decke unter der Maschine"
		if grid.has(t):
			return "Platz belegt"
		for q in bau.tiles.get(unten(t), []):
			var dq: Dictionary = bau.def(q)
			var z := float(q["z"])
			if dq["art"] == "platte" and not dq.get("aufsatz", false):
				continue
			if dq.get("haengt", false) or (dq.get("dach", false) and dq["art"] == "schraeg" and z > fuss + 1.2):
				continue
			if z < fuss + 0.9 and z + float(bau.height(q)) > fuss + 0.08:
				return "Hier steht: " + str(dq["name"])
		for q in [t - Vector2i(1, 0), t - Vector2i(0, 1)]:
			if in_r.has_point(q) and bau.wand_bei(unten(t), unten(q), fuss) != null:
				return "Eine Wand steht im Weg"
	return ""


## Eine Decke ist weg: Was darauf stand, stürzt ab und wird zum Wiederaufbau vorgemerkt
func decke_weg(p: Dictionary) -> void:
	if oben_an.is_empty():
		return
	for q in oben_auf(p):
		var b = grid.get(q)
		if b != null and decke(q).is_empty():
			geist_dazu(b.type, b.pos, b.dir, b.alles_einstellung())
			_unplace(b)


## Belegte Kacheln auf einer Decke
func oben_auf(p: Dictionary) -> Array:
	var out := []
	var e := et_von(bau.top_at(p, 0, 0))
	for t in bau.cells(p):
		if oben_an.has(t):
			for k in [e - 1, e, e + 1]:
				if grid.has(oben(t, k)):
					out.append(oben(t, k))
	return out


func ixt(t: Vector2i) -> int:
	if t.x >= ET_HALB:
		t = unten(t)
	return (int(slots.get(Vector2i(t.x >> 4, t.y >> 4), 0)) << 8) | ((t.y & 15) << 4) | (t.x & 15)


func state_of(c: Vector2i) -> int:
	return cstate[slots.get(c, 0)]


## Chunk dieser Kachel vollständig speichern (dort ist etwas anders als frisch erzeugt)
func touch(t: Vector2i) -> void:
	var s: int = slots.get(chunk_of(t), 0)
	if s > 0:
		touched[s] = 1


var _keep_hz := false


func _noise(sd: int, f: float, oct := 0) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = sd
	n.frequency = f
	if oct > 0:
		n.fractal_octaves = oct
	return n


func _mk_noise(p_seed: int) -> void:
	_wn = _noise(p_seed, 0.025, 3)
	_on = _noise(p_seed + 7, 0.15)
	_fn = _noise(p_seed + 11, 0.035)
	_pn = _noise(p_seed + 12, 0.02)
	_gn = _noise(p_seed + 21, 0.011, 3)
	_gn2 = _noise(p_seed + 22, 0.05)
	_rn = _noise(p_seed + 23, 0.018, 2)


func _calc_water(x: int, y: int) -> bool:
	if x < lo + 2 or y < lo + 2 or x >= hi - 2 or y >= hi - 2:
		return true
	var lim := map_limit()
	if maxf(absf(x - W / 2.0), absf(y - W / 2.0)) + _wn.get_noise_2d(x * 0.5, y * 0.5) * 14.0 > lim:
		return true
	var dx := x - W / 2.0
	var dy := y - W / 2.0
	if dx * dx + dy * dy < 196.0:
		return false
	return wet(x, y) > (0.32 if gen < 3 else 0.36)


## Nässe eines Ortes (ab 0.36 ist Wasser). Generator 4: Seen liegen in den Senken, nicht auf den Höhen
## Generator 5: dazu nie quer über die Grenze zwischen Wasser, Eis und Lava
func wet(x: float, y: float) -> float:
	var v: float = _wn.get_noise_2d(x, y) - (land.dry(x, y) if gen >= 4 else 0.0)
	if gen >= 5 and v > 0.22:
		v = lerpf(v, 0.22, land.trennung(x, y))
	return v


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
			if endless and d > 640.0:
				# je weiter draußen, desto größer und ergiebiger – ohne Obergrenze
				rad += minf((d - 640.0) / 1500.0, 2.5)
				rich += maxf(0.0, d - 810.0) / 260.0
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
	var center: Vector2 = self.center()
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


# Ein Chunk entsteht in drei Schritten: Zutaten sammeln (Hauptthread), rechnen (beliebiger Thread, nur lesend),
# einsetzen (Hauptthread). So wächst die Welt im Hintergrund, ohne dass das Bild stockt.
func _prep(c: Vector2i) -> Dictionary:
	var x0 := c.x * CHUNK
	var y0 := c.y * CHUNK
	var rect := Rect2(x0, y0, CHUNK, CHUNK)
	var mts: Array = mountains.around(rect)
	var pats := _patches_for(c)
	for e in mts:
		for nd in e["m"]["nodes"]:
			var np: Vector2 = nd["p"]
			if np.x > x0 - 9 and np.x < x0 + CHUNK + 9 and np.y > y0 - 9 and np.y < y0 + CHUNK + 9:
				pats.append({"c": np + Vector2(1.2, 0.8), "r": float(nd["r"]) * 0.62, "t": nd["t"], "rich": float(nd["rich"]) * res_mult(), "cave": true})
	if gen >= 3:
		land.warm(x0 + 8, y0 + 8)
	return {"c": c, "mts": mts, "pats": pats, "wide": land.mts_for(rect) if gen >= 3 else []}


func _near_water(x: int, y: int) -> bool:
	return _calc_water(x + 1, y) or _calc_water(x - 1, y) or _calc_water(x, y + 1) or _calc_water(x, y - 1)


func _calc(q: Dictionary) -> Dictionary:
	var c: Vector2i = q["c"]
	var x0 := c.x * CHUNK
	var y0 := c.y * CHUNK
	var center: Vector2 = self.center()
	var c_water := _block(256, 0)
	var c_relief := _block(256, 0)
	var c_bio := _block(256, 0)
	var c_res := _block(256, 0)
	var c_deco := _block(256, NO_DECO)
	var c_mask := _block(1024, 0)
	var c_amt := PackedInt32Array()
	c_amt.resize(256)
	c_amt.fill(0)
	for k in 256:
		if _calc_water(x0 + (k & 15), y0 + (k >> 4)):
			c_water[k] = 1
	# Gebirge und Höhlen
	var mts: Array = q["mts"]
	var mf := PackedFloat32Array()
	if not mts.is_empty():
		mf.resize(256)
		for k in 256:
			var sm: Vector2 = mountains.sample(mts, x0 + (k & 15) + 0.5, y0 + (k >> 4) + 0.5)
			mf[k] = sm.x
			if sm.x > -0.12:
				c_water[k] = 0
			if sm.x > 0.0:
				c_relief[k] = 2 if sm.y > 0.35 else 1
	# Höhenebenen und Landschaft
	var bw: Array = []
	var bio := 0
	var hs: Array = []
	var c_slope := PackedByteArray()
	if gen >= 3:
		hs = land.fill_chunk(c, q["wide"])
		c_slope = hs[1]
		bw.resize(256)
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
				var g: int = gy * 5 + gx
				var v: Vector4 = (cg[g] as Vector4).lerp(cg[g + 1], fx).lerp((cg[g + 5] as Vector4).lerp(cg[g + 6], fx), fy)
				var k := y * CHUNK + x
				bw[k] = v
				c_bio[k] = land.main_of(v)
				if v.x > 0.5 and c_water[k] == 1:
					# in der Wüste gibt es nur wenige, kleine Wasserstellen
					if wet(x0 + x, y0 + y) < 0.50 and maxf(absf(x0 + x - center.x), absf(y0 + y - center.y)) < map_limit() - 20.0:
						c_water[k] = 0
	var pats: Array = q["pats"]
	for i in 256:
		var x := x0 + (i & 15)
		var y := y0 + (i >> 4)
		var is_wet := c_water[i] == 1
		# Erz + Geröll-Rand um die Erzfelder
		var rubble := 0.0
		for p in pats:
			var pc: Vector2 = p["c"]
			var d := Vector2(x - pc.x, y - pc.y).length()
			var lim: float = float(p["r"]) * (0.85 + 0.35 * _on.get_noise_2d(x, y))
			var in_cave: bool = p.has("cave")
			if in_cave != (c_relief[i] == 2) or c_relief[i] == 1:
				continue
			if d < lim and not is_wet and c_res[i] == 0 and (gen < 3 or c_slope[i] != 2):
				if p["t"] == Data.RES_OIL:
					# Öl: einzelne Quellen statt geschlossener Felder
					if _hash(x, y, 17) % 7 == 0:
						c_res[i] = p["t"]
						c_amt[i] = int(lerpf(3000.0, 1200.0, d / maxf(lim, 0.01)) * float(p["rich"]))
					continue
				c_res[i] = p["t"]
				c_amt[i] = int(lerpf(1800.0, 350.0, d / maxf(lim, 0.01)) * float(p["rich"]))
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
			var f1 := mf[i]
			if f1 > -0.25:
				var scree := smoothstep(-0.22 if gen < 4 else -0.09, -0.02 if gen < 4 else 0.0, f1 + g2 * 0.08)
				grav = maxf(grav, scree)
				sand *= 1.0 - scree
				if c_relief[i] == 2:
					dirt = maxf(dirt, 0.35 + g2 * 0.6)
					grav = 0.75
		if gen >= 3:
			bio = c_bio[i]
			var bv: Vector4 = bw[i]
			# Wüste: Sand und Geröll statt Wiese; Vulkan: Asche und Schlacke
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
			if c_slope[i] == 2:
				grav = maxf(grav, 0.75)
		var gi := i * 4
		c_mask[gi] = int(dry * 255.0)
		c_mask[gi + 1] = int(dirt * 255.0)
		c_mask[gi + 2] = int(sand * 255.0)
		c_mask[gi + 3] = int(grav * 255.0)
		# Bäume & Felsen
		if is_wet or c_res[i] != 0 or dc < (9.0 if gen < 2 else 13.0) or c_relief[i] != 0:
			continue
		var h := float(_hash(x, y, 3) % 10000) / 10000.0
		var put := NO_DECO
		if gen >= 3 and c_slope[i] == 2:
			continue
		if gen >= 3 and bio != 0:
			put = _biome_deco(bio, h, x, y)
		elif grav > 0.55:
			if h > 0.965:
				put = 4 + _hash(x, y, 5) % 2
		elif sand > 0.55:
			if h > 0.993:
				put = 4 + _hash(x, y, 5) % 2
		else:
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
				put = 3 if _pn.get_noise_2d(x, y) > 0.25 else _hash(x, y, 4) % 3
			elif h > 0.996:
				put = 4 + _hash(x, y, 5) % 2
		if put != NO_DECO and not _near_water(x, y):
			c_deco[i] = put
		elif gen >= 3:
			c_deco[i] = _unterholz(bio, x, y, dirt, sand, grav, dc)
	return {"water": c_water, "relief": c_relief, "bio": c_bio, "res": c_res, "amt": c_amt, "deco": c_deco, "mask": c_mask, "slope": c_slope, "hc": hs[0] if gen >= 3 else PackedFloat32Array()}


func _commit(q: Dictionary, d: Dictionary) -> void:
	var c: Vector2i = q["c"]
	if slots.has(c):
		return
	var s := slot_c.size()
	var o := s << 8
	slot_c.append(c)
	slots[c] = s
	cstate.append(0)
	touched.append(0)
	fog.append(0.0)
	water.append_array(d["water"])
	relief.append_array(d["relief"])
	res_type.append_array(d["res"])
	res_amount.append_array(d["amt"])
	deco.append_array(d["deco"])
	gmask.append_array(d["mask"])
	surveyed.append_array(_Z256)
	if gen >= 3:
		bmask.append_array(d["bio"])
		slope.append_array(d["slope"])
		hc.append_array(d["hc"])
	_list_deco(c, o)
	hz.gen_chunk(c)
	for e in q["mts"]:
		# verschollene Ausrüstung in der tiefsten Kammer
		for nd in e["m"]["nodes"]:
			if nd.has("deep"):
				var lp = mountains.loot_spot(e["m"], nd)
				if lp != null and chunk_of(lp) == c:
					hz.cave_loot(lp, _hash(lp.x, lp.y, 71) % 1000)
	if gen >= 2:
		var sw := scrap_pos()
		if chunk_of(sw) == c and heimat == null:
			hz.start_scrap(sw)
	hz.apply_meteors(c)
	cstate[s] = 1
	var old = stored.get(c)
	if old != null:
		# Chunk aus dem Spielstand: Abbau, gefällte Bäume und Sonar wiederherstellen
		stored.erase(c)
		if old.size() > 1:
			touched[s] = 1
			var am: PackedInt32Array = old[1]
			var de: PackedByteArray = old[2]
			var su: PackedByteArray = old[3]
			var alt := alt_chunks.has(c)
			for k in 256:
				res_amount[o + k] = am[k]
				# Spielstand von vor dem Unterholz: was dort wächst, kommt jetzt dazu
				if not (alt and de[k] == NO_DECO and deco[o + k] >= Data.BUSCH):
					deco[o + k] = de[k]
				surveyed[o + k] = su[k]
			_list_deco(c, o)
		if old[0] == 2:
			cstate[s] = 2
			fog[s] = 1.0
			_fog_pixel(s)
	if alt_chunks.has(c):
		alt_chunks.erase(c)
		if not grid.is_empty() or not bau.tiles.is_empty():
			for t: Vector2i in deco_chunks[c].duplicate():
				if deco[ixt(t)] >= Data.BUSCH and _nah_gebaut(t):
					_still_weg(t)
	_write_chunk_pixels(c)
	if cstate[s] == 2:
		chunk_revealed.emit(c)


static var _Z256 := _block(256, 0)
var alt_chunks := {}                 # Chunks aus Spielständen von vor dem Unterholz (noch nicht aufgefüllt)


## Steht im Umkreis von drei Kacheln etwas Gebautes? Dort wuchert das Unterholz alter Welten nicht hinein.
func _nah_gebaut(t: Vector2i) -> bool:
	for y in range(-3, 4):
		for x in range(-3, 4):
			var q := t + Vector2i(x, y)
			if grid.has(q) or bau.belegt(q):
				return true
	return false


func _still_weg(t: Vector2i) -> void:
	var i := ixt(t)
	deco[i] = NO_DECO
	touched[i >> 8] = 1
	var ck := chunk_of(t)
	if deco_chunks.has(ck):
		deco_chunks[ck].erase(t)


func _list_deco(c: Vector2i, o: int) -> void:
	var list := []
	for k in 256:
		if deco[o + k] != NO_DECO:
			list.append(Vector2i(c.x * CHUNK + (k & 15), c.y * CHUNK + (k >> 4)))
	deco_chunks[c] = list


## Chunk sofort erzeugen
func _gen_chunk(c: Vector2i) -> void:
	if slots.has(c) or not chunk_in_range(c):
		return
	var q := _prep(c)
	_commit(q, _calc(q))


## Viele Chunks sofort erzeugen, auf alle Kerne verteilt
## wie ensure_chunks, lässt aber den Ladebildschirm weiterlaufen
func _ensure_sanft(list: Array, von: float, bis: float) -> void:
	if not Lade.aktiv:
		ensure_chunks(list)
		return
	laedt = true
	var need := list.filter(func(c): return not slots.has(c) and chunk_in_range(c))
	for a in range(0, need.size(), 48):
		var qs := []
		for c in need.slice(a, a + 48):
			qs.append(_prep(c))
			await Lade.atem()
		var out := []
		out.resize(qs.size())
		var lock := Mutex.new()
		var id := WorkerThreadPool.add_group_task(func(i: int):
			var d := _calc(qs[i])
			lock.lock()
			out[i] = d
			lock.unlock(), qs.size(), -1, true)
		_gruppe = id
		while not WorkerThreadPool.is_group_task_completed(id):
			Lade.teil((a + WorkerThreadPool.get_group_processed_element_count(id)) / float(need.size()), von, bis)
			await get_tree().process_frame
		WorkerThreadPool.wait_for_group_task_completion(id)
		_gruppe = -1
		for i in qs.size():
			_commit(qs[i], out[i])
			await Lade.atem()
	laedt = false


var _gruppe := -1                        # laufende Gruppenaufgabe von _ensure_sanft
var laedt := false                       # Welt entsteht gerade in Etappen: noch nichts weiterlaufen lassen


func ensure_chunks(list: Array) -> void:
	var need := []
	for c in list:
		if not slots.has(c) and chunk_in_range(c):
			need.append(c)
	if need.size() < 3:
		for c in need:
			_gen_chunk(c)
		return
	for a in range(0, need.size(), 128):
		var qs := []
		for c in need.slice(a, a + 128):
			qs.append(_prep(c))
		var out := []
		out.resize(qs.size())
		var lock := Mutex.new()
		var id := WorkerThreadPool.add_group_task(func(i: int):
			var d := _calc(qs[i])
			lock.lock()
			out[i] = d
			lock.unlock(), qs.size(), -1, true)
		WorkerThreadPool.wait_for_group_task_completion(id)
		for i in qs.size():
			_commit(qs[i], out[i])


# ---------------- Erzeugung im Hintergrund ----------------
var _jobs := {}                          # Chunk -> true, solange er gerechnet wird
var _job_ids: Array = []
var _job_done: Array = []
var _job_lock := Mutex.new()
var _job_max := clampi(OS.get_processor_count() - 2, 1, 6)
var _load_queue: Array = []              # Chunks des Spielstands, die noch nachgeladen werden (nächste zuletzt)


func _request(c: Vector2i) -> void:
	if slots.has(c) or _jobs.has(c) or not chunk_in_range(c):
		return
	_jobs[c] = true
	var q := _prep(c)
	_job_ids.append(WorkerThreadPool.add_task(func():
		var d := _calc(q)
		_job_lock.lock()
		_job_done.append([q, d])
		_job_lock.unlock()))


## fertige Chunks einsetzen und den Spielstand nach und nach nachladen
## Gelände rund um einen Punkt (Kacheln, Umkreis in Chunks) schon im Hintergrund entstehen lassen
func vorausrechnen(pos_tiles: Vector2, radius: float) -> void:
	var pc := pos_tiles / CHUNK
	var r := int(ceil(radius))
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var c := Vector2i(pc.floor()) + Vector2i(dx, dy)
			if _jobs.size() >= _job_max:
				return
			if (Vector2(c) + Vector2(0.5, 0.5)).distance_to(pc) <= radius:
				_request(c)


func _pump_chunks(budget: int) -> void:
	for i in range(_job_ids.size() - 1, -1, -1):
		if WorkerThreadPool.is_task_completed(_job_ids[i]):
			WorkerThreadPool.wait_for_task_completion(_job_ids[i])
			_job_ids.remove_at(i)
	while budget > 0:
		_job_lock.lock()
		var e = _job_done.pop_front()
		_job_lock.unlock()
		if e == null:
			break
		_jobs.erase(e[0]["c"])
		_commit(e[0], e[1])
		budget -= 1
	while not _load_queue.is_empty() and _jobs.size() < _job_max:
		_request(_load_queue.pop_back())


func _stop_jobs() -> void:
	for id in _job_ids:
		WorkerThreadPool.wait_for_task_completion(id)
	_job_ids = []
	_job_done = []
	_jobs = {}
	_load_queue = []


func _exit_tree() -> void:
	if _gruppe >= 0:
		WorkerThreadPool.wait_for_group_task_completion(_gruppe)
		_gruppe = -1
	_stop_jobs()


# ---------------- Kartenfenster ----------------
# Die Texturen für den Boden decken nur WIN x WIN Kacheln rund um die Spielfigur ab und wiederholen sich:
# Kachel (x, y) liegt bei (x mod WIN, y mod WIN). So bleibt der Aufwand bei jeder Kartengröße gleich.
var win_owner := PackedInt32Array()      # Fensterplatz -> Speicherplatz des Chunks, der dort liegt
var _win_c := Vector2i.ZERO
var _win_queue: Array = []
var _cb_min := Vector2i.ZERO             # erkundeter Bereich in Chunks
var _cb_max := Vector2i.ZERO


func _in_window(c: Vector2i) -> bool:
	return absi(c.x - _win_c.x) < WINC / 2 and absi(c.y - _win_c.y) < WINC / 2 or CW <= WINC


## Mitte des Fensters in Kacheln (für die Shader: weiter weg liegt nur noch die Wiederholung)
func window_center() -> Vector2:
	return Vector2(_win_c * CHUNK) + (Vector2(8, 8) if CW > WINC else Vector2.ZERO)


static func _win_i(c: Vector2i) -> int:
	return posmod(c.y, WINC) * WINC + posmod(c.x, WINC)


func focus_window(pos_tiles: Vector2) -> void:
	if CW <= WINC:
		return
	var c := Vector2i((pos_tiles / CHUNK).floor())
	if c != _win_c:
		var jump := maxi(absi(c.x - _win_c.x), absi(c.y - _win_c.y)) > 6
		_win_c = c
		_win_queue = []
		var fb := _block(WINC * WINC, 0)
		for y in range(c.y - WINC / 2 + 1, c.y + WINC / 2):
			for x in range(c.x - WINC / 2 + 1, c.x + WINC / 2):
				var q := Vector2i(x, y)
				var s: int = slots.get(q, 0)
				if s == 0:
					continue
				var w := _win_i(q)
				if cstate[s] == 2:
					fb[w] = int(fog[s] * 255.0)
				if win_owner[w] != s:
					_win_queue.append(q)
		fog_img.set_data(WINC, WINC, false, Image.FORMAT_L8, fb)
		tex_dirty = true
		if jump:
			for q in _win_queue:
				_write_chunk_pixels(q)
			_win_queue = []
	for i in mini(6, _win_queue.size()):
		_write_chunk_pixels(_win_queue.pop_back())


func _fog_pixel(s: int) -> void:
	var c := slot_c[s]
	if _in_window(c):
		fog_img.set_pixel(posmod(c.x, WINC), posmod(c.y, WINC), Color(fog[s], fog[s], fog[s]))
		tex_dirty = true


## Pflanzen und Felsen der Landschaften
func _biome_deco(b: int, h: float, x: int, y: int) -> int:
	var f := _fn.get_noise_2d(x, y)
	var r := _hash(x, y, 5) % 100
	if gen >= 4 and h < 0.5:
		h *= 2.1                 # große Bäume stehen lichter
	match b:
		1:      # Wüste: vereinzelte Dornenbäume, viele Felsen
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


## Farne, Sträucher und Gräser: Der Planet ist unberührt, fast überall wächst etwas. Arten stehen in Gruppen beisammen.
func _unterholz(b: int, x: int, y: int, dirt: float, sand: float, grav: float, dc: float) -> int:
	var h := float(_hash(x, y, 41) % 1000) / 1000.0
	var nah := smoothstep(12.0, 26.0, dc)                       # an der Absturzstelle ist alles verbrannt
	var f := _fn.get_noise_2d(x, y)
	var p := _pn.get_noise_2d(x * 2.0 + 300.0, y * 2.0)
	var r := _hash(x, y, 43) % 100
	r = clampi(r + int(p * 70.0), 0, 99)
	match b:
		0:      # tropisches Grasland: am Wasser Schilf, im Wald Farne und Riesenblätter, auf Lichtungen Gräser und Blüten
			var w := wet(x, y)
			if w > 0.17:
				if h < smoothstep(0.17, 0.25, w) * 0.80 * nah:
					return 23 if r < 78 else 18
				return NO_DECO
			var offen := (1.0 - dirt * 0.45) * (1.0 - sand * 0.75) * (1.0 - grav * 0.35)
			if h > (0.60 + 0.34 * smoothstep(-0.30, 0.35, f + p * 0.4)) * offen * nah:
				return NO_DECO
			if f > 0.10:
				return 17 if r < 34 else (18 if r < 60 else (19 if r < 82 else (21 if r < 91 else 22)))
			return 22 if r < 46 else (19 if r < 62 else (20 if r < 77 else (17 if r < 90 else 21)))
		1:      # Wüste
			if h > (0.28 + 0.36 * smoothstep(-0.25, 0.35, f + p * 0.5)) * (1.0 - grav * 0.45) * nah:
				return NO_DECO
			return 24 if r < 56 else (25 if r < 80 else 26)
		2:      # Eis
			if h > (0.26 + 0.36 * smoothstep(-0.25, 0.35, f + p * 0.5)) * (1.0 - grav * 0.4) * nah:
				return NO_DECO
			return 27 if r < 58 else 28
		3:      # Vulkan
			if h > (0.24 + 0.32 * smoothstep(-0.25, 0.35, f + p * 0.5)) * (1.0 - grav * 0.3) * nah:
				return NO_DECO
			return 29 if r < 54 else 30
		4:      # Pilzwald
			if h > (0.42 + 0.40 * smoothstep(-0.30, 0.30, f + p * 0.4)) * (1.0 - grav * 0.6) * nah:
				return NO_DECO
			return 31 if r < 44 else (32 if r < 74 else 33)
	return NO_DECO


## Bodenhöhe an einem Punkt (Kacheln): Bodenplatte oder Gelände
func height_at(p: Vector2) -> float:
	if not bau.list.is_empty():
		var h = bau.boden(p.x, p.y)
		if h != null:
			return h
	return terrain_height(p)


## Gelände in der Mitte einer Kachel
func terrain_at(t: Vector2i) -> float:
	return terrain_height(Vector2(t) + Vector2(0.5, 0.5))


## Wasser im Gelände, auch wenn eine Bodenplatte darüber liegt
func raw_water(t: Vector2i) -> bool:
	return water[ixt(t)] == 1


func terrain_height(p: Vector2) -> float:
	if gen < 3:
		return 0.0
	var x := floori(p.x)
	var y := floori(p.y)
	var s: int = slots.get(Vector2i(x >> 4, y >> 4), 0)
	var lx := x & 15
	var ly := y & 15
	if s == 0:
		# genau auf der Kante zu einem Chunk, den es noch nicht gibt: die Eckhöhe kennt auch der Nachbar
		for q in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
			if (q.x == 1 and (lx != 0 or p.x != x)) or (q.y == 1 and (ly != 0 or p.y != y)):
				continue
			s = slots.get(Vector2i(x >> 4, y >> 4) - q, 0)
			if s != 0:
				return lerpf(hc[s * HS * HS + (16 if q.y == 1 else ly) * HS + (16 if q.x == 1 else lx)],
					hc[s * HS * HS + (16 if q.y == 1 else ly + 1) * HS + (16 if q.x == 1 else lx + 1)],
					p.y - y if q.x == 1 else p.x - x)
		return 0.0
	var i := s * HS * HS + ly * HS + lx
	var a := hc[i]
	var b := hc[i + 1]
	var c := hc[i + HS]
	var d := hc[i + HS + 1]
	if a == b and a == c and a == d:
		return a
	var fx := p.x - x
	var fy := p.y - y
	return lerpf(lerpf(a, b, fx), lerpf(c, d, fx), fy)


func slope_at(t: Vector2i) -> int:
	return slope[ixt(t)] if gen >= 3 and not bau.belegt(t) else 0


## Landschaft einer Kachel (terrain.gd: 0 Grasland, 1 Rost, 2 Eis, 3 Vulkan, 4 Pilze)
func biome_at(t: Vector2i) -> int:
	return bmask[ixt(t)] if gen >= 3 else 0


## Zugefrorener See der Eisregion: trägt Figur und Rover
func is_frozen(t: Vector2i) -> bool:
	if gen < 3:
		return false
	var i := ixt(t)
	return water[i] == 1 and bmask[i] == 2 and not bau.belegt(t)


## Wasser, in dem man schwimmt (keine Lava, kein Eis)
func is_swim(t: Vector2i) -> bool:
	var i := ixt(t)
	return water[i] == 1 and (gen < 3 or not bmask[i] in [2, 3]) and not bau.belegt(t)


func is_lava(t: Vector2i) -> bool:
	if gen < 3:
		return false
	var i := ixt(t)
	return water[i] == 1 and bmask[i] == 3 and not bau.belegt(t)


func _write_chunk_pixels(c: Vector2i) -> void:
	if not _in_window(c):
		return
	var s: int = slots.get(c, 0)
	if s == 0:
		return
	win_owner[_win_i(c)] = s
	var o := s << 8
	var pm := _block(1024, 0)
	var pw := _block(256, 0)
	var pb := _block(1024, 0)
	for k in 256:
		var i := o + k
		var k4 := k * 4
		pm[k4 + 3] = 255
		if res_type[i] != 0 and res_amount[i] > 0:
			if surveyed[i] == 1:
				pm[k4] = res_type[i]
			pm[k4 + 1] = int(clampf(float(res_amount[i]) / 1600.0, 0.0, 1.0) * 255.0)
		if water[i] == 1:
			pw[k] = 255
		if gen >= 3:
			var bk := bmask[i]
			if bk > 0:
				pb[k4 + bk - 1] = 255
	var at := Vector2i(posmod(c.x, WINC), posmod(c.y, WINC)) * CHUNK
	var all := Rect2i(0, 0, CHUNK, CHUNK)
	map_img.blit_rect(Image.create_from_data(CHUNK, CHUNK, false, Image.FORMAT_RGBA8, pm), all, at)
	water_img.blit_rect(Image.create_from_data(CHUNK, CHUNK, false, Image.FORMAT_L8, pw), all, at)
	ground_img.blit_rect(Image.create_from_data(CHUNK, CHUNK, false, Image.FORMAT_RGBA8, gmask.slice(o * 4, o * 4 + 1024)), all, at)
	if gen >= 3:
		bio_img.blit_rect(Image.create_from_data(CHUNK, CHUNK, false, Image.FORMAT_RGBA8, pb), all, at)
	tex_dirty = true


func _hash(x: int, y: int, k: int) -> int:
	var h := (x * 374761393 + y * 668265263 + k * 1442695041) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	return h ^ (h >> 16)


func _update_map_pixel(x: int, y: int) -> void:
	var c := Vector2i(x >> 4, y >> 4)
	var sl: int = slots.get(c, 0)
	if sl == 0 or win_owner[_win_i(c)] != sl:
		return
	var i := (sl << 8) | ((y & 15) << 4) | (x & 15)
	var t := res_type[i] if res_amount[i] > 0 and surveyed[i] == 1 else 0
	var lvl := clampf(float(res_amount[i]) / 1600.0, 0.0, 1.0)
	map_img.set_pixel(posmod(x, WIN), posmod(y, WIN), Color(t / 255.0, lvl, 0, 1))


## Bodenanteile einer Kachel: x = trockenes Gras, y = Erde, z = Sand, w = Geröll (0..1)
func ground_at(x: int, y: int) -> Vector4:
	var gi := ix(x, y) * 4
	return Vector4(gmask[gi], gmask[gi + 1], gmask[gi + 2], gmask[gi + 3]) / 255.0


# ================= Erkundung (Nebel des Krieges) =================
func chunk_of(t: Vector2i) -> Vector2i:
	if t.x >= ET_HALB:
		t = unten(t)
	return Vector2i(t.x >> 4, t.y >> 4)


func chunk_in_range(c: Vector2i) -> bool:
	return c.x >= lo >> 4 and c.y >= lo >> 4 and c.x < hi >> 4 and c.y < hi >> 4


## Mitspieler: Der Server hat eine Aktion schon geprüft. Der eigene Nebel hinkt manchmal nach und darf sie nicht ablehnen
var bestaetigt := false

func is_charted(t: Vector2i) -> bool:
	if bestaetigt:
		return true
	if t.x >= ET_HALB:
		t = unten(t)
	return cstate[slots.get(Vector2i(t.x >> 4, t.y >> 4), 0)] == 2


func chunk_charted(c: Vector2i) -> bool:
	return cstate[slots.get(c, 0)] == 2


func chart(c: Vector2i, instant := false) -> void:
	if not chunk_in_range(c):
		return
	if not slots.has(c):
		_gen_chunk(c)
	var s: int = slots[c]
	if cstate[s] == 2:
		return
	cstate[s] = 2
	_cb_min = _cb_min.min(c)
	_cb_max = _cb_max.max(c)
	if instant:
		fog[s] = 1.0
		_fog_pixel(s)
	else:
		_fading.append(s)
	chunk_revealed.emit(c)


func chart_around(pos_tiles: Vector2, radius: float, instant := false) -> void:
	var pc := pos_tiles / CHUNK
	var b := Vector2i(pc.floor())
	var r := int(ceil(radius))
	var list := []
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var c := b + Vector2i(dx, dy)
			if (Vector2(c) + Vector2(0.5, 0.5)).distance_to(pc) <= radius:
				list.append(c)
	ensure_chunks(list)
	for c in list:
		chart(c, instant)


## Jedes Frame mit der Position der Spielfigur (in Kacheln): Gelände im Hintergrund vorausberechnen,
## Chunks nacheinander aufdecken.
func update_exploration(pos_tiles: Vector2, dt: float) -> void:
	# In Höhlen deckt die Helmlampe Erz in der Nähe auf
	if in_hoehle(pos_tiles):
		_cave_t -= dt
		if _cave_t <= 0.0:
			_cave_t = 0.35
			survey_circle(pos_tiles, 8.5)
	var pc := pos_tiles / CHUNK
	var b := Vector2i(pc.floor())
	var r := int(ceil(GEN_R))
	var best = null
	var best_d := INF
	var need := []
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var c := b + Vector2i(dx, dy)
			var d := (Vector2(c) + Vector2(0.5, 0.5)).distance_to(pc)
			if d > GEN_R:
				continue
			var s: int = slots.get(c, 0)
			if s == 0:
				if d < 1.6:
					_gen_chunk(c)             # schneller unterwegs, als der Hintergrund rechnet
				elif not _jobs.has(c) and chunk_in_range(c):
					need.append([d, c])
			elif cstate[s] == 1 and d <= CHART_R and d < best_d:
				best_d = d
				best = c
	if not need.is_empty() and _jobs.size() < _job_max:
		need.sort_custom(func(u, v): return u[0] < v[0])
		for i in mini(need.size(), _job_max - _jobs.size()):
			_request(need[i][1])
	_chart_t -= dt
	if best != null and _chart_t <= 0.0:
		chart(best)
		_chart_t = 0.07


func _update_fog(dt: float) -> void:
	if _fading.is_empty():
		return
	var keep := []
	for s in _fading:
		fog[s] = minf(1.0, fog[s] + dt * 1.2)
		_fog_pixel(s)
		if fog[s] < 1.0:
			keep.append(s)
	_fading = keep


## Bereich (in Chunks), der bisher erkundet ist – für die Karten
func charted_bounds() -> Rect2i:
	if _cb_max.x < _cb_min.x:
		return Rect2i(CW / 2, CW / 2, 1, 1)
	return Rect2i(_cb_min, _cb_max - _cb_min + Vector2i.ONE)


# ================= Abfragen =================
func in_bounds(t: Vector2i) -> bool:
	return t.x >= lo and t.y >= lo and t.x < hi and t.y < hi


var _cave_t := 0.0


## massiver Fels eines Berges
func is_rock(t: Vector2i) -> bool:
	return relief[ixt(t)] == 1


## begehbarer Höhlenboden unter einem Berg
func is_cave(t: Vector2i) -> bool:
	return relief[ixt(t)] == 2


## Steht jemand an dieser Stelle in einer Höhle? Die Wände laufen mitten durch die Kacheln: Auch auf einer Kachel,
## die sonst als Fels zählt, ist am Rand des Gangs noch Platz
func in_hoehle(p: Vector2) -> bool:
	var t := Vector2i(p.floor())
	if is_cave(t):
		return true
	if not is_rock(t):
		return false
	var s: Vector2 = mountains.sample(mountains.around(Rect2(p, Vector2.ZERO).grow(1.5)), p.x, p.y)
	return s.x > 0.0 and s.y > -mountains.VIS


func is_water(t: Vector2i) -> bool:
	return water[ixt(t)] == 1 and not bau.belegt(t) or not in_bounds(t)


## Sichtbarer (per Sonar entdeckter) Rohstoff – alles, was Spieler und Maschinen nutzen
func resource_type(t: Vector2i) -> int:
	if t.x >= ET_HALB:
		return 0
	var i := ixt(t)
	return res_type[i] if res_amount[i] > 0 and surveyed[i] == 1 else 0


## Rohstoff unabhängig davon, ob er schon entdeckt wurde
func raw_resource_type(t: Vector2i) -> int:
	var i := ixt(t)
	return res_type[i] if res_amount[i] > 0 else 0


func is_surveyed(t: Vector2i) -> bool:
	return surveyed[ixt(t)] == 1


## Bodenschätze im Kreis aufdecken (Sonar). Gibt neu entdeckte Felder je Rohstoff zurück.
func survey_circle(c_tiles: Vector2, r: float, notify := true) -> Dictionary:
	var found := {}
	var seen_cave := false
	var x0 := floori(c_tiles.x - r)
	var x1 := ceili(c_tiles.x + r)
	var y0 := floori(c_tiles.y - r)
	var y1 := ceili(c_tiles.y + r)
	var r2 := r * r
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var dx := x + 0.5 - c_tiles.x
			var dy := y + 0.5 - c_tiles.y
			if dx * dx + dy * dy > r2:
				continue
			var i := ix(x, y)
			# nur erzeugte Chunks (sonst sind die Bodenschätze noch nicht bekannt)
			if i < 256 or surveyed[i] == 1:
				continue
			surveyed[i] = 1
			touched[i >> 8] = 1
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
	return res_amount[ixt(t)]


func deplete(t: Vector2i, n: int) -> void:
	var i := ixt(t)
	if i < 256:
		return
	touched[i >> 8] = 1
	if not hz.krater.is_empty():
		hz.krater_benutzt(t)
	var before := res_amount[i]
	res_amount[i] = maxi(0, res_amount[i] - n)
	if res_amount[i] == 0 or int(before / 400) != int(res_amount[i] / 400):
		_update_map_pixel(t.x, t.y)
		map_dirty = true
	if res_amount[i] == 0 and before > 0:
		ore_depleted.emit(t)


func deco_at(t: Vector2i) -> int:
	if t.x >= ET_HALB:
		return NO_DECO
	return deco[ixt(t)]


func remove_deco(t: Vector2i) -> void:
	if deco_at(t) == NO_DECO:
		return
	var i := ixt(t)
	deco[i] = NO_DECO
	touched[i >> 8] = 1
	var ck := chunk_of(t)
	if deco_chunks.has(ck):
		deco_chunks[ck].erase(t)
	deco_removed.emit(t)


## Etwas pflanzen (Baumschule in „Neue Heimat“)
func set_deco(t: Vector2i, v: int) -> void:
	remove_deco(t)
	var i := ixt(t)
	deco[i] = v
	touched[i >> 8] = 1
	var ck := chunk_of(t)
	if deco_chunks.has(ck):
		deco_chunks[ck].append(t)
	else:
		deco_chunks[ck] = [t]
	deco_added.emit(t)


## Unterholz auf diesen Kacheln schneiden. Gibt zurück, was dabei abfällt.
func schneiden(tiles: Array) -> Dictionary:
	var y := {}
	for t: Vector2i in tiles:
		var v := deco_at(t)
		if not Data.deco_is_busch(v):
			continue
		var e := ernte(t, v)
		for k in e:
			y[k] = int(y.get(k, 0)) + int(e[k])
		remove_deco(t)
	return y


## Ertrag einer Pflanze oder eines Felsens samt Früchten
func ernte(t: Vector2i, v: int) -> Dictionary:
	var y: Dictionary = Data.deco_yield(v).duplicate()
	var frucht: String = Data.deco_fruit(v)
	if frucht != "" and _hash(t.x, t.y, 733) % 100 < Data.deco_fruit_chance(v):
		y[frucht] = int(y.get(frucht, 0)) + 1 + _hash(t.x, t.y, 734) % 2
	return y


## Fläche freiräumen (Erz, Bäume, Wasser) – z. B. für das Raumschiff
func clear_area(p: Vector2i, s: Vector2i) -> void:
	for y in range(p.y, p.y + s.y):
		for x in range(p.x, p.x + s.x):
			var t := Vector2i(x, y)
			var i := ixt(t)
			if i < 256:
				continue
			touched[i >> 8] = 1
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


## Säulen, Treppen und Rampen am Boden belegen ihre Kachel; über Rampen dürfen Bänder, Rohre und Masten (schmal)
func bau_blocks(t: Vector2i, schmal := false) -> String:
	if bau.tiles.is_empty():
		return ""
	for q in bau.tiles.get(t, []):
		var dq: Dictionary = bau.def(q)
		if dq.get("haengt", false) or dq.get("dach", false) or dq["art"] == "platte" or (q.get("b", false) and schmal):
			continue
		if float(q["z"]) < bau.floor_at(t) + 0.9:
			return "Hier steht: " + str(dq["name"])
	return ""


## Höhe, auf der ein Gebäude dieser Größe steht: der höchste Punkt des Bodens darunter
func stand_y(p: Vector2i, s: Vector2i) -> float:
	if p.x >= ET_HALB:
		return et_y(p)
	var h := -INF
	for y in s.y + 1:
		for x in s.x + 1:
			h = maxf(h, height_at(Vector2(p) + Vector2(clampf(x, 0.02, s.x - 0.02), clampf(y, 0.02, s.y - 0.02))))
	return h


## Containerstapel, auf den an dieser Stelle noch einer gestellt würde, sonst null
func stapel_at(p: Vector2i):
	var b = building_at(p)
	return b if b != null and b.type == "container" else null


## Darf auf diesen Stapel noch ein Container? "" = ja
func stapel_error(b) -> String:
	if b.ebenen() >= Data.CONT_MAX:
		return "Höher geht es nicht – höchstens %d Container übereinander" % Data.CONT_MAX
	return _decke_error(b.pos, b.size, b.ebenen() + 1)


func _decke_error(p: Vector2i, s: Vector2i, n: int) -> String:
	if bau.tiles.is_empty():
		return ""
	var fuss := stand_y(p, s)
	for y in s.y:
		for x in s.x:
			if bau.roof_over(p + Vector2i(x, y), fuss) < fuss + n * Data.CONT_H - 0.02:
				return "Die Decke darüber ist zu niedrig"
	return ""


func can_place(type: String, p: Vector2i, d: int) -> String:
	if type == "container":
		var st = stapel_at(p)
		if st != null and st.pos == p:
			return stapel_error(st)
		var de := _decke_error(p, Data.building_size(type, d), 1)
		if de != "":
			return de
	if type in Data.SCHACHT:
		var hoch: String = Schacht.fehler(self, type, p, d)
		if hoch != "":
			return hoch
	if p.x >= ET_HALB:
		return _oben_error(type, p, d)
	var fp := footprint(type, p, d)
	if not bau.edges.is_empty() and fp.size() > 1:
		var sz := Data.building_size(type, d)
		var in_r := Rect2i(p, sz)
		for t in fp:
			for q in [t - Vector2i(1, 0), t - Vector2i(0, 1)]:
				if in_r.has_point(q) and bau.blocks(t, q) != null:
					return "Eine Wand steht im Weg"
	if gen >= 3:
		# am Hang steht ein Gebäude auf einem Betonsockel, solange der Boden darunter nicht zu ungleich ist
		var lo := INF
		var hi := -INF
		for t in fp:
			if not in_bounds(t):
				continue
			if slope_at(t) == 2:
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
		var bt: String = bau_blocks(t, Data.is_flat_belt(type) or type in ["pipe", "wall", "pole", "medium_pole", "pipe_tunnel", "pipe_riser"])
		if bt != "":
			return bt
		if Data.deco_fest(deco_at(t)):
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
	if type == "water_works":
		var nass := false
		for y in range(p.y - 4, p.y + 7):
			for x in range(p.x - 4, p.x + 7):
				var q := Vector2i(x, y)
				nass = nass or is_water(q) and not is_lava(q) and not is_frozen(q)
		if not nass:
			return "Das Klärwerk gehört ans Ufer – höchstens vier Felder vom Wasser entfernt"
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
				ok = ok or Data.res_minable(resource_type(Vector2i(x, y)), "electric" if type != "burner_drill" else "burner")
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
	b.modul_stand(st)
	var had: Dictionary = b.contents()
	var hurt: float = b.hp / maxf(1.0, b.max_hp())
	var refund := {b.type: 1}
	var dir: int = d if Data.is_flat_belt(type) else b.dir
	_unplace(b)
	var n = place(type, b.pos, dir)
	n.load_state(st)
	n.modul_laden(st)
	n.signal_stellen(b.signal_stand())
	n.leiter = b.leiter
	for i in range(n.mods.size(), b.mods.size()):
		if b.mods[i] != "":
			refund[b.mods[i]] = int(refund.get(b.mods[i], 0)) + 1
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
	_bau_n += 1
	if not Data.is_flat_belt(type):
		haus_n += 1
	if not geister.is_empty():
		_geist_erledigt(Rect2i(b.pos, b.size))
	if type.begins_with("hypertube"):
		tubes.append(b)
		tube_rev += 1
	if Data.is_rail(type):
		rails.append(b)
		rail_rev += 1
	if type in ["rail_station", "truck_station", "drone_port"]:
		fernorte.append(b)
	if type == "container" or Data.is_vertical(type) or type in Data.SCHACHT:
		tuerme.append(b)
	if type in ["sensor", "logic_unit"]:
		sig.sender.append(b)
	if type == "drone_hub":
		zentralen.append(b)
	if type == "service_station":
		wartungen.append(b)
	if Data.is_belt(type) or order_dirty:
		order_dirty = true
	else:
		tick_order = tick_order + [b]      # nach den Bändern in Baureihenfolge, siehe _order_buildings()
	_eintragen(b)
	if type == "ship" and Data.schiff_gross():
		_schiff_platz(b)
	for t in b.tiles():
		if Data.deco_is_busch(deco_at(t)):
			remove_deco(t)
	power.dazu(b)
	fluids.dirty = true
	if Data.is_belt(type) or type == "container":
		belts_dirty = true
	tiles_changed.emit(Rect2i(unten(b.pos), b.size))
	return b


func remove(b) -> Dictionary:
	if b.type == "container" and b.ebenen() > 1:
		# vom Stapel verschwindet immer nur der oberste Container
		var oben: Dictionary = b.abnehmen()
		oben["container"] = int(oben.get("container", 0)) + 1
		b.hp = b.full_hp
		belts_dirty = true
		return oben
	var refund: Dictionary = b.contents().duplicate()
	for m in b.mods:
		if m != "":
			refund[m] = int(refund.get(m, 0)) + 1
	refund[b.type] = refund.get(b.type, 0) + 1
	if b.type == "teleport_belt" or b.type.begins_with("hypertube"):
		b.unlink()
	var kb: int = Kabel.alle_weg(self, b.pos)
	if kb > 0:
		refund["copper_cable"] = int(refund.get("copper_cable", 0)) + kb
	_unplace(b)
	if not kabel_g.is_empty():
		Kabel.putzen(self)
	return refund


# ================= Baugeister (vorgemerkte Teile) =================
var geister := {}                       # Kachel -> [Art, Richtung, Einstellungen]
var geister_t := {}                     # Schlüssel -> Hallenteil (bauwerk.pack)
var geist_rev := 0
var kabel := {}                         # verlegte Stromkabel (Vector4i, siehe kabel.gd)
var kabel_an := {}                      # Gebäudeplatz -> seine Kabel
var kabel_g := {}                       # vorgemerkte Kabel
var kabel_rev := 0
const Kabel := preload("res://scripts/kabel.gd")
var _bau_n := 0                         # zählt jede Änderung am Gebäudebestand
var haus_n := 0                         # dasselbe ohne die flachen Förderbänder


## ändert sich, sobald irgendwo gebaut oder abgerissen wurde
func rev_bau() -> int:
	return _bau_n * 100003 + bau.rev


static func geist_schl(e: Array) -> String:
	return "%s|%d|%d|%.2f|%d" % [e[0], int(e[3]), int(e[4]), float(e[5]), int(e[6])]


func geist_dazu(type: String, p: Vector2i, d: int, s: Dictionary) -> void:
	if not SCRIPTS.has(type) or type in ["ship", "ark", "rover", "car", "container"] or geister.size() >= 4000:
		return
	geister[p] = [type, posmod(d, 4), s]
	geist_rev += 1


## Hier wurde wirklich gebaut: Vorgemerktes an dieser Stelle ist erledigt
func _geist_erledigt(r: Rect2i) -> void:
	for p in geister.keys():
		if r.intersects(Rect2i(p, Data.building_size(geister[p][0], geister[p][1]))):
			geister.erase(p)
			geist_rev += 1


func _unplace(b) -> void:
	_bau_n += 1
	if not Data.is_flat_belt(b.type):
		haus_n += 1
	power.weg(b)
	_austragen(b, b.tiles())
	buildings.erase(b)
	if b.type.begins_with("hypertube"):
		b.unlink()
		tubes.erase(b)
		tube_rev += 1
	if Data.is_rail(b.type):
		b.unlink()
		rails.erase(b)
		rail_rev += 1
	fernorte.erase(b)
	zentralen.erase(b)
	wartungen.erase(b)
	sig.sender.erase(b)
	if b.type == "container" or Data.is_vertical(b.type) or b.type in Data.SCHACHT:
		tuerme.erase(b)
	order_dirty = true
	power.dirty = true
	fluids.dirty = true
	belts_dirty = true
	tiles_changed.emit(Rect2i(unten(b.pos), b.size))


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
	while goals_done < Data.ziele.size():
		var g: Dictionary = Data.ziele[goals_done]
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
	research_queue = []
	_recalc_bonuses()


func is_unlocked(recipe: String) -> bool:
	if Data.ALT.has(recipe):
		return alt_frei.has(recipe)
	return unlocked.has(recipe) or not Data.tech_of.has(recipe)


## Ist ein Gegenstand schon bekannt (Rezept frei bzw. schon einmal gewonnen)?
func kennt(id: String) -> bool:
	if Data.tech_of.has(id):
		return unlocked.has(id)
	return Data.recipes.has(id) or produced.get(id, 0) > 0 or inv_count(id) > 0


func bonus(kind: String) -> float:
	return bonuses.get(kind, 0.0)


func _recalc_bonuses() -> void:
	bonuses = {}
	for t in researched:
		var b: Dictionary = Data.TECHS[t].get("bonus", {})
		for k in b:
			bonuses[k] = bonuses.get(k, 0.0) + b[k]
	for i in mini(station, Data.STATION.size()):
		for k in Data.STATION[i]["bonus"]:
			bonuses[k] = bonuses.get(k, 0.0) + Data.STATION[i]["bonus"][k]
	if heimat != null:
		var hb: Dictionary = heimat.boni()
		for k in hb:
			bonuses[k] = bonuses.get(k, 0.0) + hb[k]
	for b in buildings:
		if b.modul_plaetze() > 0:
			b.modul_neu()


## Ein Modul der Raumstation ist im Orbit angekommen
func station_fertig(n: int) -> void:
	if n <= station or n > Data.STATION.size():
		return
	station = n
	_recalc_bonuses()
	on_produced("station_%d" % n, 1)
	Sfx.play("goal_done", 1.0, 0.0, 0.5)
	message.emit("Raumstation MORGENROT: %s im Orbit – %s" % [Data.STATION[n - 1]["name"], Data.STATION[n - 1]["text"]])


## Alternatives Rezept freischalten; bezahlt wird mit einem Datenkern
func alt_freischalten(id: String) -> bool:
	if not Data.ALT.has(id) or alt_frei.has(id):
		return false
	alt_frei[id] = true
	on_produced("alt_rezept", 1)
	return true


func ship_bonus() -> float:
	if heimat == null and ship_ref != null and ship_ref.progress_frac() >= 0.5:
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


var zentralen: Array = []               # Drohnenzentralen
var wartungen: Array = []               # Wartungsstationen
var bd_ziele := {}                      # was Baudrohnen gerade anfliegen: Schlüssel -> Zeit
var sig = preload("res://scripts/signale.gd").new()   # Kanäle der Signaltechnik
var station := 0                         # fertige Module der Raumstation MORGENROT
var alt_frei := {}                      # mit Datenkernen freigeschaltete alternative Rezepte
var marken_n := 0                       # bisher geprägte Wertmarken (jede wird etwas teurer)
var research_queue: Array = []          # danach zu erforschende Technologien


## Forschung starten oder einreihen. wie: "" = starten, sonst hinten anstellen (fehlende Voraussetzungen zuerst),
## "vor" = sofort und das Laufende zurückstellen, "weg" = aus der Schlange nehmen bzw. abbrechen
func start_research(id: String, wie := "") -> bool:
	if not Data.TECHS.has(id):
		return false
	if wie == "weg":
		if current_research == id:
			current_research = ""
			_naechste_forschung()
		research_queue.erase(id)
		_schlange_pruefen()
		return true
	if researched.has(id):
		return false
	if wie == "vor" and tech_available(id):
		if current_research != "" and current_research != id:
			research_queue.push_front(current_research)
		research_queue.erase(id)
		current_research = id
		return true
	for t in kette(id):
		if t != current_research and not t in research_queue:
			research_queue.append(t)
	_naechste_forschung()
	return true


## Alles, was bis zu dieser Technologie noch fehlt, in erforschbarer Reihenfolge (sie selbst am Ende)
func kette(id: String) -> Array:
	var out := []
	for p in Data.TECHS[id]["pre"]:
		if not researched.has(p):
			for t in kette(p):
				if not t in out:
					out.append(t)
	out.append(id)
	return out


func _naechste_forschung() -> void:
	while current_research == "" and not research_queue.is_empty():
		var n: String = research_queue.pop_front()
		if tech_available(n):
			current_research = n


## Fällt eine Voraussetzung weg, fallen auch die Technologien dahinter aus der Schlange
func _schlange_pruefen() -> void:
	var da := researched.duplicate()
	da[current_research] = true
	var neu := []
	for t in research_queue:
		if Data.TECHS[t]["pre"].all(func(p): return da.has(p)):
			neu.append(t)
			da[t] = true
	research_queue = neu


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
	research_queue.erase(id)
	if current_research == id:
		current_research = ""
		_naechste_forschung()
	_recalc_bonuses()
	on_produced("research_" + id, 1)
	if Data.TECHS[id].has("endlos"):
		on_produced("endlos", 1)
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
	_research_speed = (1.0 + bonus("research") + ship_bonus()) * (1.0 + bonus("labor"))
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
		b.schritt(dt)
	sig.simulate(dt)
	hz.simulate(dt, not Net.is_client())
	fern.simulate(dt)
	if heimat != null:
		heimat.simulate(dt)
	if not Net.is_client():
		tiere.simulate(dt)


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
	if laedt or (game_ref != null and "bereit" in game_ref and not game_ref.bereit):
		return
	if map_img != null:
		_pump_chunks(3)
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


# ================= Speichern / Laden =================
func to_dict() -> Dictionary:
	var bl := []
	for b in buildings:
		var sd: Dictionary = b.save_state()
		if b.hp < b.max_hp():
			sd["_hp"] = b.hp
		if b.wear > 0.01:
			sd["_wear2"] = snappedf(b.wear, 0.001)
		b.modul_stand(sd)
		if b.sk != "":
			sd["_sig"] = [b.sk, b.so, b.sw]
		if not b.leiter:
			sd["_l"] = 0
		bl.append({"type": b.type, "x": b.pos.x, "y": b.pos.y, "dir": b.dir, "s": sd})
	var cd := _pack_chunks()
	return {
		"version": 4,
		"small_drills": true,
		"mittig": true,
		"seed": seed_value,
		"opts": opts,
		"time": time,
		"chunk_list": cd[0],
		"chunk_data": cd[1],
		"inventory": inventory,
		"produced": produced,
		"goals_done": goals_done,
		"buildings": bl,
		"researched": researched.keys(),
		"hotbar": hotbar,
		"research_units": research_units,
		"current_research": current_research,
		"research_queue": research_queue,
		"marken_n": marken_n,
		"station": station,
		"alt": alt_frei.keys(),
		"geister": geister.keys().map(func(p): return [geister[p][0], p.x, p.y, geister[p][1], geister[p][2]]),
		"geister_t": geister_t.values(),
		"kabel": kabel.keys().map(func(k): return [k.x, k.y, k.z, k.w]),
		"kabel_g": kabel_g.keys().map(func(k): return [k.x, k.y, k.z, k.w]),
		"hazards": hz.to_dict(),
		"suit": suit,
		"markers": markers,
		"my_markers": my_markers,
		"tasks": tasks,
		"bots": sv.to_array(),
		"bots_auto": sv.auto,
		"bau": bau.to_dict(),
		"tiere": tiere.to_dict(),
		"fern": fern.to_dict(),
	}.merged({"heimat": heimat.to_dict()} if heimat != null else {})


func clear_buildings() -> void:
	kabel = {}
	kabel_an = {}
	kabel_g = {}
	kabel_rev += 1
	geister = {}
	geister_t = {}
	geist_rev += 1
	_bau_n += 1
	haus_n += 1
	research_queue = []
	marken_n = 0
	station = 0
	alt_frei = {}
	sig.leeren()
	zentralen = []
	wartungen = []
	bd_ziele = {}
	bau.clear()
	tiere.clear()
	suit = ["", "", "", ""]
	markers = []
	my_markers = []
	tasks = []
	buildings = []
	power.leeren()
	tubes = []
	oben_an = {}
	rails = []
	rail_rev += 1
	fernorte = []
	if fern != null:
		fern.leeren()
	tuerme = []
	tube_rev += 1
	order_dirty = true
	grid = {}
	power.dirty = true
	fluids.dirty = true
	belts_dirty = true


## Gespeichert wird je Chunk nur Lage und Zustand; Mengen, Pflanzen und Sonar nur dort, wo sich etwas geändert hat.
## Alles andere entsteht beim Laden wieder aus dem Startwert.
func _pack_chunks() -> Array:
	var head := PackedInt32Array()
	var am := PackedByteArray()
	var de := PackedByteArray()
	var su := PackedByteArray()
	for s in range(1, slot_c.size()):
		if cstate[s] != 2 and touched[s] == 0:
			continue
		var o := s << 8
		head.append_array(PackedInt32Array([slot_c[s].x, slot_c[s].y, cstate[s] + (4 if touched[s] == 1 else 0) + 8]))
		if touched[s] == 1:
			am.append_array(res_amount.slice(o, o + 256).to_byte_array())
			de.append_array(deco.slice(o, o + 256))
			su.append_array(surveyed.slice(o, o + 256))
	for c in stored:
		var e: Array = stored[c]
		head.append_array(PackedInt32Array([c.x, c.y, e[0] + (4 if e.size() > 1 else 0) + (0 if alt_chunks.has(c) else 8)]))
		if e.size() > 1:
			am.append_array((e[1] as PackedInt32Array).to_byte_array())
			de.append_array(e[2])
			su.append_array(e[3])
	am.append_array(de)
	am.append_array(su)
	return [Marshalls.raw_to_base64(head.to_byte_array().compress(FileAccess.COMPRESSION_ZSTD)) + ":%d" % (head.size() * 4),
		(Marshalls.raw_to_base64(am.compress(FileAccess.COMPRESSION_ZSTD)) if not am.is_empty() else "") + ":%d" % am.size()]


static func _unzip(t: String) -> PackedByteArray:
	var k := t.rfind(":")
	var n := int(t.substr(k + 1))
	return Marshalls.base64_to_raw(t.substr(0, k)).decompress(n, FileAccess.COMPRESSION_ZSTD) if n > 0 else PackedByteArray()


func _unpack_chunks(d: Dictionary) -> Dictionary:
	var out := {}
	var head := _unzip(str(d["chunk_list"])).to_int32_array()
	var data := _unzip(str(d.get("chunk_data", ":0")))
	var n := data.size() / 1536
	var am := data.slice(0, n * 1024).to_int32_array()
	var k := 0
	for i in range(0, head.size() - 2, 3):
		var e := [head[i + 2] & 3]
		if head[i + 2] & 4 and k < n:
			e.append_array([am.slice(k * 256, k * 256 + 256), data.slice(n * 1024 + k * 256, n * 1024 + k * 256 + 256), data.slice(n * 1280 + k * 256, n * 1280 + k * 256 + 256)])
			k += 1
		out[Vector2i(head[i], head[i + 1])] = e
		if head[i + 2] & 8 == 0:
			alt_chunks[Vector2i(head[i], head[i + 1])] = true      # von vor dem Unterholz
	return out


## Spielstände bis Fassung 3 (feste Karte, alle Chunks in voller Größe)
func _unpack_old(d: Dictionary) -> Dictionary:
	var cs := Marshalls.base64_to_raw(str(d["chunks"]))
	if cs.size() != CW * CW:
		return {}
	var amts := Marshalls.base64_to_raw(str(d["amounts"])).to_int32_array()
	var dd := Marshalls.base64_to_raw(str(d["deco"]))
	var sb := PackedByteArray()
	if d.has("surveyed"):
		sb = Marshalls.base64_to_raw(str(d["surveyed"])).decompress(W * W, FileAccess.COMPRESSION_DEFLATE)
	var out := {}
	var kk := 0
	for ci in CW * CW:
		if cs[ci] == 0:
			continue
		var cx := ci % CW
		var cy := ci / CW
		var su := PackedByteArray()
		if sb.size() == W * W:
			for y in CHUNK:
				var a := (cy * CHUNK + y) * W + cx * CHUNK
				su.append_array(sb.slice(a, a + CHUNK))
		else:
			su = _block(256, 1)          # Spielstand von vor dem Sonar: alles bleibt sichtbar
		var am := amts.slice(kk, kk + 256)
		var de := dd.slice(kk, kk + 256)
		kk += 256
		if am.size() == 256 and de.size() == 256:
			out[Vector2i(cx, cy)] = [cs[ci], am, de, su]
		else:
			out[Vector2i(cx, cy)] = [cs[ci]]
	return out


## Darf eine Welt mit Rand endlos werden? Nur, wenn noch nichts erzeugt ist, was am Rand anders aussieht.
func _can_open(st: Dictionary) -> bool:
	if gen < 2 or st.is_empty():
		return false
	var r := map_limit() - 280.0
	for c: Vector2i in st:
		var q := (Vector2(c * CHUNK) + Vector2(8, 8) - center()).abs()
		if maxf(q.x, q.y) + 8.0 > r:
			return false
	return true


func from_dict(d: Dictionary) -> bool:
	if int(d.get("version", 1)) < 3 or not (d.has("chunks") or d.has("chunk_list")):
		return false
	_stop_jobs()
	vor_neu.emit()
	clear_buildings()
	var o: Dictionary = d.get("opts", {})
	opts = {"mode": str(o.get("mode", "normal")), "map": str(o.get("map", "large")), "res": str(o.get("res", "normal")), "gen": int(o.get("gen", 1)), "aura": int(o.get("aura", 99)), "seen_bio": int(o.get("seen_bio", 0)), "endless": bool(o.get("endless", false))}
	if o.get("spiel", "") == "heimat":
		opts["spiel"] = "heimat"
	_set_size()
	var st: Dictionary
	alt_chunks = {}
	if d.has("chunk_list"):
		st = _unpack_chunks(d)
	else:
		st = _unpack_old(d)
		if st.is_empty():
			return false
		for c in st:
			alt_chunks[c] = true
	if not endless and _can_open(st):
		opts["endless"] = true
	var alt_da := not alt_chunks.is_empty()
	hz.from_dict_pre(d.get("hazards", {}))
	_keep_hz = true
	await generate(int(d["seed"]), false, st)
	time = float(d.get("time", 0.0))
	sv.from_array(d.get("bots", []))
	sv.auto = bool(d.get("bots_auto", false))
	# sofort nötig: alles, worauf gebaut ist; der Rest der Karte lädt im Hintergrund nach
	var need := {}
	for bd in d.get("buildings", []):
		var bp := Vector2i(int(bd["x"]), int(bd["y"]))
		for q in [Vector2i(-2, -2), Vector2i(8, -2), Vector2i(-2, 8), Vector2i(8, 8)]:
			need[chunk_of(bp + q)] = true
	for e in d.get("bau", {}).get("list", []):
		need[chunk_of(Vector2i(int(e[3]), int(e[4])))] = true
	await _ensure_sanft(need.keys(), 0.60, 0.68)
	bau.from_dict(d.get("bau", {}))
	tiere.from_dict(d.get("tiere", {}))
	fern.from_dict(d.get("fern", {}))
	if heimat != null:
		heimat.from_dict(d.get("heimat", {}))
	_load_queue = stored.keys()
	var mid := center() / CHUNK
	_load_queue.sort_custom(func(u, v): return Vector2(u).distance_squared_to(mid) > Vector2(v).distance_squared_to(mid))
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
	if heimat != null:
		# neue Ziele in der Mitte der Liste nicht überspringen (Stände von vor dem Gewächshaus)
		for i in mini(goals_done, Data.ziele.size()):
			if int(produced.get(Data.ziele[i]["item"], 0)) < int(Data.ziele[i]["count"]):
				goals_done = i
				break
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
	marken_n = int(d.get("marken_n", 0))
	station = clampi(int(d.get("station", 0)), 0, Data.STATION.size())
	for k in d.get("alt", []):
		if Data.ALT.has(str(k)):
			alt_frei[str(k)] = true
	research_queue = d.get("research_queue", []).map(func(q): return str(q)).filter(func(q): return Data.TECHS.has(q) and not researched.has(q))
	_recalc_bonuses()
	if Data.big and not d.has("small_drills"):
		_shrink_drills(d.get("buildings", []))
	elif not d.has("mittig"):
		_alte_masse(d.get("buildings", []), "burner_drill")
	if not d.has("mittig"):
		_alte_masse(d.get("buildings", []), "container")
	for bd in d.get("buildings", []):
		var type := str(bd["type"])
		if not SCRIPTS.has(type):
			continue
		var sd: Dictionary = bd.get("s", {})
		var sz: Array = sd.get("sz", [])
		var b = place(type, Vector2i(int(bd["x"]), int(bd["y"])), int(bd["dir"]), Vector2i(int(sz[0]), int(sz[1])) if sz.size() == 2 else Vector2i.ZERO)
		b.load_state(sd)
		b.modul_laden(sd)
		if sd.has("_sig"):
			b.signal_stellen({"_sk": sd["_sig"][0], "_so": sd["_sig"][1], "_sw": sd["_sig"][2]})
		b.leiter = int(sd.get("_l", 1)) == 1
		if sd.has("_hp"):
			b.hp = float(sd["_hp"])
		if sd.has("_wear"):
			b.wear = float(sd["_wear"]) * 0.5      # früher ging es knapp siebenmal so schnell und war nur Optik
		if sd.has("_wear2"):
			b.wear = float(sd["_wear2"])
		await Lade.atem()
	if alt_da:
		# rund um bestehende Fabriken bleibt der Boden frei
		var weg := {}
		for t: Vector2i in grid.keys() + bau.tiles.keys():
			for y in range(-3, 4):
				for x in range(-3, 4):
					weg[t + Vector2i(x, y)] = true
		for q: Vector2i in weg:
			if slots.has(chunk_of(q)) and Data.deco_is_busch(deco[ixt(q)]):
				remove_deco(q)
	hz.from_dict_post(d.get("hazards", {}))
	for e in d.get("geister", []):
		var gp := Vector2i(int(e[1]), int(e[2]))
		geist_dazu(str(e[0]), gp if d.has("mittig") else gp + Data.versatz(str(e[0]), posmod(int(e[3]), 4)), int(e[3]), e[4])
	for e in d.get("geister_t", []):
		geister_t[geist_schl(e)] = e
	if d.has("kabel"):
		for e in d["kabel"]:
			Kabel.dazu(self, Vector4i(int(e[0]), int(e[1]), int(e[2]), int(e[3])))
		for e in d.get("kabel_g", []):
			kabel_g[Vector4i(int(e[0]), int(e[1]), int(e[2]), int(e[3]))] = true
	else:
		Kabel.altstand(self)           # früher verbanden sich Masten von selbst
	geist_rev += 1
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


## Gebäude aus Spielständen mit früheren Maßen (Data.FRUEHER) behalten ihre Größe, damit alle Bänder dran bleiben
func _alte_masse(list: Array, type: String) -> void:
	for bd in list:
		if str(bd["type"]) != type:
			continue
		var g := Data.frueher(type, int(bd["dir"]))
		var s: Dictionary = bd.get("s", {})
		if g != Data.building_size(type, int(bd["dir"])) and not s.has("sz"):
			s["sz"] = [g.x, g.y]
			bd["s"] = s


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
			feeds[Data.front(p, Data.old_drill_size(t), int(bd["dir"]))] = true
	for bd in list:
		var t := str(bd["type"])
		if not Data.is_drill(t):
			continue
		var dir := int(bd["dir"])
		var old := Rect2i(Vector2i(int(bd["x"]), int(bd["y"])), Data.old_drill_size(t))
		var sz: Vector2i = Data.building_size(t, dir)
		# so verschieben, dass das Ausgabefeld dasselbe bleibt
		var neu := Rect2i(old.position + Data.front(old.position, old.size, dir) - Data.front(old.position, sz, dir), sz)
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

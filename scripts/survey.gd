extends RefCounted
## Sonar-Roboter: suchen im Umkreis der AURORA nach Bodenschätzen.
## Bodenschätze sind verborgen, bis ein Sonar-Ping sie aufdeckt (world.surveyed).
## Simulation läuft im Einzelspiel bzw. auf dem Server/Host; Clients bekommen die
## Positionen über den Snapshot (pack/unpack) und die Pings als Ereignis "survey".

const T := 32.0
## Roboter-Typen: Tempo (Kacheln/s), Sonar-Radius (Kacheln), Reichweite um die AURORA (Kacheln)
const KINDS := {
	"mk1": {"name": "Sonar-Roboter", "item": "survey_bot", "speed": 4.5, "scan": 8.0, "range": 55.0, "ping": 1.2},
	"mk2": {"name": "Sonar-Roboter Mk2", "item": "survey_bot_mk2", "speed": 9.0, "scan": 13.0, "range": 110.0, "ping": 0.7},
}

## Danach geht es ringweise weiter nach außen, höchstens so weit; der einfache Roboter fliegt dort langsamer
const WEIT := 400.0
const TEMPO_WEIT := 0.7

var world = null
var auto := false           # „Selbst erkunden“: Roboter starten von allein, sobald es etwas zu suchen gibt
var _auto_t := 0.0
var _vorab_t := 0.0
var bots: Array = []        # {id, kind, pos (px), state: idle|travel|scan|home, target (Kacheln), t}
var home := Vector2.ZERO    # Ausgangspunkt (px) – Rampe der AURORA
var _next_id := 1
var _reserved := {}         # Ziel-Kachel -> Bot-ID
var total_found := {}       # Rohstoff -> entdeckte Felder (für Meldungen)


func reset(home_px: Vector2) -> void:
	home = home_px + Vector2(2.5 * T, 2.5 * T)
	bots = []
	_reserved = {}
	_ring = {}
	auto = false
	_next_id = 1
	add_bot("mk1")


func add_bot(kind: String) -> void:
	bots.append({"id": _next_id, "kind": kind, "pos": home, "state": "idle", "target": Vector2.ZERO, "t": 0.0})
	_next_id += 1


func count(kind := "") -> int:
	var n := 0
	for b in bots:
		if kind == "" or b["kind"] == kind:
			n += 1
	return n


func busy() -> int:
	var n := 0
	for b in bots:
		if b["state"] != "idle":
			n += 1
	return n


## Alle freien Roboter losschicken. Gibt die Anzahl zurück.
func send_all() -> int:
	var n := 0
	for b in bots:
		if b["state"] == "idle" and _pick_target(b) != Vector2.INF:
			b["state"] = "travel"
			b["target"] = Vector2.INF
			n += 1
	return n


var _fertig := false
var _fertig_t := -9.0

## Gibt es für keinen der Roboter an Bord noch etwas zu erkunden? (für die Anzeige, höchstens einmal je Sekunde geprüft)
func fertig() -> bool:
	if absf(world.time - _fertig_t) > 1.0:
		_fertig_t = world.time
		_fertig = busy() == 0 and bots.all(func(b): return _pick_target(b) == Vector2.INF)
	return _fertig


func fertig_text() -> String:
	return "Umkreis von %d Feldern vollständig erkundet." % int(WEIT)


## Rückruf: alle Roboter zur AURORA
func recall_all() -> void:
	auto = false
	for b in bots:
		if b["state"] != "idle":
			_release(b)
			b["state"] = "home"


# ---------------------------------------------------------------- Simulation
func tick(dt: float) -> void:
	if Net.is_client() or bots.is_empty():
		return
	if world.ship_ref != null:
		home = world.ship_ref.center_px() + Vector2(1.2 * T, (Data.schiff_vor() - 1.7) * T)
	_auto_t -= dt
	if auto and _auto_t <= 0.0:
		_auto_t = 2.0
		send_all()
	_vorab_t -= dt
	for b in bots:
		if b["state"] == "idle":
			b["pos"] = home + Vector2((int(b["id"]) - 1) * 0.9 * T, 0)
			continue
		var k: Dictionary = KINDS[b["kind"]]
		match b["state"]:
			"travel":
				if b["target"] == Vector2.INF:
					var tg := _pick_target(b)
					if tg == Vector2.INF:
						b["state"] = "home"
						_done_message(b)
						continue
					b["target"] = tg
					_reserved[tg] = b["id"]
				var dest: Vector2 = (b["target"] + Vector2(0.5, 0.5)) * T
				var v: float = k["speed"]
				if b["kind"] == "mk1" and dest.distance_to(home) > float(k["range"]) * T:
					v *= TEMPO_WEIT
				if _vorab_t <= 0.0:
					# das Gelände am Ziel entsteht schon unterwegs im Hintergrund, damit der Ping nicht hakt
					world.vorausrechnen(b["target"] + Vector2(0.5, 0.5), _aufdecken(k["scan"]))
				if _move(b, dest, v * T * dt):
					b["state"] = "scan"
					b["t"] = float(k["ping"])
			"scan":
				b["t"] -= dt
				if b["t"] <= 0.0:
					var c: Vector2 = b["target"] + Vector2(0.5, 0.5)
					Net.server_event("survey", [c.x, c.y, float(k["scan"]), int(b["id"])])
					_release(b)
					b["state"] = "travel"
					b["target"] = Vector2.INF
			"home":
				if _move(b, home, float(k["speed"]) * T * dt):
					b["state"] = "idle"
	if _vorab_t <= 0.0:
		_vorab_t = 0.25


func _move(b: Dictionary, dest: Vector2, step: float) -> bool:
	var p: Vector2 = b["pos"]
	var d := dest - p
	if d.length() <= step:
		b["pos"] = dest
		return true
	b["pos"] = p + d.normalized() * step
	return false


func _release(b: Dictionary) -> void:
	for k in _reserved.keys():
		if _reserved[k] == b["id"]:
			_reserved.erase(k)


## Nächste noch unerkundete Stelle im Umkreis der AURORA (Raster im Abstand des Sonar-Radius)
func _pick_target(b: Dictionary) -> Vector2:
	var k: Dictionary = KINDS[b["kind"]]
	var scan: float = k["scan"]
	var rng: float = k["range"]
	var step := maxf(4.0, scan * 1.3)
	var h := home / T
	var bp: Vector2 = b["pos"] / T
	var best := Vector2.INF
	var best_d := INF
	var n := int(ceil(rng / step))
	for gy in range(-n, n + 1):
		for gx in range(-n, n + 1):
			var p := (h + Vector2(gx, gy) * step).floor()
			if p.distance_to(h) > rng or _reserved.has(p):
				continue
			var t := Vector2i(p.floor())
			if not world.in_bounds(t) or _covered(t, scan * 0.6):
				continue
			# erst nah an der AURORA, dann weiter draußen; leicht in Richtung des Roboters
			var d := p.distance_to(h) * 1.0 + p.distance_to(bp) * 0.6
			if d < best_d:
				best_d = d
				best = p
	return best if best != Vector2.INF else _pick_aussen(b, h, step, scan)


## Der nahe Umkreis ist erkundet: Ring für Ring weiter nach außen, bis WEIT
var _ring := {}             # Roboter-Typ -> innerster Ring, in dem noch etwas offen ist

func _pick_aussen(b: Dictionary, h: Vector2, step: float, scan: float) -> Vector2:
	var art: String = b["kind"]
	var bp: Vector2 = b["pos"] / T
	var k: int = _ring.get(art, int(float(KINDS[art]["range"]) / step * 0.7))
	while k * step <= WEIT:
		var best := Vector2.INF
		var best_d := INF
		var offen := false
		for i in range(-k, k + 1):
			for g in [Vector2(i, -k), Vector2(i, k), Vector2(-k, i), Vector2(k, i)]:
				var p: Vector2 = (h + g * step).floor()
				if p.distance_to(h) > WEIT or not world.in_bounds(Vector2i(p)) or _covered(Vector2i(p), scan * 0.6):
					continue
				offen = true
				var d := p.distance_to(bp)
				if not _reserved.has(p) and d < best_d:
					best_d = d
					best = p
		if not offen:
			_ring[art] = k + 1
		elif best != Vector2.INF:
			return best
		k += 1
	return Vector2.INF


## Ist die Umgebung einer Stelle schon (größtenteils) erkundet?
func _covered(t: Vector2i, r: float) -> bool:
	var ri := int(r)
	var n := 0
	var ok := 0
	for dy in [-ri, 0, ri]:
		for dx in [-ri, 0, ri]:
			var q := t + Vector2i(dx, dy)
			if not world.in_bounds(q):
				continue
			n += 1
			if world.is_surveyed(q):
				ok += 1
	return n > 0 and ok * 10 >= n * 8


func _done_message(_b: Dictionary) -> void:
	if busy() <= 1:
		world.message.emit("Sonar-Roboter: " + fertig_text())


## So viele Chunks rund um einen Ping werden auf der Karte sichtbar
func _aufdecken(r: float) -> float:
	return r / float(world.CHUNK) + 0.8


## Ping ausführen (Einzelspiel, Server und Clients über Actions "survey")
func ping(c_tiles: Vector2, r: float, bot_id: int) -> Dictionary:
	world.chart_around(c_tiles, _aufdecken(r), true)
	var found: Dictionary = world.survey_circle(c_tiles, r)
	world.hz.fx.emit("sonar", c_tiles * T, r)
	if not found.is_empty():
		var names := []
		for rt in found:
			names.append(Data.item_name(Data.RES_ITEM[rt]))
			total_found[rt] = total_found.get(rt, 0) + int(found[rt])
		world.message.emit("Sonar: " + ", ".join(names) + " gefunden")
	return found


# ---------------------------------------------------------------- Speichern & Netz
func to_array() -> Array:
	var a := []
	for b in bots:
		a.append(b["kind"])
	return a


func from_array(a: Array) -> void:
	bots = []
	_reserved = {}
	_next_id = 1
	for k in a:
		if KINDS.has(str(k)):
			add_bot(str(k))
	if bots.is_empty():
		add_bot("mk1")


## Kompakt für den Snapshot: [id, kind, x, y, state]
func pack() -> Array:
	var a := []
	for b in bots:
		a.append([b["id"], b["kind"], int(b["pos"].x), int(b["pos"].y), b["state"]])
	return a


func unpack(a: Array) -> void:
	var old := {}
	for b in bots:
		old[b["id"]] = b
	bots = []
	for e in a:
		var b: Dictionary = old.get(int(e[0]), {"id": int(e[0]), "target": Vector2.ZERO, "t": 0.0})
		b["kind"] = str(e[1])
		b["pos"] = Vector2(float(e[2]), float(e[3]))
		b["state"] = str(e[4])
		bots.append(b)

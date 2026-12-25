extends "res://scripts/buildings/building.gd"
## Radar: deckt mit Strom nach und nach alle Chunks im Umkreis auf (nächste zuerst).

const RANGE := 7.0          # Chunks
const SCAN_TIME := 2.5      # Sekunden je Chunk bei voller Leistung
const NEAR := 2.5           # dieser Umkreis bleibt dauerhaft aufgedeckt
var scan := 0.0
var spin := 0.0
var scanned := 0


func tick(dt: float) -> void:
	working = power_sat > 0.05
	if not working:
		return
	spin += dt * power_sat * 1.6
	scan += dt * power_sat
	if scan < SCAN_TIME:
		return
	scan = 0.0
	var pc: Vector2 = Vector2(center_px() / T) / float(world.CHUNK)
	var best = null
	var base := Vector2i(pc.floor())
	var best_d := INF
	var r := int(ceil(RANGE))
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var c := base + Vector2i(dx, dy)
			if not world.chunk_in_range(c) or world.chunk_charted(c):
				continue
			var d := (Vector2(c) + Vector2(0.5, 0.5)).distance_to(pc)
			if d <= RANGE and d < best_d:
				best_d = d
				best = c
	if best != null:
		world.chart(best)
		scanned += 1


func _init_building() -> void:
	world.chart_around(center_px() / T, NEAR, false)


func info() -> String:
	return "Reichweite %d Chunks (%d Felder)\nAufgedeckt: %d Gebiete" % [int(RANGE), int(RANGE * 16), scanned]


func save_state() -> Dictionary:
	return {"scan": scan, "scanned": scanned}


func load_state(d: Dictionary) -> void:
	scan = float(d.get("scan", 0.0))
	scanned = int(d.get("scanned", 0))

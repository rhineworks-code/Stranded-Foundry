extends "res://scripts/buildings/building.gd"
## Das abgestürzte Raumschiff. Nimmt Reparaturteile an (auch per Greifarm).


var delivered := {}
var launching := false
var launch_t := 0.0
const LANDUNG := 15.0


var landet := -1.0         # Modus „Neue Heimat“: Sekunden seit Beginn der Landung (-1 = steht)


func _init_building() -> void:
	for r in Data.REPAIR:
		delivered[r[0]] = 0 if world == null or world.heimat == null else int(r[1])      # dort landet es heil


func need(item: String) -> int:
	return Data.repair_need(item)


func accepts(item: String) -> bool:
	var n := need(item)
	return n > 0 and delivered.get(item, 0) < n


func insert(item: String) -> bool:
	if not accepts(item):
		return false
	delivered[item] = delivered.get(item, 0) + 1
	Sfx.play_at("deliver", center_px(), 0.8)
	if is_repaired():
		world.on_produced("ship_repaired", 1)
		world.message.emit("Die AURORA ist repariert! Klicke es an, um zu starten.")
	return true


func progress_frac() -> float:
	var total := 0.0
	var have := 0.0
	for r in Data.REPAIR:
		# Jedes Teil zählt gleich viel
		total += 1.0
		have += float(delivered.get(r[0], 0)) / float(r[1])
	return have / total


func is_repaired() -> bool:
	for r in Data.REPAIR:
		if delivered.get(r[0], 0) < int(r[1]):
			return false
	return true


func contents() -> Dictionary:
	return {}


func tick(dt: float) -> void:
	anim += dt
	if launching:
		launch_t += dt
	if landet >= 0.0:
		landet = landet + dt if landet < LANDUNG else -1.0


## Kameraziel in 3D (folgt dem startenden Schiff)
func model_pos() -> Vector3:
	var c := center_px() / 32.0
	var t := clampf(launch_t - 1.5, 0.0, 3.0) if launching else 0.0
	return Vector3(c.x + t * t * 0.6, 0.9 + t * t * 2.0, c.y)


func camera_offset() -> Vector2:
	if not launching:
		return Vector2.ZERO
	var t := clampf(launch_t - 1.5, 0.0, 2.2)
	return Vector2(t * t * 60.0, -t * t * 120.0) * 0.7


func ui_slots() -> Array:
	var r := []
	for it in Data.REPAIR:
		r.append(["%d/%d" % [delivered.get(it[0], 0), it[1]], it[0], delivered.get(it[0], 0)])
	return r


func info() -> String:
	if world.heimat != null:
		return "Unser Zuhause, bis es ein besseres gibt. Der Scanner hat die Umgebung schon erfasst."
	if is_repaired():
		return "Alle Systeme repariert. Bereit zum Start!"
	var s := "Reparaturfortschritt: %d%%\nBenötigt:" % int(progress_frac() * 100)
	for it in Data.REPAIR:
		var have: int = delivered.get(it[0], 0)
		if have < int(it[1]):
			s += "\n  %s: %d / %d" % [Data.item_name(it[0]), have, it[1]]
	s += "\n\nTeile aus dem Inventar einlegen oder per Greifarm liefern."
	return s


func save_state() -> Dictionary:
	return {"delivered": delivered} if landet < 0.0 else {"delivered": delivered, "landet": snappedf(landet, 0.01)}


func load_state(d: Dictionary) -> void:
	landet = float(d.get("landet", -1.0)) if landet < 0.0 or not d.has("landet") else landet
	var dd: Dictionary = d.get("delivered", {})
	for k in dd:
		delivered[str(k)] = int(dd[k])

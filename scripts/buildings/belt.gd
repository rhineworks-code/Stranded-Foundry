extends "res://scripts/buildings/building.gd"
## Förderband: transportiert Gegenstände in Laufrichtung, mit Kurven.

const SPEED := 2.0       # Kacheln pro Sekunde (gelbes Band)
const SPACING := 0.25
const CAPACITY := 4
const FRAMES := 16

var items: Array = []    # [{ "item": String, "p": float }] vorderster zuerst
var curve := 0           # 0 gerade, 1 Eingang rechts, -1 Eingang links
var speed := SPEED


func _init_building() -> void:
	speed = SPEED * (2.0 if type == "fast_belt" else 1.0)


func update_curve() -> void:
	curve = 0
	var behind = world.building_at(pos - dir_vec())
	if behind != null and Data.is_belt(behind.type) and behind.dir == dir:
		return
	var lt: Vector2i = pos + Data.DIRS[(dir + 3) % 4]
	var rt: Vector2i = pos + Data.DIRS[(dir + 1) % 4]
	var l = world.building_at(lt)
	var r = world.building_at(rt)
	var l_in: bool = l != null and Data.is_belt(l.type) and l.dir == (dir + 1) % 4
	var r_in: bool = r != null and Data.is_belt(r.type) and r.dir == (dir + 3) % 4
	if r_in and not l_in:
		curve = 1
	elif l_in and not r_in:
		curve = -1


func input_tile() -> Vector2i:
	if curve == 1:
		return pos + Data.DIRS[(dir + 1) % 4]
	if curve == -1:
		return pos + Data.DIRS[(dir + 3) % 4]
	return pos - dir_vec()


func can_insert_at(p: float) -> bool:
	if items.size() >= CAPACITY:
		return false
	for it in items:
		if absf(it["p"] - p) < SPACING - 0.001:
			return false
	return true


func insert_at(item: String, p: float) -> void:
	var idx := items.size()
	for i in items.size():
		if items[i]["p"] < p:
			idx = i
			break
	items.insert(idx, {"item": item, "p": p})


func find_slot(p: float) -> float:
	for off in [0.0, 0.25, -0.25, 0.375, -0.375]:
		var q := clampf(p + off, 0.0, 0.875)
		if can_insert_at(q):
			return q
	return -1.0


func accepts(_item: String) -> bool:
	return find_slot(0.5) >= 0.0


func insert(item: String) -> bool:
	var q := find_slot(0.5)
	if q < 0.0:
		return false
	insert_at(item, q)
	return true


func outputs() -> Array:
	var r := []
	for it in items:
		if not r.has(it["item"]):
			r.append(it["item"])
	return r


func take(item: String) -> bool:
	for i in items.size():
		if items[i]["item"] == item:
			items.remove_at(i)
			return true
	return false


func contents() -> Dictionary:
	var d := {}
	for it in items:
		add_to(d, it["item"], 1)
	return d


func tick(dt: float) -> void:
	if items.is_empty():
		return
	var step := speed * dt
	for i in items.size():
		var limit := 1.0 if i == 0 else float(items[i - 1]["p"]) - SPACING
		var np := minf(float(items[i]["p"]) + step, limit)
		items[i]["p"] = maxf(np, float(items[i]["p"]))
	if float(items[0]["p"]) >= 1.0:
		var nb = world.building_at(pos + dir_vec())
		if nb == null:
			return
		if Data.is_belt(nb.type):
			if (nb.dir + 2) % 4 == dir:
				return
			var entry := 0.0 if (nb.dir == dir or nb.input_tile() == pos) else 0.5
			if nb.can_insert_at(entry):
				nb.insert_at(items[0]["item"], entry)
				items.remove_at(0)
		# Maschinen nehmen nichts direkt vom Band – dafür gibt es Greifarme
		elif (nb.type == "chest" or (nb.type == "splitter" and nb.dir == dir)) and nb.accepts(items[0]["item"]):
			if nb.insert(items[0]["item"]):
				items.remove_at(0)


## Position eines Gegenstands (Fortschritt p) in Weltkoordinaten
func item_pos(p: float) -> Vector2:
	var local: Vector2
	if curve == 0:
		local = Vector2((p - 0.5) * T, 0)
	else:
		var th := PI + p * PI * 0.5
		local = Vector2(16, 16) + Vector2(cos(th), sin(th)) * 16.0
		if curve == -1:
			local.y = -local.y
	return center_px() + local.rotated(dir * PI * 0.5)


func draw(c: CanvasItem) -> void:
	var frame := int(world.time * 32.0 * speed) % FRAMES
	var tex: Texture2D = Gfx.b[type + ("_straight" if curve == 0 else "_curve")]
	c.draw_set_transform(center_px(), dir * PI * 0.5, Vector2(1, -1 if curve == -1 else 1))
	c.draw_texture_rect_region(tex, Rect2(-16, -16, 32, 32), Rect2(frame * 64, 0, 64, 64))
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func draw_items(c: CanvasItem) -> void:
	for it in items:
		draw_item_icon(c, it["item"], item_pos(float(it["p"])), 13.0)

func ui_slots() -> Array:
	var r := []
	var d := contents()
	for k in d:
		r.append(["", k, d[k]])
	return r


func info() -> String:
	return "Inhalt: " + dict_text(contents())


func save_state() -> Dictionary:
	return {"items": items}


func load_state(d: Dictionary) -> void:
	items = []
	for it in d.get("items", []):
		items.append({"item": str(it["item"]), "p": float(it["p"])})

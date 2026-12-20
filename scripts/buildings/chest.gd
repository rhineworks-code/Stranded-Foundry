extends "res://scripts/buildings/building.gd"
## Eisenkiste: Lager für bis zu 800 Gegenstände.

const CAPACITY := 800

var store := {}


func total() -> int:
	var n := 0
	for k in store:
		n += store[k]
	return n


func accepts(_item: String) -> bool:
	return total() < CAPACITY


func insert(item: String) -> bool:
	if not accepts(item):
		return false
	add_to(store, item, 1)
	return true


func outputs() -> Array:
	return store.keys()


func take(item: String) -> bool:
	if store.get(item, 0) > 0:
		add_to(store, item, -1)
		return true
	return false


func contents() -> Dictionary:
	return store.duplicate()


func draw_shadow(c: CanvasItem) -> void:
	body(c, Gfx.b["chest"], true)


func draw(c: CanvasItem) -> void:
	body(c, Gfx.b["chest"])
	var fill := float(total()) / CAPACITY
	if fill > 0.0:
		var r := rect_px()
		c.draw_rect(Rect2(r.position + Vector2(5, 27), Vector2(22, 2.5)), Color(0, 0, 0, 0.6))
		c.draw_rect(Rect2(r.position + Vector2(5, 27), Vector2(22 * fill, 2.5)), Color(0.4, 0.8, 1.0))

func ui_slots() -> Array:
	var r := []
	for k in store:
		r.append(["", k, store[k]])
	return r


func info() -> String:
	return "Belegt: %d / %d\n%s" % [total(), CAPACITY, dict_text(store)]


func save_state() -> Dictionary:
	return {"store": store}


func load_state(d: Dictionary) -> void:
	store = {}
	var s: Dictionary = d.get("store", {})
	for k in s:
		store[str(k)] = int(s[k])

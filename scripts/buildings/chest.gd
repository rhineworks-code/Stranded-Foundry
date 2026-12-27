extends "res://scripts/buildings/building.gd"
## Eisenkiste: Lager für bis zu 800 Gegenstände.

const CAPACITY := 800

var store := {}
var nur := ""                    # nimmt nur diesen Gegenstand an ("" = alles)
var bis := CAPACITY              # höchstens so viele Teile annehmen


func total() -> int:
	var n := 0
	for k in store:
		n += store[k]
	return n


func accepts(item: String) -> bool:
	return (nur == "" or item == nur) and total() < bis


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


func regler() -> Array:
	return [{"t": "Nur annehmen", "k": "n", "teil": nur, "leer": "alles"},
		{"t": "Höchstens füllen bis", "k": "b", "zahl": bis, "min": 10, "max": CAPACITY, "um": 10}]


func einstellung() -> Dictionary:
	return {"n": nur, "b": bis} if nur != "" or bis != CAPACITY else {}


func ohne_einstellung() -> Dictionary:
	return {"n": "", "b": CAPACITY}


func einstellen(d: Dictionary) -> Dictionary:
	var i := str(d.get("n", nur))
	nur = i if Data.items.has(i) else ""
	bis = clampi(int(d.get("b", bis)), 10, CAPACITY)
	return {}


func nimmt_einstellung(t: String, _d: Dictionary) -> bool:
	return t in ["chest", "container"]


func einstellung_text(d: Dictionary) -> String:
	return ("nur " + Data.item_name(str(d["n"])) if str(d.get("n", "")) != "" else "alles") + ", bis %d" % int(d.get("b", CAPACITY))


func marken() -> Array:
	return [[nur, 0.0, false]] if nur != "" else []


func info() -> String:
	return "Belegt: %d / %d\n%s" % [total(), CAPACITY, dict_text(store)]


func save_state() -> Dictionary:
	var d := {"store": store}
	if not einstellung().is_empty():
		d["e"] = einstellung()
	return d


func load_state(d: Dictionary) -> void:
	store = {}
	var s: Dictionary = d.get("store", {})
	for k in s:
		store[str(k)] = int(s[k])
	einstellen(d.get("e", ohne_einstellung()))

extends "res://scripts/buildings/building.gd"
## Steinofen: schmilzt Erze mit Kohle oder Holz.

const SRC_MAX := 50
const OUT_MAX := 100

var src_item := ""
var src_count := 0
var out_item := ""
var out_count := 0
var progress := 0.0
var fuel_kw := 90.0
var heat := 0.0   # für weiches Ein-/Ausblenden des Feuers


func _init_building() -> void:
	fuel_kw = Data.buildings[type]["fuel_kw"]


func accepts(item: String) -> bool:
	if Data.FUEL_VALUE.has(item):
		return accepts_fuel(item)
	if not Data.smelting.has(item):
		return false
	if not world.is_unlocked(Data.smelting[item]["out"]):
		return false
	if src_item == "" or src_count == 0:
		return true
	return src_item == item and src_count < SRC_MAX


func insert(item: String) -> bool:
	if not accepts(item):
		return false
	if Data.FUEL_VALUE.has(item):
		return add_fuel(item)
	src_item = item
	src_count += 1
	return true


func outputs() -> Array:
	return [out_item] if out_count > 0 else []


func take(item: String) -> bool:
	if out_count > 0 and item == out_item:
		out_count -= 1
		if out_count == 0:
			out_item = ""
		return true
	return false


func contents() -> Dictionary:
	var d := {}
	fuel_contents(d)
	if src_count > 0:
		add_to(d, src_item, src_count)
	if out_count > 0:
		add_to(d, out_item, out_count)
	return d


func tick(dt: float) -> void:
	if out_count > 0 and push_to_belt(out_item, dt):
		take(out_item)
	working = false
	heat = maxf(0.0, heat - dt * 0.8)
	if src_count == 0:
		progress = 0.0
		return
	var rec: Dictionary = Data.smelting[src_item]
	if src_count < int(rec["in"]):
		return
	if out_count >= OUT_MAX or (out_count > 0 and out_item != rec["out"]):
		return
	if not burn(fuel_kw * dt):
		return
	working = true
	heat = minf(1.0, heat + dt * 2.4)
	progress += dt / float(rec["time"])
	if progress >= 1.0:
		progress = 0.0
		src_count -= int(rec["in"])
		if src_count == 0:
			src_item = ""
		out_item = rec["out"]
		out_count += 1
		world.on_produced(out_item, 1)


func draw_shadow(c: CanvasItem) -> void:
	body(c, Gfx.b["furnace"], true)


func draw(c: CanvasItem) -> void:
	body(c, Gfx.b["furnace"])
	if src_count > 0 and not has_fuel():
		draw_status_icon(c, "fuel")


func draw_glow(c: CanvasItem, night: float) -> void:
	if heat <= 0.0:
		return
	var f: float = 0.8 + 0.2 * sin(world.time * 11.0 + pos.y * 1.3) * sin(world.time * 7.3 + pos.x)
	c.draw_texture_rect(Gfx.b["furnace_fire"], rect_px(), false, Color(1, 1, 1, heat * f))
	if night > 0.05:
		var p := center_px() + Vector2(0, 10)
		c.draw_texture_rect(Gfx.glow, Rect2(p - Vector2(70, 70), Vector2(140, 140)), false, Color(1.0, 0.45, 0.12, 0.45 * night * heat * f))


func draw_fx(c: CanvasItem) -> void:
	if heat > 0.2:
		draw_smoke(c, center_px() + Vector2(0, -2), heat * 0.6, pos.y * 0.41)

func ui_slots() -> Array:
	return [["Brennstoff", fuel_item, fuel], ["Eingang", src_item, src_count], ["Ausgang", out_item, out_count]]


func info() -> String:
	var s := fuel_text() + "\n"
	s += "Eingang: %s\n" % ("leer" if src_count == 0 else "%s × %d" % [Data.item_name(src_item), src_count])
	s += "Ausgang: %s\n" % ("leer" if out_count == 0 else "%s × %d" % [Data.item_name(out_item), out_count])
	s += "Fortschritt: %d%%" % int(progress * 100)
	return s


func save_state() -> Dictionary:
	return save_fuel({"src": src_item, "srcn": src_count, "out": out_item, "outn": out_count, "progress": progress})


func load_state(d: Dictionary) -> void:
	load_fuel(d)
	src_item = str(d.get("src", ""))
	src_count = int(d.get("srcn", 0))
	out_item = str(d.get("out", ""))
	out_count = int(d.get("outn", 0))
	progress = float(d.get("progress", 0.0))

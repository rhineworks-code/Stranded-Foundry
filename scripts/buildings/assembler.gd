extends "res://scripts/buildings/building.gd"
## Montagemaschine: stellt das gewählte Rezept mit Strom her.

const OUT_MAX := 50

var recipe := ""
var inputs := {}
var out_count := 0
var progress := 0.0
var speed := 0.75


func _init_building() -> void:
	speed = Data.buildings[type]["speed"]
	# Spezialmaschinen mit genau einem Rezept gleich einstellen
	var list := Data.machine_recipes(type)
	if not Data.is_assembler(type) and list.size() == 1:
		recipe = list[0]


func has_fluids() -> bool:
	return type in ["oil_refinery", "chemical_plant", "fermenter"]


func fluid_inputs() -> Array:
	return Data.recipes[recipe].get("fin", {}).keys() if recipe != "" else []


func fluid_outputs() -> Array:
	return Data.recipes[recipe].get("fout", {}).keys() if recipe != "" else []


func _fluid_in_possible() -> bool:
	return has_fluids()


func _fluid_out_possible() -> bool:
	return type == "oil_refinery" or type == "fermenter"


func fluid_cap(_f: String) -> float:
	return 400.0


func set_recipe(r: String) -> Dictionary:
	# Gibt zurückgegebene Gegenstände zurück
	var refund := inputs.duplicate()
	if out_count > 0 and recipe != "":
		add_to(refund, Data.produkt(recipe), out_count)
	inputs = {}
	out_count = 0
	progress = 0.0
	recipe = r
	fluids = {}
	world.fluids.dirty = true
	return refund


func einstellung() -> Dictionary:
	return {"r": recipe} if recipe != "" and Data.machine_recipes(type).size() > 1 else {}


func ohne_einstellung() -> Dictionary:
	return {"r": ""}


func einstellen(d: Dictionary) -> Dictionary:
	var r := str(d.get("r", ""))
	if r == "" and d.has("r") and recipe != "" and Data.is_assembler(type):
		return set_recipe("")
	if r == "" or r == recipe or not r in Data.machine_recipes(type) or not world.is_unlocked(r):
		return {}
	return set_recipe(r)


func nimmt_einstellung(_t: String, d: Dictionary) -> bool:
	return str(d.get("r", "")) in Data.machine_recipes(type) or str(d.get("r", "?")) == ""


func einstellung_text(d: Dictionary) -> String:
	return Data.recipe_name(str(d.get("r", "")))


func _can_craft() -> bool:
	if recipe == "":
		return false
	var rec: Dictionary = Data.recipes[recipe]
	if out_count + int(rec["out"]) > OUT_MAX:
		return false
	for k in rec["in"]:
		if inputs.get(k, 0) < int(rec["in"][k]):
			return false
	var fin: Dictionary = rec.get("fin", {})
	for f in fin:
		if float(fluids.get(f, 0.0)) < float(fin[f]):
			return false
	var fout: Dictionary = rec.get("fout", {})
	for f in fout:
		if float(fluids.get(f, 0.0)) + float(fout[f]) > fluid_cap(f):
			return false
	return true


func wants_power() -> bool:
	return _can_craft()


func accepts(item: String) -> bool:
	if recipe == "":
		return false
	var rec: Dictionary = Data.recipes[recipe]
	if not rec["in"].has(item):
		return false
	return inputs.get(item, 0) < int(rec["in"][item]) * 3


func insert(item: String) -> bool:
	if not accepts(item):
		return false
	add_to(inputs, item, 1)
	return true


func outputs() -> Array:
	return [Data.produkt(recipe)] if out_count > 0 and Data.items.has(Data.produkt(recipe)) else []


func take(item: String) -> bool:
	if out_count > 0 and item == Data.produkt(recipe):
		out_count -= 1
		return true
	return false


func contents() -> Dictionary:
	var d := inputs.duplicate()
	if out_count > 0:
		add_to(d, Data.produkt(recipe), out_count)
	return d


func tick(dt: float) -> void:
	if out_count > 0 and recipe != "" and push_to_belt(Data.produkt(recipe), dt):
		take(Data.produkt(recipe))
	working = false
	if not _can_craft() or power_sat <= 0.0:
		return
	working = true
	anim += dt * power_sat
	var rec: Dictionary = Data.recipes[recipe]
	progress += dt * speed * m_tempo * power_sat / float(rec["time"])
	if progress >= 1.0:
		progress = minf(progress - 1.0, 0.99)      # Rest mitnehmen, sonst geht bei schnellen Rezepten Tempo verloren
		for k in rec["in"]:
			add_to(inputs, k, -int(rec["in"][k]))
		var fin: Dictionary = rec.get("fin", {})
		for f in fin:
			fluids[f] = float(fluids.get(f, 0.0)) - float(fin[f])
		var fout: Dictionary = rec.get("fout", {})
		for f in fout:
			fluids[f] = minf(fluid_cap(f), float(fluids.get(f, 0.0)) + float(fout[f]) * (1.0 + m_gratis))
			world.stat_add(f, int(fout[f]))
		var n := int(rec["out"])
		if n > 0:
			n += gratis_dazu(n)
			out_count += n
			world.on_produced(Data.produkt(recipe), n)


func draw_shadow(c: CanvasItem) -> void:
	body(c, Gfx.b["assembler"], true)


func draw(c: CanvasItem) -> void:
	body(c, Gfx.b["assembler"])
	var ctr := center_px()
	sprite(c, Gfx.b["assembler_arm"], ctr, Vector2(64, 64), anim * 1.6)
	if recipe != "":
		c.draw_circle(ctr, 10.5, Color(0.08, 0.08, 0.09, 0.9))
		c.draw_arc(ctr, 10.5, 0, TAU, 24, Color(0.75, 0.6, 0.25), 1.5)
		draw_item_icon(c, recipe, ctr, 15.0)
	if progress > 0.0:
		var r := Rect2(rect_px().position + Vector2(14, 86), Vector2(68, 4))
		c.draw_rect(r, Color(0, 0, 0, 0.7))
		c.draw_rect(Rect2(r.position, Vector2(r.size.x * progress, r.size.y)), Color(0.95, 0.75, 0.2))
	draw_power_warning(c)


func draw_glow(c: CanvasItem, night: float) -> void:
	var p := rect_px().position + Vector2(84, 12)
	var col := Color(0.3, 1.0, 0.4) if working else (Color(1.0, 0.7, 0.2) if recipe != "" else Color(0.6, 0.6, 0.6))
	c.draw_circle(p, 2.2, col)
	c.draw_texture_rect(Gfx.glow, Rect2(p - Vector2(10, 10), Vector2(20, 20)), false, Color(col, 0.5 + night * 0.4))
	if working and night > 0.05:
		c.draw_texture_rect(Gfx.glow, Rect2(center_px() - Vector2(50, 50), Vector2(100, 100)), false, Color(0.6, 0.8, 1.0, 0.18 * night))

func ui_slots() -> Array:
	var r := []
	if recipe == "":
		return r
	for k in Data.recipes[recipe]["in"]:
		r.append(["Zutat", k, inputs.get(k, 0)])
	if int(Data.recipes[recipe]["out"]) > 0:
		r.append(["Ausgang", Data.produkt(recipe), out_count])
	return r


func info() -> String:
	if recipe == "":
		return "Kein Rezept gewählt"
	var rec: Dictionary = Data.recipes[recipe]
	var need := []
	for k in rec["in"]:
		need.append("%s %d/%d" % [Data.item_name(k), inputs.get(k, 0), int(rec["in"][k])])
	for f in rec.get("fin", {}):
		need.append("%s %d/%d" % [Data.fluid_name(f), int(fluids.get(f, 0.0)), int(rec["fin"][f])])
	var s := "Rezept: %s\n" % Data.recipe_name(recipe)
	s += "Zutaten: " + ", ".join(need) + "\n"
	if not rec.get("fout", {}).is_empty():
		var outs := []
		for f in rec["fout"]:
			outs.append("%s %d" % [Data.fluid_name(f), int(fluids.get(f, 0.0))])
		s += "Flüssiger Ausgang (vorne): " + ", ".join(outs) + "\n"
	s += "Ausgang: %d\n" % out_count
	s += "Fortschritt: %d%%  Strom: %d%%" % [int(progress * 100), int(power_sat * 100)]
	return s


func save_state() -> Dictionary:
	return save_fluids({"recipe": recipe, "inputs": inputs, "out": out_count, "progress": progress})


func load_state(d: Dictionary) -> void:
	recipe = str(d.get("recipe", ""))
	inputs = {}
	var inp: Dictionary = d.get("inputs", {})
	for k in inp:
		inputs[str(k)] = int(inp[k])
	out_count = int(d.get("out", 0))
	progress = float(d.get("progress", 0.0))
	load_fluids(d)

extends "res://scripts/buildings/building.gd"
## Labor: verbraucht Forschungspakete und erforscht die gewählte Technologie.

const PACK_MAX := 200
const MODULE_SLOTS := 2
const MODULE_BONUS := {"speed_module": 0.3, "speed_module_2": 0.6}

var packs := {}
var modules := 0            # Tempo-Module (Stufe 1)
var modules2 := 0           # gekühlte Tempo-Module (Stufe 2)
var unit_active := false
var unit_tech := ""
var progress := 0.0


func _tech() -> Dictionary:
	var cur: String = world.current_research
	if cur == "":
		return {}
	return Data.TECHS[cur]


func _has_packs(t: Dictionary) -> bool:
	for p in t["packs"]:
		if packs.get(p, 0) <= 0:
			return false
	return true


func speed_factor() -> float:
	return world.research_speed() * (1.0 + modules * MODULE_BONUS["speed_module"] + modules2 * MODULE_BONUS["speed_module_2"])


func wants_power() -> bool:
	var t := _tech()
	return not t.is_empty() and (unit_active or _has_packs(t))


func accepts(item: String) -> bool:
	if MODULE_BONUS.has(item):
		return modules + modules2 < MODULE_SLOTS
	return item in Data.PACKS and packs.get(item, 0) < PACK_MAX


func insert(item: String) -> bool:
	if not accepts(item):
		return false
	if item == "speed_module":
		modules += 1
	elif item == "speed_module_2":
		modules2 += 1
	else:
		add_to(packs, item, 1)
	return true


func contents() -> Dictionary:
	var d := packs.duplicate()
	if modules > 0:
		d["speed_module"] = modules
	if modules2 > 0:
		d["speed_module_2"] = modules2
	return d


func tick(dt: float) -> void:
	working = false
	var t := _tech()
	if t.is_empty():
		return
	if unit_active and unit_tech != world.current_research:
		# Forschung gewechselt: angefangene Einheit zählt für die neue Forschung
		unit_tech = world.current_research
	if not unit_active:
		if not _has_packs(t):
			return
		for p in t["packs"]:
			add_to(packs, p, -1)
		unit_active = true
		unit_tech = world.current_research
		progress = 0.0
	if power_sat <= 0.0:
		return
	working = true
	var rate := power_sat * speed_factor()
	anim += dt * rate
	progress += dt * rate / float(t["time"])
	if progress >= 1.0:
		progress = 0.0
		unit_active = false
		world.research_unit_done()


func draw_shadow(c: CanvasItem) -> void:
	body(c, Gfx.b["lab"], true)


func draw(c: CanvasItem) -> void:
	body(c, Gfx.b["lab"])
	var ctr := center_px()
	var a := 0.55 + (0.45 if working else 0.0)
	sprite(c, Gfx.b["lab_core"], ctr, Vector2(56, 56), anim * 2.2, Color(1, 1, 1, a))
	# Füllstände der Pakete
	var r := rect_px()
	for i in Data.PACKS.size():
		var n: int = packs.get(Data.PACKS[i], 0)
		if n > 0:
			var p := r.position + Vector2(38 + i * 15, 86)
			c.draw_rect(Rect2(p, Vector2(10, 3)), Color(0, 0, 0, 0.6))
			c.draw_rect(Rect2(p, Vector2(10.0 * n / PACK_MAX, 3)), Data.item_color(Data.PACKS[i]).lightened(0.2))
	for m in modules:
		draw_item_icon(c, "speed_module", r.position + Vector2(14 + m * 12, 14), 11.0)
	draw_power_warning(c)


func draw_glow(c: CanvasItem, night: float) -> void:
	if not working:
		return
	var f: float = 0.7 + 0.3 * sin(anim * 4.0)
	c.draw_texture_rect(Gfx.glow, Rect2(center_px() - Vector2(34, 34), Vector2(68, 68)), false, Color(0.3, 0.7, 1.0, (0.35 + 0.4 * night) * f))


func ui_slots() -> Array:
	var r := []
	for p in Data.PACKS:
		r.append(["", p, packs.get(p, 0)])
	r.append(["Module", "speed_module", modules])
	if modules2 > 0:
		r.append(["Kryo", "speed_module_2", modules2])
	return r


func info() -> String:
	var cur: String = world.current_research
	var s := ""
	if cur == "":
		s = "Keine Forschung gewählt – Forschungsfenster öffnen [T]\n"
	else:
		var t: Dictionary = Data.TECHS[cur]
		var names := []
		for p in t["packs"]:
			names.append(Data.item_name(p))
		s = "Forscht: %s\nBenötigt je Einheit: %s\n" % [t["name"], ", ".join(names)]
		if not unit_active and not _has_packs(t):
			s += "⚠ Es fehlen Forschungspakete!\n"
	s += "Tempo dieses Labors: %d %%  (Module: %d/%d)" % [int(speed_factor() * 100), modules + modules2, MODULE_SLOTS]
	return s


func save_state() -> Dictionary:
	return {"packs": packs, "modules": modules, "modules2": modules2, "active": unit_active, "progress": progress}


func load_state(d: Dictionary) -> void:
	packs = {}
	var pp: Dictionary = d.get("packs", {})
	for k in pp:
		packs[str(k)] = int(pp[k])
	modules = int(d.get("modules", 0))
	modules2 = int(d.get("modules2", 0))
	unit_active = bool(d.get("active", false))
	unit_tech = ""
	progress = float(d.get("progress", 0.0))

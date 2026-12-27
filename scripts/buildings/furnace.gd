extends "res://scripts/buildings/building.gd"
## Ofen: schmilzt Erze. Der Steinofen verbrennt Kohle oder Holz, die Elektroöfen brauchen nur Strom.
## Häcksler und Brikettpresse arbeiten genauso, nur mit eigener Tabelle (Data.PROCESS).

const SRC_MAX := 50
const OUT_MAX := 100

var src_item := ""
var src_count := 0
var out_item := ""
var out_count := 0
var progress := 0.0
var fuel_kw := 90.0
var speed := 1.0
var electric := false
var heat := 0.0   # für weiches Ein-/Ausblenden des Feuers
var tab := {}     # Eingelegtes -> Ergebnis


func _init_building() -> void:
	var def: Dictionary = Data.buildings[type]
	tab = Data.process_table(type)
	electric = def.has("power")
	fuel_kw = def.get("fuel_kw", 0.0)
	speed = def["speed"]


func wants_power() -> bool:
	return electric and _ready_to_smelt()


func _ready_to_smelt() -> bool:
	if src_count == 0:
		return false
	var rec: Dictionary = tab[src_item]
	return src_count >= int(rec["in"]) and out_count < OUT_MAX and (out_count == 0 or out_item == rec["out"])


func accepts(item: String) -> bool:
	if Data.FUEL_VALUE.has(item) and not electric:
		return accepts_fuel(item)
	if not tab.has(item):
		return false
	if not world.is_unlocked(tab[item]["out"]):
		return false
	if src_item == "" or src_count == 0:
		return true
	return src_item == item and src_count < SRC_MAX


func insert(item: String) -> bool:
	if not accepts(item):
		return false
	if Data.FUEL_VALUE.has(item) and not electric:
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
	var rec: Dictionary = tab[src_item]
	if not _ready_to_smelt():
		return
	var rate := speed * m_tempo
	if electric:
		rate *= power_sat
		if rate <= 0.0:
			return
	elif not burn(fuel_kw * m_strom * dt):
		return
	working = true
	heat = minf(1.0, heat + dt * 2.4)
	progress += dt * rate / float(rec["time"])
	if progress >= 1.0:
		progress = minf(progress - 1.0, 0.99)
		src_count -= int(rec["in"])
		if src_count == 0:
			src_item = ""
		out_item = rec["out"]
		var n: int = rec.get("n", 1)
		n += gratis_dazu(n)
		out_count += n
		world.on_produced(out_item, n)


func draw_shadow(c: CanvasItem) -> void:
	body(c, Gfx.b["furnace"], true)


func draw(c: CanvasItem) -> void:
	body(c, Gfx.b["furnace"])
	if not electric and src_count > 0 and not has_fuel():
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
	var r := [["Eingang", src_item, src_count], ["Ausgang", out_item, out_count]]
	if not electric:
		r.push_front(["Brennstoff", fuel_item, fuel])
	return r


func info() -> String:
	var s := ("Strom: %d%%\n" % int(power_sat * 100) if electric else fuel_text() + "\n")
	s += "Eingang: %s\n" % ("leer" if src_count == 0 else "%s × %d" % [Data.item_name(src_item), src_count])
	s += "Ausgang: %s\n" % ("leer" if out_count == 0 else "%s × %d" % [Data.item_name(out_item), out_count])
	s += "Fortschritt: %d%%" % int(progress * 100)
	return s


func save_state() -> Dictionary:
	var d := {"src": src_item, "srcn": src_count, "out": out_item, "outn": out_count, "progress": progress}
	return d if electric else save_fuel(d)


func load_state(d: Dictionary) -> void:
	if not electric:
		load_fuel(d)
	src_item = str(d.get("src", ""))
	src_count = int(d.get("srcn", 0))
	out_item = str(d.get("out", ""))
	out_count = int(d.get("outn", 0))
	progress = float(d.get("progress", 0.0))

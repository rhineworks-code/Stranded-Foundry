extends "res://scripts/buildings/building.gd"
## Bohrer (Brenner oder Elektrisch): baut Ressourcen ab und gibt sie vorne aus.

var electric := false
var speed := 0.25
var fuel_kw := 0.0
var progress := 0.0
var out_item := ""
var cursor := 0
var area: Array = []
var exhausted := false
var extra := 0               # Gratis-Teile, die noch auf die Ausgabe warten
var alt_area := Rect2i()     # früherer Abbaubereich eines verkleinerten Bohrers


func _init_building() -> void:
	electric = type == "electric_drill"
	var def: Dictionary = Data.buildings[type]
	speed = def["speed"]
	fuel_kw = def.get("fuel_kw", 0.0)
	# alte große Bohrer (abweichende Größe) behalten ihren früheren Bereich
	var ring: int = Data.drill_ring(type) if size == Data.building_size(type, dir) else (1 if electric else 0)
	_set_area(Rect2i(pos, size).grow(ring))


## Abbaubereich; bei Bohrern aus alten Spielständen kommt er aus dem Spielstand (alt_area)
func _set_area(r: Rect2i) -> void:
	area = []
	for x in range(r.position.x, r.end.x):
		for y in range(r.position.y, r.end.y):
			area.append(Vector2i(x, y))


func wants_power() -> bool:
	return electric and out_item == "" and not exhausted


func accepts(item: String) -> bool:
	return not electric and accepts_fuel(item)


func insert(item: String) -> bool:
	return not electric and add_fuel(item)


func contents() -> Dictionary:
	var d := {}
	fuel_contents(d)
	if out_item != "":
		add_to(d, out_item, 1 + extra)
	return d


func _try_output() -> void:
	if out_item == "":
		return
	var t = world.building_at(front_tile())
	if t == null:
		return
	if Data.is_belt(t.type):
		if push_to_belt(out_item, 0.0, 0.0):
			_weiter()
	elif t.accepts(out_item) and t.insert(out_item):
		_weiter()


## Ausgabe ist frei: als Nächstes kommt, was die Produktivität gratis dazugibt
func _weiter() -> void:
	if extra > 0:
		extra -= 1
	else:
		out_item = ""


func tick(dt: float) -> void:
	_try_output()
	working = false
	if out_item != "" or exhausted:
		return
	var rate := 0.0
	if electric:
		rate = power_sat
	else:
		if not burn(fuel_kw * m_strom * dt):
			return
		rate = 1.0
	if rate <= 0.0:
		return
	working = true
	anim += dt * rate
	progress += speed * m_tempo * (1.0 + world.bonus("mining")) * rate * dt
	if progress >= 1.0:
		progress -= 1.0
		_mine_one()


func _mine_one() -> void:
	for i in area.size():
		var idx := (cursor + i) % area.size()
		var t: Vector2i = area[idx]
		var rt: int = world.resource_type(t)
		if Data.res_minable(rt, "electric" if electric else "burner") and world.resource_amount(t) > 0:
			world.deplete(t, 1)
			out_item = Data.RES_ITEM[rt]
			extra = gratis_dazu(1)
			world.stat_add(out_item, 1 + extra)
			cursor = idx + 1
			return
	exhausted = true


func _rotor_center() -> Vector2:
	if electric:
		return Vector2(pos * T) + Vector2(48, 52)
	return Vector2(pos * T) + Vector2(32, 39)


func _spout_center() -> Vector2:
	var ft := Vector2(front_tile() * T) + Vector2(16, 16)
	return ft - Vector2(dir_vec()) * 16.0


func draw_shadow(c: CanvasItem) -> void:
	body(c, Gfx.b[type], true)
	sprite(c, Gfx.b["spout"], _spout_center() + SHADOW, Vector2(32, 32), dir * PI * 0.5, SHADOW_COL)


func draw(c: CanvasItem) -> void:
	body(c, Gfx.b[type])
	var rs := 64.0 if electric else 40.0
	sprite(c, Gfx.b[type + "_rotor"], _rotor_center(), Vector2(rs, rs), anim * 5.0)
	sprite(c, Gfx.b["spout"], _spout_center(), Vector2(32, 32), dir * PI * 0.5)
	if out_item != "":
		draw_item_icon(c, out_item, _spout_center() + Vector2(dir_vec()) * 4.0, 11.0)
	if not electric and not has_fuel() and not exhausted:
		draw_status_icon(c, "fuel")
	else:
		draw_power_warning(c)


func draw_glow(c: CanvasItem, night: float) -> void:
	if electric or not working:
		return
	var f: float = 0.75 + 0.25 * sin(world.time * 13.0 + pos.x)
	c.draw_texture_rect(Gfx.b["burner_drill_glow"], rect_px(), false, Color(1, 1, 1, f * (0.55 + night * 0.45)))
	if night > 0.05:
		var p := Vector2(pos * T) + Vector2(32, 12)
		c.draw_texture_rect(Gfx.glow, Rect2(p - Vector2(40, 40), Vector2(80, 80)), false, Color(1.0, 0.5, 0.15, 0.35 * night * f))


func draw_fx(c: CanvasItem) -> void:
	if not electric and working:
		draw_smoke(c, Vector2(pos * T) + Vector2(54, 25), 0.8, pos.x * 0.37)

func ui_slots() -> Array:
	var r := []
	if not electric:
		r.append(["Brennstoff", fuel_item, fuel])
	r.append(["Ausgabe", out_item, 1 if out_item != "" else 0])
	return r


func info() -> String:
	var s := ""
	if exhausted:
		s += "Ressourcen erschöpft!\n"
	if not electric:
		s += fuel_text() + "\n"
	else:
		s += "Strom: %d%%\n" % int(power_sat * 100)
	s += "Fortschritt: %d%%" % int(progress * 100)
	if out_item != "":
		s += "\nAusgabe blockiert (%s)" % Data.item_name(out_item)
	return s


func save_state() -> Dictionary:
	var d := save_fuel({"progress": progress, "out": out_item, "cursor": cursor})
	if extra > 0:
		d["extra"] = extra
	if alt_area.has_area():
		d["area"] = [alt_area.position.x, alt_area.position.y, alt_area.size.x, alt_area.size.y]
	if size != Data.building_size(type, dir):
		d["sz"] = [size.x, size.y]
	return d


func load_state(d: Dictionary) -> void:
	load_fuel(d)
	progress = float(d.get("progress", 0.0))
	out_item = str(d.get("out", ""))
	cursor = int(d.get("cursor", 0))
	extra = int(d.get("extra", 0))
	var a: Array = d.get("area", [])
	if a.size() == 4:
		alt_area = Rect2i(int(a[0]), int(a[1]), int(a[2]), int(a[3]))
		_set_area(alt_area)

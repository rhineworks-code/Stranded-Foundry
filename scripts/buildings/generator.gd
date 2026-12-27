extends "res://scripts/buildings/building.gd"
## Kohlegenerator: verbrennt Kohle/Holz und liefert bis zu 900 kW.

const SPRITE_SIZE := Vector2(64, 96)

var supply_kw := 900.0
var last_kj := 0.0
var spin := 0.0


func _init_building() -> void:
	supply_kw = Data.buildings[type]["supply"]
	fuel_max = 50


func is_generator() -> bool:
	return true


func available_supply() -> float:
	return supply_kw if has_fuel() else 0.0


func consume_supply(kj: float) -> void:
	working = kj > 0.0
	last_kj = kj
	if kj <= 0.0:
		return
	var left := kj
	while left > 0.0:
		if energy <= 0.0:
			if fuel <= 0:
				energy = 0.0
				return
			fuel -= 1
			energy += Data.FUEL_VALUE[fuel_item]
		var use := minf(left, energy)
		energy -= use
		left -= use


func accepts(item: String) -> bool:
	return accepts_fuel(item)


func insert(item: String) -> bool:
	return add_fuel(item)


func contents() -> Dictionary:
	var d := {}
	fuel_contents(d)
	return d


func tick(dt: float) -> void:
	var load_f := clampf(last_kj / (supply_kw * dt), 0.0, 1.0) if working else 0.0
	spin += dt * (0.3 + load_f * 1.7) * (1.0 if working else 0.0)
	anim += dt


func _rot() -> float:
	return dir * PI * 0.5


func _local(p: Vector2) -> Vector2:
	# Punkt im Sprite (Weltmaß, relativ zur Mitte) -> Weltposition
	return center_px() + p.rotated(_rot())


func draw_shadow(c: CanvasItem) -> void:
	sprite(c, Gfx.b["generator"], center_px() + SHADOW, SPRITE_SIZE, _rot(), SHADOW_COL)


func draw(c: CanvasItem) -> void:
	sprite(c, Gfx.b["generator"], center_px(), SPRITE_SIZE, _rot())
	sprite(c, Gfx.b["generator_wheel"], _local(Vector2(17, 20)), Vector2(26, 26), spin * 6.0)
	if not has_fuel():
		draw_status_icon(c, "fuel")


func draw_glow(c: CanvasItem, night: float) -> void:
	if not working:
		return
	var f: float = 0.8 + 0.2 * sin(world.time * 12.0 + pos.x)
	sprite(c, Gfx.b["generator_glow"], center_px(), SPRITE_SIZE, _rot(), Color(1, 1, 1, f * (0.6 + 0.4 * night)))
	if night > 0.05:
		var p := _local(Vector2(-11.5, 35))
		c.draw_texture_rect(Gfx.glow, Rect2(p - Vector2(50, 50), Vector2(100, 100)), false, Color(1.0, 0.45, 0.12, 0.4 * night * f))


func draw_fx(c: CanvasItem) -> void:
	if working:
		draw_smoke(c, _local(Vector2(18, -34)), 1.0, pos.x * 0.29)
		draw_smoke(c, _local(Vector2(18, -34)), 0.7, pos.x * 0.29 + 0.5)

func ui_slots() -> Array:
	return [["Brennstoff", fuel_item, fuel]]


func info() -> String:
	var s := fuel_text() + "\n"
	s += "Leistung: %d / %d kW\n" % [int(last_kj * 60.0), int(supply_kw)]
	if network < 0:
		s += "Kein Stromanschluss – mit [C] ein Kabel ziehen"
	else:
		s += world.power.network_text(network)
	return s


func save_state() -> Dictionary:
	return save_fuel({})


func load_state(d: Dictionary) -> void:
	load_fuel(d)

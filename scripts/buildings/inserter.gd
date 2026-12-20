extends "res://scripts/buildings/building.gd"
## Greifarm: nimmt hinten auf, legt vorne ab.
## "inserter" braucht Strom, "burner_inserter" verbrennt Kohle/Holz (und tankt sich selbst nach).

const SWING_SPEED := 1.6
const GRAB_TIME := 0.18

var hand := ""
var phase := 0.0          # 0 = Aufnahme (hinten), 1 = Ablage (vorne)
var grab := 0.0           # Greif-/Loslass-Pause unten
var burner := false
var fuel_kw := 0.0


func _init_building() -> void:
	burner = type == "burner_inserter"
	fuel_kw = Data.buildings[type].get("fuel_kw", 0.0)
	fuel_max = 5


func source():
	return world.building_at(pos - dir_vec())


func target():
	return world.building_at(pos + dir_vec())


func wants_power() -> bool:
	if burner:
		return false
	if hand != "" or phase > 0.0:
		return true
	var s = source()
	var t = target()
	if s == null or t == null:
		return false
	for it in s.outputs():
		if t.accepts(it):
			return true
	return false


# Brennstoff direkt einfüllen (Hand / anderer Greifarm)
func accepts(item: String) -> bool:
	return burner and accepts_fuel(item)


func insert(item: String) -> bool:
	return burner and add_fuel(item)


## Antrieb für diesen Schritt (0 = steht). Kohle-Greifarm verbrennt nur in Bewegung.
func _drive(dt: float) -> float:
	if not burner:
		return power_sat
	return 1.0 if burn(fuel_kw * dt) else 0.0


## Kohle-Greifarm tankt sich selbst aus der Quelle nach
func _self_refuel(s) -> bool:
	if not burner or fuel > 0 or s == null:
		return false
	for it in s.outputs():
		if Data.FUEL_VALUE.has(it) and s.take(it):
			add_fuel(it)
			return true
	return false


func tick(dt: float) -> void:
	working = false
	var rate: float = SWING_SPEED * (0.6 if burner else 1.0) * (1.0 + world.bonus("inserter"))
	if grab > 0.0:
		var g := _drive(dt)
		grab -= dt * g
		working = g > 0.0
		return
	if hand == "":
		if phase > 0.0:
			var g := _drive(dt)
			phase = maxf(0.0, phase - rate * g * dt)
			working = g > 0.0
			return
		var s = source()
		if _self_refuel(s):
			grab = GRAB_TIME
			return
		if not burner and power_sat <= 0.0:
			return
		if burner and not has_fuel():
			return
		var t = target()
		if s == null or t == null:
			return
		for it in s.outputs():
			if t.accepts(it) and s.take(it):
				hand = it
				grab = GRAB_TIME
				Sfx.play_at("inserter", center_px(), 0.5, 0.15)
				break
	else:
		if phase < 1.0:
			var g := _drive(dt)
			phase = minf(1.0, phase + rate * g * dt)
			working = g > 0.0
			return
		var t = target()
		if t != null and t.accepts(hand) and t.insert(hand):
			hand = ""
			grab = GRAB_TIME


## Greifer-Öffnung für die Darstellung: 1 = offen, 0 = geschlossen
func claw_open() -> float:
	var g := clampf(grab / GRAB_TIME, 0.0, 1.0)
	return g if hand != "" else 1.0 - g


func _arm(c: CanvasItem, shadow: bool) -> void:
	var ctr := center_px()
	var d := Vector2(dir_vec())
	var ang := (-d).angle() + PI * phase
	var reach := 22.0 - sin(phase * PI) * 7.0
	var off := SHADOW * 0.8 if shadow else Vector2.ZERO
	var mod := SHADOW_COL if shadow else Color.WHITE
	var tip := ctr + Vector2.from_angle(ang) * reach
	c.draw_set_transform(ctr + off, ang, Vector2.ONE)
	c.draw_texture_rect(Gfx.b["inserter_arm"], Rect2(-4, -4, reach + 6, 8), false, mod)
	c.draw_set_transform(tip + off, ang, Vector2.ONE)
	c.draw_texture_rect(Gfx.b["inserter_hand"], Rect2(-5, -8, 16, 16), false, mod)
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if not shadow and hand != "":
		draw_item_icon(c, hand, tip + Vector2.from_angle(ang) * 5, 12.0)


func draw_shadow(c: CanvasItem) -> void:
	_arm(c, true)


func draw(c: CanvasItem) -> void:
	c.draw_texture_rect(Gfx.b["inserter_base"], rect_px(), false)
	_arm(c, false)
	draw_power_warning(c)

func ui_slots() -> Array:
	var r := [["Hand", hand, 1 if hand != "" else 0]]
	if burner:
		r.insert(0, ["Brennstoff", fuel_item, fuel])
	return r


func info() -> String:
	var s := "Hand: " + (Data.item_name(hand) if hand != "" else "leer")
	if burner:
		s += "\n" + fuel_text()
	return s


func contents() -> Dictionary:
	var d := {hand: 1} if hand != "" else {}
	if burner:
		fuel_contents(d)
	return d


func save_state() -> Dictionary:
	var d := {"hand": hand, "phase": phase}
	return save_fuel(d) if burner else d


func load_state(d: Dictionary) -> void:
	hand = str(d.get("hand", ""))
	phase = float(d.get("phase", 0.0))
	if burner:
		load_fuel(d)

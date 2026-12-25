extends "res://scripts/buildings/building.gd"
## Greifarm: nimmt hinten auf, legt vorne ab. Sechs Bauarten (KINDS):
## der befeuerte verbrennt Kohle/Holz (und tankt sich selbst nach), alle anderen brauchen Strom.

const SWING_SPEED := 1.6
const GRAB_TIME := 0.18
const FILL_WAIT := 0.35      # so lange wartet ein Massengreifarm am Band auf weitere Teile

# speed: Tempo, reach: Felder, hand: Teile je Griff (ohne Forschung), stack: legt Stapel aufs Band
const KINDS := {
	"burner_inserter": {"speed": 0.6, "reach": 1, "hand": 1},
	"inserter": {"speed": 1.0, "reach": 1, "hand": 1},
	"long_inserter": {"speed": 1.25, "reach": 2, "hand": 1},
	"fast_inserter": {"speed": 2.6, "reach": 1, "hand": 1},
	"bulk_inserter": {"speed": 2.6, "reach": 1, "hand": 4},
	"stack_inserter": {"speed": 2.6, "reach": 1, "hand": 8, "stack": true},
}

var hand := ""
var hand_n := 0
var phase := 0.0          # 0 = Aufnahme (hinten), 1 = Ablage (vorne)
var grab := 0.0           # Greif-/Loslass-Pause unten
var burner := false
var fuel_kw := 0.0
var speed := 1.0
var reach := 1
var hand_base := 1
var stacks := false
var _wait := 0.0


func _init_building() -> void:
	burner = type == "burner_inserter"
	fuel_kw = Data.buildings[type].get("fuel_kw", 0.0)
	fuel_max = 5
	var k: Dictionary = KINDS[type]
	speed = k["speed"]
	reach = k["reach"]
	hand_base = k["hand"]
	stacks = k.get("stack", false)


## so viele Teile fasst der Greifer
func hand_max() -> int:
	return hand_base + (int(world.bonus("hand")) if hand_base > 1 else 0)


func source():
	return world.building_at(pos - dir_vec() * reach)


func target():
	return world.building_at(pos + dir_vec() * reach)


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


## Antrieb für diesen Schritt (0 = steht). Der befeuerte Greifarm verbrennt nur in Bewegung.
func _drive(dt: float) -> float:
	if not burner:
		return power_sat
	return 1.0 if burn(fuel_kw * dt) else 0.0


## Der befeuerte Greifarm tankt sich selbst aus der Quelle nach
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
	var pace: float = speed * (1.0 + world.bonus("inserter"))
	var rate := SWING_SPEED * pace
	if grab > 0.0:
		var g := _drive(dt)
		grab -= dt * g * maxf(1.0, pace * 0.8)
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
				hand_n = 1
				grab = GRAB_TIME
				_wait = FILL_WAIT
				_fill(s)
				Sfx.play_at("inserter", center_px(), 0.5, 0.15)
				break
	else:
		if phase <= 0.0 and hand_n < hand_max() and _wait > 0.0:
			# Greifer füllen; am Band kurz auf weitere gleiche Teile warten
			var s = source()
			_fill(s)
			_wait = _wait - dt if s != null and (Data.is_belt(s.type) or Data.is_splitter(s.type)) else 0.0
			if hand_n < hand_max() and _wait > 0.0:
				working = true
				return
		if phase < 1.0:
			var g := _drive(dt)
			phase = minf(1.0, phase + rate * g * dt)
			working = g > 0.0
			return
		_release()


func _fill(s) -> void:
	while s != null and hand_n < hand_max() and s.outputs().has(hand) and s.take(hand):
		hand_n += 1


func _release() -> void:
	var t = target()
	if t == null:
		return
	if Data.is_belt(t.type):
		# je Schritt ein Teil, der Stapelgreifarm gleich einen ganzen Stapel
		var n := mini(hand_n, Data.STACK) if stacks else 1
		if t.drop(hand, n, stacks):
			hand_n -= n
		elif stacks and n > 1 and t.drop(hand, 1, true):
			hand_n -= 1
	else:
		while hand_n > 0 and t.accepts(hand) and t.insert(hand):
			hand_n -= 1
	if hand_n <= 0:
		hand = ""
		hand_n = 0
		grab = GRAB_TIME


## Greifer-Öffnung für die Darstellung: 1 = offen, 0 = geschlossen
func claw_open() -> float:
	var g := clampf(grab / GRAB_TIME, 0.0, 1.0)
	return g if hand != "" else 1.0 - g


func _arm(c: CanvasItem, shadow: bool) -> void:
	var ctr := center_px()
	var d := Vector2(dir_vec())
	var ang := (-d).angle() + PI * phase
	var rr := 22.0 - sin(phase * PI) * 7.0
	var off := SHADOW * 0.8 if shadow else Vector2.ZERO
	var mod := SHADOW_COL if shadow else Color.WHITE
	var tip := ctr + Vector2.from_angle(ang) * rr
	c.draw_set_transform(ctr + off, ang, Vector2.ONE)
	c.draw_texture_rect(Gfx.b["inserter_arm"], Rect2(-4, -4, rr + 6, 8), false, mod)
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
	var r := [["Hand", hand, hand_n]]
	if burner:
		r.insert(0, ["Brennstoff", fuel_item, fuel])
	return r


func info() -> String:
	var s := "Hand: " + ("%d × %s" % [hand_n, Data.item_name(hand)] if hand != "" else "leer")
	var ex := ["reicht %d Felder weit" % reach] if reach > 1 else []
	if hand_max() > 1:
		ex.append("trägt bis zu %d Teile" % hand_max())
	if stacks:
		ex.append("legt Stapel aufs Band")
	if not ex.is_empty():
		var t := ", ".join(ex)
		s += "\n" + t.left(1).to_upper() + t.substr(1)
	if burner:
		s += "\n" + fuel_text()
	return s


func contents() -> Dictionary:
	var d := {hand: hand_n} if hand != "" else {}
	if burner:
		fuel_contents(d)
	return d


func save_state() -> Dictionary:
	var d := {"hand": hand, "n": hand_n, "phase": phase}
	return save_fuel(d) if burner else d


func load_state(d: Dictionary) -> void:
	hand = str(d.get("hand", ""))
	hand_n = maxi(1, int(d.get("n", 1))) if hand != "" else 0
	phase = float(d.get("phase", 0.0))
	if burner:
		load_fuel(d)

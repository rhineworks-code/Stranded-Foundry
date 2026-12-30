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
var _schub := {}          # zwischen Laboren: diese Sorten gibt er gerade weiter
var filter := ["", "", "", ""]
var art := 0              # 0 = nimmt alles, 1 = nur die Teile im Filter, 2 = alles außer diesen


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
	for it in _angebot(s, t):
		if darf(it) and t.nimmt(it):
			return true
	return false


## Was die Quelle für dieses Ziel hergibt. Ein Labor gibt nur an ein anderes Labor weiter, und in Laboren stapelt
## ein Greifarm nicht mehr als nötig: So kommt auch am Ende einer Reihe noch etwas an.
func _angebot(s, t) -> Array:
	if s.type == "lab":
		return s.ueberschuss(t, hand, hand_n, _schub) if t != null and t.type == "lab" else []
	if t != null and t.type == "lab":
		var l: Array = s.outputs().filter(func(i): return t.braucht_nachschub(i))
		if l.size() > 1:                       # aus einer Kiste reihum statt erst alle roten
			l.sort_custom(func(a, b): return int(t.packs.get(a, 0)) < int(t.packs.get(b, 0)))
		return l
	return s.outputs()


## Lässt der Filter diesen Gegenstand durch?
func darf(item: String) -> bool:
	return art == 0 or (item in filter) == (art == 1)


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
		for it in _angebot(s, t):
			if darf(it) and t.nimmt(it) and s.take(it):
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
	while s != null and hand_n < hand_max() and _angebot(s, target()).has(hand) and s.take(hand):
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
		while hand_n > 0 and t.nimmt(hand) and t.insert(hand):
			hand_n -= 1
	if hand_n <= 0:
		hand = ""
		hand_n = 0
		grab = GRAB_TIME


## Greifer-Öffnung für die Darstellung: 1 = offen, 0 = geschlossen
func claw_open() -> float:
	var g := clampf(grab / GRAB_TIME, 0.0, 1.0)
	return g if hand != "" else 1.0 - g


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


func regler() -> Array:
	var l := [{"t": "Filter", "k": "a", "wahl": [["Nimmt alles", 0], ["Nur diese", 1], ["Alles außer", 2]], "w": art}]
	if art > 0:
		for k in filter.size():
			if filter[k] != "" or k == 0 or filter[k - 1] != "":
				l.append({"t": "%d. Gegenstand" % (k + 1), "k": "f%d" % k, "teil": filter[k], "leer": "klicken und wählen"})
	return l


func einstellung() -> Dictionary:
	return {"a": art, "f0": filter[0], "f1": filter[1], "f2": filter[2], "f3": filter[3]} if art > 0 else {}


func ohne_einstellung() -> Dictionary:
	return {"a": 0, "f0": "", "f1": "", "f2": "", "f3": ""}


func einstellen(d: Dictionary) -> Dictionary:
	art = clampi(int(d.get("a", art)), 0, 2)
	var l := []
	for k in filter.size():
		var i := str(d.get("f%d" % k, filter[k]))
		if Data.items.has(i) and not i in l:
			l.append(i)
	while l.size() < filter.size():
		l.append("")
	filter = l
	return {}


func einstellung_text(d: Dictionary) -> String:
	var l := []
	for k in 4:
		if str(d.get("f%d" % k, "")) != "":
			l.append(Data.item_name(str(d["f%d" % k])))
	return ["nimmt alles", "nur ", "alles außer "][clampi(int(d.get("a", 0)), 0, 2)] + (", ".join(l) if int(d.get("a", 0)) > 0 else "")


func marken() -> Array:
	var l := []
	if art > 0:
		var da := filter.filter(func(i): return i != "")
		for k in da.size():
			l.append([da[k], (k - (da.size() - 1) * 0.5) * 0.32, art == 2])
	return l


func contents() -> Dictionary:
	var d := {hand: hand_n} if hand != "" else {}
	if burner:
		fuel_contents(d)
	return d


func save_state() -> Dictionary:
	var d := {"hand": hand, "n": hand_n, "phase": phase}
	if art > 0:
		d["e"] = einstellung()
	return save_fuel(d) if burner else d


func load_state(d: Dictionary) -> void:
	hand = str(d.get("hand", ""))
	hand_n = maxi(1, int(d.get("n", 1))) if hand != "" else 0
	phase = float(d.get("phase", 0.0))
	einstellen(d.get("e", ohne_einstellung()))
	if burner:
		load_fuel(d)


func entnehmen(item: String, n: int, fach: String) -> int:
	if fach != "Hand":
		return super(item, n, fach)
	if item != hand:
		return 0
	var m := clampi(n, 0, hand_n)
	hand_n -= m
	if hand_n == 0:
		hand = ""
	return m

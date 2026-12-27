extends "res://scripts/buildings/belt.gd"
## Teleportband: Was am Eingang bis zum Portal läuft, erscheint sofort am Portal des verbundenen Ausgangs.
## Eingang und Ausgang liegen höchstens reach() Kacheln auseinander und brauchen beide Strom.

const PORTAL := 0.5                      # Lage des Portals auf der Kachel
const NONE := Vector2i(-99999, -99999)

var mode := "in"          # "in" / "out"
var link := NONE          # Kachel der Gegenstelle
var _busy := 0.0          # läuft nach dem letzten Teil noch kurz weiter
var sent := 0
var flash := 0.0          # kurzer Lichtblitz beim Durchgang (nur Optik)


func reach() -> float:
	return Data.TELEPORT_R + world.bonus("teleport")


func in_reach_of(p: Vector2i) -> bool:
	return Vector2(world.unten(p) - world.unten(pos)).length() <= reach() + 0.01


## Gegenstelle, sofern sie noch steht und zurückverweist
func mate():
	if link == NONE:
		return null
	var b = world.building_at(link)
	return b if b != null and b.type == type and b.link == pos else null


func unlink() -> void:
	var m = mate()
	if m != null:
		m.link = NONE
	link = NONE


## Mit einem anderen Teleportband verbinden: dieses wird Eingang, das andere Ausgang. Gibt einen Fehlertext zurück.
func connect_to(o) -> String:
	if o == null or o == self or o.type != type:
		return "Hier steht kein anderes Teleportband"
	if not in_reach_of(o.pos):
		return "Zu weit weg – höchstens %d Felder" % int(reach())
	unlink()
	o.unlink()
	mode = "in"
	o.mode = "out"
	link = o.pos
	o.link = pos
	return ""


## Nach dem Aufstellen: mit dem zuletzt gebauten freien Eingang im Umkreis verbinden
func auto_link() -> void:
	for i in range(world.buildings.size() - 1, -1, -1):
		var b = world.buildings[i]
		if b != self and b.type == type and b.mode == "in" and b.mate() == null and in_reach_of(b.pos):
			b.connect_to(self)
			return


func update_curve() -> void:
	curve = 0


func input_tile() -> Vector2i:
	return pos - dir_vec()


func next_belt():
	return null if mode == "in" else super.next_belt()


func wants_power() -> bool:
	if _busy > 0.0 or not items.is_empty():
		return true
	var m = mate()
	return m != null and m._busy > 0.0


func _on() -> bool:
	return power_sat > 0.05


# Der Ausgang nimmt nur an, was aus dem Portal kommt
func can_insert_at(p: float) -> bool:
	return (mode == "in" or p >= PORTAL) and super.can_insert_at(p)


func try_put(item: String, p: float, n := 1, merge := false) -> bool:
	return (mode == "in" or p >= PORTAL) and super.try_put(item, p, n, merge)


func find_slot(p: float) -> float:
	if mode == "in":
		var q := 0.2
		return q if can_insert_at(q) else -1.0
	return super.find_slot(p)


func tick(dt: float) -> void:
	_busy = maxf(0.0, _busy - dt)
	flash = maxf(0.0, flash - dt * 5.0)
	working = _busy > 0.0 and _on()
	if items.is_empty():
		return
	if mode == "out":
		_busy = 1.5
		_pass_on(_advance(speed * dt))
		return
	var over := _advance(speed * dt, PORTAL)
	if float(items[0]["p"]) < PORTAL:
		return
	var m = mate()
	if m == null:
		return
	_busy = 1.5
	m._busy = 1.5
	if not _on() or not m._on():
		return
	var it: Dictionary = items[0]
	if m.try_put(it["item"], PORTAL + over, int(it["n"])) or m.try_put(it["item"], PORTAL, int(it["n"])):
		sent += int(it["n"])
		flash = 1.0
		m.flash = 1.0
		items.remove_at(0)
		_rest_n = -1


func info() -> String:
	var m = mate()
	var s := "Eingang" if mode == "in" else "Ausgang"
	if m == null:
		s += " – nicht verbunden (Umkreis %d Felder)" % int(reach())
	else:
		s += " – verbunden, %d Felder bis zum %s" % [int(round(Vector2(link - pos).length())), "Ausgang" if mode == "in" else "Eingang"]
		if m.network < 0:
			s += "\nDie Gegenstelle hat keinen Strom"
		if mode == "in":
			s += "\nÜbertragen: %d" % sent
	return s + "\nInhalt: " + dict_text(contents())


func save_state() -> Dictionary:
	var d := super.save_state()
	d["mode"] = mode
	d["sent"] = sent
	if link != NONE:
		d["lx"] = link.x
		d["ly"] = link.y
	return d


func load_state(d: Dictionary) -> void:
	super.load_state(d)
	mode = str(d.get("mode", "in"))
	sent = int(d.get("sent", 0))
	link = Vector2i(int(d["lx"]), int(d["ly"])) if d.has("lx") else NONE

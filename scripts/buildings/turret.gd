extends "res://scripts/buildings/building.gd"
## Geschützturm (Munition) bzw. Laserturm (Strom): schießt automatisch auf Kreaturen und Nester.

const AMMO_MAX := 50

var laser := false
var ammo := 0
var range_t := 14.0
var dmg := 10.0
var rate := 0.3
var cd := 0.0
var aim := 0.0          # Turmdrehung (Radiant, Welt)
var target := {}
var shot_t := 0.0       # für Mündungsfeuer/Laserstrahl
var shots := 0


func _init_building() -> void:
	laser = type == "laser_turret"
	if laser:
		range_t = 18.0
		dmg = 18.0
		rate = 0.5


func armor() -> float:
	return 1.5


func wants_power() -> bool:
	return laser


func accepts(item: String) -> bool:
	return not laser and item == "ammo" and ammo < AMMO_MAX


func insert(item: String) -> bool:
	if not accepts(item):
		return false
	ammo += 1
	return true


func contents() -> Dictionary:
	return {"ammo": ammo} if ammo > 0 else {}


func outputs() -> Array:
	return []


func tick(dt: float) -> void:
	cd = maxf(0.0, cd - dt)
	shot_t = maxf(0.0, shot_t - dt)
	working = false
	var ready := power_sat > 0.5 if laser else ammo > 0
	target = world.hz.nearest_enemy(center_px(), range_t * T)
	if laser:
		power_kw = 20.0 if target.is_empty() else 600.0
	if target.is_empty():
		return
	var want: float = (target["pos"] - center_px()).angle()
	aim = lerp_angle(aim, want, minf(1.0, dt * 14.0))
	if not ready:
		return
	working = true
	if cd > 0.0 or absf(angle_difference(aim, want)) > 0.45:
		return
	cd = rate
	shot_t = 0.12 if not laser else 0.2
	shots += 1
	if not laser:
		ammo -= 1
	world.hz.damage_enemy(target, dmg)


func is_consumer() -> bool:
	return laser


func ui_slots() -> Array:
	return [] if laser else [["Munition", "ammo", ammo]]


func info() -> String:
	var s := ""
	if laser:
		s = "Strom: %d%%\n" % int(power_sat * 100)
	else:
		s = "Munition: %d / %d\n" % [ammo, AMMO_MAX]
	s += "Reichweite: %d Felder · Schaden: %d\n" % [int(range_t), int(dmg)]
	s += "Haltbarkeit: %d / %d" % [int(hp), int(max_hp())]
	if not target.is_empty():
		s += "\nZiel erfasst!"
	return s


func save_state() -> Dictionary:
	return {"ammo": ammo}


func load_state(d: Dictionary) -> void:
	ammo = int(d.get("ammo", 0))

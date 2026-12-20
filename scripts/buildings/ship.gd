extends "res://scripts/buildings/building.gd"
## Das abgestürzte Raumschiff. Nimmt Reparaturteile an (auch per Greifarm).

const SPRITE := Vector2(192, 128)

var delivered := {}
var launching := false
var launch_t := 0.0


func _init_building() -> void:
	for r in Data.REPAIR:
		delivered[r[0]] = 0


func need(item: String) -> int:
	return Data.repair_need(item)


func accepts(item: String) -> bool:
	var n := need(item)
	return n > 0 and delivered.get(item, 0) < n


func insert(item: String) -> bool:
	if not accepts(item):
		return false
	delivered[item] = delivered.get(item, 0) + 1
	Sfx.play_at("deliver", center_px(), 0.8)
	if is_repaired():
		world.on_produced("ship_repaired", 1)
		world.message.emit("Die AURORA ist repariert! Klicke es an, um zu starten.")
	return true


func progress_frac() -> float:
	var total := 0.0
	var have := 0.0
	for r in Data.REPAIR:
		# Jedes Teil zählt gleich viel
		total += 1.0
		have += float(delivered.get(r[0], 0)) / float(r[1])
	return have / total


func is_repaired() -> bool:
	for r in Data.REPAIR:
		if delivered.get(r[0], 0) < int(r[1]):
			return false
	return true


func contents() -> Dictionary:
	return {}


func tick(dt: float) -> void:
	anim += dt
	if launching:
		launch_t += dt


func _launch_offset() -> Vector2:
	if not launching:
		return Vector2.ZERO
	var t := maxf(0.0, launch_t - 1.5)
	return Vector2(t * t * 60.0, -t * t * 120.0)


## Kameraziel in 3D (folgt dem startenden Schiff)
func model_pos() -> Vector3:
	var c := center_px() / 32.0
	var t := clampf(launch_t - 1.5, 0.0, 3.0) if launching else 0.0
	return Vector3(c.x + t * t * 0.6, 0.9 + t * t * 2.0, c.y)


func camera_offset() -> Vector2:
	if not launching:
		return Vector2.ZERO
	var t := clampf(launch_t - 1.5, 0.0, 2.2)
	return Vector2(t * t * 60.0, -t * t * 120.0) * 0.7


func _launch_scale() -> float:
	if not launching:
		return 1.0
	return 1.0 + maxf(0.0, launch_t - 1.5) * 0.35


func draw_shadow(c: CanvasItem) -> void:
	var ctr := center_px()
	c.draw_texture_rect(Gfx.story["scorch"], Rect2(ctr - Vector2(170, 130), Vector2(340, 260)), false, Color(1, 1, 1, 0.9 * (1.0 - progress_frac() * 0.6)))
	# Trümmer
	var deb: Texture2D = Gfx.story["debris"]
	var spots := [Vector2(-130, 60), Vector2(118, -78), Vector2(-90, -88), Vector2(140, 70), Vector2(-150, -10), Vector2(30, 98)]
	for i in spots.size():
		if float(i) / spots.size() < progress_frac():
			continue
		c.draw_set_transform(ctr + spots[i], i * 1.3, Vector2.ONE)
		c.draw_texture_rect_region(deb, Rect2(-12, -12, 24, 24), Rect2((i % 4) * 64, 0, 64, 64))
		c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var off := _launch_offset()
	var sc := _launch_scale()
	var a := 0.4 / sc
	c.draw_texture_rect(_tex(), Rect2(ctr + SHADOW * (1.0 + off.length() * 0.02) + Vector2(off.x, 0) - SPRITE * 0.5, SPRITE), false, Color(0, 0, 0, a))


func _tex() -> Texture2D:
	return Gfx.story["ship"] if is_repaired() else Gfx.story["ship_wreck"]


func draw(c: CanvasItem) -> void:
	var ctr := center_px() + _launch_offset()
	var sc := _launch_scale()
	var sz := SPRITE * sc
	if launching and launch_t > 0.5:
		# Triebwerksflammen
		for y in [-25.0, 25.0]:
			var p := ctr + Vector2(-96, y) * sc
			var fl := (40.0 + 14.0 * sin(anim * 40.0 + y)) * sc * minf(1.0, launch_t)
			c.draw_texture_rect(Gfx.glow, Rect2(p - Vector2(fl * 3.0, fl * 0.7), Vector2(fl * 3.2, fl * 1.4)), false, Color(1, 0.65, 0.25, 0.95))
			c.draw_texture_rect(Gfx.glow, Rect2(p - Vector2(fl * 1.6, fl * 0.35), Vector2(fl * 1.7, fl * 0.7)), false, Color(1, 1, 0.9, 1))
	c.draw_texture_rect(Gfx.story["ship_wreck"], Rect2(ctr - sz * 0.5, sz), false)
	var p := progress_frac()
	if p > 0.0:
		c.draw_texture_rect(Gfx.story["ship"], Rect2(ctr - sz * 0.5, sz), false, Color(1, 1, 1, p))


func draw_fx(c: CanvasItem) -> void:
	var dmg := 1.0 - progress_frac()
	if launching:
		var ctr := center_px() + _launch_offset()
		for i in 6:
			draw_smoke(c, ctr + Vector2(-100, randf_range(-30, 30)), 1.0, i * 0.17)
		return
	if dmg > 0.05:
		var ctr := center_px()
		draw_smoke(c, ctr + Vector2(-40, -14), dmg, 0.1)
		draw_smoke(c, ctr + Vector2(26, 20), dmg * 0.8, 0.55)
		if dmg > 0.5:
			draw_smoke(c, ctr + Vector2(-80, 36), dmg * 0.7, 0.3)


func draw_glow(c: CanvasItem, night: float) -> void:
	var dmg := 1.0 - progress_frac()
	var ctr := center_px()
	if dmg > 0.05 and not launching:
		for f in [[Vector2(-38, -12), 1.0], [Vector2(24, 20), 0.7]]:
			var fl: float = 0.7 + 0.3 * sin(anim * 9.0 + f[1] * 5.0) * sin(anim * 5.3)
			var p: Vector2 = ctr + f[0]
			var r: float = 14.0 * f[1] * dmg + 4.0
			c.draw_texture_rect(Gfx.glow, Rect2(p - Vector2(r, r), Vector2(r, r) * 2), false, Color(1, 0.55, 0.15, fl * dmg))
			if night > 0.05:
				c.draw_texture_rect(Gfx.glow, Rect2(p - Vector2(80, 80), Vector2(160, 160)), false, Color(1, 0.4, 0.1, 0.35 * night * fl * dmg))
	# Positionslichter
	if is_repaired() or progress_frac() > 0.5:
		var blink := 1.0 if int(anim * 1.5) % 2 == 0 else 0.15
		var off := _launch_offset()
		var sc := _launch_scale()
		for l in [[Vector2(-8, -57), Color(0.3, 1, 0.4)], [Vector2(-8, 57), Color(1, 0.3, 0.3)]]:
			var p: Vector2 = ctr + off + l[0] * sc
			c.draw_texture_rect(Gfx.glow, Rect2(p - Vector2(10, 10), Vector2(20, 20)), false, Color(l[1], blink))


func ui_slots() -> Array:
	var r := []
	for it in Data.REPAIR:
		r.append(["%d/%d" % [delivered.get(it[0], 0), it[1]], it[0], delivered.get(it[0], 0)])
	return r


func info() -> String:
	if is_repaired():
		return "Alle Systeme repariert. Bereit zum Start!"
	var s := "Reparaturfortschritt: %d%%\nBenötigt:" % int(progress_frac() * 100)
	for it in Data.REPAIR:
		var have: int = delivered.get(it[0], 0)
		if have < int(it[1]):
			s += "\n  %s: %d / %d" % [Data.item_name(it[0]), have, it[1]]
	s += "\n\nTeile aus dem Inventar einlegen oder per Greifarm liefern."
	return s


func save_state() -> Dictionary:
	return {"delivered": delivered}


func load_state(d: Dictionary) -> void:
	var dd: Dictionary = d.get("delivered", {})
	for k in dd:
		delivered[str(k)] = int(dd[k])

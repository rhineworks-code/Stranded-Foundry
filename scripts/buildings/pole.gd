extends "res://scripts/buildings/building.gd"
## Strommast: verbindet Netze (Reichweite 7,5) und versorgt 5x5 Bereich.

const SUPPLY_RADIUS := 2
const WIRE_REACH := 7.5


func covers(b) -> bool:
	for t in b.tiles():
		if absi(t.x - pos.x) <= SUPPLY_RADIUS and absi(t.y - pos.y) <= SUPPLY_RADIUS:
			return true
	return false


func _rect() -> Rect2:
	return Rect2(Vector2(pos * T) + Vector2(0, -32), Vector2(32, 64))


## Befestigungspunkte der Isolatoren (links, rechts)
func anchors() -> Array:
	var o := _rect().position
	return [o + Vector2(6, 7.5), o + Vector2(26, 7.5)]


func draw_shadow(c: CanvasItem) -> void:
	# Schatten: Mast schräg nach rechts unten geworfen
	var base := Vector2(pos * T) + Vector2(16, 26)
	var tr := Transform2D(Vector2(1, 0), Vector2(-0.9, -0.45), base)
	c.draw_set_transform_matrix(tr)
	c.draw_texture_rect(Gfx.b["pole"], Rect2(-16, -58, 32, 64), false, SHADOW_COL)
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func draw(c: CanvasItem) -> void:
	c.draw_texture_rect(Gfx.b["pole"], _rect(), false)


func info() -> String:
	if network < 0:
		return "Nicht verbunden"
	return world.power.network_text(network)

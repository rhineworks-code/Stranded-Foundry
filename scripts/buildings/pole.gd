extends "res://scripts/buildings/building.gd"
## Strommasten aller Größen: Kabel zieht der Spieler von Hand (kabel.gd). Umspannwerke versorgen auch die Felder ringsum (um).
## Reichweiten stehen in Data.POLES.

var weit := 12.0
var um := -1
var blick := 0.0               # Ausleger stehen quer zu den Leitungen (nur Optik)


func _init_building() -> void:
	weit = Data.POLES[type]["weit"]
	um = Data.POLES[type]["um"]


func mitte() -> Vector2:
	return Vector2(world.unten(pos)) + Vector2(size) * 0.5


## versorgte Felder
func bereich() -> Rect2i:
	return Rect2i(world.unten(pos), size).grow(maxi(um, 0))


func covers(b) -> bool:
	return um >= 0 and bereich().intersects(Rect2i(world.unten(b.pos), b.size)) and absf(b.fuss_y() - fuss_y()) < 5.0


func versorgt() -> bool:
	return network >= 0 and network < world.power.networks.size() and world.power.networks[network]["supply"] + world.power.networks[network]["bat"] > 0.0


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
	var s := "Kabel bis %d Felder · %d von %d Anschlüssen belegt\n" % [int(weit), world.Kabel.belegt(world, pos), world.Kabel.anschluesse(type)]
	if um >= 0:
		s += "Versorgt %d × %d Felder ringsum auch ohne Kabel\n" % [size.x + 2 * um, size.y + 2 * um]
	if network < 0:
		return s + "Nicht verbunden"
	return s + world.power.network_text(network)

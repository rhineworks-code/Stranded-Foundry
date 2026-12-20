extends Control
## Weltraum-Hintergrund: Sternenfeld mit Parallaxe, Nebel, Planet. Für Menü und Intro.

var stars: Array = []          # [Vector2 pos (0..1), depth, size, phase]
var scroll := Vector2.ZERO     # Verschiebung in Pixeln (wird vom Besitzer gesetzt)
var t := 0.0
var planet_pos := Vector2(0.78, 1.05)   # relativ zur Bildschirmgröße
var planet_radius := 0.55               # relativ zur Höhe
var show_planet := true
var shake := Vector2.ZERO


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 420:
		stars.append([Vector2(rng.randf(), rng.randf()), rng.randf_range(0.1, 1.0), rng.randf_range(0.6, 2.2), rng.randf() * TAU])


func _process(delta: float) -> void:
	t += delta
	queue_redraw()


func _draw() -> void:
	var sz := size
	draw_rect(Rect2(Vector2.ZERO, sz), Color(0.01, 0.015, 0.035))
	# Nebelschleier
	var soft: Texture2D = Gfx.soft
	var neb := [[Vector2(0.25, 0.3), 0.9, Color(0.35, 0.15, 0.5, 0.18)], [Vector2(0.65, 0.2), 0.7, Color(0.1, 0.3, 0.55, 0.16)],
		[Vector2(0.45, 0.7), 1.0, Color(0.5, 0.2, 0.25, 0.10)]]
	for n in neb:
		var c: Vector2 = n[0] * sz - scroll * 0.03
		var r: float = n[1] * sz.y
		draw_texture_rect(soft, Rect2(c - Vector2(r, r), Vector2(r, r) * 2), false, n[2])
	# Sterne
	for s in stars:
		var d: float = s[1]
		var p: Vector2 = s[0] * sz - scroll * d * 0.25 + shake * d
		p.x = fposmod(p.x, sz.x)
		p.y = fposmod(p.y, sz.y)
		var tw: float = 0.6 + 0.4 * sin(t * (1.0 + d * 2.0) + s[3])
		var r: float = s[2] * (0.5 + d * 0.6)
		var col := Color(0.8 + 0.2 * d, 0.85 + 0.1 * d, 1.0, tw * (0.35 + d * 0.65))
		if r > 1.6:
			draw_texture_rect(soft, Rect2(p - Vector2(r, r) * 2.5, Vector2(r, r) * 5), false, Color(col, col.a * 0.35))
		draw_circle(p, r * 0.55, col)
	# Planet
	if show_planet:
		var pr := planet_radius * sz.y
		var pc := planet_pos * sz + shake * 0.3
		draw_texture_rect(Gfx.glow, Rect2(pc - Vector2(pr, pr) * 1.35, Vector2(pr, pr) * 2.7), false, Color(0.3, 0.55, 1.0, 0.25))
		draw_texture_rect(Gfx.story["planet"], Rect2(pc - Vector2(pr, pr), Vector2(pr, pr) * 2), false)

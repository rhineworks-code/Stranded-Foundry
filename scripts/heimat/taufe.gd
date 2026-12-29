extends CanvasLayer
## Der Name des Planeten, einmal groß im Bild, wenn er vergeben wird.

const BREIT := preload("res://assets/fonts/Michroma-Regular.ttf")
const FEIN := preload("res://assets/fonts/ChakraPetch-Regular.ttf")
const DAUER := 9.0

var main = null
var _t := 0.0
var _l: Array[Label] = []
var _strich: ColorRect


func _ready() -> void:
	layer = 28
	var h = main.world.heimat
	var tage := maxi(1, int((h.world.time - h.erste_landung) / h.world.DAY_LENGTH) + 1)
	for e in [[BREIT, 58, h.planet.to_upper()], [FEIN, 24, "Gegründet am Tag %d  ·  %d Menschen  ·  100 %% bewohnbar" % [tage, h.siedler.size()]]]:
		var l := Label.new()
		l.add_theme_font_override("font", e[0])
		l.add_theme_font_size_override("font_size", e[1])
		l.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.75))
		l.add_theme_constant_override("shadow_offset_y", 3)
		l.add_theme_constant_override("shadow_outline_size", 10)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.text = e[2]
		l.modulate.a = 0.0
		add_child(l)
		_l.append(l)
	_strich = ColorRect.new()
	_strich.color = Color(1.0, 0.74, 0.36)
	_strich.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_strich)
	main.ui.close_windows()
	Sfx.play("erfolg", 1.0)


func _process(dt: float) -> void:
	_t += dt
	var g: Vector2 = get_viewport().get_visible_rect().size
	var aus := 1.0 - smoothstep(DAUER - 1.4, DAUER, _t)
	_l[0].position = Vector2((g.x - _l[0].size.x) * 0.5, g.y * 0.30)
	_l[1].position = Vector2((g.x - _l[1].size.x) * 0.5, g.y * 0.30 + 104)
	_l[0].modulate.a = smoothstep(0.3, 1.6, _t) * aus
	_l[1].modulate.a = smoothstep(1.6, 2.8, _t) * aus
	var b := (_l[1].size.x + 60.0) * smoothstep(0.8, 2.2, _t)
	_strich.size = Vector2(b, 2)
	_strich.position = Vector2((g.x - b) * 0.5, g.y * 0.30 + 92)
	_strich.modulate.a = aus
	if _t >= DAUER:
		queue_free()

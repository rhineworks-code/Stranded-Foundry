extends CanvasLayer
## Anfang im Modus „Neue Heimat“: Die HELIOS landet. Feste Kamera am Boden, die dem Schiff folgt, schmale Balken und ein Titel.
## Jede Taste überspringt. Gerechnet wird mit ship.landet, das Schiff selbst bewegen schiff3d.gd und models.gd.

const SCHIFF := preload("res://scripts/view3d/schiff3d.gd")
const BREIT := preload("res://assets/fonts/Michroma-Regular.ttf")
const FEIN := preload("res://assets/fonts/ChakraPetch-Regular.ttf")
const T := 32.0

var main = null
var _ort := Vector3.INF
var _fov := 0.0
var _blick := Vector3.INF
var _balken: Array[ColorRect] = []
var _titel: Label
var _unter: Label
var _weiter: Label
var _schwarz: ColorRect


func _init() -> void:
	layer = 30


func _ready() -> void:
	for i in 2:
		var b := ColorRect.new()
		b.color = Color.BLACK
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(b)
		_balken.append(b)
	_titel = _text(BREIT, 34)
	_titel.text = "NEUE HEIMAT"
	_unter = _text(FEIN, 21)
	_unter.text = "Tag 1  ·  95 % wie die Erde"
	_weiter = _text(FEIN, 15)
	_weiter.text = "Überspringen: beliebige Taste"
	_schwarz = ColorRect.new()
	_schwarz.color = Color.BLACK
	_schwarz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_schwarz.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_schwarz)


func _text(f: Font, gr: int) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", gr)
	l.add_theme_color_override("font_color", Color(0.93, 0.96, 1.0))
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.modulate.a = 0.0
	add_child(l)
	return l


## Standort mit freier Sicht auf den Landeplatz
func _standort() -> void:
	var w = main.world
	var c: Vector2 = main.ship.center_px() / T
	var y0: float = main.view.gy(c.x, c.y)
	var best := INF
	for i in 24:
		var a := i * TAU / 24.0
		for r in [12.0, 14.0, 16.0]:
			var p := c + Vector2(cos(a), sin(a)) * float(r)
			var y: float = main.view.gy(p.x, p.y)
			var n := absf(y - y0) * 2.0 + absf(float(r) - 13.0) * 0.3 + (1.0 if w.is_water(Vector2i(p.floor())) else 0.0)
			# am schönsten schräg von vorn (Nase zeigt nach +X)
			n += absf(angle_difference(a, 0.75)) * 1.2
			for k in range(3, int(r) + 3):
				var q := c + Vector2(cos(a), sin(a)) * k
				for d in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, -1)]:
					var t: Vector2i = Vector2i(q.floor()) + d
					if Data.deco_fest(w.deco_at(t)) or w.is_rock(t):
						n += 6.0
					elif w.deco_at(t) != w.NO_DECO:
						n += 0.4
				if main.view.gy(q.x, q.y) > maxf(y, y0) + 0.9:
					n += 5.0
			if n < best:
				best = n
				_ort = Vector3(p.x, maxf(y, y0 - 0.5) + 1.25, p.y)


## je Bild, nach view.update()
func kamera(dt: float) -> void:
	var s: float = main.ship.landet
	var c: Vector2 = main.ship.center_px() / T
	if _ort == Vector3.INF:
		_standort()
	var y0: float = main.view.gy(c.x, c.y)
	var k: float = clampf(s / SCHIFF.DAUER, 0.0, 1.0)
	var h: float = SCHIFF.bahn(k)[0]
	var ziel := Vector3(c.x, y0 + 1.5 + h, c.y)
	_blick = ziel if _blick == Vector3.INF else _blick.lerp(ziel, 1.0 - exp(-dt * 6.0))
	var cam: Camera3D = main.view.cam
	if _fov == 0.0:
		_fov = cam.fov
	var wackel: float = SCHIFF.bahn(k)[1] * clampf(1.0 - h / 30.0, 0.0, 1.0) * 0.03
	var t := Time.get_ticks_msec() * 0.001
	var o := _ort + Vector3(sin(t * 31.0), sin(t * 37.0 + 1.0), sin(t * 29.0 + 2.0)) * wackel
	o = o.lerp(Vector3(c.x, y0 + 1.6, c.y), 0.10 * smoothstep(SCHIFF.DAUER - 1.0, 16.0, s))
	cam.global_position = main.view.position + o
	cam.look_at(main.view.position + _blick)
	cam.fov = lerpf(24.0, 46.0, smoothstep(0.0, 0.75, k))
	# Titel
	var g: Vector2 = get_viewport().get_visible_rect().size
	var bh := g.y * 0.085 * smoothstep(0.0, 0.6, s) * (1.0 - smoothstep(14.2, 14.8, s))
	for i in 2:
		_balken[i].size = Vector2(g.x, bh)
		_balken[i].position = Vector2(0, 0 if i == 0 else g.y - bh)
	var x := g.x * 0.055
	_titel.position = Vector2(x, g.y * 0.70)
	_unter.position = Vector2(x + 2, g.y * 0.70 + 50)
	_titel.modulate.a = smoothstep(2.0, 3.2, s) * (1.0 - smoothstep(8.6, 9.6, s))
	_unter.modulate.a = smoothstep(2.8, 4.0, s) * (1.0 - smoothstep(8.6, 9.6, s))
	_weiter.position = Vector2(g.x - _weiter.size.x - x, g.y - g.y * 0.085 + 14)
	_weiter.modulate.a = 0.6 * smoothstep(1.0, 2.0, s) * (1.0 - smoothstep(12.0, 13.0, s))
	_schwarz.color.a = maxf(1.0 - smoothstep(0.1, 1.2, s), smoothstep(14.1, 14.7, s))


## Überspringen mit irgendeinem Knopf; gibt true zurück, wenn das Ereignis dazu gehört
func eingabe(e: InputEvent) -> bool:
	if main.ship.landet < 0.6:
		return true
	if (e is InputEventKey or e is InputEventMouseButton or e is InputEventJoypadButton) and e.is_pressed() and not e.is_echo():
		main.landung_ende()
	return true


func ende() -> void:
	if _fov > 0.0:
		main.view.cam.fov = _fov
	queue_free()

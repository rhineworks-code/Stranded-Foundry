extends Control
## Startseiten vor dem Hauptmenü: 1. Studio-Logo „Rhineworks GMNG“ in 3D, 2. Entwickler und Mitwirkende.
## Jede Seite läuft einige Sekunden, Klick oder Taste springt weiter. Die Titelmelodie beginnt schon hier.

const LogoPage := preload("res://scripts/splash/logo_page.gd")
const CreditsPage := preload("res://scripts/splash/credits_page.gd")
const TIMES := [4.8, 5.0]            # Anzeigedauer der Seiten in Sekunden
const FADE := 0.45
# schon einmal laden, damit das Hauptmenü danach ohne Wartezeit aufgeht
## ohne pilot.glb: ein Modell mit Skelett im Hintergrund zu laden, während gezeichnet wird, kann das Spiel anhalten
const PRELOAD := ["res://assets/cockpit/cockpit.res", "res://assets/cockpit/tafeln.png", "res://assets/cockpit/schirme.png", "res://assets/aurora/aurora_wrack.glb", "res://assets/aurora/wrack_farbe.png", "res://assets/aurora/wrack_normal.png", "res://assets/aurora/wrack_orm.png", "res://assets/aurora/aurora_truemmer.glb", "res://assets/pilot/pilot_farbe.png", "res://assets/pilot/pilot_normal.png", "res://assets/terrain/ground_a.res", "res://assets/terrain/ground_n.res",
	"res://assets/branding/logo.png", "res://assets/intro/puff.png"]

var page: Control
var index := -1
var t := 0.0
var leaving := -1.0
var hint: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = Color(0.012, 0.014, 0.020)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	hint = Label.new()
	hint.text = "Klick zum Überspringen"
	hint.add_theme_font_override("font", CreditsPage.FONT)
	hint.add_theme_font_size_override("font_size", 14)
	hint.add_theme_color_override("font_color", Color(0.75, 0.80, 0.86, 0.45))
	hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	hint.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hint.offset_right = -24
	hint.offset_bottom = -18
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hint)
	for p in PRELOAD:
		if ResourceLoader.exists(p):
			ResourceLoader.load_threaded_request(p)
	Music.set_menu(true)
	_next()


func _next() -> void:
	index += 1
	if page != null:
		page.queue_free()
		page = null
	if index >= TIMES.size():
		set_process(false)
		get_tree().change_scene_to_file.call_deferred("res://menu.tscn")
		return
	page = LogoPage.new() if index == 0 else CreditsPage.new()
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.modulate.a = 0.0
	add_child(page)
	move_child(page, 1)
	t = 0.0
	leaving = -1.0


func skip() -> void:
	if leaving < 0.0 and page != null:
		leaving = FADE


func _input(e: InputEvent) -> void:
	if (e is InputEventMouseButton and e.pressed) or (e is InputEventKey and e.pressed and not e.echo):
		get_viewport().set_input_as_handled()
		skip()


func _process(delta: float) -> void:
	if page == null:
		return
	delta = minf(delta, 0.05)            # der erste, langsame Frame soll nichts verschlucken
	t += delta
	page.update(t)
	if leaving < 0.0 and t >= float(TIMES[index]) - FADE:
		leaving = FADE
	if leaving >= 0.0:
		leaving -= delta
		page.modulate.a = minf(page.modulate.a, maxf(leaving / FADE, 0.0))
		if leaving < 0.0:
			_next()
	else:
		page.modulate.a = clampf(t / 0.35, 0.0, 1.0)

extends CanvasLayer
## Kleine Leistungsanzeige in einer Ecke (Konsole: „leistung“): Bilder pro Sekunde mit Verlauf, CPU, GPU, RAM, Grafikspeicher.
## CPU und GPU sind die Rechenzeiten des Spiels je Bild; die Prozentzahl sagt, wie viel der Bildzeit sie brauchen.

const N := 90                    # Bilder im Verlauf
const BREIT := 214.0

var _p: Control
var _zeit := PackedFloat32Array()
var _i := 0
var _t := 0.0
var _werte := {}
var _cpu := 0.0                  # Mittel, ms je Bild
var _gpu := 0.0
var _bild := 16.0
var _phys := 0                   # Physikzeit seit dem letzten Bild (µs)
var _von := 0
var _letzt := 0
var _pvon := 0


## Zwei Messpunkte: ganz am Anfang und ganz am Ende aller Skripte eines Bildes
class Marke extends Node:
	var ziel = null
	var ende := false
	func _init(z, e: bool) -> void:
		ziel = z
		ende = e
		process_mode = Node.PROCESS_MODE_ALWAYS
		process_priority = 100000 if e else -100000
		process_physics_priority = process_priority
	func _process(dt: float) -> void:
		if ende: ziel._bild_ende(dt)
		else: ziel._von = Time.get_ticks_usec()
	func _physics_process(_dt: float) -> void:
		if ende: ziel._phys += Time.get_ticks_usec() - ziel._pvon
		else: ziel._pvon = Time.get_ticks_usec()


func _init() -> void:
	layer = 80
	process_mode = Node.PROCESS_MODE_ALWAYS
	_zeit.resize(N)
	add_child(Marke.new(self, false))
	add_child(Marke.new(self, true))
	_p = Control.new()
	_p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_p.draw.connect(_malen)
	add_child(_p)


func _ready() -> void:
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)


func _exit_tree() -> void:
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), false)


func _bild_ende(dt: float) -> void:
	var rid := get_viewport().get_viewport_rid()
	var jetzt := Time.get_ticks_usec()
	var ms := (jetzt - _letzt) / 1000.0 if _letzt > 0 else dt * 1000.0
	_letzt = jetzt
	var cpu := (jetzt - _von + _phys) / 1000.0 + RenderingServer.get_frame_setup_time_cpu() + RenderingServer.viewport_get_measured_render_time_cpu(rid)
	_phys = 0
	var g := 0.06
	_cpu = lerpf(_cpu, cpu, g)
	_gpu = lerpf(_gpu, RenderingServer.viewport_get_measured_render_time_gpu(rid), g)
	_bild = lerpf(_bild, ms, g)
	_zeit[_i % N] = ms
	_i += 1
	_t -= ms / 1000.0
	if _t <= 0.0:
		_t = 0.4
		var m := OS.get_memory_info()
		var ges: float = float(m.get("physical", 0)) / 1073741824.0
		# unter Windows zählt „available“ die Auslagerungsdatei mit, „free“ ist der freie Arbeitsspeicher
		var frei: float = clampf(float(m.get("free" if OS.get_name() == "Windows" else "available", 0)) / 1073741824.0, 0.0, ges)
		_werte = {"fps": Engine.get_frames_per_second(), "ram": ges - frei, "ges": ges, "vram": Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1073741824.0, "cpu": _cpu, "gpu": _gpu, "bild": _bild}
	_p.queue_redraw()


static func _farbe(anteil: float) -> Color:
	return Color(0.55, 0.92, 0.60) if anteil < 0.7 else Color(1.0, 0.80, 0.35) if anteil < 0.92 else Color(1.0, 0.45, 0.35)


func _malen() -> void:
	if _werte.is_empty():
		return
	var gr := _p.get_viewport_rect().size
	var hoch := 124.0
	var o := Vector2(10.0 if Settings.leistung != "rechts" else gr.x - BREIT - 10.0, gr.y - hoch - 10.0)
	_p.draw_rect(Rect2(o, Vector2(BREIT, hoch)), Color(0.03, 0.04, 0.05, 0.72))
	_p.draw_rect(Rect2(o, Vector2(2, hoch)), Color(1.0, 0.65, 0.2, 0.9))
	var f := ThemeDB.fallback_font
	var grau := Color(0.68, 0.73, 0.80)
	var weiss := Color(0.93, 0.95, 0.98)
	var zeile := func(y: float, name: String, wert: String, farbe: Color, rechts := "") -> void:
		_p.draw_string(f, o + Vector2(10, y), name, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, grau)
		_p.draw_string(f, o + Vector2(52, y), wert, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, farbe)
		if rechts != "":
			_p.draw_string(f, o + Vector2(BREIT - 78, y), rechts, HORIZONTAL_ALIGNMENT_RIGHT, 70, 12, grau)
	var b: float = maxf(_werte["bild"], 0.01)
	var fps: float = _werte["fps"]
	zeile.call(16.0, "FPS", "%d" % fps, _farbe(0.0 if fps >= 55 else 0.8 if fps >= 30 else 1.0), "%.1f ms" % b)
	var c: float = _werte["cpu"] / b
	var g: float = _werte["gpu"] / b
	zeile.call(66.0, "CPU", "%d %%" % mini(100, roundi(c * 100.0)), _farbe(c), "%.1f ms" % _werte["cpu"])
	if _werte["gpu"] > 0.0:
		zeile.call(82.0, "GPU", "%d %%" % mini(100, roundi(g * 100.0)), _farbe(g), "%.1f ms" % _werte["gpu"])
	else:
		zeile.call(82.0, "GPU", "–", grau, "")
	if _werte["ges"] > 0.0:
		zeile.call(98.0, "RAM", "%.1f / %.0f GB" % [_werte["ram"], _werte["ges"]], _farbe(_werte["ram"] / _werte["ges"]))
	zeile.call(114.0, "VRAM", "%.2f GB" % _werte["vram"], weiss)
	# Verlauf der Bildzeiten: je Bild ein Strich, 33 ms = ganze Höhe
	for i in N:
		var ms: float = _zeit[(_i + i) % N]
		if ms > 0.0:
			var h := clampf(ms / 33.3, 0.02, 1.0) * 26.0
			_p.draw_rect(Rect2(o + Vector2(10 + i * (BREIT - 20) / N, 50.0 - h), Vector2(1.6, h)), _farbe(0.0 if ms < 18.0 else 0.8 if ms < 34.0 else 1.0))

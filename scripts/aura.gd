extends Control
## AURA, die Bord-KI, im Spiel: Funkspruch mit Stimme, blinkende Ziele in der
## Welt und ein Richtungspfeil am Bildrand. Führt vom Intro in die ersten
## Minuten: Eisenerz und Wrackteil → erste Platten → Höhle im nächsten Berg.

const T := 32.0
const CY := Color(0.42, 0.93, 1.0)

var main: Node
var step := 99              # 0 Ziele markiert, 1 Platten fehlen, 2 Berg suchen, 99 fertig
var targets: Array = []     # {pos (Kacheln), name, h, done}
var _t := 0.0
var _check := 0.0
var _msg := ""
var _msg_t := 99.0
var _msg_len := 0.0
var _delay := 0.0
var _queue: Array = []
var _was_cave := false
var _last_weather := "clear"
var _rain_said := false
var _lamp_said := -999.0
var texte := preload("res://scripts/aura_texte.gd").new()    # Funksprüche zu Ereignissen
var _font: Font


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_font = get_theme_default_font()


func on_new_world() -> void:
	targets = []
	_queue = []
	_msg = ""
	texte.main = main
	texte.aura = self
	texte.on_new_world()
	_was_cave = main.world.in_hoehle(main.player_pos / T)
	var w = main.world
	step = 99 if Net.is_client() or w.gen < 2 else int(w.opts.get("aura", 99))
	if step == 0:
		_targets0()
		_delay = 1.6
		say("aura_marked", "Zwei Ziele markiert: ein Wrackteil und Eisenerz.", 5.5)
	elif step == 2:
		_target_mountain()


## alle Ziele samt dem der Führung (Erste Schritte)
func ziele() -> Array:
	return targets + main.ui.einstieg.ziele()


func _tile() -> Vector2i:
	return Vector2i((main.player_pos / T).floor())


func _set_step(s: int) -> void:
	step = s
	main.world.opts["aura"] = s


func say(voice: String, text: String, secs: float) -> void:
	_queue.append([voice, text, secs])


## wartende Sprüche, deren Aufnahme so anfängt, verwerfen
func raus(anfang: String) -> void:
	_queue = _queue.filter(func(q): return not str(q[0]).begins_with(anfang))


func _targets0() -> void:
	var w = main.world
	var sp: Vector2i = w.scrap_pos()
	if w.hz.wrecks.has(sp):
		targets.append({"id": "scrap", "pos": Vector2(sp) + Vector2.ONE, "name": "WRACKTEIL", "tip": "anklicken zum Durchsuchen", "h": 0.6})
	var c: Vector2 = w.center()
	var best := INF
	var bp := Vector2i(-1, -1)
	for y in range(int(c.y) - 45, int(c.y) + 46):
		for x in range(int(c.x) - 45, int(c.x) + 46):
			var i: int = w.ix(x, y)
			if w.res_type[i] == Data.RES_IRON and w.res_amount[i] > 0:
				var d := Vector2(x, y).distance_squared_to(c + Vector2(6.5, 7.5))
				if d < best:
					best = d
					bp = Vector2i(x, y)
	if best < INF and not Settings.fuehrung:          # sonst zeigt die Führung aufs Erz
		targets.append({"id": "iron", "pos": Vector2(bp) + Vector2(0.5, 0.5), "name": "EISENERZ", "tip": "Leertaste halten zum Abbauen", "h": 0.4})


func _target_mountain() -> void:
	targets = []
	var g: Vector2 = main.world.mountains.start_gate()
	targets.append({"id": "cave", "pos": g, "name": "HÖHLENEINGANG", "tip": "Hohlräume, seltene Rohstoffe", "h": 1.6})


func _process(delta: float) -> void:
	if main == null or main.world == null:
		return
	_t += delta
	var busy: bool = main.ui.blocks_input() or main.paused or main.outro
	visible = not busy
	if busy:
		return
	_delay -= delta
	_msg_t += delta
	if _delay <= 0.0 and _msg_t > _msg_len and not _queue.is_empty():
		var q: Array = _queue.pop_front()
		_msg = q[1]
		_msg_len = q[2]
		_msg_t = 0.0
		Sfx.play("hud_beep", 0.5, 0.0)
		Sfx.play(q[0], 0.9, 0.0)
	_check -= delta
	if _check <= 0.0:
		_check = 0.4
		_progress()
	queue_redraw()


func _progress() -> void:
	var w = main.world
	texte.pruefen(0.4)
	var cave: bool = w.in_hoehle(main.player_pos / T)
	if cave and not _was_cave and _t - _lamp_said > 600.0:
		_lamp_said = _t
		say("aura_cave", "Kein Tageslicht. Helmlampe aktiv.", 4.5)
	_was_cave = cave
	# neue Landschaft: AURA meldet, was sie misst
	var b: int = w.biome_at(_tile())
	if b != 0 and not cave:
		var seen := int(w.opts.get("seen_bio", 0))
		if seen & (1 << b) == 0:
			w.opts["seen_bio"] = seen | (1 << b)
			var bt: Array = [["aura_rust", "Wüste. Hoher Eisenanteil im Boden."], ["aura_ice", "Eisregion erreicht. Außentemperatur: minus 40 Grad."],
				["aura_lava", "Vulkangebiet. Vorsicht, der Boden ist hier flüssig."], ["aura_shroom", "Unbekannte Biolumineszenz. Der ganze Wald leuchtet."]][b - 1]
			say(bt[0], bt[1], 5.5)
	# Wetterwarnung
	var wt: String = w.hz.weather
	if wt != _last_weather:
		_last_weather = wt
		var wm: Array = {"storm": ["aura_storm", "Achtung. Eine Gewitterfront nähert sich.\nBlitzableiter prüfen."], "sandstorm": ["aura_sand", "Sandsturm voraus. Die Sicht wird schlecht."],
			"meteors": ["aura_meteor", "Warnung! Meteoritenschauer. Bitte Deckung suchen."], "rain": ["aura_rain", "Regen setzt ein. Das Wasser ist unbedenklich."]}.get(wt, [])
		if not wm.is_empty() and (wt != "rain" or not _rain_said):
			_rain_said = _rain_said or wt == "rain"
			say(wm[0], wm[1], 5.0)
	if step == 99:
		return
	for i in range(targets.size() - 1, -1, -1):
		var g: Dictionary = targets[i]
		var done := false
		match g["id"]:
			"scrap": done = not w.hz.wrecks.has(w.scrap_pos())
			"iron": done = w.inv_count("iron_ore") > 0 or int(w.produced.get("iron_plate", 0)) > 0
			"cave": done = cave
		if done:
			targets.remove_at(i)
			Sfx.play("hud_beep", 0.6, 0.0)
	if step == 0 and targets.is_empty():
		_set_step(1)
	if step <= 1 and int(w.produced.get("iron_plate", 0)) >= 10 and not main.ui.einstieg.an() and _queue.is_empty() and _msg_t > _msg_len + 1.5:
		_set_step(2)
		_target_mountain()
		say("aura_mountain", "Gute Arbeit. Ich messe Hohlräume in einem Berg.\nDort könnten seltene Rohstoffe liegen.", 8.0)
	elif step == 2 and targets.is_empty():
		_set_step(99)


# ---------------------------------------------------------------- Zeichnen
func _draw() -> void:
	var fs := clampf(size.y / 1080.0, 0.85, 1.6)
	for g in ziele():
		_marker(g, fs)
	if _msg != "" and _msg_t < _msg_len:
		_panel(fs)


func _marker(g: Dictionary, fs: float) -> void:
	var p: Vector2 = g["pos"]
	var d: float = p.distance_to(main.player_pos / T)
	var a := clampf(0.62 + 0.38 * sin(_t * 5.0), 0.0, 1.0)
	var cam: Camera3D = main.view.cam
	var wp := Vector3(p.x, float(g["h"]), p.y)
	var s: Vector2 = main.view.unproject(wp)
	var behind: bool = main.view.behind(wp)
	var m := Vector2(90, 120) * fs
	var safe := Rect2(m, size - m * 2.0 - Vector2(0, 70) * fs)
	var c := Color(CY, a)
	var label := "%s  %d m" % [g["name"], int(round(d * 2.0))]
	if not behind and safe.has_point(s):
		var r := clampf(260.0 / maxf(cam.position.distance_to(wp), 1.0), 20.0, 54.0) * fs
		for k in 4:
			var q := Vector2(1 if k % 2 == 0 else -1, 1 if k < 2 else -1)
			var e := s + q * r
			draw_line(e, e - Vector2(q.x * r * 0.45, 0), c, 2.2 * fs, true)
			draw_line(e, e - Vector2(0, q.y * r * 0.45), c, 2.2 * fs, true)
		var top := s - Vector2(0, r + 12 * fs + 3 * fs * sin(_t * 5.0))
		draw_colored_polygon(PackedVector2Array([top, top + Vector2(-7, -10) * fs, top + Vector2(7, -10) * fs]), c)
		_text(top - Vector2(0, 32 * fs), label, 17 * fs, CY)
		if d < 9.0:
			_text(top - Vector2(0, 14 * fs), Eingabe.text(g["tip"]), 13 * fs, Color(0.85, 0.93, 0.96))
		return
	# außerhalb des Bildes: Pfeil am Rand
	var mid := safe.get_center()
	var dir := s - mid
	if behind:
		dir = -dir
		dir.y = absf(dir.y) + safe.size.y * 0.4
	if dir.length() < 1.0:
		dir = Vector2.DOWN
	var k := minf(safe.size.x * 0.5 / maxf(absf(dir.x), 0.01), safe.size.y * 0.5 / maxf(absf(dir.y), 0.01))
	var e2 := mid + dir * k
	var u := dir.normalized()
	var n := u.orthogonal()
	draw_colored_polygon(PackedVector2Array([e2 + u * 17 * fs, e2 - u * 8 * fs + n * 11 * fs, e2 - u * 3 * fs, e2 - u * 8 * fs - n * 11 * fs]), c)
	_text(e2 + Vector2(0, -24 * fs if e2.y > mid.y else 36 * fs), label, 16 * fs, CY)


func _text(p: Vector2, s: String, sz: float, col: Color) -> void:
	var w := _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, int(sz)).x
	var q := Vector2(clampf(p.x - w * 0.5, 8.0, size.x - w - 8.0), p.y)
	draw_string_outline(_font, q, s, HORIZONTAL_ALIGNMENT_LEFT, -1, int(sz), 5, Color(0, 0.03, 0.05, 0.85))
	draw_string(_font, q, s, HORIZONTAL_ALIGNMENT_LEFT, -1, int(sz), col)


func _panel(fs: float) -> void:
	var a := clampf(minf(_msg_t * 5.0, (_msg_len - _msg_t) * 2.0), 0.0, 1.0)
	var shown := _msg.substr(0, int(_msg_t * 26.0))
	var lines := shown.split("\n")
	var full := _msg.split("\n")
	var sz := int(19 * fs)
	var w := 0.0
	for l in full:
		w = maxf(w, _font.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x)
	w += 96 * fs
	var h := (40 + full.size() * 25) * fs
	var r := Rect2((size.x - w) * 0.5, 108 * fs, w, h)
	draw_rect(r, Color(0.02, 0.06, 0.09, 0.82 * a))
	draw_rect(Rect2(r.position, Vector2(3 * fs, h)), Color(CY, a))
	draw_line(r.position, r.position + Vector2(w, 0), Color(CY, 0.35 * a), 1.0)
	# Stimmanzeige
	var talk := 1.0 if _msg_t < _msg_len - 1.4 else 0.15
	for k in 7:
		var v := (0.25 + 0.75 * absf(sin(_t * (7.0 + k * 1.7) + k * 2.1))) * talk
		var bx := r.position.x + (18 + k * 6) * fs
		draw_line(Vector2(bx, r.position.y + h * 0.5 - v * 14 * fs), Vector2(bx, r.position.y + h * 0.5 + v * 14 * fs + 1), Color(CY, a), 3 * fs)
	var x := r.position.x + 74 * fs
	draw_string(_font, Vector2(x, r.position.y + 22 * fs), "AURA", HORIZONTAL_ALIGNMENT_LEFT, -1, int(13 * fs), Color(CY, a))
	for k in lines.size():
		draw_string(_font, Vector2(x, r.position.y + (45 + k * 25) * fs), lines[k], HORIZONTAL_ALIGNMENT_LEFT, -1, sz, Color(0.92, 0.97, 1.0, a))

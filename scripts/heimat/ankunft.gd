extends "res://scripts/heimat/landung.gd"
## Die Arche landet: dieselbe feste Kamera wie bei der HELIOS am Anfang, nur viel weiter weg. Jede Taste überspringt.

const ARCHE := preload("res://scripts/view3d/arche3d.gd")
const LANG := 25.0               # Sekunden vor dem Aufsetzen beginnt der Film …
const NACH := 5.0                # … und bleibt danach noch stehen

var _s := 0.0


func _ready() -> void:
	super()
	_titel.text = "DIE ARCHE"
	_unter.text = "Sechzig Menschen und ein Wald unter Glas"


## Läuft der Film gerade? t: Sekunden bis zum Aufsetzen (negativ = danach)
static func rest(h) -> float:
	if h == null or h.arche_ort.is_empty() or h.schiff.is_empty():
		return INF
	if h.schiff["z"] == "anflug":
		return h.anflug_t() - float(h.schiff["t"]) if h.ist_arche() else INF
	return -float(h.schiff["t"]) if h.schiff["z"] == "steht" and h.arche() != null and h.ist_arche() else INF


func _mitte() -> Array:
	var h = main.world.heimat
	var sz := Vector2(Data.building_size("ark", h.arche_ort[1]))
	var c: Vector2 = Vector2(h.arche_ort[0]) + sz * 0.5
	return [c, main.view._ground_span(c, sz).y, -int(h.arche_ort[1]) * PI * 0.5]


func _standort() -> void:
	var w = main.world
	var e := _mitte()
	var c: Vector2 = e[0]
	var best := INF
	for i in 32:
		var a := i * TAU / 32.0
		for r in [25.0, 29.0, 33.0]:
			var p := c + Vector2(cos(a), sin(a)) * float(r)
			var y: float = main.view.gy(p.x, p.y)
			# am schönsten schräg von vorn
			var n: float = absf(absf(angle_difference(a, -float(e[2]))) - 0.75) * 3.0 + absf(y - e[1]) * 0.8 + (2.0 if w.is_water(Vector2i(p.floor())) else 0.0)
			for k in range(8, int(r) + 3, 2):
				var q := c + Vector2(cos(a), sin(a)) * k
				var t := Vector2i(q.floor())
				if k > r - 9.0:
					n += 3.0 if Data.deco_fest(w.deco_at(t)) or w.is_rock(t) else 0.0
				var b = w.building_at(t)
				n += 1.5 if b != null and b.size.x > 1 else 0.0
				n += 4.0 if main.view.gy(q.x, q.y) > maxf(y, e[1]) + 1.2 else 0.0
			if n < best:
				best = n
				_ort = Vector3(p.x, maxf(y, e[1] - 1.0) + 1.5, p.y)


func kamera(dt: float) -> void:
	var h = main.world.heimat
	var t := LANG - rest(h)
	_s += dt
	if _ort == Vector3.INF:
		_standort()
	var e := _mitte()
	var c: Vector2 = e[0]
	var k := clampf(1.0 - rest(h) / h.sichtbar_t(), 0.0, 1.0)
	var l := ARCHE.anflug(k)
	var nase := Vector3(cos(e[2]), 0, -sin(e[2]))
	var ziel := Vector3(c.x, e[1] + 4.2 + l[1], c.y) - nase * float(l[0])
	_blick = ziel if _blick == Vector3.INF else _blick.lerp(ziel, 1.0 - exp(-dt * 5.0))
	var cam: Camera3D = main.view.cam
	if _fov == 0.0:
		_fov = cam.fov
	var wackel: float = l[3] * clampf(1.0 - float(l[1]) / 34.0, 0.0, 1.0) * 0.045
	var z := Time.get_ticks_msec() * 0.001
	cam.global_position = main.view.position + _ort + Vector3(sin(z * 29.0), sin(z * 35.0 + 1.0), sin(z * 27.0 + 2.0)) * wackel
	cam.look_at(main.view.position + _blick)
	cam.fov = lerpf(26.0, 58.0, smoothstep(0.35, 0.95, k))
	var g: Vector2 = get_viewport().get_visible_rect().size
	var aus := LANG + NACH
	var bh := g.y * 0.085 * smoothstep(0.0, 0.6, _s) * (1.0 - smoothstep(aus - 0.7, aus - 0.1, t))
	for i in 2:
		_balken[i].size = Vector2(g.x, bh)
		_balken[i].position = Vector2(0, 0 if i == 0 else g.y - bh)
	var x := g.x * 0.055
	_titel.position = Vector2(x, g.y * 0.70)
	_unter.position = Vector2(x + 2, g.y * 0.70 + 50)
	_titel.modulate.a = smoothstep(LANG - 4.0, LANG - 2.5, t) * (1.0 - smoothstep(aus - 1.6, aus - 0.9, t))
	_unter.modulate.a = smoothstep(LANG - 3.0, LANG - 1.5, t) * (1.0 - smoothstep(aus - 1.6, aus - 0.9, t))
	_weiter.position = Vector2(g.x - _weiter.size.x - x, g.y - g.y * 0.085 + 14)
	_weiter.modulate.a = 0.6 * smoothstep(1.0, 2.0, _s) * (1.0 - smoothstep(aus - 2.0, aus - 1.0, t))
	_schwarz.color.a = maxf(1.0 - smoothstep(0.05, 0.7, _s), smoothstep(aus - 0.6, aus - 0.1, t))


func eingabe(e: InputEvent) -> bool:
	if _s > 0.6 and (e is InputEventKey or e is InputEventMouseButton or e is InputEventJoypadButton) and e.is_pressed() and not e.is_echo():
		main.ankunft_ende()
	return true

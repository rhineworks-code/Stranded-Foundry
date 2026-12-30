extends RefCounted
## Farbstimmung des fertigen Bildes (Color Grading) und Leuchthöfe (Bloom): je nach Landschaft, Tageszeit und Wetter.
## Die Farben laufen über eine Kurve je Kanal (eine 128 Punkte breite Textur), Schatten und Lichter getrennt getönt.
## view3d ruft update() nach allen anderen Lichtänderungen auf.

## Stimmung: [Schatten (dazu), Lichter (mal), Sättigung, Kontrast]
const LAND := [
	[Vector3(-0.004, 0.002, 0.012), Vector3(1.02, 1.005, 0.965), 0.92, 1.07],        # Grasland: klar, leicht warm
	[Vector3(-0.004, 0.012, 0.022), Vector3(1.05, 1.0, 0.90), 0.94, 1.11],           # Wüste: goldene Lichter, kühle Schatten
	[Vector3(-0.012, 0.006, 0.036), Vector3(0.95, 1.0, 1.04), 0.84, 1.09],           # Eis: klares Blau
	[Vector3(0.026, -0.004, -0.004), Vector3(1.06, 0.97, 0.88), 0.95, 1.09],         # Vulkan: Glut in den Schatten
	[Vector3(0.016, -0.008, 0.036), Vector3(0.97, 1.0, 1.04), 1.06, 1.08],           # Pilzwald: violett und satt
]
const M := preload("res://scripts/view3d/mat.gd")
const P4 := preload("res://scripts/view3d/pack4.gd")
const PUNKTE := 128

var view
var env: Environment
var bild: ImageTexture
var _im: Image
var _s := Vector3.ZERO
var _l := Vector3.ONE
var _sat := 0.92
var _kon := 1.07
var _set_s := Vector3.INF
var _set_l := Vector3.INF
var _neu := true


func _init(p_view) -> void:
	view = p_view
	env = view.env
	env.adjustment_enabled = true
	_im = Image.create(PUNKTE, 1, false, Image.FORMAT_RGBAF)
	# Leuchthof aus mehreren Größen: enger Schein um die Lampe, weicher Hof darum
	for i in 7:
		env.set_glow_level(i, [0.0, 0.7, 1.0, 0.8, 0.45, 0.2, 0.0][i])


func update(dt: float, day: float) -> void:
	var hz = view.world.hz
	var wk: float = hz.weather_k
	var cave: float = view.mv.cave_k
	var bio: Vector4 = view.atm.bio
	var abend: float = view.atm.dusk * (1.0 - cave)
	var nacht := (1.0 - day) * (1.0 - cave)
	_bloom(maxf(1.0 - day, cave), abend)
	if view.foto != null:
		return                              # dort bestimmt der gewählte Bildlook
	if not Settings.grading:
		env.adjustment_color_correction = null
		env.adjustment_saturation = 0.82
		env.adjustment_contrast = 1.06
		_neu = true
		_set_s = Vector3.INF
		return
	# ---- Landschaft
	var rest := clampf(1.0 - bio.x - bio.y - bio.z - bio.w, 0.0, 1.0)
	var s := Vector3.ZERO
	var l := Vector3.ZERO
	var sat := 0.0
	var kon := 0.0
	var summe := rest + bio.x + bio.y + bio.z + bio.w
	for i in 5:
		var g: float = (rest if i == 0 else bio[i - 1]) / maxf(summe, 0.001)
		if g > 0.0:
			s += LAND[i][0] * g
			l += LAND[i][1] * g
			sat += LAND[i][2] * g
			kon += LAND[i][3] * g
	# ---- Tageszeit
	s += Vector3(-0.006, 0.0, 0.032) * abend + Vector3(-0.004, 0.006, 0.034) * nacht
	l *= Vector3.ONE.lerp(Vector3(1.05, 1.0, 0.89), abend) * Vector3.ONE.lerp(Vector3(0.95, 1.0, 1.05), nacht)
	sat += 0.02 * abend
	kon -= 0.04 * nacht                     # sonst saufen dunkle Bereiche ab
	# ---- unter Tage
	s = s.lerp(Vector3(-0.004, 0.004, 0.016), cave)
	l = l.lerp(Vector3(1.03, 1.0, 0.95), cave)
	kon = lerpf(kon, 1.05, cave)
	# ---- Wetter
	var aussen := wk * (1.0 - cave)
	match hz.weather:
		"rain", "storm":
			l *= Vector3.ONE.lerp(Vector3(0.96, 1.0, 1.02), aussen)
			sat *= lerpf(1.0, 0.82 if hz.weather == "rain" else 0.74, aussen)
			kon -= 0.05 * aussen
		"sandstorm":
			l *= Vector3.ONE.lerp(Vector3(1.05, 0.99, 0.84), aussen)
			s += Vector3(0.020, 0.008, -0.010) * aussen
			sat *= lerpf(1.0, 0.92, aussen)
		"meteors":
			l *= Vector3.ONE.lerp(Vector3(1.04, 0.98, 0.93), aussen)
	# ---- weich nachziehen
	var k := 1.0 if _neu else minf(1.0, dt * 1.5)
	_neu = false
	_s = _s.lerp(s, k)
	_l = _l.lerp(l, k)
	_sat = lerpf(_sat, sat, k)
	_kon = lerpf(_kon, kon, k)
	env.adjustment_saturation = _sat
	env.adjustment_contrast = _kon
	if (_s - _set_s).length() > 0.0008 or (_l - _set_l).length() > 0.003:
		_kurve()


func _kurve() -> void:
	_set_s = _s
	_set_l = _l
	for i in PUNKTE:
		var x := i / float(PUNKTE - 1)
		var c := Color.WHITE
		var tief := (1.0 - x) * (1.0 - x) * minf(1.0, x * 7.0)        # Schwarz bleibt Schwarz
		for j in 3:
			c[j] = clampf(x * lerpf(1.0, _l[j], x) + _s[j] * tief, 0.0, 1.0)
		_im.set_pixel(i, 0, c)
	if bild == null:
		bild = ImageTexture.create_from_image(_im)
	else:
		bild.update(_im)
	env.adjustment_color_correction = bild


## Am Tag leuchten nur wirklich helle Dinge über, im Dunkeln schon kleine Lampen. Der allgemeine Schleier bleibt aus.
func _bloom(dunkel: float, abend: float) -> void:
	env.glow_hdr_threshold = lerpf(1.15, 0.8, dunkel)
	env.glow_intensity = lerpf(0.7, 1.35, dunkel) + 0.1 * abend
	env.glow_bloom = lerpf(0.02, 0.0, dunkel)
	P4.band_leuchten(lerpf(1.0, 2.6, dunkel))
	# OpenGL brennt kräftige Farben schneller zu Weiß aus
	M.leuchten(lerpf(0.85, 1.35, dunkel) if Settings.is_compat() else lerpf(1.25, 3.2, dunkel))

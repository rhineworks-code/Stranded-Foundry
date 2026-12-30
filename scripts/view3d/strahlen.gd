extends RefCounted
## Sichtbares Licht in der Luft (Volumetric Fog, nur Vulkan): Strahlen durch Laub und Fenster, Lichtkegel an Lampen,
## Dunst in Höhlen. Wie dicht die Luft ist, hängt von Ansicht, Tageszeit, Landschaft und Wetter ab.
## view3d ruft update() nach allen anderen Lichtänderungen auf.

const MFX := preload("res://scripts/view3d/machine_fx.gd")

var view
var env: Environment
var an := false
var _d := 0.0


func _init(p_view) -> void:
	view = p_view
	env = view.env


## Einstellungen übernehmen
func anwenden() -> void:
	an = false and Settings.strahlen and not Settings.is_compat()
	env.volumetric_fog_enabled = an
	MFX.luftlicht = an
	if not an:
		return
	var fein: bool = Settings.shadows >= 3
	RenderingServer.environment_set_volumetric_fog_volume_size(96 if fein else 64, 96 if fein else 64)
	RenderingServer.environment_set_volumetric_fog_filter_active(true)
	env.volumetric_fog_gi_inject = 0.0
	env.volumetric_fog_detail_spread = 2.0
	env.volumetric_fog_temporal_reprojection_enabled = true
	env.volumetric_fog_temporal_reprojection_amount = 0.88
	env.volumetric_fog_sky_affect = 0.15


func update(dt: float, day: float) -> void:
	if not an:
		return
	var hz = view.world.hz
	var atm = view.atm
	var cave: float = view.mv.cave_k
	var bio: Vector4 = atm.bio
	var wk: float = hz.weather_k * (1.0 - cave)
	var fp: bool = view.fp
	var sun: DirectionalLight3D = view.sun
	# ---- Dichte in der Ich-Ansicht; von oben ist der Weg durch die Luft viel länger, also viel dünner
	var d: float = lerpf(0.010, 0.013, day) + 0.010 * atm.dusk + 0.022 * atm.nebel
	d += 0.004 * bio.x + 0.003 * bio.y + 0.012 * bio.z + 0.010 * bio.w
	d += {"rain": 0.006, "storm": 0.010, "sandstorm": 0.012}.get(hz.weather, 0.0) * wk
	d = lerpf(d, 0.030, cave)
	if atm.drin:
		d = maxf(d, 0.034)                 # Staub in der Hallenluft
	if not fp:
		d *= 0.09
	_d = d if _d <= 0.0 else lerpf(_d, d, minf(1.0, dt * 2.0))
	env.volumetric_fog_density = _d
	env.volumetric_fog_length = 72.0 if fp else clampf(view.dist * 1.7 + 12.0, 40.0, 140.0)
	env.volumetric_fog_anisotropy = 0.62 if fp else 0.3
	env.volumetric_fog_ambient_inject = lerpf(0.05, 0.02, cave) if not atm.drin else 0.02
	env.volumetric_fog_albedo = Color(0.95, 0.95, 0.95).lerp(env.fog_light_color.lightened(0.45), 0.4)
	# ---- Sonne: abends stehen die Strahlen am schönsten, unter Tage gibt es keine
	sun.light_volumetric_fog_energy = (lerpf(1.2, 2.4, day) + 3.0 * atm.dusk) * (1.0 - cave) * lerpf(1.0, 0.5, wk) * (2.2 if atm.drin else 1.0)

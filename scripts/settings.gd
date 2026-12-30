extends Node
## Einstellungen (werden in user://settings.cfg gespeichert) und Szenenwechsel-Zustand.

const PATH := "user://settings.cfg"
const Saves := preload("res://scripts/saves.gd")
var load_id := ""                # Spielstand, der beim Start geladen wird ("" = neuester)
var mini_sicht := 0.35           # Minikarte: Sichtbarkeit, solange die Maus nicht darauf zeigt
var autosave_min := 5            # Minuten, 0 = aus

var fullscreen := false          # veraltet, wird zu window_mode übernommen

# ---- Grafik ----
signal graphics_changed
const WINDOW_MODES := ["Fenster", "Vollbild (randlos)", "Vollbild (exklusiv)"]
const RESOLUTIONS := ["1280x720", "1366x768", "1600x900", "1920x1080", "2560x1080", "2560x1440", "3440x1440", "3840x2160"]
const FPS_LIMITS := [0, 30, 60, 90, 120, 144, 165, 240]
const QUALITY_NAMES := ["Niedrig", "Mittel", "Hoch", "Ultra"]
const SHADOW_NAMES := ["Aus", "Niedrig", "Mittel", "Hoch"]
const AA_NAMES := ["Aus", "FXAA", "MSAA 2×", "MSAA 4×"]
const VEG_NAMES := ["Aus", "Wenig", "Normal", "Dicht"]
## Voreinstellungen: render_scale, shadows, aa, vegetation, ssao, glow, clouds, view_dist
const PRESETS := [
	{"render_scale": 0.67, "shadows": 0, "aa": 0, "vegetation": 1, "ssao": false, "glow": false, "clouds": false, "view_dist": 0.7},
	{"render_scale": 0.85, "shadows": 1, "aa": 1, "vegetation": 2, "ssao": false, "glow": true, "clouds": true, "view_dist": 0.85},
	{"render_scale": 1.0, "shadows": 2, "aa": 1, "vegetation": 2, "ssao": true, "glow": true, "clouds": true, "view_dist": 1.0},
	{"render_scale": 1.0, "shadows": 3, "aa": 3, "vegetation": 3, "ssao": true, "glow": true, "clouds": true, "view_dist": 1.25},
]
var window_mode := 0             # Index in WINDOW_MODES
var resolution := "1600x900"     # Fenstergröße im Fenstermodus
var max_fps := 0                 # 0 = unbegrenzt
var quality := -2                # Index in QUALITY_NAMES, -1 = benutzerdefiniert, -2 = noch nicht erkannt
var render_scale := 1.0          # 3D-Auflösung (0.5–1.0)
var shadows := 2
var aa := 1
var vegetation := 2
var ssao := true
var glow := true
const FSR2_NAMES := ["Aus", "Qualität", "Ausgewogen", "Leistung"]
const FSR2_SCALE := [1.0, 0.67, 0.59, 0.5]
var fsr2 := 0                    # FSR 2 (nur Vulkan): Stufe, bestimmt dann auch die Render-Auflösung
var strahlen := true             # Licht in der Luft: Strahlen, Lichtkegel, Dunst (nur Vulkan)
var grading := true              # Farbstimmung je Landschaft, Tageszeit und Wetter
var clouds := true
var view_dist := 1.0             # Sichtweite für Bäume, Steine, Gras
var renderer := "forward_plus"   # forward_plus (Vulkan) oder gl_compatibility (OpenGL, für ältere PCs)
var vsync := true
var ui_scale := 1.0
var show_intro := true
var day_night := true
var show_fps := false
var show_problems := true       # Störungszeichen über Maschinen
var show_compass := true        # Kompassband oben am Bildschirm
var fuehrung := true            # „Erste Schritte“ in den ersten Zielen
var edge_scroll := false
var auto_update := true         # Windows: neue Versionen automatisch laden
var zoom_speed := 1.0
var mouse_sens := 1.0         # Ego-Ansicht
var invert_y := false
var new_opts := {"mode": "normal", "map": "endless", "res": "normal", "seed": 0, "v": 2}
var mp_name := "Astronaut"
var mp_ip := "127.0.0.1"
var mp_port := 24600
var mp_favs: Array = []          # Favoriten: [{name, ip, port}]
var net_error := ""        # Meldung für das Hauptmenü nach Verbindungsabbruch
var vol_master := 0.8
var vol_sfx := 0.8
var vol_ambient := 0.6
var vol_music := 0.45
var music_off: Array = []        # abgewählte Musiktitel (Dateinamen)
var leistung := ""               # Leistungsanzeige: "" aus, "links" oder "rechts" (Konsole: leistung)

# Wie das Spiel gestartet werden soll: "new" oder "load"
var launch_mode := "new"


## Größen der Oberfläche (Einstellung „Oberfläche“). Godot passt die Oberfläche zusätzlich
## automatisch an die Bildschirmauflösung an (Basis 1600×900, project.godot: stretch canvas_items).
const UI_SIZES := [["Klein", 0.85], ["Mittel", 1.0], ["Groß", 1.2], ["Sehr groß", 1.45]]


## Bleibt für ältere Aufrufer: die Skalierung übernimmt jetzt das Fenster selbst.
func ui_factor() -> float:
	return 1.0


func apply_ui() -> void:
	var root := get_tree().root if get_tree() != null else null
	if root != null:
		root.content_scale_factor = clampf(ui_scale, 0.5, 2.0)


func _ready() -> void:
	_migrate_old_data()
	load_settings()
	_auto_quality()
	apply()


## Das Spiel hieß früher „FactoryGame“: Godot legte Spielstand und Einstellungen in
## …/app_userdata/FactoryGame ab. Beim ersten Start unter neuem Namen einmalig übernehmen.
func _migrate_old_data() -> void:
	var new_dir := OS.get_user_data_dir()
	var old_dir := new_dir.get_base_dir().path_join("FactoryGame")
	if old_dir == new_dir or not DirAccess.dir_exists_absolute(old_dir):
		return
	var pairs := [["settings.cfg", "settings.cfg"], ["factorygame_save.json", "strandedfoundry_save.json"]]
	for pr in pairs:
		var src: String = old_dir.path_join(pr[0])
		var dst: String = new_dir.path_join(pr[1])
		if FileAccess.file_exists(src) and not FileAccess.file_exists(dst):
			DirAccess.make_dir_recursive_absolute(new_dir)
			DirAccess.copy_absolute(src, dst)
			print("Übernommen: ", src, " -> ", dst)
	# Spielstand aus dem gleichen Ordner (falls schon unter neuem Namen, aber alte Datei)
	var old_save := new_dir.path_join("factorygame_save.json")
	if FileAccess.file_exists(old_save) and not FileAccess.file_exists(new_dir.path_join("strandedfoundry_save.json")):
		DirAccess.copy_absolute(old_save, new_dir.path_join("strandedfoundry_save.json"))


func load_settings() -> void:
	var cf := ConfigFile.new()
	renderer = _current_renderer()
	if cf.load(PATH) != OK:
		return
	fullscreen = cf.get_value("video", "fullscreen", fullscreen)
	window_mode = cf.get_value("video", "window_mode", 1 if fullscreen else 0)
	resolution = cf.get_value("video", "resolution", resolution)
	max_fps = cf.get_value("video", "max_fps", max_fps)
	quality = cf.get_value("graphics", "quality", quality)
	render_scale = cf.get_value("graphics", "render_scale", render_scale)
	shadows = cf.get_value("graphics", "shadows", shadows)
	aa = cf.get_value("graphics", "aa", aa)
	vegetation = cf.get_value("graphics", "vegetation", vegetation)
	ssao = cf.get_value("graphics", "ssao", ssao)
	glow = cf.get_value("graphics", "glow", glow)
	grading = cf.get_value("graphics", "grading", grading)
	fsr2 = clampi(int(cf.get_value("graphics", "fsr2", fsr2)), 0, 3)
	strahlen = cf.get_value("graphics", "strahlen", quality >= 2)
	clouds = cf.get_value("graphics", "clouds", clouds)
	view_dist = cf.get_value("graphics", "view_dist", view_dist)
	renderer = cf.get_value("graphics", "renderer", _current_renderer())
	vsync = cf.get_value("video", "vsync", vsync)
	ui_scale = cf.get_value("video", "ui_scale", ui_scale)
	show_fps = cf.get_value("video", "show_fps", show_fps)
	leistung = cf.get_value("video", "leistung", leistung)
	show_problems = cf.get_value("video", "show_problems", show_problems)
	show_compass = cf.get_value("video", "show_compass", show_compass)
	fuehrung = cf.get_value("game", "fuehrung", fuehrung)
	show_intro = cf.get_value("game", "show_intro", show_intro)
	day_night = cf.get_value("game", "day_night", day_night)
	zoom_speed = cf.get_value("game", "zoom_speed", zoom_speed)
	mouse_sens = cf.get_value("game", "mouse_sens", mouse_sens)
	invert_y = cf.get_value("game", "invert_y", invert_y)
	edge_scroll = cf.get_value("game", "edge_scroll", edge_scroll)
	auto_update = cf.get_value("game", "auto_update", auto_update)
	new_opts = cf.get_value("game", "new_opts", new_opts)
	new_opts["seed"] = 0
	if not new_opts.has("v"):
		new_opts["map"] = "endless"      # Vorgabe bis zur Fassung mit fester Karte war „Groß“
	mp_name = cf.get_value("multiplayer", "name", mp_name)
	mp_ip = cf.get_value("multiplayer", "ip", mp_ip)
	mp_port = cf.get_value("multiplayer", "port", mp_port)
	mp_favs = cf.get_value("multiplayer", "favorites", mp_favs)
	vol_master = cf.get_value("audio", "master", vol_master)
	vol_music = cf.get_value("audio", "music", vol_music)
	music_off = cf.get_value("audio", "music_off", music_off)
	vol_sfx = cf.get_value("audio", "sfx", vol_sfx)
	vol_ambient = cf.get_value("audio", "ambient", vol_ambient)
	mini_sicht = clampf(float(cf.get_value("game", "mini_sicht", mini_sicht)), 0.1, 1.0)
	autosave_min = int(cf.get_value("game", "autosave_min", autosave_min))


func save_settings() -> void:
	var cf := ConfigFile.new()
	cf.set_value("video", "fullscreen", window_mode > 0)
	cf.set_value("video", "window_mode", window_mode)
	cf.set_value("video", "resolution", resolution)
	cf.set_value("video", "max_fps", max_fps)
	cf.set_value("graphics", "quality", quality)
	cf.set_value("graphics", "render_scale", render_scale)
	cf.set_value("graphics", "shadows", shadows)
	cf.set_value("graphics", "aa", aa)
	cf.set_value("graphics", "vegetation", vegetation)
	cf.set_value("graphics", "ssao", ssao)
	cf.set_value("graphics", "glow", glow)
	cf.set_value("graphics", "grading", grading)
	cf.set_value("graphics", "strahlen", strahlen)
	cf.set_value("graphics", "fsr2", fsr2)
	cf.set_value("graphics", "clouds", clouds)
	cf.set_value("graphics", "view_dist", view_dist)
	cf.set_value("graphics", "renderer", renderer)
	cf.set_value("video", "vsync", vsync)
	cf.set_value("video", "ui_scale", ui_scale)
	cf.set_value("video", "show_fps", show_fps)
	cf.set_value("video", "leistung", leistung)
	cf.set_value("video", "show_problems", show_problems)
	cf.set_value("video", "show_compass", show_compass)
	cf.set_value("game", "show_intro", show_intro)
	cf.set_value("game", "fuehrung", fuehrung)
	cf.set_value("game", "day_night", day_night)
	cf.set_value("game", "zoom_speed", zoom_speed)
	cf.set_value("game", "mouse_sens", mouse_sens)
	cf.set_value("game", "invert_y", invert_y)
	cf.set_value("game", "edge_scroll", edge_scroll)
	cf.set_value("game", "auto_update", auto_update)
	cf.set_value("game", "new_opts", new_opts)
	cf.set_value("multiplayer", "name", mp_name)
	cf.set_value("multiplayer", "ip", mp_ip)
	cf.set_value("multiplayer", "port", mp_port)
	cf.set_value("multiplayer", "favorites", mp_favs)
	cf.set_value("audio", "master", vol_master)
	cf.set_value("audio", "music", vol_music)
	cf.set_value("audio", "music_off", music_off)
	cf.set_value("audio", "sfx", vol_sfx)
	cf.set_value("audio", "ambient", vol_ambient)
	cf.set_value("game", "mini_sicht", mini_sicht)
	cf.set_value("game", "autosave_min", autosave_min)
	cf.save(PATH)


func apply() -> void:
	apply_ui()
	if DisplayServer.get_name() == "headless":
		return
	apply_display()
	apply_graphics()


# ======================================================================
# Anzeige & Grafik
# ======================================================================
func _headless() -> bool:
	return DisplayServer.get_name() == "headless"


## Fenstermodus, Auflösung, VSync, FPS-Grenze
func apply_display() -> void:
	if _headless():
		return
	fullscreen = window_mode > 0
	var wm: int = [DisplayServer.WINDOW_MODE_WINDOWED, DisplayServer.WINDOW_MODE_FULLSCREEN,
		DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN][clampi(window_mode, 0, 2)]
	if DisplayServer.window_get_mode() != wm:
		DisplayServer.window_set_mode(wm)
	if window_mode == 0:
		var sz := res_size(resolution)
		var scr := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
		sz = Vector2i(mini(sz.x, scr.size.x), mini(sz.y, scr.size.y))
		if DisplayServer.window_get_size() != sz:
			DisplayServer.window_set_size(sz)
			DisplayServer.window_set_position(scr.position + (scr.size - sz) / 2)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = max_fps


static func res_size(r: String) -> Vector2i:
	var p := r.split("x")
	if p.size() == 2 and p[0].is_valid_int() and p[1].is_valid_int():
		return Vector2i(int(p[0]), int(p[1]))
	return Vector2i(1600, 900)


func _current_renderer() -> String:
	return "gl_compatibility" if is_compat() else "forward_plus"


func is_compat() -> bool:
	return RenderingServer.get_current_rendering_method() == "gl_compatibility"


## Bildqualität des Hauptfensters (Render-Auflösung, Kantenglättung); die 3D-Ansicht
## reagiert über das Signal graphics_changed (Schatten, Gras, Effekte, Wolken).
func apply_graphics() -> void:
	if _headless() or get_tree() == null:
		return
	var vp := get_tree().root
	var fsr := fsr2 > 0 and not is_compat()
	vp.scaling_3d_scale = FSR2_SCALE[fsr2] if fsr else clampf(render_scale, 0.5, 1.0)
	if fsr:
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2      # glättet selbst, weitere Kantenglättung wäre doppelt
		vp.fsr_sharpness = 0.6
	elif render_scale < 0.99 and not is_compat():
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
		vp.fsr_sharpness = 0.3
	else:
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if aa == 1 and not is_compat() and not fsr else Viewport.SCREEN_SPACE_AA_DISABLED
	vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][0 if fsr else clampi(aa, 0, 3)]
	graphics_changed.emit()


## Stufe 0–3 für alles ohne eigenen Regler. Bei „Benutzerdefiniert“ richtet sie sich nach der Pflanzendichte.
func stufe() -> int:
	return clampi(quality if quality >= 0 else (vegetation if quality == -1 else 0), 0, 3)


## Voreinstellung übernehmen (Niedrig … Ultra)
func set_quality(q: int) -> void:
	quality = clampi(q, 0, PRESETS.size() - 1)
	var p: Dictionary = PRESETS[quality]
	render_scale = p["render_scale"]
	shadows = p["shadows"]
	aa = p["aa"]
	vegetation = p["vegetation"]
	ssao = p["ssao"]
	glow = p["glow"]
	clouds = p["clouds"]
	strahlen = quality >= 2
	view_dist = p["view_dist"]
	apply_graphics()


## Beim allerersten Start: Grafikkarte erkennen und passende Stufe wählen
func _auto_quality() -> void:
	if quality != -2 or _headless():
		return
	var t := RenderingServer.get_video_adapter_type()
	var name := RenderingServer.get_video_adapter_name().to_lower()
	var q := 2
	if t == RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU or t == RenderingDevice.DEVICE_TYPE_CPU \
			or t == RenderingDevice.DEVICE_TYPE_VIRTUAL_GPU or name.contains("llvmpipe") or name.contains("basic render"):
		q = 0
	elif t != RenderingDevice.DEVICE_TYPE_DISCRETE_GPU and (name.contains("intel") and not name.contains("arc")):
		q = 0     # Typ unbekannt (z. B. OpenGL): Intel-Grafik ohne „Arc“ gilt als Onboard
	if is_compat():
		q = mini(q, 1)
	print("Grafik erkannt: %s (%d) -> %s" % [RenderingServer.get_video_adapter_name(), t, QUALITY_NAMES[q]])
	set_quality(q)
	save_settings()


## Renderer wechseln (wirkt nach Neustart): schreibt override.cfg neben die .exe
func set_renderer(r: String) -> bool:
	renderer = r
	save_settings()
	if not OS.has_feature("template"):
		return false     # im Editor: Projekteinstellung verwenden
	var path := OS.get_executable_path().get_base_dir().path_join("override.cfg")
	if r == "forward_plus":
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
		return true
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string("[rendering]\n\nrenderer/rendering_method=\"gl_compatibility\"\nrenderer/rendering_method.mobile=\"gl_compatibility\"\n")
	f.close()
	return true


func restart_game() -> void:
	save_settings()
	OS.set_restart_on_exit(true)
	get_tree().quit()


func has_save() -> bool:
	return Saves.latest() != ""


func start_new_game() -> void:
	launch_mode = "new"
	if show_intro and new_opts.get("spiel", "") != "heimat":         # dort landet man heil, gleich in der Spielwelt
		Lade.wechsel("res://intro.tscn", "Der Flug wird vorbereitet …")
	else:
		Lade.wechsel("res://main.tscn", "Neue Welt …")


func continue_game(id := "") -> void:
	load_id = id
	launch_mode = "load"
	Lade.wechsel("res://main.tscn", "Spielstand wird geladen …")


func to_menu() -> void:
	get_tree().paused = false
	Lade.wechsel("res://menu.tscn", "Zurück zum Hauptmenü …")


## Der Modus „Neue Heimat“ wird überarbeitet: Neue Welten gibt es damit vorerst nicht, vorhandene lassen sich weiter laden
const HEIMAT_AN := false


## Startet jetzt eine Welt im Modus „Neue Heimat“? Die Oberfläche richtet sich beim Aufbau danach
func heimat_kommt() -> bool:
	if Net.is_client():
		return Net.welcome_world.get("opts", {}).get("spiel", "") == "heimat"
	if launch_mode == "load" and has_save():
		return Saves.meta(load_id if load_id != "" else Saves.latest()).has("heimat")
	return new_opts.get("spiel", "") == "heimat"

extends Node
## Einstellungen (werden in user://settings.cfg gespeichert) und Szenenwechsel-Zustand.

const PATH := "user://settings.cfg"
const SAVE_PATH := "user://strandedfoundry_save.json"

var fullscreen := false
var vsync := true
var ui_scale := 1.0
var show_intro := true
var day_night := true
var show_fps := false
var edge_scroll := false
var zoom_speed := 1.0
var new_opts := {"mode": "normal", "map": "large", "res": "normal", "seed": 0}
var mp_name := "Astronaut"
var mp_ip := "127.0.0.1"
var mp_port := 24600
var mp_favs: Array = []          # Favoriten: [{name, ip, port}]
var net_error := ""        # Meldung für das Hauptmenü nach Verbindungsabbruch
var vol_master := 0.8
var vol_sfx := 0.8
var vol_ambient := 0.6
var vol_music := 0.45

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
	if cf.load(PATH) != OK:
		return
	fullscreen = cf.get_value("video", "fullscreen", fullscreen)
	vsync = cf.get_value("video", "vsync", vsync)
	ui_scale = cf.get_value("video", "ui_scale", ui_scale)
	show_fps = cf.get_value("video", "show_fps", show_fps)
	show_intro = cf.get_value("game", "show_intro", show_intro)
	day_night = cf.get_value("game", "day_night", day_night)
	zoom_speed = cf.get_value("game", "zoom_speed", zoom_speed)
	new_opts = cf.get_value("game", "new_opts", new_opts)
	new_opts["seed"] = 0
	mp_name = cf.get_value("multiplayer", "name", mp_name)
	mp_ip = cf.get_value("multiplayer", "ip", mp_ip)
	mp_port = cf.get_value("multiplayer", "port", mp_port)
	mp_favs = cf.get_value("multiplayer", "favorites", mp_favs)
	vol_master = cf.get_value("audio", "master", vol_master)
	vol_music = cf.get_value("audio", "music", vol_music)
	vol_sfx = cf.get_value("audio", "sfx", vol_sfx)
	vol_ambient = cf.get_value("audio", "ambient", vol_ambient)


func save_settings() -> void:
	var cf := ConfigFile.new()
	cf.set_value("video", "fullscreen", fullscreen)
	cf.set_value("video", "vsync", vsync)
	cf.set_value("video", "ui_scale", ui_scale)
	cf.set_value("video", "show_fps", show_fps)
	cf.set_value("game", "show_intro", show_intro)
	cf.set_value("game", "day_night", day_night)
	cf.set_value("game", "zoom_speed", zoom_speed)
	cf.set_value("game", "new_opts", new_opts)
	cf.set_value("multiplayer", "name", mp_name)
	cf.set_value("multiplayer", "ip", mp_ip)
	cf.set_value("multiplayer", "port", mp_port)
	cf.set_value("multiplayer", "favorites", mp_favs)
	cf.set_value("audio", "master", vol_master)
	cf.set_value("audio", "music", vol_music)
	cf.set_value("audio", "sfx", vol_sfx)
	cf.set_value("audio", "ambient", vol_ambient)
	cf.save(PATH)


func apply() -> void:
	apply_ui()
	if DisplayServer.get_name() == "headless":
		return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func start_new_game() -> void:
	launch_mode = "new"
	if show_intro:
		get_tree().change_scene_to_file("res://intro.tscn")
	else:
		get_tree().change_scene_to_file("res://main.tscn")


func continue_game() -> void:
	launch_mode = "load"
	get_tree().change_scene_to_file("res://main.tscn")


func to_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://menu.tscn")

extends RefCounted
## Kurze Spur ins Protokoll (user://logs/godot.log): Was ist zuletzt passiert? Ein harter Absturz hinterlässt sonst nichts.
## Jede Zeile steht sofort auf der Platte (application/run/flush_stdout_on_print), deshalb nur seltene Ereignisse melden.

static var _t := -1e9


static func z(text: String) -> void:
	if DisplayServer.get_name() != "headless":
		print("[%s] %s" % [Time.get_time_string_from_system(), text])


static func start() -> void:
	var v := OS.get_video_adapter_driver_info()
	z("Spiel %s, %s, Treiber %s, Renderer %s" % [ProjectSettings.get_setting("application/config/version", "?"), OS.get_processor_name(), " ".join(v), RenderingServer.get_current_rendering_method()])


## jede Minute: Speicher, Bilder je Sekunde, Lage
static func puls(main) -> void:
	var jetzt := Time.get_ticks_msec() / 1000.0
	if jetzt - _t < 60.0:
		return
	_t = jetzt
	z("Puls: %d FPS, RAM %d MB, Grafikspeicher %d MB, Knoten %d, Gebäude %d, Ich-Ansicht %s, Ort %d, %d" % [Engine.get_frames_per_second(), OS.get_static_memory_usage() / 1048576,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576, int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), main.world.buildings.size(), main.view.fp, main.player_pos.x / 32.0, main.player_pos.y / 32.0])

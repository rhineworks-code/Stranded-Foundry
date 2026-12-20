extends Node
## Hintergrundmusik: spielt die Titel aus assets/music in zufälliger Reihenfolge (ohne Wiederholung,
## bis alle einmal liefen). Lautstärke über den Bus "Music" (Einstellung „Musik“).
## Quellen und Lizenzen: assets/music/CREDITS.txt

signal track_changed(title: String, artist: String)

const TRACKS := [
	{"file": "01_solar_sail.ogg", "title": "Solar Sail", "artist": "vitalezzz"},
	{"file": "02_space_atmosphere.ogg", "title": "Space Atmosphere", "artist": "Alexandr Zhelanov"},
	{"file": "03_biolumina.ogg", "title": "Biolumina", "artist": "Tsorthan Grove"},
	{"file": "04_drifting_through_the_nebula.ogg", "title": "Drifting Through the Nebula (Ambient)", "artist": "Hitctrl"},
	{"file": "05_nebula_passage.ogg", "title": "Nebula Passage", "artist": "vitalezzz"},
	{"file": "06_space_graveyard.ogg", "title": "Space Graveyard", "artist": "TinyWorlds"},
	{"file": "07_cosmic_navigation.ogg", "title": "Cosmic Navigation", "artist": "Synth-thetic"},
	{"file": "08_drifting_beyond_the_stars.ogg", "title": "Drifting Beyond the Stars", "artist": "Hitctrl"},
	{"file": "09_dark_zen.ogg", "title": "Dark Zen", "artist": "Tsorthan Grove"},
	{"file": "10_space_ambient.ogg", "title": "Space Ambient", "artist": "Ville Seppänen (Osmic)"},
]

const DIR := "res://assets/music/"
const GAP_MIN := 4.0       # Pause zwischen zwei Titeln (Sekunden)
const GAP_MAX := 12.0

var player: AudioStreamPlayer
var order: Array = []
var current := -1
var enabled := true
var _gap := -1.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if DisplayServer.get_name() == "headless":
		enabled = false          # dedizierter Server: keine Musik
		return
	if AudioServer.get_bus_index("Music") < 0:
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, "Music")
		AudioServer.set_bus_send(i, "Master")
	player = AudioStreamPlayer.new()
	player.bus = "Music"
	add_child(player)
	player.finished.connect(func(): _gap = randf_range(GAP_MIN, GAP_MAX))
	apply_volume()
	call_deferred("play_next")


func available() -> Array:
	var r := []
	for i in TRACKS.size():
		if ResourceLoader.exists(DIR + TRACKS[i]["file"]):
			r.append(i)
	return r


func apply_volume() -> void:
	var i := AudioServer.get_bus_index("Music")
	if i >= 0:
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(Settings.vol_music, 0.0001)))
		AudioServer.set_bus_mute(i, Settings.vol_music <= 0.001)


func play_next() -> void:
	if not enabled or player == null:
		return
	if order.is_empty():
		order = available()
		order.shuffle()
		# nicht zweimal derselbe Titel direkt hintereinander
		if order.size() > 1 and order[0] == current:
			order.push_back(order.pop_front())
	if order.is_empty():
		return
	play_index(order.pop_front())


func play_index(i: int) -> void:
	if not enabled or player == null or i < 0 or i >= TRACKS.size():
		return
	var path: String = DIR + TRACKS[i]["file"]
	if not ResourceLoader.exists(path):
		return
	var st = load(path)
	if st is AudioStreamOggVorbis:
		st.loop = false
	current = i
	_gap = -1.0
	player.stream = st
	player.play()
	track_changed.emit(TRACKS[i]["title"], TRACKS[i]["artist"])


func stop() -> void:
	if player != null:
		player.stop()
	_gap = -1.0


func is_playing() -> bool:
	return player != null and player.playing


func current_info() -> Dictionary:
	if current < 0:
		return {}
	var d: Dictionary = TRACKS[current].duplicate()
	d["pos"] = player.get_playback_position() if player != null and player.playing else 0.0
	d["len"] = player.stream.get_length() if player != null and player.stream != null else 0.0
	return d


func _process(delta: float) -> void:
	if _gap >= 0.0:
		_gap -= delta
		if _gap < 0.0:
			play_next()

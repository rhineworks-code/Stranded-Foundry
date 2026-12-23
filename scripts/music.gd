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
# ---- Titelmelodie im Hauptmenü ----
# Reihenfolge: eigene Datei des Spielers (user://menu.ogg oder menu.mp3), assets/music/menu.ogg/.mp3, sonst MENU_TRACK.
const MENU_TRACK := 5                  # Index in TRACKS
const MENU_TITLE := {"title": "Titelmelodie", "artist": "Stranded Foundry"}
## Fest eingebautes Titellied. Liegt als menu.dat verschlüsselt vor (tools/pack_menu_music.gd): Die Pixabay-Lizenz
## erlaubt die Nutzung im Spiel, aber nicht die Weitergabe der einzelnen Musikdatei – und dieses Projekt ist öffentlich.
const MENU_DAT := "res://assets/music/menu.dat"
const MENU_DAT_PASS := "stranded-foundry-titel"
const MENU_DAT_TITLE := {"title": "Space Ambient Cinematic", "artist": "DELOSound (Pixabay)"}
const MENU_DAT_LOOP := 7.5              # nahtlose Schleife: Das Ende blendet in diese Stelle über (Sekunden)
const MENU_FADE := 2.0                 # Ausblenden beim Verlassen des Menüs (Sekunden)
const GAP_MIN := 4.0       # Pause zwischen zwei Titeln (Sekunden)
const GAP_MAX := 12.0

var player: AudioStreamPlayer
var order: Array = []
var current := -1
var enabled := true
var _gap := -1.0
var in_menu := false
var _menu_own := false      # gerade läuft eine eigene Menüdatei (kein Eintrag aus TRACKS)
var _fade := -1.0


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
	call_deferred("_auto")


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


## Hauptmenü betreten/verlassen: dort läuft immer dieselbe Titelmelodie in Schleife, danach wieder Zufall
func set_menu(on: bool) -> void:
	if in_menu == on:
		return
	in_menu = on
	if not enabled or player == null:
		return
	if on:
		play_menu()
	elif player.playing:
		_fade = MENU_FADE
	else:
		_gap = GAP_MIN


func _auto() -> void:
	if in_menu:
		if player != null and not player.playing:
			play_menu()
	else:
		play_next()


func _menu_stream() -> AudioStream:
	if FileAccess.file_exists("user://menu.ogg"):
		var o = AudioStreamOggVorbis.load_from_file("user://menu.ogg")
		if o != null:
			return o
	if FileAccess.file_exists("user://menu.mp3"):
		var m = AudioStreamMP3.load_from_file("user://menu.mp3")
		if m != null and m.get_length() > 0.0:
			return m
	if FileAccess.file_exists(MENU_DAT):
		var fa := FileAccess.open_encrypted_with_pass(MENU_DAT, FileAccess.READ, MENU_DAT_PASS)
		if fa != null:
			var dt = AudioStreamOggVorbis.load_from_buffer(fa.get_buffer(fa.get_length()))
			if dt != null:
				dt.loop_offset = MENU_DAT_LOOP
				return dt
	for f in ["menu.ogg", "menu.mp3"]:
		if ResourceLoader.exists(DIR + f):
			return load(DIR + f)
	return null


func _own_file() -> bool:
	return FileAccess.file_exists("user://menu.ogg") or FileAccess.file_exists("user://menu.mp3")


## Angaben zum Titellied für die Credits
func menu_credit() -> Dictionary:
	if FileAccess.file_exists(MENU_DAT):
		return MENU_DAT_TITLE
	return {"title": TRACKS[MENU_TRACK]["title"], "artist": TRACKS[MENU_TRACK]["artist"]}


func play_menu() -> void:
	var st := _menu_stream()
	if st == null:
		play_index(MENU_TRACK)
		st = player.stream
	else:
		_start(st)
		current = -1
		_menu_own = true
		track_changed.emit(_own_info()["title"], _own_info()["artist"])
	if st is AudioStreamOggVorbis or st is AudioStreamMP3:
		st.loop = true


func _own_info() -> Dictionary:
	return MENU_DAT_TITLE if FileAccess.file_exists(MENU_DAT) and not _own_file() else MENU_TITLE


func _start(st: AudioStream) -> void:
	_gap = -1.0
	_fade = -1.0
	_menu_own = false
	player.volume_db = 0.0
	player.stream = st
	player.play()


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
	_start(st)
	track_changed.emit(TRACKS[i]["title"], TRACKS[i]["artist"])


func stop() -> void:
	if player != null:
		player.stop()
	_gap = -1.0
	_fade = -1.0


func is_playing() -> bool:
	return player != null and player.playing


func current_info() -> Dictionary:
	if current < 0 and not _menu_own:
		return {}
	var d: Dictionary = _own_info().duplicate() if _menu_own else TRACKS[current].duplicate()
	d["pos"] = player.get_playback_position() if player != null and player.playing else 0.0
	d["len"] = player.stream.get_length() if player != null and player.stream != null else 0.0
	return d


func _process(delta: float) -> void:
	if _fade >= 0.0:
		_fade -= delta
		player.volume_db = linear_to_db(maxf(_fade / MENU_FADE, 0.0001))
		if _fade < 0.0:
			player.stop()
			player.volume_db = 0.0
			_gap = GAP_MIN
	if _gap >= 0.0:
		_gap -= delta
		if _gap < 0.0:
			_auto()

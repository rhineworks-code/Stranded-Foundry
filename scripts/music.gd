extends Node
## Hintergrundmusik: spielt die ausgewählten Titel aus assets/music in zufälliger Reihenfolge (ohne Wiederholung,
## bis alle einmal liefen). Lautstärke über den Bus "Music", Auswahl unter Einstellungen → Ton (Settings.music_off).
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
const MENU_TRACK := 5                  # Ersatz aus TRACKS, falls menu.dat fehlt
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
var _menu_own := false      # gerade läuft das Titellied (kein Eintrag aus TRACKS)
var _probe := false         # ein Titel wird in den Einstellungen angehört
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


## Titel, die im Spiel laufen sollen
func auswahl() -> Array:
	return available().filter(gewaehlt)


func gewaehlt(i: int) -> bool:
	return not TRACKS[i]["file"] in Settings.music_off


## Häkchen in der Titelliste: Titel in die Dauerschleife aufnehmen oder herausnehmen
func waehlen(i: int, an: bool) -> void:
	var f: String = TRACKS[i]["file"]
	if an == gewaehlt(i):
		return
	if an:
		Settings.music_off.erase(f)
		order.insert(randi() % (order.size() + 1), i)
		if not in_menu and player != null and not player.playing:
			_gap = minf(_gap, 1.0) if _gap >= 0.0 else 1.0
	else:
		Settings.music_off.append(f)
		order.erase(i)
		if current == i and is_playing() and not in_menu and not _probe:
			_fade = MENU_FADE                # der laufende Titel ist abgewählt: ausblenden, der nächste folgt


func alle_waehlen(an: bool) -> void:
	for i in TRACKS.size():
		waehlen(i, an)


## Titel in den Einstellungen anhören; noch einmal darauf klicken beendet ihn
func anhoeren(i: int) -> void:
	if current == i and is_playing():
		_probe = false
		stop()
		if in_menu:
			play_menu()
		else:
			_gap = 1.5
		return
	play_index(i)
	_probe = true


## Einstellungen geschlossen: im Hauptmenü geht es mit dem Titellied weiter, im Spiel läuft der Titel zu Ende
func anhoeren_ende() -> void:
	if _probe and in_menu:
		play_menu()
	_probe = false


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
	if FileAccess.file_exists(MENU_DAT):
		var fa := FileAccess.open_encrypted_with_pass(MENU_DAT, FileAccess.READ, MENU_DAT_PASS)
		if fa != null:
			var dt = AudioStreamOggVorbis.load_from_buffer(fa.get_buffer(fa.get_length()))
			if dt != null:
				dt.loop_offset = MENU_DAT_LOOP
				return dt
	return null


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
		track_changed.emit(MENU_DAT_TITLE["title"], MENU_DAT_TITLE["artist"])
	if st is AudioStreamOggVorbis or st is AudioStreamMP3:
		st.loop = true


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
	_probe = false
	order = order.filter(gewaehlt)
	if order.is_empty():
		order = auswahl()
		order.shuffle()
		# nicht zweimal derselbe Titel direkt hintereinander
		if order.size() > 1 and order[0] == current:
			order.push_back(order.pop_front())
	if order.is_empty():
		_gap = -1.0                          # nichts angehakt: Stille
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
	_probe = false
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
	var d: Dictionary = MENU_DAT_TITLE.duplicate() if _menu_own else TRACKS[current].duplicate()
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

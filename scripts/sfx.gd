extends Node
## Soundeffekte: Einmal-Geräusche (mit Entfernung zur Kamera) und Dauerschleifen
## für Umgebung und Maschinen. Lautstärken über die Busse "SFX" und "Ambient".

const DIR := "res://assets/sfx/"
const POOL := 20
const LOOPS := ["amb_wind", "amb_birds", "amb_night", "amb_rain", "amb_storm", "loop_furnace", "loop_fire", "loop_burner_drill",
	"loop_electric_drill", "loop_assembler", "loop_belt", "loop_generator", "loop_lab", "loop_engine",
	"loop_pump", "loop_chem", "loop_centrifuge", "loop_steam", "loop_electric", "loop_tube", "loop_jet", "loop_wind_turbine", "loop_shredder",
	"loop_schwirrer", "loop_drohne", "loop_schub", "amb_cave", "amb_ice", "amb_lava", "amb_shroom"]

var streams := {}
var pool: Array[AudioStreamPlayer] = []
var loops := {}            # Name -> AudioStreamPlayer
var loop_target := {}      # Name -> Zielpegel 0..1
var listener := Vector2.ZERO   # Kamerapunkt in Pixeln
var hear_range := 900.0        # Pixel (wächst mit dem Herauszoomen)
var _last := {}               # Name -> Zeitpunkt (gegen Doppelungen)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_bus("SFX")
	_ensure_bus("Ambient")
	var d := DirAccess.open(DIR)
	if d != null:
		for f in d.get_files():
			var fn := f.trim_suffix(".import").trim_suffix(".remap")
			if fn.ends_with(".wav"):
				var key := fn.get_basename()
				if not streams.has(key):
					streams[key] = load(DIR + fn)
	for i in POOL:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		pool.append(p)
	for n in LOOPS:
		var s: AudioStreamWAV = streams.get(n)
		if s == null:
			continue
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = s.data.size() / (4 if s.stereo else 2)
		var p := AudioStreamPlayer.new()
		p.stream = s
		p.bus = "Ambient" if n.begins_with("amb_") else "SFX"
		p.volume_db = -80.0
		add_child(p)
		loops[n] = p
		loop_target[n] = 0.0
	apply_volumes()
	# Alle Knöpfe klicken hörbar
	get_tree().node_added.connect(func(n):
		if n is BaseButton and not n.has_meta("silent"):
			n.pressed.connect(func(): play("ui_click", 0.8, 0.04)))


func _ensure_bus(name: String) -> void:
	if AudioServer.get_bus_index(name) < 0:
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, name)
		AudioServer.set_bus_send(i, "Master")


func apply_volumes() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(Settings.vol_master, 0.0001)))
	AudioServer.set_bus_mute(0, Settings.vol_master <= 0.001)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("SFX"), linear_to_db(maxf(Settings.vol_sfx, 0.0001)))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Ambient"), linear_to_db(maxf(Settings.vol_ambient, 0.0001)))
	var music := get_node_or_null("/root/Music")
	if music != null:
		music.apply_volume()


## Name ohne Nummer wählt zufällig eine Variante (z. B. "step_grass" -> step_grass_0..3)
func _pick(name: String) -> AudioStream:
	if streams.has(name):
		return streams[name]
	var vars := []
	for i in 6:
		var k := "%s_%d" % [name, i]
		if streams.has(k):
			vars.append(streams[k])
	return vars.pick_random() if not vars.is_empty() else null


## Geräusch abspielen (Oberfläche / Spielfigur)
func play(name: String, vol := 1.0, pitch_var := 0.06, min_gap := 0.03) -> void:
	Eingabe.geraeusch(name, vol)
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_last.get(name, -10.0)) < min_gap:
		return
	_last[name] = now
	var s := _pick(name)
	if s == null or vol <= 0.01:
		return
	var p: AudioStreamPlayer = null
	for q in pool:
		if not q.playing:
			p = q
			break
	if p == null:
		p = pool[0]
		pool.push_back(pool.pop_front())
	p.stream = s
	p.volume_db = linear_to_db(vol)
	p.pitch_scale = 1.0 + randf_range(-pitch_var, pitch_var)
	p.play()


## Geräusch an einer Weltposition (Pixel): leiser mit Abstand zur Kamera
func play_at(name: String, world_px: Vector2, vol := 1.0, pitch_var := 0.08) -> void:
	var d := world_px.distance_to(listener)
	var f := clampf(1.0 - d / hear_range, 0.0, 1.0)
	if f <= 0.02:
		return
	play(name, vol * f * f, pitch_var, 0.04)


## Schleife auf einen Pegel (0..1) setzen – wird weich eingeblendet
func set_loop(name: String, level: float) -> void:
	if loop_target.has(name):
		loop_target[name] = clampf(level, 0.0, 1.0)


func stop_loops() -> void:
	for n in loop_target:
		loop_target[n] = 0.0


func _process(delta: float) -> void:
	for n in loops:
		var p: AudioStreamPlayer = loops[n]
		var target: float = loop_target[n]
		var cur := db_to_linear(p.volume_db) if p.playing else 0.0
		cur = move_toward(cur, target, delta * (5.0 if n == "loop_jet" else 1.5))
		if cur <= 0.003:
			if p.playing:
				p.stop()
			p.volume_db = -80.0
			continue
		if not p.playing:
			p.play(randf() * p.stream.get_length())
		p.volume_db = linear_to_db(cur)

extends Control
## Hauptmenü: Kamerafahrt um das Wrack der AURORA bei Sonnenuntergang.

const UITheme := preload("res://scripts/ui_theme.gd")
const Stage := preload("res://scripts/intro/stage.gd")
const SettingsPanel := preload("res://scripts/settings_panel.gd")

var stage
var curtain: ColorRect
var buttons: VBoxContainer
var settings_panel
var title: TextureRect
var t := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Music.set_menu(true)
	tree_exiting.connect(func(): Music.set_menu(false))
	Sfx.stop_loops()
	Sfx.set_loop("loop_fire", 0.22)
	Sfx.set_loop("amb_wind", 0.30)
	theme = UITheme.build()
	stage = Stage.new()
	stage.site_only = true
	add_child(stage)
	stage.menu_update(0.0)
	# weicher dunkler Verlauf links, damit Logo und Knöpfe gut lesbar bleiben
	var sh := Shader.new()
	sh.code = """shader_type canvas_item;
void fragment() {
	float x = 1.0 - UV.x;
	float a = 0.80 * x * x * (3.0 - 2.0 * x);
	a += (fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))) - 0.5) / 90.0;      // feines Rauschen gegen Streifen
	COLOR = vec4(0.012, 0.010, 0.018, a);
}"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	var shade := ColorRect.new()
	shade.material = sm
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.anchor_right = 0.54
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	curtain = ColorRect.new()
	curtain.color = Color(0, 0, 0, 1)
	curtain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(curtain)

	var left := VBoxContainer.new()
	left.position = Vector2(80, 36)
	left.add_theme_constant_override("separation", 6)
	add_child(left)
	# Logo (assets/branding/logo.png) statt Text-Titel
	title = TextureRect.new()
	title.texture = load("res://assets/branding/logo.png")
	title.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	title.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	title.custom_minimum_size = Vector2(440, 450)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.add_child(title)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 14)
	left.add_child(gap)

	buttons = VBoxContainer.new()
	buttons.add_theme_constant_override("separation", 10)
	buttons.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	buttons.custom_minimum_size = Vector2(440, 0)
	left.add_child(buttons)
	if Settings.has_save():
		_button("Fortsetzen", func(): Settings.continue_game())
		_button("Spiel laden", func(): _open_load(false))
	_button("Neues Spiel", func(): _open_new(false))
	_button("Mehrspieler", func():
		buttons.visible = false
		mp_panel.visible = true
		_fav_rebuild())
	_button("Einstellungen", func():
		buttons.visible = false
		settings_panel.visible = true)
	_button("Beenden", func(): get_tree().quit())

	var ver := Label.new()
	var build := str(ProjectSettings.get_setting("application/config/version", ""))
	ver.text = "Stranded Foundry " + (build if build != "" else "(Entwicklerversion)") + " · Godot " + Engine.get_version_info()["string"]
	ver.theme_type_variation = "Small"
	ver.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	ver.position = Vector2(16, -30)
	ver.anchor_top = 1.0
	ver.anchor_bottom = 1.0
	ver.offset_top = -30
	add_child(ver)
	_build_update_box()
	# Credits: kleiner Knopf unten rechts, volle Quellenliste
	var cb := Button.new()
	cb.text = "Credits"
	cb.flat = true
	cb.focus_mode = Control.FOCUS_NONE
	cb.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	cb.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	cb.grow_vertical = Control.GROW_DIRECTION_BEGIN
	cb.offset_right = -16
	cb.offset_bottom = -10
	cb.pressed.connect(func():
		var cp = preload("res://scripts/splash/credits_page.gd").new()
		cp.full = true
		cp.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		cp.closed.connect(cp.queue_free)
		add_child(cp))
	add_child(cb)

	settings_panel = SettingsPanel.new()
	settings_panel.visible = false
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cc.add_child(settings_panel)
	add_child(cc)
	settings_panel.closed.connect(func(): buttons.visible = true)
	_build_mp()
	_build_new()
	if Settings.net_error != "":
		buttons.visible = false
		mp_panel.visible = true
		_fav_rebuild()
		mp_status.text = Settings.net_error
		mp_status.add_theme_color_override("font_color", Color(1, 0.55, 0.45))
		Settings.net_error = ""


# ======================================================================
# Mehrspieler: Beitreten / Hosten
# ======================================================================
var mp_panel: PanelContainer
var mp_name: LineEdit
var mp_ip: LineEdit
var mp_port: LineEdit
var mp_pw: LineEdit
var mp_status: Label
var mp_join_btn: Button


func _field(v: VBoxContainer, label: String, val: String, secret := false) -> LineEdit:
	var h := HBoxContainer.new()
	var l := Label.new()
	l.text = label
	l.custom_minimum_size = Vector2(150, 0)
	h.add_child(l)
	var e := LineEdit.new()
	e.text = val
	e.secret = secret
	e.custom_minimum_size = Vector2(280, 34)
	h.add_child(e)
	v.add_child(h)
	return e


func _build_mp() -> void:
	mp_panel = PanelContainer.new()
	mp_panel.visible = false
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	v.custom_minimum_size = Vector2(460, 0)
	mp_panel.add_child(v)
	var t := Label.new()
	t.text = "Mehrspieler"
	t.theme_type_variation = "Title"
	t.add_theme_font_size_override("font_size", 22)
	v.add_child(t)
	mp_name = _field(v, "Dein Name", Settings.mp_name)
	mp_ip = _field(v, "Server-Adresse", Settings.mp_ip)
	mp_port = _field(v, "Port", str(Settings.mp_port))
	mp_pw = _field(v, "Passwort", "", true)
	mp_pw.placeholder_text = "leer = ohne Passwort"
	# ---- Favoriten / Serverliste ----
	var fh := HBoxContainer.new()
	var fl := Label.new()
	fl.text = "Meine Server"
	fl.theme_type_variation = "Title"
	fl.add_theme_font_size_override("font_size", 17)
	fl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fh.add_child(fl)
	var fav_add := Button.new()
	fav_add.text = "☆ Adresse merken"
	fav_add.focus_mode = Control.FOCUS_NONE
	fav_add.pressed.connect(_fav_add)
	fh.add_child(fav_add)
	var fav_ref := Button.new()
	fav_ref.text = "⟳"
	fav_ref.tooltip_text = "Status aktualisieren"
	fav_ref.focus_mode = Control.FOCUS_NONE
	fav_ref.pressed.connect(_fav_refresh)
	fh.add_child(fav_ref)
	v.add_child(fh)
	var fp := PanelContainer.new()
	fp.theme_type_variation = "Inner"
	fav_list = VBoxContainer.new()
	fav_list.add_theme_constant_override("separation", 4)
	fp.add_child(fav_list)
	v.add_child(fp)
	mp_status = Label.new()
	mp_status.theme_type_variation = "Small"
	mp_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mp_status.text = "Bis zu 4 Spieler bauen gemeinsam an einer Fabrik."
	v.add_child(mp_status)
	mp_join_btn = Button.new()
	mp_join_btn.text = "Beitreten"
	mp_join_btn.custom_minimum_size = Vector2(0, 44)
	mp_join_btn.focus_mode = Control.FOCUS_NONE
	mp_join_btn.pressed.connect(_mp_join)
	v.add_child(mp_join_btn)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	v.add_child(hb)
	var hn := Button.new()
	hn.text = "Neues Spiel hosten"
	hn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hn.custom_minimum_size = Vector2(0, 40)
	hn.focus_mode = Control.FOCUS_NONE
	hn.pressed.connect(func():
		mp_panel.visible = false
		_open_new(true))
	hb.add_child(hn)
	if Settings.has_save():
		var hl := Button.new()
		hl.text = "Spielstand hosten"
		hl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hl.custom_minimum_size = Vector2(0, 40)
		hl.focus_mode = Control.FOCUS_NONE
		hl.pressed.connect(func(): mp_panel.visible = false; _open_load(true))
		hb.add_child(hl)
	var back := Button.new()
	back.text = "Zurück"
	back.custom_minimum_size = Vector2(0, 36)
	back.focus_mode = Control.FOCUS_NONE
	back.pressed.connect(func():
		Net.leave()
		mp_panel.visible = false
		buttons.visible = true)
	v.add_child(back)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cc.add_child(mp_panel)
	add_child(cc)
	Net.joined.connect(_mp_joined)
	Net.failed.connect(func(reason):
		mp_status.text = reason
		mp_status.add_theme_color_override("font_color", Color(1, 0.55, 0.45))
		mp_join_btn.disabled = false)


# ======================================================================
# Neues Spiel: Spielmodus, Kartengröße, Rohstoffe
# ======================================================================
var new_panel: PanelContainer
var new_host := false
var opt_mode: OptionButton
var opt_map: OptionButton
var opt_res: OptionButton
var opt_spiel: OptionButton
var spiel_desc: Label
var new_seed: LineEdit
var new_desc: Label
var new_title: Label
const MODES := [["peaceful", "Friedlich"], ["normal", "Normal"], ["survival", "Überleben"]]
const MODE_DESC := {
	"peaceful": "Ganz in Ruhe bauen: keine Kreaturen, harmloses Wetter.",
	"normal": "Kreaturen werden erst durch Smog aggressiv, Wetter mit Meteoriten und Gewittern.",
	"survival": "Wenig Startausrüstung, Schmelzen von Hand dauert doppelt so lange, aggressive Kreaturen, heftigeres Wetter.",
}
const SPIELE := [["", "Bruchlandung"], ["heimat", "Neue Heimat"]]
const SPIEL_DESC := {
	"": "Die AURORA ist abgestürzt. Baue eine Fabrik, repariere das Schiff und flieg nach Hause.",
	"heimat": "Ein übersehener Planet, zu 95 % wie die Erde. Du landest heil als Vorhut: Baue Industrie und Wohnungen, empfange Schiffe von der Erde und mach den Planeten Prozent für Prozent bewohnbar.",
}
const MAPS := [["endless", "Endlos"], ["small", "Insel, klein (2 × 2 km)"], ["medium", "Insel, mittel (3,4 × 3,4 km)"], ["large", "Insel, groß (4,7 × 4,7 km)"]]
const RESS := [["low", "Wenig"], ["normal", "Normal"], ["high", "Viel"]]


func _option(v: VBoxContainer, label: String, items: Array, cur: String) -> OptionButton:
	var h := HBoxContainer.new()
	var l := Label.new()
	l.text = label
	l.custom_minimum_size = Vector2(150, 0)
	h.add_child(l)
	var o := OptionButton.new()
	o.custom_minimum_size = Vector2(280, 34)
	o.focus_mode = Control.FOCUS_NONE
	for i in items.size():
		o.add_item(items[i][1], i)
		if items[i][0] == cur:
			o.select(i)
	h.add_child(o)
	v.add_child(h)
	return o


func _build_new() -> void:
	new_panel = PanelContainer.new()
	new_panel.visible = false
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	v.custom_minimum_size = Vector2(460, 0)
	new_panel.add_child(v)
	new_title = Label.new()
	new_title.text = "Neues Spiel"
	new_title.theme_type_variation = "Title"
	new_title.add_theme_font_size_override("font_size", 22)
	v.add_child(new_title)
	var o: Dictionary = Settings.new_opts
	opt_spiel = _option(v, "Spielmodus", SPIELE, o.get("spiel", ""))
	opt_spiel.item_selected.connect(func(_i): _upd_desc())
	spiel_desc = Label.new()
	spiel_desc.theme_type_variation = "Small"
	spiel_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	spiel_desc.custom_minimum_size = Vector2(440, 62)
	v.add_child(spiel_desc)
	if not Settings.HEIMAT_AN:
		opt_spiel.select(0)
		opt_spiel.get_parent().visible = false
		spiel_desc.visible = false
	opt_mode = _option(v, "Schwierigkeit", MODES, o.get("mode", "normal"))
	new_desc = Label.new()
	new_desc.theme_type_variation = "Small"
	new_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	new_desc.custom_minimum_size = Vector2(440, 44)
	v.add_child(new_desc)
	opt_mode.item_selected.connect(func(_i): _upd_desc())
	opt_map = _option(v, "Kartengröße", MAPS, o.get("map", "endless"))
	opt_res = _option(v, "Rohstoffe", RESS, o.get("res", "normal"))
	new_seed = _field(v, "Welt-Seed", "")
	new_seed.placeholder_text = "leer = zufällig"
	_upd_desc()
	var go := Button.new()
	go.text = "Spiel starten"
	go.custom_minimum_size = Vector2(0, 44)
	go.focus_mode = Control.FOCUS_NONE
	go.pressed.connect(_start_new)
	v.add_child(go)
	var back := Button.new()
	back.text = "Zurück"
	back.custom_minimum_size = Vector2(0, 36)
	back.focus_mode = Control.FOCUS_NONE
	back.pressed.connect(func():
		new_panel.visible = false
		if new_host:
			mp_panel.visible = true
			_fav_rebuild()
		else:
			buttons.visible = true)
	v.add_child(back)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cc.add_child(new_panel)
	add_child(cc)


func _upd_desc() -> void:
	spiel_desc.text = SPIEL_DESC[SPIELE[opt_spiel.selected][0]]
	new_desc.text = MODE_DESC[MODES[opt_mode.selected][0]]


func _open_new(host: bool) -> void:
	new_host = host
	buttons.visible = false
	new_title.text = "Neues Spiel hosten" if host else "Neues Spiel"
	new_panel.visible = true


func _start_new() -> void:
	var sd := 0
	if new_seed.text.strip_edges() != "":
		sd = int(new_seed.text) if new_seed.text.is_valid_int() else new_seed.text.hash()
	Settings.new_opts = {"mode": MODES[opt_mode.selected][0], "map": MAPS[opt_map.selected][0],
		"res": RESS[opt_res.selected][0], "seed": sd, "v": 2, "spiel": SPIELE[opt_spiel.selected][0]}
	Settings.save_settings()
	if new_host:
		_mp_host(false)
	else:
		Settings.start_new_game()


# ---------------- Favoriten & Online-Status ----------------
var fav_list: VBoxContainer
var _probes: Array = []          # [{fav, tcp, t, buf, label}]
var _fav_t := 0.0


func _fav_add() -> void:
	_mp_store()
	if Settings.mp_ip == "":
		mp_status.text = "Erst eine Server-Adresse eintragen"
		return
	for f in Settings.mp_favs:
		if f["ip"] == Settings.mp_ip and int(f["port"]) == Settings.mp_port:
			mp_status.text = "Dieser Server ist schon in deiner Liste"
			return
	Settings.mp_favs.append({"name": Settings.mp_ip, "ip": Settings.mp_ip, "port": Settings.mp_port})
	Settings.save_settings()
	_fav_rebuild()


func _fav_rebuild() -> void:
	for c in fav_list.get_children():
		c.queue_free()
	_probes = []
	if Settings.mp_favs.is_empty():
		var l := Label.new()
		l.text = "Noch keine Server gemerkt – Adresse eintragen und „☆ Adresse merken“ drücken."
		l.theme_type_variation = "Small"
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(420, 0)
		fav_list.add_child(l)
		return
	for i in Settings.mp_favs.size():
		var f: Dictionary = Settings.mp_favs[i]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var dot := Label.new()
		dot.text = "●"
		dot.add_theme_color_override("font_color", Color(0.5, 0.5, 0.5))
		row.add_child(dot)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 0)
		var nm := Label.new()
		nm.text = "%s  (%s:%d)" % [f["name"], f["ip"], int(f["port"])]
		nm.clip_text = true
		nm.custom_minimum_size = Vector2(250, 0)
		info.add_child(nm)
		var st := Label.new()
		st.theme_type_variation = "Small"
		st.text = "Prüfe …"
		st.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info.add_child(st)
		row.add_child(info)
		var jb := Button.new()
		jb.text = "Beitreten"
		jb.focus_mode = Control.FOCUS_NONE
		var fav := f
		jb.pressed.connect(func():
			mp_ip.text = fav["ip"]
			mp_port.text = str(int(fav["port"]))
			_mp_join())
		row.add_child(jb)
		var db := Button.new()
		db.text = "✕"
		db.tooltip_text = "Aus der Liste entfernen"
		db.focus_mode = Control.FOCUS_NONE
		var idx := i
		db.pressed.connect(func():
			Settings.mp_favs.remove_at(idx)
			Settings.save_settings()
			_fav_rebuild())
		row.add_child(db)
		fav_list.add_child(row)
		_probes.append({"fav": f, "label": st, "dot": dot, "name": nm, "tcp": null, "t": 0.0, "buf": PackedByteArray()})
	_fav_refresh()


## Online-Status aller Favoriten abfragen (TCP auf dem Spielport)
func _fav_refresh() -> void:
	_fav_t = 0.0
	for p in _probes:
		var tcp := StreamPeerTCP.new()
		var ip: String = p["fav"]["ip"]
		if not ip.is_valid_ip_address():
			ip = IP.resolve_hostname(ip)
		if ip == "" or tcp.connect_to_host(ip, int(p["fav"]["port"])) != OK:
			_probe_done(p, {})
			continue
		p["tcp"] = tcp
		p["t"] = 0.0
		p["buf"] = PackedByteArray()
		p["label"].text = "Prüfe …"


func _poll_probes(delta: float) -> void:
	if fav_list == null or not mp_panel.visible:
		return
	_fav_t += delta
	if _fav_t > 15.0:
		_fav_refresh()
	for p in _probes:
		var tcp: StreamPeerTCP = p["tcp"]
		if tcp == null:
			continue
		tcp.poll()
		p["t"] = float(p["t"]) + delta
		var st := tcp.get_status()
		if st == StreamPeerTCP.STATUS_CONNECTED:
			var n := tcp.get_available_bytes()
			if n > 0:
				var r: Array = tcp.get_partial_data(n)
				if r[0] == OK:
					p["buf"].append_array(r[1])
			var txt: String = p["buf"].get_string_from_utf8()
			if txt.ends_with("\n"):
				var d = JSON.parse_string(txt)
				_probe_done(p, d if d is Dictionary else {})
				continue
		elif st == StreamPeerTCP.STATUS_ERROR or (st == StreamPeerTCP.STATUS_NONE and p["t"] > 0.2):
			_probe_done(p, {})
			continue
		if p["t"] > 4.0:
			_probe_done(p, {})


func _probe_done(p: Dictionary, d: Dictionary) -> void:
	if p["tcp"] != null:
		p["tcp"].disconnect_from_host()
	p["tcp"] = null
	var dot: Label = p["dot"]
	var lb: Label = p["label"]
	if not str(d.get("game", "")) in ["strandedfoundry", "factorygame"]:
		dot.add_theme_color_override("font_color", Color(0.85, 0.3, 0.25))
		lb.text = "Offline oder nicht erreichbar"
		return
	var pl: Array = d.get("players", [])
	dot.add_theme_color_override("font_color", Color(0.35, 0.9, 0.4))
	var mode_n: String = {"peaceful": "Friedlich", "normal": "Normal", "survival": "Überleben"}.get(str(d.get("mode", "")), "")
	var t := "Online · %d/%d Spieler" % [pl.size(), int(d.get("max", 4))]
	if mode_n != "":
		t += " · " + mode_n
	if d.get("password", false):
		t += " · 🔒"
	if d.get("version", "") != Net.VERSION:
		t += " · andere Spielversion!"
		dot.add_theme_color_override("font_color", Color(1, 0.7, 0.25))
	var sb := str(d.get("build", ""))
	if sb != "" and sb != str(ProjectSettings.get_setting("application/config/version", "")):
		t += " · Server-Version " + sb.get_slice(" ", 0)
	if not pl.is_empty():
		t += "\n" + ", ".join(pl)
	lb.text = t
	# Favoritenname aus dem Servernamen übernehmen
	var sname := str(d.get("name", ""))
	if sname != "" and p["fav"]["name"] == p["fav"]["ip"]:
		p["fav"]["name"] = sname
		p["name"].text = "%s  (%s:%d)" % [sname, p["fav"]["ip"], int(p["fav"]["port"])]
		Settings.save_settings()


func _mp_store() -> void:
	Settings.mp_name = mp_name.text.strip_edges() if mp_name.text.strip_edges() != "" else "Astronaut"
	Settings.mp_ip = mp_ip.text.strip_edges()
	Settings.mp_port = int(mp_port.text) if mp_port.text.is_valid_int() else Net.DEFAULT_PORT
	Settings.save_settings()
	Net.player_name = Settings.mp_name


func _mp_join() -> void:
	_mp_store()
	if Settings.mp_ip == "":
		mp_status.text = "Bitte eine Server-Adresse eingeben"
		return
	var err: Error = Net.join(Settings.mp_ip, Settings.mp_port, mp_pw.text)
	if err != OK:
		mp_status.text = "Verbindung nicht möglich (%s)" % error_string(err)
		return
	mp_status.remove_theme_color_override("font_color")
	mp_status.text = "Verbinde mit %s:%d …" % [Settings.mp_ip, Settings.mp_port]
	mp_join_btn.disabled = true


func _mp_joined() -> void:
	mp_status.text = "Welt empfangen – lade …"
	Settings.launch_mode = "net"
	Lade.wechsel("res://main.tscn", "Verbinde mit der Welt …")


const SaveWindow := preload("res://scripts/save_window.gd")
var save_win: PanelContainer
var _load_host := false


func _open_load(host: bool) -> void:
	_load_host = host
	buttons.visible = false
	if save_win == null:
		save_win = SaveWindow.new()
		var cc := CenterContainer.new()
		cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cc.add_child(save_win)
		add_child(cc)
		save_win.closed.connect(func(): (mp_panel if _load_host else buttons).visible = true)
		save_win.chosen.connect(func(id):
			if _load_host:
				_mp_host(true, id)
			else:
				Settings.continue_game(id))
	save_win.open(false)


func _mp_host(from_save: bool, id := "") -> void:
	_mp_store()
	Net.port = Settings.mp_port
	Net.password = mp_pw.text
	Net.want_host = true
	if from_save:
		Settings.continue_game(id)
	else:
		Settings.launch_mode = "new"
		Lade.wechsel("res://main.tscn", "Neue Welt …")


func _button(text: String, cb: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(320, 46)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 20)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	for st in ["normal", "hover", "pressed"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = {"normal": Color(0.05, 0.045, 0.055, 0.62), "hover": Color(0.55, 0.23, 0.05, 0.78), "pressed": Color(0.75, 0.33, 0.08, 0.9)}[st]
		sb.border_width_left = 4 if st == "normal" else 8
		sb.border_color = Color(1.0, 0.58, 0.18)
		sb.set_corner_radius_all(3)
		sb.content_margin_left = 24.0 if st == "normal" else 30.0
		b.add_theme_stylebox_override(st, sb)
	b.pressed.connect(cb)
	buttons.add_child(b)


func _process(delta: float) -> void:
	t += minf(delta, 0.1)
	_poll_probes(delta)
	stage.menu_update(t)
	curtain.color.a = maxf(clampf(1.0 - (t - 0.25) / 1.4, 0.0, 1.0), stage.menu_fade)      # aufblenden, Schnitte weich
	curtain.visible = curtain.color.a > 0.0
	title.modulate = Color(1, 1, 1, 0.9 + 0.1 * sin(t * 1.5))


# ---------------------------------------------------------------- Update-Anzeige (Windows)
var upd_box: PanelContainer
var upd_label: Label
var upd_bar: ProgressBar
var upd_btn: Button


func _build_update_box() -> void:
	if Updater.state == Updater.DISABLED or Updater.state == Updater.FINISHING:
		return
	upd_box = PanelContainer.new()
	upd_box.anchor_left = 1.0
	upd_box.anchor_right = 1.0
	upd_box.anchor_top = 1.0
	upd_box.anchor_bottom = 1.0
	upd_box.offset_left = -470
	upd_box.offset_right = -20
	upd_box.offset_top = -20
	upd_box.offset_bottom = -20
	upd_box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	upd_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(upd_box)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	upd_box.add_child(v)
	upd_label = Label.new()
	upd_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	upd_label.custom_minimum_size = Vector2(420, 0)
	v.add_child(upd_label)
	upd_bar = ProgressBar.new()
	upd_bar.max_value = 1.0
	upd_bar.show_percentage = false
	upd_bar.custom_minimum_size = Vector2(0, 8)
	v.add_child(upd_bar)
	upd_btn = Button.new()
	upd_btn.pressed.connect(_update_pressed)
	v.add_child(upd_btn)
	Updater.changed.connect(_update_refresh)
	_update_refresh()
	Updater.check()


func _update_refresh() -> void:
	if upd_box == null or not is_instance_valid(upd_box):
		return
	var s: int = Updater.state
	upd_box.visible = s in [Updater.AVAILABLE, Updater.DOWNLOADING, Updater.INSTALLING, Updater.READY, Updater.ERROR]
	upd_label.text = Updater.status_text
	upd_bar.visible = s == Updater.DOWNLOADING or s == Updater.INSTALLING
	upd_bar.value = Updater.progress
	upd_btn.visible = s in [Updater.AVAILABLE, Updater.READY, Updater.ERROR]
	match s:
		Updater.AVAILABLE:
			upd_btn.text = "Jetzt herunterladen"
		Updater.READY:
			upd_btn.text = "Neu starten und aktualisieren"
		Updater.ERROR:
			upd_btn.text = "Erneut versuchen"


func _update_pressed() -> void:
	match Updater.state:
		Updater.AVAILABLE:
			Updater.download()
		Updater.READY:
			Settings.save_settings()
			Updater.restart_now()
		Updater.ERROR:
			Updater.state = Updater.IDLE
			Updater.check()

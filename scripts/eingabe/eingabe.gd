extends Node
## Eingabe (Autoload „Eingabe“): erkennt, ob gerade mit Controller oder mit Maus und Tastatur gespielt wird,
## verwaltet die Belegung beider Geräte, die Sticks und die Vibration.
##
## Der Controller löst dieselben Ereignisse aus wie Maus und Tastatur (Feld device = SELBST). Alles, was mit der Maus
## geht, geht damit auch mit dem Controller. Im Spiel übernimmt pad_spiel.gd, in Fenstern und Menüs fokus.gd.

signal geraet(pad: bool)
signal belegung

const PFAD := "user://steuerung.cfg"
const SELBST := 77                 # device-Nummer der selbst erzeugten Ereignisse
const LT := 100                    # Trigger als Knöpfe
const RT := 101

const Fokus := preload("res://scripts/eingabe/fokus.gd")
const Tastatur := preload("res://scripts/eingabe/tastatur.gd")
const Woerter := preload("res://scripts/eingabe/woerter.gd")
const Anzeige := preload("res://scripts/eingabe/anzeige.gd")

## Tastatur: [Kennung, Name, Standardtaste]. Die Standardtaste ist zugleich der Name, unter dem das Spiel sie kennt.
const TASTEN := [
	["vor", "Vorwärts", KEY_W], ["zurueck", "Rückwärts", KEY_S], ["links", "Nach links", KEY_A], ["rechts", "Nach rechts", KEY_D],
	["schleichen", "Schleichen (halten)", KEY_CTRL], ["abbau", "Abbauen (halten)", KEY_SPACE], ["springen", "Springen, in der Luft halten: Jetpack", KEY_SPACE], ["aufheben", "Vom Band aufheben (halten)", KEY_F],
	["drehen", "Bauteil drehen", KEY_R], ["pipette", "Gebäude übernehmen / ablegen", KEY_P], ["frei", "Halle frei setzen (halten)", KEY_SHIFT],
	["hoeher", "Stockwerk höher", KEY_PAGEUP], ["tiefer", "Stockwerk tiefer", KEY_PAGEDOWN],
	["inventar", "Inventar und Handwerk", KEY_TAB], ["hallen", "Baumenü für Hallen", KEY_Y], ["kabel", "Stromkabel ziehen", KEY_C], ["forschung", "Forschung", KEY_T],
	["karte", "Karte", KEY_M], ["tier", "Tier füttern, Partner", KEY_H], ["waffe", "Waffe wechseln", KEY_U], ["rover", "Rover ein- und aussteigen", KEY_B],
	["sonar", "Sonar-Roboter", KEY_J], ["ansicht", "Ich-Ansicht", KEY_V], ["daecher", "Dächer ausblenden", KEY_X],
	["dreh_l", "Karte links drehen", KEY_Q], ["dreh_r", "Karte rechts drehen", KEY_E], ["stoerung", "Störungen", KEY_O], ["statistik", "Statistik", KEY_G],
	["aufgaben", "Aufgaben", KEY_L], ["marker", "Marker setzen", KEY_K], ["ping", "Ping für Mitspieler", KEY_N],
	["planer", "Baupläne", KEY_F2], ["buch", "Rezeptbuch", KEY_F3], ["fern", "Fernverkehr", KEY_F4], ["logbuch", "Logbuch", KEY_F6], ["erfolge", "Erfolge", KEY_F7], ["foto", "Fotomodus", KEY_F8], ["heimat", "Neue Heimat (Bewohner)", KEY_F10], ["abrissfeld", "Fläche abreißen", KEY_DELETE],
	["hilfe", "Hilfe", KEY_F1], ["sichern", "Schnellspeichern", KEY_F5], ["laden", "Schnellladen", KEY_F9],
]

## Controller: [Kennung, Name, Standardknopf]
const PAD := [
	["benutzen", "Benutzen, Springen, Jetpack (halten)", JOY_BUTTON_A],
	["zurueck", "Zurück, Ablegen", JOY_BUTTON_B],
	["tier", "Tier füttern, Rover, vom Band aufheben", JOY_BUTTON_X],
	["inventar", "Inventar, Baumenü", JOY_BUTTON_Y],
	["bauen", "Bauen, Schießen", RT],
	["abbauen", "Abbauen, Abreißen", LT],
	["leiste_l", "Leiste zurück (halten: Ringmenü)", JOY_BUTTON_LEFT_SHOULDER],
	["leiste_r", "Leiste vor (halten: Schnellwahl)", JOY_BUTTON_RIGHT_SHOULDER],
	["schleichen", "Schleichen an/aus", JOY_BUTTON_LEFT_STICK],
	["ansicht", "Ich-Ansicht an/aus", JOY_BUTTON_RIGHT_STICK],
	["karte", "Karte", JOY_BUTTON_BACK],
	["pause", "Pause", JOY_BUTTON_START],
	["hoch", "Zoom hinein, Stockwerk höher", JOY_BUTTON_DPAD_UP],
	["runter", "Zoom heraus, Stockwerk tiefer", JOY_BUTTON_DPAD_DOWN],
	["dreh_l", "Links drehen", JOY_BUTTON_DPAD_LEFT],
	["dreh_r", "Rechts drehen", JOY_BUTTON_DPAD_RIGHT],
]

## Zeichen in assets/fonts/pad.ttf (tools/build_padfont.py)
const ZEICHEN := {JOY_BUTTON_A: 0xF0000, JOY_BUTTON_B: 0xF0001, JOY_BUTTON_X: 0xF0002, JOY_BUTTON_Y: 0xF0003, JOY_BUTTON_LEFT_SHOULDER: 0xF0004, JOY_BUTTON_RIGHT_SHOULDER: 0xF0005,
	LT: 0xF0006, RT: 0xF0007, JOY_BUTTON_LEFT_STICK: 0xF000A, JOY_BUTTON_RIGHT_STICK: 0xF000B, JOY_BUTTON_DPAD_UP: 0xF000C, JOY_BUTTON_DPAD_DOWN: 0xF000D, JOY_BUTTON_DPAD_LEFT: 0xF000E,
	JOY_BUTTON_DPAD_RIGHT: 0xF000F, JOY_BUTTON_START: 0xF0013, JOY_BUTTON_BACK: 0xF0014}
const ZEICHEN_PS := {JOY_BUTTON_A: 0xF0015, JOY_BUTTON_B: 0xF0016, JOY_BUTTON_X: 0xF0017, JOY_BUTTON_Y: 0xF0018, JOY_BUTTON_LEFT_SHOULDER: 0xF0019, JOY_BUTTON_RIGHT_SHOULDER: 0xF001A, LT: 0xF001B, RT: 0xF001C}
const KREUZ_QUER := 0xF0010
const KREUZ_SENK := 0xF0011
const STICK_L := 0xF0008
const STICK_R := 0xF0009

var pad := false                   # gerade wird mit dem Controller gespielt
var nr := 0                        # Nummer des Controllers
var ps := false                    # PlayStation-Symbole
var tasten := {}                   # Kennung -> Taste
var knoepfe := {}                  # Kennung -> Controllerknopf
var _kanon := {}                   # gedrückte Taste -> Taste, unter der das Spiel sie kennt
var _von_knopf := {}               # Controllerknopf -> Kennung

# Einstellungen
var blick := 1.0                   # Empfindlichkeit rechter Stick (Umsehen)
var zeiger := 1.0                  # Tempo des Stick-Cursors
var tot := 0.15                    # Totzone
var y_um := false                  # Blick hoch/runter umkehren
var rumpeln := 1.0                 # Vibration 0..1
var zielhilfe := true
var hinweise := true               # Leiste mit Knopfhilfen

var achse := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
var unten := {}                    # gedrückte Controllerknöpfe
var _halter := {}                  # Knopf -> Empfänger, der auch das Loslassen bekommt
var halt := {}                     # am Controller gehaltene Aufgaben (Kennung wie in TASTEN)
var ziel := Vector2(-1, -1)        # Zielpunkt des Controllers auf dem Bildschirm (Draufsicht)
var spiel = null                   # pad_spiel.gd, solange eine Spielwelt läuft
var fokus: Fokus
var tastatur: Tastatur
var anzeige: Anzeige
var fang: Callable                 # nächste Eingabe für die Belegung abfangen: func(knopf_oder_taste, ist_pad)
var _woerter: Woerter
var _warp_ms := -1000
var _warps := []                  # zuletzt selbst gesetzte Zeigerorte
var _maus_weg := 0.0
var _schriften := []
var test := false                  # Prüfläufe: auch ohne Fensterfokus


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -50
	standard()
	laden()
	# Knopfsymbole auch in den Schriften, mit denen selbst gezeichnet wird
	for p in ["ChakraPetch-Regular", "ChakraPetch-SemiBold", "Michroma-Regular"]:
		var f: FontFile = load("res://assets/fonts/%s.ttf" % p)
		f.fallbacks = [load("res://assets/fonts/pad.ttf")]
		_schriften.append(f)
	_woerter = Woerter.new()
	_woerter.e = self
	_woerter.locale = "de"
	_woerter.pruefen()
	TranslationServer.add_translation(_woerter)
	TranslationServer.set_locale("de")
	if DisplayServer.get_name() == "headless" and not test:
		set_process(false)
	fokus = Fokus.new()
	fokus.e = self
	add_child(fokus)
	anzeige = Anzeige.new()
	anzeige.e = self
	add_child(anzeige)
	tastatur = Tastatur.new()
	tastatur.e = self
	add_child(tastatur)
	Input.joy_connection_changed.connect(_verbindung)
	_symbole()


# ---------------------------------------------------------------- Belegung
func standard() -> void:
	for t in TASTEN:
		tasten[t[0]] = t[2]
	for p in PAD:
		knoepfe[p[0]] = p[2]
	_neu()


func _neu() -> void:
	_kanon = {}
	var belegt := {}
	for t in TASTEN:
		belegt[tasten[t[0]]] = true
	for t in TASTEN:
		# umgelegte Standardtasten bewirken nichts mehr
		if not belegt.has(t[2]):
			_kanon[t[2]] = KEY_NONE
	for t in TASTEN:
		_kanon[tasten[t[0]]] = t[2]
	_von_knopf = {}
	for p in PAD:
		_von_knopf[knoepfe[p[0]]] = p[0]
	if _woerter != null:
		_woerter.pruefen()


## Taste neu belegen. Hatte sie schon eine Aufgabe, tauschen beide.
func belege(id: String, wert: int, ist_pad: bool) -> void:
	var d: Dictionary = knoepfe if ist_pad else tasten
	for k in d:
		if d[k] == wert and k != id:
			d[k] = d[id]
	d[id] = wert
	_neu()
	speichern()
	belegung.emit()
	_auffrischen()


func laden() -> void:
	var cf := ConfigFile.new()
	if cf.load(PFAD) != OK:
		return
	for t in TASTEN:
		tasten[t[0]] = int(cf.get_value("tasten", t[0], t[2]))
	for p in PAD:
		knoepfe[p[0]] = int(cf.get_value("controller_knoepfe", p[0], p[2]))
	for k in ["blick", "zeiger", "tot", "y_um", "rumpeln", "zielhilfe", "hinweise"]:
		set(k, cf.get_value("controller", k, get(k)))
	_neu()


func speichern() -> void:
	var cf := ConfigFile.new()
	for t in TASTEN:
		cf.set_value("tasten", t[0], tasten[t[0]])
	for p in PAD:
		cf.set_value("controller_knoepfe", p[0], knoepfe[p[0]])
	for k in ["blick", "zeiger", "tot", "y_um", "rumpeln", "zielhilfe", "hinweise"]:
		cf.set_value("controller", k, get(k))
	cf.save(PFAD)


## Taste eines Ereignisses, wie das Spiel sie kennt (nach eigener Belegung)
func kanon(ev: InputEventKey) -> int:
	if ev.device == SELBST:
		return ev.keycode
	return int(_kanon.get(ev.keycode, ev.keycode))


## Wird die Taste mit dieser Kennung gehalten?
func gehalten(id: String) -> bool:
	return Input.is_key_pressed(tasten[id])


## Wird diese Aufgabe gerade ausgeführt: Taste gehalten oder am Controller ausgelöst?
func aktiv(id: String) -> bool:
	return halt.has(id) or Input.is_key_pressed(tasten[id])


## Laufrichtung aus Tasten oder linkem Stick (Länge 0..1)
func bewegung() -> Vector2:
	var mv := Vector2.ZERO
	if gehalten("vor") or Input.is_key_pressed(KEY_UP): mv.y -= 1
	if gehalten("zurueck") or Input.is_key_pressed(KEY_DOWN): mv.y += 1
	if gehalten("links") or Input.is_key_pressed(KEY_LEFT): mv.x -= 1
	if gehalten("rechts") or Input.is_key_pressed(KEY_RIGHT): mv.x += 1
	if mv != Vector2.ZERO:
		return mv.normalized()
	return stick(0) if pad and (spiel == null or spiel.ring == "") else Vector2.ZERO


func knopf_text(id: String) -> String:
	return zeichen(knoepfe[id])


func zeichen(k: int) -> String:
	return char(ZEICHEN_PS[k] if ps and ZEICHEN_PS.has(k) else ZEICHEN.get(k, 0xF0000))


func tasten_name(k: int) -> String:
	match k:
		KEY_SPACE: return "Leertaste"
		KEY_CTRL: return "Strg"
		KEY_SHIFT: return "Umschalt"
		KEY_PAGEUP: return "Bild ↑"
		KEY_PAGEDOWN: return "Bild ↓"
		KEY_ESCAPE: return "Esc"
		KEY_BACKSPACE: return "Rücktaste"
		KEY_DELETE: return "Entf"
		KEY_ENTER: return "Enter"
	return OS.get_keycode_string(k)


## Text mit den gerade passenden Knopfsymbolen (für selbst gezeichnete Schrift)
func text(s: String) -> String:
	return _woerter.wandle(s)


# ---------------------------------------------------------------- Sticks und Vibration
## 0 = links, 1 = rechts. Runde Totzone, volle Länge am Rand.
func stick(i: int) -> Vector2:
	var v := Vector2(achse[i * 2], achse[i * 2 + 1])
	var l := v.length()
	if l <= tot:
		return Vector2.ZERO
	return v / l * minf(1.0, (l - tot) / (0.96 - tot))


func ruckeln(schwach: float, stark: float, dauer: float) -> void:
	if pad and rumpeln > 0.01:
		Input.start_joy_vibration(nr, clampf(schwach * rumpeln, 0, 1), clampf(stark * rumpeln, 0, 1), dauer)


## Vibration zu Geräuschen der eigenen Figur (Sfx.play)
const RUMPELN := {"place": [0.25, 0.10, 0.07], "error": [0.45, 0.0, 0.09], "hurt": [0.5, 0.9, 0.22], "explosion": [0.7, 1.0, 0.45], "ui_click": [0.10, 0.0, 0.03], "craft_done": [0.2, 0.0, 0.08],
	"goal_done": [0.35, 0.35, 0.30], "pickup": [0.18, 0.0, 0.05], "rotate": [0.12, 0.0, 0.03], "splash": [0.3, 0.3, 0.2], "launch": [0.6, 1.0, 1.4], "impact": [0.6, 1.0, 0.4], "alarm": [0.4, 0.2, 0.25]}


func geraeusch(name_: String, vol: float) -> void:
	if pad and RUMPELN.has(name_):
		var r: Array = RUMPELN[name_]
		ruckeln(r[0] * minf(vol, 1.0), r[1] * minf(vol, 1.0), r[2])


# ---------------------------------------------------------------- Ereignisse
func _verbindung(geraet_nr: int, da: bool) -> void:
	if da:
		_symbole()
		return
	if pad and geraet_nr == nr:
		unten = {}
		achse = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
		_wechsel(false)
		if spiel != null:
			spiel.getrennt()


func _symbole() -> void:
	var n := Input.get_joy_name(nr).to_lower()
	ps = "ps3" in n or "ps4" in n or "ps5" in n or "dualsense" in n or "dualshock" in n or "playstation" in n or "sony" in n


func _wechsel(an: bool) -> void:
	if pad == an:
		return
	pad = an
	_symbole()
	halt = {}
	if spiel != null:
		spiel.ruhe()
	if an:
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	else:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		fokus.weg()
		if tastatur.offen:
			tastatur.zu(false)
	geraet.emit(an)
	_auffrischen()


## alle Beschriftungen neu setzen lassen (Knopfsymbole statt Tasten)
func _auffrischen() -> void:
	if get_tree() != null and get_tree().root != null:
		get_tree().root.propagate_notification(NOTIFICATION_TRANSLATION_CHANGED)


func _darf() -> bool:
	return test or get_window().has_focus()


func _input(ev: InputEvent) -> void:
	if ev.device == SELBST and not (ev is InputEventJoypadButton or ev is InputEventJoypadMotion):
		return
	if ev is InputEventJoypadMotion:
		get_viewport().set_input_as_handled()
		if not _darf() or (ev.device != nr and absf(ev.axis_value) < 0.5):
			return
		if absf(ev.axis_value) > 0.5 and (not pad or ev.device != nr):
			nr = ev.device
			_wechsel(true)
		if ev.device == nr and ev.axis < 6:
			achse[ev.axis] = ev.axis_value
			if ev.axis >= JOY_AXIS_TRIGGER_LEFT:
				var k := LT if ev.axis == JOY_AXIS_TRIGGER_LEFT else RT
				var war: bool = unten.has(k)
				if not war and ev.axis_value > 0.40:
					_knopf(k, true)
				elif war and ev.axis_value < 0.22:
					_knopf(k, false)
	elif ev is InputEventJoypadButton:
		get_viewport().set_input_as_handled()
		if not _darf() and ev.pressed:
			return
		if ev.pressed and (not pad or ev.device != nr):
			nr = ev.device
			_wechsel(true)
		if ev.device == nr:
			_knopf(ev.button_index, ev.pressed)
	elif ev is InputEventKey:
		if ev.pressed and fang.is_valid():
			get_viewport().set_input_as_handled()
			_gefangen(ev.keycode, false)
		elif ev.pressed and pad and not ev.echo:
			_wechsel(false)
	elif ev is InputEventMouseButton:
		if pad and ev.pressed:
			_wechsel(false)
	elif ev is InputEventMouseMotion and pad:
		_zuletzt = Vector2(-1, -1)
		# eigene Zeigerbewegungen und Zittern zählen nicht
		var eigen := false
		for p in _warps:
			eigen = eigen or ev.position.distance_to(p) < 1.5 + 1.5 / maxf(get_tree().root.get_final_transform().get_scale().x, 0.1)
		if not eigen and Time.get_ticks_msec() - _warp_ms > 120:
			_maus_weg += ev.relative.length()
			if _maus_weg > 30.0:
				_wechsel(false)
		if pad:
			get_viewport().set_input_as_handled()


func _gefangen(wert: int, ist_pad: bool) -> void:
	var f := fang
	fang = Callable()
	f.call(wert, ist_pad)


func _knopf(k: int, an: bool) -> void:
	if an:
		if unten.has(k):
			return
		unten[k] = Time.get_ticks_msec()
		if fang.is_valid():
			_gefangen(k, true)
			return
		if Lade.aktiv:
			return
		var wer = tastatur if tastatur.offen else (spiel if spiel != null and spiel.dran() else fokus)
		_halter[k] = wer
		wer.knopf(k, true)
	else:
		unten.erase(k)
		var wer = _halter.get(k)
		_halter.erase(k)
		if wer != null and is_instance_valid(wer):
			wer.knopf(k, false)


func aktion(k: int) -> String:
	return _von_knopf.get(k, "")


func _process(dt: float) -> void:
	_maus_weg = maxf(0.0, _maus_weg - dt * 40.0)
	if not pad:
		return
	dt = minf(dt, 0.1)
	var im_spiel: bool = spiel != null and spiel.dran() and not tastatur.offen
	if tastatur.offen:
		tastatur.takt(dt)
	elif im_spiel:
		fokus.weg()
		spiel.takt(dt)
	else:
		if spiel != null:
			spiel.ruhe()
		fokus.takt(dt)


## Spielt gerade der Controller in der Welt (kein Fenster offen)?
func in_welt() -> bool:
	return pad and spiel != null and spiel.dran()


## Zeigerposition für die Welt: Maus oder Zielpunkt des Controllers
func zeiger_pos(vp: Viewport) -> Vector2:
	return ziel if in_welt() and ziel.x >= 0.0 else vp.get_mouse_position()


## Liegt der Zeiger über einem Bedienelement?
func ueber_ui(vp: Viewport) -> bool:
	return not in_welt() and vp.gui_get_hovered_control() != null


# ---------------------------------------------------------------- selbst erzeugte Ereignisse
func taste(k: int, umschalt := false) -> void:
	for an in [true, false]:
		var ev := InputEventKey.new()
		ev.device = SELBST
		ev.keycode = k
		ev.physical_keycode = k
		ev.shift_pressed = umschalt
		ev.pressed = an
		Input.parse_input_event(ev)


## Maustaste am Ort p (Bildpunkte der Oberfläche)
func maus(p: Vector2, k: int, an: bool, doppelt := false) -> void:
	var ev := InputEventMouseButton.new()
	ev.device = SELBST
	ev.position = get_tree().root.get_final_transform() * p
	ev.global_position = ev.position
	ev.button_index = k
	ev.pressed = an
	ev.double_click = doppelt
	ev.button_mask = (1 << (k - 1)) if an and k <= 3 else 0
	Input.parse_input_event(ev)


var _zuletzt := Vector2(-1, -1)

## Mauszeiger nach p setzen. echt = auch den Zeiger des Systems (nötig, damit Tooltips an der richtigen Stelle erscheinen)
func zeige(p: Vector2, echt := false, gedrueckt := 0) -> void:
	var w := get_tree().root.get_final_transform() * p
	if w.distance_to(_zuletzt) < 0.4 and not echt:
		return
	var ev := InputEventMouseMotion.new()
	ev.device = SELBST
	ev.position = w
	ev.global_position = w
	ev.relative = w - _zuletzt if _zuletzt.x >= 0.0 else Vector2.ZERO
	ev.button_mask = gedrueckt
	_zuletzt = w
	if echt and DisplayServer.get_name() != "headless":
		_warp_ms = Time.get_ticks_msec()
		_warps.append(p)
		if _warps.size() > 12:
			_warps.pop_front()
		Input.warp_mouse(w)
	Input.parse_input_event(ev)

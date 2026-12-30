extends CanvasLayer
## Ladebildschirm. Liegt über allem, während Szenen und Welten entstehen.
## Lade.wechsel(pfad) blendet ein, lädt die Szene im Hintergrund und wechselt hinüber. Aufwendige Funktionen rufen
## zwischendurch „await Lade.schritt(Text, Anteil)“ oder „await Lade.atem()“ auf, damit sich das Bild weiter bewegt.
## Ist kein Ladebildschirm offen (Server, Tests), kehren beide sofort zurück: Dann läuft alles in einem Zug.

const MAIN := "res://main.tscn"
const FETT := preload("res://assets/fonts/ChakraPetch-SemiBold.ttf")
const FEIN := preload("res://assets/fonts/ChakraPetch-Regular.ttf")
const BREIT := preload("res://assets/fonts/Michroma-Regular.ttf")
const ORDNER := "res://assets/lade/"
const BILDER := [
	["aurora", "ABSTURZSTELLE"], ["halle", "PRODUKTIONSHALLE"], ["eis", "EISREGION"], ["vulkan", "VULKANGEBIET"],
	["pilz", "PILZWALD"], ["wueste", "WÜSTE"], ["fabrik", "MONTAGELINIE"], ["heimat", "NEUE HEIMAT"],
	["gras", "GRASLAND"], ["rako", "RAKO"], ["wind", "WINDKRAFT"], ["tuerme", "VERTEIDIGUNG"],
]
## nur im Modus „Neue Heimat“, dort fallen die Tipps zur AURORA weg
const TIPPS_HEIMAT := [
	"Jedes Wohnmodul hat vier Betten. Ohne Strom bleibt es darin dunkel und kalt.",
	"Ein Schiff kommt erst, wenn Essen und Wasser für alle zwei Tage reichen. [F10] zeigt, was noch fehlt.",
	"Das Versorgungsdepot nimmt an allen vier Seiten Rationen vom Förderband an. Wasser kommt über ein Rohr.",
	"Ein Gewächshaus zieht Gemüse, Fasern, Heilkräuter oder Schnellholz. Die Sorte wählst du in seinem Fenster.",
	"Eigene Häuser baust du mit [Y]: Boden, Wände, eine Tür und ein Dach. Mit Betten darin ziehen Leute ein.",
	"Tisch, Küche und Zimmerpflanze machen ein selbst gebautes Haus gemütlicher.",
	"Unter [F10] teilst du die Berufe ein. Bauleute setzen Blaupausen um, das Material holen sie aus Kisten in der Nähe.",
	"Fahrer holen Rationen, Kleidung, Medizin und Möbel aus Kisten und Montagemaschinen und bringen sie ins Depot.",
	"Verletzt? Bleib in der Nähe einer Ärztin, dann bist du schnell wieder fit.",
	"Zufriedene Bewohner packen mit an: Jeder macht deine Maschinen ein kleines Stück schneller.",
	"Bleib bei den Bewohnern stehen, dann erzählen sie dir, was sie beschäftigt.",
	"Nachts und bei Sturm sind alle in ihren Häusern. Am Licht in den Fenstern siehst du, wo jemand wohnt.",
]
const TIPPS := [
	"Mit [Y] baust du Hallen. Eine Fertighalle ziehst du in einem Zug auf und tauschst danach einzelne Teile.",
	"Bänder und Rohre laufen einfach durch Hallenwände. Die Öffnung entsteht von selbst.",
	"Steht eine Maschine still? [O] zeigt alle Störungen und den Weg dorthin.",
	"Bänder, Greifarme, Bandteiler und Öfen rüstest du auf, indem du sie mit der besseren Stufe überbaust.",
	"Lagercontainer lassen sich bis zu fünf übereinander stapeln. Vertikalbänder docken direkt an die Öffnungen an.",
	"Maschinen stehen auch auf Decken und Dächern. Der Förderlift bringt Teile durch die Decke ins nächste Stockwerk.",
	"Stehen Maschinen Wand an Wand, teilen sie sich den Strom. Ein Kabel mit [C] reicht für die ganze Reihe.",
	"Die Lampe an jeder Maschine zeigt den Strom: grün genug, gelb etwa die Hälfte, rot aus oder kaum etwas.",
	"In den Wrackteilen steckt das Logbuch der Besatzung: 14 Einträge, nachzulesen mit [F6].",
	"In Wrackteilen der AURORA stecken Datenkerne. Jeder schaltet ein alternatives Rezept frei.",
	"Ein Messfühler an der Kohlekiste und ein Signal am Generator: So läuft Strom nur, wenn er gebraucht wird.",
	"Baudrohnen setzen Baupläne ganz allein um, wenn das Material in Kisten in der Nähe liegt.",
	"Mit [F8] hältst du die Zeit an und machst Bilder von deiner Fabrik.",
	"Nach dem Start der AURORA geht es weiter: mit Forschungssonden und der Raumstation MORGENROT.",
	"Bleib in der Nähe eines Tiers kurz stehen. Wird es neugierig, kommt es von selbst zu dir.",
	"Die Welt hat keinen Rand. Je weiter draußen, desto ergiebiger sind die Vorkommen, und desto größer die Nester.",
	"Der Sonar-Roboter der AURORA deckt mit [J] verborgene Bodenschätze auf.",
	"Windräder bringen auf Anhöhen mehr Strom. Bäume und andere Windräder in der Nähe bremsen den Wind.",
	"Bei Gewitter und Sandsturm liefern Windräder am meisten Strom. Solarmodule haben dann wenig davon.",
	"Mit [V] wechselst du in die Ich-Ansicht. Das Mausrad wählt dort Gebäude aus der Leiste.",
	"Smog lockt Aliens an. Sauberer Strom hält die Nester länger ruhig.",
	"Kreaturen kommen nicht durch Hallenwände und Türen, greifen sie aber an.",
	"Unter einem Hallendach schlägt kein Blitz ein.",
	"Meteoritenfelder zerfallen nach fünf Minuten, wenn sie niemand abbaut. Ein Bohrer auf dem Feld hält sie fest.",
	"Stört dich ein Meteoritenfeld? Zeig darauf und drück [Entf], dann ist es weg.",
	"Eine Hypertube-Fahrt braucht nur an der Einstiegsstation Strom.",
	"Titanerz liegt in der Wüste, Kryo-Eis in der Eisregion, Schwefel im Vulkangebiet.",
	"Leuchtsporen aus dem Pilzwald brennen fast doppelt so lange wie Kohle.",
	"In den Bergen gibt es Höhlen. Deine Helmlampe geht dort von selbst an.",
	"Zugefrorene Seen in der Eisregion kannst du zu Fuß überqueren.",
	"Module machen Maschinen schneller, sparsamer oder schenken dir Teile. Du setzt sie im Fenster des Gebäudes ein.",
	"Produktivitätsmodule lohnen sich zuerst bei teuren Teilen und im Labor.",
	"Leertaste tippen: springen. Mit einem Jetpack hältst du sie in der Luft gedrückt und fliegst.",
	"Der Tank des Jetpacks füllt sich von selbst, sobald du wieder stehst. Auch auf einem Containerstapel.",
	"Das Kompassband oben zeigt dir, in welcher Richtung AURORA, deine Marker und deine Mitspieler liegen.",
	"Auf der großen Karte [M] setzt du Marker mit Namen, Symbol und Farbe. In der Welt leuchten sie als Lichtsäule.",
	"Mit [P] nimmst du das Gebäude oder Hallenteil unter der Maus gleich in die Hand.",
	"Greifarme mit Stapelfunktion legen Viererstapel aufs Band. So schafft ein Hyperspeed-Band 96 Teile pro Sekunde.",
	"Teleportbänder verbinden sich von selbst: Eingang bauen, Ausgang bauen, beide an den Strom.",
	"In den Wrackteilen der AURORA stecken Material, Baupläne und Einträge aus dem Logbuch.",
	"Mit [L] öffnest du im Mehrspieler die gemeinsame Aufgabenliste.",
	"Tiere sind scheu. Halte [Strg] und geh langsam heran, dann lassen sie sich mit [H] füttern.",
	"In jeder Region lebt eine Art, die dein Partner werden kann. Drei Portionen Lieblingsfutter genügen meist.",
	"Der Rako aus dem Grasland springt Aliens an und gräbt dir zwischendurch Rohstoffe aus.",
	"Glutmolche leuchten im Dunkeln. In Höhlen und bei Nacht ist das Gold wert.",
	"Beeren und Früchte für die Tiere fallen beim Fällen der Pflanzen in ihrer Region ab.",
	"Dein Partner kann dich begleiten, warten oder einen Ort bewachen. [H] öffnet sein Fenster.",
	"Bodenplatten ebnen das Gelände und machen sogar Wasser bebaubar.",
	"Du kannst jederzeit zum Controller greifen. Alle Hinweise zeigen dann seine Knöpfe.",
	"Tasten und Controllerknöpfe legst du in den Einstellungen so, wie du sie magst.",
]
const EIN := 0.30
const AUS := 0.55
const BILD_ZEIT := 9.0
const TIPP_ZEIT := 7.5
const MINDEST := 1.3                 # kürzer aufblitzen wäre unruhig

var an := DisplayServer.get_name() != "headless"
var aktiv := false
var _lauf := 0                       # Nummer des letzten Wechsels; ältere brechen ab
var _anteil := 0.0                   # angezeigter Fortschritt
var _von := 0.0
var _bis := 0.0
var _t := 0.0
var _t0 := 0
var _letztes := 0
var _blende := 0.0
var _blende_ziel := 0.0
var _bild_t := 0.0
var _tipp_t := 0.0
var _bi := 0
var _folge_b: Array = []
var _folge_t: Array = []

var wurzel: Control
var bild_a: TextureRect
var bild_b: TextureRect
var ort: Label
var tipp: Label
var text: Label
var prozent: Label
var leiste: Control


func _ready() -> void:
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	set_process(false)
	wurzel = Control.new()
	wurzel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	wurzel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(wurzel)
	var bg := ColorRect.new()
	bg.color = Color(0.016, 0.018, 0.026)
	_voll(bg)
	bild_a = _bild()
	bild_b = _bild()
	var sh := Shader.new()
	sh.code = """shader_type canvas_item;
void fragment() {
	float u = smoothstep(0.42, 1.0, UV.y);
	float l = smoothstep(0.75, 0.0, UV.x) * smoothstep(0.35, 0.9, UV.y);
	float o = smoothstep(0.22, 0.0, UV.y) * 0.35;
	float a = clamp(u * 0.86 + l * 0.30 + o, 0.0, 0.94);
	a += (fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))) - 0.5) / 90.0;
	COLOR = vec4(0.012, 0.014, 0.022, a);
}"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	var schatten := ColorRect.new()
	schatten.material = sm
	_voll(schatten)
	var logo := TextureRect.new()
	logo.texture = load("res://assets/branding/wordmark.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
	logo.position = Vector2(64, 44)
	logo.size = Vector2(300, 90)
	logo.modulate.a = 0.92
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wurzel.add_child(logo)
	ort = _label(BREIT, 14, Color(1.0, 0.76, 0.34))
	ort.add_theme_constant_override("outline_size", 0)
	tipp = _label(FEIN, 25, Color(0.95, 0.96, 0.98))
	tipp.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tipp.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	text = _label(FEIN, 16, Color(0.74, 0.79, 0.86))
	prozent = _label(FETT, 16, Color(0.95, 0.96, 0.98))
	prozent.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	leiste = Control.new()
	leiste.mouse_filter = Control.MOUSE_FILTER_IGNORE
	leiste.draw.connect(_leiste_zeichnen)
	wurzel.add_child(leiste)
	wurzel.resized.connect(_ordnen)
	_ordnen()


func _voll(c: Control) -> void:
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wurzel.add_child(c)


func _bild() -> TextureRect:
	var r := TextureRect.new()
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_voll(r)
	return r


func _label(f: Font, gr: int, col: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", gr)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	l.add_theme_constant_override("shadow_offset_y", 1)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wurzel.add_child(l)
	return l


func _ordnen() -> void:
	var s := wurzel.size
	var rand := 64.0
	ort.position = Vector2(rand, s.y - 208)
	ort.size = Vector2(s.x - rand * 2, 22)
	tipp.position = Vector2(rand, s.y - 178)
	tipp.size = Vector2(minf(s.x - rand * 2, 900), 74)
	leiste.position = Vector2(rand, s.y - 74)
	leiste.size = Vector2(s.x - rand * 2, 6)
	text.position = Vector2(rand, s.y - 58)
	text.size = Vector2(s.x - rand * 2 - 90, 24)
	prozent.position = Vector2(s.x - rand - 90, s.y - 58)
	prozent.size = Vector2(90, 24)
	for b in [bild_a, bild_b]:
		b.pivot_offset = s * 0.5


## schmale Leiste; an ihrer Spitze fliegt die AURORA
func _leiste_zeichnen() -> void:
	var b := leiste.size.x
	var x := b * _anteil
	leiste.draw_rect(Rect2(0, 2, b, 2), Color(1, 1, 1, 0.16))
	leiste.draw_rect(Rect2(0, 1, x, 4), Color(1.0, 0.70, 0.24))
	for i in 5:
		leiste.draw_circle(Vector2(x, 3), 14.0 - i * 2.2, Color(1.0, 0.70, 0.30, 0.05 + i * 0.02))
	# Lichtschweif
	var lauf := fposmod(_t * 0.45, 1.0) * maxf(x, 1.0)
	leiste.draw_rect(Rect2(maxf(0.0, lauf - 60.0), 1, minf(60.0, lauf), 4), Color(1, 1, 1, 0.28))
	var y := 3.0 + sin(_t * 2.1) * 0.6
	var schiff := PackedVector2Array()
	for q in [Vector2(20, 0), Vector2(8, -4.5), Vector2(-6, -5), Vector2(-15, -11), Vector2(-13, -3.5), Vector2(-16, 0), Vector2(-13, 3.5), Vector2(-15, 11), Vector2(-6, 5), Vector2(8, 4.5)]:
		schiff.append(Vector2(x, y) + q)
	leiste.draw_colored_polygon(schiff, Color(0.97, 0.98, 1.0))
	leiste.draw_line(Vector2(x + 4, y), Vector2(x + 13, y), Color(0.10, 0.20, 0.30), 3.0)


func _process(dt: float) -> void:
	dt = minf(dt, 0.1)
	_t += dt
	_blende = move_toward(_blende, _blende_ziel, dt / (EIN if _blende_ziel > 0.5 else AUS))
	wurzel.modulate.a = _blende * _blende * (3.0 - 2.0 * _blende)
	# zum Ziel gleiten und danach langsam weiterkriechen, damit nie Stillstand ist
	var ziel := _bis
	_anteil = maxf(_anteil, lerpf(_anteil, ziel, minf(1.0, dt * 5.0)))
	if _anteil > ziel - 0.004 and ziel < 0.98:
		_anteil = minf(_anteil + dt * 0.006, ziel + 0.05)
	prozent.text = "%d %%" % int(roundf(_anteil * 100.0))
	leiste.queue_redraw()
	# Bilder: langsamer Zoom, weiche Wechsel
	_bild_t += dt
	bild_a.scale = Vector2.ONE * (1.02 + _bild_t * 0.0035)
	if bild_b.texture != null:
		bild_b.modulate.a = move_toward(bild_b.modulate.a, 0.0, dt / 1.1)
		bild_b.scale += Vector2.ONE * dt * 0.0035
		if bild_b.modulate.a <= 0.0:
			bild_b.texture = null
	if _bild_t > BILD_ZEIT:
		_naechstes_bild()
	_tipp_t += dt
	tipp.modulate.a = clampf(minf(_tipp_t / 0.4, (TIPP_ZEIT - _tipp_t) / 0.4), 0.0, 1.0)
	if _tipp_t > TIPP_ZEIT:
		_naechster_tipp()
	if _blende <= 0.0 and _blende_ziel <= 0.0:
		visible = false
		set_process(false)
		bild_a.texture = null
		bild_b.texture = null


func _naechstes_bild() -> void:
	if _folge_b.is_empty():
		var weg := "aurora" if Settings.heimat_kommt() else "heimat"
		_folge_b = range(BILDER.size()).filter(func(i): return BILDER[i][0] != weg and ResourceLoader.exists(ORDNER + BILDER[i][0] + ".jpg"))
		_folge_b.shuffle()
		if _folge_b.size() > 1 and _folge_b[-1] == _bi:
			_folge_b.push_front(_folge_b.pop_back())
	if _folge_b.is_empty():
		_bild_t = 0.0
		return
	_bi = _folge_b.pop_back()
	if bild_a.texture != null:
		bild_b.texture = bild_a.texture
		bild_b.scale = bild_a.scale
		bild_b.modulate.a = 1.0
	bild_a.texture = load(ORDNER + BILDER[_bi][0] + ".jpg")
	ort.text = BILDER[_bi][1]
	_bild_t = 0.0


func _naechster_tipp() -> void:
	if _folge_t.is_empty():
		var hm: bool = Settings.heimat_kommt()
		_folge_t = TIPPS.filter(func(t): return not hm or not "der AURORA" in t or "Wrackteilen" in t)
		if hm:
			_folge_t += TIPPS_HEIMAT + TIPPS_HEIMAT
		_folge_t.shuffle()
	tipp.text = (_folge_t.pop_back() as String).replace("Richtung AURORA", "Richtung dein Schiff")
	_tipp_t = 0.0


# ---------------------------------------------------------------- Ablauf
## Einblenden. Kehrt zurück, sobald der Bildschirm alles verdeckt.
func zeigen(was := "Wird geladen …") -> void:
	if not an:
		return
	text.text = was
	if aktiv:
		return
	aktiv = true
	_anteil = 0.0
	_von = 0.0
	_bis = 0.03
	_t0 = Time.get_ticks_msec()
	if not visible:
		_naechstes_bild()
		_naechster_tipp()
	visible = true
	_blende_ziel = 1.0
	set_process(true)
	while _blende < 1.0:
		await get_tree().process_frame
	_dreid(false)


## Während geladen wird, zeichnet darunter niemand 3D
func _dreid(ein: bool) -> void:
	get_tree().root.disable_3d = not ein


## Szene wechseln. Das Spiel selbst (main.tscn) meldet sich mit fertig(), alle anderen sind nach dem Aufbau bereit.
func wechsel(pfad: String, was := "Wird geladen …") -> void:
	_lauf += 1
	var nr := _lauf
	if not an:
		get_tree().change_scene_to_file(pfad)
		return
	await zeigen(was)
	if nr != _lauf:
		return
	var alt := get_tree().current_scene
	if alt is CanvasItem:
		alt.visible = false
	if alt != null:
		alt.process_mode = Node.PROCESS_MODE_DISABLED
	ResourceLoader.load_threaded_request(pfad)
	var p := []
	while ResourceLoader.load_threaded_get_status(pfad, p) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		if pfad == MAIN:
			_bis = maxf(_bis, 0.22 * float(p[0]))
		else:
			_bis = maxf(_bis, 0.7 * float(p[0]))
		await get_tree().process_frame
		if nr != _lauf:
			return
	var szene := ResourceLoader.load_threaded_get(pfad) as PackedScene
	if szene == null:
		szene = load(pfad)
	get_tree().change_scene_to_packed(szene)
	if pfad == MAIN:
		return
	await get_tree().process_frame
	await get_tree().process_frame
	while nr == _lauf and get_tree().current_scene != null and get_tree().current_scene.get("bereit") == false:
		await get_tree().process_frame
	if nr == _lauf:
		_dreid(true)
		_bis = 1.0
		await get_tree().process_frame
		await get_tree().process_frame
		if nr == _lauf:
			await fertig()


## nächster Abschnitt: Text zeigen, Leiste läuft bis „bis“ (0 bis 1); gibt ein Bild lang frei
func schritt(was: String, bis: float) -> void:
	if not aktiv:
		return
	if was != "":
		text.text = was
	_von = _bis
	_bis = clampf(bis, _bis, 1.0)
	await get_tree().process_frame
	_letztes = Time.get_ticks_usec()


## Zwischenstand innerhalb eines Abschnitts (0 bis 1)
func teil(k: float, von: float, bis: float) -> void:
	_bis = maxf(_bis, lerpf(von, bis, clampf(k, 0.0, 1.0)))


## kurz Luft holen, wenn seit dem letzten Bild mehr als 14 ms vergangen sind
func atem() -> void:
	if not aktiv or Time.get_ticks_usec() - _letztes < 14000:
		return
	await get_tree().process_frame
	_letztes = Time.get_ticks_usec()


## Ausblenden
func fertig() -> void:
	if not aktiv:
		return
	_bis = 1.0
	while _anteil < 0.995 or Time.get_ticks_msec() - _t0 < MINDEST * 1000.0:
		await get_tree().process_frame
	_dreid(true)
	aktiv = false
	_blende_ziel = 0.0

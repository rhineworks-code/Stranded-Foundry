extends Translation
## Setzt in alle Beschriftungen die gerade passenden Tasten oder Knopfsymbole ein: „[R] drehen“ zeigt mit dem Controller
## das Steuerkreuz und bei eigener Tastenbelegung die eigene Taste. Godot ruft das für jeden Label- und Knopftext auf.

var e = null

## Angabe im Text -> Kennung in Eingabe.TASTEN
const MARKEN := {"W": "vor", "Strg": "schleichen", "F": "aufheben", "R": "drehen", "P": "pipette", "Umschalt": "frei", "Tab": "inventar", "Y": "hallen", "C": "kabel", "T": "forschung", "M": "karte", "H": "tier",
	"U": "waffe", "B": "rover", "J": "sonar", "V": "ansicht", "X": "daecher", "Q": "dreh_l", "E": "dreh_r", "O": "stoerung", "G": "statistik", "L": "aufgaben", "K": "marker", "N": "ping", "F1": "hilfe",
	"F2": "planer", "F3": "buch", "F4": "fern", "Entf": "abrissfeld", "F5": "sichern", "F6": "logbuch", "F7": "erfolge", "F8": "foto", "F9": "laden", "F10": "heimat"}
## Kennung -> Knopf am Controller; „ring“ = im Ringmenü
const AM_PAD := {"schleichen": "schleichen", "aufheben": "tier", "pipette": "benutzen", "inventar": "inventar", "karte": "karte", "tier": "tier", "rover": "tier", "ansicht": "ansicht",
	"logbuch": "ring", "erfolge": "ring", "foto": "ring", "heimat": "ring", "hallen": "ring", "kabel": "ring", "forschung": "ring", "waffe": "ring", "sonar": "ring", "daecher": "ring", "stoerung": "ring", "statistik": "ring", "aufgaben": "ring", "marker": "ring", "ping": "ring", "hilfe": "ring", "planer": "ring", "buch": "ring", "fern": "ring", "abrissfeld": "ring",
	"dreh_l": "dreh_l", "dreh_r": "dreh_r", "sichern": "pause", "laden": "pause"}
var _re: RegEx
var _merk := {}
var _stand := ""


func _get_message(src: StringName, _context: StringName) -> StringName:
	if e == null or (not e.pad and _stand == ""):
		return &""
	var s := String(src)
	var r := wandle(s)
	return &"" if r == s else StringName(r)


## geänderte Belegung merken (leer = alles Standard)
func pruefen() -> void:
	_stand = ""
	for t in e.TASTEN:
		if e.tasten[t[0]] != t[2]:
			_stand += "%s%d" % [t[0], e.tasten[t[0]]]
	_merk = {}


func wandle(s: String) -> String:
	if s.length() < 3 or (not e.pad and _stand == ""):
		return s
	if e.pad:
		if not ("[" in s or "klick" in s or "Klick" in s or "Leertaste" in s or "Mausrad" in s or "Maus" in s or "Taste" in s or "Enter" in s or "Ziehen:" in s):
			return s
	elif not "[" in s:
		return s
	var schl := ("p" if e.pad else "t") + s
	if e.pad and "Leertaste] tippen" in s:
		s = s.replace("[Leertaste] tippen", e.knopf_text("benutzen") + " drücken")
	if _merk.has(schl):
		return _merk[schl]
	if _merk.size() > 600:
		_merk = {}
	if _re == null:
		_re = RegEx.create_from_string("\\[(Bild[^\\]]{1,3}|Umschalt|Strg|Leertaste|Esc|Tab|Entf|F\\d{1,2}|[A-Z])\\]")
	var o := ""
	var i := 0
	for m in _re.search_all(s):
		o += s.substr(i, m.get_start() - i) + _marke(m.get_string(1))
		i = m.get_end()
	o += s.substr(i)
	if e.pad:
		o = _maus(o)
	_merk[schl] = o
	return o


func _marke(k: String) -> String:
	if e.pad:
		if k == "Esc":
			return e.knopf_text("zurueck")
		if k == "R":
			return char(e.KREUZ_QUER)
		if k.begins_with("Bild"):
			return char(e.KREUZ_SENK)
		if k == "Umschalt":
			return e.knopf_text("tier")
		if k == "Leertaste":
			return e.knopf_text("abbauen")
		var id: String = MARKEN.get(k, "")
		var a: String = AM_PAD.get(id, "")
		if a == "ring":
			return e.knopf_text("leiste_l") + "-Ring"
		return e.knopf_text(a) if a != "" else "[%s]" % k
	if MARKEN.has(k):
		return "[%s]" % e.tasten_name(e.tasten[MARKEN[k]])
	if k == "Leertaste":
		return "[%s]" % e.tasten_name(e.tasten["abbau"])
	if k.begins_with("Bild"):
		return "[%s/%s]" % [e.tasten_name(e.tasten["hoeher"]), e.tasten_name(e.tasten["tiefer"])]
	return "[%s]" % k


## Mauswörter in Knopfsymbole
func _maus(s: String) -> String:
	var rt: String = e.knopf_text("bauen")
	var lt: String = e.knopf_text("abbauen")
	var a: String = e.knopf_text("benutzen")
	var fa: String = e.zeichen(JOY_BUTTON_A)
	for p in [["Linksklick: Marker setzen", fa + " Marker setzen"], ["Rechtsklick auf Marker: löschen", e.zeichen(JOY_BUTTON_X) + " auf Marker: löschen"], ["Ziehen: verschieben  ·  Mausrad: Zoom", char(e.STICK_L) + " verschieben  ·  %s %s Zoom" % [e.zeichen(e.LT), e.zeichen(e.RT)]],
			["Ziehen: verschieben   Rechtsklick: entfernen", "%s %s verschieben   %s entfernen" % [e.zeichen(JOY_BUTTON_LEFT_SHOULDER), e.zeichen(JOY_BUTTON_RIGHT_SHOULDER), e.zeichen(JOY_BUTTON_X)]],
			["Ziehen: in die Schnellleiste", e.zeichen(JOY_BUTTON_Y) + " legt es in die Schnellleiste"], ["Klick auf eine Zeile", fa + " auf einer Zeile"], ["Klick auf eine Technologie", fa + " auf einer Technologie"], ["Klick auf die Karte, um", fa + " auf der Karte, um"],
			["Das Mausrad wählt dort", "%s %s wählen dort" % [e.knopf_text("leiste_l"), e.knopf_text("leiste_r")]], ["Klick auf ", fa + " "], ["Klick: ", fa + " "], ["Klick zum Überspringen", fa + " überspringen"], ["Maus schaut", char(e.STICK_R) + " umsehen"], ["Klick reißt ab (gedrückt halten für mehrere)", rt + " reißt ab (halten für mehrere)"], ["Klick färbt um", rt + " färbt um"],
			["Klick baut, Rechtsklick bricht ab", rt + " baut, " + lt + " bricht ab"], ["einlegen (Klick)", "einlegen"], ["Leertaste oder Rechtsklick halten", lt + " halten"], ["Leertaste oder Rechtsklick", lt], ["Rechtsklick halten", lt + " halten"], ["Linksklick (halten)", rt + " (halten)"], ["Linksklick halten", rt + " halten"],
			["Linksklick: durchsuchen", a + " durchsuchen"], ["Rechtsklick", lt], ["Linksklick", rt], ["Klick setzen, ziehen für mehrere", rt + " setzen, gehalten für mehrere"], ["Mausrad", char(e.KREUZ_SENK)], ["unter der Maus", "im Ziel"], ["mit der Maus", "mit dem rechten Stick"],
			["Maus: umsehen", char(e.STICK_R) + " umsehen"], ["(Enter senden, Esc abbrechen)", ""], ["Leertaste: zu mir", e.zeichen(JOY_BUTTON_Y) + " zu mir"], ["M / Esc: schließen", e.zeichen(JOY_BUTTON_B) + " schließen"], ["Überspringen: Leertaste", "Überspringen: " + fa], ["Leertaste", lt]]:
		if p[0] in s:
			s = s.replace(p[0], p[1])
	return s

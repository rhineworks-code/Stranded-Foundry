extends RefCounted
## Bauteile für Hallen und Gebäude (Vorbild: die Architektur-Teile aus Satisfactory).
## Raster: 1 Kachel = 2 m. Eine Platte ist 4 x 4 Kacheln (8 x 8 m) groß, ein Stockwerk 2 Kacheln (4 m) hoch.
##
## art:   "platte"  liegt auf Kacheln (Boden, Decke, Gitter)
##        "schraeg" liegt auf Kacheln und steigt nach vorne an (Rampe, Treppe, Dach); steig = Höhengewinn
##        "kante"   steht auf der Linie zwischen den Kacheln (Wand, Fenster, Tür, Geländer, Träger)
##        "pfosten" steht auf einer Kachel (Säule, Lampe)
## g = Größe in Kacheln (Breite, Tiefe) bzw. bei Kanten (Länge, 0); h = Höhe in Kacheln

const STOCK := 2.0                  # Stockwerkshöhe in Kacheln
const DICK := 0.24                  # Wanddicke
const DECKE := 0.24                 # Dicke einer Decke
const DACH := 0.16                  # Dicke eines Dachs

const KAT := ["Fertighallen", "Böden", "Wände", "Fenster", "Türen & Tore", "Dächer", "Rampen & Treppen", "Stege & Geländer", "Säulen & Träger", "Licht & Zubehör"]

# Werkstoffe je Gruppe: Kennung -> Name
const WERK := {
	"boden": [["beton", "Beton"], ["riffel", "Riffelblech"], ["lack", "Industrieboden (Farbe)"], ["asphalt", "Asphalt"]],
	"wand": [["paneel", "Paneel (Farbe)"], ["beton", "Beton"], ["blech", "Trapezblech (Farbe)"]],
	"dach": [["blech", "Trapezblech (Farbe)"], ["bitumen", "Bitumen"], ["beton", "Beton"]],
	"rahmen": [["stahl", "Stahl, dunkel"], ["hell", "Stahl, verzinkt"], ["lack", "Lackiert (Farbe)"]],
	"glas": [["stahl", "Glas, dunkler Rahmen"], ["hell", "Glas, heller Rahmen"], ["lack", "Glas, Rahmen in Farbe"]],
	"": [["", "–"]],
}

const FARBEN := [
	["Weiß", Color("e6e8e9")], ["Hellgrau", Color("a9afb4")], ["Anthrazit", Color("3a3f45")], ["Schwarz", Color("17191c")],
	["Orange", Color("e2701a")], ["Gelb", Color("e8b21c")], ["Rot", Color("b3261e")], ["Bordeaux", Color("5e1a22")],
	["Blau", Color("1f5fa8")], ["Türkis", Color("148a8f")], ["Grün", Color("3c7d3a")], ["Oliv", Color("5d6139")],
	["Sand", Color("c0a878")], ["Braun", Color("6a4a32")], ["Violett", Color("6b4a9a")], ["Rosa", Color("cf7f98")],
]

const B := "stone_brick"
const E := "iron_plate"
const S := "steel_plate"
const G := "stone"

static var T := {}


static func _add(id: String, d: Dictionary) -> void:
	d["id"] = id
	if not d.has("h"):
		d["h"] = STOCK
	if not d.has("steig"):
		d["steig"] = 0.0
	if not d.has("werk"):
		d["werk"] = ""
	T[id] = d


static func alle() -> Dictionary:
	if T.is_empty():
		_fill()
	return T


static func get_teil(id: String) -> Dictionary:
	return alle().get(id, {})


static func _fill() -> void:
	# ---------------- Fertighallen (setzen sich aus den Teilen unten zusammen) ----------------
	_add("halle_flach", {"name": "Halle mit Flachdach", "kat": 0, "art": "halle", "g": Vector2i(4, 4), "werk": "wand", "kost": {},
		"text": "Rechteck aufziehen: Boden, Wände mit Fenstern, Tor, Türen, Dach und Lampen in einem Zug. Jedes Teil lässt sich danach einzeln ändern."})
	_add("halle_sattel", {"name": "Halle mit Satteldach", "kat": 0, "art": "halle", "g": Vector2i(4, 4), "werk": "wand", "kost": {},
		"text": "Wie die Flachdachhalle, aber mit schrägem Dach über der kurzen Seite und Glasstreifen am First."})
	_add("halle_offen", {"name": "Offenes Hallendach", "kat": 0, "art": "halle", "g": Vector2i(4, 4), "werk": "dach", "kost": {},
		"text": "Boden, Stützen und Dach ohne Wände – ein Unterstand für Maschinen."})
	# ---------------- Böden ----------------
	_add("fl4", {"name": "Bodenplatte", "kat": 1, "art": "platte", "g": Vector2i(4, 4), "h": 0.5, "werk": "boden", "kost": {B: 4},
		"text": "Ebnet das Gelände und macht Wasser bebaubar. Am Boden stehen Maschinen und Bänder darauf, höher gesetzt ist sie Zwischendecke."})
	_add("fl42", {"name": "Halbe Bodenplatte", "kat": 1, "art": "platte", "g": Vector2i(4, 2), "h": 0.5, "werk": "boden", "kost": {B: 2}})
	_add("fl2", {"name": "Kleine Bodenplatte", "kat": 1, "art": "platte", "g": Vector2i(2, 2), "h": 0.5, "werk": "boden", "kost": {B: 1}})
	_add("fl1", {"name": "Einzelplatte", "kat": 1, "art": "platte", "g": Vector2i(1, 1), "h": 0.5, "werk": "boden", "kost": {G: 1}})
	_add("luke4", {"name": "Bodenplatte mit Öffnung", "kat": 1, "art": "platte", "g": Vector2i(4, 4), "h": 0.5, "werk": "boden", "loch": Rect2i(1, 1, 2, 2), "kost": {B: 3},
		"text": "Mit Aussparung von 2 × 2 Feldern, für Leitern und Treppen in Zwischendecken."})
	_add("gitter4", {"name": "Gitterboden", "kat": 1, "art": "platte", "g": Vector2i(4, 4), "h": 0.2, "werk": "rahmen", "bau": "gitter", "kost": {E: 4},
		"text": "Durchsichtiger Rost, gut für Zwischenebenen über Maschinen."})
	_add("gitter2", {"name": "Gitterboden, klein", "kat": 1, "art": "platte", "g": Vector2i(2, 2), "h": 0.2, "werk": "rahmen", "bau": "gitter", "kost": {E: 1}})
	_add("glasb4", {"name": "Glasboden", "kat": 1, "art": "platte", "g": Vector2i(4, 4), "h": 0.2, "werk": "glas", "bau": "glas", "kost": {E: 2, B: 3}})
	_add("rahmen4", {"name": "Rahmenboden", "kat": 1, "art": "platte", "g": Vector2i(4, 4), "h": 0.5, "werk": "rahmen", "bau": "rahmen", "kost": {S: 1, E: 2},
		"text": "Fachwerkrahmen mit dünnem Rost."})
	# ---------------- Wände ----------------
	_add("wa4", {"name": "Wand", "kat": 2, "art": "kante", "g": Vector2i(4, 0), "werk": "wand", "bau": "wand", "kost": {E: 2, B: 1},
		"text": "8 m breit, 4 m hoch. Wo ein Förderband oder Rohr hindurchläuft, entsteht von selbst eine Öffnung."})
	_add("wa4h", {"name": "Wand, halbe Höhe", "kat": 2, "art": "kante", "g": Vector2i(4, 0), "h": 1.0, "werk": "wand", "bau": "wand", "kost": {E: 1, B: 1}})
	_add("wa4v", {"name": "Wandsockel 1 m", "kat": 2, "art": "kante", "g": Vector2i(4, 0), "h": 0.5, "werk": "wand", "bau": "wand", "kost": {B: 1}})
	_add("wa2", {"name": "Schmale Wand", "kat": 2, "art": "kante", "g": Vector2i(2, 0), "werk": "wand", "bau": "wand", "kost": {E: 1, B: 1}})
	_add("wa1", {"name": "Wandstück", "kat": 2, "art": "kante", "g": Vector2i(1, 0), "werk": "wand", "bau": "wand", "kost": {E: 1}})
	for q in [["05", 0.5, "1 m"], ["1", 1.0, "2 m"], ["2", 2.0, "4 m"]]:
		_add("ws" + q[0], {"name": "Giebelwand " + q[2], "kat": 2, "art": "kante", "g": Vector2i(4, 0), "h": q[1], "werk": "wand", "bau": "giebel", "kost": {E: 1, B: 1},
			"text": "Dreieck, das ein Schrägdach mit %s Steigung zur Seite schließt. [R] dreht die Steigung um." % q[2]})
	for q in [["05", 0.5, "1 m"], ["1", 1.0, "2 m"], ["2", 2.0, "4 m"]]:
		_add("wi" + q[0], {"name": "Umgekehrte Giebelwand " + q[2], "kat": 2, "art": "kante", "g": Vector2i(4, 0), "h": q[1], "werk": "wand", "bau": "giebel_um", "kost": {E: 1, B: 1}})
	for n in [1, 2, 3]:
		_add("wb%d" % n, {"name": "Bandwand ×%d" % n, "kat": 2, "art": "kante", "g": Vector2i(4, 0), "werk": "wand", "bau": "band", "n": n, "kost": {E: 3, B: 1},
			"text": "Wand mit %d fertigen Durchlässen für Förderbänder." % n})
	# ---------------- Fenster ----------------
	_add("fe1", {"name": "Einzelfenster", "kat": 3, "art": "kante", "g": Vector2i(4, 0), "werk": "wand", "bau": "fenster", "f": 1, "kost": {E: 2, B: 2}})
	_add("fe2", {"name": "Fensterband", "kat": 3, "art": "kante", "g": Vector2i(4, 0), "werk": "wand", "bau": "fenster", "f": 2, "kost": {E: 2, B: 2}})
	_add("fe3", {"name": "Sprossenfenster", "kat": 3, "art": "kante", "g": Vector2i(4, 0), "werk": "wand", "bau": "fenster", "f": 3, "kost": {E: 2, B: 2}})
	_add("fe4", {"name": "Panzerfenster", "kat": 3, "art": "kante", "g": Vector2i(4, 0), "werk": "wand", "bau": "fenster", "f": 4, "kost": {S: 1, E: 1, B: 2}})
	_add("fe5", {"name": "Schmales Fenster", "kat": 3, "art": "kante", "g": Vector2i(2, 0), "werk": "wand", "bau": "fenster", "f": 5, "kost": {E: 1, B: 1}})
	_add("gw1", {"name": "Glasfassade", "kat": 3, "art": "kante", "g": Vector2i(4, 0), "werk": "glas", "bau": "fassade", "f": 1, "kost": {E: 2, B: 3}})
	_add("gw3", {"name": "Glasfassade, dreiteilig", "kat": 3, "art": "kante", "g": Vector2i(4, 0), "werk": "glas", "bau": "fassade", "f": 3, "kost": {E: 2, B: 3}})
	_add("gwx", {"name": "Glasfassade mit Streben", "kat": 3, "art": "kante", "g": Vector2i(4, 0), "werk": "glas", "bau": "fassade", "f": 4, "kost": {S: 1, E: 1, B: 3}})
	_add("gw2", {"name": "Glasfassade, schmal", "kat": 3, "art": "kante", "g": Vector2i(2, 0), "werk": "glas", "bau": "fassade", "f": 1, "kost": {E: 1, B: 2}})
	_add("gg1", {"name": "Glasgiebel 2 m", "kat": 3, "art": "kante", "g": Vector2i(4, 0), "h": 1.0, "werk": "glas", "bau": "glasgiebel", "kost": {E: 1, B: 2}})
	# ---------------- Türen und Tore ----------------
	_add("tu", {"name": "Tür, mittig", "kat": 4, "art": "kante", "g": Vector2i(4, 0), "werk": "wand", "bau": "tuer", "auf": [1.5, 2.5, 1.35], "kost": {E: 3, B: 1},
		"text": "Schiebetür, öffnet sich von selbst. Für Kreaturen bleibt sie zu."})
	_add("tus", {"name": "Tür, seitlich", "kat": 4, "art": "kante", "g": Vector2i(4, 0), "werk": "wand", "bau": "tuer", "auf": [0.5, 1.5, 1.35], "kost": {E: 3, B: 1}})
	_add("tu2", {"name": "Schmale Tür", "kat": 4, "art": "kante", "g": Vector2i(2, 0), "werk": "wand", "bau": "tuer", "auf": [0.5, 1.5, 1.35], "kost": {E: 2, B: 1}})
	_add("to", {"name": "Rolltor", "kat": 4, "art": "kante", "g": Vector2i(4, 0), "werk": "wand", "bau": "tor", "auf": [0.35, 3.65, 1.72], "kost": {E: 6, B: 1},
		"text": "Fährt hoch, wenn jemand kommt. Breit genug für den Rover."})
	_add("to2", {"name": "Hallentor, 8 m hoch", "kat": 4, "art": "kante", "g": Vector2i(4, 0), "h": 4.0, "werk": "wand", "bau": "tor", "auf": [0.35, 3.65, 3.6], "kost": {S: 2, E: 8, B: 2}})
	_add("tl", {"name": "Toröffnung", "kat": 4, "art": "kante", "g": Vector2i(4, 0), "werk": "wand", "bau": "oeffnung", "auf": [0.35, 3.65, 1.72], "kost": {E: 2, B: 1}})
	_add("tl1", {"name": "Durchgang", "kat": 4, "art": "kante", "g": Vector2i(2, 0), "werk": "wand", "bau": "oeffnung", "auf": [0.4, 1.6, 1.45], "kost": {E: 1, B: 1}})
	# ---------------- Dächer ----------------
	_add("da0", {"name": "Flachdach", "kat": 5, "art": "platte", "dach": true, "g": Vector2i(4, 4), "h": DACH, "werk": "dach", "bau": "dach", "kost": {E: 2, B: 1}})
	_add("da02", {"name": "Flachdach, halb", "kat": 5, "art": "platte", "dach": true, "g": Vector2i(4, 2), "h": DACH, "werk": "dach", "bau": "dach", "kost": {E: 1, B: 1}})
	for q in [["05", 0.5, "1 m"], ["1", 1.0, "2 m"], ["2", 2.0, "4 m"]]:
		_add("ds" + q[0], {"name": "Schrägdach " + q[2], "kat": 5, "art": "schraeg", "dach": true, "g": Vector2i(4, 4), "h": DACH, "steig": q[1], "werk": "dach", "bau": "dach", "kost": {E: 2, B: 1}})
	for q in [["05", 0.5, "1 m"], ["1", 1.0, "2 m"], ["2", 2.0, "4 m"]]:
		_add("de" + q[0], {"name": "Dachecke außen " + q[2], "kat": 5, "art": "schraeg", "dach": true, "form": "aussen", "g": Vector2i(4, 4), "h": DACH, "steig": q[1], "werk": "dach", "bau": "dach", "kost": {E: 2, B: 1}})
		_add("dk" + q[0], {"name": "Dachecke innen " + q[2], "kat": 5, "art": "schraeg", "dach": true, "form": "innen", "g": Vector2i(4, 4), "h": DACH, "steig": q[1], "werk": "dach", "bau": "dach", "kost": {E: 2, B: 1}})
	_add("dg0", {"name": "Glasdach, flach", "kat": 5, "art": "platte", "dach": true, "g": Vector2i(4, 4), "h": DACH, "werk": "glas", "bau": "glasdach", "kost": {E: 2, B: 3}})
	for q in [["05", 0.5, "1 m"], ["1", 1.0, "2 m"], ["2", 2.0, "4 m"]]:
		_add("dg" + q[0], {"name": "Glasdach, schräg " + q[2], "kat": 5, "art": "schraeg", "dach": true, "g": Vector2i(4, 4), "h": DACH, "steig": q[1], "werk": "glas", "bau": "glasdach", "kost": {E: 2, B: 3}})
	# ---------------- Rampen und Treppen ----------------
	for q in [["05", 0.5, "1 m"], ["1", 1.0, "2 m"], ["2", 2.0, "4 m"]]:
		_add("ra" + q[0], {"name": "Rampe " + q[2], "kat": 6, "art": "schraeg", "g": Vector2i(4, 4), "h": 0.0, "steig": q[1], "werk": "boden", "bau": "rampe", "kost": {B: 3},
			"text": "Auch mit dem Rover befahrbar." if q[1] < 2.0 else "Steil, führt ein ganzes Stockwerk hinauf."})
	for q in [["05", 0.5, "1 m"], ["1", 1.0, "2 m"], ["2", 2.0, "4 m"]]:
		_add("ro" + q[0], {"name": "Rampenecke außen " + q[2], "kat": 6, "art": "schraeg", "form": "aussen", "g": Vector2i(4, 4), "h": 0.0, "steig": q[1], "werk": "boden", "bau": "rampe", "kost": {B: 2}})
		_add("rn" + q[0], {"name": "Rampenecke innen " + q[2], "kat": 6, "art": "schraeg", "form": "innen", "g": Vector2i(4, 4), "h": 0.0, "steig": q[1], "werk": "boden", "bau": "rampe", "kost": {B: 3}})
	_add("rd1", {"name": "Doppelrampe 2 m", "kat": 6, "art": "schraeg", "form": "doppelt", "g": Vector2i(4, 4), "h": 0.0, "steig": 1.0, "werk": "boden", "bau": "rampe", "kost": {B: 3}})
	_add("rh2", {"name": "Schmale Rampe 4 m", "kat": 6, "art": "schraeg", "g": Vector2i(2, 4), "h": 0.0, "steig": 2.0, "werk": "boden", "bau": "rampe", "kost": {B: 2}})
	_add("tr4", {"name": "Breite Treppe", "kat": 6, "art": "schraeg", "g": Vector2i(4, 4), "h": 0.0, "steig": 2.0, "werk": "boden", "bau": "treppe", "kost": {B: 4}})
	_add("tr2", {"name": "Treppe mit Geländer", "kat": 6, "art": "schraeg", "g": Vector2i(2, 4), "h": 0.0, "steig": 2.0, "werk": "rahmen", "bau": "stahltreppe", "kost": {E: 5},
		"text": "Führt ein Stockwerk hinauf. In der Decke darüber eine Platte weglassen oder die Platte mit Öffnung nehmen."})
	_add("lt", {"name": "Leiter", "kat": 6, "art": "kante", "g": Vector2i(1, 0), "duenn": true, "werk": "rahmen", "bau": "leiter", "kost": {E: 1},
		"text": "Zum Klettern dagegenlaufen. Lässt sich beliebig hoch stapeln."})
	# ---------------- Stege und Geländer ----------------
	_add("st2", {"name": "Laufsteg", "kat": 7, "art": "platte", "g": Vector2i(2, 2), "h": 0.16, "werk": "rahmen", "bau": "steg", "kost": {E: 2},
		"text": "Geländer entstehen von selbst an allen offenen Seiten – Kurven, Kreuzungen und Abzweige gehen einfach durch Aneinandersetzen."})
	_add("st2t", {"name": "Laufstegtreppe", "kat": 7, "art": "schraeg", "g": Vector2i(2, 4), "h": 0.0, "steig": 2.0, "werk": "rahmen", "bau": "stahltreppe", "kost": {E: 4}})
	_add("st2r", {"name": "Laufstegrampe 2 m", "kat": 7, "art": "schraeg", "g": Vector2i(2, 4), "h": 0.0, "steig": 1.0, "werk": "rahmen", "bau": "stegrampe", "kost": {E: 4}})
	_add("gm", {"name": "Geländer", "kat": 7, "art": "kante", "duenn": true, "g": Vector2i(4, 0), "h": 0.55, "werk": "rahmen", "bau": "gelaender", "f": 1, "kost": {E: 1}})
	_add("gm2", {"name": "Geländer, kurz", "kat": 7, "art": "kante", "duenn": true, "g": Vector2i(2, 0), "h": 0.55, "werk": "rahmen", "bau": "gelaender", "f": 1, "kost": {E: 1}})
	_add("gi", {"name": "Industriegeländer", "kat": 7, "art": "kante", "duenn": true, "g": Vector2i(4, 0), "h": 0.55, "werk": "rahmen", "bau": "gelaender", "f": 2, "kost": {E: 2}})
	_add("gg", {"name": "Glasgeländer", "kat": 7, "art": "kante", "duenn": true, "g": Vector2i(4, 0), "h": 0.55, "werk": "glas", "bau": "gelaender", "f": 3, "kost": {E: 1, B: 1}})
	_add("bb", {"name": "Betonbarriere", "kat": 7, "art": "kante", "duenn": true, "g": Vector2i(2, 0), "h": 0.45, "werk": "", "bau": "barriere", "kost": {B: 1}})
	_add("bz", {"name": "Bauzaun", "kat": 7, "art": "kante", "duenn": true, "g": Vector2i(2, 0), "h": 1.0, "werk": "", "bau": "zaun", "kost": {E: 1}})
	# ---------------- Säulen und Träger ----------------
	_add("sb", {"name": "Betonsäule", "kat": 8, "art": "pfosten", "g": Vector2i(1, 1), "werk": "", "bau": "saeule", "f": 1, "kost": {B: 2}})
	_add("sm", {"name": "Stahlstütze", "kat": 8, "art": "pfosten", "g": Vector2i(1, 1), "werk": "rahmen", "bau": "saeule", "f": 2, "kost": {S: 1}})
	_add("sr", {"name": "Gitterstütze", "kat": 8, "art": "pfosten", "g": Vector2i(1, 1), "werk": "rahmen", "bau": "saeule", "f": 3, "kost": {E: 3}})
	_add("tt", {"name": "Doppel-T-Träger", "kat": 8, "art": "kante", "duenn": true, "oben": true, "g": Vector2i(4, 0), "h": 0.4, "werk": "rahmen", "bau": "traeger", "f": 1, "kost": {S: 1}})
	_add("tg", {"name": "Fachwerkträger", "kat": 8, "art": "kante", "duenn": true, "oben": true, "g": Vector2i(4, 0), "h": 0.6, "werk": "rahmen", "bau": "traeger", "f": 2, "kost": {E: 3}})
	_add("tk", {"name": "Diagonalstrebe", "kat": 8, "art": "kante", "duenn": true, "g": Vector2i(4, 0), "h": 2.0, "werk": "rahmen", "bau": "strebe", "kost": {E: 2}})
	# ---------------- Licht und Zubehör ----------------
	_add("ld", {"name": "Deckenlampe", "kat": 9, "art": "pfosten", "haengt": true, "g": Vector2i(1, 1), "h": 0.35, "werk": "", "bau": "deckenlampe", "licht": 9.0, "kost": {E: 1, "copper_cable": 2},
		"text": "Hängt unter der Decke oder dem Dach darüber."})
	_add("lw", {"name": "Wandlampe", "kat": 9, "art": "kante", "an_wand": 1.45, "duenn": true, "g": Vector2i(1, 0), "h": 0.35, "werk": "", "bau": "wandlampe", "licht": 6.0, "kost": {E: 1, "copper_cable": 1}})
	_add("lm", {"name": "Straßenlampe", "kat": 9, "art": "pfosten", "g": Vector2i(1, 1), "h": 3.0, "werk": "rahmen", "bau": "mastlampe", "licht": 11.0, "kost": {E: 3, "copper_cable": 2}})
	_add("lf", {"name": "Flutlichtmast", "kat": 9, "art": "pfosten", "g": Vector2i(1, 1), "h": 5.0, "werk": "rahmen", "bau": "flutlicht", "licht": 17.0, "kost": {S: 2, "copper_cable": 6}})
	_add("sc", {"name": "Schild, breit", "kat": 9, "art": "kante", "an_wand": 1.45, "duenn": true, "g": Vector2i(4, 0), "h": 0.5, "werk": "", "bau": "schild", "schrift": 0.30, "kost": {E: 1},
		"text": "Frei beschriftbar. Farbe wählbar, nachts beleuchtet. Anklicken zum Ändern."})
	_add("sk", {"name": "Schild, klein", "kat": 9, "art": "kante", "an_wand": 1.2, "duenn": true, "g": Vector2i(2, 0), "h": 0.4, "werk": "", "bau": "schild", "schrift": 0.22, "kost": {E: 1}})
	_add("sh", {"name": "Hängeschild", "kat": 9, "art": "kante", "duenn": true, "haengt": true, "g": Vector2i(2, 0), "h": 0.75, "werk": "", "bau": "haengeschild", "schrift": 0.22, "kost": {E: 1}})
	_add("ve", {"name": "Dachlüfter", "kat": 9, "art": "platte", "aufsatz": true, "g": Vector2i(2, 2), "h": 0.5, "werk": "rahmen", "bau": "luefter", "kost": {E: 4, "iron_gear": 2}})
	_add("rg", {"name": "Lagerregal", "kat": 9, "art": "pfosten", "g": Vector2i(2, 1), "h": 1.6, "werk": "rahmen", "bau": "regal", "kost": {E: 2}})
	_add("ks", {"name": "Kistenstapel", "kat": 9, "art": "pfosten", "g": Vector2i(1, 1), "h": 0.9, "werk": "", "bau": "kisten", "kost": {"wood": 2}})

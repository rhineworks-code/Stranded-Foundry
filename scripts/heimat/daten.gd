extends RefCounted
## Spielmodus „Neue Heimat“: Gegenstände, Gebäude, Rezepte, Forschung, Ziele und die Schiffe von der Erde.
## data.gd mischt diese Listen ein, solange eine Welt in diesem Modus läuft (heimat_setzen).

const ITEMS := {
	"ration": {"name": "Nahrungsration", "color": Color(0.78, 0.52, 0.24)},
	"habitat": {"name": "Wohnmodul", "color": Color(0.82, 0.86, 0.90)},
	"supply_depot": {"name": "Versorgungsdepot", "color": Color(0.30, 0.62, 0.55)},
	"landing_site": {"name": "Landeplatz", "color": Color(0.92, 0.72, 0.22)},
	"greenhouse": {"name": "Gewächshaus", "color": Color(0.36, 0.72, 0.34)},
	"vegetable": {"name": "Gemüse", "color": Color(0.90, 0.44, 0.16)},
	"fiber": {"name": "Pflanzenfasern", "color": Color(0.86, 0.82, 0.66)},
	"herb": {"name": "Heilkräuter", "color": Color(0.42, 0.70, 0.44)},
	"glass": {"name": "Glas", "color": Color(0.62, 0.86, 0.92)},
	"clothes": {"name": "Kleidung", "color": Color(0.26, 0.46, 0.74)},
	"medicine": {"name": "Medizin", "color": Color(0.92, 0.30, 0.30)},
	"furniture": {"name": "Möbel", "color": Color(0.66, 0.44, 0.24)},
	"house": {"name": "Wohnhaus", "color": Color(0.80, 0.66, 0.48)},
	"bed": {"name": "Bett", "color": Color(0.44, 0.58, 0.78)},
	"table": {"name": "Tisch mit Stühlen", "color": Color(0.62, 0.42, 0.24)},
	"kitchen": {"name": "Küchenzeile", "color": Color(0.84, 0.86, 0.88)},
	"house_plant": {"name": "Zimmerpflanze", "color": Color(0.30, 0.60, 0.26)},
}

const BUILDINGS := {
	"habitat": {"size": Vector2i(3, 3), "power": 40.0, "hp": 700.0},
	"supply_depot": {"size": Vector2i(3, 3), "power": 60.0, "hp": 700.0},
	"landing_site": {"size": Vector2i(5, 5), "power": 120.0, "hp": 1500.0},
	"greenhouse": {"size": Vector2i(3, 3), "power": 90.0, "speed": 1.0},
	"house": {"size": Vector2i(4, 4), "power": 80.0, "hp": 1400.0},
	"bed": {"size": Vector2i(1, 1), "power": 0.0, "hp": 120.0},
	"table": {"size": Vector2i(1, 1), "power": 0.0, "hp": 120.0},
	"kitchen": {"size": Vector2i(1, 1), "power": 0.0, "hp": 200.0},
	"house_plant": {"size": Vector2i(1, 1), "power": 0.0, "hp": 60.0},
}

const RECIPES := {
	"ration": {"in": {"berry": 2, "leaves": 3}, "out": 2, "time": 2.0},
	"habitat": {"in": {"iron_plate": 60, "stone_brick": 40, "circuit": 10, "pipe": 12}, "out": 1, "time": 6.0},
	"supply_depot": {"in": {"iron_plate": 50, "stone_brick": 30, "circuit": 8, "pipe": 20}, "out": 1, "time": 6.0},
	"landing_site": {"in": {"steel_plate": 40, "stone_brick": 120, "circuit": 25, "copper_cable": 40}, "out": 1, "time": 10.0},
	"glass": {"in": {"stone": 3, "coal": 1}, "out": 2, "time": 2.5},
	"greenhouse": {"in": {"iron_plate": 30, "glass": 20, "pipe": 10, "circuit": 6}, "out": 1, "time": 6.0},
	# im Gewächshaus wächst eine Sorte zur Zeit
	"vegetable": {"machine": "greenhouse", "in": {}, "fin": {"water": 30}, "out": 2, "time": 12.0, "hand": false},
	"fiber": {"machine": "greenhouse", "in": {}, "fin": {"water": 25}, "out": 2, "time": 10.0, "hand": false},
	"herb": {"machine": "greenhouse", "in": {}, "fin": {"water": 25}, "out": 1, "time": 10.0, "hand": false},
	"timber": {"machine": "greenhouse", "name": "Schnellholz", "gibt": "wood", "icon": "wood", "in": {}, "fin": {"water": 40}, "out": 2, "time": 14.0, "hand": false},
	"veg_ration": {"name": "Nahrungsration aus Gemüse", "gibt": "ration", "icon": "ration", "in": {"vegetable": 2}, "out": 2, "time": 2.0},
	"clothes": {"in": {"fiber": 5, "iron_plate": 1}, "out": 1, "time": 4.0},
	"medicine": {"in": {"herb": 3, "glass": 1}, "out": 2, "time": 5.0},
	"furniture": {"in": {"wood": 4, "iron_plate": 2, "fiber": 2}, "out": 1, "time": 5.0},
	"house": {"in": {"stone_brick": 100, "steel_plate": 30, "glass": 30, "wood": 40, "circuit": 15}, "out": 1, "time": 10.0},
	"bed": {"in": {"wood": 4, "fiber": 4}, "out": 1, "time": 2.0},
	"table": {"in": {"wood": 6, "iron_plate": 2}, "out": 1, "time": 2.0},
	"kitchen": {"in": {"iron_plate": 10, "glass": 2, "circuit": 2, "pipe": 2}, "out": 1, "time": 3.0},
	"house_plant": {"in": {"wood": 1, "leaves": 8, "stone_brick": 1}, "out": 1, "time": 1.5},
}

const TECHS := {
	"settling": {"name": "Siedlungsbau", "tier": 1, "cost": 25, "time": 10.0, "packs": ["red_science"], "pre": ["automation"], "unlocks": ["habitat", "supply_depot", "ration"],
		"desc": "Wohnmodule mit je vier Betten und das Versorgungsdepot, aus dem alle Bewohner Wasser und Essen bekommen."},
	"landing_tech": {"name": "Landetechnik", "tier": 2, "cost": 40, "time": 12.0, "packs": ["red_science", "green_science"], "pre": ["settling", "steel_processing"], "unlocks": ["landing_site"],
		"desc": "Der Landeplatz mit Leitstrahl: Von hier aus rufst du die Schiffe von der Erde."},
	"greenhouse_tech": {"name": "Gewächshäuser", "tier": 2, "cost": 50, "time": 12.0, "packs": ["red_science", "green_science"], "pre": ["settling", "logistic_science"], "unlocks": ["glass", "greenhouse", "vegetable", "timber", "veg_ration"],
		"desc": "Gemüse und Schnellholz wachsen unter Glas, rund um die Uhr. Dazu Glas aus Stein und Rationen aus Gemüse."},
	"textiles": {"name": "Kleidung und Medizin", "tier": 2, "cost": 60, "time": 12.0, "packs": ["red_science", "green_science"], "pre": ["greenhouse_tech"], "unlocks": ["fiber", "clothes", "herb", "medicine"],
		"desc": "Zwei neue Sorten fürs Gewächshaus: Fasern für Kleidung und Heilkräuter für Medizin. Beides kommt ins Versorgungsdepot."},
	"homes": {"name": "Wohnungsbau", "tier": 2, "cost": 80, "time": 15.0, "packs": ["red_science", "green_science"], "pre": ["textiles", "steel_processing"], "unlocks": ["furniture", "house", "bed", "table", "kitchen", "house_plant"],
		"desc": "Wohnhäuser mit zehn Betten und alles, um eigene Häuser aus Hallenteilen einzurichten: Bett, Tisch, Küche und Pflanzen."},
}

const CATS := [["Siedlung", ["habitat", "house", "supply_depot", "landing_site", "greenhouse", "bed", "table", "kitchen", "house_plant"]],
	["Versorgung", ["ration", "veg_ration", "glass", "clothes", "medicine", "furniture"]]]

## Ziele nach den ersten acht, die beide Spielmodi gemeinsam haben (Führung „Erste Schritte“)
const GEMEINSAM := 8
const ZIELE := [
	{"item": "research_settling", "count": 1, "text": "Hier sollen Menschen leben: Erforsche den Siedlungsbau"},
	{"item": "h_betten", "count": 8, "text": "Baue zwei Wohnmodule. Sie brauchen Strom und bieten zusammen acht Betten"},
	{"item": "h_vorrat", "count": 24, "text": "Stelle ein Versorgungsdepot auf, schließ Strom und eine Wasserpumpe an und lagere 24 Nahrungsrationen ein"},
	{"item": "research_landing_tech", "count": 1, "text": "Erforsche die Landetechnik"},
	{"item": "landing_site", "count": 1, "text": "Fertige einen Landeplatz, stelle ihn auf und gib ihm Strom"},
	{"item": "h_ruf", "count": 1, "text": "Alles bereit? Klick den Landeplatz an und rufe das erste Schiff von der Erde"},
	{"item": "h_siedler", "count": 6, "text": "Empfange die ersten sechs Pioniere"},
	{"item": "research_greenhouse_tech", "count": 1, "text": "Beeren sammeln reicht nicht für alle: Erforsche Gewächshäuser"},
	{"item": "vegetable", "count": 40, "text": "Baue ein Gewächshaus, gib ihm Wasser und Strom und ernte 40 Gemüse"},
	{"item": "clothes", "count": 10, "text": "Erforsche Kleidung und Medizin, lass Fasern wachsen und nähe zehnmal Kleidung"},
	{"item": "h_beruf", "count": 1, "text": "Deine Leute packen mit an: Teile unter [F10] ihre Berufe ein"},
	{"item": "h_siedler", "count": 16, "text": "Mehr Betten, Kleidung und Vorrat ins Depot: Hol das zweite Schiff mit zehn Menschen"},
	{"item": "research_homes", "count": 1, "text": "Die Module werden eng. Erforsche den Wohnungsbau"},
	{"item": "h_zimmer", "count": 2, "text": "Baue ein eigenes Haus aus Hallenteilen [Y]: Boden, Wände, eine Tür, ein Dach und zwei Betten darin"},
	{"item": "h_siedler", "count": 30, "text": "Möbel und Medizin ins Depot, dann kommt das dritte Schiff: 30 Bewohner"},
]

## Schiffe von der Erde, eins nach dem anderen. n = Menschen an Bord
const SCHIFFE := [
	{"name": "Pionierfähre", "n": 6, "schrift": "PIONIER"},
	{"name": "Siedlerfähre", "n": 10, "schrift": "SIEDLER", "braucht": {"clothes": 10}},
	{"name": "Siedlerfähre", "n": 14, "schrift": "SIEDLER", "braucht": {"clothes": 10, "furniture": 14, "medicine": 10}},
]

## Betten fertiger Häuser und wie gemütlich sie sind (0 … 1). Einzelne Betten zählen nur in einem geschlossenen Haus (raum.gd)
const BETTEN := {"habitat": 4, "house": 10}
const GEMUETLICH := {"habitat": 0.55, "house": 0.85}
## Einrichtung: macht selbst gebaute Häuser gemütlicher
const EINRICHTUNG := ["table", "kitchen", "house_plant"]

## Was Bewohner verbrauchen: Ware -> je Kopf und Tag, ab so vielen Bewohnern, so viel passt in ein Depot, Name des Bedarfs, Gewicht für die Stimmung
const BEDARF := {
	"ration": {"je": 1.0, "ab": 1, "lager": 400, "name": "Essen", "gewicht": 0.26},
	"clothes": {"je": 0.2, "ab": 7, "lager": 100, "name": "Kleidung", "gewicht": 0.09},
	"medicine": {"je": 0.1, "ab": 17, "lager": 100, "name": "Medizin", "gewicht": 0.09},
	"furniture": {"je": 0.08, "ab": 17, "lager": 100, "name": "Möbel", "gewicht": 0.07},
}

## Berufe der Bewohner. je/max: Wirkung je Kopf und höchstens (nur wo es keine Wege gibt)
const BERUFE := {
	"bau": {"name": "Bauleute", "icon": "stone_brick", "text": "Bauen, was du mit Blaupausen oder vorgemerkten Teilen planst. Material holen sie aus Kisten und Containern."},
	"technik": {"name": "Technik", "icon": "iron_gear", "text": "Reparieren Schäden, starten vom Blitz getroffene Maschinen neu und füllen Kohle oder Holz nach."},
	"fahrt": {"name": "Fahrer", "icon": "truck", "text": "Bringen Rationen, Kleidung, Medizin und Möbel mit dem Lastkarren aus Kisten und Montagemaschinen ins Depot."},
	"garten": {"name": "Gärtner", "icon": "vegetable", "text": "Pflegen die Gewächshäuser: je Kopf 15 % schnellere Ernte, höchstens 90 %.", "je": 0.15, "max": 0.9},
	"forschung": {"name": "Forscher", "icon": "lab", "text": "Arbeiten in den Laboren: je Kopf 8 % schnellere Forschung, höchstens 80 %.", "je": 0.08, "max": 0.8},
	"arzt": {"name": "Ärzte", "icon": "medicine", "text": "Halten alle gesund: weniger Medizin, bessere Stimmung, und wer verletzt ist, wird in ihrer Nähe schnell wieder fit.", "je": 0.25, "max": 0.5},
}
## So verteilen sich Neue von selbst, bis du die Berufe zum ersten Mal selbst einteilst
const AUTO := ["bau", "technik", "fahrt", "garten", "forschung", "bau", "arzt", "garten", "fahrt", "technik", "", "forschung", "bau", "", ""]

## Was an 100 % fehlt: je ein Prozent. Kennung, Name, worum es geht
const WERTE := [
	["luft", "Luft", "Zu wenig Sauerstoff. Ohne Helm hält es hier niemand lange aus."],
	["wasser", "Wasser", "Seen und Flüsse sind voller Metalle. Trinkbar nur aus dem Depot."],
	["boden", "Boden", "Der Erde fehlt Stickstoff. Pflanzen von zu Hause gehen ein."],
	["wetter", "Wetter", "Sandstürme, Blitze und Meteoriten."],
	["leben", "Zusammenleben", "Die Tiere kennen uns noch nicht, und manche Nester sind gefährlich."],
]

const NAMEN_W := ["Mara", "Yuki", "Amina", "Lena", "Sofia", "Ines", "Priya", "Freya", "Noor", "Clara", "Zofia", "Malia", "Ronja", "Elif", "Tessa", "Chiara", "Nadia", "Hanna", "Awa", "Mei"]
const NAMEN_M := ["Jonas", "Kenji", "Omar", "Elias", "Mateo", "Lars", "Arjun", "Finn", "Tariq", "Paul", "Marek", "Koa", "Nils", "Emre", "Tobias", "Luca", "Dario", "Henrik", "Kofi", "Bo"]
const NACHNAMEN := ["Lindholm", "Tanaka", "Okafor", "Berger", "Silva", "Novak", "Sharma", "Haugen", "Farouk", "Keller", "Kowalski", "Kealoha", "Winter", "Yildiz", "Brandt", "Rossi", "Petrov", "Seidel", "Diallo", "Zhang", "Moreau", "Santos", "Vogel", "Eriksen"]

## Erste Worte nach der Landung
const ANKUNFT := [
	"Fester Boden. Ich hatte vergessen, wie sich das anfühlt.",
	"Du bist also der, der das alles gebaut hat? Respekt.",
	"Sechsundzwanzig Monate Dosenessen. Bitte sag, dass es hier Beeren gibt.",
	"Schau dir das Licht an. Und zwei Monde!",
	"Wo sollen die Kisten hin?",
	"Zu Hause sitzen gerade alle vor dem Bildschirm und sehen uns zu.",
]

## Was Bewohner sagen, wenn man sie anspricht: [Bedingung, Satz]. Bedingungen siehe heimat.gd, satz()
const SAETZE := [
	["hunger", "Das Depot ist leer. Ohne Essen halten wir das nicht lange durch."],
	["durst", "Aus dem Hahn kommt nichts mehr. Läuft die Wasserpumpe noch?"],
	["dunkel", "Bei uns im Modul ist der Strom weg. Kannst du mal nachsehen?"],
	["clothes", "Meine Jacke ist durch. Gibt es im Depot bald neue Kleidung?"],
	["medicine", "Drei Leute husten, und die Medizin ist alle."],
	["furniture", "Wir sitzen auf Kisten. Ein paar Möbel wären schön."],
	["eigen", "Ein richtiges Haus mit einer richtigen Tür. Danke!"],
	["eigen", "Ich habe das Bett am Fenster genommen."],
	["obdach", "Ich habe noch kein Bett. Heute Nacht schlafe ich wohl im Schiff."],
	["nacht", "Zwei Monde. Daran gewöhne ich mich nie."],
	["nacht", "Ich wollte nur kurz raus und die Sterne ansehen."],
	["regen", "Echter Regen! Auf dem Schiff habe ich zwei Jahre davon geträumt."],
	["", "Die Luft riecht nach nichts, sagt der Helm. Eines Tages nehme ich ihn ab."],
	["", "Meine Tochter fragt bei jedem Funkspruch, ob es hier Bäume gibt. Und wie es hier Bäume gibt!"],
	["", "Zu Hause hat keiner geglaubt, dass wir diesen Planeten übersehen haben."],
	["", "Fünf Prozent fehlen noch. Das klingt nach wenig, oder?"],
	["", "Deine Förderbänder sind besser als jeder Fahrplan."],
	["", "Heute Morgen saß ein Hüpfling vor der Tür. Er hat mich einfach nur angeschaut."],
	["", "Ich habe Tomatensamen dabei. Sag Bescheid, wenn der Boden so weit ist."],
	["", "Wenn das hier fertig ist, bekommt die Straße vor unserem Haus einen Namen."],
]

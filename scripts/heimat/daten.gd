extends RefCounted
## Spielmodus „Neue Heimat“: Gegenstände, Gebäude, Rezepte, Forschung, Ziele und die Schiffe von der Erde.
## data.gd mischt diese Listen ein, solange eine Welt in diesem Modus läuft (heimat_setzen).

const ITEMS := {
	"ration": {"name": "Nahrungsration", "color": Color(0.78, 0.52, 0.24)},
	"habitat": {"name": "Wohnmodul", "color": Color(0.82, 0.86, 0.90)},
	"supply_depot": {"name": "Versorgungsdepot", "color": Color(0.30, 0.62, 0.55)},
	"landing_site": {"name": "Landeplatz", "color": Color(0.92, 0.72, 0.22)},
}

const BUILDINGS := {
	"habitat": {"size": Vector2i(3, 3), "power": 40.0, "hp": 700.0},
	"supply_depot": {"size": Vector2i(3, 3), "power": 60.0, "hp": 700.0},
	"landing_site": {"size": Vector2i(5, 5), "power": 120.0, "hp": 1500.0},
}

const RECIPES := {
	"ration": {"in": {"berry": 2, "leaves": 3}, "out": 2, "time": 2.0},
	"habitat": {"in": {"iron_plate": 60, "stone_brick": 40, "circuit": 10, "pipe": 12}, "out": 1, "time": 6.0},
	"supply_depot": {"in": {"iron_plate": 50, "stone_brick": 30, "circuit": 8, "pipe": 20}, "out": 1, "time": 6.0},
	"landing_site": {"in": {"steel_plate": 40, "stone_brick": 120, "circuit": 25, "copper_cable": 40}, "out": 1, "time": 10.0},
}

const TECHS := {
	"settling": {"name": "Siedlungsbau", "tier": 1, "cost": 25, "time": 10.0, "packs": ["red_science"], "pre": ["automation"], "unlocks": ["habitat", "supply_depot", "ration"],
		"desc": "Wohnmodule mit je vier Betten und das Versorgungsdepot, aus dem alle Bewohner Wasser und Essen bekommen."},
	"landing_tech": {"name": "Landetechnik", "tier": 2, "cost": 40, "time": 12.0, "packs": ["red_science", "green_science"], "pre": ["settling", "steel_processing"], "unlocks": ["landing_site"],
		"desc": "Der Landeplatz mit Leitstrahl: Von hier aus rufst du die Schiffe von der Erde."},
}

const CATS := [["Siedlung", ["habitat", "supply_depot", "landing_site", "ration"]]]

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
	{"item": "h_siedler", "count": 16, "text": "Mehr Betten, mehr Vorrat: Hol das zweite Schiff mit zehn Menschen"},
	{"item": "h_siedler", "count": 30, "text": "Aus dem Lager wird ein Dorf: 30 Bewohner"},
]

## Schiffe von der Erde, eins nach dem anderen. n = Menschen an Bord
const SCHIFFE := [
	{"name": "Pionierfähre", "n": 6, "schrift": "PIONIER"},
	{"name": "Siedlerfähre", "n": 10, "schrift": "SIEDLER"},
	{"name": "Siedlerfähre", "n": 14, "schrift": "SIEDLER"},
]

const BETTEN := {"habitat": 4}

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

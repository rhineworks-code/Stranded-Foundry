extends RefCounted
## Logbuch der Besatzung: Jedes durchsuchte Wrackteil gibt den nächsten Eintrag frei. Wie viele schon gefunden sind,
## ergibt sich aus der Zahl der geöffneten Wrackteile, es muss nichts eigens gespeichert werden.

## [Wer, Wo/Wann, Überschrift, Text]
const EINTRAEGE := [
	["Kapitänin Adaeze Okoro", "Brücke, Bordzeit 03:12", "Der Gürtel",
		"Der Asteroidengürtel stand in keiner Karte. Schilde bei 14 Prozent. Ich schicke die Mannschaft in die Rettungskapsel. Unser Pilot bleibt am Steuer und lässt sich nicht umstimmen."],
	["Ingenieur Themba Mbeki", "Triebwerksraum", "Triebwerk zwei",
		"Triebwerk zwei ist weg, einfach abgerissen. Wer die AURORA wieder fliegen will, braucht Stahl, sehr viel Stahl, und Hüllenplatten. Aber das Schiff ist stur. Es hält mehr aus, als im Handbuch steht."],
	["Biologin Freja Lindqvist", "Messboje 2", "Nester",
		"Da unten lebt etwas. Viel davon. Die Nester reagieren auf Abgase: Je mehr verbrannt wird, desto unruhiger werden sie. Wer dort baut, sollte früh an Mauern denken."],
	["Navigator Jun Sato", "Kartentisch", "Öl und Uran",
		"Unter dem Boden liegt Öl, weiter draußen, wo es trockener wird. Uran gibt es auch, dafür muss man noch viel weiter laufen. Ich habe beides eingezeichnet. Hoffentlich übersteht die Karte den Aufprall."],
	["Ingenieur Themba Mbeki", "Zettel im Werkzeugkasten", "Reihenfolge",
		"An alle, die mein Werkzeug finden: Ein Förderband ist schneller als zehn müde Leute. Erst die Bänder, dann der Kaffee."],
	["Wetterboje 7", "automatischer Eintrag", "Gewitterfront",
		"Blitzdichte zehnmal so hoch wie auf der Erde. Empfehlung: Blitzableiter an jede wichtige Anlage. Handschriftlicher Zusatz, Mbeki: Das gilt auch für die Kaffeemaschine."],
	["Biologin Freja Lindqvist", "Messboje 4", "Neugierig",
		"Nicht alles da unten will uns fressen. Ein Tier läuft der Boje seit einer Stunde hinterher, wie ein Hund einem Fahrrad. Mit etwas Futter und viel Geduld käme man ihm bestimmt näher."],
	["Navigator Jun Sato", "Kartentisch", "Violettes Licht",
		"Weit draußen leuchten violette Kristalle, ganz ohne Strom. Unser Bordcomputer benutzt dieselbe Sorte als Speicher. Zufall? Ich bin Navigator, ich glaube nicht an Zufälle."],
	["Kapitänin Adaeze Okoro", "Privates Logbuch", "MORGENROT",
		"Mbeki zeichnet seit Wochen an einer Raumstation. Fünf Module, er nennt sie MORGENROT, weil man von dort oben alle neunzig Minuten einen Sonnenaufgang sieht. Ich habe gesagt, träumen kann er nach Feierabend. Dann habe ich mir den Plan kopiert."],
	["Ingenieur Themba Mbeki", "Reaktorhandbuch, Seite 1", "Kühlung zuerst",
		"Erst das Wasser, dann die Brennstäbe. Nie umgekehrt. Ich schreibe das auf, weil ich es einmal umgekehrt gemacht habe."],
	["Biologin Freja Lindqvist", "Messboje 4, letztes Bild", "Ein Fuß",
		"Boje 4 antwortet nicht mehr. Auf dem letzten Bild ist ein Fuß zu sehen. Nur ein Fuß. Er füllt das ganze Bild."],
	["Navigator Jun Sato", "Funkspeicher, Tag 2", "Ein Lebenszeichen",
		"Alle vier wohlauf, die Kapsel hält. AURA hat uns ein Signal geschickt: ein Lebenszeichen auf der Oberfläche. Wir haben gejubelt, bis der Sauerstoffalarm anging. Dann haben wir leiser gejubelt."],
	["Kapitänin Adaeze Okoro", "Funkspeicher, Tag 5", "Die Wette",
		"Ein Frachter hat uns aufgenommen. Ein Rettungsflug zu dir würde elf Jahre dauern. Ich lasse ihn trotzdem vorbereiten. Mbeki wettet, dass du schneller bist."],
	["Die ganze Besatzung", "Funkspeicher, letzter Eintrag", "Bis bald",
		"Wenn du das hörst, hast du jedes Stück gefunden, das wir verloren haben. Bring die AURORA nach Hause. Und wenn da unten etwas steht, das bleiben soll, dann lass es stehen. Wir kommen dich besuchen. Der Kaffee geht auf Mbeki."],
]


static func gefunden(w) -> int:
	return mini(w.hz.wrecks_opened.size(), EINTRAEGE.size())

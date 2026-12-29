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
	"fertilizer": {"name": "Dünger", "color": Color(0.46, 0.34, 0.22)},
	"grain": {"name": "Getreide", "color": Color(0.90, 0.74, 0.32)},
	"air_filter": {"name": "Filterpatrone", "color": Color(0.70, 0.76, 0.80)},
	"field": {"name": "Acker", "color": Color(0.62, 0.52, 0.24)},
	"nursery": {"name": "Baumschule", "color": Color(0.26, 0.56, 0.28)},
	"water_works": {"name": "Klärwerk", "color": Color(0.26, 0.58, 0.82)},
	"air_works": {"name": "Luftwerk", "color": Color(0.60, 0.84, 0.92)},
	"weather_tower": {"name": "Wetterturm", "color": Color(0.52, 0.56, 0.86)},
	"feeder": {"name": "Futterstelle", "color": Color(0.70, 0.52, 0.30)},
	"road": {"name": "Straße", "color": Color(0.26, 0.27, 0.29)},
	"car": {"name": "Auto", "color": Color(0.80, 0.30, 0.22)},
	"bus": {"name": "Bus", "color": Color(0.92, 0.70, 0.18)},
	"car_park": {"name": "Parkplatz", "color": Color(0.30, 0.46, 0.72)},
	"bus_stop": {"name": "Haltestelle", "color": Color(0.88, 0.78, 0.24)},
	"bus_depot": {"name": "Busdepot", "color": Color(0.72, 0.62, 0.30)},
	"park": {"name": "Stadtpark", "color": Color(0.32, 0.66, 0.30)},
	"cafe": {"name": "Café", "color": Color(0.72, 0.40, 0.26)},
	"market": {"name": "Marktplatz", "color": Color(0.84, 0.52, 0.26)},
	"freight_yard": {"name": "Frachthof", "color": Color(0.86, 0.46, 0.16)},
	"apartment": {"name": "Wohnturm", "color": Color(0.70, 0.74, 0.78)},
	"monument": {"name": "Denkmal der Pioniere", "color": Color(0.74, 0.60, 0.34)},
	"ferris_wheel": {"name": "Riesenrad", "color": Color(0.88, 0.34, 0.40)},
	"ark": {"name": "Arche", "color": Color(0.90, 0.92, 0.94)},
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
	"field": {"size": Vector2i(5, 5), "power": 15.0, "speed": 1.0, "hp": 300.0},
	"nursery": {"size": Vector2i(3, 3), "power": 60.0, "hp": 400.0},
	"water_works": {"size": Vector2i(3, 3), "power": 180.0, "hp": 700.0},
	"air_works": {"size": Vector2i(3, 3), "power": 320.0, "hp": 700.0},
	"weather_tower": {"size": Vector2i(3, 3), "power": 400.0, "hp": 900.0},
	"feeder": {"size": Vector2i(3, 3), "power": 0.0, "hp": 200.0},
	"road": {"size": Vector2i(3, 3), "power": 0.0, "hp": 300.0},
	"car": {"size": Vector2i(2, 2), "power": 0.0, "hp": 300.0},
	"car_park": {"size": Vector2i(5, 5), "power": 40.0, "hp": 400.0},
	"bus_stop": {"size": Vector2i(1, 3), "power": 5.0, "hp": 200.0},
	"bus_depot": {"size": Vector2i(5, 5), "power": 80.0, "hp": 700.0},
	"park": {"size": Vector2i(5, 5), "power": 0.0, "hp": 300.0},
	"cafe": {"size": Vector2i(4, 4), "power": 60.0, "hp": 700.0},
	"market": {"size": Vector2i(5, 5), "power": 0.0, "hp": 300.0},
	"freight_yard": {"size": Vector2i(7, 7), "power": 150.0, "hp": 900.0},
	"apartment": {"size": Vector2i(7, 7), "power": 220.0, "hp": 3000.0},
	"monument": {"size": Vector2i(3, 3), "power": 0.0, "hp": 600.0},
	"ferris_wheel": {"size": Vector2i(5, 9), "power": 90.0, "hp": 900.0},
	"ark": {"size": Vector2i(29, 13), "power": 0.0},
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
	# den Planeten verändern
	"fertilizer": {"in": {"leaves": 3, "stone": 1}, "out": 2, "time": 2.0},
	"mulch_fertilizer": {"name": "Dünger aus Grünhäcksel", "gibt": "fertilizer", "icon": "fertilizer", "in": {"mulch": 2, "stone": 1}, "out": 4, "time": 2.0},
	"grain": {"machine": "field", "in": {"fertilizer": 1}, "fin": {"water": 40}, "out": 6, "time": 30.0, "hand": false},
	"grain_ration": {"name": "Nahrungsration aus Getreide", "gibt": "ration", "icon": "ration", "in": {"grain": 3}, "out": 4, "time": 2.0},
	"air_filter": {"in": {"coal": 2, "fiber": 2, "iron_plate": 1}, "out": 2, "time": 3.0},
	"road": {"in": {"stone": 4, "coal": 1}, "out": 2, "time": 1.5},
	"car": {"in": {"engine_unit": 4, "steel_plate": 10, "glass": 6, "circuit": 6}, "out": 1, "time": 8.0},
	"bus": {"in": {"engine_unit": 8, "steel_plate": 30, "glass": 16, "circuit": 14}, "out": 1, "time": 14.0},
	"car_park": {"in": {"road": 4, "iron_plate": 20, "circuit": 6}, "out": 1, "time": 5.0},
	"bus_stop": {"in": {"steel_plate": 6, "glass": 6, "circuit": 2}, "out": 1, "time": 3.0},
	"bus_depot": {"in": {"road": 6, "steel_plate": 40, "glass": 10, "circuit": 15}, "out": 1, "time": 10.0},
	"park": {"in": {"stone_brick": 30, "wood": 20, "fertilizer": 10, "pipe": 6}, "out": 1, "time": 6.0},
	"cafe": {"in": {"stone_brick": 40, "wood": 40, "glass": 20, "circuit": 10, "table": 3}, "out": 1, "time": 10.0},
	"market": {"in": {"wood": 40, "stone_brick": 20, "fiber": 20}, "out": 1, "time": 6.0},
	"freight_yard": {"in": {"steel_plate": 60, "stone_brick": 100, "advanced_circuit": 10, "copper_cable": 60}, "out": 1, "time": 12.0},
	"apartment": {"in": {"steel_plate": 120, "stone_brick": 200, "glass": 100, "circuit": 50, "furniture": 20}, "out": 1, "time": 20.0},
	"field": {"in": {"stone_brick": 12, "pipe": 12, "iron_gear": 6, "circuit": 2}, "out": 1, "time": 4.0},
	"nursery": {"in": {"iron_plate": 20, "glass": 12, "pipe": 8, "circuit": 5}, "out": 1, "time": 6.0},
	"feeder": {"in": {"wood": 20, "iron_plate": 6}, "out": 1, "time": 3.0},
	"water_works": {"in": {"steel_plate": 20, "stone_brick": 30, "pipe": 20, "circuit": 12}, "out": 1, "time": 8.0},
	"air_works": {"in": {"steel_plate": 40, "copper_plate": 40, "pipe": 20, "advanced_circuit": 10}, "out": 1, "time": 10.0},
	"weather_tower": {"in": {"steel_plate": 60, "copper_cable": 80, "advanced_circuit": 20, "battery": 10}, "out": 1, "time": 12.0},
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
	"soil_tech": {"name": "Ackerbau", "tier": 2, "cost": 70, "time": 14.0, "packs": ["red_science", "green_science"], "pre": ["greenhouse_tech"], "unlocks": ["fertilizer", "mulch_fertilizer", "field", "grain", "grain_ration", "nursery"],
		"desc": "Dünger, Äcker und eine Baumschule, die rundherum Bäume pflanzt. Der Boden wird besser, und das Land wird von der Siedlung aus grün."},
	"wildlife_tech": {"name": "Artenkunde", "tier": 2, "cost": 60, "time": 14.0, "packs": ["red_science", "green_science"], "pre": ["greenhouse_tech"], "unlocks": ["feeder"],
		"desc": "Futterstellen locken die Tiere an. Je besser sie uns kennen, desto ruhiger werden auch die Nester."},
	"leisure_tech": {"name": "Stadtleben", "tier": 2, "cost": 90, "time": 15.0, "packs": ["red_science", "green_science"], "pre": ["homes", "soil_tech"], "unlocks": ["park", "cafe", "market"],
		"desc": "Stadtpark, Café und Marktplatz: Ab 25 Bewohnern wollen die Leute nach Feierabend irgendwohin."},
	"road_tech": {"name": "Straßenbau", "tier": 2, "cost": 90, "time": 15.0, "packs": ["red_science", "green_science"], "pre": ["homes", "vehicles"], "unlocks": ["road", "car", "car_park"],
		"desc": "Straßen mit Gehweg und Laternen, Autos zum Selberfahren und Parkplätze, von denen aus die Bewohner losfahren."},
	"transit_tech": {"name": "Nahverkehr", "tier": 3, "cost": 100, "time": 18.0, "packs": ["red_science", "green_science", "blue_science"], "pre": ["road_tech"], "unlocks": ["bus", "bus_stop", "bus_depot"],
		"desc": "Busse fahren alle Haltestellen eines Straßennetzes der Reihe nach ab."},
	"water_tech": {"name": "Wasseraufbereitung", "tier": 3, "cost": 80, "time": 16.0, "packs": ["red_science", "green_science", "blue_science"], "pre": ["textiles", "soil_tech"], "unlocks": ["air_filter", "water_works"],
		"desc": "Filterpatronen aus Kohle und Fasern und das Klärwerk am Ufer: Seen und Flüsse werden klar und irgendwann trinkbar."},
	"air_tech": {"name": "Luftaufbereitung", "tier": 3, "cost": 120, "time": 18.0, "packs": ["red_science", "green_science", "blue_science"], "pre": ["water_tech"], "unlocks": ["air_works"],
		"desc": "Das Luftwerk spaltet Wasser und reichert die Luft mit Sauerstoff an. Ab 50 % kommen alle ohne Helm aus."},
	"trade_tech": {"name": "Außenhandel", "tier": 3, "cost": 90, "time": 16.0, "packs": ["red_science", "green_science", "blue_science"], "pre": ["homes", "landing_tech"], "unlocks": ["freight_yard"],
		"desc": "Der Frachthof mit eigener Kapsel: Du erfüllst Aufträge der Erde und bestellst dafür, was es hier nicht gibt."},
	"tower_tech": {"name": "Hochbau", "tier": 3, "cost": 110, "time": 18.0, "packs": ["red_science", "green_science", "blue_science"], "pre": ["leisure_tech", "trade_tech"], "unlocks": ["apartment"],
		"desc": "Wohntürme mit dreißig Betten. Ohne sie wird es eng, wenn die großen Schiffe kommen."},
	"ark_tech": {"name": "Ruf an die Arche", "tier": 3, "cost": 250, "time": 25.0, "packs": ["red_science", "green_science", "blue_science"], "pre": ["weather_tech", "tower_tech"], "unlocks": [],
		"desc": "Ein Signal, stark genug für das größte Schiff, das Menschen je gebaut haben. Es landet nur auf einem Planeten, der zu 100 % bewohnbar ist."},
	"weather_tech": {"name": "Wettersteuerung", "tier": 3, "cost": 150, "time": 20.0, "packs": ["red_science", "green_science", "blue_science"], "pre": ["air_tech", "weather_protection"], "unlocks": ["weather_tower"],
		"desc": "Wettertürme beruhigen die Atmosphäre: erst weniger Sandstürme und Gewitter, am Ende auch keine Meteoriten mehr."},
}

const CATS := [["Siedlung", ["habitat", "house", "apartment", "supply_depot", "landing_site", "freight_yard", "greenhouse", "bed", "table", "kitchen", "house_plant"]],
	["Versorgung", ["ration", "veg_ration", "grain_ration", "glass", "clothes", "medicine", "furniture"]],
	["Stadt", ["road", "car", "car_park", "bus", "bus_stop", "bus_depot", "park", "cafe", "market", "monument", "ferris_wheel"]],
	["Planet", ["field", "nursery", "feeder", "water_works", "air_works", "weather_tower", "fertilizer", "mulch_fertilizer", "air_filter"]]]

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
	{"item": "research_soil_tech", "count": 1, "text": "Jetzt ist der Planet dran. Erforsche den Ackerbau"},
	{"item": "h_boden", "count": 25, "text": "Baue Äcker und eine Baumschule, versorge sie mit Dünger und Wasser und bring den Boden auf 25 %"},
	{"item": "h_leben", "count": 20, "text": "Stelle eine Futterstelle auf und fülle sie mit Gemüse, bis das Zusammenleben 20 % erreicht"},
	{"item": "h_freizeit", "count": 20, "text": "Aus dem Dorf soll eine Stadt werden: Erforsche das Stadtleben und schaffe 20 Freizeitplätze (Park, Café, Markt)"},
	{"item": "h_strasse", "count": 12, "text": "Erforsche den Straßenbau und schließ zwölf Gebäude an ein Straßennetz an"},
	{"item": "h_auto", "count": 3, "text": "Stelle einen Parkplatz an die Straße und drei Autos darauf. Die Bewohner fahren damit los"},
	{"item": "h_wasser", "count": 25, "text": "Baue ein Klärwerk ans Ufer, gib ihm Filterpatronen und bring das Wasser auf 25 %"},
	{"item": "h_luft", "count": 50, "text": "Luftwerke brauchen Strom, Wasser und Filterpatronen. Bei 50 % Luft nehmen alle die Helme ab"},
	{"item": "h_bus", "count": 1, "text": "Erforsche den Nahverkehr: zwei Haltestellen, ein Busdepot und ein Bus darin"},
	{"item": "h_handel", "count": 1, "text": "Erforsche den Außenhandel, baue einen Frachthof und erfülle den ersten Auftrag der Erde"},
	{"item": "h_wetter", "count": 30, "text": "Errichte Wettertürme und bring das Wetter auf 30 %"},
	{"item": "h_siedler", "count": 50, "text": "Zeit für die großen Schiffe: Hol die erste Großraumfähre. Wohntürme bieten je dreißig Betten"},
	{"item": "h_fest", "count": 1, "text": "Feiert zusammen: Unter [F10] kannst du jederzeit ein Stadtfest ansetzen"},
	{"item": "h_prozent", "count": 98, "text": "Mach weiter, bis der Planet zu 98 % bewohnbar ist"},
	{"item": "h_siedler", "count": 80, "text": "Die zweite Großraumfähre wartet: 80 Bewohner"},
	{"item": "h_prozent", "count": 100, "text": "Die letzten zwei Prozent: Bring Luft, Wasser, Boden, Wetter und Zusammenleben auf 100 %"},
	{"item": "h_arche", "count": 1, "text": "Erforsche den Ruf an die Arche und hol das letzte große Schiff herunter"},
	{"item": "h_name", "count": 1, "text": "Dieser Planet braucht einen Namen. Gib ihm einen"},
]

## Schiffe von der Erde, eins nach dem anderen. n = Menschen an Bord
const SCHIFFE := [
	{"name": "Pionierfähre", "n": 6, "schrift": "PIONIER"},
	{"name": "Siedlerfähre", "n": 10, "schrift": "SIEDLER", "braucht": {"clothes": 10}},
	{"name": "Siedlerfähre", "n": 14, "schrift": "SIEDLER", "braucht": {"clothes": 10, "furniture": 14, "medicine": 10}},
	{"name": "Großraumfähre", "n": 20, "schrift": "HORIZONT", "gross": true, "braucht": {"clothes": 20, "furniture": 30, "medicine": 20}, "prozent": 96, "freizeit": 0.3},
	{"name": "Großraumfähre", "n": 30, "schrift": "ZUVERSICHT", "gross": true, "braucht": {"clothes": 30, "furniture": 40, "medicine": 30}, "prozent": 98, "freizeit": 0.4, "mobil": 0.3},
	{"name": "Arche", "n": 60, "arche": true, "braucht": {"clothes": 40, "furniture": 40, "medicine": 40}, "prozent": 100, "tech": "ark_tech"},
]
## Danach kommen weiter Großraumfähren, bis so viele Menschen hier leben
const VIELE := 200
const WEITERE := {"name": "Großraumfähre", "n": 20, "schrift": "HORIZONT", "gross": true, "braucht": {"clothes": 20, "furniture": 30, "medicine": 20}, "freizeit": 0.3}

## Betten fertiger Häuser und wie gemütlich sie sind (0 … 1). Einzelne Betten zählen nur in einem geschlossenen Haus (raum.gd)
const BETTEN := {"habitat": 4, "house": 10, "apartment": 30, "ark": 60}
const GEMUETLICH := {"habitat": 0.55, "house": 0.85, "apartment": 0.80, "ark": 0.75}
## Einrichtung: macht selbst gebaute Häuser gemütlicher
const EINRICHTUNG := ["table", "kitchen", "house_plant"]

## Was Bewohner verbrauchen: Ware -> je Kopf und Tag, ab so vielen Bewohnern, so viel passt in ein Depot, Name des Bedarfs, Gewicht für die Stimmung
const BEDARF := {
	"ration": {"je": 1.0, "ab": 1, "lager": 400, "name": "Essen", "gewicht": 0.26},
	"clothes": {"je": 0.2, "ab": 7, "lager": 100, "name": "Kleidung", "gewicht": 0.09},
	"medicine": {"je": 0.1, "ab": 17, "lager": 100, "name": "Medizin", "gewicht": 0.09},
	"furniture": {"je": 0.08, "ab": 17, "lager": 100, "name": "Möbel", "gewicht": 0.07},
}

## Ab so vielen Bewohnern gehören Mobilität und Freizeit zur Stimmung, mit diesem Gewicht (kommt zu den 1.0 oben dazu)
const STADT_AB := 25
const STADT := {"mobil": 0.10, "freizeit": 0.12}
## So viele Leute versorgt ein Auto auf dem Parkplatz und ein Bus im Depot
const JE_AUTO := 3
const JE_BUS := 14

## Berufe der Bewohner. je/max: Wirkung je Kopf und höchstens (nur wo es keine Wege gibt)
const BERUFE := {
	"bau": {"name": "Bauleute", "icon": "stone_brick", "text": "Bauen, was du mit Blaupausen oder vorgemerkten Teilen planst. Material holen sie aus Kisten und Containern."},
	"technik": {"name": "Technik", "icon": "iron_gear", "text": "Reparieren Schäden, starten vom Blitz getroffene Maschinen neu und füllen Kohle oder Holz nach."},
	"fahrt": {"name": "Fahrer", "icon": "truck", "text": "Bringen Rationen, Kleidung, Medizin und Möbel mit dem Lastkarren aus Kisten und Montagemaschinen ins Depot."},
	"garten": {"name": "Gärtner", "icon": "vegetable", "text": "Pflegen die Gewächshäuser: je Kopf 15 % schnellere Ernte, höchstens 90 %.", "je": 0.15, "max": 0.9},
	"forschung": {"name": "Forscher", "icon": "lab", "text": "Arbeiten in den Laboren: je Kopf 8 % schnellere Forschung, höchstens 80 %.", "je": 0.08, "max": 0.8},
	"umwelt": {"name": "Umweltpflege", "icon": "nursery", "text": "Kümmern sich um Luft, Wasser, Boden und Tiere: je Kopf 6 % schnellerer Fortschritt, höchstens 90 %.", "je": 0.06, "max": 0.9},
	"arzt": {"name": "Ärzte", "icon": "medicine", "text": "Halten alle gesund: weniger Medizin, bessere Stimmung, und wer verletzt ist, wird in ihrer Nähe schnell wieder fit.", "je": 0.25, "max": 0.5},
}
## So verteilen sich Neue von selbst, bis du die Berufe zum ersten Mal selbst einteilst
const AUTO := ["bau", "technik", "fahrt", "garten", "forschung", "bau", "arzt", "garten", "fahrt", "technik", "umwelt", "forschung", "bau", "umwelt", ""]

## Was an 100 % fehlt: je ein Prozent. Kennung, Name, Lage bei 0 / 25 / 50 / 100 %, was hilft
const WERTE := [
	["luft", "Luft", ["Zu wenig Sauerstoff. Ohne Helm hält es hier niemand lange aus.", "Die Luft wird dichter. Noch braucht jeder seinen Helm.", "Alle atmen ohne Helm.", "Luft wie an einem Morgen im Gebirge."], "Luftwerke, Baumschulen"],
	["wasser", "Wasser", ["Seen und Flüsse sind voller Metalle. Trinkbar nur aus dem Depot.", "Das Wasser wird klarer.", "Alle trinken auch aus den Seen und brauchen nur noch halb so viel aus dem Depot.", "Glasklar. Trinkwasser gibt es überall."], "Klärwerke am Ufer"],
	["boden", "Boden", ["Der Erde fehlt Stickstoff. Pflanzen von zu Hause gehen ein.", "Rund um die Siedlung wird es grün.", "Gewächshäuser und Äcker tragen mehr.", "Fruchtbares Land, so weit man sieht."], "Äcker, Baumschulen"],
	["wetter", "Wetter", ["Sandstürme, Blitze und Meteoriten.", "Die Stürme werden seltener.", "Sandstürme gibt es kaum noch.", "Regen, Sonne, Wind. Mehr nicht."], "Wettertürme"],
	["leben", "Zusammenleben", ["Die Tiere kennen uns noch nicht, und manche Nester sind gefährlich.", "Die ersten Tiere kommen von selbst näher.", "Die Nester bleiben meist ruhig.", "Mensch und Tier teilen sich das Land."], "Futterstellen"],
]
## Fortschritt je Sekunde Betrieb (umwelt.gd); 1.0 = der ganze Wert. Ein Spieltag hat 480 Sekunden
const TEMPO := {"air_works": 1.0 / 9600.0, "water_works": 1.0 / 7200.0, "weather_tower": 1.0 / 7200.0, "feeder": 1.0 / 7200.0}
## je Ernte auf dem Acker und je gepflanztem Baum
const ERNTE_BODEN := 0.002
const BAUM := {"boden": 0.004, "luft": 0.0015}
const WACHSEN := 200.0             # Sekunden vom Setzling zum Baum
const HELM_AB := 0.5               # ab so viel Luft gehen alle ohne Helm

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
	["helm_auf", "Die Luft riecht nach nichts, sagt der Helm. Eines Tages nehme ich ihn ab."],
	["helm_ab", "Weißt du, wie es hier riecht? Nach nassem Gras und ein bisschen nach Zimt."],
	["helm_ab", "Der Helm hängt jetzt über dem Bett. Als Blumentopf."],
	["klar", "Ich war schwimmen. Im See! Vor ein paar Wochen war der noch rostrot."],
	["gruen", "Da drüben war nur Staub, als wir gelandet sind. Und jetzt schau dir das an."],
	["baum", "Den Baum dort habe ich wachsen sehen. Vom Stock bis zum Schatten."],
	["tiere", "An der Futterstelle steht jeden Abend derselbe Stelzer. Ich nenne ihn Herbert."],
	["feierabend", "Feierabend! Kommst du mit ins Café?"],
	["feierabend", "Heute lasse ich die Arbeit Arbeit sein."],
	["fahrt", "Der Bus war pünktlich. Auf der Erde hätte mir das keiner geglaubt."],
	["fahrt", "Rechts vor links gilt hier noch nicht. Bisher geht es gut."],
	["laufen", "Ich laufe morgens eine halbe Stunde zur Arbeit. Ein Bus wäre was."],
	["langweilig", "Nach der Arbeit sitzen wir herum. Ein Park oder ein Café würde uns guttun."],
	["fest", "Hast du das Feuerwerk gesehen? Das hatten wir selbst gemischt. Frag nicht, woraus."],
	["fest", "Tanzt du auch, oder baust du nur?"],
	["krank", "Mir geht es nicht gut. Der Arzt sagt, ich soll im Bett bleiben."],
	["vermisst", "Hast du etwas von den Suchtrupps gehört? So lange war noch keiner weg."],
	["duerre", "Seit Tagen kein Tropfen. Der Boden hat Risse, da passt meine Hand rein."],
	["handel", "Heute kam Post von der Erde. Echtes Papier!"],
	["handel", "Die Kapsel vom Frachthof weckt mich jeden Morgen. Aber sie bringt Kaffee, also sei es ihr verziehen."],
	["kinder", "Im Haus nebenan schreit ein Baby. Das schönste Geräusch seit der Landung."],
	["rad", "Vom Riesenrad aus sieht man bis zu den Bergen. Und dein ganzes Kabelgewirr."],
	["arche", "Ich bin auf der Arche geboren. Das hier ist mein erster Boden unter den Füßen."],
	["name", "Ein eigener Name für den Planeten. Jetzt klingt es nach Zuhause."],
	["", "Meine Tochter fragt bei jedem Funkspruch, ob es hier Bäume gibt. Und wie es hier Bäume gibt!"],
	["", "Zu Hause hat keiner geglaubt, dass wir diesen Planeten übersehen haben."],
	["", "Fünf Prozent fehlen noch. Das klingt nach wenig, oder?"],
	["", "Deine Förderbänder sind besser als jeder Fahrplan."],
	["", "Heute Morgen saß ein Hüpfling vor der Tür. Er hat mich einfach nur angeschaut."],
	["karg", "Ich habe Tomatensamen dabei. Sag Bescheid, wenn der Boden so weit ist."],
	["fahrt", "Wenn das hier fertig ist, bekommt die Straße vor unserem Haus einen Namen."],
]

# ---------------------------------------------------------------- Handel mit der Erde (handel.gd)
## Aufträge: Absender, Bitte, Ware -> [mindestens, höchstens], ab so vielen erfüllten Aufträgen
const AUFTRAEGE := [
	["Exobotanisches Institut", "Wir möchten eure Heilkräuter untersuchen, bevor wir sie anbauen.", {"herb": [20, 40]}, 0],
	["Orbitalwerft Nordring", "Uns gehen die Bleche aus. Schickt, was ihr entbehren könnt.", {"iron_plate": [150, 300], "copper_plate": [80, 160]}, 0],
	["Schule am Hafen", "Die dritte Klasse wünscht sich Gemüse von einem anderen Planeten.", {"vegetable": [40, 80]}, 0],
	["Haus der Raumfahrt", "Wir richten einen Raum über eure Siedlung ein und brauchen Kleidung, die dort getragen wird.", {"clothes": [10, 20], "glass": [20, 40]}, 0],
	["Werkstatt Lindqvist", "Eure Zahnräder laufen ruhiger als unsere. Bitte mehr davon.", {"iron_gear": [60, 120], "steel_plate": [20, 40]}, 0],
	["Orbitalwerft Nordring", "Für das nächste Schiff fehlen Rahmen und Steuerungen.", {"steel_plate": [60, 120], "circuit": [60, 120]}, 2],
	["Klinikverbund Rhein", "Eure Medizin schlägt bei uns besser an als gedacht.", {"medicine": [20, 40]}, 2],
	["Bäckerei Ostwind", "Brot aus Getreide, das unter zwei Monden gewachsen ist! Wir nehmen jeden Sack.", {"grain": [80, 160]}, 2],
	["Möbelhaus Halm", "Schnellholz von euch ist hier der letzte Schrei.", {"furniture": [12, 24], "wood": [40, 80]}, 2],
	["Observatorium Südgrat", "Für das neue Teleskop brauchen wir Glas ohne jede Blase und gute Schaltkreise.", {"glass": [80, 160], "advanced_circuit": [10, 25]}, 4],
	["Universität der Meere", "Wir vergleichen Forschungsergebnisse. Schickt uns eure Pakete.", {"red_science": [40, 80], "green_science": [30, 60]}, 4],
	["Orbitalwerft Nordring", "Vier Triebwerke, vier Ausfälle. Habt ihr Motoren übrig?", {"engine_unit": [15, 30], "steel_plate": [60, 100]}, 5],
	["Netzbetrieb Terra", "Eure Akkus halten doppelt so lange wie unsere.", {"battery": [30, 60], "copper_cable": [100, 200]}, 5],
	["Institut für Kristallkunde", "Nur ein paar Xeno-Kristalle. Wir versprechen, vorsichtig zu sein.", {"xeno_crystal": [4, 10]}, 6],
	["Universität der Meere", "Ein Semester Raumfahrtkunde, mit euren Daten.", {"blue_science": [30, 60], "advanced_circuit": [20, 40]}, 7],
]
## Wert je Stück in Credits
const WARENWERT := {"herb": 6.0, "iron_plate": 0.8, "copper_plate": 0.8, "vegetable": 2.5, "clothes": 13.0, "glass": 1.6, "iron_gear": 1.8, "steel_plate": 4.5, "circuit": 3.6, "medicine": 10.0, "grain": 2.0,
	"furniture": 16.0, "wood": 1.2, "advanced_circuit": 16.0, "red_science": 4.0, "green_science": 7.0, "engine_unit": 12.0, "battery": 12.0, "copper_cable": 0.5, "xeno_crystal": 70.0, "blue_science": 26.0}
## Bestellliste: Ware ("" = wirkt sofort), Menge, Preis, Text, ab so vielen erfüllten Aufträgen, Kennung der Wirkung
const KATALOG := [
	["medicine", 20, 160, "", 0, ""],
	["clothes", 20, 200, "", 0, ""],
	["furniture", 20, 260, "", 0, ""],
	["steel_plate", 100, 320, "", 0, ""],
	["circuit", 100, 300, "", 0, ""],
	["advanced_circuit", 40, 460, "", 1, ""],
	["", 1, 180, "Kaffee, Schokolade und Briefe von zu Hause. Alle sind drei Tage lang besser gelaunt.", 0, "genuss"],
	["", 1, 260, "Samen von Wildblumen und Klee. Der Boden wird um 4 Punkte besser.", 1, "saat"],
	["speed_module_2", 2, 420, "", 2, ""],
	["productivity_module_2", 2, 480, "", 2, ""],
	["monument", 1, 500, "Sechs Gestalten aus Bronze, für die ersten sechs. Macht alle ein wenig stolz.", 2, ""],
	["ferris_wheel", 1, 1200, "Zerlegt in vierzig Kisten. Zwanzig Leute finden darin Platz.", 4, ""],
	["speed_module_3", 1, 900, "", 6, ""],
	["productivity_module_3", 1, 1000, "", 6, ""],
]
const GENUSS := 3.0                # Tage, die eine Lieferung Kaffee und Schokolade wirkt
const SAAT := 0.04

# ---------------------------------------------------------------- Feste und Störungen (ereignisse.gd)
## Kennung -> Name, Gewicht bei der Auswahl, ab so vielen Bewohnern, Pause in Tagen, bis es wieder drankommt
const EREIGNISSE := {
	"stadtfest": {"name": "Stadtfest", "gewicht": 1.0, "ab": 12, "pause": 6.0, "fest": true, "text": "Die Leute möchten feiern. Zum Fest gibt es für jeden eine Ration extra aus dem Depot."},
	"landungstag": {"name": "Tag der Landung", "gewicht": 0.0, "ab": 6, "pause": 12.0, "fest": true, "text": "Vor zwölf Tagen kam das erste Schiff. Heute Abend wird gefeiert."},
	"gruendung": {"name": "Gründungsfest", "gewicht": 0.0, "ab": 1, "pause": 0.0, "fest": true, "text": "Der Planet hat einen Namen. Heute feiern alle, auf beiden Seiten des Funkgeräts."},
	"hochzeit": {"name": "Hochzeit", "gewicht": 1.2, "ab": 16, "pause": 9.0, "fest": true, "text": "%s und %s heiraten. Alle sind eingeladen, du auch."},
	"geburt": {"name": "Ein Kind ist geboren", "gewicht": 1.0, "ab": 20, "pause": 7.0, "text": "%s ist heute zur Welt gekommen. Mutter und Kind geht es gut, der Vater braucht noch einen Moment."},
	"grippe": {"name": "Grippe", "gewicht": 1.1, "ab": 14, "pause": 8.0, "stoerung": true, "text": "%d Leute liegen mit Fieber im Bett. Mit genug Medizin im Depot sind sie bald wieder auf den Beinen, Ärzte helfen."},
	"vermisst": {"name": "Vermisst", "gewicht": 1.1, "ab": 10, "pause": 9.0, "stoerung": true, "text": "%s ist von einem Spaziergang nicht zurückgekommen. Das letzte Signal ist auf dem Kompass und der Karte markiert."},
	"duerre": {"name": "Trockenheit", "gewicht": 0.9, "ab": 14, "pause": 10.0, "stoerung": true, "text": "Es ist heiß und trocken. Alle trinken doppelt so viel, bis der Regen kommt."},
}
const KINDER := ["Nova", "Luna", "Milo", "Ida", "Juno", "Theo", "Aria", "Leo", "Stella", "Emil", "Runa", "Noah", "Alba", "Kian", "Mina", "Oskar"]
const PLANETENNAMEN := ["Neuland", "Aurelia", "Terra Nova", "Halvar", "Elysia", "Morgenland", "Solheim", "Amara"]


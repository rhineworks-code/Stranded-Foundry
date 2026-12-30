extends Node
## Zentrale Spieldaten: Gegenstände, Rezepte, Gebäude.

const TILE := 32
const DIRS := [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]

# Ressourcen-Typen auf der Karte
const RES_NONE := 0
const RES_IRON := 1
const RES_COPPER := 2
const RES_COAL := 3
const RES_STONE := 4
const RES_OIL := 5
const RES_URANIUM := 6
const RES_CRYSTAL := 7
const RES_TITANIUM := 8      # Wüste
const RES_CRYO := 9          # Eisregion
const RES_SULFUR := 10       # Vulkangebiet
const RES_SPORE := 11        # Pilzwald

const RES_ITEM := {1: "iron_ore", 2: "copper_ore", 3: "coal", 4: "stone", 5: "crude_oil", 6: "uranium_ore", 7: "xeno_crystal",
	8: "titanium_ore", 9: "cryo_ice", 10: "sulfur", 11: "glow_spore"}
const RES_COLOR := {
	1: Color(0.55, 0.62, 0.72),
	2: Color(0.85, 0.45, 0.25),
	3: Color(0.12, 0.12, 0.12),
	4: Color(0.78, 0.70, 0.52),
	5: Color(0.05, 0.04, 0.06),
	6: Color(0.45, 0.85, 0.25),
	7: Color(0.7, 0.35, 0.95),
	8: Color(0.86, 0.80, 0.90),
	9: Color(0.45, 0.90, 1.0),
	10: Color(0.95, 0.85, 0.15),
	11: Color(0.10, 0.95, 0.70),
}

# Flüssigkeiten (keine Inventar-Gegenstände)
const FLUIDS := {
	"water": {"name": "Wasser", "color": Color(0.25, 0.55, 0.95)},
	"steam": {"name": "Dampf", "color": Color(0.85, 0.88, 0.92)},
	"crude_oil": {"name": "Rohöl", "color": Color(0.12, 0.1, 0.12)},
	"petroleum": {"name": "Petroleumgas", "color": Color(0.7, 0.35, 0.75)},
	"bio_spirit": {"name": "Grünsprit", "color": Color(0.62, 0.86, 0.16)},
	"hot_steam": {"name": "Heißdampf", "color": Color(1.0, 0.62, 0.42)},
}

# Strommasten: Kabellänge (zwischen zwei Masten zählt die kürzere), Anschlüsse (jeder hat am Modell seinen Isolator: kabel_view.PLATZ) und versorgte Felder ringsum (-1 = nur per Kabel)
const POLES := {
	"pole": {"weit": 12.0, "um": -1, "n": 4},
	"medium_pole": {"weit": 20.0, "um": -1, "n": 8},
	"big_pole": {"weit": 40.0, "um": -1, "n": 10},
	"substation": {"weit": 24.0, "um": 9, "n": 12},
	"power_switch": {"weit": 12.0, "um": -1, "n": 2},
}
## stehen nur auf dem Erdboden, nicht auf Decken
const ASSEMBLERS := ["assembler", "assembler_2", "assembler_3"]
## Lassen sich weder bauen noch abreißen oder beschädigen
const UNANTASTBAR := ["ship", "ark"]
const NUR_BODEN := ["freight_yard", "apartment", "monument", "ferris_wheel", "ark", "electric_drill_2", "launch_pad", "burner_drill", "electric_drill", "pumpjack", "offshore_pump", "wind_turbine", "lightning_rod", "rail_pylon", "rail_station", "truck_station", "drone_port", "hypertube", "hypertube_pylon", "rover", "ship", "big_pole", "road", "car", "car_park", "bus_stop", "bus_depot", "field", "nursery", "water_works", "air_works", "weather_tower", "park", "market"]
const RAILS := ["rail_pylon", "rail_station"]
const PIPES := ["pipe", "fluid_tank", "pipe_tunnel", "pipe_riser"]
## führen durch die Decke auf ein anderes Stockwerk (bau/schacht.gd)
const SCHACHT := ["belt_lift", "pipe_riser"]
const GRATIS_STROM := ["solar_panel", "wind_turbine"]      # wird zuerst verbraucht

# Brennwert in kJ
const FUEL_VALUE := {"coal": 4000.0, "wood": 2000.0, "solid_fuel": 12000.0, "glow_spore": 7000.0,
	"leaves": 500.0, "mulch": 1500.0, "bio_brick": 8000.0}
const PLANT_FUEL := ["bio_brick", "mulch", "wood", "leaves"]        # nur das verheizt der Grünmeiler
const SPRIT_KJ := 300.0          # Brennwert einer Einheit Grünsprit

var items := {
	"iron_ore": {"name": "Eisenerz", "color": Color(0.55, 0.62, 0.72)},
	"copper_ore": {"name": "Kupfererz", "color": Color(0.85, 0.45, 0.25)},
	"coal": {"name": "Kohle", "color": Color(0.15, 0.15, 0.15)},
	"stone": {"name": "Stein", "color": Color(0.75, 0.68, 0.52)},
	"wood": {"name": "Holz", "color": Color(0.55, 0.38, 0.2)},
	"leaves": {"name": "Blätter", "color": Color(0.30, 0.58, 0.18)},
	"mulch": {"name": "Grünhäcksel", "color": Color(0.42, 0.60, 0.20)},
	"bio_brick": {"name": "Grünbrikett", "color": Color(0.32, 0.36, 0.14)},
	"bio_spirit": {"name": "Grünsprit", "color": Color(0.62, 0.86, 0.16)},
	"shredder": {"name": "Häcksler", "color": Color(0.55, 0.72, 0.30)},
	"bale_press": {"name": "Brikettpresse", "color": Color(0.45, 0.60, 0.32)},
	"fermenter": {"name": "Gärkessel", "color": Color(0.70, 0.80, 0.35)},
	"bio_plant": {"name": "Grünmeiler", "color": Color(0.35, 0.65, 0.35)},
	"brush_cutter": {"name": "Motorsense", "color": Color(0.95, 0.55, 0.15)},
	"iron_plate": {"name": "Eisenplatte", "color": Color(0.80, 0.84, 0.88)},
	"copper_plate": {"name": "Kupferplatte", "color": Color(0.95, 0.55, 0.30)},
	"stone_brick": {"name": "Ziegel", "color": Color(0.65, 0.40, 0.30)},
	"steel_plate": {"name": "Stahlplatte", "color": Color(0.55, 0.60, 0.68)},
	"iron_gear": {"name": "Zahnrad", "color": Color(0.70, 0.72, 0.75)},
	"copper_cable": {"name": "Kupferkabel", "color": Color(1.0, 0.65, 0.35)},
	"circuit": {"name": "Schaltkreis", "color": Color(0.30, 0.80, 0.35)},
	"belt": {"name": "Förderband", "color": Color(0.95, 0.80, 0.20)},
	"inserter": {"name": "Greifarm", "color": Color(0.95, 0.75, 0.25)},
	"burner_inserter": {"name": "Befeuerter Greifarm", "color": Color(0.55, 0.4, 0.3)},
	"long_inserter": {"name": "Langer Greifarm", "color": Color(0.85, 0.20, 0.15)},
	"fast_inserter": {"name": "Schneller Greifarm", "color": Color(0.20, 0.50, 0.95)},
	"bulk_inserter": {"name": "Massengreifarm", "color": Color(0.30, 0.75, 0.25)},
	"stack_inserter": {"name": "Stapelgreifarm", "color": Color(0.90, 0.92, 0.95)},
	"burner_drill": {"name": "Brenner-Bohrer", "color": Color(0.55, 0.45, 0.35)},
	"electric_drill": {"name": "Elektro-Bohrer", "color": Color(0.35, 0.55, 0.75)},
	"furnace": {"name": "Steinofen", "color": Color(0.70, 0.60, 0.45)},
	"electric_furnace": {"name": "Elektroofen Stufe 1", "color": Color(0.80, 0.84, 0.90)},
	"electric_furnace_2": {"name": "Elektroofen Stufe 2", "color": Color(0.45, 0.80, 1.0)},
	"assembler": {"name": "Montagemaschine", "color": Color(0.55, 0.65, 0.75)},
	"chest": {"name": "Eisenkiste", "color": Color(0.60, 0.55, 0.45)},
	"pole": {"name": "Strommast", "color": Color(0.55, 0.40, 0.25)},
	"generator": {"name": "Kohlegenerator", "color": Color(0.45, 0.45, 0.50)},
	"wind_turbine": {"name": "Windkraftrad", "color": Color(0.88, 0.92, 0.95)},
	"solar_panel": {"name": "Solarmodul", "color": Color(0.20, 0.30, 0.55)},
	"pipe": {"name": "Rohr", "color": Color(0.6, 0.62, 0.66)},
	"battery": {"name": "Batterie", "color": Color(0.75, 0.2, 0.15)},
	"engine_unit": {"name": "Motoreinheit", "color": Color(0.45, 0.46, 0.5)},
	"advanced_circuit": {"name": "Erweiterter Schaltkreis", "color": Color(0.62, 0.15, 0.12)},
	"processing_unit": {"name": "Prozessoreinheit", "color": Color(0.12, 0.25, 0.6)},
	"hull_plate": {"name": "Rumpfplatte", "color": Color(0.8, 0.81, 0.83)},
	"heat_shield": {"name": "Hitzeschild-Kachel", "color": Color(0.2, 0.2, 0.22)},
	"rocket_fuel": {"name": "Treibstoffzelle", "color": Color(0.25, 0.55, 0.2)},
	"thruster": {"name": "Triebwerk", "color": Color(0.5, 0.5, 0.55)},
	"power_cell": {"name": "Energiezelle", "color": Color(0.3, 0.6, 1.0)},
	"nav_computer": {"name": "Navigationscomputer", "color": Color(0.3, 0.9, 0.5)},
	"ship": {"name": "Raumfähre AURORA", "color": Color(0.8, 0.8, 0.85)},
	"uranium_ore": {"name": "Uranerz", "color": Color(0.45, 0.85, 0.25)},
	"titanium_ore": {"name": "Titanerz", "color": Color(0.86, 0.80, 0.90)},
	"titanium_plate": {"name": "Titanplatte", "color": Color(0.78, 0.80, 0.88)},
	"cryo_ice": {"name": "Kryo-Eis", "color": Color(0.45, 0.90, 1.0)},
	"glow_spore": {"name": "Leuchtsporen", "color": Color(0.10, 0.95, 0.70)},
	"berry": {"name": "Purpurbeeren", "color": Color(0.70, 0.12, 0.40)},
	"thorn_fruit": {"name": "Dornfrucht", "color": Color(0.95, 0.45, 0.12)},
	"frost_berry": {"name": "Frostbeeren", "color": Color(0.55, 0.80, 1.0)},
	"titanium_armor": {"name": "Titanpanzerung", "color": Color(0.70, 0.74, 0.84)},
	"speed_module_2": {"name": "Geschwindigkeitsmodul 2", "color": Color(0.35, 0.70, 1.0)},
	"speed_module_3": {"name": "Geschwindigkeitsmodul 3", "color": Color(0.45, 0.80, 1.0)},
	"efficiency_module": {"name": "Effizienzmodul", "color": Color(0.25, 0.80, 0.30)},
	"efficiency_module_2": {"name": "Effizienzmodul 2", "color": Color(0.30, 0.90, 0.35)},
	"efficiency_module_3": {"name": "Effizienzmodul 3", "color": Color(0.40, 1.0, 0.45)},
	"productivity_module": {"name": "Produktivitätsmodul", "color": Color(0.90, 0.35, 0.16)},
	"productivity_module_2": {"name": "Produktivitätsmodul 2", "color": Color(1.0, 0.42, 0.18)},
	"productivity_module_3": {"name": "Produktivitätsmodul 3", "color": Color(1.0, 0.52, 0.22)},
	"xeno_crystal": {"name": "Xeno-Kristall", "color": Color(0.7, 0.35, 0.95)},
	"plastic_bar": {"name": "Kunststoff", "color": Color(0.92, 0.92, 0.95)},
	"sulfur": {"name": "Schwefel", "color": Color(0.95, 0.85, 0.2)},
	"solid_fuel": {"name": "Festbrennstoff", "color": Color(0.35, 0.3, 0.25)},
	"enriched_uranium": {"name": "Angereichertes Uran", "color": Color(0.3, 1.0, 0.35)},
	"offshore_pump": {"name": "Wasserpumpe", "color": Color(0.3, 0.5, 0.8)},
	"boiler": {"name": "Dampfkessel", "color": Color(0.6, 0.45, 0.35)},
	"steam_engine": {"name": "Dampfmaschine", "color": Color(0.6, 0.6, 0.62)},
	"pumpjack": {"name": "Ölpumpe", "color": Color(0.5, 0.25, 0.25)},
	"oil_refinery": {"name": "Ölraffinerie", "color": Color(0.55, 0.55, 0.6)},
	"chemical_plant": {"name": "Chemiefabrik", "color": Color(0.4, 0.6, 0.5)},
	"centrifuge": {"name": "Zentrifuge", "color": Color(0.5, 0.7, 0.45)},
	"ammo": {"name": "Munition", "color": Color(0.85, 0.65, 0.2)},
	"pistol": {"name": "Pistole", "color": Color(0.45, 0.47, 0.5)},
	"machine_gun": {"name": "Maschinengewehr", "color": Color(0.35, 0.37, 0.4)},
	"shotgun": {"name": "Schrotflinte", "color": Color(0.50, 0.36, 0.22)},
	"laser_rifle": {"name": "Lasergewehr", "color": Color(0.25, 0.85, 1.0)},
	"rocket_launcher": {"name": "Raketenwerfer", "color": Color(0.32, 0.42, 0.25)},
	"rocket": {"name": "Rakete", "color": Color(0.85, 0.35, 0.2)},
	"titan_ammo": {"name": "Titanmunition", "color": Color(0.62, 0.78, 0.95)},
	"missile_turret": {"name": "Raketenturm", "color": Color(0.45, 0.55, 0.35)},
	"assembler_2": {"name": "Montagemaschine Stufe 2", "color": Color(0.35, 0.60, 0.95)},
	"assembler_3": {"name": "Montagemaschine Stufe 3", "color": Color(0.35, 0.95, 1.0)},
	"electric_drill_2": {"name": "Laserbohrer", "color": Color(1.0, 0.55, 0.2)},
	"data_core": {"name": "Datenkern", "color": Color(0.3, 0.9, 1.0)},
	"launch_pad": {"name": "Startrampe", "color": Color(0.8, 0.82, 0.86)},
	"probe": {"name": "Forschungssonde", "color": Color(0.9, 0.9, 0.95)},
	"star_science": {"name": "Sternen-Forschungspaket", "color": Color(1.0, 0.85, 0.35)},
	"service_station": {"name": "Wartungsstation", "color": Color(0.35, 0.75, 0.85)},
	"drone_hub": {"name": "Drohnenzentrale", "color": Color(0.95, 0.65, 0.2)},
	"build_drone": {"name": "Baudrohne", "color": Color(0.95, 0.75, 0.3)},
	"sensor": {"name": "Messfühler", "color": Color(0.4, 0.95, 0.6)},
	"logic_unit": {"name": "Logikbaustein", "color": Color(0.5, 0.75, 1.0)},
	"signal_lamp": {"name": "Signalleuchte", "color": Color(1.0, 0.85, 0.4)},
	"wall": {"name": "Steinmauer", "color": Color(0.6, 0.58, 0.55)},
	"gun_turret": {"name": "Geschützturm", "color": Color(0.7, 0.55, 0.25)},
	"laser_turret": {"name": "Laserturm", "color": Color(0.85, 0.2, 0.2)},
	"lightning_rod": {"name": "Blitzableiter", "color": Color(0.8, 0.5, 0.25)},
	"rover": {"name": "Rover", "color": Color(0.9, 0.6, 0.2)},
	"jetpack": {"name": "Jetpack", "color": Color(0.95, 0.62, 0.10)},
	"jetpack_2": {"name": "Jetpack Stufe 2", "color": Color(0.86, 0.20, 0.14)},
	"jetpack_3": {"name": "Jetpack Stufe 3", "color": Color(0.35, 0.80, 1.0)},
	"exoskeleton": {"name": "Exoskelett", "color": Color(0.6, 0.65, 0.7)},
	"shield_module": {"name": "Schildgenerator", "color": Color(0.3, 0.6, 1.0)},
	"night_vision": {"name": "Nachtsicht", "color": Color(0.3, 0.9, 0.4)},
	"reach_module": {"name": "Greifverstärker", "color": Color(0.9, 0.75, 0.3)},
	"crude_oil": {"name": "Rohöl", "color": Color(0.12, 0.1, 0.12)},
	"water": {"name": "Wasser", "color": Color(0.25, 0.55, 0.95)},
	"steam": {"name": "Dampf", "color": Color(0.85, 0.88, 0.92)},
	"petroleum": {"name": "Petroleumgas", "color": Color(0.7, 0.35, 0.75)},
	"medium_pole": {"name": "Stahlmast", "color": Color(0.75, 0.78, 0.82)},
	"big_pole": {"name": "Überlandmast", "color": Color(0.55, 0.58, 0.62)},
	"substation": {"name": "Umspannwerk", "color": Color(0.35, 0.75, 0.95)},
	"power_switch": {"name": "Stromschalter", "color": Color(0.85, 0.45, 0.2)},
	"accumulator": {"name": "Stromspeicher", "color": Color(0.3, 0.85, 0.95)},
	"fluid_tank": {"name": "Flüssigkeitstank", "color": Color(0.62, 0.66, 0.72)},
	"pipe_tunnel": {"name": "Tunnelrohr", "color": Color(0.6, 0.62, 0.66)},
	"pipe_riser": {"name": "Steigrohr", "color": Color(0.6, 0.62, 0.66)},
	"belt_lift": {"name": "Förderlift", "color": Color(0.3, 0.85, 1.0)},
	"nuclear_reactor": {"name": "Kernreaktor", "color": Color(0.25, 0.55, 1.0)},
	"steam_turbine": {"name": "Dampfturbine", "color": Color(0.85, 0.62, 0.35)},
	"fuel_rod": {"name": "Brennstab", "color": Color(0.35, 1.0, 0.35)},
	"spent_rod": {"name": "Abgebrannter Brennstab", "color": Color(0.42, 0.44, 0.36)},
	"hot_steam": {"name": "Heißdampf", "color": Color(1.0, 0.62, 0.42)},
	"rail_pylon": {"name": "Bahnstütze", "color": Color(0.80, 0.82, 0.86)},
	"rail_station": {"name": "Güterbahnhof", "color": Color(0.30, 0.62, 0.90)},
	"rail_train": {"name": "Magnetlok", "color": Color(0.92, 0.94, 0.96)},
	"rail_wagon": {"name": "Güterwagen", "color": Color(0.85, 0.45, 0.12)},
	"truck_station": {"name": "LKW-Station", "color": Color(0.90, 0.62, 0.18)},
	"truck": {"name": "LKW", "color": Color(0.95, 0.60, 0.10)},
	"drone_port": {"name": "Drohnenhafen", "color": Color(0.35, 0.80, 0.75)},
	"cargo_drone": {"name": "Frachtdrohne", "color": Color(0.55, 0.85, 0.95)},
	"recycler": {"name": "Verwerter", "color": Color(0.85, 0.5, 0.2)},
	"voucher": {"name": "Wertmarke", "color": Color(1.0, 0.78, 0.25)},
	"lab": {"name": "Labor", "color": Color(0.3, 0.55, 0.9)},
	"fast_belt": {"name": "Schnelles Förderband", "color": Color(0.85, 0.22, 0.15)},
	"express_belt": {"name": "Sehr schnelles Förderband", "color": Color(0.20, 0.50, 0.95)},
	"hyper_belt": {"name": "Hyperspeed-Förderband", "color": Color(0.70, 0.35, 1.0)},
	"splitter": {"name": "Bandteiler", "color": Color(0.95, 0.75, 0.25)},
	"fast_splitter": {"name": "Schneller Bandteiler", "color": Color(0.85, 0.22, 0.15)},
	"express_splitter": {"name": "Sehr schneller Bandteiler", "color": Color(0.20, 0.50, 0.95)},
	"hyper_splitter": {"name": "Hyperspeed-Bandteiler", "color": Color(0.70, 0.35, 1.0)},
	"underground_belt": {"name": "Tunnelband", "color": Color(0.95, 0.7, 0.2)},
	"fast_underground_belt": {"name": "Schnelles Tunnelband", "color": Color(0.85, 0.22, 0.15)},
	"express_underground_belt": {"name": "Sehr schnelles Tunnelband", "color": Color(0.20, 0.50, 0.95)},
	"hyper_underground_belt": {"name": "Hyperspeed-Tunnelband", "color": Color(0.70, 0.35, 1.0)},
	"hypertube": {"name": "Hypertube-Station", "color": Color(0.30, 0.85, 1.0)},
	"hypertube_pylon": {"name": "Hypertube-Stütze", "color": Color(0.62, 0.80, 0.88)},
	"vertical_belt": {"name": "Vertikalband", "color": Color(0.95, 0.7, 0.2)},
	"fast_vertical_belt": {"name": "Schnelles Vertikalband", "color": Color(0.85, 0.22, 0.15)},
	"express_vertical_belt": {"name": "Sehr schnelles Vertikalband", "color": Color(0.20, 0.50, 0.95)},
	"hyper_vertical_belt": {"name": "Hyperspeed-Vertikalband", "color": Color(0.70, 0.35, 1.0)},
	"container": {"name": "Lagercontainer", "color": Color(0.16, 0.42, 0.55)},
	"teleport_belt": {"name": "Teleportband", "color": Color(0.25, 0.95, 0.95)},
	"radar": {"name": "Radar", "color": Color(0.6, 0.65, 0.7)},
	"survey_bot": {"name": "Sonar-Roboter", "color": Color(0.9, 0.62, 0.2)},
	"survey_bot_mk2": {"name": "Sonar-Roboter Mk2", "color": Color(0.25, 0.7, 1.0)},
	"red_science": {"name": "Automatisierungs-Forschungspaket", "color": Color(0.85, 0.15, 0.12)},
	"green_science": {"name": "Logistik-Forschungspaket", "color": Color(0.2, 0.75, 0.25)},
	"blue_science": {"name": "Raumfahrt-Forschungspaket", "color": Color(0.2, 0.45, 0.95)},
	"speed_module": {"name": "Geschwindigkeitsmodul", "color": Color(0.2, 0.5, 0.9)},
}

# Rezepte: Zutaten -> Ergebnis. "where": hand, assembler, furnace
var recipes := {
	"iron_gear": {"in": {"iron_plate": 2}, "out": 1, "time": 0.5},
	"copper_cable": {"in": {"copper_plate": 1}, "out": 2, "time": 0.5},
	"circuit": {"in": {"iron_plate": 1, "copper_cable": 3}, "out": 1, "time": 0.5},
	"belt": {"in": {"iron_gear": 1, "iron_plate": 1}, "out": 2, "time": 0.5},
	"inserter": {"in": {"circuit": 1, "iron_gear": 1, "iron_plate": 1}, "out": 1, "time": 0.5},
	"burner_inserter": {"in": {"iron_gear": 1, "iron_plate": 1}, "out": 1, "time": 0.5},
	"furnace": {"in": {"stone": 5}, "out": 1, "time": 0.5},
	"burner_drill": {"in": {"iron_gear": 3, "furnace": 1, "iron_plate": 3}, "out": 1, "time": 2.0},
	"chest": {"in": {"iron_plate": 8}, "out": 1, "time": 0.5},
	"pole": {"in": {"iron_plate": 1, "copper_cable": 2}, "out": 2, "time": 0.5},
	"generator": {"in": {"iron_gear": 5, "iron_plate": 10, "furnace": 1}, "out": 1, "time": 3.0},
	"electric_drill": {"in": {"circuit": 3, "iron_gear": 5, "iron_plate": 10}, "out": 1, "time": 2.0},
	"assembler": {"in": {"circuit": 3, "iron_gear": 5, "iron_plate": 9}, "out": 1, "time": 0.5},
	"assembler_2": {"in": {"assembler": 1, "steel_plate": 10, "advanced_circuit": 5, "iron_gear": 10}, "out": 1, "time": 3.0},
	"assembler_3": {"in": {"assembler_2": 1, "titanium_plate": 12, "processing_unit": 5, "cryo_ice": 10}, "out": 1, "time": 5.0},
	"electric_drill_2": {"in": {"electric_drill": 1, "titanium_plate": 8, "advanced_circuit": 6, "battery": 4}, "out": 1, "time": 5.0},
	"launch_pad": {"in": {"steel_plate": 200, "stone_brick": 300, "titanium_plate": 60, "processing_unit": 10, "pipe": 100}, "out": 1, "time": 30.0},
	"probe": {"in": {"rocket_fuel": 8, "hull_plate": 8, "processing_unit": 2, "battery": 5}, "out": 1, "time": 20.0, "hand": false},
	"service_station": {"in": {"steel_plate": 10, "iron_gear": 15, "circuit": 10, "pipe": 6}, "out": 1, "time": 4.0},
	"drone_hub": {"in": {"steel_plate": 20, "advanced_circuit": 8, "battery": 8, "iron_gear": 20}, "out": 1, "time": 6.0},
	"build_drone": {"in": {"engine_unit": 2, "battery": 2, "circuit": 8, "steel_plate": 2}, "out": 1, "time": 4.0},
	"sensor": {"in": {"circuit": 3, "copper_cable": 4, "iron_plate": 2}, "out": 1, "time": 1.0},
	"logic_unit": {"in": {"circuit": 5, "copper_cable": 6, "iron_plate": 2}, "out": 1, "time": 1.0},
	"signal_lamp": {"in": {"circuit": 1, "copper_cable": 2, "iron_plate": 2}, "out": 2, "time": 1.0},
	"shotgun": {"in": {"steel_plate": 8, "iron_gear": 10, "wood": 5}, "out": 1, "time": 6.0},
	"laser_rifle": {"in": {"battery": 10, "advanced_circuit": 8, "titanium_plate": 6}, "out": 1, "time": 8.0},
	"rocket_launcher": {"in": {"steel_plate": 10, "iron_gear": 15, "advanced_circuit": 5}, "out": 1, "time": 8.0},
	"rocket": {"in": {"iron_plate": 4, "coal": 4, "sulfur": 2, "circuit": 1}, "out": 2, "time": 4.0},
	"titan_ammo": {"in": {"ammo": 10, "titanium_plate": 1}, "out": 10, "time": 2.0},
	"missile_turret": {"in": {"gun_turret": 1, "steel_plate": 15, "titanium_plate": 8, "advanced_circuit": 6}, "out": 1, "time": 6.0},
	"wind_turbine": {"in": {"steel_plate": 8, "iron_gear": 15, "copper_cable": 30, "circuit": 5}, "out": 1, "time": 8.0},
	"solar_panel": {"in": {"steel_plate": 5, "circuit": 15, "copper_plate": 15}, "out": 1, "time": 10.0},
	# --- Zwischenprodukte ---
	"pipe": {"in": {"iron_plate": 1}, "out": 1, "time": 0.5},
	"battery": {"in": {"iron_plate": 1, "copper_plate": 1, "sulfur": 1}, "out": 1, "time": 4.0},
	"engine_unit": {"in": {"steel_plate": 1, "iron_gear": 1, "pipe": 2}, "out": 1, "time": 10.0, "hand": false},
	"advanced_circuit": {"in": {"circuit": 2, "copper_cable": 4, "plastic_bar": 2}, "out": 1, "time": 6.0, "hand": false},
	"processing_unit": {"in": {"advanced_circuit": 2, "circuit": 10, "battery": 1}, "out": 1, "time": 10.0, "hand": false},
	# --- Raumschiff-Teile ---
	"hull_plate": {"in": {"steel_plate": 2, "copper_plate": 2}, "out": 1, "time": 3.0},
	"heat_shield": {"in": {"stone_brick": 5, "steel_plate": 1}, "out": 1, "time": 5.0},
	"rocket_fuel": {"in": {"solid_fuel": 8, "battery": 1}, "out": 1, "time": 8.0, "hand": false},
	"thruster": {"in": {"engine_unit": 5, "heat_shield": 3, "steel_plate": 10, "advanced_circuit": 2}, "out": 1, "time": 20.0, "hand": false},
	"power_cell": {"in": {"battery": 5, "advanced_circuit": 2, "enriched_uranium": 1}, "out": 1, "time": 15.0, "hand": false},
	"nav_computer": {"in": {"processing_unit": 10, "xeno_crystal": 20, "hull_plate": 5}, "out": 1, "time": 30.0, "hand": false},
}

# Rezepte von Spezialmaschinen (Flüssigkeiten: fin/fout in Einheiten)
const MACHINE_RECIPES := {
	"oil_processing": {"machine": "oil_refinery", "name": "Rohöl verarbeiten", "in": {}, "fin": {"crude_oil": 100}, "fout": {"petroleum": 80}, "out": 0, "time": 4.0, "icon": "petroleum"},
	"plastic_bar": {"machine": "chemical_plant", "in": {"coal": 1}, "fin": {"petroleum": 20}, "out": 2, "time": 1.0},
	"sulfur": {"machine": "chemical_plant", "in": {}, "fin": {"petroleum": 30, "water": 30}, "out": 2, "time": 1.0},
	"solid_fuel": {"machine": "chemical_plant", "in": {}, "fin": {"petroleum": 20}, "out": 1, "time": 2.0},
	"fermenting": {"machine": "fermenter", "name": "Grünhäcksel vergären", "in": {"mulch": 4}, "fin": {"water": 40}, "fout": {"bio_spirit": 30}, "out": 0, "time": 4.0, "icon": "bio_spirit"},
	"enriched_uranium": {"machine": "centrifuge", "in": {"uranium_ore": 10}, "out": 1, "time": 12.0},
	"rod_recycling": {"machine": "centrifuge", "name": "Brennstäbe aufbereiten", "in": {"spent_rod": 4}, "gibt": "enriched_uranium", "icon": "spent_rod", "out": 1, "time": 20.0},
}

# Von Hand schmelzen (langsamer als im Ofen, nur im Handwerk – nicht in der Montagemaschine)
const HAND_SMELT := {
	"iron_plate": {"in": {"iron_ore": 1}, "out": 1, "time": 2.5},
	"copper_plate": {"in": {"copper_ore": 1}, "out": 1, "time": 2.5},
	"stone_brick": {"in": {"stone": 2}, "out": 1, "time": 2.5},
}

# Gruppen im Handwerk und Reihenfolge im Inventar: [Name, Symbol, Zeilen]. Verwandtes steht in einer Zeile nebeneinander,
# von einfach nach gut. CRAFT_CATS entsteht daraus: [Name, alle Gegenstände, Zeilen, Symbol]
const GRUPPEN := [
	["Logistik", "belt", [
		["belt", "fast_belt", "express_belt", "hyper_belt", "splitter", "fast_splitter", "express_splitter", "hyper_splitter"],
		["underground_belt", "fast_underground_belt", "express_underground_belt", "hyper_underground_belt", "vertical_belt", "fast_vertical_belt", "express_vertical_belt", "hyper_vertical_belt", "belt_lift", "teleport_belt"],
		["burner_inserter", "inserter", "long_inserter", "fast_inserter", "bulk_inserter", "stack_inserter"],
		["chest", "container", "pipe", "pipe_tunnel", "pipe_riser", "fluid_tank", "offshore_pump"],
		["truck_station", "truck", "rail_pylon", "rail_station", "rail_train", "rail_wagon", "drone_port", "cargo_drone", "hypertube", "hypertube_pylon"]]],
	["Produktion", "assembler", [
		["burner_drill", "electric_drill", "electric_drill_2", "pumpjack", "furnace", "electric_furnace", "electric_furnace_2"],
		["assembler", "assembler_2", "assembler_3", "oil_refinery", "chemical_plant", "centrifuge", "shredder", "bale_press", "fermenter", "recycler"],
		["pole", "medium_pole", "big_pole", "substation", "power_switch", "accumulator"],
		["generator", "boiler", "steam_engine", "bio_plant", "wind_turbine", "solar_panel", "nuclear_reactor", "steam_turbine", "fuel_rod"],
		["lab", "radar", "service_station", "drone_hub", "build_drone", "sensor", "logic_unit", "signal_lamp"],
		["speed_module", "speed_module_2", "speed_module_3", "efficiency_module", "efficiency_module_2", "efficiency_module_3", "productivity_module", "productivity_module_2", "productivity_module_3"]]],
	["Bauteile", "circuit", [
		["iron_plate", "copper_plate", "stone_brick", "iron_gear", "copper_cable"],
		["circuit", "advanced_circuit", "processing_unit", "battery", "engine_unit"],
		["plastic_bar", "sulfur", "solid_fuel", "enriched_uranium"],
		["red_science", "green_science", "blue_science"]]],
	["Ausrüstung", "machine_gun", [
		["pistol", "machine_gun", "shotgun", "laser_rifle", "rocket_launcher", "ammo", "titan_ammo", "rocket"],
		["wall", "gun_turret", "laser_turret", "missile_turret", "lightning_rod"],
		["jetpack", "jetpack_2", "jetpack_3", "exoskeleton", "shield_module", "titanium_armor", "night_vision", "reach_module"],
		["brush_cutter", "survey_bot", "survey_bot_mk2", "rover"]]],
	["AURORA", "ship", [
		["hull_plate", "heat_shield", "rocket_fuel", "thruster", "power_cell", "nav_computer"],
		["launch_pad", "probe"]]],
]
var CRAFT_CATS: Array = GRUPPEN.map(gruppe)
var _rang := {}


static func gruppe(g: Array) -> Array:
	var alle := []
	for z in g[2]:
		alle.append_array(z)
	return [g[0], alle, g[2], g[1]]


## Reihenfolge im Inventar: erst Gebäude und Technik nach Gruppen, vor den Bauteilen die Rohstoffe
func rang(id: String) -> int:
	if _rang.is_empty():
		for i in CRAFT_CATS.size():
			for j in CRAFT_CATS[i][1].size():
				var k: String = CRAFT_CATS[i][1][j]
				if not _rang.has(k):
					_rang[k] = i * 1000 + 300 + j
	return _rang.get(id, 2000 + items.keys().find(id))


# Forschung, Module, Logistik (werden unten an recipes angehängt)
const EXTRA_RECIPES := {
	"lab": {"in": {"circuit": 10, "iron_gear": 10, "belt": 4}, "out": 1, "time": 2.0},
	"medium_pole": {"in": {"steel_plate": 2, "copper_plate": 2, "copper_cable": 2}, "out": 1, "time": 0.5},
	"big_pole": {"in": {"steel_plate": 5, "iron_gear": 4, "copper_cable": 10}, "out": 1, "time": 1.0},
	"substation": {"in": {"steel_plate": 10, "advanced_circuit": 5, "copper_plate": 10}, "out": 1, "time": 3.0},
	"power_switch": {"in": {"iron_plate": 5, "copper_cable": 5, "circuit": 2}, "out": 1, "time": 1.0},
	"accumulator": {"in": {"battery": 5, "steel_plate": 2, "copper_plate": 2}, "out": 1, "time": 4.0},
	"fluid_tank": {"in": {"steel_plate": 6, "iron_plate": 20}, "out": 1, "time": 3.0},
	"pipe_tunnel": {"in": {"pipe": 10, "iron_plate": 5}, "out": 2, "time": 0.5},
	"pipe_riser": {"in": {"pipe": 6, "steel_plate": 1}, "out": 1, "time": 0.5},
	"belt_lift": {"in": {"belt": 4, "steel_plate": 4, "iron_gear": 8}, "out": 1, "time": 1.0},
	"nuclear_reactor": {"in": {"steel_plate": 150, "stone_brick": 200, "copper_plate": 100, "titanium_plate": 40, "advanced_circuit": 80}, "out": 1, "time": 20.0},
	"steam_turbine": {"in": {"steel_plate": 10, "iron_gear": 40, "copper_plate": 40, "pipe": 20}, "out": 1, "time": 5.0},
	"truck_station": {"in": {"steel_plate": 20, "iron_gear": 20, "circuit": 10, "stone_brick": 20}, "out": 1, "time": 5.0},
	"truck": {"in": {"engine_unit": 4, "steel_plate": 15, "iron_gear": 20, "circuit": 10}, "out": 1, "time": 8.0},
	"rail_pylon": {"in": {"steel_plate": 3, "stone_brick": 4, "copper_cable": 4}, "out": 1, "time": 1.0},
	"rail_station": {"in": {"steel_plate": 30, "stone_brick": 40, "circuit": 20, "copper_plate": 20}, "out": 1, "time": 8.0},
	"rail_train": {"in": {"engine_unit": 10, "steel_plate": 30, "advanced_circuit": 10, "copper_cable": 40}, "out": 1, "time": 12.0},
	"rail_wagon": {"in": {"steel_plate": 20, "iron_gear": 10, "copper_plate": 10}, "out": 1, "time": 5.0},
	"drone_port": {"in": {"steel_plate": 20, "advanced_circuit": 10, "battery": 10, "stone_brick": 10}, "out": 1, "time": 8.0},
	"cargo_drone": {"in": {"engine_unit": 4, "battery": 6, "advanced_circuit": 5, "plastic_bar": 10}, "out": 1, "time": 10.0},
	"recycler": {"in": {"steel_plate": 15, "iron_gear": 20, "circuit": 10, "stone_brick": 10}, "out": 1, "time": 5.0},
	"fuel_rod": {"in": {"enriched_uranium": 1, "titanium_plate": 1, "steel_plate": 2}, "out": 2, "time": 8.0, "hand": false},
	"fast_belt": {"in": {"iron_gear": 5, "belt": 1}, "out": 1, "time": 0.5},
	"express_belt": {"in": {"fast_belt": 1, "iron_gear": 6, "steel_plate": 1}, "out": 1, "time": 0.5},
	"hyper_belt": {"in": {"express_belt": 1, "titanium_plate": 1, "copper_cable": 6, "advanced_circuit": 1}, "out": 1, "time": 0.5},
	"splitter": {"in": {"circuit": 5, "iron_plate": 5, "belt": 4}, "out": 1, "time": 1.0},
	"fast_splitter": {"in": {"splitter": 1, "iron_gear": 10, "circuit": 5}, "out": 1, "time": 2.0},
	"express_splitter": {"in": {"fast_splitter": 1, "iron_gear": 10, "circuit": 10, "steel_plate": 4}, "out": 1, "time": 2.0},
	"hyper_splitter": {"in": {"express_splitter": 1, "titanium_plate": 6, "advanced_circuit": 6}, "out": 1, "time": 2.0},
	"underground_belt": {"in": {"iron_plate": 10, "belt": 5}, "out": 2, "time": 1.0},
	"fast_underground_belt": {"in": {"underground_belt": 2, "iron_gear": 20}, "out": 2, "time": 2.0},
	"express_underground_belt": {"in": {"fast_underground_belt": 2, "iron_gear": 20, "steel_plate": 5}, "out": 2, "time": 2.0},
	"hyper_underground_belt": {"in": {"express_underground_belt": 2, "titanium_plate": 8, "advanced_circuit": 4}, "out": 2, "time": 2.0},
	"container": {"in": {"steel_plate": 10, "iron_plate": 16, "iron_gear": 4}, "out": 1, "time": 3.0},
	"vertical_belt": {"in": {"belt": 4, "steel_plate": 2, "iron_gear": 6}, "out": 1, "time": 1.0},
	"fast_vertical_belt": {"in": {"vertical_belt": 1, "iron_gear": 15}, "out": 1, "time": 1.0},
	"express_vertical_belt": {"in": {"fast_vertical_belt": 1, "iron_gear": 15, "steel_plate": 4}, "out": 1, "time": 1.0},
	"hyper_vertical_belt": {"in": {"express_vertical_belt": 1, "titanium_plate": 4, "advanced_circuit": 3}, "out": 1, "time": 1.0},
	"hypertube": {"in": {"steel_plate": 10, "circuit": 10, "copper_cable": 20, "iron_gear": 10}, "out": 1, "time": 6.0},
	"hypertube_pylon": {"in": {"steel_plate": 2, "copper_plate": 2, "stone_brick": 2}, "out": 1, "time": 1.5},
	"teleport_belt": {"in": {"express_belt": 2, "titanium_plate": 4, "advanced_circuit": 5, "battery": 5}, "out": 2, "time": 6.0},
	"long_inserter": {"in": {"inserter": 1, "iron_gear": 1, "iron_plate": 1}, "out": 1, "time": 0.5},
	"fast_inserter": {"in": {"inserter": 1, "circuit": 2, "iron_plate": 2}, "out": 1, "time": 0.5},
	"bulk_inserter": {"in": {"fast_inserter": 1, "iron_gear": 15, "circuit": 15, "advanced_circuit": 1}, "out": 1, "time": 0.5},
	"stack_inserter": {"in": {"bulk_inserter": 1, "processing_unit": 1, "titanium_plate": 5}, "out": 1, "time": 0.5},
	"electric_furnace": {"in": {"steel_plate": 8, "circuit": 8, "stone_brick": 10}, "out": 1, "time": 4.0},
	"electric_furnace_2": {"in": {"electric_furnace": 1, "titanium_plate": 6, "advanced_circuit": 6}, "out": 1, "time": 5.0},
	"brush_cutter": {"in": {"iron_gear": 4, "iron_plate": 4, "pipe": 2}, "out": 1, "time": 3.0},
	"shredder": {"in": {"iron_gear": 8, "iron_plate": 8, "circuit": 2}, "out": 1, "time": 2.0},
	"bale_press": {"in": {"iron_gear": 6, "iron_plate": 12, "stone_brick": 4, "circuit": 3}, "out": 1, "time": 3.0},
	"fermenter": {"in": {"steel_plate": 8, "copper_plate": 8, "pipe": 8, "circuit": 5}, "out": 1, "time": 5.0},
	"bio_plant": {"in": {"iron_gear": 6, "iron_plate": 12, "pipe": 6, "stone_brick": 6}, "out": 1, "time": 3.0},
	"radar": {"in": {"iron_plate": 10, "iron_gear": 5, "circuit": 5}, "out": 1, "time": 0.5},
	"survey_bot": {"in": {"iron_plate": 10, "iron_gear": 6, "circuit": 6}, "out": 1, "time": 4.0},
	"survey_bot_mk2": {"in": {"steel_plate": 8, "engine_unit": 2, "circuit": 15}, "out": 1, "time": 6.0},
	"offshore_pump": {"in": {"circuit": 2, "pipe": 1, "iron_gear": 1}, "out": 1, "time": 0.5},
	"ammo": {"in": {"iron_plate": 4}, "out": 10, "time": 2.0},
	"pistol": {"in": {"iron_plate": 5, "copper_plate": 5}, "out": 1, "time": 3.0},
	"machine_gun": {"in": {"iron_gear": 10, "copper_plate": 5, "iron_plate": 10}, "out": 1, "time": 6.0},
	"rover": {"in": {"engine_unit": 8, "iron_plate": 20, "steel_plate": 5}, "out": 1, "time": 4.0},
	"jetpack": {"in": {"engine_unit": 4, "steel_plate": 8, "pipe": 4, "circuit": 8}, "out": 1, "time": 6.0},
	"jetpack_2": {"in": {"jetpack": 1, "titanium_plate": 8, "engine_unit": 4, "advanced_circuit": 6}, "out": 1, "time": 8.0},
	"jetpack_3": {"in": {"jetpack_2": 1, "rocket_fuel": 4, "titanium_plate": 12, "processing_unit": 4}, "out": 1, "time": 10.0},
	"exoskeleton": {"in": {"engine_unit": 4, "steel_plate": 10, "advanced_circuit": 5}, "out": 1, "time": 6.0},
	"shield_module": {"in": {"battery": 5, "advanced_circuit": 5, "steel_plate": 5}, "out": 1, "time": 6.0},
	"night_vision": {"in": {"circuit": 10, "battery": 2, "steel_plate": 2}, "out": 1, "time": 4.0},
	"reach_module": {"in": {"circuit": 10, "iron_gear": 10, "steel_plate": 5}, "out": 1, "time": 4.0},
	"wall": {"in": {"stone_brick": 5}, "out": 1, "time": 0.5},
	"gun_turret": {"in": {"iron_gear": 10, "copper_plate": 10, "iron_plate": 20}, "out": 1, "time": 4.0},
	"laser_turret": {"in": {"steel_plate": 20, "circuit": 20, "battery": 12}, "out": 1, "time": 10.0},
	"lightning_rod": {"in": {"copper_cable": 12, "steel_plate": 4, "iron_plate": 4}, "out": 1, "time": 1.0},
	"boiler": {"in": {"furnace": 1, "pipe": 4}, "out": 1, "time": 0.5},
	"steam_engine": {"in": {"iron_gear": 8, "pipe": 5, "iron_plate": 10}, "out": 1, "time": 0.5},
	"pumpjack": {"in": {"steel_plate": 5, "iron_gear": 10, "circuit": 5, "pipe": 10}, "out": 1, "time": 5.0},
	"oil_refinery": {"in": {"steel_plate": 15, "iron_gear": 10, "circuit": 10, "pipe": 10, "stone_brick": 10}, "out": 1, "time": 8.0},
	"chemical_plant": {"in": {"steel_plate": 5, "iron_gear": 5, "circuit": 5, "pipe": 5}, "out": 1, "time": 5.0},
	"centrifuge": {"in": {"steel_plate": 50, "advanced_circuit": 10, "iron_gear": 50, "stone_brick": 50}, "out": 1, "time": 4.0, "hand": false},
	"red_science": {"in": {"copper_plate": 1, "iron_gear": 1}, "out": 1, "time": 5.0},
	"green_science": {"in": {"inserter": 1, "belt": 1}, "out": 1, "time": 6.0},
	"blue_science": {"in": {"advanced_circuit": 2, "engine_unit": 1, "battery": 1}, "out": 2, "time": 24.0, "hand": false},
	"speed_module": {"in": {"circuit": 5, "advanced_circuit": 5}, "out": 1, "time": 15.0, "hand": false},
	"speed_module_2": {"in": {"speed_module": 1, "cryo_ice": 10, "titanium_plate": 2, "advanced_circuit": 3}, "out": 1, "time": 20.0, "hand": false},
	"speed_module_3": {"in": {"speed_module_2": 2, "processing_unit": 3, "cryo_ice": 10}, "out": 1, "time": 30.0, "hand": false},
	"efficiency_module": {"in": {"circuit": 5, "advanced_circuit": 3, "battery": 1}, "out": 1, "time": 15.0, "hand": false},
	"efficiency_module_2": {"in": {"efficiency_module": 1, "glow_spore": 10, "titanium_plate": 2, "advanced_circuit": 3}, "out": 1, "time": 20.0, "hand": false},
	"efficiency_module_3": {"in": {"efficiency_module_2": 2, "processing_unit": 3, "glow_spore": 10}, "out": 1, "time": 30.0, "hand": false},
	"productivity_module": {"in": {"circuit": 5, "advanced_circuit": 5, "iron_gear": 8}, "out": 1, "time": 15.0, "hand": false},
	"productivity_module_2": {"in": {"productivity_module": 1, "sulfur": 10, "titanium_plate": 4, "advanced_circuit": 4}, "out": 1, "time": 20.0, "hand": false},
	"productivity_module_3": {"in": {"productivity_module_2": 2, "processing_unit": 4, "enriched_uranium": 1}, "out": 1, "time": 30.0, "hand": false},
	"titanium_armor": {"in": {"titanium_plate": 12, "steel_plate": 6, "battery": 2}, "out": 1, "time": 6.0},
}

const PACKS := ["red_science", "green_science", "blue_science", "star_science"]

# Von Anfang an verfügbare Rezepte
const START_UNLOCKED := ["belt", "burner_inserter", "inserter", "burner_drill", "furnace", "chest", "pole", "generator", "lab",
	"iron_gear", "copper_cable", "circuit", "pipe", "red_science", "offshore_pump", "boiler", "steam_engine"]

# Technologien. tier = Forschungsstufe, cost = Einheiten, time = Sekunden pro Einheit (1 Labor, 100 %)
var TECHS := {
	# ---------- Stufe 1 ----------
	"automation": {"name": "Automatisierung", "tier": 1, "cost": 10, "time": 10.0, "packs": ["red_science"], "pre": [], "unlocks": ["assembler", "long_inserter"], "desc": "Montagemaschinen stellen Gegenstände selbstständig her. Lange Greifarme reichen zwei Felder weit."},
	"fast_inserters": {"name": "Schnelle Greifarme", "tier": 1, "cost": 30, "time": 10.0, "packs": ["red_science"], "pre": ["automation"], "unlocks": ["fast_inserter"], "desc": "Schneller Greifarm: gut zweieinhalbmal so schnell wie der normale."},
	"electric_mining": {"name": "Elektrischer Bergbau", "tier": 1, "cost": 20, "time": 10.0, "packs": ["red_science"], "pre": [], "unlocks": ["electric_drill"], "desc": "Elektro-Bohrer: kleine Stellfläche, aber ein großer 7×7-Abbaubereich."},
	"logistics": {"name": "Logistik", "tier": 1, "cost": 20, "time": 10.0, "packs": ["red_science"], "pre": [], "unlocks": ["fast_belt", "splitter", "underground_belt", "fast_splitter", "fast_underground_belt"], "desc": "Schnelle Förderbänder, Bandteiler und Tunnelbänder."},
	"military": {"name": "Verteidigung", "tier": 1, "cost": 15, "time": 10.0, "packs": ["red_science"], "pre": [], "unlocks": ["ammo", "machine_gun", "wall", "gun_turret"], "desc": "Munition, Maschinengewehr, Steinmauern und Geschütztürme gegen die einheimischen Kreaturen."},
	"weather_protection": {"name": "Wetterschutz", "tier": 1, "cost": 15, "time": 10.0, "packs": ["red_science"], "pre": [], "unlocks": ["lightning_rod"], "desc": "Blitzableiter fangen Einschläge im Umkreis von 10 Feldern ab."},
	"geology": {"name": "Geologie", "tier": 1, "cost": 15, "time": 10.0, "packs": ["red_science"], "pre": [], "unlocks": ["survey_bot"], "desc": "Baue weitere Sonar-Roboter. Mehr Roboter erkunden den Umkreis der AURORA schneller nach Bodenschätzen."},
	"deep_sonar": {"name": "Tiefensonar", "tier": 2, "cost": 60, "time": 15.0, "packs": ["red_science", "green_science"], "pre": ["geology", "engines"], "unlocks": ["survey_bot_mk2"], "desc": "Sonar-Roboter Mk2: doppelt so schnell, größerer Suchradius und doppelte Reichweite um die AURORA."},
	"radar_tech": {"name": "Radar", "tier": 1, "cost": 15, "time": 10.0, "packs": ["red_science"], "pre": [], "unlocks": ["radar"], "desc": "Ein Radar deckt die Karte in großem Umkreis von selbst auf."},
	"steel_processing": {"name": "Stahlverarbeitung", "tier": 1, "cost": 30, "time": 5.0, "packs": ["red_science"], "pre": [], "unlocks": ["steel_plate"], "desc": "Öfen können Eisenplatten zu Stahl schmelzen."},
	"container_storage": {"name": "Containerlager", "tier": 1, "cost": 30, "time": 10.0, "packs": ["red_science"], "pre": ["logistics", "steel_processing"], "unlocks": ["container", "vertical_belt", "fast_vertical_belt"], "desc": "Lagercontainer fassen so viel wie sechs Kisten und lassen sich bis zu fünf übereinander stapeln. Förderbänder docken direkt an Eingang und Ausgang an. Vertikalbänder verbinden die Ebenen untereinander und mit dem Boden."},
	"floor_logistics": {"name": "Stockwerk-Logistik", "tier": 1, "cost": 30, "time": 10.0, "packs": ["red_science"], "pre": ["logistics", "steel_processing"], "unlocks": ["belt_lift", "pipe_riser"], "desc": "Maschinen, Bänder und Rohre stehen auch auf Decken und Dächern. Der Förderlift bringt Teile durch die Decke auf ein anderes Stockwerk, das Steigrohr führt Flüssigkeiten hinauf und hinunter."},
	"power_grid": {"name": "Stromnetz", "tier": 1, "cost": 30, "time": 10.0, "packs": ["red_science"], "pre": ["steel_processing"], "unlocks": ["medium_pole", "big_pole", "power_switch"], "desc": "Der Stahlmast trägt Kabel bis 20 Felder und hat 8 Anschlüsse, der Überlandmast überbrückt 40 Felder und hat 10. Ein Stromschalter trennt oder verbindet zwei Netze – von Hand oder nach dem Stand der Stromspeicher."},
	"pipe_works": {"name": "Rohrleitungsbau", "tier": 1, "cost": 15, "time": 10.0, "packs": ["red_science"], "pre": [], "unlocks": ["pipe_tunnel"], "desc": "Tunnelrohre führen Flüssigkeiten bis zu 10 Felder unter Förderbändern, Wegen und anderen Rohren hindurch."},
	"green_power": {"name": "Grünkraft", "tier": 1, "cost": 25, "time": 10.0, "packs": ["red_science"], "pre": [], "unlocks": ["shredder", "bio_plant", "brush_cutter"], "desc": "Strom aus dem Unterholz: Der Häcksler zerkleinert Blätter und Holz zu Grünhäcksel, der Grünmeiler verheizt es fast ohne Smog. Die Motorsense mäht einen ganzen Kreis auf einmal."},
	"briquettes": {"name": "Presstechnik", "tier": 1, "cost": 30, "time": 10.0, "packs": ["red_science"], "pre": ["green_power"], "unlocks": ["bale_press"], "desc": "Die Brikettpresse verdichtet Grünhäcksel zu Grünbriketts mit doppelt so viel Brennwert wie Kohle. Passt in jeden Ofen, Kessel und Rover."},
	"research_speed_1": {"name": "Forschungstempo 1", "tier": 1, "cost": 30, "time": 15.0, "packs": ["red_science"], "pre": ["automation"], "unlocks": [], "bonus": {"research": 0.25}, "desc": "+25 % Forschungsgeschwindigkeit aller Labore."},
	"wind_energy": {"name": "Windkraft", "tier": 1, "cost": 40, "time": 10.0, "packs": ["red_science"], "pre": ["steel_processing"], "unlocks": ["wind_turbine"], "desc": "Windkrafträder liefern Tag und Nacht Strom ohne Brennstoff. Am meisten bringen sie auf freien Anhöhen und bei stürmischem Wetter."},
	"logistic_science": {"name": "Logistik-Forschung", "tier": 1, "cost": 40, "time": 5.0, "packs": ["red_science"], "pre": ["automation"], "unlocks": ["green_science"], "desc": "Schaltet das grüne Logistik-Forschungspaket frei."},
	# ---------- Stufe 2 ----------
	"laser_tech": {"name": "Lasertürme", "tier": 2, "cost": 100, "time": 20.0, "packs": ["red_science", "green_science"], "pre": ["military", "batteries"], "unlocks": ["laser_turret"], "desc": "Lasertürme brauchen keine Munition, nur Strom."},
	"vehicles": {"name": "Fahrzeuge", "tier": 2, "cost": 60, "time": 15.0, "packs": ["red_science", "green_science"], "pre": ["engines"], "unlocks": ["rover"], "desc": "Ein Rover bringt dich schnell zu weit entfernten Rohstoffen (B: ein-/aussteigen)."},
	"suit_modules": {"name": "Anzugmodule", "tier": 2, "cost": 75, "time": 15.0, "packs": ["red_science", "green_science"], "pre": ["engines", "logistic_science"], "unlocks": ["night_vision", "reach_module"], "desc": "Module für den Raumanzug: Nachtsicht und Greifverstärker (größere Reichweite)."},
	"jetpack_1": {"name": "Jetpack", "tier": 2, "cost": 80, "time": 15.0, "packs": ["red_science", "green_science"], "pre": ["engines", "logistic_science"], "unlocks": ["jetpack"], "desc": "Ein Rückenantrieb für den Raumanzug: gut 4 Sekunden Schub, genug für den Sprung auf eine Halle oder über einen Fluss. Der Tank füllt sich am Boden von selbst."},
	"suit_modules_2": {"name": "Anzugmodule 2", "tier": 3, "cost": 120, "time": 20.0, "packs": ["red_science", "green_science", "blue_science"], "pre": ["suit_modules", "space_science"], "unlocks": ["exoskeleton", "shield_module"], "desc": "Exoskelett (+35 % Tempo) und Schildgenerator gegen Kreaturen."},
	"oil_processing_tech": {"name": "Ölverarbeitung", "tier": 2, "cost": 75, "time": 15.0, "packs": ["red_science", "green_science"], "pre": ["logistic_science", "steel_processing"], "unlocks": ["pumpjack", "oil_refinery", "chemical_plant", "oil_processing", "plastic_bar", "sulfur", "solid_fuel"], "desc": "Ölpumpe, Raffinerie und Chemiefabrik – Kunststoff, Schwefel und Festbrennstoff."},
	"fermentation": {"name": "Vergärung", "tier": 2, "cost": 60, "time": 15.0, "packs": ["red_science", "green_science"], "pre": ["briquettes", "logistic_science", "steel_processing"], "unlocks": ["fermenter", "fermenting"], "desc": "Der Gärkessel macht aus Grünhäcksel und Wasser flüssigen Grünsprit. Über Rohre versorgt er Grünmeiler, die damit doppelt so viel Strom liefern."},
	"batteries": {"name": "Batterien", "tier": 2, "cost": 50, "time": 15.0, "packs": ["red_science", "green_science"], "pre": ["oil_processing_tech"], "unlocks": ["battery"], "desc": "Energiespeicher aus Eisen, Kupfer und Schwefel."},
	"fluid_storage": {"name": "Tanklager", "tier": 2, "cost": 50, "time": 15.0, "packs": ["red_science", "green_science"], "pre": ["pipe_works", "steel_processing", "logistic_science"], "unlocks": ["fluid_tank"], "desc": "Ein Flüssigkeitstank fasst 25 000 Einheiten Wasser, Öl, Gas oder Dampf und schließt ringsum an Rohre an."},
	"truck_logistics": {"name": "Lastverkehr", "tier": 2, "cost": 80, "time": 15.0, "packs": ["red_science", "green_science"], "pre": ["engines", "container_storage"], "unlocks": ["truck_station", "truck"], "desc": "LKW fahren von selbst zwischen LKW-Stationen und suchen sich ihren Weg durchs Gelände. Jeder trägt 400 Teile."},
	"maglev": {"name": "Magnetbahn", "tier": 2, "cost": 150, "time": 20.0, "packs": ["red_science", "green_science"], "pre": ["truck_logistics", "power_grid", "advanced_electronics"], "unlocks": ["rail_pylon", "rail_station", "rail_train", "rail_wagon"], "desc": "Güterzüge schweben auf Fahrbalken über Fabrik, Wasser und Berge hinweg, mit bis zu sechs Wagen zu je 800 Teilen. Züge halten von selbst Abstand."},
	"recycling": {"name": "Verwertung", "tier": 2, "cost": 60, "time": 15.0, "packs": ["red_science", "green_science"], "pre": ["logistic_science", "steel_processing"], "unlocks": ["recycler"], "desc": "Der Verwerter zerlegt alles, was übrig ist, und prägt daraus Wertmarken. Sein Materialdrucker tauscht sie gegen fertige Waren. So steht kein Band mehr wegen Überschuss still."},
	"power_storage": {"name": "Stromspeicher", "tier": 2, "cost": 80, "time": 15.0, "packs": ["red_science", "green_science"], "pre": ["batteries", "power_grid"], "unlocks": ["accumulator"], "desc": "Stromspeicher laden sich mit überschüssigem Strom und springen ein, wenn die Sonne untergeht oder der Verbrauch steigt."},
	"substations": {"name": "Umspannwerke", "tier": 2, "cost": 100, "time": 15.0, "packs": ["red_science", "green_science"], "pre": ["power_grid", "advanced_electronics"], "unlocks": ["substation"], "desc": "Ein Umspannwerk versorgt eine ganze Halle ohne Kabel: alles im Umkreis von 9 Feldern. Dazu 12 Anschlüsse für Kabel bis 24 Felder."},
	"engines": {"name": "Motoren", "tier": 2, "cost": 50, "time": 15.0, "packs": ["red_science", "green_science"], "pre": ["logistic_science", "steel_processing"], "unlocks": ["engine_unit"], "desc": "Motoreinheiten für Triebwerke."},
	"advanced_electronics": {"name": "Erweiterte Elektronik", "tier": 2, "cost": 75, "time": 15.0, "packs": ["red_science", "green_science"], "pre": ["oil_processing_tech"], "unlocks": ["advanced_circuit"], "desc": "Erweiterte Schaltkreise für komplexe Bauteile."},
	"hull_construction": {"name": "Rumpfbau", "tier": 2, "cost": 50, "time": 15.0, "packs": ["red_science", "green_science"], "pre": ["logistic_science", "steel_processing"], "unlocks": ["hull_plate", "heat_shield"], "desc": "Rumpfplatten und Hitzeschild-Kacheln für das Schiff."},
	"solar_energy": {"name": "Solarenergie", "tier": 2, "cost": 75, "time": 15.0, "packs": ["red_science", "green_science"], "pre": ["logistic_science", "steel_processing"], "unlocks": ["solar_panel"], "desc": "Saubere Energie – aber nur tagsüber."},
	"logistics_2": {"name": "Logistik 2", "tier": 2, "cost": 80, "time": 15.0, "packs": ["red_science", "green_science"], "pre": ["logistics", "logistic_science", "steel_processing"], "unlocks": ["express_belt", "express_splitter", "express_underground_belt", "express_vertical_belt"], "desc": "Sehr schnelle Förderbänder (dreifaches Tempo) mit passendem Bandteiler und Tunnelband."},
	"electric_smelting": {"name": "Elektroöfen", "tier": 2, "cost": 60, "time": 15.0, "packs": ["red_science", "green_science"], "pre": ["steel_processing", "logistic_science"], "unlocks": ["electric_furnace"], "desc": "Elektroofen Stufe 1: schmilzt mit Strom statt Kohle, doppelt so schnell wie der Steinofen und ohne Rauch."},
	"electric_smelting_2": {"name": "Elektroöfen 2", "tier": 2, "cost": 120, "time": 20.0, "packs": ["red_science", "green_science"], "pre": ["electric_smelting", "advanced_electronics", "titanium_works"], "unlocks": ["electric_furnace_2"], "desc": "Elektroofen Stufe 2: Lichtbogenofen mit vierfachem Tempo."},
	"bulk_inserters": {"name": "Massengreifarme", "tier": 2, "cost": 100, "time": 20.0, "packs": ["red_science", "green_science"], "pre": ["fast_inserters", "advanced_electronics"], "unlocks": ["bulk_inserter"], "desc": "Massengreifarm: so schnell wie der schnelle Greifarm, trägt aber vier Teile auf einmal."},
	"inserter_speed": {"name": "Schnellere Greifarme", "tier": 2, "cost": 60, "time": 15.0, "packs": ["red_science", "green_science"], "pre": ["logistic_science"], "unlocks": [], "bonus": {"inserter": 0.4}, "desc": "+40 % Tempo aller Greifarme."},
	"mining_productivity": {"name": "Bergbau-Effizienz 1", "tier": 2, "cost": 75, "time": 20.0, "packs": ["red_science", "green_science"], "pre": ["electric_mining", "logistic_science"], "unlocks": [], "bonus": {"mining": 0.25}, "desc": "+25 % Abbautempo aller Bohrer."},
	"research_speed_2": {"name": "Forschungstempo 2", "tier": 2, "cost": 100, "time": 20.0, "packs": ["red_science", "green_science"], "pre": ["research_speed_1", "logistic_science"], "unlocks": [], "bonus": {"research": 0.25}, "desc": "+25 % Forschungsgeschwindigkeit."},
	"titanium_works": {"name": "Titanverarbeitung", "tier": 2, "cost": 60, "time": 15.0, "packs": ["red_science", "green_science"], "pre": ["steel_processing", "logistic_science"], "unlocks": ["titanium_plate", "titanium_armor"], "desc": "Öfen schmelzen Titanerz aus der Wüste zu Platten. Daraus entsteht die Titanpanzerung (–40 % Schaden)."},
	"cryo_modules": {"name": "Module Stufe 2", "tier": 3, "cost": 120, "time": 20.0, "packs": ["red_science", "green_science", "blue_science"], "pre": ["modules", "titanium_works", "space_science"], "unlocks": ["speed_module_2", "efficiency_module_2", "productivity_module_2"], "desc": "Etwa die doppelte Wirkung. Gekühlt mit Kryo-Eis aus der Eisregion, gespeist von Leuchtsporen aus dem Pilzwald oder gehärtet mit Schwefel und Titan."},
	"modules_3": {"name": "Module Stufe 3", "tier": 3, "cost": 250, "time": 30.0, "packs": ["red_science", "green_science", "blue_science"], "pre": ["cryo_modules", "processors", "uranium_processing"], "unlocks": ["speed_module_3", "efficiency_module_3", "productivity_module_3"], "desc": "Die stärksten Module: doppeltes Tempo, 70 % weniger Verbrauch oder 15 % Erzeugnisse gratis je Modul."},
	"modules": {"name": "Module", "tier": 2, "cost": 100, "time": 20.0, "packs": ["red_science", "green_science"], "pre": ["advanced_electronics", "batteries"], "unlocks": ["speed_module", "efficiency_module", "productivity_module"], "desc": "Module für alle Produktionsgebäude: Geschwindigkeit (schneller), Effizienz (sparsamer) und Produktivität (Teile gratis). Im Fenster des Gebäudes einsetzen."},
	"space_science": {"name": "Raumfahrt-Forschung", "tier": 2, "cost": 100, "time": 15.0, "packs": ["red_science", "green_science"], "pre": ["advanced_electronics", "engines", "batteries"], "unlocks": ["blue_science"], "desc": "Schaltet das blaue Raumfahrt-Forschungspaket frei."},
	# ---------- Stufe 3 ----------
	"logistics_3": {"name": "Hyperspeed-Logistik", "tier": 3, "cost": 150, "time": 20.0, "packs": ["red_science", "green_science", "blue_science"], "pre": ["logistics_2", "titanium_works", "space_science"], "unlocks": ["hyper_belt", "hyper_splitter", "hyper_underground_belt", "hyper_vertical_belt"], "desc": "Hyperspeed-Förderbänder: sechsfaches Tempo, gleiche Teile rücken zu Stapeln zusammen. Mit Bandteiler und Tunnelband."},
	"hypertubes": {"name": "Hypertube", "tier": 2, "cost": 100, "time": 15.0, "packs": ["red_science", "green_science"], "pre": ["logistics_2", "steel_processing"], "unlocks": ["hypertube", "hypertube_pylon"], "desc": "Röhren, durch die du mit hoher Geschwindigkeit reist: Station bauen, alle 16 Felder eine Stütze, am Ziel die zweite Station. Der Einstieg braucht Strom."},
	"teleport_logistics": {"name": "Teleportbänder", "tier": 3, "cost": 200, "time": 25.0, "packs": ["red_science", "green_science", "blue_science"], "pre": ["logistics_2", "batteries", "titanium_works", "space_science"], "unlocks": ["teleport_belt"], "desc": "Zwei Teleportbänder im Umkreis von 24 Feldern verbinden: Was am Eingang ankommt, erscheint sofort am Ausgang. Beide brauchen Strom."},
	"teleport_range": {"name": "Teleport-Reichweite", "tier": 3, "cost": 250, "time": 25.0, "packs": ["red_science", "green_science", "blue_science"], "pre": ["teleport_logistics"], "unlocks": [], "bonus": {"teleport": 24.0}, "desc": "Teleportbänder verbinden sich über 48 statt 24 Felder."},
	"stack_inserters": {"name": "Stapelgreifarme", "tier": 3, "cost": 150, "time": 25.0, "packs": ["red_science", "green_science", "blue_science"], "pre": ["bulk_inserters", "processors", "titanium_works"], "unlocks": ["stack_inserter"], "desc": "Stapelgreifarm: legt bis zu vier gleiche Teile übereinander aufs Förderband. So passt viermal so viel auf ein Band."},
	"inserter_capacity": {"name": "Greifarm-Kapazität", "tier": 3, "cost": 150, "time": 25.0, "packs": ["red_science", "green_science", "blue_science"], "pre": ["bulk_inserters", "space_science"], "unlocks": [], "bonus": {"hand": 4.0}, "desc": "Massen- und Stapelgreifarme tragen vier Teile mehr auf einmal."},
	"jetpack_2": {"name": "Jetpack Stufe 2", "tier": 3, "cost": 140, "time": 20.0, "packs": ["red_science", "green_science", "blue_science"], "pre": ["jetpack_1", "titanium_works", "space_science"], "unlocks": ["jetpack_2"], "desc": "Größere Tanks und stärkere Düsen: 10 Sekunden Schub, schneller und höher."},
	"jetpack_3": {"name": "Jetpack Stufe 3", "tier": 3, "cost": 220, "time": 25.0, "packs": ["red_science", "green_science", "blue_science"], "pre": ["jetpack_2", "processors", "rocket_fuel_tech"], "unlocks": ["jetpack_3"], "desc": "Vier Düsen mit Treibstoff aus der Raumfahrt: 25 Sekunden Schub, damit überquerst du ganze Seen und Täler."},
	"rocket_fuel_tech": {"name": "Treibstoffchemie", "tier": 3, "cost": 100, "time": 20.0, "packs": ["red_science", "green_science", "blue_science"], "pre": ["space_science"], "unlocks": ["rocket_fuel"], "desc": "Treibstoffzellen für den Rückflug."},
	"uranium_processing": {"name": "Uranverarbeitung", "tier": 3, "cost": 100, "time": 20.0, "packs": ["red_science", "green_science", "blue_science"], "pre": ["space_science"], "unlocks": ["centrifuge", "enriched_uranium"], "desc": "Zentrifugen reichern Uranerz an – Uran gibt es nur weit draußen."},
	"cargo_drones": {"name": "Frachtdrohnen", "tier": 3, "cost": 180, "time": 20.0, "packs": ["red_science", "green_science", "blue_science"], "pre": ["truck_logistics", "batteries", "space_science"], "unlocks": ["drone_port", "cargo_drone"], "desc": "Drohnen fliegen auf dem kürzesten Weg zwischen Drohnenhäfen, über jedes Hindernis. Schnell, aber mit nur 200 Teilen je Flug."},
	"nuclear_power": {"name": "Kernkraft", "tier": 3, "cost": 250, "time": 25.0, "packs": ["red_science", "green_science", "blue_science"], "pre": ["uranium_processing", "titanium_works", "fluid_storage"], "unlocks": ["nuclear_reactor", "steam_turbine", "fuel_rod", "rod_recycling"], "desc": "Ein Kernreaktor macht aus Brennstäben und Wasser 36 MW Heißdampf für vier Dampfturbinen. Reaktoren nebeneinander leisten mehr. Abgebrannte Stäbe lassen sich in der Zentrifuge aufbereiten."},
	"energy_storage": {"name": "Energiespeicher", "tier": 3, "cost": 150, "time": 20.0, "packs": ["red_science", "green_science", "blue_science"], "pre": ["uranium_processing"], "unlocks": ["power_cell"], "desc": "Energiezellen mit angereichertem Uran für die Bordsysteme."},
	"processors": {"name": "Prozessoren", "tier": 3, "cost": 200, "time": 25.0, "packs": ["red_science", "green_science", "blue_science"], "pre": ["space_science"], "unlocks": ["processing_unit"], "desc": "Prozessoreinheiten für den Navigationscomputer."},
	"thrusters": {"name": "Shuttle-Triebwerke", "tier": 3, "cost": 200, "time": 25.0, "packs": ["red_science", "green_science", "blue_science"], "pre": ["space_science", "hull_construction"], "unlocks": ["thruster"], "desc": "Neue Haupttriebwerke für die AURORA."},
	"research_speed_3": {"name": "Forschungstempo 3", "tier": 3, "cost": 150, "time": 25.0, "packs": ["red_science", "green_science", "blue_science"], "pre": ["research_speed_2", "space_science"], "unlocks": [], "bonus": {"research": 0.3}, "desc": "+30 % Forschungsgeschwindigkeit."},
	"mining_productivity_2": {"name": "Bergbau-Effizienz 2", "tier": 3, "cost": 150, "time": 25.0, "packs": ["red_science", "green_science", "blue_science"], "pre": ["mining_productivity", "space_science"], "unlocks": [], "bonus": {"mining": 0.25}, "desc": "Weitere +25 % Abbautempo."},
	"automation_2": {"name": "Automatisierung 2", "tier": 2, "cost": 120, "time": 15.0, "packs": ["red_science", "green_science"], "pre": ["automation", "advanced_electronics"], "unlocks": ["assembler_2"], "desc": "Montagemaschine Stufe 2: doppelt so schnell, vier Modulplätze. Einfach über eine alte Maschine bauen, das Rezept bleibt."},
	"automation_3": {"name": "Automatisierung 3", "tier": 3, "cost": 300, "time": 25.0, "packs": ["red_science", "green_science", "blue_science"], "pre": ["automation_2", "processors", "titanium_works"], "unlocks": ["assembler_3"], "desc": "Montagemaschine Stufe 3: viermal so schnell wie die erste, fünf Modulplätze. Braucht viel Strom."},
	"laser_mining": {"name": "Laserbohrer", "tier": 3, "cost": 200, "time": 25.0, "packs": ["red_science", "green_science", "blue_science"], "pre": ["electric_mining", "titanium_works", "space_science"], "unlocks": ["electric_drill_2"], "desc": "Der Laserbohrer fördert dreimal so schnell wie der Elektro-Bohrer und erreicht 9 × 9 Felder."},
	"weapons_2": {"name": "Handwaffen", "tier": 2, "cost": 60, "time": 15.0, "packs": ["red_science", "green_science"], "pre": ["military", "titanium_works"], "unlocks": ["shotgun", "titan_ammo"], "desc": "Schrotflinte für den Nahkampf und Titanmunition mit 80 % mehr Schaden – für alle Feuerwaffen und Geschütztürme."},
	"weapon_damage_1": {"name": "Waffenschaden 1", "tier": 2, "cost": 80, "time": 15.0, "packs": ["red_science", "green_science"], "pre": ["military", "logistic_science"], "unlocks": [], "bonus": {"waffen": 0.25}, "desc": "+25 % Schaden aller Handwaffen und Türme."},
	"weapon_damage_2": {"name": "Waffenschaden 2", "tier": 3, "cost": 150, "time": 20.0, "packs": ["red_science", "green_science", "blue_science"], "pre": ["weapon_damage_1", "space_science"], "unlocks": [], "bonus": {"waffen": 0.35}, "desc": "Weitere +35 % Schaden aller Handwaffen und Türme."},
	"laser_weapons": {"name": "Lasergewehr", "tier": 3, "cost": 150, "time": 20.0, "packs": ["red_science", "green_science", "blue_science"], "pre": ["laser_tech", "weapons_2", "space_science"], "unlocks": ["laser_rifle"], "desc": "Schießt weit und genau, braucht keine Munition und lädt sich von selbst wieder auf."},
	"rocketry": {"name": "Raketentechnik", "tier": 3, "cost": 180, "time": 20.0, "packs": ["red_science", "green_science", "blue_science"], "pre": ["weapons_2", "space_science"], "unlocks": ["rocket", "rocket_launcher", "missile_turret"], "desc": "Raketenwerfer und Raketenturm treffen alles im Umkreis von drei Feldern. Der Turm reicht 24 Felder weit."},
	"maintenance": {"name": "Wartung", "tier": 2, "cost": 40, "time": 10.0, "packs": ["red_science", "green_science"], "pre": ["logistic_science", "steel_processing"], "unlocks": ["service_station"], "desc": "Eine Wartungsstation schickt Pflegedrohnen zu abgenutzten Maschinen im Umkreis von 48 Feldern. Sie braucht nur Strom."},
	"build_drones": {"name": "Baudrohnen", "tier": 2, "cost": 120, "time": 15.0, "packs": ["red_science", "green_science"], "pre": ["batteries", "engines", "advanced_electronics"], "unlocks": ["drone_hub", "build_drone"], "desc": "Eine Drohnenzentrale baut im Umkreis von 40 Feldern alles, was vorgemerkt ist, repariert Schäden und bringt dir Teile aus deinen Lagern."},
	"circuit_logic": {"name": "Signaltechnik", "tier": 2, "cost": 50, "time": 15.0, "packs": ["red_science", "green_science"], "pre": ["automation", "logistic_science"], "unlocks": ["sensor", "logic_unit", "signal_lamp"], "desc": "Messfühler lesen Lager, Tanks, Speicher und Bänder aus und senden den Wert auf einem Kanal. Jede Maschine lässt sich über einen Kanal ein- und ausschalten."},
	# ---------- Stufe 4 ----------
	"orbital_tech": {"name": "Orbitaltechnik", "tier": 5, "cost": 400, "time": 30.0, "packs": ["red_science", "green_science", "blue_science"], "pre": ["navigation"], "unlocks": ["launch_pad", "probe"], "desc": "Die Startrampe schießt Forschungssonden ins All, die mit Sternen-Forschungspaketen zurückkehren. Von hier entsteht auch die Raumstation MORGENROT."},
	"navigation": {"name": "Navigationssysteme", "tier": 4, "cost": 300, "time": 30.0, "packs": ["red_science", "green_science", "blue_science"], "pre": ["processors", "thrusters", "energy_storage", "rocket_fuel_tech"], "unlocks": ["nav_computer"], "desc": "Der Navigationscomputer – braucht Xeno-Kristalle vom Rand der Karte."},
}

const TIER_NAMES := {1: "Stufe 1 – Grundlagen", 2: "Stufe 2 – Industrie", 3: "Stufe 3 – Raumfahrt", 4: "Stufe 4 – Heimreise", 5: "Stufe 5 – Orbit"}

# Benötigte Teile zur Reparatur des Raumschiffs (Reihenfolge = Anzeige)
const REPAIR := [
	["hull_plate", 50],
	["heat_shield", 25],
	["rocket_fuel", 20],
	["power_cell", 10],
	["thruster", 4],
	["nav_computer", 1],
]

# Schmelzrezepte (Ofen wählt automatisch)
var smelting := {
	"iron_ore": {"in": 1, "out": "iron_plate", "time": 3.2},
	"copper_ore": {"in": 1, "out": "copper_plate", "time": 3.2},
	"stone": {"in": 2, "out": "stone_brick", "time": 3.2},
	"titanium_ore": {"in": 2, "out": "titanium_plate", "time": 6.4},
	"iron_plate": {"in": 5, "out": "steel_plate", "time": 16.0},
}

# Weitere Maschinen, die ihr Rezept selbst am Eingelegten erkennen (wie ein Ofen)
const PROCESS := {
	"shredder": {
		"leaves": {"in": 4, "out": "mulch", "n": 2, "time": 2.0},
		"wood": {"in": 1, "out": "mulch", "n": 2, "time": 2.0},
	},
	"bale_press": {"mulch": {"in": 4, "out": "bio_brick", "n": 1, "time": 3.0}},
}


func process_table(type: String) -> Dictionary:
	return PROCESS.get(type, smelting)


# Gebäude: Größe, Strombedarf (kW), etc.
var buildings := {
	"belt": {"size": Vector2i(1, 1)},
	"inserter": {"size": Vector2i(1, 1), "power": 15.0},
	"burner_inserter": {"size": Vector2i(1, 1), "fuel_kw": 30.0},
	"long_inserter": {"size": Vector2i(1, 1), "power": 20.0},
	"fast_inserter": {"size": Vector2i(1, 1), "power": 45.0},
	"bulk_inserter": {"size": Vector2i(1, 1), "power": 90.0},
	"stack_inserter": {"size": Vector2i(1, 1), "power": 110.0},
	"burner_drill": {"size": Vector2i(2, 2), "fuel_kw": 150.0, "speed": 0.25},
	"electric_drill": {"size": Vector2i(3, 3), "power": 90.0, "speed": 0.5},
	"furnace": {"size": Vector2i(2, 2), "fuel_kw": 90.0, "speed": 1.0},
	"electric_furnace": {"size": Vector2i(2, 2), "power": 180.0, "speed": 2.0},
	"electric_furnace_2": {"size": Vector2i(2, 2), "power": 360.0, "speed": 4.0},
	"assembler": {"size": Vector2i(3, 3), "power": 150.0, "speed": 0.75},
	"assembler_2": {"size": Vector2i(3, 3), "power": 330.0, "speed": 1.5},
	"assembler_3": {"size": Vector2i(3, 3), "power": 750.0, "speed": 3.0},
	"electric_drill_2": {"size": Vector2i(3, 3), "power": 270.0, "speed": 1.5},
	"launch_pad": {"size": Vector2i(5, 5), "power": 900.0, "hp": 2500.0},
	"service_station": {"size": Vector2i(3, 3), "power": 150.0, "hp": 400.0},
	"drone_hub": {"size": Vector2i(3, 3), "power": 200.0, "hp": 600.0},
	"sensor": {"size": Vector2i(1, 1), "power": 2.0},
	"logic_unit": {"size": Vector2i(1, 1), "power": 2.0},
	"signal_lamp": {"size": Vector2i(1, 1), "power": 5.0},
	"missile_turret": {"size": Vector2i(2, 2), "hp": 700.0},
	"chest": {"size": Vector2i(1, 1)},
	"pole": {"size": Vector2i(1, 1)},
	"medium_pole": {"size": Vector2i(1, 1), "hp": 160.0},
	"big_pole": {"size": Vector2i(2, 2), "hp": 260.0},
	"substation": {"size": Vector2i(2, 2), "hp": 300.0},
	"power_switch": {"size": Vector2i(1, 1), "hp": 140.0},
	"accumulator": {"size": Vector2i(2, 2)},
	"fluid_tank": {"size": Vector2i(3, 3), "hp": 700.0},
	"pipe_tunnel": {"size": Vector2i(1, 1)},
	"pipe_riser": {"size": Vector2i(1, 1), "hp": 180.0},
	"belt_lift": {"size": Vector2i(1, 1), "hp": 220.0},
	"nuclear_reactor": {"size": Vector2i(4, 4), "hp": 1500.0},
	"rail_pylon": {"size": Vector2i(1, 1), "hp": 260.0},
	"rail_station": {"size": Vector2i(4, 3), "power": 300.0, "hp": 900.0},
	"truck_station": {"size": Vector2i(3, 3), "power": 80.0, "hp": 600.0},
	"drone_port": {"size": Vector2i(3, 3), "power": 150.0, "hp": 500.0},
	"recycler": {"size": Vector2i(3, 3), "power": 200.0, "hp": 500.0},
	"steam_turbine": {"size": Vector2i(4, 2), "supply": 9000.0, "hp": 500.0},
	"generator": {"size": Vector2i(2, 3), "supply": 900.0},
	"wind_turbine": {"size": Vector2i(2, 2), "supply": 200.0},
	"shredder": {"size": Vector2i(2, 2), "power": 60.0, "speed": 1.0},
	"bale_press": {"size": Vector2i(2, 2), "power": 90.0, "speed": 1.0},
	"fermenter": {"size": Vector2i(3, 3), "power": 80.0, "speed": 1.0},
	"bio_plant": {"size": Vector2i(2, 3), "supply": 1200.0},
	"solar_panel": {"size": Vector2i(3, 3), "supply": 60.0},
	"ship": {"size": Vector2i(6, 4)},
	"lab": {"size": Vector2i(3, 3), "power": 60.0},
	"fast_belt": {"size": Vector2i(1, 1)},
	"express_belt": {"size": Vector2i(1, 1)},
	"hyper_belt": {"size": Vector2i(1, 1)},
	"splitter": {"size": Vector2i(1, 2)},
	"fast_splitter": {"size": Vector2i(1, 2)},
	"express_splitter": {"size": Vector2i(1, 2)},
	"hyper_splitter": {"size": Vector2i(1, 2)},
	"underground_belt": {"size": Vector2i(1, 1)},
	"fast_underground_belt": {"size": Vector2i(1, 1)},
	"express_underground_belt": {"size": Vector2i(1, 1)},
	"hyper_underground_belt": {"size": Vector2i(1, 1)},
	"vertical_belt": {"size": Vector2i(1, 1), "hp": 180.0},
	"fast_vertical_belt": {"size": Vector2i(1, 1), "hp": 180.0},
	"express_vertical_belt": {"size": Vector2i(1, 1), "hp": 220.0},
	"hyper_vertical_belt": {"size": Vector2i(1, 1), "hp": 260.0},
	"container": {"size": Vector2i(4, 3), "hp": 600.0},
	"hypertube": {"size": Vector2i(2, 2), "power": 250.0},
	"hypertube_pylon": {"size": Vector2i(1, 1)},
	"teleport_belt": {"size": Vector2i(1, 1), "power": 120.0},
	"radar": {"size": Vector2i(2, 2), "power": 80.0},
	"pipe": {"size": Vector2i(1, 1)},
	"wall": {"size": Vector2i(1, 1), "hp": 350.0},
	"gun_turret": {"size": Vector2i(2, 2), "hp": 400.0},
	"laser_turret": {"size": Vector2i(2, 2), "hp": 500.0, "power": 20.0},
	"lightning_rod": {"size": Vector2i(1, 1), "hp": 200.0},
	"rover": {"size": Vector2i(2, 2), "hp": 300.0},
	"offshore_pump": {"size": Vector2i(1, 1)},
	"boiler": {"size": Vector2i(2, 2), "fuel_kw": 1800.0},
	"steam_engine": {"size": Vector2i(3, 2), "supply": 900.0},
	"pumpjack": {"size": Vector2i(3, 3), "power": 90.0},
	"oil_refinery": {"size": Vector2i(5, 5), "power": 420.0, "speed": 1.0},
	"chemical_plant": {"size": Vector2i(3, 3), "power": 210.0, "speed": 1.0},
	"centrifuge": {"size": Vector2i(3, 3), "power": 350.0, "speed": 1.0},
}

# Schnellleiste: Startbelegung (die ersten HOTBAR_BASE Plätze), Plätze wachsen mit der Forschung
const HOTBAR_BASE := 6
const HOTBAR_MAX := 12
const HOTBAR_PER_TECHS := 3
const HOTBAR := ["belt", "burner_inserter", "burner_drill", "furnace", "chest", "inserter",
	"lab", "pole", "generator", "electric_drill", "assembler", "fast_belt"]

# Reihenfolge im Handwerksmenü
const CRAFT_ORDER := ["belt", "fast_belt", "express_belt", "hyper_belt", "splitter", "fast_splitter", "express_splitter", "hyper_splitter",
	"underground_belt", "fast_underground_belt", "express_underground_belt", "hyper_underground_belt", "vertical_belt", "fast_vertical_belt", "express_vertical_belt", "hyper_vertical_belt", "belt_lift", "teleport_belt", "hypertube", "hypertube_pylon", "truck_station", "truck", "rail_pylon", "rail_station", "rail_train", "rail_wagon", "drone_port", "cargo_drone", "radar",
	"pistol", "machine_gun", "shotgun", "laser_rifle", "rocket_launcher", "ammo", "titan_ammo", "rocket", "wall", "gun_turret", "laser_turret", "missile_turret", "lightning_rod", "service_station", "drone_hub", "build_drone", "sensor", "logic_unit", "signal_lamp",
	"rover", "jetpack", "jetpack_2", "jetpack_3", "exoskeleton", "shield_module", "night_vision", "reach_module",
	"offshore_pump", "boiler", "steam_engine", "pumpjack", "oil_refinery", "chemical_plant", "centrifuge", "burner_inserter", "inserter", "long_inserter", "fast_inserter", "bulk_inserter", "stack_inserter",
	"burner_drill", "electric_drill", "electric_drill_2", "furnace", "electric_furnace", "electric_furnace_2", "assembler", "assembler_2", "assembler_3", "recycler", "lab", "chest", "container",
	"pole", "medium_pole", "big_pole", "substation", "power_switch", "accumulator", "generator", "wind_turbine", "solar_panel", "nuclear_reactor", "steam_turbine", "fuel_rod", "fluid_tank", "pipe_tunnel", "pipe_riser", "shredder", "bale_press", "fermenter", "bio_plant", "brush_cutter", "iron_gear", "copper_cable", "circuit", "pipe",
	"red_science", "green_science", "blue_science", "speed_module", "speed_module_2", "speed_module_3",
	"efficiency_module", "efficiency_module_2", "efficiency_module_3", "productivity_module", "productivity_module_2", "productivity_module_3",
	"battery", "engine_unit", "advanced_circuit", "processing_unit", "hull_plate", "heat_shield", "rocket_fuel",
	"thruster", "power_cell", "nav_computer", "launch_pad", "probe"]

# Aus dem Wrack geborgen
const START_INVENTORY := {"iron_plate": 24, "burner_drill": 2, "furnace": 2, "wood": 10, "ammo": 20, "pistol": 1}
const START_INVENTORY_SURVIVAL := {"iron_plate": 8, "wood": 6, "ammo": 20, "pistol": 1}


# Handwaffen: Schaden je Schuss, Schussabstand (s), Reichweite (Felder), Streuung (rad)
const WEAPONS := {
	"pistol": {"dmg": 11.0, "cd": 0.38, "range": 12.0, "spread": 0.02, "mun": "ammo"},
	"machine_gun": {"dmg": 7.0, "cd": 0.09, "range": 14.0, "spread": 0.06, "mun": "ammo"},
	"shotgun": {"dmg": 9.0, "cd": 0.85, "range": 9.0, "spread": 0.16, "mun": "ammo", "kugeln": 8, "kraft": 1.0},
	"laser_rifle": {"dmg": 24.0, "cd": 0.22, "range": 20.0, "spread": 0.004, "akku": 25, "laden": 3.0},
	"rocket_launcher": {"dmg": 110.0, "cd": 1.5, "range": 22.0, "spread": 0.01, "mun": "rocket", "radius": 3.0, "kraft": 1.4},
}


# Module für Produktionsgebäude: Anteile, die sich je Modul aufaddieren. tempo = Arbeitstempo, strom = Verbrauch
# (bei Brennern Brennstoff), gratis = zusätzliche Erzeugnisse ohne weitere Zutaten
const MODULE := {
	"speed_module": {"art": "tempo", "stufe": 1, "tempo": 0.30, "strom": 0.40},
	"speed_module_2": {"art": "tempo", "stufe": 2, "tempo": 0.60, "strom": 0.70},
	"speed_module_3": {"art": "tempo", "stufe": 3, "tempo": 1.00, "strom": 1.10},
	"efficiency_module": {"art": "effizienz", "stufe": 1, "strom": -0.25},
	"efficiency_module_2": {"art": "effizienz", "stufe": 2, "strom": -0.45},
	"efficiency_module_3": {"art": "effizienz", "stufe": 3, "strom": -0.70},
	"productivity_module": {"art": "gratis", "stufe": 1, "gratis": 0.05, "tempo": -0.05, "strom": 0.30},
	"productivity_module_2": {"art": "gratis", "stufe": 2, "gratis": 0.09, "tempo": -0.08, "strom": 0.50},
	"productivity_module_3": {"art": "gratis", "stufe": 3, "gratis": 0.15, "tempo": -0.12, "strom": 0.80},
}
const MODUL_FARBE := {"tempo": Color(0.25, 0.62, 1.0), "effizienz": Color(0.30, 1.0, 0.38), "gratis": Color(1.0, 0.42, 0.14)}
# Maschinen, die abgenutzt langsamer arbeiten (dazu alle Greifarme). Kraftwerke bleiben außen vor, damit nicht das ganze
# Netz einbricht.
const VERSCHLEISS := {"burner_drill": 1, "electric_drill": 1, "electric_drill_2": 1, "furnace": 1, "electric_furnace": 1, "electric_furnace_2": 1,
	"assembler": 1, "assembler_2": 1, "assembler_3": 1, "lab": 1, "pumpjack": 1, "oil_refinery": 1, "chemical_plant": 1, "centrifuge": 1,
	"shredder": 1, "bale_press": 1, "fermenter": 1, "recycler": 1}
const MODUL_PLAETZE := {"burner_drill": 1, "electric_drill": 3, "electric_drill_2": 4, "assembler_2": 4, "assembler_3": 5, "furnace": 1, "electric_furnace": 2, "electric_furnace_2": 3, "assembler": 3, "lab": 3, "pumpjack": 2, "oil_refinery": 3,
	"chemical_plant": 3, "centrifuge": 3, "shredder": 2, "bale_press": 2, "fermenter": 2}


## Wirkung in Worten: „+30 % Tempo, +40 % Verbrauch“
func modul_text(m: Dictionary, trenner := ", ") -> String:
	var t := []
	for e in [["tempo", "Tempo"], ["gratis", "Gratis-Erzeugnisse"], ["strom", "Verbrauch"]]:
		var v := float(m.get(e[0], 0.0))
		if absf(v) > 0.0005:
			t.append("%s%d %% %s" % ["+" if v > 0 else "−", roundi(absf(v) * 100), e[1]])
	return trenner.join(t)


# Raumanzug-Module (4 Plätze)
const SUIT_SLOTS := 4
const SUIT_MODULES := {
	"exoskeleton": "+35 % Lauftempo",
	"shield_module": "Schild: fängt 60 Schaden ab, lädt sich wieder auf",
	"titanium_armor": "Titanpanzerung: 40 % weniger Schaden",
	"night_vision": "Nachts deutlich bessere Sicht",
	"reach_module": "+3 Felder Bau- und Abbaureichweite",
	"jetpack": "Fliegen: 4 Sekunden Schub – springen und in der Luft weiter halten",
	"jetpack_2": "Fliegen: 10 Sekunden Schub – springen und in der Luft weiter halten",
	"jetpack_3": "Fliegen: 25 Sekunden Schub – springen und in der Luft weiter halten",
}

## Jetpacks: Schubdauer (s), Zeit zum Füllen am Boden (s), Steigtempo und Flugtempo, Höhe über dem Boden (Kacheln)
const JETS := {
	"jetpack": {"stufe": 1, "zeit": 4.0, "laden": 3.0, "steig": 2.5, "tempo": 1.15, "hoch": 9.0},
	"jetpack_2": {"stufe": 2, "zeit": 10.0, "laden": 4.5, "steig": 3.1, "tempo": 1.35, "hoch": 13.0},
	"jetpack_3": {"stufe": 3, "zeit": 25.0, "laden": 6.0, "steig": 3.8, "tempo": 1.6, "hoch": 18.0},
}

const ROLES := {
	"": "Keine Rolle",
	"builder": "Bauleiter (+2 Reichweite)",
	"logistics": "Logistiker (+25 % Handwerkstempo)",
	"defender": "Verteidiger (+50 % Waffenschaden)",
	"explorer": "Entdecker (+15 % Tempo)",
}


func start_inventory(mode: String) -> Dictionary:
	return (START_INVENTORY_SURVIVAL if mode == "survival" else START_INVENTORY).duplicate()

# Ziele / Meilensteine
const GOALS := [
	{"item": "iron_ore", "count": 10, "text": "Laufe zum Eisenerz und baue 10 Erz ab (Leertaste oder Rechtsklick halten)"},
	{"item": "survey_start", "count": 1, "text": "Die übrigen Bodenschätze liegen verborgen: Schicke den Sonar-Roboter los – AURORA anklicken oder [J]"},
	{"item": "iron_plate", "count": 50, "text": "Schmelze 50 Eisenplatten – Bohrer auf Erz, Ofen davor, Brennstoff rein"},
	{"item": "copper_plate", "count": 30, "text": "Schmelze 30 Kupferplatten"},
	{"item": "lab", "count": 1, "text": "Baue ein Labor (Schaltkreise, Zahnräder, Bänder) und stelle es auf"},
	{"item": "power", "count": 1, "text": "Strom fürs Labor: Kohlegenerator bauen (ab Start verfügbar) und mit [C] Kabel zum Labor ziehen, über Strommasten oder direkt daneben stellen"},
	{"item": "research_automation", "count": 1, "text": "Erforsche Automatisierung: rote Pakete ins Labor, Forschung wählen [T]"},
	{"item": "research_steel_processing", "count": 1, "text": "Erforsche Stahlverarbeitung"},
	{"item": "green_science", "count": 20, "text": "Stelle 20 grüne Logistik-Pakete her"},
	{"item": "hull_plate", "count": 10, "text": "Fertige 10 Rumpfplatten und bring sie zum Schiff"},
	{"item": "blue_science", "count": 20, "text": "Produziere 20 blaue Raumfahrt-Pakete"},
	{"item": "research_navigation", "count": 1, "text": "Erforsche die Navigationssysteme"},
	{"item": "ship_repaired", "count": 1, "text": "Repariere die Raumfähre AURORA vollständig"},
	{"item": "aurora_start", "count": 1, "text": "Bereit zum Abheben: AURORA anklicken und starten"},
	{"item": "research_orbital_tech", "count": 1, "text": "Der Heimweg ist frei. Bau etwas, das bleibt: Erforsche die Orbitaltechnik"},
	{"item": "launch_pad", "count": 1, "text": "Fertige eine Startrampe und stelle sie auf"},
	{"item": "probe_start", "count": 1, "text": "Starte eine Forschungssonde von der Startrampe"},
	{"item": "star_science", "count": 200, "text": "Sammle 200 Sternen-Forschungspakete aus zurückgekehrten Sonden"},
	{"item": "station_1", "count": 1, "text": "Bringe das erste Modul der Raumstation MORGENROT in den Orbit"},
	{"item": "endlos", "count": 1, "text": "Schließe eine Endlos-Technologie ab"},
	{"item": "station_3", "count": 1, "text": "Baue die Raumstation auf drei Module aus"},
	{"item": "station_5", "count": 1, "text": "Vollende die Raumstation MORGENROT"},
]


func item_name(id: String) -> String:
	if items.has(id):
		return items[id]["name"]
	return id


## Wer darf einen Rohstoff abbauen? who = "hand", "burner", "electric"
func res_minable(rt: int, who: String) -> bool:
	if rt == 0 or rt == RES_OIL:
		return false
	if rt == RES_CRYSTAL or rt == RES_URANIUM:
		return who == "electric"
	return true


## Rezepte, die eine Maschine herstellen kann (Montagemaschine: alles ohne eigene Maschine)
func machine_recipes(machine: String) -> Array:
	var r := []
	if machine in ASSEMBLERS:
		for id in CRAFT_ORDER:
			if recipes.has(id) and not recipes[id].has("machine") and not HAND_SMELT.has(id):
				r.append(id)
		if heimat:
			r += Heimat.RECIPES.keys().filter(func(q): return not Heimat.RECIPES[q].has("machine"))
		return r + ALT.keys()
	for id in MACHINE_RECIPES:
		if MACHINE_RECIPES[id]["machine"] == machine:
			r.append(id)
	if heimat:
		r += Heimat.RECIPES.keys().filter(func(q): return Heimat.RECIPES[q].get("machine", "") == machine)
	return r


## Maschinen, an denen man ein Rezept wählt
const REZEPTER := ["assembler", "assembler_2", "assembler_3", "oil_refinery", "chemical_plant", "centrifuge", "fermenter", "greenhouse", "field"]


## Was kommt bei einem Rezept heraus? (die Kennung selbst, außer bei weiteren Rezepten für denselben Gegenstand)
func produkt(rid: String) -> String:
	return recipes[rid].get("gibt", rid) if recipes.has(rid) else rid


## Endlos-Technologien: Jede Stufe kostet mehr als die vorige und bringt immer denselben Zuwachs
const ENDLOS := {
	"bergbau": {"name": "Bergbau-Effizienz", "ab": 3, "pre": "mining_productivity_2", "bonus": {"mining": 0.10}, "cost": 150, "desc": "+10 % Fördertempo aller Bohrer und Ölpumpen."},
	"forschung": {"name": "Forschungstempo", "ab": 4, "pre": "research_speed_3", "bonus": {"research": 0.15}, "cost": 150, "desc": "+15 % Forschungsgeschwindigkeit."},
	"greifer": {"name": "Greifarm-Tempo", "ab": 2, "pre": "inserter_speed", "bonus": {"inserter": 0.10}, "cost": 150, "desc": "+10 % Tempo aller Greifarme."},
	"waffen": {"name": "Waffenschaden", "ab": 3, "pre": "weapon_damage_2", "bonus": {"waffen": 0.20}, "cost": 150, "desc": "+20 % Schaden aller Handwaffen und Türme."},
	"drohnen": {"name": "Drohnentempo", "ab": 1, "pre": "build_drones", "bonus": {"drohnen": 0.20}, "cost": 100, "desc": "+20 % Flugtempo aller Bau- und Frachtdrohnen."},
	"fertigung": {"name": "Fertigungstempo", "ab": 1, "pre": "automation_3", "bonus": {"tempo": 0.05}, "cost": 250, "desc": "+5 % Arbeitstempo aller Maschinen mit Modulplätzen."},
}
const ENDLOS_MAX := 60


static func endlos_id(k: String, n: int) -> String:
	return "endlos_%s_%d" % [k, n]


func _endlos_bauen() -> void:
	for k in ENDLOS:
		var e: Dictionary = ENDLOS[k]
		for n in range(1, ENDLOS_MAX + 1):
			TECHS[endlos_id(k, n)] = {"name": "%s %d" % [e["name"], int(e["ab"]) + n - 1], "tier": 6, "cost": int(round(float(e["cost"]) * pow(1.25, n - 1) / 10.0)) * 10, "time": 30.0,
				"packs": PACKS.duplicate(), "pre": [e["pre"], "orbital_tech"] if n == 1 else [endlos_id(k, n - 1)], "unlocks": [], "bonus": e["bonus"], "desc": e["desc"], "endlos": k, "n": n}


## Alternative Rezepte: Jeder Datenkern aus einem Wrackteil schaltet eines davon frei
const ALT := {
	"alt_gear": {"name": "Gestanzte Zahnräder", "gibt": "iron_gear", "icon": "iron_gear", "in": {"steel_plate": 1}, "out": 6, "time": 1.0, "alt": true},
	"alt_cable": {"name": "Eisenkabel", "gibt": "copper_cable", "icon": "copper_cable", "in": {"iron_plate": 1}, "out": 2, "time": 0.5, "alt": true},
	"alt_circuit": {"name": "Keramik-Schaltkreis", "gibt": "circuit", "icon": "circuit", "in": {"copper_cable": 4, "stone_brick": 1, "iron_plate": 1}, "out": 2, "time": 1.0, "alt": true},
	"alt_steel": {"name": "Kohlenstoffstahl", "gibt": "steel_plate", "icon": "steel_plate", "in": {"iron_plate": 3, "coal": 2}, "out": 1, "time": 3.0, "alt": true},
	"alt_plastic": {"name": "Pflanzenkunststoff", "gibt": "plastic_bar", "icon": "plastic_bar", "in": {"mulch": 6, "coal": 1}, "out": 2, "time": 2.0, "alt": true},
	"alt_battery": {"name": "Trockenbatterie", "gibt": "battery", "icon": "battery", "in": {"iron_plate": 2, "copper_plate": 2, "coal": 3}, "out": 1, "time": 5.0, "alt": true},
	"alt_engine": {"name": "Gegossene Motoreinheit", "gibt": "engine_unit", "icon": "engine_unit", "in": {"steel_plate": 2, "titanium_plate": 1, "circuit": 1}, "out": 2, "time": 10.0, "hand": false, "alt": true},
	"alt_advanced": {"name": "Kristall-Schaltkreis", "gibt": "advanced_circuit", "icon": "advanced_circuit", "in": {"circuit": 3, "cryo_ice": 2, "copper_cable": 4}, "out": 2, "time": 9.0, "hand": false, "alt": true},
	"alt_processing": {"name": "Sporen-Prozessor", "gibt": "processing_unit", "icon": "processing_unit", "in": {"advanced_circuit": 1, "circuit": 8, "glow_spore": 4}, "out": 1, "time": 10.0, "hand": false, "alt": true},
	"alt_fuel": {"name": "Bio-Treibstoffzelle", "gibt": "rocket_fuel", "icon": "rocket_fuel", "in": {"bio_brick": 10, "sulfur": 4}, "out": 1, "time": 10.0, "hand": false, "alt": true},
	"alt_hull": {"name": "Titan-Verbundplatte", "gibt": "hull_plate", "icon": "hull_plate", "in": {"titanium_plate": 2, "plastic_bar": 3}, "out": 2, "time": 4.0, "alt": true},
	"alt_ammo": {"name": "Gepresste Munition", "gibt": "ammo", "icon": "ammo", "in": {"steel_plate": 1, "coal": 1}, "out": 25, "time": 2.0, "alt": true},
}

## Raumstation MORGENROT: fünf Module, jedes bringt allen Fabriken etwas
const STATION := [
	{"name": "Andockknoten", "in": {"steel_plate": 500, "hull_plate": 100, "circuit": 300, "rocket_fuel": 20}, "bonus": {"tempo": 0.05}, "text": "+5 % Arbeitstempo aller Maschinen"},
	{"name": "Solarflügel", "in": {"titanium_plate": 300, "copper_cable": 1000, "advanced_circuit": 150, "rocket_fuel": 30}, "bonus": {"solar": 1.0}, "text": "Solarmodule liefern doppelt so viel Strom"},
	{"name": "Orbitallabor", "in": {"processing_unit": 100, "hull_plate": 200, "blue_science": 200, "rocket_fuel": 40}, "bonus": {"research": 0.5}, "text": "+50 % Forschungstempo"},
	{"name": "Fertigungsring", "in": {"engine_unit": 300, "titanium_plate": 500, "advanced_circuit": 400, "rocket_fuel": 60}, "bonus": {"gratis": 0.10}, "text": "Alle Maschinen mit Modulplätzen fertigen 10 % gratis dazu"},
	{"name": "Leuchtfeuer", "in": {"processing_unit": 300, "power_cell": 40, "xeno_crystal": 60, "star_science": 500, "rocket_fuel": 100}, "bonus": {"tempo": 0.15}, "text": "+15 % Arbeitstempo. Ein Funkfeuer, das man bis nach Hause sieht"},
]
const SONDE_PAKETE := 100         # Sternenpakete je zurückgekehrter Sonde

# Tauschangebote des Verwerters: [Gegenstand, Anzahl, Wertmarken]
const TAUSCH := [["stone_brick", 200, 1], ["iron_gear", 100, 1], ["steel_plate", 80, 2], ["circuit", 100, 2], ["glow_spore", 60, 1], ["titanium_plate", 80, 2], ["advanced_circuit", 40, 3], ["battery", 60, 2],
	["engine_unit", 30, 2], ["speed_module", 1, 1], ["efficiency_module", 1, 1], ["productivity_module", 1, 1], ["processing_unit", 10, 5], ["cryo_ice", 60, 1], ["uranium_ore", 100, 2], ["xeno_crystal", 5, 3]]
var _wert := {}


## Wert eines Gegenstands aus dem, was in ihm steckt (Eisenplatte ≈ 1)
func wert(id: String) -> float:
	if _wert.has(id):
		return _wert[id]
	_wert[id] = 0.5                 # falls sich Rezepte im Kreis drehen
	var roh := {"iron_ore": 0.7, "copper_ore": 0.7, "stone": 0.4, "coal": 0.6, "titanium_ore": 1.6, "uranium_ore": 3.0, "sulfur": 1.5, "plastic_bar": 2.0, "solid_fuel": 2.0, "xeno_crystal": 60.0, "cryo_ice": 3.0, "glow_spore": 2.0, "wood": 0.8, "leaves": 0.1, "water": 0.0, "enriched_uranium": 40.0, "spent_rod": 1.0, "data_core": 120.0, "star_science": 25.0}
	var w := 0.5
	if roh.has(id):
		w = roh[id]
	elif recipes.has(id) and not HAND_SMELT.has(id):
		w = 0.0
		for k in recipes[id]["in"]:
			w += wert(k) * float(recipes[id]["in"][k])
		w = w * 1.1 / maxf(1.0, float(recipes[id]["out"])) + float(recipes[id]["time"]) * 0.05
	else:
		for k in smelting:
			if smelting[k]["out"] == id:
				w = wert(k) * float(smelting[k]["in"]) * 1.2 + 0.1
		for m in PROCESS:
			for k in PROCESS[m]:
				if PROCESS[m][k]["out"] == id:
					w = wert(k) * float(PROCESS[m][k]["in"]) * 1.1 / float(PROCESS[m][k]["n"])
	_wert[id] = w
	return w


## Punkte für die n-te Wertmarke
func marken_preis(n: int) -> float:
	return 400.0 * (1.0 + 0.08 * n)


func recipe_name(id: String) -> String:
	if recipes.has(id) and recipes[id].has("name"):
		return recipes[id]["name"]
	return item_name(id)


func recipe_icon(id: String) -> String:
	if recipes.has(id) and recipes[id].has("icon"):
		return recipes[id]["icon"]
	return id


func fluid_name(f: String) -> String:
	return FLUIDS[f]["name"] if FLUIDS.has(f) else f


func is_building(id: String) -> bool:
	return buildings.has(id)


## Felsige Deko (liefert Stein); alles andere sind Bäume und Pflanzen (Holz)
const DECO_ROCKS := [4, 5, 8, 11, 13]

## Unterholz: ab dieser Nummer Farne, Sträucher, Gräser. Man läuft hindurch, und beim Bauen verschwindet es von selbst.
const BUSCH := 17
## Nummer -> [Name, Blätter, Holz, Beute dazu (Anteil in %)]
const BUSCH_ART := {
	17: ["Farn", 3, 0], 18: ["Riesenblatt", 5, 0], 19: ["Strauch", 4, 1], 20: ["Blütenstrauch", 3, 1], 21: ["Beerenstrauch", 2, 1, "berry", 70],
	22: ["Hohes Gras", 2, 0], 23: ["Schilf", 3, 0],
	24: ["Steppengras", 1, 0], 25: ["Dornbusch", 1, 2, "thorn_fruit", 20], 26: ["Feueragave", 4, 0],
	27: ["Reifgras", 1, 0], 28: ["Reifbusch", 2, 1, "frost_berry", 20],
	29: ["Glutstrauch", 0, 2], 30: ["Glutfarn", 3, 0],
	31: ["Leuchtfarn", 3, 0, "glow_spore", 25], 32: ["Aderblatt", 4, 0], 33: ["Pilzbüschel", 1, 0, "glow_spore", 60],
}


func deco_is_busch(v: int) -> bool:
	return v >= BUSCH and v != 255


## Versperrt den Weg und den Bauplatz (Bäume, Felsen); durch Unterholz kommt man einfach durch
func deco_fest(v: int) -> bool:
	return v < BUSCH


func deco_name(v: int) -> String:
	if BUSCH_ART.has(v):
		return BUSCH_ART[v][0]
	return "Baum" if deco_is_tree(v) else "Felsen"


func deco_yield(v: int) -> Dictionary:
	if BUSCH_ART.has(v):
		var a: Array = BUSCH_ART[v]
		var y := {}
		if a[1] > 0:
			y["leaves"] = a[1]
		if a[2] > 0:
			y["wood"] = a[2]
		return y
	if v == 11:
		return {"cryo_ice": 3, "stone": 5}
	if v >= 14:
		return {"wood": 3, "glow_spore": 2}
	if not deco_is_tree(v):
		return {"stone": 20}
	return {"wood": 4, "leaves": 6} if v < 4 else ({"wood": 4} if v == 12 else {"wood": 4, "leaves": 2})


## Früchte, die beim Fällen mitunter abfallen: Lieblingsfutter der Tiere
func deco_fruit(v: int) -> String:
	if BUSCH_ART.has(v):
		return BUSCH_ART[v][3] if BUSCH_ART[v].size() > 3 else ""
	if v in [6, 7]:
		return "thorn_fruit"
	if v == 9:
		return "frost_berry"
	return "berry" if v in [0, 1, 2, 3] else ""


func deco_fruit_chance(v: int) -> int:
	return BUSCH_ART[v][4] if BUSCH_ART.has(v) and BUSCH_ART[v].size() > 4 else 45


func deco_is_tree(v: int) -> bool:
	return v < BUSCH and not (v in DECO_ROCKS)


# Ab Weltgenerator 3 sind Gebäude rund 50 bis 75 % und die AURORA 75 % größer. Alte Welten behalten ihre Maße.
# Bohrer bleiben klein: Sie stehen dicht an dicht auf dem Erz und nehmen sonst zu viel Platz weg. Alle Maße sind ungerade,
# damit Bänder genau mittig an den Ausgang passen.
const BIG := {2: 3, 3: 5, 4: 7, 5: 7}
const SHIP_BIG := Vector2i(11, 7)
## Schon im Maß der Figuren entworfen, wachsen nicht mit
const WIE_GEBAUT := ["road", "car", "car_park", "bus_stop", "bus_depot", "park", "cafe", "market", "freight_yard", "apartment", "monument", "ferris_wheel", "ark"]
var big := false
var _orig_size := {}


## Maßstab der AURORA. Das Wrack ragt weit über seine eigentliche Stellfläche hinaus: SCHIFF_FELD ist der Platz, den es
## wirklich einnimmt, gemessen ab der Kachel in seiner Mitte. Gilt in allen Welten, auch in denen der ersten
## Kartenfassungen. Nur die HELIOS aus „Neue Heimat“ bleibt etwas kleiner.
const SCHIFF_K := 2.0
const SCHIFF_FELD := Rect2i(-8, -4, 14, 9)


func schiff_gross() -> bool:
	return not heimat


func schiff_k() -> float:
	return SCHIFF_K if schiff_gross() else 1.75


## So viele Kacheln vor der Schiffsmitte steht man davor
func schiff_vor() -> float:
	return 6.0 if schiff_gross() else 4.9


func schiff_feld(mitte: Vector2) -> Rect2i:
	return Rect2i(Vector2i(mitte.floor()) + SCHIFF_FELD.position, SCHIFF_FELD.size)


func set_scale(gen: int) -> void:
	if _orig_size.is_empty():
		for id in buildings:
			_orig_size[id] = buildings[id]["size"]
	big = gen >= 3
	for id in buildings:
		var s: Vector2i = _orig_size[id]
		if big:
			if id == "ship":
				s = SHIP_BIG
			elif not is_splitter(id) and not is_drill(id) and not id in ["rover", "container"] and not id in WIE_GEBAUT and s != Vector2i.ONE:
				s = Vector2i(BIG[s.x], BIG[s.y])
			elif id == "burner_drill":
				s = Vector2i(3, 3)
		buildings[id]["size"] = s


## Frühere Bohrergröße in großen Welten; gilt nur noch für alte Bohrer, deren Anschlüsse sonst abreißen würden
func old_drill_size(id: String) -> Vector2i:
	return Vector2i(5, 5) if id.begins_with("electric_drill") else Vector2i(3, 3)


## So viele Felder reicht der Abbaubereich über den Bohrer hinaus
func drill_ring(id: String) -> int:
	if id == "electric_drill_2":
		return 3 if big else 2
	if id == "electric_drill":
		return 2 if big else 1
	return 1 if big else 0


## Maße vor der Umstellung auf mittige Anschlüsse; Gebäude aus alten Spielständen behalten sie
const FRUEHER := {"burner_drill": Vector2i(2, 2), "container": Vector2i(3, 2)}


func frueher(id: String, dir: int) -> Vector2i:
	if not FRUEHER.has(id):
		return building_size(id, dir)
	var s: Vector2i = FRUEHER[id]
	return s if dir % 2 == 0 else Vector2i(s.y, s.x)


## Kachel vor der Mitte der Vorderseite
static func front(p: Vector2i, s: Vector2i, dir: int) -> Vector2i:
	match dir:
		0: return Vector2i(p.x + s.x, p.y + (s.y - 1) / 2)
		1: return Vector2i(p.x + s.x / 2, p.y + s.y)
		2: return Vector2i(p.x - 1, p.y + s.y / 2)
		_: return Vector2i(p.x + (s.x - 1) / 2, p.y - 1)


## So weit rückt ein Gebäude mit früheren Maßen, wenn es in heutiger Größe an dieselbe Ausgabekachel gestellt wird
func versatz(id: String, dir: int, alt := Vector2i.ZERO) -> Vector2i:
	return front(Vector2i.ZERO, alt if alt != Vector2i.ZERO else frueher(id, dir), dir) - front(Vector2i.ZERO, building_size(id, dir), dir)


## Größe in heutigen Welten, auch wenn gerade eine alte läuft
func gross_size(id: String) -> Vector2i:
	var s := orig_size(id)
	if id == "burner_drill":
		return Vector2i(3, 3)
	if is_drill(id) or id == "container" or id in WIE_GEBAUT or s == Vector2i.ONE:
		return s
	return Vector2i(BIG[s.x], BIG[s.y])


func orig_size(id: String) -> Vector2i:
	return _orig_size.get(id, buildings[id]["size"])


func building_size(id: String, dir: int) -> Vector2i:
	var s: Vector2i = buildings[id]["size"]
	if dir == 1 or dir == 3:
		return Vector2i(s.y, s.x)
	return s


var tech_of := {}   # Rezept -> Technologie, die es freischaltet

const Heimat := preload("res://scripts/heimat/daten.gd")
var heimat := false                  # läuft gerade eine Welt im Modus „Neue Heimat“?
var schiff := "AURORA"               # Name des eigenen Schiffs
var ziele: Array = GOALS


## Inhalte des Spielmodus „Neue Heimat“ ein- oder ausblenden
func heimat_setzen(an: bool) -> void:
	if an == heimat:
		return
	heimat = an
	schiff = "HELIOS" if an else "AURORA"
	items["ship"]["name"] = "Raumfähre " + schiff
	for c in CRAFT_CATS:
		if c[0] in ["AURORA", "Raumfahrt"]:
			c[0] = "Raumfahrt" if an else "AURORA"
	ziele = GOALS.slice(0, Heimat.GEMEINSAM) + Heimat.ZIELE if an else GOALS
	for k in Heimat.RECIPES:
		if an:
			recipes[k] = Heimat.RECIPES[k].duplicate(true)
		else:
			recipes.erase(k)
	for t in Heimat.TECHS:
		if an:
			TECHS[t] = Heimat.TECHS[t].duplicate(true)
		else:
			TECHS.erase(t)
		for r in Heimat.TECHS[t]["unlocks"]:
			if an:
				tech_of[r] = t
			else:
				tech_of.erase(r)
	if an:
		CRAFT_CATS.insert(CRAFT_CATS.size() - 1, gruppe(Heimat.GRUPPE))
	else:
		CRAFT_CATS = CRAFT_CATS.filter(func(c): return c[0] != Heimat.GRUPPE[0])
	_rang = {}


## Gehört der Gegenstand in die laufende Welt? Sachen aus „Neue Heimat“ tauchen sonst nirgends auf
func gibt_es(id: String) -> bool:
	return heimat or not Heimat.ITEMS.has(id)


func _ready() -> void:
	items.merge(Heimat.ITEMS.duplicate(true))
	buildings.merge(Heimat.BUILDINGS.duplicate(true))
	for k in FLAT_BELTS + TUNNELS + VERTICALS + ["teleport_belt", "belt_lift"]:
		_belts[k] = true
	for k in EXTRA_RECIPES:
		recipes[k] = EXTRA_RECIPES[k]
	for k in HAND_SMELT:
		recipes[k] = HAND_SMELT[k]
	for k in MACHINE_RECIPES:
		var r: Dictionary = MACHINE_RECIPES[k].duplicate()
		r["hand"] = false
		recipes[k] = r
	for k in ALT:
		recipes[k] = ALT[k]
	_endlos_bauen()
	for t in TECHS:
		for r in TECHS[t]["unlocks"]:
			tech_of[r] = t


## Welche Technologie schaltet dieses Rezept frei?
func tech_for(recipe: String) -> String:
	return tech_of.get(recipe, "")


# ---------------------------------------------------------------- Bauarten
## Bandstufen: Tempo (Kacheln je Sekunde), Mindestabstand der Teile, Tunnellänge
const BELT_SPEED := [2.0, 4.0, 6.0, 12.0]
const BELT_GAP := [0.25, 0.25, 0.25, 0.5]
const TUNNEL_GAP := [5, 7, 9, 13]
const BELT_COL := [Color(1.0, 0.62, 0.06), Color(1.0, 0.16, 0.06), Color(0.10, 0.45, 1.0), Color(0.66, 0.22, 1.0)]
const FLAT_BELTS := ["belt", "fast_belt", "express_belt", "hyper_belt"]
const TUNNELS := ["underground_belt", "fast_underground_belt", "express_underground_belt", "hyper_underground_belt"]
const SPLITTERS := ["splitter", "fast_splitter", "express_splitter", "hyper_splitter"]
const VERTICALS := ["vertical_belt", "fast_vertical_belt", "express_vertical_belt", "hyper_vertical_belt"]
const INSERTERS := ["burner_inserter", "inserter", "long_inserter", "fast_inserter", "bulk_inserter", "stack_inserter"]
## weitere Reihen gleicher Bauart, die sich durch Überbauen aufrüsten lassen
const STUFEN := [ASSEMBLERS, ["electric_drill", "electric_drill_2"]]
const FURNACES := ["furnace", "electric_furnace", "electric_furnace_2"]
const STACK := 4                  # so viele gleiche Teile liegen höchstens übereinander auf einem Band
const CONT_H := 1.44               # Höhe eines Lagercontainers in Kacheln (= Abstand zweier Ebenen)
const CONT_MAX := 5               # so viele stehen höchstens übereinander
const CONT_CAP := 4800            # Gegenstände je Container
const CONT_COL := [Color(0.05, 0.25, 0.34), Color(0.78, 0.30, 0.03), Color(0.56, 0.58, 0.60), Color(0.12, 0.30, 0.13), Color(0.42, 0.05, 0.04)]      # Lack je Ebene
const TELEPORT_R := 24.0          # Umkreis in Kacheln, in dem sich Teleportbänder verbinden lassen
var _belts := {}


func is_pole(t: String) -> bool:
	return POLES.has(t)


func is_rail(t: String) -> bool:
	return t in RAILS


func is_pipe(t: String) -> bool:
	return t in PIPES


func kw_text(v: float) -> String:
	return "%.1f MW" % (v / 1000.0) if v >= 10000.0 else "%d kW" % int(v)


func is_belt(t: String) -> bool:
	return _belts.has(t)


## Einfaches Band ohne Tunnel und Teleport
func is_flat_belt(t: String) -> bool:
	return t in FLAT_BELTS


func is_tunnel(t: String) -> bool:
	return t in TUNNELS


func is_splitter(t: String) -> bool:
	return t in SPLITTERS


## Vertikalband (hebt Teile zwischen Boden und den Ebenen eines Containerstapels) oder Förderlift
func is_vertical(t: String) -> bool:
	return t in VERTICALS or t == "belt_lift"


func is_inserter(t: String) -> bool:
	return t in INSERTERS


## Maschinen, die ihre Teile vorne selbst auf ein Förderband legen (building.gd, push_to_belt)
const AUSLAUF := ["burner_drill", "electric_drill", "electric_drill_2", "furnace", "electric_furnace", "electric_furnace_2", "assembler", "assembler_2", "assembler_3",
	"launch_pad", "chemical_plant", "centrifuge", "shredder", "bale_press", "greenhouse", "field"]


## Gebäude, in die an allen vier Seiten ein Förderband hineinläuft
const EINWURF := ["recycler", "supply_depot", "freight_yard", "nursery", "water_works", "air_works", "feeder"]


func is_drill(t: String) -> bool:
	return t in ["burner_drill", "electric_drill", "electric_drill_2"]


func is_assembler(t: String) -> bool:
	return t in ASSEMBLERS


func is_furnace(t: String) -> bool:
	return t in FURNACES


## Stufe 0..3 eines Bands, Tunnels oder Bandteilers
func tier(t: String) -> int:
	for l in [FLAT_BELTS, TUNNELS, SPLITTERS, VERTICALS]:
		var i: int = l.find(t)
		if i >= 0:
			return i
	return 3


## Darf a direkt durch b ersetzt werden (Aufrüsten durch Darüberbauen)?
func same_kind(a: String, b: String) -> bool:
	for l in [FLAT_BELTS, TUNNELS, SPLITTERS, VERTICALS, INSERTERS, FURNACES] + STUFEN:
		if a in l:
			return b in l
	return false


func hand_craftable(id: String) -> bool:
	return recipes.has(id) and recipes[id].get("hand", true)


func repair_need(item: String) -> int:
	for r in REPAIR:
		if r[0] == item:
			return r[1]
	return 0

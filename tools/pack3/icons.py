"""Item-Symbole aus Alexanders Factorio-2100-Pack (v3) auf die Spiel-IDs abbilden."""
import os, sys
from PIL import Image
P = sys.argv[1] if len(sys.argv) > 1 else "/tmp/pack3"
A = P + "/assets/"
MAP = {
 "iron_ore": "items_raw_materials_components/iron_ore", "copper_ore": "items_raw_materials_components/copper_ore",
 "coal": "items_raw_materials_components/coal", "stone": "items_raw_materials_components/stone",
 "wood": "items_raw_materials_components/wood", "iron_plate": "items_raw_materials_components/iron_plate",
 "copper_plate": "items_raw_materials_components/copper_plate", "iron_gear": "items_raw_materials_components/iron_gear_wheel",
 "copper_cable": "items_raw_materials_components/copper_cable", "engine_unit": "items_raw_materials_components/engine_unit",
 "uranium_ore": "items_raw_materials_components/uranium_ore",
 "stone_brick": "logistics_power_circuit_terrain/stone_brick", "pole": "logistics_power_circuit_terrain/medium_electric_pole",
 "steel_plate": "items_science_packs_modules/steel_plate", "plastic_bar": "items_science_packs_modules/plastic_bar",
 "sulfur": "items_science_packs_modules/sulfur", "rocket_fuel": "items_science_packs_modules/rocket_fuel",
 "speed_module": "items_science_packs_modules/speed_module",
 "red_science": "items_science_packs_modules/science_pack_automation_red",
 "green_science": "items_science_packs_modules/science_pack_logistic_green",
 "blue_science": "items_science_packs_modules/science_pack_chemical_blue",
 "circuit": "items_electronics_nuclear_fluids/electronic_circuit", "battery": "items_electronics_nuclear_fluids/battery",
 "advanced_circuit": "items_electronics_nuclear_fluids/advanced_circuit", "processing_unit": "items_electronics_nuclear_fluids/processing_unit",
 "solid_fuel": "items_electronics_nuclear_fluids/solid_fuel", "enriched_uranium": "items_electronics_nuclear_fluids/uranium_235",
 "hull_plate": "items_electronics_nuclear_fluids/low_density_structure", "power_cell": "items_electronics_nuclear_fluids/uranium_fuel_cell",
 "belt": "logistics_belts_inserters_crates_pipes/transport_belt_yellow", "fast_belt": "logistics_belts_inserters_crates_pipes/fast_transport_belt_red",
 "splitter": "logistics_belts_inserters_crates_pipes/splitter", "underground_belt": "logistics_belts_inserters_crates_pipes/underground_belt",
 "inserter": "logistics_belts_inserters_crates_pipes/inserter", "burner_inserter": "logistics_belts_inserters_crates_pipes/long_handed_inserter",
 "chest": "logistics_belts_inserters_crates_pipes/steel_chest", "pipe": "logistics_belts_inserters_crates_pipes/pipe",
 "offshore_pump": "logistics_belts_inserters_crates_pipes/offshore_pump",
 "burner_drill": "production_power_mining_furnaces/burner_mining_drill", "electric_drill": "production_power_mining_furnaces/electric_mining_drill",
 "furnace": "production_power_mining_furnaces/stone_furnace", "assembler": "production_power_mining_furnaces/assembling_machine_1",
 "generator": "production_power_mining_furnaces/boiler", "boiler": "production_power_mining_furnaces/heat_exchanger",
 "steam_engine": "production_power_mining_furnaces/steam_turbine", "solar_panel": "production_power_mining_furnaces/solar_panel",
 "pumpjack": "production_power_mining_furnaces/pumpjack", "chemical_plant": "production_power_mining_furnaces/chemical_plant",
 "oil_refinery": "hero_buildings/hero_oil_refinery", "centrifuge": "hero_buildings/hero_centrifuge",
 "lab": "hero_buildings/hero_research_lab", "radar": "hero_buildings/hero_radar_station",
 "ammo": "combat_weapons_ammo/firearm_magazine", "pistol": "combat_weapons_ammo/pistol", "machine_gun": "combat_weapons_ammo/submachine_gun", "wall": "combat_defenses_capsules/stone_wall",
 "gun_turret": "combat_defenses_capsules/gun_turret", "laser_turret": "combat_defenses_capsules/laser_turret",
 "rover": "logistics_rails_vehicles_drones/car", "exoskeleton": "combat_armors_equipment/exoskeleton_equipment",
 "shield_module": "combat_armors_equipment/energy_shield_equipment", "night_vision": "combat_armors_equipment/night_vision_equipment",
 "reach_module": "combat_armors_equipment/personal_roboport_mk2_equipment",
 "survey_bot": "logistics_rails_vehicles_drones/construction_robot", "survey_bot_mk2": "logistics_rails_vehicles_drones/logistic_robot",
 "lightning_rod": "logistics_power_circuit_terrain/big_electric_pole",
}
OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "icons")
n = 0
for gid, src in MAP.items():
    f = A + src + ".png"
    if not os.path.exists(f):
        print("fehlt", f); continue
    im = Image.open(f).convert("RGBA")
    bb = im.getbbox()
    if bb:
        im = im.crop(bb)
    w, h = im.size
    s = max(w, h)
    sq = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    sq.paste(im, ((s - w) // 2, (s - h) // 2))
    sq = sq.resize((60, 60), Image.LANCZOS)
    out = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    out.paste(sq, (2, 2))
    out.save(os.path.join(OUT, gid + ".png"))
    n += 1
print("Symbole:", n)

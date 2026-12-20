extends Node
## Lädt alle Grafiken einmalig.

var b := {}       # Gebäude-Sprites
var icons := {}
var nature := []
var story := {}
var soft: Texture2D
var glow: Texture2D
var lock: Texture2D

const BUILDING_FILES := ["chest", "burner_drill", "burner_drill_rotor", "burner_drill_glow",
	"electric_drill", "electric_drill_rotor", "spout", "furnace", "furnace_fire",
	"assembler", "assembler_arm", "generator", "generator_wheel", "generator_glow",
	"solar_panel", "pole", "inserter_base", "inserter_arm", "inserter_hand",
	"belt_straight", "belt_curve", "fast_belt_straight", "fast_belt_curve", "lab", "lab_core"]


func _ready() -> void:
	for f in BUILDING_FILES:
		b[f] = load("res://assets/buildings/%s.png" % f)
	for id in Data.items:
		var p := "res://assets/icons/%s.png" % id
		if ResourceLoader.exists(p):
			icons[id] = load(p)
	for f in ["tree_0", "tree_1", "tree_2", "tree_3", "rock_0", "rock_1"]:
		nature.append(load("res://assets/nature/%s.png" % f))
	for f in ["ship", "ship_wreck", "scorch", "debris", "player", "planet", "asteroid_0", "asteroid_1", "asteroid_2"]:
		story[f] = load("res://assets/story/%s.png" % f)
	soft = load("res://assets/fx/soft.png")
	glow = load("res://assets/fx/glow.png")
	lock = load("res://assets/fx/lock.png")


func icon(id: String) -> Texture2D:
	return icons.get(id, null)


func terrain(name: String) -> Texture2D:
	return load("res://assets/terrain/%s.png" % name)

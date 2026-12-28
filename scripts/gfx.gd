extends Node
## Lädt Symbole und kleine Grafiken einmalig.

var icons := {}
var story := {}
var soft: Texture2D
var glow: Texture2D
var lock: Texture2D


func _ready() -> void:
	for id in Data.items:
		var p := "res://assets/icons/%s.png" % id
		if ResourceLoader.exists(p):
			icons[id] = load(p)
	for f in ["ship_wreck", "scorch"]:
		story[f] = load("res://assets/story/%s.png" % f)
	soft = load("res://assets/fx/soft.png")
	glow = load("res://assets/fx/glow.png")
	lock = load("res://assets/fx/lock.png")


func icon(id: String) -> Texture2D:
	return icons.get(id, null)


func terrain(name: String) -> Texture2D:
	return load("res://assets/terrain/%s.png" % name)

extends "res://tools/render_icons.gd"
## Bilder der Tiere für Anzeige und Fenster (Aufruf wie render_icons.gd): … -s tools/render_tiere.gd -- <Ausgabeordner> <Art,Art,…>
## danach: python3 tools/crop_icons.py <Ausgabeordner> tiere

func _model(id: String) -> Node3D:
	var Modell = load("res://scripts/tiere/modell.gd")
	var p: Dictionary = Modell.bauen(id, 9)
	p["t"] = 3.0
	var st := {"tempo": 0.0, "flug": id.begins_with("segler")}
	for i in 60:
		Modell.bewegen(p, st, 1.0 / 60.0)
	return p["root"]

func _frame(n: Node3D, dir: Vector3, roll := 0.0) -> void:
	cam.fov = 18.0
	super(n, dir, roll)
	cam.fov = 21.5   # Luft am Rand: die Pose reicht über die Maße der Ruhehaltung hinaus


func _dir(id: String) -> Vector3:
	return Vector3(1.05, 0.9 if id.begins_with("segler") else 0.28, 0.78).normalized()

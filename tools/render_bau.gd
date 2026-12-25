extends "res://tools/render_icons.gd"
## Symbole der Hallenteile: godot --rendering-driver vulkan --path . -s tools/render_bau.gd -- <Ausgabeordner> [id,id,…]

func _init() -> void:
	await process_frame
	var a := OS.get_cmdline_user_args()
	var out: String = a[0]
	DirAccess.make_dir_recursive_absolute(out)
	var TT = load("res://scripts/bau/teile.gd")
	var BM = load("res://scripts/view3d/bau_mesh.gd")
	var BV = load("res://scripts/view3d/bau_view.gd").new()
	BV.mat = BV._material("res://scripts/view3d/bau.gdshader")
	BV.gmat = BV._material("res://scripts/view3d/bau_glas.gdshader")
	var vp := SubViewport.new()
	vp.size = Vector2i(SIZE, SIZE)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(vp)
	var world := Node3D.new()
	vp.add_child(world)
	_light(world)
	cam = Camera3D.new()
	cam.fov = 18.0
	world.add_child(cam)
	cam.current = true
	var ids: Array = Array(a[1].split(",")) if a.size() > 1 else TT.alle().keys()
	for id in ids:
		var d: Dictionary = TT.get_teil(id)
		var n := Node3D.new()
		var ps := []
		if d["art"] == "halle":
			ps = load("res://scripts/bau/halle.gd").bauen(id, Vector2i(-6, -8), Vector2i(3, 4), 0.0, 2, "blech" if id == "halle_offen" else "paneel", 4 if id == "halle_offen" else 0)
			for p in ps:
				p.erase("b")
		else:
			var w: String = {"boden": "beton", "wand": "paneel", "dach": "blech", "rahmen": "hell", "glas": "stahl", "": ""}[d["werk"]]
			ps = [{"k": id, "m": w, "c": {"schild": 4, "haengeschild": 8, "luefter": 0}.get(str(d.get("bau", "")), 0), "x": 0, "y": 0, "z": 0.0, "r": 2 if d["art"] == "kante" else 0}]
		for p in ps:
			var muster := "u" if id in ["fl4", "fl42", "fl2", "fl1", "luke4"] else ("1010" if id == "st2" else "")
			var ne: Dictionary = BM.holen(p["k"], p["m"], "s" if p.has("s") else muster)
			var teile := [[ne["o"], BV.mat, Transform3D()], [ne["g"], BV.gmat, Transform3D()]]
			var dd: Dictionary = TT.get_teil(p["k"])
			var bew = BM.beweglich(p["k"], p["m"]) if str(dd.get("bau", "")) in ["tuer", "tor", "luefter"] else null
			if bew != null:
				if dd["bau"] == "luefter":
					teile.append([bew, BV.mat, Transform3D(Basis(), Vector3(0, 0.32, 0))])
				else:
					var mid := (float(dd["auf"][0]) + float(dd["auf"][1])) * 0.5 - float(dd["g"].x) * 0.5
					if dd["bau"] == "tor":
						teile.append([bew, BV.mat, Transform3D(Basis(), Vector3(mid, dd["auf"][2], 0))])
					else:
						teile.append([bew, BV.mat, Transform3D(Basis(), Vector3(mid, 0, 0))])
						teile.append([bew, BV.mat, Transform3D(Basis(Vector3.UP, PI), Vector3(mid, 0, 0))])
			for q in teile:
				if q[0] == null:
					continue
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.use_custom_data = true
				mm.mesh = q[0]
				mm.instance_count = 1
				mm.set_instance_transform(0, Transform3D())
				var f: Color = TT.FARBEN[int(p["c"])][1]
				mm.set_instance_custom_data(0, Color(f.r, f.g, f.b, 1e6))
				var mi := MultiMeshInstance3D.new()
				mi.multimesh = mm
				mi.material_override = q[1]
				mi.transform = BV.lage(p) * q[2]
				n.add_child(mi)
		world.add_child(n)
		_rahmen(n, Vector3(0.62, 0.50, 0.80) if d["art"] != "kante" else Vector3(0.45, 0.30, 0.95))
		for i in 5:
			await process_frame
		var img := vp.get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		img.save_png("%s/%s.png" % [out, id])
		world.remove_child(n)
		n.free()
	print("BILD ", ids.size(), " Symbole")
	quit()


func _rahmen(n: Node3D, dir: Vector3) -> void:
	var bb := AABB()
	var erst := true
	for g in n.get_children():
		var b: AABB = g.transform * g.get_aabb()
		bb = b if erst else bb.merge(b)
		erst = false
	var c := bb.get_center()
	var d := dir.normalized()
	var u := d.cross(Vector3.UP).normalized()
	var v := u.cross(d)
	var r := 0.0
	for i in 8:
		var e := bb.get_endpoint(i) - c
		r = maxf(r, maxf(absf(e.dot(u)), absf(e.dot(v))))
	cam.position = c + d * (r * 1.06 / tan(deg_to_rad(9.0)) + bb.size.length() * 0.5)
	cam.look_at(c)

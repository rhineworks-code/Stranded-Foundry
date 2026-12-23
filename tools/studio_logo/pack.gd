extends SceneTree
## logo3d.json (aus build.py) -> assets/branding/studio/logo3d.scn
##   godot --headless --path . -s tools/studio_logo/pack.gd -- /pfad/logo3d.json


func _init() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))
	var root := Node3D.new()
	root.name = "Logo"
	for k in d:
		var e: Dictionary = d[k]
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		var u := PackedVector2Array()
		var ev := PackedFloat32Array(e["v"])
		var en := PackedFloat32Array(e["n"])
		var eu := PackedFloat32Array(e["u"])
		for i in ev.size() / 3:
			v.append(Vector3(ev[i * 3], ev[i * 3 + 1], ev[i * 3 + 2]))
			n.append(Vector3(en[i * 3], en[i * 3 + 1], en[i * 3 + 2]).normalized())
			u.append(Vector2(eu[i * 2], eu[i * 2 + 1]))
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = n
		a[Mesh.ARRAY_TEX_UV] = u
		a[Mesh.ARRAY_INDEX] = PackedInt32Array(e["i"])
		var st := SurfaceTool.new()
		st.create_from_arrays(a)
		st.index()
		var m := MeshInstance3D.new()
		m.mesh = st.commit()
		m.name = k
		m.position = Vector3(e["pos"][0], e["pos"][1], e["pos"][2])
		root.add_child(m)
		m.owner = root
	var ps := PackedScene.new()
	ps.pack(root)
	print("logo3d.scn: ", ResourceSaver.save(ps, "res://assets/branding/studio/logo3d.scn", ResourceSaver.FLAG_COMPRESS), " Teile ", d.size())
	quit()

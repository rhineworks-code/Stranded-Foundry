extends SceneTree
## Cockpit fürs Intro (tools/cockpit) als Netze mit gebackenem Licht ablegen.
## godot --headless --path . -s tools/bake_cockpit.gd -- <ordner roh>
func _init() -> void:
	var dir: String = OS.get_cmdline_user_args()[0]
	var out := Resource.new()
	for t in 4:
		var rd := func(k: String) -> PackedByteArray: return FileAccess.get_file_as_bytes("%s/%s%d" % [dir, k, t])
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = rd.call("p").to_vector3_array()
		a[Mesh.ARRAY_TEX_UV] = rd.call("u").to_vector2_array()
		var c: PackedByteArray = rd.call("c")
		var col := PackedColorArray()
		col.resize(c.size() / 4)
		for i in col.size():
			col[i] = Color8(c[i * 4], c[i * 4 + 1], c[i * 4 + 2], c[i * 4 + 3])
		a[Mesh.ARRAY_COLOR] = col
		a[Mesh.ARRAY_INDEX] = rd.call("i").to_int32_array()
		var flags := Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES
		if t < 3:
			a[Mesh.ARRAY_NORMAL] = rd.call("n").to_vector3_array()
			a[Mesh.ARRAY_CUSTOM0] = rd.call("a")
			a[Mesh.ARRAY_CUSTOM1] = rd.call("h")
			a[Mesh.ARRAY_CUSTOM2] = rd.call("s")
			flags |= Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
			flags |= Mesh.ARRAY_CUSTOM_RGBA_HALF << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT
			flags |= Mesh.ARRAY_CUSTOM_RGBA_HALF << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT
		else:
			flags = 0
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, flags)
		out.set_meta(["cockpit", "luke", "hebel", "schrift"][t], m)
		print("Teil ", t, " ", m.get_aabb())
	var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "/lage.json"))
	var v3 := func(q) -> Vector3: return Vector3(q[0], q[1], q[2])
	var sch := []
	for s in j["schirme"]:
		var r: Array = s["R"]
		var b := Basis(Vector3(r[0][0], r[1][0], r[2][0]), Vector3(r[0][1], r[1][1], r[2][1]), Vector3(r[0][2], r[1][2], r[2][2]))
		sch.append([Transform3D(b, v3.call(s["t"])), Vector2(s["w"], s["h"])])
	out.set_meta("schirme", sch)
	out.set_meta("seitenfenster", PackedVector3Array(j["seitenfenster"].map(v3)))
	print("gespeichert ", ResourceSaver.save(out, "res://assets/cockpit/cockpit.res", ResourceSaver.FLAG_COMPRESS))
	quit()

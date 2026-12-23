extends SceneTree
## Bergkranz der Absturzstelle (tools/berge): Ringnetz in 12 Sektoren und Höhen der Mitte als Ressourcen ablegen.
## godot --headless --path . -s tools/bake_berge.gd -- <ordner>
func _init() -> void:
	var dir: String = OS.get_cmdline_user_args()[0]
	var p := FileAccess.get_file_as_bytes(dir + "/ring_p.f32").to_vector3_array()
	var idx := FileAccess.get_file_as_bytes(dir + "/ring_i.i32").to_int32_array()
	var per := idx.size() / 12
	var mesh := ArrayMesh.new()
	for s in 12:
		var map := {}
		var v := PackedVector3Array()
		var ii := PackedInt32Array()
		for k in per:
			var i := idx[s * per + k]
			if not map.has(i):
				map[i] = v.size()
				v.append(p[i])
			ii.append(map[i])
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_INDEX] = ii
		var im := ImporterMesh.new()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a)
		var st := SurfaceTool.new()
		st.create_from_arrays(a)
		st.generate_normals()
		var one := ArrayMesh.new()
		st.optimize_indices_for_cache()
		st.commit(one, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		mesh.set_meta("s%d" % s, one)
	var parts: Array[ArrayMesh] = []
	for s in 12:
		parts.append(mesh.get_meta("s%d" % s))
	var out := Resource.new()
	out.set_meta("teile", parts)
	print("Netz ", ResourceSaver.save(out, "res://assets/terrain/berge.res", ResourceSaver.FLAG_COMPRESS))
	var im2 := Image.create_from_data(320, 320, false, Image.FORMAT_RF, FileAccess.get_file_as_bytes(dir + "/mitte.f32"))
	print("Höhen ", ResourceSaver.save(ImageTexture.create_from_image(im2), "res://assets/terrain/berge_mitte.res", ResourceSaver.FLAG_COMPRESS))
	quit()

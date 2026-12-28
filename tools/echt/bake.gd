extends SceneTree
## Netze aus tools/echt/pflanzen.py als Godot-Netze speichern: assets/echt/<name>_<stufe>.res
## godot --headless --path . -s tools/echt/bake.gd -- <ordner mit .bin und .json> [name …]


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var dir := a[0]
	for f in DirAccess.get_files_at(dir):
		if not f.ends_with(".json") or (a.size() > 1 and not f.get_basename().rsplit("_", true, 1)[0] in a.slice(1)):
			continue
		var n := f.get_basename()
		var kopf: Array = JSON.parse_string(FileAccess.get_file_as_string(dir + "/" + f))
		var d := FileAccess.get_file_as_bytes(dir + "/" + n + ".bin")
		var m := ArrayMesh.new()
		for e in kopf:
			var o := int(e["o"])
			var v := int(e["v"])
			var i := int(e["i"])
			var arr := []
			arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = _v3(d.slice(o, o + v * 12).to_float32_array())
			o += v * 12
			arr[Mesh.ARRAY_NORMAL] = _v3(d.slice(o, o + v * 12).to_float32_array())
			o += v * 12
			arr[Mesh.ARRAY_TEX_UV] = _v2(d.slice(o, o + v * 8).to_float32_array())
			o += v * 8
			arr[Mesh.ARRAY_TEX_UV2] = _v2(d.slice(o, o + v * 8).to_float32_array())
			o += v * 8
			var c := PackedColorArray()
			c.resize(v)
			for k in v:
				c[k] = Color8(d[o + k * 4], d[o + k * 4 + 1], d[o + k * 4 + 2], d[o + k * 4 + 3])
			arr[Mesh.ARRAY_COLOR] = c
			o += v * 4
			arr[Mesh.ARRAY_INDEX] = d.slice(o, o + i * 4).to_int32_array()
			var st := SurfaceTool.new()
			st.create_from_arrays(arr)
			st.generate_tangents()
			st.optimize_indices_for_cache()
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays(), [], {}, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
			m.surface_set_name(m.get_surface_count() - 1, str(e["mat"]))
		var ziel := "res://assets/echt/%s.res" % n
		print("BILD ", n, " ", m.get_surface_count(), " ", m.get_aabb().size, " ", ResourceSaver.save(m, ziel, ResourceSaver.FLAG_COMPRESS), " ", FileAccess.get_file_as_bytes(ziel).size() / 1024, " KB")
	quit()


func _v3(f: PackedFloat32Array) -> PackedVector3Array:
	var r := PackedVector3Array()
	r.resize(f.size() / 3)
	for i in r.size():
		r[i] = Vector3(f[i * 3], f[i * 3 + 1], f[i * 3 + 2])
	return r


func _v2(f: PackedFloat32Array) -> PackedVector2Array:
	var r := PackedVector2Array()
	r.resize(f.size() / 2)
	for i in r.size():
		r[i] = Vector2(f[i * 2], f[i * 2 + 1])
	return r

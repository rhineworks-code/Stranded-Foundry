extends SceneTree
## Macht aus der .bin von gen_aurora_mesh.py ein Godot-Mesh:
## godot --headless --path . -s tools/bake_aurora_mesh.gd -- <aurora_hull.bin> res://assets/models/aurora_hull.res

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var f := FileAccess.open(a[0], FileAccess.READ)
	var nv := f.get_32()
	var nf := f.get_32()
	var v := f.get_buffer(nv * 12).to_vector3_array()
	var n := f.get_buffer(nv * 12).to_vector3_array()
	var c := f.get_buffer(nv * 16).to_color_array()
	var ix := f.get_buffer(nf * 12).to_int32_array()
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_INDEX] = ix
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr)
	im.generate_lods(25.0, 60.0, [])
	var m := im.get_mesh()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(a[1].get_base_dir()))
	print("speichern: ", ResourceSaver.save(m, a[1], ResourceSaver.FLAG_COMPRESS), " ", nv, " ", nf)
	quit()

extends SceneTree
## .tier-Dateien aus alle.py in Godot-Netze mit Gröberstufen verwandeln: godot -s tools/tiere/packen.gd -- <Quellordner> <Zielordner> <Namen …>
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	for i in range(2, a.size()):
		var f := FileAccess.open(a[0] + "/" + a[i] + ".tier", FileAccess.READ)
		var k: Dictionary = JSON.parse_string(f.get_buffer(f.get_32()).get_string_from_utf8())
		var n := int(k["punkte"])
		var v := f.get_buffer(n * 12).to_vector3_array()
		var no := f.get_buffer(n * 12).to_vector3_array()
		var c := f.get_buffer(n * 16).to_color_array()
		var kn := f.get_buffer(n * 16).to_int32_array()
		var g := f.get_buffer(n * 16).to_float32_array()
		var t := f.get_buffer(int(k["dreiecke"]) * 12).to_int32_array()
		var hl := f.get_buffer(n * 4).to_float32_array()
		var st := f.get_buffer(n * 4).to_float32_array()
		for j in range(0, t.size(), 3):
			var q := t[j + 1]; t[j + 1] = t[j + 2]; t[j + 2] = q          # Umlaufsinn von Godot
		var ruhe := PackedFloat32Array(); ruhe.resize(n * 4)
		var rn := PackedFloat32Array(); rn.resize(n * 4)
		for j in n:
			ruhe[j * 4] = v[j].x; ruhe[j * 4 + 1] = v[j].y; ruhe[j * 4 + 2] = v[j].z; ruhe[j * 4 + 3] = st[j]
			rn[j * 4] = no[j].x; rn[j * 4 + 1] = no[j].y; rn[j * 4 + 2] = no[j].z
			rn[j * 4 + 3] = hl[j] if int(c[j].b * 16.0) == 2 else clampf((c[j].a - 0.25) * 1.6, 0.15, 1.0) * hl[j]       # in Falten kurzes Fell; beim Auge die Lage zur Seite
		var arr := []; arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_NORMAL] = no; arr[Mesh.ARRAY_COLOR] = c; arr[Mesh.ARRAY_INDEX] = t
		arr[Mesh.ARRAY_BONES] = kn; arr[Mesh.ARRAY_WEIGHTS] = g; arr[Mesh.ARRAY_CUSTOM0] = ruhe; arr[Mesh.ARRAY_CUSTOM1] = rn
		var im := ImporterMesh.new()
		var fl := (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, null, "", fl)
		im.generate_lods(25.0, 60.0, [])
		var m := im.get_mesh()
		m.set_meta("knochen", k["knochen"])
		m.resource_name = a[i]
		ResourceSaver.save(m, a[1] + "/" + a[i] + ".res", ResourceSaver.FLAG_COMPRESS)
		print("BILD ", a[i], ": ", n, " Punkte, Stufen ", im.get_surface_lod_count(0), ", Größe ", FileAccess.get_file_as_bytes(a[1] + "/" + a[i] + ".res").size() / 1024, " KB")
	quit()

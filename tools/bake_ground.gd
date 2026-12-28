extends SceneTree
## Bodenschichten (tools/gen_ground2.py) zu zwei komprimierten Texture2DArrays mit Mipmaps packen:
## godot --headless --path . -s tools/bake_ground.gd -- <ordner mit pngs>
const LAYERS := ["gras", "trocken", "erde", "sand", "geroell", "erz", "wueste", "eis", "schlacke", "pilzmoos", "schotter"]

func _init() -> void:
	var dir: String = OS.get_cmdline_user_args()[0]
	for sfx in ["a", "n"]:
		var imgs: Array[Image] = []
		for l in LAYERS:
			var im := Image.load_from_file("%s/%s_%s.png" % [dir, l, sfx])
			im.convert(Image.FORMAT_RGBA8)
			im.generate_mipmaps()
			im.compress(Image.COMPRESS_S3TC, Image.COMPRESS_SOURCE_GENERIC)
			imgs.append(im)
		var t := Texture2DArray.new()
		t.create_from_images(imgs)
		print(sfx, " ", imgs[0].get_format(), " -> ", ResourceSaver.save(t, "res://assets/terrain/ground_%s.res" % sfx, ResourceSaver.FLAG_COMPRESS))
	quit()

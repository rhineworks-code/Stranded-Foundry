extends SceneTree
## Titellied für das Hauptmenü einpacken: erzeugt assets/music/menu.dat aus einer Ogg-Vorbis-Datei.
##   ffmpeg -i lied.mp3 -c:a libvorbis -q:a 5 /tmp/menu.ogg
##   godot --headless --path . -s tools/pack_menu_music.gd -- /tmp/menu.ogg
## Die Originaldatei gehört nicht ins öffentliche Projekt (Pixabay-Lizenz: keine Weitergabe einzelner Dateien).


func _init() -> void:
	await process_frame
	var src: String = OS.get_cmdline_user_args()[0]
	var M = load("res://scripts/music.gd")
	var data := FileAccess.get_file_as_bytes(src)
	if AudioStreamOggVorbis.load_from_buffer(data) == null:
		push_error("Keine gültige Ogg-Vorbis-Datei: " + src)
		quit(1)
		return
	var f := FileAccess.open_encrypted_with_pass(M.MENU_DAT, FileAccess.WRITE, M.MENU_DAT_PASS)
	f.store_buffer(data)
	f.close()
	print("menu.dat geschrieben: ", data.size(), " Bytes")
	quit()

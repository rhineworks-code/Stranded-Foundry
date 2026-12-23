extends RefCounted
## Spielstände: beliebig viele, je Stand drei Dateien in user://saves
##   <id>.json (Welt), <id>.meta (Name, Zeit, Fortschritt), <id>.png (Vorschaubild)

const DIR := "user://saves"
const LEGACY := "user://strandedfoundry_save.json"
const AUTO_SLOTS := 3


static func path(id: String) -> String:
	return "%s/%s.json" % [DIR, id]


static func _prepare() -> void:
	if DirAccess.dir_exists_absolute(DIR):
		return
	DirAccess.make_dir_recursive_absolute(DIR)
	# bisheriger Einzelstand wird übernommen (die alte Datei bleibt als Sicherung liegen)
	if FileAccess.file_exists(LEGACY):
		DirAccess.copy_absolute(LEGACY, path("bisher"))
		_write_meta("bisher", {"name": "Bisheriger Spielstand", "time": FileAccess.get_modified_time(LEGACY), "kind": "manual"})


static func _write_meta(id: String, m: Dictionary) -> void:
	var f := FileAccess.open("%s/%s.meta" % [DIR, id], FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(m))


static func meta(id: String) -> Dictionary:
	var m = JSON.parse_string(FileAccess.get_file_as_string("%s/%s.meta" % [DIR, id])) if FileAccess.file_exists("%s/%s.meta" % [DIR, id]) else null
	var d: Dictionary = m if typeof(m) == TYPE_DICTIONARY else {}
	d["id"] = id
	d["name"] = str(d.get("name", id))
	d["kind"] = str(d.get("kind", "manual"))
	d["time"] = int(d.get("time", FileAccess.get_modified_time(path(id))))
	return d


## alle Stände, neueste zuerst
static func list() -> Array:
	_prepare()
	var out := []
	for f in DirAccess.get_files_at(DIR):
		if f.ends_with(".json"):
			out.append(meta(f.trim_suffix(".json")))
	out.sort_custom(func(a, b): return a["time"] > b["time"])
	return out


static func latest() -> String:
	var l := list()
	return str(l[0]["id"]) if not l.is_empty() else ""


static func exists(id: String) -> bool:
	return id != "" and FileAccess.file_exists(path(id))


static func new_id() -> String:
	var base := "stand_%d" % int(Time.get_unix_time_from_system())
	var id := base
	var n := 1
	while exists(id):
		n += 1
		id = "%s_%d" % [base, n]
	return id


## ältester automatischer Platz (reihum)
static func auto_id() -> String:
	_prepare()
	var best := "auto_1"
	var bt := INF
	for i in AUTO_SLOTS:
		var id := "auto_%d" % (i + 1)
		if not exists(id):
			return id
		if float(meta(id)["time"]) < bt:
			bt = float(meta(id)["time"])
			best = id
	return best


## Erst vollständig in eine Nebendatei schreiben, dann tauschen: ein Absturz
## beim Speichern kann so keinen vorhandenen Stand zerstören.
static func write(id: String, data: Dictionary, m: Dictionary, img: Image = null) -> bool:
	_prepare()
	var tmp := path(id) + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(data))
	var ok := f.get_error() == OK
	f.close()
	if not ok:
		DirAccess.remove_absolute(tmp)
		return false
	if FileAccess.file_exists(path(id)):
		DirAccess.remove_absolute(path(id))
	if DirAccess.rename_absolute(tmp, path(id)) != OK:
		return false
	m["time"] = int(Time.get_unix_time_from_system())
	_write_meta(id, m)
	if img != null:
		img.save_png("%s/%s.png" % [DIR, id])
	return true


static func read(id: String):
	return JSON.parse_string(FileAccess.get_file_as_string(path(id))) if exists(id) else null


static func rename(id: String, name: String) -> void:
	var m := meta(id)
	m["name"] = name
	m["kind"] = "manual"
	_write_meta(id, m)


static func remove(id: String) -> void:
	for e in [".json", ".meta", ".png"]:
		var p := "%s/%s%s" % [DIR, id, e]
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


static func thumb(id: String) -> Texture2D:
	var p := "%s/%s.png" % [DIR, id]
	if not FileAccess.file_exists(p):
		return null
	var img := Image.new()
	if img.load(p) != OK:
		return null
	return ImageTexture.create_from_image(img)


static func stamp() -> String:
	var d := Time.get_datetime_dict_from_system()
	return "%02d.%02d. %02d:%02d" % [d["day"], d["month"], d["hour"], d["minute"]]


static func when(unix: int) -> String:
	var off: int = int(Time.get_time_zone_from_system()["bias"]) * 60
	var d := Time.get_datetime_dict_from_unix_time(unix + off)
	var now := Time.get_datetime_dict_from_system()
	var hm := "%02d:%02d Uhr" % [d["hour"], d["minute"]]
	if d["day"] == now["day"] and d["month"] == now["month"] and d["year"] == now["year"]:
		return "Heute, " + hm
	return "%02d.%02d.%d, %s" % [d["day"], d["month"], d["year"], hm]

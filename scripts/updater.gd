extends Node
## Selbst-Aktualisierung der Windows-Version.
##
## Ablauf:
##   1. Im Hauptmenü wird version.json aus dem GitHub-Release „latest“ geladen.
##   2. Ist dort eine andere Version eingetragen, lädt das Spiel das ZIP im Hintergrund,
##      prüft die SHA-256-Prüfsumme und entpackt die neue exe als „StrandedFoundry.new.exe“
##      neben die laufende exe.
##   3. „Neu starten“ (oder der nächste Spielstart) startet die neue exe mit
##      --sf-update-finish <alte exe>. Diese wartet, bis das alte Spiel beendet ist,
##      kopiert sich über die alte exe, startet sie und beendet sich.
##   4. Die aktualisierte exe räumt die .new.exe beim Start wieder weg.
## Spielstände und Einstellungen (user://) bleiben unberührt.

signal changed

const MANIFEST_URL := "https://github.com/rhineworks-code/Stranded-Foundry/releases/download/latest/version.json"
const DIR := "user://update"
const READY_FILE := "user://update/ready.json"
const ARG_FINISH := "--sf-update-finish"

enum { IDLE, CHECKING, UP_TO_DATE, AVAILABLE, DOWNLOADING, INSTALLING, READY, ERROR, DISABLED, FINISHING }

var state := IDLE
var status_text := ""
var progress := 0.0              # 0..1 beim Herunterladen
var remote := {}                 # Inhalt von version.json
var manifest_url := MANIFEST_URL
var exe_path := ""               # laufende exe (für Tests überschreibbar)
var force_enabled := false       # Tests: auch außerhalb von Windows aktiv
var _dl: HTTPRequest
var _thread: Thread


func _ready() -> void:
	exe_path = OS.get_executable_path()
	var args := OS.get_cmdline_user_args()
	var i := args.find(ARG_FINISH)
	if i >= 0 and i + 1 < args.size():
		_finish(args[i + 1])
		return
	if not supported():
		state = DISABLED
		return
	if _apply_pending():
		return
	_cleanup()


func current() -> String:
	return str(ProjectSettings.get_setting("application/config/version", ""))


## Nur die exportierte Windows-Version aktualisiert sich selbst (nicht Editor, Server oder Entwicklerversion)
func supported() -> bool:
	if force_enabled:
		return true
	return OS.get_name() == "Windows" and not OS.has_feature("editor") and current() != "" \
		and DisplayServer.get_name() != "headless"


func new_exe_path() -> String:
	return exe_path.get_base_dir().path_join(exe_path.get_file().get_basename() + ".new.exe")


func busy() -> bool:
	return state in [CHECKING, DOWNLOADING, INSTALLING, FINISHING]


# ---------------------------------------------------------------- Prüfen
func check() -> void:
	if busy() or state == READY or not supported():
		return
	_set_state(CHECKING, "Suche nach Updates …")
	var h := HTTPRequest.new()
	h.timeout = 20.0
	add_child(h)
	h.request_completed.connect(_on_manifest.bind(h))
	if h.request(manifest_url + "?t=%d" % int(Time.get_unix_time_from_system())) != OK:
		h.queue_free()
		_set_state(ERROR, "Update-Prüfung nicht möglich")


func _on_manifest(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray, h: HTTPRequest) -> void:
	h.queue_free()
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		_set_state(ERROR, "Update-Prüfung fehlgeschlagen (offline?)")
		return
	var d = JSON.parse_string(body.get_string_from_utf8())
	if not d is Dictionary or str(d.get("label", "")) == "" or str(d.get("url", "")) == "":
		_set_state(ERROR, "Update-Info unlesbar")
		return
	remote = d
	if str(d["label"]) == current():
		_set_state(UP_TO_DATE, "Aktuelle Version")
		return
	_set_state(AVAILABLE, "Neue Version verfügbar: %s" % _short(str(d["label"])))
	if Settings.auto_update:
		download()


# ---------------------------------------------------------------- Herunterladen
func download() -> void:
	if remote.is_empty() or busy():
		return
	DirAccess.make_dir_recursive_absolute(DIR)
	var zip := DIR + "/package.zip"
	if FileAccess.file_exists(zip):
		DirAccess.remove_absolute(zip)
	_dl = HTTPRequest.new()
	_dl.download_file = zip
	_dl.use_threads = true
	_dl.timeout = 0.0
	add_child(_dl)
	_dl.request_completed.connect(_on_download)
	progress = 0.0
	if _dl.request(str(remote["url"])) != OK:
		_dl.queue_free()
		_dl = null
		_set_state(ERROR, "Download konnte nicht starten")
		return
	_set_state(DOWNLOADING, "Lade %s …" % _short(str(remote["label"])))


func _process(_dt: float) -> void:
	if state == DOWNLOADING and _dl != null:
		var total := int(remote.get("size", 0))
		if total <= 0:
			total = _dl.get_body_size()
		var got := _dl.get_downloaded_bytes()
		var p := clampf(float(got) / float(maxi(1, total)), 0.0, 1.0)
		if absf(p - progress) > 0.004:
			progress = p
			status_text = "Lade %s … %d %%  (%.0f / %.0f MB)" % [_short(str(remote["label"])), int(p * 100.0), got / 1048576.0, total / 1048576.0]
			changed.emit()


func _on_download(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	_dl.queue_free()
	_dl = null
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		_set_state(ERROR, "Download fehlgeschlagen (Fehler %d/%d) – nächster Versuch beim nächsten Start" % [result, code])
		return
	_set_state(INSTALLING, "Prüfe und entpacke Update …")
	_thread = Thread.new()
	_thread.start(_install_thread.bind(DIR + "/package.zip", str(remote.get("sha256", "")), new_exe_path()))


## Läuft im Hintergrund-Thread: Prüfsumme, exe entpacken. Gibt "" oder eine Fehlermeldung zurück.
func _install_thread(zip: String, sha: String, target: String) -> void:
	var err := _install(zip, sha, target)
	call_deferred("_install_done", err)


func _install(zip: String, sha: String, target: String) -> String:
	if sha != "":
		var ctx := HashingContext.new()
		ctx.start(HashingContext.HASH_SHA256)
		var f := FileAccess.open(zip, FileAccess.READ)
		if f == null:
			return "Download nicht lesbar"
		while f.get_position() < f.get_length():
			ctx.update(f.get_buffer(1 << 20))
		f.close()
		if ctx.finish().hex_encode() != sha.to_lower():
			return "Prüfsumme stimmt nicht – Download beschädigt"
	var z := ZIPReader.new()
	if z.open(zip) != OK:
		return "ZIP nicht lesbar"
	var name := ""
	for n in z.get_files():
		if n.to_lower().ends_with(".exe"):
			name = n
			break
	if name == "":
		z.close()
		return "Keine exe im Update gefunden"
	var data := z.read_file(name)
	z.close()
	if data.size() < 1024 * 1024:
		return "Update-exe unvollständig"
	var out := FileAccess.open(target, FileAccess.WRITE)
	if out == null:
		return "Spielordner ist schreibgeschützt – bitte den Installer neu herunterladen"
	out.store_buffer(data)
	out.close()
	DirAccess.remove_absolute(zip)
	return ""


func _install_done(err: String) -> void:
	if _thread != null:
		_thread.wait_to_finish()
		_thread = null
	if err != "":
		_set_state(ERROR, err)
		return
	var f := FileAccess.open(READY_FILE, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"label": remote["label"], "exe": new_exe_path(), "for": exe_path}))
		f.close()
	_set_state(READY, "Update %s bereit – wird beim nächsten Start installiert" % _short(str(remote["label"])))


# ---------------------------------------------------------------- Installieren
## Neue exe starten und dieses Spiel beenden
func restart_now() -> void:
	var nexe := new_exe_path()
	if not FileAccess.file_exists(nexe):
		_set_state(ERROR, "Update-Datei fehlt")
		return
	_set_state(FINISHING, "Starte neu …")
	var pid := OS.create_process(nexe, ["--", ARG_FINISH, exe_path])
	if pid <= 0:
		_set_state(ERROR, "Neue Version ließ sich nicht starten")
		return
	get_tree().quit()


## Beim Start: ein fertig heruntergeladenes Update sofort einspielen
func _apply_pending() -> bool:
	if not FileAccess.file_exists(READY_FILE):
		return false
	var d = JSON.parse_string(FileAccess.get_file_as_string(READY_FILE))
	if not d is Dictionary or str(d.get("label", "")) == current() or str(d.get("for", "")) != exe_path \
			or not FileAccess.file_exists(new_exe_path()):
		return false
	# Schutz gegen Endlosschleife, falls das Ersetzen wiederholt scheitert
	var tries := int(d.get("tries", 0)) + 1
	if tries > 2:
		DirAccess.remove_absolute(READY_FILE)
		return false
	d["tries"] = tries
	var f := FileAccess.open(READY_FILE, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(d))
		f.close()
	remote = d
	call_deferred("restart_now")
	return true


## Läuft in der neuen exe: alte exe ersetzen, sobald sie beendet ist, dann neu starten
func _finish(target: String) -> void:
	state = FINISHING
	status_text = "Update wird installiert …"
	AudioServer.set_bus_mute(0, true)
	get_window().mode = Window.MODE_MINIMIZED
	var ok := false
	for i in 60:
		await get_tree().create_timer(0.25).timeout
		if DirAccess.copy_absolute(exe_path, target) == OK:
			ok = true
			break
	if not ok:
		push_error("Update: %s konnte nicht ersetzt werden" % target)
	OS.create_process(target, [])
	get_tree().quit()


## Reste eines abgeschlossenen Updates entfernen (die .new.exe beendet sich evtl. noch)
func _cleanup() -> void:
	if exe_path.to_lower().ends_with(".new.exe"):
		return
	if FileAccess.file_exists(READY_FILE):
		DirAccess.remove_absolute(READY_FILE)
	var nexe := new_exe_path()
	for i in 20:
		if not FileAccess.file_exists(nexe) or DirAccess.remove_absolute(nexe) == OK:
			return
		await get_tree().create_timer(0.5).timeout


func _set_state(s: int, text: String) -> void:
	state = s
	status_text = text
	changed.emit()


func _short(label: String) -> String:
	return label.get_slice(" ", 0)


func _exit_tree() -> void:
	if _thread != null and _thread.is_started():
		_thread.wait_to_finish()

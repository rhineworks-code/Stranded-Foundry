extends Node
## Selbst-Aktualisierung der Windows-Version.
##
## Ablauf:
##   1. Im Hauptmenü wird version.json aus dem GitHub-Release „latest“ geladen.
##   2. Ist dort eine andere Version eingetragen, vergleicht das Spiel deren Teileliste mit der eigenen exe und lädt im
##      Hintergrund nur die Teile, die ihm fehlen (.github/scripts/update_paket.py). Daraus und aus der eigenen exe baut es
##      die neue exe als „StrandedFoundry.new.exe“ neben der laufenden zusammen und prüft ihre SHA-256-Prüfsumme.
##      Geht das nicht, lädt es das vollständige ZIP.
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

# kleines Update
const BLOCK := 1 << 20           # Blockgröße für die Engine, wie in update_paket.py
const LUECKE := 256 * 1024       # so nah beieinander liegende Teile kommen in einem Stück
const STUECK := 16 << 20         # größtes Stück je Anfrage
const ZUGLEICH := 4
const VERSUCHE := 5
var _plan := {}                  # siehe _planen()
var _offen: Array = []           # noch zu ladende Stücke: [von, bis, Versuche]
var _laufend := {}               # HTTPRequest -> Stück
var _geladen := 0                # fertige Stücke in Bytes
var _bau := 0.0                  # Fortschritt beim Zusammenbauen (aus dem Hintergrund-Thread)
var _abbruch := false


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
		for o in DirAccess.get_directories_at(DIR):
			_ordner_weg(DIR + "/" + o)
		return
	_set_state(AVAILABLE, "Neue Version verfügbar: %s" % _short(str(d["label"])))
	if Settings.auto_update:
		download()


# ---------------------------------------------------------------- Kleines Update: nur fehlende Teile
func download() -> void:
	if remote.is_empty() or busy():
		return
	DirAccess.make_dir_recursive_absolute(DIR)
	progress = 0.0
	if str(remote.get("liste", "")) == "" or str(remote.get("daten", "")) == "":
		_voll_laden()
		return
	_set_state(DOWNLOADING, "Vergleiche mit der neuen Version …")
	var h := HTTPRequest.new()
	h.timeout = 60.0
	add_child(h)
	h.request_completed.connect(func(result: int, code: int, _k: PackedStringArray, body: PackedByteArray):
		h.queue_free()
		if result == HTTPRequest.RESULT_SUCCESS and code == 200:
			_im_hintergrund(_planen.bind(body, exe_path, int(remote.get("size", 0))), _geplant)
		else:
			_voll_laden())
	if h.request(str(remote["liste"])) != OK:
		h.queue_free()
		_voll_laden()


## Arbeit im Hintergrund-Thread; fertig bekommt danach im Hauptthread das Ergebnis
func _im_hintergrund(arbeit: Callable, fertig: Callable) -> void:
	_thread = Thread.new()
	_thread.start(func():
		var r = arbeit.call()
		(func():
			_thread.wait_to_finish()
			_thread = null
			if not _abbruch:
				fertig.call(r)).call_deferred())


## Teile der eigenen exe: md5 -> [Ort, Länge]. Die Engine in Blöcken, das angehängte Spielpaket Datei für Datei
static func eigene_teile(pfad: String) -> Dictionary:
	var f := FileAccess.open(pfad, FileAccess.READ)
	if f == null or f.get_length() < 100:
		return {}
	var ende := f.get_length()
	f.seek(ende - 12)
	var start := ende - 12 - f.get_64()
	if f.get_32() != 0x43504447 or start < 0:
		return {}
	f.seek(start)
	if f.get_32() != 0x43504447 or f.get_32() < 3:
		return {}
	f.seek(start + 20)
	if f.get_32() & 1:                       # verschlüsseltes Verzeichnis
		return {}
	var basis := start + f.get_64()
	f.seek(start + f.get_64())
	var out := {}
	for i in f.get_32():
		f.seek(f.get_position() + 4 + _u32(f))
		var ort := basis + f.get_64()
		var lang := f.get_64()
		out[f.get_buffer(16).hex_encode()] = [ort, lang]
		f.seek(f.get_position() + 4)
	var o := 0
	while o < start:
		f.seek(o)
		var n := mini(BLOCK, start - o)
		var c := HashingContext.new()
		c.start(HashingContext.HASH_MD5)
		c.update(f.get_buffer(n))
		out[c.finish().hex_encode()] = [o, n]
		o += n
	return out


## 32-Bit-Zahl lesen, ohne die Stelle in der Datei zu verändern
static func _u32(f: FileAccess) -> int:
	var p := f.get_position()
	var v := f.get_32()
	f.seek(p)
	return v


## Was fehlt? Ergebnis: {"teile", "lokal", "stuecke": [[von, bis], …], "summe"} oder {} für „lieber alles laden“
func _planen(liste: PackedByteArray, pfad: String, voll: int) -> Dictionary:
	var d = JSON.parse_string(liste.decompress_dynamic(64 << 20, FileAccess.COMPRESSION_DEFLATE).get_string_from_utf8())
	if not d is Dictionary or int(d.get("v", 0)) != 1 or not d.get("teile") is Array:
		return {}
	var lokal := eigene_teile(pfad)
	if lokal.is_empty():
		return {}
	var fehlt := {}
	for t: Array in d["teile"]:
		var md5: String = t[0]
		if md5 != "" and (not lokal.has(md5) or lokal[md5][1] != int(t[1])):
			lokal.erase(md5)
			fehlt[int(t[2])] = int(t[2]) + int(t[3])
	var orte := fehlt.keys()
	orte.sort()
	var stuecke := []
	for von: int in orte:
		if not stuecke.is_empty() and von - stuecke[-1][1] <= LUECKE:
			stuecke[-1][1] = maxi(stuecke[-1][1], fehlt[von])
		else:
			stuecke.append([von, fehlt[von]])
	var klein := []
	var summe := 0
	for q: Array in stuecke:
		summe += q[1] - q[0]
		var a: int = q[0]
		while a < q[1]:
			klein.append([a, mini(a + STUECK, q[1])])
			a += STUECK
	if voll > 0 and summe > voll * 0.8:
		return {}
	return {"teile": d["teile"], "lokal": lokal, "stuecke": klein, "summe": summe, "sha": str(d.get("exe_sha256", "")), "ordner": DIR + "/teile-" + str(d.get("exe_sha256", "")).left(16)}


func _geplant(plan: Dictionary) -> void:
	if plan.is_empty():
		_voll_laden()
		return
	_plan = plan
	# angefangene Downloads anderer Versionen wegräumen, die dieser Version weiterverwenden
	for o in DirAccess.get_directories_at(DIR):
		if DIR + "/" + o != plan["ordner"]:
			_ordner_weg(DIR + "/" + o)
	DirAccess.make_dir_recursive_absolute(plan["ordner"])
	_offen = []
	_geladen = 0
	for q: Array in plan["stuecke"]:
		if _laenge(_stueck_datei(q)) == q[1] - q[0]:
			_geladen += q[1] - q[0]
		else:
			_offen.append([q[0], q[1], 0])
	_set_state(DOWNLOADING, "Lade Update …")
	_weiter()


func _stueck_datei(q: Array) -> String:
	return "%s/%d-%d" % [_plan["ordner"], q[0], q[1]]


static func _laenge(pfad: String) -> int:
	var f := FileAccess.open(pfad, FileAccess.READ)
	return f.get_length() if f != null else -1


static func _ordner_weg(pfad: String) -> void:
	for d in DirAccess.get_files_at(pfad):
		DirAccess.remove_absolute(pfad + "/" + d)
	DirAccess.remove_absolute(pfad)


## nächste Stücke anfordern; sind alle da, wird die neue exe gebaut
func _weiter() -> void:
	while _laufend.size() < ZUGLEICH and not _offen.is_empty():
		var q: Array = _offen.pop_front()
		var h := HTTPRequest.new()
		h.use_threads = true
		h.accept_gzip = false
		h.body_size_limit = q[1] - q[0]
		h.download_file = _stueck_datei(q) + ".tmp"
		add_child(h)
		_laufend[h] = q
		h.request_completed.connect(_stueck_da.bind(h))
		if h.request(str(remote["daten"]), ["Range: bytes=%d-%d" % [q[0], q[1] - 1]]) != OK:
			_stueck_da.call_deferred(HTTPRequest.RESULT_CANT_CONNECT, 0, PackedStringArray(), PackedByteArray(), h)
	if _laufend.is_empty() and _offen.is_empty():
		_set_state(INSTALLING, "Baue Update zusammen …")
		_bau = 0.0
		_im_hintergrund(_bauen.bind(_plan, exe_path, new_exe_path()), _gebaut)


func _stueck_da(result: int, code: int, _k: PackedStringArray, _b: PackedByteArray, h: HTTPRequest) -> void:
	if not _laufend.has(h):
		return
	var q: Array = _laufend[h]
	_laufend.erase(h)
	h.queue_free()
	if state != DOWNLOADING:
		return
	var ziel := _stueck_datei(q)
	if result == HTTPRequest.RESULT_SUCCESS and code == 206 and _laenge(ziel + ".tmp") == q[1] - q[0] and DirAccess.rename_absolute(ziel + ".tmp", ziel) == OK:
		_geladen += q[1] - q[0]
	else:
		q[2] += 1
		if q[2] >= VERSUCHE:
			for l: HTTPRequest in _laufend:
				l.cancel_request()
				l.queue_free()
			_laufend = {}
			_set_state(ERROR, "Download fehlgeschlagen (Fehler %d/%d) – geht beim nächsten Mal hier weiter" % [result, code])
			return
		await get_tree().create_timer(0.5 * q[2]).timeout
		if state != DOWNLOADING:
			return
		_offen.push_front(q)
	_weiter()


## Neue exe aus eigenen und geladenen Teilen schreiben (Hintergrund-Thread). "" oder eine Fehlermeldung
func _bauen(plan: Dictionary, alt: String, ziel: String) -> String:
	var quelle := FileAccess.open(alt, FileAccess.READ)
	var out := FileAccess.open(ziel, FileAccess.WRITE)
	if quelle == null or out == null:
		return "Spielordner ist schreibgeschützt – bitte den Installer neu herunterladen"
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	var stuecke: Array = plan["stuecke"]
	var teile: Array = plan["teile"]
	var offen := {}
	for i in teile.size():
		if _abbruch:
			return "abgebrochen"
		_bau = float(i) / teile.size()
		var t: Array = teile[i]
		var n := int(t[1])
		var hier = plan["lokal"].get(t[0])
		if t[0] == "" or hier != null:
			if hier != null:
				quelle.seek(hier[0])
			while n > 0:
				var b := PackedByteArray()
				if hier != null:
					b = quelle.get_buffer(mini(n, 4 << 20))
				else:
					b.resize(mini(n, 4 << 20))
				if b.is_empty():
					return "Eigene Spieldatei nicht lesbar"
				ctx.update(b)
				out.store_buffer(b)
				n -= b.size()
			continue
		# geladenes Teil, kann über zwei Stücke gehen
		var von := int(t[2])
		var bis := von + int(t[3])
		var roh := PackedByteArray()
		for q: Array in stuecke:
			if q[1] <= von or q[0] >= bis:
				continue
			if not offen.has(q[0]):
				offen[q[0]] = FileAccess.open("%s/%d-%d" % [plan["ordner"], q[0], q[1]], FileAccess.READ)
			var f: FileAccess = offen[q[0]]
			if f == null:
				return "Geladene Teile nicht lesbar"
			f.seek(maxi(von, q[0]) - q[0])
			roh.append_array(f.get_buffer(mini(bis, q[1]) - maxi(von, q[0])))
		if int(t[3]) != n:
			roh = roh.decompress(n, FileAccess.COMPRESSION_DEFLATE)
		if roh.size() != n:
			return "Geladene Teile beschädigt"
		ctx.update(roh)
		out.store_buffer(roh)
	var voll := out.get_error() != OK
	out.close()
	if voll:
		return "Zu wenig Speicherplatz für das Update"
	return "" if ctx.finish().hex_encode() == plan["sha"] else "Prüfsumme stimmt nicht"


func _gebaut(err: String) -> void:
	_ordner_weg(_plan["ordner"])
	_plan = {}
	if err.begins_with("Geladene") or err.begins_with("Prüfsumme") or err.begins_with("Eigene"):
		push_warning("Kleines Update: %s, lade alles" % err)
		DirAccess.remove_absolute(new_exe_path())
		state = AVAILABLE
		_voll_laden()
		return
	if err != "":
		DirAccess.remove_absolute(new_exe_path())
	_install_done(err)


# ---------------------------------------------------------------- Vollständiges Paket
func _voll_laden() -> void:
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


static func _mb(n: int) -> String:
	return ("%.1f" % (n / 1048576.0)).replace(".", ",") if n < 10 << 20 else "%d" % roundi(n / 1048576.0)


func _process(_dt: float) -> void:
	if state == INSTALLING and _bau > 0.0:
		if absf(_bau - progress) > 0.02:
			progress = _bau
			status_text = "Baue Update zusammen … %d %%" % int(_bau * 100.0)
			changed.emit()
		return
	if state != DOWNLOADING:
		return
	var got := 0
	var total := 0
	if _dl != null:
		total = int(remote.get("size", 0))
		if total <= 0:
			total = _dl.get_body_size()
		got = _dl.get_downloaded_bytes()
	elif not _plan.is_empty():
		total = _plan["summe"]
		got = _geladen
		for h: HTTPRequest in _laufend:
			got += h.get_downloaded_bytes()
	else:
		return
	var p := clampf(float(got) / float(maxi(1, total)), 0.0, 1.0)
	if absf(p - progress) > 0.004:
		progress = p
		status_text = "Lade Update %s … %d %%  (%s von %s MB)" % [_short(str(remote["label"])), int(p * 100.0), _mb(got), _mb(total)]
		changed.emit()


func _on_download(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	_dl.queue_free()
	_dl = null
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		_set_state(ERROR, "Download fehlgeschlagen (Fehler %d/%d) – nächster Versuch beim nächsten Start" % [result, code])
		return
	_bau = 0.0
	_set_state(INSTALLING, "Prüfe und entpacke Update …")
	_im_hintergrund(_install.bind(DIR + "/package.zip", str(remote.get("sha256", "")), new_exe_path()), _install_done)


## Läuft im Hintergrund-Thread: Prüfsumme, exe entpacken. Gibt "" oder eine Fehlermeldung zurück.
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
	_abbruch = true
	if _thread != null and _thread.is_started():
		_thread.wait_to_finish()

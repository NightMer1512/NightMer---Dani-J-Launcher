extends Node
# Aggiornamento del LAUNCHER (non del gioco) tramite le release di un repository GitHub.
#
# Come funziona
#   1. All'avvio (se attivo nelle impostazioni) chiama check(): legge l'ultima release
#      pubblicata nel repository e confronta il tag (es. v3.2.0) con VERSION.
#   2. Se c'è una versione più nuova avvisa l'interfaccia (segnale `state_changed`).
#   3. download() scarica l'asset della release (.exe oppure .zip) in user://launcher_update/.
#   4. install() scrive un piccolo script .bat, chiude il launcher, sostituisce i file
#      e riapre il launcher aggiornato. Funziona solo sul launcher esportato per Windows.
#
# Come pubblicare un aggiornamento
#   - Crea una release su GitHub nel repository indicato qui sotto.
#   - Il TAG deve essere la versione, es. "v3.2.0" (più alta di VERSION).
#   - Allega alla release il launcher esportato: un file .exe oppure uno .zip
#     (lo zip può contenere anche il file .pck). Il testo della release diventa
#     "Novità" nella schermata Aggiornamenti.

signal state_changed(state: int, message: String)
signal progress(percent: float, text: String)
signal release_found(version: String, notes: String, date_text: String, size_text: String, title: String)

# ---- CONFIGURAZIONE: repository GitHub che contiene le release del launcher
const OWNER := "NightMer1512"
const REPO := "NightMer---Dani-J-Launcher" # Repository ufficiale delle release del launcher
const VERSION := "3.6"                 # versione di questo launcher: aggiornala a ogni build

const WORK_DIR := "user://launcher_update"
const CHECK_MAX_AGE := 300               # controllo automatico: riusa i dati di meno di 5 minuti fa
const GitHub := preload("res://scripts/core/github_client.gd")
const Delta := preload("res://scripts/core/delta_patch.gd")
const HEADERS_DL := ["User-Agent: JumpInTheNightLauncher"]

enum State { IDLE, CHECKING, UP_TO_DATE, AVAILABLE, DOWNLOADING, READY, ERROR }

var state: State = State.IDLE
var latest_version := ""
var release_notes := ""
var release_url := ""
var release_date := ""
var asset_name := ""
var asset_url := ""
var asset_size := 0
var last_error := ""
var last_check_unix := 0

var github: Node
var _message := ""
var _dl: HTTPRequest
var _silent := false
var _file_path := ""
var _assets: Array = []
var _digest := ""
var _patch_failed := false
var _thread: Thread
var _speed_t := 0.0
var _speed_bytes := 0
var _speed := 0.0


func _ready() -> void:
	_dl = HTTPRequest.new()
	_dl.use_threads = true
	_dl.timeout = 0.0
	add_child(_dl)
	_dl.request_completed.connect(_on_download_done)
	set_process(false)


static func releases_url() -> String:
	return "https://api.github.com/repos/%s/%s/releases?per_page=100" % [OWNER, REPO]


func repo_name() -> String:
	return "%s/%s" % [OWNER, REPO]


# l'installazione automatica richiede il launcher esportato su Windows
func can_self_update() -> bool:
	return OS.get_name() == "Windows" and not OS.has_feature("editor")


func is_busy() -> bool:
	return state == State.CHECKING or state == State.DOWNLOADING


func has_update() -> bool:
	return state == State.AVAILABLE or state == State.DOWNLOADING or state == State.READY


# ================================================================ CONTROLLO

# silent = true: controllo automatico all'avvio (nessun errore rumoroso se sei offline)
func check(silent: bool = false) -> void:
	if is_busy():
		return
	_silent = silent
	last_error = ""
	_set_state(State.CHECKING, "Controllo aggiornamenti su GitHub...")
	github.fetch(releases_url(), _on_release_data, CHECK_MAX_AGE, not silent)


func _on_release_data(res: Dictionary) -> void:
	if state == State.DOWNLOADING or state == State.READY:
		return
	var retry := state != State.CHECKING
	if retry:
		_silent = true
	last_error = res["message"]
	var releases = res["data"]
	if not releases is Array:
		if not (retry and state == State.AVAILABLE):
			_fail(res["message"])
		return
	last_check_unix = int(res["fetched_at"])
	var data: Dictionary = GitHub.latest_release(releases)
	if data.is_empty():
		_fail("Nessuna release trovata in %s. Pubblica una release con il tag della versione." % repo_name())
		return
	latest_version = str(data.get("tag_name", "")).strip_edges()
	release_url = str(data.get("html_url", ""))
	release_notes = str(data.get("body", ""))     # Markdown: l'anteprima lo pulisce
	var release_name := str(data.get("name", "")).strip_edges()
	release_date = _fmt_date(str(data.get("published_at", "")))
	_pick_asset(data.get("assets", []))
	if latest_version == "":
		_fail("La release non ha un tag di versione.")
		return
	var note := "" if res["error"] == "" else " " + GitHub.status_text(res) + "."
	var new_state := State.UP_TO_DATE
	var message := "Il launcher è aggiornato."
	if is_newer(latest_version, VERSION):
		new_state = State.AVAILABLE
		message = "È disponibile la versione %s." % latest_version
	message += note
	if retry and state == new_state and message == _message:
		return
	_message = message
	_set_state(new_state, message)
	release_found.emit(latest_version, release_notes, release_date, _fmt_size(asset_size), release_name)


func _pick_asset(assets) -> void:
	asset_name = ""
	asset_url = ""
	asset_size = 0
	_digest = ""
	if typeof(assets) != TYPE_ARRAY:
		return
	_assets = assets
	if not _patch_failed:
		var patch := Delta.find_asset(assets, VERSION)
		if not patch.is_empty():
			_use_asset(patch)
			return
	var best = null
	var best_score := -1
	for a in assets:
		if typeof(a) != TYPE_DICTIONARY:
			continue
		var n := str(a.get("name", "")).to_lower()
		var score := -1
		if n.ends_with(".zip"):
			score = 2
		if score >= 0 and ("launcher" in n or "jitn" in n or "nightmer" in n):
			score += 1
		if score > best_score:
			best_score = score
			best = a
	if best != null:
		_use_asset(best)


func _use_asset(a: Dictionary) -> void:
	asset_name = str(a.get("name", ""))
	asset_url = str(a.get("browser_download_url", ""))
	asset_size = int(a.get("size", 0))
	_digest = str(a.get("digest", ""))


# ================================================================ DOWNLOAD

func download() -> void:
	if state != State.AVAILABLE and state != State.ERROR:
		return
	if asset_url == "":
		_fail("La release non contiene un file .zip da scaricare.")
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(WORK_DIR))
	_file_path = ProjectSettings.globalize_path(WORK_DIR).path_join(asset_name)
	if FileAccess.file_exists(_file_path):
		DirAccess.remove_absolute(_file_path)
	_dl.download_file = _file_path
	var err := _dl.request(asset_url, HEADERS_DL)
	if err != OK:
		_fail("Download non avviato (errore %d)." % err)
		return
	_speed_t = 0.0
	_speed_bytes = 0
	_speed = 0.0
	_set_state(State.DOWNLOADING, "Download di %s..." % asset_name)
	set_process(true)


func cancel_download() -> void:
	if state != State.DOWNLOADING or (_thread and _thread.is_alive()):
		return
	_dl.cancel_request()
	set_process(false)
	if FileAccess.file_exists(_file_path):
		DirAccess.remove_absolute(_file_path)
	_set_state(State.AVAILABLE, "Download annullato.")


func _process(delta: float) -> void:
	if state != State.DOWNLOADING:
		return
	var got := _dl.get_downloaded_bytes()
	var total := _dl.get_body_size()
	if total <= 0:
		total = asset_size
	_speed_t += delta
	if _speed_t >= 0.5:
		_speed = float(got - _speed_bytes) / _speed_t
		_speed_bytes = got
		_speed_t = 0.0
	var pct := 0.0
	if total > 0:
		pct = clampf(float(got) / float(total) * 100.0, 0.0, 100.0)
	progress.emit(pct, "%s di %s · %s/s" % [_fmt_size(got), _fmt_size(total), _fmt_size(int(_speed))])


func _on_download_done(result: int, code: int, _h: PackedStringArray, _b: PackedByteArray) -> void:
	set_process(false)
	if result != HTTPRequest.RESULT_SUCCESS or code < 200 or code >= 300:
		_fail("Download non riuscito (codice %d)." % code)
		return
	var got := _file_len(_file_path)
	if asset_size > 0 and got != asset_size:
		_fail("Il file scaricato è incompleto (%s su %s)." % [_fmt_size(got), _fmt_size(asset_size)])
		return
	if _digest.begins_with("sha256:") and FileAccess.get_sha256(_file_path) != _digest.trim_prefix("sha256:").to_lower():
		DirAccess.remove_absolute(_file_path)
		_fail("Controllo SHA-256 non riuscito. Riprova.")
		return
	progress.emit(100.0, "%s scaricati" % _fmt_size(got))
	if asset_name.ends_with(Delta.EXT):
		_thread = Thread.new()
		_thread.start(_patch_worker.bind(_file_path, OS.get_executable_path().get_base_dir(), _stage_dir()))
		return
	_set_state(State.READY, "Aggiornamento scaricato. Riavvia il launcher per installarlo.")


func _stage_dir() -> String:
	return ProjectSettings.globalize_path(WORK_DIR).path_join("stage")


func _patch_worker(patch: String, old_dir: String, stage: String) -> void:
	_remove_tree(stage)
	_patch_done.call_deferred(Delta.apply(patch, old_dir, stage))


func _patch_done(err: String) -> void:
	_thread.wait_to_finish()
	if err == "":
		_set_state(State.READY, "Aggiornamento pronto. Riavvia il launcher per installarlo.")
		return
	# ripiego: scarico il pacchetto completo
	push_warning("Patch non applicata: " + err)
	_patch_failed = true
	_pick_asset(_assets)
	state = State.AVAILABLE
	download()


func _exit_tree() -> void:
	if _thread and _thread.is_started():
		_thread.wait_to_finish()


static func _remove_tree(path: String) -> void:
	var d := DirAccess.open(path)
	if d == null:
		return
	d.include_hidden = true
	for f in d.get_files():
		d.remove(f)
	for s in d.get_directories():
		_remove_tree(path.path_join(s))
	DirAccess.remove_absolute(path)


# ================================================================ INSTALLAZIONE


func install_and_restart() -> bool:
	if state != State.READY or not can_self_update():
		return false

	var patched := asset_name.ends_with(Delta.EXT)
	if not patched and not asset_name.to_lower().ends_with(".zip"):
		_fail("Per questo aggiornamento è richiesto un archivio ZIP.")
		return false

	var work := ProjectSettings.globalize_path(WORK_DIR).replace("/", "\\")
	var exe := OS.get_executable_path().replace("/", "\\")
	var exe_dir := exe.get_base_dir()
	var src := _file_path.replace("/", "\\")
	var stage := work.path_join("stage").replace("/", "\\")
	var ps1 := work.path_join("apply_update.ps1").replace("/", "\\")

	var ps_lines := PackedStringArray()
	ps_lines.append("$ErrorActionPreference = 'Stop'")
	ps_lines.append("$parentPid = %d" % OS.get_process_id())
	ps_lines.append("$archive = '%s'" % src.replace("'", "''"))
	ps_lines.append("$stage = '%s'" % stage.replace("'", "''"))
	ps_lines.append("$install = '%s'" % exe_dir.replace("'", "''"))
	ps_lines.append("$exe = '%s'" % exe.replace("'", "''"))
	ps_lines.append("$work = '%s'" % work.replace("'", "''"))

	ps_lines.append("try {")
	ps_lines.append("    Wait-Process -Id $parentPid -ErrorAction SilentlyContinue")
	if not patched:   # con la patch la cartella stage e' gia' pronta e verificata
		ps_lines.append("    if (Test-Path -LiteralPath $stage) { Remove-Item -LiteralPath $stage -Recurse -Force }")
		ps_lines.append("    Expand-Archive -LiteralPath $archive -DestinationPath $stage -Force")

	ps_lines.append("    $newExe = Get-ChildItem -LiteralPath $stage -Filter 'Launcher.exe' -File -Recurse | Select-Object -First 1")
	ps_lines.append("    if ($null -eq $newExe) { throw 'Launcher.exe non trovato nello ZIP.' }")

	ps_lines.append("    $newPck = Join-Path $newExe.DirectoryName 'Launcher.pck'")
	ps_lines.append("    if (!(Test-Path -LiteralPath $newPck)) { throw 'Launcher.pck non trovato.' }")

	var swap := [
		"    $src = $newExe.DirectoryName",
		"    $names = @('Launcher.exe','Launcher.pck','NightMer.ico') | Where-Object { Test-Path -LiteralPath (Join-Path $src $_) }",
		"    foreach ($n in $names) { $d = Join-Path $install $n; if (Test-Path -LiteralPath $d) { Copy-Item -LiteralPath $d -Destination ($d + '.bak') -Force } }",
		"    try {",
		"        foreach ($n in $names) {",
		"            $d = Join-Path $install $n; $s = Join-Path $src $n",
		"            Copy-Item -LiteralPath $s -Destination $d -Force",
		"            if ((Get-FileHash -LiteralPath $d).Hash -ne (Get-FileHash -LiteralPath $s).Hash) { throw \"Verifica fallita: $n\" }",
		"        }",
		"    } catch {",
		"        foreach ($n in $names) { $d = Join-Path $install $n; if (Test-Path -LiteralPath ($d + '.bak')) { Copy-Item -LiteralPath ($d + '.bak') -Destination $d -Force } }",
		"        throw",
		"    }",
		"    foreach ($n in $names) { Remove-Item -LiteralPath (Join-Path $install ($n + '.bak')) -Force -ErrorAction SilentlyContinue }",
	]
	ps_lines.append_array(PackedStringArray(swap))

	ps_lines.append("    Start-Process -FilePath $exe")
	ps_lines.append("} catch {")
	ps_lines.append("    $_ | Out-File -FilePath (Join-Path $work 'update_error.txt') -Force")
	ps_lines.append("    if (Test-Path -LiteralPath $exe) { Start-Process -FilePath $exe }")
	ps_lines.append("}")

	var f := FileAccess.open(ps1, FileAccess.WRITE)
	if f == null:
		_fail("Impossibile creare lo script PowerShell.")
		return false

	f.store_string("\r\n".join(ps_lines) + "\r\n")
	f.close()

	var pid := OS.create_process("powershell.exe", [
		"-NoProfile",
		"-ExecutionPolicy", "Bypass",
		"-File", ps1
	])

	if pid <= 0:
		_fail("Impossibile avviare il programma di aggiornamento.")
		return false

	get_tree().quit()
	return true



func open_release_page() -> void:
	var url := release_url if release_url != "" else "https://github.com/%s/%s/releases" % [OWNER, REPO]
	OS.shell_open(url)


# ================================================================ UTILITÀ

func _set_state(s: State, message: String) -> void:
	state = s
	state_changed.emit(int(s), message)


func _fail(message: String) -> void:
	last_error = message
	_set_state(State.ERROR, message)


# confronta versioni tipo "v3.2.0" / "3.10.1" numero per numero
static func is_newer(candidate: String, current: String) -> bool:
	var a := _parts(candidate)
	var b := _parts(current)
	for i in maxi(a.size(), b.size()):
		var x: int = a[i] if i < a.size() else 0
		var y: int = b[i] if i < b.size() else 0
		if x != y:
			return x > y
	return false


static func _parts(v: String) -> Array:
	var clean := v.strip_edges().trim_prefix("v").trim_prefix("V")
	clean = clean.split("-")[0].split("+")[0]
	var out: Array = []
	for p in clean.split("."):
		out.append(int(p))
	return out


static func _fmt_date(iso: String) -> String:
	if iso.length() < 10:
		return ""
	var months := ["gennaio", "febbraio", "marzo", "aprile", "maggio", "giugno", "luglio", "agosto", "settembre", "ottobre", "novembre", "dicembre"]
	var m := clampi(int(iso.substr(5, 2)), 1, 12)
	return "%d %s %s" % [int(iso.substr(8, 2)), months[m - 1], iso.substr(0, 4)]


static func _fmt_size(b: int) -> String:
	if b <= 0:
		return "-"
	if b >= 1024 * 1024:
		return "%.1f MB" % (float(b) / 1048576.0)
	return "%d KB" % int(ceil(float(b) / 1024.0))


static func _file_len(path: String) -> int:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return 0
	var n := f.get_length()
	f.close()
	return n

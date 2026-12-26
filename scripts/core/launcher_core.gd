extends Node
# Logica del launcher: release GitHub, download a blocchi con pausa/ripresa,
# verifica dimensione e SHA-256, installazione protetta con rollback, avvio e disinstallazione.
#
# È identica alla v2.2 (nessun servizio è stato riscritto): la v3.0 cambia solo
# l'interfaccia. L'interfaccia riceve gli aggiornamenti di stato tramite i segnali
# `state_changed` e `progress` e chiama i metodi pubblici qui sotto.

signal state_changed(state: int, message: String, button_text: String, enabled: bool)
signal progress(percent: float, status: String, size_text: String)
signal speeds(download: String, read: String, write: String)
signal graph_sample(dl: float, rd: float, wr: float)
signal release_loaded(version: String, title: String, body: String)
signal release_failed(reason: String)
signal game_started()
signal game_exited(exit_code: int, duration: int, start_unix: int)   # il gioco si è chiuso (codice -1 = sconosciuto)
const ReleaseImage := preload("res://scripts/core/release_image.gd")
signal news_loaded(releases: Array)
signal news_failed(reason: String)
signal verify_finished(result: Dictionary)   # fine di "Verifica e ripara": ok, controllati, danneggiati, ripristinati, messaggio
signal disk_space_low(message: String)       # spazio su disco insufficiente: il download non parte

const SettingsScript := preload("res://scripts/core/settings.gd")
const GitHub := preload("res://scripts/core/github_client.gd")
const P := preload("res://scripts/ui/ui_palette.gd")

const OWNER := "NightMer1512"
const REPO := "only-upProject"
const LAUNCHER_VERSION := "3.6"

# ---- il gioco
const GAME_TITLE := "Jump in the Night"
const GAME_FOLDER := "Jump in the Night"        # cartella che si trova DENTRO lo ZIP della release
const GAME_EXE := "Jump in the Night.exe"

# ---- download
const CHUNK_SIZE := 16 * 1024 * 1024            # dimensione di ogni blocco scaricato
const HASH_FAILED := 1000
const PATCH_FAILED := 1001
const Delta := preload("res://scripts/core/delta_patch.gd")
const MANIFEST_FILE := "files-manifest.json"    # impronte SHA-256 dei file del gioco, salvate a ogni installazione
const SPACE_MARGIN := 100 * 1024 * 1024         # margine di sicurezza (oltre al 5%) per il controllo dello spazio
const CHECK_MAX_AGE := 600                       # controllo automatico: riusa i dati di meno di 10 minuti fa
const HEADERS_DOWNLOAD := ["User-Agent: JumpInTheNightLauncher"]

enum State { CHECKING, NEEDS_UPDATE, DOWNLOADING, EXTRACTING, READY, ERROR }

# ---- notizie: tutte le release pubblicate su GitHub (una sezione per versione)
const NEWS_CACHE := "user://news_cache.json"
const NEWS_MAX_AGE := 900
# un solo indirizzo per versione del gioco e notizie: una richiesta vale per entrambi
var releases_url := "https://api.github.com/repos/%s/%s/releases?per_page=100" % [OWNER, REPO]
var github: Node
var news_status := ""
var news_status_color := P.SUCCESS
var news_releases: Array = []
var news_loading := false

# ---- stato
var settings
var state: State = State.CHECKING
var install_dir := ""
var zip_path := ""
var part_path := ""
var history_path := ""
var staging_dir := ""
var latest_version := ""
var release_title := ""
var release_body := ""
var download_url := ""
var expected_zip_size := 0
var expected_zip_digest := ""
var thread: Thread
var _assets: Array = []
var _full_asset := {}
var _patch_failed := false
var http: HTTPRequest
var last_error := ""

var _paused := false
var _range_ok := true
var _download_offset := 0
var _speed_timer := 0.0
var _speed_last_bytes := 0
var _speed_mb := 0.0
var _io_last_size := 0
var _zip_bytes := 0
var _zip_ratio := 1.0
var _game_pid := -1
var _game_start_unix := 0
var _game_start_msec := 0
var _pid_timer := 0.0
var _last_percent := -1.0
var _op := ""                      # "" = installazione normale, "verify" = controllo file, "repair" = riparazione
var _repair_targets: Array = []    # file da ripristinare (vuoto = confronto completo con lo ZIP)
var _verify_done := 0              # byte controllati finora (scritto dal thread di verifica)
var _verify_total := 0
var _verify_speed_last := 0
var _manifest_pending := {}        # impronte dei file appena estratti, scritte a installazione finita
var _repair_stats := {}


# ================================================================ AVVIO

func setup(cfg, client: Node) -> void:
	settings = cfg
	github = client
	install_dir = settings.install_dir
	zip_path = ProjectSettings.globalize_path("user://update.zip")
	part_path = ProjectSettings.globalize_path("user://update.part")
	history_path = ProjectSettings.globalize_path("user://history.json")
	staging_dir = ProjectSettings.globalize_path("user://install-staging")
	DirAccess.make_dir_recursive_absolute(install_dir)
	http = HTTPRequest.new()
	add_child(http)
	http.request_completed.connect(_on_request_completed)
	# le impostazioni cambiate dal launcher arrivano qui (require_confirmation) e vengono salvate
	get_tree().root.files_dropped.connect(func(_files): pass)  # segnaposto: nessun effetto



func start() -> void:
	if settings.check_updates_on_start or not is_installed():
		check_for_updates(true)
	else:
		_set_state(State.READY, "Controllo automatico degli aggiornamenti disattivato", "PLAY", true)


func _exit_tree() -> void:
	if thread and thread.is_started():
		thread.wait_to_finish()


# ================================================================ PERCORSI E VERSIONE INSTALLATA

func version_file() -> String:
	return install_dir + "/version.txt"


func game_path() -> String:
	return install_dir + "/" + GAME_FOLDER + "/" + GAME_EXE


# il gioco è considerato installato se il suo eseguibile si trova nella cartella di installazione
func is_installed() -> bool:
	return FileAccess.file_exists(game_path())


func installed_version() -> String:
	var f := FileAccess.open(version_file(), FileAccess.READ)
	if f == null:
		return "sconosciuta"
	var text := f.get_as_text().strip_edges()
	return text if text != "" else "sconosciuta"


func installed_size() -> int:
	return _dir_size(install_dir)


func is_busy() -> bool:
	return state == State.DOWNLOADING or state == State.EXTRACTING or state == State.CHECKING


func is_paused() -> bool:
	return _paused


func is_verifying() -> bool:
	return state == State.EXTRACTING and _op == "verify"


func is_repairing() -> bool:
	return _op == "repair" and (state == State.DOWNLOADING or state == State.EXTRACTING or _paused)


func game_running() -> bool:
	return _game_pid > 0 and OS.is_process_running(_game_pid)


func _file_len(path: String) -> int:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return 0
	return f.get_length()


func _dir_size(path: String) -> int:
	var total := 0
	var dir := DirAccess.open(path)
	if dir == null:
		return 0
	for f in dir.get_files():
		var fa := FileAccess.open(path + "/" + f, FileAccess.READ)
		if fa:
			total += fa.get_length()
	for d in dir.get_directories():
		total += _dir_size(path + "/" + d)
	return total


# ================================================================ STATO

func _set_state(new_state: State, message: String, button_text: String, enabled: bool) -> void:
	state = new_state
	if new_state == State.ERROR:
		_op = ""
		_repair_targets = []
	state_changed.emit(int(new_state), message, button_text, enabled)


func _on_check_failed() -> void:
	if is_installed():
		_set_state(State.READY, "Impossibile controllare gli aggiornamenti (sei offline?)", "PLAY", true)
	else:
		_set_state(State.ERROR, "Connessione non riuscita. Controlla internet.", "RIPROVA", true)


# ================================================================ 1. CONTROLLO VERSIONE

func check_for_updates(force: bool = true) -> void:
	if state == State.DOWNLOADING or state == State.EXTRACTING:
		return
	_set_state(State.CHECKING, "Controllo aggiornamenti...", "ATTENDERE", false)
	github.fetch(releases_url, _on_release_data, CHECK_MAX_AGE, force)


func _on_request_completed(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	if state == State.DOWNLOADING:
		_handle_download(result, code)


func _on_release_data(res: Dictionary) -> void:
	# un tentativo automatico riuscito più tardi non deve disturbare download, verifica o partita
	var retry := state != State.CHECKING
	if retry and (state == State.DOWNLOADING or state == State.EXTRACTING or _op != "" or _paused or game_running()):
		return
	var releases = res["data"]
	var data: Dictionary = GitHub.latest_release(releases) if releases is Array else {}
	var offline: bool = res["error"] == "offline"
	if data.is_empty() or (offline and not is_installed()):
		if retry and data.is_empty():
			return
		if res["error"] == "rate":
			last_error = res["message"]
			if is_installed():
				_set_state(State.READY, last_error, "PLAY", true)
			else:
				_set_state(State.ERROR, last_error, "RIPROVA", true)
			release_failed.emit(last_error)
			return
		_on_check_failed()
		release_failed.emit("Controllo non riuscito.")
		return

	latest_version = str(data.get("tag_name", ""))
	release_title = str(data.get("name", ""))
	release_body = _clean_markdown(str(data.get("body", "")))

	download_url = ""
	expected_zip_size = 0
	expected_zip_digest = ""
	for asset in data.get("assets", []):
		if str(asset.get("name", "")).ends_with(".zip"):
			download_url = str(asset.get("browser_download_url", ""))
			expected_zip_size = int(asset.get("size", 0))
			expected_zip_digest = str(asset.get("digest", ""))
			_full_asset = asset
			break
	_assets = data.get("assets", [])
	_patch_failed = false

	release_loaded.emit(latest_version, release_title, release_body)

	if latest_version == "" or download_url == "":
		last_error = "Nessun file ZIP trovato nell'ultima release."
		_set_state(State.ERROR, last_error, "RIPROVA", true)
		return

	var installed := is_installed()
	if offline and installed and installed_version() != latest_version:
		_set_state(State.READY, "Impossibile controllare gli aggiornamenti (sei offline?)", "PLAY", true)
	elif installed and installed_version() == latest_version:
		_set_state(State.READY, "Gioco aggiornato (%s)" % latest_version, "PLAY", true)
	elif _paused:
		_set_state(State.NEEDS_UPDATE, "Download in pausa", "RIPRENDI", true)
	elif installed:
		_set_state(State.NEEDS_UPDATE, "Nuova versione disponibile: %s" % latest_version, "AGGIORNA", true)
	else:
		_set_state(State.NEEDS_UPDATE, "Ultima versione: %s" % latest_version, "INSTALLA", true)


func _clean_markdown(text: String) -> String:
	var lines := PackedStringArray()
	for line in text.replace("\r", "").split("\n"):
		var l: String = line.strip_edges()
		while l.begins_with("#"):
			l = l.substr(1)
		l = l.strip_edges().replace("**", "").replace("`", "")
		if l.begins_with("- "):
			l = "•  " + l.substr(2)
		lines.append(l)
	return "\n".join(lines).strip_edges()


# ================================================================ NOTIZIE (tutte le release)
# Ogni release GitHub è una sezione di notizie: il tag (v1.0.0, v2.0.0...) è il suo "percorso" e il
# testo della release è il contenuto. Pubblicando una nuova release, la sezione compare da sola.

# ultime notizie salvate sul disco: servono per mostrare qualcosa subito e anche offline
func load_news_cache() -> Array:
	var f := FileAccess.open(NEWS_CACHE, FileAccess.READ)
	if f == null:
		return []
	var data = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_ARRAY:
		return []
	news_releases = data
	return news_releases


func fetch_news(force: bool = false) -> void:
	if news_loading:
		return
	news_loading = true
	github.fetch(releases_url, _on_news_data, NEWS_MAX_AGE, force)


func _on_news_data(res: Dictionary) -> void:
	news_loading = false
	news_status = GitHub.status_text(res)
	news_status_color = P.SUCCESS if res["error"] == "" else P.WARNING
	var data = res["data"]
	if not data is Array:
		news_failed.emit(res["message"])
		return
	var list: Array = []
	for r in data:
		if typeof(r) != TYPE_DICTIONARY or bool(r.get("draft", false)):
			continue
		var tag := str(r.get("tag_name", "")).strip_edges()
		if tag == "":
			continue
		var cover: Dictionary = ReleaseImage.pick(r)
		list.append({
			"image": cover["url"],
			"image_key": cover["key"],
			"tag": tag,
			"name": str(r.get("name", "")).strip_edges(),
			"body": str(r.get("body", "")),
			"date": str(r.get("published_at", r.get("created_at", ""))),
			"url": str(r.get("html_url", "")),
			"prerelease": bool(r.get("prerelease", false)),
		})
	# dalla più recente alla più vecchia (le date ISO si confrontano come testo)
	list.sort_custom(func(a, b): return str(a["date"]) > str(b["date"]))
	news_releases = list
	var f := FileAccess.open(NEWS_CACHE, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(list))
	news_loaded.emit(list)


# ================================================================ AZIONE PRINCIPALE (PLAY / INSTALLA / AGGIORNA / RIPRENDI)

# restituisce true se serve chiedere la cartella di installazione all'utente
func wants_install_dialog() -> bool:
	return state == State.NEEDS_UPDATE and not is_installed() and not _paused and not FileAccess.file_exists(zip_path)


func primary_action() -> void:
	match state:
		State.NEEDS_UPDATE:
			# prima installazione: chiedo dove installare (come fa Epic); aggiornamenti e riprese partono subito
			if is_installed() or _paused or FileAccess.file_exists(zip_path):
				start_download()
		State.READY:
			launch_game()
		State.ERROR:
			check_for_updates()


# ================================================================ 2. DOWNLOAD (a blocchi, con pausa e ripresa)
# Lo ZIP viene scaricato a pezzi da CHUNK_SIZE byte con l'intestazione HTTP "Range".
# Ogni pezzo completato viene accodato a update.zip: se metti in pausa (o chiudi il launcher)
# si riparte dall'ultimo byte salvato. Se il server ignora "Range" si scarica il file intero.

# patch dalla versione installata, se esiste; altrimenti il pacchetto completo
func _choose_package() -> void:
	if _full_asset.is_empty():
		return
	var a: Dictionary = {}
	if _op != "repair" and is_installed() and not _patch_failed:
		a = Delta.find_asset(_assets, installed_version())
	if a.is_empty():
		a = _full_asset
	download_url = str(a.get("browser_download_url", ""))
	expected_zip_size = int(a.get("size", 0))
	expected_zip_digest = str(a.get("digest", ""))


func _is_patch() -> bool:
	return download_url.ends_with(Delta.EXT)


func start_download() -> void:
	_choose_package()
	# prima di scaricare: c'è abbastanza spazio? (vale per installazione, aggiornamento, ripresa e riparazione)
	var space := space_report(install_dir, _op == "repair")
	if not space["ok"]:
		_op = ""
		_repair_targets = []
		var label := "AGGIORNA" if is_installed() else "INSTALLA"
		_set_state(State.NEEDS_UPDATE, str(space["text"]), label, true)
		disk_space_low.emit(str(space["text"]))
		return
	_paused = false
	_range_ok = true

	# un file parziale vale solo se appartiene allo stesso indirizzo di download
	var url_path := ProjectSettings.globalize_path("user://update-url.txt")
	var saved_url := ""
	var uf := FileAccess.open(url_path, FileAccess.READ)
	if uf:
		saved_url = uf.get_as_text().strip_edges()
		uf.close()
	if saved_url != download_url or expected_zip_size <= 0:
		DirAccess.remove_absolute(zip_path)
	var uw := FileAccess.open(url_path, FileAccess.WRITE)
	if uw:
		uw.store_string(download_url)
		uw.close()

	_download_offset = _file_len(zip_path)
	if expected_zip_size > 0 and _download_offset > expected_zip_size:
		DirAccess.remove_absolute(zip_path)
		_download_offset = 0

	_speed_timer = 0.0
	_speed_last_bytes = _download_offset
	_speed_mb = 0.0
	_reset_graphs()
	_set_state(State.DOWNLOADING, "Download in corso...", "DOWNLOAD...", false)
	_emit_progress(true)

	if expected_zip_size > 0 and _download_offset == expected_zip_size:
		_finish_download()  # il file era già stato scaricato per intero
		return
	_request_next_chunk()


# ================================================================ CONTROLLO SPAZIO SU DISCO
# Servono: lo ZIP (ancora da scaricare) + la cartella temporanea dove viene estratto (disco del launcher),
# e la cartella finale del gioco (disco di installazione). Se è lo stesso disco la cartella temporanea viene
# solo spostata (non copiata), quindi basta ZIP + file estratti; se sono dischi diversi si controllano entrambi.
# Dimensione installata: stimata dal rapporto ZIP / file estratti dell'ultima installazione (se manca, 2x lo ZIP).

func _known_ratio() -> float:
	var f := FileAccess.open(history_path, FileAccess.READ)
	if f == null:
		return 0.0
	var data = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_DICTIONARY or not data.has("ratio"):
		return 0.0
	return clampf(float(data["ratio"]), 0.05, 1.0)


# byte liberi sul disco che contiene `path` (si risale alla prima cartella esistente); -1 = non lo so
func free_space(path: String) -> int:
	var p := path
	while p != "" and not DirAccess.dir_exists_absolute(p):
		var parent := p.get_base_dir()
		if parent == p:
			break
		p = parent
	var d := DirAccess.open(p)
	if d == null:
		return -1
	var left := d.get_space_left()
	return left if left >= 0 else -1


func _same_volume(a: String, b: String) -> bool:
	if OS.get_name() == "Windows":
		return a.substr(0, 2).to_lower() == b.substr(0, 2).to_lower()
	return true


func _drive_name(path: String) -> String:
	if OS.get_name() == "Windows" and path.length() >= 2 and path[1] == ":":
		return path.substr(0, 2).to_upper()
	return path


# Restituisce: known (la dimensione è nota), ok, need / free (byte, del disco più in difficoltà) e text (messaggio pronto).
func space_report(target_install_dir: String, repair: bool = false) -> Dictionary:
	if expected_zip_size <= 0:
		return {"known": false, "ok": true, "need": 0, "free": -1, "text": ""}
	var remaining_zip := expected_zip_size - mini(_file_len(zip_path), expected_zip_size)
	var ratio := _known_ratio()
	var est_installed := int(expected_zip_size / ratio) if ratio > 0.0 else expected_zip_size * 2
	if _is_patch():
		est_installed = int(installed_size() * 1.2)   # la patch ricostruisce tutto il gioco in una cartella temporanea
	var margin := int(est_installed * 0.05) + SPACE_MARGIN
	var need_launcher := remaining_zip + est_installed + margin            # ZIP + cartella temporanea
	var need_game := (0 if repair else est_installed) + margin             # cartella finale (in riparazione: solo i file da sostituire)

	var launcher_path := ProjectSettings.globalize_path("user://")
	var free_launcher := free_space(launcher_path)
	var free_game := free_space(target_install_dir)

	var checks: Array = []   # [necessario, libero, nome del disco, ruolo]
	if _same_volume(launcher_path, target_install_dir):
		checks.append([need_launcher, free_game if free_game >= 0 else free_launcher, _drive_name(target_install_dir), ""])
	else:
		checks.append([need_launcher, free_launcher, _drive_name(launcher_path), " (download temporaneo del launcher)"])
		checks.append([need_game, free_game, _drive_name(target_install_dir), " (cartella di installazione)"])

	var worst_need := 0
	var worst_free := -1
	for c in checks:
		if int(c[1]) < 0:
			continue   # spazio non leggibile: non blocco l'utente
		if worst_free < 0 or int(c[1]) - int(c[0]) < worst_free - worst_need:
			worst_need = int(c[0])
			worst_free = int(c[1])
		if int(c[1]) < int(c[0]):
			var text := "Spazio su disco insufficiente: servono circa %s, ne restano %s sul disco %s%s. Libera spazio o scegli un'altra cartella." % [_fmt_size(int(c[0])), _fmt_size(maxi(int(c[1]), 0)), c[2], c[3]]
			return {"known": true, "ok": false, "need": int(c[0]), "free": int(c[1]), "text": text}
	return {"known": true, "ok": true, "need": worst_need, "free": worst_free,
		"text": "Spazio necessario: circa %s · Disponibile: %s" % [_fmt_size(worst_need), _fmt_size(worst_free) if worst_free >= 0 else "?"]}


func _reset_graphs() -> void:
	graph_sample.emit(-1.0, -1.0, -1.0)
	speeds.emit("0.0 MB/s", "0.0 MB/s", "0.0 MB/s")


func _request_next_chunk() -> void:
	DirAccess.remove_absolute(part_path)
	var headers: Array = HEADERS_DOWNLOAD.duplicate()
	if expected_zip_size > 0 and _range_ok:
		var last := mini(_download_offset + CHUNK_SIZE, expected_zip_size) - 1
		headers.append("Range: bytes=%d-%d" % [_download_offset, last])
	http.download_file = part_path
	var err := http.request(download_url, PackedStringArray(headers))
	if err != OK:
		last_error = "Impossibile avviare il download."
		_set_state(State.ERROR, last_error, "RIPROVA", true)


func _handle_download(result: int, code: int) -> void:
	if code == 403:
		last_error = "GitHub ha rifiutato il download (403). Riprova più tardi."
		_set_state(State.ERROR, last_error, "RIPROVA", true)
		return
	if code == 416:
		# intervallo non valido: il parziale è inutilizzabile, si riparte da zero
		DirAccess.remove_absolute(zip_path)
		last_error = "Il file parziale non era valido. Riprova per scaricare da capo."
		_set_state(State.ERROR, last_error, "RIPROVA", true)
		return
	if result != HTTPRequest.RESULT_SUCCESS or (code != 200 and code != 206):
		DirAccess.remove_absolute(part_path)
		last_error = "Download non riuscito. Riprova: riparte da dove si è fermato."
		_set_state(State.ERROR, last_error, "RIPROVA", true)
		return

	if code == 200:
		# il server ha ignorato l'intervallo (o non ne abbiamo chiesto uno): il file parziale è lo ZIP intero
		_range_ok = false
		DirAccess.remove_absolute(zip_path)
		if DirAccess.rename_absolute(part_path, zip_path) != OK:
			last_error = "Impossibile salvare il file scaricato."
			_set_state(State.ERROR, last_error, "RIPROVA", true)
			return
		_download_offset = _file_len(zip_path)
		_finish_download()
		return

	if not _append_part():
		last_error = "Impossibile scrivere sul disco. Controlla lo spazio libero."
		_set_state(State.ERROR, last_error, "RIPROVA", true)
		return
	_download_offset = _file_len(zip_path)
	if expected_zip_size > 0 and _download_offset < expected_zip_size:
		_request_next_chunk()
		return
	_finish_download()


# accoda il pezzo appena scaricato allo ZIP
func _append_part() -> bool:
	var src := FileAccess.open(part_path, FileAccess.READ)
	if src == null:
		return false
	var data := src.get_buffer(src.get_length())
	src.close()
	var dst: FileAccess
	if FileAccess.file_exists(zip_path):
		dst = FileAccess.open(zip_path, FileAccess.READ_WRITE)
	else:
		dst = FileAccess.open(zip_path, FileAccess.WRITE)
	if dst == null:
		return false
	dst.seek_end()
	dst.store_buffer(data)
	dst.close()
	DirAccess.remove_absolute(part_path)
	return true


func _finish_download() -> void:
	_zip_bytes = _file_len(zip_path)
	if _zip_bytes <= 0:
		last_error = "File scaricato non leggibile. Riprova."
		_set_state(State.ERROR, last_error, "RIPROVA", true)
		return
	if expected_zip_size > 0 and _zip_bytes != expected_zip_size:
		DirAccess.remove_absolute(zip_path)
		last_error = "Download incompleto: dimensione diversa da quella attesa. Riprova."
		_set_state(State.ERROR, last_error, "RIPROVA", true)
		return
	_start_extraction()


func toggle_pause() -> void:
	if state == State.DOWNLOADING:
		http.cancel_request()
		DirAccess.remove_absolute(part_path)  # si perde al massimo l'ultimo blocco non completato
		_paused = true
		_set_state(State.NEEDS_UPDATE, "Download in pausa", "RIPRENDI", true)
	elif _paused:
		start_download()


func cancel_download() -> void:
	if state != State.DOWNLOADING and not _paused:
		return
	http.cancel_request()
	DirAccess.remove_absolute(part_path)
	DirAccess.remove_absolute(zip_path)
	_paused = false
	_op = ""
	_repair_targets = []
	_download_offset = 0
	var label := "AGGIORNA" if is_installed() else "INSTALLA"
	_set_state(State.NEEDS_UPDATE, "Download annullato", label, true)


func _process(delta: float) -> void:
	if state == State.DOWNLOADING:
		_process_download(delta)
	elif state == State.EXTRACTING:
		if _op == "verify":
			_process_verify(delta)
		else:
			_process_extract(delta)
	if _game_pid > 0:
		_pid_timer += delta
		if _pid_timer >= 1.0:
			_pid_timer = 0.0
			if not OS.is_process_running(_game_pid):
				# il gioco è finito: si legge il codice di uscita (0 = chiusura normale)
				var pid := _game_pid
				_game_pid = -1
				var code := OS.get_process_exit_code(pid)
				var secs := int((Time.get_ticks_msec() - _game_start_msec) / 1000.0)
				game_exited.emit(code, secs, _game_start_unix)


func _process_download(delta: float) -> void:
	var total := expected_zip_size if expected_zip_size > 0 else http.get_body_size()
	var done := _download_offset + http.get_downloaded_bytes()
	if expected_zip_size > 0:
		done = mini(done, expected_zip_size)

	_speed_timer += delta
	if _speed_timer >= 1.0:
		_speed_mb = maxf(done - _speed_last_bytes, 0) / 1048576.0 / _speed_timer
		_speed_last_bytes = done
		_speed_timer = 0.0
		graph_sample.emit(_speed_mb, 0.0, _speed_mb)
		speeds.emit("%.1f MB/s" % _speed_mb, "0.0 MB/s", "%.1f MB/s" % _speed_mb)

	var txt := "Download in corso"
	if total > 0 and _speed_mb > 0.05:
		var eta := int((total - done) / 1048576.0 / _speed_mb)
		txt += "  ·  %s rimanenti" % _fmt_eta(eta)
	_emit_progress(total > 0, done, total, txt)


func _emit_progress(force: bool = false, done: float = -1.0, total: float = -1.0, status: String = "") -> void:
	if done < 0.0:
		var t := expected_zip_size if expected_zip_size > 0 else http.get_body_size()
		done = _download_offset + http.get_downloaded_bytes()
		total = t
		status = "Download in corso"
	var percent := 0.0
	var size_text := _fmt_size(int(done))
	if total > 0:
		percent = clampf(done * 100.0 / total, 0.0, 100.0)
		size_text = "%s di %s" % [_fmt_size(int(done)), _fmt_size(int(total))]
	if force or absf(percent - _last_percent) >= 0.2:
		_last_percent = percent
		progress.emit(percent, status, size_text)


# durante l'installazione la scrittura si misura dalla crescita della cartella;
# la lettura (dello ZIP) è una stima basata sul rapporto ZIP / file estratti
func _process_extract(delta: float) -> void:
	_speed_timer += delta
	if _speed_timer < 1.0:
		return
	var cur_size := _dir_size(staging_dir)
	var wr := maxf(float(cur_size - _io_last_size), 0.0) / 1048576.0 / _speed_timer
	_io_last_size = cur_size
	_speed_timer = 0.0
	var rd := wr * _zip_ratio
	graph_sample.emit(0.0, rd, wr)
	speeds.emit("0.0 MB/s", "~%.1f MB/s" % rd, "%.1f MB/s" % wr)


func _load_ratio() -> float:
	var f := FileAccess.open(history_path, FileAccess.READ)
	if f == null:
		return 1.0
	var data = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_DICTIONARY:
		return 1.0
	return clampf(float(data.get("ratio", 1.0)), 0.05, 1.0)


func _file_sha256(path: String, track: bool = false) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	var hashing := HashingContext.new()
	if hashing.start(HashingContext.HASH_SHA256) != OK:
		return ""
	while file.get_position() < file.get_length():
		var chunk := file.get_buffer(1024 * 1024)
		hashing.update(chunk)
		if track:
			_verify_done += chunk.size()   # avanzamento della verifica (letto dal thread principale)
	return hashing.finish().hex_encode()


# elenco dei file sotto `root`, come percorsi relativi (con "/")
func _list_files(root: String, rel: String = "") -> Array:
	var out: Array = []
	var base := root if rel == "" else root + "/" + rel
	var dir := DirAccess.open(base)
	if dir == null:
		return out
	for f in dir.get_files():
		out.append(f if rel == "" else rel + "/" + f)
	for d in dir.get_directories():
		out.append_array(_list_files(root, d if rel == "" else rel + "/" + d))
	return out


# impronta SHA-256 e dimensione di ogni file sotto `root`
func _hash_tree(root: String) -> Dictionary:
	var out := {}
	for rel in _list_files(root):
		var p: String = root + "/" + str(rel)
		out[rel] = {"sha": _file_sha256(p), "size": _file_len(p)}
	return out


# ================================================================ 3. VERIFICA E INSTALLAZIONE

func _start_extraction() -> void:
	_zip_ratio = _load_ratio()
	_remove_dir_recursive(staging_dir)
	DirAccess.make_dir_recursive_absolute(staging_dir)
	_io_last_size = 0
	_speed_timer = 0.0
	_set_state(State.EXTRACTING, "Verifica e installazione in corso...", "INSTALLAZIONE...", false)
	thread = Thread.new()
	thread.start(_extract_worker)


func _extract_worker() -> void:
	# 1) controllo SHA-256 (se GitHub lo fornisce)  2) estrazione con tar.exe, incluso in Windows 10 e 11
	if expected_zip_digest.begins_with("sha256:"):
		var actual := _file_sha256(zip_path)
		if actual == "" or actual.to_lower() != expected_zip_digest.trim_prefix("sha256:").to_lower():
			_extract_done.call_deferred(HASH_FAILED)
			return
	var code := 0
	if _is_patch():
		var err := Delta.apply(zip_path, install_dir + "/" + GAME_FOLDER, staging_dir + "/" + GAME_FOLDER)
		if err != "":
			push_warning("Patch non applicata: " + err)
			_extract_done.call_deferred(PATCH_FAILED)
			return
	else:
		var output := []
		code = OS.execute("tar", ["-xf", zip_path, "-C", staging_dir], output, true)
	if code == 0 and FileAccess.file_exists(staging_dir + "/" + GAME_FOLDER + "/" + GAME_EXE):
		if _op == "repair":
			_repair_apply_worker()
		else:
			_manifest_pending = _hash_tree(staging_dir + "/" + GAME_FOLDER)   # serviranno a "Verifica e ripara"
	_extract_done.call_deferred(code)


func _extract_done(code: int) -> void:
	thread.wait_to_finish()
	if code == PATCH_FAILED:
		# ripiego: scarico il gioco completo
		_patch_failed = true
		DirAccess.remove_absolute(zip_path)
		_remove_dir_recursive(staging_dir)
		start_download()
		return
	if code == HASH_FAILED:
		DirAccess.remove_absolute(zip_path)
		_remove_dir_recursive(staging_dir)
		last_error = "Controllo SHA-256 non riuscito. Scarica di nuovo."
		_set_state(State.ERROR, last_error, "RIPROVA", true)
		return

	var staged_game := staging_dir + "/" + GAME_FOLDER
	if code != 0 or not FileAccess.file_exists(staged_game + "/" + GAME_EXE):
		_remove_dir_recursive(staging_dir)
		last_error = "Installazione non riuscita. Riprova."
		_set_state(State.ERROR, last_error, "RIPROVA", true)
		return

	if _op == "repair":
		_finish_repair()
		return

	# installazione "a tappe": la versione precedente resta al sicuro finché la nuova non è a posto
	var live_game := install_dir + "/" + GAME_FOLDER
	var backup_game := install_dir + "/.previous-game"
	_remove_dir_recursive(backup_game)
	var had_previous := DirAccess.dir_exists_absolute(live_game)
	if had_previous and DirAccess.rename_absolute(live_game, backup_game) != OK:
		_remove_dir_recursive(staging_dir)
		last_error = "Non riesco a mettere al sicuro la versione installata."
		_set_state(State.ERROR, last_error, "RIPROVA", true)
		return
	if DirAccess.rename_absolute(staged_game, live_game) != OK:
		if had_previous:
			DirAccess.rename_absolute(backup_game, live_game)
		_remove_dir_recursive(staging_dir)
		last_error = "Installazione non riuscita: la versione precedente è stata ripristinata."
		_set_state(State.ERROR, last_error, "RIPROVA", true)
		return
	_remove_dir_recursive(backup_game)
	_remove_dir_recursive(staging_dir)
	DirAccess.remove_absolute(zip_path)
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://update-url.txt"))

	var f := FileAccess.open(version_file(), FileAccess.WRITE)
	if f:
		f.store_string(latest_version)
		f.close()
	_write_manifest(latest_version)

	var installed_bytes := _dir_size(install_dir)
	var ratio := 1.0
	if _is_patch():
		ratio = _load_ratio()   # il peso di una patch non dice quanto si comprime il gioco
	elif installed_bytes > 0 and _zip_bytes > 0:
		ratio = clampf(float(_zip_bytes) / float(installed_bytes), 0.05, 1.0)
	var h := FileAccess.open(history_path, FileAccess.WRITE)
	if h:
		h.store_string(JSON.stringify({"version": latest_version, "time": Time.get_unix_time_from_system(), "ratio": ratio}))
		h.close()

	if settings.create_shortcut:
		_create_desktop_shortcut()

	_paused = false
	_set_state(State.READY, "Installato! Versione %s" % latest_version, "PLAY", true)


# ================================================================ VERIFICA E RIPARA
# Dopo ogni installazione il launcher salva l'impronta SHA-256 di ogni file del gioco (files-manifest.json).
# "Verifica e ripara" ricalcola le impronte e confronta:
#   - tutto uguale  -> niente da fare, nessun download
#   - file mancanti o diversi -> scarica lo ZIP della stessa versione (con ripresa), controlla lo SHA-256 dello ZIP
#     e sostituisce SOLO i file mancanti o danneggiati: il resto del gioco non viene toccato.
# GitHub distribuisce il gioco come un unico ZIP, quindi il download è quello dell'intero pacchetto.
# Se l'installazione è precedente a questa funzione (nessuna impronta salvata) il confronto avviene con lo ZIP.

func _write_manifest(version: String) -> void:
	if _manifest_pending.is_empty():
		return
	var mf := FileAccess.open(install_dir + "/" + MANIFEST_FILE, FileAccess.WRITE)
	if mf:
		mf.store_string(JSON.stringify({"version": version, "files": _manifest_pending}))
		mf.close()
	_manifest_pending = {}


func _load_manifest() -> Dictionary:
	var f := FileAccess.open(install_dir + "/" + MANIFEST_FILE, FileAccess.READ)
	if f == null:
		return {}
	var data = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_DICTIONARY or typeof(data.get("files")) != TYPE_DICTIONARY or data["files"].is_empty():
		return {}
	if str(data.get("version", "")) != installed_version():
		return {}   # impronte di un'altra versione: non valgono
	return data


func verify_installation() -> void:
	if is_busy() or not is_installed():
		return
	if game_running():
		verify_finished.emit({"ok": false, "message": "Chiudi il gioco prima di controllare i file."})
		return
	_op = "verify"
	_verify_done = 0
	_verify_total = 0
	_verify_speed_last = 0
	_speed_timer = 0.0
	_last_percent = -1.0
	_reset_graphs()
	_set_state(State.EXTRACTING, "Controllo dei file del gioco...", "VERIFICA...", false)
	_emit_verify_progress(true)
	thread = Thread.new()
	thread.start(_verify_worker)


func _verify_worker() -> void:
	var result := {"ok": true, "checked": 0, "bad": [], "missing": 0, "corrupt": 0, "no_manifest": false}
	var manifest := _load_manifest()
	if manifest.is_empty():
		result["no_manifest"] = true
		_verify_done_cb.call_deferred(result)
		return
	var files: Dictionary = manifest["files"]
	var live := install_dir + "/" + GAME_FOLDER
	var total := 0
	for rel in files:
		total += int(files[rel].get("size", 0))
	_verify_total = total
	var bad: Array = []
	for rel in files:
		var expected: int = int(files[rel].get("size", 0))
		var path: String = live + "/" + str(rel)
		if not FileAccess.file_exists(path):
			result["missing"] += 1
			bad.append(rel)
			_verify_done += expected
		elif _file_len(path) != expected:
			result["corrupt"] += 1
			bad.append(rel)
			_verify_done += expected
		elif _file_sha256(path, true).to_lower() != str(files[rel].get("sha", "")).to_lower():
			result["corrupt"] += 1
			bad.append(rel)
	result["bad"] = bad
	result["checked"] = files.size()
	_verify_done_cb.call_deferred(result)


func _verify_done_cb(result: Dictionary) -> void:
	thread.wait_to_finish()
	_op = ""
	var bad: Array = result["bad"]
	var no_manifest: bool = result["no_manifest"]
	if bad.is_empty() and not no_manifest:
		var msg := "Tutti i file sono integri (%d controllati)" % int(result["checked"])
		_set_state(State.READY, msg, "PLAY", true)
		verify_finished.emit({"ok": true, "checked": int(result["checked"]), "bad": 0, "message": msg})
		return

	var problems := ""
	if no_manifest:
		problems = "Il gioco non è mai stato verificato: confronto i file con il pacchetto originale"
	else:
		problems = "%d file da ripristinare (%d mancanti, %d danneggiati)" % [bad.size(), int(result["missing"]), int(result["corrupt"])]

	# per riparare serve il pacchetto della stessa versione installata
	if latest_version == "" or download_url == "":
		var offline := "%s, ma non riesco a collegarmi a GitHub. Controlla la connessione e riprova." % problems
		_set_state(State.READY, offline, "PLAY", true)
		verify_finished.emit({"ok": false, "bad": bad.size(), "message": offline})
		return
	if installed_version() != latest_version:
		var upd := "%s. L'aggiornamento alla %s li sostituirà." % [problems, latest_version]
		_set_state(State.NEEDS_UPDATE, upd, "AGGIORNA", true)
		verify_finished.emit({"ok": false, "bad": bad.size(), "update_needed": true, "message": upd})
		return

	_op = "repair"
	_repair_targets = [] if no_manifest else bad
	verify_finished.emit({"ok": false, "repairing": true, "bad": bad.size(), "message": problems + ". Scarico solo ciò che serve."})
	start_download()


# thread: confronta i file estratti con quelli installati e copia solo i mancanti / diversi
func _repair_apply_worker() -> void:
	var staged := staging_dir + "/" + GAME_FOLDER
	var live := install_dir + "/" + GAME_FOLDER
	var targets := {}
	for t in _repair_targets:
		targets[t] = true
	var compare_all := _repair_targets.is_empty()
	var manifest := {}
	var fixed := 0
	var failed := 0
	for rel in _list_files(staged):
		var sp: String = staged + "/" + str(rel)
		var sha := _file_sha256(sp)
		var size := _file_len(sp)
		manifest[rel] = {"sha": sha, "size": size}
		var dest: String = live + "/" + str(rel)
		var need: bool = targets.has(rel)
		if compare_all:
			need = not FileAccess.file_exists(dest) or _file_len(dest) != size or _file_sha256(dest) != sha
		if not need:
			continue
		DirAccess.make_dir_recursive_absolute(dest.get_base_dir())
		if DirAccess.copy_absolute(sp, dest) == OK and _file_len(dest) == size:
			fixed += 1
		else:
			failed += 1
	_manifest_pending = manifest
	_repair_stats = {"fixed": fixed, "failed": failed, "total": manifest.size()}


func _finish_repair() -> void:
	_op = ""
	_repair_targets = []
	_remove_dir_recursive(staging_dir)
	DirAccess.remove_absolute(zip_path)
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://update-url.txt"))
	var fixed := int(_repair_stats.get("fixed", 0))
	var failed := int(_repair_stats.get("failed", 0))
	if failed == 0:
		_write_manifest(installed_version())
	_manifest_pending = {}
	_paused = false
	if failed > 0:
		var msg := "Non sono riuscito a ripristinare %d file (forse sono in uso). Chiudi il gioco e riprova." % failed
		_set_state(State.ERROR, msg, "RIPROVA", true)
		verify_finished.emit({"ok": false, "repaired": fixed, "failed": failed, "message": msg})
		return
	var done := "Riparazione completata: %d file ripristinati" % fixed if fixed > 0 else "Tutti i file sono integri"
	_set_state(State.READY, done, "PLAY", true)
	verify_finished.emit({"ok": true, "repaired": fixed, "failed": 0, "message": done})


func _process_verify(delta: float) -> void:
	_emit_verify_progress(false)
	_speed_timer += delta
	if _speed_timer < 1.0:
		return
	var rd := maxf(float(_verify_done - _verify_speed_last), 0.0) / 1048576.0 / _speed_timer
	_verify_speed_last = _verify_done
	_speed_timer = 0.0
	graph_sample.emit(0.0, rd, 0.0)
	speeds.emit("0.0 MB/s", "%.1f MB/s" % rd, "0.0 MB/s")


func _emit_verify_progress(force: bool) -> void:
	var total := _verify_total
	var percent := 0.0
	var size_text := "Preparazione..."
	if total > 0:
		percent = clampf(_verify_done * 100.0 / total, 0.0, 100.0)
		size_text = "%s di %s" % [_fmt_size(_verify_done), _fmt_size(total)]
	if force or absf(percent - _last_percent) >= 0.2:
		_last_percent = percent
		progress.emit(percent, "Controllo dei file del gioco", size_text)


# collegamento sul desktop (solo Windows)
func _create_desktop_shortcut() -> void:
	if OS.get_name() != "Windows":
		return
	var target := game_path().replace("/", "\\")
	var workdir := (install_dir + "/" + GAME_FOLDER).replace("/", "\\")
	if target.contains("'") or workdir.contains("'"):
		return
	var script := "$d=[Environment]::GetFolderPath('Desktop');$s=(New-Object -ComObject WScript.Shell).CreateShortcut($d+'\\%s.lnk');$s.TargetPath='%s';$s.WorkingDirectory='%s';$s.Save()" % [GAME_TITLE, target, workdir]
	var output := []
	OS.execute("powershell", ["-NoProfile", "-NonInteractive", "-Command", script], output, false)


# ================================================================ 4. AVVIO E DISINSTALLAZIONE

func launch_game() -> bool:
	if not FileAccess.file_exists(game_path()):
		last_error = "File del gioco non trovato. Reinstalla il gioco."
		_set_state(State.ERROR, last_error, "RIPROVA", true)
		return false
	var pid := OS.create_process(game_path(), [])
	if pid == -1:
		last_error = "Impossibile avviare il gioco."
		_set_state(State.ERROR, last_error, "RIPROVA", true)
		return false
	_game_pid = pid
	_game_start_unix = int(Time.get_unix_time_from_system())
	_game_start_msec = Time.get_ticks_msec()
	game_started.emit()
	return true


# elimina solo la cartella del gioco e il file di versione: mai l'intera cartella scelta dall'utente
func uninstall() -> void:
	if state == State.DOWNLOADING or state == State.EXTRACTING:
		return
	_remove_dir_recursive(install_dir + "/" + GAME_FOLDER)
	_remove_dir_recursive(install_dir + "/.previous-game")
	DirAccess.remove_absolute(version_file())
	DirAccess.remove_absolute(install_dir + "/" + MANIFEST_FILE)
	DirAccess.remove_absolute(install_dir)  # si cancella solo se è vuota
	DirAccess.make_dir_recursive_absolute(install_dir)
	check_for_updates()


func remove_dir_recursive(path: String) -> void:
	_remove_dir_recursive(path)


func _remove_dir_recursive(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for f in dir.get_files():
		dir.remove(f)
	for d in dir.get_directories():
		_remove_dir_recursive(path + "/" + d)
	DirAccess.remove_absolute(path)


# ================================================================ cartella di installazione

# la cartella scelta è la "radice": il gioco va in una sottocartella dedicata
func install_dir_from_root(root: String) -> String:
	return root.path_join("JumpInTheNight")


func root_of_install_dir(path: String) -> String:
	if path.get_file() == "JumpInTheNight":
		return path.get_base_dir()
	return path


func apply_install_dir(path: String) -> bool:
	var err := DirAccess.make_dir_recursive_absolute(path)
	if err != OK and not DirAccess.dir_exists_absolute(path):
		return false
	install_dir = path
	settings.install_dir = path
	return settings.save()


func open_install_folder() -> void:
	DirAccess.make_dir_recursive_absolute(install_dir)
	OS.shell_open(install_dir)


func open_project_github() -> void:
	OS.shell_open("https://github.com/%s/%s" % [OWNER, REPO])


func open_releases() -> void:
	OS.shell_open("https://github.com/%s/%s/releases" % [OWNER, REPO])


func recent_history() -> Dictionary:
	var f := FileAccess.open(history_path, FileAccess.READ)
	if f == null:
		return {}
	var data = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_DICTIONARY:
		return {}
	return data


# ================================================================ formattazione

func _fmt_size(b: int) -> String:
	if b >= 1073741824:
		return "%.2f GB" % (b / 1073741824.0)
	return "%d MB" % int(b / 1048576.0)


func _fmt_eta(s: int) -> String:
	if s < 60:
		return "%d s" % s
	if s < 3600:
		return "%d min" % int(s / 60)
	return "%d h %d min" % [int(s / 3600), int((s % 3600) / 60)]


func ago(secs: int) -> String:
	if secs < 60:
		return "adesso"
	if secs < 3600:
		return "%d min fa" % int(secs / 60)
	if secs < 86400:
		return "%d ore fa" % int(secs / 3600)
	return "%d giorni fa" % int(secs / 86400)

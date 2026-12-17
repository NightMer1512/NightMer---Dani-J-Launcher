extends Node
## Aggiornamento indipendente del launcher tramite GitHub Releases.
## Il gioco continua a essere gestito da launcher_core.gd.

signal update_available(version: String)
signal update_failed(reason: String)

const OWNER := "NightMer1512"
const REPO := "NightMer---Dani-J-Launcher"
const CURRENT_VERSION := "3.1.0"
const API_URL = "https://api.github.com/repos/NightMer1512/NightMer---Dani-J-Launcher/releases/latest"

var http: HTTPRequest
var latest_version := ""
var download_url := ""
var expected_digest := ""
var expected_size := 0
var archive_path := ""
var install_directory := ""
var executable_name := ""

func _ready() -> void:
	if OS.get_name() != "Windows" or OS.has_feature("editor"):
		return
	var executable_path := OS.get_executable_path()
	if executable_path.is_empty() or not FileAccess.file_exists(executable_path):
		return
	install_directory = executable_path.get_base_dir()
	executable_name = executable_path.get_file()
	archive_path = ProjectSettings.globalize_path("user://launcher-update.zip")
	http = HTTPRequest.new()
	http.timeout = 30.0
	http.max_redirects = 8
	add_child(http)
	http.request_completed.connect(_on_request_completed)
	var api_headers = [
		"User-Agent: JITN-Launcher-Updater",
		"Accept: application/vnd.github+json"
	]
	var err := http.request(API_URL, api_headers)
	if err != OK:
		update_failed.emit("Non riesco a controllare gli aggiornamenti del launcher.")

func _on_request_completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if download_url.is_empty():
		_handle_release_response(result, code, body)
	else:
		_handle_archive_response(result, code)

func _handle_release_response(result: int, code: int, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		return # il launcher continua normalmente se GitHub non è raggiungibile
	var data = JSON.parse_string(body.get_string_from_utf8())
	if typeof(data) != TYPE_DICTIONARY:
		return
	latest_version = str(data.get("tag_name", "")).strip_edges()
	if latest_version.is_empty() or not _is_newer(latest_version, CURRENT_VERSION):
		return
	var candidates: Array[Dictionary] = []
	for item in data.get("assets", []):
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var asset_name := str(item.get("name", ""))
		if asset_name.to_lower().ends_with(".zip") and not asset_name.to_lower().contains("source"):
			candidates.append(item)
	if candidates.is_empty():
		update_failed.emit("È disponibile una nuova versione, ma la release non contiene un archivio ZIP del launcher.")
		return
	var selected: Dictionary = {}
	for item in candidates:
		if str(item.get("name", "")).to_lower().contains("launcher"):
			selected = item
			break
	if selected.is_empty():
		update_failed.emit("La release deve contenere uno ZIP con 'launcher' nel nome, ad esempio JITN-Launcher-v3.1.1-win64.zip.")
		return
	download_url = str(selected.get("browser_download_url", ""))
	expected_digest = str(selected.get("digest", ""))
	expected_size = int(selected.get("size", 0))
	if download_url.is_empty():
		return
	DirAccess.remove_absolute(archive_path)
	http.timeout = 0.0 # il pacchetto può essere grande: nessun timeout globale durante il download
	http.download_file = archive_path
	var download_headers = ["User-Agent: JITN-Launcher-Updater"]
	var err := http.request(download_url, download_headers)
	if err != OK:
		http.download_file = ""
		update_failed.emit("Non riesco ad avviare il download dell'aggiornamento.")

func _handle_archive_response(result: int, code: int) -> void:
	http.download_file = ""
	if result != HTTPRequest.RESULT_SUCCESS or code < 200 or code >= 300:
		update_failed.emit("Download dell'aggiornamento del launcher non riuscito.")
		return
	var downloaded := FileAccess.open(archive_path, FileAccess.READ)
	if downloaded == null or downloaded.get_length() <= 0:
		update_failed.emit("L'archivio scaricato è vuoto.")
		return
	if expected_size > 0 and downloaded.get_length() != expected_size:
		downloaded.close()
		DirAccess.remove_absolute(archive_path)
		update_failed.emit("La dimensione dell'archivio scaricato non corrisponde a quella pubblicata da GitHub.")
		return
	downloaded.close()
	if expected_digest.begins_with("sha256:"):
		var actual := _sha256_file(archive_path)
		var expected := expected_digest.trim_prefix("sha256:").to_lower()
		if actual.is_empty() or actual != expected:
			DirAccess.remove_absolute(archive_path)
			update_failed.emit("La verifica SHA-256 dell'aggiornamento non è riuscita.")
			return
	if not _start_external_updater():
		update_failed.emit("Non riesco ad avviare il programma di aggiornamento.")
		return
	update_available.emit(latest_version)
	get_tree().quit()

func _start_external_updater() -> bool:
	var script_path := ProjectSettings.globalize_path("user://jitn-launcher-update.ps1")
	var script := _updater_script()
	var file := FileAccess.open(script_path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(script)
	file.close()
	var output: Array = []
	var args := PackedStringArray([
		"-NoProfile", "-ExecutionPolicy", "Bypass", "-File", script_path,
		str(OS.get_process_id()), install_directory, archive_path, executable_name
	])
	var pid := OS.execute("powershell.exe", args, output, false)
	return pid > 0

func _updater_script() -> String:
	return """param([int]$WaitPid, [string]$InstallDir, [string]$ZipPath, [string]$ExeName)
$ErrorActionPreference = 'Stop'
try {
    $programFiles = @($env:ProgramFiles, ${env:ProgramFiles(x86)}) | Where-Object { $_ }
    $needsAdmin = $false
    foreach ($root in $programFiles) {
        if ($InstallDir.StartsWith($root, [System.StringComparison]::OrdinalIgnoreCase)) { $needsAdmin = $true }
    }
    $principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
    if ($needsAdmin -and -not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
        $argLine = '-NoProfile -ExecutionPolicy Bypass -File "' + $PSCommandPath + '" -WaitPid ' + $WaitPid + ' -InstallDir "' + $InstallDir + '" -ZipPath "' + $ZipPath + '" -ExeName "' + $ExeName + '"'
        Start-Process -FilePath 'powershell.exe' -Verb RunAs -ArgumentList $argLine
        exit 0
    }
    if ($WaitPid -gt 0) { Wait-Process -Id $WaitPid -ErrorAction SilentlyContinue }
    Start-Sleep -Seconds 1
    $stage = Join-Path $env:TEMP ('JITNLauncherUpdate_' + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $stage -Force | Out-Null
    Expand-Archive -LiteralPath $ZipPath -DestinationPath $stage -Force
    $newExe = Get-ChildItem -LiteralPath $stage -Filter $ExeName -File -Recurse | Select-Object -First 1
    if (-not $newExe) { throw ('Nell''archivio non è presente ' + $ExeName) }
    Copy-Item -Path (Join-Path $newExe.Directory.FullName '*') -Destination $InstallDir -Recurse -Force
    Remove-Item -LiteralPath $stage -Recurse -Force -ErrorAction SilentlyContinue
    Remove-Item -LiteralPath $ZipPath -Force -ErrorAction SilentlyContinue
    Start-Process -FilePath (Join-Path $InstallDir $ExeName) -WorkingDirectory $InstallDir
} catch {
    # Se l'aggiornamento fallisce, prova comunque a riaprire la versione installata.
    if (Test-Path (Join-Path $InstallDir $ExeName)) {
        Start-Process -FilePath (Join-Path $InstallDir $ExeName) -WorkingDirectory $InstallDir
    }
}
"""

func _sha256_file(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	var hash := HashingContext.new()
	if hash.start(HashingContext.HASH_SHA256) != OK:
		return ""
	while file.get_position() < file.get_length():
		hash.update(file.get_buffer(1024 * 1024))
	return hash.finish().hex_encode()

func _is_newer(remote: String, local: String) -> bool:
	var remote_parts := _version_parts(remote)
	var local_parts := _version_parts(local)
	if remote_parts.is_empty() or local_parts.is_empty():
		return false
	for i in range(maxi(remote_parts.size(), local_parts.size())):
		var r := remote_parts[i] if i < remote_parts.size() else 0
		var l := local_parts[i] if i < local_parts.size() else 0
		if r > l:
			return true
		if r < l:
			return false
	return false

func _version_parts(value: String) -> Array[int]:
	var cleaned := value.strip_edges().trim_prefix("v").trim_prefix("V")
	var parts: Array[int] = []
	for piece in cleaned.split("."):
		var digits := ""
		for c in piece:
			if c >= "0" and c <= "9":
				digits += c
			else:
				break
		if digits.is_empty():
			return []
		parts.append(int(digits))
	return parts

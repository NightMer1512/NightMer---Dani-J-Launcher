extends RefCounted
# Monitoraggio del gioco: registra ogni sessione e, se il gioco si chiude male, prepara un rapporto.
#
# Il nucleo (launcher_core.gd) avvia il gioco e, quando il processo termina, legge il codice di
# uscita con OS.get_process_exit_code() e lo passa a record_exit(). Qui si decide cosa è anomalo:
#
#   codice 0      chiusura normale
#   codice -1     sconosciuto (il sistema non l'ha potuto leggere): si registra, ma non si allarma
#   altro         chiusura anomala (crash, abort, chiusura forzata): rapporto + proposta all'utente
#
# File scritti in user://logs (si apre dal launcher con "Apri cartella dei log"):
#   game_sessions.log          una riga per sessione: data, versione, durata, codice (max ~200 KB)
#   crash_AAAAMMGG_HHMMSS.txt  rapporto dettagliato della chiusura anomala (se ne tengono 20)
#
# Se il gioco ha scritto un suo godot.log durante la sessione, le ultime righe finiscono nel rapporto.

const LOG_DIR := "user://logs"
const SESSION_LOG := "user://logs/game_sessions.log"
const MAX_LOG_BYTES := 200 * 1024
const MAX_REPORTS := 20
const TAIL_LINES := 120
const TAIL_BYTES := 300 * 1024

# codici di uscita di Windows (NTSTATUS) più comuni nei crash
const KNOWN := {
	0xC0000005: "violazione di accesso alla memoria",
	0xC0000409: "errore di sicurezza dello stack (fail fast)",
	0xC00000FD: "overflow dello stack",
	0xC0000374: "heap di memoria corrotto",
	0xC000001D: "istruzione non valida",
	0xC0000094: "divisione intera per zero",
	0xC0000135: "libreria (DLL) mancante",
	0xC0000142: "inizializzazione di una libreria (DLL) non riuscita",
	0xC0000017: "memoria insufficiente",
	0xC000013A: "interrotto da Ctrl+C",
	0xE06D7363: "eccezione C++ non gestita",
	3: "chiusura d'emergenza (abort)",
	1: "chiusura con errore (anche una chiusura forzata dal Task Manager)",
}


static func logs_dir() -> String:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(LOG_DIR))
	return ProjectSettings.globalize_path(LOG_DIR)


static func is_abnormal(code: int) -> bool:
	return code != 0 and code != -1


# "0xC0000005 — violazione di accesso alla memoria" oppure "3 — chiusura d'emergenza (abort)"
static func describe_code(code: int) -> String:
	if code == -1:
		return "sconosciuto"
	var unsigned := code & 0xFFFFFFFF
	var shown := "%d" % code if (code >= 0 and code <= 0xFFFF) else "0x%08X" % unsigned
	if KNOWN.has(unsigned):
		return "%s — %s" % [shown, KNOWN[unsigned]]
	return shown


# "45 s", "12 min 04 s", "3 h 05 min"
static func fmt_duration(secs: int) -> String:
	var s := maxi(0, secs)
	if s < 60:
		return "%d s" % s
	if s < 3600:
		return "%d min %02d s" % [s / 60, s % 60]
	return "%d h %02d min" % [s / 3600, (s % 3600) / 60]


# info: {version, install_dir, start_unix, duration, code, launcher_version}
# Restituisce: {abnormal, code, code_text, duration, duration_text, report_path, game_log, version, launcher_version, system}
static func record_exit(info: Dictionary) -> Dictionary:
	var code := int(info.get("code", -1))
	var duration := int(info.get("duration", 0))
	var res := {
		"abnormal": is_abnormal(code),
		"code": code,
		"code_text": describe_code(code),
		"duration": duration,
		"duration_text": fmt_duration(duration),
		"version": str(info.get("version", "")),
		"launcher_version": str(info.get("launcher_version", "")),
		"system": system_summary(),
		"report_path": "",
		"game_log": "",
	}
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(LOG_DIR))
	var verdict := "OK" if code == 0 else ("codice sconosciuto" if code == -1 else "CHIUSURA ANOMALA")
	_append_session_line("%s | gioco %s | durata %s | codice %s | %s" % [
		Time.get_datetime_string_from_system(false, true), res["version"] if res["version"] != "" else "?",
		res["duration_text"], res["code_text"], verdict])
	if res["abnormal"]:
		res["game_log"] = find_game_log(int(info.get("start_unix", 0)), str(info.get("install_dir", "")))
		res["report_path"] = _write_report(res, int(info.get("start_unix", 0)))
	return res


static func system_summary() -> String:
	var gpu := RenderingServer.get_video_adapter_name()
	return "%s %s · %s%s" % [OS.get_name(), OS.get_version(), OS.get_processor_name(),
		(" · " + gpu) if gpu != "" else ""]


# ---------------------------------------------------------------- segnalazione su GitHub

static func issue_url(owner: String, repo: String, res: Dictionary) -> String:
	var title := "Chiusura anomala del gioco (codice %s)" % str(res.get("code_text", "")).split(" — ")[0]
	var body := "Il gioco si è chiuso in modo imprevisto.\n\n"
	body += "- Versione del gioco: %s\n" % str(res.get("version", "?"))
	body += "- Versione del launcher: %s\n" % str(res.get("launcher_version", "?"))
	body += "- Codice di uscita: %s\n" % str(res.get("code_text", ""))
	body += "- Durata della sessione: %s\n" % str(res.get("duration_text", ""))
	body += "- Sistema: %s\n\n" % str(res.get("system", ""))
	body += "**Cosa stavi facendo quando è successo?**\n\n\n"
	var rp := str(res.get("report_path", ""))
	if rp != "":
		body += "_Allega qui il file %s (si trova nella cartella dei log del launcher)._\n" % rp.get_file()
	return "https://github.com/%s/%s/issues/new?title=%s&body=%s" % [owner, repo, title.uri_encode(), body.uri_encode()]


# testo da copiare negli appunti
static func clipboard_text(res: Dictionary) -> String:
	return "Jump in the Night — chiusura anomala\nGioco: %s · Launcher: %s\nCodice di uscita: %s\nDurata: %s\nSistema: %s\nRapporto: %s" % [
		res.get("version", "?"), res.get("launcher_version", "?"), res.get("code_text", ""),
		res.get("duration_text", ""), res.get("system", ""), res.get("report_path", "")]


# ---------------------------------------------------------------- rapporto

static func _write_report(res: Dictionary, start_unix: int) -> String:
	var stamp := Time.get_datetime_string_from_system(false, true).replace("-", "").replace(":", "").replace("T", "_").replace(" ", "_")
	var path := ProjectSettings.globalize_path(LOG_DIR).path_join("crash_%s.txt" % stamp)
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return ""
	f.store_line("JUMP IN THE NIGHT — RAPPORTO DI CHIUSURA ANOMALA")
	f.store_line("====================================================")
	f.store_line("Data:               %s" % Time.get_datetime_string_from_system(false, true))
	f.store_line("Versione gioco:     %s" % res["version"])
	f.store_line("Versione launcher:  %s" % res["launcher_version"])
	f.store_line("Codice di uscita:   %s" % res["code_text"])
	f.store_line("Durata sessione:    %s" % res["duration_text"])
	f.store_line("Sistema:            %s" % res["system"])
	f.store_line("")
	var game_log := str(res.get("game_log", ""))
	if game_log == "":
		f.store_line("Log del gioco: nessun file di log trovato per questa sessione.")
	else:
		f.store_line("Log del gioco: %s (ultime righe)" % game_log)
		f.store_line("----------------------------------------------------")
		for line in _tail(game_log):
			f.store_line(line)
	f.close()
	_prune_reports()
	return path


static func _append_session_line(line: String) -> void:
	var path := ProjectSettings.globalize_path(SESSION_LOG)
	# file troppo grande: si tiene l'ultima metà
	if FileAccess.file_exists(path):
		var rf := FileAccess.open(path, FileAccess.READ)
		if rf != null and rf.get_length() > MAX_LOG_BYTES:
			var lines := rf.get_as_text().split("\n")
			rf.close()
			var keep := lines.slice(lines.size() / 2)
			var wf := FileAccess.open(path, FileAccess.WRITE)
			if wf != null:
				wf.store_string("\n".join(keep))
				wf.close()
		elif rf != null:
			rf.close()
	var f := FileAccess.open(path, FileAccess.READ_WRITE) if FileAccess.file_exists(path) else FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return
	f.seek_end()
	f.store_line(line)
	f.close()


static func _prune_reports() -> void:
	var dir := ProjectSettings.globalize_path(LOG_DIR)
	var names: Array = []
	for n in DirAccess.get_files_at(dir):
		if n.begins_with("crash_") and n.ends_with(".txt"):
			names.append(n)
	names.sort()
	while names.size() > MAX_REPORTS:
		DirAccess.remove_absolute(dir.path_join(names.pop_front()))


# ---------------------------------------------------------------- log del gioco

# Cerca il godot.log scritto dal gioco durante la sessione (il più recente, modificato dopo l'avvio).
static func find_game_log(start_unix: int, install_dir: String) -> String:
	var found := ""
	var newest := 0
	var roots: Array = []
	var appdata := OS.get_environment("APPDATA")
	if appdata != "":
		roots.append(appdata.replace("\\", "/").path_join("Godot/app_userdata"))
	var home := OS.get_environment("HOME")
	if home != "":
		roots.append(home.path_join(".local/share/godot/app_userdata"))
	var candidates: Array = []
	# il log del launcher stesso (anche lui un progetto Godot) non è quello del gioco
	var own := ProjectSettings.globalize_path("user://").simplify_path().trim_suffix("/").to_lower()
	for root in roots:
		for d in DirAccess.get_directories_at(root):
			var dir: String = root.path_join(d)
			if dir.simplify_path().trim_suffix("/").to_lower() == own:
				continue
			candidates.append(dir.path_join("logs/godot.log"))
	if install_dir != "":
		for base in [install_dir, install_dir.path_join("logs")]:
			for n in DirAccess.get_files_at(base):
				if n.ends_with(".log"):
					candidates.append(base.path_join(n))
	for c in candidates:
		if not FileAccess.file_exists(c):
			continue
		var m := FileAccess.get_modified_time(c)
		if m >= start_unix - 15 and m > newest:
			newest = m
			found = c
	return found


static func _tail(path: String) -> PackedStringArray:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return PackedStringArray()
	var total := f.get_length()
	if total > TAIL_BYTES:
		f.seek(total - TAIL_BYTES)
	var text := f.get_buffer(mini(total, TAIL_BYTES)).get_string_from_utf8()
	f.close()
	var lines := text.replace("\r", "").split("\n")
	if lines.size() > TAIL_LINES:
		return lines.slice(lines.size() - TAIL_LINES)
	return lines

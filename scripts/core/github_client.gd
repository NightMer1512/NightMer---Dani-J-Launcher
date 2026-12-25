extends Node
# Unico punto da cui il launcher parla con l'API di GitHub.
#
#   - cache su disco (user://github_cache): le release scaricate restano disponibili
#   - ETag: se non è cambiato nulla GitHub risponde 304 senza rimandare i dati
#     (senza token il 304 conta comunque nel limite: il risparmio vero viene dalla cache)
#   - controllo intelligente: un dato recente viene riusato senza fare richieste
#   - una richiesta alla volta; chi chiede lo stesso indirizzo condivide la risposta
#   - limite di GitHub: rispetta Retry-After / X-RateLimit-Reset, anche dopo un riavvio
#   - offline o errore del server: restituisce i dati salvati e riprova da solo
#
# Uso:  fetch(url, callback, max_age, force)
# La callback (un metodo, non una lambda) riceve un Dictionary:
#   data        Array/Dictionary letto da GitHub o dalla cache, oppure null
#   source      "network" | "cache" | "stale"
#   error       "" | "rate" | "offline" | "server" | "notfound" | "http" | "invalid"
#   message     spiegazione dell'errore
#   fetched_at  quando GitHub ha confermato quei dati (secondi unix)
#   retry_at    quando è previsto il nuovo tentativo (0 = nessuno)
# Può essere richiamata una seconda volta, quando un tentativo automatico riesce.

const HEADERS := ["User-Agent: JumpInTheNightLauncher", "Accept: application/vnd.github+json"]
const MAX_WAIT := 3600

var cache_dir := "user://github_cache"
var min_manual_gap := 30                          # secondi tra due richieste premendo "Aggiorna"
var retry_delays := [30, 60, 120, 300, 600]       # attese quando la rete o il server non rispondono

var _http: HTTPRequest
var _timer: Timer
var _queue: Array[String] = []
var _waiting := {}        # url -> Array[Callable] in attesa della risposta
var _later := {}          # url -> Array[Callable] in attesa del nuovo tentativo
var _current := ""
var _mem := {}
var _blocked_until := 0   # limite di GitHub: nessuna richiesta prima di questo momento
var _retry_at := 0        # rete/server: momento del prossimo tentativo
var _limit_hits := 0
var _fail_count := 0


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(cache_dir)
	_http = HTTPRequest.new()
	_http.timeout = 15.0
	add_child(_http)
	_http.request_completed.connect(_on_completed)
	_timer = Timer.new()
	_timer.one_shot = true
	add_child(_timer)
	_timer.timeout.connect(_on_retry)
	var state = _read_json(cache_dir.path_join("state.json"))
	if state is Dictionary:
		# mai più di un'ora, anche se l'orologio del computer è stato spostato
		_blocked_until = mini(int(state.get("blocked_until", 0)), _now() + MAX_WAIT)


func fetch(url: String, callback: Callable, max_age: int, force: bool = false) -> void:
	var entry := _entry(url)
	if not entry.is_empty():
		var age := _now() - int(entry["checked_at"])
		if age >= 0 and age < (min_manual_gap if force else max_age):
			_deliver.call_deferred(callback, _result(url, "cache"))
			return
	if _now() < _blocked_until:
		_add(_later, url, callback)
		_arm(_blocked_until)
		_deliver.call_deferred(callback, _rate_result(url))
		return
	_add(_waiting, url, callback)
	if url != _current and not url in _queue:
		_queue.append(url)
	_next.call_deferred()


# dati salvati per un indirizzo (null se non ci sono), senza fare richieste
func cached(url: String):
	return _result(url, "cache")["data"]


# ================================================================ RICHIESTE

func _next() -> void:
	while _current == "" and not _queue.is_empty():
		var url: String = _queue.pop_front()
		if _now() < _blocked_until:
			_postpone(url, _blocked_until, _rate_result(url))
			continue
		var headers := PackedStringArray(HEADERS)
		var entry := _entry(url)
		if str(entry.get("etag", "")) != "":
			headers.append("If-None-Match: " + str(entry["etag"]))
		_current = url
		if _http.request(url, headers) != OK:
			_current = ""
			_network_failure(url, "offline", "Impossibile contattare GitHub.")


func _on_completed(result: int, code: int, headers: PackedStringArray, body: PackedByteArray) -> void:
	var url := _current
	_current = ""
	var head := _parse_headers(headers)
	if result != HTTPRequest.RESULT_SUCCESS:
		_network_failure(url, "offline", "Connessione a GitHub non riuscita.")
	elif code == 304 and not _entry(url).is_empty():
		var entry := _entry(url)
		entry["checked_at"] = _now()
		_save(url, entry)
		_success(url, head)
	elif code == 200:
		var text := body.get_string_from_utf8()
		var data = JSON.parse_string(text)
		if data is Array or data is Dictionary:
			_save(url, {"url": url, "etag": head.get("etag", ""), "checked_at": _now(), "body": text})
			_success(url, head)
		else:
			_finish(url, _result(url, "stale", "invalid", "Risposta di GitHub non valida."))
	elif _is_rate_limit(code, head, body):
		_block(head)
		_postpone(url, _blocked_until, _rate_result(url))
		_next.call_deferred()
		return
	elif code >= 500:
		_network_failure(url, "server", "GitHub non risponde (codice %d)." % code)
	elif code == 404:
		_finish(url, _result(url, "stale", "notfound", "Nessuna release trovata su GitHub."))
	else:
		_finish(url, _result(url, "stale", "http", "GitHub ha risposto con il codice %d." % code))
	_next.call_deferred()


func _success(url: String, head: Dictionary) -> void:
	_limit_hits = 0
	_fail_count = 0
	_retry_at = 0
	# quota finita con questa risposta: inutile tentare prima del ripristino
	if str(head.get("x-ratelimit-remaining", "")) == "0":
		_set_block(int(head.get("x-ratelimit-reset", "0")))
	_finish(url, _result(url, "network"))


func _finish(url: String, res: Dictionary) -> void:
	var list: Array = _waiting.get(url, [])
	for cb in _later.get(url, []):
		if not cb in list:
			list.append(cb)
	_waiting.erase(url)
	_later.erase(url)
	for cb in list:
		_deliver(cb, res)


# consegna subito i dati salvati e tiene la richiesta per più tardi
func _postpone(url: String, when: int, res: Dictionary) -> void:
	var list: Array = _waiting.get(url, [])
	_waiting.erase(url)
	for cb in list:
		_add(_later, url, cb)
	_arm(when)
	for cb in list:
		_deliver(cb, res)


func _network_failure(url: String, kind: String, message: String) -> void:
	_fail_count += 1
	if _fail_count > retry_delays.size():
		_retry_at = 0
		_finish(url, _result(url, "stale", kind, message))
		return
	_retry_at = _now() + int(retry_delays[_fail_count - 1])
	var res := _result(url, "stale", kind, message)
	res["retry_at"] = _retry_at
	_postpone(url, _retry_at, res)


func _on_retry() -> void:
	if _now() < _blocked_until:
		_arm(_blocked_until)
		return
	for url in _later.keys():
		for cb in _later[url]:
			_add(_waiting, url, cb)
		_later.erase(url)
		if url != _current and not url in _queue:
			_queue.append(url)
	_next()


func _arm(when: int) -> void:
	var wait := float(clampi(when - _now(), 1, MAX_WAIT))
	if _timer.is_stopped() or wait < _timer.time_left:
		_timer.start(wait)


# ================================================================ LIMITE DI GITHUB

func _is_rate_limit(code: int, head: Dictionary, body: PackedByteArray) -> bool:
	if code == 429:
		return true
	if code != 403:
		return false
	return head.has("retry-after") or str(head.get("x-ratelimit-remaining", "")) == "0" \
			or "rate limit" in body.get_string_from_utf8().to_lower()


func _block(head: Dictionary) -> void:
	_limit_hits += 1
	var until := 0
	if head.has("retry-after"):
		until = _now() + int(head["retry-after"])
	elif str(head.get("x-ratelimit-remaining", "")) == "0":
		until = int(head.get("x-ratelimit-reset", "0"))
	if until <= _now():
		# limite secondario senza indicazioni: 1 minuto, poi 2, 4, 8...
		until = _now() + 60 * (1 << mini(_limit_hits - 1, 6))
	_set_block(until)


func _set_block(until: int) -> void:
	_blocked_until = clampi(until, 0, _now() + MAX_WAIT)
	_write(cache_dir.path_join("state.json"), JSON.stringify({"blocked_until": _blocked_until}))


func _rate_result(url: String) -> Dictionary:
	var res := _result(url, "stale", "rate", "GitHub ha limitato le richieste. Riprovo alle %s." % clock(_blocked_until))
	res["retry_at"] = _blocked_until
	return res


# ================================================================ CACHE

func _path(url: String) -> String:
	return cache_dir.path_join(url.md5_text() + ".json")


func _entry(url: String) -> Dictionary:
	if not _mem.has(url):
		var saved = _read_json(_path(url))
		_mem[url] = saved if saved is Dictionary and saved.has("body") and saved.has("checked_at") else {}
	return _mem[url]


func _save(url: String, entry: Dictionary) -> void:
	_mem[url] = entry
	_write(_path(url), JSON.stringify(entry))


func _result(url: String, source: String, error: String = "", message: String = "") -> Dictionary:
	var entry := _entry(url)
	return {
		"data": null if entry.is_empty() else JSON.parse_string(str(entry["body"])),
		"source": source, "error": error, "message": message,
		"fetched_at": int(entry.get("checked_at", 0)), "retry_at": 0,
	}


static func _read_json(path: String):
	if not FileAccess.file_exists(path):
		return null
	var json := JSON.new()
	return json.data if json.parse(FileAccess.get_file_as_string(path)) == OK else null


static func _write(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(text)


# ================================================================ UTILITÀ

func _add(map: Dictionary, url: String, cb: Callable) -> void:
	if not map.has(url):
		map[url] = []
	if not cb in map[url]:
		map[url].append(cb)


func _deliver(cb: Callable, res: Dictionary) -> void:
	if cb.is_valid():
		cb.call(res.duplicate(true))


static func _parse_headers(headers: PackedStringArray) -> Dictionary:
	var out := {}
	for h in headers:
		var i := h.find(":")
		if i > 0:
			out[h.left(i).strip_edges().to_lower()] = h.substr(i + 1).strip_edges()
	return out


static func _now() -> int:
	return int(Time.get_unix_time_from_system())


static func clock(unix: int) -> String:
	var bias := int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	var d := Time.get_datetime_dict_from_unix_time(unix + bias)
	return "%02d:%02d" % [d["hour"], d["minute"]]


# l'ultima release stabile (come /releases/latest, ma dalla stessa lista delle notizie)
static func latest_release(list: Array) -> Dictionary:
	for r in list:
		if r is Dictionary and not bool(r.get("draft", false)) and not bool(r.get("prerelease", false)):
			return r
	return {}


# testo breve da mostrare accanto al pulsante "Aggiorna"
static func status_text(res: Dictionary) -> String:
	var at := int(res.get("fetched_at", 0))
	var when := ""
	if at > 0:
		var mins := maxi(0, _now() - at) / 60
		when = "adesso" if mins < 1 else ("%d min fa" % mins if mins < 60 else ("%d ore fa" % (mins / 60) if mins < 1440 else "%d giorni fa" % (mins / 1440)))
	var saved := " · dati di %s" % when if when != "" else ""
	match str(res.get("error", "")):
		"":
			return "Aggiornato ora" if res.get("source", "") == "network" else "Aggiornato " + when
		"rate":
			return "Limite GitHub, riprovo alle %s%s" % [clock(int(res.get("retry_at", 0))), saved]
		"offline":
			return "Sei offline" + saved
		_:
			return "GitHub non disponibile" + saved

extends Node
# Scarica l'immagine di una Release GitHub e la tiene salvata per l'uso offline.
# Uso: release_image.fetch(release, oggetto.metodo)  -> il metodo riceve una Texture2D

const DIR := "user://covers"
const EXT := ["png", "jpg", "jpeg", "webp"]

var _memory := {}
var _waiting := {}


# Sceglie l'immagine: prima un file allegato (meglio se "cover"), poi la prima immagine nelle note.
static func pick(r: Dictionary) -> Dictionary:
	var found: Dictionary = {}
	for a in r.get("assets", []):
		var file := str(a.get("name", "")).to_lower()
		if not file.get_extension() in EXT:
			continue
		var item := {"url": str(a.get("browser_download_url", "")), "key": str(a.get("updated_at", ""))}
		if file.begins_with("cover") or file.begins_with("copertina"):
			return item
		if found.is_empty():
			found = item
	if not found.is_empty():
		return found
	var re := RegEx.new()
	re.compile("!\\[[^\\]]*\\]\\((https://[^)\\s]+)|<img[^>]+src=[\"'](https://[^\"']+)")
	var m := re.search(str(r.get("body", "")))
	if m == null:
		return {"url": "", "key": ""}
	return {"url": m.get_string(1) + m.get_string(2), "key": ""}


func fetch(release: Dictionary, callback: Callable) -> void:
	var url := str(release.get("image", ""))
	if url == "":
		return
	var id := (url + str(release.get("image_key", ""))).md5_text()
	if _memory.has(id):
		callback.call(_memory[id])
		return
	var path := DIR + "/" + id
	if FileAccess.file_exists(path):
		var saved := _decode(FileAccess.get_file_as_bytes(path))
		if saved != null:
			_memory[id] = saved
			callback.call(saved)
			return
	if _waiting.has(id):
		_waiting[id].append(callback)
		return
	_waiting[id] = [callback]
	var request := HTTPRequest.new()
	request.timeout = 30.0
	request.body_size_limit = 15 * 1024 * 1024
	add_child(request)
	request.request_completed.connect(_on_done.bind(request, id))
	if request.request(url, ["User-Agent: JumpInTheNightLauncher"]) != OK:
		_waiting.erase(id)
		request.queue_free()


func _on_done(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray, request: HTTPRequest, id: String) -> void:
	request.queue_free()
	var callbacks: Array = _waiting.get(id, [])
	_waiting.erase(id)
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		push_warning("Immagine della release non scaricata (codice %d)" % code)
		return
	var texture := _decode(body)
	if texture == null:
		return
	DirAccess.make_dir_recursive_absolute(DIR)
	var file := FileAccess.open(DIR + "/" + id, FileAccess.WRITE)
	if file != null:
		file.store_buffer(body)
		file.close()
	_memory[id] = texture
	for callback: Callable in callbacks:
		if callback.is_valid():   # la pagina potrebbe essere stata ridisegnata
			callback.call(texture)


# il formato si riconosce dai primi byte, non dal nome
static func _decode(data: PackedByteArray) -> Texture2D:
	if data.size() < 12:
		return null
	var image := Image.new()
	var error := ERR_FILE_UNRECOGNIZED
	if data[0] == 0x89 and data[1] == 0x50:
		error = image.load_png_from_buffer(data)
	elif data[0] == 0xFF and data[1] == 0xD8:
		error = image.load_jpg_from_buffer(data)
	elif data.slice(8, 12).get_string_from_ascii() == "WEBP":
		error = image.load_webp_from_buffer(data)
	if error != OK:
		return null
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

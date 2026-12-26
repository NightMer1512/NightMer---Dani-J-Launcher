extends RefCounted
# Aggiornamenti "solo le differenze" con xdelta3.
# Un file .jitnpatch e' uno ZIP con: delta.json (elenco completo dei file della nuova versione),
# p/N = patch xdelta3, n/N = file nuovi per intero. I file uguali non vengono inclusi.

const EXT := ".jitnpatch"
const WINDOW := "536870912"   # finestra sorgente di xdelta3 (512 MB)


static func asset_names(from_tag: String) -> Array:
	var v := from_tag.to_lower().trim_prefix("v")
	return ["from_v" + v + EXT, "from_" + v + EXT]


static func find_asset(assets: Array, from_tag: String) -> Dictionary:
	var names := asset_names(from_tag)
	for a in assets:
		if a is Dictionary and str(a.get("name", "")).to_lower() in names:
			return a
	return {}


static func _xdelta() -> String:
	if OS.get_name() != "Windows":
		return "xdelta3"
	# il .exe dentro il .pck non si puo' avviare: lo copio in user://
	var dest := ProjectSettings.globalize_path("user://xdelta3.exe")
	var data := FileAccess.get_file_as_bytes("res://tools/xdelta3.exe")
	if data.is_empty():
		return ""
	if FileAccess.get_sha256(dest) != FileAccess.get_sha256("res://tools/xdelta3.exe"):
		var f := FileAccess.open(dest, FileAccess.WRITE)
		if f == null:
			return ""
		f.store_buffer(data)
		f.close()
	return dest


static func _safe(rel: String) -> bool:
	return rel != "" and not rel.is_absolute_path() and not ".." in rel and not ":" in rel


static func list_files(root: String, rel: String = "") -> Array:
	var out: Array = []
	var dir := DirAccess.open(root.path_join(rel))
	if dir == null:
		return out
	dir.include_hidden = true
	for f in dir.get_files():
		out.append(rel.path_join(f))
	for d in dir.get_directories():
		out.append_array(list_files(root, rel.path_join(d)))
	return out


static func _write(path: String, data: PackedByteArray) -> bool:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_buffer(data)
	f.close()
	return true


# Ricostruisce in out_dir la nuova versione partendo da old_dir. Non modifica old_dir.
# Restituisce "" se tutto va bene, altrimenti il motivo dell'errore.
static func apply(patch_file: String, old_dir: String, out_dir: String) -> String:
	var zip := ZIPReader.new()
	if zip.open(patch_file) != OK:
		return "patch illeggibile"
	var info = JSON.parse_string(zip.read_file("delta.json").get_string_from_utf8())
	if not info is Dictionary or not info.get("files") is Array or info["files"].is_empty():
		return "delta.json non valido"
	var exe := _xdelta()
	var tmp := out_dir + ".patch-tmp"
	for e in info["files"]:
		var rel := str(e.get("path", ""))
		if not _safe(rel):
			return "percorso non valido"
		var old := old_dir.path_join(rel)
		var dest := out_dir.path_join(rel)
		DirAccess.make_dir_recursive_absolute(dest.get_base_dir())
		match str(e.get("op", "")):
			"same":
				if DirAccess.copy_absolute(old, dest) != OK:
					return "file mancante: " + rel
			"new":
				if not _write(dest, zip.read_file(str(e.get("data", "")))):
					return "scrittura fallita: " + rel
			"patch":
				if exe == "":
					return "xdelta3 non trovato"
				if FileAccess.get_sha256(old) != str(e.get("old_sha", "")):
					return "file diverso dall'originale: " + rel
				if not _write(tmp, zip.read_file(str(e.get("data", "")))):
					return "scrittura fallita"
				var code := OS.execute(exe, ["-d", "-f", "-B", WINDOW, "-s", old, tmp, dest])
				DirAccess.remove_absolute(tmp)
				if code != 0:
					return "xdelta3 ha fallito su " + rel
			_:
				return "operazione sconosciuta"
		if FileAccess.get_sha256(dest) != str(e.get("sha", "")):
			return "impronta errata: " + rel
	return ""


# Crea out_file confrontando old_dir e new_dir. Restituisce "" se va bene.
static func make(old_dir: String, new_dir: String, out_file: String) -> String:
	var new_files := list_files(new_dir)
	if new_files.is_empty():
		return "cartella nuova vuota o inesistente"
	var exe := _xdelta()
	var zip := ZIPPacker.new()
	if zip.open(out_file) != OK:
		return "non posso creare " + out_file
	var files: Array = []
	var tmp := out_file + ".tmp"
	for i in new_files.size():
		var rel: String = new_files[i]
		var src := new_dir.path_join(rel)
		var old := old_dir.path_join(rel)
		var e := {"path": rel, "sha": FileAccess.get_sha256(src), "op": "same"}
		var blob := ""
		if not FileAccess.file_exists(old):
			e["op"] = "new"
			blob = src
		elif FileAccess.get_sha256(old) != e["sha"]:
			e["op"] = "patch"
			e["old_sha"] = FileAccess.get_sha256(old)
			if OS.execute(exe, ["-e", "-9", "-f", "-B", WINDOW, "-s", old, src, tmp]) != 0:
				return "xdelta3 ha fallito su " + rel
			blob = tmp
		if blob != "":
			e["data"] = ("n/%d" if e["op"] == "new" else "p/%d") % i
			zip.start_file(e["data"])
			zip.write_file(FileAccess.get_file_as_bytes(blob))
			zip.close_file()
		print("  %-6s %s" % [e["op"], rel])
		files.append(e)
	zip.start_file("delta.json")
	zip.write_file(JSON.stringify({"files": files}).to_utf8_buffer())
	zip.close_file()
	zip.close()
	DirAccess.remove_absolute(tmp)
	return ""

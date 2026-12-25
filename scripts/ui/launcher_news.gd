extends "res://scripts/ui/news_page.gd"
# Tutte le notizie del launcher (anche le vecchie release), con copia salvata per l'offline.
const U := preload("res://scripts/core/launcher_updater.gd")
const CACHE := "user://launcher_news.json"

const GitHub := preload("res://scripts/core/github_client.gd")
const MAX_AGE := 900

var github: Node


func _init() -> void:
	eyebrow_text = "Launcher"
	title_text = "Novità del launcher"
	compact = true


func _ready() -> void:
	super()
	refresh_pressed.connect(fetch.bind(true))
	# prima i dati della cache condivisa, altrimenti la copia salvata dalle versioni precedenti
	var data = github.cached(U.releases_url())
	if data is Array:
		set_releases(_to_list(data), U.VERSION)
	elif FileAccess.file_exists(CACHE):
		var saved = JSON.parse_string(FileAccess.get_file_as_string(CACHE))
		if saved is Array:
			set_releases(saved, U.VERSION)


func fetch(force: bool = false) -> void:
	if _loading:
		return
	set_loading(true)
	github.fetch(U.releases_url(), _on_data, MAX_AGE, force)


func _on_data(res: Dictionary) -> void:
	set_loading(false)
	set_status(GitHub.status_text(res), P.SUCCESS if res["error"] == "" else P.WARNING)
	var data = res["data"]
	if not data is Array:
		show_message("Impossibile caricare le novità", res["message"])
		return
	set_releases(_to_list(data), U.VERSION)


func _to_list(data: Array) -> Array:
	var list: Array = []
	for r in data:
		if r.get("draft", false):
			continue
		list.append({"tag": str(r.get("tag_name", "")), "name": str(r.get("name", "")),
			"body": str(r.get("body", "")), "date": str(r.get("published_at", "")),
			"url": str(r.get("html_url", "")), "prerelease": r.get("prerelease", false)})
	return list

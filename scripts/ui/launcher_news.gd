extends "res://scripts/ui/news_page.gd"
# Tutte le notizie del launcher (anche le vecchie release), con copia salvata per l'offline.
const U := preload("res://scripts/core/launcher_updater.gd")
const CACHE := "user://launcher_news.json"

const GitHub := preload("res://scripts/core/github_client.gd")
const MAX_AGE := 900

signal read_release(tag: String)

var github: Node


const Updates := preload("res://scripts/ui/updates_page.gd")

var _content: VBoxContainer
var _note: Label
var _scroll: ScrollContainer


func _init() -> void:
	eyebrow_text = "Launcher"
	title_text = "Novità del launcher"
	compact = true


func _ready() -> void:
	super()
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


# ================================================================ DISEGNO

func _build() -> void:
	_build_video()
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll)
	_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margin := B.margin(40, 0, 40, 30)
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(margin)
	var col := B.vbox(24)
	margin.add_child(col)

	_back = Button.new()
	_back.text = "←  Aggiornamenti"
	B.style_secondary(_back, 19, 14)
	B.skin(_back, false)
	_back.add_theme_font_override("font", B.font(P.F_BTN))
	_back.custom_minimum_size.y = 58
	_back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_back.pressed.connect(func(): back_pressed.emit())
	col.add_child(_back)
	var heading := B.hbox(14)
	col.add_child(heading)
	heading.add_child(_small_icon("news", 40, P.ACC_SOFT))
	heading.add_child(B.fl(P.F_TITLE, "Novità del launcher", 44, P.TEXT, true))
	_note = B.label("", 13, P.WARNING, true)
	_note.visible = false
	col.add_child(_note)
	_content = B.vbox(18)
	_content.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_content.custom_minimum_size.x = 720
	col.add_child(_content)


# stesso sfondo animato della pagina Aggiornamenti, a tutta pagina
func _build_video() -> void:
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.clip_contents = true
	add_child(holder)
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.offset_top = -Updates.TOP
	var video := VideoStreamPlayer.new()
	video.mouse_filter = Control.MOUSE_FILTER_IGNORE
	video.expand = true
	video.loop = true
	video.stream = load(Updates.BG_VIDEO)
	holder.add_child(video)
	var fit := func() -> void:
		var w := maxf(holder.size.x, holder.size.y * 16.0 / 9.0)
		video.size = Vector2(w, w * 9.0 / 16.0)
		video.position = (holder.size - video.size) / 2.0
	holder.resized.connect(fit)
	fit.call()
	video.play()
	var sync := func() -> void:
		video.paused = not is_visible_in_tree()
	visibility_changed.connect(sync)
	sync.call()


func _render() -> void:
	if _content == null:
		return
	for c in _content.get_children():
		_content.remove_child(c)
		c.queue_free()
	if _releases.is_empty():
		_content.add_child(_card_text("Nessuna novità da mostrare", "Le note compaiono appena il launcher si collega a GitHub."))
	for r in _releases:
		_content.add_child(_card(r))


func _panel() -> PanelContainer:
	var card := PanelContainer.new()
	var style := B.box(Color(0.07, 0.04, 0.14, 0.88), 24, Color(P.ACC_LIGHT, 0.45), 1)
	style.set_content_margin_all(34)
	card.add_theme_stylebox_override("panel", style)
	return card


func _card_text(title: String, text: String) -> PanelContainer:
	var card := _panel()
	var v := B.vbox(12)
	card.add_child(v)
	v.add_child(B.fl(P.F_TITLE, title, 28, P.TEXT, true))
	v.add_child(B.wrap(B.label(text, 17, P.TEXT_2), 500))
	return card


func _card(r: Dictionary) -> PanelContainer:
	var tag := str(r.get("tag", ""))
	var body := str(r.get("body", ""))
	var card := _panel()
	var v := B.vbox(14)
	card.add_child(v)
	var latest: bool = tag == str(_releases[_latest_index()].get("tag", ""))
	var head := B.hbox(12)
	v.add_child(head)
	head.add_child(_small_icon("spark" if latest else "done", 28, P.ACC_SOFT))
	head.add_child(B.fl(P.F_TITLE, "Launcher " + tag, 28, P.TEXT, true))
	if latest:
		var pill := B.pill("Ultima", P.ACC_SOFT, Color(P.ACC, 0.26))
		pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		head.add_child(pill)
	var day := format_date(str(r.get("date", "")))
	if day != "":
		var date_row := B.hbox(8)
		v.add_child(date_row)
		date_row.add_child(_small_icon("calendar", 15, P.ACC_SOFT))
		date_row.add_child(B.label(day, 13, P.ACC_SOFT))
	var lines := summary(body)
	if lines.is_empty():
		lines.append("Questa versione non ha note di rilascio.")
	for t in lines:
		var row := B.hbox(10)
		v.add_child(row)
		row.add_child(_small_icon("chevron", 16, P.ACC_SOFT))
		var l := B.wrap(B.label(t, 17, P.TEXT_2), 500)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
	var read := Button.new()
	read.text = "→  Leggi tutto"
	read.custom_minimum_size = Vector2(230, 62)
	read.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	B.style_primary(read, 22, 16)
	read.set_meta("min_w", 230.0)
	B.skin(read, true)
	read.pressed.connect(func(): read_release.emit(tag))
	v.add_child(read)
	return card


# tre punti: quelli sotto "## In breve" se ci sono, altrimenti i primi elenchi delle note
static func summary(body: String) -> PackedStringArray:
	var short := PackedStringArray()
	var list := PackedStringArray()
	var in_short := false
	for line in body.replace("\r", "").split("\n"):
		var t := line.strip_edges()
		if t.begins_with("#"):
			in_short = t.to_lower().contains("in breve")
		elif t.begins_with("- ") or t.begins_with("* "):
			list.append(t)
			if in_short:
				short.append(t)
	var source := short if not short.is_empty() else list
	return Updates.preview_lines("\n".join(source) if not source.is_empty() else body)


func set_loading(on: bool) -> void:
	_loading = on


func set_status(text: String, color: Color = P.MUTED) -> void:
	if _note == null:
		return
	_note.text = text
	_note.visible = color == P.WARNING or color == P.ERROR


func show_message(_message_title: String, text: String) -> void:
	set_status(text, P.ERROR)

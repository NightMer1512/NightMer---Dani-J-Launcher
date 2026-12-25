extends Control
# Scheda "Notizie": ultima notizia del gioco.

signal read_pressed(tag: String)

const P := preload("res://scripts/ui/ui_palette.gd")
const B := preload("res://scripts/ui/ui_builder.gd")
const News := preload("res://scripts/ui/news_page.gd")
const Updates := preload("res://scripts/ui/updates_page.gd")

var _older: VBoxContainer
var _latest_tag := ""

var _title: Label
var _date: Label
var _body: Label
var _pic: TextureRect


func _ready() -> void:
	name = "NotiziePage"
	var m := B.margin(30, 12, 30, 24)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(m)
	var col := B.vbox(18)
	m.add_child(col)
	col.add_child(_heading("news", "Notizie del gioco"))

	var card := _panel()
	col.add_child(card)
	var row := B.hbox(24)
	card.add_child(row)
	var pic := B.texture("res://assets/images/hero.jpg")
	pic.custom_minimum_size = Vector2(280, 158)
	row.add_child(pic)
	_pic = pic
	var v := B.vbox(8)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(v)
	_date = B.label("JUMP IN THE NIGHT", 13, P.ACC_SOFT, true)
	v.add_child(_date)
	_title = B.fl(P.F_TITLE, "Jump in the Night", 26, P.TEXT, true)
	v.add_child(_title)
	_body = B.wrap(B.label("Le novità compaiono qui appena il launcher si collega a GitHub.", 15, P.TEXT_2), 400)
	_body.max_lines_visible = 3
	v.add_child(_body)
	var read := Button.new()
	read.text = "→  Leggi le novità"
	read.custom_minimum_size = Vector2(265, 62)
	read.size_flags_vertical = Control.SIZE_SHRINK_END
	B.style_primary(read, 22, 16)
	read.set_meta("min_w", 265.0)
	B.skin(read, true)
	read.pressed.connect(func(): read_pressed.emit(_latest_tag))
	row.add_child(read)

	_older = B.vbox(14)
	col.add_child(_older)


func _heading(kind: String, text: String) -> HBoxContainer:
	var row := B.hbox(12)
	var c := CenterContainer.new()
	c.add_child(B.icon(kind, 28, P.ACC_SOFT, 2.0))
	row.add_child(c)
	row.add_child(B.title(text, 28))
	return row


func _panel() -> PanelContainer:
	var p := PanelContainer.new()
	var s := B.box(P.PANEL, 18, P.LINE, 1)
	s.set_content_margin_all(16)
	p.add_theme_stylebox_override("panel", s)
	return p


func set_image(texture: Texture2D) -> void:
	_pic.texture = texture


func set_news(title: String, body: String, date: String) -> void:
	_title.text = title
	_body.text = body
	_date.text = "✦ NUOVA VERSIONE · " + date.to_upper()


# una sezione per ogni Release: la più nuova è la scheda in alto, le altre stanno sotto
func set_releases(list: Array) -> void:
	for c in _older.get_children():
		c.queue_free()
	_latest_tag = str(list[0].get("tag", "")) if not list.is_empty() else ""
	if list.size() > 1:
		_older.add_child(_heading("calendar", "Versioni precedenti"))
	for i in range(1, list.size()):
		_older.add_child(_section(list[i]))


func _section(r: Dictionary) -> PanelContainer:
	var tag := str(r.get("tag", ""))
	var card := _panel()
	var row := B.hbox(16)
	card.add_child(row)
	row.add_child(News._small_icon("gamepad", 30, P.ACC_SOFT))
	var v := B.vbox(6)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(v)
	var title := str(r.get("name", "")).strip_edges()
	if title == "" or title == tag:
		title = "Jump in the Night " + tag
	v.add_child(B.wrap(B.fl(P.F_TITLE, title, 20, P.TEXT, true), 400))
	var info := B.hbox(8)
	v.add_child(info)
	info.add_child(News._small_icon("calendar", 13, P.ACC_SOFT))
	info.add_child(B.label("%s · %s" % [tag, News.format_date(str(r.get("date", "")))], 12, P.ACC_SOFT))
	for text in Updates.preview_lines(str(r.get("body", ""))):
		var line := B.hbox(6)
		v.add_child(line)
		line.add_child(News._small_icon("chevron", 13, P.ACC_SOFT))
		var l := B.wrap(B.label(text, 14, P.TEXT_2), 300)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(l)
	var read := Button.new()
	read.text = "Leggi la patch"
	read.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	B.style_secondary(read, 14, 10)
	B.button_icon(read, "news")
	read.pressed.connect(func(): read_pressed.emit(tag))
	row.add_child(read)
	return card

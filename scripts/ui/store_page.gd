extends Control
# Pagina del gioco in stile negozio: immagini, descrizione, dettagli e "Aggiungi alla libreria".

signal add_pressed()
signal library_pressed()
signal back_pressed()
signal news_pressed()
signal guide_pressed()

const P := preload("res://scripts/ui/ui_palette.gd")
const B := preload("res://scripts/ui/ui_builder.gd")
const News := preload("res://scripts/ui/news_page.gd")
const Core := preload("res://scripts/core/launcher_core.gd")
const MEDIA := ["res://assets/images/hero.jpg", "res://assets/images/library_banner.jpg", "res://assets/images/poster.jpg"]
const DESCRIPTION := "Scala una mappa verticale piena di piattaforme e ostacoli. I salti diventano sempre più difficili e non ci sono checkpoint: se cadi, ricominci da capo. Un'esperienza parkour 3D in terza persona."

var _shot: TextureRect
var _thumbs: Array[Button] = []
var _index := 0
var _add: Button
var _added := false
var _date: Label
var _scroll: ScrollContainer


func _ready() -> void:
	name = "StorePage"
	var bg := ColorRect.new()
	bg.color = P.BG
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll)
	_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var m := B.margin(32, 8, 32, 32)
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(m)
	var col := B.vbox(14)
	m.add_child(col)

	var back := _button("←  Home", func(): back_pressed.emit())
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(back)
	col.add_child(B.fl(P.F_TITLE, "Jump in the Night", 40, P.TEXT, true))
	var tags := B.hbox(10)
	col.add_child(tags)
	for t in [["runner", "Parkour in terza persona"], ["keyboard", "Mouse e tastiera"]]:
		tags.add_child(News._small_icon(t[0], 18, P.ACC_SOFT))
		tags.add_child(B.label(t[1] + "    ", 14, P.TEXT_2))
	var tabs := B.hbox(10)
	col.add_child(tabs)
	tabs.add_child(_button("Panoramica", func(): _scroll.scroll_vertical = 0, "info"))
	tabs.add_child(_button("Novità", func(): news_pressed.emit(), "news"))
	tabs.add_child(_button("Come si gioca", func(): guide_pressed.emit(), "gamepad"))

	var body := B.hbox(32)
	col.add_child(body)
	var left := B.vbox(14)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(left)
	_shot = B.texture(MEDIA[0])
	_shot.custom_minimum_size = Vector2(0, 390)
	left.add_child(_shot)
	B.round_tex(_shot, 14.0)
	var strip := B.hbox(10)
	strip.alignment = BoxContainer.ALIGNMENT_CENTER
	left.add_child(strip)
	strip.add_child(_button("‹", func(): _show(_index - 1)))
	for i in MEDIA.size():
		var b := Button.new()
		b.custom_minimum_size = Vector2(108, 62)
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.pressed.connect(_show.bind(i))
		var pic := B.texture(MEDIA[i])
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(pic)
		pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 3)
		strip.add_child(b)
		_thumbs.append(b)
	strip.add_child(_button("›", func(): _show(_index + 1)))
	left.add_child(B.wrap(B.label(DESCRIPTION, 17, P.TEXT), 400))
	_chips(left, "Generi", "runner", ["Parkour", "Piattaforme"])
	_chips(left, "Caratteristiche", "star", ["Giocatore singolo", "Terza persona", "Senza checkpoint"])

	var side := B.vbox(12)
	side.custom_minimum_size.x = 300
	body.add_child(side)
	var logo := B.texture("res://assets/images/logo_neon.png", false)
	logo.custom_minimum_size = Vector2(300, 180)
	side.add_child(logo)
	side.add_child(B.label("Gioco base", 14, P.ACC_SOFT, true))
	side.add_child(B.fl(P.F_TITLE, "Gratis", 24, P.TEXT, true))
	_add = Button.new()
	_add.custom_minimum_size = Vector2(300, 60)
	B.style_primary(_add, 19, 14)
	_add.pressed.connect(func():
		if _added:
			library_pressed.emit()
		else:
			add_pressed.emit())
	side.add_child(_add)
	_row(side, "users", "Sviluppatore", "NightMer · Dani J")
	_row(side, "globe", "Distributore", "NightMer")
	_date = _row(side, "calendar", "Data di uscita", "-")
	_row(side, "pc", "Piattaforma", "Windows")
	var share := B.hbox(10)
	side.add_child(share)
	var url := "https://github.com/%s/%s" % [Core.OWNER, Core.REPO]
	var copy := _button("Condividi", func(): pass, "copy")
	copy.pressed.connect(func():
		DisplayServer.clipboard_set(url + "/releases")
		copy.text = "Link copiato")
	share.add_child(copy)
	share.add_child(_button("Segnala", func(): OS.shell_open(url + "/issues"), "info"))
	for c in share.get_children():
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	set_added(_added)
	_show(0)


func _button(text: String, action: Callable, icon_kind: String = "") -> Button:
	var b := Button.new()
	b.text = text
	B.style_secondary(b, 14, 10)
	if icon_kind != "":
		B.button_icon(b, icon_kind)
	b.pressed.connect(action)
	return b


func _chips(parent: Control, heading: String, icon_kind: String, names: Array) -> void:
	var h := B.hbox(8)
	parent.add_child(h)
	h.add_child(News._small_icon(icon_kind, 16, P.ACC_SOFT))
	h.add_child(B.label(heading, 15, P.MUTED, true))
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 10)
	parent.add_child(row)
	for n in names:
		row.add_child(B.pill(n, P.TEXT, Color(P.ACC, 0.22)))


func _row(parent: Control, icon_kind: String, heading: String, value: String) -> Label:
	var row := B.hbox(8)
	parent.add_child(row)
	row.add_child(News._small_icon(icon_kind, 16, P.ACC_SOFT))
	var h := B.label(heading, 13, P.MUTED)
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(h)
	var l := B.label(value, 13, P.TEXT, true)
	row.add_child(l)
	parent.add_child(B.hline(Color(P.ACC_LIGHT, 0.18)))
	return l


func _show(i: int) -> void:
	_index = posmod(i, MEDIA.size())
	_shot.texture = load(MEDIA[_index])
	for j in _thumbs.size():
		var sb := B.box(Color(0, 0, 0, 0), 8, Color.WHITE if j == _index else Color(P.ACC_LIGHT, 0.25), 2)
		for st in ["normal", "hover", "pressed"]:
			_thumbs[j].add_theme_stylebox_override(st, sb)


func set_added(on: bool) -> void:
	_added = on
	if _add != null:
		_add.text = "✓  Nella libreria" if on else "+  Aggiungi alla libreria"


# la data di uscita è quella della prima Release
func set_releases(list: Array) -> void:
	if _date != null and not list.is_empty():
		_date.text = News.format_date(str(list[-1].get("date", "")))

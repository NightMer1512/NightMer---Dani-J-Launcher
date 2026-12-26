extends Control
# Libreria a griglia di copertine. Il clic sulla copertina apre la scheda del gioco (library_page.gd),
# da cui prende anche stato e azioni.

signal open_pressed()
signal store_pressed()

const P := preload("res://scripts/ui/ui_palette.gd")
const B := preload("res://scripts/ui/ui_builder.gd")
const TITLE := "Jump in the Night"

var detail: Control          # la scheda del gioco
var added := false

var _filter: OptionButton
var _search: LineEdit
var _card: VBoxContainer
var _cover: Button
var _action: Button
var _menu: PopupMenu
var _empty: Label


func _ready() -> void:
	name = "LibraryGrid"
	var m := B.margin(22, 2, 20, 18)
	add_child(m)
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var col := B.vbox(14)
	m.add_child(col)
	var titles := B.vbox(0)
	col.add_child(titles)
	var eyebrow := B.hbox(10)
	titles.add_child(eyebrow)
	eyebrow.add_child(detail._accent(4, 16))
	eyebrow.add_child(B.label("La tua collezione", 14, P.TEXT))
	var h := B.label("LIBRERIA", 42, P.TEXT)
	h.add_theme_font_override("font", B.font(detail.ITALIC_FONT))
	h.add_theme_color_override("font_shadow_color", Color(P.ACC, 0.75))
	h.add_theme_constant_override("shadow_offset_x", 3)
	h.add_theme_constant_override("shadow_offset_y", 3)
	titles.add_child(h)

	var bp: PanelContainer = detail._panel(14)
	col.add_child(bp)
	var bm := B.margin(12, 9, 12, 9)
	bp.add_child(bm)
	var bar := B.hbox(12)
	bm.add_child(bar)
	_filter = OptionButton.new()
	for t in ["Tutti", "Preferiti", "Installati"]:
		_filter.add_item(t)
	_filter.item_selected.connect(func(_i): refresh())
	bar.add_child(_filter)
	var fill := Control.new()
	fill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(fill)
	_search = LineEdit.new()
	_search.placeholder_text = "Cerca titolo..."
	B.style_line_edit(_search, 40)
	_search.custom_minimum_size = Vector2(280, 40)
	_search.text_changed.connect(func(_t): refresh())
	bar.add_child(_search)

	var area: PanelContainer = detail._panel(14)
	area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(area)
	var am := B.margin(22, 18, 22, 18)
	area.add_child(am)
	col = B.vbox(16)
	am.add_child(col)
	var sh := B.hbox(12)
	col.add_child(sh)
	sh.add_child(detail._accent(5, 24))
	sh.add_child(B.fl(P.F_TITLE, "I tuoi giochi", 18, P.TEXT, true))

	var grid := HFlowContainer.new()
	grid.add_theme_constant_override("h_separation", 20)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(scroll)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var pad := B.margin(10, 2, 10, 14)   # spazio per l'alone del pulsante
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(pad)
	pad.add_child(grid)
	_card = B.vbox(6)
	grid.add_child(_card)
	_cover = Button.new()
	_cover.custom_minimum_size = Vector2(270, 360)
	_cover.focus_mode = Control.FOCUS_NONE
	_cover.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_cover.pressed.connect(func(): open_pressed.emit())
	for st in ["normal", "hover", "pressed"]:
		var edge := Color(P.ACC_LIGHT, 0.95 if st != "normal" else 0.2)
		_cover.add_theme_stylebox_override(st, B.box(Color(0, 0, 0, 0), 10, edge, 2))
	_card.add_child(_cover)
	var pic := B.texture("res://assets/images/cover_library.jpg")
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cover.add_child(pic)
	pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 2)
	B.round_tex(pic, 9.0)
	var head := B.hbox(8)
	_card.add_child(head)
	var title := B.label(TITLE, 15, P.TEXT, true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var more := Button.new()
	more.text = "⋯"
	B.style_text(more, 18)
	head.add_child(more)
	_action = Button.new()
	B.style_primary(_action, 20, 12)
	_action.custom_minimum_size.y = 56
	_action.pressed.connect(func(): detail.action_pressed.emit())
	_card.add_child(_action)

	_menu = PopupMenu.new()
	add_child(_menu)
	more.pressed.connect(_open_menu)
	_menu.id_pressed.connect(func(id: int):
		if id == 0:
			open_pressed.emit()
		elif id == 1:
			detail._on_favorite()
			refresh()
		else:
			store_pressed.emit())

	_empty = B.label("", 15, P.MUTED)
	col.add_child(_empty)
	var shop := Button.new()
	shop.text = "Apri la pagina del gioco"
	B.style_secondary(shop, 14, 10)
	shop.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	shop.pressed.connect(func(): store_pressed.emit())
	col.add_child(shop)
	_empty.set_meta("shop", shop)
	refresh()


func _open_menu() -> void:
	_menu.clear()
	_menu.add_item("Apri scheda", 0)
	_menu.add_item("Togli dai preferiti" if detail.favorite else "Aggiungi ai preferiti", 1)
	_menu.add_item("Pagina del gioco", 2)
	_menu.popup(Rect2i(Vector2i(get_viewport().get_mouse_position()), Vector2i.ZERO))


func refresh() -> void:
	if _card == null or detail == null:
		return
	var q := _search.text.strip_edges().to_lower()
	var show := added and (q == "" or TITLE.to_lower().contains(q))
	if _filter.selected == 1:
		show = show and detail.favorite
	elif _filter.selected == 2:
		show = show and detail.installed
	_card.visible = show
	_empty.visible = not show
	_empty.text = "La libreria è vuota: aggiungi il gioco dalla sua pagina." if not added else "Nessun gioco corrisponde."
	_empty.get_meta("shop").visible = not added


# stato e azione seguono la scheda del gioco (download, installazione, aggiornamento)
func _process(_delta: float) -> void:
	if not is_visible_in_tree() or detail == null or detail._action == null:
		return
	var text: String = detail._action_label.text.capitalize()
	_action.text = ("▶  " if text == "Gioca" else "↓  ") + text
	_action.disabled = detail._action.disabled
	_cover.modulate = Color.WHITE if detail.installed else Color(0.6, 0.6, 0.65)

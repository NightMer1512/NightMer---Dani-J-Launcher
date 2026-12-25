extends Control
# Pagina "Novità": le notizie di tutte le versioni del gioco, dentro al launcher.
#
# Ogni Release pubblicata su GitHub diventa una sezione con il nome della sua versione
# (v1.0.0, v2.0.0...). A sinistra c'è l'elenco delle versioni, a destra le note della versione
# scelta. Quando pubblichi una nuova Release la sezione compare da sola: il launcher la scarica
# a ogni apertura (e con il pulsante "Aggiorna").
#
# Segnali:
#   back_pressed()            torna alla pagina precedente
#   refresh_pressed()         ricarica le notizie da GitHub
#
# Uso (dal coordinatore):
#   set_releases(lista, versione_installata)   lista = [{tag, name, body, date, url, prerelease}]
#   set_loading(true/false), set_status(testo, colore), set_installed(versione)

signal back_pressed()
signal refresh_pressed()

const P := preload("res://scripts/ui/ui_palette.gd")
const B := preload("res://scripts/ui/ui_builder.gd")
const IconSet := preload("res://scripts/ui/icon_set.gd")
const M := preload("res://scripts/animations/ui_motion.gd")

const MONTHS_IT := ["Gennaio", "Febbraio", "Marzo", "Aprile", "Maggio", "Giugno", "Luglio", "Agosto", "Settembre", "Ottobre", "Novembre", "Dicembre"]

var _releases: Array = []
var eyebrow_text := "Jump in the Night"
var title_text := "Novità del gioco"
var _selected := 0
var compact := false      # impaginazione più fitta (notizie del launcher)
var _installed := ""
var _loading := false

var _back: Button
var _refresh: Button
var _status: Label
var _count: Label
var _list_box: VBoxContainer
var _items: Array[Button] = []
var _detail_scroll: ScrollContainer
var _detail_box: Control
var _empty_box: Control
var _empty_title: Label
var _empty_text: Label
var _title: Label
var _pills: HBoxContainer
var _subtitle: Label
var _date: Label
var _body: RichTextLabel
var _reveal_items: Array[Control] = []


func _ready() -> void:
	name = "NewsPage"
	_build()
	_render()
	M.stagger_in(self, _reveal_items, 0.0, 0.07, 18.0, 0.36)


# ================================================================ COSTRUZIONE

func _build() -> void:
	var margin := B.margin(P.PAD, 6, P.PAD, 16) if compact else B.margin(P.PAD, 22, P.PAD, 24)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(margin)
	var col := B.vbox(10 if compact else 16)
	margin.add_child(col)

	# ---- intestazione
	var head := B.hbox(14)
	col.add_child(head)

	_back = Button.new()
	_back.custom_minimum_size = Vector2(108, 34) if compact else Vector2(132, 44)
	_back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	B.style_secondary(_back, 13, 12)
	_back.pressed.connect(func(): back_pressed.emit())
	head.add_child(_back)
	var back_row := B.hbox(8)
	back_row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	back_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_back.add_child(back_row)
	var back_ic := CenterContainer.new()
	back_ic.custom_minimum_size = Vector2(16, 16)
	var arrow := B.icon("arrow", 16, P.TEXT_2, 2.0)
	var glyph := B.glyph(arrow)          # il contenitore azzera la rotazione: si ruota l'immagine
	glyph.pivot_offset = Vector2(8, 8)
	glyph.rotation_degrees = 180.0
	back_ic.add_child(arrow)
	back_row.add_child(back_ic)
	back_row.add_child(B.label("Indietro", 13, P.TEXT, true))
	_ignore_mouse(back_row)

	var titles := B.vbox(0 if compact else 2)
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(titles)
	titles.add_child(B.eyebrow(eyebrow_text))
	titles.add_child(B.title(title_text, 19 if compact else 28))

	_status = B.label("", 12, P.MUTED)
	_status.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_status)

	_refresh = Button.new()
	_refresh.text = "Aggiorna"
	_button_icon(_refresh, "refresh")
	_refresh.custom_minimum_size = Vector2(0, 34 if compact else 44)
	_refresh.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	B.style_secondary(_refresh, 13, 12)
	_refresh.pressed.connect(func(): refresh_pressed.emit())
	head.add_child(_refresh)
	_reveal_items.append(head)

	# ---- corpo: versioni a sinistra, note a destra
	var body := B.hbox(10 if compact else 16)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(body)

	body.add_child(_build_list_panel())
	body.add_child(_build_detail_panel())


func _build_list_panel() -> Control:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", B.panel_style(P.PANEL, 16, P.LINE))
	panel.custom_minimum_size = Vector2(212 if compact else 292, 0)
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var m := B.margin(10, 10, 10, 10) if compact else B.margin(14, 16, 14, 14)
	panel.add_child(m)
	var v := B.vbox(8 if compact else 12)
	m.add_child(v)

	var top := B.hbox(8)
	v.add_child(top)
	var accent := ColorRect.new()
	accent.color = P.ACC
	accent.custom_minimum_size = Vector2(3, 16)
	accent.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(accent)
	top.add_child(_small_icon("news", 17, P.ACC_SOFT))
	top.add_child(B.fl(P.F_TITLE, "Versioni", 16, P.TEXT, true))
	var fill := Control.new()
	fill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(fill)
	_count = B.label("", 11, P.MUTED)
	_count.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(_count)
	v.add_child(B.hline())

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(scroll)
	_list_box = B.vbox(4 if compact else 8)
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list_box)
	_reveal_items.append(panel)
	return panel


func _build_detail_panel() -> Control:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", B.panel_style(P.PANEL, 16, P.LINE))
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL

	# ---- note della versione scelta
	_detail_scroll = ScrollContainer.new()
	_detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(_detail_scroll)
	var m := B.margin(18, 12, 18, 14) if compact else B.margin(28, 24, 28, 28)
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_scroll.add_child(m)
	var v := B.vbox(8 if compact else 14)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.add_child(v)
	_detail_box = _detail_scroll

	var trow := B.hbox(12)
	v.add_child(trow)
	trow.add_child(_small_icon("gamepad", 20 if compact else 30, P.ACC_BRIGHT))
	_title = B.fl(P.F_GAME, "", 20 if compact else 28, P.TEXT, true)
	_title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	trow.add_child(_title)
	_pills = B.hbox(8)
	_pills.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	trow.add_child(_pills)

	_subtitle = B.wrap(B.label("", 13 if compact else 15, P.TEXT_2, true), 600)
	v.add_child(_subtitle)

	var drow := B.hbox(8)
	v.add_child(drow)
	var cal := CenterContainer.new()
	cal.custom_minimum_size = Vector2(14, 14)
	cal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cal.add_child(B.icon("calendar", 13, P.MUTED, 1.8))
	drow.add_child(cal)
	_date = B.fl(P.F_NUM_REG, "", 12, P.MUTED)
	drow.add_child(_date)

	v.add_child(B.hline())

	_body = RichTextLabel.new()
	_body.bbcode_enabled = true
	_body.fit_content = true
	_body.scroll_active = false
	_body.selection_enabled = false
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.mouse_filter = Control.MOUSE_FILTER_PASS   # la rotellina continua a scorrere la pagina
	_body.add_theme_font_override("normal_font", B.regular())
	_body.add_theme_font_override("bold_font", B.bold())
	_body.add_theme_font_override("mono_font", B.bold())
	_body.add_theme_font_size_override("normal_font_size", 13 if compact else 14)
	_body.add_theme_font_size_override("bold_font_size", 13 if compact else 14)
	_body.add_theme_font_size_override("mono_font_size", 12 if compact else 13)
	_body.add_theme_color_override("default_color", P.TEXT_2)
	_body.add_theme_constant_override("line_separation", 2 if compact else 5)
	_body.meta_clicked.connect(func(meta): OS.shell_open(str(meta)))
	v.add_child(_body)

	# ---- stato vuoto / caricamento (copre le note quando non c'è nulla da mostrare)
	var empty := CenterContainer.new()
	empty.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	empty.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(empty)
	var ev := B.vbox(8)
	ev.alignment = BoxContainer.ALIGNMENT_CENTER
	empty.add_child(ev)
	var eic := CenterContainer.new()
	eic.add_child(B.icon("news", 44, P.MUTED_DIM, 2.0))
	ev.add_child(eic)
	_empty_title = B.fl(P.F_TITLE, "", 18, P.TEXT, true)
	_empty_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ev.add_child(_empty_title)
	_empty_text = B.wrap(B.label("", 13, P.MUTED), 420)
	_empty_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ev.add_child(_empty_text)
	_empty_box = empty
	_reveal_items.append(panel)
	return panel


# ================================================================ DATI

func set_releases(list: Array, installed_version: String = "") -> void:
	var keep := ""
	if _selected >= 0 and _selected < _releases.size():
		keep = str(_releases[_selected].get("tag", ""))
	_releases = list
	_installed = installed_version
	_selected = 0
	if keep != "":
		for i in _releases.size():
			if str(_releases[i].get("tag", "")) == keep:
				_selected = i
				break
	_render()


func set_installed(version: String) -> void:
	if version == _installed:
		return
	_installed = version
	_render()


func set_loading(on: bool) -> void:
	_loading = on
	_refresh.disabled = on
	_refresh.text = "Aggiornamento..." if on else "Aggiorna"
	if on:
		set_status("Controllo le novità su GitHub...", P.MUTED)
	_update_empty_state()


func set_status(text: String, color: Color = P.MUTED) -> void:
	if _status == null:
		return
	_status.text = text
	_status.add_theme_color_override("font_color", color)


func has_releases() -> bool:
	return not _releases.is_empty()


# ================================================================ DISEGNO

func _render() -> void:
	if _list_box == null:
		return
	for c in _list_box.get_children():
		c.queue_free()
	_items.clear()
	_count.text = "" if _releases.is_empty() else "%d" % _releases.size()

	var latest_index := _latest_index()
	for i in _releases.size():
		var item := _make_item(i, i == latest_index)
		_list_box.add_child(item)
		_items.append(item)
	_show_selected()
	_update_empty_state()


func _latest_index() -> int:
	for i in _releases.size():
		if not bool(_releases[i].get("prerelease", false)):
			return i
	return 0 if not _releases.is_empty() else -1


func _is_installed(tag: String) -> bool:
	var a := _installed.strip_edges().to_lower().trim_prefix("v")
	var b := tag.strip_edges().to_lower().trim_prefix("v")
	return a != "" and a == b


func _make_item(index: int, is_latest: bool) -> Button:
	var r: Dictionary = _releases[index]
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, 40 if compact else 70)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func(): _select(index))
	_style_item(b, index == _selected)

	var m := B.margin(10, 4, 10, 4) if compact else B.margin(14, 10, 14, 10)
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	b.add_child(m)
	var v := B.vbox(5)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	m.add_child(v)
	if compact:
		# una sola riga: versione a sinistra, data a destra
		var line := B.hbox(6)
		v.add_child(line)
		line.add_child(_small_icon("spark" if is_latest else "done", 13, P.ACC_SOFT))
		line.add_child(B.fl(P.F_TITLE, str(r.get("tag", "")), 13, P.TEXT, true))
		var gap := Control.new()
		gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(gap)
		var day := B.fl(P.F_NUM_REG, _short_date(str(r.get("date", ""))), 11, P.MUTED)
		day.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(day)
		_ignore_mouse(m)
		return b
	var tag_row := B.hbox(8)
	v.add_child(tag_row)
	tag_row.add_child(_small_icon("spark" if is_latest else "done", 16, P.ACC_SOFT))
	tag_row.add_child(B.fl(P.F_TITLE, str(r.get("tag", "")), 16, P.TEXT, true))
	var row := B.hbox(6)
	v.add_child(row)
	row.add_child(_small_icon("calendar", 12, P.MUTED))
	var date_label := B.fl(P.F_NUM_REG, format_date(str(r.get("date", ""))), 11, P.MUTED)
	date_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(date_label)
	if is_latest:
		row.add_child(B.pill("Ultima", P.ACC_SOFT, Color(P.ACC, 0.26)))
	_ignore_mouse(m)
	return b


func _style_item(b: Button, selected: bool) -> void:
	var normal := B.box(Color(P.ACC, 0.16) if selected else Color(1, 1, 1, 0.03), 12, Color(P.ACC_LIGHT, 0.7) if selected else P.LINE, 1)
	var hover := B.box(P.HOVER, 12, Color(P.ACC_LIGHT, 0.55), 1)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", hover)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


func _select(index: int) -> void:
	if index < 0 or index >= _releases.size():
		return
	_selected = index
	for i in _items.size():
		_style_item(_items[i], i == _selected)
	_show_selected()
	if _detail_scroll != null:
		_detail_scroll.scroll_vertical = 0
	if M.enabled and _detail_scroll != null:
		_detail_scroll.modulate.a = 0.0
		var tw := _detail_scroll.create_tween()
		tw.tween_property(_detail_scroll, "modulate:a", 1.0, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _show_selected() -> void:
	if _releases.is_empty() or _selected >= _releases.size():
		return
	var r: Dictionary = _releases[_selected]
	var tag := str(r.get("tag", ""))
	_title.text = tag
	for c in _pills.get_children():
		c.queue_free()
	if _selected == _latest_index():
		_pills.add_child(B.pill("Ultima versione", P.ACC_SOFT, Color(P.ACC, 0.26)))
	if bool(r.get("prerelease", false)):
		_pills.add_child(B.pill("Pre-release", P.WARNING, Color(P.WARNING, 0.12)))

	var name_text := str(r.get("name", "")).strip_edges()
	var show_name := name_text != "" and name_text.to_lower() != tag.to_lower()
	_subtitle.text = name_text
	_subtitle.visible = show_name
	_date.text = format_date(str(r.get("date", "")))

	var text := md_to_bbcode(str(r.get("body", "")))
	if text.strip_edges() == "":
		text = "[color=#9a94b3]Questa versione non ha ancora note di rilascio.[/color]"
	_body.text = text


func _update_empty_state() -> void:
	if _empty_box == null:
		return
	var empty := _releases.is_empty()
	_empty_box.visible = empty
	_detail_scroll.visible = not empty
	if not empty:
		return
	if _loading:
		_empty_title.text = "Caricamento delle novità..."
		_empty_text.text = "Sto leggendo le versioni pubblicate su GitHub."
	else:
		_empty_title.text = "Nessuna novità pubblicata"
		_empty_text.text = "Quando sarà pubblicata una versione del gioco, le sue note compariranno qui in automatico."


func show_message(title: String, text: String) -> void:
	if _empty_box == null or not _releases.is_empty():
		return
	_empty_title.text = title
	_empty_text.text = text


static func _small_icon(kind: String, sz: float, color: Color) -> CenterContainer:
	var c := CenterContainer.new()
	c.custom_minimum_size = Vector2(sz, sz)
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(B.icon(kind, sz, color, 2.0))
	return c


static func _button_icon(b: Button, kind: String) -> void:
	b.icon = IconSet.texture(kind, 18.0)
	b.add_theme_constant_override("icon_max_width", 17)
	b.add_theme_constant_override("h_separation", 8)


static func _ignore_mouse(node: Node) -> void:
	if node is Control:
		(node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for c in node.get_children():
		_ignore_mouse(c)


static func _short_date(iso: String) -> String:
	if iso.length() < 10:
		return ""
	return "%s/%s/%s" % [iso.substr(8, 2), iso.substr(5, 2), iso.substr(2, 2)]


# "2026-12-19T10:20:30Z" -> "19 Dicembre 2026"
static func format_date(iso: String) -> String:
	if iso.length() < 10:
		return ""
	var y := iso.substr(0, 4)
	var mo := int(iso.substr(5, 2))
	var d := int(iso.substr(8, 2))
	if mo < 1 or mo > 12 or d < 1:
		return ""
	return "%d %s %s" % [d, MONTHS_IT[mo - 1], y]


# ================================================================ MARKDOWN -> BBCODE
# Le note di una Release GitHub sono in Markdown: titoli, elenchi, grassetto, codice, link.
# Qui vengono tradotte nel BBCode del RichTextLabel. Le immagini e l'HTML vengono tolti.

static func _re(pattern: String) -> RegEx:
	var r := RegEx.new()
	r.compile(pattern)
	return r


static func md_to_bbcode(md: String) -> String:
	var text := md.replace("\r\n", "\n").replace("\r", "\n")
	text = _re(r"<!--[\s\S]*?-->").sub(text, "", true)
	var re_img := _re(r"!\[[^\]]*\]\([^)]*\)")
	var re_html := _re(r"</?[A-Za-z][^>]*>")
	var re_hr := _re(r"^[-*_]{3,}$")
	var re_head := _re(r"^(#{1,6})\s+(.*?)\s*#*$")
	var re_list := _re(r"^(\s*)[-*+]\s+(.*)$")
	var re_num := _re(r"^(\s*)(\d+)[.)]\s+(.*)$")
	var re_quote := _re(r"^>\s?(.*)$")

	var out: PackedStringArray = []
	var in_code := false
	var blank := false
	var after_heading := false
	for raw in text.split("\n"):
		var line: String = String(raw).rstrip(" \t")
		if line.strip_edges().begins_with("```"):
			in_code = not in_code
			continue
		if in_code:
			out.append("[color=#d8b4fe]" + _escape(line) + "[/color]")
			blank = false
			continue
		line = re_img.sub(line, "", true)
		line = re_html.sub(line, "", true)
		var stripped := line.strip_edges()
		if stripped == "":
			# niente riga vuota subito dopo un titolo: il titolo ha già il suo spazio
			if not blank and not out.is_empty() and not after_heading:
				out.append("")
			blank = true
			continue
		blank = false
		after_heading = false

		if re_hr.search(stripped) != null:
			out.append("[color=#3a3354]" + "—".repeat(26) + "[/color]")
			continue
		var h := re_head.search(stripped)
		if h != null:
			var level := h.get_string(1).length()
			var size := 22 if level == 1 else (18 if level == 2 else 15)
			var color := "#ffffff" if level == 1 else "#d8b4fe"
			if not out.is_empty() and out[out.size() - 1] != "":
				out.append("")
			out.append("[font_size=%d][b][color=%s]%s[/color][/b][/font_size]" % [size, color, _inline(h.get_string(2))])
			after_heading = true
			continue
		var li := re_list.search(line)
		if li != null:
			var depth := int(li.get_string(1).length() / 2.0)
			out.append("   ".repeat(mini(depth, 4)) + "[color=#a855f7]•[/color]  " + _inline(li.get_string(2)))
			continue
		var nu := re_num.search(line)
		if nu != null:
			var ndepth := int(nu.get_string(1).length() / 2.0)
			out.append("   ".repeat(mini(ndepth, 4)) + "[color=#a855f7]%s.[/color]  " % nu.get_string(2) + _inline(nu.get_string(3)))
			continue
		var q := re_quote.search(stripped)
		if q != null:
			out.append("   [color=#9a94b3]" + _inline(q.get_string(1)) + "[/color]")
			continue
		out.append(_inline(stripped))

	while not out.is_empty() and out[out.size() - 1] == "":
		out.remove_at(out.size() - 1)
	return "\n".join(out)


# le parentesi quadre del testo non devono essere lette come comandi BBCode
static func _escape(s: String) -> String:
	return s.replace("[", "[lb]")


static func _inline(src: String) -> String:
	# segnaposto al posto delle parentesi quadre, così non si confondono con il BBCode
	var s := src.replace("[", "\u0001").replace("]", "\u0002")
	s = _re(r"\x{01}([^\x{01}\x{02}]+)\x{02}\((https?://[^)\s]+)\)").sub(s, "[url=$2][color=#c084fc]$1[/color][/url]", true)
	s = _re(r"\*\*(.+?)\*\*").sub(s, "[b]$1[/b]", true)
	s = _re(r"__(.+?)__").sub(s, "[b]$1[/b]", true)
	s = _re(r"~~(.+?)~~").sub(s, "[s]$1[/s]", true)
	s = _re(r"`([^`]+)`").sub(s, "[color=#d8b4fe]$1[/color]", true)
	s = _re(r"(?<![\*\w])\*([^\*\s][^\*]*?)\*(?![\*\w])").sub(s, "$1", true)
	s = _re(r"(?<![_\w])_([^_\s][^_]*?)_(?![_\w])").sub(s, "$1", true)
	s = _re(r"(?<![=\]\"'(])(https?://[^\s\[\]\x{01}\x{02}<>)\"']*[^\s\[\]\x{01}\x{02}<>)\"'.,;:!?])").sub(s, "[url=$1][color=#c084fc]$1[/color][/url]", true)
	return s.replace("\u0001", "[lb]").replace("\u0002", "[rb]")

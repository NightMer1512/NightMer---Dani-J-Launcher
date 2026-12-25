extends "res://scripts/ui/news_page.gd"
# Notizie del gioco impaginate come una patch: immagine, titolo, introduzione e riquadri.
# I riquadri nascono dai titoli Markdown della Release ("## Novità", "## Come si gioca"...).

var _scroll: ScrollContainer
var _content: VBoxContainer
var _note: Label
var _note_text := ""
var release_image: Node
var back_text := "←  Notizie"
var product := "Jump in the Night"
var show_picture := true


func _ready() -> void:
	name = "NewsPage"
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll)
	_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margin := B.margin(24, 16, 24, 24)
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(margin)
	var col := B.vbox(14)
	margin.add_child(col)

	var head := B.hbox(14)
	col.add_child(head)
	_back = Button.new()
	_back.text = back_text
	B.style_secondary(_back, 17, 14)
	B.skin(_back, false)
	_back.add_theme_font_override("font", B.font(P.F_BTN))
	_back.custom_minimum_size.y = 54
	_back.pressed.connect(func(): back_pressed.emit())
	head.add_child(_back)
	_note = B.label("", 12, P.WARNING, true)
	_note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_note)

	_content = B.vbox(14)
	col.add_child(_content)
	_render()


func _render() -> void:
	if _content == null:
		return
	for c in _content.get_children():
		_content.remove_child(c)
		c.queue_free()
	_note.text = _note_text
	if _releases.is_empty():
		_content.add_child(B.title("Nessuna novità da mostrare", 24))
		_content.add_child(B.label("Le note compaiono qui appena il launcher si collega a GitHub.", 15, P.TEXT_2))
		return
	_selected = clampi(_selected, 0, _releases.size() - 1)

	# con più versioni pubblicate si sceglie quale leggere
	if _releases.size() > 1:
		var versions := HFlowContainer.new()
		versions.add_theme_constant_override("h_separation", 10)
		for i in _releases.size():
			var b := Button.new()
			b.text = str(_releases[i].get("tag", ""))
			B.style_secondary(b, 14, 10)
			b.disabled = i == _selected
			_button_icon(b, "spark" if i == 0 else "done")
			b.pressed.connect(func():
				_selected = i
				_scroll.scroll_vertical = 0
				_render.call_deferred())
			versions.add_child(b)
		_content.add_child(versions)

	var r: Dictionary = _releases[_selected]
	var tag := str(r.get("tag", ""))
	var release_name := str(r.get("name", "")).strip_edges()
	if release_name == "" or release_name == tag:
		release_name = product + " " + tag

	if show_picture:
		var pic := B.texture("res://assets/images/hero.jpg")
		pic.custom_minimum_size = Vector2(0, 320)
		B.round_tex(pic, 4.0)
		_content.add_child(pic)
		if release_image != null:
			release_image.fetch(r, pic.set_texture)   # immagine della Release, se c'è

	var titles := B.vbox(0)
	_content.add_child(titles)
	titles.add_child(B.wrap(B.fl(P.F_TITLE, release_name, 34, P.TEXT, true), 400))
	var info := B.hbox(8)
	titles.add_child(info)
	for item in [["spark", "Patch " + tag], ["calendar", format_date(str(r.get("date", "")))], ["pc", "Windows"]]:
		if item[1] == "":
			continue
		info.add_child(_small_icon(item[0], 16, P.ACC_BRIGHT))
		info.add_child(B.label(item[1] + "   ", 14, P.ACC_BRIGHT, true))

	var images := RegEx.new()
	images.compile("!\\[[^\\]]*\\]\\([^)]*\\)|<img[^>]*>")
	var parts := _split(images.sub(str(r.get("body", "")), "", true), release_name)
	if parts["intro"] != "":
		_content.add_child(_text(parts["intro"], 15))

	var sections: Array = parts["sections"]
	# "Novità" a sinistra, come nel modello
	for i in sections.size():
		if str(sections[i][0]).to_lower().begins_with("novit"):
			sections.push_front(sections.pop_at(i))
			break
	var authors := ""
	for i in range(sections.size() - 1, -1, -1):
		if str(sections[i][0]).to_lower().begins_with("autor"):
			authors = str(sections.pop_at(i)[1]).replace("\n", " ").strip_edges()

	var grid := GridContainer.new()
	grid.columns = 2 if sections.size() > 1 else 1
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 18)
	_content.add_child(grid)
	for i in sections.size():
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var style := B.box(P.PANEL, 18, Color(P.ACC_LIGHT, 0.35), 1)
		style.set_content_margin_all(22)
		card.add_theme_stylebox_override("panel", style)
		grid.add_child(card)
		var v := B.vbox(12)
		card.add_child(v)
		if str(sections[i][0]) != "":
			var heading := B.hbox(10)
			v.add_child(heading)
			heading.add_child(_small_icon(section_icon(str(sections[i][0])), 22, P.ACC_SOFT))
			heading.add_child(B.fl(P.F_TITLE, str(sections[i][0]), 21, P.TEXT, true))
		v.add_child(_text(str(sections[i][1]), 14))
		if authors != "" and i == mini(1, sections.size() - 1):
			var by := B.hbox(8)
			v.add_child(by)
			by.add_child(_small_icon("users", 16, P.MUTED))
			var by_text := B.wrap(B.label("Autori: " + authors, 14, P.MUTED), 200)
			by_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			by.add_child(by_text)
			authors = ""
	if authors != "":
		_content.add_child(B.label("Autori: " + authors, 14, P.MUTED))


# divide il Markdown in introduzione e sezioni [titolo, testo]
func _split(body: String, release_name: String) -> Dictionary:
	var intro := PackedStringArray()
	var sections: Array = []
	for line in body.replace("\r", "").split("\n"):
		var t := line.strip_edges()
		if t.begins_with("#"):
			var heading := t.lstrip("#").strip_edges()
			# il titolo che ripete il nome della versione non diventa un riquadro
			if heading.to_lower() != release_name.to_lower():
				sections.append([heading, ""])
		elif sections.is_empty():
			intro.append(line)
		else:
			sections[-1][1] += line + "\n"
	var intro_text := "\n".join(intro).strip_edges()
	for s in sections:
		s[1] = str(s[1]).strip_edges()
	sections = sections.filter(func(s): return s[1] != "")
	return {"intro": intro_text, "sections": sections}


func _text(markdown: String, size: int) -> RichTextLabel:
	var t := RichTextLabel.new()
	t.bbcode_enabled = true
	t.fit_content = true
	t.scroll_active = false
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.mouse_filter = Control.MOUSE_FILTER_PASS
	t.add_theme_font_override("normal_font", B.regular())
	t.add_theme_font_override("bold_font", B.bold())
	t.add_theme_font_size_override("normal_font_size", size)
	t.add_theme_font_size_override("bold_font_size", size)
	t.add_theme_color_override("default_color", P.TEXT_2)
	t.add_theme_constant_override("line_separation", 7)
	t.meta_clicked.connect(func(meta): OS.shell_open(str(meta)))
	t.text = md_to_bbcode(markdown)
	return t


# l'aggiornamento è automatico: si mostra un avviso solo se qualcosa non va
func set_loading(on: bool) -> void:
	_loading = on


func set_status(text: String, color: Color = P.MUTED) -> void:
	_note_text = text if color == P.WARNING or color == P.ERROR else ""
	if _note != null:
		_note.text = _note_text


func show_message(_message_title: String, text: String) -> void:
	set_status(text, P.ERROR)


# icona del riquadro, scelta dalle parole del titolo Markdown
static func section_icon(heading: String) -> String:
	var h := heading.to_lower()
	for rule in [["github", "github"], ["aggiorn", "refresh"], ["home", "home"], ["notizi", "news"],
			["pagina novit", "news"], ["download", "download"], ["impostaz", "settings"], ["novit", "spark"], ["corre", "tools"], ["bug", "tools"], ["fix", "tools"],
			["miglior", "update"], ["come si gioca", "gamepad"], ["comandi", "keyboard"],
			["grafic", "palette"], ["audio", "audio"], ["music", "audio"], ["mapp", "globe"],
			["livell", "globe"], ["download", "download"], ["install", "download"], ["not", "info"]]:
		if h.contains(rule[0]):
			return rule[1]
	return "star"


# se esce una versione nuova si apre quella, non quella che si stava leggendo
func set_releases(list: Array, installed_version: String = "") -> void:
	if not _releases.is_empty() and not list.is_empty() and str(list[0].get("tag", "")) != str(_releases[0].get("tag", "")):
		_releases = []
		_selected = 0
	super.set_releases(list, installed_version)


func open_release(tag: String) -> void:
	for i in _releases.size():
		if str(_releases[i].get("tag", "")) == tag:
			_selected = i
	_render()
	if _scroll != null:
		_scroll.scroll_vertical = 0

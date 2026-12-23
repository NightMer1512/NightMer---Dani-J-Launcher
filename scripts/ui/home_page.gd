extends Control
# Pagina Home (grafica "Neon"): logo, GIOCA e Trailer, notizie a destra,
# in basso informazioni sul gioco, "Seguici" e marchio. Lo sfondo è in launcher_main.gd.

signal action_pressed()
signal check_pressed()
signal open_release_pressed()
signal open_folder_pressed()
signal library_pressed()

const P := preload("res://scripts/ui/ui_palette.gd")
const B := preload("res://scripts/ui/ui_builder.gd")
const M := preload("res://scripts/animations/ui_motion.gd")
const IconSet := preload("res://scripts/ui/icon_set.gd")

const GITHUB_URL := "https://github.com/NightMer1512/only-upProject"

const DESIGN := Vector2(1200, 814)

var _canvas: Control
var _action: Button
var _action_label: Label
var _action_icon: Control
var _action_icon_holder: CenterContainer
var _state_label: Label
var _state_dot: PanelContainer
var _version_label: Label
var _playtime_label: Label
var _progress_label: Label
var _status_row: Control
var _notice: Label
var _news_title: Label
var _news_body: Label
var _news_date: Label
var _second: Control
var _second_title: Label
var _second_body: Label
var _second_date: Label
var _reveal_items: Array[Control] = []


func _ready() -> void:
	name = "HomePage"
	_canvas = Control.new()
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_canvas)
	_build_title()
	_build_news()
	_build_bottom()
	resized.connect(_fit)
	_fit()
	play_intro()


# con finestre piccole (o scala interfaccia alta) tutta la Home si rimpicciolisce in proporzione
func _fit() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	var k := minf(1.0, minf(size.x / DESIGN.x, size.y / DESIGN.y))
	_canvas.scale = Vector2(k, k)
	_canvas.size = size / k


func _place(node: Control, x: float, y: float, w: float, h: float) -> void:
	_canvas.add_child(node)
	node.position = Vector2(x, y)
	node.size = Vector2(w, h)


func _pin(node: Control, ax: float, ay: float, l: float, t: float, r: float, b: float) -> void:
	_canvas.add_child(node)
	node.anchor_left = ax
	node.anchor_right = ax
	node.anchor_top = ay
	node.anchor_bottom = ay
	node.offset_left = l
	node.offset_top = t
	node.offset_right = r
	node.offset_bottom = b


func _card(radius: int = 14, alpha: float = 0.88) -> PanelContainer:
	var c := PanelContainer.new()
	var s := B.box(Color(0.055, 0.035, 0.125, alpha), radius, Color(P.ACC_LIGHT, 0.34), 1)
	s.shadow_color = Color(0, 0, 0, 0.35)
	s.shadow_size = 14
	c.add_theme_stylebox_override("panel", s)
	return c


func _heading(text: String, sz: int = 18, kind: String = "news") -> HBoxContainer:
	var row := B.hbox(10)
	var chip := PanelContainer.new()
	chip.add_theme_stylebox_override("panel", B.box(Color(P.ACC, 0.28), 8))
	chip.custom_minimum_size = Vector2(30, 30)
	var center := CenterContainer.new()
	chip.add_child(center)
	center.add_child(B.icon(kind, 17, P.ACC_SOFT, 2.0))
	row.add_child(chip)
	var l := B.fl(P.F_TITLE, text, sz, P.TEXT, true)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(l)
	return row


func _icon_box(kind: String, sz: float, color: Color) -> CenterContainer:
	var c := CenterContainer.new()
	c.custom_minimum_size = Vector2(sz, sz)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(B.icon(kind, sz, color, 2.2))
	return c


# pulsante inclinato come nel mockup
func _slanted(b: Button, bg: Color, border: Color, glow: float) -> void:
	for st in ["normal", "hover", "pressed", "disabled"]:
		var c := bg
		if st == "hover":
			c = bg.lightened(0.12)
		elif st == "pressed":
			c = bg.darkened(0.2)
		elif st == "disabled":
			c = P.PANEL_3
		var s := B.box(c, 12, border, 2)
		s.skew = Vector2(0.18, 0)
		s.shadow_color = Color(P.ACC_LIGHT, glow if st != "disabled" else 0.0)
		s.shadow_size = 20 if glow > 0.0 else 0
		b.add_theme_stylebox_override(st, s)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func _content_row(b: Button) -> HBoxContainer:
	var row := B.hbox(14)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return row


# ---------------------------------------------------------------- logo e pulsanti

func _build_title() -> void:
	var logo := B.texture("res://assets/images/logo_neon.png", false)
	logo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_place(logo, 0, 40, 500, 315)

	var bar := Panel.new()
	var bs := B.box(P.ACC, 3)
	bs.skew = Vector2(0.2, 0)
	bar.add_theme_stylebox_override("panel", bs)
	_place(bar, 24, 362, 7, 52)
	var desc := B.label("Un videogioco 3D parkour ispirato a Only Up,\nsviluppato con Godot.", 17, P.TEXT_2)
	_place(desc, 48, 361, 450, 56)

	_action = Button.new()
	_slanted(_action, P.ACC, Color(0.82, 0.66, 1.0, 0.9), 0.6)
	_action.pressed.connect(func(): action_pressed.emit())
	M.press_feedback(_action)
	_place(_action, 30, 442, 270, 70)
	var row := _content_row(_action)
	_action_icon_holder = _icon_box("download", 28, Color.WHITE)
	_action_icon = _action_icon_holder.get_child(0)
	row.add_child(_action_icon_holder)
	_action_label = B.label("INSTALLA", 26, Color.WHITE)
	_action_label.add_theme_font_override("font", B.font(P.F_BTN))
	row.add_child(_action_label)

	# stato dell'installazione e tempo di gioco
	var status := B.hbox(8)
	_status_row = status
	_place(status, 34, 532, 700, 24)
	_state_dot = B.dot(P.MUTED, 8)
	status.add_child(_state_dot)
	_state_label = B.label("Controllo...", 12, P.TEXT, true)
	status.add_child(_state_label)
	_version_label = B.label("", 12, P.TEXT_2)
	status.add_child(_version_label)
	status.add_child(B.spacer(12, 0))
	status.add_child(B.label("Tempo di gioco", 12, P.MUTED))
	_playtime_label = B.label("0 s", 12, P.TEXT, true)
	status.add_child(_playtime_label)
	_progress_label = B.label("", 12, P.ACC_SOFT, true)
	_place(_progress_label, 34, 558, 700, 22)
	_notice = B.label("", 12, P.WARNING, true)
	_place(_notice, 324, 466, 300, 22)
	_reveal_items.append_array([logo, desc])

# ---------------------------------------------------------------- notizie

func _thumb(path: String, w: float, h: float) -> Control:
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(w, h)
	var t := B.texture(path)
	t.size = Vector2(w, h)
	holder.add_child(t)
	B.round_tex(t, 10.0)
	return holder


func _date_row() -> Label:
	var l := B.label("", 11, P.MUTED)
	return l


func _date_line(label: Label) -> Control:
	var row := B.hbox(7)
	row.add_child(_icon_box("calendar", 14, P.ACC_SOFT))
	row.add_child(label)
	return row


func _build_news() -> void:
	var card := _card(14, 0.9)
	_pin(card, 1.0, 0.0, -376, 72, -20, 72)
	card.grow_vertical = Control.GROW_DIRECTION_END
	var m := B.margin(20, 18, 20, 18)
	card.add_child(m)
	var v := B.vbox(10)
	m.add_child(v)

	var head := _heading("Ultime Notizie")
	var fill := Control.new()
	fill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(fill)
	var all := Button.new()
	all.text = "Vedi tutte"
	all.icon = IconSet.texture("arrow", 16.0)
	all.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	all.add_theme_constant_override("icon_max_width", 14)
	B.style_text(all, 12)
	all.pressed.connect(func(): open_release_pressed.emit())
	head.add_child(all)
	v.add_child(head)

	v.add_child(_thumb("res://assets/images/hero.jpg", 314, 150))
	_news_title = B.wrap(B.fl(P.F_TITLE, "Jump in the Night", 15, P.TEXT, true), 288)
	var title_row := B.hbox(8)
	v.add_child(title_row)
	title_row.add_child(_icon_box("star", 18, P.STAR))
	_news_title.custom_minimum_size.x = 288
	title_row.add_child(_news_title)
	_news_body = B.wrap(B.label("Le novità compaiono qui appena il launcher si collega a GitHub.", 13, P.TEXT_2), 314)
	_news_body.max_lines_visible = 5
	_news_body.custom_minimum_size = Vector2(314, 104)
	_news_body.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(_news_body)
	_news_date = _date_row()
	v.add_child(_date_line(_news_date))

	# seconda notizia: compare solo se esiste una seconda release
	var second := B.vbox(10)
	_second = second
	second.visible = false
	v.add_child(second)
	second.add_child(B.hline(P.LINE))
	var row := B.hbox(14)
	second.add_child(row)
	row.add_child(_thumb("res://assets/images/poster.jpg", 104, 90))
	var t := B.vbox(4)
	row.add_child(t)
	_second_title = B.wrap(B.label("", 13, P.TEXT, true), 190)
	_second_title.max_lines_visible = 1
	_second_title.custom_minimum_size = Vector2(190, 20)
	_second_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	t.add_child(_second_title)
	_second_body = B.wrap(B.label("", 12, P.TEXT_2), 190)
	_second_body.max_lines_visible = 2
	_second_body.custom_minimum_size = Vector2(190, 36)
	_second_body.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	t.add_child(_second_body)
	_second_date = _date_row()
	t.add_child(_date_line(_second_date))
	_reveal_items.append(card)


# ---------------------------------------------------------------- fascia in basso

func _build_bottom() -> void:
	var info := _card()
	_canvas.add_child(info)
	info.anchor_right = 1.0
	info.anchor_top = 1.0
	info.anchor_bottom = 1.0
	info.offset_left = 20
	info.offset_right = -564
	info.offset_top = -212
	info.offset_bottom = -22
	var m := B.margin(24, 18, 20, 16)
	info.add_child(m)
	var v := B.vbox(10)
	m.add_child(v)
	v.add_child(_heading("Informazioni sul Gioco", 18, "info"))
	v.add_child(B.wrap(B.label("Scala la mappa, supera gli ostacoli e raggiungi la vetta. Un'esperienza parkour unica, senza checkpoint, con una difficoltà crescente e un gameplay adrenalinico.", 13, P.TEXT_2), 500))
	var feats := B.hbox(22)
	v.add_child(feats)
	var first := true
	for f in [["runner", "Parkour\n3D"], ["bars", "Mappa\nVerticale"], ["star", "Sfida\nEstrema"]]:
		if not first:
			var sep := ColorRect.new()
			sep.color = Color(P.ACC_LIGHT, 0.3)
			sep.custom_minimum_size = Vector2(1, 38)
			feats.add_child(sep)
		first = false
		var r := B.hbox(12)
		feats.add_child(r)
		r.add_child(_icon_box(f[0], 30, P.ACC_SOFT))
		r.add_child(B.label(f[1], 13, P.TEXT_2))

	var follow := _card()
	_pin(follow, 1.0, 1.0, -544, -212, -340, -22)
	var fm := B.margin(20, 18, 20, 18)
	follow.add_child(fm)
	var fv := B.vbox(34)
	fm.add_child(fv)
	fv.add_child(_heading("Seguici", 18, "heart"))
	var gh := Button.new()
	gh.custom_minimum_size = Vector2(0, 58)
	B.style_secondary(gh, 14, 12)
	gh.pressed.connect(func(): OS.shell_open(GITHUB_URL))
	fv.add_child(gh)
	var gr := _content_row(gh)
	gr.add_child(_icon_box("github", 30, Color.WHITE))
	var gl := B.label("GitHub", 15, P.TEXT, true)
	gl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gr.add_child(gl)

	var brand := _card()
	_pin(brand, 1.0, 1.0, -320, -212, -20, -22)
	var bm := B.margin(20, 18, 20, 18)
	brand.add_child(bm)
	var bv := B.vbox(4)
	bv.alignment = BoxContainer.ALIGNMENT_CENTER
	bm.add_child(bv)
	var mark := B.texture("res://assets/images/launcher_mark.png", false)
	mark.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mark.custom_minimum_size = Vector2(0, 84)
	bv.add_child(mark)
	var name_l := B.fl(P.F_LOGO, "NightMer - Dani J", 17, P.TEXT, true)
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bv.add_child(name_l)
	var studio := B.fl(P.F_LOGO, "Game Studio", 13, P.ACC_LIGHT, true)
	studio.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bv.add_child(studio)
	var line := ColorRect.new()
	line.color = P.ACC_LIGHT
	line.custom_minimum_size = Vector2(90, 3)
	line.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	bv.add_child(line)
	_reveal_items.append_array([info, follow, brand])


# ---------------------------------------------------------------- animazioni

func play_intro() -> void:
	if not M.enabled:
		return
	for i in _reveal_items.size():
		var n := _reveal_items[i]
		n.modulate.a = 0.0
		var tw := n.create_tween()
		tw.tween_interval(0.06 * i)
		tw.tween_property(n, "modulate:a", 1.0, 0.35)


# ---------------------------------------------------------------- aggiornamenti dall'esterno

func set_action(text: String, icon_kind: String, enabled: bool) -> void:
	if _action_label == null:
		return
	_action_label.text = "GIOCA" if text.to_upper() == "PLAY" else text.to_upper()
	_action_label.add_theme_font_size_override("font_size", 26 if text.length() <= 9 else 19)
	_action.disabled = not enabled
	_action_icon.queue_free()
	_action_icon = B.icon(icon_kind, 28, Color.WHITE, 2.4)
	_action_icon_holder.add_child(_action_icon)
	_action_icon_holder.visible = icon_kind != ""


func set_state(text: String, color: Color, version_text: String) -> void:
	if _state_label == null:
		return
	_state_label.text = text
	_state_dot.add_theme_stylebox_override("panel", B.box(color, 4))
	_state_label.add_theme_color_override("font_color", color)
	_version_label.text = version_text


func set_update(_title: String, _body: String, pill: String, _color: Color) -> void:
	if _notice != null:
		_notice.text = "Sei offline" if pill == "Offline" else ""


func set_news(title: String, body: String) -> void:
	if _news_title == null:
		return
	_news_title.text = title
	_news_body.text = _plain(body)


func set_news_date(text: String) -> void:
	if _news_date != null and text != "":
		_news_date.text = text


func set_second_news(title: String, body: String, date: String) -> void:
	_second.visible = title != ""
	_second_title.text = title
	_second_body.text = _plain(body)
	_second_date.text = date


# testo su una riga, senza i segni del Markdown
func _plain(body: String) -> String:
	var out := PackedStringArray()
	for line in body.split("\n"):
		var t := line.strip_edges().lstrip("#>-* ").replace("**", "").replace("`", "")
		if t != "":
			out.append(t)
	return " ".join(out).left(200)


func set_playtime(total_seconds: int) -> void:
	if _playtime_label != null:
		_playtime_label.text = B.fmt_playtime(total_seconds)


func set_download(status: String, size_text: String, percent: float) -> void:
	if _progress_label == null:
		return
	if status in ["Nessun download in corso", "Gioco aggiornato"]:
		_progress_label.text = ""
		return
	var parts := PackedStringArray([status])
	if percent > 0.0 and percent < 100.0:
		parts.append("%d%%" % int(round(percent)))
	if size_text != "":
		parts.append(size_text)
	_progress_label.text = "  ·  ".join(parts)


func set_paths(_path: String, _latest: String) -> void:
	pass

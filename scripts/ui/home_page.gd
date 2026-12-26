extends Control
# Pagina Home (grafica "Neon"): logo, GIOCA e Trailer, notizie a destra,
# in basso informazioni sul gioco, "Seguici" e marchio. Lo sfondo è in launcher_main.gd.

signal action_pressed()
signal check_pressed()
signal open_release_pressed()
signal open_folder_pressed()
signal library_pressed()
signal game_pressed()
signal launcher_news_pressed()
signal guide_pressed()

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
var _target: Control
var _holder: Control
var _reveal_items: Array[Control] = []


func _ready() -> void:
	name = "HomePage"
	_canvas = Control.new()
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_holder = Control.new()
	_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_holder)
	_holder.add_child(_canvas)
	_build_hero()
	_build_bottom()
	_build_games()
	resized.connect(_fit)
	_fit()
	play_intro()


# con finestre piccole (o scala interfaccia alta) tutta la Home si rimpicciolisce in proporzione
func _fit() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	var k := minf(1.0, minf(size.x / DESIGN.x, size.y / DESIGN.y))
	_canvas.scale = Vector2(k, k)
	_canvas.size = Vector2(size.x / k, maxf(DESIGN.y, size.y / k))
	_holder.custom_minimum_size.y = (_canvas.size.y + 340.0) * k


func _place(node: Control, x: float, y: float, w: float, h: float) -> void:
	(_target if _target != null else _canvas).add_child(node)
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
		var s := B.box(c, 16, border, 2)
		s.shadow_color = Color(P.ACC_LIGHT, glow if st != "disabled" else 0.0)
		s.shadow_size = 20 if glow > 0.0 else 0
		b.add_theme_stylebox_override(st, s)
	B.skin(b, bg == P.ACC)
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
	_place(logo, 30, 40, 430, 300)
	if M.enabled:
		var fl := logo.create_tween().set_loops()
		fl.tween_property(logo, "position:y", 32.0, 2.2).set_trans(Tween.TRANS_SINE)
		fl.tween_property(logo, "position:y", 40.0, 2.2).set_trans(Tween.TRANS_SINE)

	var bar := Panel.new()
	var bs := B.box(P.ACC, 3)
	bs.skew = Vector2(0.2, 0)
	bar.add_theme_stylebox_override("panel", bs)
	_place(bar, 40, 356, 7, 52)
	var desc := B.label("Un videogioco 3D parkour ispirato a Only Up,\nsviluppato con Godot.", 17, P.TEXT_2)
	_place(desc, 62, 354, 450, 56)

	_action = Button.new()
	_slanted(_action, P.ACC, Color(0.82, 0.66, 1.0, 0.9), 0.6)
	_action.pressed.connect(func(): action_pressed.emit())
	M.press_feedback(_action)
	_place(_action, 36, 442, 265, 62)
	if M.enabled:
		var pulse := _action.create_tween().set_loops()
		pulse.tween_property(_action, "self_modulate", Color(1.25, 1.15, 1.35), 0.9)
		pulse.tween_property(_action, "self_modulate", Color.WHITE, 0.9)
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
	_place(status, 40, 514, 700, 24)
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
	_place(_progress_label, 40, 530, 700, 22)
	_notice = B.label("", 12, P.WARNING, true)
	_place(_notice, 34, 420, 400, 22)
	_reveal_items.append_array([logo, desc])

# ---------------------------------------------------------------- slider (come nell'HTML)

const SECONDS := 6.0
const NOTES_WAIT := "Le novità del launcher compaiono qui appena si collega a GitHub."

var _slides: Array[Control] = []
var _cards: Array[Button] = []
var _bars: Array[ColorRect] = []
var _current := 0
var _elapsed := 0.0
var _news_button: Button
var _news_picture: TextureRect
var _launcher_tag: Label
var _launcher_body: Label


func _slide() -> Control:
	var c := Control.new()
	c.clip_contents = true
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.add_child(c)
	c.anchor_right = 1.0
	c.anchor_bottom = 1.0
	c.offset_left = 9
	c.offset_top = 8
	c.offset_right = -319
	c.offset_bottom = -258
	_slides.append(c)
	var frame := Panel.new()
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_theme_stylebox_override("panel", B.box(Color(0, 0, 0, 0), 18, Color(P.ACC_LIGHT, 0.45), 1))
	frame.z_index = 1
	c.add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return c


func _backdrop(parent: Control, path: String) -> void:
	var t := B.texture(path)
	parent.add_child(t)
	t.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	B.round_tex(t, 18.0)


func _shade(parent: Control) -> void:
	var g := B.gradient(Color(P.BG, 0.92), Color(P.BG, 0.05), Vector2(0.0, 0.5), Vector2(1.0, 0.5))
	parent.add_child(g)
	g.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _button(parent: Control, text: String, x: float, y: float, w: float, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	_slanted(b, P.ACC, Color(0.82, 0.66, 1.0, 0.9), 0.4)
	b.add_theme_font_override("font", B.font(P.F_BTN))
	b.add_theme_font_size_override("font_size", 18)
	b.pressed.connect(action)
	parent.add_child(b)
	b.set_meta("min_w", w)
	b.custom_minimum_size = Vector2(w, 62)
	b.position = Vector2(x, y)
	b.size = Vector2(w, 62)
	M.press_feedback(b)
	return b


# scheda di testo: etichetta, titolo, descrizione e pulsante. Restituisce [titolo, testo]
func _text_slide(c: Control, tag: String, title: String, body: String, button: String, action: Callable) -> Array:
	_shade(c)
	var pill := PanelContainer.new()
	pill.add_theme_stylebox_override("panel", B.box(Color(P.ACC, 0.25), 10, Color(P.ACC_LIGHT, 0.7), 1))
	c.add_child(pill)
	pill.position = Vector2(40, 110)
	pill.size = Vector2(215, 34)
	var tag_label := B.label(tag, 13, P.ACC_SOFT, true)
	tag_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pill.add_child(tag_label)
	var bar := Panel.new()
	var bar_style := B.box(P.ACC, 3)
	bar_style.skew = Vector2(0.12, 0)
	bar.add_theme_stylebox_override("panel", bar_style)
	c.add_child(bar)
	bar.position = Vector2(40, 286)
	bar.size = Vector2(7, 100)
	var labels := [B.fl(P.F_TITLE, title, 40, P.TEXT, true), B.wrap(B.label(body, 17, P.TEXT_2), 460)]
	var xs := [40, 62]
	var ys := [180, 286]
	for i in 2:
		c.add_child(labels[i])
		labels[i].position = Vector2(xs[i], ys[i])
	labels[1].size = Vector2(460, 112)
	labels[1].max_lines_visible = 4
	_button(c, button, 40, 424, 265, action).add_theme_font_size_override("font_size", 22)
	return [labels[0], labels[1]]


func _build_hero() -> void:
	var first := _slide()
	_backdrop(first, "res://assets/images/hero.jpg")
	_shade(first)
	_target = first
	_build_title()
	_target = null
	_news_button = _button(first, "NOVITÀ", 320, 442, 245, func(): open_release_pressed.emit())
	B.skin(_news_button, false)
	var actions := B.hbox(16)
	first.add_child(actions)
	actions.position = Vector2(36, 442)
	for button in [_action, _news_button]:
		button.get_parent().remove_child(button)
		button.custom_minimum_size = Vector2(button.custom_minimum_size.x, 62)
		actions.add_child(button)
	_fit_action()

	var news := _slide()
	_backdrop(news, "res://assets/images/hero.jpg")
	_news_picture = news.get_child(news.get_child_count() - 1)
	var labels := _text_slide(news, "VERSIONE RECENTE", "Novità del gioco", "Le novità compaiono qui appena il launcher si collega a GitHub.", "→  Leggi le novità", func(): open_release_pressed.emit())
	_news_title = labels[0]
	_news_body = labels[1]
	_news_date = B.label("", 13, P.MUTED)
	news.add_child(_news_date)
	_news_date.position = Vector2(40, 248)

	var guide := _slide()
	_backdrop(guide, "res://assets/images/hero.jpg")
	_text_slide(guide, "GUIDA", "Come si gioca", "Scala la mappa e supera gli ostacoli.\nRaggiungi la vetta: non ci sono\ncheckpoint e la difficoltà cresce.", "→  Apri la guida", func(): guide_pressed.emit())

	var launcher := _slide()
	if ResourceLoader.exists("res://assets/video/updates_bg.ogv"):
		var video := VideoStreamPlayer.new()
		video.mouse_filter = Control.MOUSE_FILTER_IGNORE
		video.expand = true
		video.loop = true
		video.stream = load("res://assets/video/updates_bg.ogv")
		launcher.add_child(video)
		video.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		B.round_tex(video, 18.0)
		video.play()
	var launcher_labels := _text_slide(launcher, "LAUNCHER", "Novità del Launcher", NOTES_WAIT, "→  Scopri", func(): launcher_news_pressed.emit())
	_launcher_body = launcher_labels[1]
	_launcher_tag = B.label("", 13, P.MUTED)
	launcher.add_child(_launcher_tag)
	_launcher_tag.position = Vector2(40, 248)

	var column := B.vbox(10)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	_canvas.add_child(column)
	column.anchor_left = 1.0
	column.anchor_right = 1.0
	column.anchor_bottom = 1.0
	column.offset_left = -304
	column.offset_right = -84
	column.offset_top = 8
	column.offset_bottom = -256
	var items := [["Jump in the Night", "Gioca ora", "thumb_0.jpg"], ["Novità del gioco", "Versione recente", "thumb_1.jpg"], ["Come si gioca", "Scala fino in vetta", "thumb_2.jpg"], ["Novità launcher", "Launcher", "launcher_mark.png"]]
	for i in items.size():
		var card := Button.new()
		card.custom_minimum_size = Vector2(0, 88)
		card.focus_mode = Control.FOCUS_NONE
		card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		card.pressed.connect(go_to.bind(i))
		if M.enabled:
			card.mouse_entered.connect(func(): card.create_tween().tween_property(card, "modulate", Color(1.2, 1.2, 1.25), 0.15))
			card.mouse_exited.connect(func(): card.create_tween().tween_property(card, "modulate", Color.WHITE, 0.2))
		column.add_child(card)
		var thumb := _thumb("res://assets/images/" + str(items[i][2]), 58, 58)
		card.add_child(thumb)
		if i == 2:
			var badge := PanelContainer.new()
			badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
			badge.add_theme_stylebox_override("panel", B.box(P.ACC, 17))
			card.add_child(badge)
			badge.position = Vector2(184, 4)
			badge.size = Vector2(28, 28)
			badge.add_child(_icon_box("gamepad", 16, Color.WHITE))
		thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		thumb.anchor_top = 0.5
		thumb.anchor_bottom = 0.5
		thumb.offset_left = 10
		thumb.offset_top = -29
		thumb.offset_right = 68
		thumb.offset_bottom = 29
		var title := B.label(str(items[i][0]), 13, P.TEXT, true)
		card.add_child(title)
		title.position = Vector2(78, 22)
		var sub := B.label(str(items[i][1]), 11, P.MUTED)
		card.add_child(sub)
		sub.position = Vector2(78, 46)
		var bar := ColorRect.new()
		bar.color = P.ACC_LIGHT
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(bar)
		bar.position = Vector2(78, 70)
		bar.size = Vector2(0, 3)
		_cards.append(card)
		_bars.append(bar)
	_reveal_items.append(column)
	go_to(0)


func go_to(index: int) -> void:
	_current = index
	_elapsed = 0.0
	for i in _slides.size():
		var on := i == index
		_slides[i].visible = on
		_bars[i].size.x = 0.0
		var style := B.box(Color(P.ACC, 0.22) if on else Color(0.055, 0.035, 0.125, 0.9), 14, Color(P.ACC_LIGHT, 0.95 if on else 0.2), 3 if on else 1)
		for st in ["normal", "hover", "pressed"]:
			_cards[i].add_theme_stylebox_override(st, style)
	if M.enabled:
		_slides[index].modulate.a = 0.0
		_slides[index].create_tween().tween_property(_slides[index], "modulate:a", 1.0, 0.5)


# avanzamento automatico, solo mentre la Home è visibile e le animazioni sono attive
func _process(delta: float) -> void:
	if not is_visible_in_tree() or not M.enabled or _bars.is_empty():
		return
	_elapsed += delta
	_bars[_current].size.x = 100.0 * minf(_elapsed / SECONDS, 1.0)
	if _elapsed >= SECONDS:
		go_to((_current + 1) % _slides.size())


func _thumb(path: String, w: float, h: float) -> Control:
	var holder := Control.new()
	var t := B.texture(path)
	t.size = Vector2(w, h)
	holder.add_child(t)
	B.round_tex(t, 10.0)
	return holder


# ---------------------------------------------------------------- fascia in basso

func _build_bottom() -> void:
	var info := _card()
	_canvas.add_child(info)
	info.anchor_right = 1.0
	info.anchor_top = 1.0
	info.anchor_bottom = 1.0
	info.offset_left = 9
	info.offset_right = -604
	info.offset_top = -234
	info.offset_bottom = -53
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
	_pin(follow, 1.0, 1.0, -584, -234, -390, -53)
	var fm := B.margin(20, 18, 20, 18)
	follow.add_child(fm)
	var fv := B.vbox(34)
	fm.add_child(fv)
	fv.add_child(_heading("Seguici", 18, "heart"))
	var gh := Button.new()
	gh.custom_minimum_size = Vector2(0, 58)
	B.style_secondary(gh, 14, 12)
	B.skin(gh, false)
	gh.pressed.connect(func(): OS.shell_open(GITHUB_URL))
	fv.add_child(gh)
	var gr := _content_row(gh)
	gr.add_child(_icon_box("github", 30, Color.WHITE))
	var gl := B.label("GitHub", 15, P.TEXT, true)
	gl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gr.add_child(gl)

	var brand := _card()
	_pin(brand, 1.0, 1.0, -370, -234, -84, -53)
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
	_fit_action()


# il pulsante non ha un testo proprio: la larghezza si calcola da icona e scritta
func _fit_action() -> void:
	var row := _action_icon_holder.get_parent() as Control
	_action.custom_minimum_size.x = maxf(265.0, row.get_combined_minimum_size().x + 72.0)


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


func set_news_image(texture: Texture2D) -> void:
	_news_picture.texture = texture


func set_news_date(text: String) -> void:
	if _news_date != null and text != "":
		_news_date.text = text


func set_version_tag(tag: String) -> void:
	if tag == "" or _news_button == null:
		return
	_news_button.text = "★  Novità " + tag
	_cards[1].get_child(2).text = "Versione " + tag


# ultima release del launcher: riquadro a destra e slide "Novità del Launcher"
func set_launcher_release(tag: String, body: String, date: String) -> void:
	if tag == "" or _launcher_body == null:
		return
	_cards[3].get_child(2).text = "Launcher " + tag
	_launcher_tag.text = tag if date == "" else "%s  ·  %s" % [tag, date]
	var text := _plain(body)
	_launcher_body.text = text if text != "" else "È disponibile la versione %s del launcher." % tag


# "I nostri giochi", sotto la fascia in basso
func _build_games() -> void:
	var panel := PanelContainer.new()
	var s := B.box(Color(0.055, 0.035, 0.125, 0.9), 18, Color(P.ACC_LIGHT, 0.25), 1)
	s.set_content_margin_all(24)
	panel.add_theme_stylebox_override("panel", s)
	_canvas.add_child(panel)
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.anchor_right = 1.0
	panel.offset_left = 9
	panel.offset_right = -84
	panel.offset_bottom = 320
	var v := B.vbox(14)
	panel.add_child(v)
	v.add_child(B.label("★ I nostri giochi", 22, P.TEXT, true))
	var row := B.hbox(16)
	v.add_child(row)
	var game := Button.new()
	game.custom_minimum_size = Vector2(320, 230)
	B.style_secondary(game, 14, 14)
	B.skin(game, false)
	game.pressed.connect(func(): game_pressed.emit())
	row.add_child(game)
	var pic := _thumb("res://assets/images/hero.jpg", 300, 150)
	game.add_child(pic)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.position = Vector2(10, 10)
	var label := B.label("Jump in the Night\nParkour 3D", 17, P.TEXT, true)
	game.add_child(label)
	label.position = Vector2(14, 172)


# testo su una riga, senza i segni del Markdown
func _plain(body: String) -> String:
	var images := RegEx.new()
	images.compile("!\\[[^\\]]*\\]\\([^)]*\\)|<[^>]*>")
	var out := PackedStringArray()
	for line in images.sub(body, "", true).split("\n"):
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

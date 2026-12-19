extends Control
# Pagina Home: banner cinematografico con logo ufficiale, pulsante GIOCA,
# stato dell'installazione, sezione aggiornamenti e notizie della release.
#
# Segnali:
#   action_pressed()          pulsante principale (Gioca / Installa / Aggiorna / Riprendi)
#   check_pressed()           "Controlla aggiornamenti"
#   open_release_pressed()    "Vedi tutte" delle notizie
#   open_folder_pressed()     apre la cartella di installazione
#   library_pressed()         va alla Libreria

signal action_pressed()
signal check_pressed()
signal open_release_pressed()
signal open_folder_pressed()
signal library_pressed()

const P := preload("res://scripts/ui/ui_palette.gd")
const B := preload("res://scripts/ui/ui_builder.gd")
const M := preload("res://scripts/animations/ui_motion.gd")

const LOGO_IMAGE := "res://assets/images/logo.png"
const HERO_IMAGE := "res://assets/images/hero.jpg"
const COVER_IMAGE := "res://assets/images/poster.jpg"
const CARD_IMAGE := "res://assets/images/card_jitn.jpg"
const Updater := preload("res://scripts/core/launcher_updater.gd")
const LAUNCHER_VERSION := Updater.VERSION
const MONTHS_IT := ["Gennaio", "Febbraio", "Marzo", "Aprile", "Maggio", "Giugno", "Luglio", "Agosto", "Settembre", "Ottobre", "Novembre", "Dicembre"]

var _action: Button
var _action_label: Label
var _action_icon: Control
var _action_icon_holder: CenterContainer
var _action_glow: Panel
var _state_pill: PanelContainer
var _state_label: Label
var _state_dot: PanelContainer
var _version_label: Label
var _latest_label: Label
var _hero_tag_label: Label
var _hero_tag: Control
var _path_label: Label
var _hero: TextureRect
var _hero_layer: Control
var _logo: TextureRect
var _update_card: PanelContainer
var _update_title: Label
var _update_body: Label
var _update_pill: PanelContainer
var _update_pill_label: Label
var _news_title: Label
var _news_body: Label
var _news_date: Label
var _playtime_label: Label
var _download_card: PanelContainer
var _download_status: Label
var _download_bar: ProgressBar
var _download_pct: Label
var _download_size: Label
var _reveal_items: Array[Control] = []
var _hero_tween: Tween


func _ready() -> void:
	name = "HomePage"
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	_build()
	play_intro()


func _build() -> void:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.follow_focus = true
	add_child(scroll)

	var margin := B.margin(P.PAD, 22, P.PAD, 26)
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(margin)

	var col := B.vbox(P.GAP)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_child(col)

	col.add_child(_build_header())
	col.add_child(_build_hero())
	col.add_child(_build_bottom_row())


# ---------------------------------------------------------------- intestazione

func _build_header() -> Control:
	var row := B.hbox(14)
	var left := B.vbox(2)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(left)
	left.add_child(B.eyebrow("Launcher ufficiale"))
	var t := B.fl(P.F_TITLE, "Home", 26, P.TEXT, true)
	t.add_theme_constant_override("outline_size", 0)
	left.add_child(t)

	var tag := PanelContainer.new()
	tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var ts := B.box(Color(P.ACC, 0.12), 99, Color(P.ACC_LIGHT, 0.34), 1)
	ts.content_margin_left = 12
	ts.content_margin_right = 12
	ts.content_margin_top = 5
	ts.content_margin_bottom = 5
	tag.add_theme_stylebox_override("panel", ts)
	var tr := B.hbox(7)
	tag.add_child(tr)
	tr.add_child(B.dot(P.ACC_LIGHT, 7))
	tr.add_child(B.fl(P.F_NUM_MED, "v%s" % LAUNCHER_VERSION, 11, P.ACC_SOFT, true))
	row.add_child(tag)
	_reveal_items.append(row)
	return row


# ---------------------------------------------------------------- banner

func _build_hero() -> Control:
	# due colonne: a sinistra logo, descrizione e pulsanti; a destra l'immagine del gioco
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 26)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.custom_minimum_size = Vector2(0, 400)

	# ---- colonna sinistra
	var left := B.vbox(0)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_child(left)

	var top_spacer := Control.new()
	top_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(top_spacer)

	_logo = B.texture(LOGO_IMAGE, false)
	_logo.custom_minimum_size = Vector2(330, 194)
	_logo.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_logo.size_flags_vertical = Control.SIZE_SHRINK_END
	_logo.pivot_offset = Vector2(0, 97)
	left.add_child(_logo)
	left.add_child(B.spacer(0, 4))

	var desc := B.wrap(B.label("Un videogioco 3D parkour ispirato a Only Up, sviluppato con Godot.", 15, P.TEXT_2), 430)
	left.add_child(desc)
	left.add_child(B.spacer(0, 22))

	var actions := B.hbox(12)
	left.add_child(actions)
	_action = Button.new()
	_action.custom_minimum_size = Vector2(262, 58)
	B.style_primary(_action, 18, 14)
	_action.pressed.connect(func(): action_pressed.emit())
	M.press_feedback(_action)
	M.hover_scale(_action, 1.025)
	actions.add_child(_action)
	var act_row := B.hbox(10)
	act_row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	act_row.alignment = BoxContainer.ALIGNMENT_CENTER
	act_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_action.add_child(act_row)
	_action_icon_holder = CenterContainer.new()
	_action_icon_holder.custom_minimum_size = Vector2(22, 22)
	_action_icon_holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_action_icon_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	act_row.add_child(_action_icon_holder)
	_action_icon = B.icon("download", 20, Color.WHITE, 2.4)
	_action_icon_holder.add_child(_action_icon)
	_action_label = B.fl(P.F_BTN, "INSTALLA", 18, Color.WHITE, true)
	_action_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_action_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_action_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_action_label.add_theme_constant_override("outline_size", 0)
	act_row.add_child(_action_label)

	var lib := Button.new()
	lib.custom_minimum_size = Vector2(140, 58)
	B.style_secondary(lib, 14, 14)
	lib.pressed.connect(func(): library_pressed.emit())
	actions.add_child(lib)
	var lib_row := B.hbox(8)
	lib_row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lib_row.alignment = BoxContainer.ALIGNMENT_CENTER
	lib_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lib.add_child(lib_row)
	var lib_ic := CenterContainer.new()
	lib_ic.custom_minimum_size = Vector2(18, 18)
	lib_ic.add_child(B.icon("library", 17, P.TEXT_2, 2.0))
	lib_ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lib_row.add_child(lib_ic)
	var lib_l := B.label("Libreria", 14, P.TEXT, true)
	lib_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lib_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lib_row.add_child(lib_l)
	M.hover_scale(lib, 1.02)

	left.add_child(B.spacer(0, 18))

	# pill: genere, piattaforma, motore + stato installazione compatto
	var meta_row := B.hbox(10)
	left.add_child(meta_row)
	meta_row.add_child(B.pill("Parkour 3D", P.ACC_SOFT, Color(P.ACC, 0.26)))
	meta_row.add_child(B.pill("Windows", P.TEXT_2, Color(1, 1, 1, 0.08)))
	meta_row.add_child(B.pill("Godot 4", P.TEXT_2, Color(1, 1, 1, 0.08)))

	var status := PanelContainer.new()
	status.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	status.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var ss := B.box(Color(0.06, 0.045, 0.13, 0.84), 99, Color(P.ACC_LIGHT, 0.35), 1)
	ss.content_margin_left = 12
	ss.content_margin_right = 14
	ss.content_margin_top = 5
	ss.content_margin_bottom = 5
	status.add_theme_stylebox_override("panel", ss)
	meta_row.add_child(status)
	_state_pill = status
	var srow := B.hbox(8)
	status.add_child(srow)
	_state_dot = B.dot(P.MUTED, 8)
	srow.add_child(_state_dot)
	_state_label = B.label("Controllo...", 12, P.TEXT, true)
	srow.add_child(_state_label)
	_version_label = B.fl(P.F_NUM_SEMI, "v--", 11, P.MUTED)
	srow.add_child(_version_label)

	# tempo di gioco totale
	left.add_child(B.spacer(0, 12))
	var play_row := B.hbox(8)
	left.add_child(play_row)
	var play_ic := CenterContainer.new()
	play_ic.custom_minimum_size = Vector2(18, 18)
	play_ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	play_ic.add_child(B.icon("gamepad", 16, P.ACC_SOFT, 2.0))
	play_row.add_child(play_ic)
	var play_title := B.label("Tempo di gioco", 12, P.MUTED)
	play_title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	play_row.add_child(play_title)
	_playtime_label = B.fl(P.F_NUM_SEMI, "0 s", 13, P.TEXT, true)
	_playtime_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	play_row.add_child(_playtime_label)
	_reveal_items.append(play_row)

	var bottom_spacer := Control.new()
	bottom_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(bottom_spacer)

	# ---- colonna destra: immagine del gioco con cornice luminosa, leggermente inclinata
	var art := Panel.new()
	art.custom_minimum_size = Vector2(540, 380)
	art.size_flags_vertical = Control.SIZE_EXPAND_FILL
	art.clip_contents = false
	row.add_child(art)
	var frame_style := B.box(Color(0, 0, 0, 0), 18, Color(P.ACC_BRIGHT, 0.55), 2)
	frame_style.shadow_color = Color(P.ACC, 0.42)
	frame_style.shadow_size = 26
	art.add_theme_stylebox_override("panel", frame_style)

	var layer := B.rounded_frame(16.0)
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.offset_left = 2
	layer.offset_top = 2
	layer.offset_right = -2
	layer.offset_bottom = -2
	art.add_child(layer)
	_hero_layer = layer
	_hero = B.texture(HERO_IMAGE)
	layer.add_child(_hero)
	B.focus_cover(layer, _hero, 0.68, 0.5)
	var shade := B.gradient(Color(0.04, 0.03, 0.09, 0.35), Color(0.04, 0.03, 0.09, 0.0), Vector2(0.5, 1.0), Vector2(0.5, 0.45))
	layer.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var glow := B.glow(Color(0.52, 0.18, 0.96, 0.30), Vector2(0.5, 1.0), 0.5)
	layer.add_child(glow)
	glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# etichetta "ultima versione" sopra l'immagine
	var tag := PanelContainer.new()
	tag.add_theme_stylebox_override("panel", B.box(Color(0.05, 0.04, 0.11, 0.85), 99, Color(P.ACC_LIGHT, 0.45), 1))
	tag.position = Vector2(18, 16)
	art.add_child(tag)
	var tm := B.margin(12, 5, 12, 5)
	tag.add_child(tm)
	_hero_tag = tag
	tag.visible = false
	_hero_tag_label = B.label("", 11, P.ACC_SOFT, true)
	tm.add_child(_hero_tag_label)

	_reveal_items.append(_logo)
	_reveal_items.append(desc)
	_reveal_items.append(actions)
	_reveal_items.append(meta_row)
	_reveal_items.append(art)
	return row


# ---------------------------------------------------------------- riga inferiore: aggiornamenti + notizie + download

func _build_bottom_row() -> Control:
	var row := B.hbox(P.GAP)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	# --- colonna sinistra: aggiornamento disponibile + notizie
	var left := B.vbox(P.GAP)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(left)

	_update_card = PanelContainer.new()
	var us := B.panel_style(Color(0.09, 0.07, 0.18, 1), 16, Color(P.ACC_LIGHT, 0.32))
	_update_card.add_theme_stylebox_override("panel", us)
	left.add_child(_update_card)
	var um := B.margin(20, 16, 20, 16)
	_update_card.add_child(um)
	var urow := B.hbox(14)
	um.add_child(urow)
	var uic_holder := CenterContainer.new()
	uic_holder.custom_minimum_size = Vector2(44, 44)
	var uic_panel := PanelContainer.new()
	uic_panel.add_theme_stylebox_override("panel", B.box(Color(P.ACC, 0.18), 12, Color(P.ACC_LIGHT, 0.4), 1))
	uic_panel.custom_minimum_size = Vector2(44, 44)
	var uic_center := CenterContainer.new()
	uic_panel.add_child(uic_center)
	uic_center.add_child(B.icon("spark", 20, P.ACC_SOFT, 2.0))
	uic_holder.add_child(uic_panel)
	urow.add_child(uic_holder)
	var utxt := B.vbox(2)
	utxt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	urow.add_child(utxt)
	_update_title = B.fl(P.F_TITLE, "Aggiornamenti", 15, P.TEXT, true)
	utxt.add_child(_update_title)
	_update_body = B.label("Controllo delle release GitHub...", 12, P.MUTED)
	_update_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	utxt.add_child(_update_body)
	_update_pill = B.pill("Verifica", P.MUTED, Color(1, 1, 1, 0.06))
	urow.add_child(_update_pill)
	_update_pill_label = _update_pill.get_child(0) as Label
	var check := Button.new()
	check.custom_minimum_size = Vector2(0, 40)
	check.text = "Controlla aggiornamenti"
	B.style_secondary(check, 13, 10)
	check.pressed.connect(func(): check_pressed.emit())
	urow.add_child(check)
	_reveal_items.append(_update_card)

	# --- notizie
	var news := PanelContainer.new()
	var ns := B.panel_style(P.PANEL, 16, P.LINE)
	news.add_theme_stylebox_override("panel", ns)
	news.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(news)
	var nm := B.margin(20, 18, 20, 18)
	news.add_child(nm)
	var nv := B.vbox(12)
	nm.add_child(nv)
	var nhead := B.hbox(10)
	nv.add_child(nhead)
	var accent := ColorRect.new()
	accent.color = P.ACC
	accent.custom_minimum_size = Vector2(3, 18)
	accent.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nhead.add_child(accent)
	nhead.add_child(B.fl(P.F_TITLE, "Ultime notizie", 17, P.TEXT, true))
	var nfill := Control.new()
	nfill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nhead.add_child(nfill)
	var see_all := Button.new()
	see_all.text = "Vedi tutte"
	B.style_text(see_all, 12)
	see_all.pressed.connect(func(): open_release_pressed.emit())
	nhead.add_child(see_all)
	var arr := CenterContainer.new()
	arr.custom_minimum_size = Vector2(16, 16)
	arr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	arr.add_child(B.icon("arrow", 14, P.ACC_SOFT, 2.0))
	nhead.add_child(arr)

	nv.add_child(B.hline())

	var nrow := B.hbox(16)
	nv.add_child(nrow)
	var thumb_holder := Control.new()
	thumb_holder.custom_minimum_size = Vector2(196, 124)
	nrow.add_child(thumb_holder)
	var thumb := B.texture(CARD_IMAGE)
	thumb.size = Vector2(196, 124)
	thumb_holder.add_child(thumb)
	B.round_tex(thumb, 10.0)
	var ntext := B.vbox(6)
	ntext.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nrow.add_child(ntext)
	_news_title = B.fl(P.F_GAME, "Jump in the Night", 16, P.TEXT, true)
	ntext.add_child(_news_title)
	_news_body = B.wrap(B.label("Notizie dalla release ufficiale.", 12, P.TEXT_2), 360)
	_news_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ntext.add_child(_news_body)
	var date_row := B.hbox(8)
	ntext.add_child(date_row)
	var cal := CenterContainer.new()
	cal.custom_minimum_size = Vector2(14, 14)
	cal.add_child(B.icon("calendar", 13, P.MUTED, 1.8))
	date_row.add_child(cal)
	_news_date = B.fl(P.F_NUM_REG, "", 11, P.MUTED)
	date_row.add_child(_news_date)
	_reveal_items.append(news)

	# --- colonna destra: download
	_download_card = PanelContainer.new()
	var ds := B.panel_style(P.PANEL, 16, P.LINE)
	_download_card.add_theme_stylebox_override("panel", ds)
	_download_card.custom_minimum_size = Vector2(300, 0)
	_download_card.size_flags_horizontal = Control.SIZE_FILL
	row.add_child(_download_card)
	var dm := B.margin(20, 18, 20, 18)
	_download_card.add_child(dm)
	var dv := B.vbox(12)
	dv.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dm.add_child(dv)

	var dhead := B.hbox(10)
	dv.add_child(dhead)
	var dic := PanelContainer.new()
	dic.add_theme_stylebox_override("panel", B.box(Color(P.ACC, 0.16), 10))
	dic.custom_minimum_size = Vector2(34, 34)
	var dicc := CenterContainer.new()
	dic.add_child(dicc)
	dicc.add_child(B.icon("download", 17, P.ACC_SOFT, 2.0))
	dhead.add_child(dic)
	dhead.add_child(B.fl(P.F_TITLE, "Download", 17, P.TEXT, true))
	var dfill := Control.new()
	dfill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dhead.add_child(dfill)

	dv.add_child(B.hline())

	_download_status = B.label("Nessun download in corso", 13, P.TEXT_2, true)
	_download_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dv.add_child(_download_status)
	_download_size = B.fl(P.F_NUM_MED, "", 11, P.MUTED)
	dv.add_child(_download_size)

	_download_bar = B.progress_bar(8)
	_download_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dv.add_child(_download_bar)

	var pct_row := B.hbox(8)
	dv.add_child(pct_row)
	_download_pct = B.fl(P.F_NUM_BOLD, "0%", 22, P.TEXT, true)
	pct_row.add_child(_download_pct)
	var pf := Control.new()
	pf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pct_row.add_child(pf)
	var check2 := Button.new()
	check2.text = "Aggiorna"
	B.style_secondary(check2, 12, 9)
	check2.pressed.connect(func(): check_pressed.emit())
	pct_row.add_child(check2)

	dv.add_child(B.spacer(0, 2))
	var path_row := B.hbox(8)
	dv.add_child(path_row)
	var fic := CenterContainer.new()
	fic.custom_minimum_size = Vector2(14, 14)
	fic.add_child(B.icon("folder", 13, P.MUTED, 1.8))
	path_row.add_child(fic)
	_path_label = B.label("--", 11, P.MUTED)
	_path_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_path_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	path_row.add_child(_path_label)
	var open_btn := Button.new()
	open_btn.text = "Apri"
	B.style_text(open_btn, 11)
	open_btn.pressed.connect(func(): open_folder_pressed.emit())
	path_row.add_child(open_btn)

	var latest_row := B.hbox(6)
	dv.add_child(latest_row)
	latest_row.add_child(B.label("Ultima versione", 11, P.MUTED_DIM))
	var lf := Control.new()
	lf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	latest_row.add_child(lf)
	_latest_label = B.fl(P.F_NUM_SEMI, "--", 11, P.TEXT_2, true)
	latest_row.add_child(_latest_label)
	_reveal_items.append(_download_card)

	return row


# ---------------------------------------------------------------- animazioni

func play_intro() -> void:
	M.stagger_in(self, _reveal_items, 0.0, 0.07, 22.0, 0.4)
	if M.enabled and _hero != null:
		_hero.pivot_offset = _hero.size * 0.5
		var tw := create_tween()
		tw.tween_property(_hero, "scale", Vector2.ONE, 8.0).from(Vector2(1.06, 1.06)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if _logo != null and M.enabled:
		_logo.pivot_offset = Vector2(0, _logo.custom_minimum_size.y * 0.5)
		var tw2 := create_tween()
		tw2.tween_interval(0.12)
		tw2.tween_property(_logo, "position:y", _logo.position.y, 0.55).from(_logo.position.y + 14.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


# ---------------------------------------------------------------- aggiornamenti dall'esterno

func set_action(text: String, icon_kind: String, enabled: bool) -> void:
	if _action_label == null:
		return
	_action_label.text = text.to_upper()
	_action.disabled = not enabled
	_action_icon.queue_free()
	_action_icon = B.icon(icon_kind, 20, Color.WHITE, 2.4)
	_action_icon_holder.add_child(_action_icon)
	_action_icon_holder.visible = icon_kind != ""


func set_state(text: String, color: Color, version_text: String) -> void:
	if _state_label == null:
		return
	_state_label.text = text
	_state_dot.add_theme_stylebox_override("panel", B.box(color, 4))
	_state_label.add_theme_color_override("font_color", color)
	_version_label.text = version_text
	var ss := B.box(Color(0.06, 0.045, 0.13, 0.84), 12, Color(color.r, color.g, color.b, 0.35), 1)
	ss.content_margin_left = 14
	ss.content_margin_right = 16
	ss.content_margin_top = 8
	ss.content_margin_bottom = 8
	_state_pill.add_theme_stylebox_override("panel", ss)


func set_update(title: String, body: String, pill: String, pill_color: Color) -> void:
	if _update_title == null:
		return
	_update_title.text = title
	_update_body.text = body
	_update_pill_label.text = pill.to_upper()
	_update_pill_label.add_theme_color_override("font_color", pill_color)
	var psb := B.box(Color(pill_color.r, pill_color.g, pill_color.b, 0.12), 99, Color(pill_color.r, pill_color.g, pill_color.b, 0.35), 1)
	psb.content_margin_left = 10
	psb.content_margin_right = 10
	psb.content_margin_top = 3
	psb.content_margin_bottom = 3
	_update_pill.add_theme_stylebox_override("panel", psb)


func set_news(title: String, body: String) -> void:
	if _news_title == null:
		return
	_news_title.text = title
	_news_body.text = body


# data di pubblicazione della notizia più recente (quella della release, non quella di oggi)
func set_news_date(text: String) -> void:
	if _news_date != null and text != "":
		_news_date.text = text


func set_playtime(total_seconds: int) -> void:
	if _playtime_label != null:
		_playtime_label.text = B.fmt_playtime(total_seconds)


func set_download(status: String, size_text: String, percent: float) -> void:
	if _download_status == null:
		return
	_download_status.text = status
	_download_size.text = size_text
	_download_bar.value = clampf(percent, 0.0, 100.0)
	_download_pct.text = "%d%%" % int(round(percent))


func set_paths(path: String, latest: String) -> void:
	if _path_label != null:
		_path_label.text = path
		_path_label.tooltip_text = path
	if _latest_label != null:
		_latest_label.text = latest
	if _hero_tag_label != null:
		var known := latest.strip_edges() != "" and latest.strip_edges() != "--"
		_hero_tag_label.text = latest if latest.begins_with("v") or not known else "v" + latest
		_hero_tag.visible = known

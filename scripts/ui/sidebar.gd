extends Control
# Sidebar del launcher: marchio NJ, navigazione con indicatore animato,
# stato del download, versione e pulsante "Gioca" rapido.
#
# Segnali:
#   page_selected(index)   l'utente ha scelto una pagina (0 Home, 1 Libreria, 2 Download, 3 Impostazioni)
#   quick_play_pressed()   l'utente ha premuto il pulsante rapido in fondo

signal page_selected(index: int)
signal quick_play_pressed()

const P := preload("res://scripts/ui/ui_palette.gd")
const B := preload("res://scripts/ui/ui_builder.gd")
const M := preload("res://scripts/animations/ui_motion.gd")

const NAV_H := 50.0
const NAV_GAP := 6.0
const Updater := preload("res://scripts/core/launcher_updater.gd")
const LAUNCHER_VERSION := Updater.VERSION

const ITEMS := [
	{"id": 0, "label": "Home", "icon": "home"},
	{"id": 1, "label": "Libreria", "icon": "library"},
	{"id": 2, "label": "Download", "icon": "download"},
	{"id": 3, "label": "Aggiornamenti", "icon": "refresh"},
	{"id": 4, "label": "Impostazioni", "icon": "settings"},
]

var _buttons: Array[Button] = []
var _icons: Array[Control] = []
var _bars: Array[ColorRect] = []
var _indicator: Panel
var _nav: Control
var _nav_wrap: Control
var _nav_caption: Label
var _dl_badge: PanelContainer
var _dl_badge_label: Label
var _status_dot: PanelContainer
var _status_label: Label
var _quick: Button
var _quick_icon: Control
var _quick_label: Label
var _playtime_label: Label
var current := 0


func _ready() -> void:
	name = "Sidebar"
	custom_minimum_size = Vector2(P.SIDEBAR_W, 0)
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	_build()


func _build() -> void:
	var bg := Panel.new()
	var sb := B.box(Color(0.036, 0.026, 0.075, 0.97), 0)
	sb.border_width_right = 1
	sb.border_color = P.LINE
	bg.add_theme_stylebox_override("panel", sb)
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# alone rosso in alto dietro il marchio
	var glow := B.glow(Color(0.50, 0.17, 0.95, 0.32), Vector2(0.5, 0.35), 0.5)
	add_child(glow)
	glow.position = Vector2(-70, -60)
	glow.size = Vector2(400, 360)
	M.breathe(glow, 0.5, 1.0, 4.5)

	# striscia luminosa diagonale decorativa in basso
	var slash := ColorRect.new()
	slash.color = Color(0.68, 0.46, 1.0, 0.12)
	slash.size = Vector2(420, 3)
	slash.position = Vector2(-60, 742)
	slash.rotation_degrees = -32.0
	slash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(slash)

	var col := B.vbox(0)
	add_child(col)
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	col.add_theme_constant_override("separation", 0)

	# ---- marchio
	var brand := B.hbox(12)
	brand.alignment = BoxContainer.ALIGNMENT_CENTER
	var brand_margin := B.margin(12, 26, 12, 10)
	brand_margin.add_child(brand)
	col.add_child(brand_margin)

	var mark_holder := Control.new()
	mark_holder.custom_minimum_size = Vector2(68, 48)
	var mark_glow := B.glow(Color(0.62, 0.30, 1.0, 0.60), Vector2(0.5, 0.5), 0.5)
	mark_glow.position = Vector2(-12, -14)
	mark_glow.size = Vector2(92, 76)
	mark_holder.add_child(mark_glow)
	var mark := B.texture("res://assets/images/launcher_mark.png", false)
	mark.size = Vector2(68, 48)
	# filtro lineare con mipmap: il logo ridotto resta liscio, senza pixel o scalettature
	mark.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mark_holder.add_child(mark)
	mark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	brand.add_child(mark_holder)

	var texts := B.vbox(1)
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var t1 := B.fl(P.F_LOGO, "NightMer - Dani J", 14, P.TEXT, true)
	var t2 := B.fl(P.F_LOGO, "Game Studio", 12, P.ACC_LIGHT, true)
	texts.add_child(t1)
	texts.add_child(t2)
	brand.add_child(texts)

	var brand_line := B.margin(14, 14, 14, 12)
	brand_line.add_child(B.hline(P.LINE))
	col.add_child(brand_line)


	# ---- voci di navigazione (con indicatore animato dietro)
	var nav_wrap := Control.new()
	nav_wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	nav_wrap.custom_minimum_size = Vector2(0, 280)
	col.add_child(nav_wrap)
	_nav_wrap = nav_wrap
	_nav_caption = B.eyebrow("Menu")
	_nav_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_nav_caption.size = Vector2(P.SIDEBAR_W - 28, 18)
	nav_wrap.add_child(_nav_caption)

	_indicator = Panel.new()
	_indicator.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var isb := B.box(Color(P.ACC_LIGHT, 0.13), 12, Color(P.ACC_LIGHT, 0.55), 1)
	isb.shadow_color = Color(P.ACC, 0.45)
	isb.shadow_size = 16
	_indicator.add_theme_stylebox_override("panel", isb)
	nav_wrap.add_child(_indicator)
	_indicator.size = Vector2(P.SIDEBAR_W - 28, NAV_H)

	var nav := B.vbox(NAV_GAP)
	nav_wrap.add_child(nav)
	_nav = nav
	nav.size = Vector2(P.SIDEBAR_W - 28, 0)
	nav_wrap.resized.connect(_layout_nav)
	for item in ITEMS:
		var b := _nav_button(item["label"], item["icon"])
		nav.add_child(b)
		b.pressed.connect(func(): _on_nav(item["id"]))

	# ---- piede: stato download, versione, pulsante rapido
	var foot := B.margin(14, 10, 14, 16)
	col.add_child(foot)
	var fv := B.vbox(12)
	foot.add_child(fv)

	var dl_card := PanelContainer.new()
	dl_card.add_theme_stylebox_override("panel", B.box(Color(P.ACC, 0.10), 12, Color(P.ACC_LIGHT, 0.35), 1))
	dl_card.visible = false
	fv.add_child(dl_card)
	var dl_row := B.hbox(10)
	var dl_margin := B.margin(12, 10, 12, 10)
	dl_margin.add_child(dl_row)
	dl_card.add_child(dl_margin)
	var dl_ic := CenterContainer.new()
	dl_ic.custom_minimum_size = Vector2(20, 20)
	dl_ic.add_child(B.icon("download", 16, P.ACC_SOFT, 2.0))
	dl_row.add_child(dl_ic)
	_dl_badge_label = B.label("Download in corso", 12, P.TEXT, true)
	_dl_badge_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dl_badge_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dl_row.add_child(_dl_badge_label)
	_dl_badge = dl_card
	M.pulse(dl_ic)

	var status_row := B.hbox(8)
	fv.add_child(status_row)
	_status_dot = B.dot(P.MUTED, 8)
	status_row.add_child(_status_dot)
	_status_label = B.label("Controllo...", 12, P.MUTED)
	status_row.add_child(_status_label)

	fv.add_child(B.hline(P.LINE))

	var play := B.hbox(6)
	fv.add_child(play)
	play.add_child(B.label("Tempo di gioco", 11, P.MUTED_DIM))
	var play_fill := Control.new()
	play_fill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	play.add_child(play_fill)
	_playtime_label = B.fl(P.F_NUM_MED, "0 s", 11, P.TEXT_2, true)
	play.add_child(_playtime_label)

	var meta := B.hbox(6)
	fv.add_child(meta)
	meta.add_child(B.label("Versione launcher", 11, P.MUTED_DIM))
	var fill := Control.new()
	fill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	meta.add_child(fill)
	meta.add_child(B.fl(P.F_NUM_MED, LAUNCHER_VERSION, 11, P.TEXT_2, true))

	_quick = Button.new()
	B.style_secondary(_quick, 13, 10)
	_quick.custom_minimum_size = Vector2(0, 42)
	fv.add_child(_quick)
	_quick.pressed.connect(func(): quick_play_pressed.emit())
	_quick_label = B.fl(P.F_BTN, "Installa", 13, P.TEXT, true)
	_quick_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_quick_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_quick_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_quick.add_child(_quick_label)
	_quick_icon = B.icon("download", 15, P.ACC_SOFT, 2.0)
	_quick.add_child(_quick_icon)
	_quick_icon.position = Vector2(16, 13)
	M.hover_scale(_quick, 1.02)


func _nav_button(text: String, icon_kind: String) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, NAV_H)
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for st in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	# barra verticale di attivazione
	var bar := ColorRect.new()
	bar.color = Color(P.ACC_LIGHT, 0.0)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.position = Vector2(0, 12)
	bar.size = Vector2(3, 26)
	b.add_child(bar)
	_bars.append(bar)
	# icona + testo, centrati insieme nella voce
	var row := B.hbox(12)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(row)
	var ic := B.icon(icon_kind, 20, P.MUTED, 2.0)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(ic)
	_icons.append(ic)
	var l := B.fl(P.F_MENU, text, 15, P.MUTED, true)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(l)
	b.set_meta("text_label", l)
	b.set_meta("kind", icon_kind)
	# badge download (pallino) sull'icona
	if icon_kind == "download" or icon_kind == "refresh":
		var badge := B.dot(P.ACC_LIGHT, 7)
		badge.position = Vector2(14, -3)
		badge.visible = false
		ic.add_child(badge)
		b.set_meta("badge", badge)
	# micro-animazione: l'icona si illumina in hover
	b.mouse_entered.connect(func():
		if is_instance_valid(b) and int(b.get_meta("id", -1)) != current:
			_animate_item(b, true))
	b.mouse_exited.connect(func():
		if is_instance_valid(b) and int(b.get_meta("id", -1)) != current:
			_animate_item(b, false))
	_buttons.append(b)
	b.set_meta("id", _buttons.size() - 1)
	return b


# posiziona il blocco delle voci in alto, subito sotto il marchio
func _layout_nav() -> void:
	if _nav == null or _nav_wrap == null:
		return
	var y0 := 30.0
	_nav_caption.position = Vector2(14, y0 - 30.0)
	_nav.position = Vector2(14, y0)
	_indicator.position.x = 14.0
	_move_indicator(_buttons[current], false)


func _animate_item(b: Button, hover: bool) -> void:
	var idx := int(b.get_meta("id"))
	var ic: Control = _icons[idx]
	var l: Label = b.get_meta("text_label")
	var target := P.TEXT if hover else P.MUTED
	if not M.enabled:
		B.tint_icon(ic, target)
		l.add_theme_color_override("font_color", target)
		return
	var tw := ic.create_tween()
	tw.set_parallel(true)
	var g := B.glyph(ic)
	if g != null:
		tw.tween_property(g, "modulate", target, 0.16)
	var tw2 := l.create_tween()
	tw2.tween_property(l, "theme_override_colors/font_color", target, 0.16)


func _on_nav(index: int) -> void:
	page_selected.emit(index)


# aggiorna l'aspetto della sidebar (voce attiva, stato, pulsante rapido)
func set_active(index: int, animate: bool = true) -> void:
	current = index
	for i in _buttons.size():
		var b := _buttons[i]
		var on := i == index
		var ic: Control = _icons[i]
		var l: Label = b.get_meta("text_label")
		var bar: ColorRect = _bars[i]
		var color := P.TEXT if on else P.MUTED
		B.tint_icon(ic, color)
		l.add_theme_color_override("font_color", color)
		bar.color = Color(P.ACC_LIGHT, 1.0 if on else 0.0)
		if on:
			_move_indicator(b, animate)


func _move_indicator(b: Button, animate: bool) -> void:
	if _indicator == null or not is_instance_valid(b):
		return
	var idx := int(b.get_meta("id", 0))
	var target_y := (_nav.position.y if _nav != null else 0.0) + idx * (NAV_H + NAV_GAP)
	if not animate or not M.enabled:
		_indicator.position.y = target_y
		return
	var tw := create_tween()
	tw.tween_property(_indicator, "position:y", target_y, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func set_status(text: String, color: Color) -> void:
	if _status_label == null:
		return
	_status_label.text = text
	_status_dot.add_theme_stylebox_override("panel", B.box(color, 4))
	_status_label.add_theme_color_override("font_color", color if color != P.MUTED else P.MUTED)


func set_download_badge(visible_badge: bool, text: String = "Download in corso") -> void:
	if _dl_badge != null:
		_dl_badge.visible = visible_badge
	if _dl_badge_label != null:
		_dl_badge_label.text = text
	var badge = _buttons[2].get_meta("badge", null)
	if badge != null:
		badge.visible = visible_badge


func set_quick(text: String, icon_kind: String) -> void:
	if _quick_label == null:
		return
	_quick_label.text = text
	_quick_icon.queue_free()
	_quick_icon = B.icon(icon_kind, 15, P.ACC_SOFT, 2.0)
	_quick.add_child(_quick_icon)
	_quick_icon.position = Vector2(16, 13)
	_quick_label.position.x = 0


# tempo di gioco totale nel piede della sidebar
func set_playtime(total_seconds: int) -> void:
	if _playtime_label != null:
		_playtime_label.text = B.fmt_playtime(total_seconds)


# pallino sulla voce "Aggiornamenti" quando è disponibile una nuova versione del launcher
func set_update_badge(visible_badge: bool) -> void:
	var badge = _buttons[3].get_meta("badge", null)
	if badge != null:
		badge.visible = visible_badge

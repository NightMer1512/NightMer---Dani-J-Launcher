extends Control
# Pagina Libreria: scheda del gioco con copertina, stato, preferiti, filtro,
# dettagli (versioni, spazio, cartella) e azioni (Gioca, Apri cartella, Disinstalla).
#
# Segnali:
#   action_pressed()             Gioca / Installa / Aggiorna
#   open_folder_pressed()
#   uninstall_pressed()
#   verify_pressed()             Verifica e ripara: ricontrolla i file e ripristina quelli mancanti o danneggiati
#   favorite_changed(value)      il preferito è stato cambiato e salvato

signal back_pressed()
signal action_pressed()
signal open_folder_pressed()
signal uninstall_pressed()
signal verify_pressed()
signal favorite_changed(value: bool)

const P := preload("res://scripts/ui/ui_palette.gd")
const B := preload("res://scripts/ui/ui_builder.gd")
const M := preload("res://scripts/animations/ui_motion.gd")

const BANNER_IMAGE := "res://assets/images/library_banner.jpg"   # stesso scatto di Home e notizie
const ITALIC_FONT := "res://assets/fonts/poppins-latin-800-italic.woff"   # Poppins corsivo vero
const GAME_TITLE := "Jump in the Night"
const DEVELOPERS := "NightMer · Dani J"

var tab := 0
var favorite := false

var _tabs: Array[Button] = []
var _search: LineEdit
var _card: Control
var _card_art: Control
var _card_title: Label
var _status_dot: PanelContainer
var _status_label: Label
var _fav_button: Button
var _showing: Label
var _empty: Control
var _det_installed: Label
var _det_latest: Label
var _det_size: Label
var _det_path: Label
var _action: Button
var _action_label: Label
var _action_icon_holder: Control
var _uninstall: Button
var _open_folder: Button
var _verify: Button
var _fact_installed: Label
var _fact_latest: Label
var _fact_size: Label
var _playtime_label: Label
var _last_launch_label: Label
var _empty_hint: Label
var _reveal_items: Array[Control] = []


func _ready() -> void:
	name = "LibraryPage"
	_build()
	play_intro()


func _build() -> void:
	var margin := B.margin(22, 2, 20, 18)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(margin)
	var col := B.vbox(14)
	margin.add_child(col)

	# ---- intestazione
	var head := B.hbox(12)
	col.add_child(head)
	var titles := B.vbox(0)
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(titles)
	var eyebrow := B.hbox(10)
	titles.add_child(eyebrow)
	eyebrow.add_child(_accent(4, 16))
	var sub := B.label("La tua collezione", 14, P.TEXT)
	eyebrow.add_child(sub)
	var title := B.label("LIBRERIA", 42, P.TEXT)
	title.add_theme_font_override("font", B.font(ITALIC_FONT))
	title.add_theme_color_override("font_shadow_color", Color(P.ACC, 0.75))
	title.add_theme_constant_override("shadow_offset_x", 3)
	title.add_theme_constant_override("shadow_offset_y", 3)
	titles.add_child(title)
	# il titolo riporta alla griglia
	title.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	title.mouse_filter = Control.MOUSE_FILTER_STOP
	title.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	title.tooltip_text = "Torna alla libreria"
	title.mouse_entered.connect(func(): title.modulate = Color(P.ACC_SOFT, 1.0))
	title.mouse_exited.connect(func(): title.modulate = Color.WHITE)
	title.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			title.modulate = Color.WHITE
			back_pressed.emit())
	_reveal_items.append(head)

	# ---- barra dei filtri
	var bar := _panel(14)
	col.add_child(bar)
	var bm := B.margin(12, 9, 12, 9)
	bar.add_child(bm)
	var brow := B.hbox(8)
	bm.add_child(brow)
	var names := ["Tutti", "Preferiti", "Installati"]
	for i in names.size():
		var b := Button.new()
		b.text = names[i]
		B.button_icon(b, ["library", "star_outline", "done"][i])
		b.custom_minimum_size = Vector2(118, 40)
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.add_theme_font_size_override("font_size", 13)
		b.add_theme_font_override("font", B.bold())
		b.pressed.connect(_set_tab.bind(i))
		brow.add_child(b)
		_tabs.append(b)
	var fill := Control.new()
	fill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	brow.add_child(fill)
	_search = LineEdit.new()
	_search.placeholder_text = "Cerca titolo..."
	_search.clear_button_enabled = true
	B.style_line_edit(_search, 40)
	_search.custom_minimum_size = Vector2(280, 40)
	_search.text_changed.connect(func(_t): apply_filter())
	brow.add_child(_search)
	_reveal_items.append(bar)

	# ---- corpo: gioco a sinistra, dettagli e attività a destra
	var body := B.hbox(18)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(body)
	var left := B.vbox(8)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(left)
	_card = _build_game_card()
	left.add_child(_card)

	_empty = _panel(16)
	left.add_child(_empty)
	var em := B.margin(24, 28, 24, 28)
	_empty.add_child(em)
	var ev := B.vbox(8)
	em.add_child(ev)
	ev.add_child(B.label("Nessun gioco da mostrare", 16, P.TEXT, true))
	_empty_hint = B.wrap(B.label("", 13, P.MUTED), 380)
	ev.add_child(_empty_hint)
	_empty.visible = false
	_showing = B.label("", 11, P.MUTED)
	_showing.visible = false
	left.add_child(_showing)

	body.add_child(_build_details())
	_reveal_items.append(body)
	_set_tab(0, false)


func _solid_round(b: Button) -> void:
	for st in ["normal", "hover", "pressed"]:
		var c := Color(P.ACC, 0.55) if st == "hover" else Color(0.06, 0.04, 0.14, 0.92)
		b.add_theme_stylebox_override(st, B.box(c, 20, Color(P.ACC_LIGHT, 0.45), 1))


func _panel(radius: int) -> PanelContainer:
	var c := PanelContainer.new()
	c.add_theme_stylebox_override("panel", B.box(Color(0.055, 0.035, 0.125, 0.92), radius, Color(P.ACC_LIGHT, 0.30), 1))
	return c


func _accent(w: float, h: float) -> ColorRect:
	var r := ColorRect.new()
	r.color = P.ACC
	r.custom_minimum_size = Vector2(w, h)
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


func _content_row(b: Button, icon_kind: String, text: String, color: Color) -> Label:
	var row := B.hbox(10)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var ic := CenterContainer.new()
	ic.custom_minimum_size = Vector2(18, 18)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ic.add_child(B.icon(icon_kind, 18, color, 2.0))
	row.add_child(ic)
	var l := B.label(text, 13, color, true)
	l.name = "Label"
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(l)
	return l


func _secondary(parent: Control, icon_kind: String, text: String, width: float) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(width, 54)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	B.style_secondary(b, 13, 10)
	parent.add_child(b)
	_content_row(b, icon_kind, text, P.TEXT)
	return b


func _build_game_card() -> Control:
	var card := B.vbox(14)
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL

	# ---- copertina grande con logo
	var art := Control.new()
	art.custom_minimum_size = Vector2(0, 320)
	art.mouse_filter = Control.MOUSE_FILTER_STOP
	art.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	art.gui_input.connect(_on_art_input)
	card.add_child(art)
	_card_art = art
	var cover := B.texture(BANNER_IMAGE)
	art.add_child(cover)
	cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	B.round_tex(cover, 14.0)
	var shade := B.gradient(Color(P.BG, 0.75), Color(P.BG, 0.0), Vector2(0.0, 0.5), Vector2(0.6, 0.5))
	art.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var logo := B.texture("res://assets/images/logo_neon.png", false)
	logo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.add_child(logo)
	logo.position = Vector2(4, 14)
	logo.size = Vector2(430, 271)
	var ring := Panel.new()
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rs := B.box(Color(0, 0, 0, 0), 14, Color(P.ACC_LIGHT, 0.6), 1)
	ring.add_theme_stylebox_override("panel", rs)
	art.add_child(ring)
	ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_fav_button = B.round_button("star", 40, P.MUTED)
	_fav_button.tooltip_text = "Aggiungi ai preferiti"
	_fav_button.pressed.connect(_on_favorite)
	_solid_round(_fav_button)
	art.add_child(_fav_button)
	_fav_button.anchor_left = 1.0
	_fav_button.anchor_right = 1.0
	_fav_button.offset_left = -56
	_fav_button.offset_right = -16
	_fav_button.offset_top = 14
	_fav_button.offset_bottom = 54

	var badge := _panel(9)
	art.add_child(badge)
	badge.anchor_top = 1.0
	badge.anchor_bottom = 1.0
	badge.offset_left = 18
	badge.offset_top = -46
	badge.offset_bottom = -12
	var bm := B.margin(12, 6, 12, 6)
	badge.add_child(bm)
	var status_row := B.hbox(8)
	bm.add_child(status_row)
	_status_dot = B.dot(P.MUTED, 8)
	status_row.add_child(_status_dot)
	_status_label = B.label("Controllo...", 12, P.MUTED, true)
	status_row.add_child(_status_label)

	# ---- azioni
	var actions := B.hbox(14)
	card.add_child(actions)
	_action = Button.new()
	_action.custom_minimum_size = Vector2(276, 66)
	for st in ["normal", "hover", "pressed", "disabled"]:
		var c := P.ACC
		if st == "hover":
			c = P.ACC.lightened(0.12)
		elif st == "pressed":
			c = P.ACC.darkened(0.2)
		elif st == "disabled":
			c = P.PANEL_3
		var sb := B.box(c, 12, Color(0.82, 0.66, 1.0, 0.9), 2)
		sb.skew = Vector2(0.16, 0)
		sb.shadow_color = Color(P.ACC_LIGHT, 0.45 if st != "disabled" else 0.0)
		sb.shadow_size = 14
		_action.add_theme_stylebox_override(st, sb)
	_action.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_action.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_action.pressed.connect(func(): action_pressed.emit())
	M.press_feedback(_action)
	actions.add_child(_action)
	_action_label = _content_row(_action, "download", "INSTALLA", Color.WHITE)
	_action_label.add_theme_font_override("font", B.font(ITALIC_FONT))
	_action_label.add_theme_font_size_override("font_size", 24)
	_action_icon_holder = _action_label.get_parent().get_child(0)

	_open_folder = _secondary(actions, "folder", "Apri cartella", 156)
	_open_folder.pressed.connect(func(): open_folder_pressed.emit())
	_verify = _secondary(actions, "shield", "Verifica e ripara", 182)
	_verify.tooltip_text = "Ricontrolla i file del gioco (SHA-256) e riscarica solo quelli mancanti o danneggiati"
	_verify.pressed.connect(func(): verify_pressed.emit())
	_uninstall = _secondary(actions, "trash", "Disinstalla", 146)
	_uninstall.pressed.connect(func(): uninstall_pressed.emit())

	# ---- descrizione e sintesi
	var info := _panel(14)
	info.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.add_child(info)
	var m := B.margin(22, 18, 22, 16)
	info.add_child(m)
	var v := B.vbox(12)
	m.add_child(v)
	var h := B.hbox(12)
	v.add_child(h)
	h.add_child(_accent(5, 24))
	_card_title = B.fl(P.F_TITLE, GAME_TITLE, 18, P.TEXT, true)
	h.add_child(_card_title)
	v.add_child(B.wrap(B.label("Scala una mappa verticale piena di piattaforme e ostacoli. I salti diventano sempre più difficili e non ci sono checkpoint: se cadi, ricominci da capo. Un'esperienza parkour 3D in terza persona.", 13, P.TEXT_2), 600))
	var grow := Control.new()
	grow.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(grow)
	var facts := B.hbox(24)
	v.add_child(facts)
	_fact_installed = _fact(facts, "check", "Installata")
	facts.add_child(_divider())
	_fact_latest = _fact(facts, "download", "Ultima")
	facts.add_child(_divider())
	_fact_size = _fact(facts, "disk", "Spazio")
	return card


func _divider() -> ColorRect:
	var r := ColorRect.new()
	r.color = Color(P.ACC_LIGHT, 0.25)
	r.custom_minimum_size = Vector2(1, 36)
	return r


# icona + "etichetta / valore"
func _fact(parent: Control, icon_kind: String, heading: String) -> Label:
	var row := B.hbox(14)
	parent.add_child(row)
	var ic := CenterContainer.new()
	ic.custom_minimum_size = Vector2(24, 24)
	ic.add_child(B.icon(icon_kind, 22, P.TEXT, 2.0))
	row.add_child(ic)
	var v := B.vbox(0)
	row.add_child(v)
	v.add_child(B.label(heading, 11, P.MUTED))
	var value := B.fl(P.F_NUM_BOLD, "-", 15, P.TEXT, true)
	v.add_child(value)
	return value


func _side_card(parent: Control, heading: String) -> VBoxContainer:
	var panel := _panel(14)
	parent.add_child(panel)
	var m := B.margin(20, 16, 20, 14)
	panel.add_child(m)
	var v := B.vbox(8)
	m.add_child(v)
	var h := B.hbox(12)
	v.add_child(h)
	h.add_child(_accent(5, 24))
	h.add_child(B.fl(P.F_TITLE, heading, 17, P.TEXT, true))
	v.add_child(B.hline(P.LINE))
	return v


func _build_details() -> Control:
	var col := B.vbox(16)
	col.custom_minimum_size = Vector2(324, 0)

	var v := _side_card(col, "Dettagli del gioco")
	_detail(v, "users", "Sviluppatori", DEVELOPERS)
	_detail(v, "runner", "Genere", "Parkour 3D")
	_detail(v, "pc", "Piattaforma", "Windows")
	_detail(v, "tools", "Motore", "Godot 4")
	_det_installed = _detail(v, "done", "Versione installata", "-")
	_det_size = _detail(v, "disk", "Spazio su disco", "-")
	_det_path = B.label("-", 11, P.TEXT_2)
	_det_path.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	_det_path.custom_minimum_size = Vector2(280, 34)
	_det_path.max_lines_visible = 3
	_det_path.mouse_filter = Control.MOUSE_FILTER_PASS
	v.add_child(_det_path)
	# la versione più recente è mostrata nella sintesi in basso
	_det_latest = Label.new()
	_det_latest.visible = false
	v.add_child(_det_latest)

	var a := _side_card(col, "La tua attività")
	a.get_parent().get_parent().size_flags_vertical = Control.SIZE_EXPAND_FILL
	_playtime_label = _detail(a, "speed", "Tempo di gioco", "0 s")
	_last_launch_label = _detail(a, "calendar", "Ultimo avvio", "Mai")
	return col


func _detail(parent: Control, icon_kind: String, heading: String, value: String) -> Label:
	var row := B.hbox(8)
	parent.add_child(row)
	var ic := CenterContainer.new()
	ic.add_child(B.icon(icon_kind, 15, P.ACC_SOFT, 2.0))
	row.add_child(ic)
	var h := B.label(heading, 12, P.MUTED)
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(h)
	var l := B.label(value, 12, P.TEXT, true)
	row.add_child(l)
	parent.add_child(B.hline(Color(P.ACC_LIGHT, 0.12)))
	return l


# ---------------------------------------------------------------- filtri

func _set_tab(index: int, notify: bool = true) -> void:
	tab = index
	for i in _tabs.size():
		var b := _tabs[i]
		var on := i == index
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(P.ACC, 0.6) if on else Color(0, 0, 0, 0)
		sb.set_corner_radius_all(8)
		if on:
			sb.border_color = Color(P.ACC_LIGHT, 0.45)
			sb.set_border_width_all(1)
		sb.content_margin_left = 14
		sb.content_margin_right = 14
		for st in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(st, sb)
		var c := P.TEXT if on else P.MUTED
		b.add_theme_color_override("font_color", c)
		b.add_theme_color_override("font_hover_color", P.TEXT)
		b.add_theme_color_override("font_pressed_color", P.TEXT)
	if notify:
		apply_filter()


func set_search(text: String) -> void:
	if _search != null and _search.text != text:
		_search.text = text
		apply_filter()


# stato esterno usato dal filtro: installato / preferito
var installed := false


func apply_filter() -> void:
	if _card == null:
		return
	var q := ""
	if _search != null:
		q = _search.text.strip_edges().to_lower()
	var visible := q == "" or GAME_TITLE.to_lower().contains(q)
	var reason := "Nessun gioco corrisponde alla ricerca."
	if tab == 1 and not favorite:
		visible = false
		reason = "Non ci sono ancora preferiti. Tocca la stella sulla copertina per aggiungere Jump in the Night."
	elif tab == 2 and not installed:
		visible = false
		reason = "Nessun gioco installato. Installa Jump in the Night per ritrovarlo qui."
	_card.visible = visible
	_empty.visible = not visible
	if not visible:
		_empty_hint.text = reason
	_showing.text = "Mostrati %d di 1" % (1 if visible else 0)


func _on_art_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and event.double_click:
		action_pressed.emit()


func _on_favorite() -> void:
	favorite = not favorite
	refresh_favorite()
	favorite_changed.emit(favorite)
	apply_filter()


func refresh_favorite() -> void:
	if _fav_button == null:
		return
	_fav_button.tooltip_text = "Togli dai preferiti" if favorite else "Aggiungi ai preferiti"
	var color := P.STAR if favorite else P.MUTED
	var old := _fav_button.get_child(0)
	if old != null:
		old.queue_free()
	var ic := B.star_icon(17, color, favorite)
	_fav_button.add_child(ic)
	ic.position = Vector2(11, 11)
	_fav_button.scale = Vector2.ONE
	if M.enabled:
		var tw := create_tween()
		tw.tween_property(_fav_button, "scale", Vector2(1.12, 1.12), 0.1)
		tw.tween_property(_fav_button, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# ---------------------------------------------------------------- aggiornamenti dall'esterno

func set_status(text: String, color: Color) -> void:
	if _status_label == null:
		return
	_status_label.text = text
	_status_label.add_theme_color_override("font_color", color)
	_status_dot.add_theme_stylebox_override("panel", B.box(color, 4))


func set_details(installed_version: String, latest: String, size: String, path: String) -> void:
	if _det_installed == null:
		return
	_det_installed.text = installed_version
	_det_latest.text = latest
	_det_size.text = size
	_det_path.text = path.replace("/", "/\u200b").replace("\\", "\\\u200b")
	_det_path.tooltip_text = path
	if _fact_installed != null:
		_fact_installed.text = installed_version
		_fact_latest.text = latest
		_fact_size.text = size


func set_play_statistics(total_seconds: int, last_launch_unix: int) -> void:
	if _playtime_label == null:
		return
	_playtime_label.text = B.fmt_playtime(total_seconds)
	if last_launch_unix <= 0:
		_last_launch_label.text = "Mai"
	else:
		var bias := int(Time.get_time_zone_from_system().get("bias", 0)) * 60
		var dt := Time.get_datetime_dict_from_unix_time(last_launch_unix + bias)
		_last_launch_label.text = "%02d/%02d/%04d · %02d:%02d" % [dt.day, dt.month, dt.year, dt.hour, dt.minute]


func set_actions(action_text: String, action_enabled: bool, can_open: bool, can_uninstall: bool) -> void:
	if _action_label == null:
		return
	var up := action_text.to_upper()
	_action_label.text = "GIOCA" if up == "PLAY" else up
	_action_label.add_theme_font_size_override("font_size", 24 if up.length() <= 9 else 17)
	var kind := "download"
	if up in ["PLAY", "GIOCA"]:
		kind = "play"
	elif up in ["AGGIORNA", "RIPROVA"]:
		kind = "refresh"
	for c in _action_icon_holder.get_children():
		c.queue_free()
	_action_icon_holder.add_child(B.icon(kind, 22, Color.WHITE, 2.4))
	_action.disabled = not action_enabled
	_open_folder.disabled = not can_open
	_uninstall.disabled = not can_uninstall
	if _verify != null:
		_verify.disabled = not can_uninstall   # stesse condizioni: gioco installato e launcher non occupato


func set_uninstall_confirm(on: bool) -> void:
	var l := _uninstall.get_node_or_null("HBoxContainer/Label")
	if l == null:
		for c in _uninstall.get_children():
			if c is HBoxContainer:
				l = c.get_node_or_null("Label")
	l.text = "Conferma" if on else "Disinstalla"
	l.add_theme_color_override("font_color", P.ERROR if on else P.TEXT_2)


func play_intro() -> void:
	M.stagger_in(self, _reveal_items, 0.0, 0.06, 18.0, 0.34)

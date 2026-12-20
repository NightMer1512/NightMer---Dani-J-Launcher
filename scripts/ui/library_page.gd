extends Control
# Pagina Libreria: scheda del gioco con copertina, stato, preferiti, filtro,
# dettagli (versioni, spazio, cartella) e azioni (Gioca, Apri cartella, Disinstalla).
#
# Segnali:
#   action_pressed()             Gioca / Installa / Aggiorna
#   open_folder_pressed()
#   uninstall_pressed()
#   check_pressed()
#   verify_pressed()             Verifica e ripara: ricontrolla i file e ripristina quelli mancanti o danneggiati
#   github_pressed()
#   favorite_changed(value)      il preferito è stato cambiato e salvato

signal action_pressed()
signal open_folder_pressed()
signal uninstall_pressed()
signal check_pressed()
signal verify_pressed()
signal github_pressed()
signal favorite_changed(value: bool)

const P := preload("res://scripts/ui/ui_palette.gd")
const B := preload("res://scripts/ui/ui_builder.gd")
const M := preload("res://scripts/animations/ui_motion.gd")

const COVER_IMAGE := "res://assets/images/poster.jpg"
const HERO_IMAGE := "res://assets/images/hero.jpg"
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
	var margin := B.margin(P.PAD, 22, P.PAD, 22)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(margin)
	var col := B.vbox(16)
	col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_child(col)

	# ---- intestazione
	var head := B.hbox(14)
	col.add_child(head)
	var titles := B.vbox(2)
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_child(titles)
	titles.add_child(B.eyebrow("La tua collezione"))
	titles.add_child(B.title("Libreria", 28))
	var refresh := B.round_button("refresh", 38)
	refresh.tooltip_text = "Controlla aggiornamenti"
	refresh.pressed.connect(func(): check_pressed.emit())
	head.add_child(refresh)
	var gh := B.round_button("external", 38)
	gh.tooltip_text = "Apri la pagina del progetto"
	gh.pressed.connect(func(): github_pressed.emit())
	head.add_child(gh)
	_reveal_items.append(head)

	# ---- barra dei filtri
	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", B.box(P.PANEL, 12, P.LINE, 1))
	col.add_child(bar)
	var bm := B.margin(10, 8, 10, 8)
	bar.add_child(bm)
	var brow := B.hbox(8)
	bm.add_child(brow)
	var tabs_box := HBoxContainer.new()
	tabs_box.add_theme_constant_override("separation", 4)
	brow.add_child(tabs_box)
	var names := ["Tutti", "Preferiti", "Installati"]
	for i in names.size():
		var b := Button.new()
		b.text = names[i]
		b.custom_minimum_size = Vector2(0, 34)
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.add_theme_font_size_override("font_size", 13)
		var f := B.bold()
		if f != null:
			b.add_theme_font_override("font", f)
		for st in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
			b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		b.pressed.connect(_set_tab.bind(i))
		tabs_box.add_child(b)
		_tabs.append(b)
	var sep := B.vline(P.LINE)
	sep.custom_minimum_size = Vector2(1, 22)
	sep.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	brow.add_child(sep)
	var fill := Control.new()
	fill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	brow.add_child(fill)
	var search_holder := HBoxContainer.new()
	search_holder.add_theme_constant_override("separation", 8)
	brow.add_child(search_holder)
	var sic := CenterContainer.new()
	sic.custom_minimum_size = Vector2(16, 16)
	sic.add_child(B.icon("search", 15, P.MUTED, 2.0))
	search_holder.add_child(sic)
	_search = LineEdit.new()
	_search.placeholder_text = "Cerca titolo..."
	_search.clear_button_enabled = true
	B.style_line_edit(_search, 34)
	_search.custom_minimum_size = Vector2(240, 34)
	_search.text_changed.connect(func(_t): apply_filter())
	search_holder.add_child(_search)
	_reveal_items.append(bar)

	# ---- corpo: copertina + dettagli
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 20)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(body)

	var left := B.vbox(12)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(left)

	_card = _build_game_card()
	left.add_child(_card)

	_empty = PanelContainer.new()
	_empty.add_theme_stylebox_override("panel", B.panel_style(P.PANEL, 16, P.LINE))
	left.add_child(_empty)
	var em := B.margin(24, 28, 24, 28)
	_empty.add_child(em)
	var ev := B.vbox(8)
	em.add_child(ev)
	ev.add_child(B.label("Nessun gioco da mostrare", 16, P.TEXT, true))
	_empty_hint = B.wrap(B.label("Cambia filtro o svuota la ricerca per vedere Jump in the Night.", 13, P.MUTED), 380)
	ev.add_child(_empty_hint)
	_empty.visible = false

	_showing = B.label("Mostrati 1 di 1", 12, P.MUTED)
	left.add_child(_showing)

	body.add_child(_build_details())
	_reveal_items.append(body)
	_set_tab(0, false)


func _build_game_card() -> Control:
	var card := PanelContainer.new()
	var cs := B.panel_style(P.PANEL, 16, P.LINE)
	card.add_theme_stylebox_override("panel", cs)
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.mouse_filter = Control.MOUSE_FILTER_PASS

	var m := B.margin(18, 18, 18, 18)
	card.add_child(m)
	var row := B.hbox(18)
	m.add_child(row)

	# copertina con cornice luminosa
	var art := Control.new()
	art.custom_minimum_size = Vector2(178, 222)
	art.mouse_filter = Control.MOUSE_FILTER_STOP
	art.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	row.add_child(art)
	_card_art = art
	var cover := B.texture(COVER_IMAGE)
	art.add_child(cover)
	cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	B.round_tex(cover, 12.0)
	var ring := Panel.new()
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rs := StyleBoxFlat.new()
	rs.bg_color = Color(0, 0, 0, 0)
	rs.set_corner_radius_all(12)
	rs.set_border_width_all(1)
	rs.border_color = Color(P.ACC_LIGHT, 0.45)
	ring.add_theme_stylebox_override("panel", rs)
	art.add_child(ring)
	ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	M.hover_scale(art, 1.03)
	art.gui_input.connect(_on_art_input)

	var info := B.vbox(10)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(info)

	var top := B.hbox(8)
	info.add_child(top)
	top.add_child(B.pill("Parkour 3D", P.ACC_SOFT, Color(P.ACC, 0.2)))
	top.add_child(B.pill("Windows", P.TEXT_2, Color(1, 1, 1, 0.07)))
	var _sp := B.spacer(0, 0)
	_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_sp)
	var tf := Control.new()
	tf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(tf)
	_fav_button = B.round_button("star", 36, P.MUTED)
	_fav_button.tooltip_text = "Aggiungi ai preferiti"
	_fav_button.pressed.connect(_on_favorite)
	top.add_child(_fav_button)

	_card_title = B.fl(P.F_GAME, GAME_TITLE, 26, P.TEXT, true)
	info.add_child(_card_title)
	var dev := B.label("di %s" % DEVELOPERS, 12, P.MUTED)
	info.add_child(dev)
	var desc := B.wrap(B.label("Scala una mappa verticale piena di piattaforme e ostacoli. I salti diventano sempre più difficili e non ci sono checkpoint: se cadi, ricominci da capo. Un'esperienza parkour 3D in terza persona.", 13, P.TEXT_2), 420)
	info.add_child(desc)

	var status_row := B.hbox(8)
	info.add_child(status_row)
	_status_dot = B.dot(P.MUTED, 9)
	status_row.add_child(_status_dot)
	_status_label = B.label("Controllo...", 12, P.MUTED)
	status_row.add_child(_status_label)

	# riga di sintesi: versione installata e ultima disponibile, sempre visibili
	var facts := B.hbox(10)
	facts.add_theme_constant_override("separation", 10)
	info.add_child(facts)
	_fact_installed = _fact(facts, "check", "Installata")
	_fact_latest = _fact(facts, "download", "Ultima")
	_fact_size = _fact(facts, "disk", "Spazio")

	var fill := Control.new()
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	info.add_child(fill)

	var actions := B.hbox(10)
	actions.add_theme_constant_override("separation", 8)
	info.add_child(actions)
	_action = Button.new()
	_action.custom_minimum_size = Vector2(168, 46)
	B.style_primary(_action, 15, 11)
	_action.pressed.connect(func(): action_pressed.emit())
	M.press_feedback(_action)
	M.hover_scale(_action, 1.02)
	actions.add_child(_action)
	var act_row := B.hbox(9)
	act_row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	act_row.alignment = BoxContainer.ALIGNMENT_CENTER
	act_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_action.add_child(act_row)
	var act_ic := CenterContainer.new()
	act_ic.custom_minimum_size = Vector2(18, 18)
	act_ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	act_ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	act_ic.add_child(B.icon("download", 17, Color.WHITE, 2.2))
	act_row.add_child(act_ic)
	_action_label = B.fl(P.F_BTN, "INSTALLA", 15, Color.WHITE, true)
	_action_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_action_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_action_label.add_theme_constant_override("outline_size", 0)
	act_row.add_child(_action_label)

	_open_folder = Button.new()
	_open_folder.custom_minimum_size = Vector2(0, 46)
	_open_folder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	B.style_secondary(_open_folder, 13, 11)
	_open_folder.pressed.connect(func(): open_folder_pressed.emit())
	actions.add_child(_open_folder)
	var ofr := B.hbox(7)
	ofr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ofr.alignment = BoxContainer.ALIGNMENT_CENTER
	ofr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_open_folder.add_child(ofr)
	var ofic := CenterContainer.new()
	ofic.custom_minimum_size = Vector2(16, 16)
	ofic.add_child(B.icon("folder", 15, P.TEXT_2, 2.0))
	ofic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ofr.add_child(ofic)
	var ofl := B.label("Apri cartella", 13, P.TEXT, true)
	ofl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ofl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ofr.add_child(ofl)

	_uninstall = Button.new()
	_uninstall.custom_minimum_size = Vector2(0, 46)
	_uninstall.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	B.style_secondary(_uninstall, 13, 11)
	_uninstall.pressed.connect(func(): uninstall_pressed.emit())
	actions.add_child(_uninstall)
	var unr := B.hbox(7)
	unr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	unr.alignment = BoxContainer.ALIGNMENT_CENTER
	unr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_uninstall.add_child(unr)
	var unic := CenterContainer.new()
	unic.custom_minimum_size = Vector2(16, 16)
	unic.add_child(B.icon("trash", 15, P.MUTED, 2.0))
	unic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	unr.add_child(unic)
	var unl := B.label("Disinstalla", 13, P.TEXT_2, true)
	unl.name = "Label"
	unl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	unl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	unr.add_child(unl)

	# Verifica e ripara: l'azione che serve quando il gioco "non parte più"
	var repair_row := B.hbox(12)
	info.add_child(repair_row)
	_verify = Button.new()
	_verify.custom_minimum_size = Vector2(0, 40)
	B.style_secondary(_verify, 13, 11)
	_verify.tooltip_text = "Ricontrolla i file del gioco (SHA-256) e riscarica solo quelli mancanti o danneggiati"
	_verify.pressed.connect(func(): verify_pressed.emit())
	M.press_feedback(_verify)
	repair_row.add_child(_verify)
	var vr := B.hbox(8)
	vr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vr.alignment = BoxContainer.ALIGNMENT_CENTER
	vr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_verify.add_child(vr)
	var vic := CenterContainer.new()
	vic.custom_minimum_size = Vector2(16, 16)
	vic.add_child(B.icon("shield", 15, P.ACC_SOFT, 2.0))
	vic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vr.add_child(vic)
	var vl := B.label("Verifica e ripara", 13, P.TEXT, true)
	vl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	vr.add_child(vl)
	_verify.custom_minimum_size.x = 176
	var hint := B.label("Il gioco non parte più? Ricontrolla i file e ripristina quelli mancanti o danneggiati.", 11, P.MUTED)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size = Vector2(120, 0)
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	repair_row.add_child(hint)
	return card


# piccolo riquadro "etichetta + valore" con icona
func _fact(parent: Control, icon_kind: String, heading: String) -> Label:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", B.box(P.INSET, 10, Color(1, 1, 1, 0.05), 1))
	parent.add_child(panel)
	var m := B.margin(12, 9, 12, 9)
	panel.add_child(m)
	var v := B.vbox(3)
	m.add_child(v)
	var head := B.hbox(6)
	v.add_child(head)
	var ic := CenterContainer.new()
	ic.custom_minimum_size = Vector2(13, 13)
	ic.add_child(B.icon(icon_kind, 12, P.MUTED, 1.9))
	head.add_child(ic)
	head.add_child(B.label(heading.to_upper(), 9, P.MUTED, true))
	var value := B.fl(P.F_NUM_BOLD, "-", 14, P.TEXT, true)
	v.add_child(value)
	return value


func _build_details() -> Control:
	var panel := PanelContainer.new()
	var ps := B.panel_style(P.PANEL, 16, P.LINE)
	panel.add_theme_stylebox_override("panel", ps)
	panel.custom_minimum_size = Vector2(330, 0)
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var m := B.margin(20, 18, 20, 18)
	panel.add_child(m)
	var v := B.vbox(12)
	m.add_child(v)

	var head := B.hbox(8)
	v.add_child(head)
	var acc := ColorRect.new()
	acc.color = P.ACC
	acc.custom_minimum_size = Vector2(3, 16)
	acc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	acc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(acc)
	head.add_child(B.fl(P.F_TITLE, "Dettagli del gioco", 15, P.TEXT, true))
	v.add_child(B.hline())

	_det_installed = _detail(v, "Versione installata", "-")
	_det_latest = _detail(v, "Ultima versione", "-")
	_det_size = _detail(v, "Spazio su disco", "-")
	_det_path = _detail(v, "Cartella", "-")
	_det_path.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(B.hline())
	_detail(v, "Sviluppatori", DEVELOPERS)
	_detail(v, "Genere", "Parkour 3D")
	_detail(v, "Piattaforma", "Windows")
	_detail(v, "Motore", "Godot 4")
	v.add_child(B.hline())
	_playtime_label = _detail(v, "Tempo di gioco", "0 s")
	_last_launch_label = _detail(v, "Ultimo avvio", "Mai")

	var fill := Control.new()
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(fill)
	var foot := B.label("Sviluppato con Godot 4 · build Windows", 11, P.MUTED_DIM)
	v.add_child(foot)
	return panel


func _detail(parent: Control, heading: String, value: String) -> Label:
	var row := B.vbox(2)
	parent.add_child(row)
	row.add_child(B.eyebrow(heading))
	var hl := heading.to_lower()
	var l: Label
	if "tempo" in hl:
		l = B.fl(P.F_NUM_SEMI, value, 13)
	elif "versione" in hl:
		l = B.fl(P.F_NUM_SEMI, value, 13)
	elif "avvio" in hl:
		l = B.fl(P.FONT_REGULAR, value, 13)
	else:
		l = B.label(value, 13, P.TEXT, true)
	row.add_child(l)
	return l


# ---------------------------------------------------------------- filtri

func _set_tab(index: int, notify: bool = true) -> void:
	tab = index
	for i in _tabs.size():
		var b := _tabs[i]
		var on := i == index
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(P.ACC, 0.16) if on else Color(0, 0, 0, 0)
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
	ic.position = Vector2(10, 10)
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
	_action_label.text = action_text.to_upper()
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

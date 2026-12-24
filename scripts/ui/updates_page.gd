extends Control
# Pagina "Aggiornamenti" del launcher: stato dell'aggiornamento (aggiornato / disponibile /
# download in corso / pronto), novità della release GitHub, informazioni sulla versione e
# interruttore per il controllo automatico a ogni avvio.
#
# Segnali:
#   check_pressed()           controlla ora
#   download_pressed()        scarica l'aggiornamento
#   install_pressed()         riavvia e installa l'aggiornamento scaricato
#   cancel_pressed()          annulla il download
#   release_page_pressed()    apre la release su GitHub
#   auto_check_changed(on)    interruttore "controlla all'avvio"

signal check_pressed()
signal download_pressed()
signal install_pressed()
signal cancel_pressed()
signal release_page_pressed()
signal auto_check_changed(on: bool)

const P := preload("res://scripts/ui/ui_palette.gd")
const B := preload("res://scripts/ui/ui_builder.gd")
const M := preload("res://scripts/animations/ui_motion.gd")
const U := preload("res://scripts/core/launcher_updater.gd")

var _state: int = U.State.IDLE
var _can_self_update := false

var _status_card: PanelContainer
var _icon_holder: CenterContainer
var _icon_tile: PanelContainer
var _title: Label
var _subtitle: Label
var _pill: PanelContainer
var _pill_label: Label
var _primary: Button
var _cancel: Button
var _check: Button
var _progress_box: Control
var _bar: ProgressBar
var _progress_text: Label
var _notes_title: Label
var _notes_date: Label
var _notes: Label
var _val_current: Label
var _val_latest: Label
var _val_size: Label
var _val_repo: Label
var _val_checked: Label
var _auto: Button
var _reveal_items: Array[Control] = []


func _ready() -> void:
	name = "UpdatesPage"
	_build()
	set_status(U.State.IDLE, "Controlla se è disponibile una nuova versione del launcher.")
	M.stagger_in(self, _reveal_items, 0.0, 0.07, 18.0, 0.36)


func _build() -> void:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(scroll)
	var margin := B.margin(P.PAD, 22, P.PAD, 24)
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(margin)
	var col := B.vbox(16)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_child(col)

	# ---- intestazione
	var head := B.hbox(12)
	col.add_child(head)
	var titles := B.vbox(2)
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(titles)
	titles.add_child(B.eyebrow("Launcher"))
	titles.add_child(B.title("Aggiornamenti", 28))
	_check = Button.new()
	_check.text = "Controlla ora"
	B.style_secondary(_check, 13, 10)
	B.button_icon(_check, "refresh")
	_check.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_check.pressed.connect(func(): check_pressed.emit())
	head.add_child(_check)
	_reveal_items.append(head)

	# ---- scheda stato
	_status_card = PanelContainer.new()
	_status_card.add_theme_stylebox_override("panel", B.panel_style(P.PANEL, 16, Color(P.ACC_LIGHT, 0.28)))
	col.add_child(_status_card)
	var sm := B.margin(24, 22, 24, 22)
	_status_card.add_child(sm)
	var sv := B.vbox(16)
	sm.add_child(sv)

	var top := B.hbox(18)
	sv.add_child(top)
	_icon_tile = PanelContainer.new()
	_icon_tile.custom_minimum_size = Vector2(64, 64)
	_icon_tile.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(_icon_tile)
	_icon_holder = CenterContainer.new()
	_icon_tile.add_child(_icon_holder)

	var mid := B.vbox(5)
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_child(mid)
	var title_row := B.hbox(10)
	mid.add_child(title_row)
	_title = B.fl(P.F_TITLE, "Aggiornamenti", 19, P.TEXT, true)
	title_row.add_child(_title)
	_pill = B.pill("Verifica", P.MUTED, Color(1, 1, 1, 0.06))
	title_row.add_child(_pill)
	_pill_label = _pill.get_child(0) as Label
	_subtitle = B.wrap(B.label("", 13, P.MUTED), 520)
	mid.add_child(_subtitle)

	var actions := B.hbox(10)
	actions.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(actions)
	_cancel = Button.new()
	_cancel.text = "Annulla"
	_cancel.custom_minimum_size = Vector2(100, 46)
	B.style_secondary(_cancel, 13, 11)
	B.button_icon(_cancel, "close")
	_cancel.visible = false
	_cancel.pressed.connect(func(): cancel_pressed.emit())
	actions.add_child(_cancel)
	_primary = Button.new()
	_primary.custom_minimum_size = Vector2(210, 46)
	B.style_primary(_primary, 14, 11)
	B.button_icon(_primary, "update")
	_primary.pressed.connect(_on_primary)
	M.press_feedback(_primary)
	M.hover_scale(_primary, 1.02)
	actions.add_child(_primary)

	_progress_box = B.vbox(8)
	_progress_box.visible = false
	sv.add_child(_progress_box)
	_bar = B.progress_bar(8)
	_bar.max_value = 100.0
	_progress_box.add_child(_bar)
	_progress_text = B.fl(P.F_NUM_MED, "", 12, P.MUTED)
	_progress_box.add_child(_progress_text)
	_reveal_items.append(_status_card)

	# ---- riga inferiore: novità + informazioni
	var row := B.hbox(P.GAP)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(row)

	var notes_card := PanelContainer.new()
	notes_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	notes_card.size_flags_stretch_ratio = 1.5
	notes_card.add_theme_stylebox_override("panel", B.panel_style(P.PANEL, 16, P.LINE))
	row.add_child(notes_card)
	var nm := B.margin(22, 20, 22, 20)
	notes_card.add_child(nm)
	var nv := B.vbox(12)
	nm.add_child(nv)
	var nhead := B.hbox(10)
	nv.add_child(nhead)
	nhead.add_child(_accent_bar())
	_notes_title = B.fl(P.F_TITLE, "Novità della versione", 16, P.TEXT, true)
	_notes_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nhead.add_child(_notes_title)
	_notes_date = B.fl(P.F_NUM_REG, "", 12, P.MUTED)
	nhead.add_child(_notes_date)
	nv.add_child(B.hline(P.LINE))
	var nscroll := ScrollContainer.new()
	nscroll.custom_minimum_size = Vector2(0, 210)
	nscroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	nv.add_child(nscroll)
	_notes = B.label("Nessuna informazione: controlla gli aggiornamenti per leggere le novità dell'ultima release.", 13, P.TEXT_2)
	_notes.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_notes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nscroll.add_child(_notes)
	_reveal_items.append(notes_card)

	var info_card := PanelContainer.new()
	info_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_card.add_theme_stylebox_override("panel", B.panel_style(P.PANEL, 16, P.LINE))
	row.add_child(info_card)
	var im := B.margin(22, 20, 22, 20)
	info_card.add_child(im)
	var iv := B.vbox(12)
	im.add_child(iv)
	var ihead := B.hbox(10)
	iv.add_child(ihead)
	ihead.add_child(_accent_bar())
	ihead.add_child(B.fl(P.F_TITLE, "Informazioni", 16, P.TEXT, true))
	iv.add_child(B.hline(P.LINE))
	_val_current = _info_row(iv, "Versione installata", U.VERSION)
	_val_latest = _info_row(iv, "Ultima versione", "-")
	_val_size = _info_row(iv, "Dimensione", "-")
	_val_repo = _info_row(iv, "Repository", "%s/%s" % [U.OWNER, U.REPO])
	_val_checked = _info_row(iv, "Ultimo controllo", "Mai")
	iv.add_child(B.hline(P.LINE))
	var auto_row := B.hbox(12)
	iv.add_child(auto_row)
	var atxt := B.vbox(2)
	atxt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	auto_row.add_child(atxt)
	atxt.add_child(B.label("Controlla all'avvio", 14, P.TEXT, true))
	atxt.add_child(B.wrap(B.label("Cerca un aggiornamento del launcher ogni volta che lo apri.", 11, P.MUTED), 230))
	_auto = B.switch(true)
	_auto.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_auto.toggled.connect(func(on: bool): auto_check_changed.emit(on))
	auto_row.add_child(_auto)
	_reveal_items.append(info_card)


func _accent_bar() -> ColorRect:
	var c := ColorRect.new()
	c.color = P.ACC
	c.custom_minimum_size = Vector2(3, 18)
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


func _info_row(parent: Control, key: String, value: String) -> Label:
	var r := B.hbox(10)
	parent.add_child(r)
	var k := B.label(key, 12, P.MUTED)
	r.add_child(k)
	var f := Control.new()
	f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.add_child(f)
	var v := B.label(value, 12, P.TEXT, true)
	r.add_child(v)
	return v


func _on_primary() -> void:
	match _state:
		U.State.AVAILABLE:
			if _can_self_update:
				download_pressed.emit()
			else:
				release_page_pressed.emit()
		U.State.READY:
			if _can_self_update:
				install_pressed.emit()
			else:
				release_page_pressed.emit()
		_:
			check_pressed.emit()


# ---------------------------------------------------------------- aggiornamenti dall'esterno

func set_can_self_update(on: bool) -> void:
	_can_self_update = on
	set_status(_state, _subtitle.text)


func set_auto_check(on: bool) -> void:
	_auto.set_pressed_no_signal(on)
	B._apply_switch_style(_auto, on)


func set_last_check(text: String) -> void:
	_val_checked.text = text


func set_release(version: String, notes: String, date_text: String, size_text: String) -> void:
	_val_latest.text = version if version != "" else "-"
	_val_size.text = size_text
	_notes_title.text = "Novità · %s" % version if version != "" else "Novità della versione"
	_notes_date.text = date_text
	_notes.text = notes if notes != "" else "Questa release non ha note di rilascio."


func set_progress(percent: float, text: String) -> void:
	_bar.value = percent
	_progress_text.text = "%d%% · %s" % [int(round(percent)), text]


func set_status(state: int, message: String) -> void:
	_state = state
	var icon_kind := "refresh"
	var tile := P.ACC
	var title := "Aggiornamenti"
	var pill := "Verifica"
	var pill_color := P.MUTED
	var button := "CONTROLLA ORA"
	var enabled := true
	match state:
		U.State.CHECKING:
			title = "Controllo in corso"
			pill = "In corso"
			pill_color = P.ACC_SOFT
			button = "CONTROLLO..."
			enabled = false
		U.State.UP_TO_DATE:
			icon_kind = "check"
			tile = P.SUCCESS
			title = "Il launcher è aggiornato"
			pill = "Aggiornato"
			pill_color = P.SUCCESS
			button = "CONTROLLA DI NUOVO"
		U.State.AVAILABLE:
			icon_kind = "download"
			title = "Aggiornamento disponibile"
			pill = "Nuovo"
			pill_color = P.SUCCESS
			button = "SCARICA E INSTALLA" if _can_self_update else "APRI PAGINA RELEASE"
		U.State.DOWNLOADING:
			icon_kind = "download"
			title = "Download in corso"
			pill = "Download"
			pill_color = P.ACC_SOFT
			button = "DOWNLOAD..."
			enabled = false
		U.State.READY:
			icon_kind = "check"
			tile = P.SUCCESS
			title = "Pronto per l'installazione"
			pill = "Pronto"
			pill_color = P.SUCCESS
			button = "RIAVVIA E INSTALLA" if _can_self_update else "APRI PAGINA RELEASE"
		U.State.ERROR:
			icon_kind = "warning"
			tile = P.WARNING
			title = "Controllo non riuscito"
			pill = "Errore"
			pill_color = P.WARNING
			button = "RIPROVA"
		_:
			pass
	_title.text = title
	_subtitle.text = message
	_pill_label.text = pill.to_upper()
	_pill_label.add_theme_color_override("font_color", pill_color)
	var psb := B.box(Color(pill_color.r, pill_color.g, pill_color.b, 0.12), 99, Color(pill_color.r, pill_color.g, pill_color.b, 0.35), 1)
	psb.content_margin_left = 10
	psb.content_margin_right = 10
	psb.content_margin_top = 3
	psb.content_margin_bottom = 3
	_pill.add_theme_stylebox_override("panel", psb)
	_icon_tile.add_theme_stylebox_override("panel", B.box(Color(tile.r, tile.g, tile.b, 0.14), 18, Color(tile.r, tile.g, tile.b, 0.4), 1))
	for c in _icon_holder.get_children():
		c.queue_free()
	_icon_holder.add_child(B.icon(icon_kind, 28, tile.lerp(Color.WHITE, 0.35), 2.2))
	_primary.text = button
	_primary.disabled = not enabled
	_check.disabled = state == U.State.CHECKING or state == U.State.DOWNLOADING
	_cancel.visible = state == U.State.DOWNLOADING
	_progress_box.visible = state == U.State.DOWNLOADING or state == U.State.READY

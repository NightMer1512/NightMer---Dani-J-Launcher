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
signal all_news_pressed()
signal download_pressed()
signal install_pressed()
signal cancel_pressed()
signal release_page_pressed()
signal auto_check_changed(on: bool)

const P := preload("res://scripts/ui/ui_palette.gd")
const FX := preload("res://scripts/ui/page_fx.gd")
const B := preload("res://scripts/ui/ui_builder.gd")
const M := preload("res://scripts/animations/ui_motion.gd")
const U := preload("res://scripts/core/launcher_updater.gd")

const TOP := 46.0   # altezza della barra superiore
const BG_VIDEO := "res://assets/video/updates_bg.ogv"   # Godot riproduce solo Ogg Theora
const BG_COLOR := Color(0.04, 0.02, 0.09)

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
var _primary_label: Label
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
var _auto_tick: Control
var _auto_text: Label
var _big: Label
var _items: VBoxContainer
var _reveal_items: Array[Control] = []


func _ready() -> void:
	name = "UpdatesPage"
	_build()
	set_status(U.State.IDLE, "Controlla se è disponibile una nuova versione del launcher.")
	M.stagger_in(self, _reveal_items, 0.0, 0.07, 18.0, 0.36)


func _build() -> void:
	# fondo pieno su tutta la pagina (anche dietro la barra in alto): niente stacchi di colore
	var base := ColorRect.new()
	base.color = BG_COLOR
	base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	base.offset_top = -TOP
	add_child(base)
	_build_background()
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(scroll)
	var margin := B.margin(P.PAD, 14, P.PAD, 24)
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(margin)
	var col := B.vbox(20)
	margin.add_child(col)

	var top := B.hbox(24)
	top.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(top)
	var left := B.vbox(16)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(left)
	# stato + nota sulla stessa riga: la scritta VERSIONE resta dov'è
	var head := B.hbox(10)
	left.add_child(head)
	_pill = B.pill("Verifica", P.MUTED, Color(1, 1, 1, 0.06))
	_pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	head.add_child(_pill)
	var note := B.label("Questa sezione è per gli aggiornamenti del launcher", 12, P.TEXT_2)
	note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(note)
	_pill_label = _pill.get_child(0) as Label
	_big = FX.big_title("VERSIONE\n" + U.VERSION, 88)
	left.add_child(_big)
	var quote := B.hbox(20)
	left.add_child(quote)
	var qbar := ColorRect.new()
	qbar.color = P.ACC
	qbar.custom_minimum_size = Vector2(5, 56)
	quote.add_child(qbar)
	var qtext := B.vbox(4)
	quote.add_child(qtext)
	_title = B.label("", 18, P.TEXT, true)
	qtext.add_child(_title)
	_subtitle = B.wrap(B.label("", 15, P.TEXT_2), 520)
	qtext.add_child(_subtitle)

	var actions := B.hbox(12)
	left.add_child(actions)
	_primary = Button.new()
	_primary.custom_minimum_size = Vector2(350, 72)
	B.style_primary(_primary, 22, 10)
	for st in ["normal", "hover", "pressed", "disabled"]:
		var sb := B.box(P.ACC if st != "disabled" else Color(P.ACC, 0.4), 10, Color(0.82, 0.66, 1.0, 0.9), 2)
		sb.skew = Vector2(0.16, 0)
		sb.content_margin_left = 44
		sb.shadow_color = Color(P.ACC, 0.55 if st == "hover" else 0.35)
		sb.shadow_size = 16
		_primary.add_theme_stylebox_override(st, sb)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_primary.add_child(center)
	var content := B.hbox(14)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(content)
	var icon := B.icon("refresh", 28, Color.WHITE, 2.4)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	content.add_child(icon)
	_primary_label = B.label("CONTROLLA ORA", 26, Color.WHITE)
	_primary_label.add_theme_font_override("font", B.font(P.F_BTN))   # come GIOCA
	content.add_child(_primary_label)
	_primary.pressed.connect(_on_primary)
	M.press_feedback(_primary)
	actions.add_child(_primary)
	_cancel = Button.new()
	_cancel.text = "Annulla"
	_cancel.custom_minimum_size = Vector2(110, 46)
	_cancel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	B.style_secondary(_cancel, 13, 11)
	_cancel.visible = false
	_cancel.pressed.connect(func(): cancel_pressed.emit())
	actions.add_child(_cancel)
	# il pulsante "Controlla ora" e' quello principale
	_check = _primary
	_progress_box = B.vbox(8)
	_progress_box.visible = false
	left.add_child(_progress_box)
	_bar = B.progress_bar(8)
	_bar.custom_minimum_size.x = 460
	_bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_bar.max_value = 100.0
	_progress_box.add_child(_bar)
	_progress_text = B.fl(P.F_NUM_MED, "", 12, P.TEXT_2)
	_progress_box.add_child(_progress_text)
	_reveal_items.append(left)

	# ---- novita'
	var nv := _panel(top, 0.0, "", "news")
	var notes_card := nv.get_parent().get_parent() as Control
	notes_card.custom_minimum_size = Vector2(360, 0)
	# compatto: alto solo quanto il contenuto
	notes_card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	for side in ["left", "right", "top", "bottom"]:
		nv.get_parent().add_theme_constant_override("margin_" + side, 14)
	nv.add_theme_constant_override("separation", 8)
	_notes_title = nv.get_child(0).get_child(1) as Label
	_notes_title.text = "Novità della versione"
	var date_row := B.hbox(8)
	nv.add_child(date_row)
	date_row.add_child(B.icon("calendar", 14, P.ACC_SOFT))
	_notes_date = B.label("", 12, P.ACC_SOFT)
	date_row.add_child(_notes_date)
	date_row.visible = false
	_items = B.vbox(6)
	nv.add_child(_items)
	_notes = B.wrap(B.label("Controlla gli aggiornamenti per leggere le novità.", 12, P.TEXT_2), 320)
	_items.add_child(_notes)
	var more := Button.new()
	more.text = "Vedi tutte le notizie"
	more.custom_minimum_size = Vector2(0, 34)
	B.style_secondary(more, 12, 9)
	B.button_icon(more, "news")
	more.pressed.connect(func(): all_news_pressed.emit())
	nv.add_child(more)

	# ---- riga inferiore
	var row := B.hbox(20)
	col.add_child(row)
	var iv := _panel(row, 2.8, "Informazioni", "info")
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 20)
	iv.add_child(grid)
	_val_current = _info_row(grid, "Installata", U.VERSION, "pc")
	_val_latest = _info_row(grid, "Ultima versione", "-", "spark")
	_val_size = _info_row(grid, "Dimensione", "-", "disk")
	_val_checked = _info_row(grid, "Ultimo controllo", "Mai", "calendar")
	_val_repo = _info_row(grid, "Repository", "%s/%s" % [U.OWNER, U.REPO], "github")
	# il nome lungo del repository non deve allargare la pagina oltre la finestra
	_val_repo.custom_minimum_size.x = 240
	_val_repo.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_val_repo.mouse_filter = Control.MOUSE_FILTER_STOP
	_val_repo.tooltip_text = _val_repo.text

	var av := _panel(row, 1.0, "All'avvio", "refresh")
	av.add_child(B.wrap(B.label("Controlla gli aggiornamenti ogni volta che apri il launcher.", 13, P.TEXT_2), 200))
	var line := B.hbox(12)
	av.add_child(line)
	_auto = Button.new()
	_auto.toggle_mode = true
	_auto.custom_minimum_size = Vector2(28, 28)
	_auto_tick = B.icon("check", 20, Color.WHITE, 3.0)
	_auto_tick.position = Vector2(4, 4)
	_auto.add_child(_auto_tick)
	_auto.toggled.connect(func(on: bool):
		_paint_check(on)
		auto_check_changed.emit(on))
	line.add_child(_auto)
	_auto_text = B.label("Attivo", 14, P.TEXT, true)
	line.add_child(_auto_text)
	set_auto_check(true)

	# firma dello studio, come in Home
	var lv := _panel(row, 1.0, "")
	lv.get_child(0).queue_free()
	lv.add_theme_constant_override("separation", 4)
	lv.alignment = BoxContainer.ALIGNMENT_CENTER
	var mark := B.texture("res://assets/images/launcher_mark.png", false)
	mark.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mark.custom_minimum_size = Vector2(0, 84)
	lv.add_child(mark)
	for item in [["NightMer - Dani J", 17, P.TEXT], ["Game Studio", 13, P.ACC_LIGHT]]:
		var l := B.fl(P.F_LOGO, item[0], item[1], item[2], true)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lv.add_child(l)
	var underline := ColorRect.new()
	underline.color = P.ACC_LIGHT
	underline.custom_minimum_size = Vector2(90, 3)
	underline.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	lv.add_child(underline)
	_reveal_items.append_array([notes_card, row])


# sfondo animato in loop: largo quanto la pagina, ancorato in alto (logo e scritta restano sopra i riquadri)
func _build_background() -> void:
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.clip_contents = true
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.offset_top = -TOP
	add_child(holder)
	var video := VideoStreamPlayer.new()
	video.mouse_filter = Control.MOUSE_FILTER_IGNORE
	video.expand = true
	video.loop = true
	video.stream = load(BG_VIDEO)
	holder.add_child(video)
	# ombra a sinistra per leggere bene la versione e il pulsante
	var shade := B.gradient(Color(BG_COLOR, 0.75), Color(BG_COLOR, 0.0), Vector2(0, 0), Vector2(1, 0))
	holder.add_child(shade)
	# il bordo basso del video sfuma nel fondo della pagina
	var fade := B.gradient(Color(BG_COLOR, 0.0), BG_COLOR, Vector2(0, 0), Vector2(0, 1))
	holder.add_child(fade)
	var fit := func() -> void:
		var h := holder.size.x * 9.0 / 16.0
		video.size = Vector2(holder.size.x, h)
		shade.size = Vector2(holder.size.x * 0.55, holder.size.y)
		fade.position = Vector2(0, h * 0.82)
		fade.size = Vector2(holder.size.x, h * 0.18 + 1.0)
	holder.resized.connect(fit)
	fit.call()
	video.play()
	# in pausa quando la pagina non si vede, per non consumare risorse
	var sync := func() -> void:
		video.paused = not is_visible_in_tree()
	visibility_changed.connect(sync)
	sync.call()


func _panel(parent: Control, ratio: float, heading: String, icon_kind: String = "") -> VBoxContainer:
	var card := PanelContainer.new()
	if ratio > 0.0:
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_stretch_ratio = ratio
	card.add_theme_stylebox_override("panel", FX.neon(Color(0.06, 0.03, 0.13, 0.92)))
	parent.add_child(card)
	var m := B.margin(22, 20, 22, 20)
	card.add_child(m)
	var v := B.vbox(16)
	m.add_child(v)
	var h := B.hbox(12)
	v.add_child(h)
	h.add_child(B.icon(icon_kind, 20, P.ACC_SOFT) if icon_kind != "" else _accent_bar())
	h.add_child(B.fl(P.F_TITLE, heading, 17, P.TEXT, true))
	return v


func _paint_check(on: bool) -> void:
	for st in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		_auto.add_theme_stylebox_override(st, B.box(P.ACC if on else Color(1, 1, 1, 0.05), 4, Color(P.ACC_LIGHT, 0.8), 2))
	_auto_tick.visible = on
	_auto_text.text = "Attivo" if on else "Disattivato"


# anteprima della notizia: titolo della release e le prime tre righe di testo
func _fill_notes(title: String, version: String, notes: String) -> void:
	for c in _items.get_children():
		c.queue_free()
	if title != "" and title.to_lower().trim_prefix("v") != version.to_lower().trim_prefix("v"):
		var head := B.wrap(B.label(title, 14, P.TEXT, true), 320)
		head.max_lines_visible = 2
		_items.add_child(head)
	var lines := preview_lines(notes)
	if lines.is_empty():
		lines.append("Questa release non ha note di rilascio.")
	for t in lines:
		var row := B.hbox(8)
		_items.add_child(row)
		var dot := B.label("•", 12, P.ACC_SOFT, true)
		dot.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(dot)
		var l := B.wrap(B.label(t, 12, P.TEXT_2), 300)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.max_lines_visible = 2
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		row.add_child(l)


# dal Markdown della release: salta titoli, tabelle, immagini e codice; toglie segni ed emoji iniziali
static func preview_lines(notes: String, limit: int = 3) -> PackedStringArray:
	var link := RegEx.create_from_string("\\[([^\\]]*)\\]\\([^)]*\\)")
	var junk := RegEx.create_from_string("!\\[[^\\]]*\\]\\([^)]*\\)|<!--.*?-->|</?[A-Za-z][^>]*>")
	var marker := RegEx.create_from_string("^([-*+>•]\\s+|\\d+[.)]\\s+|\\[[ xX]\\]\\s+)+")
	var out := PackedStringArray()
	var in_code := false
	for raw in notes.replace("\r", "").split("\n"):
		var t := raw.strip_edges()
		if t.begins_with("```"):
			in_code = not in_code
			continue
		if in_code or t.begins_with("#") or t.begins_with("|") or t.begins_with("---") or t.begins_with("***"):
			continue
		t = junk.sub(t, "", true)
		t = link.sub(t, "$1", true)
		t = marker.sub(t.strip_edges(), "")
		t = t.replace("**", "").replace("__", "").replace("`", "")
		while t != "" and (t.unicode_at(0) >= 0x2100 or t.unicode_at(0) <= 32):
			t = t.substr(1)
		if t == "":
			continue
		out.append(t)
		if out.size() == limit:
			break
	return out


func _accent_bar() -> ColorRect:
	var c := ColorRect.new()
	c.color = P.ACC
	c.custom_minimum_size = Vector2(3, 18)
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


func _info_row(parent: Control, key: String, value: String, icon_kind: String) -> Label:
	var r := B.hbox(12)
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(r)
	var ic := B.icon(icon_kind, 20, P.ACC_SOFT)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.add_child(ic)
	var box := B.vbox(2)
	r.add_child(box)
	box.add_child(B.label(key, 11, P.MUTED))
	var v := B.label(value, 14, P.TEXT, true)
	box.add_child(v)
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
	_paint_check(on)


func set_last_check(text: String) -> void:
	_val_checked.text = text


func set_release(version: String, notes: String, date_text: String, size_text: String, title: String = "") -> void:
	_val_latest.text = version if version != "" else "-"
	_val_size.text = size_text
	_notes_title.text = "Novità · %s" % version if version != "" else "Novità della versione"
	_notes_date.text = date_text
	_notes_date.get_parent().visible = date_text != ""
	_fill_notes(title, version, notes)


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
			button = "CONTROLLA ORA"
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
	_subtitle.visible = message.trim_suffix(".") != title
	_pill_label.text = pill.to_upper()
	_pill_label.add_theme_color_override("font_color", pill_color)
	var psb := B.box(Color(pill_color.r, pill_color.g, pill_color.b, 0.12), 99, Color(pill_color.r, pill_color.g, pill_color.b, 0.35), 1)
	psb.content_margin_left = 10
	psb.content_margin_right = 10
	psb.content_margin_top = 3
	psb.content_margin_bottom = 3
	_pill.add_theme_stylebox_override("panel", psb)
	_primary_label.text = button
	_primary.disabled = not enabled
	_cancel.visible = state == U.State.DOWNLOADING
	_progress_box.visible = state == U.State.DOWNLOADING or state == U.State.READY
